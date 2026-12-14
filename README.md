# FPS Recoil Lab (`fps-demo-v-0.1`)

基于 **Godot 4.7.2**（`Forward Plus` + `Jolt Physics`）的 **COD 风格 FPS 后坐力与枪械手感实验室**。

本项目专注于**枪械后坐力物理、镜头/枪身/红点视差解耦、固定与随机弹道可复现对比**，而非完整 FPS 游戏玩法。进场景即为干净的标靶实验场，配合实时调参台、800 发分色弹孔池与实弹重叠打靶对比工具，方便快速验证手感变量。

## 核心实验能力

- **镜头后坐（View Kick）与枪身视觉震动（Gun Kick）解耦**：亚步长（`1/240s`）二阶弹簧阻尼求解，支持延迟自动回正、手动压枪抵消与枪身 6-DoF 视觉扭动。
- **固定弹道（默认）与随机后坐力双模式**：默认 `FIXED_PATTERN` 通过 30 发 S 形弹道表 + `DeterministicJitter` 8 通道确定性哈希 + 静态武器链弹道解耦，在保留完整视觉枪感的同时实现逐发落点复现；按 `V` 可随时切换 `RANDOM`。
- **3D 光学准直红点视差**：`Shaders/red_dot_parallax.gdshader` 在独立 ViewModel 视口层（`layers=2`）模拟 100m 准直视差准星，默认搭载 MW3 `JAK Headhunter Carbine`（含无框青色红点、伞绳握把、消音器）。
- **实弹靶场与 2D 米制对比画布**：默认简洁标靶靶场（15m / 25m / 40m，假人与杂项默认隐藏且无碰撞），内置 3 套差异鲜明的对比预设、`BulletDecalPool` 分色弹孔，以及「后坐力对比打靶」面板（默认真实连射采样 `LiveRecoilTester` + 2D 米制叠图 `RecoilCompareCanvas`，备选快速数学模拟 `RecoilTargetSimulator`）。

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
| `左键` / `右键` | 开火 / 开镜（ADS，可在调参台切为单击切换） |
| `Tab` | 打开 / 关闭实验调参台与「后坐力对比打靶」面板 |
| `1` / `2` / `3` | 切换 3 套对比预设（MW2019 均衡 / MWII 强视觉 / 重型高后坐） |
| `V` | 切换弹道模式（固定弹道 `FIXED_PATTERN` ↔ 随机后坐 `RANDOM`） |
| `B` | 切换判定射线（真实枪口/红点射线 `TRUE_OPTIC_MUZZLE` ↔ 屏幕中心 `SCREEN_CENTER`） |
| `C` / `R` | 清空场景弹孔 / 瞬间满弹 |
| `Left Shift` | 移动时奔跑；ADS 开镜时屏息稳枪（禁止奔跑） |
| `Ctrl` / `滚轮` | 蹲伏 / 切换武器槽位 |

## 无头回归测试（CLI）

在项目根目录使用 Godot 4.7.2 控制台可执行文件运行全部 4 套验证脚本（退出码 `0` 表示全部通过）：

```powershell
# 1. 双模式后坐力与确定性自测（16 项断言）
H:\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://Tests/recoil_mode_selftest.gd

# 2. 真实场景弹道与待机晃动解耦验证（2 项检查）
H:\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://Tests/recoil_ballistics_integration.gd

# 3. MW3 JAK Headhunter 与 3 配件集成验证（16 项断言）
H:\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://Tests/mw3_weapon_integration.gd

# 4. 简洁标靶靶场、瞳距与调试 UI 集成验证（24 项断言）
H:\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://Tests/range_and_ui_integration.gd
```

## 文档导航

- `docs/RECOIL_LAB_REDESIGN_PLAN.md`：已批准的 sym.gg 6 维后坐力重构蓝图（物理公式、UI 5 模块拆分与验收矩阵）
- `docs/PRODUCT_SPEC.md`：后坐力实验室定位、核心实验闭环、设计标尺与非目标红线
- `docs/ARCHITECTURE.md`：单帧管线时序、弹簧阻尼数学、解耦算法、MW3 武器装配与打靶对比架构
- `docs/TUNING_GUIDE.md`：参数词典、手感排障表，以及新增预设 / 武器 / 弹道表的标准流程
- `AGENTS.md` / `GEMINI.md` / `.agent/rules/`：面向 Codex 与 Antigravity 的 AI 协作规范与防跑偏约束
