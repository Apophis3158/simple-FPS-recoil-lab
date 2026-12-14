---
trigger: glob
globs:
  - "**/*.gd"
  - "**/*.tscn"
  - "**/*.tres"
  - "**/*.gdshader"
description: Godot 4.7.2 gunplay, sym.gg ballistic coupling, rendering layer, frame priority, and recoil determinism invariants.
---

# Godot 4.7.2 & Gunplay Technical Invariants

- **显式静态类型**：所有 GDScript 变量、函数参数与返回值必须写明静态类型注解（Godot 4.7.2）。
- **帧管线优先级不可打乱**：严格保持 `CameraHolder(0) → CameraRecoilHolder(20) → WeaponManager(50) → AnimationManager(55) → IdleSwayNode(60) → GunBobNode(65) → GunKickNode(70) → ViewportCam(100)`，防止武器与红点滞后一帧。
- **双相机渲染层隔离**：世界/靶板/弹孔在 `layers = 1`；武器与瞄具所有 `MeshInstance3D` 必须为 `layers = 2`、`cast_shadow = 0`（新 `.glb` 武器与配件通过挂载 `Scripts/Weapons/viewmodel_layer_setup.gd` 递归保证）。
- **坐标与轴向**：相机与新武器统一 `-Z` 前、`+Y` 上、`+X` 右，标准米制 `scale = (1, 1, 1)`；保留旧 `AssaultRifle` 的 `80 / 0.0125` 历史补偿不要误删。
- **sym.gg 弹道耦合不变量（详见 `docs/RECOIL_LAB_REDESIGN_PLAN.md`）**：
  - ADS 下 `Viewkick`、`Recoil Gun Kick`（带独立回正的 Pitch/Yaw 枪口偏离）、`Firing Aim Stability`、`Aiming Idle Sway` 与 `Gunbob` **全部真实影响 ADS 弹道**；严禁再用静态链硬剔除晃动。
  - **腰射（Hipfire）忽略 `Gun Kick`**，仅受 `Viewkick` + 腰射散布锥影响。
  - **`Visual Recoil`（Z 轴后撞与 Roll 滚转）严格 0 弹道影响**，不得改变瞄具光轴前向向量 `-basis.z`。
  - **确定性复现机制**：默认通过统一 `lab_seed` + `IdleSway` 相位重置实现 100% 逐发复现，支持一键切 `Live RNG`。
- **预设与弹孔池**：`GunplayPresets` 仅覆写手感参数，不得重置随机源模式；`BulletDecalPool` 保持单 `MultiMeshInstance3D` 800 发上限，不可退回 Godot `Decal`。
- **UI 模块上限与字体**：模板 `Ticketing.ttf` 仅支持 ASCII，所有中文文本必须使用 `SystemFont`；新建/拆分 UI 脚本单文件不超过 `350` 行。
- **场景读取优化**：阅读 `addons/JehenoSimpleFPSWeaponSystem/PlayerCharacter/player_character_scene.tscn` 时跳过 L1–1465 的内嵌资源，直接查看节点段（L1465+）。
