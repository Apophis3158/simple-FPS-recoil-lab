class_name RangeManager
extends Node3D

## Controls active range modules in the shooting range scene.
## Defaults to the clean bullseye target range (ComparisonTargets ON, ShootingRange
## dummy targets and optional arena props OFF with physics/collision fully disabled).

enum RangeMode {
	BULLSEYE_CLEAN,
	DUMMY_RANGE,
	COMBINED,
}

signal range_config_changed

@export var default_bullseye_enabled: bool = true
@export var default_dummies_enabled: bool = false
@export var default_props_enabled: bool = false

@export var bullseye_path: NodePath = NodePath("../ComparisonTargets")
@export var dummy_range_path: NodePath = NodePath("../ShootingRange")
@export var props_paths: Array[NodePath] = [
	NodePath("../AmmoRefills"),
	NodePath("../HitableBoxes"),
]

var bullseye_enabled: bool = true
var dummies_enabled: bool = false
var props_enabled: bool = false

var _bullseye_group: Node3D = null
var _dummy_range: Node3D = null
var _props_groups: Array[Node3D] = []

const BULLSEYE_BOARD_SCENE: PackedScene = preload("res://Scenes/Range/bullseye_target_board.tscn")
var _live_test_board: BullseyeTargetBoard = null
var _live_test_active: bool = false
var _saved_bullseye_before_test: bool = true
var _saved_dummies_before_test: bool = false


func _enter_tree() -> void:
	add_to_group(&"range_manager")


func _ready() -> void:
	_bullseye_group = get_node_or_null(bullseye_path) as Node3D
	_dummy_range = get_node_or_null(dummy_range_path) as Node3D
	_props_groups.clear()
	for p in props_paths:
		var node: Node3D = get_node_or_null(p) as Node3D
		if node != null:
			_props_groups.append(node)

	bullseye_enabled = default_bullseye_enabled
	dummies_enabled = default_dummies_enabled
	props_enabled = default_props_enabled
	_apply_all(false)


func set_range_mode(mode: RangeMode) -> void:
	if _live_test_active:
		_cleanup_live_test_board()
	var next_bullseye: bool = mode != RangeMode.DUMMY_RANGE
	var next_dummies: bool = mode != RangeMode.BULLSEYE_CLEAN
	if bullseye_enabled == next_bullseye and dummies_enabled == next_dummies:
		_apply_all(false)
		range_config_changed.emit()
		return
	var cleared_any: bool = (bullseye_enabled and !next_bullseye) or (dummies_enabled and !next_dummies)
	bullseye_enabled = next_bullseye
	dummies_enabled = next_dummies
	_apply_all(cleared_any)
	range_config_changed.emit()


func get_range_mode() -> RangeMode:
	if bullseye_enabled and !dummies_enabled:
		return RangeMode.BULLSEYE_CLEAN
	if !bullseye_enabled and dummies_enabled:
		return RangeMode.DUMMY_RANGE
	return RangeMode.COMBINED


func set_bullseye_enabled(enabled: bool) -> void:
	if _live_test_active:
		_cleanup_live_test_board()
	if bullseye_enabled == enabled:
		_set_subtree_active(_bullseye_group, bullseye_enabled)
		range_config_changed.emit()
		return
	var turning_off: bool = !enabled
	bullseye_enabled = enabled
	_set_subtree_active(_bullseye_group, bullseye_enabled)
	if turning_off:
		_clear_decals()
	range_config_changed.emit()


func set_dummies_enabled(enabled: bool) -> void:
	if _live_test_active:
		_cleanup_live_test_board()
	if dummies_enabled == enabled:
		_set_subtree_active(_dummy_range, dummies_enabled)
		range_config_changed.emit()
		return
	var turning_off: bool = !enabled
	dummies_enabled = enabled
	_set_subtree_active(_dummy_range, dummies_enabled)
	if turning_off:
		_clear_decals()
	range_config_changed.emit()


func set_props_enabled(enabled: bool) -> void:
	if props_enabled == enabled:
		return
	var turning_off: bool = !enabled
	props_enabled = enabled
	for grp in _props_groups:
		_set_subtree_active(grp, props_enabled)
	if turning_off:
		_clear_decals()
	range_config_changed.emit()


func reset_fallen_dummies() -> void:
	if !dummies_enabled or _dummy_range == null:
		return
	if _dummy_range is ShootingRangeTargetManager:
		(_dummy_range as ShootingRangeTargetManager).restart_shoot_range()


func get_range_mode_short_label() -> String:
	if _live_test_active:
		return RecoilLabL10n.pick("Live Test Board", "定点测试靶")
	if bullseye_enabled and !dummies_enabled:
		return RecoilLabL10n.t("range_bullseye")
	if !bullseye_enabled and dummies_enabled:
		return RecoilLabL10n.t("range_dummy")
	if bullseye_enabled and dummies_enabled:
		return RecoilLabL10n.t("range_combined")
	return RecoilLabL10n.pick("Empty Range", "空靶场")


func is_live_test_target_active() -> bool:
	return _live_test_active


## Places a single large bullseye target board perpendicular to aim_forward at exact distance_m
## from aim_origin, temporarily hiding regular target groups so no obstacle blocks the shot lane.
func prepare_live_test_target(aim_origin: Vector3, aim_forward: Vector3, distance_m: float) -> BullseyeTargetBoard:
	if !_live_test_active:
		_saved_bullseye_before_test = bullseye_enabled
		_saved_dummies_before_test = dummies_enabled
		_live_test_active = true
		_set_subtree_active(_bullseye_group, false)
		_set_subtree_active(_dummy_range, false)

	var dist: float = clampf(distance_m, 4.0, 54.0)
	var board_side: float = clampf(maxf(5.0, dist * 0.48), 5.0, 16.0)
	var thickness: float = 0.14
	var stand_h: float = 0.10
	var header: String = "LIVE TEST · %.0fm" % dist

	var need_rebuild: bool = _live_test_board == null or !is_instance_valid(_live_test_board) or !is_equal_approx(_live_test_board.board_size.x, board_side) or _live_test_board.header_text != header
	if need_rebuild:
		if _live_test_board != null and is_instance_valid(_live_test_board):
			_live_test_board.queue_free()
			_live_test_board = null
		var board: BullseyeTargetBoard = BULLSEYE_BOARD_SCENE.instantiate() as BullseyeTargetBoard
		board.name = "LiveTestTargetBoard"
		board.board_size = Vector2(board_side, board_side)
		board.board_thickness = thickness
		board.stand_height = stand_h
		board.header_text = header
		board.accent_color = Color(0.14, 0.36, 0.56, 1.0)
		add_child(board)
		_live_test_board = board

	var fwd: Vector3 = aim_forward.normalized()
	var target_center: Vector3 = aim_origin + fwd * dist
	var face_offset_z: float = thickness * 0.5 + 0.003
	var center_y_local: float = stand_h + board_side * 0.5

	# Orient board so its +Z TargetFace directly faces back toward aim_origin (-fwd).
	var z_axis: Vector3 = -fwd
	var x_axis: Vector3 = Vector3.UP.cross(z_axis).normalized()
	if x_axis.length_squared() < 0.0001:
		x_axis = Vector3.RIGHT
	var y_axis: Vector3 = z_axis.cross(x_axis).normalized()
	var board_basis: Basis = Basis(x_axis, y_axis, z_axis)
	var board_origin: Vector3 = target_center - z_axis * face_offset_z - y_axis * center_y_local
	_live_test_board.global_transform = Transform3D(board_basis, board_origin)
	_set_subtree_active(_live_test_board, true)
	range_config_changed.emit()
	return _live_test_board


func exit_live_test_target(clear_decals_flag: bool = true) -> void:
	if !_live_test_active:
		return
	_cleanup_live_test_board()
	bullseye_enabled = _saved_bullseye_before_test
	dummies_enabled = _saved_dummies_before_test
	_apply_all(clear_decals_flag)
	range_config_changed.emit()


func _cleanup_live_test_board() -> void:
	_live_test_active = false
	if _live_test_board != null and is_instance_valid(_live_test_board):
		_set_subtree_active(_live_test_board, false)
		_live_test_board.queue_free()
		_live_test_board = null


func _apply_all(clear_decals: bool) -> void:
	_set_subtree_active(_bullseye_group, bullseye_enabled)
	_set_subtree_active(_dummy_range, dummies_enabled)
	for grp in _props_groups:
		_set_subtree_active(grp, props_enabled)
	if clear_decals:
		_clear_decals()


func _set_subtree_active(root_node: Node3D, active: bool) -> void:
	if root_node == null:
		return
	root_node.visible = active
	root_node.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
	_toggle_physics_recursive(root_node, active)


func _toggle_physics_recursive(node: Node, active: bool) -> void:
	if node is CollisionObject3D:
		var col_obj: CollisionObject3D = node as CollisionObject3D
		if !active:
			if !col_obj.has_meta(&"_rm_orig_layer"):
				col_obj.set_meta(&"_rm_orig_layer", col_obj.collision_layer)
				col_obj.set_meta(&"_rm_orig_mask", col_obj.collision_mask)
			col_obj.collision_layer = 0
			col_obj.collision_mask = 0
			if col_obj is RigidBody3D:
				(col_obj as RigidBody3D).freeze = true
		else:
			if col_obj.has_meta(&"_rm_orig_layer"):
				col_obj.collision_layer = int(col_obj.get_meta(&"_rm_orig_layer"))
				col_obj.collision_mask = int(col_obj.get_meta(&"_rm_orig_mask"))
			if col_obj is RigidBody3D:
				(col_obj as RigidBody3D).freeze = false
	elif node is CSGShape3D:
		var csg: CSGShape3D = node as CSGShape3D
		if !active:
			if !csg.has_meta(&"_rm_orig_csg_col"):
				csg.set_meta(&"_rm_orig_csg_col", csg.use_collision)
			csg.use_collision = false
		else:
			if csg.has_meta(&"_rm_orig_csg_col"):
				csg.use_collision = bool(csg.get_meta(&"_rm_orig_csg_col"))

	for child in node.get_children():
		_toggle_physics_recursive(child, active)


func _clear_decals() -> void:
	if !is_inside_tree():
		return
	var root_scene: Node = get_parent()
	if root_scene == null:
		return
	var wm: WeaponManager = root_scene.find_child("WeaponManager", true, false) as WeaponManager
	if wm != null:
		wm.clear_all_decals()
