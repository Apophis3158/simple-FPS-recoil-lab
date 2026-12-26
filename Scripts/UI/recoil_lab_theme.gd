class_name RecoilLabTheme
extends RefCounted

## Static UI theme and compact widget factory for the FPS Recoil Laboratory.
## Enforces high-contrast dark slate readability, Chinese font fallback,
## compact 5-tab styling, and per-slider one-click + right-click reset buttons.

const COLOR_PANEL_BG: Color = Color(0.055, 0.065, 0.082, 0.94)
const COLOR_CARD_BG: Color = Color(0.085, 0.100, 0.125, 0.92)
const COLOR_BORDER: Color = Color(1.0, 1.0, 1.0, 0.14)
const COLOR_TEXT: Color = Color(0.92, 0.95, 0.98, 1.0)
const COLOR_MUTED: Color = Color(0.58, 0.65, 0.74, 0.95)
const COLOR_ACCENT: Color = Color(0.24, 0.78, 0.96, 1.0)
const COLOR_SOLO: Color = Color(0.96, 0.74, 0.18, 1.0)
const COLOR_MUTE: Color = Color(0.92, 0.30, 0.36, 1.0)
const COLOR_LIVE_RNG: Color = Color(0.86, 0.42, 0.98, 1.0)
const COLOR_PREVIEW: Color = Color(0.68, 0.92, 0.38, 0.90)
const COLOR_RESET_DIRTY: Color = Color(0.96, 0.74, 0.18, 1.0)


static func create_font() -> SystemFont:
	var font: SystemFont = SystemFont.new()
	font.font_names = PackedStringArray([
		"Consolas",
		"Cascadia Mono",
		"Microsoft YaHei UI",
		"Microsoft YaHei",
		"Noto Sans CJK SC",
		"Segoe UI",
		"Segoe UI Symbol",
		"Sans-Serif",
	])
	return font


static func make_box(
	bg: Color,
	border: Color = COLOR_BORDER,
	border_w: int = 1,
	pad_h: float = 8.0,
	pad_v: float = 5.0,
	radius: int = 3,
) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = border_w
	sb.border_width_right = border_w
	sb.border_width_top = border_w
	sb.border_width_bottom = border_w
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


static func make_dock_box(is_left: bool) -> StyleBoxFlat:
	var sb: StyleBoxFlat = make_box(COLOR_PANEL_BG, COLOR_BORDER, 0, 8.0, 7.0, 0)
	if is_left:
		sb.border_width_right = 1
	else:
		sb.border_width_left = 1
	return sb


static func build_theme(font: Font) -> Theme:
	var t: Theme = Theme.new()
	t.default_font = font
	t.default_font_size = 11

	t.set_color("font_color", "Label", COLOR_TEXT)
	t.set_color("font_color", "Button", COLOR_TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color(0.45, 0.50, 0.58, 0.45))
	t.set_color("font_color", "CheckBox", COLOR_TEXT)
	t.set_color("font_hover_color", "CheckBox", Color.WHITE)
	t.set_color("font_pressed_color", "CheckBox", COLOR_TEXT)
	t.set_color("font_hover_pressed_color", "CheckBox", Color.WHITE)
	t.set_constant("h_separation", "CheckBox", 6)

	var chk_sb: StyleBoxEmpty = StyleBoxEmpty.new()
	chk_sb.content_margin_left = 4.0
	chk_sb.content_margin_right = 4.0
	chk_sb.content_margin_top = 2.0
	chk_sb.content_margin_bottom = 2.0
	for chk_state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		t.set_stylebox(chk_state, "CheckBox", chk_sb)
	var cb_off: ImageTexture = _make_checkbox_icon(false)
	var cb_on: ImageTexture = _make_checkbox_icon(true)
	t.set_icon("unchecked", "CheckBox", cb_off)
	t.set_icon("checked", "CheckBox", cb_on)
	t.set_icon("unchecked_disabled", "CheckBox", cb_off)
	t.set_icon("checked_disabled", "CheckBox", cb_on)

	t.set_stylebox("panel", "PanelContainer", make_box(COLOR_PANEL_BG, COLOR_BORDER, 1, 8.0, 7.0, 4))
	t.set_stylebox("normal", "Button", make_box(Color(0.11, 0.13, 0.16, 0.95), COLOR_BORDER, 1, 6.0, 2.0, 3))
	t.set_stylebox("hover", "Button", make_box(Color(0.16, 0.20, 0.25, 0.98), Color(1.0, 1.0, 1.0, 0.28), 1, 6.0, 2.0, 3))
	t.set_stylebox("pressed", "Button", make_box(Color(0.08, 0.10, 0.13, 1.0), COLOR_ACCENT, 1, 6.0, 2.0, 3))
	t.set_stylebox("disabled", "Button", make_box(Color(0.08, 0.09, 0.11, 0.45), Color(1.0, 1.0, 1.0, 0.06), 1, 6.0, 2.0, 3))

	var slider_bg: StyleBoxFlat = make_box(Color(0.14, 0.17, 0.21, 1.0), Color(1.0, 1.0, 1.0, 0.10), 1, 0.0, 2.0, 2)
	var slider_fill: StyleBoxFlat = make_box(Color(0.22, 0.68, 0.88, 0.95), Color(0.32, 0.84, 1.0, 0.95), 0, 0.0, 2.0, 2)
	t.set_stylebox("slider", "HSlider", slider_bg)
	t.set_stylebox("grabber_area", "HSlider", slider_fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", slider_fill)

	t.set_stylebox("panel", "TabContainer", make_box(Color(0.05, 0.06, 0.075, 0.72), COLOR_BORDER, 1, 6.0, 6.0, 3))
	t.set_stylebox("tab_selected", "TabContainer", make_box(Color(0.14, 0.22, 0.30, 0.98), COLOR_ACCENT, 1, 7.0, 4.0, 3))
	t.set_stylebox("tab_unselected", "TabContainer", make_box(Color(0.08, 0.095, 0.12, 0.85), COLOR_BORDER, 1, 7.0, 4.0, 3))
	t.set_stylebox("tab_hovered", "TabContainer", make_box(Color(0.12, 0.16, 0.21, 0.95), Color(1.0, 1.0, 1.0, 0.24), 1, 7.0, 4.0, 3))
	t.set_color("font_selected_color", "TabContainer", Color.WHITE)
	t.set_color("font_unselected_color", "TabContainer", COLOR_MUTED)
	t.set_font_size("font_size", "TabContainer", 10)
	return t


static func make_label(text: String, font_size: int = 11, color: Color = COLOR_TEXT) -> Label:
	var lbl: Label = Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	return lbl


static func make_button(text: String, min_h: float = 24.0) -> Button:
	var btn: Button = Button.new()
	btn.text = text
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(0.0, maxf(min_h, 23.0))
	return btn


static func make_reset_button(on_reset: Callable, tooltip: String = "") -> Button:
	var btn: Button = Button.new()
	btn.text = "↺"
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(24.0, 23.0)
	btn.tooltip_text = tooltip if tooltip != "" else RecoilLabL10n.t("theme_reset_tip")
	btn.add_theme_font_size_override("font_size", 11)
	if on_reset.is_valid():
		btn.pressed.connect(func() -> void: on_reset.call())
	style_reset_button(btn, false)
	return btn


static func style_reset_button(btn: Button, dirty: bool) -> void:
	if btn == null:
		return
	btn.disabled = !dirty
	if dirty:
		var bg: Color = Color(COLOR_RESET_DIRTY.r * 0.24, COLOR_RESET_DIRTY.g * 0.24, COLOR_RESET_DIRTY.b * 0.24, 0.96)
		var hover_bg: Color = Color(COLOR_RESET_DIRTY.r * 0.36, COLOR_RESET_DIRTY.g * 0.36, COLOR_RESET_DIRTY.b * 0.36, 1.0)
		var norm_sb: StyleBoxFlat = make_box(bg, COLOR_RESET_DIRTY, 1, 4.0, 2.0, 3)
		btn.add_theme_stylebox_override("normal", norm_sb)
		btn.add_theme_stylebox_override("hover", make_box(hover_bg, COLOR_RESET_DIRTY, 1, 4.0, 2.0, 3))
		btn.add_theme_stylebox_override("pressed", norm_sb)
		btn.add_theme_stylebox_override("disabled", make_box(Color(0.08, 0.09, 0.11, 0.45), Color(1.0, 1.0, 1.0, 0.06), 1, 4.0, 2.0, 3))
		btn.add_theme_color_override("font_color", COLOR_RESET_DIRTY)
	else:
		var clean_sb: StyleBoxFlat = make_box(Color(0.08, 0.09, 0.11, 0.45), Color(1.0, 1.0, 1.0, 0.06), 1, 4.0, 2.0, 3)
		btn.add_theme_stylebox_override("normal", clean_sb)
		btn.add_theme_stylebox_override("hover", clean_sb)
		btn.add_theme_stylebox_override("pressed", clean_sb)
		btn.add_theme_stylebox_override("disabled", clean_sb)
		btn.add_theme_color_override("font_color", COLOR_MUTED)


static func attach_slider_right_click_reset(slider: HSlider, on_reset: Callable) -> void:
	if slider == null or !on_reset.is_valid():
		return
	slider.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton:
			var mb: InputEventMouseButton = ev as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
				on_reset.call()
				slider.accept_event()
	)


static func style_toggle(btn: Button, active: bool, accent: Color = COLOR_ACCENT) -> void:
	if btn == null:
		return
	if active:
		var bg: Color = Color(accent.r * 0.28, accent.g * 0.28, accent.b * 0.28, 0.98)
		var hover_bg: Color = Color(accent.r * 0.36, accent.g * 0.36, accent.b * 0.36, 1.0)
		btn.add_theme_stylebox_override("normal", make_box(bg, accent, 1, 6.0, 2.0, 3))
		btn.add_theme_stylebox_override("hover", make_box(hover_bg, accent, 1, 6.0, 2.0, 3))
		btn.add_theme_stylebox_override("pressed", make_box(bg, accent, 1, 6.0, 2.0, 3))
		btn.add_theme_color_override("font_color", Color.WHITE)
	else:
		btn.remove_theme_stylebox_override("normal")
		btn.remove_theme_stylebox_override("hover")
		btn.remove_theme_stylebox_override("pressed")
		btn.add_theme_color_override("font_color", COLOR_MUTED)


static func make_section_header(parent: Control, title: String) -> Label:
	var lbl: Label = make_label(title, 11, COLOR_ACCENT)
	parent.add_child(lbl)
	return lbl


static func make_separator(parent: Control) -> HSeparator:
	var sep: HSeparator = HSeparator.new()
	sep.modulate = Color(1.0, 1.0, 1.0, 0.18)
	parent.add_child(sep)
	return sep


static func make_vsep(parent: Control) -> VSeparator:
	var sep: VSeparator = VSeparator.new()
	sep.modulate = Color(1.0, 1.0, 1.0, 0.16)
	parent.add_child(sep)
	return sep


static func make_segment_group(parent: Control, expand: bool = false) -> HBoxContainer:
	var frame: PanelContainer = PanelContainer.new()
	frame.add_theme_stylebox_override("panel", make_box(Color(0.032, 0.038, 0.050, 0.96), COLOR_BORDER, 1, 2.0, 2.0, 4))
	if expand:
		frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 2)
	hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.add_child(hbox)
	parent.add_child(frame)
	return hbox


static func _make_checkbox_icon(checked: bool) -> ImageTexture:
	var sz: int = 14
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var bg: Color = COLOR_ACCENT if checked else Color(0.10, 0.12, 0.16, 1.0)
	var border: Color = Color(0.82, 0.96, 1.0, 0.95) if checked else Color(0.62, 0.70, 0.82, 0.95)
	for y: int in range(sz):
		for x: int in range(sz):
			var is_edge: bool = x == 0 or y == 0 or x == sz - 1 or y == sz - 1
			img.set_pixel(x, y, border if is_edge else bg)
	if checked:
		var mark: Color = Color(0.04, 0.07, 0.10, 1.0)
		var pts: Array[Vector2i] = [
			Vector2i(3, 7), Vector2i(4, 8), Vector2i(5, 9), Vector2i(6, 8), Vector2i(7, 7),
			Vector2i(8, 6), Vector2i(9, 5), Vector2i(10, 4),
			Vector2i(3, 8), Vector2i(4, 9), Vector2i(5, 10), Vector2i(6, 9), Vector2i(7, 8),
			Vector2i(8, 7), Vector2i(9, 6), Vector2i(10, 5),
		]
		for pt: Vector2i in pts:
			img.set_pixel(pt.x, pt.y, mark)
	return ImageTexture.create_from_image(img)


static func make_slider_row(
	parent: Control,
	label_text: String,
	min_val: float,
	max_val: float,
	step: float,
	fmt: String,
	on_changed: Callable,
	tooltip: String = "",
	on_reset: Callable = Callable(),
) -> Dictionary:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	row.tooltip_text = tooltip

	var name_lbl: Label = make_label(label_text, 10, COLOR_TEXT)
	name_lbl.custom_minimum_size = Vector2(118.0, 0.0)
	name_lbl.clip_text = true
	name_lbl.tooltip_text = tooltip
	row.add_child(name_lbl)

	var slider: HSlider = HSlider.new()
	slider.min_value = min_val
	slider.max_value = max_val
	slider.step = step
	slider.focus_mode = Control.FOCUS_NONE
	slider.custom_minimum_size = Vector2(68.0, 0.0)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.tooltip_text = tooltip if tooltip != "" else RecoilLabL10n.t("theme_slider_tip")
	row.add_child(slider)

	var val_lbl: Label = make_label(fmt % min_val, 10, COLOR_MUTED)
	val_lbl.custom_minimum_size = Vector2(54.0, 0.0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(val_lbl)

	var reset_btn: Button = null
	if on_reset.is_valid():
		reset_btn = make_reset_button(on_reset)
		row.add_child(reset_btn)
		attach_slider_right_click_reset(slider, on_reset)

	slider.value_changed.connect(func(v: float) -> void:
		val_lbl.text = fmt % v
		on_changed.call(v)
	)
	parent.add_child(row)
	return { "row": row, "name_label": name_lbl, "slider": slider, "value_label": val_lbl, "reset_btn": reset_btn, "fmt": fmt }
