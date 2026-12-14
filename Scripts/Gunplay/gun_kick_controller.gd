class_name GunKickController
extends Node3D

## Drives GunKickNode with two strictly decoupled physical channels:
##   1. Ballistic Aim Offset (`aim_spring` + accumulated `gun_aim_target`, Pitch X / Yaw Y only):
##      Moves the weapon/optic off screen-center during bursts (Recoil Gun Kick) plus
##      per-shot Firing Aim Stability micro-jitter. Feeds directly into ADS ballistics.
##   2. Pure Visual Recoil (`visual_pos_spring` + `visual_roll_spring`, scaled by `visual_recoil_scale`):
##      Drives local Z/X/Y kickback and Z roll twist only. Exposed separately from
##      `get_aim_only_transform()` so Visual Recoil has strictly zero ballistic impact.

@onready var weapon_manager: WeaponManager = %WeaponManager

## Ballistic off-center aim channel (Pitch X, Yaw Y; Z is always 0.0).
var aim_spring: SpringDamper3D = SpringDamper3D.new(240.0, 18.0)
var gun_aim_target: Vector2 = Vector2.ZERO

## Pure visual recoil channels (never enter ballistic ray computation).
var visual_pos_spring: SpringDamper3D = SpringDamper3D.new(280.0, 21.0)
var visual_roll_spring: SpringDamper3D = SpringDamper3D.new(240.0, 18.0)

## Compatibility aliases for legacy callers/tests inspecting spring state.
var pos_spring: SpringDamper3D:
	get:
		return visual_pos_spring

var rot_spring: SpringDamper3D:
	get:
		return aim_spring

var _time_since_shot: float = 999.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	process_priority = 70
	_rng.randomize()


func apply_kick(
	profile: GunplayProfile,
	ads_alpha: float,
	pattern_step: Vector2 = Vector2.ZERO,
	deterministic: bool = true,
	shot_index: int = -1,
) -> void:
	if profile == null:
		return

	visual_pos_spring.configure(profile.gun_pos_stiffness, profile.gun_pos_damping)
	aim_spring.configure(profile.gun_rot_stiffness, profile.gun_rot_damping)
	visual_roll_spring.configure(profile.gun_rot_stiffness, profile.gun_rot_damping)

	var seed_val: int = profile.lab_seed
	var mult: float = lerpf(profile.gun_hip_multiplier, profile.gun_ads_multiplier, ads_alpha)
	var phase_g: float = profile.get_burst_gun_multiplier(shot_index)

	# 1. Ballistic Gun Kick (Pitch X / Yaw Y accumulation) + Firing Aim Stability optic jitter.
	var gk_pitch_rad: float = 0.0
	var gk_yaw_rad: float = 0.0
	if profile.gun_kick_enabled:
		var jitter_gk_yaw: float = (
			DeterministicJitter.symmetric(shot_index, 4, seed_val)
			if deterministic
			else _rng.randf_range(-1.0, 1.0)
		)
		var climb: float = (0.65 + 0.35 * maxf(pattern_step.x, 0.0)) * (profile.pattern_pitch_scale if deterministic else 1.0)
		var swing_y: float = (
			0.55 * pattern_step.y * profile.pattern_yaw_scale + 0.45 * jitter_gk_yaw
			if deterministic
			else jitter_gk_yaw
		)
		gk_pitch_rad = deg_to_rad(profile.get_effective_gun_kick_pitch_deg() * climb * phase_g) * mult
		gk_yaw_rad = -deg_to_rad(profile.get_effective_gun_kick_yaw_deg() * swing_y * phase_g) * mult

	var fas_pitch_rad: float = 0.0
	var fas_yaw_rad: float = 0.0
	var fas_dev_deg: float = profile.get_firing_aim_deviation_deg()
	if fas_dev_deg > 0.0001:
		var fas_p: float = (
			DeterministicJitter.symmetric(shot_index, 6, seed_val)
			if deterministic
			else _rng.randf_range(-1.0, 1.0)
		)
		var fas_y: float = (
			DeterministicJitter.symmetric(shot_index, 7, seed_val)
			if deterministic
			else _rng.randf_range(-1.0, 1.0)
		)
		fas_pitch_rad = deg_to_rad(fas_dev_deg * fas_p)
		fas_yaw_rad = deg_to_rad(fas_dev_deg * fas_y)

	var max_pitch_rad: float = deg_to_rad(profile.gun_max_pitch_deg)
	var max_yaw_rad: float = deg_to_rad(profile.gun_max_yaw_deg)
	gun_aim_target.x = clampf(gun_aim_target.x + gk_pitch_rad, -max_pitch_rad * 0.5, max_pitch_rad)
	gun_aim_target.y = clampf(gun_aim_target.y + gk_yaw_rad, -max_yaw_rad, max_yaw_rad)

	var rot_omega: float = sqrt(maxf(aim_spring.stiffness, 1.0))
	var kick_aim: Vector3 = Vector3(gk_pitch_rad + fas_pitch_rad, gk_yaw_rad + fas_yaw_rad, 0.0)
	if kick_aim.length_squared() > 0.0:
		aim_spring.add_displacement(kick_aim * 0.35)
		aim_spring.add_impulse(kick_aim * (rot_omega * 1.65))

	# 2. Pure Visual Recoil (local Z/X/Y kickback + Z roll twist), scaled by effective visual scale.
	var vis_scale: float = profile.get_effective_visual_recoil_scale()
	if profile.gun_kick_enabled and vis_scale > 0.0001:
		var jitter_x: float = (
			DeterministicJitter.symmetric(shot_index, 3, seed_val)
			if deterministic
			else _rng.randf_range(-1.0, 1.0)
		)
		var jitter_roll: float = (
			DeterministicJitter.symmetric(shot_index, 5, seed_val)
			if deterministic
			else _rng.randf_range(-1.0, 1.0)
		)
		var kick_pos: Vector3 = Vector3(
			profile.gun_kick_x_random * jitter_x,
			profile.gun_kick_y,
			profile.gun_kickback_z,
		) * mult * vis_scale
		var roll_factor: float = (0.35 * pattern_step.y + 0.90 * jitter_roll) if deterministic else jitter_roll
		var kick_roll: Vector3 = Vector3(
			0.0,
			0.0,
			deg_to_rad(profile.gun_roll_random_deg * roll_factor) * mult * vis_scale,
		)
		var pos_omega: float = sqrt(maxf(visual_pos_spring.stiffness, 1.0))
		var roll_omega: float = sqrt(maxf(visual_roll_spring.stiffness, 1.0))
		visual_pos_spring.add_displacement(kick_pos * 0.25)
		visual_pos_spring.add_impulse(kick_pos * (pos_omega * 2.1))
		visual_roll_spring.add_displacement(kick_roll * 0.25)
		visual_roll_spring.add_impulse(kick_roll * (roll_omega * 2.1))

	_time_since_shot = 0.0
	_clamp_springs(profile)
	_apply_node_transform()


func _process(delta: float) -> void:
	if weapon_manager == null:
		return

	var profile: GunplayProfile = weapon_manager.get_active_gunplay_profile()
	step_simulation(delta, profile)


## Advances the gun kick springs and centering decay by delta seconds.
## Separated from _process so headless tests can step deterministically if needed.
func step_simulation(delta: float, profile: GunplayProfile) -> void:
	var prev_time: float = _time_since_shot
	_time_since_shot += delta

	if profile != null:
		visual_pos_spring.configure(profile.gun_pos_stiffness, profile.gun_pos_damping)
		aim_spring.configure(profile.gun_rot_stiffness, profile.gun_rot_damping)
		visual_roll_spring.configure(profile.gun_rot_stiffness, profile.gun_rot_damping)
		if !profile.gun_kick_enabled:
			gun_aim_target = Vector2.ZERO
		elif _time_since_shot > profile.gun_centering_delay:
			var decay_dt: float = maxf(0.0, _time_since_shot - maxf(prev_time, profile.gun_centering_delay))
			var center_blend: float = 1.0 - exp(-profile.gun_centering_speed * decay_dt)
			gun_aim_target.x = lerpf(gun_aim_target.x, 0.0, center_blend)
			gun_aim_target.y = lerpf(gun_aim_target.y, 0.0, center_blend)
			if absf(gun_aim_target.x) < 0.00005:
				gun_aim_target.x = 0.0
			if absf(gun_aim_target.y) < 0.00005:
				gun_aim_target.y = 0.0
	else:
		gun_aim_target = Vector2.ZERO

	aim_spring.target = Vector3(gun_aim_target.x, gun_aim_target.y, 0.0)
	aim_spring.step(delta)
	aim_spring.value.z = 0.0

	visual_pos_spring.target = Vector3.ZERO
	visual_roll_spring.target = Vector3.ZERO
	visual_pos_spring.step(delta)
	visual_roll_spring.step(delta)

	if profile != null:
		_clamp_springs(profile)

	_apply_node_transform()


## Returns ONLY the ballistic Pitch/Yaw transform of GunKickNode (zero visual translation,
## zero visual Roll). ShootManager substitutes this transform at GunKickNode so
## Visual Recoil has mathematically 0.0m ballistic leakage.
func get_aim_only_transform() -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(aim_spring.value.x, aim_spring.value.y, 0.0)), Vector3.ZERO)


func get_aim_offset_rad() -> Vector2:
	return Vector2(aim_spring.value.x, aim_spring.value.y)


func _apply_node_transform() -> void:
	position = visual_pos_spring.value
	rotation = Vector3(aim_spring.value.x, aim_spring.value.y, visual_roll_spring.value.z)


func _clamp_springs(profile: GunplayProfile) -> void:
	var max_z: float = profile.gun_max_kickback_z
	if weapon_manager != null and weapon_manager.current_weapon != null and weapon_manager.current_weapon.resources != null:
		var eye_dist: float = weapon_manager.current_weapon.resources.ads_eye_distance
		var ads_safe_z: float = maxf(0.015, eye_dist - 0.045)
		max_z = lerpf(max_z, minf(max_z, ads_safe_z), weapon_manager.ads_alpha)
	visual_pos_spring.value.z = clampf(visual_pos_spring.value.z, -0.02, max_z)

	var max_pitch_rad: float = deg_to_rad(profile.gun_max_pitch_deg)
	var max_yaw_rad: float = deg_to_rad(profile.gun_max_yaw_deg)
	aim_spring.value.x = clampf(aim_spring.value.x, -max_pitch_rad * 0.5, max_pitch_rad)
	aim_spring.value.y = clampf(aim_spring.value.y, -max_yaw_rad, max_yaw_rad)
	aim_spring.value.z = 0.0


func reset() -> void:
	gun_aim_target = Vector2.ZERO
	_time_since_shot = 999.0
	aim_spring.reset()
	visual_pos_spring.reset()
	visual_roll_spring.reset()
	position = Vector3.ZERO
	rotation = Vector3.ZERO
