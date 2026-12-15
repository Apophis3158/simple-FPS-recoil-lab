# System architecture

English | [简体中文](zh-CN/ARCHITECTURE.md)

This document describes the modification boundaries of FPS Recoil Lab, the single-frame execution order, the six-dimension sym.gg physics model and outer multiplier layer, the red-dot parallax shader, modular MW3 weapon assembly, the 10-module five-tab workbench UI, and the live and simulated comparison pipeline. Every symbol name matches the codebase.

See [`docs/PRODUCT_SPEC.md`](PRODUCT_SPEC.md) for product scope and non-goals, and [`docs/RECOIL_LAB_REDESIGN_PLAN.md`](RECOIL_LAB_REDESIGN_PLAN.md) for the Phase 1 through Phase 4 redesign specification.

## 1. Modification boundary

| Subsystem | Retained from template (`addons/JehenoSimpleFPSWeaponSystem/`) | Added or refactored for the lab (root directories) |
| --- | --- | --- |
| Character movement and state machine | `PlayerCharacter` movement, gravity, jump, and `StateMachine` (`IdleState`, `WalkState`, `RunState`, `CrouchState`) | Connected `is_aiming_ads()` to block `RunState` while aiming so `Left Shift` steadies aim. Rebound crouch to `Ctrl`. |
| Camera and view | `CameraHolder` mouse input, `Z` zoom, and state FOV | Split out `MousePitchPivot`. Added `ads_alpha` optic zoom and sensitivity scaling. Disabled legacy `enable_headbob`, `enable_forward_tilt`, and `enable_side_tilt`. |
| Camera recoil | Kept node name `CameraRecoilHolder` (`%CameraRecoilHolder`) | Upgraded to `ViewKickPivot` with outer multiplier composition, IRM and SRM phase multipliers, frame-rate independent delayed recovery, `view_recovery_ratio`, and manual pull-down compensation. Isolated roll as visual-only via `get_ballistics_camera_transform()`. |
| Weapon mounting and anti-clipping | `SubViewportContainer`, `SubViewport`, and `ViewportCam` (`cull_mask = 2`) | `WeaponManager` syncs to the main camera. `WeaponBase` interpolates from hipfire to ADS. `ViewportCam` copies `global_transform`, `fov`, and `v_offset` at the end of the frame. |
| Modular weapons and attachments | Kept `AssaultRifle` (`id = 2`) as the reference rifle. Kept the other four template weapon nodes inactive to prevent animation track errors. | Added `Assets/MW3` submodule, `Scenes/Weapons/jak_headhunter_carbine.tscn` (`id = 6`), and three attachment scenes. `ViewmodelLayerSetup` recursively sets `layers = 2` and `cast_shadow = 0`. |
| Procedural weapon motion | Kept `AnimationPlayer` for equip, unequip, and reload animations | Stripped legacy sway, bob, and tilt from `AnimationManager`. Split into `IdleSwayController` (figure-eight sway, idle jitter, and `reset_phase()`), `GunBobController`, and `GunKickController` (separating ballistic pitch and yaw plus FAS from visual Z and roll). |
| Optical sights | None | `Shaders/red_dot_parallax.gdshader` projects a 100 m parallax reticle shared by `JakGlasslessOptic` (cyan glassless) and `RedDotOptic` (reference rifle red dot). |
| Shooting and decals | `WeaponResource`, `WeaponSlot`, and `AmmunitionManager` | `ShootManager` computes ADS True POA using `IdleSway`, `GunBob`, and `GunKick.get_aim_only_transform()`, while hipfire ignores gun kick. Kept `SCREEN_CENTER` (`B`) as a control mode. Replaced per-node `Decal` spawning with `BulletDecalPool` (800-shot `MultiMeshInstance3D`). |
| Recoil and random source | Kept `WeaponResource` `min_spread`, `max_spread`, and hitscan checks | `GunplayProfile` implements base values times `outer_*_mult`, `LabRngMode { DETERMINISTIC_SEED, LIVE_RNG }`, and `lab_seed`, paired with `RecoilPattern`, `RecoilPatternTracker`, `DeterministicJitter`, and `GunplayPresets` (four presets). |
| Range and modular UI | Base map geometry, hidden-by-default `ShootingRange`, and base movement HUD | Added `RangeManager` (default `BULLSEYE_CLEAN` collision isolation and adaptive-height `LiveTestTargetBoard`), `LiveRecoilTester` (single burst and 3-burst envelope), `RecoilTargetSimulator` (1:1 physics mirror), `RecoilCompareCanvas`, and the 10-module five-tab `RecoilLabHUD` (each file at or below 350 lines, viewport clamping, and per-slider reset). |

### Hipfire offset on `WeaponBase`

The original template placed the hipfire offset `pos_val[0]` directly on the weapon model node. In `WeaponManager.initialize()`, this architecture zeroes `weapon.model.position` on every weapon slot and interpolates `WeaponBase.position` between `res.pos_val[0]` (hipfire) and `get_ads_target_position(current_weapon)` (ADS). This keeps the rotation pivot of `IdleSwayNode`, `GunBobNode`, and `GunKickNode` at the weapon center instead of 20 cm away at the camera origin, preventing wide lateral lever swing during roll.

## 2. Single-frame pipeline

The system relies on strict `process_priority` ordering and shot execution order so the main camera, weapon hierarchy, and viewmodel camera align within the same render frame with zero one-frame lag.

```mermaid
flowchart TD
	Input["Input stage: _unhandled_input and Input state"] --> CamHolder["CameraHolder (priority 0)<br/>Manual pull-down consume_manual_input<br/>Yaw and Pitch rotation plus frame_mouse_input snapshot"]
	CamHolder --> ViewKick["CameraRecoilHolder (priority 20)<br/>get_effective_view_* plus IRM/SRM recovery plus SpringDamper3D<br/>Roll isolated from get_ballistics_camera_transform()"]
	ViewKick --> WepMgr["WeaponManager (priority 50)<br/>sync_to_camera() plus ADS interpolation plus FOV and sensitivity sync<br/>PatternTracker.update() plus 4 presets, last_preset_index, and RNG mode"]
	WepMgr --> AnimMgr["AnimationManager (priority 55)<br/>Anchors weapon.model local origin and orientation"]
	AnimMgr --> IdleSway["IdleSwayController (priority 60)<br/>get_effective_idle_sway_scale plus figure-eight Lissajous and idle jitter<br/>Supports reset_phase(seed) and Left Shift breath hold"]
	IdleSway --> GunBob["GunBobController (priority 65)<br/>Walk and sprint bob, strafe tilt, and look-sway spring"]
	GunBob --> GunKick["GunKickController (priority 70)<br/>get_effective_gun_kick, fas, and visual<br/>Ballistic state (aim_spring Pitch/Yaw + FAS) and visual state (Z/Roll)"]
	GunKick --> VCam["ViewportCamera (priority 100)<br/>sync_from_main_camera() copies transform and FOV"]
	VCam --> Render["Main camera (layer 1) and ViewportCamera (layer 2)<br/>Shader computes red-dot parallax from current model and camera transforms"]
```

Single-shot firing order in `ShootManager.shoot()`:

1. Call `get_aim_ray()` to compute the ray origin and direction before applying the current shot's recoil:
   - **ADS (`TRUE_OPTIC_MUZZLE`).** Starts at the main camera position and composes `CameraRecoilHolder.get_ballistics_camera_transform()` (excluding visual roll) with `WeaponBase`, `IdleSwayNode`, `GunBobNode`, and `GunKickNode.get_aim_only_transform()` (including ballistic pitch, yaw, and FAS, and excluding Z, X, Y kickback and roll). This guarantees True Point of Aim and 0.000 m visual recoil leakage at the same time.
   - **Hipfire (`ads_alpha == 0`).** Uses the main camera ballistic forward direction, which includes `Viewkick` and ignores `Gun Kick` to match sym.gg. The ADS transition blends linearly.
   - **`SCREEN_CENTER` control mode (`B`).** Fires directly along the main camera center for comparison.
2. `_apply_spread_to_direction()` applies spread from `ads_spread_multiplier` (default `0.0` in ADS for zero hidden cone; hipfire keeps its base spread cone) and `Firing Aim Stability` for `shot_index > 0`. Shot 1 (`shot_index == 0`) lands on point of aim with `IdleSwayController` starting at `t = 0`. `WeaponManager._process()` steps cooldown and recovery at `1/120 s` sub-steps before executing `hitscan_shot()` or `projectile_shot()`.
3. On hit, write the impact to `BulletDecalPool` (800-shot tinted `MultiMeshInstance3D`). If `LiveRecoilTester` is active, record the target board impact coordinate.
4. Call `WeaponManager.apply_shot_recoil()` to advance `RecoilPatternTracker` and trigger `CameraRecoilHolder.apply_view_kick()` and `GunKickController.apply_kick()`.

## 3. Core physics and algorithms

### 3.1 Second-order spring-damper solver (`Scripts/Gunplay/spring_damper_3d.gd`)

`SpringDamper3D` solves $\ddot{x} = k(x_{\text{target}} - x) - c\dot{x}$ on `Vector3`. It clamps frame delta at `MAX_DELTA = 0.1` and integrates with semi-implicit Euler sub-steps at `MAX_SUBSTEP = 1.0 / 240.0` so spring response stays stable across frame rates.

### 3.2 Outer multiplier layer and six-dimension isolation

`GunplayProfile` separates base weapon values from workbench outer multipliers. Every physics controller and `RecoilTargetSimulator` reads effective values through `get_effective_*()` methods, where $\text{effective} = \text{base} \times \text{outer\_*\_mult}$.

The six outer multipliers default to `1.0` (100%) and range from `0%` to `250%`:

- `outer_vertical_mult` scales `view_pitch_deg` and `view_pitch_random_deg`.
- `outer_horizontal_mult` scales `view_yaw_random_deg` and `view_yaw_bias_deg`.
- `outer_gun_kick_mult` scales `gun_kick_pitch_deg` and `gun_kick_yaw_deg`.
- `outer_fas_mult` scales `get_firing_aim_deviation_deg()` (`0%` means zero random firing drift; `100%` means base weapon instability).
- `outer_idle_sway_mult` scales `idle_sway_scale`.
- `outer_visual_mult` scales `visual_recoil_scale`.

**Solo** and **Mute** modify only `outer_*_mult` and never mutate base fields. Switching presets `1` through `4` or clicking **Reset** restores the base and physics values of `last_preset_index` and resets all six `outer_*_mult` values to `1.0`. If you manually return every value to `last_preset_index` with all outer multipliers at `100%`, `WeaponManager.refresh_preset_custom_state()` restores the preset badge automatically.

Channel mechanics:

1. **Camera recoil (`CameraRecoilHolder`).** Supports Initial Recoil Multiplier (IRM for the first `irm_shots` shots) and Sustained Recoil Multiplier (SRM starting at `srm_start_shot`). Splits permanent climb from recoverable `recoil_target` using `view_recovery_ratio`, applies frame-rate independent delayed recovery after `_time_since_shot` passes `view_recovery_delay`, and subtracts manual pull-down via `consume_manual_input()` to avoid post-burst dip. Camera roll (`view_roll_deg` times `get_effective_visual_recoil_scale()`) affects only the rendered camera and never enters `get_ballistics_camera_transform()`.
2. **Gun kick and firing aim stability (`GunKickController`).**
   - **Ballistic channel (`aim_target` and `aim_spring`).** Each shot adds `get_effective_gun_kick_pitch_deg()`, `get_effective_gun_kick_yaw_deg()` (scaled by IRM and SRM), and `get_firing_aim_deviation_deg()` (`firing_aim_max_dev_deg * (1.0 - firing_aim_stability) * outer_fas_mult`) to the weapon aim offset, clamped by `gun_max_pitch_deg` and `gun_max_yaw_deg`. After firing pauses past `gun_centering_delay`, the target decays toward zero at `gun_centering_speed`.
   - **Visual channel (`visual_pos_spring` and `visual_roll_spring`).** Rearward Z kickback, minor X and Y vibration, and roll scale by `get_effective_visual_recoil_scale()`. `get_aim_only_transform()` excludes this channel so scaling visual recoil from `0%` to `200%` produces `0.000000 m` impact error at 15 m.
3. **Idle sway and jitter (`IdleSwayController`).** Combines figure-eight Lissajous drift, `FastNoiseLite` breathing drift, and high-frequency idle jitter scaled by `get_effective_idle_sway_scale()`, `ads_alpha`, and `Left Shift` breath hold. `reset_phase(seed)` resets breathing phase at the start of every burst test.
4. **Random modes (`LabRngMode`).**
   - `DETERMINISTIC_SEED` (default, `lab_seed = 1337`). All six physics dimensions remain active, driven by `DeterministicJitter.symmetric(shot_index, channel, lab_seed)`. `WeaponManager.reset_burst_state()` resets viewkick, gun kick, `RecoilPatternTracker`, and idle sway phase so 30-round bursts repeat within `< 0.001 m`.
   - `LIVE_RNG` (toggled with `V`). All channels use live random numbers and support three-burst envelope testing.

### 3.3 Red-dot parallax shader (`Shaders/red_dot_parallax.gdshader`)

`LensMesh` renders on `layers = 2` and computes tangent-space view offset `p = ray_dir.xy / max(-ray_dir.z, 0.0001) + v_local_pos.xy / max(parallax_distance, 0.001)` to project an emissive reticle onto a virtual plane 100 m ahead. When `GunKick` or `IdleSway` rotates the weapon, reticle shift inside the optic frame matches ADS True POA ballistics.

## 4. Modular UI architecture

The legacy 1,395-line `gunplay_tuning_hud.gd` and mixed `recoil_advanced_panel.gd` are removed. The right drawer has a pinned top bar and five tabs. It uses `GROW_DIRECTION_BEGIN`, `clip_contents = true`, and a `get_viewport().size_changed` listener to clamp drawer width so it never overflows narrow viewports. Every slider has a trailing reset button and right-click reset. All 10 scripts stay at or below 350 lines.

| Script | Class | Lines | Responsibility |
| --- | --- | --- | --- |
| `Scripts/UI/recoil_lab_hud.gd` | `RecoilLabHUD` | 317 | Top-level coordinator: two-line status badge, `Tab`, `Esc`, and `1` through `4` hotkeys, viewport-clamped dual-dock layout, top bar and five-tab assembly, and `LiveRecoilTester` dispatch |
| `Scripts/UI/recoil_lab_topbar.gd` | `RecoilLabTopbar` | 115 | Pinned top bar: two-weapon `WeaponSwitcherRow`, four presets plus reset button, and random mode toggle |
| `Scripts/UI/recoil_core_panel.gd` | `RecoilCorePanel` | 336 | Tab 1 (Outer Tuning): six `0%` to `250%` outer multiplier sliders around `100%` with effective values, outer-only **Solo** and **Mute**, per-row reset, and reset-all-to-100% button |
| `Scripts/UI/recoil_values_panel.gd` | `RecoilValuesPanel` | 120 | Tab 2 (Recoil Values): 12 base weapon recoil sliders (including `Firing Aim Stability`, `Idle Sway`, and `Visual Recoil` base values), each resetting to the active preset baseline |
| `Scripts/UI/recoil_physics_panel.gd` | `RecoilPhysicsPanel` | 125 | Tab 3 (Physics Phases): 17 sliders for IRM, SRM, recovery, and second-order spring stiffness and damping, each resetting to the active preset baseline |
| `Scripts/UI/recoil_optic_panel.gd` | `RecoilOpticPanel` | 198 | Tab 4 (Optics and ADS): `ads_speed` (resets to preset baseline), eye distance, zoom, and sensitivity (captured and reset per weapon), optic reset button, and **ADS Toggle** |
| `Scripts/UI/recoil_range_panel.gd` | `RecoilRangePanel` | 146 | Tab 5 (Range and Controls): range mode switcher, clear decals (`C`), reset dummies, `SCREEN_CENTER` (`B`), ammo, decal visibility, and base movement debug HUD toggle |
| `Scripts/UI/recoil_compare_panel.gd` | `RecoilComparePanel` | 266 | Left 2D comparison panel: distance, shot count, and stance selectors, 30 Hz live preview throttle, single-burst, 3-burst envelope, and simulated snapshot buttons, and H, W, R90, and delta readouts |
| `Scripts/UI/recoil_lab_theme.gd` | `RecoilLabTheme` | 232 | High-contrast dark theme, CJK and symbol `SystemFont` fallback, compact five-tab styling, and slider factory with reset button and right-click reset |
| `Scripts/UI/recoil_compare_canvas.gd` | `RecoilCompareCanvas` | 341 | 2D metric canvas: dashed theoretical preview layer, run A and run B live impact overlay with delta vectors, and 3-burst spread band with mean curve |

## 5. Range isolation, 1:1 simulator, and 3-burst envelope

- **Range isolation (`Scripts/Range/range_manager.gd`).** The default `BULLSEYE_CLEAN` mode hides `ShootingRange`, zeroes its `collision_layer` and `collision_mask` recursively, and sets `PROCESS_MODE_DISABLED`. Live burst tests spawn an adaptive-height `LiveTestTargetBoard` (`clampf(maxf(5.0, dist * 0.48), 5.0, 16.0)`) so high-climb bursts stay on the board.
- **1:1 physics mirror simulator (`Scripts/Gunplay/recoil_target_simulator.gd`).** Steps at fixed `1/120 s` intervals to mirror `CameraRecoilHolder`, `GunKickController`, `IdleSwayController`, and ADS versus hipfire rules. Outputs `r90_m` and `simulate_envelope()` three-burst bounds for the 30 Hz 2D preview.
- **Live comparison runner (`Scripts/Gunplay/live_recoil_tester.gd`).** Calls `WeaponManager.reset_burst_state()` before each burst, supports single-burst comparison and `start_multi_burst_test(3, ...)` live envelopes, then returns control and reopens the dual-dock workbench.

## 6. Automated regression matrix

Four headless test scripts cover 72 assertions and must exit with code `0` after every change:

1. `Tests/recoil_mode_selftest.gd` (18 assertions). Verifies default `DETERMINISTIC_SEED` with `lab_seed = 1337`, `.tres` versus built-in pattern parity, pattern looping, tracker behavior, Phase 1 field round-trips, six outer multiplier `get_effective_*()` calculations and preset resets, IRM and SRM priority, deterministic jitter, viewkick roll isolation, gun kick ballistic and visual decoupling, FAS deviation, idle sway phase reset and jitter, `LIVE_RNG` spread, and static chain helpers.
2. `Tests/recoil_ballistics_integration.gd` (6 assertions, AC #1 through #5). Verifies in the main scene that gun kick shifts ADS impacts (1.406 m at 15 m), visual recoil `0.0` versus `2.0` causes `0.000000 m` drift, hipfire ignores gun kick (`0.000000 m`), idle sway shifts ADS rays, lowering FAS from `100%` to `30%` increases deviation, and 30-round `DETERMINISTIC_SEED` bursts repeat within `0.000000 m` with all six dimensions active.
3. `Tests/mw3_weapon_integration.gd` (16 assertions, AC #7). Verifies default `JAK Headhunter` (`id = 6`), three attachment mounts, glassless cyan parallax lens, `layers = 2` and `cast_shadow = 0` on all 25 `MeshInstance3D` nodes, `0.105 m` ADS eye distance, two-weapon lineup (`id = 6` and `id = 2`), runtime weapon switching, and the `RecoilLabHUD` top bar and five-tab layout.
4. `Tests/range_and_ui_integration.gd` (32 assertions, AC #6). Verifies default `BULLSEYE_CLEAN` collision isolation, `ads_eye_distance = 0.105 m`, four presets preserving `lab_rng_mode`, all 10 UI modules at or below 350 lines with legacy panels removed, viewport clamping, outer-only **Solo** and **Mute** isolation and exact restore, per-slider reset across four tabs and preset badge restore, live 2D preview updates (visual `0 m`, gun kick `> 0.25 m`), 1:1 simulator and 3-burst envelopes, `LiveRecoilTester` overlays, live 3-burst `LIVE_RNG` envelopes, ADS shot-1 bullseye (`< 0.001 m`), zero-multiplier zero spread (`< 0.001 m`), and 20-shot preset-1 simulated versus live parity (`max < 0.03 m`).
