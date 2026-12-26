extends SceneTree

## Headless integration check for:
## 1. Default clean bullseye range & optional dummy range toggling (physics/collision isolation)
## 2. Shorter ADS eye relief (ads_eye_distance == 0.105m) & camera-space sight alignment
## 3. 4 COD / sym.gg presets (preserving lab_rng_mode)
## 4. RecoilLabHUD 5-module split (<=350 lines each), 2-tab layout, Solo/Mute isolation & live 2D preview
## 5. RecoilTargetSimulator 1:1 Phase 1 physics mirror
## 6. LiveRecoilTester deterministic repeatability and A/B overlay
## 7. Default borderless fullscreen window configuration
##
## Run with:
##   godot --headless --path . --script res://Tests/range_and_ui_integration.gd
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

	_check(
		"Default window mode is borderless fullscreen",
		int(ProjectSettings.get_setting("display/window/size/mode", 0)) == DisplayServer.WINDOW_MODE_FULLSCREEN
		and bool(ProjectSettings.get_setting("display/window/size/borderless", false)),
	)

	var vp_cam: ViewportCamera = inst.find_child("ViewportCam", true, false) as ViewportCamera
	var vm_sv: SubViewport = vp_cam.get_viewport() as SubViewport if vp_cam != null else null
	var vm_svc: SubViewportContainer = vm_sv.get_parent() as SubViewportContainer if vm_sv != null else null
	var vm_res_ok: bool = false
	if vp_cam != null and vm_sv != null:
		var aa_ok: bool = vm_sv.msaa_3d == Viewport.MSAA_4X and vm_sv.anisotropic_filtering_level == Viewport.ANISOTROPY_16X
		var container_ok: bool = vm_svc != null and !vm_svc.stretch and vm_svc.position.is_zero_approx()
		var expected_size: Vector2i = root.size
		var initial_size_ok: bool = expected_size.x > 0 and expected_size.y > 0 and vm_sv.size == expected_size
		vm_sv.size = Vector2i(640, 360)
		vp_cam.sync_subviewport_resolution()
		vm_res_ok = aa_ok and container_ok and initial_size_ok and vm_sv.size == expected_size
	_check("Viewmodel SubViewport uses native root.size, MSAA_4X, and ANISOTROPY_16X", vm_res_ok)

	var range_mgr: RangeManager = get_first_node_in_group(&"range_manager") as RangeManager
	var bullseye_grp: Node3D = inst.get_node_or_null("ComparisonTargets") as Node3D
	var dummy_grp: Node3D = inst.get_node_or_null("ShootingRange") as Node3D
	var weapon_mgr: WeaponManager = inst.find_child("WeaponManager", true, false) as WeaponManager
	var hud: HUD = inst.find_child("HUD", true, false) as HUD
	var lab_hud: RecoilLabHUD = inst.find_child("GunplayTuningHUD", true, false) as RecoilLabHUD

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
	_check("Equipped weapon ads_eye_distance == 0.105m", eye_ok)
	_check("ADS target position aligns sight lens to (0, 0, -0.105)", ads_z_ok)

	# 4 COD teaching presets verification + lab_rng_mode preservation
	var presets: Array[Dictionary] = GunplayPresets.get_presets()
	var all_rec_full: bool = presets.size() == 4
	for preset: Dictionary in presets:
		var vals: Dictionary = preset["values"]
		if !is_equal_approx(float(vals.get("view_recovery_ratio", 0.0)), 1.0):
			all_rec_full = false
		if !vals.has("gun_kick_pitch_deg") or !vals.has("firing_aim_stability") or !vals.has("visual_recoil_scale"):
			all_rec_full = false
	_check("GunplayPresets has 4 COD presets with 6 core dimensions & view_recovery_ratio == 1.0", all_rec_full)

	var active_rec_ok: bool = weapon_mgr != null and weapon_mgr.active_preset_index == 0 and is_equal_approx(weapon_mgr.get_active_gunplay_profile().view_recovery_ratio, 1.0)
	_check("Default active preset is index 0 with view_recovery_ratio == 1.0", active_rec_ok)

	var preset_preserves_rng: bool = false
	if weapon_mgr != null:
		weapon_mgr.set_lab_rng_mode(GunplayProfile.LabRngMode.LIVE_RNG)
		weapon_mgr.apply_gunplay_preset(3)
		var stayed_live: bool = weapon_mgr.get_active_gunplay_profile().lab_rng_mode == GunplayProfile.LabRngMode.LIVE_RNG
		weapon_mgr.set_lab_rng_mode(GunplayProfile.LabRngMode.DETERMINISTIC_SEED)
		weapon_mgr.apply_gunplay_preset(1)
		var stayed_det: bool = weapon_mgr.get_active_gunplay_profile().lab_rng_mode == GunplayProfile.LabRngMode.DETERMINISTIC_SEED
		weapon_mgr.apply_gunplay_preset(0)
		preset_preserves_rng = stayed_live and stayed_det
	_check("Switching presets (1-4) never overwrites lab_rng_mode", preset_preserves_rng)

	# AC #6: Modular UI split line-count gate (<= 350 lines each) & obsolete monoliths deleted
	var ui_modules: Array[String] = [
		"res://Scripts/UI/recoil_lab_hud.gd",
		"res://Scripts/UI/recoil_lab_topbar.gd",
		"res://Scripts/UI/recoil_core_panel.gd",
		"res://Scripts/UI/recoil_values_panel.gd",
		"res://Scripts/UI/recoil_physics_panel.gd",
		"res://Scripts/UI/recoil_optic_panel.gd",
		"res://Scripts/UI/recoil_range_panel.gd",
		"res://Scripts/UI/recoil_compare_panel.gd",
		"res://Scripts/UI/recoil_lab_theme.gd",
		"res://Scripts/UI/recoil_compare_canvas.gd",
		"res://Scripts/UI/recoil_lab_l10n.gd",
	]
	var all_ui_under_limit: bool = (
		!FileAccess.file_exists("res://Scripts/UI/gunplay_tuning_hud.gd")
		and !FileAccess.file_exists("res://Scripts/UI/recoil_advanced_panel.gd")
	)
	for mod_path: String in ui_modules:
		if !FileAccess.file_exists(mod_path):
			all_ui_under_limit = false
		else:
			var line_count: int = FileAccess.get_file_as_string(mod_path).split("\n").size()
			if line_count > 351:
				print("[WARN] %s has %d lines (>350)" % [mod_path, line_count])
				all_ui_under_limit = false
	_check("AC #6: All 11 UI modules exist (each <=350 lines) & obsolete monoliths removed", all_ui_under_limit)

	var tabs: TabContainer = _find_tab_container(lab_hud) if lab_hud != null else null
	_check(
		"RecoilLabHUD has clean 5-tab layout (Outer / Values / Physics / Optics / Settings)",
		tabs != null and tabs.get_tab_count() == 5
		and tabs.get_tab_title(0) == "Outer"
		and tabs.get_tab_title(1) == "Values"
		and tabs.get_tab_title(2) == "Physics"
		and tabs.get_tab_title(3) == "Optics"
		and tabs.get_tab_title(4) == "Settings",
	)
	if lab_hud != null and tabs != null:
		lab_hud.set_language("zh")
		var zh_ok: bool = tabs.get_tab_title(0) == "外围调校" and tabs.get_tab_title(4) == "靶场设置"
		lab_hud.set_language("en")
		var en_ok: bool = tabs.get_tab_title(0) == "Outer" and tabs.get_tab_title(4) == "Settings"
		_check("RecoilLabHUD runtime language switch (en <-> zh) updates tab titles cleanly", zh_ok and en_ok)
	else:
		_check("RecoilLabHUD runtime language switch (en <-> zh) updates tab titles cleanly", false)
	if lab_hud != null:
		var default_open: bool = lab_hud.is_panel_open
		lab_hud.set_panel_open(true)
		await process_frame
		var opened: bool = lab_hud.is_panel_open
		var drawer: PanelContainer = lab_hud.get_drawer()
		var cmp_dock: RecoilComparePanel = lab_hud.get_compare_panel()
		var vp_w: float = root.get_visible_rect().size.x
		var fits_viewport: bool = (
			drawer != null
			and drawer.grow_horizontal == Control.GROW_DIRECTION_BEGIN
			and drawer.get_rect().end.x <= vp_w + 1.0
		)
		var flush_edges: bool = (
			drawer != null
			and is_zero_approx(drawer.offset_top)
			and is_zero_approx(drawer.offset_bottom)
			and is_zero_approx(drawer.offset_right)
			and cmp_dock != null
			and is_zero_approx(cmp_dock.offset_top)
			and is_zero_approx(cmp_dock.offset_bottom)
			and is_zero_approx(cmp_dock.offset_left)
		)
		var banner_removed: bool = lab_hud.find_child("TopStatusBar", true, false) == null
		var hint_txt: String = hud.hotkey_hint_label.text if (hud != null and hud.hotkey_hint_label != null) else ""
		var hint_ok: bool = hint_txt.contains("[Tab]") and hint_txt.contains("[C]") and !hint_txt.contains("[1-4]") and !hint_txt.contains("[V]") and !hint_txt.contains("[B]")
		var removed_actions_ok: bool = true
		for act_name: String in [
			"play_char_preset_1_action",
			"play_char_preset_2_action",
			"play_char_preset_3_action",
			"play_char_preset_4_action",
			"play_char_toggle_recoil_mode_action",
			"play_char_toggle_aim_mode_action",
		]:
			if InputMap.has_action(StringName(act_name)):
				removed_actions_ok = false
		var chk_stable: bool = false
		if drawer != null and drawer.theme != null:
			var t_ref: Theme = drawer.theme
			var norm_sb: StyleBox = t_ref.get_stylebox("normal", "CheckBox")
			var base_l: float = norm_sb.content_margin_left
			var base_t: float = norm_sb.content_margin_top
			chk_stable = true
			for st: String in ["hover", "pressed", "hover_pressed", "disabled"]:
				var sb: StyleBox = t_ref.get_stylebox(st, "CheckBox")
				if !is_equal_approx(sb.content_margin_left, base_l) or !is_equal_approx(sb.content_margin_top, base_t):
					chk_stable = false
		var tab_row_node: HBoxContainer = drawer.find_child("WorkbenchTabRow", true, false) as HBoxContainer if drawer != null else null
		var tabs_full_ok: bool = false
		if tab_row_node != null and tabs != null and !tabs.tabs_visible and tab_row_node.get_child_count() == 5:
			var t0: Button = tab_row_node.get_child(0) as Button
			var t4: Button = tab_row_node.get_child(4) as Button
			var t_size0: Vector2 = t0.get_rect().size
			var fills_row: bool = t4.get_rect().end.x >= tab_row_node.get_rect().size.x - 1.0 and absf(t0.get_rect().size.x - t4.get_rect().size.x) <= 2.0
			lab_hud.set_language("zh")
			await process_frame
			var zh_same: bool = t0.get_rect().size.is_equal_approx(t_size0)
			lab_hud.set_language("en")
			await process_frame
			var en_same: bool = t0.get_rect().size.is_equal_approx(t_size0)
			tabs_full_ok = fills_row and zh_same and en_same
		var lang_size_ok: bool = false
		if cmp_dock != null:
			var clear_b: Button = cmp_dock._clear_btn
			var snap_b: Button = cmp_dock._snap_btn
			var view_b: Button = cmp_dock._view_btns.get(RecoilCompareCanvas.ViewMode.OVERLAY) as Button
			var s0_c: Vector2 = clear_b.get_rect().size
			var s0_s: Vector2 = snap_b.get_rect().size
			var s0_v: Vector2 = view_b.get_rect().size
			lab_hud.set_language("zh")
			await process_frame
			var sz_match_zh: bool = clear_b.get_rect().size.is_equal_approx(s0_c) and snap_b.get_rect().size.is_equal_approx(s0_s) and view_b.get_rect().size.is_equal_approx(s0_v)
			lab_hud.set_language("en")
			await process_frame
			var sz_match_en: bool = clear_b.get_rect().size.is_equal_approx(s0_c) and snap_b.get_rect().size.is_equal_approx(s0_s) and view_b.get_rect().size.is_equal_approx(s0_v)
			lang_size_ok = sz_match_zh and sz_match_en
		var core_check: RecoilCorePanel = lab_hud.get_core_panel()
		var reset_h_ok: bool = false
		if core_check != null and core_check._dim_rows.has("viewkick"):
			var rbtn: Button = core_check._dim_rows["viewkick"]["reset_btn"] as Button
			core_check.reset_dimension("viewkick")
			var h_clean: float = rbtn.get_combined_minimum_size().y
			core_check.set_dimension_value("viewkick", 180.0)
			var h_dirty: float = rbtn.get_combined_minimum_size().y
			core_check.reset_dimension("viewkick")
			reset_h_ok = is_equal_approx(h_clean, h_dirty)
		lab_hud.set_panel_open(false)
		_check("RecoilLabHUD defaults open, toggles cleanly & docks are flush to top/bottom/outer edges", default_open and opened and !lab_hud.is_panel_open and fits_viewport and flush_edges)
		_check("TopStatusBar removed, bottom-right hint shows only [Tab]/[C], and 1-4/V/B actions removed", banner_removed and hint_ok and removed_actions_ok)
		_check("UI controls stay layout-stable across CheckBox toggle, reset dirty state, and EN/ZH switch", chk_stable and reset_h_ok and lang_size_ok and tabs_full_ok)
	else:
		_check("RecoilLabHUD opens/closes cleanly & right drawer stays within viewport bounds", false)

	if hud != null:
		var def_hidden: bool = !hud.is_player_debug_visible()
		hud.set_player_debug_visible(true)
		var shown: bool = hud.is_player_debug_visible()
		hud.set_player_debug_visible(false)
		_check("HUD locomotion debug box defaults hidden and toggles", def_hidden and shown and !hud.is_player_debug_visible())
	else:
		_check("HUD locomotion debug box defaults hidden and toggles", false)

	# AC #6: Outer-layer Solo/Mute isolation, per-slider reset & live 2D preview linkage
	if weapon_mgr != null and lab_hud != null:
		var core: RecoilCorePanel = lab_hud.get_core_panel()
		var values_panel: RecoilValuesPanel = lab_hud.get_values_panel()
		var physics_panel: RecoilPhysicsPanel = lab_hud.get_physics_panel()
		var optic_panel: RecoilOpticPanel = lab_hud.get_optic_panel()
		weapon_mgr.set_lab_rng_mode(GunplayProfile.LabRngMode.DETERMINISTIC_SEED)
		weapon_mgr.apply_gunplay_preset(1) # Preset 2 has non-zero values on all 6 dimensions
		var prof: GunplayProfile = weapon_mgr.get_active_gunplay_profile()
		var orig_v: float = prof.view_pitch_deg
		var orig_h: float = prof.view_yaw_random_deg
		var orig_gk_p: float = prof.gun_kick_pitch_deg
		var orig_gk_y: float = prof.gun_kick_yaw_deg
		var orig_fas: float = prof.firing_aim_stability
		var orig_sway: float = prof.idle_sway_scale
		var orig_vis: float = prof.visual_recoil_scale
		var orig_stiff: float = prof.view_stiffness

		core.toggle_solo("gun_kick")
		var solo_active_ok: bool = (
			core.get_solo_key() == "gunkick"
			and is_zero_approx(prof.outer_vertical_mult)
			and is_zero_approx(prof.outer_horizontal_mult)
			and is_equal_approx(prof.outer_gun_kick_vertical_mult, 1.0)
			and is_equal_approx(prof.outer_gun_kick_horizontal_mult, 1.0)
			and is_zero_approx(prof.outer_fas_mult)
			and is_zero_approx(prof.outer_idle_sway_mult)
			and is_zero_approx(prof.outer_bob_mult)
			and is_zero_approx(prof.outer_visual_mult)
			and is_zero_approx(prof.get_effective_view_pitch_deg())
			and is_zero_approx(prof.get_firing_aim_deviation_deg())
			and is_equal_approx(prof.view_pitch_deg, orig_v)
			and is_equal_approx(prof.firing_aim_stability, orig_fas)
		)
		core.toggle_solo("gun_kick")
		var solo_restore_ok: bool = (
			core.get_solo_key() == ""
			and prof.has_default_outer_multipliers()
			and is_equal_approx(prof.view_pitch_deg, orig_v)
			and is_equal_approx(prof.view_yaw_random_deg, orig_h)
			and is_equal_approx(prof.gun_kick_pitch_deg, orig_gk_p)
			and is_equal_approx(prof.gun_kick_yaw_deg, orig_gk_y)
			and is_equal_approx(prof.firing_aim_stability, orig_fas)
			and is_equal_approx(prof.idle_sway_scale, orig_sway)
			and is_equal_approx(prof.visual_recoil_scale, orig_vis)
		)
		_check("AC #6: Outer-layer Solo on gun_kick zeroes other 5 outer mults without touching base values", solo_active_ok and solo_restore_ok)

		core.toggle_mute("horizontal")
		var mute_on_ok: bool = core.is_dim_muted("horizontal") and is_zero_approx(prof.outer_horizontal_mult) and is_equal_approx(prof.view_yaw_random_deg, orig_h)
		core.toggle_mute("horizontal")
		var mute_off_ok: bool = !core.is_dim_muted("horizontal") and is_equal_approx(prof.outer_horizontal_mult, 1.0)
		_check("AC #6: Outer-layer Mute on horizontal zeroes & restores outer_horizontal_mult cleanly", mute_on_ok and mute_off_ok)

		# Link / Split check for symmetric Viewkick (Vertical / Horizontal) & Gunkick (Vertical / Horizontal)
		var def_linked_ok: bool = core.is_dim_linked("viewkick") and core.is_dim_linked("gunkick")
		core.set_dim_linked("viewkick", false)
		core.set_dim_linked("gunkick", false)
		var split_ok: bool = !core.is_dim_linked("viewkick") and !core.is_dim_linked("gunkick") and (core._dim_rows["viewkick"]["sub_controls"] as Array).size() == 2
		core.set_dimension_value("vertical", 150.0)
		var independent_ok: bool = is_equal_approx(prof.outer_vertical_mult, 1.5) and is_equal_approx(prof.outer_horizontal_mult, 1.0)
		core.reset_dimension("vertical")
		core.set_dim_linked("viewkick", true)
		core.set_dim_linked("gunkick", true)
		var relink_ok: bool = core.is_dim_linked("viewkick") and core.is_dim_linked("gunkick")
		_check("Viewkick & Gunkick default linked and support independent Split adjustment", def_linked_ok and split_ok and independent_ok and relink_ok)

		# Anti-overshoot checkbox exists in Physics panel
		_check("Physics panel exposes Anti-Overshoot (recoil_compensation_enabled) checkbox", physics_panel._recoil_comp_chk != null)

		# Per-slider one-click reset across Outer / Values / Physics / Optic panels
		core.set_dimension_value("vertical", 180.0)
		var outer_changed: bool = is_equal_approx(prof.outer_vertical_mult, 1.8) and weapon_mgr.active_preset_index == -1
		core.reset_dimension("vertical")
		var outer_reset_ok: bool = is_equal_approx(prof.outer_vertical_mult, 1.0) and weapon_mgr.active_preset_index == 1

		prof.view_pitch_deg = 3.25
		weapon_mgr.mark_custom_preset()
		values_panel.reset_param("view_pitch_deg")
		var val_reset_ok: bool = is_equal_approx(prof.view_pitch_deg, orig_v)

		prof.view_stiffness = 410.0
		weapon_mgr.mark_custom_preset()
		physics_panel.reset_param("view_stiffness")
		var phys_reset_ok: bool = is_equal_approx(prof.view_stiffness, orig_stiff)

		var cur_res: WeaponResource = weapon_mgr.current_weapon.resources
		cur_res.ads_eye_distance = 0.220
		weapon_mgr.apply_gunplay_preset(1)
		var optic_preserved: bool = is_equal_approx(cur_res.ads_eye_distance, 0.220)
		optic_panel.reset_param("ads_eye_distance")
		var optic_reset_ok: bool = is_equal_approx(cur_res.ads_eye_distance, 0.105)
		_check(
			"AC #6: Per-slider one-click reset restores 100% outer, last-preset base/physics, and factory optic",
			outer_changed and outer_reset_ok and val_reset_ok and phys_reset_ok and optic_preserved and optic_reset_ok,
		)

		# Dragging outer sliders updates 2D live preview (Visual == 0m delta, Gun Kick > 0.25m delta)
		lab_hud.set_compare_params(15, 15.0, 1.0)
		core.set_dimension_value("visual", 0.0)
		await create_timer(0.06).timeout
		var prev_vis0: Dictionary = lab_hud.get_preview_run()
		core.set_dimension_value("visual", 200.0)
		await create_timer(0.06).timeout
		var prev_vis200: Dictionary = lab_hud.get_preview_run()
		var diff_vis_ui: Dictionary = RecoilTargetSimulator.compute_comparison(prev_vis0, prev_vis200)

		core.set_dimension_value("gun_kick", 0.0)
		await create_timer(0.06).timeout
		var prev_gk0: Dictionary = lab_hud.get_preview_run()
		core.set_dimension_value("gun_kick", 200.0)
		await create_timer(0.06).timeout
		var prev_gk200: Dictionary = lab_hud.get_preview_run()
		var diff_gk_ui: Dictionary = RecoilTargetSimulator.compute_comparison(prev_gk0, prev_gk200)
		_check(
			"AC #6: Outer sliders live-refresh 2D preview (Visual 0->200% == 0m; Gun Kick 0->200% > 0.25m)",
			float(diff_vis_ui.get("max_point_delta_m", 99.0)) < 0.0001
			and float(diff_gk_ui.get("max_point_delta_m", 0.0)) > 0.25,
		)
		weapon_mgr.apply_gunplay_preset(0)

		# RecoilTargetSimulator Phase 2 physics mirror & envelope checks
		var wres: WeaponResource = weapon_mgr.current_weapon.resources
		var sim_15_a: Dictionary = RecoilTargetSimulator.simulate(prof, wres, 20, 15.0, 1.0, ShootManager.AimRayMode.TRUE_OPTIC_MUZZLE, "A")
		var sim_15_b: Dictionary = RecoilTargetSimulator.simulate(prof, wres, 20, 15.0, 1.0, ShootManager.AimRayMode.TRUE_OPTIC_MUZZLE, "B")
		var sim_30: Dictionary = RecoilTargetSimulator.simulate(prof, wres, 20, 30.0, 1.0, ShootManager.AimRayMode.TRUE_OPTIC_MUZZLE, "C")
		var diff_same: Dictionary = RecoilTargetSimulator.compute_comparison(sim_15_a, sim_15_b)
		var pts_15: Array[Vector2] = sim_15_a["impacts"]
		var pts_30: Array[Vector2] = sim_30["impacts"]
		var dist_scale_ok: bool = pts_15.size() == 20 and pts_30.size() == 20 and pts_30[19].is_equal_approx(pts_15[19] * 2.0)
		_check("RecoilTargetSimulator DETERMINISTIC_SEED is deterministic (mean_delta == 0)", is_zero_approx(float(diff_same["mean_point_delta_m"])))
		_check("RecoilTargetSimulator honors shot_count, computes r90_m, and scales linearly with distance", dist_scale_ok and sim_15_a["stats"].has("r90_m"))

		# Gun Kick only: ADS shifts significantly, Hipfire ignores Gun Kick
		var gk_prof: GunplayProfile = prof.duplicate() as GunplayProfile
		gk_prof.view_kick_enabled = false
		gk_prof.idle_sway_enabled = false
		gk_prof.firing_aim_stability = 1.0
		gk_prof.pattern_spread_scale = 0.0
		gk_prof.gun_kick_pitch_deg = 2.4
		gk_prof.gun_kick_yaw_deg = 1.2
		var sim_gk_ads: Dictionary = RecoilTargetSimulator.simulate(gk_prof, wres, 15, 15.0, 1.0)
		var sim_gk_hip: Dictionary = RecoilTargetSimulator.simulate(gk_prof, wres, 15, 15.0, 0.0)
		var ads_max_off: float = 0.0
		for pt: Vector2 in (sim_gk_ads["impacts"] as Array[Vector2]):
			ads_max_off = maxf(ads_max_off, pt.length())
		var hip_max_off: float = 0.0
		for pt: Vector2 in (sim_gk_hip["impacts"] as Array[Vector2]):
			hip_max_off = maxf(hip_max_off, pt.length())
		_check("RecoilTargetSimulator mirrors ADS Gun Kick (>0.25m) & Hipfire ignoring Gun Kick (0m)", ads_max_off > 0.25 and hip_max_off < 0.0001)

		lab_hud.set_compare_params(15, 25.0, 1.0)
		var cmp_panel: RecoilComparePanel = lab_hud.get_compare_panel()
		var cmp_canvas: RecoilCompareCanvas = cmp_panel.get_compare_canvas() if cmp_panel != null else null
		var style_ok: bool = false
		if cmp_panel != null and cmp_canvas != null:
			var def_ok: bool = cmp_panel.get_compare_style() == RecoilCompareCanvas.CompareStyle.TRAJECTORY_ONLY and cmp_canvas.show_trajectory and !cmp_canvas.show_delta_vectors
			cmp_panel.set_compare_style(RecoilCompareCanvas.CompareStyle.INDIVIDUAL_HITS)
			var hits_ok: bool = cmp_panel.get_compare_style() == RecoilCompareCanvas.CompareStyle.INDIVIDUAL_HITS and !cmp_canvas.show_trajectory and cmp_canvas.show_delta_vectors
			cmp_panel.set_compare_style(RecoilCompareCanvas.CompareStyle.TRAJECTORY_ONLY)
			var back_ok: bool = cmp_panel.get_compare_style() == RecoilCompareCanvas.CompareStyle.TRAJECTORY_ONLY and cmp_canvas.show_trajectory and !cmp_canvas.show_delta_vectors
			style_ok = def_ok and hits_ok and back_ok
		_check("RecoilComparePanel separates TRAJECTORY_ONLY and INDIVIDUAL_HITS styles", style_ok)

		weapon_mgr.apply_gunplay_preset(0)
		var r_first: Dictionary = lab_hud.trigger_compare_shot()
		weapon_mgr.apply_gunplay_preset(3)
		var r_second: Dictionary = lab_hud.trigger_compare_shot()
		var runs: Array[Dictionary] = lab_hud.get_compare_runs()
		var diff_presets: Dictionary = RecoilTargetSimulator.compute_comparison(runs[0], runs[1])
		_check(
			"RecoilLabHUD stores latest two runs and computes preset delta",
			runs.size() == 2 and !runs[0].is_empty() and !runs[1].is_empty()
			and int(r_first["shot_count"]) == 15 and is_equal_approx(float(r_second["distance_m"]), 25.0)
			and float(diff_presets["mean_point_delta_m"]) > 0.1,
		)
		lab_hud.clear_compare_runs()
		var cleared: Array[Dictionary] = lab_hud.get_compare_runs()
		_check("RecoilLabHUD clears compare runs cleanly", cleared[0].is_empty() and cleared[1].is_empty())

		# Real live-fire target test (actual ShootManager hitscan + recoil + 3D decals)
		var tester: LiveRecoilTester = lab_hud.get_live_tester()
		if tester != null:
			tester.recovery_observe_seconds = 0.06
			weapon_mgr.clear_all_decals()
			lab_hud.set_compare_params(6, 20.0, 1.0)
			weapon_mgr.set_lab_rng_mode(GunplayProfile.LabRngMode.DETERMINISTIC_SEED)
			weapon_mgr.apply_gunplay_preset(0)
			var live_started_1: bool = lab_hud.start_live_compare_shot()
			if live_started_1:
				await tester.test_completed
			var live_run_1: Dictionary = lab_hud.get_compare_runs()[1]
			var decals_after_1: int = weapon_mgr.decal_pool.get_active_count() if weapon_mgr.decal_pool != null else 0
			var controls_released: bool = !weapon_mgr.auto_fire_override and weapon_mgr.auto_ads_override == -1 and !weapon_mgr.camera_holder.look_input_locked and lab_hud.is_panel_open
			_check(
				"LiveRecoilTester fires real shots, records impacts, spawns decals, and reopens UI",
				live_started_1 and String(live_run_1.get("source_label", "")) == "Live"
				and int(live_run_1.get("shot_count", 0)) == 6
				and decals_after_1 >= 6
				and range_mgr != null and range_mgr.is_live_test_target_active()
				and controls_released,
			)
			var preview_hidden_after_live: bool = cmp_canvas != null and !cmp_canvas.show_preview
			core.set_dimension_value("vertical", 180.0)
			if cmp_panel != null:
				cmp_panel.refresh_preview_now()
			var preview_shown_on_diff: bool = cmp_canvas != null and cmp_canvas.show_preview
			_check(
				"Preview hidden after live fire with unchanged params and shown when params diverge",
				preview_hidden_after_live and preview_shown_on_diff,
			)
			weapon_mgr.apply_gunplay_preset(0)

			# Second real burst with Preset 4 (High Horizontal + Low FAS)
			weapon_mgr.apply_gunplay_preset(3)
			var live_started_2: bool = lab_hud.start_live_compare_shot()
			if live_started_2:
				await tester.test_completed
			var live_runs: Array[Dictionary] = lab_hud.get_compare_runs()
			var live_diff: Dictionary = RecoilTargetSimulator.compute_comparison(live_runs[0], live_runs[1])
			_check(
				"Two consecutive live-fire bursts produce real measurable recoil delta",
				live_started_2 and !live_runs[0].is_empty() and !live_runs[1].is_empty()
				and String(live_runs[0].get("source_label", "")) == "Live"
				and String(live_runs[1].get("source_label", "")) == "Live"
				and float(live_diff.get("mean_point_delta_m", 0.0)) > 0.05,
			)

			# Regression: Shot 1 dead-center bullseye + SIM vs LIVE 20-shot parity (Preset 1 @ 15m ADS)
			weapon_mgr.set_lab_rng_mode(GunplayProfile.LabRngMode.DETERMINISTIC_SEED)
			weapon_mgr.apply_gunplay_preset(0)
			lab_hud.set_compare_params(20, 15.0, 1.0)
			var parity_profile: GunplayProfile = weapon_mgr.get_active_gunplay_profile()
			var parity_sim: Dictionary = RecoilTargetSimulator.simulate(
				parity_profile,
				weapon_mgr.current_weapon.resources,
				20,
				15.0,
				1.0,
				weapon_mgr.shoot_manager.aim_ray_mode,
				"ParitySim",
			)
			var parity_started: bool = lab_hud.start_live_compare_shot()
			var parity_live: Dictionary = {}
			if parity_started:
				parity_live = await tester.test_completed
			var parity_diff: Dictionary = RecoilTargetSimulator.compute_comparison(parity_sim, parity_live)
			var sim_shot0: Vector2 = (parity_sim["impacts"] as Array[Vector2])[0]
			var live_shot0: Vector2 = (parity_live["impacts"] as Array[Vector2])[0] if !(parity_live.get("impacts", []) as Array).is_empty() else Vector2(99.0, 99.0)
			_check(
				"Shot 1 hits dead-center bullseye (< 0.001m) in ADS for both SIM and LIVE",
				sim_shot0.length() < 0.001 and live_shot0.length() < 0.001,
			)
			_check(
				"20-shot Preset 1 SIM vs LIVE parity is tight (mean < 0.02m, max < 0.03m @ 15m)",
				parity_started and int(parity_live.get("shot_count", 0)) == 20
				and float(parity_diff.get("mean_point_delta_m", 99.0)) < 0.02
				and float(parity_diff.get("max_point_delta_m", 99.0)) < 0.03,
			)

			# Regression: All Page-1 outer multipliers = 0% yields strictly zero ADS scatter (SIM & LIVE)
			parity_profile.outer_vertical_mult = 0.0
			parity_profile.outer_horizontal_mult = 0.0
			parity_profile.outer_gun_kick_mult = 0.0
			parity_profile.outer_fas_mult = 0.0
			parity_profile.outer_idle_sway_mult = 0.0
			parity_profile.outer_bob_mult = 0.0
			parity_profile.outer_visual_mult = 0.0
			lab_hud.set_compare_params(10, 15.0, 1.0)
			var zero_sim: Dictionary = RecoilTargetSimulator.simulate(
				parity_profile,
				weapon_mgr.current_weapon.resources,
				10,
				15.0,
				1.0,
				weapon_mgr.shoot_manager.aim_ray_mode,
				"ZeroSim",
			)
			var zero_started: bool = lab_hud.start_live_compare_shot()
			var zero_live: Dictionary = {}
			if zero_started:
				zero_live = await tester.test_completed
			var zero_sim_max_r: float = 0.0
			for pt: Vector2 in zero_sim["impacts"]:
				zero_sim_max_r = maxf(zero_sim_max_r, pt.length())
			var zero_live_max_r: float = 0.0
			for pt: Vector2 in zero_live.get("impacts", []):
				zero_live_max_r = maxf(zero_live_max_r, pt.length())
			_check(
				"All-zero Page-1 outer multipliers produce zero ADS scatter (< 0.001m) in SIM and LIVE",
				zero_started and int(zero_live.get("shot_count", 0)) == 10
				and zero_sim_max_r < 0.001 and zero_live_max_r < 0.001,
			)
			weapon_mgr.apply_gunplay_preset(0)

			# Move bob check: simulate_move_bob adds measurable shift when outer_bob_mult=1.0 and 0 shift when 0.0
			var bob_prof: GunplayProfile = weapon_mgr.get_active_gunplay_profile()
			bob_prof.outer_bob_mult = 1.0
			var sim_still: Dictionary = RecoilTargetSimulator.simulate(bob_prof, weapon_mgr.current_weapon.resources, 15, 15.0, 1.0, weapon_mgr.shoot_manager.aim_ray_mode, "Still", null, false)
			var sim_move: Dictionary = RecoilTargetSimulator.simulate(bob_prof, weapon_mgr.current_weapon.resources, 15, 15.0, 1.0, weapon_mgr.shoot_manager.aim_ray_mode, "Move", null, true)
			bob_prof.outer_bob_mult = 0.0
			var sim_move_zero_bob: Dictionary = RecoilTargetSimulator.simulate(bob_prof, weapon_mgr.current_weapon.resources, 15, 15.0, 1.0, weapon_mgr.shoot_manager.aim_ray_mode, "MoveZero", null, true)
			var bob_diff_on: float = float(RecoilTargetSimulator.compute_comparison(sim_still, sim_move).get("max_point_delta_m", 0.0))
			var bob_diff_off: float = float(RecoilTargetSimulator.compute_comparison(sim_still, sim_move_zero_bob).get("max_point_delta_m", 99.0))
			_check("Move bob shifts ADS impacts when outer_bob_mult=1.0 and has 0 shift when 0.0", bob_diff_on > 0.005 and bob_diff_off < 0.0001)
			weapon_mgr.apply_gunplay_preset(0)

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
