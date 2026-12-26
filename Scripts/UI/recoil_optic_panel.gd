class_name RecoilOpticPanel
extends VBoxContainer

## Tab 4 ("Optics"): Optic eye relief, ADS zoom, ADS speed, ADS sensitivity
## multiplier, and ADS toggle mode. Captures each weapon's factory WeaponResource
## defaults so per-slider `↺` and right-click reset restore factory optic values
## (and preset baseline for ads_speed) without being overwritten by recoil resets.

signal optic_modified(param_key: String)
signal profile_modified(param_key: String)

const OPTIC_RES_KEYS: Array[String] = [
	"ads_eye_distance",
	"ads_zoom_multiplier",
	"ads_sensitivity_multiplier",
]

var _weapon_manager: WeaponManager = null
var _syncing: bool = false
var _controls: Dictionary = {}
var _factory_defaults: Dictionary = {}
var _sec_lbl: Label = null
var _note_lbl: Label = null
var _ads_toggle_chk: CheckBox = null
var _reset_all_btn: Button = null


func setup(weapon_manager: WeaponManager) -> void:
	_weapon_manager = weapon_manager
	add_theme_constant_override("separation", 5)
	_capture_weapon_factory_defaults()
	_build_content()
	apply_locale()
	sync_from_state()


func apply_locale() -> void:
	if _sec_lbl != null: _sec_lbl.text = RecoilLabL10n.t("sec_optics")
	if _reset_all_btn != null:
		_reset_all_btn.text = RecoilLabL10n.t("reset_weapon_optics")
		_reset_all_btn.tooltip_text = RecoilLabL10n.t("reset_weapon_optics_tip")
	var map: Dictionary = {
		"ads_eye_distance": ["opt_eye_dist", "opt_eye_dist_tip"],
		"ads_zoom_multiplier": ["opt_zoom", "opt_zoom_tip"],
		"ads_speed": ["opt_speed", "opt_speed_tip"],
		"ads_sensitivity_multiplier": ["opt_sens", "opt_sens_tip"],
	}
	for key_v: Variant in map.keys():
		var key: String = String(key_v)
		if !_controls.has(key): continue
		var pair: Array = map[key] as Array
		var ctl: Dictionary = _controls[key]
		var tip: String = RecoilLabL10n.t(String(pair[1]))
		(ctl["name_label"] as Label).text = RecoilLabL10n.t(String(pair[0]))
		(ctl["name_label"] as Label).tooltip_text = tip
		(ctl["row"] as HBoxContainer).tooltip_text = tip
		(ctl["slider"] as HSlider).tooltip_text = tip
		if ctl["reset_btn"] != null:
			(ctl["reset_btn"] as Button).tooltip_text = RecoilLabL10n.t("theme_reset_tip")
	if _ads_toggle_chk != null: _ads_toggle_chk.text = RecoilLabL10n.t("opt_ads_toggle")
	if _note_lbl != null: _note_lbl.text = RecoilLabL10n.t("opt_note")


func _capture_weapon_factory_defaults() -> void:
	if _weapon_manager == null:
		return
	for wid_v: Variant in _weapon_manager.weapon_list.keys():
		var wid: int = int(wid_v)
		if _factory_defaults.has(wid):
			continue
		var slot: WeaponSlot = _weapon_manager.weapon_list[wid] as WeaponSlot
		if slot != null and slot.resources != null:
			var res: WeaponResource = slot.resources
			_factory_defaults[wid] = {
				"ads_eye_distance": res.ads_eye_distance,
				"ads_zoom_multiplier": res.ads_zoom_multiplier,
				"ads_sensitivity_multiplier": res.ads_sensitivity_multiplier,
				"ads_speed": res.ads_speed,
			}


func _build_content() -> void:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED

	var box: VBoxContainer = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 6)

	var head: HBoxContainer = HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	_sec_lbl = RecoilLabTheme.make_label(RecoilLabL10n.t("sec_optics"), 11, RecoilLabTheme.COLOR_ACCENT)
	_sec_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_sec_lbl)
	_reset_all_btn = RecoilLabTheme.make_button(RecoilLabL10n.t("reset_weapon_optics"), 23.0)
	_reset_all_btn.custom_minimum_size = Vector2(92.0, 23.0)
	_reset_all_btn.clip_text = true
	_reset_all_btn.tooltip_text = RecoilLabL10n.t("reset_weapon_optics_tip")
	_reset_all_btn.pressed.connect(reset_weapon_optics)
	head.add_child(_reset_all_btn)
	box.add_child(head)

	_controls["ads_eye_distance"] = RecoilLabTheme.make_slider_row(
		box, RecoilLabL10n.t("opt_eye_dist"), 0.06, 0.28, 0.005, "%.3fm",
		func(v: float) -> void: _on_weapon_res_slider("ads_eye_distance", v),
		RecoilLabL10n.t("opt_eye_dist_tip"),
		func() -> void: reset_param("ads_eye_distance"),
	)
	_controls["ads_zoom_multiplier"] = RecoilLabTheme.make_slider_row(
		box, RecoilLabL10n.t("opt_zoom"), 1.0, 2.5, 0.05, "%.2fx",
		func(v: float) -> void: _on_weapon_res_slider("ads_zoom_multiplier", v),
		RecoilLabL10n.t("opt_zoom_tip"),
		func() -> void: reset_param("ads_zoom_multiplier"),
	)
	_controls["ads_speed"] = RecoilLabTheme.make_slider_row(
		box, RecoilLabL10n.t("opt_speed"), 4.0, 25.0, 0.5, "%.1f",
		func(v: float) -> void: _on_ads_speed_slider(v),
		RecoilLabL10n.t("opt_speed_tip"),
		func() -> void: reset_param("ads_speed"),
	)
	_controls["ads_sensitivity_multiplier"] = RecoilLabTheme.make_slider_row(
		box, RecoilLabL10n.t("opt_sens"), 0.25, 1.25, 0.05, "%.2fx",
		func(v: float) -> void: _on_weapon_res_slider("ads_sensitivity_multiplier", v),
		RecoilLabL10n.t("opt_sens_tip"),
		func() -> void: reset_param("ads_sensitivity_multiplier"),
	)

	RecoilLabTheme.make_separator(box)
	_ads_toggle_chk = CheckBox.new()
	_ads_toggle_chk.text = RecoilLabL10n.t("opt_ads_toggle")
	_ads_toggle_chk.focus_mode = Control.FOCUS_NONE
	_ads_toggle_chk.toggled.connect(func(on: bool) -> void:
		if !_syncing and _weapon_manager != null:
			_weapon_manager.ads_toggle_mode = on
	)
	box.add_child(_ads_toggle_chk)

	_note_lbl = RecoilLabTheme.make_label(RecoilLabL10n.t("opt_note"), 10, RecoilLabTheme.COLOR_MUTED)
	_note_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_note_lbl)

	scroll.add_child(box)
	add_child(scroll)


func sync_from_state() -> void:
	_capture_weapon_factory_defaults()
	_syncing = true
	var p: GunplayProfile = _weapon_manager.get_active_gunplay_profile() if _weapon_manager != null else null
	var res: WeaponResource = _weapon_manager.current_weapon.resources if (_weapon_manager != null and _weapon_manager.current_weapon != null) else null
	var any_res_dirty: bool = false
	if res != null:
		for key_v: Variant in _controls.keys():
			var key: String = String(key_v)
			var ctl: Dictionary = _controls[key]
			var v: float = p.ads_speed if (key == "ads_speed" and p != null) else float(res.get(StringName(key)))
			var base_v: float = _baseline_val(key, res)
			var dirty: bool = absf(v - base_v) > 0.0005
			if dirty and OPTIC_RES_KEYS.has(key):
				any_res_dirty = true
			(ctl["slider"] as HSlider).value = v
			(ctl["value_label"] as Label).text = String(ctl["fmt"]) % v
			RecoilLabTheme.style_reset_button(ctl["reset_btn"] as Button, dirty)
	if _reset_all_btn != null:
		RecoilLabTheme.style_reset_button(_reset_all_btn, any_res_dirty)
	if _ads_toggle_chk != null and _weapon_manager != null:
		_ads_toggle_chk.button_pressed = _weapon_manager.ads_toggle_mode
	_syncing = false


func reset_param(key: String) -> void:
	if _weapon_manager == null or _weapon_manager.current_weapon == null or _weapon_manager.current_weapon.resources == null:
		return
	var res: WeaponResource = _weapon_manager.current_weapon.resources
	var base_v: float = _baseline_val(key, res)
	if key == "ads_speed":
		var p: GunplayProfile = _weapon_manager.get_active_gunplay_profile()
		if p != null: p.ads_speed = base_v
		res.ads_speed = base_v
		sync_from_state()
		profile_modified.emit("ads_speed")
	else:
		res.set(StringName(key), base_v)
		sync_from_state()
		optic_modified.emit(key)


func reset_weapon_optics() -> void:
	if _weapon_manager == null or _weapon_manager.current_weapon == null or _weapon_manager.current_weapon.resources == null:
		return
	var res: WeaponResource = _weapon_manager.current_weapon.resources
	for key: String in OPTIC_RES_KEYS:
		res.set(StringName(key), _baseline_val(key, res))
	sync_from_state()
	optic_modified.emit("weapon_optics")


func _on_weapon_res_slider(prop: String, val: float) -> void:
	if _syncing or _weapon_manager == null or _weapon_manager.current_weapon == null:
		return
	var res: WeaponResource = _weapon_manager.current_weapon.resources
	if res != null:
		res.set(StringName(prop), val)
		sync_from_state()
		optic_modified.emit(prop)


func _on_ads_speed_slider(val: float) -> void:
	if _syncing or _weapon_manager == null:
		return
	var p: GunplayProfile = _weapon_manager.get_active_gunplay_profile()
	if p != null: p.ads_speed = val
	if _weapon_manager.current_weapon != null and _weapon_manager.current_weapon.resources != null:
		_weapon_manager.current_weapon.resources.ads_speed = val
	sync_from_state()
	profile_modified.emit("ads_speed")


func _baseline_val(key: String, res: WeaponResource) -> float:
	if key == "ads_speed":
		var idx: int = _weapon_manager.last_preset_index if _weapon_manager != null else 0
		return GunplayPresets.get_preset_value(idx, "ads_speed", 12.5)
	if res != null and _factory_defaults.has(res.weapon_id):
		var snap: Dictionary = _factory_defaults[res.weapon_id] as Dictionary
		if snap.has(key):
			return float(snap[key])
	return float(res.get(StringName(key))) if res != null else 0.0
