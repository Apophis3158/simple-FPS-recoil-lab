extends Node

class_name WeaponSlot

@export var resources: WeaponResource
@export var model: Node3D
@export var attack_point: Marker3D
@export var muzzle_flash_spawner: Marker3D
@export var sight_aim_point: Marker3D #optional: center of the optic lens, used to align the sight with the screen center in ADS
