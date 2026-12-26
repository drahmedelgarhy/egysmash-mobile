shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Mobile & gl_compatibility (WebGL2) safe stylized Nile / oasis water shader.
// Uses dual-scrolling Voronoi caustic light ribbons and analytical gentle wave
// ripples with zero Forward+ dependencies (no screen or depth textures).

uniform vec4 base_color : source_color = vec4(0.05, 0.38, 0.54, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.14, 0.69, 0.76, 1.0);
uniform vec4 sky_tint : source_color = vec4(0.68, 0.89, 1.0, 1.0);
uniform sampler2D caustics_tex : repeat_enable, filter_linear_mipmap;

uniform float uv_scale : hint_range(0.5, 24.0) = 4.0;
uniform float caustics_strength : hint_range(0.0, 1.0) = 0.28;
uniform float scroll_speed : hint_range(0.0, 0.5) = 0.045;
uniform float ripple_strength : hint_range(0.0, 0.25) = 0.055;
uniform float roughness_val : hint_range(0.02, 0.6) = 0.10;
uniform float fresnel_power : hint_range(1.0, 8.0) = 3.2;
uniform float fresnel_strength : hint_range(0.0, 0.8) = 0.34;
uniform float enabled : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 base_uv = UV * uv_scale;
	float t = TIME * scroll_speed;

	// Subtle analytical wave normal perturbation (no extra texture fetch).
	vec2 wave_dir_a = vec2(1.0, 0.45);
	vec2 wave_dir_b = vec2(-0.55, 0.85);
	float phase_a = dot(base_uv, wave_dir_a) * 5.2 + t * 24.0;
	float phase_b = dot(base_uv, wave_dir_b) * 7.6 - t * 19.0;

	vec3 wave_n = normalize(vec3(
		(cos(phase_a) * 0.6 + cos(phase_b) * 0.4) * ripple_strength * enabled,
		(sin(phase_a) * 0.5 - cos(phase_b) * 0.5) * ripple_strength * enabled,
		1.0
	));
	NORMAL_MAP = wave_n * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 1.0;

	// Dual counter-scrolling caustic web layers with subtle liquid wobble.
	vec2 wobble = vec2(sin(phase_a * 0.35), cos(phase_b * 0.35)) * 0.018 * enabled;
	vec2 uv1 = base_uv * 1.05 + vec2(t * 1.15, t * 0.62) + wobble;
	vec2 uv2 = base_uv * 1.48 + vec2(-t * 0.78, t * 1.08) - wobble * 0.8;

	float c1 = texture(caustics_tex, uv1).r;
	float c2 = texture(caustics_tex, uv2).r;
	float caustic = clamp(min(c1, c2) * 1.35 + (c1 + c2) * 0.28, 0.0, 1.0);
	caustic = pow(caustic, 1.25) * caustics_strength * enabled;

	// Soft shallow-to-deep color variation across gentle wave crests.
	float shallow_mix = (0.5 + 0.5 * sin(phase_a * 0.42 + phase_b * 0.28)) * 0.55 * enabled;
	vec3 water_col = mix(base_color.rgb, shallow_color.rgb, shallow_mix);

	// View-angle Fresnel sky sheen.
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, fresnel_power) * fresnel_strength * enabled;

	vec3 lit_col = water_col + vec3(0.76, 0.92, 0.96) * caustic;
	ALBEDO = mix(lit_col, sky_tint.rgb, fresnel * 0.48);
	ROUGHNESS = mix(0.28, roughness_val, enabled);
	METALLIC = 0.06 * enabled;
	SPECULAR = 0.56;
	EMISSION = sky_tint.rgb * (fresnel * 0.07) + vec3(0.32, 0.72, 0.80) * (caustic * 0.11);
	ALPHA = base_color.a;
}
