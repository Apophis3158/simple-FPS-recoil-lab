class_name RecoilRangePanel
extends VBoxContainer

## Tab 5 ("靶场对照"): RangeManager mode switcher, decal/dummy quick actions,
## range props toggle, SCREEN_CENTER [B] control group, infinite ammo, and
## player locomotion Debug HUD switch.

signal aim_mode_changed
signal environment_changed

var _weapon_manager: WeaponManager = null
var _shoot_manager: ShootManager = null
var _hud: HUD = null
var _range_manager: RangeManager = null
var _syncing: bool = false

var _range_mode_btns: Dictionary = {}
var _props_chk: CheckBox = null
var _screen_center_chk: CheckBox = null
var _inf_ammo_chk: CheckBox = null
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
	add_theme_constant_override("separation", 5)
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
	box.add_theme_constant_override("separation", 6)

	RecoilLabTheme.make_section_header(box, "靶场场景模式")
	var range_row: HBoxContainer = HBoxContainer.new()
	range_row.add_theme_constant_override("separation", 4)
	var modes: Array[Dictionary] = [
		{ "mode": RangeManager.RangeMode.BULLSEYE_CLEAN, "label": "简洁标靶" },
		{ "mode": RangeManager.RangeMode.DUMMY_RANGE, "label": "假人靶场" },
		{ "mode": RangeManager.RangeMode.COMBINED, "label": "标靶+假人" },
	]
	for m: Dictionary in modes:
		var rm_mode: RangeManager.RangeMode = m["mode"] as RangeManager.RangeMode
		var btn: Button = RecoilLabTheme.make_button(String(m["label"]), 23.0)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.clip_text = true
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
	var clear_btn: Button = RecoilLabTheme.make_button("清弹孔 [C]", 23.0)
	clear_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clear_btn.pressed.connect(func() -> void:
		if _weapon_manager != null:
			_weapon_manager.clear_all_decals()
	)
	action_row.add_child(clear_btn)
	var reset_dummy_btn: Button = RecoilLabTheme.make_button("扶起假人", 23.0)
	reset_dummy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset_dummy_btn.pressed.connect(func() -> void:
		if _range_manager != null:
			_range_manager.reset_fallen_dummies()
	)
	action_row.add_child(reset_dummy_btn)
	box.add_child(action_row)

	RecoilLabTheme.make_separator(box)
	RecoilLabTheme.make_section_header(box, "实验室对照组 & Debug")

	_props_chk = _add_checkbox(box, "显示场地附加物 (箱子/斜坡)", func(on: bool) -> void:
		if _range_manager != null:
			_range_manager.set_props_enabled(on)
	)
	_screen_center_chk = _add_checkbox(box, "SCREEN_CENTER [B] 传统屏幕中心对照", func(on: bool) -> void:
		if _shoot_manager != null:
			_shoot_manager.set_aim_ray_mode(ShootManager.AimRayMode.SCREEN_CENTER if on else ShootManager.AimRayMode.TRUE_OPTIC_MUZZLE)
			aim_mode_changed.emit()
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
