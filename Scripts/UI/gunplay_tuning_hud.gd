class_name GunplayTuningHUD
extends CanvasLayer

## Minimalist Debug Inspector (Tab) + Compact Top Debug Telemetry Strip.
## Unified flat charcoal debug aesthetic across presets, recoil/ballistics,
## optic eye-relief & sway, and range module switching.

var is_panel_open: bool = false

var _weapon_manager: WeaponManager = null
var _shoot_manager: ShootManager = null
var _camera_holder: CameraHolder = null
var _hud: HUD = null
var _range_manager: RangeManager = null
var _is_syncing_ui: bool = false

var _font: SystemFont = null
var _theme: Theme = null

# Top status strip nodes
var _badge_accent: ColorRect = null
var _badge_title: Label = null
var _badge_metrics: Label = null

# Drawer nodes
var _drawer: PanelContainer = null
var _weapon_buttons: Dictionary = {}
var _preset_buttons: Array[Button] = []
var _preset_colors: Array[Color] = []
var _slider_bindings: Array[Dictionary] = []
var _pattern_group_box: VBoxContainer = null

var _recoil_fixed_btn: Button = null
var _recoil_random_btn: Button = null
var _pattern_decouple_chk: CheckBox = null

var _ads_toggle_chk: CheckBox = null

var _range_clean_btn: Button = null
var _range_dummy_btn: Button = null
var _range_bullseye_chk: CheckBox = null
var _range_dummies_chk: CheckBox = null
var _range_props_chk: CheckBox = null
var _revive_dummies_btn: Button = null

var _aim_true_btn: Button = null
var _aim_center_btn: Button = null
var _inf_ammo_chk: CheckBox = null
var _inst_reload_chk: CheckBox = null
var _decal_count_label: Label = null
var _player_debug_chk: CheckBox = null

# Docked recoil comparison panel nodes & state
var _compare_panel: PanelContainer = null
var _compare_toggle_btn: Button = null
var _compare_panel_enabled: bool = true
var _compare_canvas: RecoilCompareCanvas = null
var _compare_shot_slider: HSlider = null
var _compare_shot_val: Label = null
var _compare_dist_slider: HSlider = null
var _compare_dist_val: Label = null
var _compare_ads_btn: Button = null
var _compare_hip_btn: Button = null
var _compare_view_overlay_btn: Button = null
var _compare_view_latest_btn: Button = null
var _compare_view_prev_btn: Button = null
var _compare_traj_chk: CheckBox = null
var _compare_delta_chk: CheckBox = null
var _compare_clear_decals_chk: CheckBox = null
var _compare_restore_range_btn: Button = null
var _compare_curr_lbl: Label = null
var _compare_prev_lbl: Label = null
var _compare_diff_lbl: Label = null

var _live_tester: LiveRecoilTester = null
var _compare_shot_count: int = 30
var _compare_distance_m: float = 15.0
var _compare_ads_alpha: float = 1.0
var _compare_clear_decals_first: bool = false
var _compare_run_seq: int = 0
var _compare_prev_run: Dictionary = {}
var _compare_curr_run: Dictionary = {}


func _ready() -> void:
	layer = 2
	_weapon_manager = get_node_or_null("%WeaponManager") as WeaponManager
	_shoot_manager = get_node_or_null("%ShootManager") as ShootManager
	_camera_holder = get_node_or_null("%CameraHolder") as CameraHolder
	_hud = get_node_or_null("%HUD") as HUD

	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["Consolas", "Cascadia Mono", "Microsoft YaHei UI", "Microsoft YaHei", "Segoe UI", "Sans-Serif"])
	_theme = _build_debug_theme()

	_build_corner_badge()
	_build_tuning_drawer()
	_build_compare_panel()
	_resolve_range_manager()
	_setup_live_tester()
	_connect_signals()
	_sync_ui_from_state()
	_refresh_badge()
	_refresh_compare_panel()


func _setup_live_tester() -> void:
	_live_tester = LiveRecoilTester.new()
	_live_tester.name = "LiveRecoilTester"
	add_child(_live_tester)
	_live_tester.configure(_weapon_manager, _shoot_manager, _camera_holder, _range_manager)
	_live_tester.test_completed.connect(_on_live_test_completed)
	_live_tester.test_aborted.connect(_on_live_test_aborted)
	_live_tester.shot_progress.connect(_on_live_shot_progress)


func _resolve_range_manager() -> void:
	if _range_manager != null and is_instance_valid(_range_manager):
		return
	if !is_inside_tree():
		return
	var rm: RangeManager = get_tree().get_first_node_in_group(&"range_manager") as RangeManager
	if rm != null:
		_range_manager = rm
		if !_range_manager.range_config_changed.is_connected(_on_range_config_changed):
			_range_manager.range_config_changed.connect(_on_range_config_changed)
		if _live_tester != null:
			_live_tester.configure(_weapon_manager, _shoot_manager, _camera_holder, _range_manager)


func _input(event: InputEvent) -> void:
	if _live_tester != null and _live_tester.is_running():
		if event is InputEventKey:
			var live_key: InputEventKey = event as InputEventKey
			if live_key.pressed and !live_key.echo and (live_key.keycode == KEY_ESCAPE or live_key.keycode == KEY_TAB):
				_live_tester.abort_test()
				get_viewport().set_input_as_handled()
				return
		return

	if is_panel_open and event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.pressed and !key_ev.echo and key_ev.keycode == KEY_ESCAPE:
			set_panel_open(false)
			get_viewport().set_input_as_handled()
			return

	if event.is_action_pressed(&"play_char_toggle_tuning_hud_action"):
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if _range_manager == null:
		_resolve_range_manager()

	if _live_tester != null and _live_tester.is_running():
		_refresh_badge()
		return

	if Input.is_action_just_pressed(&"play_char_toggle_tuning_hud_action"):
		set_panel_open(!is_panel_open)

	if Input.is_action_just_pressed(&"play_char_preset_1_action"):
		_select_preset(0)
	elif Input.is_action_just_pressed(&"play_char_preset_2_action"):
		_select_preset(1)
	elif Input.is_action_just_pressed(&"play_char_preset_3_action"):
		_select_preset(2)

	_refresh_badge()


func set_panel_open(open: bool) -> void:
	if is_panel_open == open:
		return
	is_panel_open = open
	if _drawer != null:
		_drawer.visible = open
	if _compare_panel != null:
		_compare_panel.visible = open and _compare_panel_enabled
	if _camera_holder != null:
		_camera_holder.set_ui_panel_open(open)
	if open:
		_sync_ui_from_state()
		_refresh_compare_panel()


func set_compare_panel_enabled(enabled: bool) -> void:
	_compare_panel_enabled = enabled
	if _compare_panel != null:
		_compare_panel.visible = is_panel_open and _compare_panel_enabled
	_apply_toggle_button_state(_compare_toggle_btn, _compare_panel_enabled)


func set_compare_params(shot_count: int, distance_m: float, ads_alpha: float = 1.0) -> void:
	_compare_shot_count = clampi(shot_count, 1, 60)
	_compare_distance_m = clampf(distance_m, 5.0, 54.0)
	_compare_ads_alpha = clampf(ads_alpha, 0.0, 1.0)
	_sync_compare_controls()


func start_live_compare_shot() -> bool:
	if _weapon_manager == null or _live_tester == null:
		return false
	_resolve_range_manager()
	_compare_run_seq += 1
	var run_label: String = "#%d %s" % [_compare_run_seq, _weapon_manager.active_preset_name]
	set_panel_open(false)
	var started: bool = _live_tester.start_test(
		_compare_shot_count,
		_compare_distance_m,
		_compare_ads_alpha,
		run_label,
		_compare_clear_decals_first,
		_range_manager,
	)
	if !started:
		_compare_run_seq = maxi(_compare_run_seq - 1, 0)
		set_panel_open(true)
	_refresh_badge()
	return started


func get_live_tester() -> LiveRecoilTester:
	return _live_tester


func trigger_compare_shot() -> Dictionary:
	return trigger_simulated_compare_shot()


func trigger_simulated_compare_shot() -> Dictionary:
	if _weapon_manager == null:
		return {}
	var profile: GunplayProfile = _weapon_manager.get_active_gunplay_profile()
	var res: WeaponResource = _weapon_manager.current_weapon.resources if _weapon_manager.current_weapon != null else null
	var aim_mode: ShootManager.AimRayMode = _shoot_manager.aim_ray_mode if _shoot_manager != null else ShootManager.AimRayMode.TRUE_OPTIC_MUZZLE
	_compare_run_seq += 1
	var run_label: String = "#%d %s" % [_compare_run_seq, _weapon_manager.active_preset_name]
	var result: Dictionary = RecoilTargetSimulator.simulate(
		profile,
		res,
		_compare_shot_count,
		_compare_distance_m,
		_compare_ads_alpha,
		aim_mode,
		run_label,
	)
	_compare_prev_run = _compare_curr_run
	_compare_curr_run = result
	_refresh_compare_panel()
	return result


func _on_live_shot_progress(_fired: int, _total: int) -> void:
	_refresh_badge()


func _on_live_test_completed(result: Dictionary) -> void:
	_compare_prev_run = _compare_curr_run
	_compare_curr_run = result
	_compare_panel_enabled = true
	set_panel_open(true)
	_refresh_compare_panel()
	_refresh_badge()


func _on_live_test_aborted() -> void:
	_compare_panel_enabled = true
	set_panel_open(true)
	_refresh_compare_panel()
	_refresh_badge()


func clear_compare_runs() -> void:
	_compare_prev_run = {}
	_compare_curr_run = {}
	_compare_run_seq = 0
	_refresh_compare_panel()


func get_compare_runs() -> Array[Dictionary]:
	return [_compare_prev_run, _compare_curr_run]


func _connect_signals() -> void:
	if _weapon_manager != null:
		_weapon_manager.preset_changed.connect(_on_preset_changed)
		_weapon_manager.decals_changed.connect(_on_decals_changed)
		_weapon_manager.recoil_mode_changed.connect(_on_recoil_mode_changed)
		_weapon_manager.weapon_stack_updated.connect(_on_weapon_updated)
	if _shoot_manager != null:
		_shoot_manager.aim_ray_mode_changed.connect(_on_aim_mode_changed)


func _on_weapon_updated() -> void:
	_sync_ui_from_state()
	_refresh_badge()


func _on_preset_changed(_idx: int, _name: String, _col: Color) -> void:
	_sync_ui_from_state()
	_refresh_badge()


func _on_recoil_mode_changed(_mode: int) -> void:
	_sync_ui_from_state()
	_refresh_badge()


func _on_decals_changed(_count: int, _cap: int) -> void:
	_refresh_badge()


func _on_aim_mode_changed(_mode: ShootManager.AimRayMode) -> void:
	_sync_ui_from_state()
	_refresh_badge()


func _on_range_config_changed() -> void:
	_sync_ui_from_state()
	_refresh_badge()


func _select_preset(index: int) -> void:
	if _weapon_manager != null:
		_weapon_manager.apply_gunplay_preset(index)


func _build_corner_badge() -> void:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "PresetCornerBadge"
	panel.theme = _theme
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	panel.offset_left = -310.0
	panel.offset_right = 310.0
	panel.offset_top = 6.0
	panel.offset_bottom = 52.0
	panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.06, 0.07, 0.76), Color(1.0, 1.0, 1.0, 0.14), 8.0, 6.0))

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 8)
	panel.add_child(hbox)

	_badge_accent = ColorRect.new()
	_badge_accent.custom_minimum_size = Vector2(3.0, 0.0)
	_badge_accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(_badge_accent)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 2)
	hbox.add_child(vbox)

	_badge_title = _make_label("", 11, Color(0.92, 0.94, 0.98))
	vbox.add_child(_badge_title)

	_badge_metrics = _make_label("", 10, Color(0.64, 0.70, 0.78))
	vbox.add_child(_badge_metrics)

	add_child(panel)


func _build_tuning_drawer() -> void:
	_drawer = PanelContainer.new()
	_drawer.name = "TuningDrawer"
	_drawer.theme = _theme
	_drawer.visible = false
	_drawer.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_drawer.offset_left = -416.0
	_drawer.offset_right = -8.0
	_drawer.offset_top = 8.0
	_drawer.offset_bottom = -8.0
	_drawer.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.06, 0.07, 0.88), Color(1.0, 1.0, 1.0, 0.16), 10.0, 8.0))

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 6)
	_drawer.add_child(root_vbox)

	# Header bar
	var header_row: HBoxContainer = HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 6)
	var title: Label = _make_label("DEBUG // GUNPLAY", 12, Color(0.86, 0.92, 0.98))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(title)

	_compare_toggle_btn = _make_flat_button("打靶对比")
	_compare_toggle_btn.pressed.connect(func() -> void: set_compare_panel_enabled(!_compare_panel_enabled))
	header_row.add_child(_compare_toggle_btn)

	var reset_btn: Button = _make_flat_button("重置")
	reset_btn.pressed.connect(func() -> void:
		var idx: int = _weapon_manager.active_preset_index if (_weapon_manager != null and _weapon_manager.active_preset_index >= 0) else 0
		_select_preset(idx)
	)
	header_row.add_child(reset_btn)

	var close_btn: Button = _make_flat_button("× [Tab]")
	close_btn.pressed.connect(func() -> void: set_panel_open(false))
	header_row.add_child(close_btn)
	root_vbox.add_child(header_row)

	# Compact weapon switcher strip (above TabContainer; preserves 3 tabs)
	var weapon_row: HBoxContainer = HBoxContainer.new()
	weapon_row.name = "WeaponSwitcherRow"
	weapon_row.add_theme_constant_override("separation", 4)
	var weapon_lbl: Label = _make_label("武器", 11, Color(0.64, 0.70, 0.78))
	weapon_lbl.custom_minimum_size = Vector2(30.0, 0.0)
	weapon_row.add_child(weapon_lbl)
	_weapon_buttons.clear()
	var switch_targets: Array[Dictionary] = [
		{ "id": 6, "label": "JAK Headhunter" },
		{ "id": 2, "label": "Assault Rifle" },
	]
	for item: Dictionary in switch_targets:
		var wid: int = int(item["id"])
		var wbtn: Button = _make_flat_button(String(item["label"]))
		wbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wbtn.pressed.connect(func() -> void:
			if _weapon_manager != null:
				_weapon_manager.select_weapon_by_id(wid)
		)
		weapon_row.add_child(wbtn)
		_weapon_buttons[wid] = wbtn
	root_vbox.add_child(weapon_row)

	# 3 Presets compact 1-row strip
	var preset_row: HBoxContainer = HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 4)
	root_vbox.add_child(preset_row)

	_preset_buttons.clear()
	_preset_colors.clear()
	var short_labels: Array[String] = ["[1] 均衡", "[2] 强视觉", "[3] 重枪"]
	for preset: Dictionary in GunplayPresets.get_presets():
		var idx: int = int(preset["id"])
		var col: Color = preset["decal_color"]
		var btn_text: String = short_labels[idx] if idx < short_labels.size() else String(preset["short_name"])
		var btn: Button = _make_flat_button(btn_text)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.tooltip_text = "%s (%s弹孔)" % [preset["name"], preset["color_name"]]
		btn.pressed.connect(func() -> void: _select_preset(idx))
		preset_row.add_child(btn)
		_preset_buttons.append(btn)
		_preset_colors.append(col)

	# Tabs
	var tabs: TabContainer = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.focus_mode = Control.FOCUS_NONE
	if tabs.get_tab_bar() != null:
		tabs.get_tab_bar().focus_mode = Control.FOCUS_NONE
	root_vbox.add_child(tabs)

	_build_tab_recoil(tabs)
	_build_tab_optic_and_motion(tabs)
	_build_tab_range_and_debug(tabs)

	add_child(_drawer)


func _build_tab_recoil(tabs: TabContainer) -> void:
	var box: VBoxContainer = _add_tab_scroll(tabs, "弹道后坐")

	_add_section_header(box, "固定弹道 · PATTERN")
	_pattern_group_box = VBoxContainer.new()
	_pattern_group_box.add_theme_constant_override("separation", 4)
	box.add_child(_pattern_group_box)

	_pattern_decouple_chk = _add_check_row(_pattern_group_box, "弹道与呼吸/移动晃动解耦", func(on: bool) -> void:
		if _is_syncing_ui or _weapon_manager == null:
			return
		var p: GunplayProfile = _weapon_manager.get_active_gunplay_profile()
		if p != null:
			p.pattern_ballistics_decoupled = on
	)

	_add_slider(_pattern_group_box, "垂直倍率", "pattern_pitch_scale", 0.0, 3.0, 0.05, "%.2f")
	_add_slider(_pattern_group_box, "水平倍率", "pattern_yaw_scale", 0.0, 3.0, 0.05, "%.2f")
	_add_slider(_pattern_group_box, "视觉抖动倍率", "pattern_visual_jitter", 0.0, 2.0, 0.05, "%.2f")
	_add_slider(_pattern_group_box, "散布锥倍率", "pattern_spread_scale", 0.0, 2.0, 0.05, "%.2f")
	_add_slider(_pattern_group_box, "待机噪声倍率", "pattern_idle_noise_scale", 0.0, 1.0, 0.05, "%.2f")

	_add_section_header(box, "镜头后坐 · VIEW KICK")
	_add_slider(box, "射速 (RPM)", "fire_rate_rpm", 300.0, 1200.0, 10.0, "%.0f")
	_add_slider(box, "垂直抬升 (°)", "view_pitch_deg", 0.0, 5.0, 0.05, "%.2f")
	_add_slider(box, "水平随机 (°)", "view_yaw_random_deg", 0.0, 2.5, 0.05, "%.2f")
	_add_slider(box, "水平趋势 (°)", "view_yaw_bias_deg", -1.5, 1.5, 0.05, "%.2f")

	_add_section_header(box, "枪身后坐 · GUN KICK")
	_add_slider(box, "Z 轴后撞 (cm)", "gun_kickback_z", 0.0, 8.0, 0.2, "%.1f", 100.0)
	_add_slider(box, "枪口上跳 (°)", "gun_pitch_deg", 0.0, 6.0, 0.1, "%.1f")
	_add_slider(box, "滚转抖动 (°)", "gun_roll_random_deg", 0.0, 8.0, 0.1, "%.1f")
	_add_slider(box, "弹簧刚度", "gun_pos_stiffness", 60.0, 600.0, 10.0, "%.0f", 1.0, "gun_rot_stiffness")
	_add_slider(box, "弹簧阻尼", "gun_pos_damping", 4.0, 45.0, 0.5, "%.1f", 1.0, "gun_rot_damping")


func _build_tab_optic_and_motion(tabs: TabContainer) -> void:
	var box: VBoxContainer = _add_tab_scroll(tabs, "瞄具晃动")

	_add_section_header(box, "瞄具与开镜 · OPTIC & ADS")
	_add_slider(box, "开镜瞳距 (cm)", "ads_eye_distance", 5.5, 25.0, 0.5, "%.1f", 100.0, "", "weapon_res")
	_add_slider(box, "光学倍率 (x)", "ads_zoom_multiplier", 1.0, 2.5, 0.05, "%.2f", 1.0, "", "weapon_res")
	_add_slider(box, "开镜速度", "ads_speed", 4.0, 25.0, 0.5, "%.1f")
	_add_slider(box, "开镜灵敏度系数", "ads_sensitivity_multiplier", 0.2, 1.0, 0.05, "%.2f", 1.0, "", "weapon_res")

	_ads_toggle_chk = _add_check_row(box, "右键切换开镜 (ADS Toggle)", func(on: bool) -> void:
		if _is_syncing_ui or _weapon_manager == null:
			return
		_weapon_manager.ads_toggle_mode = on
	)

	_add_section_header(box, "持枪晃动 · SWAY & BOB")
	_add_slider(box, "待机晃动幅度", "idle_sway_scale", 0.0, 2.5, 0.05, "%.2f")
	_add_slider(box, "待机呼吸频率", "idle_frequency", 0.2, 3.5, 0.05, "%.2f")
	_add_slider(box, "移动晃动幅度", "gun_bob_scale", 0.0, 2.5, 0.05, "%.2f")


func _build_tab_range_and_debug(tabs: TabContainer) -> void:
	var box: VBoxContainer = _add_tab_scroll(tabs, "Debug")

	_add_section_header(box, "靶场场地 · RANGE")
	var range_mode_row: HBoxContainer = _add_labeled_row(box, "场地预设")
	_range_clean_btn = _make_flat_button("简洁标靶 (默认)")
	_range_clean_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_range_clean_btn.pressed.connect(func() -> void:
		_resolve_range_manager()
		if _range_manager != null:
			_range_manager.set_range_mode(RangeManager.RangeMode.BULLSEYE_CLEAN)
	)
	_range_dummy_btn = _make_flat_button("假人靶场")
	_range_dummy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_range_dummy_btn.pressed.connect(func() -> void:
		_resolve_range_manager()
		if _range_manager != null:
			_range_manager.set_range_mode(RangeManager.RangeMode.DUMMY_RANGE)
	)
	range_mode_row.add_child(_range_clean_btn)
	range_mode_row.add_child(_range_dummy_btn)

	_range_bullseye_chk = _add_check_row(box, "标靶靶板 (15m / 25m / 40m)", func(on: bool) -> void:
		if _is_syncing_ui:
			return
		_resolve_range_manager()
		if _range_manager != null:
			_range_manager.set_bullseye_enabled(on)
	)
	_range_dummies_chk = _add_check_row(box, "假人靶场 (静态与移动假人)", func(on: bool) -> void:
		if _is_syncing_ui:
			return
		_resolve_range_manager()
		if _range_manager != null:
			_range_manager.set_dummies_enabled(on)
	)
	_range_props_chk = _add_check_row(box, "场景附加物 (补给箱 / 物理箱)", func(on: bool) -> void:
		if _is_syncing_ui:
			return
		_resolve_range_manager()
		if _range_manager != null:
			_range_manager.set_props_enabled(on)
	)

	_revive_dummies_btn = _make_flat_button("立起倒地假人 [K]")
	_revive_dummies_btn.pressed.connect(func() -> void:
		_resolve_range_manager()
		if _range_manager != null:
			_range_manager.reset_fallen_dummies()
	)
	box.add_child(_revive_dummies_btn)

	_add_section_header(box, "弹道与回正调试 · RECOIL DEBUG")
	var mode_row: HBoxContainer = _add_labeled_row(box, "弹道模式 [V]")
	_recoil_fixed_btn = _make_flat_button("固定弹道")
	_recoil_fixed_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_recoil_fixed_btn.pressed.connect(func() -> void:
		if _weapon_manager != null:
			_weapon_manager.set_recoil_mode(GunplayProfile.RecoilMode.FIXED_PATTERN)
	)
	_recoil_random_btn = _make_flat_button("随机弹道")
	_recoil_random_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_recoil_random_btn.pressed.connect(func() -> void:
		if _weapon_manager != null:
			_weapon_manager.set_recoil_mode(GunplayProfile.RecoilMode.RANDOM)
	)
	mode_row.add_child(_recoil_fixed_btn)
	mode_row.add_child(_recoil_random_btn)

	_add_slider(box, "重置延时 (s)", "pattern_reset_delay", 0.05, 2.0, 0.05, "%.2f")
	_add_slider(box, "回正速度", "view_recovery_speed", 1.0, 20.0, 0.5, "%.1f")
	_add_slider(box, "回正比例", "view_recovery_ratio", 0.0, 1.0, 0.05, "%.2f")

	var aim_row: HBoxContainer = _add_labeled_row(box, "射线判定 [B]")
	_aim_true_btn = _make_flat_button("真实枪口")
	_aim_true_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_aim_true_btn.pressed.connect(func() -> void:
		if _shoot_manager != null and _shoot_manager.aim_ray_mode != ShootManager.AimRayMode.TRUE_OPTIC_MUZZLE:
			_shoot_manager.toggle_aim_ray_mode()
	)
	_aim_center_btn = _make_flat_button("屏幕中心")
	_aim_center_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_aim_center_btn.pressed.connect(func() -> void:
		if _shoot_manager != null and _shoot_manager.aim_ray_mode != ShootManager.AimRayMode.SCREEN_CENTER:
			_shoot_manager.toggle_aim_ray_mode()
	)
	aim_row.add_child(_aim_true_btn)
	aim_row.add_child(_aim_center_btn)

	_add_section_header(box, "弹药与弹孔 · AMMO & DECALS")

	_inf_ammo_chk = _add_check_row(box, "无限弹药 (Infinite Ammo)", func(on: bool) -> void:
		if _is_syncing_ui or _weapon_manager == null:
			return
		_weapon_manager.infinite_ammo_enabled = on
		if on:
			_weapon_manager.instant_refill_ammo()
	)
	_inst_reload_chk = _add_check_row(box, "R 键瞬间满弹 (Instant Reload)", func(on: bool) -> void:
		if _is_syncing_ui or _weapon_manager == null:
			return
		_weapon_manager.instant_reload_enabled = on
	)

	var action_row: HBoxContainer = HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 6)
	var clear_btn: Button = _make_flat_button("清空弹孔 [C]")
	clear_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clear_btn.pressed.connect(func() -> void:
		if _weapon_manager != null:
			_weapon_manager.clear_all_decals()
	)
	var refill_btn: Button = _make_flat_button("立即满弹 [R]")
	refill_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	refill_btn.pressed.connect(func() -> void:
		if _weapon_manager != null:
			_weapon_manager.instant_refill_ammo()
	)
	action_row.add_child(clear_btn)
	action_row.add_child(refill_btn)
	box.add_child(action_row)

	var decal_row: HBoxContainer = _add_labeled_row(box, "弹孔池占用")
	_decal_count_label = _make_label("0 / 800", 11, Color(0.76, 0.88, 0.98))
	_decal_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_decal_count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	decal_row.add_child(_decal_count_label)

	_add_section_header(box, "调试显示 · OVERLAY")
	_player_debug_chk = _add_check_row(box, "显示角色移动底层参数 (左上 HUD)", func(on: bool) -> void:
		if _is_syncing_ui or _hud == null:
			return
		_hud.set_player_debug_visible(on)
	)


func _add_tab_scroll(tabs: TabContainer, tab_title: String) -> VBoxContainer:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = tab_title
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var margin: MarginContainer = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 4)
	margin.add_theme_constant_override("margin_right", 6)
	margin.add_theme_constant_override("margin_top", 4)
	margin.add_theme_constant_override("margin_bottom", 6)
	scroll.add_child(margin)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 4)
	margin.add_child(vbox)
	tabs.add_child(scroll)
	return vbox


func _add_section_header(parent: VBoxContainer, title_text: String) -> void:
	var wrap: VBoxContainer = VBoxContainer.new()
	wrap.add_theme_constant_override("separation", 2)
	if parent.get_child_count() > 0:
		var spacer: Control = Control.new()
		spacer.custom_minimum_size = Vector2(0.0, 4.0)
		wrap.add_child(spacer)

	var lbl: Label = _make_label(title_text, 10, Color(0.54, 0.70, 0.86))
	wrap.add_child(lbl)

	var line: ColorRect = ColorRect.new()
	line.custom_minimum_size = Vector2(0.0, 1.0)
	line.color = Color(1.0, 1.0, 1.0, 0.10)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(line)
	parent.add_child(wrap)


func _add_labeled_row(parent: VBoxContainer, label_text: String) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var lbl: Label = _make_label(label_text, 11, Color(0.76, 0.80, 0.86))
	lbl.custom_minimum_size = Vector2(126.0, 0.0)
	row.add_child(lbl)
	parent.add_child(row)
	return row


func _add_check_row(parent: VBoxContainer, label_text: String, callback: Callable) -> CheckBox:
	var chk: CheckBox = CheckBox.new()
	chk.text = label_text
	chk.focus_mode = Control.FOCUS_NONE
	chk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chk.toggled.connect(callback)
	parent.add_child(chk)
	return chk


func _add_slider(
	parent: VBoxContainer,
	label_text: String,
	prop: String,
	min_v: float,
	max_v: float,
	step_v: float,
	fmt: String,
	ui_scale: float = 1.0,
	mirror_prop: String = "",
	target_kind: String = "profile",
) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.custom_minimum_size = Vector2(0.0, 20.0)

	var name_lbl: Label = _make_label(label_text, 11, Color(0.76, 0.80, 0.86))
	name_lbl.custom_minimum_size = Vector2(126.0, 0.0)
	row.add_child(name_lbl)

	var slider: HSlider = HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step_v
	slider.focus_mode = Control.FOCUS_NONE
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)

	var val_lbl: Label = _make_label("0", 11, Color(0.76, 0.88, 0.98))
	val_lbl.custom_minimum_size = Vector2(46.0, 0.0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(val_lbl)

	slider.value_changed.connect(func(ui_val: float) -> void:
		val_lbl.text = fmt % ui_val
		if _is_syncing_ui or _weapon_manager == null:
			return
		var actual: float = ui_val / ui_scale
		if target_kind == "weapon_res":
			if _weapon_manager.current_weapon != null and _weapon_manager.current_weapon.resources != null:
				_weapon_manager.current_weapon.resources.set(StringName(prop), actual)
			return
		var profile: GunplayProfile = _weapon_manager.get_active_gunplay_profile()
		if profile == null:
			return
		profile.set(StringName(prop), actual)
		if mirror_prop != "":
			profile.set(StringName(mirror_prop), actual)
		if prop == "ads_speed" and _weapon_manager.current_weapon != null and _weapon_manager.current_weapon.resources != null:
			_weapon_manager.current_weapon.resources.ads_speed = actual
		_weapon_manager.mark_custom_preset()
	)

	parent.add_child(row)
	_slider_bindings.append({
		"slider": slider,
		"val_label": val_lbl,
		"prop": prop,
		"fmt": fmt,
		"scale": ui_scale,
		"target_kind": target_kind,
	})


func _sync_ui_from_state() -> void:
	if _weapon_manager == null:
		return
	_is_syncing_ui = true

	var profile: GunplayProfile = _weapon_manager.get_active_gunplay_profile()
	var res: WeaponResource = _weapon_manager.current_weapon.resources if _weapon_manager.current_weapon != null else null

	for b: Dictionary in _slider_bindings:
		var prop_name: StringName = StringName(b["prop"])
		var target_kind: String = String(b["target_kind"])
		var src: Object = res if target_kind == "weapon_res" else profile
		if src != null and prop_name in src:
			var ui_val: float = float(src.get(prop_name)) * float(b["scale"])
			var slider: HSlider = b["slider"] as HSlider
			slider.value = ui_val
			var lbl: Label = b["val_label"] as Label
			lbl.text = String(b["fmt"]) % ui_val

	# Weapon switcher active highlight
	var active_wid: int = res.weapon_id if res != null else -1
	for wid_key: Variant in _weapon_buttons.keys():
		var wid: int = int(wid_key)
		var wbtn: Button = _weapon_buttons[wid_key] as Button
		_apply_toggle_button_state(wbtn, wid == active_wid)

	# Preset buttons active highlight + crisp left color bar
	for i: int in range(_preset_buttons.size()):
		var is_sel: bool = (_weapon_manager.active_preset_index == i)
		_apply_preset_button_style(_preset_buttons[i], _preset_colors[i], is_sel)

	# Recoil mode buttons + dim fixed-pattern controls when RANDOM is active
	var is_fixed: bool = _weapon_manager.is_fixed_pattern()
	_apply_toggle_button_state(_recoil_fixed_btn, is_fixed)
	_apply_toggle_button_state(_recoil_random_btn, !is_fixed)
	if _pattern_group_box != null:
		_pattern_group_box.modulate.a = 1.0 if is_fixed else 0.42
	if _pattern_decouple_chk != null and profile != null:
		_pattern_decouple_chk.button_pressed = profile.pattern_ballistics_decoupled

	# Aim ray buttons
	if _shoot_manager != null:
		var is_true_ray: bool = (_shoot_manager.aim_ray_mode == ShootManager.AimRayMode.TRUE_OPTIC_MUZZLE)
		_apply_toggle_button_state(_aim_true_btn, is_true_ray)
		_apply_toggle_button_state(_aim_center_btn, !is_true_ray)

	# Weapon toggles
	if _inf_ammo_chk != null:
		_inf_ammo_chk.button_pressed = _weapon_manager.infinite_ammo_enabled
	if _inst_reload_chk != null:
		_inst_reload_chk.button_pressed = _weapon_manager.instant_reload_enabled
	if _ads_toggle_chk != null:
		_ads_toggle_chk.button_pressed = _weapon_manager.ads_toggle_mode

	# Range controls
	_resolve_range_manager()
	if _range_manager != null:
		var mode: RangeManager.RangeMode = _range_manager.get_range_mode()
		_apply_toggle_button_state(_range_clean_btn, mode == RangeManager.RangeMode.BULLSEYE_CLEAN)
		_apply_toggle_button_state(_range_dummy_btn, mode == RangeManager.RangeMode.DUMMY_RANGE)
		if _range_bullseye_chk != null:
			_range_bullseye_chk.button_pressed = _range_manager.bullseye_enabled
		if _range_dummies_chk != null:
			_range_dummies_chk.button_pressed = _range_manager.dummies_enabled
		if _range_props_chk != null:
			_range_props_chk.button_pressed = _range_manager.props_enabled
		if _revive_dummies_btn != null:
			_revive_dummies_btn.disabled = !_range_manager.dummies_enabled
			_revive_dummies_btn.modulate.a = 1.0 if _range_manager.dummies_enabled else 0.45

	# HUD debug overlay toggle
	if _player_debug_chk != null and _hud != null:
		_player_debug_chk.button_pressed = _hud.is_player_debug_visible()

	_apply_toggle_button_state(_compare_toggle_btn, _compare_panel_enabled)
	_sync_compare_controls()

	_is_syncing_ui = false


func _refresh_badge() -> void:
	if _weapon_manager == null:
		return
	if _live_tester != null and _live_tester.is_running():
		if _badge_accent != null:
			_badge_accent.color = RecoilCompareCanvas.COLOR_LATEST
		if _badge_title != null:
			_badge_title.text = _live_tester.get_progress_text()
		var live_profile: GunplayProfile = _weapon_manager.get_active_gunplay_profile()
		if _badge_metrics != null and live_profile != null:
			_badge_metrics.text = "预设: %s · RPM %.0f · 镜头 %.2f° · 枪身 %.1fcm/%.1f° · 打完自动弹出重叠对比" % [
				_weapon_manager.active_preset_name,
				live_profile.fire_rate_rpm,
				live_profile.view_pitch_deg,
				live_profile.gun_kickback_z * 100.0,
				live_profile.gun_pitch_deg,
			]
		return

	if _badge_accent != null:
		_badge_accent.color = _weapon_manager.active_decal_color

	var profile: GunplayProfile = _weapon_manager.get_active_gunplay_profile()
	var res: WeaponResource = _weapon_manager.current_weapon.resources if _weapon_manager.current_weapon != null else null
	var decal_count: int = _weapon_manager.decal_pool.get_active_count() if _weapon_manager.decal_pool != null else 0
	var decal_cap: int = _weapon_manager.decal_pool.get_capacity() if _weapon_manager.decal_pool != null else 800
	var mode_short: String = "真实枪口" if (_shoot_manager != null and _shoot_manager.aim_ray_mode == ShootManager.AimRayMode.TRUE_OPTIC_MUZZLE) else "屏幕中心"
	var ballistics_tag: String = "随机"
	if _weapon_manager.is_fixed_pattern():
		ballistics_tag = "固定 %s" % _weapon_manager.get_pattern_progress()
	var range_tag: String = _range_manager.get_range_mode_short_label() if _range_manager != null else "简洁标靶"
	var color_tag: String = _get_color_label(_weapon_manager.active_preset_index)

	if _badge_title != null:
		_badge_title.text = "预设: %s [%s]  |  弹道: %s  |  场地: %s  |  判定: %s  |  弹孔: %d/%d" % [
			_weapon_manager.active_preset_name,
			color_tag,
			ballistics_tag,
			range_tag,
			mode_short,
			decal_count,
			decal_cap,
		]

	if _badge_metrics != null and profile != null:
		var eye_cm: float = (res.ads_eye_distance * 100.0) if res != null else 10.5
		_badge_metrics.text = "RPM %.0f · 镜头 %.2f° · 枪身 %.1fcm/%.1f° · 瞳距 %.1fcm   [Tab]调试 [1-3]预设 [V]弹道 [B]判定 [C]清孔" % [
			profile.fire_rate_rpm,
			profile.view_pitch_deg,
			profile.gun_kickback_z * 100.0,
			profile.gun_pitch_deg,
			eye_cm,
		]

	if _decal_count_label != null:
		_decal_count_label.text = "%d / %d" % [decal_count, decal_cap]


func _get_color_label(idx: int) -> String:
	match idx:
		0: return "蓝"
		1: return "绿"
		2: return "紫"
		_: return "黄"


func _make_label(text_str: String, size_px: int, col: Color) -> Label:
	var lbl: Label = Label.new()
	lbl.text = text_str
	lbl.add_theme_font_override("font", _font)
	lbl.add_theme_font_size_override("font_size", size_px)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	lbl.add_theme_constant_override("outline_size", 1)
	return lbl


func _make_flat_button(text_str: String) -> Button:
	var btn: Button = Button.new()
	btn.text = text_str
	btn.focus_mode = Control.FOCUS_NONE
	return btn


func _apply_toggle_button_state(btn: Button, active: bool) -> void:
	if btn == null:
		return
	var bg: Color = Color(0.16, 0.23, 0.31, 0.98) if active else Color(0.10, 0.11, 0.13, 0.92)
	var border: Color = Color(0.46, 0.68, 0.92, 0.85) if active else Color(1.0, 1.0, 1.0, 0.14)
	var normal: StyleBoxFlat = _make_box(bg, border, 1, 6.0, 4.0)
	var hover: StyleBoxFlat = _make_box(bg.lightened(0.12), border.lightened(0.15), 1, 6.0, 4.0)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", normal)
	btn.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0) if active else Color(0.72, 0.76, 0.82))


func _apply_preset_button_style(btn: Button, accent: Color, active: bool) -> void:
	if btn == null:
		return
	var bg: Color = Color(0.16, 0.20, 0.26, 0.98) if active else Color(0.10, 0.11, 0.13, 0.92)
	var border: Color = accent.lightened(0.18) if active else Color(1.0, 1.0, 1.0, 0.14)
	var normal: StyleBoxFlat = _make_box(bg, border, 1, 6.0, 4.0)
	normal.border_width_left = 3
	normal.border_color = accent if !active else accent.lightened(0.22)
	var hover: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	hover.bg_color = bg.lightened(0.12)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", normal)
	btn.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0) if active else Color(0.76, 0.80, 0.86))


func _make_panel_style(bg: Color, border: Color, pad_x: float, pad_y: float) -> StyleBoxFlat:
	return _make_box(bg, border, 1, pad_x, pad_y)


func _make_box(bg: Color, border: Color, border_w: int, pad_x: float, pad_y: float) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_width_left = border_w
	s.border_width_right = border_w
	s.border_width_top = border_w
	s.border_width_bottom = border_w
	s.border_color = border
	s.corner_radius_top_left = 2
	s.corner_radius_top_right = 2
	s.corner_radius_bottom_left = 2
	s.corner_radius_bottom_right = 2
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	return s


func _build_debug_theme() -> Theme:
	var t: Theme = Theme.new()
	t.default_font = _font
	t.default_font_size = 11

	# Button
	var btn_normal: StyleBoxFlat = _make_box(Color(0.11, 0.12, 0.14, 0.94), Color(1.0, 1.0, 1.0, 0.15), 1, 7.0, 4.0)
	var btn_hover: StyleBoxFlat = _make_box(Color(0.17, 0.19, 0.22, 0.98), Color(1.0, 1.0, 1.0, 0.28), 1, 7.0, 4.0)
	var btn_pressed: StyleBoxFlat = _make_box(Color(0.08, 0.09, 0.11, 0.98), Color(0.46, 0.68, 0.92, 0.70), 1, 7.0, 4.0)
	var btn_disabled: StyleBoxFlat = _make_box(Color(0.08, 0.09, 0.10, 0.60), Color(1.0, 1.0, 1.0, 0.08), 1, 7.0, 4.0)
	t.set_stylebox("normal", "Button", btn_normal)
	t.set_stylebox("hover", "Button", btn_hover)
	t.set_stylebox("pressed", "Button", btn_pressed)
	t.set_stylebox("disabled", "Button", btn_disabled)
	t.set_color("font_color", "Button", Color(0.86, 0.90, 0.94))
	t.set_color("font_hover_color", "Button", Color(0.98, 0.99, 1.0))
	t.set_color("font_disabled_color", "Button", Color(0.45, 0.48, 0.52))

	# CheckBox (clean flat square indicator)
	var chk_empty: StyleBoxEmpty = StyleBoxEmpty.new()
	chk_empty.content_margin_left = 2.0
	chk_empty.content_margin_right = 2.0
	chk_empty.content_margin_top = 2.0
	chk_empty.content_margin_bottom = 2.0
	t.set_stylebox("normal", "CheckBox", chk_empty)
	t.set_stylebox("hover", "CheckBox", chk_empty)
	t.set_stylebox("pressed", "CheckBox", chk_empty)
	t.set_stylebox("hover_pressed", "CheckBox", chk_empty)
	t.set_color("font_color", "CheckBox", Color(0.80, 0.84, 0.90))
	t.set_color("font_hover_color", "CheckBox", Color(0.95, 0.97, 1.0))
	t.set_color("font_pressed_color", "CheckBox", Color(0.90, 0.95, 1.0))
	t.set_color("font_hover_pressed_color", "CheckBox", Color(0.98, 0.99, 1.0))
	t.set_constant("h_separation", "CheckBox", 6)
	t.set_icon("unchecked", "CheckBox", _make_checkbox_icon(false))
	t.set_icon("checked", "CheckBox", _make_checkbox_icon(true))

	# HSlider (slim flat debug track + rectangular grabber)
	var track: StyleBoxFlat = StyleBoxFlat.new()
	track.bg_color = Color(0.14, 0.16, 0.19, 1.0)
	track.content_margin_top = 2.0
	track.content_margin_bottom = 2.0
	track.corner_radius_top_left = 1
	track.corner_radius_top_right = 1
	track.corner_radius_bottom_left = 1
	track.corner_radius_bottom_right = 1
	var fill: StyleBoxFlat = track.duplicate() as StyleBoxFlat
	fill.bg_color = Color(0.38, 0.56, 0.76, 0.92)
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	t.set_icon("grabber", "HSlider", _make_grabber_icon(Color(0.80, 0.86, 0.94)))
	t.set_icon("grabber_highlight", "HSlider", _make_grabber_icon(Color(0.96, 0.98, 1.0)))

	# TabContainer / TabBar
	var tab_panel: StyleBoxFlat = _make_box(Color(0.04, 0.05, 0.06, 0.65), Color(1.0, 1.0, 1.0, 0.12), 1, 4.0, 4.0)
	var tab_sel: StyleBoxFlat = _make_box(Color(0.13, 0.16, 0.20, 0.98), Color(0.46, 0.68, 0.92, 0.85), 1, 10.0, 4.0)
	tab_sel.border_width_top = 2
	tab_sel.border_width_bottom = 0
	var tab_unsel: StyleBoxFlat = _make_box(Color(0.07, 0.08, 0.10, 0.85), Color(1.0, 1.0, 1.0, 0.10), 1, 10.0, 4.0)
	tab_unsel.border_width_bottom = 0
	var tab_hov: StyleBoxFlat = _make_box(Color(0.11, 0.13, 0.16, 0.95), Color(1.0, 1.0, 1.0, 0.20), 1, 10.0, 4.0)
	tab_hov.border_width_bottom = 0
	for cls: String in ["TabContainer", "TabBar"]:
		t.set_stylebox("tab_selected", cls, tab_sel)
		t.set_stylebox("tab_unselected", cls, tab_unsel)
		t.set_stylebox("tab_hovered", cls, tab_hov)
		t.set_color("font_selected_color", cls, Color(0.95, 0.98, 1.0))
		t.set_color("font_unselected_color", cls, Color(0.60, 0.65, 0.72))
		t.set_color("font_hovered_color", cls, Color(0.86, 0.90, 0.96))
	t.set_stylebox("panel", "TabContainer", tab_panel)

	return t


func _make_grabber_icon(fill_col: Color) -> ImageTexture:
	var w: int = 6
	var h: int = 12
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var border_col: Color = Color(0.05, 0.06, 0.08, 0.95)
	for y: int in range(h):
		for x: int in range(w):
			var is_edge: bool = (x == 0 or x == w - 1 or y == 0 or y == h - 1)
			img.set_pixel(x, y, border_col if is_edge else fill_col)
	return ImageTexture.create_from_image(img)


func _make_checkbox_icon(checked: bool) -> ImageTexture:
	var s: int = 12
	var img: Image = Image.create(s, s, false, Image.FORMAT_RGBA8)
	var border_col: Color = Color(0.46, 0.68, 0.92, 0.90) if checked else Color(0.46, 0.50, 0.56, 0.85)
	var bg_col: Color = Color(0.08, 0.10, 0.12, 0.95)
	var fill_col: Color = Color(0.46, 0.70, 0.94, 0.96)
	for y: int in range(s):
		for x: int in range(s):
			if x == 0 or x == s - 1 or y == 0 or y == s - 1:
				img.set_pixel(x, y, border_col)
			elif checked and x >= 3 and x <= s - 4 and y >= 3 and y <= s - 4:
				img.set_pixel(x, y, fill_col)
			else:
				img.set_pixel(x, y, bg_col)
	return ImageTexture.create_from_image(img)



func _build_compare_panel() -> void:
	_compare_panel = PanelContainer.new()
	_compare_panel.name = "RecoilComparePanel"
	_compare_panel.theme = _theme
	_compare_panel.visible = false
	_compare_panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_compare_panel.offset_left = -796.0
	_compare_panel.offset_right = -424.0
	_compare_panel.offset_top = 8.0
	_compare_panel.offset_bottom = -8.0
	_compare_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.06, 0.07, 0.88), Color(1.0, 1.0, 1.0, 0.16), 10.0, 8.0))

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 6)
	_compare_panel.add_child(root_vbox)

	# Header
	var header_row: HBoxContainer = HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 6)
	var title: Label = _make_label("DEBUG // RECOIL COMPARE", 12, Color(0.86, 0.92, 0.98))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(title)

	_compare_restore_range_btn = _make_flat_button("恢复靶场")
	_compare_restore_range_btn.tooltip_text = "退出定点测试靶板，恢复常规标靶/假人场地"
	_compare_restore_range_btn.pressed.connect(func() -> void:
		_resolve_range_manager()
		if _range_manager != null:
			_range_manager.exit_live_test_target(true)
	)
	header_row.add_child(_compare_restore_range_btn)

	var clear_btn: Button = _make_flat_button("清空")
	clear_btn.pressed.connect(func() -> void: clear_compare_runs())
	header_row.add_child(clear_btn)
	root_vbox.add_child(header_row)

	# Primary live-fire button + fallback simulation button
	var trigger_row: HBoxContainer = HBoxContainer.new()
	trigger_row.add_theme_constant_override("separation", 6)

	var live_btn: Button = _make_flat_button("▶ 开始真实打靶 (实弹)")
	live_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	live_btn.size_flags_stretch_ratio = 1.65
	var fire_normal: StyleBoxFlat = _make_box(Color(0.14, 0.28, 0.38, 0.98), Color(0.32, 0.72, 0.95, 0.85), 1, 8.0, 5.0)
	var fire_hover: StyleBoxFlat = _make_box(Color(0.18, 0.36, 0.48, 1.0), Color(0.48, 0.84, 1.0, 0.95), 1, 8.0, 5.0)
	var fire_pressed: StyleBoxFlat = _make_box(Color(0.10, 0.22, 0.30, 1.0), Color(0.32, 0.72, 0.95, 0.90), 1, 8.0, 5.0)
	live_btn.add_theme_stylebox_override("normal", fire_normal)
	live_btn.add_theme_stylebox_override("hover", fire_hover)
	live_btn.add_theme_stylebox_override("pressed", fire_pressed)
	live_btn.add_theme_color_override("font_color", Color(0.96, 0.99, 1.0))
	live_btn.tooltip_text = "收起面板、自动对靶并真实连射，直观观察后坐力与回正后自动重叠对比"
	live_btn.pressed.connect(func() -> void: start_live_compare_shot())
	trigger_row.add_child(live_btn)

	var sim_btn: Button = _make_flat_button("模拟打靶 (备选)")
	sim_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sim_btn.size_flags_stretch_ratio = 1.0
	sim_btn.tooltip_text = "不离开界面，按相同物理参数瞬时模拟落点"
	sim_btn.pressed.connect(func() -> void: trigger_simulated_compare_shot())
	trigger_row.add_child(sim_btn)
	root_vbox.add_child(trigger_row)

	# Shot count & distance sliders
	var shot_row: HBoxContainer = HBoxContainer.new()
	shot_row.add_theme_constant_override("separation", 6)
	var shot_lbl: Label = _make_label("打靶发数 (发)", 11, Color(0.76, 0.80, 0.86))
	shot_lbl.custom_minimum_size = Vector2(92.0, 0.0)
	_compare_shot_slider = HSlider.new()
	_compare_shot_slider.min_value = 1.0
	_compare_shot_slider.max_value = 60.0
	_compare_shot_slider.step = 1.0
	_compare_shot_slider.value = float(_compare_shot_count)
	_compare_shot_slider.focus_mode = Control.FOCUS_NONE
	_compare_shot_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_compare_shot_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_compare_shot_val = _make_label("%d" % _compare_shot_count, 11, Color(0.76, 0.88, 0.98))
	_compare_shot_val.custom_minimum_size = Vector2(40.0, 0.0)
	_compare_shot_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_compare_shot_slider.value_changed.connect(func(v: float) -> void:
		_compare_shot_count = int(roundf(v))
		_compare_shot_val.text = "%d" % _compare_shot_count
	)
	shot_row.add_child(shot_lbl)
	shot_row.add_child(_compare_shot_slider)
	shot_row.add_child(_compare_shot_val)
	root_vbox.add_child(shot_row)

	var dist_row: HBoxContainer = HBoxContainer.new()
	dist_row.add_theme_constant_override("separation", 6)
	var dist_lbl: Label = _make_label("靶板距离 (m)", 11, Color(0.76, 0.80, 0.86))
	dist_lbl.custom_minimum_size = Vector2(92.0, 0.0)
	_compare_dist_slider = HSlider.new()
	_compare_dist_slider.min_value = 5.0
	_compare_dist_slider.max_value = 54.0
	_compare_dist_slider.step = 1.0
	_compare_dist_slider.value = _compare_distance_m
	_compare_dist_slider.focus_mode = Control.FOCUS_NONE
	_compare_dist_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_compare_dist_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_compare_dist_val = _make_label("%.0fm" % _compare_distance_m, 11, Color(0.76, 0.88, 0.98))
	_compare_dist_val.custom_minimum_size = Vector2(40.0, 0.0)
	_compare_dist_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_compare_dist_slider.value_changed.connect(func(v: float) -> void:
		_compare_distance_m = v
		_compare_dist_val.text = "%.0fm" % _compare_distance_m
	)
	dist_row.add_child(dist_lbl)
	dist_row.add_child(_compare_dist_slider)
	dist_row.add_child(_compare_dist_val)
	root_vbox.add_child(dist_row)

	# Stance row (ADS / Hip)
	var stance_row: HBoxContainer = HBoxContainer.new()
	stance_row.add_theme_constant_override("separation", 4)
	var stance_lbl: Label = _make_label("射击姿态", 11, Color(0.76, 0.80, 0.86))
	stance_lbl.custom_minimum_size = Vector2(92.0, 0.0)
	_compare_ads_btn = _make_flat_button("开镜 ADS")
	_compare_ads_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_compare_ads_btn.pressed.connect(func() -> void:
		_compare_ads_alpha = 1.0
		_sync_compare_controls()
	)
	_compare_hip_btn = _make_flat_button("腰射 Hip")
	_compare_hip_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_compare_hip_btn.pressed.connect(func() -> void:
		_compare_ads_alpha = 0.0
		_sync_compare_controls()
	)
	stance_row.add_child(stance_lbl)
	stance_row.add_child(_compare_ads_btn)
	stance_row.add_child(_compare_hip_btn)
	root_vbox.add_child(stance_row)

	# View mode row (Overlay / Latest / Prev)
	var view_row: HBoxContainer = HBoxContainer.new()
	view_row.add_theme_constant_override("separation", 4)
	_compare_view_overlay_btn = _make_flat_button("重叠对比")
	_compare_view_overlay_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_compare_view_overlay_btn.pressed.connect(func() -> void:
		if _compare_canvas != null:
			_compare_canvas.set_view_mode(RecoilCompareCanvas.ViewMode.OVERLAY)
		_sync_compare_controls()
	)
	_compare_view_latest_btn = _make_flat_button("仅最新")
	_compare_view_latest_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_compare_view_latest_btn.pressed.connect(func() -> void:
		if _compare_canvas != null:
			_compare_canvas.set_view_mode(RecoilCompareCanvas.ViewMode.LATEST_ONLY)
		_sync_compare_controls()
	)
	_compare_view_prev_btn = _make_flat_button("仅上次")
	_compare_view_prev_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_compare_view_prev_btn.pressed.connect(func() -> void:
		if _compare_canvas != null:
			_compare_canvas.set_view_mode(RecoilCompareCanvas.ViewMode.PREV_ONLY)
		_sync_compare_controls()
	)
	view_row.add_child(_compare_view_overlay_btn)
	view_row.add_child(_compare_view_latest_btn)
	view_row.add_child(_compare_view_prev_btn)
	root_vbox.add_child(view_row)

	# Overlay display toggles
	var opt_row: HBoxContainer = HBoxContainer.new()
	opt_row.add_theme_constant_override("separation", 8)
	_compare_traj_chk = CheckBox.new()
	_compare_traj_chk.text = "弹道轨迹线"
	_compare_traj_chk.button_pressed = true
	_compare_traj_chk.focus_mode = Control.FOCUS_NONE
	_compare_traj_chk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_compare_traj_chk.toggled.connect(func(on: bool) -> void:
		if _compare_canvas != null:
			_compare_canvas.set_show_trajectory(on)
	)
	_compare_delta_chk = CheckBox.new()
	_compare_delta_chk.text = "落点差异连线"
	_compare_delta_chk.button_pressed = true
	_compare_delta_chk.focus_mode = Control.FOCUS_NONE
	_compare_delta_chk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_compare_delta_chk.toggled.connect(func(on: bool) -> void:
		if _compare_canvas != null:
			_compare_canvas.set_show_delta_vectors(on)
	)
	opt_row.add_child(_compare_traj_chk)
	opt_row.add_child(_compare_delta_chk)
	root_vbox.add_child(opt_row)

	_compare_clear_decals_chk = CheckBox.new()
	_compare_clear_decals_chk.text = "真实打靶前清空 3D 靶面弹孔"
	_compare_clear_decals_chk.button_pressed = _compare_clear_decals_first
	_compare_clear_decals_chk.focus_mode = Control.FOCUS_NONE
	_compare_clear_decals_chk.toggled.connect(func(on: bool) -> void:
		_compare_clear_decals_first = on
	)
	root_vbox.add_child(_compare_clear_decals_chk)

	# 2D impact canvas
	_compare_canvas = RecoilCompareCanvas.new()
	_compare_canvas.set_font(_font)
	_compare_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_compare_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(_compare_canvas)

	# Legend & Diff footer
	var stats_panel: PanelContainer = PanelContainer.new()
	stats_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.035, 0.042, 0.052, 0.92), Color(1.0, 1.0, 1.0, 0.12), 8.0, 6.0))
	var stats_vbox: VBoxContainer = VBoxContainer.new()
	stats_vbox.add_theme_constant_override("separation", 3)
	stats_panel.add_child(stats_vbox)

	_compare_curr_lbl = _make_label("● 最新: 未触发", 10, RecoilCompareCanvas.COLOR_LATEST)
	_compare_curr_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stats_vbox.add_child(_compare_curr_lbl)

	_compare_prev_lbl = _make_label("● 上次: 无记录", 10, RecoilCompareCanvas.COLOR_PREV)
	_compare_prev_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stats_vbox.add_child(_compare_prev_lbl)

	_compare_diff_lbl = _make_label("Δ 差异: 触发两次打靶后显示对比结果", 10, Color(0.84, 0.88, 0.94))
	_compare_diff_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stats_vbox.add_child(_compare_diff_lbl)

	root_vbox.add_child(stats_panel)
	add_child(_compare_panel)


func _sync_compare_controls() -> void:
	if _compare_shot_slider != null:
		_compare_shot_slider.set_value_no_signal(float(_compare_shot_count))
	if _compare_shot_val != null:
		_compare_shot_val.text = "%d" % _compare_shot_count
	if _compare_dist_slider != null:
		_compare_dist_slider.set_value_no_signal(_compare_distance_m)
	if _compare_dist_val != null:
		_compare_dist_val.text = "%.0fm" % _compare_distance_m

	var is_ads: bool = _compare_ads_alpha >= 0.5
	_apply_toggle_button_state(_compare_ads_btn, is_ads)
	_apply_toggle_button_state(_compare_hip_btn, !is_ads)

	if _compare_canvas != null:
		_apply_toggle_button_state(_compare_view_overlay_btn, _compare_canvas.view_mode == RecoilCompareCanvas.ViewMode.OVERLAY)
		_apply_toggle_button_state(_compare_view_latest_btn, _compare_canvas.view_mode == RecoilCompareCanvas.ViewMode.LATEST_ONLY)
		_apply_toggle_button_state(_compare_view_prev_btn, _compare_canvas.view_mode == RecoilCompareCanvas.ViewMode.PREV_ONLY)

	if _compare_restore_range_btn != null:
		var live_board_on: bool = _range_manager != null and _range_manager.is_live_test_target_active()
		_compare_restore_range_btn.visible = live_board_on


func _refresh_compare_panel() -> void:
	if _compare_canvas != null:
		_compare_canvas.set_runs(_compare_prev_run, _compare_curr_run)
	_sync_compare_controls()

	if _compare_curr_lbl != null:
		if _compare_curr_run.is_empty():
			_compare_curr_lbl.text = "● 最新: 未触发"
		else:
			var cs: Dictionary = _compare_curr_run["stats"]
			var stance_str: String = "开镜" if float(_compare_curr_run["ads_alpha"]) >= 0.5 else "腰射"
			var src_str: String = String(_compare_curr_run.get("source_label", "真实"))
			_compare_curr_lbl.text = "● 最新[%s] %s | %d发@%.0fm(%s/%s) | 高%.2fm 宽%.2fm" % [
				src_str,
				String(_compare_curr_run["label"]),
				int(_compare_curr_run["shot_count"]),
				float(_compare_curr_run["distance_m"]),
				stance_str,
				String(_compare_curr_run["recoil_mode_label"]),
				float(cs["height_span_m"]),
				float(cs["width_span_m"]),
			]

	if _compare_prev_lbl != null:
		if _compare_prev_run.is_empty():
			_compare_prev_lbl.text = "● 上次: 无记录"
		else:
			var ps: Dictionary = _compare_prev_run["stats"]
			var stance_str: String = "开镜" if float(_compare_prev_run["ads_alpha"]) >= 0.5 else "腰射"
			var src_str: String = String(_compare_prev_run.get("source_label", "真实"))
			_compare_prev_lbl.text = "● 上次[%s] %s | %d发@%.0fm(%s/%s) | 高%.2fm 宽%.2fm" % [
				src_str,
				String(_compare_prev_run["label"]),
				int(_compare_prev_run["shot_count"]),
				float(_compare_prev_run["distance_m"]),
				stance_str,
				String(_compare_prev_run["recoil_mode_label"]),
				float(ps["height_span_m"]),
				float(ps["width_span_m"]),
			]

	if _compare_diff_lbl != null:
		if _compare_prev_run.is_empty() or _compare_curr_run.is_empty():
			_compare_diff_lbl.text = "Δ 差异: 调参后再次触发即可重叠对比落点差异"
		else:
			var diff: Dictionary = RecoilTargetSimulator.compute_comparison(_compare_prev_run, _compare_curr_run)
			_compare_diff_lbl.text = "Δ 差异(新-旧): 高 %+.2fm | 宽 %+.2fm | 均偏 %.2fm (最大 %.2fm)" % [
				float(diff["delta_height_m"]),
				float(diff["delta_width_m"]),
				float(diff["mean_point_delta_m"]),
				float(diff["max_point_delta_m"]),
			]
