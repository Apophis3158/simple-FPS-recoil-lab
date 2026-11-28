shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx;

// Collimated red-dot / holo reticle with optical parallax.
// The reticle is projected "at distance" (parallax_distance) along the optic axis (-Z of the lens node).
// When the eye (camera) moves or the weapon rotates, the dot slides inside the lens frame instead of
// being glued to the screen center.

uniform vec4 reticle_color : source_color = vec4(1.0, 0.08, 0.04, 1.0);
uniform float emission_energy : hint_range(0.0, 20.0) = 6.0;
uniform float parallax_distance : hint_range(1.0, 1000.0) = 100.0;
uniform float dot_radius : hint_range(0.0005, 0.02) = 0.0030;
uniform float ring_radius : hint_range(0.005, 0.1) = 0.022;
uniform float ring_thickness : hint_range(0.0005, 0.01) = 0.0016;
uniform bool show_outer_ring = true;
uniform vec4 glass_tint : source_color = vec4(0.08, 0.18, 0.22, 0.10);
uniform float edge_vignette : hint_range(0.0, 1.0) = 0.22;

varying vec3 v_local_pos;
varying vec3 v_local_cam;

void vertex() {
	v_local_pos = VERTEX;
	vec3 world_cam_offset = CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz;
	v_local_cam = inverse(mat3(MODEL_MATRIX)) * world_cam_offset;
}

void fragment() {
	// Ray from the eye through this lens point, expressed in the lens' local space (optic axis = -Z).
	vec3 ray_dir = v_local_pos - v_local_cam;

	float view_ok = 1.0;
	// Eye must be behind the lens (looking towards -Z). Otherwise (viewed from the front) hide the reticle.
	if (-ray_dir.z < 0.0001) {
		view_ok = 0.0;
	}

	// Angular offset (tangent space) between the line of sight and the optic axis,
	// corrected so the dot is collimated at parallax_distance instead of infinity.
	vec2 p = ray_dir.xy / max(-ray_dir.z, 0.0001) + v_local_pos.xy / max(parallax_distance, 0.001);

	float r = length(p);
	float aa = max(fwidth(r), 0.00001);

	float dot_mask = 1.0 - smoothstep(dot_radius - aa, dot_radius + aa, r);

	float ring_mask = 0.0;
	if (show_outer_ring) {
		float half_t = ring_thickness * 0.5;
		float ring_d = abs(r - ring_radius) - half_t;
		float ring_shape = 1.0 - smoothstep(-aa, aa, ring_d);

		// Small gaps at the 4 cardinal directions.
		float gap_w = ring_thickness * 2.5;
		float axis_dist = min(abs(p.x), abs(p.y));
		float gap_open = smoothstep(gap_w - aa, gap_w + aa, axis_dist);
		ring_mask = ring_shape * gap_open;

		// 4 crisp ticks pointing outwards on the cardinal axes.
		float tick_len = ring_radius * 0.35;
		float tick_inner = ring_radius + half_t + ring_thickness;
		vec2 q = abs(p);
		float a = max(q.x, q.y);
		float b = min(q.x, q.y);
		float tick_d_a = max(tick_inner - a, a - (tick_inner + tick_len));
		float tick_d_b = b - half_t;
		float tick_d = max(tick_d_a, tick_d_b);
		float tick_mask = 1.0 - smoothstep(-aa, aa, tick_d);
		ring_mask = max(ring_mask, tick_mask);
	}

	float reticle_mask = clamp(dot_mask + ring_mask, 0.0, 1.0) * view_ok;

	// Subtle glass tint with a soft darker edge.
	vec2 uvc = abs(UV * 2.0 - 1.0);
	float edge = max(uvc.x, uvc.y);
	float vig = smoothstep(1.0 - edge_vignette, 1.0, edge);
	vec3 glass_col = glass_tint.rgb * (1.0 - 0.5 * vig);
	float glass_alpha = glass_tint.a * (1.0 + vig * 2.0);

	ALBEDO = mix(glass_col, reticle_color.rgb * 0.25, reticle_mask);
	EMISSION = reticle_color.rgb * emission_energy * reticle_mask;
	ROUGHNESS = 0.08;
	SPECULAR = 0.5;
	ALPHA = clamp(glass_alpha + reticle_mask, 0.0, 1.0);
}
