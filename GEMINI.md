# GEMINI.md — FPS Recoil Lab

本仓库采用 **单一事实来源（Single Source of Truth）** 文档结构，开始任何分析、设计或编码前，请按顺序阅读：

1. `AGENTS.md`（总控规范、环境与测试清单、现状文件速查、节点树与技术不变量）
2. `docs/PRODUCT_SPEC.md`（产品核心定位：**COD / sym.gg 标准 FPS 后坐力实验室**，含设计原则与非目标红线）
3. `docs/RECOIL_LAB_REDESIGN_PLAN.md`（sym.gg 6 维物理公式、模块化 UI 与验收矩阵原始蓝图，Phase 1–4 已落地）
4. 按需查阅 `docs/ARCHITECTURE.md` 或 `docs/TUNING_GUIDE.md`

## 快速防跑偏备忘

- **定位**：本项目是「COD / sym.gg 风格 FPS 后坐力实验室」，核心是让用户以 `100%` 为基准通过外围倍率调节 6 大核心维度（`Vertical Recoil`、`Horizontal Recoil`、`Recoil Gun Kick`、`Firing Instability / FAS`、`Aiming Idle Sway`、`Visual Recoil`）并在次级标签页细调枪械实际基准值，体验其对真实弹道与观感的正交影响，**不是**完整 FPS 游戏原型。
- **物理真相红线**：ADS 下 `Gun Kick`（Pitch/Yaw）、`Firing Aim Stability`、`Aiming Idle Sway` 必须真实影响弹道，腰射忽略 `Gun Kick`，`Visual Recoil`（Z/Roll）严格 0 弹道影响；确定性复现走统一 `lab_seed` + `reset_burst_state()` 相位重置，严禁再用射线链硬剔除晃动。
- **UI 模块化红线**：`Scripts/UI/` 已拆分为 10 个协作模块（`RecoilLabHUD`、`RecoilLabTopbar`、`RecoilCorePanel`、`RecoilValuesPanel`、`RecoilPhysicsPanel`、`RecoilOpticPanel`、`RecoilRangePanel`、`RecoilComparePanel`、`RecoilLabTheme` 与 `RecoilCompareCanvas`），**单文件严格 `<= 350` 行**（由自动化测试守护），严禁重新堆砌千行单体 UI。
- **必跑验证**：任何脚本/场景/资源改动后，必须用 `H:\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script <test>` 跑完 `Tests/` 下的**全部 4 套测试（72 项断言）**，并同步更新文档。
