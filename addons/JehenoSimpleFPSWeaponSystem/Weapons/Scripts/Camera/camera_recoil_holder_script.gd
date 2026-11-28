extends Node3D

class_name CameraRecoilHolder

## ViewKickPivot: second-order spring-damper camera recoil with per-shot pitch/yaw/roll,
## configurable auto-centering recovery ratio, and seamless manual counter-aim cancellation.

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
	var profile: GunplayProfile = _get_active_profile()
	if profile != null:
		recoil_spring.configure(profile.view_stiffness, profile.view_damping)

	_time_since_shot += delta

	# Roll always recovers smoothly to zero.
	var roll_speed: float = maxf(profile.view_recovery_speed if profile != null else 7.5, 8.0)
	recoil_target.z = lerpf(recoil_target.z, 0.0, 1.0 - exp(-roll_speed * delta))
	if absf(recoil_target.z) < 0.00005:
		recoil_target.z = 0.0

	# Pitch & yaw auto-center after the recovery delay when recovery is enabled.
	if profile != null and profile.view_recovery_enabled and _time_since_shot >= profile.view_recovery_delay:
		var rec_blend: float = 1.0 - exp(-profile.view_recovery_speed * delta)
		recoil_target.x = lerpf(recoil_target.x, 0.0, rec_blend)
		recoil_target.y = lerpf(recoil_target.y, 0.0, rec_blend)
		if absf(recoil_target.x) < 0.00005:
			recoil_target.x = 0.0
		if absf(recoil_target.y) < 0.00005:
			recoil_target.y = 0.0

	recoil_spring.target = recoil_target
	rotation = recoil_spring.step(delta)


func apply_view_kick(profile: GunplayProfile, ads_alpha: float) -> void:
	if profile == null or !profile.view_kick_enabled:
		return

	recoil_spring.configure(profile.view_stiffness, profile.view_damping)

	var mult: float = lerpf(profile.view_hip_multiplier, profile.view_ads_multiplier, ads_alpha)
	var pitch_deg: float = profile.view_pitch_deg + _rng.randf_range(-profile.view_pitch_random_deg, profile.view_pitch_random_deg)
	var yaw_deg: float = profile.view_yaw_bias_deg + _rng.randf_range(-profile.view_yaw_random_deg, profile.view_yaw_random_deg)
	var roll_deg: float = _rng.randf_range(-profile.view_roll_deg, profile.view_roll_deg)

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
	_time_since_shot = 0.0


func consume_manual_input(pitch_delta: float, yaw_delta: float) -> Vector2:
	# Pulling down / counter-aiming first cancels active recoverable recoil so the camera
	# does not dip below the player's compensated aim point after firing stops.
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
	recoil_target += Vector3(
		recoil_value.x,
		_rng.randf_range(-recoil_value.y, recoil_value.y),
		_rng.randf_range(-recoil_value.z, recoil_value.z),
	)
	_time_since_shot = 0.0


func _get_active_profile() -> GunplayProfile:
	if weapon_manager != null:
		return weapon_manager.get_active_gunplay_profile()
	return null
