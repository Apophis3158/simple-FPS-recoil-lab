class_name RecoilCorePanel
extends VBoxContainer

## Primary Recoil Lab console: WeaponSwitcherRow, 4 COD presets + reset,
## Lab RNG toggle, and 6 sym.gg Core Recoil Dimensions with Solo / Mute isolation.

signal profile_modified(dim_key: String)
signal preset_requested(index: int)
signal reset_baseline_requested
signal weapon_selected(weapon_id: int)
signal rng_mode_toggle_requested
signal isolation_changed(badge_text: String)

const CORE_DIMS: Array[Dictionary] = [
	{ "key": "vertical", "short": "垂直", "title": "Vertical Recoil / 垂直后坐力", "min": 0.0, "max": 4.0, "step": 0.05, "tip": "每发镜头垂直抬升（ADS 与腰射均真实生效）" },
	{ "key": "horizontal", "short": "水平", "title": "Horizontal Recoil / 水平后坐力", "min": 0.0, "max": 2.5, "step": 0.05, "tip": "镜头水平横跳幅度（ADS 与腰射均真实生效）" },
	{ "key": "gun_kick", "short": "枪跳", "title": "Recoil Gun Kick / 枪身跳动", "min": 0.0, "max": 4.5, "step": 0.05, "tip": "枪口相对屏幕中心 Pitch/Yaw 偏离（ADS 真实影响弹道，腰射忽略）" },
	{ "key": "fas", "short": "开火稳定", "title": "Firing Aim Stability / 开火稳定性", "min": 0.0, "max": 100.0, "step": 1.0, "tip": "越高越稳：100% 为零随机偏离，越低瞄点微抖与散射越强" },
	{ "key": "idle_sway", "short": "待机晃动", "title": "Aiming Idle Sway / 待机晃动", "min": 0.0, "max": 2.5, "step": 0.05, "tip": "8 字呼吸漂移 + 高频 Idle Jitter（开火持续生效，Shift 屏息压制）" },
	{ "key": "visual", "short": "纯视觉", "title": "Visual Recoil / 纯视觉后坐力", "min": 0.0, "max": 250.0, "step": 5.0, "tip": "Z 轴后撞与 Roll 滚转（严格 0 弹道影响对照组）" },
]

var _weapon_manager: WeaponManager = null
var _syncing: bool = false
var _weapon_buttons: Dictionary = {}
var _preset_buttons: Array[Button] = []
var _preset_colors: Array[Color] = []
var _rng_btn: Button = null
var _seed_lbl: Label = null
var _dim_rows: Dictionary = {}
var _solo_key: String = ""
var _muted_keys: Dictionary = {}
var _saved_values: Dictionary = {}
var _gun_kick_yaw_ratio: float = 0.68


func setup(weapon_manager: WeaponManager) -> void:
	_weapon_manager = weapon_manager
	add_theme_constant_override("separation", 6)
	_build_top_controls()
	RecoilLabTheme.make_separator(self)
	_build_core_dimensions()
	sync_from_profile()


func _build_top_controls() -> void:
	var weapon_row: HBoxContainer = HBoxContainer.new()
	weapon_row.name = "WeaponSwitcherRow"
	weapon_row.add_theme_constant_override("separation", 4)
	weapon_row.add_child(RecoilLabTheme.make_label("武器", 10, RecoilLabTheme.COLOR_MUTED))
	if _weapon_manager != null:
		for wid: int in _weapon_manager.weapon_stack:
			var slot: WeaponSlot = _weapon_manager.weapon_list.get(wid) as WeaponSlot
			var wname: String = slot.resources.weapon_name if (slot != null and slot.resources != null) else ("#%d" % wid)
			var wbtn: Button = RecoilLabTheme.make_button(wname, 22.0)
			wbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			wbtn.pressed.connect(func() -> void: weapon_selected.emit(wid))
			weapon_row.add_child(wbtn)
			_weapon_buttons[wid] = wbtn
	add_child(weapon_row)

	var preset_row: HBoxContainer = HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 4)
	_preset_buttons.clear(); _preset_colors.clear()
	var short_labels: Array[String] = ["[1]均衡", "[2]强枪跳", "[3]激光稳", "[4]高横跳"]
	for preset: Dictionary in GunplayPresets.get_presets():
		var idx: int = int(preset["id"])
		var btn: Button = RecoilLabTheme.make_button(short_labels[idx] if idx < short_labels.size() else String(preset["short_name"]), 23.0)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.tooltip_text = "%s (%s弹孔)" % [preset["name"], preset["color_name"]]
		btn.pressed.connect(func() -> void: preset_requested.emit(idx))
		preset_row.add_child(btn)
		_preset_buttons.append(btn); _preset_colors.append(preset["decal_color"])
	var reset_btn: Button = RecoilLabTheme.make_button("重置", 23.0)
	reset_btn.tooltip_text = "恢复当前预设基准并清除 Solo / Mute"
	reset_btn.pressed.connect(func() -> void: reset_baseline_requested.emit())
	preset_row.add_child(reset_btn)
	add_child(preset_row)

	var rng_row: HBoxContainer = HBoxContainer.new()
	rng_row.add_theme_constant_override("separation", 6)
	_rng_btn = RecoilLabTheme.make_button("确定性种子 [V]", 23.0)
	_rng_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rng_btn.pressed.connect(func() -> void: rng_mode_toggle_requested.emit())
	rng_row.add_child(_rng_btn)
	_seed_lbl = RecoilLabTheme.make_label("Seed 1337", 10, RecoilLabTheme.COLOR_MUTED)
	rng_row.add_child(_seed_lbl)
	add_child(rng_row)


func _build_core_dimensions() -> void:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list_box: VBoxContainer = VBoxContainer.new()
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_box.add_theme_constant_override("separation", 6)

	for spec: Dictionary in CORE_DIMS:
		var key: String = String(spec["key"])
		var card: PanelContainer = PanelContainer.new()
		card.tooltip_text = String(spec["tip"])
		var vbox: VBoxContainer = VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 4)

		var head: HBoxContainer = HBoxContainer.new()
		head.add_theme_constant_override("separation", 4)
		var title_lbl: Label = RecoilLabTheme.make_label(String(spec["title"]), 11, RecoilLabTheme.COLOR_TEXT)
		title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(title_lbl)

		var solo_btn: Button = RecoilLabTheme.make_button("Solo", 20.0)
		solo_btn.custom_minimum_size = Vector2(40.0, 20.0)
		solo_btn.pressed.connect(func() -> void: toggle_solo(key))
		head.add_child(solo_btn)

		var mute_btn: Button = RecoilLabTheme.make_button("Mute", 20.0)
		mute_btn.custom_minimum_size = Vector2(42.0, 20.0)
		mute_btn.pressed.connect(func() -> void: toggle_mute(key))
		head.add_child(mute_btn)
		vbox.add_child(head)

		var ctl: HBoxContainer = HBoxContainer.new()
		ctl.add_theme_constant_override("separation", 6)
		var slider: HSlider = HSlider.new()
		slider.min_value = float(spec["min"]); slider.max_value = float(spec["max"]); slider.step = float(spec["step"])
		slider.focus_mode = Control.FOCUS_NONE
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.value_changed.connect(func(v: float) -> void: _on_slider_changed(key, v))
		ctl.add_child(slider)

		var val_lbl: Label = RecoilLabTheme.make_label("", 10, RecoilLabTheme.COLOR_ACCENT)
		val_lbl.custom_minimum_size = Vector2(88.0, 0.0)
		val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		ctl.add_child(val_lbl)
		vbox.add_child(ctl); card.add_child(vbox); list_box.add_child(card)
		_dim_rows[key] = { "card": card, "slider": slider, "value_label": val_lbl, "solo_btn": solo_btn, "mute_btn": mute_btn }

	scroll.add_child(list_box)
	add_child(scroll)


func sync_from_profile() -> void:
	var p: GunplayProfile = _active_profile()
	if p == null:
		return
	_syncing = true
	if p.gun_kick_pitch_deg > 0.05:
		_gun_kick_yaw_ratio = clampf(p.gun_kick_yaw_deg / p.gun_kick_pitch_deg, 0.0, 3.0)

	var cur_wid: int = _weapon_manager.current_weapon.resources.weapon_id if (_weapon_manager.current_weapon != null and _weapon_manager.current_weapon.resources != null) else -1
	for wid_v: Variant in _weapon_buttons.keys():
		RecoilLabTheme.style_toggle(_weapon_buttons[int(wid_v)] as Button, int(wid_v) == cur_wid, RecoilLabTheme.COLOR_ACCENT)
	for i: int in range(_preset_buttons.size()):
		RecoilLabTheme.style_toggle(_preset_buttons[i], i == _weapon_manager.active_preset_index, _preset_colors[i])

	var is_det: bool = p.is_deterministic_seed()
	_rng_btn.text = "模式: 确定性种子 [V]" if is_det else "模式: Live RNG [V]"
	RecoilLabTheme.style_toggle(_rng_btn, true, RecoilLabTheme.COLOR_ACCENT if is_det else RecoilLabTheme.COLOR_LIVE_RNG)
	_seed_lbl.text = ("Seed %d" % p.lab_seed) if is_det else "真随机"

	for spec: Dictionary in CORE_DIMS:
		var key: String = String(spec["key"])
		var row: Dictionary = _dim_rows[key]
		var val: float = _read_dim(p, key)
		(row["slider"] as HSlider).value = val
		(row["value_label"] as Label).text = _format_dim(p, key, val)
		var is_solo: bool = (_solo_key == key)
		var is_muted: bool = bool(_muted_keys.get(key, false))
		RecoilLabTheme.style_toggle(row["solo_btn"] as Button, is_solo, RecoilLabTheme.COLOR_SOLO)
		RecoilLabTheme.style_toggle(row["mute_btn"] as Button, is_muted, RecoilLabTheme.COLOR_MUTE)
		var border_col: Color = RecoilLabTheme.COLOR_SOLO if is_solo else (RecoilLabTheme.COLOR_MUTE if is_muted else RecoilLabTheme.COLOR_BORDER)
		(row["card"] as PanelContainer).add_theme_stylebox_override("panel", RecoilLabTheme.make_box(RecoilLabTheme.COLOR_CARD_BG, border_col, 1, 7.0, 5.0, 4))
	_syncing = false


func set_dimension_value(key: String, ui_value: float) -> void:
	if _dim_rows.has(key):
		var slider: HSlider = _dim_rows[key]["slider"] as HSlider
		slider.value = clampf(ui_value, slider.min_value, slider.max_value)


func toggle_solo(key: String) -> void:
	var p: GunplayProfile = _active_profile()
	if p == null or !_dim_rows.has(key):
		return
	if _solo_key == key:
		_restore_all_saved(p)
		_solo_key = ""; _muted_keys.clear(); _saved_values.clear()
	else:
		if _solo_key != "":
			_restore_all_saved(p)
			_muted_keys.clear(); _saved_values.clear()
		elif _saved_values.has(key):
			_apply_snapshot(p, _saved_values[key] as Dictionary)
			_saved_values.erase(key); _muted_keys.erase(key)
		_solo_key = key
		for spec: Dictionary in CORE_DIMS:
			var other: String = String(spec["key"])
			if other != key:
				if !_saved_values.has(other): _saved_values[other] = _capture_snapshot(p, other)
				_apply_mute_zero(p, other)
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
		if _saved_values.has(key):
			_apply_snapshot(p, _saved_values[key] as Dictionary)
			_saved_values.erase(key)
		_muted_keys.erase(key)
	else:
		_saved_values[key] = _capture_snapshot(p, key)
		_apply_mute_zero(p, key)
		_muted_keys[key] = true
	sync_from_profile()
	isolation_changed.emit(get_isolation_badge_text())
	profile_modified.emit(key)


func clear_isolation(restore_values: bool = false) -> void:
	var p: GunplayProfile = _active_profile()
	if restore_values and p != null:
		_restore_all_saved(p)
	_solo_key = ""; _muted_keys.clear(); _saved_values.clear()
	sync_from_profile()
	isolation_changed.emit("")


func get_solo_key() -> String: return _solo_key
func is_dim_muted(key: String) -> bool: return bool(_muted_keys.get(key, false))
func _active_profile() -> GunplayProfile: return _weapon_manager.get_active_gunplay_profile() if _weapon_manager != null else null


func get_isolation_badge_text() -> String:
	if _solo_key != "":
		return "SOLO: %s" % _short_name(_solo_key)
	if !_muted_keys.is_empty():
		var names: PackedStringArray = PackedStringArray()
		for spec: Dictionary in CORE_DIMS:
			if bool(_muted_keys.get(String(spec["key"]), false)):
				names.append(String(spec["short"]))
		return "MUTE: %s" % ", ".join(names)
	return ""


func _on_slider_changed(key: String, ui_val: float) -> void:
	var p: GunplayProfile = _active_profile()
	if _syncing or p == null:
		return
	if bool(_muted_keys.get(key, false)):
		_muted_keys.erase(key); _saved_values.erase(key); _solo_key = ""
		isolation_changed.emit(get_isolation_badge_text())
	_write_dim(p, key, ui_val)
	(_dim_rows[key]["value_label"] as Label).text = _format_dim(p, key, ui_val)
	profile_modified.emit(key)


func _read_dim(p: GunplayProfile, key: String) -> float:
	match key:
		"vertical": return p.view_pitch_deg
		"horizontal": return p.view_yaw_random_deg
		"gun_kick": return p.gun_kick_pitch_deg
		"fas": return p.firing_aim_stability * 100.0
		"idle_sway": return p.idle_sway_scale
		"visual": return p.visual_recoil_scale * 100.0
	return 0.0


func _write_dim(p: GunplayProfile, key: String, v: float) -> void:
	match key:
		"vertical": p.view_pitch_deg = v
		"horizontal": p.view_yaw_random_deg = v
		"gun_kick": p.gun_kick_pitch_deg = v; p.gun_kick_yaw_deg = v * _gun_kick_yaw_ratio
		"fas": p.firing_aim_stability = clampf(v / 100.0, 0.0, 1.0)
		"idle_sway": p.idle_sway_scale = v
		"visual": p.visual_recoil_scale = maxf(v / 100.0, 0.0)


func _format_dim(p: GunplayProfile, key: String, v: float) -> String:
	match key:
		"vertical", "horizontal", "gun_kick": return "%.2f°/发" % v
		"fas": return "%.0f%% (±%.2f°)" % [v, p.get_firing_aim_deviation_deg()]
		"idle_sway": return "%.2fx" % v
		"visual": return "%.0f%% (0弹道)" % v
	return "%.2f" % v


func _capture_snapshot(p: GunplayProfile, key: String) -> Dictionary:
	match key:
		"vertical": return { "view_pitch_deg": p.view_pitch_deg, "view_pitch_random_deg": p.view_pitch_random_deg }
		"horizontal": return { "view_yaw_random_deg": p.view_yaw_random_deg, "view_yaw_bias_deg": p.view_yaw_bias_deg }
		"gun_kick": return { "gun_kick_pitch_deg": p.gun_kick_pitch_deg, "gun_kick_yaw_deg": p.gun_kick_yaw_deg }
		"fas": return { "firing_aim_stability": p.firing_aim_stability }
		"idle_sway": return { "idle_sway_scale": p.idle_sway_scale }
		"visual": return { "visual_recoil_scale": p.visual_recoil_scale }
	return {}


func _apply_mute_zero(p: GunplayProfile, key: String) -> void:
	match key:
		"vertical": p.view_pitch_deg = 0.0; p.view_pitch_random_deg = 0.0
		"horizontal": p.view_yaw_random_deg = 0.0; p.view_yaw_bias_deg = 0.0
		"gun_kick": p.gun_kick_pitch_deg = 0.0; p.gun_kick_yaw_deg = 0.0
		"fas": p.firing_aim_stability = 1.0
		"idle_sway": p.idle_sway_scale = 0.0
		"visual": p.visual_recoil_scale = 0.0


func _apply_snapshot(p: GunplayProfile, snap: Dictionary) -> void:
	for k: Variant in snap.keys(): p.set(StringName(k), snap[k])


func _restore_all_saved(p: GunplayProfile) -> void:
	for k: Variant in _saved_values.keys(): _apply_snapshot(p, _saved_values[k] as Dictionary)


func _short_name(key: String) -> String:
	for spec: Dictionary in CORE_DIMS:
		if String(spec["key"]) == key: return String(spec["short"])
	return key
