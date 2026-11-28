extends Camera3D

class_name ViewportCamera

@onready var cam: Camera3D = %Camera


func _ready() -> void:
	#runs after the camera / weapon manager / animation manager, so the viewmodel is rendered with the final camera values
	process_priority = 100
	sync_from_main_camera()


func _process(_delta: float) -> void:
	sync_from_main_camera()


func sync_from_main_camera() -> void:
	if cam == null:
		return
	global_transform = cam.global_transform
	fov = cam.fov
	h_offset = cam.h_offset
	v_offset = cam.v_offset
