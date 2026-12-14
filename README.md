# FPS Recoil Lab (`fps-demo-v-0.1`)

基于 **Godot 4.7.2**（`Forward Plus` + `Jolt Physics`）的 **COD（sym.gg 标准）风格 FPS 后坐力与枪械手感实验室**。

本项目专注于**6 大核心后坐力维度正交拆解、ADS 真实瞄点即弹着点（True POA）物理验证、100% 基准外围调校 + Solo/Mute 单维隔离与实时 2D/3D 实弹叠图对比**，而非完整 FPS 游戏玩法。进场景即为干净的标靶实验场，配合 5 标签页视口自适应实验台、800 发分色弹孔池与 3 梭随机离散包络工具，直观体验每个参数对真实弹道与视觉枪感的影响。

## 核心实验能力

- **100% 基准 6 维外围调校 + 5 标签页清晰分类（配 `Solo` / `Mute` 与单滑块一键复原）**：右侧实验台配备常驻顶栏（`JAK Headhunter` / `AssaultRifle` 双武器切换 + 4 预设/重置 + 随机源切换）与 5 个分类标签页（`外围调校` / `后坐力值` / `物理阶段` / `瞄具开镜` / `靶场对照`）。首页以 `100%` 为基线直接调节 6 维外围倍率并旁显实际生效值，`Solo`/`Mute` 仅作用于外围层不篡改基准值；全面板每个滑块均支持尾部 `↺` 钮与右键一键复原，且抽屉自适应视口不溢出。
- **ADS 真实弹道耦合 vs 纯视觉零渗漏**：ADS 下不仅镜头 `Viewkick`，**`Recoil Gun Kick`（Pitch/Yaw 累积偏离）、`Firing Aim Stability`、`Aiming Idle Sway`（8 字呼吸 + 高频 Idle Jitter）与 `Gunbob` 均真实影响弹道**；腰射忽略 `Gun Kick`（对齐 sym.gg）；`Visual Recoil`（Z 轴后撞与 Roll 滚转）作为独立对照组保持严格 `0.000m` 弹道影响。
- **双随机源模式（`DETERMINISTIC_SEED` ↔ `LIVE_RNG`）**：默认 `DETERMINISTIC_SEED`（`lab_seed = 1337`）在全物理耦合下通过 `WeaponManager.reset_burst_state()` 重置连发与呼吸相位，实现 30 发逐发 100% 可复现；按 `V` 切至 `LIVE_RNG` 体验真随机并使用「⚡ 连测3梭包络」查看离散带宽。
- **4 套 COD 教学对照预设 + 实时 2D 预览与 3D 实弹叠图**：内置 4 套典型 COD 预设（`1. MWIII 均衡基准`、`2. MWII 强视觉+强枪跳`、`3. 激光稳枪流`、`4. 高水平横跳型`）；拖动任意滑块时左侧 `RecoilCompareCanvas` 以 30Hz 联动刷新理论虚线轨迹，并支持一键触发 `LiveRecoilTester` 真实 3D 打靶生成 A/B 叠图与 `H / W / R90 / Δ` 量化指标。
- **3D 光学准直红点视差 & 模块化 MW3 武器**：默认搭载 `JAK Headhunter Carbine`（无框青色视差红点、伞绳握把、消音器）与对照步枪 `AssaultRifle`，在独立 ViewModel 视口层（`layers = 2`、`cast_shadow = 0`）呈现 100m 准直视差准星。

## 快速启动

本仓库包含 `Assets/MW3` 武器资产子模块，首次克隆或更新请同步拉取子模块：

```bash
git clone --recurse-submodules https://github.com/Apophis3158/fps-demo-v-0.1.git
# 若已普通克隆，执行：
git submodule update --init --recursive
```

使用 **Godot 4.7.2** 打开项目根目录并运行主场景（`template_map_scene.tscn`）。

## 常用实验键位

| 按键 | 功能 |
| --- | --- |
| `左键` / `右键` | 开火 / 开镜（ADS，可在「瞄具开镜」切为单击切换）；在实验台内右键点击任意滑块可一键复原 |
| `Tab` / `Esc` | 打开 / 关闭模块化双停靠实验台（左 2D 对比画布 + 右 5 标签页控制台） |
| `1` / `2` / `3` / `4` | 切换 4 套 COD 教学预设（均衡基准 / 强视觉+强枪跳 / 激光稳枪 / 高水平横跳，同时归零外围倍率至 100%） |
| `V` | 切换随机源模式（`DETERMINISTIC_SEED` 确定性种子 ↔ `LIVE_RNG` 真随机） |
| `B` | 切换判定射线（真实瞄具/枪口 `TRUE_OPTIC_MUZZLE` ↔ 屏幕中心对照 `SCREEN_CENTER`） |
| `C` / `R` | 清空场景弹孔 / 瞬间满弹 |
| `Left Shift` | 移动时奔跑；ADS 开镜时屏息稳枪（禁止奔跑） |
| `Ctrl` / `滚轮` | 蹲伏 / 在 `JAK Headhunter` 与 `AssaultRifle` 之间切枪 |

## 无头回归测试（CLI）

在项目根目录使用 Godot 4.7.2 控制台可执行文件运行全部 4 套验证脚本（共 72 项断言，退出码均为 `0`）：

```powershell
# 1. 后坐力物理核、外围倍率层、IRM/SRM、FAS、Idle Jitter 与确定性自测（18 项断言）
H:\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://Tests/recoil_mode_selftest.gd

# 2. 真实场景 6 维弹道耦合与 AC #1–#5 验收测试（6 项断言）
H:\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://Tests/recoil_ballistics_integration.gd

# 3. MW3 JAK Headhunter、3 配件、2 武器槽位与 5 标签页基线验证（16 项断言，AC #7）
H:\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://Tests/mw3_weapon_integration.gd

# 4. 靶场、4 预设、10 模块 UI（<=350 行）、防溢出、Solo/Mute、滑块复原与 3 梭实弹包络验证（32 项断言，AC #6 + 首发靶心/零倍率/模拟实弹一致性）
H:\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://Tests/range_and_ui_integration.gd
```

## 文档导航

- `docs/RECOIL_LAB_REDESIGN_PLAN.md`：sym.gg 6 维后坐力重构原始蓝图与验收矩阵（Phase 1–4 已落地）
- `docs/PRODUCT_SPEC.md`：后坐力实验室定位、核心实验闭环、设计标尺与非目标红线
- `docs/ARCHITECTURE.md`：单帧管线时序、双层外围倍率 + 6 维解耦物理、1:1 模拟器、10 模块 UI 与 MW3 武器装配架构
- `docs/TUNING_GUIDE.md`：100% 基准 6 维外围调校与 5 标签页参数词典、手感排障表、新增预设 / 武器 / 弹道表步骤
- `AGENTS.md` / `GEMINI.md` / `.agent/rules/`：面向 Codex 与 Antigravity 的 AI 协作规范与防跑偏约束
