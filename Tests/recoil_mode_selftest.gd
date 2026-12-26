extends SceneTree

## Headless unit regression test for Phase 1 COD / sym.gg Recoil Lab physics core:
## - LabRngMode (DETERMINISTIC_SEED / LIVE_RNG) & lab_seed
## - IRM / SRM burst multipliers
## - Orthogonal Viewkick, Ballistic Gun Kick (Pitch/Yaw + centering), Firing Aim Stability,
##   Aiming Idle Sway + Idle Jitter, and 0-ballistics Visual Recoil
## Run with:
##   godot --headless --path . --script res://Tests/recoil_mode_selftest.gd
## Exit code 0 == all checks passed.

const PROFILE_PATH: String = "res://Resources/Gunplay/ar_cod_default_profile.tres"

var _failures: int = 0


func _init() -> void:
	_check("默认 profile 为 DETERMINISTIC_SEED、lab_seed==1337 且挂载 30 发 pattern", _default_mode_is_deterministic())
	_check(".tres pattern 与内置表逐发一致", _pattern_resource_matches_default())
	_check("内置 pattern 表结构正确", _pattern_table())
	_check("固定弹道形状合理（抬升 + 双向横摆）", _pattern_shape_reasonable())
	_check("pattern 尾部循环确定", _pattern_loop())
	_check("tracker 连发序列可复现", _tracker_repeatable())
	_check("tracker 停火后重置到首发", _tracker_reset())
	_check("profile Phase 1 参数字典往返", _profile_roundtrip())
	_check("Phase 1 核心维度默认值正确", _phase1_defaults())
	_check("IRM / SRM 连射阶段倍率优先级正确", _irm_srm_multipliers())
	_check("确定性 jitter 按 lab_seed 可复现且逐发不同", _jitter_reproducible())
	_check("CameraRecoilHolder 确定性 Viewkick 与 Visual Recoil 仅缩放 Roll", _view_kick_deterministic_and_visual_roll_only())
	_check("GunKickController 弹道 Pitch/Yaw 累积回正且与 Visual Recoil 严格解耦", _gun_kick_ballistic_vs_visual_decoupled())
	_check("Firing Aim Stability: 100% 归零、低稳定性显著放大偏离", _firing_aim_stability_effect())
	_check("IdleSwayController 确定性 reset_phase 复现且支持高频 Idle Jitter", _idle_sway_reset_and_jitter())
	_check("LIVE_RNG 模式保留真实随机离散", _live_rng_mode_varies())
	_check("ShootManager.compose_static_chain 纯工具链正确", _static_chain_neutralizes())
	_check("GunplayProfile 6 维独立外围倍率层默认 1.0 且严格按 基础值×倍率 生效", _outer_multipliers_layer())
	print("RECOIL SELFTEST: %s (failures=%d)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _check(label: String, ok: bool) -> void:
	if ok:
		print("[OK]   %s" % label)
	else:
		print("[FAIL] %s" % label)
		_failures += 1


func _load_profile() -> GunplayProfile:
	return ResourceLoader.load(PROFILE_PATH) as GunplayProfile


func _default_mode_is_deterministic() -> bool:
	var profile: GunplayProfile = _load_profile()
	if profile == null or profile.fixed_recoil_pattern == null:
		return false
	return (
		profile.lab_rng_mode == GunplayProfile.LabRngMode.DETERMINISTIC_SEED
		and profile.is_deterministic_seed()
		and profile.is_fixed_pattern()
		and profile.lab_seed == 1337
		and profile.fixed_recoil_pattern.steps.size() == 30
	)


func _pattern_resource_matches_default() -> bool:
	var profile: GunplayProfile = _load_profile()
	if profile == null or profile.fixed_recoil_pattern == null:
		return false
	var loaded: RecoilPattern = profile.fixed_recoil_pattern
	var builtin: RecoilPattern = RecoilPattern.new()
	if loaded.get_length() != builtin.get_length() or loaded.loop_start_index != builtin.loop_start_index:
		return false
	for i in range(builtin.get_length()):
		if loaded.steps[i] != builtin.steps[i]:
			return false
	return true


func _pattern_table() -> bool:
	var pattern: RecoilPattern = RecoilPattern.new()
	if pattern.get_length() != 30 or pattern.get_step(0) != Vector2(1.0, 0.0):
		return false
	return is_equal_approx(pattern.get_step(29).x, 0.09) and is_equal_approx(pattern.get_step(14).y, -1.0)


func _pattern_shape_reasonable() -> bool:
	var profile: GunplayProfile = _load_profile()
	if profile == null or profile.fixed_recoil_pattern == null:
		return false
	var pattern: RecoilPattern = profile.fixed_recoil_pattern
	var total_pitch: float = 0.0
	var min_yaw: float = 0.0
	var max_yaw: float = 0.0
	for i in range(30):
		var step: Vector2 = pattern.get_step(i)
		total_pitch += profile.view_pitch_deg * step.x * profile.pattern_pitch_scale
		var yaw: float = profile.view_yaw_bias_deg + profile.view_yaw_random_deg * step.y * profile.pattern_yaw_scale
		min_yaw = minf(min_yaw, yaw)
		max_yaw = maxf(max_yaw, yaw)
	print("PATTERN PREVIEW: 30 发累积抬升 %.2f deg | 单发水平 %.2f ~ %.2f deg" % [total_pitch, min_yaw, max_yaw])
	return total_pitch > 8.0 and total_pitch < 24.0 and min_yaw < -0.2 and max_yaw > 0.3


func _pattern_loop() -> bool:
	var pattern: RecoilPattern = RecoilPattern.new()
	return (
		pattern.get_step(30) == pattern.get_step(18)
		and pattern.get_step(42) == pattern.get_step(18)
		and pattern.get_step(35) == pattern.get_step(23)
	)


func _tracker_repeatable() -> bool:
	var pattern: RecoilPattern = RecoilPattern.new()
	var a: RecoilPatternTracker = RecoilPatternTracker.new()
	var b: RecoilPatternTracker = RecoilPatternTracker.new()
	a.configure(pattern, 0.35)
	b.configure(pattern, 0.35)
	for _i in range(45):
		if a.advance() != b.advance():
			return false
	return true


func _tracker_reset() -> bool:
	var tracker: RecoilPatternTracker = RecoilPatternTracker.new()
	tracker.configure(null, 0.35)
	for _i in range(7):
		tracker.advance()
	if tracker.shot_index != 7:
		return false
	tracker.update(0.40)
	return tracker.shot_index == 0


func _profile_roundtrip() -> bool:
	var source: GunplayProfile = GunplayProfile.new()
	source.lab_rng_mode = GunplayProfile.LabRngMode.LIVE_RNG
	source.lab_seed = 4242
	source.gun_kick_pitch_deg = 2.35
	source.gun_kick_yaw_deg = 1.45
	source.firing_aim_stability = 0.55
	source.visual_recoil_scale = 1.85
	source.irm_shots = 3
	source.irm_view_mult = 1.4
	source.srm_start_shot = 10
	source.srm_gun_mult = 0.75
	var data: Dictionary = source.to_dict()
	if (
		!data.has("lab_rng_mode")
		or !data.has("lab_seed")
		or !data.has("gun_kick_pitch_deg")
		or !data.has("firing_aim_stability")
		or !data.has("visual_recoil_scale")
		or data.has("pattern_ballistics_decoupled")
		or data.has("pattern_visual_jitter")
	):
		return false
	var target: GunplayProfile = GunplayProfile.new()
	target.apply_dict(data)
	return (
		target.lab_rng_mode == GunplayProfile.LabRngMode.LIVE_RNG
		and target.lab_seed == 4242
		and is_equal_approx(target.gun_kick_pitch_deg, 2.35)
		and is_equal_approx(target.gun_kick_yaw_deg, 1.45)
		and is_equal_approx(target.firing_aim_stability, 0.55)
		and is_equal_approx(target.visual_recoil_scale, 1.85)
		and target.irm_shots == 3
		and is_equal_approx(target.irm_view_mult, 1.4)
		and target.srm_start_shot == 10
		and is_equal_approx(target.srm_gun_mult, 0.75)
	)


func _phase1_defaults() -> bool:
	var profile: GunplayProfile = _load_profile()
	if profile == null:
		return false
	return (
		is_equal_approx(profile.gun_centering_delay, 0.04)
		and is_equal_approx(profile.gun_centering_speed, 11.0)
		and is_equal_approx(profile.gun_max_yaw_deg, 5.5)
		and is_equal_approx(profile.firing_aim_stability, 0.82)
		and is_equal_approx(profile.firing_aim_max_dev_deg, 0.85)
		and is_equal_approx(profile.visual_recoil_scale, 1.0)
		and profile.irm_shots == 4
		and profile.srm_start_shot == 8
		and is_equal_approx(profile.idle_jitter_amplitude_deg, 0.08)
	)


func _irm_srm_multipliers() -> bool:
	var p: GunplayProfile = GunplayProfile.new()
	p.irm_shots = 4
	p.irm_view_mult = 1.5
	p.irm_gun_mult = 1.35
	p.srm_start_shot = 8
	p.srm_view_mult = 0.7
	p.srm_gun_mult = 0.8
	var ok_std: bool = (
		is_equal_approx(p.get_burst_view_multiplier(0), 1.5)
		and is_equal_approx(p.get_burst_view_multiplier(3), 1.5)
		and is_equal_approx(p.get_burst_view_multiplier(4), 1.0)
		and is_equal_approx(p.get_burst_view_multiplier(7), 1.0)
		and is_equal_approx(p.get_burst_view_multiplier(8), 0.7)
		and is_equal_approx(p.get_burst_gun_multiplier(2), 1.35)
		and is_equal_approx(p.get_burst_gun_multiplier(5), 1.0)
		and is_equal_approx(p.get_burst_gun_multiplier(12), 0.8)
	)
	# IRM takes priority if irm_shots overlaps srm_start_shot.
	p.srm_start_shot = 2
	var ok_prio: bool = is_equal_approx(p.get_burst_view_multiplier(2), 1.5) and is_equal_approx(p.get_burst_gun_multiplier(3), 1.35)
	return ok_std and ok_prio


func _jitter_reproducible() -> bool:
	var a: float = DeterministicJitter.symmetric(7, 2, 1337)
	var b: float = DeterministicJitter.symmetric(7, 2, 1337)
	var c: float = DeterministicJitter.symmetric(7, 2, 9999)
	if a != b or a == c or a < -1.0 or a >= 1.0:
		return false
	var seen: Dictionary = {}
	for i in range(30):
		seen[DeterministicJitter.symmetric(i, 5, 1337)] = true
	return seen.size() >= 28


func _view_kick_deterministic_and_visual_roll_only() -> bool:
	var profile: GunplayProfile = _load_profile().duplicate() as GunplayProfile
	var holder: CameraRecoilHolder = CameraRecoilHolder.new()

	profile.visual_recoil_scale = 0.0
	holder.apply_view_kick(profile, 1.0, Vector2(0.80, 0.45), true, 7)
	var t0: Vector3 = holder.recoil_target
	var v0: Vector3 = holder.recoil_spring.velocity

	holder.reset_recoil()
	profile.visual_recoil_scale = 2.0
	holder.apply_view_kick(profile, 1.0, Vector2(0.80, 0.45), true, 7)
	var t2: Vector3 = holder.recoil_target
	var v2: Vector3 = holder.recoil_spring.velocity

	var pitch_yaw_same: bool = (
		is_equal_approx(t0.x, t2.x)
		and is_equal_approx(t0.y, t2.y)
		and is_equal_approx(v0.x, v2.x)
		and is_equal_approx(v0.y, v2.y)
	)
	var roll_scaled: bool = is_zero_approx(t0.z) and absf(t2.z) > 0.001

	# Orthogonal mute: zeroing vertical recoil removes vertical viewkick completely.
	holder.reset_recoil()
	profile.view_pitch_deg = 0.0
	profile.view_yaw_bias_deg = 0.0
	profile.view_yaw_random_deg = 0.0
	holder.apply_view_kick(profile, 1.0, Vector2(1.0, 0.5), true, 3)
	var zero_ballistic: bool = is_zero_approx(holder.recoil_target.x) and is_zero_approx(holder.recoil_target.y)

	holder.free()
	return pitch_yaw_same and roll_scaled and zero_ballistic


func _gun_kick_ballistic_vs_visual_decoupled() -> bool:
	var profile: GunplayProfile = _load_profile().duplicate() as GunplayProfile
	var kick: GunKickController = GunKickController.new()

	# Visual scale 0.0 burst
	profile.visual_recoil_scale = 0.0
	for i in range(6):
		kick.apply_kick(profile, 1.0, Vector2(0.9, 0.3), true, i)
		kick.step_simulation(0.083, profile)
	var aim_xform_0: Transform3D = kick.get_aim_only_transform()
	var aim_target_0: Vector2 = kick.gun_aim_target
	var vis_pos_0: Vector3 = kick.visual_pos_spring.value
	var vis_roll_0: float = kick.visual_roll_spring.value.z

	# Visual scale 2.0 identical burst
	kick.reset()
	profile.visual_recoil_scale = 2.0
	for i in range(6):
		kick.apply_kick(profile, 1.0, Vector2(0.9, 0.3), true, i)
		kick.step_simulation(0.083, profile)
	var aim_xform_2: Transform3D = kick.get_aim_only_transform()
	var aim_target_2: Vector2 = kick.gun_aim_target
	var vis_pos_2: Vector3 = kick.visual_pos_spring.value
	var vis_roll_2: float = kick.visual_roll_spring.value.z

	# Verify centering decays gun_aim_target smoothly back toward zero after firing stops.
	var before_center: float = kick.gun_aim_target.length()
	for _s in range(30):
		kick.step_simulation(0.02, profile)
	var after_center: float = kick.gun_aim_target.length()

	kick.free()
	var aim_identical: bool = aim_xform_0.is_equal_approx(aim_xform_2) and aim_target_0.is_equal_approx(aim_target_2)
	var aim_nonzero: bool = aim_target_0.length() > deg_to_rad(1.0)
	var vis_scales_cleanly: bool = vis_pos_0.is_zero_approx() and is_zero_approx(vis_roll_0) and (vis_pos_2.length() > 0.002 or absf(vis_roll_2) > 0.002)
	var centers_back: bool = after_center < before_center * 0.15
	return aim_identical and aim_nonzero and vis_scales_cleanly and centers_back


func _firing_aim_stability_effect() -> bool:
	var profile: GunplayProfile = _load_profile().duplicate() as GunplayProfile
	profile.gun_kick_pitch_deg = 0.0
	profile.gun_kick_yaw_deg = 0.0
	profile.visual_recoil_scale = 0.0

	var kick: GunKickController = GunKickController.new()
	profile.firing_aim_stability = 1.0
	for i in range(8):
		kick.apply_kick(profile, 1.0, Vector2.ZERO, true, i)
	var zero_at_100: bool = is_zero_approx(profile.get_firing_aim_deviation_deg()) and kick.aim_spring.value.is_zero_approx()

	kick.reset()
	profile.firing_aim_stability = 0.30
	var max_dev: float = 0.0
	for i in range(8):
		kick.apply_kick(profile, 1.0, Vector2.ZERO, true, i)
		kick.step_simulation(0.02, profile)
		max_dev = maxf(max_dev, Vector2(kick.aim_spring.value.x, kick.aim_spring.value.y).length())
	kick.free()
	return zero_at_100 and profile.get_firing_aim_deviation_deg() > 0.5 and max_dev > deg_to_rad(0.25)


func _idle_sway_reset_and_jitter() -> bool:
	var profile: GunplayProfile = _load_profile().duplicate() as GunplayProfile
	var sway: IdleSwayController = IdleSwayController.new()

	# At t == 0.0 (initial steady Shot 1 POA), IdleSway must be strictly zero.
	sway.reset_phase(1337, true)
	sway._apply_sway_pose(profile, 1.0)
	var r_zero: Vector3 = sway.rotation
	sway._time += 0.25
	sway._apply_sway_pose(profile, 1.0)
	var r_after_1: Vector3 = sway.rotation

	sway.reset_phase(1337, true)
	sway._time += 0.25
	sway._apply_sway_pose(profile, 1.0)
	var r_after_2: Vector3 = sway.rotation

	# Verify idle jitter contributes measurably once sway ramps in (t > 0).
	profile.idle_jitter_amplitude_deg = 0.0
	sway._apply_sway_pose(profile, 1.0)
	var r_no_jitter: Vector3 = sway.rotation
	profile.idle_jitter_amplitude_deg = 0.35
	sway._apply_sway_pose(profile, 1.0)
	var r_with_jitter: Vector3 = sway.rotation

	sway.free()
	return (
		r_zero.is_zero_approx()
		and r_after_1.is_equal_approx(r_after_2)
		and !r_zero.is_equal_approx(r_after_1)
		and !r_no_jitter.is_equal_approx(r_with_jitter)
	)


func _live_rng_mode_varies() -> bool:
	var profile: GunplayProfile = _load_profile().duplicate() as GunplayProfile
	var holder: CameraRecoilHolder = CameraRecoilHolder.new()
	var seen: Dictionary = {}
	for i in range(16):
		holder.reset_recoil()
		holder.apply_view_kick(profile, 0.0, Vector2.ZERO, false, i)
		seen[holder.recoil_target] = true
	var varies: bool = seen.size() > 1
	holder.free()
	return varies


func _static_chain_neutralizes() -> bool:
	var root_n: Node3D = Node3D.new()
	var sway: Node3D = Node3D.new()
	var bob: Node3D = Node3D.new()
	var sight: Node3D = Node3D.new()
	root_n.add_child(sway)
	sway.add_child(bob)
	bob.add_child(sight)
	sway.position = Vector3(0.05, 0.02, 0.0)
	bob.rotation = Vector3(0.0, 0.15, 0.04)
	sight.position = Vector3(0.0, 0.0, -0.2)

	var empty: Array[Node3D] = []
	var full: Transform3D = ShootManager.compose_static_chain(sight, root_n, empty)
	var neutral: Array[Node3D] = [sway, bob]
	var static_chain: Transform3D = ShootManager.compose_static_chain(sight, root_n, neutral)
	var expected: Vector3 = sight.transform.origin
	var ok: bool = full.origin != expected and static_chain.origin == expected
	root_n.free()
	return ok


func _outer_multipliers_layer() -> bool:
	var profile: GunplayProfile = _load_profile().duplicate() as GunplayProfile
	if !profile.has_default_outer_multipliers():
		return false
	var base_v: float = profile.view_pitch_deg
	var base_gk: float = profile.gun_kick_pitch_deg
	var base_fas_dev: float = profile.get_firing_aim_deviation_deg()
	var base_sway: float = profile.idle_sway_scale
	var base_vis: float = profile.visual_recoil_scale

	profile.outer_vertical_mult = 1.5
	profile.outer_horizontal_mult = 0.8
	profile.outer_gun_kick_vertical_mult = 0.0
	profile.outer_gun_kick_horizontal_mult = 1.25
	profile.outer_fas_mult = 2.0
	profile.outer_idle_sway_mult = 0.5
	profile.outer_bob_mult = 0.6
	profile.outer_visual_mult = 1.8

	var base_bias: float = profile.view_yaw_bias_deg
	var base_bounce: float = profile.view_yaw_random_deg
	var base_gk_y: float = profile.gun_kick_yaw_deg
	var scaled_ok: bool = (
		is_equal_approx(profile.get_effective_view_pitch_deg(), base_v * 1.5)
		and is_equal_approx(profile.get_effective_view_yaw_random_deg(), base_bounce * 0.8)
		and is_equal_approx(profile.get_effective_view_yaw_bias_deg(), base_bias * 0.8)
		and is_zero_approx(profile.get_effective_gun_kick_pitch_deg())
		and is_equal_approx(profile.get_effective_gun_kick_yaw_deg(), base_gk_y * 1.25)
		and is_equal_approx(profile.get_firing_aim_deviation_deg(), base_fas_dev * 2.0)
		and is_equal_approx(profile.get_effective_idle_sway_scale(), base_sway * 0.5)
		and is_equal_approx(profile.get_effective_gun_bob_scale(), profile.gun_bob_scale * 0.6)
		and is_equal_approx(profile.get_effective_view_bob_scale(), profile.view_bob_scale * 0.6)
		and is_equal_approx(profile.get_effective_visual_recoil_scale(), base_vis * 1.8)
		and is_equal_approx(profile.view_pitch_deg, base_v)
		and is_equal_approx(profile.gun_kick_pitch_deg, base_gk)
	)
	profile.reset_outer_multipliers()
	return scaled_ok and profile.has_default_outer_multipliers()
