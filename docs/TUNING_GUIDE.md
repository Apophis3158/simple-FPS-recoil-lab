# 调参手册与扩展指南（TUNING_GUIDE）

本文档提供全部手感参数的速查词典、典型手感问题排障表，以及新增预设 / 替换枪模的标准操作步骤。

---

## 1. 核心参数词典

### 1.0 弹道模式（Recoil Mode，`GunplayProfile`）
| 参数 / 操作 | 默认值 | 说明 |
| --- | --- | --- |
| `recoil_mode` | **`FIXED_PATTERN`（固定弹道）** | 全局模式开关；`RANDOM` 为可选，恢复改造前的逐发随机后坐力。按 `V` 或调参台「弹道模式 [V]」按钮切换；**切换 1-4 预设不会改变该模式** |
| `fixed_recoil_pattern` | `ar_fixed_recoil_pattern.tres` | 30 发 `Vector2` 弹道表；为空时回退到 `RecoilPattern` 脚本内置表 |
| `pattern_pitch_scale` | `1.0` | 固定弹道垂直抬升倍率（`0.0` = 纯水平弹道） |
| `pattern_yaw_scale` | `1.0` | 固定弹道水平 S 形摆动倍率（`0.0` = 纯垂直弹道） |
| `pattern_reset_delay` | `0.35 s` | 停火多久后弹道序号归零，下一轮连发重新从第 1 发开始；调大可让短点射沿用同一条弹道 |
| `pattern_visual_jitter` | `1.0` | 逐发视觉抖动倍率：`1.0` = 与随机模式同幅度的 pitch 微调 / roll 扭动 / 偏航闪动 / X 位移（由 `DeterministicJitter` 按连发序号生成，不是真随机）；`0.0` = 纯平滑 pattern |
| `pattern_spread_scale` | `0.70` | 确定性散布倍率：`1.0` = 与随机模式同锥角，`0.0` = 无散布；按 shot index 取样，弹孔依旧可复现 |
| `pattern_idle_noise_scale` | `1.0` | 固定模式 `FastNoiseLite` 待机呼吸噪声倍率，`1.0` = 与随机模式一致的完整晃动 |
| `pattern_ballistics_decoupled` | `true` | `TRUE_OPTIC_MUZZLE` 下把 `IdleSwayNode` / `GunBobNode`（含 LookSway）位姿从弹道射线链中剔除：画面照常晃动，弹道不受污染；关掉则回到「枪身晃动真实影响弹着点」 |

**复现弹孔的标准操作**：保持默认固定模式（此时视觉 gun play 已与随机模式同等丰富）+ 静止瞄准 → 同一位置连打两轮，中间按 `C` 清孔，两轮弹孔轨迹逐发重合。默认解耦已排除待机/移动晃动，**不再需要**屏息或切换 `B`；若手动关闭 `pattern_ballistics_decoupled`，则需 ADS 按住 `LShift` 屏息或按 `B` 切到 `SCREEN_CENTER`。

### 1.1 射速、开镜与基础属性
| 参数名 | 所在文件 / 类 | 推荐范围 | 手感与视觉影响 |
| --- | --- | --- | --- |
| `fire_rate_rpm` | `GunplayProfile` (`Scripts/Gunplay/gunplay_profile.gd`) | `450 ~ 950` | 每分钟射速（发/分）；影响连发后坐力累积速度与弹道节奏 |
| `ads_speed` | `GunplayProfile` & `WeaponResource` | `6.0 ~ 18.0` | 右键开镜与 FOV 缩放插值速度；值越大抬枪越迅捷 |
| `ads_zoom_multiplier` | `WeaponResource` (`Weapons/Resources/*.tres`) | `1.10 ~ 1.50` | ADS 光学放大倍率（默认 `1.25`，对应 90° → 77.32°） |
| `ads_eye_distance` | `WeaponResource` | `0.055 ~ 0.25` | 开镜后镜片中心到相机的距离（米，默认 `0.105`）；可在 `Tab -> 瞄具晃动 -> 开镜瞳距 (cm)` 实时调节 |
| `ads_sensitivity_multiplier` | `WeaponResource` | `0.40 ~ 0.85` | ADS 状态下鼠标灵敏度倍率，数值越小精瞄越稳 |
| `ads_spread_multiplier` | `WeaponResource` | `0.00 ~ 0.25` | ADS 下散布锥缩放系数（默认 `0.05`）；随机模式缩放 RNG 散布，固定模式缩放确定性散布 |
| `ads_toggle_mode` | `WeaponManager` | `false / true` | `false` 为按住右键开镜，`true` 为单击切换开镜 |

### 1.2 View Kick（镜头后坐力，位于 `GunplayProfile`）
| 参数名 | 推荐范围 | 手感与视觉影响 |
| --- | --- | --- |
| `view_pitch_deg` / `view_pitch_random_deg` | `0.10 ~ 3.0` / `0.0 ~ 0.5` | 单发镜头上抬基准角度与随机浮动（度） |
| `view_yaw_bias_deg` / `view_yaw_random_deg` | `-0.8 ~ 0.8` / `0.0 ~ 1.2` | 水平向右偏移趋势与左右随机横跳幅度（度） |
| `view_roll_deg` | `0.0 ~ 1.2` | 开火瞬间的镜头随机倾斜冲击（度） |
| `view_hip_multiplier` / `view_ads_multiplier` | `1.0` / `0.55 ~ 0.85` | 腰射与 ADS 下的镜头后坐力缩放比例 |
| `view_stiffness` / `view_damping` | `120 ~ 300` / `16 ~ 30` | 镜头弹簧刚度与阻尼，决定单发上跳冲击感与平滑度 |
| `view_recovery_delay` / `view_recovery_speed` | `0.04 ~ 0.15` / `5.0 ~ 15.0` | 停火后开始自动回正的延迟（秒）与回正追随速度 |
| `view_recovery_ratio` | `0.0 ~ 1.0` | `1.0` 全额回到开火前准星，`0.0` 全额永久上爬（需手动压枪） |

> **固定弹道模式下的语义变化**：`view_pitch_random_deg` / `view_yaw_random_deg` / `view_roll_deg` 三个幅度**全部保留**，只是抖动值改由 `DeterministicJitter.symmetric(shot_index, channel)` 生成，而非 RNG；抬升主体仍是 `view_pitch_deg × pattern.step.x × pattern_pitch_scale`，水平主体是 `view_yaw_random_deg × step.y`。数值无需改动即可复用全部预设，观感与 `RANDOM` 一致但可复现。

### 1.3 Gun Kick（枪身视觉后坐力，位于 `GunplayProfile`）
| 参数名 | 推荐范围 | 手感与视觉影响 |
| --- | --- | --- |
| `gun_kickback_z` | `0.008 ~ 0.060` | 单发枪身沿本地 `+Z` 向后撞击距离（米） |
| `gun_pitch_deg` | `0.3 ~ 4.5` | 单发枪口视觉上跳角度（度）；显著影响镜内红点跳动 |
| `gun_yaw_random_deg` / `gun_roll_random_deg` | `0.1 ~ 2.2` / `0.2 ~ 5.0` | 视觉左右抖动与绕枪轴滚转扭动（COD MWII 风格核心） |
| `gun_pos_stiffness` / `gun_pos_damping` | `160 ~ 420` / `12 ~ 35` | Z 轴后撞回弹的刚度与阻尼 |
| `gun_rot_stiffness` / `gun_rot_damping` | `150 ~ 400` / `10 ~ 32` | 枪口上跳与滚转回弹的刚度与阻尼；低阻尼会产生干脆余震 |
| `gun_max_kickback_z` / `gun_max_pitch_deg` | `0.06 ~ 0.09` / `5.0 ~ 10.0` | 连发叠加安全上限，防止瞄具撞穿近裁剪面或甩飞 |

> **固定弹道模式下的语义变化**：`gun_kick_x_random` / `gun_yaw_random_deg` / `gun_roll_random_deg` 幅度不变，抖动值改为按 shot index 生成的确定性序列并叠加 `pattern.step.y` 摆动；`gun_pitch_deg` 使用 `0.65 + 0.35 × step.x` 的视觉爬升（后期依旧明显上跳），而镜头弹道抬升仍用 `step.x` 衰减以免打满 `view_max_pitch_deg`。`RANDOM` 模式完全保持旧版行为。

### 1.4 Idle Sway & Gun Bob（位于 `GunplayProfile`）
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
| `parallax_distance` | `Shaders/red_dot_parallax.gdshader` | `50.0 ~ 200.0` | 红点准直投影距离（米），建议与主交战距离一致（默认 `100.0`） |
| `dot_radius` / `ring_radius` | `Shaders/red_dot_parallax.gdshader` | `0.002 ~ 0.005` / `0.016 ~ 0.03` | 中心红点与外圈角半径（弧度） |
| `emission_energy` | `Shaders/red_dot_parallax.gdshader` | `3.0 ~ 12.0` | 准星自发光强度 |
| `max_decals` / `default_decal_radius` | `BulletDecalPool` (`Scripts/Weapons/bullet_decal_pool.gd`) | `600 ~ 1200` / `0.04 ~ 0.08` | 弹孔池容量上限（默认 `800`）与单发弹孔半径（米） |

---

## 2. 手感问题速查表（Troubleshooting）

| 常见现象 | 原因定位 | 推荐微调方向 |
| --- | --- | --- |
| **开枪太飘、连发压不住** | `view_pitch_deg` / `view_yaw_random_deg` 过高或回正比例过低 | 降低 `view_pitch_deg`（`1.0~1.4`）和 `view_yaw_random_deg`（`<= 0.5`），将 `view_recovery_ratio` 调至 `0.85~0.95` |
| **枪身回弹太肉 / 一直抖个不停** | 弹簧刚度过低或阻尼远低于临界阻尼 $2\sqrt{k}$ | 调高 `gun_pos_stiffness` / `gun_rot_stiffness`（`280~380`）加快回位；震荡过久时提高 `gun_pos_damping` / `gun_rot_damping`（`20~30`） |
| **ADS 切镜感觉拖沓或太突兀** | `ads_speed` 与 `CameraHolder` 状态缩放不匹配 | 在调参面板「晃动与瞄准」中将 `ads_speed` 调至 `12~16` 获快节奏手感，重型枪械调至 `8~10` |
| **开火时红点甩出镜框外或镜框贴脸** | `gun_pitch_deg` / `gun_yaw_random_deg` / `gun_kickback_z` 过大或 `ads_eye_distance` 过小 | 适当降低 `gun_pitch_deg`（`<= 3.5`）或调小 `gun_max_pitch_deg`；`GunKickController` 已根据 `ads_eye_distance` 自动限制 ADS 最大后撞深度，必要时在 `Tab -> 瞄具晃动` 微调瞳距（默认 `10.5cm`） |
| **停火后准星自动回正过头（砸向地面）** | 如修改了 `consume_manual_input()` 逻辑会导致未扣除 `recoil_target` | 保持 `CameraRecoilHolder.consume_manual_input()` 逻辑；若希望不自动回正，只需把 `view_recovery_ratio` 设为 `0.0` |
| **枪口震得很厉害，但子弹全落在屏幕正中** | 当前处于 `SCREEN_CENTER` 射线判定模式 | 按 `B` 键或在调参台「靶场与判定」切换为 **`真实枪口/红点射线` (`TRUE_OPTIC_MUZZLE`)** |
| **红点中心在静止 ADS 时略微偏离屏幕中心** | `IdleSway` 正在呼吸晃动，或 `ads_eye_distance` / `SightAimPoint` 朝向异常 | ADS 时按住 `Left Shift` 屏息（或将 `idle_sway_scale` 设为 `0`）验证静态中心；确认 `OpticMount` 的局部 `-Z` 精确指向枪口前方 |
| **靶面弹孔颜色不明显或旧弹孔被覆盖** | 自定义颜色偏浅或超过 800 发上限 | 在 `GunplayPresets` 保持深色核心+高饱和色环；连射多轮对比前按 **`C`** 清空弹孔 |
| **固定弹道下两轮弹孔仍不重合** | 关闭了 `pattern_ballistics_decoupled`，或两轮之间移动 / 甩鼠标导致枪身位姿进入射线 | 勾选调参台「固定模式弹道与待机/移动晃动解耦」（默认已开），确认角标 `弹道: 固定 n/30`；两轮保持同一站位 |
| **固定模式枪身看着太「干净」、不扭不动** | `pattern_visual_jitter` 或 `pattern_idle_noise_scale` 被调到 0 | 把「固定模式视觉抖动倍率」调回 `1.0`、「待机噪声倍率」调回 `1.0`；这两项只改变观感，不改变弹道 |
| **按 `V` 后弹道没有变随机** | 模式切换只在可操作武器时生效，或看的是预设名而非弹道角标 | 确认顶部角标变为 `弹道: 随机`、HUD `Recoil [V]` 显示 `RANDOM`；预设切换不会重置模式 |
| **固定弹道后半段几乎不再上跳** | pattern 的 `step.x` 从 1.00 逐发衰减到 0.09（刻意设计，后期转为横向 S 摆） | 调大 `pattern_pitch_scale`，或编辑 `.tres` 中后段 `Vector2` 的第一分量 |

---

## 3. 常见扩展入口

### 3.1 如何新增一套预设
1. 打开 `Scripts/Gunplay/gunplay_presets.gd`，在 `get_presets()` 返回数组末尾追加一项字典：指定递增 `id`、中文 `name` / `short_name`、不重复的 `decal_color` 与 `values` 参数字典。
2. 在 `Scripts/UI/gunplay_tuning_hud.gd` 的 `_get_color_label()` 中补充该 `id` 的中文色名；如需键盘快捷键切换，在 `InputManagementComponent` 增加 `preset_5_action` 并在 `GunplayTuningHUD._process()` 中绑定。
3. 重新运行主场景，点击右侧面板按钮或新快捷键，确认顶部角标颜色、滑块同步及靶面弹孔染色正常。

### 3.2 如何替换 `.glb` 枪模并重新对齐红点 ADS 位置
1. **替换模型并隔离渲染层**：在 `addons/JehenoSimpleFPSWeaponSystem/PlayerCharacter/player_character_scene.tscn` 中展开 `WeaponContainer/<武器名>/<武器模型父节点>`（如 `AssaultRifle/AssaultRifleModel`），放入新的 `.glb` 实例并将内部所有 `MeshInstance3D` 的 `layers` 设为 `2`、`cast_shadow` 设为 `0`。
2. **统一轴向与缩放**：确保武器槽位节点（`WeaponSlot`）与其直接子模型节点在静止时保持标准的 **枪口朝 `-Z`、上方朝 `+Y`、右方朝 `+X`**（`scale = (1, 1, 1)`，注意原模板步枪因历史模型放大了 `80` 倍，新米制 `.glb` 应设为 `1` 并同步把 `WeaponSlot` 节点与 `OpticMount` 恢复为缩放 `1`）。
3. **挂载红点与枪口标记**：将 `Scenes/Optics/red_dot_optic.tscn` 实例作为武器模型的子节点放到顶部导轨合适位置（保留 `OpticMount` 的默认旋转 `Identity` 与缩放 `(1,1,1)`），并把 `WeaponSlot` 的导出变量：
   - `sight_aim_point` 指向 `.../OpticSight/SightAimPoint`
   - `attack_point` 与 `muzzle_flash_spawner` 移到新枪模枪口。
4. **调整腰射与开镜眼距**：在对应的 `WeaponResource`（`.tres`）中设置腰射位置 `pos_val[0]`（典型值如 `Vector3(0.18, -0.14, -0.28)`）和 `pos_val[1]`（`Vector3.ZERO`），并调整 `ads_eye_distance`（默认 `0.105`，可在 `Tab -> 瞄具晃动` 实时微调）。`WeaponManager.get_ads_target_position()` 会自动沿着子节点链反算 `WeaponBase` 目标位置，无需手算居中坐标即可保证红点 0 误差落在屏幕正中。
5. **验证**：进入游戏按住右键开镜 + 连射，检查红点是否居中、视差方向是否正确，以及 `GunKickController` 在当前 `ads_eye_distance` 下的自动安全限位是否防止近裁剪面穿模。

### 3.3 如何修改固定弹道表 / 切换弹道模式
1. 打开 `Resources/Gunplay/ar_fixed_recoil_pattern.tres` 编辑 `steps`：每一项就是连发中的一发（索引从 `0` 开始），`Vector2(垂直系数, 水平系数)`。`x ∈ [0.0, 1.2]` 控制上跳（`1.0` = 满 `view_pitch_deg`），`y ∈ [-1.0, 1.0]` 控制左右（乘以 `view_yaw_random_deg` 和 `pattern_yaw_scale`）。
2. 弹匣更长时直接追加条目，并调整 `loop_start_index`（尾部循环起点），避免打完一轮后垂直抬升突然跳回 `1.0`。若 profile 未引用 `.tres`，`RecoilPatternTracker` 会回退到 `Scripts/Gunplay/recoil_pattern.gd` 的内置 30 发表。
3. 运行时按 `V` 或点调参台「弹道模式」按钮在 `FIXED_PATTERN` ↔ `RANDOM` 间切换；顶部角标显示 `弹道: 固定 n/30` 或 `弹道: 随机`，HUD 左侧 `Recoil [V]` 行同步。切模式会重置连发序号，但不会重置当前手感预设。
4. **验证**：先跑 `--headless --path . --script res://Tests/recoil_mode_selftest.gd`（16 项断言）与 `--headless --path . --script res://Tests/recoil_ballistics_integration.gd`（真实场景弹道解耦验证，退出码 0 为通过），再进游戏按 `C` 清孔、在同一瞄准点连打两轮对比弹孔轨迹。
