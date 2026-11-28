extends Node3D

class_name RedDotOptic

## Simple procedural red-dot / holographic sight (built from primitive meshes).
## Designed in real-world meters: -Z = forward (optic axis), +Y = up, +X = right.

@onready var sight_aim_point: Marker3D = %SightAimPoint
@onready var lens_mesh: MeshInstance3D = %LensMesh

var _lens_material: ShaderMaterial = null


func _ready() -> void:
	# Duplicate so each optic instance can be tweaked independently.
	var source_material: ShaderMaterial = lens_mesh.material_override as ShaderMaterial
	if source_material != null:
		_lens_material = source_material.duplicate() as ShaderMaterial
		lens_mesh.material_override = _lens_material


func get_aim_point_node() -> Marker3D:
	return sight_aim_point


func set_reticle_color(color: Color) -> void:
	if _lens_material != null:
		_lens_material.set_shader_parameter("reticle_color", color)


func set_emission_energy(energy: float) -> void:
	if _lens_material != null:
		_lens_material.set_shader_parameter("emission_energy", energy)


func set_parallax_distance(distance: float) -> void:
	if _lens_material != null:
		_lens_material.set_shader_parameter("parallax_distance", distance)
