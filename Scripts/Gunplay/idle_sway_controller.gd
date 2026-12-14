class_name IdleSwayController
extends Node3D

## Drives IdleSwayNode with a figure-8 Lissajous curve blended with smooth simplex noise
## plus layered high-frequency Idle Jitter (sym.gg / COD mechanics).
## Remains active while firing and directly affects ADS ballistics; attenuates during ADS
## and stabilizes to near-zero while holding breath (Left Shift).

@onready var weapon_manager: WeaponManager = %WeaponManager

var _time: float = 0.0
var _phase_offset: float = 0.0
var _breath_alpha: float = 0.0
var _noise: FastNoiseLite = FastNoiseLite.new()
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	process_priority = 60
	_rng.randomize()
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 1.0
	_noise.seed = 2026


func _process(delta: float) -> void:
	if weapon_manager == null or weapon_manager.current_weapon == null:
		return

	var profile: GunplayProfile = weapon_manager.get_active_gunplay_profile()
	if profile == null:
		return

	var eff_sway: float = profile.get_effective_idle_sway_scale()
	if !profile.idle_sway_enabled or eff_sway <= 0.0001:
		var reset_blend: float = 1.0 - exp(-12.0 * delta)
		position = position.lerp(Vector3.ZERO, reset_blend)
		rotation = rotation.lerp(Vector3.ZERO, reset_blend)
		if position.length_squared() < 1e-10:
			position = Vector3.ZERO
		if rotation.length_squared() < 1e-10:
			rotation = Vector3.ZERO
		return

	_time += delta

	var target_breath: float = 1.0 if weapon_manager.is_holding_breath else 0.0
	var breath_blend: float = 1.0 - exp(-profile.hold_breath_lerp_speed * delta)
	_breath_alpha = lerpf(_breath_alpha, target_breath, breath_blend)
	if absf(_breath_alpha - target_breath) < 0.0005:
		_breath_alpha = target_breath

	_apply_sway_pose(profile, weapon_manager.ads_alpha)


func _apply_sway_pose(profile: GunplayProfile, ads_alpha: float) -> void:
	var eff_sway: float = profile.get_effective_idle_sway_scale()
	if !profile.idle_sway_enabled or eff_sway <= 0.0001:
		position = Vector3.ZERO
		rotation = Vector3.ZERO
		return

	var ads_scale: float = lerpf(1.0, profile.idle_ads_multiplier, ads_alpha)
	var breath_scale: float = lerpf(1.0, profile.hold_breath_multiplier, _breath_alpha)
	var total_scale: float = ads_scale * breath_scale * eff_sway

	var t: float = _phase_offset + _time
	var phase: float = t * profile.idle_frequency
	var n_t: float = t * profile.idle_noise_frequency
	var nx: float = _noise.get_noise_2d(n_t, 11.3)
	var ny: float = _noise.get_noise_2d(n_t, 37.7)
	var nz: float = _noise.get_noise_2d(n_t, 73.1)
	var nw: float = profile.idle_noise_weight

	var target_pos: Vector3 = Vector3(
		(sin(phase) + nx * nw) * profile.idle_pos_amplitude.x,
		(sin(phase * 2.0) + ny * nw) * profile.idle_pos_amplitude.y,
		0.0,
	) * total_scale

	var rot_rad: Vector3 = Vector3(
		deg_to_rad(profile.idle_rot_amplitude_deg.x),
		deg_to_rad(profile.idle_rot_amplitude_deg.y),
		deg_to_rad(profile.idle_rot_amplitude_deg.z),
	)
	var target_rot: Vector3 = Vector3(
		(sin(phase * 2.0 + 0.4) + ny * nw) * rot_rad.x,
		(sin(phase) + nx * nw) * rot_rad.y,
		(cos(phase) + nz * nw) * rot_rad.z,
	) * total_scale

	# Layered high-frequency Idle Jitter (affects Pitch/Yaw POA directly).
	if profile.idle_jitter_amplitude_deg > 0.0001:
		var jitter_t: float = t * profile.idle_jitter_frequency
		var jx: float = _noise.get_noise_2d(jitter_t, 127.4)
		var jy: float = _noise.get_noise_2d(jitter_t, 251.9)
		var jitter_rad: float = deg_to_rad(profile.idle_jitter_amplitude_deg)
		target_rot.x += jy * jitter_rad * total_scale
		target_rot.y += jx * jitter_rad * total_scale

	position = target_pos
	rotation = target_rot


## Resets time, breath state, and phase/noise seed so deterministic bursts reproduce
## identical idle sway trajectories from shot 0 onward.
func reset_phase(seed_value: int, deterministic: bool = true) -> void:
	_time = 0.0
	_breath_alpha = 0.0
	if deterministic:
		_phase_offset = DeterministicJitter.hash01(0, 10, seed_value) * TAU
		_noise.seed = int(DeterministicJitter.hash01(0, 11, seed_value) * 1000000.0) + 1
	else:
		_phase_offset = _rng.randf_range(0.0, TAU)
		_noise.seed = _rng.randi_range(1, 1000000)

	if weapon_manager != null:
		var profile: GunplayProfile = weapon_manager.get_active_gunplay_profile()
		if profile != null:
			_apply_sway_pose(profile, weapon_manager.ads_alpha)
			return
	position = Vector3.ZERO
	rotation = Vector3.ZERO


func get_breath_alpha() -> float:
	return _breath_alpha


func reset() -> void:
	_time = 0.0
	_breath_alpha = 0.0
	position = Vector3.ZERO
	rotation = Vector3.ZERO
