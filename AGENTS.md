# AGENTS.md — COD 风格 FPS 后坐力演示项目（AI 速查）

## 1. 环境与编码规范
- **引擎**：Godot 4.7.2 (`Forward Plus`、`Jolt Physics`、Windows `d3d12`)；无角色手臂模型（纯 3D 武器 ViewModel + 光学红点对齐）。
- **语法**：严格使用 Godot 4.x GDScript 显式静态类型（变量、参数、返回值均加类型注解）。
- **命令行验证**：`H:\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --import` 或 `--script <绝对路径>`；双模式回归自测 `--headless --path . --script res://Tests/recoil_mode_selftest.gd`（16 项断言）；真实场景解耦验证 `--headless --path . --script res://Tests/recoil_ballistics_integration.gd`（退出码 0 = 通过）。

## 2. 核心文件速查表（File Map）
### 新增模块（根目录 `Scripts/` / `Scenes/` / `Shaders/` / `Resources/`）
- `Scripts/Gunplay/spring_damper_3d.gd` (`SpringDamper3D`)：亚步长（`1/240s`）二阶 `Vector3` 弹簧阻尼物理求解器。
- `Scripts/Gunplay/gunplay_profile.gd` (`GunplayProfile`)：可实时调参的武器手感 `Resource`；含 `RecoilMode { FIXED_PATTERN, RANDOM }`（**默认 `FIXED_PATTERN`**）、`fixed_recoil_pattern`、`pattern_*` 参数（垂直/水平倍率、重置延时、视觉抖动、散布、待机噪声倍率、弹道解耦开关）与 `to_dict()`/`apply_dict()`。
- `Scripts/Gunplay/recoil_pattern.gd` (`RecoilPattern`)：固定弹道表 `Resource`，`steps: Array[Vector2]`（x = 垂直抬升倍率、y = 水平摆动系数），按连发序号取值，尾部由 `loop_start_index` 循环；内置 30 发 S 形 pattern，全程无 RNG。
- `Scripts/Gunplay/recoil_pattern_tracker.gd` (`RecoilPatternTracker`)：连发序号 / 停火超时重置（`pattern_reset_delay`），`advance()` 每发返回确定性 step；`shot_index` 同时供散布与两套 kick 读取，保证锁步。
- `Scripts/Gunplay/deterministic_jitter.gd` (`DeterministicJitter`)：无状态 31 位整数混合哈希，`symmetric(shot_index, channel)` 返回 `[-1, 1)` 的确定性抖动；通道 0-2 = View Kick、3-5 = Gun Kick、6-7 = 散布，与帧率/时间/`randomize()` 无关。
- `Resources/Gunplay/ar_fixed_recoil_pattern.tres`：可编辑的 30 发固定弹道表（由默认 profile 引用；未引用时回退到脚本内置表）。
- `Resources/Gunplay/ar_cod_default_profile.tres`：主步枪默认 `GunplayProfile`（`WeaponManager.initialize()` 内 `.duplicate()`），显式设定 `recoil_mode = 0` 与 pattern 引用、完整 gun play 参数。
- `Scripts/Gunplay/gunplay_presets.gd` (`GunplayPresets`)：内置 3 套对比预设（均衡/强视觉/重枪，已移除激光预设，`view_recovery_ratio` 统一为 `1.0`）与预设/自定义（黄色）弹孔配色；预设**不覆盖** `recoil_mode`，模式是全局开关。
- `Scripts/Gunplay/idle_sway_controller.gd` (`IdleSwayController`)：8 字利萨茹 + `FastNoiseLite` 待机呼吸晃动与 `LShift` 屏息；固定模式保留完整噪声（`pattern_idle_noise_scale`），但弹道射线链会剔除其位姿。
- `Scripts/Gunplay/gun_bob_controller.gd` (`GunBobController`)：走/跑/ADS 节奏晃动、平移侧倾与弹簧鼠标滞后（Look Sway）。
- `Scripts/Gunplay/gun_kick_controller.gd` (`GunKickController`)：位置/旋转双弹簧驱动枪身本地 Z 后撞与俯仰/偏航/滚转；固定模式用 pattern step + 确定性 jitter 保持与随机模式同等扭动幅度，视觉爬升带 `0.65` 下限；随机模式保留 RNG。
- `Scripts/Gunplay/recoil_target_simulator.gd` (`RecoilTargetSimulator`)：无状态弹簧弹道打靶模拟器（备选快速模拟模式），按指定发数、距离（米）、姿态与判定模式复现落点序列，并计算近两次打靶差异（高度/宽度/逐发均偏）。
- `Scripts/Gunplay/live_recoil_tester.gd` (`LiveRecoilTester`)：默认真实打靶控制器，自动对齐中轴发射位与专用测试靶板，走真实 `ShootManager` 实弹连射管线（真实后坐/红点跳动/枪声/3D 弹孔）并捕获逐发物理落点，停火回正后自动回传 UI 重叠对比。
- `Tests/recoil_mode_selftest.gd`：headless `SceneTree` 自测（16 项：默认模式、.tres 与内置表一致、pattern 循环/形状、tracker 复现与重置、确定性 jitter、View/Gun Kick 确定性与逐发丰富度、shot_index 锁步、静态链、随机模式）。
- `Tests/recoil_ballistics_integration.gd`：加载真实主场景，验证 `pattern_ballistics_decoupled` 开启时弹道射线不随 IdleSway 漂移、关闭后随视觉晃动变化。
- `Tests/range_and_ui_integration.gd`：加载真实主场景，验证默认简洁标靶靶场、假人靶场切换与碰撞隔离、`ads_eye_distance = 0.105` 及 Debug UI 状态。
- `Shaders/red_dot_parallax.gdshader`：3D 红点镜片光学视差（Collimated Parallax）+ `EMISSION` 发光准星 Shader。
- `Scenes/Optics/red_dot_optic.tscn` + `Scripts/Optics/red_dot_optic.gd` (`RedDotOptic`)：基础网格拼装红点镜框与 `%SightAimPoint`。
- `Scripts/Weapons/bullet_decal_pool.gd` (`BulletDecalPool`)：单 `MultiMeshInstance3D` 800 发环形分色弹孔池。
- `Scenes/Range/bullseye_target_board.tscn` + `Scripts/Range/bullseye_target_board.gd` (`BullseyeTargetBoard`)：1024×1024 白底同心圆标靶。
- `Scripts/Range/range_manager.gd` (`RangeManager`)：靶场模块管理器（`range_manager` 组），默认开启简洁标靶靶场（`BULLSEYE_CLEAN`），假人靶场（`ShootingRange`）与附加物默认隐藏并关闭碰撞/物理；同时支持按指定距离动态放置 `LiveTestTargetBoard` 供真实打靶使用并可一键恢复常规场地。
- `Scripts/UI/recoil_compare_canvas.gd` (`RecoilCompareCanvas`)：极简 Debug 风格 2D 落点可视化画布，支持同比例尺米制网格、近两次打靶重叠/单次视图、弹道轨迹线与逐发差异连线。
- `Scripts/UI/gunplay_tuning_hud.gd` (`GunplayTuningHUD`)：`Tab` 极简 Debug 风格调参面板（3 套预设条、`弹道后坐`/`瞄具晃动`/`Debug` 三分页；回正比例/回正速度/随机弹道/重置延时/射线判定均收纳在 `Debug` 页，含瞳距实时调节、场地切换、HUD 调试开关及左侧停靠的「后坐力对比打靶」面板）与顶部 2 行状态角标。

### 重点修改的模板文件（`addons/JehenoSimpleFPSWeaponSystem/`）
- `PlayerCharacter/player_character_scene.tscn`：玩家、相机层级、武器挂载层级与 2D HUD/SubViewport 节点。
- `Maps/Scenes/template_map_scene.tscn`：主测试靶场，含 `ComparisonTargets`（4 个 15m + 25m + 40m 标靶）、`RangeManager`（默认简洁标靶模式）与 `RangeFillLight`。
- `PlayerCharacter/Camera/camera_script.gd` (`CameraHolder`)：Yaw 转向、ADS 光学 FOV 与灵敏度缩放、UI 鼠标解锁、禁用旧相机晃动。
- `Weapons/Scripts/Camera/camera_recoil_holder_script.gd` (`CameraRecoilHolder`)：弹簧驱动 `ViewKickPivot`、自动回正与压枪抵消；`apply_view_kick(profile, ads_alpha, pattern_step, fixed_pattern, shot_index)` 双模式。
- `Weapons/Scripts/Camera/viewport_camera_script.gd` (`ViewportCamera`)：`_process` 帧末同步主相机位姿与 `fov`。
- `Weapons/Scripts/weapon_manager_script.gd` (`WeaponManager`)：ADS 插值、`BulletDecalPool`、预设切换、`R` 满弹/`C` 清弹孔、`V` 切换弹道模式、持有 `recoil_tracker`，在 `apply_shot_recoil()` 中把同一 `shot_index` + pattern step 分发给 View/Gun Kick、`get_current_shot_index()` 供散布使用、`recoil_mode_changed` 信号。
- `Weapons/Scripts/shoot_manager_script.gd` (`ShootManager`)：双判定模式（`SCREEN_CENTER` / `TRUE_OPTIC_MUZZLE`）、RPM 射速、无限弹药；`_apply_spread_to_direction()` 固定模式用确定性散布；`compose_static_chain()` / `_get_ballistics_optic_transform()` 在固定模式下剔除 IdleSway/GunBob 位姿以解耦弹道。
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
- **默认固定弹道（Recoil Mode）**：`GunplayProfile.recoil_mode` 默认 `FIXED_PATTERN`，`V` 或调参台按钮可切到 `RANDOM`（旧版逐发 RNG）。固定模式**保留与随机模式同等丰富的 gun play**：pitch/roll/偏航/枪身扭动/散布/待机噪声一个不少，只是所有抖动改由 `DeterministicJitter` 按 `shot_index` 确定性生成；停火超过 `pattern_reset_delay` 后弹道序号归零，预设切换**不会**改变模式。
- **弹道 / 视觉解耦**：`pattern_ballistics_decoupled = true`（默认）时，`TRUE_OPTIC_MUZZLE` 射线由 `compose_static_chain()` 构造静态武器链，把 `IdleSwayNode` / `GunBobNode`（含 LookSway）位姿替换为 identity，`GunKickNode` 保留（由 shot index 决定）。因此静止瞄准即可逐发弹孔重合，无需屏息；关掉该开关后回到「枪身晃动真实影响弹着点」，此时才需要 ADS 屏息或 `B` 切 `SCREEN_CENTER`。
- **字体与键位约定**：模板 `Ticketing.ttf` 仅含 ASCII，中文 UI 必须使用 `SystemFont`；`C` 绑定清弹孔（蹲伏为 `Ctrl`），`LShift` 在 ADS 时屏息且禁止进入 `RunState`，`Tab` 开关调参台，`B` 切换判定射线，`V` 切换固定弹道 / 随机后坐力，`1-3` 切预设。

## 6. 按需文档索引
- 涉及模块改造、帧管线时序、弹簧阻尼数学、View/Gun Kick 解耦、固定弹道 / 随机模式数据流、确定性 jitter 与弹道解耦、红点视差 Shader 原理 → 先读 `docs/ARCHITECTURE.md`。
- 涉及参数微调、手感排障、修改固定弹道表、新增预设或替换 `.glb` 枪模并对齐红点 → 先读 `docs/TUNING_GUIDE.md`。
