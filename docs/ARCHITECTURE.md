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
    ViewKick --> WepMgr["WeaponManager (priority 50)<br/>sync_to_camera() + ADS 插值 + FOV/灵敏度同步<br/>处理开火/满弹/清弹孔/判定切换"]
    WepMgr --> AnimMgr["AnimationManager (priority 55)<br/>锚定 weapon.model 局部零点与朝向"]
    AnimMgr --> IdleSway["IdleSwayController (priority 60)<br/>8字利萨茹 + 噪声 * ADS衰减 * 屏息衰减"]
    IdleSway --> GunBob["GunBobController (priority 65)<br/>走跑Bob + 平移Tilt + 鼠标LookSway弹簧"]
    GunBob --> GunKick["GunKickController (priority 70)<br/>pos_spring / rot_spring 视觉后坐力回弹"]
    GunKick --> VCam["ViewportCamera (priority 100)<br/>sync_from_main_camera() 同步位姿与FOV"]
    VCam --> Render["主相机(layer 1) + 视口相机(layer 2) 渲染<br/>Shader 使用最新模型矩阵与相机坐标计算红点视差"]
```

**单发开火时序（`ShootManager.shoot()`）：**
1. 先调用 `get_aim_ray()` 获取当前帧开火瞬间（施加本次后坐力之前）的射线原点与方向，结合 `ads_spread_multiplier` 施加散布锥角，执行 `hitscan_shot()` 或 `projectile_shot()`。
2. 命中后调用 `WeaponManager.display_bullet_hole()`，向 `BulletDecalPool` 写入带 `active_decal_color` 的实例。
3. 最后调用 `WeaponManager.apply_shot_recoil()`，同时向 `CameraRecoilHolder.apply_view_kick()` 与 `GunKickController.apply_kick()` 注入本发脉冲，等待 `60.0 / profile.fire_rate_rpm` 后进入下一发。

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
