extends SceneTree

## Headless regression test for the FIXED_PATTERN (default) / RANDOM recoil modes.
## Run with:
##   Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://Tests/recoil_mode_selftest.gd
## Exit code 0 == all checks passed.

const PROFILE_PATH: String = "res://Resources/Gunplay/ar_cod_default_profile.tres"

var _failures: int = 0


func _init() -> void:
	_check("默认 profile 为固定弹道且挂载 30 发 pattern", _default_mode_is_fixed())
	_check(".tres pattern 与内置表逐发一致", _pattern_resource_matches_default())
	_check("内置 pattern 表结构正确", _pattern_table())
	_check("固定弹道形状合理（抬升 + 双向横摆）", _pattern_shape_reasonable())
	_check("pattern 尾部循环确定", _pattern_loop())
	_check("tracker 连发序列可复现", _tracker_repeatable())
	_check("tracker 停火后重置到首发", _tracker_reset())
	_check("profile 参数字典往返", _profile_roundtrip())
	_check("完整 gun play 参数默认值", _full_gunplay_defaults())
	_check("确定性 jitter 可复现且逐发不同", _jitter_reproducible())
	_check("固定模式 View Kick 确定性", _view_kick_deterministic())
	_check("固定模式 Gun Kick 确定性", _gun_kick_deterministic())
	_check("固定模式逐发抖动与随机模式同样丰富", _fixed_visual_rich())
	_check("shot_index 锁步：同发一致、异发不同", _shot_index_lockstep())
	_check("弹道静态链排除待机/移动晃动", _static_chain_neutralizes())
	_check("随机模式仍保留随机抖动", _random_mode_varies())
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


func _default_mode_is_fixed() -> bool:
	var profile: GunplayProfile = _load_profile()
	if profile == null or profile.fixed_recoil_pattern == null:
		return false
	return profile.is_fixed_pattern() and profile.fixed_recoil_pattern.steps.size() == 30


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
	source.recoil_mode = GunplayProfile.RecoilMode.RANDOM
	source.pattern_pitch_scale = 1.35
	source.pattern_visual_jitter = 1.4
	var data: Dictionary = source.to_dict()
	if !data.has("recoil_mode") or !data.has("pattern_pitch_scale") or !data.has("pattern_visual_jitter"):
		return false
	var target: GunplayProfile = GunplayProfile.new()
	target.apply_dict(data)
	return (
		target.recoil_mode == GunplayProfile.RecoilMode.RANDOM
		and is_equal_approx(target.pattern_pitch_scale, 1.35)
		and is_equal_approx(target.pattern_visual_jitter, 1.4)
	)


func _view_kick_deterministic() -> bool:
	var profile: GunplayProfile = _load_profile()
	if profile == null:
		return false
	var holder: CameraRecoilHolder = CameraRecoilHolder.new()
	holder.apply_view_kick(profile, 0.0, Vector2(0.80, 0.45), true, 7)
	var first_target: Vector3 = holder.recoil_target
	var first_value: Vector3 = holder.recoil_spring.value
	holder.reset_recoil()
	holder.apply_view_kick(profile, 0.0, Vector2(0.80, 0.45), true, 7)
	var same: bool = holder.recoil_target == first_target and holder.recoil_spring.value == first_value
	holder.free()
	return same


func _gun_kick_deterministic() -> bool:
	var profile: GunplayProfile = _load_profile()
	if profile == null:
		return false
	var kick: GunKickController = GunKickController.new()
	kick.apply_kick(profile, 0.0, Vector2(0.80, 0.45), true, 7)
	var first_pos: Vector3 = kick.pos_spring.value
	var first_rot: Vector3 = kick.rot_spring.value
	kick.reset()
	kick.apply_kick(profile, 0.0, Vector2(0.80, 0.45), true, 7)
	var same: bool = kick.pos_spring.value == first_pos and kick.rot_spring.value == first_rot
	kick.free()
	return same


func _random_mode_varies() -> bool:
	var profile: GunplayProfile = _load_profile()
	if profile == null:
		return false
	var holder: CameraRecoilHolder = CameraRecoilHolder.new()
	var seen: Dictionary = {}
	for _i in range(16):
		holder.reset_recoil()
		holder.apply_view_kick(profile, 0.0, Vector2.ZERO, false)
		seen[holder.recoil_target] = true
	var varies: bool = seen.size() > 1
	holder.free()
	return varies


func _full_gunplay_defaults() -> bool:
	var profile: GunplayProfile = _load_profile()
	if profile == null:
		return false
	return (
		is_equal_approx(profile.pattern_visual_jitter, 1.0)
		and is_equal_approx(profile.pattern_spread_scale, 0.70)
		and is_equal_approx(profile.pattern_idle_noise_scale, 1.0)
		and profile.pattern_ballistics_decoupled
	)


func _jitter_reproducible() -> bool:
	var a: float = DeterministicJitter.symmetric(7, 2)
	var b: float = DeterministicJitter.symmetric(7, 2)
	if a != b or a < -1.0 or a >= 1.0:
		return false
	var seen: Dictionary = {}
	for i in range(30):
		seen[DeterministicJitter.symmetric(i, 5)] = true
	return seen.size() >= 28


func _fixed_visual_rich() -> bool:
	var profile: GunplayProfile = _load_profile()
	if profile == null:
		return false
	var holder: CameraRecoilHolder = CameraRecoilHolder.new()
	var rolls: Dictionary = {}
	for i in range(12):
		holder.reset_recoil()
		holder.apply_view_kick(profile, 0.0, Vector2(0.5, 0.2), true, i)
		rolls[holder.recoil_target.z] = true
	var view_varies: bool = rolls.size() >= 10
	holder.free()

	var kick: GunKickController = GunKickController.new()
	var twists: Dictionary = {}
	for i in range(12):
		kick.reset()
		kick.apply_kick(profile, 0.0, Vector2(0.5, 0.2), true, i)
		twists[kick.rot_spring.value.z] = true
	var gun_varies: bool = twists.size() >= 10
	kick.free()
	return view_varies and gun_varies


func _shot_index_lockstep() -> bool:
	var profile: GunplayProfile = _load_profile()
	if profile == null:
		return false
	var a: CameraRecoilHolder = CameraRecoilHolder.new()
	var b: CameraRecoilHolder = CameraRecoilHolder.new()
	a.apply_view_kick(profile, 0.0, Vector2(0.8, 0.3), true, 9)
	b.apply_view_kick(profile, 0.0, Vector2(0.8, 0.3), true, 9)
	var same: bool = a.recoil_target == b.recoil_target
	b.reset_recoil()
	b.apply_view_kick(profile, 0.0, Vector2(0.8, 0.3), true, 10)
	var different: bool = a.recoil_target != b.recoil_target
	a.free()
	b.free()
	return same and different


func _static_chain_neutralizes() -> bool:
	var root: Node3D = Node3D.new()
	var sway: Node3D = Node3D.new()
	var bob: Node3D = Node3D.new()
	var sight: Node3D = Node3D.new()
	root.add_child(sway)
	sway.add_child(bob)
	bob.add_child(sight)
	sway.position = Vector3(0.05, 0.02, 0.0)
	bob.rotation = Vector3(0.0, 0.15, 0.04)
	sight.position = Vector3(0.0, 0.0, -0.2)

	var empty: Array[Node3D] = []
	var full: Transform3D = ShootManager.compose_static_chain(sight, root, empty)
	var neutral: Array[Node3D] = [sway, bob]
	var static_chain: Transform3D = ShootManager.compose_static_chain(sight, root, neutral)
	var expected: Vector3 = sight.transform.origin
	var ok: bool = full.origin != expected and static_chain.origin == expected
	root.free()
	return ok
