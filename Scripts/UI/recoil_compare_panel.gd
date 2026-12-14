class_name RecoilComparePanel
extends PanelContainer

## Left docked 2D metric comparison panel: distance/shots/stance bar,
## throttled (~30Hz) live theoretical preview, live A/B overlay, 3-burst
## Live RNG envelope test, and quantified H/W/R90/Avg-Delta metrics.

signal live_single_requested
signal live_envelope_requested
signal exit_live_board_requested

const PREVIEW_THROTTLE_SEC: float = 1.0 / 30.0

var shot_count: int = 30
var distance_m: float = 15.0
var ads_alpha: float = 1.0
var clear_decals_first: bool = false

var _weapon_manager: WeaponManager = null
var _shoot_manager: ShootManager = null
var _range_manager: RangeManager = null
var _canvas: RecoilCompareCanvas = null
var _prev_run: Dictionary = {}
var _curr_run: Dictionary = {}
var _preview_run: Dictionary = {}
var _run_seq: int = 0
var _preview_dirty: bool = false
var _preview_cooldown: float = 0.0

var _dist_btns: Dictionary = {}
var _shot_btns: Dictionary = {}
var _stance_btns: Dictionary = {}
var _view_btns: Dictionary = {}
var _envelope_btn: Button = null
var _restore_range_btn: Button = null
var _curr_lbl: Label = null
var _prev_lbl: Label = null
var _delta_lbl: Label = null


func setup(weapon_manager: WeaponManager, shoot_manager: ShootManager, range_manager: RangeManager, font: Font) -> void:
	_weapon_manager = weapon_manager
	_shoot_manager = shoot_manager
	_range_manager = range_manager
	_build_ui(font)
	refresh_preview_now()
	refresh_view()


func set_range_manager(range_manager: RangeManager) -> void:
	_range_manager = range_manager
	_sync_controls()


func _process(delta: float) -> void:
	if _preview_cooldown > 0.0:
		_preview_cooldown = maxf(0.0, _preview_cooldown - delta)
	if _preview_dirty and _preview_cooldown <= 0.0:
		refresh_preview_now()


func request_preview_refresh() -> void: _preview_dirty = true
func next_run_label() -> String:
	_run_seq += 1
	return "#%d %s" % [_run_seq, _weapon_manager.active_preset_name if _weapon_manager != null else "当前"]
func rollback_run_seq() -> void: _run_seq = maxi(_run_seq - 1, 0)
func get_runs() -> Array[Dictionary]: return [_prev_run, _curr_run]
func get_preview_run() -> Dictionary: return _preview_run


func refresh_preview_now() -> void:
	_preview_dirty = false
	_preview_cooldown = PREVIEW_THROTTLE_SEC
	if _weapon_manager == null:
		return
	var p: GunplayProfile = _weapon_manager.get_active_gunplay_profile()
	var res: WeaponResource = _weapon_manager.current_weapon.resources if _weapon_manager.current_weapon != null else null
	var aim_mode: ShootManager.AimRayMode = _shoot_manager.aim_ray_mode if _shoot_manager != null else ShootManager.AimRayMode.TRUE_OPTIC_MUZZLE
	_preview_run = (
		RecoilTargetSimulator.simulate_envelope(p, res, shot_count, distance_m, ads_alpha, aim_mode, 3, "实时预览")
		if (p != null and !p.is_deterministic_seed())
		else RecoilTargetSimulator.simulate(p, res, shot_count, distance_m, ads_alpha, aim_mode, "实时预览")
	)
	if _canvas != null:
		_canvas.set_preview_run(_preview_run)
	_update_metrics_labels()


func set_params(p_shots: int, p_distance: float, p_ads_alpha: float = 1.0) -> void:
	shot_count = clampi(p_shots, 1, 60)
	distance_m = clampf(p_distance, 5.0, 54.0)
	ads_alpha = clampf(p_ads_alpha, 0.0, 1.0)
	_sync_controls()
	refresh_preview_now()


func record_run(result: Dictionary) -> void:
	if result.is_empty():
		return
	_prev_run = _curr_run
	_curr_run = result
	refresh_view()


func trigger_simulated_snapshot() -> Dictionary:
	if _weapon_manager == null:
		return {}
	var p: GunplayProfile = _weapon_manager.get_active_gunplay_profile()
	var res: WeaponResource = _weapon_manager.current_weapon.resources if _weapon_manager.current_weapon != null else null
	var aim_mode: ShootManager.AimRayMode = _shoot_manager.aim_ray_mode if _shoot_manager != null else ShootManager.AimRayMode.TRUE_OPTIC_MUZZLE
	var result: Dictionary = RecoilTargetSimulator.simulate(p, res, shot_count, distance_m, ads_alpha, aim_mode, next_run_label())
	record_run(result)
	return result


func clear_runs() -> void:
	_prev_run = {}
	_curr_run = {}
	_run_seq = 0
	refresh_view()


func refresh_view() -> void:
	if _canvas != null:
		_canvas.set_runs(_prev_run, _curr_run)
		_canvas.set_preview_run(_preview_run)
	_sync_controls()
	_update_metrics_labels()


func _build_ui(font: Font) -> void:
	var root_box: VBoxContainer = VBoxContainer.new()
	root_box.add_theme_constant_override("separation", 6)

	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 4)
	var title: Label = RecoilLabTheme.make_label("2D 落点对比画布", 12, Color.WHITE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	_restore_range_btn = RecoilLabTheme.make_button("退测试靶", 21.0)
	_restore_range_btn.visible = false
	_restore_range_btn.pressed.connect(func() -> void: exit_live_board_requested.emit())
	header.add_child(_restore_range_btn)
	var clear_btn: Button = RecoilLabTheme.make_button("清空", 21.0)
	clear_btn.pressed.connect(clear_runs)
	header.add_child(clear_btn)
	root_box.add_child(header)

	var cfg_row: HBoxContainer = HBoxContainer.new()
	cfg_row.add_theme_constant_override("separation", 4)
	for d: float in [15.0, 25.0, 40.0]:
		var btn: Button = RecoilLabTheme.make_button("%.0fm" % d, 21.0)
		btn.pressed.connect(func() -> void: set_params(shot_count, d, ads_alpha))
		cfg_row.add_child(btn)
		_dist_btns[d] = btn
	for s: int in [10, 20, 30]:
		var btn: Button = RecoilLabTheme.make_button("%d发" % s, 21.0)
		btn.pressed.connect(func() -> void: set_params(s, distance_m, ads_alpha))
		cfg_row.add_child(btn)
		_shot_btns[s] = btn
	for st: Dictionary in [{ "a": 1.0, "t": "ADS" }, { "a": 0.0, "t": "腰射" }]:
		var a_val: float = float(st["a"])
		var btn: Button = RecoilLabTheme.make_button(String(st["t"]), 21.0)
		btn.pressed.connect(func() -> void: set_params(shot_count, distance_m, a_val))
		cfg_row.add_child(btn)
		_stance_btns[a_val] = btn
	root_box.add_child(cfg_row)

	var act_row: HBoxContainer = HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 5)
	var live_btn: Button = RecoilLabTheme.make_button("▶ 实弹对比打靶", 26.0)
	live_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	RecoilLabTheme.style_toggle(live_btn, true, RecoilLabTheme.COLOR_ACCENT)
	live_btn.pressed.connect(func() -> void: live_single_requested.emit())
	act_row.add_child(live_btn)
	_envelope_btn = RecoilLabTheme.make_button("⚡ 连测3梭包络", 26.0)
	_envelope_btn.pressed.connect(func() -> void: live_envelope_requested.emit())
	act_row.add_child(_envelope_btn)
	var snap_btn: Button = RecoilLabTheme.make_button("模拟快照", 26.0)
	snap_btn.pressed.connect(trigger_simulated_snapshot)
	act_row.add_child(snap_btn)
	root_box.add_child(act_row)

	var view_row: HBoxContainer = HBoxContainer.new()
	view_row.add_theme_constant_override("separation", 4)
	for vm: Dictionary in [
		{ "m": RecoilCompareCanvas.ViewMode.OVERLAY, "t": "重叠" },
		{ "m": RecoilCompareCanvas.ViewMode.LATEST_ONLY, "t": "仅最新" },
		{ "m": RecoilCompareCanvas.ViewMode.PREV_ONLY, "t": "仅上次" },
	]:
		var mode_val: RecoilCompareCanvas.ViewMode = vm["m"] as RecoilCompareCanvas.ViewMode
		var btn: Button = RecoilLabTheme.make_button(String(vm["t"]), 20.0)
		btn.pressed.connect(func() -> void: _canvas.set_view_mode(mode_val); _sync_controls())
		view_row.add_child(btn)
		_view_btns[mode_val] = btn
	var preview_chk: CheckBox = CheckBox.new()
	preview_chk.text = "实时预览"
	preview_chk.button_pressed = true
	preview_chk.focus_mode = Control.FOCUS_NONE
	preview_chk.toggled.connect(func(on: bool) -> void: _canvas.set_show_preview(on))
	view_row.add_child(preview_chk)
	var clear_chk: CheckBox = CheckBox.new()
	clear_chk.text = "打前清孔"
	clear_chk.focus_mode = Control.FOCUS_NONE
	clear_chk.toggled.connect(func(on: bool) -> void: clear_decals_first = on)
	view_row.add_child(clear_chk)
	root_box.add_child(view_row)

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
	if _canvas != null:
		for m_v: Variant in _view_btns.keys():
			RecoilLabTheme.style_toggle(_view_btns[m_v] as Button, _canvas.view_mode == m_v, RecoilLabTheme.COLOR_ACCENT)
	if _envelope_btn != null:
		RecoilLabTheme.style_toggle(_envelope_btn, _weapon_manager != null and !_weapon_manager.is_deterministic_seed(), RecoilLabTheme.COLOR_LIVE_RNG)
	if _restore_range_btn != null:
		_restore_range_btn.visible = _range_manager != null and _range_manager.is_live_test_target_active()


func _update_metrics_labels() -> void:
	if _curr_lbl == null:
		return
	if _curr_run.is_empty():
		var ps: Dictionary = _preview_run.get("stats", {})
		_curr_lbl.text = "● 实时理论预览 | %d发@%.0fm(%s) | H %.2fm · W %.2fm · R90 %.2fm" % [shot_count, distance_m, "ADS" if ads_alpha >= 0.5 else "腰射", float(ps.get("height_span_m", 0.0)), float(ps.get("width_span_m", 0.0)), float(ps.get("r90_m", 0.0))]
	else:
		var cs: Dictionary = _curr_run["stats"]
		_curr_lbl.text = "● 最新[%s] %s | H %.2fm · W %.2fm · R90 %.2fm" % [String(_curr_run.get("source_label", "真实")), String(_curr_run.get("label", "")), float(cs.get("height_span_m", 0.0)), float(cs.get("width_span_m", 0.0)), float(cs.get("r90_m", 0.0))]

	if _prev_run.is_empty():
		_prev_lbl.text = "● 上次: 无（实弹连射两次自动叠图对比）"
	else:
		var prev_s: Dictionary = _prev_run["stats"]
		_prev_lbl.text = "● 上次[%s] %s | H %.2fm · W %.2fm · R90 %.2fm" % [String(_prev_run.get("source_label", "真实")), String(_prev_run.get("label", "")), float(prev_s.get("height_span_m", 0.0)), float(prev_s.get("width_span_m", 0.0)), float(prev_s.get("r90_m", 0.0))]

	if !_curr_run.is_empty() and bool(_curr_run.get("is_envelope", false)):
		var es: Dictionary = _curr_run.get("envelope_stats", {})
		_delta_lbl.text = "包络(%d梭): 均值 H %.2fm / W %.2fm · 逐发均扩散 %.3fm (最大 %.3fm)" % [int(es.get("burst_count", 3)), float(es.get("mean_height_m", 0.0)), float(es.get("mean_width_m", 0.0)), float(es.get("mean_shot_spread_m", 0.0)), float(es.get("max_shot_spread_m", 0.0))]
	elif !_prev_run.is_empty() and !_curr_run.is_empty():
		var diff: Dictionary = RecoilTargetSimulator.compute_comparison(_prev_run, _curr_run)
		_delta_lbl.text = "A/B 差异: ΔH %+.2fm · ΔW %+.2fm · 逐发均偏 %.3fm (最大 %.3fm)" % [float(diff.get("delta_height_m", 0.0)), float(diff.get("delta_width_m", 0.0)), float(diff.get("mean_point_delta_m", 0.0)), float(diff.get("max_point_delta_m", 0.0))]
	elif !_preview_run.is_empty() and bool(_preview_run.get("is_envelope", false)):
		var pes: Dictionary = _preview_run.get("envelope_stats", {})
		_delta_lbl.text = "Live RNG 3梭理论包络: 逐发均扩散 %.3fm · 最大 %.3fm" % [float(pes.get("mean_shot_spread_m", 0.0)), float(pes.get("max_shot_spread_m", 0.0))]
	else:
		_delta_lbl.text = "虚线层随滑块 30Hz 联动刷新 · 拖动 Visual Recoil 验证零弹道漂移"
