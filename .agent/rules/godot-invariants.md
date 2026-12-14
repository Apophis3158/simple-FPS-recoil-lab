---
trigger: glob
globs:
  - "**/*.gd"
  - "**/*.tscn"
  - "**/*.tres"
  - "**/*.gdshader"
description: Godot 4.7.2 gunplay, rendering layer, frame priority, and recoil determinism invariants.
---

# Godot 4.7.2 & Gunplay Technical Invariants

- **显式静态类型**：所有 GDScript 变量、函数参数与返回值必须写明静态类型注解（Godot 4.7.2）。
- **帧管线优先级不可打乱**：严格保持 `CameraHolder(0) → CameraRecoilHolder(20) → WeaponManager(50) → AnimationManager(55) → IdleSwayNode(60) → GunBobNode(65) → GunKickNode(70) → ViewportCam(100)`，防止武器与红点滞后一帧。
- **双相机渲染层隔离**：世界/靶板/弹孔在 `layers = 1`；武器与瞄具所有 `MeshInstance3D` 必须为 `layers = 2`、`cast_shadow = 0`（新 `.glb` 武器与配件通过挂载 `Scripts/Weapons/viewmodel_layer_setup.gd` 递归保证）。
- **坐标与轴向**：相机与新武器统一 `-Z` 前、`+Y` 上、`+X` 右，标准米制 `scale = (1, 1, 1)`；保留旧 `AssaultRifle` 的 `80 / 0.0125` 历史补偿不要误删。
- **固定弹道不阉割视觉**：默认 `recoil_mode = FIXED_PATTERN` 且 `pattern_ballistics_decoupled = true`；确定性靠 `DeterministicJitter`（8 通道按 `shot_index` 锁步）与 `ShootManager.compose_static_chain()` 实现，不得通过关闭 Gun Kick / Idle Sway / 散布来伪造复现。
- **预设不覆盖弹道模式**：`GunplayPresets` 仅覆写手感参数，不得重置 `recoil_mode`；`BulletDecalPool` 保持单 `MultiMeshInstance3D` 800 发上限，不可退回 Godot `Decal`。
- **中文 UI 字体**：模板 `Ticketing.ttf` 仅支持 ASCII，所有中文文本必须使用 `SystemFont`。
- **场景读取优化**：阅读 `addons/JehenoSimpleFPSWeaponSystem/PlayerCharacter/player_character_scene.tscn` 时跳过 L1–1465 的内嵌资源，直接查看节点段（L1465+）。
