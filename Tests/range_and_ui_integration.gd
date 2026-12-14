extends SceneTree

## Headless integration check for:
## 1. Default clean bullseye range & optional dummy range toggling (physics/collision isolation)
## 2. Shorter ADS eye relief (ads_eye_distance == 0.105m) & camera-space sight alignment
## 3. Unified debug HUD / GunplayTuningHUD initialization & toggles
##
## Run with:
##   Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://Tests/range_and_ui_integration.gd
## Exit code 0 == all checks passed.

var _failures: int = 0


func _init() -> void:
	_run.call_deferred()


func _check(label: String, ok: bool) -> void:
	if ok:
		print("[OK]   %s" % label)
	else:
		print("[FAIL] %s" % label)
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
	await create_timer(1.2).timeout

	var range_mgr: RangeManager = get_first_node_in_group(&"range_manager") as RangeManager
	var bullseye_grp: Node3D = inst.get_node_or_null("ComparisonTargets") as Node3D
	var dummy_grp: Node3D = inst.get_node_or_null("ShootingRange") as Node3D
	var weapon_mgr: WeaponManager = inst.find_child("WeaponManager", true, false) as WeaponManager
	var hud: HUD = inst.find_child("HUD", true, false) as HUD
	var tuning_hud: GunplayTuningHUD = inst.find_child("GunplayTuningHUD", true, false) as GunplayTuningHUD

	_check("RangeManager registered in group", range_mgr != null)
	_check("Default mode is BULLSEYE_CLEAN", range_mgr != null and range_mgr.get_range_mode() == RangeManager.RangeMode.BULLSEYE_CLEAN)
	_check("Bullseye targets visible and enabled by default", bullseye_grp != null and bullseye_grp.visible and _first_collision_layer(bullseye_grp) != 0)
	_check("Dummy range hidden, disabled, and collision-free by default", dummy_grp != null and !dummy_grp.visible and dummy_grp.process_mode == Node.PROCESS_MODE_DISABLED and _max_collision_layer(dummy_grp) == 0)

	if range_mgr != null and bullseye_grp != null and dummy_grp != null:
		range_mgr.set_range_mode(RangeManager.RangeMode.DUMMY_RANGE)
		_check("Switching to DUMMY_RANGE enables dummy collision and disables bullseye", !bullseye_grp.visible and _max_collision_layer(bullseye_grp) == 0 and dummy_grp.visible and _first_collision_layer(dummy_grp) != 0)

		range_mgr.set_range_mode(RangeManager.RangeMode.BULLSEYE_CLEAN)
		_check("Switching back to BULLSEYE_CLEAN restores bullseye and disables dummy collision", bullseye_grp.visible and _first_collision_layer(bullseye_grp) != 0 and !dummy_grp.visible and _max_collision_layer(dummy_grp) == 0)

	var eye_ok: bool = false
	var ads_z_ok: bool = false
	if weapon_mgr != null and weapon_mgr.current_weapon != null and weapon_mgr.current_weapon.resources != null:
		var eye_dist: float = weapon_mgr.current_weapon.resources.ads_eye_distance
		eye_ok = is_equal_approx(eye_dist, 0.105)
		var ads_pos: Vector3 = weapon_mgr.get_ads_target_position(weapon_mgr.current_weapon)
		var rest_basis: Basis = Basis.from_euler(weapon_mgr.current_weapon.resources.pos_val[1]).scaled(weapon_mgr.current_weapon.model.scale)
		var rest_xform: Transform3D = Transform3D(rest_basis, Vector3.ZERO)
		var chain: Transform3D = Transform3D.IDENTITY
		var node: Node3D = weapon_mgr.current_weapon.sight_aim_point
		while node != null and node.get_parent() != weapon_mgr.current_weapon.model:
			chain = node.transform * chain
			node = node.get_parent() as Node3D
		var lens_in_cam: Vector3 = ads_pos + rest_xform * chain.origin
		ads_z_ok = is_equal_approx(lens_in_cam.z, -0.105) and is_zero_approx(lens_in_cam.x) and is_zero_approx(lens_in_cam.y)
	_check("AssaultRifle ads_eye_distance == 0.105m", eye_ok)
	_check("ADS target position aligns sight lens to (0, 0, -0.105)", ads_z_ok)

	var presets: Array[Dictionary] = GunplayPresets.get_presets()
	var all_rec_full: bool = presets.size() == 3
	for preset: Dictionary in presets:
		var vals: Dictionary = preset["values"]
		if !is_equal_approx(float(vals.get("view_recovery_ratio", 0.0)), 1.0):
			all_rec_full = false
	_check("GunplayPresets has 3 presets (no laser) and all view_recovery_ratio == 1.0", all_rec_full)
	var active_rec_ok: bool = weapon_mgr != null and weapon_mgr.active_preset_index == 0 and is_equal_approx(weapon_mgr.get_active_gunplay_profile().view_recovery_ratio, 1.0)
	_check("Default active preset is index 0 with view_recovery_ratio == 1.0", active_rec_ok)

	var tabs: TabContainer = _find_tab_container(tuning_hud) if tuning_hud != null else null
	_check("GunplayTuningHUD has 3 organized tabs with Debug tab", tabs != null and tabs.get_tab_count() == 3 and tabs.get_tab_title(2) == "Debug")
	if tuning_hud != null:
		tuning_hud.set_panel_open(true)
		var opened: bool = tuning_hud.is_panel_open
		tuning_hud.set_panel_open(false)
		_check("GunplayTuningHUD opens and closes cleanly", opened and !tuning_hud.is_panel_open)
	else:
		_check("GunplayTuningHUD opens and closes cleanly", false)

	if hud != null:
		var def_hidden: bool = !hud.is_player_debug_visible()
		hud.set_player_debug_visible(true)
		var shown: bool = hud.is_player_debug_visible()
		hud.set_player_debug_visible(false)
		_check("HUD locomotion debug box defaults hidden and toggles", def_hidden and shown and !hud.is_player_debug_visible())
	else:
		_check("HUD locomotion debug box defaults hidden and toggles", false)

	# Recoil comparison simulator & HUD integration checks
	if weapon_mgr != null and tuning_hud != null:
		var prof: GunplayProfile = weapon_mgr.get_active_gunplay_profile()
		var wres: WeaponResource = weapon_mgr.current_weapon.resources
		var sim_15_a: Dictionary = RecoilTargetSimulator.simulate(prof, wres, 20, 15.0, 1.0, ShootManager.AimRayMode.TRUE_OPTIC_MUZZLE, "A")
		var sim_15_b: Dictionary = RecoilTargetSimulator.simulate(prof, wres, 20, 15.0, 1.0, ShootManager.AimRayMode.TRUE_OPTIC_MUZZLE, "B")
		var sim_30: Dictionary = RecoilTargetSimulator.simulate(prof, wres, 20, 30.0, 1.0, ShootManager.AimRayMode.TRUE_OPTIC_MUZZLE, "C")
		var diff_same: Dictionary = RecoilTargetSimulator.compute_comparison(sim_15_a, sim_15_b)
		var pts_15: Array[Vector2] = sim_15_a["impacts"]
		var pts_30: Array[Vector2] = sim_30["impacts"]
		var dist_scale_ok: bool = pts_15.size() == 20 and pts_30.size() == 20 and pts_30[19].is_equal_approx(pts_15[19] * 2.0)
		_check("RecoilTargetSimulator FIXED_PATTERN is deterministic (mean_delta == 0)", is_zero_approx(float(diff_same["mean_point_delta_m"])))
		_check("RecoilTargetSimulator honors shot_count and scales linearly with distance", dist_scale_ok)

		tuning_hud.set_compare_params(15, 25.0, 1.0)
		weapon_mgr.apply_gunplay_preset(0)
		var r_first: Dictionary = tuning_hud.trigger_compare_shot()
		weapon_mgr.apply_gunplay_preset(2)
		var r_second: Dictionary = tuning_hud.trigger_compare_shot()
		var runs: Array[Dictionary] = tuning_hud.get_compare_runs()
		var diff_presets: Dictionary = RecoilTargetSimulator.compute_comparison(runs[0], runs[1])
		_check(
			"GunplayTuningHUD stores latest two runs and computes preset delta",
			runs.size() == 2 and !runs[0].is_empty() and !runs[1].is_empty()
			and int(r_first["shot_count"]) == 15 and is_equal_approx(float(r_second["distance_m"]), 25.0)
			and float(diff_presets["mean_point_delta_m"]) > 0.1
		)
		tuning_hud.clear_compare_runs()
		var cleared: Array[Dictionary] = tuning_hud.get_compare_runs()
		_check("GunplayTuningHUD clears compare runs cleanly", cleared[0].is_empty() and cleared[1].is_empty())

		# Real live-fire target test (actual ShootManager hitscan + recoil + 3D decals)
		var tester: LiveRecoilTester = tuning_hud.get_live_tester()
		if tester != null:
			tester.recovery_observe_seconds = 0.08
			weapon_mgr.clear_all_decals()
			tuning_hud.set_compare_params(6, 20.0, 1.0)
			weapon_mgr.apply_gunplay_preset(0)
			var live_started_1: bool = tuning_hud.start_live_compare_shot()
			if live_started_1:
				await tester.test_completed
			var live_run_1: Dictionary = tuning_hud.get_compare_runs()[1]
			var decals_after_1: int = weapon_mgr.decal_pool.get_active_count() if weapon_mgr.decal_pool != null else 0
			var controls_released: bool = !weapon_mgr.auto_fire_override and weapon_mgr.auto_ads_override == -1 and !weapon_mgr.camera_holder.look_input_locked and tuning_hud.is_panel_open
			_check(
				"LiveRecoilTester fires real shots, records impacts, spawns decals, and reopens UI",
				live_started_1 and String(live_run_1.get("source_label", "")) == "真实"
				and int(live_run_1.get("shot_count", 0)) == 6
				and decals_after_1 >= 6
				and range_mgr != null and range_mgr.is_live_test_target_active()
				and controls_released
			)

			# Second real burst with Heavy preset to verify real two-run overlay delta
			weapon_mgr.apply_gunplay_preset(2)
			var live_started_2: bool = tuning_hud.start_live_compare_shot()
			if live_started_2:
				await tester.test_completed
			var live_runs: Array[Dictionary] = tuning_hud.get_compare_runs()
			var live_diff: Dictionary = RecoilTargetSimulator.compute_comparison(live_runs[0], live_runs[1])
			_check(
				"Two consecutive live-fire bursts produce real measurable recoil delta",
				live_started_2 and !live_runs[0].is_empty() and !live_runs[1].is_empty()
				and String(live_runs[0].get("source_label", "")) == "真实"
				and String(live_runs[1].get("source_label", "")) == "真实"
				and float(live_diff.get("mean_point_delta_m", 0.0)) > 0.05
			)
			if range_mgr != null:
				range_mgr.exit_live_test_target(true)
				_check("RangeManager exits live test board and restores normal range", !range_mgr.is_live_test_target_active() and bullseye_grp != null and bullseye_grp.visible)
		else:
			_check("LiveRecoilTester initialized", false)

		weapon_mgr.apply_gunplay_preset(0)
	else:
		_check("Recoil comparison simulator & HUD checks", false)

	print("RANGE & UI INTEGRATION: %s (failures=%d)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	await process_frame
	root.remove_child(inst)
	inst.free()
	quit(0 if _failures == 0 else 1)


func _first_collision_layer(node: Node) -> int:
	if node is CollisionObject3D:
		var layer_val: int = (node as CollisionObject3D).collision_layer
		if layer_val != 0:
			return layer_val
	for child: Node in node.get_children():
		var found: int = _first_collision_layer(child)
		if found != 0:
			return found
	return 0


func _max_collision_layer(node: Node) -> int:
	var max_val: int = 0
	if node is CollisionObject3D:
		max_val = maxi(max_val, (node as CollisionObject3D).collision_layer)
	for child: Node in node.get_children():
		max_val = maxi(max_val, _max_collision_layer(child))
	return max_val


func _find_tab_container(node: Node) -> TabContainer:
	if node is TabContainer:
		return node as TabContainer
	for child: Node in node.get_children():
		var found: TabContainer = _find_tab_container(child)
		if found != null:
			return found
	return null
