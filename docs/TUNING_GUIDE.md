# Tuning and extension guide

English | [简体中文](zh-CN/TUNING_GUIDE.md)

This guide documents the workbench parameters, common feel issues, and how to add presets, weapons, or recoil patterns.

## 1. Outer multipliers (Tab 1)

Press `Tab` to open the workbench. The top bar switches weapons (`JAK Headhunter` and `AssaultRifle`), loads the four presets or resets to the active preset, and toggles random mode.

Tab 1 exposes six outer multipliers scaled from `0%` to `250%` in `5%` steps around a `100%` (`1.0x`) baseline. The effective physical value appears next to each slider.

- **Solo** temporarily zeroes the other five outer multipliers and restores them when toggled off. **Mute** zeroes only that row. Neither changes base weapon parameters on Tab 2.
- Every slider across all tabs has a trailing reset button and supports right-click reset. Tab 1 also has a reset-all button at the top.

| Dimension | Multiplier field | Scaled base fields | ADS impact | Hipfire impact | Quick check |
| --- | --- | --- | --- | --- | --- |
| Vertical Recoil | `outer_vertical_mult` | `view_pitch_deg`, `view_pitch_random_deg` | Real climb | Real climb | **Solo** to measure pure vertical climb |
| Horizontal Recoil | `outer_horizontal_mult` | `view_yaw_random_deg`, `view_yaw_bias_deg` | Real lateral bounce | Real lateral bounce | Raise to `150%` to `200%` and run a `LIVE_RNG` 3-burst envelope |
| Recoil Gun Kick | `outer_gun_kick_mult` | `gun_kick_pitch_deg`, `gun_kick_yaw_deg` | Real deflection | Ignored (`0`) | **Solo** and compare ADS against hipfire |
| Firing Instability | `outer_fas_mult` | `get_firing_aim_deviation_deg()` | Real shot-to-shot drift | Minor spread | Compare `0%` against `200%` on the 2D canvas |
| Aiming Idle Sway | `outer_idle_sway_mult` | `idle_sway_scale` | Real drift (`Left Shift` steadies) | Minimal | **Solo** at `200%`, then hold `Left Shift` |
| Visual Recoil | `outer_visual_mult` | `visual_recoil_scale` | Strict `0` | Strict `0` | Drag between `0%` and `200%`: 2D path stays fixed while 3D kickback and roll change |

### Built-in presets (`1` through `4`)

Loading a preset or clicking **Reset** clears **Solo** and **Mute**, restores the base and physics values of `last_preset_index`, and resets all six outer multipliers to `100%`. Random mode, optic eye distance, and range mode stay untouched. All four presets keep `view_recovery_ratio = 1.0`.

| Key | Preset | Decal color | Profile |
| --- | --- | --- | --- |
| `1` | Balanced Baseline | Orange | Moderate vertical and horizontal recoil, moderate gun kick, 78% firing aim stability, balanced visual kick |
| `2` | Heavy Visual and Gun Kick | Cyan | High gun kick, 45% firing aim stability, and 180% visual Z and roll |
| `3` | High Stability | Green | Low gun kick, 95% firing aim stability, low sway, light visual recoil |
| `4` | High Horizontal Bounce | Purple | Strong lateral bounce and 52% firing aim stability, suited for `LIVE_RNG` 3-burst envelopes |

### Random modes

- `DETERMINISTIC_SEED` (default, `lab_seed = 1337`) keeps all six physics channels active and calls `WeaponManager.reset_burst_state()` before each burst so 30-round patterns repeat accurately for side-by-side comparison.
- `LIVE_RNG` (`V`) uses live random numbers on every channel and enables 3-burst envelope tests to inspect spread variance.

## 2. Secondary tabs (Tabs 2 through 5)

- **Tab 2, Recoil Values.** Holds 12 base parameters: `view_pitch_deg`, `view_pitch_random_deg`, `view_yaw_random_deg`, `view_yaw_bias_deg`, `gun_kick_pitch_deg`, `gun_kick_yaw_deg`, `firing_aim_stability` (`0%` to `100%`, higher is steadier), `firing_aim_max_dev_deg`, `idle_sway_scale`, `idle_jitter_amplitude_deg`, `visual_recoil_scale`, and `fire_rate_rpm` or `pattern_spread_scale`. Each resets to the active preset baseline.
- **Tab 3, Physics Phases.** Holds IRM and SRM burst multipliers (`irm_shots`, `irm_view_mult`, `irm_gun_mult`, `srm_start_shot`, `srm_view_mult`, `srm_gun_mult`), recovery settings (`view_recovery_delay`, `view_recovery_speed`, `view_recovery_ratio`, `gun_centering_delay`, `gun_centering_speed`, `gun_max_pitch_deg`, `gun_max_yaw_deg`), and spring constants (`gun_pos_stiffness`, `gun_pos_damping`, `gun_rot_stiffness`, `gun_rot_damping`, with critical damping near $2\sqrt{k}$).
- **Tab 4, Optics and ADS.** Controls `ads_speed`, `ads_eye_distance` (default `10.5 cm`), `ads_zoom_multiplier`, `ads_sensitivity_multiplier`, and **ADS Toggle**. Eye distance, zoom, and sensitivity reset to each weapon's captured defaults.
- **Tab 5, Range and Controls.** Switches range mode (`BULLSEYE_CLEAN`, `DUMMY_RANGE`, or `COMBINED`), clears decals (`C`), resets dummies, toggles `SCREEN_CENTER` (`B`), infinite ammo, decal rendering, and the movement debug HUD.

## 3. Troubleshooting feel issues

| Symptom | Likely cause | Fix |
| --- | --- | --- |
| Weapon shakes heavily while bullet impacts do not move | You changed `Visual Recoil`, `SCREEN_CENTER` (`B`) is active, or you are firing from hipfire | Switch back to `TRUE_OPTIC_MUZZLE` (`B`) and tune `Recoil Gun Kick` or `Firing Instability` in ADS |
| Burst climbs too fast | Multipliers or base values are too high, or `view_recovery_ratio` is low | Lower vertical, horizontal, or gun kick multipliers on Tab 1, or set `view_recovery_ratio = 1.0` on Tab 3 |
| Weapon return feels sluggish or oscillates | Spring stiffness is low or damping is well below $2\sqrt{k}$ | Raise spring stiffness (`280` to `380`) and damping (`20` to `30`) on Tab 3 |
| Optic clips near the camera or reticle leaves the lens | `Gun Kick` or `Visual Recoil` is high, or `ads_eye_distance` is too short | Lower outer multipliers or raise `ads_eye_distance` on Tab 4 |
| Reticle dips below target after stopping fire | `CameraRecoilHolder.consume_manual_input()` is not subtracting pull-down from `recoil_target` | Keep `consume_manual_input()` intact, or set `view_recovery_ratio = 0.0` on Tab 3 |
| Reticle drifts while standing still in ADS | `Aiming Idle Sway` is active | Hold `Left Shift` to steady aim, or **Mute** `Aiming Idle Sway` on Tab 1 |
| Dummies or movement stats are hidden | Default range mode is `BULLSEYE_CLEAN` | Switch to `DUMMY_RANGE` or enable the movement HUD on Tab 5 |

## 4. Extending the lab

### Add or edit a preset

1. Edit `get_presets()` in `Scripts/Gunplay/gunplay_presets.gd`. Set `id`, `name`, `short_name`, `color_name`, `decal_color`, and `values`. Do not put `lab_rng_mode`, `lab_seed`, or `outer_*_mult` inside a preset dictionary.
2. If you change button labels, update `short_labels` in `Scripts/UI/recoil_lab_topbar.gd`.
3. Run all four headless test scripts and verify exit code `0`.

### Add a modular weapon

Use `Scenes/Weapons/jak_headhunter_carbine.tscn` as a template:

1. Create a `.tscn` under `Scenes/Weapons/` and attach `Scripts/Weapons/viewmodel_layer_setup.gd` to the root so all child meshes receive `layers = 2` and `cast_shadow = 0`. Use metric scale `(1, 1, 1)` with muzzle along `-Z`, up along `+Y`, and right along `+X`.
2. Add mount nodes (`TopRailMount`, `UnderbarrelMount`, `MuzzleMount`) and muzzle markers (`AttackPoint`, `MuzzleFlashSpawner`). Optics need a `LensMesh` using `Shaders/red_dot_parallax.gdshader` and a `%SightAimPoint` facing local `-Z`.
3. Create a `WeaponResource` (`.tres`) under `Resources/Weapons/` with a unique `weapon_id`, link a `GunplayProfile`, and set `pos_val[0]`, `pos_val[1] = Vector3.ZERO`, and `ads_eye_distance = 0.105`.
4. Add a `WeaponSlot` under `%WeaponContainer` in `player_character_scene.tscn`, register it in `WeaponManager.start_weapons`, and run the headless tests.

### Edit the fixed recoil pattern

Edit `steps: Array[Vector2]` in `Resources/Gunplay/ar_fixed_recoil_pattern.tres`. Each `Vector2(vertical_scale, horizontal_scale)` maps to a zero-based shot index and loops from `loop_start_index` at the end of the array. Then run the headless tests:

```bash
godot --headless --path . --script res://Tests/recoil_mode_selftest.gd
godot --headless --path . --script res://Tests/recoil_ballistics_integration.gd
godot --headless --path . --script res://Tests/mw3_weapon_integration.gd
godot --headless --path . --script res://Tests/range_and_ui_integration.gd
```
