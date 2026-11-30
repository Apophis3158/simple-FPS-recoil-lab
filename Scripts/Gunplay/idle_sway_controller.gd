class_name IdleSwayController
extends Node3D

## Drives IdleSwayNode with a figure-8 Lissajous curve blended with smooth simplex noise.
## Attenuates during ADS and stabilizes to near-zero while holding breath (Left Shift).

@onready var weapon_manager: WeaponManager = %WeaponManager

var _time: float = 0.0
var _breath_alpha: float = 0.0
var _noise: FastNoiseLite = FastNoiseLite.new()


func _ready() -> void:
	process_priority = 60
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 1.0
	_noise.seed = 2026


func _process(delta: float) -> void:
	if weapon_manager == null or weapon_manager.current_weapon == null:
		return

	var profile: GunplayProfile = weapon_manager.get_active_gunplay_profile()
	if profile == null:
		return

	if !profile.idle_sway_enabled:
		var reset_blend: float = 1.0 - exp(-12.0 * delta)
		position = position.lerp(Vector3.ZERO, reset_blend)
		rotation = rotation.lerp(Vector3.ZERO, reset_blend)
		return

	_time += delta

	var target_breath: float = 1.0 if weapon_manager.is_holding_breath else 0.0
	var breath_blend: float = 1.0 - exp(-profile.hold_breath_lerp_speed * delta)
	_breath_alpha = lerpf(_breath_alpha, target_breath, breath_blend)
	if absf(_breath_alpha - target_breath) < 0.0005:
		_breath_alpha = target_breath

	var ads_scale: float = lerpf(1.0, profile.idle_ads_multiplier, weapon_manager.ads_alpha)
	var breath_scale: float = lerpf(1.0, profile.hold_breath_multiplier, _breath_alpha)
	var total_scale: float = ads_scale * breath_scale * profile.idle_sway_scale

	var phase: float = _time * profile.idle_frequency
	var n_t: float = _time * profile.idle_noise_frequency
	var nx: float = _noise.get_noise_2d(n_t, 11.3)
	var ny: float = _noise.get_noise_2d(n_t, 37.7)
	var nz: float = _noise.get_noise_2d(n_t, 73.1)
	var nw: float = profile.idle_noise_weight
	# FIXED_PATTERN keeps the full FastNoiseLite breathing layer (same gunplay richness
	# as RANDOM). ShootManager decouples the ballistics ray from this pose, so the
	# visual sway no longer perturbs the fixed trajectory.
	if profile.is_fixed_pattern():
		nw *= profile.pattern_idle_noise_scale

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

	position = target_pos
	rotation = target_rot


func get_breath_alpha() -> float:
	return _breath_alpha


func reset() -> void:
	_breath_alpha = 0.0
	position = Vector3.ZERO
	rotation = Vector3.ZERO
