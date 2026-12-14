---
trigger: always_on
description: FPS Recoil Lab core product positioning, anti-drift boundaries, and mandatory workflow for Antigravity agents.
---

# Recoil Lab Agent Guardrails

1. **先读权威上下文**：处理本仓库任何任务前，必须先读取 `AGENTS.md` 与 `docs/PRODUCT_SPEC.md`（架构改动补读 `docs/ARCHITECTURE.md`，调参/资产改动补读 `docs/TUNING_GUIDE.md`）。
2. **锚定「后坐力实验室」定位**：
   - 一切设计、UI、靶场与参数机制优先服务于「**变量可控 → 实弹体感 → 解耦观测 → 量化落点对比**」。
   - **严禁主动跑偏到普通 FPS 游戏玩法**（不擅自增加敌人 AI、血量伤害循环、击杀计分、经济/关卡系统、多人联机，也不把默认干净标靶靶场改乱）。
3. **模糊需求先对齐**：若用户需求宽泛或存在多种设计取向（尤其涉及 UI 布局、新增子系统、修改默认体验或跨 3+ 文件改动），先给出简短方案与取舍点确认，再修改代码。
4. **严守目录边界与模块化**：
   - 新实验模块落在根目录 `Scripts/`、`Scenes/`、`Resources/`、`Shaders/`、`Tests/`；避免向 `addons/JehenoSimpleFPSWeaponSystem/` 扩散非必要改动。
   - `Scripts/UI/gunplay_tuning_hud.gd` 已达 1,406 行，禁止继续向该单文件堆砌新功能模块，新增 UI 必须拆分为独立子脚本或 `.tscn` 子场景。
   - 忽略扫描 `Assets/MW3/` 与 `addons/JehenoSimpleFPSWeaponSystem/` 中的二进制模型/贴图/音频资产。
5. **改动后全量验证与文档同步**：
   - 必须使用 `H:\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script <test>` 跑完 `Tests/` 下全部 4 套测试（均返回退出码 `0`）。
   - 若改动影响文件清单、节点结构、默认参数、按键、预设或 UI 结构，必须在同一轮同步更新 `AGENTS.md` 与 `docs/`。
