extends SceneTree

## Headless integration test for MW3 JAK Headhunter Carbine + 3 mandatory attachments:
## - JAK Glassless Optic (glassless cyan parallax reticle)
## - Paracord Grip
## - Quartermaster Suppressor
## Run with:
##   godot --headless --path . --script res://Tests/mw3_weapon_integration.gd
## Exit code 0 == all checks passed.

var _failures: int = 0


func _init() -> void:
	_run.call_deferred()


func _check(label: String, ok: bool) -> void:
	if ok:
		print("[OK]   %s" % label)
	else:
		print("[FAIL] %s" % label)
		_failures += 1


func _run() -> void:
	var main_scene: String = String(ProjectSettings.get_setting("application/run/main_scene"))
	var packed: PackedScene = ResourceLoader.load(main_scene) as PackedScene
	if packed == null:
		print("[FAIL] main scene not loadable: %s" % main_scene)
		quit(1)
		return

	var inst: Node = packed.instantiate()
	root.add_child(inst)
	await create_timer(1.2).timeout

	var weapon_mgr: WeaponManager = inst.find_child("WeaponManager", true, false) as WeaponManager
	var shoot_mgr: ShootManager = inst.find_child("ShootManager", true, false) as ShootManager
	var lab_hud: RecoilLabHUD = inst.find_child("GunplayTuningHUD", true, false) as RecoilLabHUD

	_check("WeaponManager & ShootManager ready", weapon_mgr != null and shoot_mgr != null and weapon_mgr.current_weapon != null)
	if weapon_mgr == null or shoot_mgr == null or weapon_mgr.current_weapon == null:
		root.remove_child(inst)
		inst.free()
		quit(1)
		return

	# 1. Default equipped weapon is JAK Headhunter (weapon_id == 6)
	var jak_slot: WeaponSlot = weapon_mgr.current_weapon
	var jak_res: WeaponResource = jak_slot.resources
	_check(
		"Default equipped weapon is JAK Headhunter (id=6)",
		jak_res != null and jak_res.weapon_id == 6 and jak_res.weapon_name == "JAK Headhunter",
	)
	_check(
		"Only JAK Headhunter (id=6) and AssaultRifle (id=2) are bound in weapon_stack",
		weapon_mgr.weapon_stack.size() == 2 and weapon_mgr.weapon_stack.has(6) and weapon_mgr.weapon_stack.has(2) and weapon_mgr.weapon_list.has(2),
	)

	# 2. Modular hierarchy, identity model root, and exact attachment mount transforms
	var model_root: Node3D = jak_slot.get_node_or_null("JakHeadhunterModel") as Node3D
	var gun_body: Node3D = model_root.get_node_or_null("GunBody") as Node3D if model_root != null else null
	var top_mount: Node3D = model_root.get_node_or_null("TopRailMount") as Node3D if model_root != null else null
	var grip_mount: Node3D = model_root.get_node_or_null("UnderbarrelMount") as Node3D if model_root != null else null
	var muzzle_mount: Node3D = model_root.get_node_or_null("MuzzleMount") as Node3D if model_root != null else null

	var optic_node: Node3D = top_mount.get_node_or_null("JakGlasslessOptic") as Node3D if top_mount != null else null
	var grip_node: Node3D = grip_mount.get_node_or_null("ParacordGrip") as Node3D if grip_mount != null else null
	var supp_node: Node3D = muzzle_mount.get_node_or_null("QuartermasterSuppressor") as Node3D if muzzle_mount != null else null

	_check(
		"JakHeadhunter slot scale == ONE and JakHeadhunterModel == IDENTITY",
		jak_slot.scale.is_equal_approx(Vector3.ONE) and model_root != null and model_root.transform.is_equal_approx(Transform3D.IDENTITY),
	)
	_check(
		"All 4 modular sub-assets present (GunBody, Optic, ParacordGrip, QuartermasterSuppressor)",
		gun_body != null and optic_node != null and grip_node != null and supp_node != null,
	)
	_check(
		"TopRailMount == (0, 0.036, 0.020)",
		top_mount != null and top_mount.position.is_equal_approx(Vector3(0.0, 0.036, 0.020)) and top_mount.rotation.is_equal_approx(Vector3.ZERO),
	)
	_check(
		"UnderbarrelMount == (0, -0.024, -0.235)",
		grip_mount != null and grip_mount.position.is_equal_approx(Vector3(0.0, -0.024, -0.235)) and grip_mount.rotation.is_equal_approx(Vector3.ZERO),
	)
	_check(
		"MuzzleMount == (0, 0, -0.405)",
		muzzle_mount != null and muzzle_mount.position.is_equal_approx(Vector3(0.0, 0.0, -0.405)) and muzzle_mount.rotation.is_equal_approx(Vector3.ZERO),
	)
	_check(
		"AttackPoint & MuzzleFlashSpawner == (0, 0, -0.580), rot == ZERO",
		jak_slot.attack_point != null
		and jak_slot.muzzle_flash_spawner != null
		and jak_slot.attack_point.position.is_equal_approx(Vector3(0.0, 0.0, -0.580))
		and jak_slot.muzzle_flash_spawner.position.is_equal_approx(Vector3(0.0, 0.0, -0.580))
		and jak_slot.attack_point.rotation.is_equal_approx(Vector3.ZERO),
	)

	# 3. Every MeshInstance3D descendant has layers == 2 and cast_shadow == 0
	var mesh_stats: Dictionary = { "total": 0, "bad_layer": 0, "bad_shadow": 0 }
	_audit_meshes(jak_slot, mesh_stats)
	_check(
		"All %d MeshInstance3D nodes have layers==2 & cast_shadow==0" % int(mesh_stats["total"]),
		int(mesh_stats["total"]) >= 20 and int(mesh_stats["bad_layer"]) == 0 and int(mesh_stats["bad_shadow"]) == 0,
	)

	# 4. ADS aligns SightAimPoint to (0, 0, -0.105) in camera space
	var ads_pos: Vector3 = weapon_mgr.get_ads_target_position(jak_slot)
	var static_chain: Transform3D = ShootManager.compose_static_chain(
		jak_slot.sight_aim_point,
		weapon_mgr.weapon_base,
		[weapon_mgr.idle_sway_node, weapon_mgr.gun_bob_node, weapon_mgr.gun_kick_node],
	)
	var lens_in_cam: Vector3 = ads_pos + static_chain.origin
	_check(
		"ADS aligns SightAimPoint to (0, 0, -0.105) in camera space",
		jak_slot.sight_aim_point != null
		and is_equal_approx(jak_res.ads_eye_distance, 0.105)
		and lens_in_cam.is_equal_approx(Vector3(0.0, 0.0, -0.105)),
	)

	# 5. JAK Glassless Optic shader params (truly glassless + cyan dot)
	var lens_mesh: MeshInstance3D = optic_node.get_node_or_null("LensMesh") as MeshInstance3D if optic_node != null else null
	var lens_mat: ShaderMaterial = lens_mesh.material_override as ShaderMaterial if lens_mesh != null else null
	var shader_ok: bool = false
	if lens_mat != null:
		var glass_tint: Color = lens_mat.get_shader_parameter("glass_tint")
		var edge_vig: float = float(lens_mat.get_shader_parameter("edge_vignette"))
		var reticle_col: Color = lens_mat.get_shader_parameter("reticle_color")
		var show_ring: bool = bool(lens_mat.get_shader_parameter("show_outer_ring"))
		var energy: float = float(lens_mat.get_shader_parameter("emission_energy"))
		var pdist: float = float(lens_mat.get_shader_parameter("parallax_distance"))
		shader_ok = (
			is_zero_approx(glass_tint.a)
			and is_zero_approx(edge_vig)
			and !show_ring
			and reticle_col.b > 0.8
			and reticle_col.g > 0.5
			and reticle_col.r < 0.3
			and energy >= 6.0
			and is_equal_approx(pdist, 100.0)
		)
	_check("JAK Glassless Optic shader is glassless (alpha=0, vignette=0) with cyan reticle", shader_ok)

	# 6. Firing & recoil update (close default-open workbench so manual firing is allowed)
	if lab_hud != null:
		lab_hud.set_panel_open(false)
	var shot_before: int = weapon_mgr.get_current_shot_index()
	shoot_mgr.shoot()
	await process_frame
	var shot_after: int = weapon_mgr.get_current_shot_index()
	var view_kicked: bool = weapon_mgr.camera_recoil_holder.recoil_target.length() > 0.0001
	var gun_kicked: bool = weapon_mgr.gun_kick_node.pos_spring.value.length() > 0.0001 or weapon_mgr.gun_kick_node.rot_spring.value.length() > 0.0001
	_check("Firing JAK Headhunter advances recoil pattern & drives View/Gun Kick", shot_after == shot_before + 1 and view_kicked and gun_kicked)
	await create_timer(0.25).timeout

	# 7. Runtime weapon switching between JAK Headhunter (6) and AssaultRifle (2)
	var ar_slot: WeaponSlot = weapon_mgr.weapon_list.get(2) as WeaponSlot
	var switched_to_ar: bool = weapon_mgr.select_weapon_by_id(2)
	await create_timer(0.55).timeout
	var on_ar_ok: bool = (
		switched_to_ar
		and weapon_mgr.current_weapon != null
		and weapon_mgr.current_weapon.resources.weapon_id == 2
		and ar_slot != null and ar_slot.visible
		and !jak_slot.visible
		and weapon_mgr.can_change_weapons
	)
	_check("Runtime switch JAK Headhunter (6) -> AssaultRifle (2)", on_ar_ok)

	var switched_back: bool = weapon_mgr.select_weapon_by_id(6)
	await create_timer(0.55).timeout
	var back_on_jak_ok: bool = (
		switched_back
		and weapon_mgr.current_weapon != null
		and weapon_mgr.current_weapon.resources.weapon_id == 6
		and jak_slot.visible
		and ar_slot != null and !ar_slot.visible
		and weapon_mgr.can_change_weapons
	)
	_check("Runtime switch AssaultRifle (2) -> JAK Headhunter (6)", back_on_jak_ok)

	# 8. RecoilLabHUD weapon switcher row exists & uses clean 5-tab layout
	var switcher_row: Node = lab_hud.find_child("WeaponSwitcherRow", true, false) if lab_hud != null else null
	var tabs: TabContainer = _find_tab_container(lab_hud) if lab_hud != null else null
	_check(
		"RecoilLabHUD has WeaponSwitcherRow & 5 English tabs (Outer / Values / Physics / Optics / Settings)",
		switcher_row != null and tabs != null and tabs.get_tab_count() == 5
		and tabs.get_tab_title(0) == "Outer"
		and tabs.get_tab_title(1) == "Values"
		and tabs.get_tab_title(2) == "Physics"
		and tabs.get_tab_title(3) == "Optics"
		and tabs.get_tab_title(4) == "Settings",
	)

	print("MW3 WEAPON INTEGRATION: %s (failures=%d)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	root.remove_child(inst)
	inst.free()
	quit(0 if _failures == 0 else 1)


func _audit_meshes(node: Node, stats: Dictionary) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		stats["total"] = int(stats["total"]) + 1
		if mi.layers != 2:
			stats["bad_layer"] = int(stats["bad_layer"]) + 1
			print("[WARN] Mesh %s has layers=%d (expected 2)" % [mi.get_path(), mi.layers])
		if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			stats["bad_shadow"] = int(stats["bad_shadow"]) + 1
			print("[WARN] Mesh %s has cast_shadow=%d (expected 0)" % [mi.get_path(), mi.cast_shadow])
	for child: Node in node.get_children():
		_audit_meshes(child, stats)


func _find_tab_container(node: Node) -> TabContainer:
	if node is TabContainer:
		return node as TabContainer
	for child: Node in node.get_children():
		var found: TabContainer = _find_tab_container(child)
		if found != null:
			return found
	return null
