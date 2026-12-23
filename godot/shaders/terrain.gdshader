shader_type spatial;
// Painted ground: vertex-colour ramp, broken up by low-frequency brush mottling and fine "bristle" noise.
render_mode diffuse_lambert_wrap, specular_disabled;

uniform sampler2D brush : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float mottle = 0.16;
uniform float wet_y = 0.12;
uniform vec3 trail_col : source_color = vec3(0.86, 0.74, 0.58);
uniform vec3 trail_edge : source_color = vec3(0.62, 0.50, 0.36);
varying vec3 wpos;

vec3 to_lin(vec3 c) { return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c)); }

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = to_lin(COLOR.rgb);
	float big = texture(brush, wpos.xz * 0.021).r;
	float mid = texture(brush, wpos.xz * 0.09 + vec2(0.37, 0.11)).r;
	float fine = texture(brush, wpos.xz * 0.55).r;
	float m = (big - 0.5) * 1.2 + (mid - 0.5) * 0.7 + (fine - 0.5) * 0.35;
	// trail: per-pixel edge from interpolated distance (UV2.x), ragged with brush noise, darker rim
	float td = UV2.x + (mid - 0.5) * 0.9 + (fine - 0.5) * 0.35;
	float tr = 1.0 - smoothstep(0.55, 0.85, td);
	float rim = (1.0 - smoothstep(0.75, 1.15, td)) - tr;
	c = mix(c, to_lin(trail_edge), clamp(rim, 0.0, 1.0) * 0.55);
	c = mix(c, to_lin(trail_col) * (0.94 + 0.12 * fine), tr);
	c *= 1.0 + m * mottle;
	// warm-cool shift in the mottling (sunlit patches warmer)
	c = mix(c, c * vec3(1.06, 1.02, 0.9), clamp(big - 0.45, 0.0, 1.0));
	// damp darkening just above the waterline
	c *= mix(0.78, 1.0, smoothstep(-0.05, wet_y, wpos.y));
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
