# Architecture

English | [简体中文](zh-CN/ARCHITECTURE.md)

This document covers the module boundaries of FPS Recoil Lab, the per-frame update order, the recoil physics model, the red-dot parallax shader, weapon mounting, and the workbench UI.

## 1. Template versus lab boundary

The project builds on `addons/JehenoSimpleFPSWeaponSystem/` for base character movement, weapon slots, and hitscan shooting. All recoil lab logic lives in the root `Scripts/`, `Scenes/`, `Resources/`, `Shaders/`, and `Tests/` directories.

| Subsystem | Base template (`addons/JehenoSimpleFPSWeaponSystem/`) | Lab additions and changes |
| --- | --- | --- |
| Movement and state machine | `PlayerCharacter` movement, gravity, jump, and `StateMachine` (`IdleState`, `WalkState`, `RunState`, `CrouchState`) | `is_aiming_ads()` blocks `RunState` while aiming so `Left Shift` steadies aim. Crouch is bound to `Ctrl`. |
| Camera | `CameraHolder` mouse look, `Z` zoom, and state FOV | Split out `MousePitchPivot`, added `ads_alpha` optic zoom and sensitivity scaling, and disabled template headbob and tilt. |
| Viewkick | `CameraRecoilHolder` node | Added outer multiplier composition, IRM and SRM burst multipliers, delayed recovery, `view_recovery_ratio`, and manual pull-down compensation. Isolated camera roll from `get_ballistics_camera_transform()`. |
| Viewmodel rendering | `SubViewportContainer`, `SubViewport`, and `ViewportCam` (`cull_mask = 2`) | `WeaponManager` syncs to the main camera. `WeaponBase` interpolates between hipfire and ADS. `ViewportCam` copies transform, FOV, and `v_offset` at the end of the frame. |
| Weapons and attachments | `AssaultRifle` (`id = 2`) kept as the second weapon; remaining template weapon nodes stay inactive | Added `Assets/MW3` submodule, `Scenes/Weapons/jak_headhunter_carbine.tscn` (`id = 6`), and three attachment scenes. `ViewmodelLayerSetup` sets `layers = 2` and `cast_shadow = 0` on all meshes. |
| Procedural weapon motion | `AnimationPlayer` for equip, unequip, and reload | Removed template sway, bob, and tilt from `AnimationManager`. Split into `IdleSwayController`, `GunBobController`, and `GunKickController`. |
| Optics | None | `Shaders/red_dot_parallax.gdshader` projects a 100 m parallax reticle shared by `JakGlasslessOptic` and `RedDotOptic`. |
| Ballistics and decals | `WeaponResource`, `WeaponSlot`, and `AmmunitionManager` | `ShootManager` computes ADS true point of aim using `IdleSway`, `GunBob`, and `GunKick.get_aim_only_transform()`. Hipfire ignores gun kick. `SCREEN_CENTER` (`B`) stays available for comparison. `BulletDecalPool` uses an 800-shot `MultiMeshInstance3D`. |
| Recoil data and RNG | `WeaponResource` spread and hitscan | `GunplayProfile` pairs base fields with `outer_*_mult` multipliers and `LabRngMode` (`DETERMINISTIC_SEED` or `LIVE_RNG`), alongside `RecoilPattern`, `RecoilPatternTracker`, `DeterministicJitter`, and `GunplayPresets`. |
| Range and UI | Base map geometry, hidden `ShootingRange`, and movement HUD | Added `RangeManager`, `LiveRecoilTester`, `RecoilTargetSimulator`, `RecoilCompareCanvas`, and the modular `RecoilLabHUD`. |

### Why `WeaponBase` owns the hipfire offset

The base template stores the hipfire offset `pos_val[0]` directly on the weapon model node. `WeaponManager.initialize()` zeroes `weapon.model.position` on every slot and interpolates `WeaponBase.position` between `res.pos_val[0]` and `get_ads_target_position(current_weapon)`. That keeps the rotation pivot of `IdleSwayNode`, `GunBobNode`, and `GunKickNode` at the weapon center instead of at the camera origin, preventing wide lateral swing during roll.

## 2. Per-frame pipeline

Strict `process_priority` ordering keeps the main camera, weapon hierarchy, and viewmodel camera aligned in the same frame:

```mermaid
flowchart TD
	Input["Input: _unhandled_input and Input state"] --> CamHolder["CameraHolder (priority 0)<br/>Manual pull-down via consume_manual_input<br/>Yaw and pitch rotation"]
	CamHolder --> ViewKick["CameraRecoilHolder (priority 20)<br/>Viewkick, IRM and SRM, delayed recovery, SpringDamper3D<br/>Roll excluded from get_ballistics_camera_transform()"]
	ViewKick --> WepMgr["WeaponManager (priority 50)<br/>sync_to_camera(), ADS blend, FOV and sensitivity sync<br/>PatternTracker.update(), presets, RNG mode"]
	WepMgr --> AnimMgr["AnimationManager (priority 55)<br/>Anchors weapon.model local origin"]
	AnimMgr --> IdleSway["IdleSwayController (priority 60)<br/>Figure-eight sway, idle jitter, reset_phase(seed), breath hold"]
	IdleSway --> GunBob["GunBobController (priority 65)<br/>Walk and sprint bob, strafe tilt, look-sway spring"]
	GunBob --> GunKick["GunKickController (priority 70)<br/>Ballistic aim_spring (pitch, yaw, FAS) and visual springs (Z, roll)"]
	GunKick --> VCam["ViewportCamera (priority 100)<br/>sync_from_main_camera()"]
	VCam --> Render["Main camera (layer 1) and ViewportCamera (layer 2)<br/>Parallax shader samples updated transforms"]
```

Single-shot firing order in `ShootManager.shoot()`:

1. `get_aim_ray()` computes the ray before applying the current shot's recoil:
   - In ADS (`TRUE_OPTIC_MUZZLE`), the ray starts at the main camera and composes `CameraRecoilHolder.get_ballistics_camera_transform()` with `WeaponBase`, `IdleSwayNode`, `GunBobNode`, and `GunKickNode.get_aim_only_transform()`. Visual kickback and roll are excluded.
   - In hipfire (`ads_alpha == 0`), the ray uses the main camera ballistic forward vector, which includes viewkick and ignores gun kick. The ADS transition blends linearly.
   - In `SCREEN_CENTER` mode (`B`), the ray always fires through the screen center.
2. `_apply_spread_to_direction()` applies `ads_spread_multiplier` (default `0.0` in ADS) and firing aim stability for `shot_index > 0`. Shot 1 (`shot_index == 0`) fires on point of aim with `IdleSwayController` starting at `t = 0`. `WeaponManager._process()` steps cooldown and recovery at `1/120 s` sub-steps before calling `hitscan_shot()` or `projectile_shot()`.
3. Hits write into `BulletDecalPool` and notify `LiveRecoilTester` if a live burst test is running.
4. `WeaponManager.apply_shot_recoil()` advances `RecoilPatternTracker` and triggers `CameraRecoilHolder.apply_view_kick()` and `GunKickController.apply_kick()`.

## 3. Recoil physics model

### Spring-damper solver (`Scripts/Gunplay/spring_damper_3d.gd`)

`SpringDamper3D` solves $\ddot{x} = k(x_{\text{target}} - x) - c\dot{x}$ on `Vector3`. It clamps frame delta at `MAX_DELTA = 0.1` and integrates with semi-implicit Euler sub-steps at `MAX_SUBSTEP = 1.0 / 240.0` for frame-rate independent response.

### Outer multipliers and six recoil channels

`GunplayProfile` separates base weapon values from workbench outer multipliers. Physics controllers and `RecoilTargetSimulator` read effective values via `get_effective_*()` methods, where $\text{effective} = \text{base} \times \text{outer\_*\_mult}$.

Each outer multiplier defaults to `1.0` (`100%`) and ranges from `0%` to `250%`:

- `outer_vertical_mult` scales `view_pitch_deg` and `view_pitch_random_deg`.
- `outer_horizontal_mult` scales `view_yaw_random_deg` and `view_yaw_bias_deg`.
- `outer_gun_kick_mult` scales `gun_kick_pitch_deg` and `gun_kick_yaw_deg`.
- `outer_fas_mult` scales `get_firing_aim_deviation_deg()`.
- `outer_idle_sway_mult` scales `idle_sway_scale`.
- `outer_visual_mult` scales `visual_recoil_scale`.

**Solo** and **Mute** touch only `outer_*_mult` and leave base fields unchanged. Switching presets or clicking **Reset** restores the base and physics values of `last_preset_index` and resets all six outer multipliers to `1.0`.

Per-channel behavior:

1. **Viewkick (`CameraRecoilHolder`).** Applies Initial Recoil Multiplier (IRM for the first `irm_shots` shots) and Sustained Recoil Multiplier (SRM starting at `srm_start_shot`). Splits permanent climb from recoverable `recoil_target` using `view_recovery_ratio`, recovers after `view_recovery_delay`, and subtracts manual pull-down via `consume_manual_input()` so aim does not dip below target after a burst. Camera roll stays visual-only.
2. **Gun kick and firing aim stability (`GunKickController`).** The ballistic state (`aim_target` and `aim_spring`) accumulates pitch, yaw, and firing aim deviation (`firing_aim_max_dev_deg * (1.0 - firing_aim_stability) * outer_fas_mult`), clamped by `gun_max_pitch_deg` and `gun_max_yaw_deg`, and decays toward zero after `gun_centering_delay` at `gun_centering_speed`. The visual state (`visual_pos_spring` and `visual_roll_spring`) drives Z kickback, minor X and Y shake, and roll scaled by `get_effective_visual_recoil_scale()`. `get_aim_only_transform()` strips the visual state so visual recoil has `0.000 m` effect on bullet impact.
3. **Idle sway (`IdleSwayController`).** Combines figure-eight Lissajous motion, `FastNoiseLite` drift, and high-frequency idle jitter scaled by `get_effective_idle_sway_scale()`, `ads_alpha`, and `Left Shift` breath hold. `reset_phase(seed)` resets phase before repeatable tests.
4. **Random modes (`LabRngMode`).** `DETERMINISTIC_SEED` (default, `lab_seed = 1337`) drives all random channels through `DeterministicJitter.symmetric(shot_index, channel, lab_seed)` and resets state via `WeaponManager.reset_burst_state()` so 30-round bursts repeat within `< 0.001 m`. `LIVE_RNG` (`V`) uses live random numbers for multi-burst spread testing.

### Red-dot parallax shader (`Shaders/red_dot_parallax.gdshader`)

`LensMesh` renders on `layers = 2` and computes tangent-space view offset `p = ray_dir.xy / max(-ray_dir.z, 0.0001) + v_local_pos.xy / max(parallax_distance, 0.001)` to project the reticle onto a virtual plane 100 m ahead. Reticle shift inside the optic frame tracks ADS true point of aim as `GunKick` and `IdleSway` rotate the weapon.

## 4. UI modules

The workbench UI is split into 11 scripts under `Scripts/UI/`. The right drawer clamps its width to the viewport via `GROW_DIRECTION_BEGIN`, `clip_contents = true`, and `get_viewport().size_changed`. Every slider includes a reset button and right-click reset.

| Script | Class | Responsibility |
| --- | --- | --- |
| `Scripts/UI/recoil_lab_hud.gd` | `RecoilLabHUD` | Status badge, hotkeys, dual-dock layout, tab assembly, language switch broadcast, and `LiveRecoilTester` dispatch |
| `Scripts/UI/recoil_lab_topbar.gd` | `RecoilLabTopbar` | Weapon switcher, four presets, reset button, and RNG mode toggle |
| `Scripts/UI/recoil_core_panel.gd` | `RecoilCorePanel` | Tab 1: six `0%` to `250%` outer multipliers, effective value readouts, **Solo** and **Mute** |
| `Scripts/UI/recoil_values_panel.gd` | `RecoilValuesPanel` | Tab 2: 12 base weapon recoil sliders |
| `Scripts/UI/recoil_physics_panel.gd` | `RecoilPhysicsPanel` | Tab 3: 17 sliders for IRM, SRM, recovery, and spring constants |
| `Scripts/UI/recoil_optic_panel.gd` | `RecoilOpticPanel` | Tab 4: ADS speed, eye distance, zoom, sensitivity, and ADS toggle |
| `Scripts/UI/recoil_range_panel.gd` | `RecoilRangePanel` | Tab 5: language switcher, range mode, clear decals, dummy reset, `SCREEN_CENTER`, ammo, decals, and debug HUD |
| `Scripts/UI/recoil_compare_panel.gd` | `RecoilComparePanel` | Left 2D comparison controls, 30 Hz preview throttle, live burst triggers, and metrics |
| `Scripts/UI/recoil_lab_theme.gd` | `RecoilLabTheme` | Dark theme, font fallback, tab styling, and slider factory |
| `Scripts/UI/recoil_compare_canvas.gd` | `RecoilCompareCanvas` | 2D metric canvas for live preview, run A and run B overlays, and 3-burst spread bands |
| `Scripts/UI/recoil_lab_l10n.gd` | `RecoilLabL10n` | Bilingual English/Chinese string helper defaulting to English (`en`) |

## 5. Range, simulator, and headless tests

- `Scripts/Range/range_manager.gd` hides `ShootingRange` and disables its collision in the default `BULLSEYE_CLEAN` mode, and spawns an adaptive-height `LiveTestTargetBoard` during live burst tests.
- `Scripts/Gunplay/recoil_target_simulator.gd` mirrors the recoil controllers at `1/120 s` steps to drive the 30 Hz 2D preview and 3-burst simulated envelopes.
- `Scripts/Gunplay/live_recoil_tester.gd` resets burst state before each run, fires single bursts or 3-burst live envelopes through `ShootManager`, and reopens the workbench with the recorded impacts.

Run the four headless regression tests from the repository root (all exit with `0` on pass):

```bash
godot --headless --path . --script res://Tests/recoil_mode_selftest.gd
godot --headless --path . --script res://Tests/recoil_ballistics_integration.gd
godot --headless --path . --script res://Tests/mw3_weapon_integration.gd
godot --headless --path . --script res://Tests/range_and_ui_integration.gd
```
