class_name RecoilTargetSimulator
extends RefCounted

## Headless / UI recoil burst simulator that reproduces the exact spring-damper
## View Kick, Gun Kick, pattern tracker, deterministic jitter, and spread cone
## of CameraRecoilHolder + GunKickController + ShootManager onto a virtual target
## plane at an arbitrary distance (meters) and burst length (shots).

const SIM_STEP_DT: float = 1.0 / 120.0
const VIRTUAL_CONVERGENCE_DIST: float = 100.0


static func simulate(
	profile: GunplayProfile,
	weapon_res: WeaponResource,
	shot_count: int,
	distance_m: float,
	ads_alpha: float = 1.0,
	aim_ray_mode: ShootManager.AimRayMode = ShootManager.AimRayMode.TRUE_OPTIC_MUZZLE,
	run_label: String = "",
) -> Dictionary:
	var count: int = clampi(shot_count, 1, 120)
	var dist: float = clampf(distance_m, 1.0, 200.0)
	var ads: float = clampf(ads_alpha, 0.0, 1.0)

	var p: GunplayProfile = profile if profile != null else GunplayProfile.new()
	var fixed: bool = p.is_fixed_pattern()

	var view_spring: SpringDamper3D = SpringDamper3D.new(p.view_stiffness, p.view_damping)
	var view_target: Vector3 = Vector3.ZERO
	var perm_pitch: float = 0.0
	var perm_yaw: float = 0.0

	var gun_pos_spring: SpringDamper3D = SpringDamper3D.new(p.gun_pos_stiffness, p.gun_pos_damping)
	var gun_rot_spring: SpringDamper3D = SpringDamper3D.new(p.gun_rot_stiffness, p.gun_rot_damping)

	var tracker: RecoilPatternTracker = RecoilPatternTracker.new()
	tracker.configure(p.fixed_recoil_pattern, p.pattern_reset_delay)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()

	var eye_dist: float = weapon_res.ads_eye_distance if weapon_res != null else 0.105
	var min_spread: float = weapon_res.min_spread if weapon_res != null else -0.07
	var max_spread: float = weapon_res.max_spread if weapon_res != null else 0.07
	var ads_spread_mult: float = weapon_res.ads_spread_multiplier if weapon_res != null else 0.05
	var shot_interval: float = (60.0 / p.fire_rate_rpm) if p.fire_rate_rpm > 0.0 else (weapon_res.time_between_shots if weapon_res != null else 0.0833)

	var impacts: Array[Vector2] = []
	var time_since_shot: float = 999.0

	for _i: int in range(count):
		var shot_index: int = tracker.shot_index if fixed else -1

		# 1. Compute shot direction matching ShootManager.get_aim_ray() + _apply_spread_to_direction()
		var cam_basis: Basis = Basis.from_euler(Vector3(perm_pitch, perm_yaw, 0.0)) * Basis.from_euler(view_spring.value)
		var base_dir: Vector3 = (-cam_basis.z).normalized()
		if aim_ray_mode == ShootManager.AimRayMode.TRUE_OPTIC_MUZZLE:
			var optic_basis: Basis = cam_basis * Basis.from_euler(gun_rot_spring.value)
			var optic_pos: Vector3 = cam_basis * (Vector3(0.0, 0.0, -eye_dist) + gun_pos_spring.value)
			var optic_forward: Vector3 = (-optic_basis.z).normalized()
			var virtual_point: Vector3 = optic_pos + optic_forward * VIRTUAL_CONVERGENCE_DIST
			base_dir = virtual_point.normalized()

		var shot_dir: Vector3 = _apply_spread(
			base_dir,
			p,
			min_spread,
			max_spread,
			ads_spread_mult,
			ads,
			fixed,
			shot_index,
			rng,
		)

		# Intersect ray from origin with virtual target plane at z = -dist
		var denom: float = maxf(-shot_dir.z, 0.001)
		var t_hit: float = dist / denom
		impacts.append(Vector2(shot_dir.x * t_hit, shot_dir.y * t_hit))

		# 2. Apply View Kick & Gun Kick matching CameraRecoilHolder & GunKickController
		var step: Vector2 = tracker.advance() if fixed else Vector2.ZERO

		if p.view_kick_enabled:
			var view_mult: float = lerpf(p.view_hip_multiplier, p.view_ads_multiplier, ads)
			var pitch_deg: float = 0.0
			var yaw_deg: float = 0.0
			var roll_deg: float = 0.0
			if fixed:
				var j: float = p.pattern_visual_jitter
				var pitch_jitter: float = DeterministicJitter.symmetric(shot_index, 0) * j
				var yaw_jitter: float = DeterministicJitter.symmetric(shot_index, 1) * j
				var roll_jitter: float = DeterministicJitter.symmetric(shot_index, 2) * j
				var climb: float = maxf(step.x, 0.0) * p.pattern_pitch_scale
				pitch_deg = p.view_pitch_deg * climb + p.view_pitch_random_deg * pitch_jitter
				yaw_deg = p.view_yaw_bias_deg + p.view_yaw_random_deg * (
					step.y * p.pattern_yaw_scale + 0.35 * yaw_jitter
				)
				roll_deg = p.view_roll_deg * (0.45 * step.y + 0.75 * roll_jitter)
			else:
				pitch_deg = p.view_pitch_deg + rng.randf_range(-p.view_pitch_random_deg, p.view_pitch_random_deg)
				yaw_deg = p.view_yaw_bias_deg + rng.randf_range(-p.view_yaw_random_deg, p.view_yaw_random_deg)
				roll_deg = rng.randf_range(-p.view_roll_deg, p.view_roll_deg)

			var pitch_rad: float = deg_to_rad(pitch_deg) * view_mult
			var yaw_rad: float = -deg_to_rad(yaw_deg) * view_mult
			var roll_rad: float = deg_to_rad(roll_deg) * view_mult

			var rec_ratio: float = clampf(p.view_recovery_ratio, 0.0, 1.0) if p.view_recovery_enabled else 0.0
			var p_pitch: float = pitch_rad * (1.0 - rec_ratio)
			var p_yaw: float = yaw_rad * (1.0 - rec_ratio)
			var r_pitch: float = pitch_rad * rec_ratio
			var r_yaw: float = yaw_rad * rec_ratio

			perm_pitch = clampf(perm_pitch + p_pitch, -PI * 0.49, PI * 0.49)
			perm_yaw += p_yaw
			view_spring.add_displacement(Vector3(-p_pitch, -p_yaw, 0.0))

			var max_view_pitch: float = deg_to_rad(p.view_max_pitch_deg)
			view_target.x = clampf(view_target.x + r_pitch, -max_view_pitch, max_view_pitch)
			view_target.y += r_yaw
			view_target.z += roll_rad
			view_spring.add_impulse(Vector3(pitch_rad, yaw_rad, roll_rad) * p.view_kick_velocity_boost)

		if p.gun_kick_enabled:
			var gun_mult: float = lerpf(p.gun_hip_multiplier, p.gun_ads_multiplier, ads)
			var kick_pos: Vector3 = Vector3.ZERO
			var kick_rot: Vector3 = Vector3.ZERO
			if fixed:
				var gj: float = p.pattern_visual_jitter
				var jitter_x: float = DeterministicJitter.symmetric(shot_index, 3) * gj
				var jitter_yaw: float = DeterministicJitter.symmetric(shot_index, 4) * gj
				var jitter_roll: float = DeterministicJitter.symmetric(shot_index, 5) * gj
				var swing: float = step.y
				var gun_climb: float = (0.65 + 0.35 * maxf(step.x, 0.0)) * p.pattern_pitch_scale
				kick_pos = Vector3(
					p.gun_kick_x_random * jitter_x,
					p.gun_kick_y,
					p.gun_kickback_z,
				) * gun_mult
				kick_rot = Vector3(
					deg_to_rad(p.gun_pitch_deg * gun_climb),
					-deg_to_rad(p.gun_yaw_random_deg * (0.5 * swing * p.pattern_yaw_scale + 0.85 * jitter_yaw)),
					deg_to_rad(p.gun_roll_random_deg * (0.35 * swing + 0.90 * jitter_roll)),
				) * gun_mult
			else:
				kick_pos = Vector3(
					rng.randf_range(-p.gun_kick_x_random, p.gun_kick_x_random),
					p.gun_kick_y,
					p.gun_kickback_z,
				) * gun_mult
				kick_rot = Vector3(
					deg_to_rad(p.gun_pitch_deg),
					deg_to_rad(rng.randf_range(-p.gun_yaw_random_deg, p.gun_yaw_random_deg)),
					deg_to_rad(rng.randf_range(-p.gun_roll_random_deg, p.gun_roll_random_deg)),
				) * gun_mult

			var pos_omega: float = sqrt(maxf(gun_pos_spring.stiffness, 1.0))
			var rot_omega: float = sqrt(maxf(gun_rot_spring.stiffness, 1.0))
			gun_pos_spring.add_displacement(kick_pos * 0.25)
			gun_pos_spring.add_impulse(kick_pos * (pos_omega * 2.1))
			gun_rot_spring.add_displacement(kick_rot * 0.25)
			gun_rot_spring.add_impulse(kick_rot * (rot_omega * 2.1))
			_clamp_gun_springs(gun_pos_spring, gun_rot_spring, p, eye_dist, ads)

		time_since_shot = 0.0

		# 3. Advance springs across shot_interval before next shot
		var remaining: float = shot_interval
		while remaining > 0.00001:
			var dt: float = minf(remaining, SIM_STEP_DT)
			remaining -= dt
			time_since_shot += dt
			tracker.update(dt)

			var roll_speed: float = maxf(p.view_recovery_speed, 8.0)
			view_target.z = lerpf(view_target.z, 0.0, 1.0 - exp(-roll_speed * dt))
			if absf(view_target.z) < 0.00005:
				view_target.z = 0.0

			if p.view_recovery_enabled and time_since_shot >= p.view_recovery_delay:
				var rec_blend: float = 1.0 - exp(-p.view_recovery_speed * dt)
				view_target.x = lerpf(view_target.x, 0.0, rec_blend)
				view_target.y = lerpf(view_target.y, 0.0, rec_blend)
				if absf(view_target.x) < 0.00005:
					view_target.x = 0.0
				if absf(view_target.y) < 0.00005:
					view_target.y = 0.0

			view_spring.target = view_target
			view_spring.step(dt)

			gun_pos_spring.target = Vector3.ZERO
			gun_rot_spring.target = Vector3.ZERO
			gun_pos_spring.step(dt)
			gun_rot_spring.step(dt)
			_clamp_gun_springs(gun_pos_spring, gun_rot_spring, p, eye_dist, ads)

	var stats: Dictionary = compute_stats(impacts)
	var summary: String = "RPM %.0f · View %.2f° · Gun %.1fcm/%.1f°" % [
		p.fire_rate_rpm,
		p.view_pitch_deg,
		p.gun_kickback_z * 100.0,
		p.gun_pitch_deg,
	]
	return {
		"impacts": impacts,
		"shot_count": count,
		"distance_m": dist,
		"ads_alpha": ads,
		"recoil_mode_label": "固定" if fixed else "随机",
		"aim_mode_label": "真实枪口" if aim_ray_mode == ShootManager.AimRayMode.TRUE_OPTIC_MUZZLE else "屏幕中心",
		"source_label": "模拟",
		"label": run_label if run_label != "" else ("固定弹道" if fixed else "随机弹道"),
		"timestamp": Time.get_time_string_from_system(),
		"stats": stats,
		"summary": summary,
	}


static func compute_comparison(prev_run: Dictionary, curr_run: Dictionary) -> Dictionary:
	if prev_run.is_empty() or curr_run.is_empty():
		return {}
	var ps: Dictionary = prev_run["stats"]
	var cs: Dictionary = curr_run["stats"]
	var prev_pts: Array[Vector2] = prev_run["impacts"]
	var curr_pts: Array[Vector2] = curr_run["impacts"]
	var pair_count: int = mini(prev_pts.size(), curr_pts.size())
	var sum_delta: float = 0.0
	var max_delta: float = 0.0
	for i: int in range(pair_count):
		var d: float = prev_pts[i].distance_to(curr_pts[i])
		sum_delta += d
		max_delta = maxf(max_delta, d)
	var mean_delta: float = (sum_delta / float(pair_count)) if pair_count > 0 else 0.0
	return {
		"delta_height_m": float(cs["height_span_m"]) - float(ps["height_span_m"]),
		"delta_width_m": float(cs["width_span_m"]) - float(ps["width_span_m"]),
		"delta_mean_radius_m": float(cs["mean_radius_m"]) - float(ps["mean_radius_m"]),
		"mean_point_delta_m": mean_delta,
		"max_point_delta_m": max_delta,
		"pair_count": pair_count,
	}


static func _apply_spread(
	base_dir: Vector3,
	profile: GunplayProfile,
	min_spread: float,
	max_spread: float,
	ads_spread_mult: float,
	ads_alpha: float,
	fixed: bool,
	shot_index: int,
	rng: RandomNumberGenerator,
) -> Vector3:
	var spread_scale: float = lerpf(1.0, ads_spread_mult, ads_alpha)
	var max_rad: float = maxf(absf(min_spread), absf(max_spread)) * 0.35 * spread_scale
	if max_rad <= 0.00001:
		return base_dir
	if fixed and profile.pattern_spread_scale <= 0.0:
		return base_dir
	var up_ref: Vector3 = Vector3.UP if absf(base_dir.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	var right: Vector3 = base_dir.cross(up_ref).normalized()
	var up: Vector3 = right.cross(base_dir).normalized()
	var sx: float = 0.0
	var sy: float = 0.0
	if fixed:
		var radius: float = max_rad * profile.pattern_spread_scale
		sx = DeterministicJitter.symmetric(shot_index, 6) * radius
		sy = DeterministicJitter.symmetric(shot_index, 7) * radius
	else:
		sx = rng.randf_range(-max_rad, max_rad)
		sy = rng.randf_range(-max_rad, max_rad)
	return (base_dir + right * sx + up * sy).normalized()


static func _clamp_gun_springs(
	pos_spring: SpringDamper3D,
	rot_spring: SpringDamper3D,
	profile: GunplayProfile,
	eye_dist: float,
	ads_alpha: float,
) -> void:
	var max_z: float = profile.gun_max_kickback_z
	var ads_safe_z: float = maxf(0.015, eye_dist - 0.045)
	max_z = lerpf(max_z, minf(max_z, ads_safe_z), ads_alpha)
	pos_spring.value.z = clampf(pos_spring.value.z, -0.02, max_z)
	var max_pitch_rad: float = deg_to_rad(profile.gun_max_pitch_deg)
	rot_spring.value.x = clampf(rot_spring.value.x, -max_pitch_rad * 0.5, max_pitch_rad)


static func compute_stats(impacts: Array[Vector2]) -> Dictionary:
	if impacts.is_empty():
		return {
			"min_x_m": 0.0,
			"max_x_m": 0.0,
			"min_y_m": 0.0,
			"max_y_m": 0.0,
			"width_span_m": 0.0,
			"height_span_m": 0.0,
			"mean_radius_m": 0.0,
			"centroid": Vector2.ZERO,
			"end_point": Vector2.ZERO,
		}
	var min_x: float = impacts[0].x
	var max_x: float = impacts[0].x
	var min_y: float = impacts[0].y
	var max_y: float = impacts[0].y
	var sum_p: Vector2 = Vector2.ZERO
	for pt: Vector2 in impacts:
		min_x = minf(min_x, pt.x)
		max_x = maxf(max_x, pt.x)
		min_y = minf(min_y, pt.y)
		max_y = maxf(max_y, pt.y)
		sum_p += pt
	var centroid: Vector2 = sum_p / float(impacts.size())
	var sum_r: float = 0.0
	for pt: Vector2 in impacts:
		sum_r += pt.distance_to(centroid)
	return {
		"min_x_m": min_x,
		"max_x_m": max_x,
		"min_y_m": min_y,
		"max_y_m": max_y,
		"width_span_m": max_x - min_x,
		"height_span_m": max_y - min_y,
		"mean_radius_m": sum_r / float(impacts.size()),
		"centroid": centroid,
		"end_point": impacts[impacts.size() - 1],
	}
