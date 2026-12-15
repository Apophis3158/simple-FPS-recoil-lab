class_name RecoilTargetSimulator
extends RefCounted

## Headless / UI recoil burst simulator mirroring Phase 1 COD / sym.gg physics 1:1:
##   - Viewkick (CameraRecoilHolder + IRM/SRM + orthogonal zero guards + roll-free ballistic anchor)
##   - Ballistic Recoil Gun Kick (GunKickController Pitch/Yaw target accumulation + centering)
##   - Firing Aim Stability (per-shot optic jitter + stability spread cone on shots >= 2)
##   - Aiming Idle Sway + layered Idle Jitter (t=0 steady onset + deterministic seed phase reset)
##   - Pure Visual Recoil strictly excluded (0.0m ballistic leakage)
##   - ADS True POA (zero hidden bloom) vs Hipfire ignoring Gun Kick
##   - Multi-burst (e.g. 3-burst) Live RNG dispersion envelope aggregation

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
	rng_override: RandomNumberGenerator = null,
) -> Dictionary:
	var count: int = clampi(shot_count, 1, 120)
	var dist: float = clampf(distance_m, 1.0, 200.0)
	var ads: float = clampf(ads_alpha, 0.0, 1.0)

	var p: GunplayProfile = profile if profile != null else GunplayProfile.new()
	var deterministic: bool = p.is_deterministic_seed()
	var seed_val: int = p.lab_seed

	var view_spring: SpringDamper3D = SpringDamper3D.new(p.view_stiffness, p.view_damping)
	var view_target: Vector3 = Vector3.ZERO
	var perm_pitch: float = 0.0
	var perm_yaw: float = 0.0

	var gun_aim_spring: SpringDamper3D = SpringDamper3D.new(p.gun_rot_stiffness, p.gun_rot_damping)
	var gun_aim_target: Vector2 = Vector2.ZERO

	var tracker: RecoilPatternTracker = RecoilPatternTracker.new()
	tracker.configure(p.fixed_recoil_pattern, p.pattern_reset_delay)

	var rng: RandomNumberGenerator = rng_override
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()

	var sway_noise: FastNoiseLite = FastNoiseLite.new()
	sway_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	sway_noise.frequency = 1.0
	var sway_phase_offset: float = 0.0
	if deterministic:
		sway_phase_offset = DeterministicJitter.hash01(0, 10, seed_val) * TAU
		sway_noise.seed = int(DeterministicJitter.hash01(0, 11, seed_val) * 1000000.0) + 1
	else:
		sway_phase_offset = rng.randf_range(0.0, TAU)
		sway_noise.seed = rng.randi_range(1, 1000000)

	var eye_dist: float = weapon_res.ads_eye_distance if weapon_res != null else 0.105
	var min_spread: float = weapon_res.min_spread if weapon_res != null else -0.07
	var max_spread: float = weapon_res.max_spread if weapon_res != null else 0.07
	var ads_spread_mult: float = weapon_res.ads_spread_multiplier if weapon_res != null else 0.0
	var shot_interval: float = (
		(60.0 / p.fire_rate_rpm) if p.fire_rate_rpm > 0.0
		else (weapon_res.time_between_shots if weapon_res != null else 0.0833)
	)

	var impacts: Array[Vector2] = []
	var time_since_shot: float = 999.0
	var elapsed_time: float = 0.0

	for _i: int in range(count):
		var shot_index: int = tracker.shot_index

		# 1. Compute ballistic aim ray matching CameraRecoilHolder.get_ballistics_camera_transform()
		#    + ShootManager.get_aim_ray() (roll-free camera anchor, zero visual recoil leakage).
		var cam_basis: Basis = (
			Basis.from_euler(Vector3(perm_pitch, perm_yaw, 0.0))
			* Basis.from_euler(Vector3(view_spring.value.x, view_spring.value.y, 0.0))
		)
		var hip_dir: Vector3 = (-cam_basis.z).normalized()
		var base_dir: Vector3 = hip_dir

		if aim_ray_mode == ShootManager.AimRayMode.TRUE_OPTIC_MUZZLE and ads > 0.01:
			var sway_xform: Transform3D = _eval_idle_sway(p, ads, sway_phase_offset, elapsed_time, sway_noise)
			var gun_aim_xform: Transform3D = Transform3D(
				Basis.from_euler(Vector3(gun_aim_spring.value.x, gun_aim_spring.value.y, 0.0)),
				Vector3.ZERO,
			)
			var optic_local: Transform3D = sway_xform * gun_aim_xform * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -eye_dist))
			var optic_pos: Vector3 = cam_basis * optic_local.origin
			var optic_forward: Vector3 = (-(cam_basis * optic_local.basis).z).normalized()
			var virtual_point: Vector3 = optic_pos + optic_forward * VIRTUAL_CONVERGENCE_DIST
			var ads_dir: Vector3 = virtual_point.normalized()
			if ads >= 0.99:
				base_dir = ads_dir
			elif hip_dir.dot(ads_dir) > 0.99999:
				base_dir = hip_dir.lerp(ads_dir, ads).normalized()
			else:
				base_dir = hip_dir.slerp(ads_dir, ads).normalized()

		var shot_dir: Vector3 = _apply_spread(
			base_dir,
			p,
			min_spread,
			max_spread,
			ads_spread_mult,
			ads,
			deterministic,
			seed_val,
			shot_index,
			rng,
		)

		# Intersect ray from origin with virtual target plane at z = -dist
		var denom: float = maxf(-shot_dir.z, 0.001)
		var t_hit: float = dist / denom
		impacts.append(Vector2(shot_dir.x * t_hit, shot_dir.y * t_hit))

		# 2. Advance pattern tracker in BOTH modes so IRM/SRM shot_index works identically.
		var step: Vector2 = tracker.advance()

		# 2a. View Kick matching CameraRecoilHolder.apply_view_kick()
		if p.view_kick_enabled:
			var view_mult: float = lerpf(p.view_hip_multiplier, p.view_ads_multiplier, ads)
			var phase_v: float = p.get_burst_view_multiplier(shot_index)
			var eff_pitch: float = p.get_effective_view_pitch_deg()
			var eff_pitch_rand: float = p.get_effective_view_pitch_random_deg()
			var eff_yaw_bias: float = p.get_effective_view_yaw_bias_deg()
			var eff_yaw_rand: float = p.get_effective_view_yaw_random_deg()
			var vis_scale: float = p.get_effective_visual_recoil_scale()
			var has_vertical: bool = absf(eff_pitch) > 0.0001
			var has_horizontal: bool = absf(eff_yaw_rand) > 0.0001 or absf(eff_yaw_bias) > 0.0001
			var pitch_deg: float = 0.0
			var yaw_deg: float = 0.0
			var roll_deg: float = 0.0

			if deterministic:
				var pitch_jitter: float = DeterministicJitter.symmetric(shot_index, 0, seed_val)
				var yaw_jitter: float = DeterministicJitter.symmetric(shot_index, 1, seed_val)
				var roll_jitter: float = DeterministicJitter.symmetric(shot_index, 2, seed_val)
				if has_vertical:
					var climb: float = maxf(step.x, 0.0) * p.pattern_pitch_scale
					pitch_deg = (eff_pitch * climb + eff_pitch_rand * pitch_jitter) * phase_v
				if has_horizontal:
					yaw_deg = (eff_yaw_bias + eff_yaw_rand * (
						step.y * p.pattern_yaw_scale + 0.35 * yaw_jitter
					)) * phase_v
				roll_deg = p.view_roll_deg * (0.45 * step.y + 0.75 * roll_jitter) * vis_scale
			else:
				if has_vertical:
					pitch_deg = (eff_pitch + rng.randf_range(-eff_pitch_rand, eff_pitch_rand)) * phase_v
				if has_horizontal:
					yaw_deg = (eff_yaw_bias + rng.randf_range(-eff_yaw_rand, eff_yaw_rand)) * phase_v
				roll_deg = rng.randf_range(-p.view_roll_deg, p.view_roll_deg) * vis_scale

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

		# 2b. Ballistic Gun Kick + Firing Aim Stability matching GunKickController.apply_kick()
		var gun_mult: float = lerpf(p.gun_hip_multiplier, p.gun_ads_multiplier, ads)
		var phase_g: float = p.get_burst_gun_multiplier(shot_index)
		var gk_pitch_rad: float = 0.0
		var gk_yaw_rad: float = 0.0
		if p.gun_kick_enabled:
			var jitter_gk_yaw: float = (
				DeterministicJitter.symmetric(shot_index, 4, seed_val)
				if deterministic
				else rng.randf_range(-1.0, 1.0)
			)
			var gk_climb: float = (0.65 + 0.35 * maxf(step.x, 0.0)) * (p.pattern_pitch_scale if deterministic else 1.0)
			var swing_y: float = (
				0.55 * step.y * p.pattern_yaw_scale + 0.45 * jitter_gk_yaw
				if deterministic
				else jitter_gk_yaw
			)
			gk_pitch_rad = deg_to_rad(p.get_effective_gun_kick_pitch_deg() * gk_climb * phase_g) * gun_mult
			gk_yaw_rad = -deg_to_rad(p.get_effective_gun_kick_yaw_deg() * swing_y * phase_g) * gun_mult

		var fas_pitch_rad: float = 0.0
		var fas_yaw_rad: float = 0.0
		var fas_dev_deg: float = p.get_firing_aim_deviation_deg()
		if fas_dev_deg > 0.0001:
			var fas_p: float = (
				DeterministicJitter.symmetric(shot_index, 6, seed_val)
				if deterministic
				else rng.randf_range(-1.0, 1.0)
			)
			var fas_y: float = (
				DeterministicJitter.symmetric(shot_index, 7, seed_val)
				if deterministic
				else rng.randf_range(-1.0, 1.0)
			)
			fas_pitch_rad = deg_to_rad(fas_dev_deg * fas_p)
			fas_yaw_rad = deg_to_rad(fas_dev_deg * fas_y)

		var max_gun_pitch: float = deg_to_rad(p.gun_max_pitch_deg)
		var max_gun_yaw: float = deg_to_rad(p.gun_max_yaw_deg)
		gun_aim_target.x = clampf(gun_aim_target.x + gk_pitch_rad, -max_gun_pitch * 0.5, max_gun_pitch)
		gun_aim_target.y = clampf(gun_aim_target.y + gk_yaw_rad, -max_gun_yaw, max_gun_yaw)

		var rot_omega: float = sqrt(maxf(gun_aim_spring.stiffness, 1.0))
		var kick_aim: Vector3 = Vector3(gk_pitch_rad + fas_pitch_rad, gk_yaw_rad + fas_yaw_rad, 0.0)
		if kick_aim.length_squared() > 0.0:
			gun_aim_spring.add_displacement(kick_aim * 0.35)
			gun_aim_spring.add_impulse(kick_aim * (rot_omega * 1.65))
		_clamp_gun_aim(gun_aim_spring, p)

		time_since_shot = 0.0

		# 3. Advance springs, centering, recovery & idle sway clock across shot_interval
		var remaining: float = shot_interval
		while remaining > 0.00001:
			var dt: float = minf(remaining, SIM_STEP_DT)
			remaining -= dt
			var prev_time: float = time_since_shot
			time_since_shot += dt
			elapsed_time += dt
			tracker.update(dt)

			var roll_speed: float = maxf(p.view_recovery_speed, 8.0)
			view_target.z = lerpf(view_target.z, 0.0, 1.0 - exp(-roll_speed * dt))
			if absf(view_target.z) < 0.00005:
				view_target.z = 0.0

			if p.view_recovery_enabled and time_since_shot > p.view_recovery_delay:
				var rec_dt: float = maxf(0.0, time_since_shot - maxf(prev_time, p.view_recovery_delay))
				var rec_blend: float = 1.0 - exp(-p.view_recovery_speed * rec_dt)
				view_target.x = lerpf(view_target.x, 0.0, rec_blend)
				view_target.y = lerpf(view_target.y, 0.0, rec_blend)
				if absf(view_target.x) < 0.00005:
					view_target.x = 0.0
				if absf(view_target.y) < 0.00005:
					view_target.y = 0.0

			view_spring.target = view_target
			view_spring.step(dt)

			if !p.gun_kick_enabled:
				gun_aim_target = Vector2.ZERO
			elif time_since_shot > p.gun_centering_delay:
				var decay_dt: float = maxf(0.0, time_since_shot - maxf(prev_time, p.gun_centering_delay))
				var center_blend: float = 1.0 - exp(-p.gun_centering_speed * decay_dt)
				gun_aim_target.x = lerpf(gun_aim_target.x, 0.0, center_blend)
				gun_aim_target.y = lerpf(gun_aim_target.y, 0.0, center_blend)
				if absf(gun_aim_target.x) < 0.00005:
					gun_aim_target.x = 0.0
				if absf(gun_aim_target.y) < 0.00005:
					gun_aim_target.y = 0.0

			gun_aim_spring.target = Vector3(gun_aim_target.x, gun_aim_target.y, 0.0)
			gun_aim_spring.step(dt)
			_clamp_gun_aim(gun_aim_spring, p)

	var stats: Dictionary = compute_stats(impacts)
	var summary: String = format_profile_summary(p)
	return {
		"impacts": impacts,
		"shot_count": count,
		"distance_m": dist,
		"ads_alpha": ads,
		"recoil_mode_label": RecoilLabL10n.pick("Seeded", "确定性种子") if deterministic else "Live RNG",
		"aim_mode_label": RecoilLabL10n.pick("True Optic", "真实瞄具") if aim_ray_mode == ShootManager.AimRayMode.TRUE_OPTIC_MUZZLE else RecoilLabL10n.pick("Screen Center", "屏幕中心"),
		"source_label": RecoilLabL10n.pick("Sim", "模拟"),
		"label": run_label if run_label != "" else (RecoilLabL10n.pick("Seeded Preview", "确定性预览") if deterministic else RecoilLabL10n.pick("Live RNG Preview", "Live RNG 预览")),
		"timestamp": Time.get_time_string_from_system(),
		"stats": stats,
		"summary": summary,
		"is_envelope": false,
	}


## Runs `burst_count` bursts (default 3) and aggregates their mean path + per-shot spread envelope.
## Useful in LIVE_RNG mode to visualize Firing Aim Stability and Idle Sway dispersion bands.
static func simulate_envelope(
	profile: GunplayProfile,
	weapon_res: WeaponResource,
	shot_count: int,
	distance_m: float,
	ads_alpha: float = 1.0,
	aim_ray_mode: ShootManager.AimRayMode = ShootManager.AimRayMode.TRUE_OPTIC_MUZZLE,
	burst_count: int = 3,
	run_label: String = "",
) -> Dictionary:
	var n_bursts: int = clampi(burst_count, 1, 8)
	var runs: Array[Dictionary] = []
	for b: int in range(n_bursts):
		var burst_rng: RandomNumberGenerator = RandomNumberGenerator.new()
		burst_rng.randomize()
		var sub_label: String = "%s #%d" % [run_label if run_label != "" else RecoilLabL10n.pick("Burst", "连射"), b + 1]
		runs.append(simulate(profile, weapon_res, shot_count, distance_m, ads_alpha, aim_ray_mode, sub_label, burst_rng))
	return compute_envelope_from_runs(runs, run_label)


## Aggregates an array of single-burst run dictionaries (simulated OR live-fire) into a
## unified multi-burst envelope dictionary compatible with RecoilCompareCanvas.
static func compute_envelope_from_runs(runs: Array[Dictionary], run_label: String = "") -> Dictionary:
	if runs.is_empty():
		return {}
	var first: Dictionary = runs[0]
	var burst_impacts: Array[Array] = []
	var all_points: Array[Vector2] = []
	var min_shots: int = int(first.get("shot_count", 0))
	var sum_w: float = 0.0
	var sum_h: float = 0.0
	var sum_r90: float = 0.0

	for r: Dictionary in runs:
		var pts: Array[Vector2] = r.get("impacts", [])
		burst_impacts.append(pts)
		min_shots = mini(min_shots, pts.size())
		for pt: Vector2 in pts:
			all_points.append(pt)
		var st: Dictionary = r.get("stats", {})
		sum_w += float(st.get("width_span_m", 0.0))
		sum_h += float(st.get("height_span_m", 0.0))
		sum_r90 += float(st.get("r90_m", 0.0))

	var mean_path: Array[Vector2] = []
	var per_shot_spread: Array[float] = []
	var max_shot_spread: float = 0.0
	var sum_shot_spread: float = 0.0
	var b_count: int = runs.size()

	for s: int in range(min_shots):
		var avg: Vector2 = Vector2.ZERO
		for b: int in range(b_count):
			avg += (burst_impacts[b][s] as Vector2)
		avg /= float(b_count)
		mean_path.append(avg)

		var max_r: float = 0.0
		for b: int in range(b_count):
			max_r = maxf(max_r, (burst_impacts[b][s] as Vector2).distance_to(avg))
		per_shot_spread.append(max_r)
		max_shot_spread = maxf(max_shot_spread, max_r)
		sum_shot_spread += max_r

	var combined_stats: Dictionary = compute_stats(all_points)
	var envelope_stats: Dictionary = {
		"burst_count": b_count,
		"mean_width_m": sum_w / float(b_count),
		"mean_height_m": sum_h / float(b_count),
		"mean_r90_m": sum_r90 / float(b_count),
		"envelope_width_m": float(combined_stats["width_span_m"]),
		"envelope_height_m": float(combined_stats["height_span_m"]),
		"max_shot_spread_m": max_shot_spread,
		"mean_shot_spread_m": (sum_shot_spread / float(min_shots)) if min_shots > 0 else 0.0,
	}

	return {
		"impacts": mean_path,
		"bursts": runs,
		"mean_path": mean_path,
		"per_shot_spread_m": per_shot_spread,
		"envelope_stats": envelope_stats,
		"shot_count": min_shots,
		"distance_m": float(first.get("distance_m", 15.0)),
		"ads_alpha": float(first.get("ads_alpha", 1.0)),
		"recoil_mode_label": String(first.get("recoil_mode_label", "")),
		"aim_mode_label": String(first.get("aim_mode_label", "")),
		"source_label": String(first.get("source_label", RecoilLabL10n.pick("Sim", "模拟"))),
		"label": run_label if run_label != "" else (RecoilLabL10n.pick("%s (%d-burst band)", "%s (%d梭包络)") % [String(first.get("label", "")), b_count]),
		"timestamp": Time.get_time_string_from_system(),
		"stats": combined_stats,
		"summary": String(first.get("summary", "")),
		"is_envelope": true,
	}


static func format_profile_summary(p: GunplayProfile) -> String:
	return "V %.2f° · H %.2f° · GK %.2f°/%.2f° · FAS ±%.2f° · Sway %.2fx · Vis %.0f%%" % [
		p.get_effective_view_pitch_deg(),
		p.get_effective_view_yaw_random_deg(),
		p.get_effective_gun_kick_pitch_deg(),
		p.get_effective_gun_kick_yaw_deg(),
		p.get_firing_aim_deviation_deg(),
		p.get_effective_idle_sway_scale(),
		p.get_effective_visual_recoil_scale() * 100.0,
	]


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
		"delta_r90_m": float(cs.get("r90_m", 0.0)) - float(ps.get("r90_m", 0.0)),
		"mean_point_delta_m": mean_delta,
		"max_point_delta_m": max_delta,
		"pair_count": pair_count,
	}


static func _eval_idle_sway(
	p: GunplayProfile,
	ads_alpha: float,
	phase_offset: float,
	elapsed_time: float,
	noise: FastNoiseLite,
) -> Transform3D:
	var eff_sway: float = p.get_effective_idle_sway_scale()
	var onset: float = 1.0 - exp(-maxf(elapsed_time, 0.0) * IdleSwayController.ONSET_RATE)
	if !p.idle_sway_enabled or eff_sway <= 0.0001 or onset <= 0.00001:
		return Transform3D.IDENTITY

	var ads_scale: float = lerpf(1.0, p.idle_ads_multiplier, ads_alpha)
	var total_scale: float = ads_scale * eff_sway * onset

	var t: float = phase_offset + elapsed_time
	var phase: float = t * p.idle_frequency
	var n_t: float = t * p.idle_noise_frequency
	var nx: float = noise.get_noise_2d(n_t, 11.3)
	var ny: float = noise.get_noise_2d(n_t, 37.7)
	var nz: float = noise.get_noise_2d(n_t, 73.1)
	var nw: float = p.idle_noise_weight

	var pos: Vector3 = Vector3(
		(sin(phase) + nx * nw) * p.idle_pos_amplitude.x,
		(sin(phase * 2.0) + ny * nw) * p.idle_pos_amplitude.y,
		0.0,
	) * total_scale

	var rot: Vector3 = Vector3(
		(sin(phase * 2.0 + 0.4) + ny * nw) * deg_to_rad(p.idle_rot_amplitude_deg.x),
		(sin(phase) + nx * nw) * deg_to_rad(p.idle_rot_amplitude_deg.y),
		(cos(phase) + nz * nw) * deg_to_rad(p.idle_rot_amplitude_deg.z),
	) * total_scale

	if p.idle_jitter_amplitude_deg > 0.0001:
		var jitter_t: float = t * p.idle_jitter_frequency
		var jx: float = noise.get_noise_2d(jitter_t, 127.4)
		var jy: float = noise.get_noise_2d(jitter_t, 251.9)
		var jitter_rad: float = deg_to_rad(p.idle_jitter_amplitude_deg)
		rot.x += jy * jitter_rad * total_scale
		rot.y += jx * jitter_rad * total_scale

	return Transform3D(Basis.from_euler(rot), pos)


static func _apply_spread(
	base_dir: Vector3,
	profile: GunplayProfile,
	min_spread: float,
	max_spread: float,
	ads_spread_mult: float,
	ads_alpha: float,
	deterministic: bool,
	seed_val: int,
	shot_index: int,
	rng: RandomNumberGenerator,
) -> Vector3:
	var spread_scale: float = lerpf(1.0, ads_spread_mult, ads_alpha)
	var weapon_rad: float = maxf(absf(min_spread), absf(max_spread)) * 0.35 * spread_scale
	if deterministic:
		weapon_rad *= maxf(profile.pattern_spread_scale, 0.0)

	# Firing Aim Stability applies once firing is underway (Shot 1 is initial steady aim).
	var fas_dev_deg: float = profile.get_firing_aim_deviation_deg() if shot_index > 0 else 0.0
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


static func _clamp_gun_aim(aim_spring: SpringDamper3D, profile: GunplayProfile) -> void:
	var max_pitch_rad: float = deg_to_rad(profile.gun_max_pitch_deg)
	var max_yaw_rad: float = deg_to_rad(profile.gun_max_yaw_deg)
	aim_spring.value.x = clampf(aim_spring.value.x, -max_pitch_rad * 0.5, max_pitch_rad)
	aim_spring.value.y = clampf(aim_spring.value.y, -max_yaw_rad, max_yaw_rad)
	aim_spring.value.z = 0.0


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
			"r90_m": 0.0,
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
	var radii: Array[float] = []
	var sum_r: float = 0.0
	for pt: Vector2 in impacts:
		var r: float = pt.distance_to(centroid)
		radii.append(r)
		sum_r += r
	radii.sort()
	var r90_idx: int = clampi(int(ceilf(float(radii.size()) * 0.90)) - 1, 0, radii.size() - 1)
	return {
		"min_x_m": min_x,
		"max_x_m": max_x,
		"min_y_m": min_y,
		"max_y_m": max_y,
		"width_span_m": max_x - min_x,
		"height_span_m": max_y - min_y,
		"mean_radius_m": sum_r / float(impacts.size()),
		"r90_m": radii[r90_idx],
		"centroid": centroid,
		"end_point": impacts[impacts.size() - 1],
	}
