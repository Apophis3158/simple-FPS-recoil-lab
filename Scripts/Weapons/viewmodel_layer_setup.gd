class_name ViewmodelLayerSetup
extends Node3D

## Recursively enforces ViewModel rendering invariants (render layer 2, no shadows)
## on all MeshInstance3D descendants, including submeshes imported from .glb scenes.

const VIEWMODEL_LAYER_MASK: int = 2


func _ready() -> void:
	apply_recursive(self)


static func apply_recursive(root: Node) -> void:
	if root == null:
		return
	if root is MeshInstance3D:
		var mesh_instance: MeshInstance3D = root as MeshInstance3D
		mesh_instance.layers = VIEWMODEL_LAYER_MASK
		mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child: Node in root.get_children():
		apply_recursive(child)
