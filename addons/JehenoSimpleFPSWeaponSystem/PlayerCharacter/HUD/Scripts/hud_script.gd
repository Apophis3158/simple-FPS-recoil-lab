extends CanvasLayer

class_name HUD

#player character reference variable
@onready var play_char: PlayerCharacter = $".."
@onready var weapon_manager: WeaponManager = %WeaponManager
@onready var shoot_manager: ShootManager = %ShootManager
@onready var crosshair: TextureRect = $Crosshair

#play char label references variables
@onready var current_state_label_text: Label = %CurrentStateLabelText
@onready var desired_move_speed_label_text: Label = %DesiredMoveSpeedLabelText
@onready var velocity_label_text: Label = %VelocityLabelText
@onready var velocity_vector_label_text: Label = %VelocityVectorLabelText
@onready var is_on_floor_label_text: Label = %IsOnFloorLabelText
@onready var ceiling_check_label_text: Label = %CeilingCheckLabelText
@onready var jump_buffer_label_text: Label = %JumpBufferLabelText
@onready var coyote_time_label_text: Label = %CoyoteTimeLabelText
@onready var nb_jumps_in_air_allowed_label_text: Label = %NbJumpsInAirAllowedLabelText
@onready var jump_cooldown_label_text: Label = %JumpCooldownLabelText
@onready var frames_per_second_label_text: Label = %FramesPerSecondLabelText
@onready var camera_rotation_label_text: Label = %CameraRotationLabelText
@onready var current_fov_label_text: Label = %CurrentFOVLabelText
@onready var camera_bob_vertical_offset_label_text: Label = %CameraBobVerticalOffsetLabelText

#weapon label references variables
@onready var weapon_stack_label_text: Label = %WeaponStackLabelText
@onready var weapon_name_label_text: Label = %WeaponNameLabelText
@onready var nb_ammo_in_mag_label_text: Label = %NbAmmoInMagLabelText
@onready var nb_ammo_total_label_text: Label = %NbAmmoTotalLabelText

var aim_ray_mode_label_text: Label = null
var breath_state_label_text: Label = null
var recoil_mode_label_text: Label = null


func _ready() -> void:
	weapon_manager.weapon_stack_updated.connect(Callable(self, "update_weapon_stack_display"))
	_setup_gunplay_status_labels()


func _setup_gunplay_status_labels() -> void:
	var weapon_vbox: VBoxContainer = get_node_or_null("WeaponProperties/PanelContainer/VBoxContainer") as VBoxContainer
	if weapon_vbox == null or weapon_name_label_text == null:
		return

	var shared_settings: LabelSettings = weapon_name_label_text.label_settings

	var sep: HSeparator = HSeparator.new()
	sep.modulate = Color(1.0, 1.0, 1.0, 0.35)
	weapon_vbox.add_child(sep)

	var aim_row: HBoxContainer = HBoxContainer.new()
	var aim_key: Label = Label.new()
	aim_key.text = "Aim Ray [B] : "
	aim_key.label_settings = shared_settings
	aim_ray_mode_label_text = Label.new()
	aim_ray_mode_label_text.label_settings = shared_settings
	aim_row.add_child(aim_key)
	aim_row.add_child(aim_ray_mode_label_text)
	weapon_vbox.add_child(aim_row)

	var breath_row: HBoxContainer = HBoxContainer.new()
	var breath_key: Label = Label.new()
	breath_key.text = "Breath [LShift] : "
	breath_key.label_settings = shared_settings
	breath_state_label_text = Label.new()
	breath_state_label_text.label_settings = shared_settings
	breath_row.add_child(breath_key)
	breath_row.add_child(breath_state_label_text)
	weapon_vbox.add_child(breath_row)

	var recoil_row: HBoxContainer = HBoxContainer.new()
	var recoil_key: Label = Label.new()
	recoil_key.text = "Recoil [V] : "
	recoil_key.label_settings = shared_settings
	recoil_mode_label_text = Label.new()
	recoil_mode_label_text.label_settings = shared_settings
	recoil_row.add_child(recoil_key)
	recoil_row.add_child(recoil_mode_label_text)
	weapon_vbox.add_child(recoil_row)


func _process(_delta: float) -> void:
	display_current_fps()

	display_play_char_properties()

	display_weapon_properties()


func display_play_char_properties() -> void:
	#player character properties
	current_state_label_text.set_text(str(play_char.state_machine.curr_state_name))
	desired_move_speed_label_text.set_text(str("%.3f" % play_char.desired_move_speed))
	velocity_label_text.set_text(str("%.3f" % play_char.velocity.length()))
	velocity_vector_label_text.set_text(
		str(
			"[ ",
			"%.3f" % play_char.velocity.x,
			",  ",
			"%.3f" % play_char.velocity.y,
			",  ",
			"%.3f" % play_char.velocity.z,
			" ]",
		)
	)
	is_on_floor_label_text.set_text(str(play_char.is_on_floor()))
	ceiling_check_label_text.set_text(str(play_char.ceiling_check.is_colliding()))
	jump_buffer_label_text.set_text(str(play_char.jump_buff_on))
	coyote_time_label_text.set_text(str("%.3f" % play_char.coyote_jump_cooldown))
	nb_jumps_in_air_allowed_label_text.set_text(str(play_char.nb_jumps_in_air_allowed))
	jump_cooldown_label_text.set_text(str("%.3f" % play_char.jump_cooldown))

	#camera properties (combining MousePitchPivot, CameraHolder yaw, and ViewKickPivot)
	var cam_holder: CameraHolder = play_char.cam_holder as CameraHolder
	var look_pitch: float = cam_holder.get_look_pitch() if cam_holder != null else 0.0
	var recoil_rot: Vector3 = weapon_manager.camera_recoil_holder.rotation if (weapon_manager != null and weapon_manager.camera_recoil_holder != null) else Vector3.ZERO
	var total_rot: Vector3 = Vector3(look_pitch + recoil_rot.x, play_char.cam_holder.rotation.y + recoil_rot.y, recoil_rot.z)
	camera_rotation_label_text.set_text(
		str(
			"[ ",
			"%.3f" % total_rot.x,
			",  ",
			"%.3f" % total_rot.y,
			",  ",
			"%.3f" % total_rot.z,
			" ]",
		)
	)
	current_fov_label_text.set_text(str("%.2f" % play_char.cam.fov))
	camera_bob_vertical_offset_label_text.set_text(str("%.3f" % play_char.cam.v_offset))


func update_weapon_stack_display() -> void:
	var available_weapons_name_list: Array[String] = []
	for weapon_id in weapon_manager.weapon_list.keys():
		if weapon_id in weapon_manager.weapon_stack:
			available_weapons_name_list.append(
				weapon_manager.weapon_list[weapon_id].resources.weapon_name
			)
	weapon_stack_label_text.text = "\n".join(available_weapons_name_list)


func display_weapon_properties() -> void:
	if weapon_manager.current_weapon:
		weapon_name_label_text.set_text(str(weapon_manager.current_weapon.resources.weapon_name))
		nb_ammo_in_mag_label_text.set_text(
			str(
				(
					weapon_manager.current_weapon.resources.total_ammo_in_mag
					/ weapon_manager.current_weapon.resources.nb_proj_shots_at_same_time
				),
				" / ",
				(
					weapon_manager.current_weapon.resources.total_ammo_in_mag_ref
					/ weapon_manager.current_weapon.resources.nb_proj_shots_at_same_time
				),
			)
		)
		nb_ammo_total_label_text.set_text(
			"INF" if weapon_manager.infinite_ammo_enabled else str(
				weapon_manager
				.ammo_manager
				.ammo_dict[weapon_manager.current_weapon.resources.ammo_type]
				/ weapon_manager.current_weapon.resources.nb_proj_shots_at_same_time
			)
		)

	if aim_ray_mode_label_text != null and shoot_manager != null:
		aim_ray_mode_label_text.text = shoot_manager.get_aim_ray_mode_label()
	if breath_state_label_text != null and weapon_manager != null:
		breath_state_label_text.text = "STEADY" if weapon_manager.is_holding_breath else "Normal"
	if recoil_mode_label_text != null and weapon_manager != null:
		if weapon_manager.is_fixed_pattern():
			recoil_mode_label_text.text = "FIXED %s" % weapon_manager.get_pattern_progress()
		else:
			recoil_mode_label_text.text = "RANDOM"


func set_ads_alpha(alpha: float) -> void:
	#the default crosshair fades out while aiming, the optic red dot takes over
	crosshair.modulate.a = clampf(1.0 - alpha * 1.6, 0.0, 1.0)


func display_current_fps() -> void:
	frames_per_second_label_text.set_text(str(Engine.get_frames_per_second()))
