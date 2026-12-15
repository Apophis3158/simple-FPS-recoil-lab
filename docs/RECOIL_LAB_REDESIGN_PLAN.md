# Recoil lab redesign plan

English | [简体中文](zh-CN/RECOIL_LAB_REDESIGN_PLAN.md)

Status: Phase 1 through Phase 4 are implemented and verified by four headless regression test suites (AC #1 through #7 passing). This document remains as the architectural and physics acceptance baseline. Later changes must preserve these dimension definitions, ballistic coupling rules, and the 350-line per-file limit on UI scripts.

## 1. Original problems and redesign goals

### 1.1 Two issues in the earlier prototype

1. **Weapon kick and sway did not affect ballistics.**
   - Under the old `pattern_ballistics_decoupled = true` default, `ShootManager.get_aim_ray()` used `compose_static_chain()` to strip `IdleSwayNode` and `GunBobNode` from the ray chain, making breathing and movement sway purely cosmetic.
   - `GunKickController` used a stiff zero-target spring (`stiffness = 240`, `damping = 18`) that returned to center inside the 83 ms interval of 720 RPM fire. The UI exposed only `gun_kickback_z` (axial Z shift, zero ballistic offset) and `gun_roll_random_deg` (axial Z roll, zero ballistic offset) without exposing `gun_yaw_random_deg`, so tuning gun kick moved the model without moving bullet impacts.
2. **Unfocused monolithic UI.**
   - `Scripts/UI/gunplay_tuning_hud.gd` grew to 1,406 lines and mixed spring constants, legacy toggles, range controls, and core recoil parameters on one screen.

### 1.2 Target behavior

- **Match sym.gg and Call of Duty (MWII and MWIII) mechanics.** Enforce True Point of Aim while aiming down sights so `Viewkick`, `Recoil Gun Kick` (pitch and yaw), `Firing Aim Stability`, `Aiming Idle Sway`, and `Gunbob` all shift bullet impacts. Isolate Z kickback and roll into `Visual Recoil` with zero ballistic impact.
- **Focus the first screen on six core dimensions.** Pressing `Tab` opens a six-dimension console with **Solo** and **Mute** toggles alongside a 2D metric impact canvas with live preview, 3D live burst overlays, and `Live RNG` three-burst envelopes.

## 2. Six-dimension model and math specification

### 2.1 Primary six dimensions

| # | Dimension | UI unit and range | Slider polarity | ADS ballistics | Hipfire ballistics | Visual effect |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | `Vertical Recoil` | `deg/shot` (`0%` to `250%`) | Higher increases climb | Real change (viewkick pitch) | Real change (viewkick pitch) | Camera pitches up |
| 2 | `Horizontal Recoil` | `deg/shot` (`0%` to `250%`) | Higher widens bounce | Real change (viewkick yaw and bounce) | Real change (viewkick yaw and bounce) | Camera yaws left and right |
| 3 | `Recoil Gun Kick` | `deg/shot` (`0%` to `250%`) | Higher increases muzzle deflection | Real change (muzzle pitch and yaw offset) | No effect (matches sym.gg) | Weapon and reticle jump inside optic frame |
| 4 | `Firing Aim Stability` | `0%` to `100%` (shows equivalent `+/- X.XX deg`) | Higher is steadier (`100%` = zero random drift) | Real change (per-shot path drift and reticle jitter) | Minor burst consistency effect | High-frequency reticle jitter inside lens |
| 5 | `Aiming Idle Sway` | `deg` (`0%` to `250%`) | Higher widens breathing drift | Real change (stays active while firing; `Left Shift` suppresses) | Minimal | Figure-eight breathing drift plus jitter |
| 6 | `Visual Recoil` | `%` (`0%` to `250%`) | Higher increases visual kick | Strict `0` (control group) | Strict `0` | Z kickback, roll, and optic or screen shake |

### 2.2 Secondary physics and range parameters

- **Burst-phase multipliers (sym.gg IRM and SRM).** `irm_shots` (default `4`), `irm_view_mult` and `irm_gun_mult` (default `1.0`), `srm_start_shot` (default `8`), and `srm_view_mult` and `srm_gun_mult` (default `1.0`). Priority: if `shot_index < irm_shots`, use IRM; else if `shot_index >= srm_start_shot`, use SRM; otherwise use `1.0`.
- **Centering speed.** `view_recovery_delay`, `view_recovery_speed`, `view_recovery_ratio`, `gun_centering_delay`, and `gun_centering_speed`.
- **Spring constants.** `view_stiffness`, `view_damping`, `gun_rot_stiffness`, `gun_rot_damping`, `visual_pos_stiffness`, and `visual_pos_damping`.
- **Optics and range controls.** `ads_eye_distance`, `ads_zoom_multiplier`, `ads_speed`, `ads_sensitivity_multiplier`, `ads_toggle_mode`, `RangeManager` mode selection, `SCREEN_CENTER` (`B`) control mode, infinite ammo, instant refill, and base movement HUD toggle.

### 2.3 Core formulas

#### 1. `Viewkick` (`Vertical Recoil` and `Horizontal Recoil`)

Driven by `CameraRecoilHolder`:

- `step = recoil_pattern.get_step(shot_index)` where `step.x` is the normalized vertical curve and `step.y` is the horizontal curve.
- `phase_v = get_burst_view_multiplier(shot_index)` (IRM or SRM).
- `pitch_deg = vertical_recoil_deg * step.x * phase_v`
- `yaw_deg = horizontal_recoil_bias_deg + horizontal_recoil_deg * step.y * phase_v`
- Retains permanent versus recoverable split (`view_recovery_ratio`) and manual pull-down subtraction (`consume_manual_input()`).

#### 2. `Recoil Gun Kick` (decoupled from `Visual Recoil`)

Split into two independent states inside `GunKickController`:

1. **Ballistic gun kick (`aim_offset_spring: SpringDamper3D`, using pitch X and yaw Y only, Z fixed at `0`).**
   - Tracks target deflection `gun_aim_target: Vector2` in radians (`x = pitch`, `y = yaw`).
   - On each shot:
     - `phase_g = get_burst_gun_multiplier(shot_index)`
     - `gk_pitch = gun_kick_pitch_deg * (0.65 + 0.35 * max(step.x, 0.0)) * phase_g`
     - `gk_yaw = -gun_kick_yaw_deg * (0.55 * step.y + 0.45 * jitter_gk_yaw) * phase_g`
     - Accumulates `gk_pitch` and `gk_yaw` into `gun_aim_target` (clamped by `gun_max_pitch_deg` and `gun_max_yaw_deg`) and injects an instantaneous velocity impulse into `aim_offset_spring`.
   - After `gun_centering_delay` (default `0.04 s`), `gun_aim_target` decays exponentially toward `Vector2.ZERO` at `gun_centering_speed` (default `11.0`).
2. **Visual-only recoil (`visual_pos_spring` and `visual_roll_spring`).**
   - Scaled by `visual_recoil_scale` (`0.0` disables visual kickback and roll completely).
   - Drives local `+Z` kickback (`gun_kickback_z * visual_recoil_scale`, clamped by `ads_eye_distance`), visual roll around local `Z`, and optional camera roll shake.
   - **Zero-ballistics invariant.** Neither `visual_pos_spring` nor `visual_roll_spring` alters the optic forward axis `-basis.z`. Aim ray calculation excludes the visual transform so `0%` and `250%` visual recoil produce identical impact points within `< 1e-4 m`.

#### 3. `Firing Aim Stability`

- Instability coefficient: `instability = 1.0 - clampf(firing_aim_stability, 0.0, 1.0)`.
- Equivalent half-angle for UI display: `fas_dev_deg = firing_aim_max_dev_deg * instability` (baseline `firing_aim_max_dev_deg = 0.85 deg`, default `firing_aim_stability = 0.80` giving `+/- 0.17 deg`).
- Each shot injects a random pitch and yaw offset scaled by `fas_dev_deg` into the ballistic gun-kick state plus minor firing spread, so low stability shakes both the reticle and the bullet trajectory. At `100%` (`1.0`), this offset is zero.

#### 4. `Aiming Idle Sway`

- `IdleSwayController` drives figure-eight Lissajous drift, `FastNoiseLite` breathing drift, and high-frequency idle jitter.
- Stays active during firing and remains in the ADS aim ray. Holding `Left Shift` scales sway by `hold_breath_multiplier` (default `0.02`).
- `reset_phase(seed: int)` resets time phase and noise start position from `seed` so deterministic bursts repeat the exact sway path.

#### 5. ADS versus hipfire aim rays (`ShootManager.get_aim_ray()`)

- Removes `pattern_ballistics_decoupled` and the old `compose_static_chain()` sway stripping.
- `AimRayMode.TRUE_OPTIC_MUZZLE` (default):
  - **Hipfire (`ads_alpha <= 0.01`).** Uses main camera `-camera.global_basis.z` (includes `Viewkick`, ignores `Gun Kick`) plus hipfire spread.
  - **ADS (`ads_alpha >= 0.99`).** Aims from camera origin toward `sight_aim_point.global_position + (-sight_aim_point.global_basis.z) * 100.0` (includes `Viewkick`, `Gun Kick` pitch and yaw, `Firing Aim Stability`, `Aiming Idle Sway`, and `Gunbob`, without `Visual Recoil`).
  - **Transition (`0.01 < ads_alpha < 0.99`).** Interpolates between hipfire and ADS directions by `ads_alpha`.
- `AimRayMode.SCREEN_CENTER` (`B` or Range tab): always fires along the main camera center as a traditional FPS control mode.

#### 6. Unified random mode (`LabRngMode`)

Replaces `RecoilMode { FIXED_PATTERN, RANDOM }` with `LabRngMode { DETERMINISTIC_SEED, LIVE_RNG }` (default `DETERMINISTIC_SEED`, toggled with `V`) and `lab_seed: int = 1337`.

- **Deterministic seed mode.** `DeterministicJitter` computes every per-shot random channel from `(lab_seed, shot_index, channel)`. Starting a new burst resets `shot_index = 0` and idle sway phase so full-physics bursts repeat identically.
- **Live RNG mode.** Every channel and sway phase uses live `RandomNumberGenerator` output to inspect real spread variance.

## 3. Four Call of Duty presets (`GunplayPresets`)

Presets overwrite only recoil and feel parameters and never overwrite `lab_rng_mode`.

| Key | Preset name | Decal color | Purpose | Key dimension profile |
| --- | --- | --- | --- | --- |
| `1` | `1. MWIII Balanced Baseline` | Blue (later tuned to orange) | Default comparison baseline | Vertical `~1.25 deg`, Horizontal `~0.40 deg`, Gun Kick `~1.10 deg`, FAS `82%`, Idle Sway `1.0x`, Visual `100%` |
| `2` | `2. MWII Heavy Visual + Gun Kick` | Green (later tuned to cyan) | Highlights reticle deflection from gun kick and heavy visual shake | Moderate viewkick, high Gun Kick (`~2.6 deg`), Visual `180%`, slower `gun_centering_speed` |
| `3` | `3. Laser Beam` | Cyan (later tuned to green) | Shows tight grouping from high FAS and low sway | Vertical `~0.85 deg`, Horizontal `~0.20 deg`, Gun Kick `~0.55 deg`, FAS `96%`, Idle Sway `0.25x`, Visual `60%` |
| `4` | `4. High Horizontal Bounce` | Purple | Shows hard-to-control lateral bounce and low-stability variance | High Horizontal (`~1.15 deg`), low FAS (`45%`), strong Gun Kick Yaw, wide `Live RNG` 3-burst envelope |

## 4. UI architecture and modular split

The redesign replaced the 1,406-line `Scripts/UI/gunplay_tuning_hud.gd` with focused scripts kept at or below 350 lines each:

- **Compact corner status bar (when closed).** Displays active weapon, active preset (or custom tag), random mode, active **Solo** or **Mute** tags, and shortcut hints.
- **Dual-dock workbench (`Tab`).** Right dock holds the core recoil console (presets, reset, weapon switcher, random mode, six dimension rows with **Solo** and **Mute**, and secondary physics and range tabs). Left dock holds the 2D metric comparison canvas (distance, shot count, stance, 30 Hz live dashed preview, run A versus run B live overlay with `H`, `W`, `Avg delta`, and `R90`, and the 3-burst envelope layer).

Initial Phase 3 planned 5 new scripts plus `recoil_compare_canvas.gd`; the subsequent five-tab upgrade split `recoil_advanced_panel.gd` into dedicated top bar, recoil values, physics phases, optic, and range modules (10 scripts total in `Scripts/UI/`, all at or below 350 lines, documented in [`docs/ARCHITECTURE.md`](ARCHITECTURE.md)).

## 5. `GunplayProfile` field migration

- **Added fields.** `lab_rng_mode`, `lab_seed = 1337`, `gun_kick_pitch_deg`, `gun_kick_yaw_deg`, `gun_centering_delay = 0.04`, `gun_centering_speed = 11.0`, `gun_max_yaw_deg = 5.5`, `firing_aim_stability = 0.82`, `firing_aim_max_dev_deg = 0.85`, `visual_recoil_scale = 1.0`, `irm_shots = 4`, `irm_view_mult = 1.0`, `irm_gun_mult = 1.0`, `srm_start_shot = 8`, `srm_view_mult = 1.0`, and `srm_gun_mult = 1.0`.
- **Removed fields.** `pattern_ballistics_decoupled` and `pattern_visual_jitter`.
- **Retained and mapped fields.** `view_pitch_deg` maps to `Vertical Recoil`, `view_yaw_random_deg` and `view_yaw_bias_deg` map to `Horizontal Recoil`, `idle_sway_scale` maps to `Aiming Idle Sway`, and `gun_kickback_z`, `gun_roll_random_deg`, and `view_roll_deg` serve as visual baselines scaled by `visual_recoil_scale`.

## 6. Phased implementation plan

1. **Phase 1: Physics core and ADS versus hipfire ballistics.** Updated `GunplayProfile`, `ar_cod_default_profile.tres`, `GunKickController`, `IdleSwayController`, `CameraRecoilHolder`, and `ShootManager.get_aim_ray()`.
2. **Phase 2: Presets, 1:1 simulator, and live burst tester.** Updated `GunplayPresets`, `RecoilTargetSimulator`, and `LiveRecoilTester` including 3-burst live envelopes.
3. **Phase 3: Modular workbench UI and 2D live preview.** Replaced `gunplay_tuning_hud.gd` with modular panels, **Solo** and **Mute**, 30 Hz live preview, and 3-burst envelope rendering.
4. **Phase 4: Regression tests and documentation sync.** Upgraded all four headless test scripts to cover AC #1 through #7 and synced project documentation.

## 7. Acceptance criteria

All four headless test suites must verify and pass these assertions:

1. **Gun kick shifts ADS ballistics.** With vertical, horizontal, and idle sway set to `0` and FAS at `100%`, non-zero `Recoil Gun Kick` shifts ADS impacts significantly away from origin.
2. **Visual recoil has zero ballistic impact.** Deterministic bursts at `visual_recoil_scale = 0.0` and `2.0` match within `< 0.001 m` per shot.
3. **Hipfire ignores gun kick.** At `ads_alpha = 0` with zero viewkick and zero spread, `Gun Kick` does not deflect the hipfire ray.
4. **Idle sway and firing aim stability affect ADS ballistics.** Non-zero `Aiming Idle Sway` shifts ADS rays over time, and lowering `Firing Aim Stability` from `100%` to `30%` significantly increases shot-to-shot deviation.
5. **Deterministic seed repeats accurately.** With all six dimensions active under `DETERMINISTIC_SEED`, two reset 30-round bursts match within `< 0.001 m` per shot.
6. **UI modularity and Solo or Mute behavior.** **Solo** zeroes the other five dimensions and restores them when toggled off, **Mute** zeroes and restores one dimension, dragging a core slider updates 2D preview data, switching presets preserves `lab_rng_mode`, and every UI script stays at or below 350 lines.
7. **Baseline invariants hold.** Default weapon remains `JAK Headhunter` (`id = 6`, three attachments, `layers = 2`, `cast_shadow = 0`), default range remains `BULLSEYE_CLEAN` with dummy collisions disabled, and default ADS eye distance remains `0.105 m`.
