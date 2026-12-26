class_name RecoilCorePanel
extends VBoxContainer

## Primary tab ("Outer"): 6 MW3 / sym.gg dimensions as 100%-baseline outer multipliers
## (0% ~ 250%, step 5%). Viewkick and Gunkick default linked and can Split into independent axes.

signal profile_modified(dim_key: String)
signal isolation_changed(badge_text: String)

const OUTER_MIN_PCT: float = 0.0
const OUTER_MAX_PCT: float = 250.0
const OUTER_STEP_PCT: float = 5.0
const OUTER_DEFAULT_PCT: float = 100.0
const CORE_DIMS: Array[Dictionary] = [
	{ "key": "viewkick", "subs": [
		{ "sub": "vertical", "prop": "outer_vertical_mult", "lbl": "sub_vertical" },
		{ "sub": "horizontal", "prop": "outer_horizontal_mult", "lbl": "sub_horizontal" },
	]},
	{ "key": "gunkick", "subs": [
		{ "sub": "gk_vertical", "prop": "outer_gun_kick_vertical_mult", "lbl": "sub_vertical" },
		{ "sub": "gk_horizontal", "prop": "outer_gun_kick_horizontal_mult", "lbl": "sub_horizontal" },
	]},
	{ "key": "fas", "subs": [{ "sub": "fas", "prop": "outer_fas_mult", "lbl": "" }] },
	{ "key": "idle_sway", "subs": [{ "sub": "idle_sway", "prop": "outer_idle_sway_mult", "lbl": "" }] },
	{ "key": "bob", "subs": [{ "sub": "bob", "prop": "outer_bob_mult", "lbl": "" }] },
	{ "key": "visual", "subs": [{ "sub": "visual", "prop": "outer_visual_mult", "lbl": "" }] },
]

var _weapon_manager: WeaponManager = null
var _syncing: bool = false
var _dim_rows: Dictionary = {}
var _linked_state: Dictionary = { "viewkick": true, "gunkick": true }
var _hint_lbl: Label = null
var _reset_all_btn: Button = null
var _solo_key: String = ""
var _muted_keys: Dictionary = {}
var _saved_mults: Dictionary = {}

func setup(weapon_manager: WeaponManager) -> void:
	_weapon_manager = weapon_manager
	add_theme_constant_override("separation", 5)
	_build_header(); _build_core_dimensions(); apply_locale(); sync_from_profile()

func apply_locale() -> void:
	if _hint_lbl != null: _hint_lbl.text = RecoilLabL10n.t("outer_hint")
	if _reset_all_btn != null:
		_reset_all_btn.text = RecoilLabL10n.t("reset_all_100"); _reset_all_btn.tooltip_text = RecoilLabL10n.t("reset_all_100_tip")
	for spec: Dictionary in CORE_DIMS:
		var key: String = String(spec["key"])
		if !_dim_rows.has(key): continue
		var row: Dictionary = _dim_rows[key]
		(row["card"] as PanelContainer).tooltip_text = RecoilLabL10n.t("dim_%s_tip" % key)
		(row["title_label"] as Label).text = RecoilLabL10n.t("dim_%s_title" % key)
		(row["slider"] as HSlider).tooltip_text = RecoilLabL10n.t("slider_reset_100_tip")
		(row["reset_btn"] as Button).tooltip_text = RecoilLabL10n.t("btn_reset_100_tip")
		if row["link_btn"] != null: (row["link_btn"] as Button).tooltip_text = RecoilLabL10n.t("btn_link_tip")
		for sc: Dictionary in row["sub_controls"]:
			(sc["label"] as Label).text = RecoilLabL10n.t(String(sc["lbl_key"]))
			(sc["slider"] as HSlider).tooltip_text = RecoilLabL10n.t("slider_reset_100_tip")
			(sc["reset_btn"] as Button).tooltip_text = RecoilLabL10n.t("btn_reset_100_tip")
	sync_from_profile()

func _build_header() -> void:
	var bar: HBoxContainer = HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	_hint_lbl = RecoilLabTheme.make_label(RecoilLabL10n.t("outer_hint"), 10, RecoilLabTheme.COLOR_MUTED)
	_hint_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _hint_lbl.clip_text = true
	bar.add_child(_hint_lbl)
	_reset_all_btn = RecoilLabTheme.make_button(RecoilLabL10n.t("reset_all_100"), 23.0)
	_reset_all_btn.custom_minimum_size = Vector2(74.0, 23.0); _reset_all_btn.clip_text = true
	_reset_all_btn.tooltip_text = RecoilLabL10n.t("reset_all_100_tip")
	_reset_all_btn.pressed.connect(reset_all_outer)
	bar.add_child(_reset_all_btn); add_child(bar)

func _build_core_dimensions() -> void:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list_box: VBoxContainer = VBoxContainer.new()
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_box.add_theme_constant_override("separation", 5)

	for spec: Dictionary in CORE_DIMS:
		var key: String = String(spec["key"])
		var subs: Array = spec["subs"] as Array
		var linkable: bool = subs.size() > 1
		var card: PanelContainer = PanelContainer.new()
		var vbox: VBoxContainer = VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 4)
		var head: HBoxContainer = HBoxContainer.new()
		head.add_theme_constant_override("separation", 4)
		var title_lbl: Label = RecoilLabTheme.make_label("", 11, RecoilLabTheme.COLOR_TEXT)
		title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; title_lbl.clip_text = true
		head.add_child(title_lbl)
		var link_btn: Button = null
		if linkable:
			link_btn = RecoilLabTheme.make_button("", 23.0)
			link_btn.custom_minimum_size = Vector2(44.0, 23.0); link_btn.clip_text = true
			link_btn.pressed.connect(func() -> void: set_dim_linked(key, !is_dim_linked(key)))
			head.add_child(link_btn)
		var solo_btn: Button = RecoilLabTheme.make_button("Solo", 23.0)
		solo_btn.custom_minimum_size = Vector2(40.0, 23.0)
		solo_btn.pressed.connect(func() -> void: toggle_solo(key)); head.add_child(solo_btn)
		var mute_btn: Button = RecoilLabTheme.make_button("Mute", 23.0)
		mute_btn.custom_minimum_size = Vector2(42.0, 23.0)
		mute_btn.pressed.connect(func() -> void: toggle_mute(key)); head.add_child(mute_btn)
		vbox.add_child(head)

		var main_ctl: Dictionary = _make_outer_row(func(v: float) -> void: _on_group_slider(key, v), func() -> void: reset_dimension(key), 108.0)
		vbox.add_child(main_ctl["row"])
		var sub_box: VBoxContainer = VBoxContainer.new()
		sub_box.add_theme_constant_override("separation", 3); sub_box.visible = false
		var sub_controls: Array[Dictionary] = []
		if linkable:
			for sd: Dictionary in subs:
				var prop: StringName = StringName(sd["prop"])
				var sub_name: String = String(sd["sub"])
				var s_lbl: Label = RecoilLabTheme.make_label("", 10, RecoilLabTheme.COLOR_MUTED)
				s_lbl.custom_minimum_size = Vector2(76.0, 0.0); s_lbl.clip_text = true
				var s_ctl: Dictionary = _make_outer_row(func(v: float) -> void: _on_sub_slider(key, prop, sub_name, v), func() -> void: _reset_prop(key, prop, sub_name), 84.0, s_lbl)
				sub_box.add_child(s_ctl["row"])
				sub_controls.append({ "sub": sub_name, "prop": prop, "lbl_key": String(sd["lbl"]), "label": s_lbl, "slider": s_ctl["slider"], "value_label": s_ctl["value_label"], "reset_btn": s_ctl["reset_btn"] })
			vbox.add_child(sub_box)

		card.add_child(vbox); list_box.add_child(card)
		_dim_rows[key] = { "card": card, "title_label": title_lbl, "link_btn": link_btn, "solo_btn": solo_btn, "mute_btn": mute_btn, "main_row": main_ctl["row"], "slider": main_ctl["slider"], "value_label": main_ctl["value_label"], "reset_btn": main_ctl["reset_btn"], "sub_box": sub_box, "sub_controls": sub_controls, "subs": subs }
	scroll.add_child(list_box); add_child(scroll)

func _make_outer_row(on_val: Callable, on_reset: Callable, val_w: float, prefix_lbl: Label = null) -> Dictionary:
	var ctl: HBoxContainer = HBoxContainer.new()
	ctl.add_theme_constant_override("separation", 5)
	if prefix_lbl != null: ctl.add_child(prefix_lbl)
	var slider: HSlider = HSlider.new()
	slider.min_value = OUTER_MIN_PCT; slider.max_value = OUTER_MAX_PCT; slider.step = OUTER_STEP_PCT
	slider.focus_mode = Control.FOCUS_NONE; slider.custom_minimum_size = Vector2(64.0, 0.0)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL; slider.value_changed.connect(on_val)
	RecoilLabTheme.attach_slider_right_click_reset(slider, on_reset); ctl.add_child(slider)
	var val_lbl: Label = RecoilLabTheme.make_label("", 10, RecoilLabTheme.COLOR_ACCENT)
	val_lbl.custom_minimum_size = Vector2(val_w, 0.0); val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ctl.add_child(val_lbl)
	var reset_btn: Button = RecoilLabTheme.make_reset_button(on_reset); ctl.add_child(reset_btn)
	return { "row": ctl, "slider": slider, "value_label": val_lbl, "reset_btn": reset_btn }

func sync_from_profile() -> void:
	var p: GunplayProfile = _active_profile()
	if p == null: return
	_syncing = true
	var any_dirty: bool = false
	for spec: Dictionary in CORE_DIMS:
		var key: String = String(spec["key"])
		var row: Dictionary = _dim_rows[key]
		var subs: Array = row["subs"] as Array
		var linked: bool = is_dim_linked(key)
		var first_pct: float = float(p.get(StringName(subs[0]["prop"]))) * 100.0
		var group_dirty: bool = false
		for sd: Dictionary in subs:
			if absf(float(p.get(StringName(sd["prop"]))) * 100.0 - OUTER_DEFAULT_PCT) > 0.01: group_dirty = true
		if group_dirty: any_dirty = true
		(row["slider"] as HSlider).value = first_pct
		(row["value_label"] as Label).text = _format_group(p, key, first_pct)
		RecoilLabTheme.style_reset_button(row["reset_btn"] as Button, group_dirty)
		(row["main_row"] as Control).visible = linked
		(row["sub_box"] as Control).visible = !linked and subs.size() > 1
		if row["link_btn"] != null:
			var lb: Button = row["link_btn"] as Button
			lb.text = RecoilLabL10n.t("btn_link_on" if linked else "btn_link_off")
			RecoilLabTheme.style_toggle(lb, !linked, RecoilLabTheme.COLOR_ACCENT)
		for sc: Dictionary in row["sub_controls"]:
			var spct: float = float(p.get(sc["prop"])) * 100.0
			(sc["slider"] as HSlider).value = spct
			(sc["value_label"] as Label).text = _format_sub(p, String(sc["sub"]), spct)
			RecoilLabTheme.style_reset_button(sc["reset_btn"] as Button, absf(spct - OUTER_DEFAULT_PCT) > 0.01)
		var is_solo: bool = (_solo_key == key)
		var is_muted: bool = bool(_muted_keys.get(key, false))
		RecoilLabTheme.style_toggle(row["solo_btn"] as Button, is_solo, RecoilLabTheme.COLOR_SOLO)
		RecoilLabTheme.style_toggle(row["mute_btn"] as Button, is_muted, RecoilLabTheme.COLOR_MUTE)
		var bcol: Color = RecoilLabTheme.COLOR_SOLO if is_solo else (RecoilLabTheme.COLOR_MUTE if is_muted else RecoilLabTheme.COLOR_BORDER)
		(row["card"] as PanelContainer).add_theme_stylebox_override("panel", RecoilLabTheme.make_box(RecoilLabTheme.COLOR_CARD_BG, bcol, 1, 7.0, 5.0, 4))
	if _reset_all_btn != null: RecoilLabTheme.style_reset_button(_reset_all_btn, any_dirty or has_active_isolation())
	_syncing = false

func is_dim_linked(key: String) -> bool: return bool(_linked_state.get(_norm_key(key), true))
func set_dim_linked(key: String, linked: bool) -> void:
	var nk: String = _norm_key(key)
	if !_dim_rows.has(nk) or (_dim_rows[nk]["subs"] as Array).size() <= 1: return
	_linked_state[nk] = linked; sync_from_profile()

func set_dimension_value(key: String, ui_pct: float) -> void:
	var p: GunplayProfile = _active_profile()
	if p == null: return
	var clamped: float = clampf(ui_pct, OUTER_MIN_PCT, OUTER_MAX_PCT)
	if key == "vertical": _on_sub_slider("viewkick", &"outer_vertical_mult", "vertical", clamped); sync_from_profile(); return
	if key == "horizontal": _on_sub_slider("viewkick", &"outer_horizontal_mult", "horizontal", clamped); sync_from_profile(); return
	var nk: String = _norm_key(key)
	if _dim_rows.has(nk): _on_group_slider(nk, clamped); sync_from_profile()

func reset_dimension(key: String) -> void:
	var p: GunplayProfile = _active_profile()
	if p == null: return
	if key == "vertical": _reset_prop("viewkick", &"outer_vertical_mult", "vertical"); return
	if key == "horizontal": _reset_prop("viewkick", &"outer_horizontal_mult", "horizontal"); return
	var nk: String = _norm_key(key)
	if !_dim_rows.has(nk): return
	var iso_changed: bool = _clear_mute_for(nk)
	for sd: Dictionary in _dim_rows[nk]["subs"]: p.set(StringName(sd["prop"]), 1.0)
	sync_from_profile()
	if iso_changed: isolation_changed.emit(get_isolation_badge_text())
	profile_modified.emit(nk)

func reset_all_outer() -> void:
	var p: GunplayProfile = _active_profile()
	if p == null: return
	_solo_key = ""; _muted_keys.clear(); _saved_mults.clear()
	p.reset_outer_multipliers(); sync_from_profile(); isolation_changed.emit(""); profile_modified.emit("outer_all")

func toggle_solo(key: String) -> void:
	var p: GunplayProfile = _active_profile()
	var nk: String = _norm_key(key)
	if p == null or !_dim_rows.has(nk): return
	if _solo_key == nk: _restore_all_saved(p); _solo_key = ""; _muted_keys.clear(); _saved_mults.clear()
	else:
		if _solo_key != "": _restore_all_saved(p); _muted_keys.clear(); _saved_mults.clear()
		elif _saved_mults.has(nk): _restore_group(p, nk); _muted_keys.erase(nk)
		_solo_key = nk
		for spec: Dictionary in CORE_DIMS:
			var other: String = String(spec["key"])
			if other != nk: _save_group(p, other); _set_group_mult(p, other, 0.0); _muted_keys[other] = true
	sync_from_profile(); isolation_changed.emit(get_isolation_badge_text()); profile_modified.emit(nk)

func toggle_mute(key: String) -> void:
	var p: GunplayProfile = _active_profile()
	var nk: String = _norm_key(key)
	if p == null or !_dim_rows.has(nk): return
	_solo_key = ""
	if bool(_muted_keys.get(nk, false)): _restore_group(p, nk); _muted_keys.erase(nk)
	else: _save_group(p, nk); _set_group_mult(p, nk, 0.0); _muted_keys[nk] = true
	sync_from_profile(); isolation_changed.emit(get_isolation_badge_text()); profile_modified.emit(nk)

func clear_isolation(restore_values: bool = false) -> void:
	var p: GunplayProfile = _active_profile()
	if restore_values and p != null: _restore_all_saved(p)
	_solo_key = ""; _muted_keys.clear(); _saved_mults.clear(); sync_from_profile(); isolation_changed.emit("")

func get_solo_key() -> String: return _solo_key
func is_dim_muted(key: String) -> bool: return bool(_muted_keys.get(_norm_key(key), false))
func has_active_isolation() -> bool: return _solo_key != "" or !_muted_keys.is_empty()
func _active_profile() -> GunplayProfile: return _weapon_manager.get_active_gunplay_profile() if _weapon_manager != null else null

func get_isolation_badge_text() -> String:
	if _solo_key != "": return "SOLO: %s" % RecoilLabL10n.t("dim_%s_short" % _solo_key)
	if !_muted_keys.is_empty():
		var names: PackedStringArray = PackedStringArray()
		for spec: Dictionary in CORE_DIMS:
			var k: String = String(spec["key"])
			if bool(_muted_keys.get(k, false)): names.append(RecoilLabL10n.t("dim_%s_short" % k))
		return "MUTE: %s" % ", ".join(names)
	return ""

func _on_group_slider(key: String, ui_pct: float) -> void:
	var p: GunplayProfile = _active_profile()
	if _syncing or p == null: return
	var iso_changed: bool = _clear_mute_for(key)
	_set_group_mult(p, key, maxf(ui_pct / 100.0, 0.0))
	var row: Dictionary = _dim_rows[key]
	(row["value_label"] as Label).text = _format_group(p, key, ui_pct)
	RecoilLabTheme.style_reset_button(row["reset_btn"] as Button, absf(ui_pct - OUTER_DEFAULT_PCT) > 0.01)
	if iso_changed: isolation_changed.emit(get_isolation_badge_text())
	profile_modified.emit(key)

func _on_sub_slider(group_key: String, prop: StringName, sub_name: String, ui_pct: float) -> void:
	var p: GunplayProfile = _active_profile()
	if _syncing or p == null: return
	var iso_changed: bool = _clear_mute_for(group_key)
	p.set(prop, maxf(ui_pct / 100.0, 0.0))
	for sc: Dictionary in _dim_rows[group_key]["sub_controls"]:
		if String(sc["sub"]) == sub_name:
			(sc["value_label"] as Label).text = _format_sub(p, sub_name, ui_pct)
			RecoilLabTheme.style_reset_button(sc["reset_btn"] as Button, absf(ui_pct - OUTER_DEFAULT_PCT) > 0.01)
	if iso_changed: isolation_changed.emit(get_isolation_badge_text())
	profile_modified.emit(sub_name)

func _reset_prop(group_key: String, prop: StringName, sub_name: String) -> void:
	var p: GunplayProfile = _active_profile()
	if p == null: return
	var iso_changed: bool = _clear_mute_for(group_key)
	p.set(prop, 1.0); sync_from_profile()
	if iso_changed: isolation_changed.emit(get_isolation_badge_text())
	profile_modified.emit(sub_name)

func _norm_key(key: String) -> String:
	if key == "gun_kick" or key == "gk_vertical" or key == "gk_horizontal": return "gunkick"
	if key == "vertical" or key == "horizontal": return "viewkick"
	return key

func _clear_mute_for(key: String) -> bool:
	if bool(_muted_keys.get(key, false)): _muted_keys.erase(key); _saved_mults.erase(key); _solo_key = ""; return true
	return false

func _save_group(p: GunplayProfile, key: String) -> void:
	if !_saved_mults.has(key):
		var d: Dictionary = {}
		for sd: Dictionary in _dim_rows[key]["subs"]: d[String(sd["prop"])] = float(p.get(StringName(sd["prop"])))
		_saved_mults[key] = d

func _restore_group(p: GunplayProfile, key: String) -> void:
	if _saved_mults.has(key):
		var d: Dictionary = _saved_mults[key] as Dictionary
		for prop_k: Variant in d.keys(): p.set(StringName(prop_k), float(d[prop_k]))
		_saved_mults.erase(key)

func _set_group_mult(p: GunplayProfile, key: String, mult: float) -> void:
	for sd: Dictionary in _dim_rows[key]["subs"]: p.set(StringName(sd["prop"]), mult)

func _restore_all_saved(p: GunplayProfile) -> void:
	for k_v: Variant in _saved_mults.keys():
		var d: Dictionary = _saved_mults[k_v] as Dictionary
		for prop_k: Variant in d.keys(): p.set(StringName(prop_k), float(d[prop_k]))

func _format_group(p: GunplayProfile, key: String, pct: float) -> String:
	match key:
		"viewkick": return "%.0f%% (%.2f°/%.2f°)" % [pct, p.get_effective_view_pitch_deg(), p.get_effective_view_yaw_random_deg()]
		"gunkick": return "%.0f%% (%.2f°/%.2f°)" % [pct, p.get_effective_gun_kick_pitch_deg(), p.get_effective_gun_kick_yaw_deg()]
		"fas": return "%.0f%% (±%.2f°)" % [pct, p.get_firing_aim_deviation_deg()]
		"idle_sway": return "%.0f%% (%.2fx)" % [pct, p.get_effective_idle_sway_scale()]
		"bob": return "%.0f%% (%.2fx)" % [pct, p.get_effective_gun_bob_scale()]
		"visual": return RecoilLabL10n.fmt("visual_zero_ballistics", [pct])
	return "%.0f%%" % pct

func _format_sub(p: GunplayProfile, sub_name: String, pct: float) -> String:
	match sub_name:
		"vertical": return "%.0f%% (%.2f°)" % [pct, p.get_effective_view_pitch_deg()]
		"horizontal": return "%.0f%% (%.2f°)" % [pct, p.get_effective_view_yaw_random_deg()]
		"gk_vertical": return "%.0f%% (%.2f°)" % [pct, p.get_effective_gun_kick_pitch_deg()]
		"gk_horizontal": return "%.0f%% (%.2f°)" % [pct, p.get_effective_gun_kick_yaw_deg()]
	return "%.0f%%" % pct
