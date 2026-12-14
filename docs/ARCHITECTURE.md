# 系统架构与核心原理（ARCHITECTURE）

本文档说明 **FPS Recoil Lab** 的改造边界、单帧数据流时序、核心算法（弹簧阻尼、解耦后坐力、射线判定、红点视差 Shader），以及 MW3 模块化武器装配与实弹对比打靶的实现架构。所有符号名与代码保持严格一致。

> 产品定位与范围红线请先参阅 `docs/PRODUCT_SPEC.md`。

## 1. 改造边界：原模板保留 vs 实验室新增 / 重构模块

| 子系统 | 原模板保留部分（`addons/JehenoSimpleFPSWeaponSystem/`） | 实验室新增 / 重构部分（根目录为主） |
| --- | --- | --- |
| 角色移动与状态机 | `PlayerCharacter` 移动/重力/跳跃、`StateMachine` 框架（`IdleState` / `WalkState` / `RunState` / `CrouchState`） | 接入 `is_aiming_ads()`：ADS 时禁止进入 `RunState`，让 `Left Shift` 专用于屏息；蹲伏改绑 `Ctrl` |
| 相机与视角 | `CameraHolder` 鼠标输入、Z 键缩放与状态 FOV | 拆出 `MousePitchPivot`；增加 `ads_alpha` 光学放大与灵敏度缩放；关闭旧版 `enable_headbob` / `enable_forward_tilt` / `enable_side_tilt` |
| 镜头后坐力 | 保留节点名 `CameraRecoilHolder`（`%CameraRecoilHolder`） | 重写为弹簧驱动的 `ViewKickPivot`：支持腰射/ADS 倍率、延迟自动回正、`view_recovery_ratio` 与压枪抵消 |
| 武器挂载与防穿墙 | `SubViewportContainer` + `SubViewport` + `ViewportCam`（`cull_mask=2`） | `WeaponManager` 同步主相机位姿，`WeaponBase` 承载腰射到 ADS 插值，`ViewportCam` 帧末同步 `global_transform` / `fov` / `v_offset` |
| 模块化武器与配件 | 保留旧模板 `AssaultRifle` 等 5 把对照武器槽位 | 新增 `Assets/MW3` 子模块、`Scenes/Weapons/jak_headhunter_carbine.tscn`（默认主武器 `id=6`）与 3 个必装配件场景，通过 `ViewmodelLayerSetup` 递归设置 `layers=2`、`cast_shadow=0` |
| 程序化武器运动 | 保留 `AnimationPlayer` 播放装备/收枪/换弹动画 | 剥离 `AnimationManager` 旧版 sway/bob/tilt；拆分为 `IdleSwayController`、`GunBobController`、`GunKickController`；启用 `gun_kick_enabled` 时跳过旧 `ShootAnim*` |
| 光学瞄具 | — | `Shaders/red_dot_parallax.gdshader` 100m 视差发光准星，供 `JakGlasslessOptic`（青色无框）与 `RedDotOptic`（旧步枪红点）共用 |
| 射击与弹孔 | `WeaponResource` / `WeaponSlot` 数据结构、`AmmunitionManager` | `ShootManager` 新增 `SCREEN_CENTER` / `TRUE_OPTIC_MUZZLE` 双射线、RPM 射速、无限弹药与静态武器链解耦；用 `BulletDecalPool`（800 发 `MultiMeshInstance3D`）替换逐节点 `Decal` |
| 后坐力与弹道 | 保留 `WeaponResource` 的 `min_spread/max_spread` 与 hitscan 判定 | 新增 `RecoilPattern` / `RecoilPatternTracker` / `DeterministicJitter` 与 `RecoilMode`：默认 `FIXED_PATTERN` 确定性锁步，可选 `RANDOM` 保留旧版逐发 RNG |
| 靶场与对比实验台 | 基础地图几何体、默认隐藏的 `ShootingRange` 与 `HUD` 底层运动面板 | 新增 `RangeManager`（默认 `BULLSEYE_CLEAN` 隔离碰撞）、`BullseyeTargetBoard`、`LiveRecoilTester`（实弹对比）、`RecoilTargetSimulator`（快速模拟）、`RecoilCompareCanvas`（2D 米制画布）与 `GunplayTuningHUD` |

### 关键防冲突设计：`WeaponBase` 承载腰射偏移
原模板将腰射位置 `pos_val[0]` 直接写在武器模型节点上。本架构在 `WeaponManager.initialize()` 中将所有武器槽位的 `weapon.model.position` 归零，改为由 `WeaponBase.position` 在 `res.pos_val[0]`（腰射）与 `get_ads_target_position(current_weapon)`（开镜）之间插值。这样 `IdleSwayNode`、`GunBobNode`、`GunKickNode` 的旋转枢轴始终位于枪身自身中心，而非偏移 20cm 的相机原点，避免滚转时产生巨大的横向甩动杠杆。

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
2. 命中后调用 `WeaponManager.display_bullet_hole()`，向 `BulletDecalPool` 写入带 `active_decal_color` 的实例；若处于 `LiveRecoilTester` 实弹测试中，同时记录物理落点。
3. 最后调用 `WeaponManager.apply_shot_recoil()`：固定模式下先读取 `recoil_tracker.shot_index` 并 `advance()` 取本发的确定性 `Vector2` step，把 `shot_index / step / fixed_pattern = true` 一并传给 `CameraRecoilHolder.apply_view_kick()` 和 `GunKickController.apply_kick()`；随机模式传 `-1 / Vector2.ZERO / false`。等待 `60.0 / profile.fire_rate_rpm` 后进入下一发。

## 3. 核心算法拆解

### 3.1 二阶弹簧阻尼求解器（`Scripts/Gunplay/spring_damper_3d.gd`）
`SpringDamper3D` 对 `Vector3` 位置或欧拉角求解二阶线性弹簧阻尼微分方程：

$$\ddot{x} = k \cdot (x_{\text{target}} - x) - c \cdot \dot{x}$$

- `stiffness` ($k$)：刚度，决定回弹速度与固有频率 $\omega_0 = \sqrt{k}$；越大越脆、回弹越快。
- `damping` ($c$)：阻尼，抑制震荡衰减速度；临界阻尼约为 $c_{\text{crit}} = 2\sqrt{k}$（`c < c_crit` 欠阻尼产生微颤，`c >= c_crit` 无过冲平滑归位）。
- **稳定性保障**：`step(delta)` 先将 `delta` 限制在 `MAX_DELTA = 0.1`，再按 `MAX_SUBSTEP = 1.0 / 240.0` 自动切分子步长执行半隐式欧拉积分，当位移与速度均低于 `REST_EPSILON = 0.00001` 时吸附归零。
- **视觉后坐力注入（`GunKickController.apply_kick()`）**：每发施加 **25% 瞬时位移**（`add_displacement(kick * 0.25)`）+ **与固有频率成正比的速度脉冲**（`add_impulse(kick * sqrt(stiffness) * 2.1)`），保证不同刚度下单发峰值稳定达到配置的 `gun_kickback_z` 与 `gun_pitch_deg`，并结合 `ads_eye_distance` 动态限制 ADS 最大后撞深度，防近裁剪面穿模。

### 3.2 View Kick（回正与压枪抵消）vs Gun Kick 解耦与双判定模式
1. **永久爬升与可恢复后坐力分离（`CameraRecoilHolder.apply_view_kick()`）**：
   每发计算总镜头增量后，按 `rec_ratio = view_recovery_ratio`（当 `view_recovery_enabled` 为真时）拆分为：
   - **不可恢复部分**（`1.0 - rec_ratio`）：立即叠加到 `CameraHolder` / `MousePitchPivot`，同时在 `recoil_spring` 中注入等量负位移 `add_displacement(Vector3(-perm_pitch, -perm_yaw, 0.0))`，开火瞬间视角 0 跳变，随后由弹簧平滑推进到永久抬升位置。
   - **可恢复部分**（`rec_ratio`）：累加到 `recoil_target`，停火经过 `view_recovery_delay` 后以指数速率 `view_recovery_speed` 衰减回 `0.0`。
2. **手动压枪抵消（`consume_manual_input()`）**：
   镜头上跳期间下拉鼠标时，优先抵消 `recoil_target.x`（以及反向 `recoil_target.y`）并同步扣除 `recoil_spring.value`，避免停火后自动回正过度下拉（Post-Burst Dip）。
3. **双射线判定模式（`ShootManager.get_aim_ray()`）**：
   - `AimRayMode.SCREEN_CENTER`：始终沿主相机视口中心 `project_ray_normal(viewport_center)` 发射，落点仅受镜头（`ViewKick`）影响。
   - `AimRayMode.TRUE_OPTIC_MUZZLE`：若装备光学瞄具，则从相机原点指向 `sight_aim_point.global_position + (-sight_aim_point.global_basis.z) * 100.0` 的远处校准点（未装瞄具则取 `-gun_kick_node.global_basis.z`）。

### 3.3 光学红点视差 Shader（`Shaders/red_dot_parallax.gdshader`）
镜片网格 `LensMesh` 在独立视口渲染，利用 `ViewportCam` 与 `LensMesh` 实时变换模拟准直反射光学：
1. `vertex()` 将相机世界坐标相对镜片原点的偏移通过 `inverse(mat3(MODEL_MATRIX))` 转至镜片局部空间（`-Z` 为光轴前方），得到 `v_local_cam` 与 `v_local_pos`。
2. `fragment()` 计算视线向量 `ray_dir = v_local_pos - v_local_cam`（`-ray_dir.z < 0.0001` 时隐藏准星），再求切空间角偏差：
   ```glsl
   vec2 p = ray_dir.xy / max(-ray_dir.z, 0.0001) + v_local_pos.xy / max(parallax_distance, 0.001);
   ```
   第一项仅取决于人眼与光轴夹角，使准星表现为投射于前方 `parallax_distance = 100m` 处的虚像，在镜框内随枪身 `GunKick` / `GunBob` 真实滑动。
3. 使用解析距离场 `r = length(p)` 与 `fwidth(r)` 抗锯齿绘制中心点（`dot_radius`）与可选外环（`show_outer_ring`，如 `JakGlasslessOptic` 关闭外环并采用青色光点），通过高亮度 `EMISSION` 保持强光可见度。

## 4. 双弹道模式：固定弹道（默认）与随机后坐力（可选）

`GunplayProfile.recoil_mode`（`RecoilMode { FIXED_PATTERN, RANDOM }`）是全局开关，**默认 `FIXED_PATTERN`**。按 `V` 或调参台按钮切换，`WeaponManager.recoil_mode_changed` 信号同步顶部角标与 HUD。`GunplayPresets` 的 **3 套预设**（`1. MW2019 均衡` / `2. MWII 强视觉` / `3. 重型高后坐`）只覆盖手感数值，**不覆盖**该模式。

### 4.1 固定弹道的数据流（视觉完整、弹道确定）

| 环节 | 实现 | 随机源 |
| --- | --- | --- |
| 弹道表 | `RecoilPattern.steps: Array[Vector2]`（默认 30 发，`Resources/Gunplay/ar_fixed_recoil_pattern.tres`）；超出表长后从 `loop_start_index`（18）循环尾部 | 无 |
| 连发序号 | `RecoilPatternTracker.advance()` 每发推进 `shot_index`；停火超过 `pattern_reset_delay`（0.35s）或切枪归零 | 无 |
| View Kick | 见下方公式；`view_recovery_ratio` 拆分与 `consume_manual_input()` 均保留 | `DeterministicJitter` 通道 0/1/2 |
| Gun Kick | 见下方公式；双弹簧脉冲、`_clamp_springs()` 上限、Z 后撞全部保留 | `DeterministicJitter` 通道 3/4/5 |
| 散布 | `_apply_spread_to_direction()` 保留散布锥，按 `shot_index` 取样 | `DeterministicJitter` 通道 6/7 |
| 待机晃动 | `IdleSwayController` 保留完整 `FastNoiseLite` 呼吸噪声（`pattern_idle_noise_scale`） | 固定 seed 时间函数（仅视觉） |
| 判定射线 | `TRUE_OPTIC_MUZZLE` 下由 `compose_static_chain()` 剔除 `IdleSwayNode` / `GunBobNode` 位姿 | 仅受玩家瞄准与确定性 Kick 影响 |

固定模式下同一个 `step` 与 `shot_index` 锁步驱动镜头、枪身与散布（`jN = DeterministicJitter.symmetric(shot_index, N) ∈ [-1, 1)`）：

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

- `ShootManager._get_ballistics_optic_transform()` 调用 `compose_static_chain(sight_aim_point, weapon_manager, [idle_sway_node, gun_bob_node])`，将这两个节点的局部变换替换为 `Transform3D.IDENTITY` 后再乘以 `weapon_manager.global_transform`，保留 `GunKickNode`。因此默认解耦开启时，画面呼吸与摆动完整保留，而静止连射弹孔逐发严格复现。
- `shoot()` 先发射线再注入后坐力，因此**首发永远落在准星中心**，第 N 发 step 影响第 N+1 发及之后的落点。

### 4.2 随机后坐力（可选）
`RANDOM` 保留逐发 `RandomNumberGenerator` 抽取 pitch / yaw / roll、X 位移与随机散布锥；`recoil_tracker` 保持静止。

## 5. MW3 模块化武器装配与 ViewModel 渲染隔离

- **子模块资产**：`Assets/MW3`（Git Submodule：`mw3-weapon-assets.git`）存放标准米制 `.glb` 枪身与配件模型。
- **主武器场景**：`Scenes/Weapons/jak_headhunter_carbine.tscn` 组装 `GunBody` 与 3 个固定挂载点（`TopRailMount` → `jak_glassless_optic.tscn`、`UnderbarrelMount` → `paracord_grip.tscn`、`MuzzleMount` → `quartermaster_suppressor.tscn`），并通过 `Resources/Weapons/jak_headhunter_weapon_resource.tres`（`weapon_id = 6`）设为 `WeaponManager.start_weapons` 首位默认武器。
- **渲染层不变量**：`Scripts/Weapons/viewmodel_layer_setup.gd`（`ViewmodelLayerSetup`）挂在武器与配件根节点上，`_ready()` 时递归遍历包括 `.glb` 导入子网格在内的所有 `MeshInstance3D`，强制设置 `layers = 2` 与 `cast_shadow = SHADOW_CASTING_SETTING_OFF`，确保独立视口无穿墙、无投影伪影。

## 6. 实验靶场管理与双模式对比打靶架构

- **场地模块隔离（`Scripts/Range/range_manager.gd`）**：注册于 `range_manager` 组，管理 `BULLSEYE_CLEAN`（默认）、`DUMMY_RANGE`、`COMBINED` 三种模式。被隐藏的模块不仅设置 `visible = false`，还会递归设为 `PROCESS_MODE_DISABLED` 并清零 `CollisionObject3D` 的 `collision_layer` / `collision_mask`，杜绝不可见碰撞体拦截射线。同时负责按测试距离动态放置/回收 `LiveTestTargetBoard`。
- **实弹对比测试（`Scripts/Gunplay/live_recoil_tester.gd`）**：左侧「后坐力对比打靶」面板的默认执行后端。通过 `WeaponManager` 的 `auto_fire_override` / `auto_ads_override` / `auto_test_lock_manual_input` 接口，将玩家平滑对齐到中轴测试位与指定距离靶板，走真实 `ShootManager` 连射管线采集每发物理落点，停火回正后将结果字典交给 UI。
- **快速数学模拟（`Scripts/Gunplay/recoil_target_simulator.gd`）**：无状态备选模拟器，按固定 `1/120s` 步长复现 `CameraRecoilHolder` + `GunKickController` + `ShootManager` 的虚拟落点，并提供近两次打靶的组高、组宽与逐发均偏计算。
- **2D 米制重叠画布（`Scripts/UI/recoil_compare_canvas.gd`）**：将实弹或模拟结果映射到统一米制比例尺网格，支持近两次结果重叠、单次切换、连发折线与逐发差异连线。

## 7. 自动化验证矩阵

每次改动后须确保以下 4 套无头测试全部以退出码 `0` 通过：
1. `Tests/recoil_mode_selftest.gd`（16 项断言）：默认模式、`.tres` 与内置表一致、pattern 循环、tracker、确定性 jitter、View/Gun Kick 确定性与丰富度、静态链、随机模式。
2. `Tests/recoil_ballistics_integration.gd`（2 项检查）：真实主场景下 `pattern_ballistics_decoupled` 开/关时的射线稳定性验证。
3. `Tests/mw3_weapon_integration.gd`（16 项断言）：默认 `JAK Headhunter` 装配、3 个配件挂载、无框青色视差镜片、`layers=2` 与无阴影不变量、旧 `AssaultRifle` 兼容性。
4. `Tests/range_and_ui_integration.gd`（24 项断言）：默认简洁标靶模式、假人碰撞隔离切换、`ads_eye_distance = 0.105m`、Debug HUD 与 `GunplayTuningHUD` 状态同步。
