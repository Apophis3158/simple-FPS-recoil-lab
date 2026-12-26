class_name RecoilValuesPanel
extends VBoxContainer

## Tab 2 ("Values"): Underlying gun recoil actual/base values tucked away from
## the 100%-baseline outer multiplier page. Every slider has one-click `↺` and
## right-click reset back to the last-selected preset baseline.

signal profile_modified(param_key: String)

const VALUE_SLIDERS: Array[Dictionary] = [
	{ "sec": "sec_base_recoil", "prop": "view_pitch_deg", "min": 0.0, "max": 4.0, "step": 0.05, "fmt": "%.2f°" },
	{ "prop": "view_pitch_random_deg", "min": 0.0, "max": 1.5, "step": 0.02, "fmt": "%.2f°" },
	{ "prop": "view_yaw_random_deg", "min": 0.0, "max": 2.5, "step": 0.05, "fmt": "%.2f°" },
	{ "prop": "view_yaw_bias_deg", "min": -2.0, "max": 2.0, "step": 0.05, "fmt": "%.2f°" },
	{ "prop": "gun_kick_pitch_deg", "min": 0.0, "max": 4.5, "step": 0.05, "fmt": "%.2f°" },
	{ "prop": "gun_kick_yaw_deg", "min": 0.0, "max": 5.0, "step": 0.05, "fmt": "%.2f°" },
	{ "sec": "sec_stability_rpm", "prop": "firing_aim_stability", "min": 0.0, "max": 100.0, "step": 1.0, "fmt": "%.0f%%", "scale": 100.0 },
	{ "prop": "firing_aim_max_dev_deg", "min": 0.0, "max": 2.0, "step": 0.05, "fmt": "%.2f°" },
	{ "prop": "idle_sway_scale", "min": 0.0, "max": 2.5, "step": 0.05, "fmt": "%.2fx" },
	{ "prop": "idle_jitter_amplitude_deg", "min": 0.0, "max": 0.6, "step": 0.01, "fmt": "%.2f°" },
	{ "prop": "view_bob_scale", "min": 0.0, "max": 2.5, "step": 0.05, "fmt": "%.2fx" },
	{ "prop": "gun_bob_scale", "min": 0.0, "max": 2.5, "step": 0.05, "fmt": "%.2fx" },
	{ "prop": "visual_recoil_scale", "min": 0.0, "max": 250.0, "step": 5.0, "fmt": "%.0f%%", "scale": 100.0 },
	{ "prop": "fire_rate_rpm", "min": 300.0, "max": 1200.0, "step": 10.0, "fmt": "%.0f" },
]

var _weapon_manager: WeaponManager = null
var _syncing: bool = false
var _controls: Dictionary = {}
var _sec_labels: Dictionary = {}
var _specs_by_prop: Dictionary = {}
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
		(ctl["name_label"] as Label).text = RecoilLabL10n.t("val_%s" % prop)
		(ctl["name_label"] as Label).tooltip_text = tip
		(ctl["row"] as HBoxContainer).tooltip_text = tip
		(ctl["slider"] as HSlider).tooltip_text = tip
		if ctl["reset_btn"] != null:
			(ctl["reset_btn"] as Button).tooltip_text = RecoilLabL10n.t("theme_reset_tip")


func _build_content() -> void:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED

	var box: VBoxContainer = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 5)

	for spec: Dictionary in VALUE_SLIDERS:
		if spec.has("sec"):
			if !_controls.is_empty():
				RecoilLabTheme.make_separator(box)
			var sec_key: String = String(spec["sec"])
			_sec_labels[sec_key] = RecoilLabTheme.make_section_header(box, RecoilLabL10n.t(sec_key))
		var prop: String = String(spec["prop"])
		var scale: float = float(spec.get("scale", 1.0))
		_specs_by_prop[prop] = spec
		var ctl: Dictionary = RecoilLabTheme.make_slider_row(
			box,
			RecoilLabL10n.t("val_%s" % prop),
			float(spec["min"]),
			float(spec["max"]),
			float(spec["step"]),
			String(spec["fmt"]),
			func(v: float) -> void: _on_slider_changed(prop, v, scale),
			RecoilLabL10n.t("tip_reset_preset"),
			func() -> void: reset_param(prop),
		)
		_controls[prop] = ctl

	scroll.add_child(box)
	add_child(scroll)


func sync_from_state() -> void:
	var p: GunplayProfile = _weapon_manager.get_active_gunplay_profile() if _weapon_manager != null else null
	if p == null:
		return
	_syncing = true
	for prop_v: Variant in _controls.keys():
		var prop: String = String(prop_v)
		var spec: Dictionary = _specs_by_prop[prop]
		var scale: float = float(spec.get("scale", 1.0))
		var ctl: Dictionary = _controls[prop]
		var raw_val: float = float(p.get(StringName(prop)))
		var ui_val: float = raw_val * scale
		var base_raw: float = _baseline_raw(prop)
		(ctl["slider"] as HSlider).value = ui_val
		(ctl["value_label"] as Label).text = String(ctl["fmt"]) % ui_val
		RecoilLabTheme.style_reset_button(ctl["reset_btn"] as Button, absf(raw_val - base_raw) > 0.001)
	_syncing = false


func reset_param(prop: String) -> void:
	if _weapon_manager == null or !_specs_by_prop.has(prop):
		return
	var p: GunplayProfile = _weapon_manager.get_active_gunplay_profile()
	if p == null:
		return
	var base_raw: float = _baseline_raw(prop)
	p.set(StringName(prop), base_raw)
	sync_from_state()
	profile_modified.emit(prop)


func _on_slider_changed(prop: String, ui_val: float, scale: float) -> void:
	if _syncing or _weapon_manager == null:
		return
	var p: GunplayProfile = _weapon_manager.get_active_gunplay_profile()
	if p == null:
		return
	var raw_val: float = ui_val / scale
	p.set(StringName(prop), raw_val)
	var ctl: Dictionary = _controls[prop]
	RecoilLabTheme.style_reset_button(ctl["reset_btn"] as Button, absf(raw_val - _baseline_raw(prop)) > 0.001)
	profile_modified.emit(prop)


func _baseline_raw(prop: String) -> float:
	var fallback: float = float(_fallback_profile.get(StringName(prop))) if (StringName(prop) in _fallback_profile) else 0.0
	var idx: int = _weapon_manager.last_preset_index if _weapon_manager != null else 0
	return GunplayPresets.get_preset_value(idx, prop, fallback)
