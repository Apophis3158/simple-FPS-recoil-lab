extends CanvasLayer

class_name HUD

#player character reference variable
@onready var play_char: PlayerCharacter = $".."
@onready var weapon_manager: WeaponManager = %WeaponManager
@onready var shoot_manager: ShootManager = %ShootManager
@onready var crosshair: TextureRect = $Crosshair

@onready var player_properties_container: Control = $PlayerCharacterProperties
@onready var fps_properties_container: Control = $FPSProperties
@onready var weapon_properties_container: Control = $WeaponProperties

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

var _debug_key_settings: LabelSettings = null
var _debug_val_settings: LabelSettings = null


func _ready() -> void:
	weapon_manager.weapon_stack_updated.connect(Callable(self, "update_weapon_stack_display"))
	_apply_debug_style()
	_setup_gunplay_status_labels()
	# Keep the screen clean by default; full locomotion telemetry can be toggled in the Debug panel.
	set_player_debug_visible(false)


func set_player_debug_visible(visible_on: bool) -> void:
	if player_properties_container != null:
		player_properties_container.visible = visible_on


func is_player_debug_visible() -> bool:
	return player_properties_container != null and player_properties_container.visible


func _apply_debug_style() -> void:
	var font: SystemFont = SystemFont.new()
	font.font_names = PackedStringArray(["Consolas", "Cascadia Mono", "Microsoft YaHei UI", "Segoe UI", "Sans-Serif"])

	_debug_key_settings = LabelSettings.new()
	_debug_key_settings.font = font
	_debug_key_settings.font_size = 11
	_debug_key_settings.font_color = Color(0.62, 0.67, 0.74, 1.0)
	_debug_key_settings.outline_size = 1
	_debug_key_settings.outline_color = Color(0.0, 0.0, 0.0, 0.85)
	_debug_key_settings.line_spacing = 2.0

	_debug_val_settings = LabelSettings.new()
	_debug_val_settings.font = font
	_debug_val_settings.font_size = 11
	_debug_val_settings.font_color = Color(0.88, 0.92, 0.96, 1.0)
	_debug_val_settings.outline_size = 1
	_debug_val_settings.outline_color = Color(0.0, 0.0, 0.0, 0.85)
	_debug_val_settings.line_spacing = 2.0

	if player_properties_container != null:
		player_properties_container.custom_minimum_size = Vector2(260.0, 0.0)
		_restyle_labels_recursive(player_properties_container)
	if fps_properties_container != null:
		fps_properties_container.custom_minimum_size = Vector2(110.0, 0.0)
		_restyle_labels_recursive(fps_properties_container)
		var fps_key: Label = fps_properties_container.find_child("FramesPerSecondLabel", true, false) as Label
		if fps_key != null:
			fps_key.text = "FPS : "
	if weapon_properties_container != null:
		weapon_properties_container.custom_minimum_size = Vector2(215.0, 0.0)
		_restyle_labels_recursive(weapon_properties_container)


func _restyle_labels_recursive(node: Node) -> void:
	if node is Label:
		var lbl: Label = node as Label
		var is_value: bool = lbl.name.ends_with("Text")
		lbl.label_settings = _debug_val_settings if is_value else _debug_key_settings
		lbl.remove_theme_font_size_override(&"font_size")
	elif node is HSeparator:
		var sep: HSeparator = node as HSeparator
		sep.modulate = Color(1.0, 1.0, 1.0, 0.16)
	for child in node.get_children():
		_restyle_labels_recursive(child)


func _setup_gunplay_status_labels() -> void:
	var weapon_vbox: VBoxContainer = get_node_or_null("WeaponProperties/PanelContainer/VBoxContainer") as VBoxContainer
	if weapon_vbox == null or weapon_name_label_text == null:
		return

	var sep: HSeparator = HSeparator.new()
	sep.modulate = Color(1.0, 1.0, 1.0, 0.16)
	weapon_vbox.add_child(sep)

	var aim_row: HBoxContainer = HBoxContainer.new()
	var aim_key: Label = Label.new()
	aim_key.text = "Aim Ray [B] : "
	aim_key.label_settings = _debug_key_settings
	aim_ray_mode_label_text = Label.new()
	aim_ray_mode_label_text.label_settings = _debug_val_settings
	aim_row.add_child(aim_key)
	aim_row.add_child(aim_ray_mode_label_text)
	weapon_vbox.add_child(aim_row)

	var breath_row: HBoxContainer = HBoxContainer.new()
	var breath_key: Label = Label.new()
	breath_key.text = "Breath [LShift] : "
	breath_key.label_settings = _debug_key_settings
	breath_state_label_text = Label.new()
	breath_state_label_text.label_settings = _debug_val_settings
	breath_row.add_child(breath_key)
	breath_row.add_child(breath_state_label_text)
	weapon_vbox.add_child(breath_row)

	var recoil_row: HBoxContainer = HBoxContainer.new()
	var recoil_key: Label = Label.new()
	recoil_key.text = "Recoil [V] : "
	recoil_key.label_settings = _debug_key_settings
	recoil_mode_label_text = Label.new()
	recoil_mode_label_text.label_settings = _debug_val_settings
	recoil_row.add_child(recoil_key)
	recoil_row.add_child(recoil_mode_label_text)
	weapon_vbox.add_child(recoil_row)


func _process(_delta: float) -> void:
	display_current_fps()

	if is_player_debug_visible():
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
			"%.2f" % play_char.velocity.x,
			", ",
			"%.2f" % play_char.velocity.y,
			", ",
			"%.2f" % play_char.velocity.z,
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
			"%.2f" % total_rot.x,
			", ",
			"%.2f" % total_rot.y,
			", ",
			"%.2f" % total_rot.z,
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
