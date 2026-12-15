class_name RecoilCompareCanvas
extends Control

## 2D metric impact canvas supporting 3 layered views on a shared 1:1 meter grid:
##   1. Live Theory Preview layer (dashed translucent curve refreshed while dragging sliders)
##   2. Actual A (Prev) vs B (Latest) overlay with per-shot delta vectors
##   3. Multi-burst (3-burst) Live RNG dispersion envelope + individual translucent bursts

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

const COLOR_PREVIEW: Color = Color(0.68, 0.92, 0.38, 0.84)
const COLOR_PREVIEW_LINE: Color = Color(0.68, 0.92, 0.38, 0.42)
const COLOR_LATEST: Color = Color(0.24, 0.82, 1.0, 0.96)
const COLOR_LATEST_LINE: Color = Color(0.24, 0.82, 1.0, 0.34)
const COLOR_PREV: Color = Color(0.98, 0.60, 0.16, 0.92)
const COLOR_PREV_LINE: Color = Color(0.98, 0.60, 0.16, 0.30)
const COLOR_DELTA_VEC: Color = Color(0.95, 0.32, 0.42, 0.42)
const COLOR_ENVELOPE_FILL: Color = Color(0.72, 0.44, 0.98, 0.11)
const COLOR_ENVELOPE_RING: Color = Color(0.76, 0.52, 1.0, 0.32)

const ENVELOPE_BURST_COLORS: Array[Color] = [
	Color(0.32, 0.84, 1.0, 0.46),
	Color(0.84, 0.48, 1.0, 0.46),
	Color(0.98, 0.74, 0.28, 0.46),
	Color(0.42, 0.94, 0.66, 0.46),
]

var view_mode: ViewMode = ViewMode.OVERLAY
var show_preview: bool = true
var show_trajectory: bool = true
var show_delta_vectors: bool = true

var _preview_run: Dictionary = {}
var _prev_run: Dictionary = {}
var _curr_run: Dictionary = {}
var _font: Font = null


func _init() -> void:
	custom_minimum_size = Vector2(320.0, 300.0)
	clip_contents = true


func set_font(font_res: Font) -> void:
	_font = font_res
	queue_redraw()


func set_preview_run(preview_run: Dictionary) -> void:
	_preview_run = preview_run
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


func set_show_preview(enabled: bool) -> void:
	if show_preview == enabled:
		return
	show_preview = enabled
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
	var draw_preview: bool = show_preview and !_preview_run.is_empty()

	var bounds: Dictionary = _compute_bounds(draw_preview, draw_prev, draw_curr)
	var min_x: float = float(bounds["min_x"])
	var max_x: float = float(bounds["max_x"])
	var min_y: float = float(bounds["min_y"])
	var max_y: float = float(bounds["max_y"])

	var pad_h: float = 14.0
	var pad_v: float = 18.0
	var usable_w: float = maxf(size.x - pad_h * 2.0, 20.0)
	var usable_h: float = maxf(size.y - pad_v * 2.0, 20.0)
	var ppm: float = minf(usable_w / maxf(max_x - min_x, 0.5), usable_h / maxf(max_y - min_y, 0.5))
	var world_mid: Vector2 = Vector2((min_x + max_x) * 0.5, (min_y + max_y) * 0.5)
	var screen_center: Vector2 = Vector2(pad_h + usable_w * 0.5, pad_v + usable_h * 0.5)
	var origin_px: Vector2 = _world_to_px(Vector2.ZERO, world_mid, screen_center, ppm)

	var grid_step: float = _pick_grid_step(maxf(usable_w, usable_h) / ppm)
	_draw_grid_and_axes(min_x, max_x, min_y, max_y, grid_step, world_mid, screen_center, ppm, origin_px)

	# 1. Live Theory Preview layer (underneath actual runs so causal shifts read immediately)
	if draw_preview:
		if bool(_preview_run.get("is_envelope", false)):
			_draw_envelope(_preview_run, world_mid, screen_center, ppm, true)
		else:
			_draw_preview_points(_preview_run["impacts"], world_mid, screen_center, ppm)

	# 2. Per-shot delta vectors between actual Prev & Latest runs
	if view_mode == ViewMode.OVERLAY and show_delta_vectors and draw_prev and draw_curr:
		var prev_pts: Array[Vector2] = _prev_run["impacts"]
		var curr_pts: Array[Vector2] = _curr_run["impacts"]
		var pair_n: int = mini(prev_pts.size(), curr_pts.size())
		for i: int in range(pair_n):
			var p0: Vector2 = _world_to_px(prev_pts[i], world_mid, screen_center, ppm)
			var p1: Vector2 = _world_to_px(curr_pts[i], world_mid, screen_center, ppm)
			if p0.distance_to(p1) > 1.5:
				draw_line(p0, p1, COLOR_DELTA_VEC, 1.0, true)

	# 3. Actual runs (Prev underneath, Latest on top; envelope-aware)
	if draw_prev:
		if bool(_prev_run.get("is_envelope", false)):
			_draw_envelope(_prev_run, world_mid, screen_center, ppm, false)
		else:
			_draw_run_points(_prev_run["impacts"], world_mid, screen_center, ppm, COLOR_PREV, COLOR_PREV_LINE, false)

	if draw_curr:
		if bool(_curr_run.get("is_envelope", false)):
			_draw_envelope(_curr_run, world_mid, screen_center, ppm, false)
		else:
			_draw_run_points(_curr_run["impacts"], world_mid, screen_center, ppm, COLOR_LATEST, COLOR_LATEST_LINE, true)

	# 4. Corner overlays
	if _font != null:
		draw_string(_font, Vector2(8.0, 14.0), RecoilLabL10n.fmt("cmp_canvas_grid", [grid_step]), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 10, COLOR_TEXT_MUTED)
		var mode_txt: String = RecoilLabL10n.t("cmp_view_overlay") if view_mode == ViewMode.OVERLAY else (RecoilLabL10n.t("cmp_view_latest") if view_mode == ViewMode.LATEST_ONLY else RecoilLabL10n.t("cmp_view_prev"))
		draw_string(_font, Vector2(size.x - 74.0, 14.0), mode_txt, HORIZONTAL_ALIGNMENT_RIGHT, 66.0, 10, COLOR_TEXT_MUTED)
		if !draw_prev and !draw_curr and !draw_preview:
			draw_string(_font, Vector2(0.0, size.y * 0.5 + 4.0), RecoilLabL10n.t("cmp_canvas_empty"), HORIZONTAL_ALIGNMENT_CENTER, size.x, 11, COLOR_TEXT_MUTED)


func _compute_bounds(draw_preview: bool, draw_prev: bool, draw_curr: bool) -> Dictionary:
	var sets: Array[Array] = []
	if draw_preview:
		_collect_run_points(_preview_run, sets)
	if draw_prev:
		_collect_run_points(_prev_run, sets)
	if draw_curr:
		_collect_run_points(_curr_run, sets)

	if sets.is_empty():
		return { "min_x": -0.5, "max_x": 0.5, "min_y": -0.3, "max_y": 1.2 }

	var min_x: float = 0.0
	var max_x: float = 0.0
	var min_y: float = 0.0
	var max_y: float = 0.0
	for pts: Array in sets:
		for pt_v: Variant in pts:
			var pt: Vector2 = pt_v as Vector2
			min_x = minf(min_x, pt.x)
			max_x = maxf(max_x, pt.x)
			min_y = minf(min_y, pt.y)
			max_y = maxf(max_y, pt.y)

	var half_x: float = maxf(maxf(absf(min_x), absf(max_x)) * 1.25, 0.35)
	var span_y: float = maxf(max_y - min_y, 0.6)
	return {
		"min_x": -half_x,
		"max_x": half_x,
		"min_y": minf(min_y - span_y * 0.14, -0.18),
		"max_y": maxf(max_y + span_y * 0.16, 0.45),
	}


func _collect_run_points(run: Dictionary, out_sets: Array[Array]) -> void:
	if bool(run.get("is_envelope", false)):
		for b: Variant in (run.get("bursts", []) as Array):
			if b is Dictionary and (b as Dictionary).has("impacts"):
				out_sets.append((b as Dictionary)["impacts"])
	elif run.has("impacts"):
		out_sets.append(run["impacts"])


func _draw_grid_and_axes(
	min_x: float,
	max_x: float,
	min_y: float,
	max_y: float,
	grid_step: float,
	world_mid: Vector2,
	screen_center: Vector2,
	ppm: float,
	origin_px: Vector2,
) -> void:
	var gx: float = floorf((min_x - grid_step) / grid_step) * grid_step
	while gx <= max_x + grid_step + 0.0001:
		var px: float = _world_to_px(Vector2(gx, 0.0), world_mid, screen_center, ppm).x
		if px >= 1.0 and px <= size.x - 1.0:
			draw_line(Vector2(px, 1.0), Vector2(px, size.y - 1.0), COLOR_GRID, 1.0)
		gx += grid_step

	var gy: float = floorf((min_y - grid_step) / grid_step) * grid_step
	while gy <= max_y + grid_step + 0.0001:
		var py: float = _world_to_px(Vector2(0.0, gy), world_mid, screen_center, ppm).y
		if py >= 1.0 and py <= size.y - 1.0:
			draw_line(Vector2(1.0, py), Vector2(size.x - 1.0, py), COLOR_GRID, 1.0)
		gy += grid_step

	for ring_i: int in range(1, 5):
		var r_px: float = float(ring_i) * grid_step * ppm
		if r_px > 4.0 and r_px < maxf(size.x, size.y) * 1.4:
			draw_arc(origin_px, r_px, 0.0, TAU, 48, COLOR_RING, 1.0, true)

	draw_line(Vector2(1.0, origin_px.y), Vector2(size.x - 1.0, origin_px.y), COLOR_AXIS, 1.0)
	draw_line(Vector2(origin_px.x, 1.0), Vector2(origin_px.x, size.y - 1.0), COLOR_AXIS, 1.0)
	draw_line(origin_px + Vector2(-5.0, 0.0), origin_px + Vector2(5.0, 0.0), Color(1.0, 1.0, 1.0, 0.55), 1.0)
	draw_line(origin_px + Vector2(0.0, -5.0), origin_px + Vector2(0.0, 5.0), Color(1.0, 1.0, 1.0, 0.55), 1.0)


func _draw_preview_points(impacts: Array[Vector2], world_mid: Vector2, screen_center: Vector2, ppm: float) -> void:
	if impacts.is_empty():
		return
	var pts: PackedVector2Array = PackedVector2Array()
	pts.resize(impacts.size())
	for i: int in range(impacts.size()):
		pts[i] = _world_to_px(impacts[i], world_mid, screen_center, ppm)

	if show_trajectory and pts.size() >= 2:
		for i: int in range(pts.size() - 1):
			draw_dashed_line(pts[i], pts[i + 1], COLOR_PREVIEW_LINE, 1.2, 4.0, true, true)

	for i: int in range(pts.size()):
		var p: Vector2 = pts[i]
		draw_arc(p, 2.8 if i == pts.size() - 1 else 2.1, 0.0, TAU, 12, COLOR_PREVIEW, 1.1, true)


func _draw_envelope(run: Dictionary, world_mid: Vector2, screen_center: Vector2, ppm: float, is_preview: bool) -> void:
	var mean_path: Array[Vector2] = run.get("mean_path", [])
	var spreads: Array[float] = run.get("per_shot_spread_m", [])
	var bursts: Array = run.get("bursts", [])

	# 1. Per-shot dispersion circles forming the visual dispersion envelope
	var fill_col: Color = Color(COLOR_PREVIEW.r, COLOR_PREVIEW.g, COLOR_PREVIEW.b, 0.09) if is_preview else COLOR_ENVELOPE_FILL
	var ring_col: Color = Color(COLOR_PREVIEW.r, COLOR_PREVIEW.g, COLOR_PREVIEW.b, 0.28) if is_preview else COLOR_ENVELOPE_RING
	for i: int in range(mini(mean_path.size(), spreads.size())):
		var r_px: float = spreads[i] * ppm
		if r_px > 1.5:
			var center_px: Vector2 = _world_to_px(mean_path[i], world_mid, screen_center, ppm)
			draw_circle(center_px, r_px, fill_col)
			draw_arc(center_px, r_px, 0.0, TAU, 18, ring_col, 0.9, true)

	# 2. Individual burst trajectories with distinct translucent colors
	for b_idx: int in range(bursts.size()):
		var b_dict: Dictionary = bursts[b_idx] as Dictionary
		var b_pts: Array[Vector2] = b_dict.get("impacts", [])
		var col: Color = ENVELOPE_BURST_COLORS[b_idx % ENVELOPE_BURST_COLORS.size()]
		if is_preview:
			col.a *= 0.65
		var line_col: Color = Color(col.r, col.g, col.b, col.a * 0.55)
		_draw_run_points(b_pts, world_mid, screen_center, ppm, col, line_col, false)

	# 3. Mean trajectory line on top
	if !mean_path.is_empty():
		var mean_col: Color = COLOR_PREVIEW if is_preview else COLOR_LATEST
		var mean_line: Color = COLOR_PREVIEW_LINE if is_preview else COLOR_LATEST_LINE
		_draw_run_points(mean_path, world_mid, screen_center, ppm, mean_col, mean_line, !is_preview)


func _draw_run_points(
	impacts: Array[Vector2],
	world_mid: Vector2,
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
		screen_pts[i] = _world_to_px(impacts[i], world_mid, screen_center, ppm)

	if show_trajectory and screen_pts.size() >= 2:
		draw_polyline(screen_pts, line_col, 1.2 if is_latest else 1.0, true)

	for i: int in range(screen_pts.size()):
		var p: Vector2 = screen_pts[i]
		if i == 0:
			draw_rect(Rect2(p - Vector2(3.5, 3.5), Vector2(7.0, 7.0)), dot_col, false, 1.3)
		elif i == screen_pts.size() - 1:
			draw_circle(p, 3.6 if is_latest else 3.0, dot_col)
			draw_arc(p, 5.5, 0.0, TAU, 16, dot_col, 1.0, true)
		else:
			var r: float = (2.8 if is_latest else 2.4) if ((i + 1) % 5 == 0) else (2.1 if is_latest else 1.8)
			draw_circle(p, r, dot_col)

		if is_latest and _font != null and (i == 0 or (i + 1) % 10 == 0 or i == screen_pts.size() - 1):
			draw_string(_font, p + Vector2(5.0, 3.0), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 9, Color(dot_col.r, dot_col.g, dot_col.b, 0.78))


func _world_to_px(world_pt: Vector2, world_mid: Vector2, screen_center: Vector2, ppm: float) -> Vector2:
	return Vector2(
		screen_center.x + (world_pt.x - world_mid.x) * ppm,
		screen_center.y - (world_pt.y - world_mid.y) * ppm,
	)


func _pick_grid_step(span_m: float) -> float:
	var target: float = maxf(span_m / 6.0, 0.05)
	var nice_steps: Array[float] = [0.05, 0.10, 0.20, 0.25, 0.50, 1.0, 2.0, 5.0, 10.0]
	for step: float in nice_steps:
		if step >= target:
			return step
	return 10.0
