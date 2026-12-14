class_name RecoilCompareCanvas
extends Control

## Minimalist Debug 2D impact plot for comparing the latest two recoil bursts
## in meters on a shared 1:1 coordinate grid (with overlay, trajectory & delta vectors).

enum ViewMode {
	OVERLAY,
	LATEST_ONLY,
	PREV_ONLY,
}

const COLOR_BG: Color = Color(0.035, 0.042, 0.052, 0.96)
const COLOR_BORDER: Color = Color(1.0, 1.0, 1.0, 0.16)
const COLOR_GRID: Color = Color(1.0, 1.0, 1.0, 0.06)
const COLOR_AXIS: Color = Color(1.0, 1.0, 1.0, 0.18)
const COLOR_RING: Color = Color(0.55, 0.65, 0.78, 0.14)
const COLOR_TEXT_MUTED: Color = Color(0.56, 0.62, 0.70, 0.90)

const COLOR_LATEST: Color = Color(0.24, 0.82, 1.0, 0.96)
const COLOR_LATEST_LINE: Color = Color(0.24, 0.82, 1.0, 0.34)
const COLOR_PREV: Color = Color(0.98, 0.60, 0.16, 0.92)
const COLOR_PREV_LINE: Color = Color(0.98, 0.60, 0.16, 0.30)
const COLOR_DELTA_VEC: Color = Color(0.95, 0.32, 0.42, 0.42)

var view_mode: ViewMode = ViewMode.OVERLAY
var show_trajectory: bool = true
var show_delta_vectors: bool = true

var _prev_run: Dictionary = {}
var _curr_run: Dictionary = {}
var _font: Font = null


func _init() -> void:
	custom_minimum_size = Vector2(320.0, 300.0)
	clip_contents = true


func set_font(font_res: Font) -> void:
	_font = font_res
	queue_redraw()


func set_runs(prev_run: Dictionary, curr_run: Dictionary) -> void:
	_prev_run = prev_run
	_curr_run = curr_run
	queue_redraw()


func set_view_mode(mode: ViewMode) -> void:
	if view_mode == mode:
		return
	view_mode = mode
	queue_redraw()


func set_show_trajectory(enabled: bool) -> void:
	if show_trajectory == enabled:
		return
	show_trajectory = enabled
	queue_redraw()


func set_show_delta_vectors(enabled: bool) -> void:
	if show_delta_vectors == enabled:
		return
	show_delta_vectors = enabled
	queue_redraw()


func _draw() -> void:
	var rect: Rect2 = Rect2(Vector2.ZERO, size)
	draw_rect(rect, COLOR_BG, true)
	draw_rect(rect.grow(-0.5), COLOR_BORDER, false, 1.0)

	var draw_prev: bool = !_prev_run.is_empty() and (view_mode == ViewMode.OVERLAY or view_mode == ViewMode.PREV_ONLY)
	var draw_curr: bool = !_curr_run.is_empty() and (view_mode == ViewMode.OVERLAY or view_mode == ViewMode.LATEST_ONLY)

	var min_x: float = -0.5
	var max_x: float = 0.5
	var min_y: float = -0.3
	var max_y: float = 1.2

	var visible_sets: Array[Array] = []
	if draw_prev:
		visible_sets.append(_prev_run["impacts"])
	if draw_curr:
		visible_sets.append(_curr_run["impacts"])

	if !visible_sets.is_empty():
		min_x = 0.0
		max_x = 0.0
		min_y = 0.0
		max_y = 0.0
		for pts: Array in visible_sets:
			for pt_v: Variant in pts:
				var pt: Vector2 = pt_v as Vector2
				min_x = minf(min_x, pt.x)
				max_x = maxf(max_x, pt.x)
				min_y = minf(min_y, pt.y)
				max_y = maxf(max_y, pt.y)
		# Keep symmetric X around origin and add clean breathing room.
		var half_x: float = maxf(maxf(absf(min_x), absf(max_x)) * 1.25, 0.35)
		min_x = -half_x
		max_x = half_x
		var span_y: float = maxf(max_y - min_y, 0.6)
		min_y = minf(min_y - span_y * 0.14, -0.18)
		max_y = maxf(max_y + span_y * 0.16, 0.45)

	var pad_left: float = 14.0
	var pad_right: float = 14.0
	var pad_top: float = 18.0
	var pad_bottom: float = 18.0
	var usable_w: float = maxf(size.x - pad_left - pad_right, 20.0)
	var usable_h: float = maxf(size.y - pad_top - pad_bottom, 20.0)

	var meter_w: float = maxf(max_x - min_x, 0.5)
	var meter_h: float = maxf(max_y - min_y, 0.5)
	# Unified 1:1 pixels-per-meter scale across both axes and both runs.
	var ppm: float = minf(usable_w / meter_w, usable_h / meter_h)

	var world_mid_x: float = (min_x + max_x) * 0.5
	var world_mid_y: float = (min_y + max_y) * 0.5
	var screen_center: Vector2 = Vector2(
		pad_left + usable_w * 0.5,
		pad_top + usable_h * 0.5,
	)

	var origin_px: Vector2 = _world_to_px(Vector2.ZERO, world_mid_x, world_mid_y, screen_center, ppm)

	# 1. Metric grid
	var grid_step: float = _pick_grid_step(maxf(usable_w, usable_h) / ppm)
	var gx_start: float = floorf((min_x - grid_step) / grid_step) * grid_step
	var gx_end: float = ceilf((max_x + grid_step) / grid_step) * grid_step
	var gx: float = gx_start
	while gx <= gx_end + 0.0001:
		var px: float = _world_to_px(Vector2(gx, 0.0), world_mid_x, world_mid_y, screen_center, ppm).x
		if px >= 1.0 and px <= size.x - 1.0:
			draw_line(Vector2(px, 1.0), Vector2(px, size.y - 1.0), COLOR_GRID, 1.0)
		gx += grid_step

	var gy_start: float = floorf((min_y - grid_step) / grid_step) * grid_step
	var gy_end: float = ceilf((max_y + grid_step) / grid_step) * grid_step
	var gy: float = gy_start
	while gy <= gy_end + 0.0001:
		var py: float = _world_to_px(Vector2(0.0, gy), world_mid_x, world_mid_y, screen_center, ppm).y
		if py >= 1.0 and py <= size.y - 1.0:
			draw_line(Vector2(1.0, py), Vector2(size.x - 1.0, py), COLOR_GRID, 1.0)
		gy += grid_step

	# 2. Concentric bullseye rings around initial aim point (0, 0)
	for ring_i: int in range(1, 5):
		var r_px: float = float(ring_i) * grid_step * ppm
		if r_px > 4.0 and r_px < maxf(size.x, size.y) * 1.4:
			draw_arc(origin_px, r_px, 0.0, TAU, 48, COLOR_RING, 1.0, true)

	# 3. Axes through origin (0, 0)
	draw_line(Vector2(1.0, origin_px.y), Vector2(size.x - 1.0, origin_px.y), COLOR_AXIS, 1.0)
	draw_line(Vector2(origin_px.x, 1.0), Vector2(origin_px.x, size.y - 1.0), COLOR_AXIS, 1.0)
	# Origin crosshair marker
	draw_line(origin_px + Vector2(-5.0, 0.0), origin_px + Vector2(5.0, 0.0), Color(1.0, 1.0, 1.0, 0.55), 1.0)
	draw_line(origin_px + Vector2(0.0, -5.0), origin_px + Vector2(0.0, 5.0), Color(1.0, 1.0, 1.0, 0.55), 1.0)

	# 4. Per-shot delta vectors (when overlaying two runs)
	if view_mode == ViewMode.OVERLAY and show_delta_vectors and draw_prev and draw_curr:
		var prev_pts: Array[Vector2] = _prev_run["impacts"]
		var curr_pts: Array[Vector2] = _curr_run["impacts"]
		var pair_n: int = mini(prev_pts.size(), curr_pts.size())
		for i: int in range(pair_n):
			var p0: Vector2 = _world_to_px(prev_pts[i], world_mid_x, world_mid_y, screen_center, ppm)
			var p1: Vector2 = _world_to_px(curr_pts[i], world_mid_x, world_mid_y, screen_center, ppm)
			if p0.distance_to(p1) > 1.5:
				draw_line(p0, p1, COLOR_DELTA_VEC, 1.0, true)

	# 5. Draw previous run underneath, latest run on top
	if draw_prev:
		_draw_run_points(_prev_run["impacts"], world_mid_x, world_mid_y, screen_center, ppm, COLOR_PREV, COLOR_PREV_LINE, false)
	if draw_curr:
		_draw_run_points(_curr_run["impacts"], world_mid_x, world_mid_y, screen_center, ppm, COLOR_LATEST, COLOR_LATEST_LINE, true)

	# 6. Scale readout & empty hint
	if _font != null:
		var scale_txt: String = "格距 %.2fm" % grid_step
		draw_string(_font, Vector2(8.0, 14.0), scale_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 10, COLOR_TEXT_MUTED)

		var mode_txt: String = "重叠对比" if view_mode == ViewMode.OVERLAY else ("仅最新" if view_mode == ViewMode.LATEST_ONLY else "仅上次")
		draw_string(_font, Vector2(size.x - 64.0, 14.0), mode_txt, HORIZONTAL_ALIGNMENT_RIGHT, 56.0, 10, COLOR_TEXT_MUTED)

		if !draw_prev and !draw_curr:
			var empty_txt: String = "点击「▶ 开始真实打靶」生成实弹落点图"
			draw_string(_font, Vector2(0.0, size.y * 0.5 + 4.0), empty_txt, HORIZONTAL_ALIGNMENT_CENTER, size.x, 11, COLOR_TEXT_MUTED)


func _draw_run_points(
	impacts: Array[Vector2],
	world_mid_x: float,
	world_mid_y: float,
	screen_center: Vector2,
	ppm: float,
	dot_col: Color,
	line_col: Color,
	is_latest: bool,
) -> void:
	if impacts.is_empty():
		return
	var screen_pts: PackedVector2Array = PackedVector2Array()
	screen_pts.resize(impacts.size())
	for i: int in range(impacts.size()):
		screen_pts[i] = _world_to_px(impacts[i], world_mid_x, world_mid_y, screen_center, ppm)

	if show_trajectory and screen_pts.size() >= 2:
		draw_polyline(screen_pts, line_col, 1.2 if is_latest else 1.0, true)

	for i: int in range(screen_pts.size()):
		var p: Vector2 = screen_pts[i]
		if i == 0:
			# First shot: crisp hollow square
			draw_rect(Rect2(p - Vector2(3.5, 3.5), Vector2(7.0, 7.0)), dot_col, false, 1.3)
		elif i == screen_pts.size() - 1:
			# Last shot: larger ring + filled dot
			draw_circle(p, 3.6 if is_latest else 3.0, dot_col)
			draw_arc(p, 5.5, 0.0, TAU, 16, dot_col, 1.0, true)
		else:
			var r: float = (2.8 if is_latest else 2.4) if ((i + 1) % 5 == 0) else (2.1 if is_latest else 1.8)
			draw_circle(p, r, dot_col)

		# Subtle shot index labels for key milestones on latest run
		if is_latest and _font != null and (i == 0 or (i + 1) % 10 == 0 or i == screen_pts.size() - 1):
			draw_string(_font, p + Vector2(5.0, 3.0), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 9, Color(dot_col.r, dot_col.g, dot_col.b, 0.78))


func _world_to_px(
	world_pt: Vector2,
	world_mid_x: float,
	world_mid_y: float,
	screen_center: Vector2,
	ppm: float,
) -> Vector2:
	return Vector2(
		screen_center.x + (world_pt.x - world_mid_x) * ppm,
		screen_center.y - (world_pt.y - world_mid_y) * ppm,
	)


func _pick_grid_step(span_m: float) -> float:
	var target: float = maxf(span_m / 6.0, 0.05)
	var nice_steps: Array[float] = [0.05, 0.10, 0.20, 0.25, 0.50, 1.0, 2.0, 5.0, 10.0]
	for step: float in nice_steps:
		if step >= target:
			return step
	return 10.0
