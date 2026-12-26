class_name LiveRecoilTester
extends Node

## Orchestrates REAL in-world live-fire single-burst recoil tests:
## aligns player & camera to a dedicated target board at exact distance_m, resets burst state
## (Viewkick, GunKick, pattern tracker, GunBob, fire cooldown, AND IdleSway deterministic phase),
## fires real shots via ShootManager (with real recoil, gun kick, FAS jitter, muzzle flash, audio,
## and 3D decals), records every physical impact on the target plane, and emits results compatible
## with RecoilCompareCanvas.

enum TestState {
	IDLE,
	ALIGNING_ADS,
	FIRING,
	RECOVERING,
}

signal test_started(total_shots: int, distance_m: float, is_ads: bool)
signal shot_progress(fired_shots: int, total_shots: int)
signal test_completed(result: Dictionary)
signal test_aborted

const RANGE_TEST_SPAWN_XZ: Vector2 = Vector2(-1.0, -30.0)
const MAX_ALIGN_SECONDS: float = 0.55

var recovery_observe_seconds: float = 0.45

var _state: TestState = TestState.IDLE
var _weapon_manager: WeaponManager = null
var _shoot_manager: ShootManager = null
var _camera_holder: CameraHolder = null
var _range_manager: RangeManager = null

var _target_shot_count: int = 30
var _distance_m: float = 15.0
var _target_ads_alpha: float = 1.0
var _simulate_move_bob: bool = false
var _run_label: String = ""
var _state_timer: float = 0.0

var _aim_origin: Vector3 = Vector3.ZERO
var _aim_forward: Vector3 = Vector3.FORWARD
var _aim_right: Vector3 = Vector3.RIGHT
var _aim_up: Vector3 = Vector3.UP
var _target_center: Vector3 = Vector3.ZERO
var _recorded_impacts: Array[Vector2] = []


func configure(
	weapon_manager: WeaponManager,
	shoot_manager: ShootManager,
	camera_holder: CameraHolder,
	range_manager: RangeManager,
) -> void:
	_weapon_manager = weapon_manager
	_shoot_manager = shoot_manager
	_camera_holder = camera_holder
	_range_manager = range_manager


func is_running() -> bool:
	return _state != TestState.IDLE


func get_state() -> TestState:
	return _state


func get_progress_text() -> String:
	var stance: String = RecoilLabL10n.pick("ADS", "开镜") if _target_ads_alpha >= 0.5 else RecoilLabL10n.pick("Hip", "腰射")
	match _state:
		TestState.ALIGNING_ADS:
			return RecoilLabL10n.pick("[Live Fire] Aligning %.0fm target (%s)...", "[真实打靶] 正在对准 %.0fm 靶心 (%s)...") % [_distance_m, stance]
		TestState.FIRING:
			return RecoilLabL10n.pick("[Live Fire] %d / %d rds · %.0fm · %s   [Esc] Abort", "[真实打靶] %d / %d 发 · %.0fm · %s   [Esc] 中止") % [_recorded_impacts.size(), _target_shot_count, _distance_m, stance]
		TestState.RECOVERING:
			return RecoilLabL10n.pick("[Live Fire] %d / %d done · Settling...", "[真实打靶] %d / %d 发完成 · 观察回正中...") % [_recorded_impacts.size(), _target_shot_count]
		_:
			return ""


func start_test(
	shot_count: int,
	distance_m: float,
	ads_alpha: float,
	run_label: String,
	clear_decals_first: bool = false,
	range_manager_override: RangeManager = null,
	simulate_move_bob: bool = false,
) -> bool:
	if range_manager_override != null:
		_range_manager = range_manager_override
	if _weapon_manager == null or _shoot_manager == null or _camera_holder == null:
		return false
	if _weapon_manager.current_weapon == null or _weapon_manager.current_weapon.resources == null:
		return false
	if _state != TestState.IDLE:
		abort_test()

	_target_shot_count = clampi(shot_count, 1, 60)
	_distance_m = clampf(distance_m, 5.0, 54.0)
	_target_ads_alpha = 1.0 if ads_alpha >= 0.5 else 0.0
	_simulate_move_bob = simulate_move_bob
	_run_label = run_label
	_recorded_impacts.clear()
	_state_timer = 0.0

	# Move player to clean centerline firing position if RangeManager is active, and zero motion.
	var play_char: PlayerCharacter = _camera_holder.play_char
	if play_char != null:
		play_char.velocity = Vector3.ZERO
		if _range_manager != null:
			play_char.global_position = Vector3(RANGE_TEST_SPAWN_XZ.x, play_char.global_position.y, RANGE_TEST_SPAWN_XZ.y)

	# Lock mouse look and aim dead-level straight downrange (-Z).
	_camera_holder.look_input_locked = true
	_camera_holder.global_rotation = Vector3.ZERO
	if _camera_holder.mouse_pitch_pivot != null:
		_camera_holder.mouse_pitch_pivot.rotation = Vector3.ZERO

	# Reset weapon recoil/kick/IdleSway phase/ammo so burst #0 starts cleanly.
	_weapon_manager.reset_burst_state()
	if _weapon_manager.gun_bob_node != null:
		_weapon_manager.gun_bob_node.reset()
	_weapon_manager.instant_refill_ammo()
	if clear_decals_first:
		_weapon_manager.clear_all_decals()
	_weapon_manager.sync_to_camera()

	_update_aim_frame_and_board()

	# Engage automated ADS & lock manual inputs.
	_weapon_manager.auto_test_lock_manual_input = true
	_weapon_manager.auto_ads_override = 1 if _target_ads_alpha >= 0.5 else 0
	_weapon_manager.auto_fire_override = false

	if !_shoot_manager.shot_fired_hit.is_connected(_on_shot_fired_hit):
		_shoot_manager.shot_fired_hit.connect(_on_shot_fired_hit)

	_state = TestState.ALIGNING_ADS
	test_started.emit(_target_shot_count, _distance_m, _target_ads_alpha >= 0.5)
	return true


func abort_test() -> void:
	if _state == TestState.IDLE:
		return
	_release_controls()
	_state = TestState.IDLE
	test_aborted.emit()


func _process(delta: float) -> void:
	if _state == TestState.IDLE:
		return

	# Keep player stationary while live test runs.
	if _camera_holder != null and _camera_holder.play_char != null:
		_camera_holder.play_char.velocity.x = 0.0
		_camera_holder.play_char.velocity.z = 0.0

	_state_timer += delta

	match _state:
		TestState.ALIGNING_ADS:
			var ads_ready: bool = absf(_weapon_manager.ads_alpha - _target_ads_alpha) <= 0.015
			var gun_ready: bool = !_weapon_manager.current_weapon.resources.is_shooting
			if (ads_ready and gun_ready) or _state_timer >= MAX_ALIGN_SECONDS:
				_begin_firing()
		TestState.FIRING:
			# Safety guard in case firing stalls unexpectedly
			var profile: GunplayProfile = _weapon_manager.get_active_gunplay_profile()
			var rpm: float = profile.fire_rate_rpm if (profile != null and profile.fire_rate_rpm > 0.0) else 600.0
			var max_duration: float = (60.0 / rpm) * float(_target_shot_count) + 3.0
			if _state_timer >= max_duration:
				_finish_firing_phase()
		TestState.RECOVERING:
			if _state_timer >= recovery_observe_seconds:
				_complete_current_burst()


func _update_aim_frame_and_board() -> void:
	var cam: Camera3D = _weapon_manager.main_camera
	_aim_origin = cam.global_position
	_aim_forward = Vector3.FORWARD
	_aim_right = Vector3.RIGHT
	_aim_up = Vector3.UP
	_target_center = _aim_origin + _aim_forward * _distance_m
	if _range_manager != null and is_instance_valid(_range_manager):
		_range_manager.prepare_live_test_target(_aim_origin, _aim_forward, _distance_m)


func _begin_firing() -> void:
	_recorded_impacts.clear()
	_camera_holder.global_rotation = Vector3.ZERO
	if _camera_holder.mouse_pitch_pivot != null:
		_camera_holder.mouse_pitch_pivot.rotation = Vector3.ZERO
	_weapon_manager.ads_alpha = _target_ads_alpha
	_weapon_manager.update_ads(0.0)
	if _weapon_manager.gun_bob_node != null:
		_weapon_manager.gun_bob_node.reset()
		_weapon_manager.gun_bob_node.simulated_move_speed = 4.0 if _simulate_move_bob else 0.0
	if _camera_holder != null:
		_camera_holder.reset_view_bob()
		_camera_holder.simulated_bob_speed = 4.0 if _simulate_move_bob else 0.0
	_weapon_manager.reset_burst_state()
	_weapon_manager.instant_refill_ammo()
	_weapon_manager.sync_to_camera()
	_update_aim_frame_and_board()

	_state = TestState.FIRING
	_state_timer = 0.0
	_weapon_manager.auto_fire_override = true
	shot_progress.emit(0, _target_shot_count)


func _on_shot_fired_hit(world_point: Vector3, ray_origin: Vector3, shot_dir: Vector3, did_hit: bool) -> void:
	if _state != TestState.FIRING:
		return

	# Project physical hit onto the virtual target plane at distance_m (using exact ray-plane
	# intersection fallback if extreme climb carried the bullet past the board's upper edge).
	var plane_point: Vector3 = world_point
	var denom: float = shot_dir.dot(_aim_forward)
	if !did_hit or absf((world_point - _target_center).dot(_aim_forward)) > 0.25:
		if denom > 0.001:
			var t_hit: float = (_target_center - ray_origin).dot(_aim_forward) / denom
			plane_point = ray_origin + shot_dir * t_hit

	var rel: Vector3 = plane_point - _target_center
	_recorded_impacts.append(Vector2(rel.dot(_aim_right), rel.dot(_aim_up)))
	shot_progress.emit(_recorded_impacts.size(), _target_shot_count)

	if _recorded_impacts.size() >= _target_shot_count:
		_finish_firing_phase()
	elif _weapon_manager.current_weapon != null and _weapon_manager.current_weapon.resources != null:
		if _weapon_manager.current_weapon.resources.total_ammo_in_mag <= 1:
			_weapon_manager.instant_refill_ammo()


func _finish_firing_phase() -> void:
	if _weapon_manager != null:
		_weapon_manager.auto_fire_override = false
	_state = TestState.RECOVERING
	_state_timer = 0.0


func _build_burst_result(burst_label: String) -> Dictionary:
	var profile: GunplayProfile = _weapon_manager.get_active_gunplay_profile()
	var deterministic: bool = profile != null and profile.is_deterministic_seed()
	var aim_mode: ShootManager.AimRayMode = (
		_shoot_manager.aim_ray_mode
		if _shoot_manager != null
		else ShootManager.AimRayMode.TRUE_OPTIC_MUZZLE
	)
	var impacts_copy: Array[Vector2] = _recorded_impacts.duplicate()
	var stats: Dictionary = RecoilTargetSimulator.compute_stats(impacts_copy)
	var summary: String = RecoilTargetSimulator.format_profile_summary(profile) if profile != null else ""

	return {
		"impacts": impacts_copy,
		"shot_count": impacts_copy.size(),
		"distance_m": _distance_m,
		"ads_alpha": _target_ads_alpha,
		"recoil_mode_label": RecoilLabL10n.pick("Seeded", "确定性种子") if deterministic else "Live RNG",
		"aim_mode_label": RecoilLabL10n.pick("True Optic", "真实瞄具") if aim_mode == ShootManager.AimRayMode.TRUE_OPTIC_MUZZLE else RecoilLabL10n.pick("Screen Center", "屏幕中心"),
		"source_label": RecoilLabL10n.pick("Live", "真实"),
		"label": burst_label,
		"timestamp": Time.get_time_string_from_system(),
		"stats": stats,
		"summary": summary,
		"move_bob": _simulate_move_bob,
	}


func _complete_current_burst() -> void:
	var burst_result: Dictionary = _build_burst_result(_run_label)
	_release_controls()
	_state = TestState.IDLE
	test_completed.emit(burst_result)


func _release_controls() -> void:
	if _shoot_manager != null:
		if _shoot_manager.shot_fired_hit.is_connected(_on_shot_fired_hit):
			_shoot_manager.shot_fired_hit.disconnect(_on_shot_fired_hit)
		_shoot_manager.reset_fire_cooldown()
	if _weapon_manager != null:
		if _weapon_manager.gun_bob_node != null:
			_weapon_manager.gun_bob_node.simulated_move_speed = 0.0
		_weapon_manager.auto_fire_override = false
		_weapon_manager.auto_ads_override = -1
		_weapon_manager.auto_test_lock_manual_input = false
	if _camera_holder != null:
		_camera_holder.simulated_bob_speed = 0.0
		_camera_holder.reset_view_bob()
		_camera_holder.look_input_locked = false
