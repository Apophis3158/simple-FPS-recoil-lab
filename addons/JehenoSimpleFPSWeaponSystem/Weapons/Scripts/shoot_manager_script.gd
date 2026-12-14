extends Node3D

class_name ShootManager

enum AimRayMode {
	SCREEN_CENTER,
	TRUE_OPTIC_MUZZLE,
}

signal aim_ray_mode_changed(mode: AimRayMode)
signal shot_fired_hit(world_point: Vector3, ray_origin: Vector3, shot_dir: Vector3, did_hit: bool)

@export var aim_ray_mode: AimRayMode = AimRayMode.TRUE_OPTIC_MUZZLE

var current_weapon: WeaponSlot
var point_of_collision: Vector3 = Vector3.ZERO
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _fire_cooldown: float = 0.0

@onready var weapon_manager: WeaponManager = %WeaponManager


func _ready() -> void:
	rng.randomize()


func get_current_weapon(current_weapon_ref: WeaponSlot) -> void:
	current_weapon = current_weapon_ref
	reset_fire_cooldown()


func reset_fire_cooldown() -> void:
	_fire_cooldown = 0.0
	if current_weapon != null and current_weapon.resources != null:
		current_weapon.resources.is_shooting = false


func get_fire_cooldown() -> float:
	return _fire_cooldown


func consume_fire_cooldown(delta: float) -> void:
	_fire_cooldown = maxf(_fire_cooldown - delta, 0.0)
	if current_weapon != null and current_weapon.resources != null and current_weapon.resources.nb_proj_shots <= 1:
		current_weapon.resources.is_shooting = _fire_cooldown > 0.00001


func get_shot_delay() -> float:
	var profile: GunplayProfile = weapon_manager.get_active_gunplay_profile() if weapon_manager != null else null
	if profile != null and profile.fire_rate_rpm > 0.0:
		return 60.0 / profile.fire_rate_rpm
	if current_weapon != null and current_weapon.resources != null and current_weapon.resources.time_between_shots > 0.0:
		return current_weapon.resources.time_between_shots
	return 0.0833


func can_fire_shot() -> bool:
	if current_weapon == null or current_weapon.resources == null or weapon_manager == null:
		return false
	if current_weapon.resources.is_reloading:
		return false
	if !weapon_manager.auto_test_lock_manual_input and weapon_manager.camera_holder != null and weapon_manager.camera_holder.mouse_free:
		return false
	return _has_ammo_for_shot()


func _has_ammo_for_shot() -> bool:
	var inf_ammo: bool = weapon_manager.infinite_ammo_enabled
	var res: WeaponResource = current_weapon.resources
	if inf_ammo:
		return true
	if res.total_ammo_in_mag > 0 and res.total_ammo_in_mag >= res.nb_proj_shots_at_same_time:
		return true
	if res.all_ammo_in_mag and weapon_manager.ammo_manager.ammo_dict[res.ammo_type] > 0 and weapon_manager.ammo_manager.ammo_dict[res.ammo_type] >= res.nb_proj_shots_at_same_time:
		return true
	return false


func _execute_single_shot() -> void:
	var inf_ammo: bool = weapon_manager.infinite_ammo_enabled
	var res: WeaponResource = current_weapon.resources
	weapon_manager.weapon_sound_management(res.shoot_sound, res.shoot_sound_speed)

	var profile: GunplayProfile = weapon_manager.get_active_gunplay_profile()
	var use_spring_kick: bool = profile != null and profile.gun_kick_enabled
	if !use_spring_kick and res.shoot_anim_name != "":
		weapon_manager.anim_manager.play_animation("ShootAnim%s" % res.weapon_name, res.shoot_anim_speed, true)

	var aim_ray: Dictionary = get_aim_ray()
	var ray_origin: Vector3 = aim_ray["origin"]
	var ray_dir: Vector3 = aim_ray["direction"]

	for _j in range(0, res.nb_proj_shots_at_same_time):
		if inf_ammo:
			res.total_ammo_in_mag = res.total_ammo_in_mag_ref
		elif res.all_ammo_in_mag:
			weapon_manager.ammo_manager.ammo_dict[res.ammo_type] -= 1
		else:
			res.total_ammo_in_mag -= 1

		if res.type == res.TYPES.HITSCAN:
			hitscan_shot(ray_origin, ray_dir)
		elif res.type == res.TYPES.PROJECTILE:
			projectile_shot(ray_origin, ray_dir)

	if res.show_muzzle_flash:
		weapon_manager.display_muzzle_flash()

	weapon_manager.apply_shot_recoil()


## Fires one single-cycle shot synchronously and arms the frame-independent fire cooldown.
## Driven at exact sub-frame boundaries by WeaponManager._process() so live RPM and recovery
## timing match RecoilTargetSimulator regardless of frame rate.
func fire_single_shot() -> bool:
	if _fire_cooldown > 0.00001 or !can_fire_shot():
		return false
	current_weapon.resources.is_shooting = true
	_execute_single_shot()
	_fire_cooldown = get_shot_delay()
	return true


func toggle_aim_ray_mode() -> void:
	if aim_ray_mode == AimRayMode.SCREEN_CENTER:
		set_aim_ray_mode(AimRayMode.TRUE_OPTIC_MUZZLE)
	else:
		set_aim_ray_mode(AimRayMode.SCREEN_CENTER)


func set_aim_ray_mode(mode: AimRayMode) -> void:
	if aim_ray_mode == mode:
		return
	aim_ray_mode = mode
	aim_ray_mode_changed.emit(aim_ray_mode)


func get_aim_ray_mode_label() -> String:
	return "Optic/Muzzle" if aim_ray_mode == AimRayMode.TRUE_OPTIC_MUZZLE else "Screen Center"


func shoot() -> void:
	if current_weapon == null or current_weapon.resources == null:
		return
	if current_weapon.resources.nb_proj_shots <= 1:
		fire_single_shot()
		return
	if !current_weapon.resources.is_shooting and can_fire_shot():
		current_weapon.resources.is_shooting = true

		# Multi-round burst weapon fallback
		for _i in range(current_weapon.resources.nb_proj_shots):
			if _has_ammo_for_shot():
				_execute_single_shot()
				await get_tree().create_timer(get_shot_delay()).timeout
			else:
				print("Not enought ammunitions to shoot")

		current_weapon.resources.is_shooting = false


## Computes the ballistic aim ray according to COD / sym.gg ADS vs Hipfire rules:
## - SCREEN_CENTER: traditional FPS control mode straight out of camera center.
## - TRUE_OPTIC_MUZZLE:
##     * Hipfire (ads_alpha <= 0.01): Viewkick camera forward only (ignores Gun Kick).
##     * ADS (ads_alpha >= 0.99): True optic POA including Viewkick + Gun Kick Pitch/Yaw
##       + Firing Aim Stability + Aiming Idle Sway + Gunbob, with pure Visual Recoil
##       (gun Z/X/Y/Roll & camera Roll) strictly excluded.
##     * Transition (0.01 < ads_alpha < 0.99): smooth spherical blend by ads_alpha.
func get_aim_ray() -> Dictionary:
	var camera: Camera3D = %Camera
	if aim_ray_mode == AimRayMode.TRUE_OPTIC_MUZZLE and current_weapon != null:
		var cam_xform: Transform3D = (
			weapon_manager.camera_recoil_holder.get_ballistics_camera_transform(camera)
			if weapon_manager != null and weapon_manager.camera_recoil_holder != null
			else camera.global_transform
		)
		var origin: Vector3 = cam_xform.origin
		var hip_dir: Vector3 = (-cam_xform.basis.z).normalized()
		var ads_alpha: float = clampf(weapon_manager.ads_alpha, 0.0, 1.0) if weapon_manager != null else 0.0

		if ads_alpha <= 0.01:
			return { "origin": origin, "direction": hip_dir }

		var ads_dir: Vector3 = hip_dir
		if current_weapon.sight_aim_point != null:
			var optic_xform: Transform3D = _get_ballistics_optic_transform(cam_xform)
			var optic_pos: Vector3 = optic_xform.origin
			var optic_forward: Vector3 = (-optic_xform.basis.z).normalized()
			var virtual_point: Vector3 = optic_pos + optic_forward * 100.0
			ads_dir = (virtual_point - origin).normalized()
		elif weapon_manager != null and weapon_manager.gun_kick_node != null:
			var aim_xform: Transform3D = cam_xform * weapon_manager.gun_kick_node.get_aim_only_transform()
			ads_dir = (-aim_xform.basis.z).normalized()

		if ads_alpha >= 0.99:
			return { "origin": origin, "direction": ads_dir }

		var blended_dir: Vector3 = (
			hip_dir.lerp(ads_dir, ads_alpha).normalized()
			if hip_dir.dot(ads_dir) > 0.99999
			else hip_dir.slerp(ads_dir, ads_alpha).normalized()
		)
		return { "origin": origin, "direction": blended_dir }

	var viewport_center: Vector2 = camera.get_viewport().get_visible_rect().size * 0.5
	return {
		"origin": camera.project_ray_origin(viewport_center),
		"direction": camera.project_ray_normal(viewport_center).normalized(),
	}


## World transform of SightAimPoint preserving WeaponBase, IdleSwayNode, and GunBobNode,
## while substituting ONLY GunKickNode's pure ballistic aim transform (Pitch/Yaw, zero visual
## Z/X/Y/Roll) and anchoring to the roll-free ballistic camera transform.
func _get_ballistics_optic_transform(cam_xform: Transform3D) -> Transform3D:
	if current_weapon == null or current_weapon.sight_aim_point == null:
		return cam_xform
	if weapon_manager == null or !weapon_manager.is_ancestor_of(current_weapon.sight_aim_point):
		return current_weapon.sight_aim_point.global_transform

	var gun_kick_node: GunKickController = weapon_manager.gun_kick_node
	var chain: Transform3D = Transform3D.IDENTITY
	var node: Node3D = current_weapon.sight_aim_point
	while node != null and node != weapon_manager:
		var local: Transform3D = node.transform
		if gun_kick_node != null and node == gun_kick_node:
			local = gun_kick_node.get_aim_only_transform()
		chain = local * chain
		node = node.get_parent() as Node3D
	return cam_xform * chain


## Pure transform-chain helper (used by ADS alignment tests and utilities).
## Multiplies local transforms from from_node up to (excluding) stop_node, replacing
## the transforms of neutral_nodes with identity.
static func compose_static_chain(from_node: Node3D, stop_node: Node3D, neutral_nodes: Array[Node3D]) -> Transform3D:
	var chain: Transform3D = Transform3D.IDENTITY
	var node: Node3D = from_node
	while node != null and node != stop_node:
		var local: Transform3D = node.transform
		if neutral_nodes.has(node):
			local = Transform3D.IDENTITY
		chain = local * chain
		node = node.get_parent() as Node3D
	return chain


func get_camera_fov() -> Vector3:
	var aim_ray: Dictionary = get_aim_ray()
	var ray_origin: Vector3 = aim_ray["origin"]
	var ray_dir: Vector3 = aim_ray["direction"]
	var max_dist: float = current_weapon.resources.max_range if current_weapon.resources.type == current_weapon.resources.TYPES.HITSCAN else 280.0
	var raycast_end: Vector3 = ray_origin + ray_dir * max_dist

	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(ray_origin, raycast_end)
	query.exclude = _get_player_exclude_rids()
	var intersection: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if !intersection.is_empty():
		return intersection.position
	return raycast_end


func _apply_spread_to_direction(base_dir: Vector3) -> Vector3:
	var profile: GunplayProfile = weapon_manager.get_active_gunplay_profile()
	var ads_alpha: float = clampf(weapon_manager.ads_alpha, 0.0, 1.0)
	var deterministic: bool = profile != null and profile.is_deterministic_seed()
	var seed_val: int = profile.lab_seed if profile != null else DeterministicJitter.DEFAULT_SEED
	var shot_index: int = weapon_manager.get_current_shot_index()

	# 1. Base weapon spread cone (hipfire vs ADS; ADS is 0.0 for True POA).
	var spread_scale: float = lerpf(1.0, current_weapon.resources.ads_spread_multiplier, ads_alpha)
	var weapon_rad: float = maxf(absf(current_weapon.resources.min_spread), absf(current_weapon.resources.max_spread)) * 0.35 * spread_scale
	if deterministic:
		weapon_rad *= maxf(profile.pattern_spread_scale, 0.0)

	# 2. Firing Aim Stability per-shot deviation (applies once firing starts, shot_index > 0).
	var fas_dev_deg: float = profile.get_firing_aim_deviation_deg() if (profile != null and shot_index > 0) else 0.0
	var fas_stance_mult: float = lerpf(0.35, 1.0, ads_alpha)
	var fas_rad: float = deg_to_rad(fas_dev_deg) * fas_stance_mult

	if weapon_rad <= 0.00001 and fas_rad <= 0.00001:
		return base_dir

	var up_ref: Vector3 = Vector3.UP if absf(base_dir.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	var right: Vector3 = base_dir.cross(up_ref).normalized()
	var up: Vector3 = right.cross(base_dir).normalized()

	var sx: float = 0.0
	var sy: float = 0.0
	if weapon_rad > 0.00001:
		if deterministic:
			sx += DeterministicJitter.symmetric(shot_index, 8, seed_val) * weapon_rad
			sy += DeterministicJitter.symmetric(shot_index, 9, seed_val) * weapon_rad
		else:
			sx += rng.randf_range(-weapon_rad, weapon_rad)
			sy += rng.randf_range(-weapon_rad, weapon_rad)

	if fas_rad > 0.00001:
		if deterministic:
			sx += DeterministicJitter.symmetric(shot_index, 7, seed_val) * fas_rad
			sy += DeterministicJitter.symmetric(shot_index, 6, seed_val) * fas_rad
		else:
			sx += rng.randf_range(-fas_rad, fas_rad)
			sy += rng.randf_range(-fas_rad, fas_rad)

	return (base_dir + right * sx + up * sy).normalized()


func _get_player_exclude_rids() -> Array[RID]:
	if weapon_manager != null and weapon_manager.camera_holder != null and weapon_manager.camera_holder.play_char != null:
		return [weapon_manager.camera_holder.play_char.get_rid()]
	return []


func hitscan_shot(ray_origin: Vector3, ray_dir: Vector3) -> void:
	var shot_dir: Vector3 = _apply_spread_to_direction(ray_dir)
	var ray_end: Vector3 = ray_origin + shot_dir * current_weapon.resources.max_range

	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(ray_origin, ray_end)
	query.collide_with_areas = true
	query.collide_with_bodies = true
	query.exclude = _get_player_exclude_rids()
	var hitscan_bullet_collision: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)

	if hitscan_bullet_collision:
		var collider: Object = hitscan_bullet_collision.collider
		var collider_point: Vector3 = hitscan_bullet_collision.position
		var collider_normal: Vector3 = hitscan_bullet_collision.normal
		var hit_dist: float = ray_origin.distance_to(collider_point)
		var dropoff: float = current_weapon.resources.damage_dropoff.sample(hit_dist / current_weapon.resources.max_range)
		var final_damage: int = 0

		if collider.is_in_group("Enemies") and collider.has_method("hitscan_hit"):
			final_damage = int(current_weapon.resources.damage_per_proj * dropoff)
			collider.hitscan_hit(final_damage, shot_dir, collider_point)

		elif collider.is_in_group("EnemiesHead") and collider.has_method("hitscan_hit"):
			final_damage = int(current_weapon.resources.damage_per_proj * current_weapon.resources.headshot_damage_mult * dropoff)
			collider.hitscan_hit(final_damage, shot_dir, collider_point)

		elif collider.is_in_group("HitableObjects") and collider.has_method("hitscan_hit"):
			final_damage = int(current_weapon.resources.damage_per_proj * dropoff / 6.0)
			collider.hitscan_hit(final_damage, shot_dir, collider_point)
			weapon_manager.display_bullet_hole(collider_point, collider_normal)

		else:
			weapon_manager.display_bullet_hole(collider_point, collider_normal)
		shot_fired_hit.emit(collider_point, ray_origin, shot_dir, true)
	else:
		shot_fired_hit.emit(ray_end, ray_origin, shot_dir, false)


func projectile_shot(ray_origin: Vector3, ray_dir: Vector3) -> void:
	var shot_dir: Vector3 = _apply_spread_to_direction(ray_dir)
	var ray_end: Vector3 = ray_origin + shot_dir * 280.0
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(ray_origin, ray_end)
	query.exclude = _get_player_exclude_rids()
	var intersection: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	var target_point: Vector3 = intersection.position if !intersection.is_empty() else ray_end

	var projectile_direction: Vector3 = (target_point - current_weapon.attack_point.get_global_transform().origin).normalized()

	var proj_ins: Projectile = current_weapon.resources.proj_ref.instantiate()
	proj_ins.global_transform = current_weapon.attack_point.global_transform
	proj_ins.direction = projectile_direction
	proj_ins.damage = current_weapon.resources.damage_per_proj
	proj_ins.time_before_vanish = current_weapon.resources.proj_time_before_vanish
	proj_ins.gravity_scale = current_weapon.resources.proj_gravity_val
	proj_ins.is_explosive = current_weapon.resources.is_proj_explosive

	get_tree().get_root().add_child(proj_ins)
	proj_ins.set_linear_velocity(projectile_direction * current_weapon.resources.proj_move_speed)
