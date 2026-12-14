# FPS Recoil Lab 重构蓝图（RECOIL_LAB_REDESIGN_PLAN）

> **文档状态**：**Phase 1–4 已全部落地并通过 4 套无头回归测试（67/67 断言，AC #1–#7 全绿）**。本蓝图现作为长期架构与物理验收基线保留，后续迭代不得破坏以下维度定义、物理耦合与 UI 单文件 `<= 350` 行红线。

## 1. 现状问题与改造目标

### 1.1 当前版本偏离「后坐力实验室」的两大核心问题
1. **枪身抖动与晃动未真实影响弹道**：
   - `ShootManager.get_aim_ray()` 在默认 `pattern_ballistics_decoupled = true` 下通过 `compose_static_chain()` 直接把 `IdleSwayNode` 与 `GunBobNode` 从射线链中剔除，导致待机/移动晃动纯属贴图级视觉动画。
   - `GunKickController` 采用无目标累积的高刚度零点弹簧（`stiffness = 240`, `damping = 18`），在 720 RPM（`~83ms`）发间隔内迅速回弹；且当前 UI 只暴露了 `gun_kickback_z`（沿光轴平移，0 弹道偏移）与 `gun_roll_random_deg`（绕光轴滚转，0 弹道偏移），未暴露 `gun_yaw_random_deg`，导致调枪身参数时模型动得明显、靶面弹道几乎无响应。
2. **UI 重点失焦且单文件严重膨胀**：
   - `Scripts/UI/gunplay_tuning_hud.gd` 已膨胀至 **1,406 行**，将底层弹簧常数、旧参数、靶场杂项与核心后坐力混排，用户无法一眼看到 COD 核心后坐力维度并直观验证每个维度对弹道的影响。

### 1.2 重构后的目标体验
- **对齐 sym.gg / COD（MWII–MWIII）真实机制**：ADS 下严格遵循「瞄点即弹着点（True Point of Aim）」，让 `Viewkick`、`Recoil Gun Kick`（Pitch/Yaw 偏离）、`Firing Aim Stability`、`Aiming Idle Sway` 与 `Gunbob` **全部真实影响弹道**；将 Z 后撞与 Roll 独立为 0 弹道影响的 `Visual Recoil` 对照维度。
- **首屏聚焦 6 大核心维度**：打开 `Tab` 第一眼即见 6 维控制台（带 `Solo` / `Mute` 单维隔离）与同屏 2D 米制落点画布（拖动滑块实时预览 + 一键 3D 实弹 A/B 叠图 + `Live RNG` 3 梭离散包络）。

## 2. sym.gg / COD 后坐力维度体系与精确数学模型

### 2.1 一级核心 6 维（首屏主控制台）

| # | 维度名（英文 / 中文） | UI 单位与量程 | 滑块极性 | ADS 弹道影响 | 腰射弹道影响 | 视觉模型影响 |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | `Vertical Recoil` / 垂直后坐力 | `°/发`（基准 `0% ~ 250%`） | 越大抬升越高 | 真实改变（Viewkick Pitch） | 真实改变（Viewkick Pitch） | 镜头上抬 |
| 2 | `Horizontal Recoil` / 水平后坐力 | `°/发`（基准 `0% ~ 250%`） | 越大横跳越宽 | 真实改变（Viewkick Yaw & Bounce） | 真实改变（Viewkick Yaw & Bounce） | 镜头左右偏移 |
| 3 | `Recoil Gun Kick` / 枪身跳动 | `°/发`（基准 `0% ~ 250%`） | 越大枪口偏离越剧烈 | **真实改变**（枪口 Pitch/Yaw 偏离屏幕中心） | **不影响**（遵循 sym.gg） | 枪身与红点相对镜框剧烈跳动 |
| 4 | `Firing Aim Stability` / 开火瞄准稳定性 | `0% ~ 100%`（旁显等效 `±X.XX°`） | **越高越稳**（`100%` = 零随机偏离） | **真实改变**（逐发相对基准路径的偏离与准星微抖） | 轻微影响连射散布一致性 | 镜内准星高频抖动 |
| 5 | `Aiming Idle Sway` / 瞄准待机晃动 | `°`（基准 `0% ~ 250%`） | 越大呼吸漂移越宽 | **真实改变**（开火期间持续生效，LShift 屏息可压制） | 仅微弱生效 | 8 字呼吸漂移 + 微抖 |
| 6 | `Visual Recoil` / 纯视觉后坐力 | `%`（`0% ~ 250%`） | 越大视觉冲击越强 | **严格为 0**（对照组） | **严格为 0** | Z 轴后撞、Roll 滚转、镜框/画面震动 |

### 2.2 二级进阶参数（收纳至「高级物理 & 场地」页）
- **连射阶段倍率（sym.gg IRM / SRM）**：
  - `irm_shots`（前 N 发，默认 `4`）、`irm_view_mult` / `irm_gun_mult`（首发阶段倍率，默认 `1.0`）
  - `srm_start_shot`（第 M 发起，默认 `8`）、`srm_view_mult` / `srm_gun_mult`（持续连射倍率，默认 `1.0`）
  - 优先级规则：若 `shot_index < irm_shots` 使用 IRM；否则若 `shot_index >= srm_start_shot` 使用 SRM；中间段为 `1.0`。
- **回正速率（Centering Speed）**：`view_recovery_delay`、`view_recovery_speed`、`view_recovery_ratio`、`gun_centering_delay`、`gun_centering_speed`。
- **底层弹簧参数**：`view_stiffness` / `view_damping`、`gun_rot_stiffness` / `gun_rot_damping`、`visual_pos_stiffness` / `visual_pos_damping`。
- **瞄具与实验环境**：`ads_eye_distance`、`ads_zoom_multiplier`、`ads_speed`、`ads_sensitivity_multiplier`、`ads_toggle_mode`、`RangeManager` 模式切换、`SCREEN_CENTER [B]` 传统 FPS 对照模式、无限弹药 / 瞬满弹、左上角底层运动 HUD 开关。

### 2.3 核心物理公式规范（防混淆正交定义）

#### (1) `Viewkick`（`Vertical Recoil` + `Horizontal Recoil`）
由 `CameraRecoilHolder` 驱动：
- `step = recoil_pattern.get_step(shot_index)`（`step.x` 垂直归一化曲线，`step.y` 水平基准曲线）。
- `phase_v = get_burst_view_multiplier(shot_index)`（IRM / SRM）。
- `pitch_deg = vertical_recoil_deg * step.x * phase_v`
- `yaw_deg = horizontal_recoil_bias_deg + horizontal_recoil_deg * step.y * phase_v`
- 保留现有的永久爬升 / 可恢复拆分（`view_recovery_ratio`）与 `consume_manual_input()` 手动压枪抵消。

#### (2) `Recoil Gun Kick`（独立 Pitch/Yaw 偏离累积，与 `Visual Recoil` 彻底解耦）
在 `GunKickController` 中拆分为**两套独立状态**：
1. **弹道枪跳状态（`aim_offset_spring: SpringDamper3D`，仅使用 Pitch X 与 Yaw Y，Z 恒为 0）**：
   - 维护目标偏离角 `gun_aim_target: Vector2`（弧度：`x = pitch`, `y = yaw`）。
   - 每发开火注入脉冲与偏移累积：
     - `phase_g = get_burst_gun_multiplier(shot_index)`
     - `gk_pitch = gun_kick_pitch_deg * (0.65 + 0.35 * max(step.x, 0.0)) * phase_g`
     - `gk_yaw = -gun_kick_yaw_deg * (0.55 * step.y + 0.45 * jitter_gk_yaw) * phase_g`
     - `gun_aim_target` 累加本次 `gk_pitch / gk_yaw`（受 `gun_max_pitch_deg` / `gun_max_yaw_deg` 钳位），同时对 `aim_offset_spring` 施加瞬时弹性速度脉冲，确保连发期间枪口持续偏离屏幕中心并有明显跳动感。
   - 停火或发间回正：经 `gun_centering_delay`（默认 `0.04s`）后，`gun_aim_target` 按指数速率 `gun_centering_speed`（默认 `11.0`）衰减回 `Vector2.ZERO`。
2. **纯视觉后坐状态（`visual_pos_spring` + `visual_roll_spring`）**：
   - 受 `visual_recoil_scale` 缩放（`0.0` = 完全关闭纯视觉后撞与滚转）。
   - 仅驱动本地 `+Z` 后撞（`gun_kickback_z * visual_recoil_scale`，含 `ads_eye_distance` 近裁剪安全限位）、微幅纯视觉 `Roll`（绕光轴 `Z` 旋转，不改变 `-Z` 前向向量）及可选的相机纯 `Roll` 颤动。
   - **零弹道不变量**：`visual_pos_spring` 与 `visual_roll_spring` 不得改变瞄具光轴前向向量 `-basis.z`；且计算射线时仅读取不含纯视觉偏移的光学锚点变换（或确保纯视觉节点严格挂载在 `SightAimPoint` 之后 / 只含 Z 平移与绕 Z 轴 Roll）。

> **实现要点（零误差防渗漏）**：推荐将纯视觉后撞与 Roll 放到 `SightAimPoint` 同级或通过节点分层隔离，使 `SightAimPoint` 仅继承 `WeaponBase → IdleSwayNode → GunBobNode → GunKickAimNode（含 Pitch/Yaw + Firing Aim Stability 抖动）`，而武器网格挂在 `GunKickVisualNode（Z 后撞 + Roll）` 下，或者在射线计算中仅剔除 `GunKickVisualNode` 的 Z/Roll。这样可以数学上 100% 保证 `Visual Recoil` 在 0% 与 250% 下弹着点坐标完全一致（误差 `< 1e-4 m`）。

#### (3) `Firing Aim Stability`（开火瞄准稳定性）
- 内部不稳定度系数：`instability = 1.0 - clampf(firing_aim_stability, 0.0, 1.0)`。
- 等效半角标尺（供 UI 旁显 `±X.XX°`）：`fas_dev_deg = firing_aim_max_dev_deg * instability`（建议基准 `firing_aim_max_dev_deg = 0.85°`，默认 `firing_aim_stability = 0.80` → 等效 `±0.17°`）。
- 作用机制：
  - 每发在 `GunKickAimNode` 注入受 `fas_dev_deg` 控制的逐发 Pitch/Yaw 随机偏离（驱动镜内红点跳偏 + 真实射线偏移），并叠加一层开火期微幅散布锥，**让稳定性差时不仅弹孔发散，镜内红点也会同步乱跳**；当 `firing_aim_stability = 1.0`（`100%`）时，该项偏离严格归零。

#### (4) `Aiming Idle Sway`（瞄准待机晃动）
- 由 `IdleSwayController` 驱动 8 字利萨茹 + `FastNoiseLite` 呼吸漂移 + 微幅高频 `Idle Jitter`。
- **开火期间绝不暂停**，全程保留在 ADS 射线链中，真实影响首发与连射落点；按住 `Left Shift` 屏息时乘以 `hold_breath_multiplier`（默认 `0.02`）。
- 新增 `reset_phase(seed: int)` 接口：在确定性实验模式下，每次新连射（或 `LiveRecoilTester` 开始）将时间相位与噪声采样起点重置到 `seed` 推导出的确定性初值，确保两轮同参连射的晃动轨迹完全复现。

#### (5) ADS vs 腰射射线判定（`ShootManager.get_aim_ray()`）
- **彻底移除** `pattern_ballistics_decoupled` 与 `compose_static_chain()` 中剔除 `IdleSwayNode` / `GunBobNode` 的旧逻辑。
- `AimRayMode.TRUE_OPTIC_MUZZLE`（默认）：
  - **腰射（`ads_alpha <= 0.01`）**：遵循 sym.gg 规则，以主相机中心 `-camera.global_basis.z` 为基准（受 `Viewkick` 影响、**不受 `Gun Kick` 影响**），叠加腰射散布锥。
  - **开镜（`ads_alpha >= 0.99`）**：从相机原点指向 `sight_aim_point.global_position + (-sight_aim_point.global_basis.z) * 100.0`（完整包含 `Viewkick + Gun Kick Pitch/Yaw + Firing Aim Stability + Aiming Idle Sway + Gunbob`，不含纯 `Visual Recoil` 偏转）。
  - **开镜过渡中（`0.01 < ads_alpha < 0.99`）**：在腰射方向与 ADS 光学方向间按 `ads_alpha` 球面插值（`slerp` / normalized `lerp`）。
- `AimRayMode.SCREEN_CENTER`（`B` 键 / 高级页开关）：始终沿主相机正中心发射，作为「忽略枪跳与晃动的传统 FPS 对照模式」。

#### (6) 统一随机源模式（`Deterministic Lab Seed` vs `Live RNG`）
- 取代旧 `RecoilMode { FIXED_PATTERN, RANDOM }` 的心智割裂，升级为：
  - `LabRngMode { DETERMINISTIC_SEED, LIVE_RNG }`（默认 `DETERMINISTIC_SEED`，`V` 键一键切换）。
  - `lab_seed: int = 1337`（固定种子）。
- **确定性种子模式**：`DeterministicJitter` 以 `(lab_seed, shot_index, channel)` 为输入生成所有逐发抖动（Viewkick 细微随机、Gun Kick Yaw/Pitch 偏离、Firing Aim Stability 偏离与散布）；每轮新连射自动重置 `shot_index = 0` 与 `IdleSwayController` 相位，保证**全物理真实耦合下依然 100% 逐发可复现**。
- **真随机模式（`LIVE_RNG`）**：所有偏离与 `IdleSway` 相位使用真 `RandomNumberGenerator`，用于观察真实实战离散分布。

## 3. 4 套 COD 教学对照预设（`GunplayPresets`）

所有预设仅覆写后坐力与手感参数，**不覆盖** `lab_rng_mode`，并配一键「恢复当前预设基准」按钮：

| 快捷键 | 预设名称 | 弹孔色 | 教学对比意图 | 关键维度特征 |
| --- | --- | --- | --- | --- |
| `1` | `1. MWIII 均衡基准` | 蓝 | 默认 A/B 对照基准线 | 6 维均衡：`Vertical ~1.25°`, `Horizontal ~0.40°`, `Gun Kick ~1.10°`, `FAS 82%`, `Idle Sway 1.0x`, `Visual 100%` |
| `2` | `2. MWII 强视觉+强枪跳` | 绿 | 突出体验 `Gun Kick` 拉偏红点与 `Visual Recoil` 压迫感 | 适中 `Vertical/Horizontal`，高 `Gun Kick (~2.6°)` + 高 `Visual Recoil (180%)`，较慢 `gun_centering_speed` |
| `3` | `3. 激光稳枪流` | 青 | 对比极高 `Firing Aim Stability` + 低 `Idle Sway` 带来的紧致落点 | `Vertical ~0.85°`, `Horizontal ~0.20°`, `Gun Kick ~0.55°`, `FAS 96%`, `Idle Sway 0.25x`, `Visual 60%` |
| `4` | `4. 高水平横跳型` | 紫 | 对比难以手动压枪的横向摆动与低稳定性离散 | 较高 `Horizontal (~1.15°)` + 低 `FAS (45%)` + 强 `Gun Kick Yaw`，`Live RNG` 3 梭包络明显变宽 |

## 4. 实验台 UI 信息架构与 5 模块代码拆分

### 4.1 布局结构
- **常驻极简顶栏（未开 `Tab` 时）**：仅保留 2 行紧凑信息——当前武器、当前预设（若改动标「自定义」）、随机源模式（`确定性种子` / `Live RNG`）、当前被 `Solo` 或 `Mute` 的维度标签（高亮防遗忘），以及快捷键提示 `[Tab]实验台 [1-4]预设 [V]随机源 [C]清孔`。
- **展开实验台（按 `Tab`，左右双栏同屏联动）**：
  - **右侧主栏 — 「核心后坐力控制台（Core Recoil Lab）」**：
    - 顶部：4 套预设快捷按钮 + `重置基准` + 武器切换条 + `确定性种子 / Live RNG [V]` 开关。
    - 主体：**6 个 sym.gg 核心维度卡片/行**，每行严格统一结构：
      `[维度中英文名] [Solo 仅看] [Mute 归零] | [宽量程滑块] [实时物理数值（FAS 附 ±X.XX°）]`
      - 点击某行 `Solo`：记录其余 5 维当前值并临时静音归零（高亮该行 `Solo` 态），再次点击恢复全部原值。
      - 点击某行 `Mute`：仅将该维临时归零并记忆原值，再次点击恢复。
      - 切换预设或点重置时自动清除 `Solo / Mute` 临时态。
    - 二级标签「**高级物理 & 场地**」：折叠/分区收纳 `IRM / SRM`、`Centering Speed`（View & Gun）、底层弹簧刚度/阻尼、开镜瞳距/倍率、靶场模式（标靶/假人/附加物）、`SCREEN_CENTER [B]` 对照模式、弹药与底层运动 HUD 开关。
  - **左侧联动栏 — 「2D 落点对比画布（Recoil Compare）」**：
    - 顶部控制条：距离（`15m / 25m / 40m`）、发数（`10 / 20 / 30`）、姿态（`ADS / 腰射`）。
    - 主操作按钮：`实弹对比打靶`（走 `LiveRecoilTester` 真实 3D 连射并固化为 A/B 实弹层）；`Live RNG` 模式下额外激活 `连测 3 梭包络` 按钮；`清空记录`。
    - 画布层（`RecoilCompareCanvas`）：
      1. **实时理论预览层（虚线/半透明点）**：拖动右侧任意滑块时通过 `RecoilTargetSimulator` 节流（~30Hz）即时重算并刷新预览，**立刻展现因果**（拖 `Visual Recoil` 落点不动，拖 `Gun Kick` / `FAS` / `Horizontal` 落点实时移动）。
      2. **实弹 A（上次）vs 实弹 B（本次）叠图层**：同米制比例尺网格 + 编号弹点 + 逐发差异连线 + 底部量化指标条（组高 `H`、组宽 `W`、逐发均偏 `Avg Δ`、散射半径 `R90`）。
      3. **3 梭包络层（`Live RNG` 模式）**：同屏绘制 3 轮不同透明度的连射轨迹与外包络范围，直观呈现 `Firing Aim Stability` 与 `Aiming Idle Sway` 的离散影响。

### 4.2 `gunplay_tuning_hud.gd` 拆分为 5 个聚焦模块（单文件上限 `<= 350` 行）

| 目标文件 | 职责 | 行数预算 |
| --- | --- | --- |
| `Scripts/UI/recoil_lab_hud.gd` | 总协调器（CanvasLayer）、极简顶栏、全局快捷键（`Tab`/`Esc`/`1-4`）与子面板信号路由；保留或平滑替换场景中的 `GunplayTuningHUD` 节点挂载 | `<= 280` |
| `Scripts/UI/recoil_core_panel.gd` | 6 大 sym.gg 核心维度行、宽量程滑块、`Solo`/`Mute` 状态机与值恢复、4 套预设条与基准重置 | `<= 350` |
| `Scripts/UI/recoil_advanced_panel.gd` | 次级标签页：IRM/SRM、View/Gun Centering、底层弹簧参数、瞄具瞳距、RangeManager 与 Debug 开关 | `<= 320` |
| `Scripts/UI/recoil_compare_panel.gd` | 左侧对比栏：距离/发数/姿态控制、滑块联动实时预览调度、`LiveRecoilTester` 触发与 3 梭包络流程、量化指标显示 | `<= 300` |
| `Scripts/UI/recoil_lab_theme.gd` | 纯静态主题工厂：统一 `SystemFont` 中文支持、高对比极简实验室配色、滑块/Solo/Mute/复选框样式生成 | `<= 200` |
| `Scripts/UI/recoil_compare_canvas.gd`（现有升级） | 2D 米制画布绘制：新增实时预览层与 3 梭离散包络渲染 | `<= 350` |

> 迁移完成后删除（或仅保留薄转发壳后清理）原 1,406 行的 `Scripts/UI/gunplay_tuning_hud.gd`，并同步更新 `player_character_scene.tscn` 与测试引用。

## 5. `GunplayProfile` 数据字段迁移表

- **新增字段**：
  - `lab_rng_mode: LabRngMode = LabRngMode.DETERMINISTIC_SEED`（替代 `recoil_mode` 或作为新语义枚举并兼容序列化）
  - `lab_seed: int = 1337`
  - `gun_kick_pitch_deg: float` / `gun_kick_yaw_deg: float` / `gun_centering_delay: float = 0.04` / `gun_centering_speed: float = 11.0` / `gun_max_yaw_deg: float = 5.5`
  - `firing_aim_stability: float = 0.82`（`0.0 ~ 1.0`） / `firing_aim_max_dev_deg: float = 0.85`
  - `visual_recoil_scale: float = 1.0`（统一缩放 Z 后撞与 Roll 视觉幅度）
  - `irm_shots: int = 4` / `irm_view_mult: float = 1.0` / `irm_gun_mult: float = 1.0`
  - `srm_start_shot: int = 8` / `srm_view_mult: float = 1.0` / `srm_gun_mult: float = 1.0`
- **移除字段**：
  - `pattern_ballistics_decoupled`（彻底移除，不再硬剔除射线晃动）
  - `pattern_visual_jitter`（由 `firing_aim_stability` 与 `visual_recoil_scale` 清晰替代）
- **保留并重映射字段**：
  - `view_pitch_deg` → `Vertical Recoil`；`view_yaw_random_deg` / `view_yaw_bias_deg` → `Horizontal Recoil`；`idle_sway_scale` → `Aiming Idle Sway`；`gun_kickback_z` / `gun_roll_random_deg` / `view_roll_deg` → 受 `visual_recoil_scale` 统一缩放的视觉基准。

## 6. 分阶段施工计划（每阶段结束必跑 4 套无头测试）

1. **Phase 1 — 物理核心与 ADS/腰射弹道重构**：
   - 更新 `GunplayProfile` 与 `ar_cod_default_profile.tres`。
   - 重构 `GunKickController`（分离弹道 Pitch/Yaw 偏离累积状态与纯视觉 Z/Roll 状态）。
   - 为 `IdleSwayController` 增加 `reset_phase(seed)` 与微幅 `Idle Jitter`。
   - 更新 `CameraRecoilHolder`（接入 IRM/SRM 与统一 `DeterministicJitter(lab_seed, shot_index, ch)`）。
   - 重构 `ShootManager.get_aim_ray()`（移除 `pattern_ballistics_decoupled` 剔除链，落地 ADS True POA 与 Hipfire 忽略 Gun Kick）。
2. **Phase 2 — 4 套预设、数学模拟器与实弹测试同步**：
   - 更新 `GunplayPresets` 为 4 套 COD 教学对照预设（更新 `1–4` 快捷键映射）。
   - 更新 `RecoilTargetSimulator` 使其数学 1:1 镜像 Phase 1 新物理（含 `Gun Kick` 偏离、`Firing Aim Stability`、`Idle Sway`、IRM/SRM、ADS/腰射差异及 3 梭包络）。
   - 更新 `LiveRecoilTester`：每次测试前重置 `lab_seed` 与 `IdleSway` 相位；支持 `Live RNG` 3 梭连续测试。
3. **Phase 3 — 实验台 UI 5 模块重构与 2D 实时预览**：
   - 拆分创建 `recoil_lab_hud.gd`、`recoil_core_panel.gd`、`recoil_advanced_panel.gd`、`recoil_compare_panel.gd`、`recoil_lab_theme.gd`。
   - 实现 6 维 `Solo / Mute` 隔离开关、滑块拖动实时 2D 理论预览、实弹 A/B 叠图与 3 梭包络绘制。
   - 接入 `player_character_scene.tscn`，验证每份 UI 脚本 `<= 350` 行。
4. **Phase 4 — 回归测试升级与文档同步**：
   - 按第 7 节验收矩阵升级 `Tests/` 下全部 4 套无头测试脚本并跑通（退出码全为 `0`）。
   - 同步更新 `AGENTS.md`、`docs/ARCHITECTURE.md`、`docs/TUNING_GUIDE.md`、`README.md` 与 `.agent/rules/`，将重构蓝图标注为已落地。

## 7. 强制验收断言矩阵（Acceptance Criteria）

重构完成交付前，全部 4 套无头测试必须覆盖并全部通过以下硬断言：

1. **Gun Kick 真实改变 ADS 弹道**：固定 `Vertical = 0`、`Horizontal = 0`、`Idle Sway = 0`、`FAS = 100%`，仅开启 `Recoil Gun Kick`（`> 0`）连续射击，ADS 落点序列与基准原点必须产生显著非零位移（验证枪跳真正影响弹道）。
2. **Visual Recoil 严格 0 弹道影响**：对比 `visual_recoil_scale = 0.0` 与 `visual_recoil_scale = 2.0` 的同一轮确定性连射，逐发弹着点坐标误差必须 `< 0.001m`（验证纯视觉完全不渗漏到弹道）。
3. **Hipfire 忽略 Gun Kick**：在 `ads_alpha = 0` 且仅开启 `Gun Kick`（`Viewkick = 0`、无散布）时，腰射射线方向不受 `Gun Kick` 偏移影响（对齐 sym.gg）。
4. **Aiming Idle Sway & Firing Aim Stability 真实影响 ADS 弹道**：
   - 开启 `Aiming Idle Sway`（非零）相对归零时，ADS 射线随时间发生真实偏移（不再被静态链剔除）。
   - 降低 `Firing Aim Stability`（如 `100%` → `30%`）后，连射逐发相对基准弹道的均方偏差显著增大。
5. **确定性种子严格复现**：在全 6 维开启且 `lab_rng_mode = DETERMINISTIC_SEED` 下，两次复位后连射的 30 发弹着点逐发误差 `< 0.001m`。
6. **UI 模块化与 Solo/Mute 行为**：
   - `Solo` 任一维度会将其余 5 维临时归零，取消 `Solo` 后 6 维精确恢复原值；`Mute` 单维归零与恢复正确。
   - 拖动任一核心滑块会刷新 2D 预览数据；4 套预设切换不改变 `lab_rng_mode`；5 个新 UI 模块均已拆分且单文件 `<= 350` 行。
7. **已有基线不退化**：默认武器仍为 `JAK Headhunter`（`id = 6`，3 配件完整、`layers = 2`、`cast_shadow = 0`）、默认靶场仍为 `BULLSEYE_CLEAN`（假人与杂项无碰撞）、默认瞳距 `0.105m`。
