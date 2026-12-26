class_name RecoilCorePanel
extends VBoxContainer

## Primary tab ("Outer"): 6 Core Recoil Dimensions exposed as uniform
## 100%-baseline outer multipliers (0% ~ 250%, step 5%) with Solo / Mute isolation
## operating purely on the outer multiplier layer, live effective-value readouts,
## and per-slider + batch one-click reset to 100%.

signal profile_modified(dim_key: String)
signal isolation_changed(badge_text: String)

const OUTER_MIN_PCT: float = 0.0
const OUTER_MAX_PCT: float = 250.0
const OUTER_STEP_PCT: float = 5.0
const OUTER_DEFAULT_PCT: float = 100.0

const CORE_DIMS: Array[Dictionary] = [
	{ "key": "vertical", "prop": "outer_vertical_mult" },
	{ "key": "horizontal", "prop": "outer_horizontal_mult" },
	{ "key": "gun_kick", "prop": "outer_gun_kick_mult" },
	{ "key": "fas", "prop": "outer_fas_mult" },
	{ "key": "idle_sway", "prop": "outer_idle_sway_mult" },
	{ "key": "visual", "prop": "outer_visual_mult" },
]

var _weapon_manager: WeaponManager = null
var _syncing: bool = false
var _dim_rows: Dictionary = {}
var _hint_lbl: Label = null
var _reset_all_btn: Button = null
var _solo_key: String = ""
var _muted_keys: Dictionary = {}
var _saved_mults: Dictionary = {}


func setup(weapon_manager: WeaponManager) -> void:
	_weapon_manager = weapon_manager
	add_theme_constant_override("separation", 5)
	_build_header()
	_build_core_dimensions()
	apply_locale()
	sync_from_profile()


func apply_locale() -> void:
	if _hint_lbl != null:
		_hint_lbl.text = RecoilLabL10n.t("outer_hint")
	if _reset_all_btn != null:
		_reset_all_btn.text = RecoilLabL10n.t("reset_all_100")
		_reset_all_btn.tooltip_text = RecoilLabL10n.t("reset_all_100_tip")
	for spec: Dictionary in CORE_DIMS:
		var key: String = String(spec["key"])
		if !_dim_rows.has(key):
			continue
		var row: Dictionary = _dim_rows[key]
		(row["card"] as PanelContainer).tooltip_text = RecoilLabL10n.t("dim_%s_tip" % key)
		(row["title_label"] as Label).text = RecoilLabL10n.t("dim_%s_title" % key)
		(row["slider"] as HSlider).tooltip_text = RecoilLabL10n.t("slider_reset_100_tip")
		(row["reset_btn"] as Button).tooltip_text = RecoilLabL10n.t("btn_reset_100_tip")
	sync_from_profile()


func _build_header() -> void:
	var bar: HBoxContainer = HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	_hint_lbl = RecoilLabTheme.make_label(RecoilLabL10n.t("outer_hint"), 10, RecoilLabTheme.COLOR_MUTED)
	_hint_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint_lbl.clip_text = true
	bar.add_child(_hint_lbl)
	_reset_all_btn = RecoilLabTheme.make_button(RecoilLabL10n.t("reset_all_100"), 23.0)
	_reset_all_btn.custom_minimum_size = Vector2(74.0, 23.0)
	_reset_all_btn.clip_text = true
	_reset_all_btn.tooltip_text = RecoilLabL10n.t("reset_all_100_tip")
	_reset_all_btn.pressed.connect(reset_all_outer)
	bar.add_child(_reset_all_btn)
	add_child(bar)


func _build_core_dimensions() -> void:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list_box: VBoxContainer = VBoxContainer.new()
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_box.add_theme_constant_override("separation", 5)

	for spec: Dictionary in CORE_DIMS:
		var key: String = String(spec["key"])
		var card: PanelContainer = PanelContainer.new()
		var vbox: VBoxContainer = VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 4)

		var head: HBoxContainer = HBoxContainer.new()
		head.add_theme_constant_override("separation", 4)
		var title_lbl: Label = RecoilLabTheme.make_label("", 11, RecoilLabTheme.COLOR_TEXT)
		title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_lbl.clip_text = true
		head.add_child(title_lbl)

		var solo_btn: Button = RecoilLabTheme.make_button("Solo", 23.0)
		solo_btn.custom_minimum_size = Vector2(40.0, 23.0)
		solo_btn.pressed.connect(func() -> void: toggle_solo(key))
		head.add_child(solo_btn)

		var mute_btn: Button = RecoilLabTheme.make_button("Mute", 23.0)
		mute_btn.custom_minimum_size = Vector2(42.0, 23.0)
		mute_btn.pressed.connect(func() -> void: toggle_mute(key))
		head.add_child(mute_btn)
		vbox.add_child(head)

		var ctl: HBoxContainer = HBoxContainer.new()
		ctl.add_theme_constant_override("separation", 5)
		var slider: HSlider = HSlider.new()
		slider.min_value = OUTER_MIN_PCT
		slider.max_value = OUTER_MAX_PCT
		slider.step = OUTER_STEP_PCT
		slider.focus_mode = Control.FOCUS_NONE
		slider.custom_minimum_size = Vector2(70.0, 0.0)
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.value_changed.connect(func(v: float) -> void: _on_slider_changed(key, v))
		RecoilLabTheme.attach_slider_right_click_reset(slider, func() -> void: reset_dimension(key))
		ctl.add_child(slider)

		var val_lbl: Label = RecoilLabTheme.make_label("", 10, RecoilLabTheme.COLOR_ACCENT)
		val_lbl.custom_minimum_size = Vector2(106.0, 0.0)
		val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		ctl.add_child(val_lbl)

		var reset_btn: Button = RecoilLabTheme.make_reset_button(func() -> void: reset_dimension(key))
		ctl.add_child(reset_btn)

		vbox.add_child(ctl)
		card.add_child(vbox)
		list_box.add_child(card)
		_dim_rows[key] = {
			"card": card,
			"title_label": title_lbl,
			"slider": slider,
			"value_label": val_lbl,
			"solo_btn": solo_btn,
			"mute_btn": mute_btn,
			"reset_btn": reset_btn,
		}

	scroll.add_child(list_box)
	add_child(scroll)


func sync_from_profile() -> void:
	var p: GunplayProfile = _active_profile()
	if p == null:
		return
	_syncing = true
	var any_dirty: bool = false
	for spec: Dictionary in CORE_DIMS:
		var key: String = String(spec["key"])
		var row: Dictionary = _dim_rows[key]
		var pct: float = _read_outer_pct(p, key)
		var dirty: bool = absf(pct - OUTER_DEFAULT_PCT) > 0.01
		if dirty:
			any_dirty = true
		(row["slider"] as HSlider).value = pct
		(row["value_label"] as Label).text = _format_dim(p, key, pct)
		RecoilLabTheme.style_reset_button(row["reset_btn"] as Button, dirty)
		var is_solo: bool = (_solo_key == key)
		var is_muted: bool = bool(_muted_keys.get(key, false))
		RecoilLabTheme.style_toggle(row["solo_btn"] as Button, is_solo, RecoilLabTheme.COLOR_SOLO)
		RecoilLabTheme.style_toggle(row["mute_btn"] as Button, is_muted, RecoilLabTheme.COLOR_MUTE)
		var border_col: Color = RecoilLabTheme.COLOR_SOLO if is_solo else (RecoilLabTheme.COLOR_MUTE if is_muted else RecoilLabTheme.COLOR_BORDER)
		(row["card"] as PanelContainer).add_theme_stylebox_override("panel", RecoilLabTheme.make_box(RecoilLabTheme.COLOR_CARD_BG, border_col, 1, 7.0, 5.0, 4))
	if _reset_all_btn != null:
		RecoilLabTheme.style_reset_button(_reset_all_btn, any_dirty or _solo_key != "" or !_muted_keys.is_empty())
	_syncing = false


func set_dimension_value(key: String, ui_pct: float) -> void:
	if _dim_rows.has(key):
		var slider: HSlider = _dim_rows[key]["slider"] as HSlider
		slider.value = clampf(ui_pct, slider.min_value, slider.max_value)


func reset_dimension(key: String) -> void:
	var p: GunplayProfile = _active_profile()
	if p == null or !_dim_rows.has(key):
		return
	var iso_changed: bool = false
	if bool(_muted_keys.get(key, false)):
		_muted_keys.erase(key)
		_saved_mults.erase(key)
		_solo_key = ""
		iso_changed = true
	_write_outer_pct(p, key, OUTER_DEFAULT_PCT)
	sync_from_profile()
	if iso_changed:
		isolation_changed.emit(get_isolation_badge_text())
	profile_modified.emit(key)


func reset_all_outer() -> void:
	var p: GunplayProfile = _active_profile()
	if p == null:
		return
	_solo_key = ""
	_muted_keys.clear()
	_saved_mults.clear()
	p.reset_outer_multipliers()
	sync_from_profile()
	isolation_changed.emit("")
	profile_modified.emit("outer_all")


func toggle_solo(key: String) -> void:
	var p: GunplayProfile = _active_profile()
	if p == null or !_dim_rows.has(key):
		return
	if _solo_key == key:
		_restore_all_saved(p)
		_solo_key = ""
		_muted_keys.clear()
		_saved_mults.clear()
	else:
		if _solo_key != "":
			_restore_all_saved(p)
			_muted_keys.clear()
			_saved_mults.clear()
		elif _saved_mults.has(key):
			_write_outer_mult(p, key, float(_saved_mults[key]))
			_saved_mults.erase(key)
			_muted_keys.erase(key)
		_solo_key = key
		for spec: Dictionary in CORE_DIMS:
			var other: String = String(spec["key"])
			if other != key:
				if !_saved_mults.has(other):
					_saved_mults[other] = _read_outer_mult(p, other)
				_write_outer_mult(p, other, 0.0)
				_muted_keys[other] = true
	sync_from_profile()
	isolation_changed.emit(get_isolation_badge_text())
	profile_modified.emit(key)


func toggle_mute(key: String) -> void:
	var p: GunplayProfile = _active_profile()
	if p == null or !_dim_rows.has(key):
		return
	_solo_key = ""
	if bool(_muted_keys.get(key, false)):
		if _saved_mults.has(key):
			_write_outer_mult(p, key, float(_saved_mults[key]))
			_saved_mults.erase(key)
		_muted_keys.erase(key)
	else:
		_saved_mults[key] = _read_outer_mult(p, key)
		_write_outer_mult(p, key, 0.0)
		_muted_keys[key] = true
	sync_from_profile()
	isolation_changed.emit(get_isolation_badge_text())
	profile_modified.emit(key)


func clear_isolation(restore_values: bool = false) -> void:
	var p: GunplayProfile = _active_profile()
	if restore_values and p != null:
		_restore_all_saved(p)
	_solo_key = ""
	_muted_keys.clear()
	_saved_mults.clear()
	sync_from_profile()
	isolation_changed.emit("")


func get_solo_key() -> String: return _solo_key
func is_dim_muted(key: String) -> bool: return bool(_muted_keys.get(key, false))
func has_active_isolation() -> bool: return _solo_key != "" or !_muted_keys.is_empty()
func _active_profile() -> GunplayProfile: return _weapon_manager.get_active_gunplay_profile() if _weapon_manager != null else null


func get_isolation_badge_text() -> String:
	if _solo_key != "":
		return "SOLO: %s" % RecoilLabL10n.t("dim_%s_short" % _solo_key)
	if !_muted_keys.is_empty():
		var names: PackedStringArray = PackedStringArray()
		for spec: Dictionary in CORE_DIMS:
			var k: String = String(spec["key"])
			if bool(_muted_keys.get(k, false)):
				names.append(RecoilLabL10n.t("dim_%s_short" % k))
		return "MUTE: %s" % ", ".join(names)
	return ""


func _on_slider_changed(key: String, ui_pct: float) -> void:
	var p: GunplayProfile = _active_profile()
	if _syncing or p == null:
		return
	if bool(_muted_keys.get(key, false)):
		_muted_keys.erase(key)
		_saved_mults.erase(key)
		_solo_key = ""
		isolation_changed.emit(get_isolation_badge_text())
	_write_outer_pct(p, key, ui_pct)
	var row: Dictionary = _dim_rows[key]
	(row["value_label"] as Label).text = _format_dim(p, key, ui_pct)
	RecoilLabTheme.style_reset_button(row["reset_btn"] as Button, absf(ui_pct - OUTER_DEFAULT_PCT) > 0.01)
	profile_modified.emit(key)


func _prop_for(key: String) -> StringName:
	for spec: Dictionary in CORE_DIMS:
		if String(spec["key"]) == key:
			return StringName(spec["prop"])
	return &""


func _read_outer_mult(p: GunplayProfile, key: String) -> float:
	var prop: StringName = _prop_for(key)
	return float(p.get(prop)) if prop != &"" else 1.0


func _write_outer_mult(p: GunplayProfile, key: String, mult: float) -> void:
	var prop: StringName = _prop_for(key)
	if prop != &"":
		p.set(prop, maxf(mult, 0.0))


func _read_outer_pct(p: GunplayProfile, key: String) -> float: return _read_outer_mult(p, key) * 100.0
func _write_outer_pct(p: GunplayProfile, key: String, pct: float) -> void: _write_outer_mult(p, key, maxf(pct / 100.0, 0.0))


func _format_dim(p: GunplayProfile, key: String, pct: float) -> String:
	match key:
		"vertical": return "%.0f%% (%.2f°)" % [pct, p.get_effective_view_pitch_deg()]
		"horizontal": return "%.0f%% (%.2f°)" % [pct, p.get_effective_view_yaw_random_deg()]
		"gun_kick": return "%.0f%% (%.2f°)" % [pct, p.get_effective_gun_kick_pitch_deg()]
		"fas": return "%.0f%% (±%.2f°)" % [pct, p.get_firing_aim_deviation_deg()]
		"idle_sway": return "%.0f%% (%.2fx)" % [pct, p.get_effective_idle_sway_scale()]
		"visual": return RecoilLabL10n.fmt("visual_zero_ballistics", [pct])
	return "%.0f%%" % pct


func _restore_all_saved(p: GunplayProfile) -> void:
	for k_v: Variant in _saved_mults.keys():
		_write_outer_mult(p, String(k_v), float(_saved_mults[k_v]))
