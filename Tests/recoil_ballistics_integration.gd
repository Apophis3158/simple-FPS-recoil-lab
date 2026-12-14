extends SceneTree

## Headless full-rig ballistics integration test verifying Phase 1 Acceptance Criteria #1-#5
## on the REAL scene rig (CameraRecoilHolder + WeaponManager + IdleSway + GunKick + ShootManager):
##   1. Recoil Gun Kick genuinely alters ADS ballistics (Viewkick=0, IdleSway=0, FAS=100%)
##   2. Visual Recoil (0.0 vs 2.0) has < 0.001m ballistic impact error at 15m
##   3. Hipfire (ads_alpha == 0) ignores Gun Kick (sym.gg rule)
##   4. Aiming Idle Sway & Firing Aim Stability genuinely alter ADS ballistics
##   5. DETERMINISTIC_SEED 30-shot burst reproduces with < 0.001m error across resets
##
## Run with:
##   Godot_v4.7.2-stable_linux.x86_64 --headless --path . --script res://Tests/recoil_ballistics_integration.gd
## Exit code 0 == all checks passed.

const TEST_DIST_M: float = 15.0
const STEP_DT: float = 1.0 / 120.0

var _failures: int = 0


func _init() -> void:
	_run.call_deferred()


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		print("[OK]   %s%s" % [label, (" (%s)" % detail) if detail != "" else ""])
	else:
		print("[FAIL] %s%s" % [label, (" (%s)" % detail) if detail != "" else ""])
		_failures += 1


func _run() -> void:
	var main_scene: String = String(ProjectSettings.get_setting("application/run/main_scene"))
	var packed: PackedScene = ResourceLoader.load(main_scene) as PackedScene
	if packed == null:
		print("[FAIL] main scene not loadable: %s" % main_scene)
		quit(1)
		return
	var inst: Node = packed.instantiate()
	root.add_child(inst)
	await create_timer(1.4).timeout

	var shoot_mgr: ShootManager = inst.find_child("ShootManager", true, false) as ShootManager
	var weapon_mgr: WeaponManager = inst.find_child("WeaponManager", true, false) as WeaponManager
	if shoot_mgr == null or weapon_mgr == null or shoot_mgr.current_weapon == null:
		print("[FAIL] weapon rig not ready")
		quit(1)
		return

	# Ensure TRUE_OPTIC_MUZZLE mode and save baseline profile snapshot.
	shoot_mgr.set_aim_ray_mode(ShootManager.AimRayMode.TRUE_OPTIC_MUZZLE)
	var profile: GunplayProfile = weapon_mgr.get_active_gunplay_profile()
	var backup: Dictionary = profile.to_dict()

	# -------------------------------------------------------------------------
	# 1. Gun Kick genuinely alters ADS ballistics (Viewkick=0, IdleSway=0, FAS=100%)
	# -------------------------------------------------------------------------
	profile.apply_dict(backup)
	profile.lab_rng_mode = GunplayProfile.LabRngMode.DETERMINISTIC_SEED
	profile.view_pitch_deg = 0.0
	profile.view_yaw_bias_deg = 0.0
	profile.view_yaw_random_deg = 0.0
	profile.idle_sway_scale = 0.0
	profile.firing_aim_stability = 1.0
	profile.pattern_spread_scale = 0.0
	profile.gun_kick_pitch_deg = 2.0
	profile.gun_kick_yaw_deg = 1.2
	profile.visual_recoil_scale = 0.0

	var gk_pts: Array[Vector2] = _simulate_rig_burst(weapon_mgr, shoot_mgr, profile, 8, 1.0)
	var gk_max_shift: float = 0.0
	for i in range(1, gk_pts.size()):
		gk_max_shift = maxf(gk_max_shift, gk_pts[i].distance_to(gk_pts[0]))
	_check(
		"AC#1 Gun Kick 真实改变 ADS 弹道（Viewkick=0, IdleSway=0, FAS=100%）",
		gk_max_shift > 0.20,
		"15m 最大弹道偏移=%.3fm" % gk_max_shift,
	)

	# -------------------------------------------------------------------------
	# 2. Visual Recoil strictly 0 ballistic leakage (0.0 vs 2.0 -> < 0.001m)
	# -------------------------------------------------------------------------
	profile.apply_dict(backup)
	profile.lab_rng_mode = GunplayProfile.LabRngMode.DETERMINISTIC_SEED
	profile.lab_seed = 1337
	profile.firing_aim_stability = 0.72
	profile.idle_sway_scale = 1.0

	profile.visual_recoil_scale = 0.0
	var vis0_pts: Array[Vector2] = _simulate_rig_burst(weapon_mgr, shoot_mgr, profile, 12, 1.0)
	var vis0_z: float = absf(weapon_mgr.gun_kick_node.visual_pos_spring.value.z)
	var vis0_cam_roll: float = absf(weapon_mgr.camera_recoil_holder.recoil_spring.value.z)

	profile.visual_recoil_scale = 2.0
	var vis2_pts: Array[Vector2] = _simulate_rig_burst(weapon_mgr, shoot_mgr, profile, 12, 1.0)
	var vis2_z: float = absf(weapon_mgr.gun_kick_node.visual_pos_spring.value.z)
	var vis2_cam_roll: float = absf(weapon_mgr.camera_recoil_holder.recoil_spring.value.z)

	var max_vis_err: float = _max_point_delta(vis0_pts, vis2_pts)
	var visual_actually_moved: bool = vis0_z < 0.0001 and vis0_cam_roll < 0.0001 and (vis2_z > 0.002 or vis2_cam_roll > 0.001)
	_check(
		"AC#2 Visual Recoil (0.0 vs 2.0) 零弹道渗漏（< 0.001m）且模型/镜头视觉有明显响应",
		max_vis_err < 0.001 and visual_actually_moved,
		"15m 最大弹着点误差=%.6fm | vis2_z=%.4fm | vis2_cam_roll=%.4frad" % [max_vis_err, vis2_z, vis2_cam_roll],
	)

	# -------------------------------------------------------------------------
	# 3. Hipfire ignores Gun Kick (sym.gg rule)
	# -------------------------------------------------------------------------
	profile.apply_dict(backup)
	profile.lab_rng_mode = GunplayProfile.LabRngMode.DETERMINISTIC_SEED
	profile.view_pitch_deg = 0.0
	profile.view_yaw_bias_deg = 0.0
	profile.view_yaw_random_deg = 0.0
	profile.idle_sway_scale = 0.0
	profile.firing_aim_stability = 1.0
	profile.pattern_spread_scale = 0.0
	profile.gun_kick_pitch_deg = 3.0
	profile.gun_kick_yaw_deg = 2.0

	var hip_pts: Array[Vector2] = _simulate_rig_burst(weapon_mgr, shoot_mgr, profile, 8, 0.0)
	var hip_max_shift: float = 0.0
	for i in range(1, hip_pts.size()):
		hip_max_shift = maxf(hip_max_shift, hip_pts[i].distance_to(hip_pts[0]))
	var gun_aim_was_active: bool = weapon_mgr.gun_kick_node.get_aim_offset_rad().length() > deg_to_rad(1.0)
	_check(
		"AC#3 腰射 (ads_alpha=0) 忽略 Gun Kick（对齐 sym.gg）",
		hip_max_shift < 0.0005 and gun_aim_was_active,
		"15m 腰射偏移=%.6fm | gun_aim=%.2f°" % [hip_max_shift, rad_to_deg(weapon_mgr.gun_kick_node.get_aim_offset_rad().length())],
	)

	# -------------------------------------------------------------------------
	# 4a. Aiming Idle Sway genuinely shifts ADS ray across frames
	# -------------------------------------------------------------------------
	profile.apply_dict(backup)
	profile.view_pitch_deg = 0.0
	profile.view_yaw_bias_deg = 0.0
	profile.view_yaw_random_deg = 0.0
	profile.gun_kick_pitch_deg = 0.0
	profile.gun_kick_yaw_deg = 0.0
	profile.firing_aim_stability = 1.0
	profile.pattern_spread_scale = 0.0
	weapon_mgr.auto_ads_override = 1
	weapon_mgr.ads_alpha = 1.0
	weapon_mgr.update_ads(0.016)
	weapon_mgr.sync_to_camera()

	# Sway OFF -> stable
	profile.idle_sway_scale = 0.0
	weapon_mgr.reset_burst_state()
	weapon_mgr.idle_sway_node._process(0.016)
	var d_nosway_a: Vector3 = shoot_mgr.get_aim_ray()["direction"]
	weapon_mgr.idle_sway_node._process(0.18)
	var d_nosway_b: Vector3 = shoot_mgr.get_aim_ray()["direction"]

	# Sway ON -> genuinely shifts ADS ray
	profile.idle_sway_scale = 1.5
	weapon_mgr.reset_burst_state()
	var d_sway_a: Vector3 = shoot_mgr.get_aim_ray()["direction"]
	weapon_mgr.idle_sway_node._process(0.22)
	var d_sway_b: Vector3 = shoot_mgr.get_aim_ray()["direction"]
	var sway_shift_m: float = d_sway_a.angle_to(d_sway_b) * TEST_DIST_M
	var nosway_shift_m: float = d_nosway_a.angle_to(d_nosway_b) * TEST_DIST_M
	_check(
		"AC#4a Aiming Idle Sway 真实影响 ADS 射线（不再被静态链剔除）",
		nosway_shift_m < 0.0005 and sway_shift_m > 0.005,
		"无晃动=%.5fm | 1.5x晃动=%.4fm" % [nosway_shift_m, sway_shift_m],
	)

	# -------------------------------------------------------------------------
	# 4b. Firing Aim Stability increases burst dispersion when lowered (100% -> 30%)
	# -------------------------------------------------------------------------
	profile.apply_dict(backup)
	profile.lab_rng_mode = GunplayProfile.LabRngMode.DETERMINISTIC_SEED
	profile.lab_seed = 1337
	profile.pattern_spread_scale = 0.0
	profile.idle_sway_scale = 0.0

	profile.firing_aim_stability = 1.0
	var fas100_pts: Array[Vector2] = _simulate_rig_burst(weapon_mgr, shoot_mgr, profile, 15, 1.0)
	profile.firing_aim_stability = 0.30
	var fas30_pts: Array[Vector2] = _simulate_rig_burst(weapon_mgr, shoot_mgr, profile, 15, 1.0)
	var fas_rms: float = _rms_point_delta(fas100_pts, fas30_pts)
	_check(
		"AC#4b Firing Aim Stability (100% -> 30%) 显著增大连射相对基准弹道偏差",
		fas_rms > 0.08,
		"15m RMS 偏差=%.4fm" % fas_rms,
	)

	# -------------------------------------------------------------------------
	# 5. Deterministic Seed 30-shot exact reproducibility (< 0.001m)
	# -------------------------------------------------------------------------
	profile.apply_dict(backup)
	profile.lab_rng_mode = GunplayProfile.LabRngMode.DETERMINISTIC_SEED
	profile.lab_seed = 1337
	profile.visual_recoil_scale = 1.0
	profile.idle_sway_scale = 1.0
	profile.firing_aim_stability = 0.78

	var det_a: Array[Vector2] = _simulate_rig_burst(weapon_mgr, shoot_mgr, profile, 30, 1.0)
	var det_b: Array[Vector2] = _simulate_rig_burst(weapon_mgr, shoot_mgr, profile, 30, 1.0)
	var det_max_err: float = _max_point_delta(det_a, det_b)
	_check(
		"AC#5 全 6 维开启下 DETERMINISTIC_SEED 30 发复位复现误差 < 0.001m",
		det_a.size() == 30 and det_b.size() == 30 and det_max_err < 0.001,
		"30 发最大逐发误差=%.6fm" % det_max_err,
	)

	# Restore clean state
	profile.apply_dict(backup)
	weapon_mgr.auto_ads_override = -1
	weapon_mgr.reset_burst_state()

	print("BALLISTICS INTEGRATION: %s (failures=%d)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	root.remove_child(inst)
	inst.free()
	quit(0 if _failures == 0 else 1)


## Steps the real scene rig (CameraRecoilHolder, WeaponManager, IdleSwayController,
## GunKickController, ShootManager) deterministically across `shot_count` shots at
## fixed `STEP_DT` substeps and projects each shot onto a virtual plane `TEST_DIST_M`
## meters in front of the initial baseline camera frame.
func _simulate_rig_burst(
	weapon_mgr: WeaponManager,
	shoot_mgr: ShootManager,
	profile: GunplayProfile,
	shot_count: int,
	ads_alpha: float,
) -> Array[Vector2]:
	weapon_mgr.auto_ads_override = 1 if ads_alpha >= 0.5 else 0
	weapon_mgr.ads_alpha = ads_alpha
	weapon_mgr.reset_burst_state()
	if weapon_mgr.gun_bob_node != null:
		weapon_mgr.gun_bob_node.position = Vector3.ZERO
		weapon_mgr.gun_bob_node.rotation = Vector3.ZERO
	weapon_mgr.update_ads(0.016)
	weapon_mgr.ads_alpha = ads_alpha
	weapon_mgr.sync_to_camera()

	var cam_holder: CameraRecoilHolder = weapon_mgr.camera_recoil_holder
	var base_cam_xform: Transform3D = cam_holder.get_ballistics_camera_transform(weapon_mgr.main_camera)
	var base_origin: Vector3 = base_cam_xform.origin
	var base_right: Vector3 = base_cam_xform.basis.x.normalized()
	var base_up: Vector3 = base_cam_xform.basis.y.normalized()
	var base_fwd: Vector3 = (-base_cam_xform.basis.z).normalized()

	var shot_interval: float = 60.0 / maxf(profile.fire_rate_rpm, 60.0)
	var impacts: Array[Vector2] = []

	for _i in range(shot_count):
		weapon_mgr.sync_to_camera()
		var ray: Dictionary = shoot_mgr.get_aim_ray()
		var shot_dir: Vector3 = shoot_mgr._apply_spread_to_direction(ray["direction"])
		var local_x: float = shot_dir.dot(base_right)
		var local_y: float = shot_dir.dot(base_up)
		var local_z: float = maxf(shot_dir.dot(base_fwd), 0.001)
		var t_hit: float = TEST_DIST_M / local_z
		var hit_rel: Vector3 = (ray["origin"] - base_origin) + shot_dir * t_hit
		impacts.append(Vector2(hit_rel.dot(base_right), hit_rel.dot(base_up)))

		weapon_mgr.apply_shot_recoil()

		var remaining: float = shot_interval
		while remaining > 0.00001:
			var dt: float = minf(remaining, STEP_DT)
			remaining -= dt
			cam_holder._process(dt)
			weapon_mgr.sync_to_camera()
			weapon_mgr.idle_sway_node._process(dt)
			weapon_mgr.gun_kick_node.step_simulation(dt, profile)

	return impacts


func _max_point_delta(a: Array[Vector2], b: Array[Vector2]) -> float:
	var n: int = mini(a.size(), b.size())
	var m: float = 0.0
	for i in range(n):
		m = maxf(m, a[i].distance_to(b[i]))
	return m


func _rms_point_delta(a: Array[Vector2], b: Array[Vector2]) -> float:
	var n: int = mini(a.size(), b.size())
	if n == 0:
		return 0.0
	var sq_sum: float = 0.0
	for i in range(n):
		var d: float = a[i].distance_to(b[i])
		sq_sum += d * d
	return sqrt(sq_sum / float(n))
