# AGENTS.md — FPS Recoil Lab（AI 协作总控文档）

> **权威入口**：本项目所有 AI Agent（Codex、Antigravity 等）开始任何任务前，必须先遵循本文件第 1–2 节的定位与工作流，再按需查阅 `docs/`。

## 1. 产品定位与防跑偏红线（必读）

- **唯一核心定位**：这是一个 **COD（sym.gg 标准）风格 FPS 后坐力与枪械手感实验室（FPS Recoil Lab）**，核心价值是「**突出 6 大核心后坐力维度（支持 Solo/Mute 隔离）→ 真实 ADS 瞄点即弹着点体感 → 实时 2D 预览与 3D 实弹叠图对比**」。
- **它不是常规 FPS 游戏**：不要主动扩展敌人 AI、血量/伤害战斗循环、计分、局内经济、完整关卡玩法或多人联机。
- **已批准的重构北极星**：当前代码存在「`Gun Kick` / 晃动未真实影响弹道」与「UI 1,406 行单文件且未突出 sym.gg 核心维度」两项已知偏差；**完整重构规格、数学公式、UI 5 模块拆分与验收断言已锁定在 `docs/RECOIL_LAB_REDESIGN_PLAN.md`**。执行任何后坐力物理、枪跳、晃动或 UI 改造任务前**必须先读该蓝图并严格按阶段落地**。
- **默认首屏必须服务于实验**：默认保持简洁标靶靶场（`BULLSEYE_CLEAN`，假人与杂项隐藏且无碰撞）、默认武器 `JAK Headhunter`、精简顶栏与按需展开的 `Tab` 实验台。
- **详尽产品目标、设计决策标尺与非目标列表**见 `docs/PRODUCT_SPEC.md`。

## 2. Agent 工作流与代码纪律

1. **先对齐规格，再动代码**：
   - 涉及后坐力物理、弹道耦合、预设或 UI 改造时，直接以 `docs/RECOIL_LAB_REDESIGN_PLAN.md` 与 `docs/PRODUCT_SPEC.md` 为准；若遇到蓝图未覆盖的新需求或跨 3+ 文件大改，先简明确认方案与范围再动手。
   - **区分现状（As-Is）与目标态（To-Be）**：本文件第 4 节列出的是当前仓库已存在的文件；蓝图中的新模块（如 5 拆分 UI 与 `lab_rng_mode`）在对应 Phase 落地后必须同步更新本文件与 `docs/ARCHITECTURE.md` / `docs/TUNING_GUIDE.md`。
2. **模块边界与防膨胀**：
   - 新增实验能力一律放在根目录 `Scripts/`、`Scenes/`、`Resources/`、`Shaders/`、`Tests/`；`addons/JehenoSimpleFPSWeaponSystem/` 仅作为底层角色与射击底座，非必要不扩散修改。
   - **UI 拆分红线**：旧 `Scripts/UI/gunplay_tuning_hud.gd` 已达 **1,406 行**，禁止继续向其堆砌功能；按 `docs/RECOIL_LAB_REDESIGN_PLAN.md` 拆分为 `recoil_lab_hud.gd`、`recoil_core_panel.gd`、`recoil_advanced_panel.gd`、`recoil_compare_panel.gd`、`recoil_lab_theme.gd`（单文件严格 `<= 350` 行）。
   - **武器/配件资产规范**：新增 `.glb` 武器或配件遵循 `Scenes/Weapons/` + `Scenes/Attachments/` 模块化装配，并挂载 `ViewmodelLayerSetup` 递归强制 `layers = 2`、`cast_shadow = 0`。
3. **改动后强制验证与文档同步**：
   - 修改脚本、场景或资源后，必须运行下方 **全部 4 套无头回归测试**（退出码均为 `0`），不得只跑单套或跳过。
   - 落地蓝图各 Phase 后，**必须在同一次提交中同步更新 `AGENTS.md` 与 `docs/`**，严禁留下文档漂移。

## 3. 环境、子模块与命令行验证

- **引擎**：Godot 4.7.2（`Forward Plus`、`Jolt Physics`、Windows `d3d12`）；无角色手臂模型（纯 3D ViewModel + 光学红点视差对齐）。
- **语法**：严格使用 Godot 4.x GDScript 显式静态类型（变量、参数、返回值均加类型注解）。
- **资产子模块**：`Assets/MW3` 为 Git Submodule（`https://github.com/Apophis3158/mw3-weapon-assets.git`），首次克隆后需执行 `git submodule update --init --recursive`。
- **完整命令行验证清单**（全部退出码 `0` = 通过）：
  - 资源导入检查：`H:\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --import`
  - 后坐力机制与确定性自测：`H:\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://Tests/recoil_mode_selftest.gd`
  - 真实场景弹道耦合验证：`H:\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://Tests/recoil_ballistics_integration.gd`
  - MW3 默认武器与 3 配件集成验证：`H:\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://Tests/mw3_weapon_integration.gd`
  - 简洁靶场、瞳距与实验台 UI 集成验证：`H:\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://Tests/range_and_ui_integration.gd`

## 4. 当前仓库文件速查表（As-Is File Map）

### 4.1 枪械手感与后坐力核心（`Scripts/Gunplay/`、`Resources/Gunplay/`）
- `Scripts/Gunplay/spring_damper_3d.gd` (`SpringDamper3D`)：亚步长（`1/240s`）二阶 `Vector3` 弹簧阻尼求解器。
- `Scripts/Gunplay/gunplay_profile.gd` (`GunplayProfile`)：可实时调参的武器手感 `Resource`（Phase 1 将按蓝图升级为 sym.gg 6 维 + IRM/SRM + `lab_rng_mode` 并移除 `pattern_ballistics_decoupled`）。
- `Scripts/Gunplay/recoil_pattern.gd` (`RecoilPattern`)：固定弹道表 `Resource`，`steps: Array[Vector2]`，内置 30 发 S 形基准曲线。
- `Scripts/Gunplay/recoil_pattern_tracker.gd` (`RecoilPatternTracker`)：连发序号与停火超时重置，驱动全通道锁步。
- `Scripts/Gunplay/deterministic_jitter.gd` (`DeterministicJitter`)：无状态 31 位整数哈希（Phase 1 扩展纳入 `lab_seed`）。
- `Scripts/Gunplay/gunplay_presets.gd` (`GunplayPresets`)：当前为 3 套预设（Phase 2 升级为 4 套 COD 教学对照预设）。
- `Scripts/Gunplay/idle_sway_controller.gd` (`IdleSwayController`)：8 字利萨茹 + `FastNoiseLite` 待机呼吸晃动与 `LShift` 屏息（Phase 1 增加 `reset_phase(seed)` 与 `Idle Jitter`）。
- `Scripts/Gunplay/gun_bob_controller.gd` (`GunBobController`)：走/跑/ADS 节奏晃动、平移侧倾与弹簧 Look Sway。
- `Scripts/Gunplay/gun_kick_controller.gd` (`GunKickController`)：当前为位置/旋转零点双弹簧（Phase 1 拆分为真实改变 ADS 弹道的 Pitch/Yaw 偏离累积状态 + 0 弹道影响的纯 `Visual Recoil` Z/Roll 状态）。
- `Scripts/Gunplay/live_recoil_tester.gd` (`LiveRecoilTester`)：默认真实实弹对比打靶控制器（Phase 2 接入种子/相位重置与 `Live RNG` 3 梭包络）。
- `Scripts/Gunplay/recoil_target_simulator.gd` (`RecoilTargetSimulator`)：无状态数学打靶模拟器（Phase 2 镜像新物理，Phase 3 承担拖动滑块实时 2D 预览）。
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

### 4.3 靶场、实验 UI 与自动化测试（`Scripts/{Range,UI}/`、`Scenes/Range/`、`Tests/`）
- `Scenes/Range/bullseye_target_board.tscn` + `Scripts/Range/bullseye_target_board.gd` (`BullseyeTargetBoard`)：1024×1024 白底同心圆标靶。
- `Scripts/Range/range_manager.gd` (`RangeManager`)：靶场模块管理器（`range_manager` 组），默认 `BULLSEYE_CLEAN` 隔离碰撞并支持 `LiveTestTargetBoard`。
- `Scripts/UI/recoil_compare_canvas.gd` (`RecoilCompareCanvas`)：2D 米制落点可视化画布（Phase 3 升级支持实时理论预览层与 3 梭包络层）。
- `Scripts/UI/gunplay_tuning_hud.gd` (`GunplayTuningHUD`)：现有 1,406 行单体调试台（**冻结扩写**，Phase 3 按蓝图拆分为 5 个 `<= 350` 行模块）。
- `Tests/recoil_mode_selftest.gd`、`Tests/recoil_ballistics_integration.gd`、`Tests/mw3_weapon_integration.gd`、`Tests/range_and_ui_integration.gd`：4 套 headless 回归与集成测试。

### 4.4 重点修改的底层模板文件（`addons/JehenoSimpleFPSWeaponSystem/`）
- `PlayerCharacter/player_character_scene.tscn`：玩家、相机层级、武器挂载层级（首位 `JakHeadhunter` + 旧模板武器）与 HUD/SubViewport。
- `Maps/Scenes/template_map_scene.tscn`：主实验靶场，含 `ComparisonTargets`、`RangeManager`、`RangeFillLight` 与默认关闭的 `ShootingRange`。
- `PlayerCharacter/Camera/camera_script.gd` (`CameraHolder`)：Yaw/Pitch 输入、ADS 光学 FOV 与灵敏度缩放、UI 鼠标解锁。
- `Weapons/Scripts/Camera/camera_recoil_holder_script.gd` (`CameraRecoilHolder`)：弹簧驱动 `ViewKickPivot`、延迟回正与 `consume_manual_input()` 压枪抵消。
- `Weapons/Scripts/Camera/viewport_camera_script.gd` (`ViewportCamera`)：`_process` 帧末同步主相机位姿与 `fov`。
- `Weapons/Scripts/weapon_manager_script.gd` (`WeaponManager`)：武器切换、ADS 插值、`BulletDecalPool`、预设切换、`recoil_tracker` 分发、`LiveRecoilTester` 自动化覆盖接口。
- `Weapons/Scripts/shoot_manager_script.gd` (`ShootManager`)：射线判定、RPM 射速、无限弹药与散布（Phase 1 移除 `pattern_ballistics_decoupled` 剔除链，落地 ADS True POA 与 Hipfire 忽略 Gun Kick）。
- `Weapons/Scripts/animation_manager_script.gd` (`AnimationManager`)：仅保留装备/收枪/换弹动画与局部零点锚定。
- `Weapons/Scripts/weapon_slot_script.gd`、`weapon_resources_script.gd`、`Weapons/Resources/assault_rifle_weapon_resources.tres`：ADS、瞳距与 `sight_aim_point` 配置。
- `PlayerCharacter/Misc/input_management_component_script.gd`、`PlayerCharacter/HUD/Scripts/hud_script.gd`、`PlayerCharacter/StateMachine/{player_character,idle_state,walk_state,run_state}_script.gd`：按键注册、默认隐藏底层运动 HUD、ADS 禁止奔跑。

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
├─ WeaponManager (%WeaponManager)
│  └─ WeaponBase (%WeaponBase) → IdleSwayNode (%IdleSwayNode) → GunBobNode (%GunBobNode) → GunKickNode (%GunKickNode)
│     └─ WeaponContainer (%WeaponContainer)
│        ├─ JakHeadhunter [默认主武器 id=6] → JakHeadhunterModel (ViewmodelLayerSetup)
│        │  ├─ GunBody (Assets/MW3)
│        │  ├─ TopRailMount → JakGlasslessOptic → LensMesh / SightAimPoint (%SightAimPoint)
│        │  ├─ UnderbarrelMount → ParacordGrip
│        │  └─ MuzzleMount → QuartermasterSuppressor → MuzzlePoint
│        ├─ AssaultRifle [旧模板对比武器 id=2] → AssaultRifleModel → OpticMount → OpticSight → SightAimPoint
│        └─ Pistol / Shotgun / SniperRifle / RocketLauncher [模板保留]
├─ SubViewportContainer (stretch=true) → SubViewport → ViewportCam (%ViewportCam, cull_mask=2)
├─ HUD (%HUD, layer=1, 底层运动面板默认隐藏) / GunplayTuningHUD (%GunplayTuningHUD, layer=2)
└─ InputManagementComponent (%InputManagementComponent)
```

## 7. 关键技术不变量与已知坑点

- **帧更新优先级 (`process_priority`)**：`CameraHolder(0) → CameraRecoilHolder(20) → WeaponManager(50) → AnimationManager(55) → IdleSwayNode(60) → GunBobNode(65) → GunKickNode(70) → ViewportCam(100)`，严禁打乱，否则视图与红点滞后一帧。
- **双相机与渲染层**：世界/靶板/弹孔在 `layers = 1`；所有武器与瞄具 `MeshInstance3D` 必须为 `layers = 2`、`cast_shadow = 0`（新模型用 `ViewmodelLayerSetup` 递归设置）；`ViewportCam` 每帧同步主相机位姿与 `fov`。
- **坐标约定**：相机与武器控制节点统一 `-Z` 前、`+Y` 上、`+X` 右（`+X` 旋转=抬头、`-Y` 旋转=右转、`+Z` 位移=向后撞击）。新 MW3 武器为标准米制 `scale = (1, 1, 1)`；旧 `AssaultRifle` 仍保留 `80` 倍缩放并由 `OpticMount` 的 `0.0125` 抵消。
- **弹孔池上限**：必须保留 `BulletDecalPool`（单 `MultiMeshInstance3D` 800 发），不可改回 Godot `Decal`（Forward+ 默认 512 上限）。
- **后坐力物理目标红线（见 `docs/RECOIL_LAB_REDESIGN_PLAN.md`）**：ADS 下 `Viewkick`、`Recoil Gun Kick`（Pitch/Yaw）、`Firing Aim Stability`、`Aiming Idle Sway` 与 `Gunbob` 均真实影响弹道；腰射不受 `Gun Kick` 影响；`Visual Recoil`（Z/Roll）严格 0 弹道影响；确定性复现靠统一 `lab_seed` + 相位重置而非剔除晃动。
- **字体与键位约定**：模板 `Ticketing.ttf` 仅含 ASCII，中文 UI 必须使用 `SystemFont`。常用键位：`Tab` 开关实验台、`1–4` 切预设、`V` 切随机源模式、`B` 切 `SCREEN_CENTER` 对照射线、`C` 清弹孔、`R` 满弹、`LShift`（ADS 时屏息且禁跑）、`Ctrl` 蹲伏、滚轮切枪。

## 8. 按需文档索引

- **已批准的重构施工蓝图（数学公式、6 维体系、UI 5 模块拆分、分阶段任务与验收断言）** → `docs/RECOIL_LAB_REDESIGN_PLAN.md`
- **产品定位、核心实验闭环、决策标尺与非目标红线** → `docs/PRODUCT_SPEC.md`
- **当前系统架构、帧管线时序、弹簧阻尼与 MW3 装配细节** → `docs/ARCHITECTURE.md`
- **当前参数词典、手感排障表、扩展武器/预设/弹道表步骤** → `docs/TUNING_GUIDE.md`
