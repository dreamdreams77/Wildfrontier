shader_type spatial;
// Vegetation: vertex-colour albedo, per-instance tint (INSTANCE_CUSTOM.rgb * 2), wind sway weighted by height.
render_mode diffuse_lambert_wrap, specular_disabled, cull_disabled;

uniform float sway = 0.08;          // metres at the tip
uniform float sway_height = 1.0;    // height at which the full sway applies
uniform float sway_speed = 1.3;
uniform float gust = 0.5;
uniform float wind = 1.0;           // driven by weather
uniform float translucency = 0.25;  // lift on back-lit/thin surfaces
uniform float tip_light = 0.12;     // brighten towards the top (painted sunlit tips)
varying vec3 tint;
varying float hgt;

vec3 to_lin(vec3 c) { return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c)); }

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w = clamp(VERTEX.y / sway_height, 0.0, 1.5);
	w = w * w;
	float ph = dot(wp.xz, vec2(0.23, 0.17)) + INSTANCE_CUSTOM.a * 6.283;
	float t = TIME * sway_speed;
	float s = sin(t + ph) + gust * sin(t * 2.31 + ph * 1.7) * sin(t * 0.37 + ph * 0.3);
	VERTEX.x += s * sway * w * wind;
	VERTEX.z += cos(t * 0.83 + ph) * sway * 0.5 * w * wind;
	tint = INSTANCE_CUSTOM.rgb * 2.0;
	if (INSTANCE_CUSTOM.r + INSTANCE_CUSTOM.g + INSTANCE_CUSTOM.b < 0.001) { tint = vec3(1.0); }
	hgt = clamp(VERTEX.y / sway_height, 0.0, 1.0);
}

void fragment() {
	vec3 c = to_lin(COLOR.rgb) * tint;
	c *= 1.0 + tip_light * hgt;
	ALBEDO = c;
	ROUGHNESS = 1.0;
	BACKLIGHT = c * translucency;
}
