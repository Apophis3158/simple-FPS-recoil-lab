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

@onready var weapon_manager: WeaponManager = %WeaponManager


func _ready() -> void:
	rng.randomize()


func get_current_weapon(current_weapon_ref: WeaponSlot) -> void:
	current_weapon = current_weapon_ref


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
	var inf_ammo: bool = weapon_manager.infinite_ammo_enabled
	if !current_weapon.resources.is_shooting and (
	inf_ammo
	or (current_weapon.resources.total_ammo_in_mag > 0 and current_weapon.resources.total_ammo_in_mag >= current_weapon.resources.nb_proj_shots_at_same_time)
	or (current_weapon.resources.all_ammo_in_mag and weapon_manager.ammo_manager.ammo_dict[current_weapon.resources.ammo_type] > 0 and \
	weapon_manager.ammo_manager.ammo_dict[current_weapon.resources.ammo_type] >= current_weapon.resources.nb_proj_shots_at_same_time)
	) and !current_weapon.resources.is_reloading and !weapon_manager.camera_holder.mouse_free:
		current_weapon.resources.is_shooting = true

		#number of successive shots (for example if 3, the weapon will shot 3 times in a row)
		for i in range(current_weapon.resources.nb_proj_shots):
			#same conditions has before, are checked before every shot
			if (inf_ammo
			or (current_weapon.resources.total_ammo_in_mag > 0 and current_weapon.resources.total_ammo_in_mag >= current_weapon.resources.nb_proj_shots_at_same_time)
			or (current_weapon.resources.all_ammo_in_mag and weapon_manager.ammo_manager.ammo_dict[current_weapon.resources.ammo_type] > 0) and \
			weapon_manager.ammo_manager.ammo_dict[current_weapon.resources.ammo_type] >= current_weapon.resources.nb_proj_shots_at_same_time):

				weapon_manager.weapon_sound_management(current_weapon.resources.shoot_sound, current_weapon.resources.shoot_sound_speed)

				var profile: GunplayProfile = weapon_manager.get_active_gunplay_profile()
				var use_spring_kick: bool = profile != null and profile.gun_kick_enabled
				if !use_spring_kick and current_weapon.resources.shoot_anim_name != "":
					weapon_manager.anim_manager.play_animation("ShootAnim%s" % current_weapon.resources.weapon_name, current_weapon.resources.shoot_anim_speed, true)

				var aim_ray: Dictionary = get_aim_ray()
				var ray_origin: Vector3 = aim_ray["origin"]
				var ray_dir: Vector3 = aim_ray["direction"]

				for j in range(0, current_weapon.resources.nb_proj_shots_at_same_time):
					if inf_ammo:
						current_weapon.resources.total_ammo_in_mag = current_weapon.resources.total_ammo_in_mag_ref
					elif current_weapon.resources.all_ammo_in_mag:
						weapon_manager.ammo_manager.ammo_dict[current_weapon.resources.ammo_type] -= 1
					else:
						current_weapon.resources.total_ammo_in_mag -= 1

					if current_weapon.resources.type == current_weapon.resources.TYPES.HITSCAN:
						hitscan_shot(ray_origin, ray_dir)
					elif current_weapon.resources.type == current_weapon.resources.TYPES.PROJECTILE:
						projectile_shot(ray_origin, ray_dir)

				if current_weapon.resources.show_muzzle_flash:
					weapon_manager.display_muzzle_flash()

				weapon_manager.apply_shot_recoil()

				var shot_delay: float = (60.0 / profile.fire_rate_rpm) if (profile != null and profile.fire_rate_rpm > 0.0) else current_weapon.resources.time_between_shots
				await get_tree().create_timer(shot_delay).timeout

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

	# 1. Base weapon spread cone (hipfire vs ADS).
	var spread_scale: float = lerpf(1.0, current_weapon.resources.ads_spread_multiplier, ads_alpha)
	var weapon_rad: float = maxf(absf(current_weapon.resources.min_spread), absf(current_weapon.resources.max_spread)) * 0.35 * spread_scale
	if deterministic:
		weapon_rad *= maxf(profile.pattern_spread_scale, 0.0)

	# 2. Firing Aim Stability per-shot deviation (100% stability -> 0.0 rad).
	var fas_dev_deg: float = profile.get_firing_aim_deviation_deg() if profile != null else 0.0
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
