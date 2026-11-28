extends Node3D

class_name AnimationManager

var current_weapon: WeaponSlot

#use persistent (global) variables to prevent the values calculated in lerp from being overwritten every frame, thereby avoiding erratic movement
var current_tilt_val: Vector3 = Vector3.ZERO
var current_sway_pos_val: Vector3 = Vector3.ZERO
var current_sway_rot_val: Vector3 = Vector3.ZERO
var current_bob_val: Vector3 = Vector3.ZERO

@onready var camera_holder: CameraHolder = %CameraHolder
@onready var play_char: PlayerCharacter = $"../.."
@onready var anim_player: AnimationPlayer = %AnimationPlayer
@onready var weapon_manager: WeaponManager = %WeaponManager
@onready var gun_bob_node: Node3D = %GunBobNode


func _ready() -> void:
	#runs after the camera holder and the weapon manager
	process_priority = 60


func get_current_weapon(current_weapon_ref: WeaponSlot) -> void:
	#get current weapon model and resources
	current_weapon = current_weapon_ref


func _process(delta: float) -> void:
	if current_weapon and current_weapon.model:
		#get tilt, sway, bob, recoil values
		var tilt_values: Vector3 = weapon_tilt_calculus(play_char.input_direction, delta) #rot
		var sway_values: Array[Vector3] = weapon_sway_calculus(camera_holder.mouse_input, delta) #pos and rot
		var bob_values: Vector3 = weapon_bob_calculus(play_char.velocity.length(), delta) #pos

		#addition them to get one final position and rotation, and apply it to the weapon model
		#it ensure that they will not block onto each others
		weapon_model_positioning(tilt_values, sway_values, bob_values)

		dampen_animation_in_ads()


## --- Procedural animations
func weapon_tilt_calculus(play_char_input: Vector2, delta: float) -> Vector3:
	var tilt_target: Vector3 = Vector3.ZERO
	#offset rotation relative to the player character direction orientation (left or right)
	if current_weapon.resources.axis_to_tilt == current_weapon.resources.AXISTOTILTTYPES.X:
		if play_char_input.x == 0.0:
			tilt_target.x = 0.0
		else:
			tilt_target.x = play_char_input.x * current_weapon.resources.tilt_rot_amount

	elif current_weapon.resources.axis_to_tilt == current_weapon.resources.AXISTOTILTTYPES.Y:
		if play_char_input.x == 0.0:
			tilt_target.y = 0.0
		else:
			tilt_target.y = play_char_input.x * current_weapon.resources.tilt_rot_amount

	elif current_weapon.resources.axis_to_tilt == current_weapon.resources.AXISTOTILTTYPES.Z:
		if play_char_input.x == 0.0:
			tilt_target.z = 0.0
		else:
			tilt_target.z = play_char_input.x * current_weapon.resources.tilt_rot_amount

	current_tilt_val = lerp(
		current_tilt_val,
		tilt_target,
		clampf(current_weapon.resources.tilt_rot_speed * delta, 0.0, 1.0),
	)

	return current_tilt_val


func weapon_sway_calculus(mouse_input: Vector2, delta: float) -> Array[Vector3]:
	#mouse_input is the mouse movement of the current frame, it is exactly zero when the mouse doesn't move
	#so the sway smoothly comes back to its rest value (zero) as soon as the mouse stops
	mouse_input.x = clamp(
		mouse_input.x,
		current_weapon.resources.min_sway_val.x,
		current_weapon.resources.max_sway_val.x,
	)
	mouse_input.y = clamp(
		mouse_input.y,
		current_weapon.resources.min_sway_val.y,
		current_weapon.resources.max_sway_val.y,
	)

	var sway_pos_target: Vector3 = Vector3.ZERO
	var sway_rot_target: Vector3 = Vector3.ZERO

	#offset position relative to the initial position
	sway_pos_target.x = mouse_input.x * current_weapon.resources.sway_amount_pos
	sway_pos_target.y = -mouse_input.y * current_weapon.resources.sway_amount_pos
	current_sway_pos_val = lerp(
		current_sway_pos_val,
		sway_pos_target,
		clampf(current_weapon.resources.sway_speed_pos * delta, 0.0, 1.0),
	)

	#offset rotation relative to the initial rotation
	sway_rot_target.y = -deg_to_rad(mouse_input.x * current_weapon.resources.sway_amount_rot)
	sway_rot_target.x = deg_to_rad(mouse_input.y * current_weapon.resources.sway_amount_rot)
	current_sway_rot_val = lerp(
		current_sway_rot_val,
		sway_rot_target,
		clampf(current_weapon.resources.sway_speed_rot * delta, 0.0, 1.0),
	)

	#snap tiny values to exactly 0, prevents the drift caused by the lerp, and thus allows the weapon to return exactly to its rest position
	if current_sway_pos_val.length() < 0.0001 and sway_pos_target == Vector3.ZERO:
		current_sway_pos_val = Vector3.ZERO
	if current_sway_rot_val.length() < 0.0001 and sway_rot_target == Vector3.ZERO:
		current_sway_rot_val = Vector3.ZERO

	return [current_sway_pos_val, current_sway_rot_val]


func weapon_bob_calculus(vel: float, delta: float) -> Vector3:
	var bob_pos_target: Vector3 = Vector3.ZERO
	bob_pos_target.y = sin(Time.get_ticks_msec() * (current_weapon.resources.bob_freq / 100.0)) * (
		current_weapon.resources.bob_amount / 100.0
	) * vel
	bob_pos_target.x = sin(
		Time.get_ticks_msec() * (current_weapon.resources.bob_freq / 100.0) * 0.5
	) * (current_weapon.resources.bob_amount / 100.0) * vel

	current_bob_val = lerp(
		current_bob_val,
		bob_pos_target,
		clampf(current_weapon.resources.bob_speed * delta, 0.0, 1.0),
	)

	return current_bob_val


func weapon_model_positioning(
	tilt_values: Vector3,
	sway_values: Array[Vector3],
	bob_values: Vector3,
) -> void:
	var res: WeaponResource = current_weapon.resources
	var ads_alpha: float = weapon_manager.ads_alpha

	#the weapon model stays at its hip rest pose, the procedural motion is applied on GunBobNode (camera aligned axes)
	current_weapon.model.position = res.pos_val[0]
	current_weapon.model.rotation = res.pos_val[1]

	#procedural motion is strongly reduced while aiming down sights
	var sway_mult: float = lerpf(1.0, res.ads_sway_multiplier, ads_alpha)
	var bob_mult: float = lerpf(1.0, res.ads_bob_multiplier, ads_alpha)
	var tilt_mult: float = lerpf(1.0, res.ads_tilt_multiplier, ads_alpha)

	gun_bob_node.position = sway_values[0] * sway_mult + bob_values * bob_mult

	#the tilt values were previously added to the euler angles of the (rotated) model:
	#x -> roll around the barrel axis, y / z -> yaw. Same result here, expressed in camera space.
	gun_bob_node.rotation = Vector3(
		sway_values[1].x * sway_mult,
		sway_values[1].y * sway_mult + (tilt_values.y + tilt_values.z) * tilt_mult,
		sway_values[1].z * sway_mult - tilt_values.x * tilt_mult,
	)


func dampen_animation_in_ads() -> void:
	#the shoot / equip animations move the animated model by large offsets (the model is scaled up),
	#which would throw the sight into the camera while aiming, so their offsets are scaled down for sight equipped weapons
	if current_weapon.sight_aim_point == null:
		return
	var k: float = lerpf(1.0, current_weapon.resources.ads_anim_multiplier, weapon_manager.ads_alpha)
	if k >= 0.999:
		return
	for child in current_weapon.model.get_children():
		var animated_node: Node3D = child as Node3D
		if animated_node != null:
			animated_node.position *= k
			animated_node.rotation *= k


## --- Hard-coded animations
func play_animation(anim_name: String, anim_speed: float, has_to_restart_anim: bool) -> void:
	if current_weapon.resources and anim_player:
		#restart current anim if needed (for example restart shoot animation while still playing)
		if has_to_restart_anim and anim_player.current_animation == anim_name:
			anim_player.seek(0, true)
		#play animation
		anim_player.play("%s" % anim_name, -1, anim_speed)
