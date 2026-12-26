class_name RecoilPhysicsPanel
extends VBoxContainer

## Tab 3 ("Physics"): Burst phase multipliers (IRM / SRM), View & Gun centering
## speeds, and second-order spring stiffness/damping parameters. Every slider has
## one-click `↺` and right-click reset back to the last-selected preset baseline.

signal profile_modified(param_key: String)

const PHYSICS_SLIDERS: Array[Dictionary] = [
	{ "sec": "sec_irm_srm", "prop": "irm_shots", "min": 0.0, "max": 12.0, "step": 1.0, "fmt_key": "phy_irm_shots_fmt", "is_int": true },
	{ "prop": "irm_view_mult", "min": 0.0, "max": 2.5, "step": 0.05, "fmt": "%.2fx" },
	{ "prop": "irm_gun_mult", "min": 0.0, "max": 2.5, "step": 0.05, "fmt": "%.2fx" },
	{ "prop": "srm_start_shot", "min": 2.0, "max": 25.0, "step": 1.0, "fmt_key": "phy_srm_start_shot_fmt", "is_int": true },
	{ "prop": "srm_view_mult", "min": 0.0, "max": 2.5, "step": 0.05, "fmt": "%.2fx" },
	{ "prop": "srm_gun_mult", "min": 0.0, "max": 2.5, "step": 0.05, "fmt": "%.2fx" },
	{ "sec": "sec_centering", "prop": "view_recovery_delay", "min": 0.0, "max": 0.4, "step": 0.01, "fmt": "%.2fs" },
	{ "prop": "view_recovery_speed", "min": 1.0, "max": 25.0, "step": 0.5, "fmt": "%.1f" },
	{ "prop": "view_recovery_ratio", "min": 0.0, "max": 1.0, "step": 0.05, "fmt": "%.2f" },
	{ "prop": "gun_centering_delay", "min": 0.0, "max": 0.3, "step": 0.01, "fmt": "%.2fs" },
	{ "prop": "gun_centering_speed", "min": 1.0, "max": 30.0, "step": 0.5, "fmt": "%.1f" },
	{ "sec": "sec_springs", "prop": "view_stiffness", "min": 40.0, "max": 500.0, "step": 10.0, "fmt": "%.0f" },
	{ "prop": "view_damping", "min": 4.0, "max": 50.0, "step": 0.5, "fmt": "%.1f" },
	{ "prop": "gun_rot_stiffness", "min": 40.0, "max": 600.0, "step": 10.0, "fmt": "%.0f" },
	{ "prop": "gun_rot_damping", "min": 4.0, "max": 50.0, "step": 0.5, "fmt": "%.1f" },
	{ "prop": "gun_pos_stiffness", "min": 60.0, "max": 600.0, "step": 10.0, "fmt": "%.0f" },
	{ "prop": "gun_pos_damping", "min": 4.0, "max": 50.0, "step": 0.5, "fmt": "%.1f" },
]

var _weapon_manager: WeaponManager = null
var _syncing: bool = false
var _controls: Dictionary = {}
var _sec_labels: Dictionary = {}
var _specs_by_prop: Dictionary = {}
var _recoil_comp_chk: CheckBox = null
var _fallback_profile: GunplayProfile = GunplayProfile.new()


func setup(weapon_manager: WeaponManager) -> void:
	_weapon_manager = weapon_manager
	add_theme_constant_override("separation", 4)
	_build_content()
	apply_locale()
	sync_from_state()


func apply_locale() -> void:
	for sec_key_v: Variant in _sec_labels.keys():
		var sec_key: String = String(sec_key_v)
		(_sec_labels[sec_key] as Label).text = RecoilLabL10n.t(sec_key)
	var tip: String = RecoilLabL10n.t("tip_reset_preset")
	for prop_v: Variant in _controls.keys():
		var prop: String = String(prop_v)
		var ctl: Dictionary = _controls[prop]
		var spec: Dictionary = _specs_by_prop[prop]
		(ctl["name_label"] as Label).text = RecoilLabL10n.t("phy_%s" % prop)
		(ctl["name_label"] as Label).tooltip_text = tip
		(ctl["row"] as HBoxContainer).tooltip_text = tip
		(ctl["slider"] as HSlider).tooltip_text = tip
		if ctl["reset_btn"] != null:
			(ctl["reset_btn"] as Button).tooltip_text = RecoilLabL10n.t("theme_reset_tip")
		if spec.has("fmt_key"):
			ctl["fmt"] = RecoilLabL10n.t(String(spec["fmt_key"]))
	if _recoil_comp_chk != null:
		_recoil_comp_chk.text = RecoilLabL10n.t("phy_recoil_comp")
	sync_from_state()


func _build_content() -> void:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED

	var box: VBoxContainer = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 5)

	for spec: Dictionary in PHYSICS_SLIDERS:
		if spec.has("sec"):
			if !_controls.is_empty():
				RecoilLabTheme.make_separator(box)
			var sec_key: String = String(spec["sec"])
			_sec_labels[sec_key] = RecoilLabTheme.make_section_header(box, RecoilLabL10n.t(sec_key))
		var prop: String = String(spec["prop"])
		var is_int: bool = bool(spec.get("is_int", false))
		var fmt: String = RecoilLabL10n.t(String(spec["fmt_key"])) if spec.has("fmt_key") else String(spec["fmt"])
		_specs_by_prop[prop] = spec
		var ctl: Dictionary = RecoilLabTheme.make_slider_row(
			box,
			RecoilLabL10n.t("phy_%s" % prop),
			float(spec["min"]),
			float(spec["max"]),
			float(spec["step"]),
			fmt,
			func(v: float) -> void: _on_slider_changed(prop, v, is_int),
			RecoilLabL10n.t("tip_reset_preset"),
			func() -> void: reset_param(prop),
		)
		_controls[prop] = ctl
		if prop == "view_recovery_ratio":
			_recoil_comp_chk = CheckBox.new()
			_recoil_comp_chk.text = RecoilLabL10n.t("phy_recoil_comp")
			_recoil_comp_chk.focus_mode = Control.FOCUS_NONE
			_recoil_comp_chk.toggled.connect(func(on: bool) -> void:
				if !_syncing and _weapon_manager != null:
					var p: GunplayProfile = _weapon_manager.get_active_gunplay_profile()
					if p != null: p.recoil_compensation_enabled = on; profile_modified.emit("recoil_compensation_enabled")
			)
			box.add_child(_recoil_comp_chk)

	scroll.add_child(box)
	add_child(scroll)


func sync_from_state() -> void:
	var p: GunplayProfile = _weapon_manager.get_active_gunplay_profile() if _weapon_manager != null else null
	if p == null:
		return
	_syncing = true
	for prop_v: Variant in _controls.keys():
		var prop: String = String(prop_v)
		var ctl: Dictionary = _controls[prop]
		var val: float = float(p.get(StringName(prop)))
		var base_val: float = _baseline_val(prop)
		(ctl["slider"] as HSlider).value = val
		(ctl["value_label"] as Label).text = String(ctl["fmt"]) % val
		RecoilLabTheme.style_reset_button(ctl["reset_btn"] as Button, absf(val - base_val) > 0.001)
	if _recoil_comp_chk != null:
		_recoil_comp_chk.button_pressed = p.recoil_compensation_enabled
	_syncing = false


func reset_param(prop: String) -> void:
	if _weapon_manager == null or !_specs_by_prop.has(prop):
		return
	var p: GunplayProfile = _weapon_manager.get_active_gunplay_profile()
	if p == null:
		return
	var is_int: bool = bool(_specs_by_prop[prop].get("is_int", false))
	var base_val: float = _baseline_val(prop)
	p.set(StringName(prop), int(roundf(base_val)) if is_int else base_val)
	sync_from_state()
	profile_modified.emit(prop)


func _on_slider_changed(prop: String, val: float, is_int: bool) -> void:
	if _syncing or _weapon_manager == null:
		return
	var p: GunplayProfile = _weapon_manager.get_active_gunplay_profile()
	if p == null:
		return
	p.set(StringName(prop), int(roundf(val)) if is_int else val)
	var ctl: Dictionary = _controls[prop]
	(ctl["value_label"] as Label).text = String(ctl["fmt"]) % val
	RecoilLabTheme.style_reset_button(ctl["reset_btn"] as Button, absf(val - _baseline_val(prop)) > 0.001)
	profile_modified.emit(prop)


func _baseline_val(prop: String) -> float:
	var fallback: float = float(_fallback_profile.get(StringName(prop))) if (StringName(prop) in _fallback_profile) else 0.0
	var idx: int = _weapon_manager.last_preset_index if _weapon_manager != null else 0
	return GunplayPresets.get_preset_value(idx, prop, fallback)
