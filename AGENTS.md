# AGENTS.md — FPS Recoil Lab（AI 协作总控文档）

> **权威入口**：本项目所有 AI Agent（Codex、Antigravity 等）开始任何任务前，必须先遵循本文件第 1–2 节的定位与工作流，再按需查阅 `docs/`。

## 1. 产品定位与防跑偏红线（必读）

- **唯一核心定位**：这是一个 **COD（sym.gg 标准）风格 FPS 后坐力与枪械手感实验室（FPS Recoil Lab）**，核心价值是「**以 100% 为基准的外围 6 维调校（支持 Solo/Mute 隔离与每滑块一键复原）→ 真实 ADS 瞄点即弹着点体感 → 实时 2D 预览与 3D 实弹叠图对比（+ Live RNG 3 梭包络）**」。
- **它不是常规 FPS 游戏**：不要主动扩展敌人 AI、血量/伤害战斗循环、计分、局内经济、完整关卡玩法或多人联机。
- **已完成重构基线**：`docs/RECOIL_LAB_REDESIGN_PLAN.md` 的 Phase 1–4 及后续双层外围调校 + 5 标签页 UI 升级已全部落地并由 4 套无头测试（72 项断言）守护——ADS 下 `Viewkick`、`Recoil Gun Kick`（Pitch/Yaw）、`Firing Aim Stability`、`Aiming Idle Sway` 与 `Gunbob` 均真实影响弹道；腰射忽略 `Gun Kick`；`Visual Recoil`（Z/Roll）严格 0 弹道影响；右侧面板拆分为常驻顶栏 + 5 标签页（共 10 个 `Scripts/UI/*.gd` 模块，每文件严格 `<= 350` 行）并具备视口自适应防溢出布局；玩家出厂仅绑定 `JAK Headhunter` 与 `AssaultRifle` 2 把武器。
- **默认首屏必须服务于实验**：默认保持简洁标靶靶场（`BULLSEYE_CLEAN`，假人与杂项隐藏且无碰撞）、默认武器 `JAK Headhunter`、2 行极简右上状态条与按需展开的 `Tab` 双停靠实验台（首标签页「外围调校」以 `100%` 为基准调节 6 维外围倍率，枪械实际基准值收纳在「后坐力值」页）。
- **详尽产品目标、设计决策标尺与非目标列表**见 `docs/PRODUCT_SPEC.md`。

## 2. Agent 工作流与代码纪律

1. **先对齐规格，再动代码**：
   - 涉及后坐力物理、弹道耦合、预设或 UI 改造时，直接以 `docs/RECOIL_LAB_REDESIGN_PLAN.md` 与 `docs/PRODUCT_SPEC.md` 为准；若遇到蓝图未覆盖的新需求或跨 3+ 文件大改，先简明确认方案与范围再动手。
   - **区分现状与演进**：本文件第 4 节列出的是当前仓库已存在的文件；任何模块增删、默认参数或测试变更必须在同一轮同步更新本文件与 `docs/`。
2. **模块边界与防膨胀**：
   - 新增实验能力一律放在根目录 `Scripts/`、`Scenes/`、`Resources/`、`Shaders/`、`Tests/`；`addons/JehenoSimpleFPSWeaponSystem/` 仅作为底层角色与射击底座，非必要不扩散修改。
   - **UI 模块化红线**：`Scripts/UI/` 下全部 10 个脚本（`recoil_lab_hud.gd`、`recoil_lab_topbar.gd`、`recoil_core_panel.gd`、`recoil_values_panel.gd`、`recoil_physics_panel.gd`、`recoil_optic_panel.gd`、`recoil_range_panel.gd`、`recoil_compare_panel.gd`、`recoil_lab_theme.gd`、`recoil_compare_canvas.gd`）**单文件严格 `<= 350` 行**（已写入自动化测试门禁），严禁重新堆砌单文件千行 HUD。
   - **武器/配件资产规范**：新增 `.glb` 武器或配件遵循 `Scenes/Weapons/` + `Scenes/Attachments/` 模块化装配，并挂载 `ViewmodelLayerSetup` 递归强制 `layers = 2`、`cast_shadow = 0`。
3. **改动后强制验证与文档同步**：
   - 修改脚本、场景或资源后，必须运行下方 **全部 4 套无头回归测试**（退出码均为 `0`），不得只跑单套或跳过。
   - 严禁留下文档漂移：改动后在同一轮同步更新 `AGENTS.md`、`GEMINI.md`、`.agent/rules/` 与 `docs/`。

## 3. 环境、子模块与命令行验证

- **引擎**：Godot 4.7.2（`Forward Plus`、`Jolt Physics`、Windows `d3d12`）；无角色手臂模型（纯 3D ViewModel + 光学红点视差对齐）。
- **语法**：严格使用 Godot 4.x GDScript 显式静态类型（变量、参数、返回值均加类型注解）。
- **资产子模块**：`Assets/MW3` 为 Git Submodule（`https://github.com/Apophis3158/mw3-weapon-assets.git`），首次克隆后需执行 `git submodule update --init --recursive`。
- **完整命令行验证清单**（全部退出码 `0` = 通过，共 72 项断言）：
  - 资源导入检查：`H:\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --import --quit`
  - 后坐力机制、外围倍率层与确定性自测（18 项）：`H:\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://Tests/recoil_mode_selftest.gd`
  - 真实场景 6 维弹道耦合验证（6 项，覆盖 AC #1–#5）：`H:\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://Tests/recoil_ballistics_integration.gd`
  - MW3 默认武器、2 武器槽位与 5 标签页验证（16 项，覆盖 AC #7）：`H:\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://Tests/mw3_weapon_integration.gd`
  - 简洁靶场、4 预设、外围 Solo/Mute、单滑块复原、防溢出与 350 行门禁验证（32 项，覆盖 AC #6 + 首发靶心/零外围散布/模拟实弹一致性）：`H:\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://Tests/range_and_ui_integration.gd`

## 4. 当前仓库文件速查表（As-Is File Map）

### 4.1 枪械手感与后坐力核心（`Scripts/Gunplay/`、`Resources/Gunplay/`）
- `Scripts/Gunplay/spring_damper_3d.gd` (`SpringDamper3D`)：亚步长（`1/240s`）二阶 `Vector3` 弹簧阻尼求解器。
- `Scripts/Gunplay/gunplay_profile.gd` (`GunplayProfile`)：可实时调参的武器手感 `Resource`，覆盖 sym.gg 6 大核心维度基准值、6 个独立外围倍率字段（`outer_*_mult`，默认 `1.0` = `100%`）与 `get_effective_*()` 合成方法、IRM/SRM 连射阶段倍率、`LabRngMode`（`DETERMINISTIC_SEED` / `LIVE_RNG`）与 `lab_seed`。
- `Scripts/Gunplay/recoil_pattern.gd` (`RecoilPattern`)：固定弹道表 `Resource`，`steps: Array[Vector2]`，内置 30 发 S 形基准曲线。
- `Scripts/Gunplay/recoil_pattern_tracker.gd` (`RecoilPatternTracker`)：连发序号与停火超时重置，驱动全通道锁步。
- `Scripts/Gunplay/deterministic_jitter.gd` (`DeterministicJitter`)：纳入 `lab_seed` 的无状态 31 位整数哈希，为确定性种子模式提供跨发独立随机流。
- `Scripts/Gunplay/gunplay_presets.gd` (`GunplayPresets`)：4 套 COD 教学对照预设（`1. MWIII 均衡基准` / `2. MWII 强视觉+强枪跳` / `3. 激光稳枪流` / `4. 高水平横跳型`）；应用预设时自动将 6 维外围倍率归 `100%` 并保留 `lab_rng_mode` / `lab_seed`，同时提供 `get_preset_value()` 与 `matches_preset()` 支持单滑块复原与自定义状态自动回落。
- `Scripts/Gunplay/idle_sway_controller.gd` (`IdleSwayController`)：8 字利萨茹 + `FastNoiseLite` + 高频 `Idle Jitter` 呼吸晃动、`LShift` 屏息与 `reset_phase(seed)` 相位复位，读取 `get_effective_idle_sway_scale()`，开火时持续真实影响 ADS 弹道。
- `Scripts/Gunplay/gun_bob_controller.gd` (`GunBobController`)：走/跑/ADS 节奏晃动、平移侧倾与弹簧 Look Sway。
- `Scripts/Gunplay/gun_kick_controller.gd` (`GunKickController`)：读取 `get_effective_gun_kick_*()`、`get_firing_aim_deviation_deg()` 与 `get_effective_visual_recoil_scale()`，物理拆分弹道状态（`aim_target` / `aim_spring` Pitch/Yaw + 回正延迟 + FAS 偏离，提供 `get_aim_only_transform()`）与纯视觉状态（`visual_pos_spring` Z/X/Y + `visual_roll_spring` Roll，严格 0 弹道影响）。
- `Scripts/Gunplay/live_recoil_tester.gd` (`LiveRecoilTester`)：默认真实实弹对比打靶控制器，每梭前调用 `WeaponManager.reset_burst_state()`，支持单梭 A/B 叠图与 `Live RNG` 3 梭包络测试（`start_multi_burst_test()`）。
- `Scripts/Gunplay/recoil_target_simulator.gd` (`RecoilTargetSimulator`)：1:1 镜像物理公式（含 `get_effective_*()` 外围倍率合成）的无状态模拟器，输出 `r90_m` 与 `simulate_envelope()` 3 梭离散包络，驱动 2D 画布 30Hz 实时预览。
- `Resources/Gunplay/ar_fixed_recoil_pattern.tres`：默认 30 发弹道基准表。
- `Resources/Gunplay/ar_cod_default_profile.tres`：默认 `GunplayProfile`（`WeaponManager.initialize()` 内 `.duplicate()`）。

### 4.2 武器、配件、瞄具与弹孔（`Scenes/`、`Resources/Weapons/`、`Scripts/{Weapons,Optics}/`、`Shaders/`）
- `Scenes/Weapons/jak_headhunter_carbine.tscn`：默认主武器 MW3 `JAK Headhunter Carbine` 模块化场景，含 `TopRailMount`、`UnderbarrelMount`、`MuzzleMount` 与枪口标记。
- `Scenes/Attachments/jak_glassless_optic.tscn`、`paracord_grip.tscn`、`quartermaster_suppressor.tscn`：3 个必装 MW3 配件场景。
- `Resources/Weapons/jak_headhunter_weapon_resource.tres`：`JAK Headhunter` 的 `WeaponResource`（`weapon_id = 6`，默认首个装备槽位，`ads_eye_distance = 0.105`）。
- `Scripts/Weapons/viewmodel_layer_setup.gd` (`ViewmodelLayerSetup`)：递归为 `.glb` 武器/配件下全部 `MeshInstance3D` 强制设置 `layers = 2` 与 `cast_shadow = 0`。
- `Scripts/Weapons/bullet_decal_pool.gd` (`BulletDecalPool`)：单 `MultiMeshInstance3D` 800 发环形分色弹孔池。
- `Shaders/red_dot_parallax.gdshader`：3D 光学准直视差 + `EMISSION` 发光准星 Shader。
- `Scenes/Optics/red_dot_optic.tscn` + `Scripts/Optics/red_dot_optic.gd` (`RedDotOptic`)：基础拼装红点镜框（旧 `AssaultRifle`）及通用光学脚本。

### 4.3 靶场、模块化实验 UI 与自动化测试（`Scripts/{Range,UI}/`、`Scenes/Range/`、`Tests/`）
- `Scenes/Range/bullseye_target_board.tscn` + `Scripts/Range/bullseye_target_board.gd` (`BullseyeTargetBoard`)：1024×1024 白底同心圆标靶。
- `Scripts/Range/range_manager.gd` (`RangeManager`)：靶场模块管理器（`range_manager` 组），默认 `BULLSEYE_CLEAN` 隔离碰撞并支持按距离自适应高度的 `LiveTestTargetBoard`。
- `Scripts/UI/recoil_lab_hud.gd` (`RecoilLabHUD`, 317 行)：总协调器（挂载于场景节点 `%GunplayTuningHUD`），负责 2 行极简右上状态条、`Tab`/`Esc`/`1-4` 热键、视口响应式防溢出双停靠布局（`GROW_DIRECTION_BEGIN` + `clip_contents` + `size_changed` 限宽）、常驻顶栏 + 5 标签页装配与 `LiveRecoilTester` 调度。
- `Scripts/UI/recoil_lab_topbar.gd` (`RecoilLabTopbar`, 115 行)：右侧抽屉顶部常驻控制栏，包含 `WeaponSwitcherRow`（仅 `JAK Headhunter` / `AssaultRifle` 2 钮并排）、4 预设 + `重置` 按钮（复原至最近所选预设 + 外围 100%）与 `Lab RNG` 切换。
- `Scripts/UI/recoil_core_panel.gd` (`RecoilCorePanel`, 336 行)：标签页 1「外围调校」，以 `100%` 为基准展示 6 维外围倍率滑块（`0% ~ 250%`，步进 `5%`，旁显括号内生效物理值）、纯外围层 `Solo`/`Mute` 隔离状态机、每行 `↺` 复原 + 右键复原与「全归100%」按钮。
- `Scripts/UI/recoil_values_panel.gd` (`RecoilValuesPanel`, 120 行)：标签页 2「后坐力值」，收纳 12 项枪械实际后坐力基准参数（镜头抬升/随机、水平横跳/偏移、枪跳俯仰/水平、开火稳定性/最大偏离、待机晃动/高频微抖、视觉强度、射速/散布），每滑块支持 `↺`/右键复原至最近所选预设基准。
- `Scripts/UI/recoil_physics_panel.gd` (`RecoilPhysicsPanel`, 125 行)：标签页 3「物理阶段」，收纳 17 项 IRM/SRM 阶段倍率、回正延迟/速度/比例与二阶弹簧刚度/阻尼参数，支持逐项 `↺`/右键复原至当前预设基准。
- `Scripts/UI/recoil_optic_panel.gd` (`RecoilOpticPanel`, 198 行)：标签页 4「瞄具开镜」，提供开镜速度（复原至预设基准）与瞳距/倍率/灵敏度（捕获并复原至每把武器的出厂初始值）、「复原武器瞄具」按钮与单击切镜开关。
- `Scripts/UI/recoil_range_panel.gd` (`RecoilRangePanel`, 146 行)：标签页 5「靶场对照」，收纳靶场模式切换、清弹孔 `[C]`、扶起假人、`SCREEN_CENTER [B]`、无限弹药、弹孔显示与角色底层运动 Debug HUD 开关。
- `Scripts/UI/recoil_compare_panel.gd` (`RecoilComparePanel`, 266 行)：左侧 2D 对比面板，含距离/发数/姿态栏、30Hz 节流实时预览、实弹单梭/3 梭包络与模拟快照触发及 H/W/R90/Δ 指标栏。
- `Scripts/UI/recoil_lab_theme.gd` (`RecoilLabTheme`, 232 行)：深色高对比主题、中文与符号 `SystemFont` 回退、紧凑 5 标签样式以及内置 `↺` 复原钮与右键复原的统一滑块工厂。
- `Scripts/UI/recoil_compare_canvas.gd` (`RecoilCompareCanvas`, 341 行)：2D 米制画布，支持实时理论虚线预览层、A/B 叠图与逐发偏差矢量、3 梭包络半透明离散带与均线。
- `Tests/recoil_mode_selftest.gd`、`Tests/recoil_ballistics_integration.gd`、`Tests/mw3_weapon_integration.gd`、`Tests/range_and_ui_integration.gd`：4 套 headless 回归与集成测试（共 72 项断言）。

### 4.4 重点修改的底层模板文件（`addons/JehenoSimpleFPSWeaponSystem/`）
- `PlayerCharacter/player_character_scene.tscn`：玩家、相机层级、武器挂载层级（`WeaponManager.start_weapons` 仅绑定 `JakHeadhunter` + `AssaultRifle` 2 把武器；其余 4 个旧模板武器节点静默保留以兼容内嵌动画轨）与 `RecoilLabHUD`（节点名 `%GunplayTuningHUD`）/SubViewport。
- `Maps/Scenes/template_map_scene.tscn`：主实验靶场，含 `ComparisonTargets`、`RangeManager`、`RangeFillLight` 与默认关闭的 `ShootingRange`。
- `PlayerCharacter/Camera/camera_script.gd` (`CameraHolder`)：Yaw/Pitch 输入、ADS 光学 FOV 与灵敏度缩放、UI 鼠标解锁。
- `Weapons/Scripts/Camera/camera_recoil_holder_script.gd` (`CameraRecoilHolder`)：读取 `get_effective_view_*()` / `get_effective_visual_recoil_scale()`，支持 IRM/SRM 倍率、纯视觉 Roll 隔离（`get_ballistics_camera_transform()`）、帧率无关延迟回正与 `consume_manual_input()` 压枪抵消。
- `Weapons/Scripts/Camera/viewport_camera_script.gd` (`ViewportCamera`)：`_process` 帧末同步主相机位姿与 `fov`。
- `Weapons/Scripts/weapon_manager_script.gd` (`WeaponManager`)：武器切换、ADS 插值、`BulletDecalPool`、4 预设切换与 `last_preset_index` 追踪、`refresh_preset_custom_state()`、`reset_burst_state()`、`set_lab_rng_mode()`、`recoil_tracker` 分发与 `LiveRecoilTester` 自动化覆盖接口。
- `Weapons/Scripts/shoot_manager_script.gd` (`ShootManager`)：ADS True POA（完整包含 `IdleSway` + `GunBob` + `GunKick.get_aim_only_transform()`，剔除 Z/Roll 纯视觉）、腰射忽略 `Gun Kick`、RPM 射速与散布。
- `Weapons/Scripts/animation_manager_script.gd` (`AnimationManager`)：仅保留装备/收枪/换弹动画与局部零点锚定。
- `Weapons/Scripts/weapon_slot_script.gd`、`weapon_resources_script.gd`、`Weapons/Resources/assault_rifle_weapon_resources.tres`：ADS、瞳距与 `sight_aim_point` 配置。
- `PlayerCharacter/Misc/input_management_component_script.gd`、`PlayerCharacter/HUD/Scripts/hud_script.gd`、`PlayerCharacter/StateMachine/{player_character,idle_state,walk_state,run_state}_script.gd`：按键注册（含 `1-4` 预设）、默认隐藏底层运动 HUD、ADS 禁止奔跑。

## 5. 忽略/免读区域（Do Not Scan）

- 除非任务明确要求修改美术/模型/音频/模板杂项，否则**不要扫描**：
  - `Assets/MW3/`（二进制 `.glb` 模型与贴图子模块）
  - `addons/JehenoSimpleFPSWeaponSystem/Arts/`、`Weapons/Models/`、`Weapons/Images/`、`Weapons/Scenes/`、`Targets/`、`Misc/`、`Maps/Materials/`
  - `.godot/`
- 读取 `player_character_scene.tscn` 时跳过 L1–1465 的内嵌网格与动画数据，直接从文件头或 L1465+ 节点段读起。

## 6. 玩家与武器节点层级树

```text
PlayerCharacter (CharacterBody3D)
├─ CameraHolder (%CameraHolder) → MousePitchPivot (%MousePitchPivot) → CameraRecoilHolder (%CameraRecoilHolder) → Camera (%Camera, cull_mask=1)
├─ WeaponManager (%WeaponManager, start_weapons=[JakHeadhunter, AssaultRifle])
│  └─ WeaponBase (%WeaponBase) → IdleSwayNode (%IdleSwayNode) → GunBobNode (%GunBobNode) → GunKickNode (%GunKickNode)
│     └─ WeaponContainer (%WeaponContainer)
│        ├─ JakHeadhunter [默认主武器 id=6] → JakHeadhunterModel (ViewmodelLayerSetup)
│        │  ├─ GunBody (Assets/MW3)
│        │  ├─ TopRailMount → JakGlasslessOptic → LensMesh / SightAimPoint (%SightAimPoint)
│        │  ├─ UnderbarrelMount → ParacordGrip
│        │  └─ MuzzleMount → QuartermasterSuppressor → MuzzlePoint
│        ├─ AssaultRifle [对比武器 id=2] → AssaultRifleModel → OpticMount → OpticSight → SightAimPoint
│        └─ Pistol / Shotgun / SniperRifle / RocketLauncher [已解绑，仅静默保留场景节点防动画轨报错]
├─ SubViewportContainer (stretch=true) → SubViewport → ViewportCam (%ViewportCam, cull_mask=2)
├─ HUD (%HUD, layer=1, 底层运动面板默认隐藏) / GunplayTuningHUD (%GunplayTuningHUD, script=RecoilLabHUD, layer=2)
└─ InputManagementComponent (%InputManagementComponent)
```

## 7. 关键技术不变量与已知坑点

- **帧更新优先级 (`process_priority`)**：`CameraHolder(0) → CameraRecoilHolder(20) → WeaponManager(50) → AnimationManager(55) → IdleSwayNode(60) → GunBobNode(65) → GunKickNode(70) → ViewportCam(100)`，严禁打乱，否则视图与红点滞后一帧。
- **双相机与渲染层**：世界/靶板/弹孔在 `layers = 1`；所有武器与瞄具 `MeshInstance3D` 必须为 `layers = 2`、`cast_shadow = 0`（新模型用 `ViewmodelLayerSetup` 递归设置）；`ViewportCam` 每帧同步主相机位姿与 `fov`。
- **坐标约定**：相机与武器控制节点统一 `-Z` 前、`+Y` 上、`+X` 右（`+X` 旋转=抬头、`-Y` 旋转=右转、`+Z` 位移=向后撞击）。新 MW3 武器为标准米制 `scale = (1, 1, 1)`；旧 `AssaultRifle` 仍保留 `80` 倍缩放并由 `OpticMount` 的 `0.0125` 抵消。
- **弹孔池上限**：必须保留 `BulletDecalPool`（单 `MultiMeshInstance3D` 800 发），不可改回 Godot `Decal`（Forward+ 默认 512 上限）。
- **后坐力物理红线**：ADS 下 `Viewkick`、`Recoil Gun Kick`（Pitch/Yaw）、`Firing Aim Stability`、`Aiming Idle Sway` 与 `Gunbob` 均真实影响弹道；腰射忽略 `Gun Kick`；`Visual Recoil`（Z/Roll）严格 0 弹道影响；外围倍率层（`outer_*_mult`）统一与基准实际值相乘生效，`Solo`/`Mute` 仅作用于外围倍率层不篡改基准值；确定性复现靠统一 `lab_seed` + `reset_burst_state()` 相位重置而非剔除晃动。
- **字体与键位约定**：模板 `Ticketing.ttf` 仅含 ASCII，中文及 `↺` 符号 UI 必须使用 `SystemFont`（见 `RecoilLabTheme`）。常用键位：`Tab` 开关实验台、`1–4` 切预设、`V` 切随机源模式、`B` 切 `SCREEN_CENTER` 对照射线、`C` 清弹孔、`R` 满弹、`LShift`（ADS 时屏息且禁跑）、`Ctrl` 蹲伏、滚轮切枪、右键点击任意滑块一键复原。

## 8. 按需文档索引

- **重构规格与验收矩阵（Phase 1–4 原始蓝图）** → `docs/RECOIL_LAB_REDESIGN_PLAN.md`
- **产品定位、核心实验闭环、决策标尺与非目标红线** → `docs/PRODUCT_SPEC.md`
- **系统架构、帧管线时序、6 维物理模型与 10 模块 UI 细节** → `docs/ARCHITECTURE.md`
- **参数词典、手感排障表、扩展武器/预设/弹道表步骤** → `docs/TUNING_GUIDE.md`
