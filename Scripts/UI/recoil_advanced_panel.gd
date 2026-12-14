class_name RecoilAdvancedPanel
extends VBoxContainer

## Secondary tab ("高级物理 & 场地"):
##   - Burst phase multipliers (IRM / SRM)
##   - View & Gun centering speeds and recovery ratio
##   - Spring stiffness / damping & fine axis controls
##   - Optic eye relief / ADS tuning
##   - RangeManager modes, SCREEN_CENTER [B] control toggle, ammo & Debug HUD switch

signal profile_modified(param_key: String)
signal environment_changed

const PROFILE_SLIDERS: Array[Dictionary] = [
	# IRM / SRM
	{ "sec": "连射阶段倍率 (sym.gg IRM / SRM)", "prop": "irm_shots", "label": "IRM 前 N 发", "min": 0.0, "max": 12.0, "step": 1.0, "fmt": "%.0f 发", "is_int": true },
	{ "prop": "irm_view_mult", "label": "IRM 镜头倍率", "min": 0.0, "max": 2.5, "step": 0.05, "fmt": "%.2fx" },
	{ "prop": "irm_gun_mult", "label": "IRM 枪跳倍率", "min": 0.0, "max": 2.5, "step": 0.05, "fmt": "%.2fx" },
	{ "prop": "srm_start_shot", "label": "SRM 起始发数", "min": 2.0, "max": 25.0, "step": 1.0, "fmt": "第 %.0f 发", "is_int": true },
	{ "prop": "srm_view_mult", "label": "SRM 镜头倍率", "min": 0.0, "max": 2.5, "step": 0.05, "fmt": "%.2fx" },
	{ "prop": "srm_gun_mult", "label": "SRM 枪跳倍率", "min": 0.0, "max": 2.5, "step": 0.05, "fmt": "%.2fx" },
	# Centering Speed
	{ "sec": "回正速率 (Centering Speed)", "prop": "view_recovery_delay", "label": "镜头回正延迟", "min": 0.0, "max": 0.4, "step": 0.01, "fmt": "%.2fs" },
	{ "prop": "view_recovery_speed", "label": "镜头回正速度", "min": 1.0, "max": 25.0, "step": 0.5, "fmt": "%.1f" },
	{ "prop": "view_recovery_ratio", "label": "镜头自动回正比", "min": 0.0, "max": 1.0, "step": 0.05, "fmt": "%.2f" },
	{ "prop": "gun_centering_delay", "label": "枪跳回正延迟", "min": 0.0, "max": 0.3, "step": 0.01, "fmt": "%.2fs" },
	{ "prop": "gun_centering_speed", "label": "枪跳回正速度", "min": 1.0, "max": 30.0, "step": 0.5, "fmt": "%.1f" },
	# Fine Axes & Springs
	{ "sec": "精细轴向与弹簧刚度/阻尼", "prop": "fire_rate_rpm", "label": "射速 (RPM)", "min": 300.0, "max": 1200.0, "step": 10.0, "fmt": "%.0f" },
	{ "prop": "view_yaw_bias_deg", "label": "水平偏向 (Bias)", "min": -2.0, "max": 2.0, "step": 0.05, "fmt": "%.2f°" },
	{ "prop": "gun_kick_yaw_deg", "label": "枪跳水平 Yaw", "min": 0.0, "max": 5.0, "step": 0.05, "fmt": "%.2f°" },
	{ "prop": "idle_jitter_amplitude_deg", "label": "高频 Idle Jitter", "min": 0.0, "max": 0.6, "step": 0.01, "fmt": "%.2f°" },
	{ "prop": "view_stiffness", "label": "镜头弹簧刚度", "min": 40.0, "max": 500.0, "step": 10.0, "fmt": "%.0f" },
	{ "prop": "view_damping", "label": "镜头弹簧阻尼", "min": 4.0, "max": 50.0, "step": 0.5, "fmt": "%.1f" },
	{ "prop": "gun_rot_stiffness", "label": "枪跳弹簧刚度", "min": 40.0, "max": 600.0, "step": 10.0, "fmt": "%.0f" },
	{ "prop": "gun_rot_damping", "label": "枪跳弹簧阻尼", "min": 4.0, "max": 50.0, "step": 0.5, "fmt": "%.1f" },
	{ "prop": "gun_pos_stiffness", "label": "视觉后撞刚度", "min": 60.0, "max": 600.0, "step": 10.0, "fmt": "%.0f" },
	{ "prop": "gun_pos_damping", "label": "视觉后撞阻尼", "min": 4.0, "max": 50.0, "step": 0.5, "fmt": "%.1f" },
]

var _weapon_manager: WeaponManager = null
var _shoot_manager: ShootManager = null
var _hud: HUD = null
var _range_manager: RangeManager = null
var _syncing: bool = false

var _profile_controls: Dictionary = {}
var _optic_controls: Dictionary = {}
var _range_mode_btns: Dictionary = {}
var _props_chk: CheckBox = null
var _screen_center_chk: CheckBox = null
var _inf_ammo_chk: CheckBox = null
var _ads_toggle_chk: CheckBox = null
var _debug_hud_chk: CheckBox = null


func setup(
	weapon_manager: WeaponManager,
	shoot_manager: ShootManager,
	hud: HUD,
	range_manager: RangeManager,
) -> void:
	_weapon_manager = weapon_manager
	_shoot_manager = shoot_manager
	_hud = hud
	_range_manager = range_manager
	add_theme_constant_override("separation", 4)
	_build_content()
	sync_from_state()


func set_range_manager(range_manager: RangeManager) -> void:
	_range_manager = range_manager
	sync_from_state()


func _build_content() -> void:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED

	var box: VBoxContainer = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 5)

	for spec: Dictionary in PROFILE_SLIDERS:
		if spec.has("sec"):
			if !_profile_controls.is_empty():
				RecoilLabTheme.make_separator(box)
			RecoilLabTheme.make_section_header(box, String(spec["sec"]))
		var prop: String = String(spec["prop"])
		var is_int: bool = bool(spec.get("is_int", false))
		var ctl: Dictionary = RecoilLabTheme.make_slider_row(
			box,
			String(spec["label"]),
			float(spec["min"]),
			float(spec["max"]),
			float(spec["step"]),
			String(spec["fmt"]),
			func(v: float) -> void: _on_profile_slider(prop, v, is_int),
		)
		_profile_controls[prop] = ctl

	# Optic & ADS section
	RecoilLabTheme.make_separator(box)
	RecoilLabTheme.make_section_header(box, "瞄具与开镜手感")
	_optic_controls["ads_eye_distance"] = RecoilLabTheme.make_slider_row(
		box, "开镜瞳距 (m)", 0.06, 0.28, 0.005, "%.3fm",
		func(v: float) -> void: _on_weapon_res_slider("ads_eye_distance", v),
	)
	_optic_controls["ads_zoom_multiplier"] = RecoilLabTheme.make_slider_row(
		box, "开镜缩放倍率", 1.0, 2.5, 0.05, "%.2fx",
		func(v: float) -> void: _on_weapon_res_slider("ads_zoom_multiplier", v),
	)
	_optic_controls["ads_speed"] = RecoilLabTheme.make_slider_row(
		box, "开镜速度", 4.0, 25.0, 0.5, "%.1f",
		func(v: float) -> void: _on_ads_speed_slider(v),
	)
	_optic_controls["ads_sensitivity_multiplier"] = RecoilLabTheme.make_slider_row(
		box, "开镜灵敏度比", 0.25, 1.25, 0.05, "%.2fx",
		func(v: float) -> void: _on_weapon_res_slider("ads_sensitivity_multiplier", v),
	)
	_ads_toggle_chk = _add_checkbox(box, "右键切换开镜 (ADS Toggle)", func(on: bool) -> void:
		if _weapon_manager != null:
			_weapon_manager.ads_toggle_mode = on
	)

	# Range & Debug controls
	RecoilLabTheme.make_separator(box)
	RecoilLabTheme.make_section_header(box, "靶场模式 & 实验室对照 (Debug)")
	var range_row: HBoxContainer = HBoxContainer.new()
	range_row.add_theme_constant_override("separation", 4)
	var modes: Array[Dictionary] = [
		{ "mode": RangeManager.RangeMode.BULLSEYE_CLEAN, "label": "简洁标靶" },
		{ "mode": RangeManager.RangeMode.DUMMY_RANGE, "label": "假人靶场" },
		{ "mode": RangeManager.RangeMode.COMBINED, "label": "标靶+假人" },
	]
	for m: Dictionary in modes:
		var rm_mode: RangeManager.RangeMode = m["mode"] as RangeManager.RangeMode
		var btn: Button = RecoilLabTheme.make_button(String(m["label"]), 22.0)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(func() -> void:
			if _range_manager != null:
				_range_manager.set_range_mode(rm_mode)
				sync_from_state()
				environment_changed.emit()
		)
		range_row.add_child(btn)
		_range_mode_btns[rm_mode] = btn
	box.add_child(range_row)

	var action_row: HBoxContainer = HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 4)
	var clear_btn: Button = RecoilLabTheme.make_button("清弹孔 [C]", 22.0)
	clear_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clear_btn.pressed.connect(func() -> void:
		if _weapon_manager != null:
			_weapon_manager.clear_all_decals()
	)
	action_row.add_child(clear_btn)
	var reset_dummy_btn: Button = RecoilLabTheme.make_button("扶起假人", 22.0)
	reset_dummy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset_dummy_btn.pressed.connect(func() -> void:
		if _range_manager != null:
			_range_manager.reset_fallen_dummies()
	)
	action_row.add_child(reset_dummy_btn)
	box.add_child(action_row)

	_props_chk = _add_checkbox(box, "显示场地附加物 (箱子/斜坡)", func(on: bool) -> void:
		if _range_manager != null:
			_range_manager.set_props_enabled(on)
	)
	_screen_center_chk = _add_checkbox(box, "SCREEN_CENTER [B] 传统屏幕中心对照", func(on: bool) -> void:
		if _shoot_manager != null:
			_shoot_manager.set_aim_ray_mode(ShootManager.AimRayMode.SCREEN_CENTER if on else ShootManager.AimRayMode.TRUE_OPTIC_MUZZLE)
			profile_modified.emit("aim_ray_mode")
	)
	_inf_ammo_chk = _add_checkbox(box, "无限弹药 / 瞬时满弹", func(on: bool) -> void:
		if _weapon_manager != null:
			_weapon_manager.infinite_ammo_enabled = on
			_weapon_manager.instant_reload_enabled = on
	)
	_debug_hud_chk = _add_checkbox(box, "显示左上角底层运动 Debug HUD", func(on: bool) -> void:
		if _hud != null:
			_hud.set_player_debug_visible(on)
	)

	scroll.add_child(box)
	add_child(scroll)


func sync_from_state() -> void:
	_syncing = true
	var p: GunplayProfile = _weapon_manager.get_active_gunplay_profile() if _weapon_manager != null else null
	if p != null:
		for prop_v: Variant in _profile_controls.keys():
			var prop: String = String(prop_v)
			var ctl: Dictionary = _profile_controls[prop]
			var v: float = float(p.get(StringName(prop)))
			(ctl["slider"] as HSlider).value = v
			(ctl["value_label"] as Label).text = String(ctl["fmt"]) % v

	var res: WeaponResource = _weapon_manager.current_weapon.resources if (_weapon_manager != null and _weapon_manager.current_weapon != null) else null
	if res != null:
		for key_v: Variant in _optic_controls.keys():
			var key: String = String(key_v)
			var ctl: Dictionary = _optic_controls[key]
			var v: float = p.ads_speed if (key == "ads_speed" and p != null) else float(res.get(StringName(key)))
			(ctl["slider"] as HSlider).value = v
			(ctl["value_label"] as Label).text = String(ctl["fmt"]) % v

	if _ads_toggle_chk != null and _weapon_manager != null:
		_ads_toggle_chk.button_pressed = _weapon_manager.ads_toggle_mode
	if _inf_ammo_chk != null and _weapon_manager != null:
		_inf_ammo_chk.button_pressed = _weapon_manager.infinite_ammo_enabled
	if _screen_center_chk != null and _shoot_manager != null:
		_screen_center_chk.button_pressed = (_shoot_manager.aim_ray_mode == ShootManager.AimRayMode.SCREEN_CENTER)
	if _debug_hud_chk != null and _hud != null:
		_debug_hud_chk.button_pressed = _hud.is_player_debug_visible()

	if _range_manager != null:
		var cur_mode: RangeManager.RangeMode = _range_manager.get_range_mode()
		for rm_v: Variant in _range_mode_btns.keys():
			RecoilLabTheme.style_toggle(_range_mode_btns[rm_v] as Button, rm_v == cur_mode, RecoilLabTheme.COLOR_ACCENT)
		if _props_chk != null:
			_props_chk.button_pressed = _range_manager.props_enabled
	_syncing = false


func _on_profile_slider(prop: String, val: float, is_int: bool) -> void:
	if _syncing or _weapon_manager == null:
		return
	var p: GunplayProfile = _weapon_manager.get_active_gunplay_profile()
	if p == null:
		return
	p.set(StringName(prop), int(roundf(val)) if is_int else val)
	profile_modified.emit(prop)


func _on_weapon_res_slider(prop: String, val: float) -> void:
	if _syncing or _weapon_manager == null or _weapon_manager.current_weapon == null:
		return
	var res: WeaponResource = _weapon_manager.current_weapon.resources
	if res != null:
		res.set(StringName(prop), val)
		profile_modified.emit(prop)


func _on_ads_speed_slider(val: float) -> void:
	if _syncing or _weapon_manager == null:
		return
	var p: GunplayProfile = _weapon_manager.get_active_gunplay_profile()
	if p != null:
		p.ads_speed = val
	if _weapon_manager.current_weapon != null and _weapon_manager.current_weapon.resources != null:
		_weapon_manager.current_weapon.resources.ads_speed = val
	profile_modified.emit("ads_speed")


func _add_checkbox(parent: Control, text: String, on_toggle: Callable) -> CheckBox:
	var chk: CheckBox = CheckBox.new()
	chk.text = text
	chk.focus_mode = Control.FOCUS_NONE
	chk.toggled.connect(func(on: bool) -> void:
		if !_syncing:
			on_toggle.call(on)
	)
	parent.add_child(chk)
	return chk
