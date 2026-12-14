# 调参手册与扩展指南（TUNING_GUIDE）

本文档提供 **FPS Recoil Lab** 全部手感参数的速查词典、典型手感问题排障表、实弹对比实验方法，以及新增预设 / 新增模块化武器 / 修改固定弹道表的标准操作步骤。

## 1. 核心参数词典

### 1.0 弹道模式（Recoil Mode，`GunplayProfile`）

| 参数 / 操作 | 默认值 | 说明 |
| --- | --- | --- |
| `recoil_mode` | **`FIXED_PATTERN`（固定弹道）** | 全局模式开关；`RANDOM` 为可选，恢复逐发随机后坐力。按 `V` 或在 `Tab → Debug` 中切换；**切换 1–3 预设不会改变该模式** |
| `fixed_recoil_pattern` | `ar_fixed_recoil_pattern.tres` | 30 发 `Vector2` 弹道表；为空时回退到 `RecoilPattern` 脚本内置表 |
| `pattern_pitch_scale` | `1.0` | 固定弹道垂直抬升倍率（`0.0` = 纯水平弹道） |
| `pattern_yaw_scale` | `1.0` | 固定弹道水平 S 形摆动倍率（`0.0` = 纯垂直弹道） |
| `pattern_reset_delay` | `0.35 s` | 停火多久后弹道序号归零，下一轮连发重新从第 1 发开始（位于 `Tab → Debug`） |
| `pattern_visual_jitter` | `1.0` | 逐发视觉抖动倍率：`1.0` = 与随机模式同幅度的 pitch 微调 / roll 扭动 / 偏航闪动 / X 位移（确定性哈希生成）；`0.0` = 纯平滑 pattern |
| `pattern_spread_scale` | `0.70` | 确定性散布倍率：`1.0` = 与随机模式同锥角，`0.0` = 无散布；按 `shot_index` 取样，弹孔依旧可复现 |
| `pattern_idle_noise_scale` | `1.0` | 固定模式 `FastNoiseLite` 待机呼吸噪声倍率，`1.0` = 与随机模式一致的完整晃动 |
| `pattern_ballistics_decoupled` | `true` | `TRUE_OPTIC_MUZZLE` 下把 `IdleSwayNode` / `GunBobNode` 位姿从弹道射线链中剔除：画面照常晃动，弹道不受污染；关闭后回到「枪身晃动真实影响弹着点」 |

**标准对比实验操作**：
- **手动靶板对比**：保持默认 `FIXED_PATTERN` + `pattern_ballistics_decoupled = true` → 选定预设（`1`–`3`）对 15m 标靶连射一梭子 → 改参数或切换另一套预设（不同弹孔配色）对同一瞄准点再打一梭子直接看 3D 靶面重叠差异；清空弹孔按 `C`。
- **量化重叠对比**：按 `Tab` 展开实验台，在左侧停靠的「**后坐力对比打靶**」面板设定发数、距离（米）与姿态（ADS / 腰射），点击触发**真实实弹连射**（`LiveRecoilTester`，或切换为备选快速数学模拟 `RecoilTargetSimulator`），调参后再测一次即可在 `RecoilCompareCanvas` 上查看近两次的米制网格重叠图与高度/宽度/逐发均偏差异。

### 1.1 射速、开镜与基础属性

| 参数名 | 所在文件 / UI 位置 | 推荐范围 | 手感与视觉影响 |
| --- | --- | --- | --- |
| `fire_rate_rpm` | `GunplayProfile` / `Tab → 弹道后坐` | `450 ~ 950` | 每分钟射速（发/分）；影响连发后坐力累积速度与弹道节奏 |
| `ads_speed` | `GunplayProfile` & `WeaponResource` / `Tab → 瞄具晃动` | `6.0 ~ 18.0` | 右键开镜与 FOV 缩放插值速度；值越大抬枪越迅捷 |
| `ads_zoom_multiplier` | `WeaponResource` / `Tab → 瞄具晃动` | `1.10 ~ 1.50` | ADS 光学放大倍率（默认 `1.25`，对应 90° → 77.32°） |
| `ads_eye_distance` | `WeaponResource` / `Tab → 瞄具晃动 → 开镜瞳距 (cm)` | `0.055 ~ 0.25` | 开镜后镜片中心到相机的距离（米，默认 `0.105` 即 `10.5cm`） |
| `ads_sensitivity_multiplier` | `WeaponResource` / `Tab → 瞄具晃动` | `0.40 ~ 0.85` | ADS 状态下鼠标灵敏度倍率，数值越小精瞄越稳 |
| `ads_spread_multiplier` | `WeaponResource` | `0.00 ~ 0.25` | ADS 下散布锥缩放系数（默认 `0.05`） |
| `ads_toggle_mode` | `WeaponManager` / `Tab → 瞄具晃动` | `false / true` | `false` 为按住右键开镜，`true` 为单击切换开镜 |

### 1.2 View Kick（镜头后坐力，位于 `GunplayProfile`）

| 参数名 | UI 位置 | 推荐范围 | 手感与视觉影响 |
| --- | --- | --- | --- |
| `view_pitch_deg` / `view_pitch_random_deg` | `Tab → 弹道后坐` / `.tres` | `0.10 ~ 3.0` / `0.0 ~ 0.5` | 单发镜头上抬基准角度与浮动（度） |
| `view_yaw_bias_deg` / `view_yaw_random_deg` | `Tab → 弹道后坐` | `-0.8 ~ 0.8` / `0.0 ~ 1.2` | 水平偏移趋势与左右横跳幅度（度） |
| `view_roll_deg` | `.tres` | `0.0 ~ 1.2` | 开火瞬间的镜头倾斜冲击（度） |
| `view_hip_multiplier` / `view_ads_multiplier` | `.tres` | `1.0` / `0.55 ~ 0.85` | 腰射与 ADS 下的镜头后坐力缩放比例 |
| `view_stiffness` / `view_damping` | `.tres` | `120 ~ 300` / `16 ~ 30` | 镜头弹簧刚度与阻尼，决定单发上跳冲击感与平滑度 |
| `view_recovery_delay` / `view_recovery_speed` | `.tres` / `Tab → Debug` | `0.04 ~ 0.15` / `5.0 ~ 15.0` | 停火后开始自动回正的延迟（秒）与回正追随速度 |
| `view_recovery_ratio` | `Tab → Debug` | `0.0 ~ 1.0` | `1.0` 全额回到开火前准星（3 套预设默认统一 `1.0`），`0.0` 全额永久上爬 |

> **固定弹道模式下的语义**：`view_pitch_random_deg` / `view_yaw_random_deg` / `view_roll_deg` 三个幅度**全部保留**，抖动值由 `DeterministicJitter.symmetric(shot_index, channel)` 确定性生成，而非 RNG。

### 1.3 Gun Kick（枪身视觉后坐力，位于 `GunplayProfile` / `Tab → 弹道后坐`）

| 参数名 | 推荐范围 | 手感与视觉影响 |
| --- | --- | --- |
| `gun_kickback_z` | `0.008 ~ 0.060` | 单发枪身沿本地 `+Z` 向后撞击距离（米；UI 以 `cm` 显示） |
| `gun_pitch_deg` | `0.3 ~ 4.5` | 单发枪口视觉上跳角度（度）；显著影响镜内红点跳动 |
| `gun_yaw_random_deg` / `gun_roll_random_deg` | `0.1 ~ 2.2` / `0.2 ~ 5.0` | 视觉左右抖动与绕枪轴滚转扭动（COD MWII 风格核心） |
| `gun_pos_stiffness` / `gun_pos_damping` | `160 ~ 420` / `12 ~ 35` | Z 轴后撞回弹的刚度与阻尼（UI 滑块同步联动旋转弹簧） |
| `gun_rot_stiffness` / `gun_rot_damping` | `150 ~ 400` / `10 ~ 32` | 枪口上跳与滚转回弹的刚度与阻尼；低阻尼会产生干脆余震 |
| `gun_max_kickback_z` / `gun_max_pitch_deg` | `0.06 ~ 0.09` / `5.0 ~ 10.0` | 连发叠加安全上限，防止瞄具撞穿近裁剪面或甩飞 |

> **固定弹道模式下的语义**：`gun_pitch_deg` 采用 `0.65 + 0.35 × step.x` 的视觉爬升，确保连发后期枪口依然有清晰上跳，而镜头弹道抬升仍按 `step.x` 衰减。

### 1.4 Idle Sway & Gun Bob（位于 `GunplayProfile` / `Tab → 瞄具晃动`）

| 参数名 | 推荐范围 | 手感与视觉影响 |
| --- | --- | --- |
| `idle_sway_scale` / `idle_frequency` | `0.0 ~ 2.0` / `0.6 ~ 2.0` | 待机 8 字呼吸晃动总倍率与呼吸频率（rad/s） |
| `idle_ads_multiplier` / `hold_breath_multiplier` | `0.15 ~ 0.35` / `0.0 ~ 0.05` | ADS 晃动衰减比与按住 `Left Shift` 屏息稳枪残留比 |
| `gun_bob_scale` | `0.0 ~ 2.0` | 移动步态 Bob、左右平移侧倾与鼠标甩动 Look Sway 总倍率 |
| `bob_walk_freq` / `bob_sprint_freq` | `7.5 ~ 12.0` / `11.0 ~ 16.0` | 行走与奔跑时的步频 |
| `look_sway_stiffness` / `look_sway_damping` | `120 ~ 240` / `18 ~ 30` | 鼠标甩动时枪身惯性滞后的跟随速度与稳态阻尼 |

### 1.5 红点光学 Shader & 弹孔池

| 参数名 | 所在文件 | 推荐范围 | 效果说明 |
| --- | --- | --- | --- |
| `parallax_distance` | `Shaders/red_dot_parallax.gdshader` | `50.0 ~ 200.0` | 红点准直投影距离（米，默认 `100.0`） |
| `dot_radius` / `ring_radius` | `Shaders/red_dot_parallax.gdshader` | `0.002 ~ 0.005` / `0.016 ~ 0.03` | 中心点与外圈角半径（弧度）；`show_outer_ring` 控制是否显示外环 |
| `emission_energy` | `Shaders/red_dot_parallax.gdshader` | `3.0 ~ 12.0` | 准星自发光强度 |
| `max_decals` / `default_decal_radius` | `BulletDecalPool` (`Scripts/Weapons/bullet_decal_pool.gd`) | `600 ~ 1200` / `0.04 ~ 0.08` | 弹孔池容量上限（默认 `800`）与单发弹孔半径（米） |

## 2. 手感问题速查表（Troubleshooting）

| 常见现象 | 原因定位 | 推荐微调方向 |
| --- | --- | --- |
| **开枪太飘、连发压不住** | `view_pitch_deg` / `view_yaw_random_deg` 过高或回正比例过低 | 在 `Tab → 弹道后坐` 降低 `view_pitch_deg`（`1.0~1.4`）和 `view_yaw_random_deg`（`<= 0.5`），并在 `Tab → Debug` 确认 `view_recovery_ratio` 为 `0.85~1.0` |
| **枪身回弹太肉 / 一直抖个不停** | 弹簧刚度过低或阻尼远低于临界阻尼 $2\sqrt{k}$ | 调高 `弹簧刚度`（`280~380`）加快回位；震荡过久时提高 `弹簧阻尼`（`20~30`） |
| **ADS 切镜拖沓或太突兀** | `ads_speed` 与预期枪型不匹配 | 在 `Tab → 瞄具晃动` 中将快节奏步枪调至 `12~16`，重型枪械调至 `8~10` |
| **开火时红点甩出镜框外或镜框贴脸** | `gun_pitch_deg` / `gun_kickback_z` 过大或 `ads_eye_distance` 过小 | 降低 `gun_pitch_deg`（`<= 3.5`）或在 `Tab → 瞄具晃动` 调大 `开镜瞳距 (cm)`（默认 `10.5cm`）；`GunKickController` 会按瞳距自动限制最大后撞深度 |
| **停火后准星自动回正过头（砸向地面）** | 修改 `consume_manual_input()` 导致未扣除 `recoil_target` | 保持 `CameraRecoilHolder.consume_manual_input()` 原逻辑；若希望不自动回正，在 `Tab → Debug` 将 `回正比例` 设为 `0.0` |
| **枪口震得很厉害，但子弹全落在屏幕正中** | 当前处于 `SCREEN_CENTER` 射线判定模式 | 按 `B` 或在 `Tab → Debug` 切回 **`TRUE_OPTIC_MUZZLE`** |
| **静止 ADS 时红点略偏屏幕中心** | `IdleSway` 呼吸晃动，或 `SightAimPoint` 朝向异常 | 按住 `Left Shift` 屏息（或 `idle_sway_scale = 0`）验证静态中心；确认 `SightAimPoint` 局部 `-Z` 指向正前方 |
| **固定弹道下两轮弹孔仍不重合** | 关闭了 `pattern_ballistics_decoupled`，或两轮之间移动了角色/视角 | 在 `Tab → 弹道后坐` 勾选「弹道与呼吸/移动晃动解耦」，或直接使用左侧「后坐力对比打靶」自动对齐测试 |
| **固定模式枪身看着太「干净」、不扭不动** | `pattern_visual_jitter` 或 `pattern_idle_noise_scale` 被调到 0 | 在 `Tab → 弹道后坐` 将「视觉抖动倍率」与「待机噪声倍率」调回 `1.0` |
| **需要假人或角色运动底层参数** | 实验室默认保持简洁首屏，非核心调试项默认关闭 | 在 `Tab → Debug` 勾选「假人靶场」/「场景附加物」或「显示角色移动底层参数 (左上 HUD)」 |

## 3. 常见扩展入口

### 3.1 如何新增一套对比预设
1. 打开 `Scripts/Gunplay/gunplay_presets.gd`，在 `get_presets()` 返回数组末尾追加字典：指定递增 `id`、中文 `name` / `short_name`、`color_name`、不重复的 `decal_color` 与 `values` 参数字典（注意保留 `view_recovery_ratio` 与不覆盖 `recoil_mode` 约定）。
2. 在 `Scripts/UI/gunplay_tuning_hud.gd` 的 `_get_color_label()` 中同步补充色名；如需第 4 个快捷键，绑定 `InputManagementComponent` 中预留的 `preset_4_action`。
3. 运行全部 4 套无头测试并进场验证预设条、角标颜色、滑块同步与弹孔染色。

### 3.2 如何新增一把模块化武器并接入光学瞄具（推荐标准流程）
参考默认主武器 `Scenes/Weapons/jak_headhunter_carbine.tscn`：
1. **组装模块化武器场景**：在 `Scenes/Weapons/` 下新建 `.tscn`，根节点挂 `Scripts/Weapons/viewmodel_layer_setup.gd`（自动递归保证所有 `.glb` 子网格 `layers = 2`、`cast_shadow = 0`）。统一使用标准米制 `scale = (1, 1, 1)`，朝向为 **枪口 `-Z`、上方 `+Y`、右方 `+X`**。
2. **添加配件挂载点**：在武器场景中建立 `TopRailMount` / `UnderbarrelMount` / `MuzzleMount` 与枪口 `Marker3D`（`AttackPoint`、`MuzzleFlashSpawner`），实例化 `Scenes/Attachments/` 下的配件场景；光学瞄具需包含 `LensMesh`（使用 `Shaders/red_dot_parallax.gdshader`）与 `%SightAimPoint`（局部 `-Z` 指向正前方）。
3. **创建武器资源**：在 `Resources/Weapons/` 新建 `WeaponResource`（`.tres`），分配唯一 `weapon_id`，关联 `GunplayProfile`（如 `ar_cod_default_profile.tres`），配置 `pos_val[0]`（腰射偏移，如 `Vector3(0.16, -0.15, -0.28)`）、`pos_val[1] = Vector3.ZERO` 与 `ads_eye_distance = 0.105`。`WeaponManager.get_ads_target_position()` 会沿节点链自动反算精准居中位置。
4. **挂载到玩家容器**：在 `player_character_scene.tscn` 的 `%WeaponContainer` 下添加挂有 `weapon_slot_script.gd` 的节点，连接 `resources`、`model`、`attack_point`、`muzzle_flash_spawner` 与 `sight_aim_point`，并加入 `WeaponManager.start_weapons`。
5. **验证**：补齐或运行 `Tests/mw3_weapon_integration.gd` 与其余 3 套无头测试，进场测试 ADS 居中、视差方向与连射近裁剪安全限位。

> 注：旧模板 `AssaultRifle` 仍保留作为对比槽位，其 `80` 倍历史缩放由 `OpticMount` 的 `0.0125` 抵消，新增武器切勿沿用该历史缩放。

### 3.3 如何修改固定弹道表 / 切换弹道模式
1. 编辑 `Resources/Gunplay/ar_fixed_recoil_pattern.tres` 的 `steps`：每项 `Vector2(垂直系数, 水平系数)` 对应连发序号（从 `0` 开始）。`x ∈ [0.0, 1.2]` 控制上跳，`y ∈ [-1.0, 1.0]` 控制左右摆动。
2. 若加长弹匣，直接追加条目并调整 `loop_start_index`（尾部循环起点）。若 profile 未引用 `.tres`，回退至 `Scripts/Gunplay/recoil_pattern.gd` 内置 30 发表。
3. 运行时按 `V` 或在 `Tab → Debug` 切换 `FIXED_PATTERN` ↔ `RANDOM`。
4. **全量验证**：运行以下全部 4 套无头测试（退出码均为 `0`）：
   - `--headless --path . --script res://Tests/recoil_mode_selftest.gd`
   - `--headless --path . --script res://Tests/recoil_ballistics_integration.gd`
   - `--headless --path . --script res://Tests/mw3_weapon_integration.gd`
   - `--headless --path . --script res://Tests/range_and_ui_integration.gd`
