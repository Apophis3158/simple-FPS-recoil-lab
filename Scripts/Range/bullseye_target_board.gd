class_name BullseyeTargetBoard
extends StaticBody3D

## Large high-contrast white concentric bullseye target board for recoil & grouping comparison.
## Generates a crisp procedural concentric target texture on a luminous white backing.

@export var board_size: Vector2 = Vector2(3.4, 3.4)
@export var board_thickness: float = 0.14
@export var stand_height: float = 0.65
@export var header_text: String = "A · 15m"
@export var accent_color: Color = Color(0.18, 0.22, 0.28, 1.0)

static var _cached_bullseye_tex: ImageTexture = null
var _built: bool = false


func _ready() -> void:
	_build_board()


func _build_board() -> void:
	if _built:
		return
	_built = true

	collision_layer = 1
	collision_mask = 0

	var center_y: float = stand_height + board_size.y * 0.5

	# Hitbox matching the board face
	var col_shape: CollisionShape3D = CollisionShape3D.new()
	col_shape.name = "BoardCollision"
	var box_shape: BoxShape3D = BoxShape3D.new()
	box_shape.size = Vector3(board_size.x, board_size.y, board_thickness)
	col_shape.shape = box_shape
	col_shape.position = Vector3(0.0, center_y, 0.0)
	add_child(col_shape)

	# White concentric target face (QuadMesh facing +Z for exact [0,1] UV mapping)
	var tex: ImageTexture = _get_bullseye_texture()
	var face_mat: StandardMaterial3D = StandardMaterial3D.new()
	face_mat.albedo_texture = tex
	face_mat.roughness = 0.85
	face_mat.emission_enabled = true
	face_mat.emission_texture = tex
	face_mat.emission_energy_multiplier = 0.38

	var face_mesh: QuadMesh = QuadMesh.new()
	face_mesh.size = board_size

	var face_mi: MeshInstance3D = MeshInstance3D.new()
	face_mi.name = "TargetFace"
	face_mi.mesh = face_mesh
	face_mi.material_override = face_mat
	face_mi.position = Vector3(0.0, center_y, board_thickness * 0.5 + 0.003)
	face_mi.layers = 1
	add_child(face_mi)

	# Solid backing board & frame
	var frame_mat: StandardMaterial3D = StandardMaterial3D.new()
	frame_mat.albedo_color = accent_color
	frame_mat.roughness = 0.7

	var back_box: BoxMesh = BoxMesh.new()
	back_box.size = Vector3(board_size.x + 0.14, board_size.y + 0.14, board_thickness)
	var back_mi: MeshInstance3D = MeshInstance3D.new()
	back_mi.name = "BoardBacking"
	back_mi.mesh = back_box
	back_mi.material_override = frame_mat
	back_mi.position = Vector3(0.0, center_y, 0.0)
	back_mi.layers = 1
	add_child(back_mi)

	# Support legs down to floor (y = 0)
	var post_h: float = stand_height + 0.15
	var post_box: BoxMesh = BoxMesh.new()
	post_box.size = Vector3(0.16, post_h, 0.16)
	var post_offset_x: float = board_size.x * 0.34

	for side in [-1.0, 1.0]:
		var post_mi: MeshInstance3D = MeshInstance3D.new()
		post_mi.name = "PostLeft" if side < 0.0 else "PostRight"
		post_mi.mesh = post_box
		post_mi.material_override = frame_mat
		post_mi.position = Vector3(side * post_offset_x, post_h * 0.5, -0.02)
		post_mi.layers = 1
		add_child(post_mi)

	# Header label above the board
	var label_3d: Label3D = Label3D.new()
	label_3d.name = "HeaderLabel"
	label_3d.text = header_text
	label_3d.font_size = 76
	label_3d.outline_size = 12
	label_3d.modulate = Color(0.98, 0.98, 1.0, 1.0)
	label_3d.outline_modulate = Color(0.08, 0.09, 0.12, 1.0)
	label_3d.pixel_size = 0.0055
	label_3d.position = Vector3(0.0, stand_height + board_size.y + 0.34, board_thickness * 0.5 + 0.02)
	label_3d.layers = 1
	add_child(label_3d)


static func _get_bullseye_texture() -> ImageTexture:
	if _cached_bullseye_tex != null:
		return _cached_bullseye_tex

	var size: int = 1024
	var img: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	var inv_size: float = 1.0 / float(size)

	var bg_col: Color = Color(0.97, 0.98, 0.99, 1.0)
	var grid_col: Color = Color(0.86, 0.88, 0.91, 1.0)
	var line_col: Color = Color(0.14, 0.16, 0.20, 1.0)
	var cross_col: Color = Color(0.38, 0.42, 0.48, 1.0)

	var ring_radii: Array[float] = [0.44, 0.35, 0.26, 0.17, 0.085]
	var ring_half_w: float = 0.0038
	var pixel_aa: float = 1.5 * inv_size

	for y in range(size):
		var v: float = (float(y) + 0.5) * inv_size
		var dy: float = v - 0.5
		for x in range(size):
			var u: float = (float(x) + 0.5) * inv_size
			var dx: float = u - 0.5
			var r: float = sqrt(dx * dx + dy * dy)

			var col: Color = bg_col

			# Subtle 10x10 measurement grid
			var gx: float = absf(fmod(u * 10.0 + 0.5, 1.0) - 0.5)
			var gy: float = absf(fmod(v * 10.0 + 0.5, 1.0) - 0.5)
			if gx < 0.012 or gy < 0.012:
				col = grid_col

			# Center crosshairs
			if (absf(dx) < 0.0018 or absf(dy) < 0.0018) and r < 0.46:
				col = cross_col

			# Concentric rings
			for ring_r in ring_radii:
				var d: float = absf(r - ring_r)
				if d < ring_half_w + pixel_aa:
					var w: float = 1.0 - smoothstep(ring_half_w - pixel_aa, ring_half_w + pixel_aa, d)
					col = col.lerp(line_col, w)

			# Small crisp bullseye dot
			if r < 0.022 + pixel_aa:
				var bw: float = 1.0 - smoothstep(0.022 - pixel_aa, 0.022 + pixel_aa, r)
				col = col.lerp(line_col, bw)

			# Outer frame border
			if u < 0.016 or u > 0.984 or v < 0.016 or v > 0.984:
				col = line_col

			img.set_pixel(x, y, col)

	_cached_bullseye_tex = ImageTexture.create_from_image(img)
	return _cached_bullseye_tex
