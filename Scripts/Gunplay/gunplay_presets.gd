class_name GunplayPresets
extends RefCounted

## Built-in gunplay comparison presets and decal tint palette for Stage 3 live tuning.

const CUSTOM_DECAL_COLOR: Color = Color(0.90, 0.66, 0.02, 1.0)


static func get_presets() -> Array[Dictionary]:
	return [
		{
			"id": 0,
			"name": "1. 激光无后坐（基准）",
			"short_name": "1. 激光无后坐",
			"color_name": "红",
			"decal_color": Color(0.92, 0.14, 0.14, 1.0),
			"values": {
				"fire_rate_rpm": 750.0,
				"ads_speed": 15.0,
				"view_pitch_deg": 0.10,
				"view_pitch_random_deg": 0.03,
				"view_yaw_bias_deg": 0.0,
				"view_yaw_random_deg": 0.05,
				"view_roll_deg": 0.05,
				"view_stiffness": 220.0,
				"view_damping": 26.0,
				"view_recovery_speed": 14.0,
				"view_recovery_ratio": 1.0,
				"view_ads_multiplier": 0.65,
				"gun_kickback_z": 0.008,
				"gun_pitch_deg": 0.35,
				"gun_yaw_random_deg": 0.12,
				"gun_roll_random_deg": 0.25,
				"gun_pos_stiffness": 380.0,
				"gun_pos_damping": 34.0,
				"gun_rot_stiffness": 360.0,
				"gun_rot_damping": 32.0,
				"gun_ads_multiplier": 0.70,
				"idle_sway_scale": 0.25,
				"idle_frequency": 0.90,
				"gun_bob_scale": 0.45,
			},
		},
		{
			"id": 1,
			"name": "2. COD MW2019 均衡步枪",
			"short_name": "2. MW2019 均衡",
			"color_name": "蓝",
			"decal_color": Color(0.12, 0.44, 0.96, 1.0),
			"values": {
				"fire_rate_rpm": 720.0,
				"ads_speed": 12.5,
				"view_pitch_deg": 1.35,
				"view_pitch_random_deg": 0.20,
				"view_yaw_bias_deg": 0.16,
				"view_yaw_random_deg": 0.45,
				"view_roll_deg": 0.45,
				"view_stiffness": 190.0,
				"view_damping": 22.0,
				"view_recovery_speed": 8.5,
				"view_recovery_ratio": 0.82,
				"view_ads_multiplier": 0.72,
				"gun_kickback_z": 0.028,
				"gun_pitch_deg": 2.0,
				"gun_yaw_random_deg": 0.75,
				"gun_roll_random_deg": 1.8,
				"gun_pos_stiffness": 290.0,
				"gun_pos_damping": 22.0,
				"gun_rot_stiffness": 260.0,
				"gun_rot_damping": 20.0,
				"gun_ads_multiplier": 0.85,
				"idle_sway_scale": 1.0,
				"idle_frequency": 1.15,
				"gun_bob_scale": 1.0,
			},
		},
		{
			"id": 2,
			"name": "3. COD MWII 强视觉抖动",
			"short_name": "3. MWII 强视觉",
			"color_name": "绿",
			"decal_color": Color(0.08, 0.74, 0.26, 1.0),
			"values": {
				"fire_rate_rpm": 780.0,
				"ads_speed": 11.0,
				"view_pitch_deg": 1.05,
				"view_pitch_random_deg": 0.22,
				"view_yaw_bias_deg": 0.08,
				"view_yaw_random_deg": 0.50,
				"view_roll_deg": 0.95,
				"view_stiffness": 185.0,
				"view_damping": 19.0,
				"view_recovery_speed": 9.0,
				"view_recovery_ratio": 0.85,
				"view_ads_multiplier": 0.75,
				"gun_kickback_z": 0.052,
				"gun_pitch_deg": 3.8,
				"gun_yaw_random_deg": 1.85,
				"gun_roll_random_deg": 4.6,
				"gun_pos_stiffness": 230.0,
				"gun_pos_damping": 14.5,
				"gun_rot_stiffness": 195.0,
				"gun_rot_damping": 12.5,
				"gun_ads_multiplier": 0.95,
				"idle_sway_scale": 1.25,
				"idle_frequency": 1.25,
				"gun_bob_scale": 1.25,
			},
		},
		{
			"id": 3,
			"name": "4. 重型高后坐步枪",
			"short_name": "4. 重型高后坐",
			"color_name": "紫",
			"decal_color": Color(0.58, 0.18, 0.92, 1.0),
			"values": {
				"fire_rate_rpm": 540.0,
				"ads_speed": 8.5,
				"view_pitch_deg": 2.65,
				"view_pitch_random_deg": 0.40,
				"view_yaw_bias_deg": 0.35,
				"view_yaw_random_deg": 0.95,
				"view_roll_deg": 0.90,
				"view_stiffness": 150.0,
				"view_damping": 18.0,
				"view_recovery_speed": 5.5,
				"view_recovery_ratio": 0.62,
				"view_ads_multiplier": 0.80,
				"gun_kickback_z": 0.048,
				"gun_pitch_deg": 3.2,
				"gun_yaw_random_deg": 1.10,
				"gun_roll_random_deg": 2.8,
				"gun_pos_stiffness": 190.0,
				"gun_pos_damping": 16.0,
				"gun_rot_stiffness": 175.0,
				"gun_rot_damping": 15.0,
				"gun_ads_multiplier": 0.90,
				"idle_sway_scale": 1.45,
				"idle_frequency": 1.0,
				"gun_bob_scale": 1.35,
			},
		},
	]


static func apply_preset(index: int, profile: GunplayProfile, weapon_res: WeaponResource = null) -> Dictionary:
	var presets: Array[Dictionary] = get_presets()
	var clamped_idx: int = clampi(index, 0, presets.size() - 1)
	var preset: Dictionary = presets[clamped_idx]
	if profile != null:
		profile.view_kick_enabled = true
		profile.view_recovery_enabled = true
		profile.gun_kick_enabled = true
		profile.idle_sway_enabled = true
		profile.gun_bob_enabled = true
		profile.strafe_tilt_enabled = true
		profile.look_sway_enabled = true
		profile.apply_dict(preset["values"])
		if weapon_res != null:
			weapon_res.ads_speed = profile.ads_speed
	return preset
