# 调参手册与扩展指南（TUNING_GUIDE）

本文档提供 **FPS Recoil Lab** 的 sym.gg 6 大核心维度词典、进阶物理参数表、手感排障对照表、标准实验方法，以及新增预设 / 模块化武器 / 修改固定弹道表的操作流程。

## 1. 一级核心 6 维（`Tab → 核心后坐力`）

打开 `Tab` 后右侧主控制台直接展示 6 大核心维度卡片，每张卡片右上角提供 **`Solo`（仅看此维，临时静音其余 5 维并在取消时精确恢复）** 与 **`Mute`（仅归零此维）**，拖动任意滑块时左侧 2D 画布会以 30Hz 实时刷新理论虚线轨迹：

| 维度（英文 / 中文） | 对应 `GunplayProfile` 字段 | UI 量程与极性 | ADS 弹道 | 腰射弹道 | 推荐验证方式 |
| --- | --- | --- | --- | --- | --- |
| **Vertical Recoil / 垂直后坐力** | `view_pitch_deg`（配 `view_pitch_random_deg`） | `0.00 ~ 4.00 °/发`（越大越高） | 真实抬升 | 真实抬升 | 点 `Solo` 观察纯垂直爬升高度与压枪需求 |
| **Horizontal Recoil / 水平后坐力** | `view_yaw_random_deg`（配 `view_yaw_bias_deg`） | `0.00 ~ 2.50 °/发`（越大越宽） | 真实横跳 | 真实横跳 | 切预设 `[4] 高横跳` 或拉高本项，配合 `LIVE_RNG` 3 梭包络看横向离散带 |
| **Recoil Gun Kick / 枪身跳动** | `gun_kick_pitch_deg`（联动 `gun_kick_yaw_deg`） | `0.00 ~ 4.50 °/发`（越大越猛） | **真实偏离** | **忽略（0 影响）** | 点 `Solo` 并分别点左侧 `ADS` / `腰射`：ADS 落点明显上移，腰射落点严格留在靶心 |
| **Firing Aim Stability / 开火稳定性** | `firing_aim_stability`（旁显 `±X.XX°`） | `0% ~ 100%`（**越高越稳**，`100%` = 0 随机偏离） | **真实微抖偏离** | 轻微散布影响 | 对比 `100%` vs `30%`，在 2D 画布上直观看到相对基准路径的发散 |
| **Aiming Idle Sway / 待机晃动** | `idle_sway_scale`（含 8 字呼吸 + 高频 Idle Jitter） | `0.00x ~ 2.50x`（越大越晃） | **真实影响**（`LShift` 屏息压制） | 微弱 | 点 `Solo` 拉至 `2.0x` 观察开镜靶心漂移，按住 `LShift` 验证屏息收束 |
| **Visual Recoil / 纯视觉后坐力** | `visual_recoil_scale`（缩放 Z 后撞与 Roll 滚转） | `0% ~ 250%`（越大震感越强） | **严格 0 影响** | **严格 0 影响** | 在 `0%` 与 `200%` 之间来回拖动：左侧 2D 虚线轨迹纹丝不动（`Δ = 0.000m`），但 3D 枪身撞击与镜头滚转差异巨大 |

### 1.1 4 套内置 COD 教学对照预设（按键 `1–4`）

切换预设**不会覆盖**当前随机源模式（`DETERMINISTIC_SEED` ↔ `LIVE_RNG`），且 4 套预设统一保持 `view_recovery_ratio = 1.0`：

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

## 2. 二级进阶参数（`Tab → 高级物理 & 场地`）

| 分类 | 参数名 | 推荐范围 | 效果说明 |
| --- | --- | --- | --- |
| **IRM / SRM 阶段倍率** | `irm_shots` / `irm_view_mult` / `irm_gun_mult` | `2 ~ 6` / `0.5 ~ 2.0` | 前 N 发首发阶段倍率（`shot_index < irm_shots` 生效） |
| **IRM / SRM 阶段倍率** | `srm_start_shot` / `srm_view_mult` / `srm_gun_mult` | `6 ~ 14` / `0.5 ~ 2.0` | 持续连射阶段倍率（`shot_index >= srm_start_shot` 生效；中间段为 `1.0`） |
| **View Kick 回正** | `view_recovery_delay` / `view_recovery_speed` / `view_recovery_ratio` | `0.04 ~ 0.15s` / `5 ~ 15` / `0.0 ~ 1.0` | 停火延迟回正时间、回正速度与可恢复比例（`1.0` 回到开火前准星，`0.0` 全额永久上爬） |
| **Gun Kick 回正与弹簧** | `gun_center_delay` / `gun_center_speed` / `gun_pos_stiffness` / `gun_rot_stiffness` | `0.03 ~ 0.12s` / `6 ~ 20` / `160 ~ 420` | 枪口弹道偏离回正速度与弹簧刚度/阻尼（临界阻尼约 $2\sqrt{k}$） |
| **射速与散布** | `fire_rate_rpm` / `pattern_spread_scale` | `450 ~ 950` / `0.0 ~ 1.0` | 每分钟射速与基础散布锥倍率 |
| **光学与开镜** | `ads_speed` / `ads_eye_distance` / `ads_zoom_multiplier` / `ads_toggle_mode` | `6 ~ 18` / `0.055 ~ 0.25m`（默认 `0.105m`） | 切镜速度、镜片到眼距、放大倍率与按住/单击切换模式 |
| **靶场与对照开关** | `RangeMode` / `AimRayMode [B]` / 弹药 / Debug HUD | `BULLSEYE_CLEAN` / `DUMMY_RANGE` / `COMBINED` | 切换假人靶场（自动隔离碰撞）、切 `SCREEN_CENTER` 对照射线、切换无限弹药与左上角色底层运动 HUD |

## 3. 手感问题速查表（Troubleshooting）

| 常见现象 | 原因定位 | 推荐微调方向 |
| --- | --- | --- |
| **枪身抖得很凶但 2D/3D 弹道没变化** | 调整的是 `Visual Recoil`（纯视觉对照组）或当前处于 `SCREEN_CENTER [B]` / 腰射 | 确认射线为 `TRUE_OPTIC_MUZZLE`（按 `B` 切回），并在 ADS 下调节 **`Recoil Gun Kick`** 或 **`Firing Aim Stability`** |
| **开枪太飘、连发压不住** | `Vertical/Horizontal Recoil` 或 `Gun Kick` 过高，或回正比例过低 | 在「核心后坐力」降低垂直/水平与枪跳，或在「高级物理 & 场地」确认 `view_recovery_ratio = 1.0` |
| **枪身回弹太肉或一直余震** | 弹簧刚度过低或阻尼远低于临界阻尼 $2\sqrt{k}$ | 在「高级物理 & 场地」调高弹簧刚度（`280~380`）与阻尼（`20~30`） |
| **开火时镜框贴脸或红点甩出镜外** | `gun_kick_pitch_deg` / `visual_recoil_scale` 过大或瞳距过小 | 适度降低 `Gun Kick` / `Visual Recoil`，或在「高级物理 & 场地」增大 `开镜瞳距`（默认 `10.5cm`） |
| **停火后准星自动回正过头（砸向地面）** | 修改了 `CameraRecoilHolder.consume_manual_input()` 导致压枪未扣除 `recoil_target` | 保持 `consume_manual_input()` 原逻辑；若不希望自动回正，将 `view_recovery_ratio` 设为 `0.0` |
| **静止开镜时红点略微游走** | `Aiming Idle Sway`（8 字呼吸 + 高频 Idle Jitter）正常生效 | 按住 `Left Shift` 屏息稳枪，或在「核心后坐力」点 `Aiming Idle Sway` 的 `Mute` 归零验证静态靶心 |
| **需要假人或角色运动底层参数** | 实验室默认保持简洁标靶首屏，非核心元素隐藏且无碰撞 | 在 `Tab → 高级物理 & 场地` 切换为「假人靶场」或开启「角色底层运动 HUD」 |

## 4. 常见扩展入口

### 4.1 如何新增或修改 COD 教学预设
1. 打开 `Scripts/Gunplay/gunplay_presets.gd`，在 `get_presets()` 中编辑或追加字典：指定 `id`、`name`、`short_name`、`color_name`、`decal_color` 与覆盖 6 大核心维度的 `values`（切勿在预设字典中写入 `lab_rng_mode` 或 `lab_seed`）。
2. 如需修改核心控制台预设短标签，同步检查 `Scripts/UI/recoil_core_panel.gd` 中的 `short_labels`（保持脚本 `<= 350` 行）。
3. 运行全部 4 套无头测试（退出码均为 `0`）。

### 4.2 如何新增一把模块化武器并接入光学瞄具
参考默认主武器 `Scenes/Weapons/jak_headhunter_carbine.tscn`：
1. **组装模块化武器场景**：在 `Scenes/Weapons/` 下新建 `.tscn`，根节点挂 `Scripts/Weapons/viewmodel_layer_setup.gd`（递归强制全部 `.glb` 子网格 `layers = 2`、`cast_shadow = 0`）。统一使用标准米制 `scale = (1, 1, 1)`，朝向为 **枪口 `-Z`、上方 `+Y`、右方 `+X`**。
2. **添加配件挂载点**：建立 `TopRailMount` / `UnderbarrelMount` / `MuzzleMount` 与枪口标记（`AttackPoint`、`MuzzleFlashSpawner`），实例化 `Scenes/Attachments/` 下的配件；光学瞄具需包含 `LensMesh`（`Shaders/red_dot_parallax.gdshader`）与 `%SightAimPoint`（局部 `-Z` 指向正前方）。
3. **创建武器资源**：在 `Resources/Weapons/` 新建 `WeaponResource`（`.tres`），分配唯一 `weapon_id`，关联 `GunplayProfile`（如 `ar_cod_default_profile.tres`），设置 `pos_val[0]`、`pos_val[1] = Vector3.ZERO` 与 `ads_eye_distance = 0.105`。
4. **挂载并验证**：在 `player_character_scene.tscn` 的 `%WeaponContainer` 下添加 `WeaponSlot` 并加入 `WeaponManager.start_weapons`，运行全部 4 套无头测试确认无回归。

### 4.3 如何修改固定弹道表
1. 编辑 `Resources/Gunplay/ar_fixed_recoil_pattern.tres` 的 `steps: Array[Vector2]`：`Vector2(垂直系数, 水平系数)` 对应连发序号（从 `0` 开始），超出表长后从 `loop_start_index` 循环。
2. 运行全部 4 套无头测试（共 67 项断言，均返回退出码 `0`）：
   - `--headless --path . --script res://Tests/recoil_mode_selftest.gd`
   - `--headless --path . --script res://Tests/recoil_ballistics_integration.gd`
   - `--headless --path . --script res://Tests/mw3_weapon_integration.gd`
   - `--headless --path . --script res://Tests/range_and_ui_integration.gd`
