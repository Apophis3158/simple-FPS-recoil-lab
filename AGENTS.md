# AGENTS.md — FPS Recoil Lab（AI 协作总控文档）

> **权威入口**：本项目所有 AI Agent（Codex、Antigravity 等）开始任何任务前，必须先遵循本文件第 1–2 节的定位与工作流，再按需查阅 `docs/`。

## 1. 产品定位与防跑偏红线（必读）

- **唯一核心定位**：这是一个 **COD 风格 FPS 后坐力与枪械手感实验室（FPS Recoil Lab）**，核心价值是「**调参 → 实弹连射体感 → 视觉/弹道解耦观测 → 量化落点对比**」。
- **它不是常规 FPS 游戏**：不要主动扩展敌人 AI、血量/伤害战斗循环、计分、局内经济、完整关卡玩法或多人联机。
- **默认首屏必须服务于实验**：默认保持简洁标靶靶场（`BULLSEYE_CLEAN`，假人与杂项隐藏且无碰撞）、默认武器 `JAK Headhunter`、默认 `FIXED_PATTERN` + `pattern_ballistics_decoupled = true`、精简顶栏与按需展开的 `Tab` 调参台。
- **绝不阉割视觉换确定性**：固定弹道模式必须保留与随机模式同等级的枪身扭动、红点视差与待机呼吸感，通过 `DeterministicJitter` 与静态射线链实现可复现。
- **详尽产品目标、设计决策标尺与非目标列表**见 `docs/PRODUCT_SPEC.md`（涉及需求理解、功能取舍或 UI 改造前必读）。

## 2. Agent 工作流与代码纪律

1. **先对齐需求，再动代码**：
   - 若用户描述较简短或存在多种实现路径（尤其是新增功能、修改实验 UI 布局、调整默认体验、或涉及 3 个以上文件改动），先简明确认方案与范围，避免脑补跑偏。
   - 任何新设计先对照 `docs/PRODUCT_SPEC.md` 自检：它是否直接服务于「后坐力/手感实验」？
2. **模块边界与防膨胀**：
   - 新增实验能力一律放在根目录 `Scripts/`、`Scenes/`、`Resources/`、`Shaders/`、`Tests/`；`addons/JehenoSimpleFPSWeaponSystem/` 仅作为底层角色与射击底座，非必要不扩散修改。
   - **UI 拆分红线**：`Scripts/UI/gunplay_tuning_hud.gd` 目前已有 **1,406 行**，禁止继续向其中堆砌大段新面板或新子系统；新增 UI 模块必须拆分为独立脚本/场景。
   - **武器/配件资产规范**：新增 `.glb` 武器或配件遵循 `Scenes/Weapons/` + `Scenes/Attachments/` 模块化装配，并挂载 `ViewmodelLayerSetup` 递归强制 `layers = 2`、`cast_shadow = 0`。
3. **改动后强制验证与文档同步**：
   - 修改脚本、场景或资源后，必须运行下方 **全部 4 套无头回归测试**（退出码均为 `0`），不得只跑单套或跳过。
   - 若新增/重命名文件、修改默认参数、增减预设/按键/UI 标签页或节点层级，**必须在同一次改动中同步更新 `AGENTS.md` 与对应 `docs/`**，严禁留下文档漂移。

## 3. 环境、子模块与命令行验证

- **引擎**：Godot 4.7.2（`Forward Plus`、`Jolt Physics`、Windows `d3d12`）；无角色手臂模型（纯 3D ViewModel + 光学红点视差对齐）。
- **语法**：严格使用 Godot 4.x GDScript 显式静态类型（变量、参数、返回值均加类型注解）。
- **资产子模块**：`Assets/MW3` 为 Git Submodule（`https://github.com/Apophis3158/mw3-weapon-assets.git`），首次克隆后需执行 `git submodule update --init --recursive`。
- **完整命令行验证清单**（全部退出码 `0` = 通过）：
  - 资源导入检查：`H:\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --import`
  - 双模式后坐力自测（16 项断言）：`H:\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://Tests/recoil_mode_selftest.gd`
  - 真实场景弹道解耦验证（2 项检查）：`H:\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://Tests/recoil_ballistics_integration.gd`
  - MW3 默认武器与 3 配件集成验证（16 项断言）：`H:\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://Tests/mw3_weapon_integration.gd`
  - 简洁靶场、瞳距与调试 UI 集成验证（24 项断言）：`H:\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://Tests/range_and_ui_integration.gd`

## 4. 核心文件速查表（File Map）

### 4.1 枪械手感与后坐力核心（`Scripts/Gunplay/`、`Resources/Gunplay/`）
- `Scripts/Gunplay/spring_damper_3d.gd` (`SpringDamper3D`)：亚步长（`1/240s`）二阶 `Vector3` 弹簧阻尼求解器。
- `Scripts/Gunplay/gunplay_profile.gd` (`GunplayProfile`)：可实时调参的武器手感 `Resource`；含 `RecoilMode { FIXED_PATTERN, RANDOM }`（默认 `FIXED_PATTERN`）、`fixed_recoil_pattern`、`pattern_*` 参数及 `to_dict()` / `apply_dict()`。
- `Scripts/Gunplay/recoil_pattern.gd` (`RecoilPattern`)：固定弹道表 `Resource`，`steps: Array[Vector2]`（x = 垂直抬升倍率、y = 水平摆动系数），尾部由 `loop_start_index` 循环；内置 30 发 S 形表，全程无 RNG。
- `Scripts/Gunplay/recoil_pattern_tracker.gd` (`RecoilPatternTracker`)：连发序号与停火超时重置（`pattern_reset_delay`）；同一 `shot_index` 同步驱动散布、View Kick 与 Gun Kick 锁步。
- `Scripts/Gunplay/deterministic_jitter.gd` (`DeterministicJitter`)：无状态 31 位整数哈希，`symmetric(shot_index, channel)` 返回 `[-1, 1)`；通道 0–2 = View Kick、3–5 = Gun Kick、6–7 = 散布。
- `Scripts/Gunplay/gunplay_presets.gd` (`GunplayPresets`)：内置 **3 套**对比预设（`1. MW2019 均衡` / `2. MWII 强视觉` / `3. 重型高后坐`，`view_recovery_ratio` 统一 `1.0`）与预设/自定义（黄）弹孔配色；预设**不覆盖** `recoil_mode`。
- `Scripts/Gunplay/idle_sway_controller.gd` (`IdleSwayController`)：8 字利萨茹 + `FastNoiseLite` 待机呼吸晃动与 `LShift` 屏息。
- `Scripts/Gunplay/gun_bob_controller.gd` (`GunBobController`)：走/跑/ADS 节奏晃动、平移侧倾与弹簧 Look Sway。
- `Scripts/Gunplay/gun_kick_controller.gd` (`GunKickController`)：位置/旋转双弹簧驱动枪身本地 Z 后撞与俯仰/偏航/滚转；固定模式保留 `0.65` 视觉爬升下限与确定性扭动，并依据 `ads_eye_distance` 自动限制 ADS 最大后撞深度。
- `Scripts/Gunplay/live_recoil_tester.gd` (`LiveRecoilTester`)：默认**真实实弹对比打靶控制器**，自动对齐中轴发射位与专用测试靶板，走真实 `ShootManager` 管线（实弹后坐/红点跳动/枪声/3D 弹孔）记录物理落点并回传 UI 重叠对比。
- `Scripts/Gunplay/recoil_target_simulator.gd` (`RecoilTargetSimulator`)：无状态数学打靶模拟器（备选快速模拟模式），复现双弹簧与确定性抖动落点，并计算近两次打靶高度/宽度/逐发均偏差异。
- `Resources/Gunplay/ar_fixed_recoil_pattern.tres`：默认 30 发固定弹道表。
- `Resources/Gunplay/ar_cod_default_profile.tres`：默认 `GunplayProfile`（`WeaponManager.initialize()` 内 `.duplicate()`，供 `JAK Headhunter` 与 `AssaultRifle` 使用）。

### 4.2 武器、配件、瞄具与弹孔（`Scenes/`、`Resources/Weapons/`、`Scripts/{Weapons,Optics}/`、`Shaders/`）
- `Scenes/Weapons/jak_headhunter_carbine.tscn`：默认主武器 MW3 `JAK Headhunter Carbine` 模块化场景，含 `TopRailMount`、`UnderbarrelMount`、`MuzzleMount` 与枪口标记。
- `Scenes/Attachments/jak_glassless_optic.tscn`、`paracord_grip.tscn`、`quartermaster_suppressor.tscn`：3 个必装 MW3 配件场景（无框青色视差红点、伞绳握把、消音器）。
- `Resources/Weapons/jak_headhunter_weapon_resource.tres`：`JAK Headhunter` 的 `WeaponResource`（`weapon_id = 6`，默认首个装备槽位，`ads_eye_distance = 0.105`）。
- `Scripts/Weapons/viewmodel_layer_setup.gd` (`ViewmodelLayerSetup`)：递归为 `.glb` 武器/配件下全部 `MeshInstance3D` 强制设置 `layers = 2` 与 `cast_shadow = 0`。
- `Scripts/Weapons/bullet_decal_pool.gd` (`BulletDecalPool`)：单 `MultiMeshInstance3D` 800 发环形分色弹孔池。
- `Shaders/red_dot_parallax.gdshader`：3D 光学准直视差（Collimated Parallax）+ `EMISSION` 发光准星 Shader。
- `Scenes/Optics/red_dot_optic.tscn` + `Scripts/Optics/red_dot_optic.gd` (`RedDotOptic`)：基础拼装红点镜框（供旧 `AssaultRifle` 使用）及通用光学脚本（亦供 `JakGlasslessOptic` 复用）。

### 4.3 靶场、实验 UI 与自动化测试（`Scripts/{Range,UI}/`、`Scenes/Range/`、`Tests/`）
- `Scenes/Range/bullseye_target_board.tscn` + `Scripts/Range/bullseye_target_board.gd` (`BullseyeTargetBoard`)：1024×1024 白底同心圆标靶。
- `Scripts/Range/range_manager.gd` (`RangeManager`)：靶场模块管理器（`range_manager` 组），默认 `BULLSEYE_CLEAN`（开启 `ComparisonTargets`，隐藏并禁用 `ShootingRange` 假人与 `AmmoRefills`/`HitableBoxes` 碰撞）；支持 `DUMMY_RANGE` / `COMBINED` 切换及 `LiveTestTargetBoard` 动态放置。
- `Scripts/UI/recoil_compare_canvas.gd` (`RecoilCompareCanvas`)：2D 米制落点可视化画布，支持同比例尺网格、近两次打靶重叠/单次视图、弹道轨迹线与逐发差异连线。
- `Scripts/UI/gunplay_tuning_hud.gd` (`GunplayTuningHUD`)：`Tab` 极简实验调参台（3 套预设条 + 武器切换条 + `弹道后坐`/`瞄具晃动`/`Debug` 三分页 + 左侧停靠「后坐力对比打靶」面板）与顶部 2 行状态角标。**（1,406 行，严禁继续膨胀，新 UI 需拆文件）**
- `Tests/recoil_mode_selftest.gd`、`Tests/recoil_ballistics_integration.gd`、`Tests/mw3_weapon_integration.gd`、`Tests/range_and_ui_integration.gd`：4 套 headless 回归与集成测试。

### 4.4 重点修改的底层模板文件（`addons/JehenoSimpleFPSWeaponSystem/`）
- `PlayerCharacter/player_character_scene.tscn`：玩家、相机层级、武器挂载层级（首位 `JakHeadhunter` + 旧模板武器）与 HUD/SubViewport。
- `Maps/Scenes/template_map_scene.tscn`：主实验靶场，含 `ComparisonTargets`（4 个 15m + 25m + 40m 标靶）、`RangeManager`、`RangeFillLight` 与默认关闭的 `ShootingRange`。
- `PlayerCharacter/Camera/camera_script.gd` (`CameraHolder`)：Yaw/Pitch 输入、ADS 光学 FOV 与灵敏度缩放、UI 鼠标解锁、关闭旧相机晃动。
- `Weapons/Scripts/Camera/camera_recoil_holder_script.gd` (`CameraRecoilHolder`)：弹簧驱动 `ViewKickPivot`、延迟回正与 `consume_manual_input()` 压枪抵消。
- `Weapons/Scripts/Camera/viewport_camera_script.gd` (`ViewportCamera`)：`_process` 帧末同步主相机位姿与 `fov`。
- `Weapons/Scripts/weapon_manager_script.gd` (`WeaponManager`)：武器切换、ADS 插值、`BulletDecalPool`、预设切换、`recoil_tracker` 锁步分发、`LiveRecoilTester` 自动开火/开镜覆盖接口、`recoil_mode_changed` 信号。
- `Weapons/Scripts/shoot_manager_script.gd` (`ShootManager`)：`SCREEN_CENTER` / `TRUE_OPTIC_MUZZLE` 双射线、RPM 射速、无限弹药、确定性散布、`compose_static_chain()` 静态武器链弹道解耦。
- `Weapons/Scripts/animation_manager_script.gd` (`AnimationManager`)：仅保留装备/收枪/换弹动画与局部零点锚定，停用旧版 sway/bob/tilt。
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
- **双相机与渲染层**：世界/靶板/弹孔在 `layers = 1`；所有武器与瞄具 `MeshInstance3D` 必须为 `layers = 2`、`cast_shadow = 0`（防穿墙，新模型用 `ViewmodelLayerSetup` 递归设置）；`ViewportCam` 每帧同步主相机位姿与 `fov`。
- **坐标约定**：相机与武器控制节点统一 `-Z` 前、`+Y` 上、`+X` 右（`+X` 旋转=抬头、`-Y` 旋转=右转、`+Z` 位移=向后撞击）。新 MW3 武器为标准米制 `scale = (1, 1, 1)`；旧 `AssaultRifle` 仍保留 `80` 倍缩放并由 `OpticMount` 的 `0.0125` 抵消。
- **弹孔池上限**：必须保留 `BulletDecalPool`（单 `MultiMeshInstance3D` 800 发），不可改回 Godot `Decal`（Forward+ 默认 512 上限）。
- **默认固定弹道与解耦**：`recoil_mode` 默认 `FIXED_PATTERN`、`pattern_ballistics_decoupled` 默认 `true`；`TRUE_OPTIC_MUZZLE` 下由 `compose_static_chain()` 剔除 `IdleSwayNode` / `GunBobNode` 位姿而保留确定性 `GunKickNode`。预设切换（`1-3`）**不覆盖** `recoil_mode`。
- **字体与键位约定**：模板 `Ticketing.ttf` 仅含 ASCII，中文 UI 必须使用 `SystemFont`。常用键位：`Tab` 开关调参台、`1-3` 切预设、`V` 切固定/随机弹道、`B` 切射线判定、`C` 清弹孔、`R` 满弹、`LShift`（ADS 时屏息且禁跑）、`Ctrl` 蹲伏、滚轮切枪。

## 8. 按需文档索引

- **产品定位、实验闭环、决策标尺与非目标红线** → `docs/PRODUCT_SPEC.md`
- **系统架构、帧管线时序、弹簧阻尼、解耦算法、MW3 装配与对比打靶架构** → `docs/ARCHITECTURE.md`
- **全量参数词典、手感排障表、新增预设 / 武器 / 弹道表步骤** → `docs/TUNING_GUIDE.md`
