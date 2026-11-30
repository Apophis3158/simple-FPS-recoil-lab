class_name GunplayTuningHUD
extends CanvasLayer

## Live Gunplay Tuning Drawer (Tab) + Always-Visible Preset Corner Badge.
## Exposes 4 built-in presets, per-parameter sliders, aim-ray mode, infinite ammo,
## instant reload, and one-key decal clearing.

var is_panel_open: bool = false

var _weapon_manager: WeaponManager = null
var _shoot_manager: ShootManager = null
var _camera_holder: CameraHolder = null
var _is_syncing_ui: bool = false

var _font: SystemFont = null

# Corner badge nodes
var _badge_accent: ColorRect = null
var _badge_title: Label = null
var _badge_metrics: Label = null

# Drawer nodes
var _drawer: PanelContainer = null
var _preset_buttons: Array[Button] = []
var _slider_bindings: Array[Dictionary] = []
var _aim_mode_btn: Button = null
var _recoil_mode_btn: Button = null
var _pattern_decouple_chk: CheckButton = null
var _inf_ammo_chk: CheckButton = null
var _inst_reload_chk: CheckButton = null
var _ads_toggle_chk: CheckButton = null
var _decal_count_label: Label = null


func _ready() -> void:
	layer = 2
	_weapon_manager = get_node_or_null("%WeaponManager") as WeaponManager
	_shoot_manager = get_node_or_null("%ShootManager") as ShootManager
	_camera_holder = get_node_or_null("%CameraHolder") as CameraHolder

	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "SimHei", "Segoe UI", "Sans-Serif"])

	_build_corner_badge()
	_build_tuning_drawer()
	_connect_signals()
	_sync_ui_from_state()
	_refresh_badge()


func _input(event: InputEvent) -> void:
	if is_panel_open and event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.pressed and !key_ev.echo and key_ev.keycode == KEY_ESCAPE:
			set_panel_open(false)
			get_viewport().set_input_as_handled()
			return

	if event.is_action_pressed(&"play_char_toggle_tuning_hud_action"):
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed(&"play_char_toggle_tuning_hud_action"):
		set_panel_open(!is_panel_open)

	if Input.is_action_just_pressed(&"play_char_preset_1_action"):
		_select_preset(0)
	elif Input.is_action_just_pressed(&"play_char_preset_2_action"):
		_select_preset(1)
	elif Input.is_action_just_pressed(&"play_char_preset_3_action"):
		_select_preset(2)
	elif Input.is_action_just_pressed(&"play_char_preset_4_action"):
		_select_preset(3)

	_refresh_badge()


func set_panel_open(open: bool) -> void:
	if is_panel_open == open:
		return
	is_panel_open = open
	if _drawer != null:
		_drawer.visible = open
	if _camera_holder != null:
		_camera_holder.set_ui_panel_open(open)
	if open:
		_sync_ui_from_state()


func _connect_signals() -> void:
	if _weapon_manager != null:
		_weapon_manager.preset_changed.connect(_on_preset_changed)
		_weapon_manager.decals_changed.connect(_on_decals_changed)
		_weapon_manager.recoil_mode_changed.connect(_on_recoil_mode_changed)
	if _shoot_manager != null:
		_shoot_manager.aim_ray_mode_changed.connect(_on_aim_mode_changed)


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


func _select_preset(index: int) -> void:
	if _weapon_manager != null:
		_weapon_manager.apply_gunplay_preset(index)


func _build_corner_badge() -> void:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "PresetCornerBadge"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	panel.offset_left = -295.0
	panel.offset_right = 295.0
	panel.offset_top = 8.0
	panel.offset_bottom = 78.0

	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.07, 0.10, 0.78)
	style.border_width_left = 1
	style.border_width_right = 1
	style.border_width_top = 1
	style.border_width_bottom = 1
	style.border_color = Color(1.0, 1.0, 1.0, 0.14)
	style.corner_radius_top_left = 6
	style.corner_radius_top_right = 6
	style.corner_radius_bottom_left = 6
	style.corner_radius_bottom_right = 6
	style.content_margin_left = 8.0
	style.content_margin_right = 10.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 6.0
	panel.add_theme_stylebox_override("panel", style)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 8)
	panel.add_child(hbox)

	_badge_accent = ColorRect.new()
	_badge_accent.custom_minimum_size = Vector2(6.0, 0.0)
	_badge_accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(_badge_accent)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 2)
	hbox.add_child(vbox)

	_badge_title = _make_label("", 13, Color(0.96, 0.97, 1.0))
	vbox.add_child(_badge_title)

	_badge_metrics = _make_label("", 11, Color(0.76, 0.82, 0.90))
	vbox.add_child(_badge_metrics)

	var hint: Label = _make_label("[Tab] 调参  [1-4] 预设  [B] 判定  [V] 弹道  [R] 满弹  [C] 清孔  [LShift] 屏息", 10, Color(0.62, 0.68, 0.76))
	vbox.add_child(hint)

	add_child(panel)


func _build_tuning_drawer() -> void:
	_drawer = PanelContainer.new()
	_drawer.name = "TuningDrawer"
	_drawer.visible = false
	_drawer.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_drawer.offset_left = -435.0
	_drawer.offset_right = -10.0
	_drawer.offset_top = 48.0
	_drawer.offset_bottom = -12.0

	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.07, 0.10, 0.90)
	style.border_width_left = 1
	style.border_width_right = 1
	style.border_width_top = 1
	style.border_width_bottom = 1
	style.border_color = Color(0.42, 0.55, 0.78, 0.45)
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_left = 8
	style.corner_radius_bottom_right = 8
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 10.0
	_drawer.add_theme_stylebox_override("panel", style)

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 8)
	_drawer.add_child(root_vbox)

	# Header
	var header_row: HBoxContainer = HBoxContainer.new()
	var title: Label = _make_label("COD 枪械手感实时调参台", 15, Color(0.98, 0.98, 1.0))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(title)

	var close_btn: Button = _make_button("收起 [Tab]", Color(0.24, 0.28, 0.36))
	close_btn.pressed.connect(func() -> void: set_panel_open(false))
	header_row.add_child(close_btn)
	root_vbox.add_child(header_row)

	# 4 Presets Grid
	var preset_grid: GridContainer = GridContainer.new()
	preset_grid.columns = 2
	preset_grid.add_theme_constant_override("h_separation", 6)
	preset_grid.add_theme_constant_override("v_separation", 6)
	root_vbox.add_child(preset_grid)

	_preset_buttons.clear()
	for preset in GunplayPresets.get_presets():
		var idx: int = int(preset["id"])
		var col: Color = preset["decal_color"]
		var btn: Button = _make_button("%s (%s)" % [preset["short_name"], preset["color_name"]], col * 0.45)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(func() -> void: _select_preset(idx))
		preset_grid.add_child(btn)
		_preset_buttons.append(btn)

	# Tabs
	var tabs: TabContainer = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.focus_mode = Control.FOCUS_NONE
	if tabs.get_tab_bar() != null:
		tabs.get_tab_bar().focus_mode = Control.FOCUS_NONE
	tabs.add_theme_font_override("font", _font)
	tabs.add_theme_font_size_override("font_size", 12)
	root_vbox.add_child(tabs)

	# Tab 1: 后坐力
	var recoil_box: VBoxContainer = _add_tab_scroll(tabs, "后坐力")

	_recoil_mode_btn = _make_button("弹道模式 [V]: 固定弹道 (Pattern)", Color(0.14, 0.38, 0.42))
	_recoil_mode_btn.pressed.connect(func() -> void:
		if _weapon_manager != null:
			_weapon_manager.toggle_recoil_mode()
	)
	recoil_box.add_child(_recoil_mode_btn)

	var pattern_hint: Label = _make_label(
		"固定弹道(默认)：弹道可复现，但每发抖动 / 散布 / 呼吸晃动保持与随机模式同等强度（按连发序号确定性生成）；[V] 切换随机后坐力",
		10, Color(0.66, 0.78, 0.88),
	)
	pattern_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	recoil_box.add_child(pattern_hint)

	_add_slider(recoil_box, "固定弹道垂直倍率", "pattern_pitch_scale", 0.0, 3.0, 0.05, "%.2f")
	_add_slider(recoil_box, "固定弹道水平倍率", "pattern_yaw_scale", 0.0, 3.0, 0.05, "%.2f")
	_add_slider(recoil_box, "停火重置延时 (s)", "pattern_reset_delay", 0.05, 2.0, 0.05, "%.2f")
	_add_slider(recoil_box, "固定模式视觉抖动倍率", "pattern_visual_jitter", 0.0, 2.0, 0.05, "%.2f")
	_add_slider(recoil_box, "固定模式散布倍率", "pattern_spread_scale", 0.0, 2.0, 0.05, "%.2f")
	_add_slider(recoil_box, "固定模式待机噪声倍率", "pattern_idle_noise_scale", 0.0, 1.0, 0.05, "%.2f")

	_pattern_decouple_chk = _make_check("固定模式弹道与待机/移动晃动解耦")
	_pattern_decouple_chk.toggled.connect(func(on: bool) -> void:
		if _is_syncing_ui or _weapon_manager == null:
			return
		var pattern_profile: GunplayProfile = _weapon_manager.get_active_gunplay_profile()
		if pattern_profile != null:
			pattern_profile.pattern_ballistics_decoupled = on
	)
	recoil_box.add_child(_pattern_decouple_chk)

	_add_slider(recoil_box, "射速 (RPM)", "fire_rate_rpm", 300.0, 1200.0, 10.0, "%.0f")
	_add_slider(recoil_box, "View Kick 垂直抬升 (°)", "view_pitch_deg", 0.0, 5.0, 0.05, "%.2f")
	_add_slider(recoil_box, "View Kick 水平随机 (°)", "view_yaw_random_deg", 0.0, 2.5, 0.05, "%.2f")
	_add_slider(recoil_box, "View Kick 水平趋势 (°)", "view_yaw_bias_deg", -1.5, 1.5, 0.05, "%.2f")
	_add_slider(recoil_box, "View Kick 回正速度", "view_recovery_speed", 1.0, 20.0, 0.5, "%.1f")
	_add_slider(recoil_box, "View Kick 回正比例", "view_recovery_ratio", 0.0, 1.0, 0.05, "%.2f")
	_add_slider(recoil_box, "Gun Kick Z 后撞 (cm)", "gun_kickback_z", 0.0, 8.0, 0.2, "%.1f", 100.0)
	_add_slider(recoil_box, "Gun Kick 枪口上跳 (°)", "gun_pitch_deg", 0.0, 6.0, 0.1, "%.1f")
	_add_slider(recoil_box, "Gun Kick 滚转抖动 (°)", "gun_roll_random_deg", 0.0, 8.0, 0.1, "%.1f")
	_add_slider(recoil_box, "Gun Kick 弹簧刚度", "gun_pos_stiffness", 60.0, 600.0, 10.0, "%.0f", 1.0, "gun_rot_stiffness")
	_add_slider(recoil_box, "Gun Kick 弹簧阻尼", "gun_pos_damping", 4.0, 45.0, 0.5, "%.1f", 1.0, "gun_rot_damping")

	# Tab 2: 晃动与瞄准
	var motion_box: VBoxContainer = _add_tab_scroll(tabs, "晃动与瞄准")
	_add_slider(motion_box, "Idle Sway 晃动幅度", "idle_sway_scale", 0.0, 2.5, 0.05, "%.2f")
	_add_slider(motion_box, "Idle Sway 呼吸频率", "idle_frequency", 0.2, 3.5, 0.05, "%.2f")
	_add_slider(motion_box, "Gun Bob 移动晃动幅度", "gun_bob_scale", 0.0, 2.5, 0.05, "%.2f")
	_add_slider(motion_box, "ADS 开镜速度", "ads_speed", 4.0, 25.0, 0.5, "%.1f")

	# Tab 3: 靶场与判定
	var range_box: VBoxContainer = _add_tab_scroll(tabs, "靶场与判定")

	_aim_mode_btn = _make_button("射击判定模式 [B]: 真实枪口/红点射线", Color(0.18, 0.30, 0.48))
	_aim_mode_btn.pressed.connect(func() -> void:
		if _shoot_manager != null:
			_shoot_manager.toggle_aim_ray_mode()
	)
	range_box.add_child(_aim_mode_btn)

	_inf_ammo_chk = _make_check("无限弹药 (Infinite Ammo)")
	_inf_ammo_chk.toggled.connect(func(on: bool) -> void:
		if _is_syncing_ui or _weapon_manager == null:
			return
		_weapon_manager.infinite_ammo_enabled = on
		if on:
			_weapon_manager.instant_refill_ammo()
	)
	range_box.add_child(_inf_ammo_chk)

	_inst_reload_chk = _make_check("R 键瞬间满弹 (Instant Reload)")
	_inst_reload_chk.toggled.connect(func(on: bool) -> void:
		if _is_syncing_ui or _weapon_manager == null:
			return
		_weapon_manager.instant_reload_enabled = on
	)
	range_box.add_child(_inst_reload_chk)

	_ads_toggle_chk = _make_check("右键切换开镜 (ADS Toggle)")
	_ads_toggle_chk.toggled.connect(func(on: bool) -> void:
		if _is_syncing_ui or _weapon_manager == null:
			return
		_weapon_manager.ads_toggle_mode = on
	)
	range_box.add_child(_ads_toggle_chk)

	var clear_btn: Button = _make_button("一键清空全部弹孔 [C]", Color(0.55, 0.18, 0.18))
	clear_btn.pressed.connect(func() -> void:
		if _weapon_manager != null:
			_weapon_manager.clear_all_decals()
	)
	range_box.add_child(clear_btn)

	var refill_btn: Button = _make_button("立即满弹 [R]", Color(0.18, 0.42, 0.28))
	refill_btn.pressed.connect(func() -> void:
		if _weapon_manager != null:
			_weapon_manager.instant_refill_ammo()
	)
	range_box.add_child(refill_btn)

	var reset_btn: Button = _make_button("恢复默认均衡预设 [2]", Color(0.26, 0.28, 0.36))
	reset_btn.pressed.connect(func() -> void:
		var idx: int = _weapon_manager.active_preset_index if (_weapon_manager != null and _weapon_manager.active_preset_index >= 0) else 1
		_select_preset(idx)
	)
	range_box.add_child(reset_btn)

	_decal_count_label = _make_label("当前弹孔数: 0 / 800", 12, Color(0.75, 0.85, 0.95))
	range_box.add_child(_decal_count_label)

	add_child(_drawer)


func _add_tab_scroll(tabs: TabContainer, tab_title: String) -> VBoxContainer:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = tab_title
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 6)
	scroll.add_child(vbox)
	tabs.add_child(scroll)
	return vbox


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
) -> void:
	var row: VBoxContainer = VBoxContainer.new()
	row.add_theme_constant_override("separation", 2)

	var top: HBoxContainer = HBoxContainer.new()
	var name_lbl: Label = _make_label(label_text, 11, Color(0.86, 0.90, 0.96))
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var val_lbl: Label = _make_label("0", 11, Color(0.65, 0.88, 1.0))
	top.add_child(name_lbl)
	top.add_child(val_lbl)
	row.add_child(top)

	var slider: HSlider = HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step_v
	slider.focus_mode = Control.FOCUS_NONE
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(slider)

	slider.value_changed.connect(func(ui_val: float) -> void:
		val_lbl.text = fmt % ui_val
		if _is_syncing_ui or _weapon_manager == null:
			return
		var profile: GunplayProfile = _weapon_manager.get_active_gunplay_profile()
		if profile == null:
			return
		var actual: float = ui_val / ui_scale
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
	})


func _sync_ui_from_state() -> void:
	if _weapon_manager == null:
		return
	_is_syncing_ui = true

	var profile: GunplayProfile = _weapon_manager.get_active_gunplay_profile()
	if profile != null:
		for b in _slider_bindings:
			var prop_name: StringName = StringName(b["prop"])
			if prop_name in profile:
				var ui_val: float = float(profile.get(prop_name)) * float(b["scale"])
				var slider: HSlider = b["slider"]
				slider.value = ui_val
				var lbl: Label = b["val_label"]
				lbl.text = String(b["fmt"]) % ui_val

	if _aim_mode_btn != null and _shoot_manager != null:
		var mode_str: String = "真实枪口/红点射线" if _shoot_manager.aim_ray_mode == ShootManager.AimRayMode.TRUE_OPTIC_MUZZLE else "屏幕中心射线"
		_aim_mode_btn.text = "射击判定模式 [B]: %s" % mode_str

	if _recoil_mode_btn != null and _weapon_manager != null:
		_recoil_mode_btn.text = "弹道模式 [V]: %s" % _weapon_manager.get_recoil_mode_label()
	if _pattern_decouple_chk != null and profile != null:
		_pattern_decouple_chk.button_pressed = profile.pattern_ballistics_decoupled

	if _inf_ammo_chk != null:
		_inf_ammo_chk.button_pressed = _weapon_manager.infinite_ammo_enabled
	if _inst_reload_chk != null:
		_inst_reload_chk.button_pressed = _weapon_manager.instant_reload_enabled
	if _ads_toggle_chk != null:
		_ads_toggle_chk.button_pressed = _weapon_manager.ads_toggle_mode

	_is_syncing_ui = false


func _refresh_badge() -> void:
	if _weapon_manager == null:
		return
	if _badge_accent != null:
		_badge_accent.color = _weapon_manager.active_decal_color

	var color_tag: String = _get_color_label(_weapon_manager.active_preset_index)
	if _badge_title != null:
		_badge_title.text = "当前预设：%s  [弹孔色: %s]" % [_weapon_manager.active_preset_name, color_tag]

	var profile: GunplayProfile = _weapon_manager.get_active_gunplay_profile()
	var decal_count: int = _weapon_manager.decal_pool.get_active_count() if _weapon_manager.decal_pool != null else 0
	var decal_cap: int = _weapon_manager.decal_pool.get_capacity() if _weapon_manager.decal_pool != null else 800
	var mode_short: String = "真实枪口" if (_shoot_manager != null and _shoot_manager.aim_ray_mode == ShootManager.AimRayMode.TRUE_OPTIC_MUZZLE) else "屏幕中心"
	var ballistics_tag: String = "随机"
	if _weapon_manager.is_fixed_pattern():
		ballistics_tag = "固定 %s" % _weapon_manager.get_pattern_progress()

	if _badge_metrics != null and profile != null:
		_badge_metrics.text = "RPM %.0f | 镜头上跳 %.2f° | 枪身Z %.1fcm/%.1f° | 弹道: %s | 判定: %s | 弹孔: %d/%d" % [
			profile.fire_rate_rpm,
			profile.view_pitch_deg,
			profile.gun_kickback_z * 100.0,
			profile.gun_pitch_deg,
			ballistics_tag,
			mode_short,
			decal_count,
			decal_cap,
		]

	if _decal_count_label != null:
		_decal_count_label.text = "当前弹孔数: %d / %d" % [decal_count, decal_cap]


func _get_color_label(idx: int) -> String:
	match idx:
		0: return "红色"
		1: return "蓝色"
		2: return "绿色"
		3: return "紫色"
		_: return "黄色"


func _make_label(text_str: String, size_px: int, col: Color) -> Label:
	var lbl: Label = Label.new()
	lbl.text = text_str
	lbl.add_theme_font_override("font", _font)
	lbl.add_theme_font_size_override("font_size", size_px)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	lbl.add_theme_constant_override("outline_size", 2)
	return lbl


func _make_button(text_str: String, bg: Color) -> Button:
	var btn: Button = Button.new()
	btn.text = text_str
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_override("font", _font)
	btn.add_theme_font_size_override("font_size", 12)
	var normal: StyleBoxFlat = StyleBoxFlat.new()
	normal.bg_color = bg
	normal.corner_radius_top_left = 5
	normal.corner_radius_top_right = 5
	normal.corner_radius_bottom_left = 5
	normal.corner_radius_bottom_right = 5
	normal.content_margin_left = 8.0
	normal.content_margin_right = 8.0
	normal.content_margin_top = 6.0
	normal.content_margin_bottom = 6.0
	btn.add_theme_stylebox_override("normal", normal)
	var hover: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	hover.bg_color = bg.lightened(0.18)
	btn.add_theme_stylebox_override("hover", hover)
	var pressed: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	pressed.bg_color = bg.darkened(0.18)
	btn.add_theme_stylebox_override("pressed", pressed)
	return btn


func _make_check(text_str: String) -> CheckButton:
	var chk: CheckButton = CheckButton.new()
	chk.text = text_str
	chk.focus_mode = Control.FOCUS_NONE
	chk.add_theme_font_override("font", _font)
	chk.add_theme_font_size_override("font_size", 12)
	return chk
