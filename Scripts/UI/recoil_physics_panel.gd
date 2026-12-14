class_name RecoilPhysicsPanel
extends VBoxContainer

## Tab 3 ("物理阶段"): Burst phase multipliers (IRM / SRM), View & Gun centering
## speeds, and second-order spring stiffness/damping parameters. Every slider has
## one-click `↺` and right-click reset back to the last-selected preset baseline.

signal profile_modified(param_key: String)

const PHYSICS_SLIDERS: Array[Dictionary] = [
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
	# Springs
	{ "sec": "弹簧刚度与阻尼 (Spring-Damper)", "prop": "view_stiffness", "label": "镜头弹簧刚度", "min": 40.0, "max": 500.0, "step": 10.0, "fmt": "%.0f" },
	{ "prop": "view_damping", "label": "镜头弹簧阻尼", "min": 4.0, "max": 50.0, "step": 0.5, "fmt": "%.1f" },
	{ "prop": "gun_rot_stiffness", "label": "枪跳弹簧刚度", "min": 40.0, "max": 600.0, "step": 10.0, "fmt": "%.0f" },
	{ "prop": "gun_rot_damping", "label": "枪跳弹簧阻尼", "min": 4.0, "max": 50.0, "step": 0.5, "fmt": "%.1f" },
	{ "prop": "gun_pos_stiffness", "label": "视觉后撞刚度", "min": 60.0, "max": 600.0, "step": 10.0, "fmt": "%.0f" },
	{ "prop": "gun_pos_damping", "label": "视觉后撞阻尼", "min": 4.0, "max": 50.0, "step": 0.5, "fmt": "%.1f" },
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

	for spec: Dictionary in PHYSICS_SLIDERS:
		if spec.has("sec"):
			if !_controls.is_empty():
				RecoilLabTheme.make_separator(box)
			RecoilLabTheme.make_section_header(box, String(spec["sec"]))
		var prop: String = String(spec["prop"])
		var is_int: bool = bool(spec.get("is_int", false))
		_specs_by_prop[prop] = spec
		var ctl: Dictionary = RecoilLabTheme.make_slider_row(
			box,
			String(spec["label"]),
			float(spec["min"]),
			float(spec["max"]),
			float(spec["step"]),
			String(spec["fmt"]),
			func(v: float) -> void: _on_slider_changed(prop, v, is_int),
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
		var ctl: Dictionary = _controls[prop]
		var val: float = float(p.get(StringName(prop)))
		var base_val: float = _baseline_val(prop)
		(ctl["slider"] as HSlider).value = val
		(ctl["value_label"] as Label).text = String(ctl["fmt"]) % val
		RecoilLabTheme.style_reset_button(ctl["reset_btn"] as Button, absf(val - base_val) > 0.001)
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
	RecoilLabTheme.style_reset_button(ctl["reset_btn"] as Button, absf(val - _baseline_val(prop)) > 0.001)
	profile_modified.emit(prop)


func _baseline_val(prop: String) -> float:
	var fallback: float = float(_fallback_profile.get(StringName(prop))) if (StringName(prop) in _fallback_profile) else 0.0
	var idx: int = _weapon_manager.last_preset_index if _weapon_manager != null else 0
	return GunplayPresets.get_preset_value(idx, prop, fallback)
