extends Node3D

class_name CameraRecoilHolder

## ViewKickPivot: second-order spring-damper camera recoil with per-shot pitch/yaw/roll,
## IRM / SRM burst multipliers, configurable auto-centering recovery ratio, and seamless
## manual counter-aim cancellation.
## Exposes `get_ballistics_camera_transform()` with visual camera roll stripped so
## Visual Recoil never leaks into ADS ballistic ray computation.

@onready var camera_holder: CameraHolder = %CameraHolder
@onready var mouse_pitch_pivot: Node3D = %MousePitchPivot
@onready var weapon_manager: WeaponManager = %WeaponManager

var recoil_spring: SpringDamper3D = SpringDamper3D.new(180.0, 21.0)
var recoil_target: Vector3 = Vector3.ZERO
var _time_since_shot: float = 999.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	process_priority = 20
	_rng.randomize()


func _process(delta: float) -> void:
	step_simulation(delta, _get_active_profile())


## Advances viewkick recovery and spring integration by delta seconds.
## Driven in sub-frame lockstep by WeaponManager during live fire, or directly by tests.
func step_simulation(delta: float, profile: GunplayProfile) -> void:
	if delta <= 0.0:
		return
	if profile != null:
		recoil_spring.configure(profile.view_stiffness, profile.view_damping)

	var prev_time: float = _time_since_shot
	_time_since_shot += delta

	# Roll always recovers smoothly to zero.
	var roll_speed: float = maxf(profile.view_recovery_speed if profile != null else 7.5, 8.0)
	recoil_target.z = lerpf(recoil_target.z, 0.0, 1.0 - exp(-roll_speed * delta))
	if absf(recoil_target.z) < 0.00005:
		recoil_target.z = 0.0

	# Pitch & yaw auto-center after the recovery delay when recovery is enabled.
	if profile != null and profile.view_recovery_enabled and _time_since_shot > profile.view_recovery_delay:
		var rec_dt: float = maxf(0.0, _time_since_shot - maxf(prev_time, profile.view_recovery_delay))
		var rec_blend: float = 1.0 - exp(-profile.view_recovery_speed * rec_dt)
		recoil_target.x = lerpf(recoil_target.x, 0.0, rec_blend)
		recoil_target.y = lerpf(recoil_target.y, 0.0, rec_blend)
		if absf(recoil_target.x) < 0.00005:
			recoil_target.x = 0.0
		if absf(recoil_target.y) < 0.00005:
			recoil_target.y = 0.0

	recoil_spring.target = recoil_target
	rotation = recoil_spring.step(delta)


func apply_view_kick(
	profile: GunplayProfile,
	ads_alpha: float,
	pattern_step: Vector2 = Vector2.ZERO,
	deterministic: bool = true,
	shot_index: int = -1,
) -> void:
	if profile == null or !profile.view_kick_enabled:
		return

	recoil_spring.configure(profile.view_stiffness, profile.view_damping)

	var seed_val: int = profile.lab_seed
	var mult: float = lerpf(profile.view_hip_multiplier, profile.view_ads_multiplier, ads_alpha)
	var phase_v: float = profile.get_burst_view_multiplier(shot_index)
	var eff_pitch: float = profile.get_effective_view_pitch_deg()
	var eff_pitch_rand: float = profile.get_effective_view_pitch_random_deg()
	var eff_yaw_bias: float = profile.get_effective_view_yaw_bias_deg()
	var eff_yaw_rand: float = profile.get_effective_view_yaw_random_deg()
	var vis_scale: float = profile.get_effective_visual_recoil_scale()

	var pitch_deg: float = 0.0
	var yaw_deg: float = 0.0
	var roll_deg: float = 0.0
	var has_vertical: bool = absf(eff_pitch) > 0.0001
	var has_horizontal: bool = absf(eff_yaw_rand) > 0.0001 or absf(eff_yaw_bias) > 0.0001

	if deterministic:
		var pitch_jitter: float = DeterministicJitter.symmetric(shot_index, 0, seed_val)
		var yaw_jitter: float = DeterministicJitter.symmetric(shot_index, 1, seed_val)
		var roll_jitter: float = DeterministicJitter.symmetric(shot_index, 2, seed_val)
		if has_vertical:
			var climb: float = maxf(pattern_step.x, 0.0) * profile.pattern_pitch_scale
			pitch_deg = (eff_pitch * climb + eff_pitch_rand * pitch_jitter) * phase_v
		if has_horizontal:
			yaw_deg = (eff_yaw_bias + eff_yaw_rand * (
				pattern_step.y * profile.pattern_yaw_scale + 0.35 * yaw_jitter
			)) * phase_v
		roll_deg = profile.view_roll_deg * (0.45 * pattern_step.y + 0.75 * roll_jitter) * vis_scale
	else:
		if has_vertical:
			pitch_deg = (eff_pitch + _rng.randf_range(-eff_pitch_rand, eff_pitch_rand)) * phase_v
		if has_horizontal:
			yaw_deg = (eff_yaw_bias + _rng.randf_range(-eff_yaw_rand, eff_yaw_rand)) * phase_v
		roll_deg = _rng.randf_range(-profile.view_roll_deg, profile.view_roll_deg) * vis_scale

	var pitch_rad: float = deg_to_rad(pitch_deg) * mult
	var yaw_rad: float = -deg_to_rad(yaw_deg) * mult
	var roll_rad: float = deg_to_rad(roll_deg) * mult

	# Split each shot into recoverable (held on this pivot) and permanent climb (transferred
	# immediately to the look pivots while offsetting spring.value so world angle doesn't snap).
	var rec_ratio: float = clampf(profile.view_recovery_ratio, 0.0, 1.0) if profile.view_recovery_enabled else 0.0
	var perm_pitch: float = pitch_rad * (1.0 - rec_ratio)
	var perm_yaw: float = yaw_rad * (1.0 - rec_ratio)
	var rec_pitch: float = pitch_rad * rec_ratio
	var rec_yaw: float = yaw_rad * rec_ratio

	if camera_holder != null:
		camera_holder.apply_permanent_recoil_pitch(perm_pitch)
		camera_holder.apply_permanent_recoil_yaw(perm_yaw)

	recoil_spring.add_displacement(Vector3(-perm_pitch, -perm_yaw, 0.0))

	var max_pitch_rad: float = deg_to_rad(profile.view_max_pitch_deg)
	recoil_target.x = clampf(recoil_target.x + rec_pitch, -max_pitch_rad, max_pitch_rad)
	recoil_target.y += rec_yaw
	recoil_target.z += roll_rad

	recoil_spring.add_impulse(Vector3(pitch_rad, yaw_rad, roll_rad) * profile.view_kick_velocity_boost)
	rotation = recoil_spring.value
	_time_since_shot = 0.0


## Returns the world-space transform of main_camera with pure visual camera roll (Z)
## stripped, keeping exact look orientation plus ballistic Viewkick pitch & yaw.
func get_ballistics_camera_transform(main_camera: Camera3D) -> Transform3D:
	if main_camera == null:
		return global_transform
	var parent_node: Node3D = get_parent() as Node3D
	if parent_node == null:
		return main_camera.global_transform
	var aim_rot: Vector3 = Vector3(recoil_spring.value.x, recoil_spring.value.y, 0.0)
	var holder_no_roll: Transform3D = parent_node.global_transform * Transform3D(Basis.from_euler(aim_rot), position)
	return holder_no_roll * main_camera.transform


func consume_manual_input(pitch_delta: float, yaw_delta: float) -> Vector2:
	# Pulling down / counter-aiming first cancels active recoverable recoil so the camera
	# does not dip below the player's compensated aim point after firing stops.
	var profile: GunplayProfile = _get_active_profile()
	if profile != null and !profile.recoil_compensation_enabled:
		return Vector2(pitch_delta, yaw_delta)

	if pitch_delta < 0.0 and recoil_target.x > 0.0:
		var cancel_pitch: float = minf(-pitch_delta, recoil_target.x)
		recoil_target.x -= cancel_pitch
		recoil_spring.value.x -= cancel_pitch
		pitch_delta += cancel_pitch

	if absf(yaw_delta) > 0.0 and absf(recoil_target.y) > 0.00001 and signf(yaw_delta) == -signf(recoil_target.y):
		var cancel_yaw: float = minf(absf(yaw_delta), absf(recoil_target.y)) * signf(recoil_target.y)
		recoil_target.y -= cancel_yaw
		recoil_spring.value.y -= cancel_yaw
		yaw_delta += cancel_yaw

	return Vector2(pitch_delta, yaw_delta)


func reset_recoil() -> void:
	recoil_target = Vector3.ZERO
	recoil_spring.reset()
	rotation = Vector3.ZERO
	_time_since_shot = 999.0


func set_recoil_values(_base_rot_speed: float, _target_rot_speed: float) -> void:
	# Legacy compatibility stub: stiffness & damping are driven by GunplayProfile.
	pass


func add_recoil(recoil_value: Vector3) -> void:
	# Legacy compatibility fallback when no GunplayProfile is attached.
	var jitter_y: float = 0.0
	var jitter_z: float = 0.0
	var profile: GunplayProfile = _get_active_profile()
	if profile == null or !profile.is_deterministic_seed():
		jitter_y = _rng.randf_range(-recoil_value.y, recoil_value.y)
		jitter_z = _rng.randf_range(-recoil_value.z, recoil_value.z)
	recoil_target += Vector3(recoil_value.x, jitter_y, jitter_z)
	_time_since_shot = 0.0


func _get_active_profile() -> GunplayProfile:
	if weapon_manager != null:
		return weapon_manager.get_active_gunplay_profile()
	return null
