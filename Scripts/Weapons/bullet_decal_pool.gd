class_name BulletDecalPool
extends Node3D

## High-capacity persistent bullet-hole renderer backed by a single MultiMeshInstance3D.
## Supports 800+ concurrent decals with per-shot color tinting (for preset comparison)
## and instant ring-buffer clearing without hitting Godot's 512 clustered Decal limit.

@export var max_decals: int = 800
@export var default_decal_radius: float = 0.055

var _mesh_instance: MultiMeshInstance3D = null
var _multi_mesh: MultiMesh = null
var _write_index: int = 0
var _active_count: int = 0

static var _cached_impact_texture: ImageTexture = null


func _ready() -> void:
	_ensure_initialized()


func _ensure_initialized() -> void:
	if _multi_mesh != null:
		return

	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = _get_impact_texture()
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = mat

	_multi_mesh = MultiMesh.new()
	_multi_mesh.transform_format = MultiMesh.TRANSFORM_3D
	_multi_mesh.use_colors = true
	_multi_mesh.mesh = quad
	_multi_mesh.instance_count = max_decals
	_multi_mesh.visible_instance_count = 0

	_mesh_instance = MultiMeshInstance3D.new()
	_mesh_instance.name = "DecalMultiMesh"
	_mesh_instance.multimesh = _multi_mesh
	_mesh_instance.layers = 1
	_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh_instance.extra_cull_margin = 200.0
	add_child(_mesh_instance)


static func _get_impact_texture() -> ImageTexture:
	if _cached_impact_texture != null:
		return _cached_impact_texture

	var size: int = 128
	var img: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half: float = float(size) * 0.5

	for y in range(size):
		for x in range(size):
			var nx: float = (float(x) + 0.5 - half) / half
			var ny: float = (float(y) + 0.5 - half) / half
			var r: float = sqrt(nx * nx + ny * ny)
			var col: Color = Color(0.0, 0.0, 0.0, 0.0)

			if r < 0.30:
				# Crisp dark pinhole center
				col = Color(0.07, 0.07, 0.09, 1.0)
			elif r < 0.78:
				# Bright white halo so vertex color tints vividly on white target boards
				var blend: float = smoothstep(0.28, 0.36, r)
				var base_rgb: float = lerpf(0.08, 1.0, blend)
				col = Color(base_rgb, base_rgb, base_rgb, 0.96)
			elif r < 0.94:
				# Thin dark outer rim so even yellow holes pop against pure white
				var edge_alpha: float = 1.0 - smoothstep(0.84, 0.94, r)
				col = Color(0.10, 0.10, 0.12, edge_alpha * 0.92)

			img.set_pixel(x, y, col)

	_cached_impact_texture = ImageTexture.create_from_image(img)
	return _cached_impact_texture


func add_bullet_hole(world_pos: Vector3, world_normal: Vector3, tint: Color, radius: float = -1.0) -> void:
	_ensure_initialized()

	var n: Vector3 = world_normal.normalized()
	if n.length_squared() < 0.5:
		n = Vector3.UP

	var up_ref: Vector3 = Vector3.UP if absf(n.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
	var x_axis: Vector3 = up_ref.cross(n).normalized()
	var y_axis: Vector3 = n.cross(x_axis).normalized()

	var r: float = radius if radius > 0.0 else default_decal_radius
	var diameter: float = r * 2.0
	var decal_basis: Basis = Basis(x_axis * diameter, y_axis * diameter, n)

	# Tiny progressive normal offset prevents z-fighting when hits overlap on the same spot
	var normal_offset: float = 0.004 + float(_write_index % 64) * 0.00012
	var decal_pos: Vector3 = world_pos + n * normal_offset

	_multi_mesh.set_instance_transform(_write_index, Transform3D(decal_basis, decal_pos))
	_multi_mesh.set_instance_color(_write_index, tint)

	_write_index = (_write_index + 1) % max_decals
	_active_count = mini(_active_count + 1, max_decals)
	_multi_mesh.visible_instance_count = _active_count


func clear_all() -> void:
	_ensure_initialized()
	_write_index = 0
	_active_count = 0
	_multi_mesh.visible_instance_count = 0


func get_active_count() -> int:
	return _active_count


func get_capacity() -> int:
	return max_decals
