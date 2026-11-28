# 调参手册与扩展指南（TUNING_GUIDE）

本文档提供全部手感参数的速查词典、典型手感问题排障表，以及新增预设 / 替换枪模的标准操作步骤。

---

## 1. 核心参数词典

### 1.1 射速、开镜与基础属性
| 参数名 | 所在文件 / 类 | 推荐范围 | 手感与视觉影响 |
| --- | --- | --- | --- |
| `fire_rate_rpm` | `GunplayProfile` (`Scripts/Gunplay/gunplay_profile.gd`) | `450 ~ 950` | 每分钟射速（发/分）；影响连发后坐力累积速度与弹道节奏 |
| `ads_speed` | `GunplayProfile` & `WeaponResource` | `6.0 ~ 18.0` | 右键开镜与 FOV 缩放插值速度；值越大抬枪越迅捷 |
| `ads_zoom_multiplier` | `WeaponResource` (`Weapons/Resources/*.tres`) | `1.10 ~ 1.50` | ADS 光学放大倍率（默认 `1.25`，对应 90° → 77.32°） |
| `ads_eye_distance` | `WeaponResource` | `0.14 ~ 0.28` | 开镜后镜片中心到相机的距离（米）；越小镜框在视野中越大 |
| `ads_sensitivity_multiplier` | `WeaponResource` | `0.40 ~ 0.85` | ADS 状态下鼠标灵敏度倍率，数值越小精瞄越稳 |
| `ads_spread_multiplier` | `WeaponResource` | `0.00 ~ 0.25` | ADS 下随机散布缩放系数（默认 `0.05`） |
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

### 1.3 Gun Kick（枪身视觉后坐力，位于 `GunplayProfile`）
| 参数名 | 推荐范围 | 手感与视觉影响 |
| --- | --- | --- |
| `gun_kickback_z` | `0.008 ~ 0.060` | 单发枪身沿本地 `+Z` 向后撞击距离（米） |
| `gun_pitch_deg` | `0.3 ~ 4.5` | 单发枪口视觉上跳角度（度）；显著影响镜内红点跳动 |
| `gun_yaw_random_deg` / `gun_roll_random_deg` | `0.1 ~ 2.2` / `0.2 ~ 5.0` | 视觉左右抖动与绕枪轴滚转扭动（COD MWII 风格核心） |
| `gun_pos_stiffness` / `gun_pos_damping` | `160 ~ 420` / `12 ~ 35` | Z 轴后撞回弹的刚度与阻尼 |
| `gun_rot_stiffness` / `gun_rot_damping` | `150 ~ 400` / `10 ~ 32` | 枪口上跳与滚转回弹的刚度与阻尼；低阻尼会产生干脆余震 |
| `gun_max_kickback_z` / `gun_max_pitch_deg` | `0.06 ~ 0.09` / `5.0 ~ 10.0` | 连发叠加安全上限，防止瞄具撞穿近裁剪面或甩飞 |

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
| **开火时红点甩出镜框外或镜框贴脸** | `gun_pitch_deg` / `gun_yaw_random_deg` / `gun_kickback_z` 过大或 `ads_eye_distance` 过小 | 适当降低 `gun_pitch_deg`（`<= 3.5`）或调小 `gun_max_pitch_deg`；增大小于 `0.18` 的 `ads_eye_distance` 至 `0.20~0.24` |
| **停火后准星自动回正过头（砸向地面）** | 如修改了 `consume_manual_input()` 逻辑会导致未扣除 `recoil_target` | 保持 `CameraRecoilHolder.consume_manual_input()` 逻辑；若希望不自动回正，只需把 `view_recovery_ratio` 设为 `0.0` |
| **枪口震得很厉害，但子弹全落在屏幕正中** | 当前处于 `SCREEN_CENTER` 射线判定模式 | 按 `B` 键或在调参台「靶场与判定」切换为 **`真实枪口/红点射线` (`TRUE_OPTIC_MUZZLE`)** |
| **红点中心在静止 ADS 时略微偏离屏幕中心** | `IdleSway` 正在呼吸晃动，或 `ads_eye_distance` / `SightAimPoint` 朝向异常 | ADS 时按住 `Left Shift` 屏息（或将 `idle_sway_scale` 设为 `0`）验证静态中心；确认 `OpticMount` 的局部 `-Z` 精确指向枪口前方 |
| **靶面弹孔颜色不明显或旧弹孔被覆盖** | 自定义颜色偏浅或超过 800 发上限 | 在 `GunplayPresets` 保持深色核心+高饱和色环；连射多轮对比前按 **`C`** 清空弹孔 |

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
4. **调整腰射与开镜眼距**：在对应的 `WeaponResource`（`.tres`）中设置腰射位置 `pos_val[0]`（典型值如 `Vector3(0.18, -0.14, -0.28)`）和 `pos_val[1]`（`Vector3.ZERO`），并调整 `ads_eye_distance`（如 `0.20`）。`WeaponManager.get_ads_target_position()` 会自动沿着子节点链反算 `WeaponBase` 目标位置，无需手算居中坐标即可保证红点 0 误差落在屏幕正中。
5. **验证**：进入游戏按住右键开镜 + 连射，检查红点是否居中、视差方向是否正确，以及 `GunKick` 最大后撞时镜片是否与相机保持 `> 0.10m` 安全距离。
