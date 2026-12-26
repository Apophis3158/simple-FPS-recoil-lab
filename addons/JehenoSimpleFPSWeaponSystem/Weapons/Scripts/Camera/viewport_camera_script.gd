extends Camera3D

class_name ViewportCamera

@onready var cam: Camera3D = %Camera


func _ready() -> void:
	#runs after the camera / weapon manager / animation manager, so the viewmodel is rendered with the final camera values
	process_priority = 100
	_configure_subviewport()
	sync_from_main_camera()


func _process(_delta: float) -> void:
	sync_subviewport_resolution()
	sync_from_main_camera()


func _configure_subviewport() -> void:
	var sv: SubViewport = get_viewport() as SubViewport
	if sv == null:
		return
	var svc: SubViewportContainer = sv.get_parent() as SubViewportContainer
	if svc != null:
		svc.stretch = false
		svc.grow_horizontal = Control.GROW_DIRECTION_END
		svc.grow_vertical = Control.GROW_DIRECTION_END
		svc.pivot_offset = Vector2.ZERO
	sv.msaa_3d = Viewport.MSAA_4X
	sv.anisotropic_filtering_level = Viewport.ANISOTROPY_16X
	if is_inside_tree() and get_tree().root != null:
		if !get_tree().root.size_changed.is_connected(sync_subviewport_resolution):
			get_tree().root.size_changed.connect(sync_subviewport_resolution)
	sync_subviewport_resolution()


func sync_subviewport_resolution() -> void:
	var sv: SubViewport = get_viewport() as SubViewport
	var root_win: Window = get_tree().root if is_inside_tree() else null
	if sv == null or root_win == null:
		return
	var svc: SubViewportContainer = sv.get_parent() as SubViewportContainer
	var target_size: Vector2i = root_win.size
	if target_size.x > 0 and target_size.y > 0:
		if sv.size != target_size:
			sv.size = target_size
		if svc != null:
			var vis_size: Vector2 = root_win.get_visible_rect().size
			var target_scale: Vector2 = Vector2(vis_size.x / float(target_size.x), vis_size.y / float(target_size.y))
			if !svc.scale.is_equal_approx(target_scale):
				svc.scale = target_scale
			if !svc.position.is_zero_approx():
				svc.position = Vector2.ZERO


func sync_from_main_camera() -> void:
	if cam == null:
		return
	global_transform = cam.global_transform
	fov = cam.fov
	h_offset = cam.h_offset
	v_offset = cam.v_offset
