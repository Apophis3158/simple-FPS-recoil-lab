# AGENTS.md — COD 风格 FPS 后坐力演示项目（AI 速查）

## 1. 环境与编码规范
- **引擎**：Godot 4.7.2 (`Forward Plus`、`Jolt Physics`、Windows `d3d12`)；无角色手臂模型（纯 3D 武器 ViewModel + 光学红点对齐）。
- **语法**：严格使用 Godot 4.x GDScript 显式静态类型（变量、参数、返回值均加类型注解）。
- **命令行验证**：`H:\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --import` 或 `--script <绝对路径>`。

## 2. 核心文件速查表（File Map）
### 新增模块（根目录 `Scripts/` / `Scenes/` / `Shaders/` / `Resources/`）
- `Scripts/Gunplay/spring_damper_3d.gd` (`SpringDamper3D`)：亚步长（`1/240s`）二阶 `Vector3` 弹簧阻尼物理求解器。
- `Scripts/Gunplay/gunplay_profile.gd` (`GunplayProfile`)：可实时调参的武器手感 `Resource`（含 `to_dict()`/`apply_dict()`）。
- `Scripts/Gunplay/gunplay_presets.gd` (`GunplayPresets`)：内置 4 套对比预设与预设/自定义（黄色）弹孔配色。
- `Resources/Gunplay/ar_cod_default_profile.tres`：主步枪默认 `GunplayProfile`（`WeaponManager.initialize()` 内 `.duplicate()`）。
- `Scripts/Gunplay/idle_sway_controller.gd` (`IdleSwayController`)：8 字利萨茹 + `FastNoiseLite` 待机呼吸晃动与 `LShift` 屏息。
- `Scripts/Gunplay/gun_bob_controller.gd` (`GunBobController`)：走/跑/ADS 节奏晃动、平移侧倾与弹簧鼠标滞后（Look Sway）。
- `Scripts/Gunplay/gun_kick_controller.gd` (`GunKickController`)：位置/旋转双弹簧驱动枪身本地 Z 后撞与俯仰/偏航/滚转。
- `Shaders/red_dot_parallax.gdshader`：3D 红点镜片光学视差（Collimated Parallax）+ `EMISSION` 发光准星 Shader。
- `Scenes/Optics/red_dot_optic.tscn` + `Scripts/Optics/red_dot_optic.gd` (`RedDotOptic`)：基础网格拼装红点镜框与 `%SightAimPoint`。
- `Scripts/Weapons/bullet_decal_pool.gd` (`BulletDecalPool`)：单 `MultiMeshInstance3D` 800 发环形分色弹孔池。
- `Scenes/Range/bullseye_target_board.tscn` + `Scripts/Range/bullseye_target_board.gd` (`BullseyeTargetBoard`)：1024×1024 白底同心圆标靶。
- `Scripts/UI/gunplay_tuning_hud.gd` (`GunplayTuningHUD`)：`Tab` 实时调参面板（CJK `SystemFont`）与顶部常驻状态角标。

### 重点修改的模板文件（`addons/JehenoSimpleFPSWeaponSystem/`）
- `PlayerCharacter/player_character_scene.tscn`：玩家、相机层级、武器挂载层级与 2D HUD/SubViewport 节点。
- `Maps/Scenes/template_map_scene.tscn`：主测试靶场，含 `ComparisonTargets`（4 个 15m + 25m + 40m 标靶）与 `RangeFillLight`。
- `PlayerCharacter/Camera/camera_script.gd` (`CameraHolder`)：Yaw 转向、ADS 光学 FOV 与灵敏度缩放、UI 鼠标解锁、禁用旧相机晃动。
- `Weapons/Scripts/Camera/camera_recoil_holder_script.gd` (`CameraRecoilHolder`)：弹簧驱动 `ViewKickPivot`、自动回正与压枪抵消。
- `Weapons/Scripts/Camera/viewport_camera_script.gd` (`ViewportCamera`)：`_process` 帧末同步主相机位姿与 `fov`。
- `Weapons/Scripts/weapon_manager_script.gd` (`WeaponManager`)：ADS 插值、`BulletDecalPool`、预设切换、`R` 满弹/`C` 清弹孔、`apply_shot_recoil()`。
- `Weapons/Scripts/shoot_manager_script.gd` (`ShootManager`)：双判定模式（`SCREEN_CENTER` / `TRUE_OPTIC_MUZZLE`）、RPM 射速、无限弹药。
- `Weapons/Scripts/animation_manager_script.gd` (`AnimationManager`)：仅保留装备/收枪/换弹关键帧，停用旧版 sway/bob/tilt。
- `Weapons/Scripts/weapon_slot_script.gd` / `weapon_resources_script.gd` / `Weapons/Resources/assault_rifle_weapon_resources.tres`：ADS 与 `sight_aim_point` 配置。
- `PlayerCharacter/Misc/input_management_component_script.gd`、`PlayerCharacter/HUD/Scripts/hud_script.gd`、`PlayerCharacter/StateMachine/{player_character,idle_state,walk_state,run_state}_script.gd`：新增按键、HUD 显示与 ADS 下禁用奔跑。

## 3. 忽略/免读区域（Do Not Scan）
- 除非任务明确要求修改美术/音频/模板杂项，否则**不要扫描**：`addons/JehenoSimpleFPSWeaponSystem/Arts/`、`Weapons/Models/`、`Weapons/Images/`、`Weapons/Scenes/`、`Targets/`、`Misc/`、`Maps/Materials/`、`.godot/`。
- 读取 `player_character_scene.tscn` 时请跳过 L1–1465 的内嵌网格与动画二进制，直接从文件头或节点段（L1465+）读起。

## 4. 玩家与武器节点层级树
```text
PlayerCharacter (CharacterBody3D)
├─ CameraHolder (%CameraHolder) → MousePitchPivot (%MousePitchPivot) → CameraRecoilHolder (%CameraRecoilHolder) → Camera (%Camera, cull_mask=1)
├─ WeaponManager (%WeaponManager)
│  └─ WeaponBase (%WeaponBase) → IdleSwayNode (%IdleSwayNode) → GunBobNode (%GunBobNode) → GunKickNode (%GunKickNode)
│     └─ WeaponContainer (%WeaponContainer) → AssaultRifle → AssaultRifleModel → OpticMount → OpticSight → SightAimPoint (%SightAimPoint)
├─ SubViewportContainer (stretch=true) → SubViewport → ViewportCam (%ViewportCam, cull_mask=2)
├─ HUD (%HUD, layer=1) / GunplayTuningHUD (%GunplayTuningHUD, layer=2)
└─ InputManagementComponent (%InputManagementComponent)
```

## 5. 关键约束与已知坑点
- **帧更新优先级 (`process_priority`)**：`CameraHolder(0) → CameraRecoilHolder(20) → WeaponManager(50) → AnimationManager(55) → IdleSwayNode(60) → GunBobNode(65) → GunKickNode(70) → ViewportCam(100)`，严禁打乱，否则视图与武器/红点会滞后一帧。
- **双相机与渲染层**：世界/靶板/弹孔在 `layers=1`；所有武器与瞄具 `MeshInstance3D` 必须设为 `layers=2`、`cast_shadow=0`（防穿墙）；`ViewportCam` 每帧同步 `Camera.fov`/`v_offset`，保证视差角 1:1 匹配。
- **坐标约定**：相机与武器控制节点统一为 `-Z` 前、`+Y` 上、`+X` 右（`+X` 旋转=抬头，`-Y` 旋转=右转，`+Z` 位移=向后撞击）；旧 `AssaultRifle` 节点缩放为 `80`，由 `OpticMount` 缩放 `0.0125` 抵消并旋转对齐至标准米制轴向。
- **弹孔池上限**：必须保留 `BulletDecalPool`（单 `MultiMeshInstance3D` 支持 800 发），不可改回 Godot `Decal`（Forward+ 默认 512 上限）。
- **字体与键位约定**：模板 `Ticketing.ttf` 仅含 ASCII，中文 UI 必须使用 `SystemFont`；`C` 绑定清弹孔（蹲伏为 `Ctrl`），`LShift` 在 ADS 时屏息且禁止进入 `RunState`，`Tab` 开关调参台，`B` 切换判定射线，`1-4` 切预设。

## 6. 按需文档索引
- 涉及模块改造、帧管线时序、弹簧阻尼数学、View/Gun Kick 解耦、红点视差 Shader 原理 → 先读 `docs/ARCHITECTURE.md`。
- 涉及参数微调、手感排障、新增预设或替换 `.glb` 枪模并对齐红点 → 先读 `docs/TUNING_GUIDE.md`。
