# 系统架构与核心原理（ARCHITECTURE）

本文档说明 **FPS Recoil Lab** 的改造边界、单帧数据流时序、sym.gg 6 维物理算法与双层外围倍率模型（镜头/枪跳/FAS/待机晃动/纯视觉隔离）、红点视差 Shader、MW3 模块化武器装配，以及 10 模块 5 标签页实验台 UI 与实弹/模拟对比架构。所有符号名与代码保持严格一致。

> 产品定位与范围红线请先参阅 `docs/PRODUCT_SPEC.md`；Phase 1–4 原始重构规格见 `docs/RECOIL_LAB_REDESIGN_PLAN.md`。

## 1. 改造边界：原模板保留 vs 实验室新增 / 重构模块

| 子系统 | 原模板保留部分（`addons/JehenoSimpleFPSWeaponSystem/`） | 实验室新增 / 重构部分（根目录为主） |
| --- | --- | --- |
| 角色移动与状态机 | `PlayerCharacter` 移动/重力/跳跃、`StateMachine` 框架（`IdleState` / `WalkState` / `RunState` / `CrouchState`） | 接入 `is_aiming_ads()`：ADS 时禁止进入 `RunState`，让 `Left Shift` 专用于屏息；蹲伏改绑 `Ctrl` |
| 相机与视角 | `CameraHolder` 鼠标输入、Z 键缩放与状态 FOV | 拆出 `MousePitchPivot`；增加 `ads_alpha` 光学放大与灵敏度缩放；关闭旧版 `enable_headbob` / `enable_forward_tilt` / `enable_side_tilt` |
| 镜头后坐力 | 保留节点名 `CameraRecoilHolder`（`%CameraRecoilHolder`） | 升级为支持外围倍率合成、IRM/SRM、帧率无关延迟回正、`view_recovery_ratio` 与压枪抵消的 `ViewKickPivot`，并将 Roll 隔离为纯视觉（提供 `get_ballistics_camera_transform()`） |
| 武器挂载与防穿墙 | `SubViewportContainer` + `SubViewport` + `ViewportCam`（`cull_mask=2`） | `WeaponManager` 同步主相机位姿，`WeaponBase` 承载腰射到 ADS 插值，`ViewportCam` 帧末同步 `global_transform` / `fov` / `v_offset` |
| 模块化武器与配件 | 仅绑定 `AssaultRifle`（`id=2`）作对照武器，其余 4 个模板武器节点静默保留防动画轨报错 | 新增 `Assets/MW3` 子模块、`Scenes/Weapons/jak_headhunter_carbine.tscn`（默认主武器 `id=6`）与 3 个必装配件场景，通过 `ViewmodelLayerSetup` 递归设置 `layers=2`、`cast_shadow=0` |
| 程序化武器运动 | 保留 `AnimationPlayer` 播放装备/收枪/换弹动画 | 剥离 `AnimationManager` 旧版 sway/bob/tilt；拆分为 `IdleSwayController`（8 字 + Idle Jitter + `reset_phase()`）、`GunBobController`、`GunKickController`（物理拆出弹道 Pitch/Yaw+FAS 与纯视觉 Z/Roll） |
| 光学瞄具 | — | `Shaders/red_dot_parallax.gdshader` 100m 视差发光准星，供 `JakGlasslessOptic`（青色无框）与 `RedDotOptic`（旧步枪红点）共用 |
| 射击与弹孔 | `WeaponResource` / `WeaponSlot` 数据结构、`AmmunitionManager` | `ShootManager` 落地 ADS True POA（完整含 `IdleSway`+`GunBob`+`GunKick.get_aim_only_transform()`）与腰射忽略 `Gun Kick`；保留 `SCREEN_CENTER [B]` 对照模式；用 `BulletDecalPool`（800 发 `MultiMeshInstance3D`）替换逐节点 `Decal` |
| 后坐力与随机源 | 保留 `WeaponResource` 的 `min_spread/max_spread` 与 hitscan 判定 | `GunplayProfile` 落地双层模型（枪械基准值 × `outer_*_mult` 外围倍率）、`LabRngMode { DETERMINISTIC_SEED, LIVE_RNG }` 与 `lab_seed`，配合 `RecoilPattern`、`RecoilPatternTracker`、`DeterministicJitter` 与 `GunplayPresets`（4 套 COD 教学预设） |
| 靶场与模块化实验 UI | 基础地图几何体、默认隐藏的 `ShootingRange` 与 `HUD` 底层运动面板 | `RangeManager`（默认 `BULLSEYE_CLEAN` 隔离碰撞 + 自适应高度 `LiveTestTargetBoard`）、`LiveRecoilTester`（单梭 + 3 梭包络）、`RecoilTargetSimulator`（1:1 物理镜像）、`RecoilCompareCanvas` 与 10 模块 5 标签页 `RecoilLabHUD`（全员 `<= 350` 行、视口防溢出、每滑块一键复原） |

### 关键防冲突设计：`WeaponBase` 承载腰射偏移
原模板将腰射位置 `pos_val[0]` 直接写在武器模型节点上。本架构在 `WeaponManager.initialize()` 中将所有武器槽位的 `weapon.model.position` 归零，改为由 `WeaponBase.position` 在 `res.pos_val[0]`（腰射）与 `get_ads_target_position(current_weapon)`（开镜）之间插值。这样 `IdleSwayNode`、`GunBobNode`、`GunKickNode` 的旋转枢轴始终位于枪身自身中心，而非偏移 20cm 的相机原点，避免滚转时产生巨大的横向甩动杠杆。

## 2. 单帧数据流（Frame Pipeline）

整个系统依赖严格的 `process_priority` 执行序与射击事件流，确保相机、武器层级与视口相机在同一渲染帧内完全对齐、无 1 帧拖影：

```mermaid
flowchart TD
    Input["输入阶段: _unhandled_input + Input 状态"] --> CamHolder["CameraHolder (priority 0)<br/>压枪抵消 consume_manual_input<br/>Yaw/Pitch 旋转 + frame_mouse_input 快照"]
    CamHolder --> ViewKick["CameraRecoilHolder (priority 20)<br/>get_effective_view_* + IRM/SRM 回正 + SpringDamper3D<br/>Roll 隔离于 get_ballistics_camera_transform()"]
    ViewKick --> WepMgr["WeaponManager (priority 50)<br/>sync_to_camera() + ADS 插值 + FOV/灵敏度同步<br/>PatternTracker.update() + 4预设/last_preset_index/随机源"]
    WepMgr --> AnimMgr["AnimationManager (priority 55)<br/>锚定 weapon.model 局部零点与朝向"]
    AnimMgr --> IdleSway["IdleSwayController (priority 60)<br/>get_effective_idle_sway_scale + 8字利萨茹 + Idle Jitter<br/>支持 reset_phase(seed) 与 LShift 屏息"]
    IdleSway --> GunBob["GunBobController (priority 65)<br/>走跑Bob + 平移Tilt + 鼠标LookSway弹簧"]
    GunBob --> GunKick["GunKickController (priority 70)<br/>get_effective_gun_kick/fas/visual<br/>弹道状态(aim_spring Pitch/Yaw+FAS) + 纯视觉(visual Z/Roll)"]
    GunKick --> VCam["ViewportCamera (priority 100)<br/>sync_from_main_camera() 同步位姿与FOV"]
    VCam --> Render["主相机(layer 1) + 视口相机(layer 2) 渲染<br/>Shader 使用最新模型矩阵与相机坐标计算红点视差"]
```

**单发开火时序（`ShootManager.shoot()`）：**
1. 先调用 `get_aim_ray()` 获取开火瞬间（施加本次后坐力之前）的射线原点与方向：
   - **ADS（`TRUE_OPTIC_MUZZLE`）**：从主相机位置出发，使用 `CameraRecoilHolder.get_ballistics_camera_transform()`（剔除纯视觉 Roll）+ 完整的 `WeaponBase` → `IdleSwayNode` → `GunBobNode` → `GunKickNode.get_aim_only_transform()`（仅含弹道 Pitch/Yaw 与 FAS，剔除 Z/X/Y 后撞与 Roll 滚转）计算真实红点瞄向，确保 **True Point of Aim** 与 **Visual Recoil 0.000m 弹道渗漏**同时成立。
   - **腰射（`ads_alpha == 0`）**：沿用主相机弹道朝向（仅受 `Viewkick` 影响，严格忽略 `Gun Kick`，对齐 sym.gg 机制），ADS 过渡区间线性插值。
   - **`SCREEN_CENTER` 对照模式（按 `B` 切换）**：直接沿主相机视口中心发射，用于教学对比。
2. `_apply_spread_to_direction()` 按 `ads_spread_multiplier`（ADS 默认 `0.0`，严格 True POA 无隐藏散布锥；腰射保留基础散布锥）与 `shot_index > 0` 的 `Firing Aim Stability`（首发 `shot_index == 0` 稳态指哪打哪，配合 `IdleSwayController` `t=0` 零起振），按当前随机源施加散布，并由 `WeaponManager._process()` 以 `1/120s` 子帧锁步驱动冷却与回正，执行 `hitscan_shot()` 或 `projectile_shot()`。
3. 命中后写入 `BulletDecalPool`（单 `MultiMeshInstance3D` 800 发分色弹孔池），若 `LiveRecoilTester` 正在运行则同步记录物理靶面落点。
4. 最后调用 `WeaponManager.apply_shot_recoil()` 推进 `RecoilPatternTracker` 并驱动 `CameraRecoilHolder.apply_view_kick()` 与 `GunKickController.apply_kick()`。

## 3. 核心物理与算法拆解

### 3.1 二阶弹簧阻尼求解器（`Scripts/Gunplay/spring_damper_3d.gd`）
`SpringDamper3D` 对 `Vector3` 求解二阶线性弹簧阻尼微分方程 $\ddot{x} = k(x_{\text{target}} - x) - c\dot{x}$，通过 `MAX_DELTA = 0.1` 与亚步长 `MAX_SUBSTEP = 1.0 / 240.0` 半隐式欧拉积分保证不同帧率下稳定无发散。

### 3.2 双层外围倍率模型与 sym.gg 6 维物理隔离
`GunplayProfile` 将枪械固有基准参数与实验台外围倍率解耦，所有物理求解器与 `RecoilTargetSimulator` 统一调用 `get_effective_*()` 合成方法（$\text{生效值} = \text{基准值} \times \text{outer\_*\_mult}$）：

- **外围倍率层（默认全为 `1.0` = `100%`，量程 `0% ~ 250%`）**：
  - `outer_vertical_mult` → 缩放 `view_pitch_deg` 与 `view_pitch_random_deg`
  - `outer_horizontal_mult` → 缩放 `view_yaw_random_deg` 与 `view_yaw_bias_deg`
  - `outer_gun_kick_mult` → 缩放 `gun_kick_pitch_deg` 与 `gun_kick_yaw_deg`
  - `outer_fas_mult` → 缩放 `get_firing_aim_deviation_deg()`（`0%` = 0 随机偏离，`100%` = 枪械基准偏离，越高越抖）
  - `outer_idle_sway_mult` → 缩放 `idle_sway_scale`
  - `outer_visual_mult` → 缩放 `visual_recoil_scale`
- **`Solo` / `Mute` 与预设联动**：`Solo` / `Mute` 仅操作 `outer_*_mult`，不改动基准字段；切换预设 `1–4` 或点顶部 `重置` 会恢复 `last_preset_index` 的基准与物理值并将全部 6 个 `outer_*_mult` 复位为 `1.0`；当手动调节又完整还原回 `last_preset_index` + 全部 `100%` 外围倍率时，`WeaponManager.refresh_preset_custom_state()` 自动切回原预设徽章。

各通道物理机制：
1. **镜头后坐力（`CameraRecoilHolder`）**：
   - 支持 **IRM（Initial Recoil Multiplier，前 `irm_shots` 发）** 与 **SRM（Sustained Recoil Multiplier，第 `srm_start_shot` 发起）** 连射阶段倍率。
   - 按 `view_recovery_ratio` 拆分永久爬升与可恢复 `recoil_target`，采用帧率无关的延迟回正边界（`_time_since_shot` 超过 `view_recovery_delay` 后的剩余 `dt` 才执行指数衰减），并在下拉压枪时通过 `consume_manual_input()` 抵消 `recoil_target` 避免 Post-Burst Dip。
   - 镜头滚转 `view_roll_deg` 乘以 `get_effective_visual_recoil_scale()` 仅作用于视觉渲染姿态，不进入 `get_ballistics_camera_transform()`。
2. **枪身跳动与开火瞄准稳定性（`GunKickController`）**：
   - **弹道通道（`aim_target` / `aim_spring`）**：每发按 `get_effective_gun_kick_pitch_deg()`、`get_effective_gun_kick_yaw_deg()`（乘 IRM/SRM）与 `get_firing_aim_deviation_deg()`（`firing_aim_max_dev_deg * (1.0 - firing_aim_stability) * outer_fas_mult`）累加枪口相对屏幕中心的偏离目标，停火超过 `gun_centering_delay` 后按 `gun_centering_speed` 帧率无关地回正，并限幅于 `gun_max_pitch_deg` / `gun_max_yaw_deg`。
   - **纯视觉通道（`visual_pos_spring` / `visual_roll_spring`）**：Z 轴后撞、微弱 X/Y 震动与 Roll 滚转统一乘以 `get_effective_visual_recoil_scale()`；`get_aim_only_transform()` 严格剥离纯视觉通道，保证将 `Visual Recoil` 从 `0%` 拉至 `200%` 时 15m 弹着点误差严格为 `0.000000m`。
3. **待机晃动与高频抖动（`IdleSwayController`）**：
   - 在 8 字利萨茹 + `FastNoiseLite` 呼吸漂移基础上叠加高频 `Idle Jitter`，随 `get_effective_idle_sway_scale()`、`ads_alpha` 与 `LShift` 屏息缩放；提供 `reset_phase(seed)` 在每梭测试起点复位呼吸相位。
4. **双随机源复现机制（`LabRngMode`）**：
   - `DETERMINISTIC_SEED`（默认，`lab_seed = 1337`）：全 6 维真实物理耦合照常生效，各通道由 `DeterministicJitter.symmetric(shot_index, channel, lab_seed)` 驱动，`WeaponManager.reset_burst_state()` 一键复位 `Viewkick`、`GunKick`、`RecoilPatternTracker` 与 `IdleSway` 相位，确保 30 发复现误差 `< 0.001m`。
   - `LIVE_RNG`（按 `V` 切换）：全通道使用真实 RNG，可触发 3 梭包络测试观测真实随机散布带宽。

### 3.3 光学红点视差 Shader（`Shaders/red_dot_parallax.gdshader`）
镜片 `LensMesh` 在 `layers = 2` 独立视口中计算切空间视线角偏差 `p = ray_dir.xy / max(-ray_dir.z, 0.0001) + v_local_pos.xy / max(parallax_distance, 0.001)`，将发光准星投射至前方 `100m` 虚像平面。当 `GunKick` 或 `IdleSway` 旋转枪身时，红点在镜框内的位移与 ADS True POA 弹道严格一致。

## 4. 模块化 UI 架构（11 模块 5 标签页 + 视口自适应防溢出，全员 `<= 350` 行）

旧 1,395 行的单体 `gunplay_tuning_hud.gd` 与旧二级杂烩面板 `recoil_advanced_panel.gd` 均已移除。右侧实验台由 **常驻顶栏 + 5 个短标题分类标签页** 构成，并使用 `GROW_DIRECTION_BEGIN` + `clip_contents = true` + 监听 `get_viewport().size_changed` 动态限宽，杜绝窄屏下向右溢出视口；全部滑块统一配备尾部 `↺` 复原钮与鼠标右键复原。

| 模块脚本 | 类名 | 行数 | 职责 |
| --- | --- | --- | --- |
| `Scripts/UI/recoil_lab_hud.gd` | `RecoilLabHUD` | 341 | 总协调器：2 行极简右上状态条、`Tab`/`Esc`/`1-4` 热键、视口响应防溢出双停靠布局、常驻顶栏 + 5 标签装配、中英切换广播与 `LiveRecoilTester` 调度 |
| `Scripts/UI/recoil_lab_topbar.gd` | `RecoilLabTopbar` | 129 | 顶部常驻控制栏：`WeaponSwitcherRow`（仅 2 把武器并排）、4 预设 + `重置` 钮、随机源切换 |
| `Scripts/UI/recoil_core_panel.gd` | `RecoilCorePanel` | 342 | 标签页 1「外围调校 / Outer」：6 维 `0%~250%` 外围倍率滑块（`100%` 基准，旁显生效值）、纯外围 `Solo`/`Mute` 状态机、逐行 `↺`/右键复原与「全归100%」 |
| `Scripts/UI/recoil_values_panel.gd` | `RecoilValuesPanel` | 139 | 标签页 2「后坐力值 / Values」：12 项枪械实际后坐力基准值滑块（含 `Firing Aim Stability`、`Idle Sway`、`Visual Recoil` 基准），逐项复原至当前预设基准 |
| `Scripts/UI/recoil_physics_panel.gd` | `RecoilPhysicsPanel` | 147 | 标签页 3「物理阶段 / Physics」：17 项 IRM/SRM、回正与二阶弹簧刚度/阻尼滑块，逐项复原至当前预设基准 |
| `Scripts/UI/recoil_optic_panel.gd` | `RecoilOpticPanel` | 226 | 标签页 4「瞄具开镜 / Optics」：开镜速度（复原预设基准）与瞳距/倍率/灵敏度（捕获并复原各武器出厂初始值）、「复原武器瞄具」与 `ADS Toggle` |
| `Scripts/UI/recoil_range_panel.gd` | `RecoilRangePanel` | 195 | 标签页 5「靶场设置 / Settings」：中英语言切换、靶场模式切换、清弹孔 `[C]`、扶起假人、`SCREEN_CENTER [B]`、弹药、弹孔显示与角色底层运动 HUD 开关 |
| `Scripts/UI/recoil_compare_panel.gd` | `RecoilComparePanel` | 298 | 左侧 2D 对比面板：距离/发数/姿态栏、30Hz 节流实时预览、实弹单梭/3 梭包络与模拟快照按钮、H/W/R90/Δ 指标栏 |
| `Scripts/UI/recoil_lab_theme.gd` | `RecoilLabTheme` | 232 | 深色高对比实验室主题、中文与符号 `SystemFont` 回退、紧凑 5 标签样式与含 `↺` 复原/右键复原的统一控件工厂 |
| `Scripts/UI/recoil_compare_canvas.gd` | `RecoilCompareCanvas` | 341 | 2D 米制画布：实时理论虚线预览层、A/B 实弹叠图与偏差矢量、3 梭包络半透明离散带与均线 |
| `Scripts/UI/recoil_lab_l10n.gd` | `RecoilLabL10n` | 178 | 轻量双语本地化模块：默认英文 `en`，支持运行时无损切换简体中文 `zh` |

## 5. 靶场隔离、1:1 模拟器与实弹 3 梭包络

- **场地模块隔离（`Scripts/Range/range_manager.gd`）**：默认 `BULLSEYE_CLEAN` 隐藏 `ShootingRange` 并递归清零其 `collision_layer` / `collision_mask` 与 `PROCESS_MODE_DISABLED`。实弹测试时动态部署自适应高度的 `LiveTestTargetBoard`（`clampf(maxf(5.0, dist * 0.48), 5.0, 16.0)`），确保高爬升连发弹孔全部落板。
- **1:1 物理镜像模拟器（`Scripts/Gunplay/recoil_target_simulator.gd`）**：按固定 `1/120s` 步长复现 `CameraRecoilHolder`（外围倍率 + IRM/SRM + 回正）、`GunKickController`（外围倍率 + Pitch/Yaw + FAS + 回正）、`IdleSwayController`（外围倍率 + 8 字 + Idle Jitter）与 ADS/腰射判定规则；输出 `r90_m` 与 `simulate_envelope()` 3 梭离散包络，供滑块拖动时 30Hz 实时刷新 2D 预览。
- **实弹对比测试（`Scripts/Gunplay/live_recoil_tester.gd`）**：每梭开火前调用 `WeaponManager.reset_burst_state()`，支持单梭 A/B 对比与 `start_multi_burst_test(3, ...)` 实弹 3 梭包络，完成后释放控制并自动重新展开双停靠实验台展示结果。

## 6. 自动化验证矩阵（共 73 项断言）

每次改动后须确保以下 4 套无头测试全部以退出码 `0` 通过：
1. `Tests/recoil_mode_selftest.gd`（**18 项断言**）：默认 `DETERMINISTIC_SEED` + `lab_seed = 1337`、`.tres` 与内置表一致、pattern 循环、tracker、Phase 1 字段往返与默认值、6 维外围倍率层 `get_effective_*()` 合成与预设复位、IRM/SRM 优先级、确定性 jitter、Viewkick Roll 隔离、GunKick 弹道/视觉解耦、FAS 偏离、IdleSway 相位复位与 Idle Jitter、`LIVE_RNG` 离散与静态链工具。
2. `Tests/recoil_ballistics_integration.gd`（**6 项断言，AC #1–#5**）：真实主场景验证 Gun Kick 改变 ADS 弹道（15m 偏移 `1.406m`）、Visual Recoil `0.0` vs `2.0` 零弹道渗漏（`0.000000m`）、腰射忽略 Gun Kick（`0.000000m`）、Idle Sway 真实影响 ADS 射线、FAS `100% → 30%` 显著增大偏差，以及全 6 维开启下 30 发 `DETERMINISTIC_SEED` 复现误差 `0.000000m`。
3. `Tests/mw3_weapon_integration.gd`（**16 项断言，AC #7**）：默认 `JAK Headhunter`（`id = 6`）装配、3 个配件坐标挂载、无框青色视差镜片、25 个 `MeshInstance3D` 全员 `layers = 2` & `cast_shadow = 0`、ADS 瞳距 `0.105m`、仅绑定 2 把武器（`id = 6` & `id = 2`）与运行时切枪，以及 `RecoilLabHUD` 常驻 `WeaponSwitcherRow` 与 5 标签页英文默认结构（`Outer` / `Values` / `Physics` / `Optics` / `Settings`）。
4. `Tests/range_and_ui_integration.gd`（**33 项断言，AC #6**）：默认 `BULLSEYE_CLEAN` 与假人碰撞隔离、`ads_eye_distance = 0.105m`、4 套 COD 预设且不覆盖 `lab_rng_mode`、11 个 UI 模块存在且全员 `<= 350` 行 & 旧单体/旧高级面板已删除、运行时中英切换（`en <-> zh`）、右侧抽屉完全落在视口边界内不溢出、纯外围层 `Solo`/`Mute` 隔离与精确恢复、跨 4 面板（外围/后坐力值/物理阶段/瞄具）逐滑块一键复原与预设徽章回落、滑块拖动实时刷新 2D 预览（Visual `0m` / Gun Kick `> 0.25m`）、1:1 模拟器与 3 梭包络，以及 `LiveRecoilTester` 实弹 A/B 叠图、3 梭 `LIVE_RNG` 实弹包络、ADS 首发靶心（`< 0.001m`）、全外围倍率 0% 零散布（`< 0.001m`）及 20 发预设 1 模拟/实弹一致性（`max < 0.03m`）。
