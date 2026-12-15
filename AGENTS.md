# AGENTS.md — FPS Recoil Lab

## 1. Scope & Boundaries
- **Core purpose**: COD (`sym.gg`-style) FPS recoil and gunplay workbench (6 outer multipliers → ADS true optic point-of-aim ballistics → live 2D preview + 3D live-fire overlay).
- **Non-goals**: Not a general FPS game. Do not add enemy AI, health/damage loops, scoring, economy, full levels, or multiplayer. Keep the clean target range and the `JAK Headhunter` / `AssaultRifle` two-weapon baseline.
- **Directory boundary**: Place new lab code in root `Scripts/`, `Scenes/`, `Resources/`, `Shaders/`, `Tests/`. Avoid unnecessary edits to `addons/JehenoSimpleFPSWeaponSystem/`.
- **Skip scanning**: For non-art/audio tasks, skip `Assets/MW3/`, `addons/JehenoSimpleFPSWeaponSystem/{Arts,Weapons/Models,Weapons/Images,Weapons/Scenes,Targets,Misc,Maps/Materials}/`, and `.godot/`. Skip L1–1465 (mesh/animation data) when reading `player_character_scene.tscn`.

## 2. Hard Invariants
- **GDScript**: Godot 4 (`Forward Plus` / `Jolt Physics` / `d3d12`), strict explicit static typing.
- **UI**: Every `Scripts/UI/*.gd` file must stay `<= 350` lines (enforced by tests). Render CJK text and `↺` with `SystemFont` (see `RecoilLabTheme`).
- **Physics**: In ADS, `Viewkick`, `Gun Kick` (Pitch/Yaw), `Firing Aim Stability`, `Idle Sway`, and `Gunbob` all affect real ballistics; hipfire ignores `Gun Kick`; `Visual Recoil` (Z/Roll) has strictly `0` ballistic impact; `Solo`/`Mute` only modify `outer_*_mult` (never base values); deterministic repeatability relies on `lab_seed` + `reset_burst_state()`.
- **Rendering & frame order**: World on `layers = 1`; weapons/optics forced to `layers = 2`, `cast_shadow = 0` via `ViewmodelLayerSetup`; keep `BulletDecalPool` (800-shot `MultiMeshInstance3D`); preserve `process_priority` (`CameraHolder(0) → CameraRecoilHolder(20) → WeaponManager(50) → AnimationManager(55) → IdleSwayNode(60) → GunBobNode(65) → GunKickNode(70) → ViewportCam(100)`).

## 3. Verification (run after script/scene/resource changes; all must exit 0)
```bash
godot --headless --path . --import --quit
godot --headless --path . --script res://Tests/recoil_mode_selftest.gd
godot --headless --path . --script res://Tests/recoil_ballistics_integration.gd
godot --headless --path . --script res://Tests/mw3_weapon_integration.gd
godot --headless --path . --script res://Tests/range_and_ui_integration.gd
```

## 4. Context Pointers (read on demand)
- **Architecture, frame pipeline, 6-channel math, and 11 UI scripts** → `docs/ARCHITECTURE.md` (zh-CN: `docs/zh-CN/ARCHITECTURE.md`)
- **Product goals, lab loop, and decision rubric** → `docs/PRODUCT_SPEC.md`
- **Parameter reference, tuning, and adding weapons/presets** → `docs/TUNING_GUIDE.md`
- **Original redesign spec and acceptance matrix** → `docs/RECOIL_LAB_REDESIGN_PLAN.md`
