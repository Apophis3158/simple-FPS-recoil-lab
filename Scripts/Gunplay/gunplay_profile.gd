class_name GunplayProfile
extends Resource

## Modular COD / sym.gg-aligned gunplay preset storing orthogonal parameters for:
##   1. Vertical & Horizontal Viewkick (CameraRecoilHolder) + IRM / SRM burst multipliers
##   2. Ballistic Recoil Gun Kick (Pitch/Yaw off-center accumulation + centering)
##   3. Firing Aim Stability (per-shot ADS aim deviation & reticle micro-jitter)
##   4. Aiming Idle Sway & Idle Jitter (always active while firing)
##   5. Pure Visual Recoil (0 ballistic impact: Z kickback & roll)
##   6. Gun Bob & Look Sway
##   7. Independent 100%-baseline outer adjustment multipliers (`outer_*_mult`)

## Unified lab randomness source:
## - DETERMINISTIC_SEED: every ballistic and visual jitter channel (plus IdleSway phase
##   on reset) is derived from lab_seed + shot_index for exact A/B reproducibility.
## - LIVE_RNG: real RandomNumberGenerator variance for realistic burst dispersion envelopes.
enum LabRngMode {
	DETERMINISTIC_SEED,
	LIVE_RNG,
}

## Legacy compatibility alias for Phase 2/3 callers; maps 1:1 to LabRngMode.
enum RecoilMode {
	FIXED_PATTERN,
	RANDOM,
}

@export_group("Outer Multipliers (100% Baseline)")
## Independent outer tuning scalars (1.0 == 100% weapon/preset base value).
## Effective recoil = base parameter * outer_*_mult.
@export_range(0.0, 2.5, 0.05) var outer_vertical_mult: float = 1.0
@export_range(0.0, 2.5, 0.05) var outer_horizontal_mult: float = 1.0
@export_range(0.0, 2.5, 0.05) var outer_gun_kick_vertical_mult: float = 1.0
@export_range(0.0, 2.5, 0.05) var outer_gun_kick_horizontal_mult: float = 1.0
@export_range(0.0, 2.5, 0.05) var outer_fas_mult: float = 1.0
@export_range(0.0, 2.5, 0.05) var outer_idle_sway_mult: float = 1.0
@export_range(0.0, 2.5, 0.05) var outer_bob_mult: float = 1.0
@export_range(0.0, 2.5, 0.05) var outer_visual_mult: float = 1.0

@export_group("Lab RNG & Recoil Pattern")
@export var lab_rng_mode: LabRngMode = LabRngMode.DETERMINISTIC_SEED
@export var lab_seed: int = DeterministicJitter.DEFAULT_SEED
@export var fixed_recoil_pattern: RecoilPattern = null
@export_range(0.0, 3.0, 0.05) var pattern_pitch_scale: float = 1.0
@export_range(0.0, 3.0, 0.05) var pattern_yaw_scale: float = 1.0
@export_range(0.05, 2.0, 0.05) var pattern_reset_delay: float = 0.35
## 1.0 == full weapon spread cone radius in DETERMINISTIC_SEED mode; 0.0 == no base spread.
@export_range(0.0, 2.0, 0.05) var pattern_spread_scale: float = 0.70

@export_group("Burst Phase Multipliers (IRM / SRM)")
## Initial Recoil Multiplier: applies to shot_index < irm_shots (takes precedence over SRM).
@export_range(0, 15, 1) var irm_shots: int = 4
@export_range(0.0, 3.0, 0.05) var irm_view_mult: float = 1.0
@export_range(0.0, 3.0, 0.05) var irm_gun_mult: float = 1.0
## Sustained Recoil Multiplier: applies to shot_index >= srm_start_shot.
@export_range(1, 30, 1) var srm_start_shot: int = 8
@export_range(0.0, 3.0, 0.05) var srm_view_mult: float = 1.0
@export_range(0.0, 3.0, 0.05) var srm_gun_mult: float = 1.0

@export_group("Fire Rate & ADS")
@export_range(200.0, 1400.0, 10.0) var fire_rate_rpm: float = 720.0
@export_range(3.0, 25.0, 0.5) var ads_speed: float = 12.5

@export_group("View Kick (Vertical & Horizontal Recoil)")
@export var view_kick_enabled: bool = true
@export_range(0.0, 10.0, 0.05) var view_pitch_deg: float = 1.55
@export_range(0.0, 5.0, 0.05) var view_pitch_random_deg: float = 0.25
@export_range(-5.0, 5.0, 0.05) var view_yaw_bias_deg: float = 0.18
@export_range(0.0, 5.0, 0.05) var view_yaw_random_deg: float = 0.55
@export_range(0.0, 5.0, 0.05) var view_roll_deg: float = 0.50
@export_range(0.0, 3.0, 0.05) var view_hip_multiplier: float = 1.0
@export_range(0.0, 3.0, 0.05) var view_ads_multiplier: float = 0.72
@export_range(10.0, 800.0, 5.0) var view_stiffness: float = 180.0
@export_range(1.0, 80.0, 0.5) var view_damping: float = 21.0
@export_range(0.0, 30.0, 0.25) var view_kick_velocity_boost: float = 5.5
@export var view_recovery_enabled: bool = true
@export var recoil_compensation_enabled: bool = true
@export_range(0.0, 1.0, 0.01) var view_recovery_delay: float = 0.08
@export_range(0.5, 30.0, 0.5) var view_recovery_speed: float = 7.5
@export_range(0.0, 1.0, 0.05) var view_recovery_ratio: float = 1.0
@export_range(1.0, 45.0, 0.5) var view_max_pitch_deg: float = 18.0

@export_group("Recoil Gun Kick (Ballistic Off-Center Aim)")
@export var gun_kick_enabled: bool = true
@export_range(0.0, 15.0, 0.05) var gun_kick_pitch_deg: float = 1.15
@export_range(0.0, 10.0, 0.05) var gun_kick_yaw_deg: float = 0.80
@export_range(0.0, 1.0, 0.01) var gun_centering_delay: float = 0.04
@export_range(1.0, 40.0, 0.5) var gun_centering_speed: float = 11.0
@export_range(1.0, 25.0, 0.5) var gun_max_pitch_deg: float = 7.5
@export_range(0.5, 20.0, 0.5) var gun_max_yaw_deg: float = 5.5
@export_range(10.0, 1200.0, 5.0) var gun_rot_stiffness: float = 240.0
@export_range(1.0, 80.0, 0.5) var gun_rot_damping: float = 18.0
@export_range(0.0, 3.0, 0.05) var gun_hip_multiplier: float = 1.0
@export_range(0.0, 3.0, 0.05) var gun_ads_multiplier: float = 0.85

@export_group("Firing Aim Stability")
## 1.0 (100%) = zero stability deviation; 0.0 = full firing_aim_max_dev_deg per-shot deviation.
@export_range(0.0, 1.0, 0.01) var firing_aim_stability: float = 0.82
@export_range(0.0, 3.0, 0.05) var firing_aim_max_dev_deg: float = 0.85

@export_group("Visual Recoil (Zero Ballistic Impact)")
## Scales all pure-visual recoil channels (Z/X/Y kickback, gun roll, camera roll).
@export_range(0.0, 2.5, 0.05) var visual_recoil_scale: float = 1.0
@export_range(10.0, 1200.0, 5.0) var gun_pos_stiffness: float = 280.0
@export_range(1.0, 80.0, 0.5) var gun_pos_damping: float = 21.0
@export_range(0.0, 0.15, 0.002) var gun_kickback_z: float = 0.032
@export_range(-0.05, 0.05, 0.001) var gun_kick_y: float = 0.004
@export_range(0.0, 0.05, 0.001) var gun_kick_x_random: float = 0.003
@export_range(0.0, 15.0, 0.1) var gun_roll_random_deg: float = 2.2
@export_range(0.01, 0.15, 0.005) var gun_max_kickback_z: float = 0.085

@export_group("Idle Sway")
@export var idle_sway_enabled: bool = true
@export_range(0.0, 2.5, 0.05) var idle_sway_scale: float = 1.0
@export_range(0.1, 5.0, 0.05) var idle_frequency: float = 1.15
@export var idle_pos_amplitude: Vector2 = Vector2(0.0045, 0.0032)
@export var idle_rot_amplitude_deg: Vector3 = Vector3(0.45, 0.60, 0.35)
@export_range(0.0, 2.0, 0.05) var idle_noise_weight: float = 0.35
@export_range(0.05, 3.0, 0.05) var idle_noise_frequency: float = 0.45
## Smaller layered high-frequency idle jitter (sym.gg Idle Jitter).
@export_range(0.0, 1.0, 0.01) var idle_jitter_amplitude_deg: float = 0.08
@export_range(0.5, 20.0, 0.5) var idle_jitter_frequency: float = 5.5
@export_range(0.0, 1.0, 0.02) var idle_ads_multiplier: float = 0.22
@export_range(0.0, 0.5, 0.01) var hold_breath_multiplier: float = 0.02
@export_range(1.0, 30.0, 0.5) var hold_breath_lerp_speed: float = 9.0

@export_group("Viewbob / Gunbob & Look Sway")
@export_range(0.0, 2.5, 0.05) var view_bob_scale: float = 1.0
@export var gun_bob_enabled: bool = true
@export_range(0.0, 2.5, 0.05) var gun_bob_scale: float = 1.0
@export_range(1.0, 25.0, 0.5) var bob_walk_freq: float = 9.5
@export_range(1.0, 25.0, 0.5) var bob_sprint_freq: float = 13.5
@export_range(1.0, 25.0, 0.5) var bob_ads_freq: float = 7.5
@export var bob_walk_pos_amp: Vector3 = Vector3(0.011, 0.009, 0.004)
@export var bob_sprint_pos_amp: Vector3 = Vector3(0.022, 0.016, 0.009)
@export var bob_walk_rot_amp_deg: Vector3 = Vector3(0.65, 0.45, 1.10)
@export var bob_sprint_rot_amp_deg: Vector3 = Vector3(1.40, 1.10, 2.40)
@export_range(0.0, 1.0, 0.02) var bob_ads_multiplier: float = 0.20
@export var strafe_tilt_enabled: bool = true
@export_range(0.0, 10.0, 0.1) var strafe_tilt_roll_deg: float = 2.6
@export_range(0.0, 0.05, 0.001) var strafe_tilt_pos_x: float = 0.008
@export_range(0.0, 1.0, 0.02) var strafe_tilt_ads_multiplier: float = 0.28
@export_range(1.0, 30.0, 0.5) var strafe_tilt_speed: float = 10.0
@export var look_sway_enabled: bool = true
@export var look_sway_pos_amount: Vector2 = Vector2(0.00055, 0.00045)
@export var look_sway_rot_amount_deg: Vector3 = Vector3(0.075, 0.095, 0.065)
@export var look_sway_max_pos: Vector2 = Vector2(0.024, 0.018)
@export var look_sway_max_rot_deg: Vector3 = Vector3(3.2, 4.2, 3.0)
@export_range(0.0, 1.0, 0.02) var look_sway_ads_multiplier: float = 0.30
@export_range(10.0, 800.0, 5.0) var look_sway_stiffness: float = 160.0
@export_range(1.0, 80.0, 0.5) var look_sway_damping: float = 22.0

## Non-exported compatibility bridges for Phase 2/3 modules still referencing legacy names.
var recoil_mode: RecoilMode:
	get:
		return RecoilMode.FIXED_PATTERN if lab_rng_mode == LabRngMode.DETERMINISTIC_SEED else RecoilMode.RANDOM
	set(value):
		lab_rng_mode = LabRngMode.DETERMINISTIC_SEED if value == RecoilMode.FIXED_PATTERN else LabRngMode.LIVE_RNG

var gun_pitch_deg: float:
	get:
		return gun_kick_pitch_deg
	set(value):
		gun_kick_pitch_deg = value

var gun_yaw_random_deg: float:
	get:
		return gun_kick_yaw_deg
	set(value):
		gun_kick_yaw_deg = value


var outer_gun_kick_mult: float:
	get:
		return (outer_gun_kick_vertical_mult + outer_gun_kick_horizontal_mult) * 0.5
	set(value):
		outer_gun_kick_vertical_mult = value
		outer_gun_kick_horizontal_mult = value


func reset_outer_multipliers() -> void:
	outer_vertical_mult = 1.0
	outer_horizontal_mult = 1.0
	outer_gun_kick_vertical_mult = 1.0
	outer_gun_kick_horizontal_mult = 1.0
	outer_fas_mult = 1.0
	outer_idle_sway_mult = 1.0
	outer_bob_mult = 1.0
	outer_visual_mult = 1.0


func has_default_outer_multipliers() -> bool:
	return (
		is_equal_approx(outer_vertical_mult, 1.0)
		and is_equal_approx(outer_horizontal_mult, 1.0)
		and is_equal_approx(outer_gun_kick_vertical_mult, 1.0)
		and is_equal_approx(outer_gun_kick_horizontal_mult, 1.0)
		and is_equal_approx(outer_fas_mult, 1.0)
		and is_equal_approx(outer_idle_sway_mult, 1.0)
		and is_equal_approx(outer_bob_mult, 1.0)
		and is_equal_approx(outer_visual_mult, 1.0)
	)


func get_effective_view_pitch_deg() -> float:
	return view_pitch_deg * maxf(outer_vertical_mult, 0.0)


func get_effective_view_pitch_random_deg() -> float:
	return view_pitch_random_deg * maxf(outer_vertical_mult, 0.0)


func get_effective_view_yaw_bias_deg() -> float:
	return view_yaw_bias_deg * maxf(outer_horizontal_mult, 0.0)


func get_effective_view_yaw_random_deg() -> float:
	return view_yaw_random_deg * maxf(outer_horizontal_mult, 0.0)


func get_effective_gun_kick_pitch_deg() -> float:
	return gun_kick_pitch_deg * maxf(outer_gun_kick_vertical_mult, 0.0)


func get_effective_gun_kick_yaw_deg() -> float:
	return gun_kick_yaw_deg * maxf(outer_gun_kick_horizontal_mult, 0.0)


func get_effective_gun_bob_scale() -> float:
	return maxf(gun_bob_scale, 0.0) * maxf(outer_bob_mult, 0.0)


func get_effective_view_bob_scale() -> float:
	return maxf(view_bob_scale, 0.0) * maxf(outer_bob_mult, 0.0)


func get_effective_idle_sway_scale() -> float:
	return maxf(idle_sway_scale, 0.0) * maxf(outer_idle_sway_mult, 0.0)


func get_effective_visual_recoil_scale() -> float:
	return maxf(visual_recoil_scale, 0.0) * maxf(outer_visual_mult, 0.0)


func is_deterministic_seed() -> bool:
	return lab_rng_mode == LabRngMode.DETERMINISTIC_SEED


func is_fixed_pattern() -> bool:
	return is_deterministic_seed()


## Returns the equivalent half-angle firing stability deviation in degrees.
## 100% stability (1.0) -> 0.0 deg; 0% stability (0.0) -> firing_aim_max_dev_deg * outer_fas_mult.
func get_firing_aim_deviation_deg() -> float:
	var instability: float = 1.0 - clampf(firing_aim_stability, 0.0, 1.0)
	return maxf(firing_aim_max_dev_deg, 0.0) * instability * maxf(outer_fas_mult, 0.0)


## sym.gg IRM / SRM multiplier for Viewkick (IRM takes priority over SRM).
func get_burst_view_multiplier(shot_index: int) -> float:
	if shot_index < 0:
		return 1.0
	if irm_shots > 0 and shot_index < irm_shots:
		return irm_view_mult
	if shot_index >= srm_start_shot:
		return srm_view_mult
	return 1.0


## sym.gg IRM / SRM multiplier for Recoil Gun Kick (IRM takes priority over SRM).
func get_burst_gun_multiplier(shot_index: int) -> float:
	if shot_index < 0:
		return 1.0
	if irm_shots > 0 and shot_index < irm_shots:
		return irm_gun_mult
	if shot_index >= srm_start_shot:
		return srm_gun_mult
	return 1.0


func to_dict() -> Dictionary:
	var result: Dictionary = {}
	for prop in get_property_list():
		var usage: int = int(prop["usage"])
		if (usage & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0 and (usage & PROPERTY_USAGE_EDITOR) != 0:
			var key: String = String(prop["name"])
			result[key] = get(key)
	return result


func apply_dict(data: Dictionary) -> void:
	for key in data.keys():
		var prop_name: StringName = StringName(key)
		if prop_name in self:
			set(prop_name, data[key])
