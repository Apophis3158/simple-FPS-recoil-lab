extends SceneTree

## Integration check for FIXED_PATTERN ballistics decoupling on the REAL scene rig.
##   Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://Tests/recoil_ballistics_integration.gd
## Exit code 0 == both checks passed.

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var main_scene: String = String(ProjectSettings.get_setting("application/run/main_scene"))
	var packed: PackedScene = ResourceLoader.load(main_scene)
	if packed == null:
		print("[FAIL] main scene not loadable: %s" % main_scene)
		quit(1)
		return
	var inst: Node = packed.instantiate()
	root.add_child(inst)
	await create_timer(1.5).timeout

	var shoot_manager: ShootManager = inst.find_child("ShootManager", true, false) as ShootManager
	var weapon_manager: WeaponManager = inst.find_child("WeaponManager", true, false) as WeaponManager
	if shoot_manager == null or weapon_manager == null or shoot_manager.current_weapon == null:
		print("[FAIL] weapon rig not ready")
		quit(1)
		return

	var profile: GunplayProfile = weapon_manager.get_active_gunplay_profile()
	var failures: int = 0

	# Decoupled ON: the idle-sway phase advances between samples, but the ballistics
	# ray must stay identical because IdleSway / GunBob are neutralized in the chain.
	profile.pattern_ballistics_decoupled = true
	var r1: Dictionary = shoot_manager.get_aim_ray()
	var d1: Vector3 = r1["direction"]
	await process_frame
	await process_frame
	await process_frame
	var r2: Dictionary = shoot_manager.get_aim_ray()
	var d2: Vector3 = r2["direction"]
	if d1.distance_to(d2) > 0.0005:
		failures += 1
		print("[FAIL] decoupled ballistics ray drifted with idle sway (%.6f)" % d1.distance_to(d2))
	else:
		print("[OK]   decoupled ballistics ray stable across sway frames")

	# Decoupled OFF: visual sway steers the ray again (legacy TRUE_OPTIC_MUZZLE physics).
	profile.pattern_ballistics_decoupled = false
	var r3: Dictionary = shoot_manager.get_aim_ray()
	var d3: Vector3 = r3["direction"]
	await process_frame
	await process_frame
	await process_frame
	var r4: Dictionary = shoot_manager.get_aim_ray()
	var d4: Vector3 = r4["direction"]
	if d3.distance_to(d4) <= 0.0000001:
		failures += 1
		print("[FAIL] coupled ray did not react to visual sway")
	else:
		print("[OK]   coupled ray follows visual sway (%.6f)" % d3.distance_to(d4))

	profile.pattern_ballistics_decoupled = true
	print("BALLISTICS INTEGRATION: %s (failures=%d)" % ["PASS" if failures == 0 else "FAIL", failures])
	root.remove_child(inst)
	inst.free()
	quit(0 if failures == 0 else 1)
