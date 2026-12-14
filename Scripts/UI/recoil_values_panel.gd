class_name RecoilValuesPanel
extends VBoxContainer

## Tab 2 ("后坐力值"): Underlying gun recoil actual/base values tucked away from
## the 100%-baseline outer multiplier page. Every slider has one-click `↺` and
## right-click reset back to the last-selected preset baseline.

signal profile_modified(param_key: String)

const VALUE_SLIDERS: Array[Dictionary] = [
	{ "sec": "基础镜头与枪跳实际值 (Gun Base Recoil)", "prop": "view_pitch_deg", "label": "垂直基础抬升", "min": 0.0, "max": 4.0, "step": 0.05, "fmt": "%.2f°" },
	{ "prop": "view_pitch_random_deg", "label": "垂直随机波动", "min": 0.0, "max": 1.5, "step": 0.02, "fmt": "%.2f°" },
	{ "prop": "view_yaw_random_deg", "label": "水平横跳幅度", "min": 0.0, "max": 2.5, "step": 0.05, "fmt": "%.2f°" },
	{ "prop": "view_yaw_bias_deg", "label": "水平偏向 (Bias)", "min": -2.0, "max": 2.0, "step": 0.05, "fmt": "%.2f°" },
	{ "prop": "gun_kick_pitch_deg", "label": "枪跳垂直 Pitch", "min": 0.0, "max": 4.5, "step": 0.05, "fmt": "%.2f°" },
	{ "prop": "gun_kick_yaw_deg", "label": "枪跳水平 Yaw", "min": 0.0, "max": 5.0, "step": 0.05, "fmt": "%.2f°" },
	{ "sec": "稳定性、晃动、视觉基础与射速", "prop": "firing_aim_stability", "label": "开火基础稳定性", "min": 0.0, "max": 100.0, "step": 1.0, "fmt": "%.0f%%", "scale": 100.0 },
	{ "prop": "firing_aim_max_dev_deg", "label": "最大不稳偏离角", "min": 0.0, "max": 2.0, "step": 0.05, "fmt": "%.2f°" },
	{ "prop": "idle_sway_scale", "label": "待机晃动基础", "min": 0.0, "max": 2.5, "step": 0.05, "fmt": "%.2fx" },
	{ "prop": "idle_jitter_amplitude_deg", "label": "高频 Idle Jitter", "min": 0.0, "max": 0.6, "step": 0.01, "fmt": "%.2f°" },
	{ "prop": "visual_recoil_scale", "label": "纯视觉基础倍率", "min": 0.0, "max": 250.0, "step": 5.0, "fmt": "%.0f%%", "scale": 100.0 },
	{ "prop": "fire_rate_rpm", "label": "射速 (RPM)", "min": 300.0, "max": 1200.0, "step": 10.0, "fmt": "%.0f" },
]

var _weapon_manager: WeaponManager = null
var _syncing: bool = false
var _controls: Dictionary = {}
var _specs_by_prop: Dictionary = {}
var _fallback_profile: GunplayProfile = GunplayProfile.new()


func setup(weapon_manager: WeaponManager) -> void:
	_weapon_manager = weapon_manager
	add_theme_constant_override("separation", 4)
	_build_content()
	sync_from_state()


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
			RecoilLabTheme.make_section_header(box, String(spec["sec"]))
		var prop: String = String(spec["prop"])
		var scale: float = float(spec.get("scale", 1.0))
		_specs_by_prop[prop] = spec
		var ctl: Dictionary = RecoilLabTheme.make_slider_row(
			box,
			String(spec["label"]),
			float(spec["min"]),
			float(spec["max"]),
			float(spec["step"]),
			String(spec["fmt"]),
			func(v: float) -> void: _on_slider_changed(prop, v, scale),
			"右键或点 ↺ 复原至当前基准预设值",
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
