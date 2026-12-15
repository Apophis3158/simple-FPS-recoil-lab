class_name RecoilRangePanel
extends VBoxContainer

## Tab 5 ("Settings"): Language switcher (English / 中文), RangeManager mode
## switcher, decal/dummy quick actions, range props toggle, SCREEN_CENTER [B]
## control group, infinite ammo, and player locomotion Debug HUD switch.

signal aim_mode_changed
signal environment_changed
signal language_changed(lang: String)

var _weapon_manager: WeaponManager = null
var _shoot_manager: ShootManager = null
var _hud: HUD = null
var _range_manager: RangeManager = null
var _syncing: bool = false

var _lang_sec_lbl: Label = null
var _lang_btns: Dictionary = {}
var _range_sec_lbl: Label = null
var _range_mode_btns: Dictionary = {}
var _clear_btn: Button = null
var _reset_dummy_btn: Button = null
var _ctrl_sec_lbl: Label = null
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
	apply_locale()
	sync_from_state()


func set_range_manager(range_manager: RangeManager) -> void:
	_range_manager = range_manager
	sync_from_state()


func apply_locale() -> void:
	if _lang_sec_lbl != null: _lang_sec_lbl.text = RecoilLabL10n.t("sec_language")
	if _range_sec_lbl != null: _range_sec_lbl.text = RecoilLabL10n.t("sec_range_mode")
	var mode_keys: Dictionary = {
		RangeManager.RangeMode.BULLSEYE_CLEAN: "range_bullseye",
		RangeManager.RangeMode.DUMMY_RANGE: "range_dummy",
		RangeManager.RangeMode.COMBINED: "range_combined",
	}
	for rm_v: Variant in mode_keys.keys():
		if _range_mode_btns.has(rm_v):
			(_range_mode_btns[rm_v] as Button).text = RecoilLabL10n.t(String(mode_keys[rm_v]))
	if _clear_btn != null: _clear_btn.text = RecoilLabL10n.t("clear_decals")
	if _reset_dummy_btn != null: _reset_dummy_btn.text = RecoilLabL10n.t("reset_dummies")
	if _ctrl_sec_lbl != null: _ctrl_sec_lbl.text = RecoilLabL10n.t("sec_lab_controls")
	if _props_chk != null: _props_chk.text = RecoilLabL10n.t("chk_props")
	if _screen_center_chk != null: _screen_center_chk.text = RecoilLabL10n.t("chk_screen_center")
	if _inf_ammo_chk != null: _inf_ammo_chk.text = RecoilLabL10n.t("chk_inf_ammo")
	if _debug_hud_chk != null: _debug_hud_chk.text = RecoilLabL10n.t("chk_debug_hud")
	sync_from_state()


func _build_content() -> void:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED

	var box: VBoxContainer = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 6)

	_lang_sec_lbl = RecoilLabTheme.make_section_header(box, RecoilLabL10n.t("sec_language"))
	var lang_row: HBoxContainer = HBoxContainer.new()
	lang_row.name = "LanguageSwitcherRow"
	lang_row.add_theme_constant_override("separation", 4)
	for entry: Dictionary in [{ "code": "en", "label": "English" }, { "code": "zh", "label": "中文" }]:
		var code: String = String(entry["code"])
		var btn: Button = RecoilLabTheme.make_button(String(entry["label"]), 23.0)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(func() -> void:
			if RecoilLabL10n.get_lang() != code:
				language_changed.emit(code)
		)
		lang_row.add_child(btn)
		_lang_btns[code] = btn
	box.add_child(lang_row)

	RecoilLabTheme.make_separator(box)
	_range_sec_lbl = RecoilLabTheme.make_section_header(box, RecoilLabL10n.t("sec_range_mode"))
	var range_row: HBoxContainer = HBoxContainer.new()
	range_row.add_theme_constant_override("separation", 4)
	var modes: Array[Dictionary] = [
		{ "mode": RangeManager.RangeMode.BULLSEYE_CLEAN, "key": "range_bullseye" },
		{ "mode": RangeManager.RangeMode.DUMMY_RANGE, "key": "range_dummy" },
		{ "mode": RangeManager.RangeMode.COMBINED, "key": "range_combined" },
	]
	for m: Dictionary in modes:
		var rm_mode: RangeManager.RangeMode = m["mode"] as RangeManager.RangeMode
		var btn: Button = RecoilLabTheme.make_button(RecoilLabL10n.t(String(m["key"])), 23.0)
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
	_clear_btn = RecoilLabTheme.make_button(RecoilLabL10n.t("clear_decals"), 23.0)
	_clear_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_clear_btn.pressed.connect(func() -> void:
		if _weapon_manager != null:
			_weapon_manager.clear_all_decals()
	)
	action_row.add_child(_clear_btn)
	_reset_dummy_btn = RecoilLabTheme.make_button(RecoilLabL10n.t("reset_dummies"), 23.0)
	_reset_dummy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_reset_dummy_btn.pressed.connect(func() -> void:
		if _range_manager != null:
			_range_manager.reset_fallen_dummies()
	)
	action_row.add_child(_reset_dummy_btn)
	box.add_child(action_row)

	RecoilLabTheme.make_separator(box)
	_ctrl_sec_lbl = RecoilLabTheme.make_section_header(box, RecoilLabL10n.t("sec_lab_controls"))

	_props_chk = _add_checkbox(box, RecoilLabL10n.t("chk_props"), func(on: bool) -> void:
		if _range_manager != null:
			_range_manager.set_props_enabled(on)
	)
	_screen_center_chk = _add_checkbox(box, RecoilLabL10n.t("chk_screen_center"), func(on: bool) -> void:
		if _shoot_manager != null:
			_shoot_manager.set_aim_ray_mode(ShootManager.AimRayMode.SCREEN_CENTER if on else ShootManager.AimRayMode.TRUE_OPTIC_MUZZLE)
			aim_mode_changed.emit()
	)
	_inf_ammo_chk = _add_checkbox(box, RecoilLabL10n.t("chk_inf_ammo"), func(on: bool) -> void:
		if _weapon_manager != null:
			_weapon_manager.infinite_ammo_enabled = on
			_weapon_manager.instant_reload_enabled = on
	)
	_debug_hud_chk = _add_checkbox(box, RecoilLabL10n.t("chk_debug_hud"), func(on: bool) -> void:
		if _hud != null:
			_hud.set_player_debug_visible(on)
	)

	scroll.add_child(box)
	add_child(scroll)


func sync_from_state() -> void:
	_syncing = true
	var cur_lang: String = RecoilLabL10n.get_lang()
	for code_v: Variant in _lang_btns.keys():
		RecoilLabTheme.style_toggle(_lang_btns[code_v] as Button, String(code_v) == cur_lang, RecoilLabTheme.COLOR_ACCENT)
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
