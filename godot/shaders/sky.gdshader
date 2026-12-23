shader_type sky;
// Painted gradient sky: banded horizon glow, soft-edged cumulus with lit tops, sun/moon disc, stars at night.

uniform vec3 zenith : source_color = vec3(0.45, 0.62, 0.85);
uniform vec3 horizon : source_color = vec3(0.93, 0.86, 0.75);
uniform vec3 ground : source_color = vec3(0.62, 0.62, 0.62);
uniform vec3 glow : source_color = vec3(1.0, 0.75, 0.45);
uniform vec3 cloud_lit : source_color = vec3(1.0, 0.95, 0.88);
uniform vec3 cloud_shade : source_color = vec3(0.70, 0.70, 0.82);
uniform vec3 disc_col : source_color = vec3(1.0, 0.93, 0.75);
uniform float disc_size = 0.9994;
uniform float cover = 0.45;
uniform float night = 0.0;
uniform float glow_amt = 0.5;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float hash3(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0; float a = 0.5;
	for (int i = 0; i < 4; i++) { v += a * vnoise(p); p = p * 2.03 + vec2(1.7, 9.2); a *= 0.5; }
	return v;
}

void sky() {
	vec3 d = EYEDIR;
	float y = d.y;
	float up = clamp(y, 0.0, 1.0);
	vec3 col = mix(horizon, zenith, smoothstep(0.0, 0.55, pow(up, 0.8)));
	// painted band just above the horizon
	col = mix(col, mix(horizon, glow, 0.35), (1.0 - smoothstep(0.0, 0.12, up)) * 0.5 * glow_amt);
	vec3 sd = LIGHT0_DIRECTION;
	float mu = dot(d, sd);
	float hz = 1.0 - smoothstep(0.0, 0.5, up);
	col += glow * pow(max(mu, 0.0), 6.0) * (0.25 + 0.6 * hz) * glow_amt;
	if (y < 0.0) { col = mix(horizon, ground, smoothstep(0.0, -0.25, y)); }

	if (!AT_CUBEMAP_PASS) {
		// stars
		if (night > 0.01 && y > 0.0) {
			vec3 sp = d * 160.0;
			vec3 cell = floor(sp);
			float hs = hash3(cell);
			if (hs > 0.985) {
				vec3 c = cell + 0.5 + (vec3(hash3(cell + 1.3), hash3(cell + 2.7), hash3(cell + 5.1)) - 0.5) * 0.6;
				float st = 1.0 - smoothstep(0.0, 0.35, length(sp - c));
				float tw = 0.7 + 0.3 * sin(TIME * (1.5 + hs * 4.0) + hs * 50.0);
				col += vec3(1.0, 0.95, 0.85) * st * tw * night * smoothstep(0.0, 0.25, y) * 1.4;
			}
		}
		// sun / moon disc with a soft halo
		float disc = smoothstep(disc_size, disc_size + 0.0004, mu);
		col = mix(col, disc_col, disc);
		col += disc_col * pow(max(mu, 0.0), 300.0) * 0.4;
		// clouds on a flat plane
		if (y > 0.0) {
			vec2 uv = d.xz / (y + 0.12) * 0.55 + vec2(TIME * 0.004, TIME * 0.0015);
			float f = fbm(uv * 1.4);
			float f2 = fbm(uv * 1.4 + sd.xz * 0.08);
			float thr = 1.0 - cover;
			float a = smoothstep(thr, thr + 0.12, f);
			float lit = clamp((f - f2) * 6.0 + 0.55, 0.0, 1.0);
			lit = floor(lit * 3.0 + 0.5) / 3.0 * 0.6 + lit * 0.4;   // painterly bands
			vec3 cc = mix(cloud_shade, cloud_lit, lit);
			cc += glow * pow(max(mu, 0.0), 4.0) * 0.35 * glow_amt;
			a *= smoothstep(0.0, 0.12, y);
			col = mix(col, cc, a * 0.92);
		}
	}
	COLOR = col;
}
