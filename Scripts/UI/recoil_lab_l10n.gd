class_name RecoilLabL10n
extends RefCounted

## Lightweight bilingual localization table for the FPS Recoil Lab UI.
## Defaults to English ("en") and supports live switching to Simplified Chinese ("zh").

static var _lang: String = "en"

const STRINGS: Dictionary = {
	# Tabs
	"tab_outer": ["Outer", "外围调校"],
	"tab_values": ["Values", "后坐力值"],
	"tab_physics": ["Physics", "物理阶段"],
	"tab_optics": ["Optics", "瞄具开镜"],
	"tab_settings": ["Settings", "靶场设置"],
	# Topbar & badge
	"weapon": ["Weapon", "武器"],
	"reset": ["Reset", "重置"],
	"reset_tip": ["Restore active preset, reset all 6 outer multipliers to 100%, and clear Solo / Mute (keeps optics & range)", "恢复当前基准预设、将 6 维外围倍率归回 100% 并清除 Solo / Mute（不动瞄具与靶场）"],
	"preset_tip_fmt": ["%s (%s decals)", "%s (%s弹孔)"],
	"preset_short_0": ["Balanced", "均衡"],
	"preset_short_1": ["Kick", "强枪跳"],
	"preset_short_2": ["Laser", "激光稳"],
	"preset_short_3": ["Bounce", "高横跳"],
	"rng_mode_det": ["Mode: Seeded", "模式: 确定性种子"],
	"rng_mode_live": ["Mode: Live RNG", "模式: Live RNG"],
	"rng_badge_det": ["Seeded", "确定性种子"],
	"rng_badge_live": ["Live RNG", "Live RNG"],
	"seed_live": ["Live RNG", "真随机"],
	"no_weapon": ["No Weapon", "无武器"],
	"badge_live_line2": ["Preset: %s · Returns to 2D overlay when done", "预设: %s · 打完自动返回 2D 落点叠图"],
	"badge_hotkeys": ["[Tab] Workbench  [C] Clear", "[Tab] 实验台  [C] 清孔"],
	"custom_preset": ["Custom", "自定义"],
	# Core panel (Tab 1)
	"outer_hint": ["Outer Multipliers (100% base · Right-click / ↺ reset)", "外围倍率 (100% 基准 · 右键/点↺复原)"],
	"reset_all_100": ["All 100%", "全归100%"],
	"reset_all_100_tip": ["Reset all 6 outer multipliers to 100% and clear Solo / Mute (keeps base recoil values)", "将 6 维外围倍率全部复原至 100% 并清除 Solo / Mute（保留底层后坐力实际值）"],
	"slider_reset_100_tip": ["Right-click slider to reset to 100%", "右键滑块快速复原为 100%"],
	"btn_reset_100_tip": ["Reset this outer multiplier to 100%", "复原该维外围倍率为 100%"],
	"visual_zero_ballistics": ["%.0f%% (0 impact)", "%.0f%% (0弹道)"],
	"btn_link_on": ["Link", "绑定"],
	"btn_link_off": ["Split", "独立"],
	"btn_link_tip": ["Toggle linked vs independent vertical/horizontal tuning", "切换垂直/水平绑定或独立调整"],
	"sub_vertical": ["Vertical", "垂直"],
	"sub_horizontal": ["Horizontal", "水平"],
	"dim_viewkick_title": ["Viewkick", "镜头后坐力 (Viewkick)"],
	"dim_viewkick_short": ["Viewkick", "镜头后坐"],
	"dim_viewkick_tip": ["Moves camera and point of aim. Link to scale together, or Split to tune Vertical and Horizontal independently.", "移动镜头与瞄准点。绑定时整体缩放，点击「独立」可分开调垂直与水平"],
	"dim_gunkick_title": ["Gunkick", "枪身跳动 (Gunkick)"],
	"dim_gunkick_short": ["Gunkick", "枪跳"],
	"dim_gunkick_tip": ["Moves gun off center within screen (changes ADS point of aim, ignored in hipfire). Link or Split V/H.", "枪身相对屏幕中心偏离（ADS 影响弹道，腰射忽略）。支持绑定或独立调整垂直/水平"],
	"dim_fas_title": ["Firing Aim Stability", "开火瞄准稳定性"],
	"dim_fas_short": ["FAS", "稳定性"],
	"dim_fas_tip": ["Scales random aim drift while firing (0% = zero random drift, 100% = base stability)", "外围缩放开火不稳定偏离（0% = 零随机偏离，100% = 枪械基础稳定性）"],
	"dim_idle_sway_title": ["Idle Sway", "待机晃动 (Idle Sway)"],
	"dim_idle_sway_short": ["Sway", "待机晃动"],
	"dim_idle_sway_tip": ["Figure-eight sway always active even while firing (LShift steadies)", "8 字呼吸晃动与高频 Idle Jitter（开火持续生效，LShift 屏息压制）"],
	"dim_bob_title": ["Viewbob / Gunbob", "移动晃动 (Viewbob/Gunbob)"],
	"dim_bob_short": ["Bob", "移动晃动"],
	"dim_bob_tip": ["Bouncing of camera and gun while walking; active while firing and affects point of aim", "行走时的镜头与枪身晃动，开火期间持续生效并影响瞄准点"],
	"dim_visual_title": ["Visual Recoil", "纯视觉后坐力 (Visual)"],
	"dim_visual_short": ["Visual", "纯视觉"],
	"dim_visual_tip": ["Animation only (Z kickback and roll); strictly 0 ballistic impact control group", "仅驱动 Z 轴后撞与 Roll 滚转动画，严格 0 弹道影响对照组"],
	# Values panel (Tab 2)
	"sec_base_recoil": ["Base Viewkick & Gunkick", "基础 Viewkick 与 Gunkick 值"],
	"sec_stability_rpm": ["Stability, Sway, Bob, Visual Base & RPM", "稳定性、晃动、移动晃动、视觉基础与射速"],
	"val_view_pitch_deg": ["Viewkick Vertical", "Viewkick 垂直"],
	"val_view_pitch_random_deg": ["Variance (Vertical)", "垂直随机波动"],
	"val_view_yaw_random_deg": ["Bounce (Horizontal)", "水平横跳 (Bounce)"],
	"val_view_yaw_bias_deg": ["Bias (Horizontal)", "水平偏置 (Bias)"],
	"val_gun_kick_pitch_deg": ["Gunkick Vertical", "Gunkick 垂直"],
	"val_gun_kick_yaw_deg": ["Gunkick Horizontal", "Gunkick 水平"],
	"val_firing_aim_stability": ["Firing Aim Stability", "开火基础稳定性"],
	"val_firing_aim_max_dev_deg": ["Max Drift Angle", "最大不稳偏离角"],
	"val_idle_sway_scale": ["Idle Sway Base", "待机晃动基础"],
	"val_idle_jitter_amplitude_deg": ["Idle Jitter Amp", "高频 Idle Jitter"],
	"val_view_bob_scale": ["Viewbob Scale", "Viewbob 倍率"],
	"val_gun_bob_scale": ["Gunbob Scale", "Gunbob 倍率"],
	"val_visual_recoil_scale": ["Visual Base Scale", "纯视觉基础倍率"],
	"val_fire_rate_rpm": ["Fire Rate (RPM)", "射速 (RPM)"],
	"tip_reset_preset": ["Right-click or click ↺ to reset to active preset baseline", "右键或点 ↺ 复原至当前基准预设值"],
	# Physics panel (Tab 3)
	"sec_irm_srm": ["Burst Multipliers (sym.gg IRM / SRM)", "连射阶段倍率 (sym.gg IRM / SRM)"],
	"sec_centering": ["Centering Speed", "回正速率 (Centering Speed)"],
	"sec_springs": ["Spring-Damper Stiffness & Damping", "弹簧刚度与阻尼 (Spring-Damper)"],
	"phy_irm_shots": ["IRM Shot Count", "IRM 前 N 发"],
	"phy_irm_shots_fmt": ["%.0f rds", "%.0f 发"],
	"phy_irm_view_mult": ["IRM View Mult", "IRM 镜头倍率"],
	"phy_irm_gun_mult": ["IRM Gun Mult", "IRM 枪跳倍率"],
	"phy_srm_start_shot": ["SRM Start Shot", "SRM 起始发数"],
	"phy_srm_start_shot_fmt": ["Shot %.0f", "第 %.0f 发"],
	"phy_srm_view_mult": ["SRM View Mult", "SRM 镜头倍率"],
	"phy_srm_gun_mult": ["SRM Gun Mult", "SRM 枪跳倍率"],
	"phy_view_recovery_delay": ["View Recov Delay", "镜头回正延迟"],
	"phy_view_recovery_speed": ["View Recov Speed", "镜头回正速度"],
	"phy_view_recovery_ratio": ["View Recov Ratio", "镜头自动回正比"],
	"phy_recoil_comp": ["Anti-Overshoot (Manual Pull Cancels Recovery)", "压枪抵消自动回正 (防停火下沉)"],
	"phy_gun_centering_delay": ["Gun Center Delay", "枪跳回正延迟"],
	"phy_gun_centering_speed": ["Gun Center Speed", "枪跳回正速度"],
	"phy_view_stiffness": ["View Stiffness", "镜头弹簧刚度"],
	"phy_view_damping": ["View Damping", "镜头弹簧阻尼"],
	"phy_gun_rot_stiffness": ["Gun Rot Stiff", "枪跳弹簧刚度"],
	"phy_gun_rot_damping": ["Gun Rot Damp", "枪跳弹簧阻尼"],
	"phy_gun_pos_stiffness": ["Kickback Stiff", "视觉后撞刚度"],
	"phy_gun_pos_damping": ["Kickback Damp", "视觉后撞阻尼"],
	# Optics panel (Tab 4)
	"sec_optics": ["Optics & ADS Feel", "瞄具光学与开镜手感"],
	"reset_weapon_optics": ["Reset Optics", "复原武器瞄具"],
	"reset_weapon_optics_tip": ["Restore factory eye relief, ADS zoom, and ADS sensitivity for the equipped weapon", "将当前武器的瞳距、缩放倍率与开镜灵敏度恢复至出厂值"],
	"opt_eye_dist": ["Eye Relief (m)", "开镜瞳距 (m)"],
	"opt_eye_dist_tip": ["Right-click or click ↺ to restore factory eye relief", "右键或点 ↺ 复原至当前武器出厂瞳距"],
	"opt_zoom": ["ADS Zoom", "开镜缩放倍率"],
	"opt_zoom_tip": ["Right-click or click ↺ to restore factory ADS zoom", "右键或点 ↺ 复原至当前武器出厂缩放"],
	"opt_speed": ["ADS Speed", "开镜速度"],
	"opt_speed_tip": ["Right-click or click ↺ to reset to active preset ADS speed", "右键或点 ↺ 复原至当前基准预设开镜速度"],
	"opt_sens": ["ADS Sensitivity", "开镜灵敏度比"],
	"opt_sens_tip": ["Right-click or click ↺ to restore factory ADS sensitivity", "右键或点 ↺ 复原至当前武器出厂开镜灵敏度比"],
	"opt_ads_toggle": ["Right-click Toggle ADS", "右键切换开镜 (ADS Toggle)"],
	"opt_note": ["Top Reset restores recoil presets only and keeps weapon eye relief and zoom settings.", "顶部「重置」仅恢复后坐力预设，不会覆盖武器瞳距与缩放设定。"],
	# Settings / Range panel (Tab 5)
	"sec_language": ["Language / 语言", "语言 / Language"],
	"sec_range_mode": ["Range Mode", "靶场场景模式"],
	"range_bullseye": ["Bullseye", "简洁标靶"],
	"range_dummy": ["Dummies", "假人靶场"],
	"range_combined": ["Combined", "标靶+假人"],
	"clear_decals": ["Clear Decals [C]", "清弹孔 [C]"],
	"reset_dummies": ["Reset Dummies", "扶起假人"],
	"sec_lab_controls": ["Controls & Debug", "实验室对照组 & Debug"],
	"chk_props": ["Show Range Props (Crates / Ramps)", "显示场地附加物 (箱子/斜坡)"],
	"chk_inf_ammo": ["Infinite Ammo / Instant Reload", "无限弹药 / 瞬时满弹"],
	"chk_debug_hud": ["Show Movement Debug HUD", "显示左上角底层运动 Debug HUD"],
	# Compare panel & canvas
	"cmp_title": ["2D Impact Overlay", "2D 落点对比画布"],
	"cmp_exit_board": ["Exit Board", "退测试靶"],
	"cmp_clear": ["Clear", "清空"],
	"cmp_dist_lbl": ["Dist", "距离"],
	"cmp_shots_lbl": ["Shots", "发数"],
	"cmp_hipfire": ["Hip", "腰射"],
	"cmp_move_bob": ["Move Bob", "移动晃动"],
	"cmp_move_bob_tip": ["Simulate walking Viewbob + Gunbob while firing", "模拟移动开火时的 Viewbob + Gunbob 晃动"],
	"cmp_live_fire": ["▶ Live Fire Test", "▶ 实弹对比打靶"],
	"cmp_snapshot": ["Sim Snap", "模拟快照"],
	"cmp_view_overlay": ["Overlay", "重叠"],
	"cmp_view_latest": ["Latest", "仅最新"],
	"cmp_view_prev": ["Prev", "仅上次"],
	"cmp_style_lbl": ["Style", "样式"],
	"cmp_style_trajectory": ["Trajectory Only", "仅连续弹道"],
	"cmp_style_hits": ["Hit-to-Hit Only", "仅独立命中"],
	"cmp_chk_preview": ["Live Preview", "实时预览"],
	"cmp_chk_clear": ["Clear Decals", "打前清孔"],
	"cmp_canvas_grid": ["Grid %.2fm", "格距 %.2fm"],
	"cmp_canvas_empty": ["Drag sliders on the right to preview, or click Live Fire Test", "拖动右侧滑块即时预览，或点击「实弹对比打靶」"],
	"cmp_curr_preview": ["● Live Preview | %drds@%.0fm(%s) | H %.2fm · W %.2fm · R90 %.2fm", "● 实时理论预览 | %d发@%.0fm(%s) | H %.2fm · W %.2fm · R90 %.2fm"],
	"cmp_curr_run": ["● Latest[%s] %s | H %.2fm · W %.2fm · R90 %.2fm", "● 最新[%s] %s | H %.2fm · W %.2fm · R90 %.2fm"],
	"cmp_prev_none": ["● Prev: None (fire two bursts to overlay)", "● 上次: 无（实弹连射两次自动叠图对比）"],
	"cmp_prev_run": ["● Prev[%s] %s | H %.2fm · W %.2fm · R90 %.2fm", "● 上次[%s] %s | H %.2fm · W %.2fm · R90 %.2fm"],
	"cmp_delta_ab": ["A/B Delta: ΔH %+.2fm · ΔW %+.2fm · Avg Δ %.3fm (Max %.3fm)", "A/B 差异: ΔH %+.2fm · ΔW %+.2fm · 逐发均偏 %.3fm (最大 %.3fm)"],
	"cmp_delta_hint": ["Dashed preview updates at 30Hz · Drag Visual Recoil to verify 0 impact drift", "虚线层随滑块 30Hz 联动刷新 · 拖动 Visual Recoil 验证零弹道漂移"],
	"theme_reset_tip": ["Reset to baseline (or right-click slider)", "复原默认基准 (也可右键滑块)"],
	"theme_slider_tip": ["Right-click slider to reset to baseline", "右键滑块可快速复原基准"],
}


static func get_lang() -> String:
	return _lang


static func is_zh() -> bool:
	return _lang == "zh"


static func set_lang(lang: String) -> void:
	_lang = "zh" if lang == "zh" else "en"


static func pick(en_text: String, zh_text: String) -> String:
	return zh_text if _lang == "zh" else en_text


static func t(key: String) -> String:
	if STRINGS.has(key):
		var pair: Array = STRINGS[key] as Array
		return String(pair[1] if _lang == "zh" else pair[0])
	return key


static func fmt(key: String, args: Array) -> String:
	return t(key) % args
