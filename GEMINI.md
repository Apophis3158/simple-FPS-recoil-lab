# GEMINI.md — FPS Recoil Lab

本仓库采用 **单一事实来源（Single Source of Truth）** 文档结构，开始任何分析、设计或编码前，请按顺序阅读：

1. `AGENTS.md`（总控规范、环境与测试清单、文件速查、节点树与技术不变量）
2. `docs/PRODUCT_SPEC.md`（产品核心定位：**FPS 后坐力实验室**，含设计原则与非目标红线）
3. 按任务类型按需查阅 `docs/ARCHITECTURE.md` 或 `docs/TUNING_GUIDE.md`

## 快速防跑偏备忘

- **定位**：本项目是「COD 风格 FPS 后坐力与枪械手感实验室」，核心闭环是「调参 → 实弹体感 → 解耦观测 → 量化落点对比」，**不是**完整 FPS 游戏原型。
- **先对齐再大改**：遇到模糊需求、新功能扩展、UI 大改或 3+ 文件重构，先简述方案和范围确认，再动手写代码。
- **模块纪律**：新代码放根目录 `Scripts/`、`Scenes/`、`Resources/`、`Tests/`；`Scripts/UI/gunplay_tuning_hud.gd` 已达 1,406 行，严禁继续往单文件堆新 UI。
- **必跑验证**：任何脚本/场景/资源改动后，必须用 `H:\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script <test>` 跑完 `Tests/` 下的**全部 4 套测试**（`recoil_mode_selftest.gd`、`recoil_ballistics_integration.gd`、`mw3_weapon_integration.gd`、`range_and_ui_integration.gd`），并同步更新过时文档。
