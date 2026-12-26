class_name RecoilLabHUD
extends CanvasLayer

## Top-level coordinator for the FPS Recoil Laboratory HUD:
## Tab-toggled edge-docked dual-dock workbench (Left RecoilComparePanel +
## Right pinned RecoilLabTopbar & 5 tabs: Outer / Values / Physics / Optics /
## Settings), live-fire progress banner, and LiveRecoilTester lifecycle.

var is_panel_open: bool = false

var _weapon_manager: WeaponManager = null
var _shoot_manager: ShootManager = null
var _camera_holder: CameraHolder = null
var _hud: HUD = null
var _range_manager: RangeManager = null
var _live_tester: LiveRecoilTester = null
var _font: Font = null
var _theme: Theme = null
var _live_banner: PanelContainer = null
var _badge_line1: Label = null
var _badge_line2: Label = null
var _drawer: PanelContainer = null
var _topbar: RecoilLabTopbar = null
var _tab_btns: Array[Button] = []
var _tabs: TabContainer = null
var _core_panel: RecoilCorePanel = null
var _values_panel: RecoilValuesPanel = null
var _physics_panel: RecoilPhysicsPanel = null
var _optic_panel: RecoilOpticPanel = null
var _range_panel: RecoilRangePanel = null
var _compare_panel: RecoilComparePanel = null


func _ready() -> void:
	layer = 2
	_weapon_manager = get_node_or_null("%WeaponManager") as WeaponManager
	_shoot_manager = get_node_or_null("%ShootManager") as ShootManager
	_camera_holder = get_node_or_null("%CameraHolder") as CameraHolder
	_hud = get_node_or_null("%HUD") as HUD
	_font = RecoilLabTheme.create_font()
	_theme = RecoilLabTheme.build_theme(_font)

	_live_tester = LiveRecoilTester.new()
	_live_tester.name = "LiveRecoilTester"
	add_child(_live_tester)
	_live_tester.test_completed.connect(_on_live_test_completed)
	_live_tester.test_aborted.connect(func() -> void: set_panel_open(true); _refresh_badge())
	_live_tester.shot_progress.connect(func(_f: int, _t: int) -> void: _refresh_badge())

	_resolve_range_manager()
	_build_live_banner()
	_build_workbench_panels()
	_connect_signals()
	if _hud != null:
		_hud.set_hotkey_hint(RecoilLabL10n.t("badge_hotkeys"))
	if get_viewport() != null:
		get_viewport().size_changed.connect(_update_responsive_layout)
	_update_responsive_layout()
	_refresh_badge()
	set_panel_open(true)


func _resolve_range_manager() -> void:
	if (_range_manager != null and is_instance_valid(_range_manager)) or !is_inside_tree():
		return
	_range_manager = get_tree().get_first_node_in_group(&"range_manager") as RangeManager
	if _live_tester != null:
		_live_tester.configure(_weapon_manager, _shoot_manager, _camera_holder, _range_manager)
	if _range_manager != null:
		if !_range_manager.range_config_changed.is_connected(_on_range_config_changed):
			_range_manager.range_config_changed.connect(_on_range_config_changed)
		if _range_panel != null: _range_panel.set_range_manager(_range_manager)
		if _compare_panel != null: _compare_panel.set_range_manager(_range_manager)


func _build_live_banner() -> void:
	_live_banner = PanelContainer.new()
	_live_banner.name = "LiveFireBanner"
	_live_banner.theme = _theme
	_live_banner.visible = false
	_live_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_live_banner.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_live_banner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_live_banner.clip_contents = true
	_live_banner.offset_left = -460.0; _live_banner.offset_top = 10.0; _live_banner.offset_right = -12.0; _live_banner.offset_bottom = 54.0
	_live_banner.add_theme_stylebox_override("panel", RecoilLabTheme.make_box(Color(0.05, 0.06, 0.08, 0.88), RecoilLabTheme.COLOR_BORDER, 1, 8.0, 5.0, 4))

	var col: VBoxContainer = VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 2)
	_badge_line1 = RecoilLabTheme.make_label("", 11, Color.WHITE)
	_badge_line1.clip_text = true
	_badge_line2 = RecoilLabTheme.make_label("", 10, RecoilLabTheme.COLOR_MUTED)
	_badge_line2.clip_text = true
	col.add_child(_badge_line1); col.add_child(_badge_line2)
	_live_banner.add_child(col); add_child(_live_banner)


func _build_workbench_panels() -> void:
	_drawer = PanelContainer.new()
	_drawer.name = "RecoilLabDrawer"
	_drawer.theme = _theme
	_drawer.visible = false
	_drawer.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_drawer.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_drawer.clip_contents = true
	_drawer.add_theme_stylebox_override("panel", RecoilLabTheme.make_dock_box(false))
	_drawer.offset_left = -456.0; _drawer.offset_top = 0.0; _drawer.offset_right = 0.0; _drawer.offset_bottom = 0.0

	var drawer_root: VBoxContainer = VBoxContainer.new()
	drawer_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	drawer_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	drawer_root.add_theme_constant_override("separation", 6)

	_topbar = RecoilLabTopbar.new()
	_topbar.name = "RecoilLabTopbar"
	_topbar.setup(_weapon_manager)
	drawer_root.add_child(_topbar)
	RecoilLabTheme.make_separator(drawer_root)

	var tab_row: HBoxContainer = HBoxContainer.new()
	tab_row.name = "WorkbenchTabRow"
	tab_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_row.add_theme_constant_override("separation", 4)
	_tab_btns.clear()
	for i: int in range(5):
		var tbtn: Button = RecoilLabTheme.make_button("", 23.0)
		tbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tbtn.clip_text = true
		tbtn.add_theme_font_size_override("font_size", 10)
		tbtn.pressed.connect(func() -> void: _select_tab(i))
		tab_row.add_child(tbtn)
		_tab_btns.append(tbtn)
	drawer_root.add_child(tab_row)

	_tabs = TabContainer.new()
	_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs.tabs_visible = false
	_tabs.focus_mode = Control.FOCUS_NONE
	_tabs.tab_changed.connect(func(_idx: int) -> void: _sync_tab_buttons())

	_core_panel = RecoilCorePanel.new(); _core_panel.name = "Outer"; _core_panel.setup(_weapon_manager); _tabs.add_child(_core_panel)
	_values_panel = RecoilValuesPanel.new(); _values_panel.name = "Values"; _values_panel.setup(_weapon_manager); _tabs.add_child(_values_panel)
	_physics_panel = RecoilPhysicsPanel.new(); _physics_panel.name = "Physics"; _physics_panel.setup(_weapon_manager); _tabs.add_child(_physics_panel)
	_optic_panel = RecoilOpticPanel.new(); _optic_panel.name = "Optics"; _optic_panel.setup(_weapon_manager); _tabs.add_child(_optic_panel)
	_range_panel = RecoilRangePanel.new(); _range_panel.name = "Settings"; _range_panel.setup(_weapon_manager, _shoot_manager, _hud, _range_manager); _tabs.add_child(_range_panel)
	_apply_tab_titles()
	_sync_tab_buttons()

	drawer_root.add_child(_tabs); _drawer.add_child(drawer_root); add_child(_drawer)

	_compare_panel = RecoilComparePanel.new()
	_compare_panel.name = "RecoilCompareDock"
	_compare_panel.theme = _theme
	_compare_panel.visible = false
	_compare_panel.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	_compare_panel.clip_contents = true
	_compare_panel.add_theme_stylebox_override("panel", RecoilLabTheme.make_dock_box(true))
	_compare_panel.offset_left = 0.0; _compare_panel.offset_top = 0.0; _compare_panel.offset_right = 420.0; _compare_panel.offset_bottom = 0.0
	_compare_panel.setup(_weapon_manager, _shoot_manager, _range_manager, _font)
	add_child(_compare_panel)


func _update_responsive_layout() -> void:
	var vp: Viewport = get_viewport()
	var vp_w: float = vp.get_visible_rect().size.x if vp != null else 1152.0
	if vp_w < 320.0: vp_w = 1152.0
	var right_w: float = clampf(vp_w * 0.37, 360.0, 456.0)
	var left_w: float = clampf(vp_w * 0.33, 330.0, 420.0)
	var max_pair: float = maxf(vp_w - 16.0, 620.0)
	if left_w + right_w > max_pair:
		var ratio: float = max_pair / (left_w + right_w)
		right_w = floorf(right_w * ratio); left_w = floorf(left_w * ratio)
	if _drawer != null:
		_drawer.offset_left = -right_w; _drawer.offset_right = 0.0
		_drawer.offset_top = 0.0; _drawer.offset_bottom = 0.0
	if _compare_panel != null:
		_compare_panel.offset_left = 0.0; _compare_panel.offset_right = left_w
		_compare_panel.offset_top = 0.0; _compare_panel.offset_bottom = 0.0


func _connect_signals() -> void:
	_topbar.preset_requested.connect(_select_preset)
	_topbar.reset_baseline_requested.connect(func() -> void:
		if _weapon_manager != null: _select_preset(_weapon_manager.last_preset_index)
	)
	_topbar.weapon_selected.connect(func(wid: int) -> void:
		if _weapon_manager != null and _weapon_manager.select_weapon_by_id(wid):
			_core_panel.clear_isolation(false); _sync_all_panels()
	)
	_topbar.rng_mode_toggle_requested.connect(func() -> void:
		if _weapon_manager != null: _weapon_manager.toggle_recoil_mode()
	)
	_core_panel.profile_modified.connect(_on_profile_modified)
	_core_panel.isolation_changed.connect(func(_t: String) -> void: _refresh_badge())
	_values_panel.profile_modified.connect(_on_profile_modified)
	_physics_panel.profile_modified.connect(_on_profile_modified)
	_optic_panel.profile_modified.connect(_on_profile_modified)
	_optic_panel.optic_modified.connect(func(_k: String) -> void: _compare_panel.request_preview_refresh(); _refresh_badge())
	_range_panel.environment_changed.connect(_refresh_badge)
	_range_panel.language_changed.connect(set_language)
	_compare_panel.live_single_requested.connect(func() -> void: start_live_compare_shot())
	_compare_panel.exit_live_board_requested.connect(func() -> void:
		if _range_manager != null: _range_manager.exit_live_test_target(true)
	)
	if _weapon_manager != null:
		_weapon_manager.preset_changed.connect(_on_external_state_changed)
		_weapon_manager.recoil_mode_changed.connect(func(_m: int) -> void: _on_external_state_changed())
		_weapon_manager.weapon_stack_updated.connect(_on_external_state_changed)


func _input(event: InputEvent) -> void:
	if _live_tester != null and _live_tester.is_running():
		if event is InputEventKey:
			var k: InputEventKey = event as InputEventKey
			if k.pressed and !k.echo and (k.keycode == KEY_ESCAPE or k.keycode == KEY_TAB):
				_live_tester.abort_test(); get_viewport().set_input_as_handled()
		return
	if is_panel_open and event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.pressed and !key_ev.echo and key_ev.keycode == KEY_ESCAPE:
			set_panel_open(false); get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed(&"play_char_toggle_tuning_hud_action"):
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if _range_manager == null: _resolve_range_manager()
	if _live_tester != null and _live_tester.is_running():
		_refresh_badge(); return
	if Input.is_action_just_pressed(&"play_char_toggle_tuning_hud_action"): set_panel_open(!is_panel_open)


func set_panel_open(open: bool) -> void:
	if is_panel_open == open: return
	is_panel_open = open
	_drawer.visible = open; _compare_panel.visible = open
	if _camera_holder != null: _camera_holder.set_ui_panel_open(open)
	if open:
		_update_responsive_layout(); _sync_all_panels(); _compare_panel.refresh_preview_now()


func set_language(lang: String) -> void:
	RecoilLabL10n.set_lang(lang)
	if _weapon_manager != null:
		_weapon_manager.refresh_preset_name_for_locale()
	_apply_tab_titles()
	if _topbar != null: _topbar.apply_locale()
	if _core_panel != null: _core_panel.apply_locale()
	if _values_panel != null: _values_panel.apply_locale()
	if _physics_panel != null: _physics_panel.apply_locale()
	if _optic_panel != null: _optic_panel.apply_locale()
	if _range_panel != null: _range_panel.apply_locale()
	if _compare_panel != null: _compare_panel.apply_locale(); _compare_panel.refresh_preview_now()
	if _hud != null: _hud.set_hotkey_hint(RecoilLabL10n.t("badge_hotkeys"))
	_refresh_badge()


func _apply_tab_titles() -> void:
	if _tabs == null or _tabs.get_tab_count() < 5: return
	var keys: Array[String] = ["tab_outer", "tab_values", "tab_physics", "tab_optics", "tab_settings"]
	for i: int in range(keys.size()):
		var title: String = RecoilLabL10n.t(keys[i])
		_tabs.set_tab_title(i, title)
		if i < _tab_btns.size(): _tab_btns[i].text = title


func _select_tab(index: int) -> void:
	if _tabs != null:
		_tabs.current_tab = clampi(index, 0, _tabs.get_tab_count() - 1); _sync_tab_buttons()

func _sync_tab_buttons() -> void:
	if _tabs == null: return
	for i: int in range(_tab_btns.size()):
		RecoilLabTheme.style_toggle(_tab_btns[i], i == _tabs.current_tab, RecoilLabTheme.COLOR_ACCENT)


func set_compare_params(shot_count: int, distance_m: float, ads_alpha: float = 1.0) -> void: _compare_panel.set_params(shot_count, distance_m, ads_alpha)
func trigger_compare_shot() -> Dictionary: return _compare_panel.trigger_simulated_snapshot()
func start_live_compare_shot() -> bool:
	if _weapon_manager == null or _live_tester == null or _compare_panel == null:
		return false
	_resolve_range_manager()
	var label: String = _compare_panel.next_run_label()
	set_panel_open(false)
	var ok: bool = _live_tester.start_test(_compare_panel.shot_count, _compare_panel.distance_m, _compare_panel.ads_alpha, label, _compare_panel.clear_decals_first, _range_manager, _compare_panel.simulate_move_bob)
	if !ok:
		_compare_panel.rollback_run_seq(); set_panel_open(true)
	_refresh_badge()
	return ok
func clear_compare_runs() -> void: _compare_panel.clear_runs()
func get_compare_runs() -> Array[Dictionary]: return _compare_panel.get_runs()
func get_preview_run() -> Dictionary: return _compare_panel.get_preview_run()
func get_live_tester() -> LiveRecoilTester: return _live_tester
func get_drawer() -> PanelContainer: return _drawer
func get_core_panel() -> RecoilCorePanel: return _core_panel
func get_values_panel() -> RecoilValuesPanel: return _values_panel
func get_physics_panel() -> RecoilPhysicsPanel: return _physics_panel
func get_optic_panel() -> RecoilOpticPanel: return _optic_panel
func get_range_panel() -> RecoilRangePanel: return _range_panel
func get_compare_panel() -> RecoilComparePanel: return _compare_panel


func _select_preset(index: int) -> void:
	if _weapon_manager != null:
		_core_panel.clear_isolation(false)
		_weapon_manager.apply_gunplay_preset(index)


func _on_profile_modified(_key: String) -> void:
	if _weapon_manager != null: _weapon_manager.refresh_preset_custom_state(_core_panel.has_active_isolation())
	_sync_subpanels(); _compare_panel.request_preview_refresh(); _refresh_badge()

func _on_external_state_changed(_a: Variant = null, _b: Variant = null, _c: Variant = null) -> void:
	_sync_all_panels(); _compare_panel.refresh_preview_now()

func _on_range_config_changed() -> void:
	_range_panel.sync_from_state(); _compare_panel.refresh_view(); _refresh_badge()

func _on_live_test_completed(result: Dictionary) -> void:
	_compare_panel.record_run(result); set_panel_open(true); _refresh_badge()

func _sync_subpanels() -> void:
	_topbar.sync_from_state(); _core_panel.sync_from_profile(); _values_panel.sync_from_state()
	_physics_panel.sync_from_state(); _optic_panel.sync_from_state(); _range_panel.sync_from_state()

func _sync_all_panels() -> void:
	_sync_subpanels(); _compare_panel.refresh_view(); _refresh_badge()


func _refresh_badge() -> void:
	if _live_banner == null or _weapon_manager == null: return
	var running: bool = _live_tester != null and _live_tester.is_running()
	_live_banner.visible = running
	if !running:
		return
	_badge_line1.text = _live_tester.get_progress_text()
	_badge_line2.text = RecoilLabL10n.fmt("badge_live_line2", [_weapon_manager.active_preset_name])
