class_name GunBobController
extends Node3D

## Drives GunBobNode with three decoupled motion components in camera-aligned space:
## 1) Walk / Sprint / ADS-move rhythmic figure-8 bob
## 2) Lateral strafe tilt and horizontal shift
## 3) Spring-damped mouse-look inertia lag (Look Sway)

@onready var camera_holder: CameraHolder = %CameraHolder
@onready var weapon_manager: WeaponManager = %WeaponManager

var _play_char: PlayerCharacter = null
var simulated_move_speed: float = 0.0
var _bob_phase: float = 0.0
var _bob_weight: float = 0.0
var _strafe_value: float = 0.0

var _look_pos_spring: SpringDamper3D = SpringDamper3D.new(160.0, 22.0)
var _look_rot_spring: SpringDamper3D = SpringDamper3D.new(160.0, 22.0)


func _ready() -> void:
	process_priority = 65
	if camera_holder != null:
		_play_char = camera_holder.get_parent() as PlayerCharacter


func _process(delta: float) -> void:
	if weapon_manager == null or weapon_manager.current_weapon == null:
		return

	var profile: GunplayProfile = weapon_manager.get_active_gunplay_profile()
	if profile == null:
		return

	var motion_scale: float = profile.get_effective_gun_bob_scale()
	var ads_alpha: float = weapon_manager.ads_alpha

	# 1. Walk / Sprint / ADS rhythmic bob
	var bob_pos: Vector3 = Vector3.ZERO
	var bob_rot: Vector3 = Vector3.ZERO
	if profile.gun_bob_enabled and (_play_char != null or simulated_move_speed > 0.25):
		var horiz_speed: float = (
			Vector2(_play_char.velocity.x, _play_char.velocity.z).length()
			if _play_char != null
			else 0.0
		)
		var eff_speed: float = maxf(horiz_speed, simulated_move_speed)
		var is_moving_on_floor: bool = (simulated_move_speed > 0.25) or (_play_char != null and _play_char.is_on_floor() and horiz_speed > 0.25)
		var state_name: String = ""
		if _play_char != null and _play_char.state_machine != null:
			state_name = _play_char.state_machine.curr_state_name
		var sprint_alpha: float = 1.0 if (simulated_move_speed <= 0.25 and state_name == "Run" and ads_alpha < 0.25) else 0.0
		var walk_ref: float = _play_char.walk_speed if _play_char != null else 6.0
		var target_weight: float = clampf(eff_speed / maxf(walk_ref, 1.0), 0.0, 1.35) if is_moving_on_floor else 0.0
		_bob_weight = lerpf(_bob_weight, target_weight, 1.0 - exp(-10.0 * delta))

		var base_freq: float = lerpf(profile.bob_walk_freq, profile.bob_sprint_freq, sprint_alpha)
		var freq: float = lerpf(base_freq, profile.bob_ads_freq, ads_alpha)
		if is_moving_on_floor:
			_bob_phase += delta * freq
		else:
			# Settle phase smoothly when standing still so bob doesn't freeze mid-stride.
			_bob_phase = fmod(_bob_phase, TAU)

		var bob_ads_scale: float = lerpf(1.0, profile.bob_ads_multiplier, ads_alpha) * motion_scale
		var pos_amp: Vector3 = profile.bob_walk_pos_amp.lerp(profile.bob_sprint_pos_amp, sprint_alpha) * bob_ads_scale * _bob_weight
		var rot_amp_deg: Vector3 = profile.bob_walk_rot_amp_deg.lerp(profile.bob_sprint_rot_amp_deg, sprint_alpha) * bob_ads_scale * _bob_weight

		var s1: float = sin(_bob_phase)
		var c1: float = cos(_bob_phase)
		var s2: float = sin(_bob_phase * 2.0)

		bob_pos = Vector3(
			c1 * pos_amp.x,
			-absf(s1) * pos_amp.y,
			s2 * pos_amp.z,
		)
		bob_rot = Vector3(
			deg_to_rad(s2 * rot_amp_deg.x),
			deg_to_rad(c1 * rot_amp_deg.y),
			deg_to_rad(s1 * rot_amp_deg.z),
		)
	else:
		_bob_weight = lerpf(_bob_weight, 0.0, 1.0 - exp(-10.0 * delta))

	# 2. Strafe tilt
	var strafe_pos: Vector3 = Vector3.ZERO
	var strafe_rot: Vector3 = Vector3.ZERO
	var target_strafe: float = 0.0
	if _play_char != null and profile.strafe_tilt_enabled:
		target_strafe = _play_char.input_direction.x
	_strafe_value = lerpf(_strafe_value, target_strafe, 1.0 - exp(-profile.strafe_tilt_speed * delta))
	if absf(_strafe_value) < 0.0005 and target_strafe == 0.0:
		_strafe_value = 0.0

	var strafe_scale: float = lerpf(1.0, profile.strafe_tilt_ads_multiplier, ads_alpha) * motion_scale
	strafe_pos.x = -_strafe_value * profile.strafe_tilt_pos_x * strafe_scale
	strafe_rot.z = -_strafe_value * deg_to_rad(profile.strafe_tilt_roll_deg) * strafe_scale

	# 3. Mouse-look inertia lag (Look Sway)
	_look_pos_spring.configure(profile.look_sway_stiffness, profile.look_sway_damping)
	_look_rot_spring.configure(profile.look_sway_stiffness, profile.look_sway_damping)

	if profile.look_sway_enabled and camera_holder != null:
		var look_scale: float = lerpf(1.0, profile.look_sway_ads_multiplier, ads_alpha) * motion_scale
		var m: Vector2 = camera_holder.mouse_input * look_scale

		var pos_target: Vector3 = Vector3(
			clampf(-m.x * profile.look_sway_pos_amount.x, -profile.look_sway_max_pos.x, profile.look_sway_max_pos.x),
			clampf(m.y * profile.look_sway_pos_amount.y, -profile.look_sway_max_pos.y, profile.look_sway_max_pos.y),
			0.0,
		)
		var rot_target: Vector3 = Vector3(
			deg_to_rad(clampf(m.y * profile.look_sway_rot_amount_deg.x, -profile.look_sway_max_rot_deg.x, profile.look_sway_max_rot_deg.x)),
			deg_to_rad(clampf(m.x * profile.look_sway_rot_amount_deg.y, -profile.look_sway_max_rot_deg.y, profile.look_sway_max_rot_deg.y)),
			deg_to_rad(clampf(m.x * profile.look_sway_rot_amount_deg.z, -profile.look_sway_max_rot_deg.z, profile.look_sway_max_rot_deg.z)),
		)
		_look_pos_spring.target = pos_target
		_look_rot_spring.target = rot_target
	else:
		_look_pos_spring.target = Vector3.ZERO
		_look_rot_spring.target = Vector3.ZERO

	var look_pos: Vector3 = _look_pos_spring.step(delta)
	var look_rot: Vector3 = _look_rot_spring.step(delta)

	position = bob_pos + strafe_pos + look_pos
	rotation = bob_rot + strafe_rot + look_rot


func reset() -> void:
	simulated_move_speed = 0.0
	_bob_phase = 0.0
	_bob_weight = 0.0
	_strafe_value = 0.0
	_look_pos_spring.reset()
	_look_rot_spring.reset()
	position = Vector3.ZERO
	rotation = Vector3.ZERO
