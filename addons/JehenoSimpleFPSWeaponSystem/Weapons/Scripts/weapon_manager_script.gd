extends Node3D

class_name WeaponManager

const BALLISTIC_SUBSTEP_DT: float = 1.0 / 120.0
const MAX_SUBFRAME_SHOTS: int = 4

var weapon_stack: Array[int] #weapons current wielded by play char
var weapon_list: Dictionary[int, WeaponSlot] #all weapons available in the game (key = weapon id, value = weapon slot)
@export var start_weapons: Array[WeaponSlot] #the weapons the player character will start with

var current_weapon : WeaponSlot = null #current weapon (weapon slot)
var weapon_index : int = 0

#weapon changes variables
var can_change_weapons: bool = true
var can_use_weapon: bool = true

@export_group("Keybind variables")
var shoot_action: StringName
var reload_action: StringName
var ads_action: StringName = &"play_char_ads_action"
var hold_breath_action: StringName = &"play_char_hold_breath_action"
var toggle_aim_mode_action: StringName = &"play_char_toggle_aim_mode_action"
var clear_decals_action: StringName = &"play_char_clear_decals_action"
var toggle_recoil_mode_action: StringName
var weapon_wheel_up_action: StringName
var weapon_wheel_down_action: StringName

@export_group("ADS variables")
@export var ads_toggle_mode: bool = false #false = hold the ads key to aim, true = press once to toggle aiming
var is_aiming: bool = false
var ads_alpha: float = 0.0 #0 = hip fire, 1 = fully aiming
var is_holding_breath: bool = false
var _ads_toggled: bool = false

@export_group("Range & Demo variables")
@export var infinite_ammo_enabled: bool = true
@export var instant_reload_enabled: bool = true

# Optional automation overrides used by LiveRecoilTester during live target tests.
var auto_fire_override: bool = false
var auto_ads_override: int = -1 # -1 = manual input, 0 = force hip, 1 = force ADS
var auto_test_lock_manual_input: bool = false

var decal_pool: BulletDecalPool = null
var active_preset_index: int = 0
var last_preset_index: int = 0
var active_preset_name: String = "1. Balanced Baseline"
var active_decal_color: Color = Color(0.12, 0.44, 0.96, 1.0)

var _default_gunplay_profile: GunplayProfile = GunplayProfile.new()

## Burst state for FIXED_PATTERN (default) mode. RANDOM mode leaves it idle.
var recoil_tracker: RecoilPatternTracker = RecoilPatternTracker.new()

@onready var camera_holder: CameraHolder = %CameraHolder
@onready var camera_recoil_holder: CameraRecoilHolder = %CameraRecoilHolder
@onready var main_camera: Camera3D = %Camera
@onready var viewport_cam: ViewportCamera = %ViewportCam
@onready var weapon_base: Node3D = %WeaponBase
@onready var idle_sway_node: IdleSwayController = %IdleSwayNode
@onready var gun_bob_node: GunBobController = %GunBobNode
@onready var gun_kick_node: GunKickController = %GunKickNode
@onready var weapon_container: Node3D = %WeaponContainer
@onready var shoot_manager: ShootManager = %ShootManager
@onready var reload_manager: Node3D = %ReloadManager
@onready var ammo_manager: Node3D = %AmmunitionManager
@onready var anim_player: AnimationPlayer = %AnimationPlayer
@onready var anim_manager: AnimationManager = %AnimationManager
@onready var audio_manager: PackedScene = preload("../../Misc/AudioManager/audio_manager_scene.tscn")
@onready var bullet_decal: PackedScene = preload("../../Weapons/Scenes/bullet_decal_scene.tscn")
@onready var hud: HUD = %HUD
@onready var link_component: Node = %LinkComponent
@onready var input_management_component: InputManagementComponent = %InputManagementComponent

signal weapon_stack_updated
signal preset_changed(preset_index: int, preset_name: String, decal_color: Color)
signal decals_changed(active_count: int, capacity: int)
signal recoil_mode_changed(mode: int)

func _ready() -> void:
	#runs after the camera nodes (default priority), so the weapon rig follows the final camera transform of the frame
	process_priority = 50
	# Coordinate Viewkick, IdleSway, and GunKick in exact sub-frame lockstep with shot timing
	# so live-fire bursts match RecoilTargetSimulator regardless of frame rate.
	if camera_recoil_holder != null:
		camera_recoil_holder.set_process(false)
	if idle_sway_node != null:
		idle_sway_node.set_process(false)
	if gun_kick_node != null:
		gun_kick_node.set_process(false)
	decal_pool = BulletDecalPool.new()
	decal_pool.name = "BulletDecalPool"
	get_tree().root.add_child.call_deferred(decal_pool)
	await initialize()


func _exit_tree() -> void:
	if is_instance_valid(decal_pool):
		decal_pool.queue_free()
	
	
func initialize() -> void:
	#stok all weapons
	for weapon in weapon_container.get_children():
		weapon.model.hide() #cache tous les modèles
		#WeaponBase owns the hip-to-ADS translation so IdleSway/GunBob/GunKick pivot around the weapon itself
		weapon.model.position = Vector3.ZERO
		weapon.model.rotation = weapon.resources.pos_val[1]
		if weapon.resources.gunplay_profile != null:
			weapon.resources.gunplay_profile = weapon.resources.gunplay_profile.duplicate() as GunplayProfile
		weapon_list[weapon.resources.weapon_id] = weapon #add weapon slot sript, not weapon model
		
	#stok all urrently aessible weapons for the play har
	for weapon in start_weapons:
		weapon_stack.append(weapon.resources.weapon_id)
		force_attack_point_transform_values(weapon.attack_point)
	weapon_stack_updated.emit()
	
	#enter first weapon
	if weapon_stack.size() > 0:
		await enter_weapon(weapon_stack[0])
		apply_gunplay_preset(0)
	else:
		push_error("Play har has no weapons in his inventory")
		
		
func get_active_gunplay_profile() -> GunplayProfile:
	if current_weapon != null and current_weapon.resources != null and current_weapon.resources.gunplay_profile != null:
		return current_weapon.resources.gunplay_profile
	return _default_gunplay_profile
	
	
func apply_shot_recoil() -> void:
	var profile: GunplayProfile = get_active_gunplay_profile()
	var deterministic: bool = profile != null and profile.is_deterministic_seed()
	# Advance shot_index in BOTH LabRngMode modes so IRM/SRM burst multipliers work
	# identically in DETERMINISTIC_SEED and LIVE_RNG while jitter channels stay locked.
	var shot_index: int = recoil_tracker.shot_index
	var step: Vector2 = recoil_tracker.advance()
	if camera_recoil_holder != null:
		camera_recoil_holder.apply_view_kick(profile, ads_alpha, step, deterministic, shot_index)
	if gun_kick_node != null:
		gun_kick_node.apply_kick(profile, ads_alpha, step, deterministic, shot_index)


## Resets recoil tracker, fire cooldown, camera/gun kick springs, and IdleSway phase
## so consecutive deterministic lab bursts reproduce identical trajectories from Shot 1.
func reset_burst_state() -> void:
	var profile: GunplayProfile = get_active_gunplay_profile()
	recoil_tracker.reset()
	if shoot_manager != null:
		shoot_manager.reset_fire_cooldown()
	if camera_recoil_holder != null:
		camera_recoil_holder.reset_recoil()
	if gun_kick_node != null:
		gun_kick_node.reset()
	if idle_sway_node != null:
		if profile != null:
			idle_sway_node.reset_phase(profile.lab_seed, profile.is_deterministic_seed())
		else:
			idle_sway_node.reset()


func is_deterministic_seed() -> bool:
	var profile: GunplayProfile = get_active_gunplay_profile()
	return profile != null and profile.is_deterministic_seed()


func is_fixed_pattern() -> bool:
	return is_deterministic_seed()


func get_recoil_mode_label() -> String:
	return RecoilLabL10n.pick("Seeded (Deterministic)", "确定性种子 (Seed)") if is_deterministic_seed() else RecoilLabL10n.pick("Live RNG", "真随机 (Live RNG)")


func toggle_recoil_mode() -> void:
	var profile: GunplayProfile = get_active_gunplay_profile()
	if profile == null:
		return
	var next_mode: GunplayProfile.LabRngMode = (
		GunplayProfile.LabRngMode.LIVE_RNG if profile.is_deterministic_seed()
		else GunplayProfile.LabRngMode.DETERMINISTIC_SEED
	)
	set_lab_rng_mode(next_mode)


func set_lab_rng_mode(mode: GunplayProfile.LabRngMode) -> void:
	var profile: GunplayProfile = get_active_gunplay_profile()
	if profile == null or profile.lab_rng_mode == mode:
		return
	profile.lab_rng_mode = mode
	recoil_tracker.reset()
	if idle_sway_node != null:
		idle_sway_node.reset_phase(profile.lab_seed, profile.is_deterministic_seed())
	recoil_mode_changed.emit(int(mode))


func set_recoil_mode(mode: GunplayProfile.RecoilMode) -> void:
	var mapped: GunplayProfile.LabRngMode = (
		GunplayProfile.LabRngMode.DETERMINISTIC_SEED if mode == GunplayProfile.RecoilMode.FIXED_PATTERN
		else GunplayProfile.LabRngMode.LIVE_RNG
	)
	set_lab_rng_mode(mapped)


func get_pattern_progress() -> String:
	return recoil_tracker.get_progress()


## Index of the shot about to be fired (before apply_shot_recoil advances the tracker).
## ShootManager uses it for the deterministic spread cone.
func get_current_shot_index() -> int:
	return recoil_tracker.shot_index


func exit_weapon(next_weapon : int) -> void:
	#this function manage the first part of the weapon switching mechanic
	#in this part, the current weapon is disabled (unequiped and taked down)
	can_change_weapons = false
	can_use_weapon = false
	_ads_toggled = false
	is_aiming = false
	is_holding_breath = false
	reset_burst_state()
	if current_weapon.resources.is_shooting: current_weapon.resources.is_shooting = false
	if current_weapon.resources.is_reloading: current_weapon.resources.is_reloading = false
		
	if current_weapon.resources.unequip_anim_name != "":
		anim_manager.play_animation("UnequipAnim%s" % current_weapon.resources.weapon_name, current_weapon.resources.unequip_anim_speed, false)
	await get_tree().create_timer(current_weapon.resources.unequip_time).timeout
		
	current_weapon.model.hide()
		
	await enter_weapon(next_weapon)
	
	
func enter_weapon(next_weapon : int) -> void:
	#this function manage the second part of the weapon switching mechanic
	#in this part, the next weapon is enabled (equiped and set up)
	current_weapon = weapon_list[next_weapon]
	next_weapon = 0
	current_weapon.model.show()
	
	shoot_manager.get_current_weapon(current_weapon)
	reload_manager.get_current_weapon(current_weapon)
	anim_manager.get_current_weapon(current_weapon)
	
	await weapon_sound_management(current_weapon.resources.equip_sound, current_weapon.resources.equip_sound_speed)
	
	anim_player.playback_default_blend_time = current_weapon.resources.anim_blend_time
	
	if current_weapon.resources.equip_anim_name != "":
		anim_manager.play_animation("EquipAnim%s" % current_weapon.resources.weapon_name, current_weapon.resources.equip_anim_speed, false)
	await get_tree().create_timer(current_weapon.resources.equip_time).timeout
	
	if current_weapon.resources.is_shooting: current_weapon.resources.is_shooting = false
	if current_weapon.resources.is_reloading: current_weapon.resources.is_reloading = false
	can_use_weapon = true
	can_change_weapons = true
	
	weapon_stack_updated.emit() #let in here for now, since there isn't any mechanic that can influence the weapon stack (for example a pick and drop weapon mechanic)
	
	
func _process(delta : float) -> void:
	#ads is updated every frame (even while switching weapons) so the aiming alpha always goes back to 0 smoothly
	update_ads(delta)

	#the pattern tracker follows the live profile and rewinds the burst after a pause
	var tracker_profile: GunplayProfile = get_active_gunplay_profile()
	var tracker_pattern: RecoilPattern = null
	var tracker_delay: float = 0.35
	if tracker_profile != null:
		tracker_pattern = tracker_profile.fixed_recoil_pattern
		tracker_delay = tracker_profile.pattern_reset_delay
	recoil_tracker.configure(tracker_pattern, tracker_delay)

	var weapon_ready: bool = current_weapon != null and current_weapon.resources != null and can_use_weapon
	if weapon_ready and _wants_to_shoot() and current_weapon.resources.nb_proj_shots <= 1:
		_process_subframe_firing(delta)
	else:
		if shoot_manager != null:
			shoot_manager.consume_fire_cooldown(delta)
		_step_ballistic_systems(delta)
		if weapon_ready and _wants_to_shoot():
			shoot_manager.shoot()

	if weapon_ready:
		weapon_inputs()
		reload_manager.auto_reload()


func _wants_to_shoot() -> bool:
	if current_weapon == null or current_weapon.resources == null or !can_use_weapon:
		return false
	if auto_test_lock_manual_input:
		return auto_fire_override
	if camera_holder != null and camera_holder.mouse_free:
		return false
	if auto_fire_override:
		return true
	if current_weapon.resources.can_auto_shoot:
		return Input.is_action_pressed(shoot_action)
	return Input.is_action_just_pressed(shoot_action)


func _process_subframe_firing(delta: float) -> void:
	var frame_rem: float = maxf(delta, 0.0)
	var shots_this_frame: int = 0
	var semi_auto_fired: bool = false

	while shots_this_frame < MAX_SUBFRAME_SHOTS:
		if !_wants_to_shoot() or semi_auto_fired or !shoot_manager.can_fire_shot():
			if frame_rem > 0.0:
				shoot_manager.consume_fire_cooldown(frame_rem)
				_step_ballistic_systems(frame_rem)
				frame_rem = 0.0
			break

		var cooldown: float = shoot_manager.get_fire_cooldown()
		if cooldown <= 0.000001:
			sync_to_camera()
			if !shoot_manager.fire_single_shot():
				if frame_rem > 0.0:
					shoot_manager.consume_fire_cooldown(frame_rem)
					_step_ballistic_systems(frame_rem)
					frame_rem = 0.0
				break
			shots_this_frame += 1
			if !auto_test_lock_manual_input and !auto_fire_override and !current_weapon.resources.can_auto_shoot:
				semi_auto_fired = true
			continue

		if cooldown <= frame_rem + 0.000001:
			var step_dt: float = minf(cooldown, frame_rem)
			_step_ballistic_systems(step_dt)
			shoot_manager.consume_fire_cooldown(step_dt)
			frame_rem = maxf(frame_rem - step_dt, 0.0)
		else:
			_step_ballistic_systems(frame_rem)
			shoot_manager.consume_fire_cooldown(frame_rem)
			frame_rem = 0.0
			break

	if frame_rem > 0.0:
		shoot_manager.consume_fire_cooldown(frame_rem)
		_step_ballistic_systems(frame_rem)


func _step_ballistic_systems(dt: float) -> void:
	if dt <= 0.0:
		sync_to_camera()
		return
	var profile: GunplayProfile = get_active_gunplay_profile()
	var remaining: float = dt
	while remaining > 0.000001:
		var sub_dt: float = minf(remaining, BALLISTIC_SUBSTEP_DT)
		remaining -= sub_dt
		recoil_tracker.update(sub_dt)
		if camera_recoil_holder != null:
			camera_recoil_holder.step_simulation(sub_dt, profile)
		sync_to_camera()
		if idle_sway_node != null:
			idle_sway_node.step_simulation(sub_dt, profile, ads_alpha)
		if gun_kick_node != null:
			gun_kick_node.step_simulation(sub_dt, profile)
		
		
func weapon_inputs() -> void:
	if auto_test_lock_manual_input:
		return

	if camera_holder != null and camera_holder.mouse_free:
		return
			
	if Input.is_action_just_pressed(reload_action):
		if instant_reload_enabled:
			instant_refill_ammo()
		else:
			reload_manager.reload()
	
	if Input.is_action_just_pressed(clear_decals_action):
		clear_all_decals()
	
	if Input.is_action_just_pressed(toggle_aim_mode_action):
		shoot_manager.toggle_aim_ray_mode()

	if Input.is_action_just_pressed(toggle_recoil_mode_action):
		toggle_recoil_mode()
	
	if Input.is_action_just_pressed(weapon_wheel_up_action):
		if can_change_weapons and !current_weapon.resources.is_shooting and !current_weapon.resources.is_reloading:
			var next_index: int = min(weapon_index + 1, weapon_stack.size() - 1) #from first element of weapon stack to last element
			if next_index != weapon_index:
				weapon_index = next_index
				change_weapon(weapon_stack[weapon_index])
			
	if Input.is_action_just_pressed(weapon_wheel_down_action):
		if can_change_weapons and !current_weapon.resources.is_shooting and !current_weapon.resources.is_reloading:
			var prev_index: int = max(weapon_index - 1, 0) #from last element of weapon stack to first element
			if prev_index != weapon_index:
				weapon_index = prev_index
				change_weapon(weapon_stack[weapon_index])
		
			
func select_weapon_by_id(target_weapon_id: int) -> bool:
	if !weapon_list.has(target_weapon_id):
		return false
	if current_weapon != null and current_weapon.resources != null and current_weapon.resources.weapon_id == target_weapon_id:
		return true
	if !can_change_weapons:
		return false
	if current_weapon != null and current_weapon.resources != null and (current_weapon.resources.is_shooting or current_weapon.resources.is_reloading):
		return false
	var stack_idx: int = weapon_stack.find(target_weapon_id)
	if stack_idx >= 0:
		weapon_index = stack_idx
	change_weapon(target_weapon_id)
	return true


func change_weapon(next_weapon : int) -> void:
	if can_change_weapons and !current_weapon.resources.is_shooting and !current_weapon.resources.is_reloading:
		await exit_weapon(next_weapon)
	else:
		push_error("Can't change weapon now")
		return 
		
		
func sync_to_camera() -> void:
	global_transform = main_camera.global_transform
	
	
func update_ads(delta : float) -> void:
	var res : WeaponResource = null
	if current_weapon != null:
		res = current_weapon.resources
		
	var can_aim : bool = res != null and res.can_ads and can_use_weapon and !res.is_reloading and (!camera_holder.mouse_free or auto_ads_override >= 0)
	
	if !can_aim:
		_ads_toggled = false
		is_aiming = false
	elif auto_ads_override >= 0:
		is_aiming = (auto_ads_override == 1)
	elif ads_toggle_mode:
		if Input.is_action_just_pressed(ads_action):
			_ads_toggled = !_ads_toggled
		is_aiming = _ads_toggled
	else:
		is_aiming = Input.is_action_pressed(ads_action)
		
	#smooth (frame rate independent) hip <-> ads interpolation
	var profile : GunplayProfile = get_active_gunplay_profile()
	var target_alpha : float = 1.0 if is_aiming else 0.0
	var ads_spd : float = profile.ads_speed if profile != null else (res.ads_speed if res != null else 12.0)
	ads_alpha = lerpf(ads_alpha, target_alpha, 1.0 - exp(-ads_spd * delta))
	if absf(ads_alpha - target_alpha) < 0.0005:
		ads_alpha = target_alpha
		
	#hold breath stabilizes IdleSway when aiming down sights and holding Left Shift
	is_holding_breath = can_aim and is_aiming and ads_alpha > 0.35 and Input.is_action_pressed(hold_breath_action)
	
	#interpolate WeaponBase from the weapon's hip rest offset to the centered ADS offset
	var hip_pos : Vector3 = res.pos_val[0] if res != null else Vector3.ZERO
	var ads_pos : Vector3 = hip_pos
	if current_weapon != null and res != null:
		ads_pos = get_ads_target_position(current_weapon)
	weapon_base.position = hip_pos.lerp(ads_pos, ads_alpha)
	
	#fov / mouse sensitivity / crosshair follow the same ads alpha
	var zoom_mult : float = res.ads_zoom_multiplier if res != null else 1.25
	var sens_mult : float = res.ads_sensitivity_multiplier if res != null else 1.0
	camera_holder.set_ads_state(ads_alpha, zoom_mult, sens_mult)
	hud.set_ads_alpha(ads_alpha)
	
	
func get_ads_target_position(weapon : WeaponSlot) -> Vector3:
	#WeaponBase local position (= camera space) that puts the sight lens center at (0, 0, -ads_eye_distance)
	var res : WeaponResource = weapon.resources
	if weapon.sight_aim_point == null or weapon.model == null:
		return res.pos_val[0] + res.ads_fallback_offset
		
	#local transform chain from the sight up to (but not including) the animated model child (identity at rest)
	var chain : Transform3D = Transform3D.IDENTITY
	var node : Node3D = weapon.sight_aim_point
	while node != null and node.get_parent() != weapon.model:
		chain = node.transform * chain
		node = node.get_parent() as Node3D
	if node == null:
		return res.pos_val[0] + res.ads_fallback_offset
		
	#weapon.model.position is Vector3.ZERO (WeaponBase carries the hip translation)
	var rest_basis : Basis = Basis.from_euler(res.pos_val[1]).scaled(weapon.model.scale)
	var rest_transform : Transform3D = Transform3D(rest_basis, Vector3.ZERO)
	var aim_in_container : Vector3 = rest_transform * chain.origin
	return Vector3(0.0, 0.0, -res.ads_eye_distance) - aim_in_container
	
	
func display_muzzle_flash() -> void:
	#create a muzzle flash instance, and display it at the indicated point
	if current_weapon.resources.muzzle_flash_ref:
		var muzzle_flash_ins : GPUParticles3D = current_weapon.resources.muzzle_flash_ref.instantiate()
		add_child(muzzle_flash_ins)
		muzzle_flash_ins.global_position = current_weapon.muzzle_flash_spawner.global_position
		muzzle_flash_ins.emitting = true
	else:
		push_error("%s doesn't have a muzzle flash reference" % current_weapon.resources.weapon_name)
		return
		
		
func apply_gunplay_preset(index : int) -> void:
	var profile : GunplayProfile = get_active_gunplay_profile()
	var res : WeaponResource = current_weapon.resources if current_weapon != null else null
	var preset : Dictionary = GunplayPresets.apply_preset(index, profile, res)
	active_preset_index = int(preset["id"])
	last_preset_index = active_preset_index
	active_preset_name = String(preset["name"])
	active_decal_color = preset["decal_color"]
	preset_changed.emit(active_preset_index, active_preset_name, active_decal_color)


func mark_custom_preset() -> void:
	if active_preset_index == -1:
		return
	active_preset_index = -1
	active_preset_name = RecoilLabL10n.t("custom_preset")
	active_decal_color = GunplayPresets.CUSTOM_DECAL_COLOR
	preset_changed.emit(active_preset_index, active_preset_name, active_decal_color)


func refresh_preset_name_for_locale() -> void:
	if active_preset_index >= 0:
		active_preset_name = String(GunplayPresets.get_preset(active_preset_index)["name"])
	else:
		active_preset_name = RecoilLabL10n.t("custom_preset")


func refresh_preset_custom_state(force_custom: bool = false) -> void:
	var profile : GunplayProfile = get_active_gunplay_profile()
	if !force_custom and GunplayPresets.matches_preset(last_preset_index, profile):
		var preset : Dictionary = GunplayPresets.get_preset(last_preset_index)
		var target_idx : int = int(preset["id"])
		if active_preset_index == target_idx:
			return
		active_preset_index = target_idx
		active_preset_name = String(preset["name"])
		active_decal_color = preset["decal_color"]
		preset_changed.emit(active_preset_index, active_preset_name, active_decal_color)
	else:
		mark_custom_preset()


func instant_refill_ammo() -> void:
	if current_weapon == null or current_weapon.resources == null:
		return
	current_weapon.resources.is_reloading = false
	if reload_manager != null:
		reload_manager.start_reload_timer = false
		reload_manager.force_reload_stop = false
	current_weapon.resources.total_ammo_in_mag = current_weapon.resources.total_ammo_in_mag_ref
	var ammo_t : int = current_weapon.resources.ammo_type
	if ammo_manager != null and ammo_t in ammo_manager.max_nb_per_ammo_dict:
		ammo_manager.ammo_dict[ammo_t] = ammo_manager.max_nb_per_ammo_dict[ammo_t]


func clear_all_decals() -> void:
	if decal_pool != null:
		decal_pool.clear_all()
		decals_changed.emit(decal_pool.get_active_count(), decal_pool.get_capacity())


func display_bullet_hole(collider_point : Vector3, collider_normal : Vector3) -> void:
	if decal_pool != null:
		decal_pool.add_bullet_hole(collider_point, collider_normal, active_decal_color)
		decals_changed.emit(decal_pool.get_active_count(), decal_pool.get_capacity())
	
	
func weapon_sound_management(sound_name : AudioStream, sound_speed : float) -> void:
	var audio_ins : AudioStreamPlayer3D = audio_manager.instantiate()
	get_tree().get_root().add_child.call_deferred(audio_ins)
	#makes sure the node is in the scene tree
	await get_tree().process_frame
	if audio_ins.is_inside_tree():
		audio_ins.global_transform = current_weapon.attack_point.global_transform
		audio_ins.bus = "SFX"
		audio_ins.pitch_scale = sound_speed
		audio_ins.stream = sound_name
		audio_ins.play()
	else:
		print("The sound can't be played, AudioStreamPlayer3D instance is not in the scene tree")
	
	
func force_attack_point_transform_values(attack_point : Marker3D) -> void:
	#reset the attack points rotation values, to ensure that the projectiles will be shot in the correct direction
	if attack_point.rotation != Vector3.ZERO: attack_point.rotation = Vector3.ZERO
