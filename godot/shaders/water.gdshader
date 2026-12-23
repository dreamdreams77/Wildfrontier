shader_type spatial;
// Stylised creek/pond water. No screen reads: depth comes from COLOR.r (baked shore distance),
// flow from UV2 (two-phase flow-map scrolling of a normal texture), fresnel to a painted sky tint, foam at the edge.
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert_wrap, specular_schlick_ggx;

uniform sampler2D ripples : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D foam_noise : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 shallow : source_color = vec3(0.42, 0.66, 0.60);
uniform vec3 deep : source_color = vec3(0.10, 0.30, 0.36);
uniform vec3 sky_tint : source_color = vec3(0.80, 0.84, 0.90);
uniform vec3 foam_col : source_color = vec3(0.97, 0.93, 0.84);
uniform float night = 0.0;
uniform float rain = 0.0;

vec3 flow_normal(vec2 uv, vec2 flow, float scale, float t) {
	float p0 = fract(t);
	float p1 = fract(t + 0.5);
	float wgt = abs(p0 - 0.5) * 2.0;
	vec3 a = texture(ripples, uv * scale - flow * p0 * 6.0).rgb;
	vec3 b = texture(ripples, uv * scale - flow * p1 * 6.0 + vec2(0.37, 0.61)).rgb;
	return mix(a, b, wgt);
}

void fragment() {
	vec2 wuv = UV;
	vec2 flow = UV2;
	float t = TIME * 0.18;
	vec3 n1 = flow_normal(wuv, flow, 0.18, t);
	vec3 n2 = texture(ripples, wuv * 0.41 + vec2(TIME * 0.013, -TIME * 0.011)).rgb;
	vec3 nm = normalize(mix(n1, n2, 0.4) * 2.0 - 1.0);
	nm.xy *= 0.55 + rain * 0.8;
	NORMAL_MAP = normalize(nm) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 0.6;

	float d = COLOR.r;                    // 0 at shore .. 1 deep
	float dd = smoothstep(0.0, 1.0, d);
	vec3 col = mix(shallow, deep, dd);
	// painted banding of the depth gradient
	col = mix(col, mix(shallow, deep, floor(dd * 3.0 + 0.5) / 3.0), 0.35);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	col = mix(col, sky_tint, clamp(fres * 0.8, 0.0, 0.85));
	col *= mix(1.0, 0.5, night);
	// foam at the edges
	float fn = texture(foam_noise, wuv * 0.6 + flow * TIME * 0.4).r;
	float edge = 1.0 - smoothstep(0.0, 0.07, COLOR.g + (fn - 0.5) * 0.05);
	float streak = smoothstep(0.62, 0.8, fn) * (1.0 - smoothstep(0.1, 0.35, d)) * length(flow) * 2.0;
	float foam = clamp(edge + streak, 0.0, 1.0);
	col = mix(col, foam_col * mix(1.0, 0.35, night), foam * 0.85);
	ALBEDO = col;
	ROUGHNESS = mix(0.08, 0.6, foam);
	SPECULAR = 0.6;
	METALLIC = 0.0;
	ALPHA = clamp(mix(0.55, 0.94, dd) + foam * 0.4, 0.0, 1.0);
}
