class_name RecoilLabTopbar
extends VBoxContainer

## Pinned drawer header above the 5-tab workbench:
##   - WeaponSwitcherRow (2 side-by-side buttons: JAK Headhunter / AssaultRifle)
##   - 4 presets + baseline Reset button
##   - Unified Lab RNG toggle (Seeded / Live RNG)

signal preset_requested(index: int)
signal reset_baseline_requested
signal weapon_selected(weapon_id: int)
signal rng_mode_toggle_requested

var _weapon_manager: WeaponManager = null
var _weapon_row: HBoxContainer = null
var _weapon_lbl: Label = null
var _weapon_buttons: Dictionary = {}
var _preset_buttons: Array[Button] = []
var _preset_colors: Array[Color] = []
var _reset_btn: Button = null
var _rng_btn: Button = null
var _seed_lbl: Label = null


func setup(weapon_manager: WeaponManager) -> void:
	_weapon_manager = weapon_manager
	add_theme_constant_override("separation", 5)
	_weapon_row = HBoxContainer.new()
	_weapon_row.name = "WeaponSwitcherRow"
	_weapon_row.add_theme_constant_override("separation", 4)
	add_child(_weapon_row)
	_rebuild_weapon_buttons()
	_build_preset_row()
	_build_rng_row()
	apply_locale()
	sync_from_state()


func apply_locale() -> void:
	if _weapon_lbl != null:
		_weapon_lbl.text = RecoilLabL10n.t("weapon")
	var presets: Array[Dictionary] = GunplayPresets.get_presets()
	for i: int in range(mini(_preset_buttons.size(), presets.size())):
		var preset: Dictionary = presets[i]
		_preset_buttons[i].text = RecoilLabL10n.t("preset_short_%d" % i)
		_preset_buttons[i].tooltip_text = RecoilLabL10n.fmt("preset_tip_fmt", [preset["name"], preset["color_name"]])
	if _reset_btn != null:
		_reset_btn.text = RecoilLabL10n.t("reset")
		_reset_btn.tooltip_text = RecoilLabL10n.t("reset_tip")
	sync_from_state()


func _rebuild_weapon_buttons() -> void:
	if _weapon_row == null:
		return
	for child: Node in _weapon_row.get_children():
		child.queue_free()
	_weapon_buttons.clear()
	_weapon_lbl = RecoilLabTheme.make_label(RecoilLabL10n.t("weapon"), 10, RecoilLabTheme.COLOR_MUTED)
	_weapon_lbl.custom_minimum_size = Vector2(46.0, 0.0)
	_weapon_row.add_child(_weapon_lbl)
	if _weapon_manager == null:
		return
	for wid: int in _weapon_manager.weapon_stack:
		var slot: WeaponSlot = _weapon_manager.weapon_list.get(wid) as WeaponSlot
		var wname: String = slot.resources.weapon_name if (slot != null and slot.resources != null) else ("#%d" % wid)
		var wbtn: Button = RecoilLabTheme.make_button(wname, 22.0)
		wbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wbtn.clip_text = true
		wbtn.pressed.connect(func() -> void: weapon_selected.emit(wid))
		_weapon_row.add_child(wbtn)
		_weapon_buttons[wid] = wbtn


func _build_preset_row() -> void:
	var preset_row: HBoxContainer = HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 4)
	_preset_buttons.clear()
	_preset_colors.clear()
	for preset: Dictionary in GunplayPresets.get_presets():
		var idx: int = int(preset["id"])
		var btn: Button = RecoilLabTheme.make_button(RecoilLabL10n.t("preset_short_%d" % idx), 22.0)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.clip_text = true
		btn.tooltip_text = RecoilLabL10n.fmt("preset_tip_fmt", [preset["name"], preset["color_name"]])
		btn.pressed.connect(func() -> void: preset_requested.emit(idx))
		preset_row.add_child(btn)
		_preset_buttons.append(btn)
		_preset_colors.append(preset["decal_color"])
	_reset_btn = RecoilLabTheme.make_button(RecoilLabL10n.t("reset"), 23.0)
	_reset_btn.custom_minimum_size = Vector2(52.0, 23.0)
	_reset_btn.clip_text = true
	_reset_btn.tooltip_text = RecoilLabL10n.t("reset_tip")
	_reset_btn.pressed.connect(func() -> void: reset_baseline_requested.emit())
	preset_row.add_child(_reset_btn)
	add_child(preset_row)


func _build_rng_row() -> void:
	var rng_row: HBoxContainer = HBoxContainer.new()
	rng_row.add_theme_constant_override("separation", 6)
	_rng_btn = RecoilLabTheme.make_button(RecoilLabL10n.t("rng_mode_det"), 22.0)
	_rng_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rng_btn.clip_text = true
	_rng_btn.pressed.connect(func() -> void: rng_mode_toggle_requested.emit())
	rng_row.add_child(_rng_btn)
	_seed_lbl = RecoilLabTheme.make_label("Seed 1337", 10, RecoilLabTheme.COLOR_MUTED)
	_seed_lbl.custom_minimum_size = Vector2(64.0, 0.0)
	_seed_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rng_row.add_child(_seed_lbl)
	add_child(rng_row)


func sync_from_state() -> void:
	if _weapon_manager == null:
		return
	if _weapon_buttons.size() != _weapon_manager.weapon_stack.size():
		_rebuild_weapon_buttons()
	var p: GunplayProfile = _weapon_manager.get_active_gunplay_profile()
	var cur_wid: int = (
		_weapon_manager.current_weapon.resources.weapon_id
		if (_weapon_manager.current_weapon != null and _weapon_manager.current_weapon.resources != null)
		else -1
	)
	for wid_v: Variant in _weapon_buttons.keys():
		RecoilLabTheme.style_toggle(_weapon_buttons[int(wid_v)] as Button, int(wid_v) == cur_wid, RecoilLabTheme.COLOR_ACCENT)
	for i: int in range(_preset_buttons.size()):
		RecoilLabTheme.style_toggle(_preset_buttons[i], i == _weapon_manager.active_preset_index, _preset_colors[i])
	if p != null:
		var is_det: bool = p.is_deterministic_seed()
		_rng_btn.text = RecoilLabL10n.t("rng_mode_det") if is_det else RecoilLabL10n.t("rng_mode_live")
		RecoilLabTheme.style_toggle(_rng_btn, true, RecoilLabTheme.COLOR_ACCENT if is_det else RecoilLabTheme.COLOR_LIVE_RNG)
		_seed_lbl.text = ("Seed %d" % p.lab_seed) if is_det else RecoilLabL10n.t("seed_live")
