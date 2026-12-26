class_name RecoilComparePanel
extends PanelContainer

## Left docked 2D metric comparison panel organized into 3 semantic blocks:
##   1. Test Setup (Dist / Shots segmented groups + Stance / Move Bob / Clear Decals)
##   2. Actions (Live Fire Test / Sim Snap)
##   3. Canvas View (Overlay/Latest/Prev + Live Preview + Trajectory/Hit-to-Hit)

signal live_single_requested
signal exit_live_board_requested

const PREVIEW_THROTTLE_SEC: float = 1.0 / 30.0

var shot_count: int = 30
var distance_m: float = 15.0
var ads_alpha: float = 1.0
var simulate_move_bob: bool = false
var clear_decals_first: bool = false

var _weapon_manager: WeaponManager = null
var _shoot_manager: ShootManager = null
var _range_manager: RangeManager = null
var _canvas: RecoilCompareCanvas = null
var _prev_run: Dictionary = {}
var _curr_run: Dictionary = {}
var _preview_run: Dictionary = {}
var _recorded_sig: String = ""
var _run_seq: int = 0
var _preview_dirty: bool = false
var _preview_cooldown: float = 0.0

var _title_lbl: Label = null
var _dist_lbl: Label = null
var _shots_lbl: Label = null
var _style_lbl: Label = null
var _clear_btn: Button = null
var _live_btn: Button = null
var _snap_btn: Button = null
var _move_chk: CheckBox = null
var _clear_chk: CheckBox = null
var _preview_chk: CheckBox = null
var _dist_btns: Dictionary = {}
var _shot_btns: Dictionary = {}
var _stance_btns: Dictionary = {}
var _view_btns: Dictionary = {}
var _style_btns: Dictionary = {}
var _restore_range_btn: Button = null
var _curr_lbl: Label = null
var _prev_lbl: Label = null
var _delta_lbl: Label = null


func setup(weapon_manager: WeaponManager, shoot_manager: ShootManager, range_manager: RangeManager, font: Font) -> void:
	_weapon_manager = weapon_manager
	_shoot_manager = shoot_manager
	_range_manager = range_manager
	_build_ui(font)
	apply_locale()
	refresh_preview_now()
	refresh_view()


func apply_locale() -> void:
	if _title_lbl != null: _title_lbl.text = RecoilLabL10n.t("cmp_title")
	if _dist_lbl != null: _dist_lbl.text = RecoilLabL10n.t("cmp_dist_lbl")
	if _shots_lbl != null: _shots_lbl.text = RecoilLabL10n.t("cmp_shots_lbl")
	if _style_lbl != null: _style_lbl.text = RecoilLabL10n.t("cmp_style_lbl")
	if _restore_range_btn != null: _restore_range_btn.text = RecoilLabL10n.t("cmp_exit_board")
	if _clear_btn != null: _clear_btn.text = RecoilLabL10n.t("cmp_clear")
	if _stance_btns.has(0.0): (_stance_btns[0.0] as Button).text = RecoilLabL10n.t("cmp_hipfire")
	if _move_chk != null:
		_move_chk.text = RecoilLabL10n.t("cmp_move_bob")
		_move_chk.tooltip_text = RecoilLabL10n.t("cmp_move_bob_tip")
	if _clear_chk != null: _clear_chk.text = RecoilLabL10n.t("cmp_chk_clear")
	if _live_btn != null: _live_btn.text = RecoilLabL10n.t("cmp_live_fire")
	if _snap_btn != null: _snap_btn.text = RecoilLabL10n.t("cmp_snapshot")
	var vkeys: Dictionary = {
		RecoilCompareCanvas.ViewMode.OVERLAY: "cmp_view_overlay",
		RecoilCompareCanvas.ViewMode.LATEST_ONLY: "cmp_view_latest",
		RecoilCompareCanvas.ViewMode.PREV_ONLY: "cmp_view_prev",
	}
	for m_v: Variant in vkeys.keys():
		if _view_btns.has(m_v): (_view_btns[m_v] as Button).text = RecoilLabL10n.t(String(vkeys[m_v]))
	var skeys: Dictionary = {
		RecoilCompareCanvas.CompareStyle.TRAJECTORY_ONLY: "cmp_style_trajectory",
		RecoilCompareCanvas.CompareStyle.INDIVIDUAL_HITS: "cmp_style_hits",
	}
	for s_v: Variant in skeys.keys():
		if _style_btns.has(s_v): (_style_btns[s_v] as Button).text = RecoilLabL10n.t(String(skeys[s_v]))
	if _preview_chk != null: _preview_chk.text = RecoilLabL10n.t("cmp_chk_preview")
	if _canvas != null: _canvas.queue_redraw()
	_update_metrics_labels()


func set_range_manager(range_manager: RangeManager) -> void:
	_range_manager = range_manager; _sync_controls()

func _process(delta: float) -> void:
	if _preview_cooldown > 0.0: _preview_cooldown = maxf(0.0, _preview_cooldown - delta)
	if _preview_dirty and _preview_cooldown <= 0.0: refresh_preview_now()

func request_preview_refresh() -> void: _preview_dirty = true
func next_run_label() -> String:
	_run_seq += 1
	return "#%d %s" % [_run_seq, _weapon_manager.active_preset_name if _weapon_manager != null else RecoilLabL10n.pick("Current", "当前")]
func rollback_run_seq() -> void: _run_seq = maxi(_run_seq - 1, 0)
func get_runs() -> Array[Dictionary]: return [_prev_run, _curr_run]
func get_preview_run() -> Dictionary: return _preview_run
func get_compare_canvas() -> RecoilCompareCanvas: return _canvas
func get_compare_style() -> RecoilCompareCanvas.CompareStyle: return _canvas.compare_style if _canvas != null else RecoilCompareCanvas.CompareStyle.TRAJECTORY_ONLY
func set_compare_style(style: RecoilCompareCanvas.CompareStyle) -> void:
	if _canvas != null: _canvas.set_compare_style(style)
	_sync_controls()


func refresh_preview_now() -> void:
	_preview_dirty = false
	_preview_cooldown = PREVIEW_THROTTLE_SEC
	if _weapon_manager == null: return
	var p: GunplayProfile = _weapon_manager.get_active_gunplay_profile()
	var res: WeaponResource = _weapon_manager.current_weapon.resources if _weapon_manager.current_weapon != null else null
	var aim_mode: ShootManager.AimRayMode = _shoot_manager.aim_ray_mode if _shoot_manager != null else ShootManager.AimRayMode.TRUE_OPTIC_MUZZLE
	_preview_run = RecoilTargetSimulator.simulate(p, res, shot_count, distance_m, ads_alpha, aim_mode, RecoilLabL10n.t("cmp_chk_preview"), null, simulate_move_bob)
	if _canvas != null:
		_canvas.set_preview_run(_preview_run)
		_sync_preview_visibility()
	_update_metrics_labels()


func set_params(p_shots: int, p_distance: float, p_ads_alpha: float = 1.0) -> void:
	shot_count = clampi(p_shots, 1, 60)
	distance_m = clampf(p_distance, 5.0, 54.0)
	ads_alpha = clampf(p_ads_alpha, 0.0, 1.0)
	_sync_controls()
	refresh_preview_now()


func record_run(result: Dictionary) -> void:
	if result.is_empty(): return
	_prev_run = _curr_run; _curr_run = result; _recorded_sig = _compute_param_signature(); refresh_view()

func trigger_simulated_snapshot() -> Dictionary:
	if _weapon_manager == null: return {}
	var p: GunplayProfile = _weapon_manager.get_active_gunplay_profile()
	var res: WeaponResource = _weapon_manager.current_weapon.resources if _weapon_manager.current_weapon != null else null
	var aim_mode: ShootManager.AimRayMode = _shoot_manager.aim_ray_mode if _shoot_manager != null else ShootManager.AimRayMode.TRUE_OPTIC_MUZZLE
	var result: Dictionary = RecoilTargetSimulator.simulate(p, res, shot_count, distance_m, ads_alpha, aim_mode, next_run_label(), null, simulate_move_bob)
	record_run(result); return result

func clear_runs() -> void:
	_prev_run = {}; _curr_run = {}; _recorded_sig = ""; _run_seq = 0; refresh_view()

func refresh_view() -> void:
	if _canvas != null:
		_canvas.set_runs(_prev_run, _curr_run)
		_canvas.set_preview_run(_preview_run)
		_sync_preview_visibility()
	_sync_controls()
	_update_metrics_labels()


func _compute_param_signature() -> String:
	var p: GunplayProfile = _weapon_manager.get_active_gunplay_profile() if _weapon_manager != null else null
	var res: WeaponResource = _weapon_manager.current_weapon.resources if (_weapon_manager != null and _weapon_manager.current_weapon != null) else null
	var wid: int = res.weapon_id if res != null else -1
	var eye: float = res.ads_eye_distance if res != null else 0.0
	return "%d|%.2f|%.2f|%d|%d|%.4f|%s" % [shot_count, distance_m, ads_alpha, 1 if simulate_move_bob else 0, wid, eye, var_to_str(p.to_dict()) if p != null else ""]


func _sync_preview_visibility() -> void:
	if _canvas == null: return
	var want: bool = _preview_chk == null or _preview_chk.button_pressed
	if !want or _curr_run.is_empty() or _recorded_sig == "":
		_canvas.set_show_preview(want); return
	if _compute_param_signature() == _recorded_sig:
		_canvas.set_show_preview(false); return
	var same_cfg: bool = int(_curr_run.get("shot_count", -1)) == int(_preview_run.get("shot_count", -2)) and is_equal_approx(float(_curr_run.get("distance_m", -1.0)), float(_preview_run.get("distance_m", -2.0))) and is_equal_approx(float(_curr_run.get("ads_alpha", -1.0)), float(_preview_run.get("ads_alpha", -2.0))) and bool(_curr_run.get("move_bob", false)) == bool(_preview_run.get("move_bob", false))
	var max_d: float = float(RecoilTargetSimulator.compute_comparison(_curr_run, _preview_run).get("max_point_delta_m", 0.0)) if !_preview_run.is_empty() else 0.0
	_canvas.set_show_preview(!same_cfg or max_d > 0.005)


func _build_ui(font: Font) -> void:
	var root_box: VBoxContainer = VBoxContainer.new()
	root_box.add_theme_constant_override("separation", 6)

	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	_title_lbl = RecoilLabTheme.make_label(RecoilLabL10n.t("cmp_title"), 12, Color.WHITE)
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(_title_lbl)
	_restore_range_btn = RecoilLabTheme.make_button(RecoilLabL10n.t("cmp_exit_board"), 23.0)
	_restore_range_btn.custom_minimum_size = Vector2(74.0, 23.0); _restore_range_btn.clip_text = true; _restore_range_btn.visible = false
	_restore_range_btn.pressed.connect(func() -> void: exit_live_board_requested.emit()); h.add_child(_restore_range_btn)
	_clear_btn = RecoilLabTheme.make_button(RecoilLabL10n.t("cmp_clear"), 23.0)
	_clear_btn.custom_minimum_size = Vector2(52.0, 23.0); _clear_btn.clip_text = true
	_clear_btn.pressed.connect(clear_runs); h.add_child(_clear_btn); root_box.add_child(h)

	# Block 1A: Distance | Shots segmented groups
	var range_row: HBoxContainer = HBoxContainer.new(); range_row.add_theme_constant_override("separation", 6)
	_dist_lbl = RecoilLabTheme.make_label(RecoilLabL10n.t("cmp_dist_lbl"), 10, RecoilLabTheme.COLOR_MUTED); _dist_lbl.custom_minimum_size = Vector2(30.0, 0.0); range_row.add_child(_dist_lbl)
	var dist_grp: HBoxContainer = RecoilLabTheme.make_segment_group(range_row, true)
	for d: float in [15.0, 25.0, 40.0]:
		var btn: Button = RecoilLabTheme.make_button("%.0fm" % d, 23.0); btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL; btn.clip_text = true
		btn.pressed.connect(func() -> void: set_params(shot_count, d, ads_alpha)); dist_grp.add_child(btn); _dist_btns[d] = btn
	RecoilLabTheme.make_vsep(range_row)
	_shots_lbl = RecoilLabTheme.make_label(RecoilLabL10n.t("cmp_shots_lbl"), 10, RecoilLabTheme.COLOR_MUTED); _shots_lbl.custom_minimum_size = Vector2(34.0, 0.0); range_row.add_child(_shots_lbl)
	var shot_grp: HBoxContainer = RecoilLabTheme.make_segment_group(range_row, true)
	for s: int in [10, 20, 30]:
		var btn: Button = RecoilLabTheme.make_button("%d" % s, 23.0); btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL; btn.clip_text = true
		btn.pressed.connect(func() -> void: set_params(s, distance_m, ads_alpha)); shot_grp.add_child(btn); _shot_btns[s] = btn
	root_box.add_child(range_row)

	# Block 1B: Stance segmented group | independent options CheckBoxes
	var opts_row: HBoxContainer = HBoxContainer.new(); opts_row.add_theme_constant_override("separation", 6)
	var stance_grp: HBoxContainer = RecoilLabTheme.make_segment_group(opts_row, false)
	for st: Dictionary in [{ "a": 1.0, "t": "ADS" }, { "a": 0.0, "t": RecoilLabL10n.t("cmp_hipfire") }]:
		var a_val: float = float(st["a"])
		var btn: Button = RecoilLabTheme.make_button(String(st["t"]), 23.0); btn.custom_minimum_size = Vector2(46.0, 23.0); btn.clip_text = true
		btn.pressed.connect(func() -> void: set_params(shot_count, distance_m, a_val)); stance_grp.add_child(btn); _stance_btns[a_val] = btn
	RecoilLabTheme.make_vsep(opts_row)
	_move_chk = CheckBox.new(); _move_chk.text = RecoilLabL10n.t("cmp_move_bob"); _move_chk.tooltip_text = RecoilLabL10n.t("cmp_move_bob_tip")
	_move_chk.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _move_chk.focus_mode = Control.FOCUS_NONE
	_move_chk.toggled.connect(func(on: bool) -> void: simulate_move_bob = on; refresh_preview_now()); opts_row.add_child(_move_chk)
	_clear_chk = CheckBox.new(); _clear_chk.text = RecoilLabL10n.t("cmp_chk_clear")
	_clear_chk.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _clear_chk.focus_mode = Control.FOCUS_NONE
	_clear_chk.toggled.connect(func(on: bool) -> void: clear_decals_first = on); opts_row.add_child(_clear_chk); root_box.add_child(opts_row)

	# Block 2: Primary test actions
	var act_row: HBoxContainer = HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 5)
	_live_btn = RecoilLabTheme.make_button(RecoilLabL10n.t("cmp_live_fire"), 26.0)
	_live_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _live_btn.clip_text = true
	RecoilLabTheme.style_toggle(_live_btn, true, RecoilLabTheme.COLOR_ACCENT)
	_live_btn.pressed.connect(func() -> void: live_single_requested.emit())
	act_row.add_child(_live_btn)
	_snap_btn = RecoilLabTheme.make_button(RecoilLabL10n.t("cmp_snapshot"), 26.0)
	_snap_btn.custom_minimum_size = Vector2(82.0, 26.0); _snap_btn.clip_text = true
	_snap_btn.pressed.connect(trigger_simulated_snapshot)
	act_row.add_child(_snap_btn)
	root_box.add_child(act_row)

	RecoilLabTheme.make_separator(root_box)

	# Block 3A: Layer filter segmented group | Live Preview CheckBox
	var view_row: HBoxContainer = HBoxContainer.new(); view_row.add_theme_constant_override("separation", 6)
	var view_grp: HBoxContainer = RecoilLabTheme.make_segment_group(view_row, false)
	for vm: Dictionary in [
		{ "m": RecoilCompareCanvas.ViewMode.OVERLAY, "k": "cmp_view_overlay" },
		{ "m": RecoilCompareCanvas.ViewMode.LATEST_ONLY, "k": "cmp_view_latest" },
		{ "m": RecoilCompareCanvas.ViewMode.PREV_ONLY, "k": "cmp_view_prev" },
	]:
		var mode_val: RecoilCompareCanvas.ViewMode = vm["m"] as RecoilCompareCanvas.ViewMode
		var btn: Button = RecoilLabTheme.make_button(RecoilLabL10n.t(String(vm["k"])), 23.0)
		btn.custom_minimum_size = Vector2(58.0, 23.0); btn.clip_text = true
		btn.pressed.connect(func() -> void: _canvas.set_view_mode(mode_val); _sync_controls())
		view_grp.add_child(btn); _view_btns[mode_val] = btn
	RecoilLabTheme.make_vsep(view_row)
	_preview_chk = CheckBox.new()
	_preview_chk.text = RecoilLabL10n.t("cmp_chk_preview")
	_preview_chk.button_pressed = true
	_preview_chk.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _preview_chk.focus_mode = Control.FOCUS_NONE
	_preview_chk.toggled.connect(func(_on: bool) -> void: _sync_preview_visibility())
	view_row.add_child(_preview_chk)
	root_box.add_child(view_row)

	# Block 3B: Comparison style segmented pair
	var style_row: HBoxContainer = HBoxContainer.new(); style_row.add_theme_constant_override("separation", 6)
	_style_lbl = RecoilLabTheme.make_label(RecoilLabL10n.t("cmp_style_lbl"), 10, RecoilLabTheme.COLOR_MUTED); _style_lbl.custom_minimum_size = Vector2(34.0, 0.0); style_row.add_child(_style_lbl)
	var style_grp: HBoxContainer = RecoilLabTheme.make_segment_group(style_row, true)
	for st_item: Dictionary in [
		{ "s": RecoilCompareCanvas.CompareStyle.TRAJECTORY_ONLY, "k": "cmp_style_trajectory" },
		{ "s": RecoilCompareCanvas.CompareStyle.INDIVIDUAL_HITS, "k": "cmp_style_hits" },
	]:
		var style_val: RecoilCompareCanvas.CompareStyle = st_item["s"] as RecoilCompareCanvas.CompareStyle
		var btn: Button = RecoilLabTheme.make_button(RecoilLabL10n.t(String(st_item["k"])), 23.0)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL; btn.clip_text = true
		btn.pressed.connect(func() -> void: set_compare_style(style_val))
		style_grp.add_child(btn); _style_btns[style_val] = btn
	root_box.add_child(style_row)

	_canvas = RecoilCompareCanvas.new()
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.custom_minimum_size = Vector2(300.0, 320.0)
	_canvas.set_font(font)
	root_box.add_child(_canvas)

	_curr_lbl = RecoilLabTheme.make_label("", 10, RecoilCompareCanvas.COLOR_LATEST)
	_prev_lbl = RecoilLabTheme.make_label("", 10, RecoilCompareCanvas.COLOR_PREV)
	_delta_lbl = RecoilLabTheme.make_label("", 10, RecoilCompareCanvas.COLOR_PREVIEW)
	for lbl: Label in [_curr_lbl, _prev_lbl, _delta_lbl]:
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		root_box.add_child(lbl)
	add_child(root_box)


func _sync_controls() -> void:
	for d_v: Variant in _dist_btns.keys():
		RecoilLabTheme.style_toggle(_dist_btns[d_v] as Button, is_equal_approx(float(d_v), distance_m), RecoilLabTheme.COLOR_ACCENT)
	for s_v: Variant in _shot_btns.keys():
		RecoilLabTheme.style_toggle(_shot_btns[s_v] as Button, int(s_v) == shot_count, RecoilLabTheme.COLOR_ACCENT)
	for a_v: Variant in _stance_btns.keys():
		RecoilLabTheme.style_toggle(_stance_btns[a_v] as Button, (float(a_v) >= 0.5) == (ads_alpha >= 0.5), RecoilLabTheme.COLOR_ACCENT)
	if _move_chk != null: _move_chk.set_pressed_no_signal(simulate_move_bob)
	if _canvas != null:
		for m_v: Variant in _view_btns.keys():
			RecoilLabTheme.style_toggle(_view_btns[m_v] as Button, _canvas.view_mode == m_v, RecoilLabTheme.COLOR_ACCENT)
		for st_v: Variant in _style_btns.keys():
			RecoilLabTheme.style_toggle(_style_btns[st_v] as Button, _canvas.compare_style == st_v, RecoilLabTheme.COLOR_ACCENT)
	if _restore_range_btn != null:
		_restore_range_btn.visible = _range_manager != null and _range_manager.is_live_test_target_active()


func _update_metrics_labels() -> void:
	if _curr_lbl == null: return
	var def_src: String = RecoilLabL10n.pick("Live", "真实")
	if _curr_run.is_empty():
		var ps: Dictionary = _preview_run.get("stats", {})
		_curr_lbl.text = RecoilLabL10n.fmt("cmp_curr_preview", [shot_count, distance_m, "ADS" if ads_alpha >= 0.5 else RecoilLabL10n.t("cmp_hipfire"), float(ps.get("height_span_m", 0.0)), float(ps.get("width_span_m", 0.0)), float(ps.get("r90_m", 0.0))])
	else:
		var cs: Dictionary = _curr_run["stats"]
		_curr_lbl.text = RecoilLabL10n.fmt("cmp_curr_run", [String(_curr_run.get("source_label", def_src)), String(_curr_run.get("label", "")), float(cs.get("height_span_m", 0.0)), float(cs.get("width_span_m", 0.0)), float(cs.get("r90_m", 0.0))])
	if _prev_run.is_empty(): _prev_lbl.text = RecoilLabL10n.t("cmp_prev_none")
	else:
		var prev_s: Dictionary = _prev_run["stats"]
		_prev_lbl.text = RecoilLabL10n.fmt("cmp_prev_run", [String(_prev_run.get("source_label", def_src)), String(_prev_run.get("label", "")), float(prev_s.get("height_span_m", 0.0)), float(prev_s.get("width_span_m", 0.0)), float(prev_s.get("r90_m", 0.0))])
	if !_prev_run.is_empty() and !_curr_run.is_empty():
		var diff: Dictionary = RecoilTargetSimulator.compute_comparison(_prev_run, _curr_run)
		_delta_lbl.text = RecoilLabL10n.fmt("cmp_delta_ab", [float(diff.get("delta_height_m", 0.0)), float(diff.get("delta_width_m", 0.0)), float(diff.get("mean_point_delta_m", 0.0)), float(diff.get("max_point_delta_m", 0.0))])
	else:
		_delta_lbl.text = RecoilLabL10n.t("cmp_delta_hint")
