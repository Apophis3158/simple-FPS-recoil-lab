# Tuning and extension guide

English | [简体中文](zh-CN/TUNING_GUIDE.md)

This guide lists the workbench parameters for FPS Recoil Lab, explains how to diagnose gunplay feel issues, and documents how to add presets, modular weapons, or custom recoil patterns.

## 1. First-tab outer multipliers (`Tab` then Outer Tuning)

Opening the workbench with `Tab` shows a pinned top bar with weapon switching (`JAK Headhunter` and `AssaultRifle`), four presets plus **Reset**, and the **Lab RNG** mode toggle. Tab 1 displays six outer multiplier sliders scaled from `0%` to `250%` in `5%` steps around a `100%` (`1.0x`) baseline, with the resulting effective physical value shown in parentheses next to each slider.

- **Outer-only Solo and Mute.** Clicking **Solo** temporarily zeroes the other five outer multipliers and restores them when toggled off. Clicking **Mute** zeroes only that row's outer multiplier. Neither action alters the base weapon parameters on Tab 2.
- **One-click slider reset.** Every slider row across all tabs has a trailing reset button that highlights when modified and disables at baseline. Right-clicking any slider performs the same reset. Tab 1 also has a **Reset all to 100%** button at the top.

| Dimension | Outer multiplier field (`0%` to `250%`) | Scaled base fields | ADS ballistics | Hipfire ballistics | Recommended test |
| --- | --- | --- | --- | --- | --- |
| Vertical Recoil | `outer_vertical_mult` | `view_pitch_deg`, `view_pitch_random_deg` | Real upward climb | Real upward climb | Click **Solo** to inspect pure vertical climb and pull-down demand |
| Horizontal Recoil | `outer_horizontal_mult` | `view_yaw_random_deg`, `view_yaw_bias_deg` | Real lateral bounce | Real lateral bounce | Load preset `4` or raise to `150%` to `200%` and run a `LIVE_RNG` 3-burst envelope |
| Recoil Gun Kick | `outer_gun_kick_mult` | `gun_kick_pitch_deg`, `gun_kick_yaw_deg` | Real deflection | Ignored (`0` effect) | Click **Solo** and toggle **ADS** versus **Hipfire**: ADS shifts upward while hipfire stays centered |
| Firing Instability | `outer_fas_mult` | `get_firing_aim_deviation_deg()` (base `firing_aim_stability` and `firing_aim_max_dev_deg` live on Tab 2) | Real shot-to-shot drift | Minor spread effect | Compare `0%` (zero random drift) against `200%` on the 2D canvas |
| Aiming Idle Sway | `outer_idle_sway_mult` | `idle_sway_scale` (figure-eight sway plus idle jitter) | Real drift (`Left Shift` steadies) | Minimal | Click **Solo**, set to `200%`, watch ADS drift, and hold `Left Shift` to steady |
| Visual Recoil | `outer_visual_mult` | `visual_recoil_scale` (Z kickback and roll) | Strict `0` effect | Strict `0` effect | Drag between `0%` and `200%`: the 2D dashed path stays fixed (`delta = 0.000 m`) while 3D kickback and roll change |

### 1.1 Built-in Call of Duty presets (`1` through `4`)

Switching a preset or clicking **Reset** clears **Solo** and **Mute**, restores the base and physics parameters of `last_preset_index`, and resets all six outer multipliers to `100%`. It does not overwrite random mode, optic eye distance, or range settings. All four presets keep `view_recovery_ratio = 1.0`.

| Key | Preset name | Decal color | Tuning profile |
| --- | --- | --- | --- |
| `1` | MWIII Balanced Baseline | Orange | Moderate vertical and horizontal recoil, moderate gun kick, 78% firing aim stability, and balanced visual feedback |
| `2` | MWII Heavy Visual and Gun Kick | Cyan | High gun kick, low firing aim stability (45%), and 180% visual Z and roll for strong sight bounce and visual shake |
| `3` | Laser Beam | Green | Minimal gun kick, 95% firing aim stability, low sway, and light visual recoil as a high-stability control |
| `4` | High Horizontal Bounce | Purple | Strong lateral bounce and lower firing aim stability (52%), suited for `LIVE_RNG` 3-burst envelope tests |

### 1.2 Random modes and comparison workflow

- **`DETERMINISTIC_SEED` (default, `lab_seed = 1337`).** Runs all six physics dimensions with a fixed seed and calls `WeaponManager.reset_burst_state()` before each burst so 30-round patterns repeat accurately for controlled comparisons.
- **`LIVE_RNG` (toggled with `V` or the top bar button).** Uses live random numbers on every channel. Use the 3-burst envelope button on the left panel to view spread bandwidth and per-shot mean drift on both the 3D target and 2D canvas.
- **Preview and live verification loop.** Press `Tab` to open the workbench, drag sliders or toggle **Solo** and **Mute** while watching the 30 Hz dashed preview on the left, then click the live fire comparison button to shoot through `ShootManager` and inspect run A versus run B with height, width, 90th percentile radius, and delta metrics. Press `C` to clear bullet decals.

## 2. Secondary tabs (Tabs 2 through 5)

- **Tab 2, Recoil Values.** Holds 12 base weapon parameters: `view_pitch_deg`, `view_pitch_random_deg`, `view_yaw_random_deg`, `view_yaw_bias_deg`, `gun_kick_pitch_deg`, `gun_kick_yaw_deg`, `firing_aim_stability` (`0%` to `100%`, higher is steadier), `firing_aim_max_dev_deg`, `idle_sway_scale`, `idle_jitter_amplitude_deg`, `visual_recoil_scale`, and `fire_rate_rpm` or `pattern_spread_scale`. Each slider resets to the active preset baseline.
- **Tab 3, Physics Phases.** Holds IRM and SRM burst-phase multipliers (`irm_shots`, `irm_view_mult`, `irm_gun_mult`, `srm_start_shot`, `srm_view_mult`, `srm_gun_mult`), recovery settings (`view_recovery_delay`, `view_recovery_speed`, `view_recovery_ratio`, `gun_centering_delay`, `gun_centering_speed`, `gun_max_pitch_deg`, `gun_max_yaw_deg`), and second-order spring settings (`gun_pos_stiffness`, `gun_pos_damping`, `gun_rot_stiffness`, `gun_rot_damping`, with critical damping near $2\sqrt{k}$). Each slider resets to the active preset baseline.
- **Tab 4, Optics and ADS.** Controls `ads_speed` (resets to preset baseline), `ads_eye_distance` (default `10.5 cm`), `ads_zoom_multiplier`, `ads_sensitivity_multiplier` (captured and reset per weapon via individual slider reset or the optic reset button), and **ADS Toggle**.
- **Tab 5, Range and Controls.** Switches range mode (`BULLSEYE_CLEAN`, `DUMMY_RANGE`, or `COMBINED` with automatic dummy collision isolation), clears decals (`C`), resets dummies, toggles `SCREEN_CENTER` (`B`), infinite ammo, decal rendering, and the base movement debug HUD.

## 3. Troubleshooting feel issues

| Symptom | Cause | Adjustment |
| --- | --- | --- |
| Weapon shakes heavily while 2D and 3D impacts do not change | You adjusted `Visual Recoil`, you are in `SCREEN_CENTER` (`B`) mode, or you are firing from hipfire | Confirm `TRUE_OPTIC_MUZZLE` on Tab 5 (press `B`) and adjust `Recoil Gun Kick` or `Firing Instability` while aiming down sights |
| Burst climbs too fast or feels uncontrollable | Outer multipliers or base values are too high, or recovery ratio is too low | Lower vertical, horizontal, or gun kick multipliers on Tab 1, reset them to `100%`, or confirm `view_recovery_ratio = 1.0` on Tab 3 |
| Weapon return feels sluggish or oscillates | Spring stiffness is too low or damping is well below critical damping $2\sqrt{k}$ | Increase spring stiffness (`280` to `380`) and damping (`20` to `30`) on Tab 3 |
| Optic clips near the camera or reticle jumps out of the lens | `Gun Kick` or `Visual Recoil` is too high, or eye distance is too small | Lower outer multipliers or increase `ads_eye_distance` on Tab 4 (default `10.5 cm`) |
| Reticle dips below the target after stopping fire | `CameraRecoilHolder.consume_manual_input()` was modified so manual pull-down no longer subtracts from `recoil_target` | Restore `consume_manual_input()`, or set `view_recovery_ratio = 0.0` on Tab 3 to disable auto-recovery |
| Reticle drifts slightly while standing still in ADS | `Aiming Idle Sway` (breathing sway plus idle jitter) is active | Hold `Left Shift` to steady aim, or click **Mute** on `Aiming Idle Sway` on Tab 1 |
| Dummy targets or movement debug stats are hidden | The lab hides non-essential range props by default with zero collision | Open Tab 5 and switch to `DUMMY_RANGE` or enable the movement debug HUD |

## 4. Extending the lab

### 4.1 Add or edit a preset

1. Open `Scripts/Gunplay/gunplay_presets.gd` and edit or append a dictionary in `get_presets()`. Define `id`, `name`, `short_name`, `color_name`, `decal_color`, and `values` covering the six core dimensions. Do not put `lab_rng_mode`, `lab_seed`, or `outer_*_mult` inside a preset dictionary.
2. If you change short button labels, update `short_labels` in `Scripts/UI/recoil_lab_topbar.gd` while keeping every UI script at or below 350 lines.
3. Run all four headless test scripts and confirm exit code `0`.

### 4.2 Add a modular weapon with a parallax optic

Use `Scenes/Weapons/jak_headhunter_carbine.tscn` as the reference:

1. Create a `.tscn` under `Scenes/Weapons/` and attach `Scripts/Weapons/viewmodel_layer_setup.gd` to the root so every child `.glb` mesh gets `layers = 2` and `cast_shadow = 0`. Use metric scale `(1, 1, 1)` with muzzle facing `-Z`, up along `+Y`, and right along `+X`.
2. Add attachment mount nodes (`TopRailMount`, `UnderbarrelMount`, `MuzzleMount`) and muzzle markers (`AttackPoint`, `MuzzleFlashSpawner`). Instance attachments from `Scenes/Attachments/`. Optics must include a `LensMesh` using `Shaders/red_dot_parallax.gdshader` and a `%SightAimPoint` with local `-Z` pointing forward.
3. Create a `WeaponResource` (`.tres`) under `Resources/Weapons/` with a unique `weapon_id`, link a `GunplayProfile` such as `ar_cod_default_profile.tres`, and set `pos_val[0]`, `pos_val[1] = Vector3.ZERO`, and `ads_eye_distance = 0.105`.
4. Add a `WeaponSlot` under `%WeaponContainer` in `player_character_scene.tscn`, register it in `WeaponManager.start_weapons`, and run all four headless test scripts.

### 4.3 Edit the fixed recoil pattern

1. Edit `steps: Array[Vector2]` in `Resources/Gunplay/ar_fixed_recoil_pattern.tres`. Each `Vector2(vertical_scale, horizontal_scale)` corresponds to a zero-based shot index and loops from `loop_start_index` once the end is reached.
2. Run all four headless test scripts from the repository root and confirm exit code `0`:

```bash
godot --headless --path . --script res://Tests/recoil_mode_selftest.gd
godot --headless --path . --script res://Tests/recoil_ballistics_integration.gd
godot --headless --path . --script res://Tests/mw3_weapon_integration.gd
godot --headless --path . --script res://Tests/range_and_ui_integration.gd
```
