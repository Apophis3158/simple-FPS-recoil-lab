class_name GunplayPresets
extends RefCounted

## 4 modern FPS recoil presets and decal tint palette for live A/B comparison.
## Applying a preset updates recoil & gunplay feel parameters ONLY, resets the 6 outer
## multipliers back to 1.0 (100%), and never overwrites `lab_rng_mode` or `lab_seed`.

const CUSTOM_DECAL_COLOR: Color = Color(0.90, 0.66, 0.02, 1.0)


static func get_presets() -> Array[Dictionary]:
	return [
		{
			"id": 0,
			"name": RecoilLabL10n.pick("1. Balanced Baseline", "1. 均衡基准"),
			"short_name": RecoilLabL10n.pick("1. Balanced", "1. 均衡"),
			"color_name": RecoilLabL10n.pick("Blue", "蓝"),
			"decal_color": Color(0.12, 0.44, 0.96, 1.0),
			"values": {
				"fire_rate_rpm": 720.0,
				"ads_speed": 12.5,
				"irm_shots": 4,
				"irm_view_mult": 1.0,
				"irm_gun_mult": 1.0,
				"srm_start_shot": 8,
				"srm_view_mult": 1.0,
				"srm_gun_mult": 1.0,
				"view_pitch_deg": 1.25,
				"view_pitch_random_deg": 0.18,
				"view_yaw_bias_deg": 0.14,
				"view_yaw_random_deg": 0.40,
				"view_roll_deg": 0.45,
				"view_stiffness": 190.0,
				"view_damping": 22.0,
				"view_recovery_delay": 0.08,
				"view_recovery_speed": 8.5,
				"view_recovery_ratio": 1.0,
				"view_ads_multiplier": 0.72,
				"gun_kick_pitch_deg": 1.10,
				"gun_kick_yaw_deg": 0.75,
				"gun_centering_delay": 0.04,
				"gun_centering_speed": 11.0,
				"gun_max_pitch_deg": 7.5,
				"gun_max_yaw_deg": 5.5,
				"gun_rot_stiffness": 245.0,
				"gun_rot_damping": 18.5,
				"gun_ads_multiplier": 0.85,
				"firing_aim_stability": 0.82,
				"firing_aim_max_dev_deg": 0.85,
				"visual_recoil_scale": 1.0,
				"gun_kickback_z": 0.030,
				"gun_roll_random_deg": 2.0,
				"gun_pos_stiffness": 280.0,
				"gun_pos_damping": 21.0,
				"idle_sway_scale": 1.0,
				"idle_frequency": 1.15,
				"idle_jitter_amplitude_deg": 0.08,
				"idle_jitter_frequency": 5.5,
				"gun_bob_scale": 1.0,
			},
		},
		{
			"id": 1,
			"name": RecoilLabL10n.pick("2. Heavy Visual + Gun Kick", "2. 强视觉+强枪跳"),
			"short_name": RecoilLabL10n.pick("2. Heavy Kick", "2. 强枪跳"),
			"color_name": RecoilLabL10n.pick("Green", "绿"),
			"decal_color": Color(0.08, 0.74, 0.26, 1.0),
			"values": {
				"fire_rate_rpm": 760.0,
				"ads_speed": 11.0,
				"irm_shots": 4,
				"irm_view_mult": 1.05,
				"irm_gun_mult": 1.20,
				"srm_start_shot": 8,
				"srm_view_mult": 1.0,
				"srm_gun_mult": 1.10,
				"view_pitch_deg": 1.15,
				"view_pitch_random_deg": 0.22,
				"view_yaw_bias_deg": 0.10,
				"view_yaw_random_deg": 0.48,
				"view_roll_deg": 0.90,
				"view_stiffness": 185.0,
				"view_damping": 19.0,
				"view_recovery_delay": 0.08,
				"view_recovery_speed": 8.5,
				"view_recovery_ratio": 1.0,
				"view_ads_multiplier": 0.75,
				"gun_kick_pitch_deg": 2.60,
				"gun_kick_yaw_deg": 1.85,
				"gun_centering_delay": 0.06,
				"gun_centering_speed": 6.5,
				"gun_max_pitch_deg": 11.0,
				"gun_max_yaw_deg": 8.5,
				"gun_rot_stiffness": 195.0,
				"gun_rot_damping": 13.0,
				"gun_ads_multiplier": 0.95,
				"firing_aim_stability": 0.70,
				"firing_aim_max_dev_deg": 0.85,
				"visual_recoil_scale": 1.80,
				"gun_kickback_z": 0.042,
				"gun_roll_random_deg": 3.6,
				"gun_pos_stiffness": 235.0,
				"gun_pos_damping": 15.0,
				"idle_sway_scale": 1.20,
				"idle_frequency": 1.20,
				"idle_jitter_amplitude_deg": 0.10,
				"idle_jitter_frequency": 5.5,
				"gun_bob_scale": 1.20,
			},
		},
		{
			"id": 2,
			"name": RecoilLabL10n.pick("3. High Stability", "3. 激光稳枪"),
			"short_name": RecoilLabL10n.pick("3. Laser", "3. 激光稳"),
			"color_name": RecoilLabL10n.pick("Cyan", "青"),
			"decal_color": Color(0.04, 0.76, 0.84, 1.0),
			"values": {
				"fire_rate_rpm": 750.0,
				"ads_speed": 14.5,
				"irm_shots": 4,
				"irm_view_mult": 0.90,
				"irm_gun_mult": 0.90,
				"srm_start_shot": 8,
				"srm_view_mult": 0.95,
				"srm_gun_mult": 0.95,
				"view_pitch_deg": 0.85,
				"view_pitch_random_deg": 0.08,
				"view_yaw_bias_deg": 0.06,
				"view_yaw_random_deg": 0.20,
				"view_roll_deg": 0.25,
				"view_stiffness": 220.0,
				"view_damping": 25.0,
				"view_recovery_delay": 0.06,
				"view_recovery_speed": 11.0,
				"view_recovery_ratio": 1.0,
				"view_ads_multiplier": 0.65,
				"gun_kick_pitch_deg": 0.55,
				"gun_kick_yaw_deg": 0.30,
				"gun_centering_delay": 0.03,
				"gun_centering_speed": 16.0,
				"gun_max_pitch_deg": 5.0,
				"gun_max_yaw_deg": 3.5,
				"gun_rot_stiffness": 290.0,
				"gun_rot_damping": 23.0,
				"gun_ads_multiplier": 0.75,
				"firing_aim_stability": 0.96,
				"firing_aim_max_dev_deg": 0.85,
				"visual_recoil_scale": 0.60,
				"gun_kickback_z": 0.024,
				"gun_roll_random_deg": 1.2,
				"gun_pos_stiffness": 310.0,
				"gun_pos_damping": 25.0,
				"idle_sway_scale": 0.25,
				"idle_frequency": 1.00,
				"idle_jitter_amplitude_deg": 0.03,
				"idle_jitter_frequency": 5.0,
				"gun_bob_scale": 0.70,
			},
		},
		{
			"id": 3,
			"name": RecoilLabL10n.pick("4. High Horizontal Bounce", "4. 高水平横跳"),
			"short_name": RecoilLabL10n.pick("4. Horiz Bounce", "4. 高横跳"),
			"color_name": RecoilLabL10n.pick("Purple", "紫"),
			"decal_color": Color(0.58, 0.18, 0.92, 1.0),
			"values": {
				"fire_rate_rpm": 680.0,
				"ads_speed": 10.5,
				"irm_shots": 4,
				"irm_view_mult": 1.15,
				"irm_gun_mult": 1.15,
				"srm_start_shot": 8,
				"srm_view_mult": 1.15,
				"srm_gun_mult": 1.20,
				"view_pitch_deg": 1.45,
				"view_pitch_random_deg": 0.30,
				"view_yaw_bias_deg": 0.28,
				"view_yaw_random_deg": 1.15,
				"view_roll_deg": 0.75,
				"view_stiffness": 170.0,
				"view_damping": 18.5,
				"view_recovery_delay": 0.09,
				"view_recovery_speed": 7.0,
				"view_recovery_ratio": 1.0,
				"view_ads_multiplier": 0.78,
				"gun_kick_pitch_deg": 1.45,
				"gun_kick_yaw_deg": 1.95,
				"gun_centering_delay": 0.05,
				"gun_centering_speed": 8.0,
				"gun_max_pitch_deg": 8.5,
				"gun_max_yaw_deg": 9.0,
				"gun_rot_stiffness": 205.0,
				"gun_rot_damping": 15.0,
				"gun_ads_multiplier": 0.92,
				"firing_aim_stability": 0.45,
				"firing_aim_max_dev_deg": 0.85,
				"visual_recoil_scale": 1.25,
				"gun_kickback_z": 0.036,
				"gun_roll_random_deg": 2.8,
				"gun_pos_stiffness": 250.0,
				"gun_pos_damping": 19.0,
				"idle_sway_scale": 1.35,
				"idle_frequency": 1.25,
				"idle_jitter_amplitude_deg": 0.14,
				"idle_jitter_frequency": 6.0,
				"gun_bob_scale": 1.20,
			},
		},
	]


static func get_preset(index: int) -> Dictionary:
	var presets: Array[Dictionary] = get_presets()
	var clamped_idx: int = clampi(index, 0, presets.size() - 1)
	return presets[clamped_idx]


static func get_preset_value(index: int, prop: String, fallback: float = 0.0) -> float:
	var preset: Dictionary = get_preset(index)
	var vals: Dictionary = preset.get("values", {})
	if vals.has(prop):
		return float(vals[prop])
	return fallback


static func matches_preset(index: int, profile: GunplayProfile) -> bool:
	if profile == null or !profile.has_default_outer_multipliers():
		return false
	var preset: Dictionary = get_preset(index)
	var vals: Dictionary = preset.get("values", {})
	for key_v: Variant in vals.keys():
		var prop_name: StringName = StringName(key_v)
		if !(prop_name in profile):
			continue
		var cur_v: float = float(profile.get(prop_name))
		var ref_v: float = float(vals[key_v])
		if absf(cur_v - ref_v) > 0.001:
			return false
	return true


static func apply_preset(index: int, profile: GunplayProfile, weapon_res: WeaponResource = null) -> Dictionary:
	var preset: Dictionary = get_preset(index)
	if profile != null:
		var preserved_rng_mode: GunplayProfile.LabRngMode = profile.lab_rng_mode
		var preserved_seed: int = profile.lab_seed
		profile.view_kick_enabled = true
		profile.view_recovery_enabled = true
		profile.gun_kick_enabled = true
		profile.idle_sway_enabled = true
		profile.gun_bob_enabled = true
		profile.strafe_tilt_enabled = true
		profile.look_sway_enabled = true
		profile.apply_dict(preset["values"])
		profile.reset_outer_multipliers()
		profile.lab_rng_mode = preserved_rng_mode
		profile.lab_seed = preserved_seed
		if weapon_res != null:
			weapon_res.ads_speed = profile.ads_speed
	return preset
