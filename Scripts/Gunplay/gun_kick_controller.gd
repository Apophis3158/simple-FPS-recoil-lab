class_name GunKickController
extends Node3D

## Drives GunKickNode with independent second-order springs for position (Z kickback / X / Y)
## and rotation (visual pitch muzzle climb, yaw jitter, roll twist).

@onready var weapon_manager: WeaponManager = %WeaponManager

var pos_spring: SpringDamper3D = SpringDamper3D.new(280.0, 21.0)
var rot_spring: SpringDamper3D = SpringDamper3D.new(240.0, 18.0)
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	process_priority = 70
	_rng.randomize()


func apply_kick(
	profile: GunplayProfile,
	ads_alpha: float,
	pattern_step: Vector2 = Vector2.ZERO,
	fixed_pattern: bool = false,
	shot_index: int = -1,
) -> void:
	if profile == null or !profile.gun_kick_enabled:
		return

	pos_spring.configure(profile.gun_pos_stiffness, profile.gun_pos_damping)
	rot_spring.configure(profile.gun_rot_stiffness, profile.gun_rot_damping)

	var mult: float = lerpf(profile.gun_hip_multiplier, profile.gun_ads_multiplier, ads_alpha)
	var kick_pos: Vector3 = Vector3.ZERO
	var kick_rot: Vector3 = Vector3.ZERO
	if fixed_pattern:
		# FIXED_PATTERN: same amplitudes as RANDOM, driven by deterministic shot-index
		# jitter plus the pattern swing, so the weapon twists on EVERY shot (MWII feel).
		var j: float = profile.pattern_visual_jitter
		var jitter_x: float = DeterministicJitter.symmetric(shot_index, 3) * j
		var jitter_yaw: float = DeterministicJitter.symmetric(shot_index, 4) * j
		var jitter_roll: float = DeterministicJitter.symmetric(shot_index, 5) * j
		var swing: float = pattern_step.y
		var climb: float = (0.65 + 0.35 * maxf(pattern_step.x, 0.0)) * profile.pattern_pitch_scale
		kick_pos = Vector3(
			profile.gun_kick_x_random * jitter_x,
			profile.gun_kick_y,
			profile.gun_kickback_z,
		) * mult
		kick_rot = Vector3(
			deg_to_rad(profile.gun_pitch_deg * climb),
			-deg_to_rad(profile.gun_yaw_random_deg * (0.5 * swing * profile.pattern_yaw_scale + 0.85 * jitter_yaw)),
			deg_to_rad(profile.gun_roll_random_deg * (0.35 * swing + 0.90 * jitter_roll)),
		) * mult
	else:
		# RANDOM: legacy per-shot jitter, unchanged.
		kick_pos = Vector3(
			_rng.randf_range(-profile.gun_kick_x_random, profile.gun_kick_x_random),
			profile.gun_kick_y,
			profile.gun_kickback_z,
		) * mult
		kick_rot = Vector3(
			deg_to_rad(profile.gun_pitch_deg),
			deg_to_rad(_rng.randf_range(-profile.gun_yaw_random_deg, profile.gun_yaw_random_deg)),
			deg_to_rad(_rng.randf_range(-profile.gun_roll_random_deg, profile.gun_roll_random_deg)),
		) * mult

	# 25% immediate kick + velocity impulse scaled by natural frequency so peak amplitude
	# cleanly hits the configured kickback/pitch and rebounds elastically.
	var pos_omega: float = sqrt(maxf(pos_spring.stiffness, 1.0))
	var rot_omega: float = sqrt(maxf(rot_spring.stiffness, 1.0))

	pos_spring.add_displacement(kick_pos * 0.25)
	pos_spring.add_impulse(kick_pos * (pos_omega * 2.1))
	rot_spring.add_displacement(kick_rot * 0.25)
	rot_spring.add_impulse(kick_rot * (rot_omega * 2.1))

	_clamp_springs(profile)


func _process(delta: float) -> void:
	if weapon_manager == null:
		return

	var profile: GunplayProfile = weapon_manager.get_active_gunplay_profile()
	if profile != null:
		pos_spring.configure(profile.gun_pos_stiffness, profile.gun_pos_damping)
		rot_spring.configure(profile.gun_rot_stiffness, profile.gun_rot_damping)
		if !profile.gun_kick_enabled:
			pos_spring.target = Vector3.ZERO
			rot_spring.target = Vector3.ZERO

	pos_spring.target = Vector3.ZERO
	rot_spring.target = Vector3.ZERO
	pos_spring.step(delta)
	rot_spring.step(delta)

	if profile != null:
		_clamp_springs(profile)

	position = pos_spring.value
	rotation = rot_spring.value


func _clamp_springs(profile: GunplayProfile) -> void:
	var max_z: float = profile.gun_max_kickback_z
	if weapon_manager != null and weapon_manager.current_weapon != null and weapon_manager.current_weapon.resources != null:
		var eye_dist: float = weapon_manager.current_weapon.resources.ads_eye_distance
		var ads_safe_z: float = maxf(0.015, eye_dist - 0.045)
		max_z = lerpf(max_z, minf(max_z, ads_safe_z), weapon_manager.ads_alpha)
	pos_spring.value.z = clampf(pos_spring.value.z, -0.02, max_z)
	var max_pitch_rad: float = deg_to_rad(profile.gun_max_pitch_deg)
	rot_spring.value.x = clampf(rot_spring.value.x, -max_pitch_rad * 0.5, max_pitch_rad)


func reset() -> void:
	pos_spring.reset()
	rot_spring.reset()
	position = Vector3.ZERO
	rotation = Vector3.ZERO
