---
trigger: always_on
description: FPS Recoil Lab core product positioning, sym.gg redesign blueprint, anti-drift boundaries, and mandatory workflow for Antigravity agents.
---

# Recoil Lab Agent Guardrails

1. **先读权威上下文**：处理本仓库任何任务前，必须先读取 `AGENTS.md`、`docs/PRODUCT_SPEC.md`；凡涉及后坐力物理、弹道耦合、预设或 UI 改造，必须先完整阅读 `docs/RECOIL_LAB_REDESIGN_PLAN.md` 并严格按其中 Phase 顺序施工。
2. **锚定「COD / sym.gg 后坐力实验室」定位**：
   - 首屏与实验流程优先服务于「**6 大核心后坐力维度（配 Solo/Mute 隔离）→ 真实 ADS 瞄点即弹着点体感 → 实时 2D 预览与 3D 实弹 A/B 叠图（+ Live RNG 3 梭包络）**」。
   - **严禁主动跑偏到普通 FPS 游戏玩法**（不擅自增加敌人 AI、血量伤害循环、击杀计分、经济/关卡系统、多人联机，也不污染默认干净标靶靶场）。
3. **蓝图之外的模糊需求先对齐**：蓝图已锁定的决策直接执行；蓝图未覆盖的新需求或跨 3+ 文件改动，先简述方案与取舍点确认，再修改代码。
4. **严守目录边界与模块化**：
   - 新实验模块落在根目录 `Scripts/`、`Scenes/`、`Resources/`、`Shaders/`、`Tests/`；避免向 `addons/JehenoSimpleFPSWeaponSystem/` 扩散非必要改动。
   - **冻结 1,406 行的 `Scripts/UI/gunplay_tuning_hud.gd`**：严禁继续向其中堆砌代码，按蓝图拆分为 5 个 `<= 350` 行的独立 UI 模块。
   - 忽略扫描 `Assets/MW3/` 与 `addons/JehenoSimpleFPSWeaponSystem/` 中的二进制模型/贴图/音频资产。
5. **改动后全量验证与文档同步**：
   - 必须使用 `H:\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script <test>` 跑完 `Tests/` 下全部 4 套测试（均返回退出码 `0`）。
   - 每落地一个 Phase 或改动文件清单、默认参数、按键、预设、UI 结构时，必须在同一轮同步更新 `AGENTS.md` 与 `docs/`。
