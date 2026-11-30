# 系统架构与核心原理（ARCHITECTURE）

本文档说明当前项目的改造边界、单帧数据流时序，以及核心算法（弹簧阻尼、解耦后坐力、射线判定、红点视差 Shader）的实现细节，所有符号名均与代码保持严格一致。

---

## 1. 改造边界：原模板保留 vs 新增/重构模块

| 子系统 | 原模板保留部分 | 本项目新增 / 重构部分 |
| --- | --- | --- |
| 角色移动与状态机 | `PlayerCharacter` 移动/重力/跳跃、`StateMachine` 框架（`IdleState` / `WalkState` / `RunState` / `CrouchState`） | 接入 `is_aiming_ads()`：ADS 时禁止进入 `RunState`，让 `Left Shift` 专用于屏息；蹲伏默认改绑 `Ctrl` |
| 相机与视角 | `CameraHolder` 鼠标输入、Z 键缩放与状态 FOV | 拆出 `MousePitchPivot`；增加 `ads_alpha` 光学放大与灵敏度缩放；**关闭**旧版 `enable_headbob` / `enable_forward_tilt` / `enable_side_tilt` |
| 镜头后坐力 | 保留节点名 `CameraRecoilHolder`（`%CameraRecoilHolder`） | 彻底重写为弹簧驱动的 `ViewKickPivot`：支持腰射/ADS 倍率、延迟自动回正、`view_recovery_ratio` 与压枪抵消 |
| 武器挂载与防穿墙 | `SubViewportContainer` + `SubViewport` + `ViewportCam`（`cull_mask=2`） | `WeaponManager` 同步主相机位姿，`WeaponBase` 负责腰射到 ADS 插值，`ViewportCam` 帧末同步 `global_transform`/`fov`/`v_offset` |
| 程序化武器运动 | 保留 `AnimationPlayer` 播放装备/收枪/换弹动画 | 剥离 `AnimationManager` 旧版 sway/bob/tilt；拆分为 `IdleSwayController`、`GunBobController`、`GunKickController`；启用 `gun_kick_enabled` 时跳过旧 `ShootAnim*` |
| 光学瞄具 | — | 新增 `RedDotOptic` 3D 镜框与 `Shaders/red_dot_parallax.gdshader` 视差发光准星 |
| 射击与弹孔 | `WeaponResource` / `WeaponSlot` 数据结构、`AmmunitionManager` | `ShootManager` 新增 `SCREEN_CENTER` / `TRUE_OPTIC_MUZZLE` 双射线模式、RPM 射速、无限弹药；用 `BulletDecalPool`（800 发 `MultiMeshInstance3D`）替换逐节点实例化 `Decal` |
| 后坐力与弹道 | 保留 `WeaponResource` 的 `min_spread/max_spread` 与 hitscan 判定 | 新增 `RecoilPattern` / `RecoilPatternTracker` 与 `RecoilMode`：**默认 `FIXED_PATTERN`** 用确定性 pattern 同时驱动 View/Gun Kick 并关闭随机散布；`RANDOM` 为可选，完整保留旧版逐发 RNG 行为 |
| 靶场与调参 UI | 基础地图几何体、`HUD` 帧率与状态文本 | 新增 `BullseyeTargetBoard` 对比靶场与 `GunplayTuningHUD`（`Tab` 面板 + `GunplayPresets` + 顶部角标） |

### 关键防冲突设计：`WeaponBase` 承载腰射偏移
原模板将腰射位置 `pos_val[0]` 直接写在武器模型节点上。本架构在 `WeaponManager.initialize()` 中将所有武器槽位的 `weapon.model.position` 归零，改为由 `WeaponBase.position` 在 `res.pos_val[0]`（腰射）与 `get_ads_target_position(current_weapon)`（开镜）之间插值。这样 `IdleSwayNode`、`GunBobNode`、`GunKickNode` 的旋转枢轴始终位于枪身自身中心，而非偏移 20cm 的相机原点，避免滚转时产生巨大的横向甩动杠杆。

---

## 2. 单帧数据流（Frame Pipeline）

整个系统依赖严格的 `process_priority` 执行序与射击事件流，确保相机、武器层级与视口相机在同一渲染帧内完全对齐、无 1 帧拖影：

```mermaid
flowchart TD
    Input["输入阶段: _unhandled_input + Input 状态"] --> CamHolder["CameraHolder (priority 0)<br/>压枪抵消 consume_manual_input<br/>Yaw/Pitch 旋转 + frame_mouse_input 快照"]
    CamHolder --> ViewKick["CameraRecoilHolder (priority 20)<br/>ViewKick 回正 + SpringDamper3D.step()"]
    ViewKick --> WepMgr["WeaponManager (priority 50)<br/>sync_to_camera() + ADS 插值 + FOV/灵敏度同步<br/>PatternTracker.update() + 开火/清弹孔/判定/弹道模式"]
    WepMgr --> AnimMgr["AnimationManager (priority 55)<br/>锚定 weapon.model 局部零点与朝向"]
    AnimMgr --> IdleSway["IdleSwayController (priority 60)<br/>8字利萨茹 + 完整噪声 * ADS衰减 * 屏息衰减"]
    IdleSway --> GunBob["GunBobController (priority 65)<br/>走跑Bob + 平移Tilt + 鼠标LookSway弹簧"]
    GunBob --> GunKick["GunKickController (priority 70)<br/>pos_spring / rot_spring 视觉后坐力回弹"]
    GunKick --> VCam["ViewportCamera (priority 100)<br/>sync_from_main_camera() 同步位姿与FOV"]
    VCam --> Render["主相机(layer 1) + 视口相机(layer 2) 渲染<br/>Shader 使用最新模型矩阵与相机坐标计算红点视差"]
```

**单发开火时序（`ShootManager.shoot()`）：**
1. 先调用 `get_aim_ray()` 获取当前帧开火瞬间（施加本次后坐力之前）的射线原点与方向，再由 `_apply_spread_to_direction()` 结合 `ads_spread_multiplier` 施加散布锥角：`RANDOM` 用 RNG，`FIXED_PATTERN` 用按 `shot_index` 取样的确定性散布（`pattern_spread_scale`）。随后执行 `hitscan_shot()` 或 `projectile_shot()`。
2. 命中后调用 `WeaponManager.display_bullet_hole()`，向 `BulletDecalPool` 写入带 `active_decal_color` 的实例。
3. 最后调用 `WeaponManager.apply_shot_recoil()`：固定模式下先读取 `recoil_tracker.shot_index` 并 `advance()` 取本发的确定性 `Vector2` step，把 `shot_index / step / fixed_pattern = true` 一并传给 `CameraRecoilHolder.apply_view_kick()` 和 `GunKickController.apply_kick()`；随机模式传 `-1 / Vector2.ZERO / false`，控制器回退到旧版 RNG。等待 `60.0 / profile.fire_rate_rpm` 后进入下一发。

---

## 3. 核心算法拆解

### 3.1 二阶弹簧阻尼求解器（`Scripts/Gunplay/spring_damper_3d.gd`）
`SpringDamper3D` 对 `Vector3` 位置或欧拉角求解二阶线性弹簧阻尼微分方程：

$$\ddot{x} = k \cdot (x_{\text{target}} - x) - c \cdot \dot{x}$$

- `stiffness` ($k$)：刚度，决定回弹速度与固有频率 $\omega_0 = \sqrt{k}$；越大越脆、回弹越快。
- `damping` ($c$)：阻尼，抑制震荡衰减速度；临界阻尼约为 $c_{\text{crit}} = 2\sqrt{k}$（`c < c_crit` 欠阻尼会产生回弹微颤，`c >= c_crit` 无过冲平滑归位）。
- **稳定性保障**：`step(delta)` 先将 `delta` 限制在 `MAX_DELTA = 0.1`，再按 `MAX_SUBSTEP = 1.0 / 240.0` 自动切分多个子步长执行半隐式欧拉积分（先更新 `velocity` 再更新 `value`），当位移与速度均低于 `REST_EPSILON = 0.00001` 时吸附归零，避免低帧率或高刚度下数值爆炸。
- **视觉后坐力注入（`GunKickController.apply_kick()`）**：每发施加 **25% 瞬时位移**（`add_displacement(kick * 0.25)`）+ **与固有频率成正比的速度脉冲**（`add_impulse(kick * sqrt(stiffness) * 2.1)`），保证无论刚度怎么调，单发峰值都能稳定达到配置的 `gun_kickback_z` 与 `gun_pitch_deg`，同时保留弹簧的过冲回弹质感。

### 3.2 View Kick（回正与压枪抵消）vs Gun Kick 解耦与双判定模式
1. **永久爬升与可恢复后坐力分离（`CameraRecoilHolder.apply_view_kick()`）**：
   每发计算总镜头增量后，按 `rec_ratio = view_recovery_ratio`（当 `view_recovery_enabled` 为真时）拆成两部分：
   - **不可恢复部分**（`1.0 - rec_ratio`）：立即叠加到 `CameraHolder` / `MousePitchPivot` 上，同时在 `recoil_spring` 中施加等量负位移 `add_displacement(Vector3(-perm_pitch, -perm_yaw, 0.0))`。世界空间的总视角在开火瞬间 **0 跳变**，随后由弹簧平滑推进到永久抬升位置。
   - **可恢复部分**（`rec_ratio`）：累加到 `recoil_target`，停火经过 `view_recovery_delay` 后以指数速率 `view_recovery_speed` 衰减回 `0.0`。
2. **手动压枪抵消（`consume_manual_input()`）**：
   玩家在镜头上跳期间向下拉鼠标时，优先抵消 `recoil_target.x`（以及反向 `recoil_target.y`）并同步扣除 `recoil_spring.value`，避免玩家手动压枪后、停火时自动回正系统把准星多拉回地面以下（Post-Burst Dip）。
3. **双射线判定模式（`ShootManager.get_aim_ray()`）**：
   - `AimRayMode.SCREEN_CENTER`：始终沿主相机视口正中心 `project_ray_normal(viewport_center)` 发射，子弹只受镜头位置（`ViewKick`）影响，不受枪身自身视觉抖动影响。
   - `AimRayMode.TRUE_OPTIC_MUZZLE`：若装备了红点瞄具，则从相机原点指向 `sight_aim_point.global_position + (-sight_aim_point.global_basis.z) * 100.0` 的远处校准点（未装瞄具则取 `-gun_kick_node.global_basis.z`）。此时 `IdleSway`、`GunBob` 与 `GunKick` 带来的枪口/红点偏移都会真实反映到弹着点上。

### 3.3 光学红点视差 Shader（`Shaders/red_dot_parallax.gdshader`）
镜片网格 `LensMesh` 处于独立视口中，渲染时利用 `ViewportCam` 与 `LensMesh` 的实时变换模拟准直反射光学：
1. **变换到镜片局部空间（`vertex()`）**：
   将主相机/视口相机世界坐标相对镜片原点的偏移，通过 `inverse(mat3(MODEL_MATRIX))` 转到镜片局部坐标系（约定 `-Z` 为瞄具正前方光轴），得到相机（人眼）位置 `v_local_cam` 与片元位置 `v_local_pos`。
2. **计算视线夹角与视差投影（`fragment()`）**：
   - 视线向量 `ray_dir = v_local_pos - v_local_cam`；若 `-ray_dir.z < 0.0001`（从镜片正面逆向看）则隐藏准星。
   - 切空间角偏差：
     ```glsl
     vec2 p = ray_dir.xy / max(-ray_dir.z, 0.0001) + v_local_pos.xy / max(parallax_distance, 0.001);
     ```
     第一项只取决于**人眼与瞄具光轴的夹角**：无论眼睛在镜框后平移还是枪身因 `GunKick` / `GunBob` 发生俯仰偏航，只有光线平行于镜片光轴（或汇聚在前方 `parallax_distance = 100m` 处）的片元才有 `p ≈ (0, 0)`。因此红点看起来就像投射在 100 米外的无穷远目标上，会在镜框内随枪口真实滑动，而不是贴死屏幕中心。
   - 最后通过解析距离场 `r = length(p)` 配合 `fwidth(r)` 抗锯齿绘制中心红点（`dot_radius`）与带缺口外环/刻度线（`ring_radius`），并输出高亮度 `EMISSION` 保证强光下依然醒目。

---

## 4. 双弹道模式：固定弹道（默认）与随机后坐力（可选）

`GunplayProfile.recoil_mode`（`RecoilMode { FIXED_PATTERN, RANDOM }`）是全局开关，**默认 `FIXED_PATTERN`**。按 `V` 或调参台「弹道模式 [V]」按钮切换，`WeaponManager.recoil_mode_changed` 信号同步顶部角标与 HUD 状态行。`GunplayPresets` 的 4 套预设只覆盖手感数值，**不覆盖**该模式；切换预设后模式保持不变。

### 4.1 固定弹道的数据流（视觉完整、弹道确定）

| 环节 | 实现 | 随机源 |
| --- | --- | --- |
| 弹道表 | `RecoilPattern.steps: Array[Vector2]`（默认 30 发，`Resources/Gunplay/ar_fixed_recoil_pattern.tres`）；`get_step(index)` 纯查表，超出表长后从 `loop_start_index`（18）循环尾部 | 无 |
| 连发序号 | `RecoilPatternTracker.advance()` 每发取一步并 `shot_index++`；`WeaponManager._process()` 调用 `update(delta)`，停火超过 `pattern_reset_delay`（0.35s）或切枪时归零 | 无 |
| View Kick | 见下方公式；`view_recovery_ratio` 拆分永久/可恢复部分与 `consume_manual_input()` 压枪抵消均保留 | `DeterministicJitter` 通道 0/1/2 |
| Gun Kick | 见下方公式；双弹簧脉冲、`_clamp_springs()` 上限、Z 后撞全部保留 | `DeterministicJitter` 通道 3/4/5 |
| 散布 | `_apply_spread_to_direction()` 保留完整散布锥，通道 6/7 按 shot index 取样 | `DeterministicJitter` 通道 6/7 |
| 待机晃动 | `IdleSwayController` 保留完整 `FastNoiseLite` 呼吸噪声（`pattern_idle_noise_scale`） | 固定 seed 的时间函数（仅视觉） |
| 判定射线 | `TRUE_OPTIC_MUZZLE` 下由 `compose_static_chain()` 剔除 `IdleSwayNode` / `GunBobNode` 位姿；`SCREEN_CENTER` 照旧 | 玩家输入已被剔除 |

固定模式下同一个 `step`（弹道表）与同一个 `shot_index`（tracker）同时注入镜头、枪身与散布，三者锁步；`step.x` 为垂直抬升倍率，`step.y` 为水平摆动系数，`jN = DeterministicJitter.symmetric(shot_index, N) ∈ [-1, 1)`：

```text
View Kick: pitch = view_pitch_deg * step.x * pattern_pitch_scale + view_pitch_random_deg * j0
           yaw   = view_yaw_bias_deg + view_yaw_random_deg * (step.y * pattern_yaw_scale + 0.35 * j1)
           roll  = view_roll_deg * (0.45 * step.y + 0.75 * j2)
Gun Kick:  pos.x = gun_kick_x_random * j3
           pitch = gun_pitch_deg * (0.65 + 0.35 * step.x) * pattern_pitch_scale
           yaw   = -gun_yaw_random_deg * (0.5 * step.y * pattern_yaw_scale + 0.85 * j4)
           roll  = gun_roll_random_deg * (0.35 * step.y + 0.90 * j5)
Spread:    sx / sy = max_rad * pattern_spread_scale * j6 / j7
```

即 `*_random_deg` / `gun_kick_x_random` 参数的**幅度与随机模式完全相同**，只是数值来源从 `RandomNumberGenerator` 换成按连发序号索引的确定性哈希；预设数值原样复用（「1. 激光无后坐」的极小幅度依旧近似激光）。`step.x` 从 `1.00` 衰减到 `0.09` 限制弹道抬升，但 Gun Kick 视觉爬升带 `0.65` 下限，所以后期枪口依然明显上跳、每发仍在扭动。

### 4.2 随机后坐力（可选）

`RANDOM` 完整保留改造前行为：`CameraRecoilHolder` / `GunKickController` 用 `RandomNumberGenerator` 逐发抽取 pitch / yaw / roll 与 X 位移，`ShootManager` 施加 `min_spread` / `max_spread` 随机散布锥，IdleSway 恢复噪声层；`recoil_tracker` 保持静止。角标显示 `弹道: 随机`。

### 4.3 复现条件与时序

- `shoot()` 先发射线、后注入本发后坐力，因此 pattern 第 N 发的 step 影响的是第 N+1 发及之后的弹着点，**首发永远落在准星上**；弹孔序列与 pattern 序列错开一位，但完全可复现。
- 弹簧积分（`SpringDamper3D` 固定 `1/240s` 子步）、`create_timer(60 / fire_rate_rpm)` 与确定性 jitter 都不依赖时间/帧相位；默认 `pattern_ballistics_decoupled = true` 已把时间/输入驱动的枪身晃动从射线链中剔除，**静止瞄准即可逐发重合，不再需要屏息**。关掉解耦后仍需 ADS 屏息（`LShift`）或按 `B` 切到 `SCREEN_CENTER`。
- 回归自测：`--headless --path . --script res://Tests/recoil_mode_selftest.gd`（16 项：默认模式、pattern 循环、tracker、确定性 jitter、View/Gun Kick 确定性与逐发丰富度、静态链、随机模式）与 `--headless --path . --script res://Tests/recoil_ballistics_integration.gd`（真实场景解耦）。

### 4.4 完整 gun play：确定性 jitter 与弹道 / 视觉解耦

早期固定弹道为了确定性把视觉层削平（关噪声、关散布、roll 归零、后期枪口不上跳），观感明显弱于随机模式。当前实现把「随机」换成「确定性序列」而不是「关闭」：

- `Scripts/Gunplay/deterministic_jitter.gd` 是无状态 31 位整数混合哈希，`symmetric(shot_index, channel)` 对同一发 / 同一通道永远返回相同值，与帧率、时间、`randomize()` 无关。通道 0-2 归 View Kick、3-5 归 Gun Kick、6-7 归散布；`pattern_visual_jitter` / `pattern_spread_scale` 可分别缩放视觉抖动与散布幅度。
- 解耦发生在射线层：`ShootManager._get_ballistics_optic_transform()` 调用 `compose_static_chain(sight_aim_point, weapon_manager, [idle_sway_node, gun_bob_node])`，沿局部变换链把这两个节点替换为 `Transform3D.IDENTITY`，再乘 `weapon_manager.global_transform`（相机空间）。`GunKickNode` 保留在链中，因为它的运动完全由 shot index 决定。若 `sight_aim_point` 不在 `WeaponManager` 子树中，回退到 `global_transform`。
- 结果：屏幕上的呼吸晃动、Bob、LookSway、每发扭动、散布弹孔与随机模式同等丰富；射线只受玩家瞄准、ADS、确定性 View Kick 与确定性 Gun Kick 影响，因此静止瞄准时逐发弹孔严格复现。`pattern_ballistics_decoupled = false` 可回到「视觉晃动真实影响弹着点」的旧物理。
- `Tests/recoil_ballistics_integration.gd` 在真实主场景上验证：解耦开启时连续数帧的弹道射线不随 IdleSway 漂移，关闭后射线随晃动变化。
