# 调参手册与扩展指南（TUNING_GUIDE）

本文档提供 **FPS Recoil Lab** 的 100% 基准 6 维外围调校词典、枪械实际基准值与物理阶段参数表、瞄具与靶场对照说明、手感排障对照表、标准实验方法，以及新增预设 / 模块化武器 / 修改固定弹道表的操作流程。

## 1. 首页 100% 基准外围调校（`Tab → 外围调校`）

打开 `Tab` 后右侧顶部常驻栏提供 **2 把对比武器切换（`JAK Headhunter` / `AssaultRifle`）**、**4 套预设 + `重置`** 与 **`Lab RNG` 切换**；第 1 页 **「外围调校」** 统一以 **`100%`（即枪械当前基准值 `1.0x`）** 为基线展示 6 大核心维度的外围倍率滑块（量程 **`0% ~ 250%`**，步进 **`5%`**，右侧实时括号显示合成后的实际生效值）。

- **纯外围 `Solo` / `Mute`**：点击某维 `Solo` 仅将另外 5 维的外围倍率临时归 `0%`（取消时精确恢复），点击 `Mute` 仅归零该维外围倍率，**绝不篡改「后坐力值」页中的枪械基准参数**。
- **单滑块一键复原**：全部标签页的每个滑块行末尾均配有 **`↺` 复原按钮**（偏离基线时高亮、已在基线时置灰禁用），同时支持 **鼠标右键点击滑块** 触发同样复原；本页顶部亦提供 **「全归100%」** 一键还原 6 维外围倍率。

| 维度（英文 / 中文） | 外围倍率字段（`0%~250%`，越高越强） | 影响的基准字段 | ADS 弹道 | 腰射弹道 | 推荐验证方式 |
| --- | --- | --- | --- | --- | --- |
| **Vertical Recoil / 垂直后坐倍率** | `outer_vertical_mult` | `view_pitch_deg`、`view_pitch_random_deg` | 真实抬升 | 真实抬升 | 点 `Solo` 观察纯垂直爬升高度与压枪需求 |
| **Horizontal Recoil / 水平后坐倍率** | `outer_horizontal_mult` | `view_yaw_random_deg`、`view_yaw_bias_deg` | 真实横跳 | 真实横跳 | 切预设 `[4] 高横跳` 或拉高至 `150%~200%`，配合 `LIVE_RNG` 3 梭包络看横向离散带 |
| **Recoil Gun Kick / 枪身跳动倍率** | `outer_gun_kick_mult` | `gun_kick_pitch_deg`、`gun_kick_yaw_deg` | **真实偏离** | **忽略（0 影响）** | 点 `Solo` 并切换左侧 `ADS` / `腰射`：ADS 落点明显上移，腰射严格留在靶心 |
| **Firing Instability / 开火抖动倍率** | `outer_fas_mult` | `get_firing_aim_deviation_deg()`（基准 `firing_aim_stability` 与 `firing_aim_max_dev_deg` 收纳于「后坐力值」页） | **真实微抖偏离** | 轻微散布影响 | 对比 `0%`（0 随机偏离）与 `200%`（双倍开火抖动），在 2D 画布直观对比离散发散 |
| **Aiming Idle Sway / 待机晃动倍率** | `outer_idle_sway_mult` | `idle_sway_scale`（8 字呼吸 + 高频 Idle Jitter） | **真实影响**（`LShift` 屏息压制） | 微弱 | 点 `Solo` 拉至 `200%` 观察开镜靶心漂移，按住 `LShift` 验证屏息收束 |
| **Visual Recoil / 纯视觉后坐倍率** | `outer_visual_mult` | `visual_recoil_scale`（Z 后撞与 Roll 滚转） | **严格 0 影响** | **严格 0 影响** | 在 `0%` 与 `200%` 之间拖动：左侧 2D 虚线轨迹纹丝不动（`Δ = 0.000m`），但 3D 枪身撞击与镜头滚转差异巨大 |

### 1.1 4 套内置 COD 教学对照预设（按键 `1–4`）

切换预设或点击顶栏 **`重置`** 会清除 `Solo`/`Mute`、恢复最近所选预设（`last_preset_index`）的基准与物理参数、并将 6 维外围倍率全部归 `100%`，**不会覆盖**当前随机源模式、瞄具瞳距或靶场设置；且 4 套预设统一保持 `view_recovery_ratio = 1.0`：

| 快捷键 | 预设名 | 弹孔配色 | 核心手感定位 |
| --- | --- | --- | --- |
| `1` | **MWIII 均衡基准** | 橙色 | 现代 COD 标准基准：中等垂直/水平、适度 Gun Kick、78% 开火稳定性与中等视觉反馈 |
| `2` | **MWII 强视觉+强枪跳** | 青色 | 典型 MWII 体感：高 `Gun Kick` + 低 `FAS`（45%）+ `180%` 强视觉 Z/Roll，体验真实枪跳与视觉冲击叠加 |
| `3` | **激光稳枪流** | 绿色 | 满配稳枪配件流：极低 Gun Kick、95% `FAS`、低晃动与轻量视觉，适合做对照基准 |
| `4` | **高水平横跳型** | 紫色 | 强左右横摆 + 较低 `FAS`（52%），最适合切至 `LIVE_RNG` 跑「⚡ 连测3梭包络」观察随机离散带 |

### 1.2 随机源模式与标准对比实验流程

- **`DETERMINISTIC_SEED`（默认，`lab_seed = 1337`）**：全 6 维真实物理耦合下通过统一确定性种子 + `WeaponManager.reset_burst_state()` 相位重置实现 30 发逐发 100% 复现。适合做严格控制变量的 A/B 叠图。
- **`LIVE_RNG`（按 `V` 或控制台顶部按钮切换）**：全通道切为真实 RNG。推荐点击左侧对比面板的 **「⚡ 连测3梭包络」**，在 3D 靶面和 2D 画布上同时查看 3 梭真实弹群的离散范围与逐发均值扩散。
- **实时预览 + 实弹验证闭环**：按 `Tab` 展开实验台 → 在右侧拖滑块或点 `Solo`/`Mute` 看左侧 30Hz 虚线预览 → 点击 **「▶ 实弹对比打靶」** 走真实 `ShootManager` 管线打靶并自动返回 2D A/B 叠图与 `H / W / R90 / Δ` 量化指标 → 按 `C` 可清空 3D 靶面弹孔。

## 2. 分类标签页参数说明（标签页 2–5）

- **标签页 2「后坐力值」**（单滑块 `↺`/右键复原至当前所选预设基准）：
  - 收纳 12 项枪械实际基准值：`view_pitch_deg`、`view_pitch_random_deg`、`view_yaw_random_deg`、`view_yaw_bias_deg`、`gun_kick_pitch_deg`、`gun_kick_yaw_deg`、`firing_aim_stability`（`0%~100%` 越高越稳）、`firing_aim_max_dev_deg`、`idle_sway_scale`、`idle_jitter_amplitude_deg`、`visual_recoil_scale`、`fire_rate_rpm` / `pattern_spread_scale`。
- **标签页 3「物理阶段」**（单滑块 `↺`/右键复原至当前所选预设基准）：
  - **IRM / SRM 阶段倍率**：`irm_shots`（前 N 发）、`irm_view_mult`、`irm_gun_mult`、`srm_start_shot`（第 N 发起）、`srm_view_mult`、`srm_gun_mult`。
  - **回正机制**：`view_recovery_delay`、`view_recovery_speed`、`view_recovery_ratio`、`gun_centering_delay`、`gun_centering_speed`、`gun_max_pitch_deg`、`gun_max_yaw_deg`。
  - **二阶弹簧**：`gun_pos_stiffness`、`gun_pos_damping`、`gun_rot_stiffness`、`gun_rot_damping`（临界阻尼约 $2\sqrt{k}$）。
- **标签页 4「瞄具开镜」**：
  - `ads_speed`（复原至当前预设基准）、`ads_eye_distance`（默认 `10.5cm`）、`ads_zoom_multiplier`、`ads_sensitivity_multiplier`（后三项均按每把武器捕获出厂初始值并支持单滑块 `↺` 或「复原武器瞄具」一键恢复），以及 `ADS Toggle` 单击切镜开关。
- **标签页 5「靶场对照」**：
  - 靶场模式（`BULLSEYE_CLEAN` / `DUMMY_RANGE` / `COMBINED`，自动管理假人碰撞隔离）、`清弹孔 [C]`、`扶起假人`、`SCREEN_CENTER [B]` 对照射线、无限弹药、弹孔渲染与角色底层运动 Debug HUD 开关。

## 3. 手感问题速查表（Troubleshooting）

| 常见现象 | 原因定位 | 推荐微调方向 |
| --- | --- | --- |
| **枪身抖得很凶但 2D/3D 弹道没变化** | 调整的是 `Visual Recoil`（纯视觉对照组）或当前处于 `SCREEN_CENTER [B]` / 腰射 | 在「靶场对照」确认射线为 `TRUE_OPTIC_MUZZLE`（按 `B` 切回），并在 ADS 下调节 **`Recoil Gun Kick`** 或 **`Firing Instability`** |
| **开枪太飘、连发压不住** | 外围倍率过高、枪械基准值过大或回正比例过低 | 在「外围调校」拉低垂直/水平/枪跳倍率或点 `↺` 归 `100%`，或在「物理阶段」确认 `view_recovery_ratio = 1.0` |
| **枪身回弹太肉或一直余震** | 弹簧刚度过低或阻尼远低于临界阻尼 $2\sqrt{k}$ | 在「物理阶段」调高弹簧刚度（`280~380`）与阻尼（`20~30`） |
| **开火时镜框贴脸或红点甩出镜外** | `Gun Kick` / `Visual Recoil` 过大或瞳距过小 | 适度降低外围倍率，或在「瞄具开镜」增大 `开镜瞳距`（默认 `10.5cm`） |
| **停火后准星自动回正过头（砸向地面）** | 修改了 `CameraRecoilHolder.consume_manual_input()` 导致压枪未扣除 `recoil_target` | 保持 `consume_manual_input()` 原逻辑；若不希望自动回正，在「物理阶段」将 `view_recovery_ratio` 设为 `0.0` |
| **静止开镜时红点略微游走** | `Aiming Idle Sway`（8 字呼吸 + 高频 Idle Jitter）正常生效 | 按住 `Left Shift` 屏息稳枪，或在「外围调校」点 `Aiming Idle Sway` 的 `Mute` 归零验证静态靶心 |
| **需要假人或角色运动底层参数** | 实验室默认保持简洁标靶首屏，非核心元素隐藏且无碰撞 | 在 `Tab → 靶场对照` 切换为「假人靶场」或开启「角色底层运动 HUD」 |

## 4. 常见扩展入口

### 4.1 如何新增或修改 COD 教学预设
1. 打开 `Scripts/Gunplay/gunplay_presets.gd`，在 `get_presets()` 中编辑或追加字典：指定 `id`、`name`、`short_name`、`color_name`、`decal_color` 与覆盖 6 大核心维度的 `values`（切勿在预设字典中写入 `lab_rng_mode`、`lab_seed` 或 `outer_*_mult`）。
2. 如需修改顶栏预设短标签，同步检查 `Scripts/UI/recoil_lab_topbar.gd` 中的 `short_labels`（保持所有 UI 脚本 `<= 350` 行）。
3. 运行全部 4 套无头测试（退出码均为 `0`）。

### 4.2 如何新增一把模块化武器并接入光学瞄具
参考默认主武器 `Scenes/Weapons/jak_headhunter_carbine.tscn`：
1. **组装模块化武器场景**：在 `Scenes/Weapons/` 下新建 `.tscn`，根节点挂 `Scripts/Weapons/viewmodel_layer_setup.gd`（递归强制全部 `.glb` 子网格 `layers = 2`、`cast_shadow = 0`）。统一使用标准米制 `scale = (1, 1, 1)`，朝向为 **枪口 `-Z`、上方 `+Y`、右方 `+X`**。
2. **添加配件挂载点**：建立 `TopRailMount` / `UnderbarrelMount` / `MuzzleMount` 与枪口标记（`AttackPoint`、`MuzzleFlashSpawner`），实例化 `Scenes/Attachments/` 下的配件；光学瞄具需包含 `LensMesh`（`Shaders/red_dot_parallax.gdshader`）与 `%SightAimPoint`（局部 `-Z` 指向正前方）。
3. **创建武器资源**：在 `Resources/Weapons/` 新建 `WeaponResource`（`.tres`），分配唯一 `weapon_id`，关联 `GunplayProfile`（如 `ar_cod_default_profile.tres`），设置 `pos_val[0]`、`pos_val[1] = Vector3.ZERO` 与 `ads_eye_distance = 0.105`。
4. **挂载并验证**：在 `player_character_scene.tscn` 的 `%WeaponContainer` 下添加 `WeaponSlot` 并加入 `WeaponManager.start_weapons`，运行全部 4 套无头测试确认无回归。

### 4.3 如何修改固定弹道表
1. 编辑 `Resources/Gunplay/ar_fixed_recoil_pattern.tres` 的 `steps: Array[Vector2]`：`Vector2(垂直系数, 水平系数)` 对应连发序号（从 `0` 开始），超出表长后从 `loop_start_index` 循环。
2. 运行全部 4 套无头测试（共 72 项断言，均返回退出码 `0`）：
   - `--headless --path . --script res://Tests/recoil_mode_selftest.gd`
   - `--headless --path . --script res://Tests/recoil_ballistics_integration.gd`
   - `--headless --path . --script res://Tests/mw3_weapon_integration.gd`
   - `--headless --path . --script res://Tests/range_and_ui_integration.gd`
