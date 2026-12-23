shader_type spatial;
// Distant ridges and treelines: vertex colour pushed towards a haze colour by layer (COLOR.a = haze 0..1).
render_mode unshaded, cull_disabled;

uniform vec3 haze : source_color = vec3(0.80, 0.80, 0.86);
uniform vec3 light_tint : source_color = vec3(1.0, 0.95, 0.85);
uniform float brightness = 1.0;
varying vec3 wpos;

vec3 to_lin(vec3 c) { return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c)); }

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec3 c = to_lin(COLOR.rgb) * to_lin(light_tint) * brightness;
	float hz = COLOR.a;
	// lighter towards the base: haze pooling in the valleys
	float pool = 1.0 - smoothstep(-2.0, 22.0, wpos.y);
	ALBEDO = mix(c, to_lin(haze), clamp(hz + pool * 0.35, 0.0, 1.0));
}
