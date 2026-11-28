extends Node3D

class_name AnimationManager

## Keeps the active WeaponSlot anchored at WeaponContainer's origin (WeaponBase owns hip/ADS
## interpolation, and IdleSwayNode/GunBobNode/GunKickNode own all procedural motion) and plays
## baked equip/unequip/reload keyframe animations when requested.

var current_weapon: WeaponSlot

@onready var anim_player: AnimationPlayer = %AnimationPlayer


func _ready() -> void:
	process_priority = 55


func get_current_weapon(current_weapon_ref: WeaponSlot) -> void:
	current_weapon = current_weapon_ref


func _process(_delta: float) -> void:
	if current_weapon != null and current_weapon.model != null and current_weapon.resources != null:
		current_weapon.model.position = Vector3.ZERO
		current_weapon.model.rotation = current_weapon.resources.pos_val[1]


## --- Hard-coded animations
func play_animation(anim_name: String, anim_speed: float, has_to_restart_anim: bool) -> void:
	if current_weapon != null and current_weapon.resources != null and anim_player != null:
		if has_to_restart_anim and anim_player.current_animation == anim_name:
			anim_player.seek(0, true)
		anim_player.play("%s" % anim_name, -1, anim_speed)
