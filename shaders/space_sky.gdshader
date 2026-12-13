// Глубокий космос: туманности, млечный путь с пылевыми прожилками и звёзды двух слоёв.
// В отражениях (кубическая карта) небо светлее, чтобы металл роботов не темнел.
shader_type sky;
#include "res://shaders/noise.gdshaderinc"

uniform vec3 neb_a : source_color = vec3(0.42, 0.12, 0.62);
uniform vec3 neb_b : source_color = vec3(0.05, 0.38, 0.7);
uniform vec3 neb_c : source_color = vec3(0.95, 0.32, 0.45);
uniform vec3 deep : source_color = vec3(0.005, 0.007, 0.025);
uniform vec3 band_dir = vec3(0.35, 1.0, 0.3);
uniform float nebula_power = 1.0;
uniform vec3 refl_top : source_color = vec3(0.1, 0.16, 0.42);
uniform vec3 refl_horizon : source_color = vec3(0.42, 0.29, 0.69);
uniform float refl_energy = 0.55;

vec3 star_layer(vec3 d, float scale, float thresh, float size) {
	vec3 p = d * scale;
	vec3 i = floor(p);
	vec3 f = fract(p) - 0.5;
	float h = hash3(i);
	if (h < thresh) {
		return vec3(0.0);
	}
	vec3 o = vec3(hash3(i + 1.3), hash3(i + 2.7), hash3(i + 5.1)) - 0.5;
	float dist = length(f - o * 0.5);
	float k = (h - thresh) / (1.0 - thresh);
	float b = smoothstep(size, 0.0, dist) * (0.4 + k * 2.2);
	b *= 0.75 + 0.25 * sin(TIME * (1.0 + 3.0 * hash3(i + 7.7)) + h * 40.0);
	vec3 col = mix(vec3(0.65, 0.78, 1.0), vec3(1.0, 0.86, 0.68), hash3(i + 9.1));
	return col * b;
}

void sky() {
	vec3 d = EYEDIR;
	float band = exp(-pow(dot(d, normalize(band_dir)) * 3.2, 2.0));
	float n1 = fbm3(d * 2.2, 5);
	float n2 = fbm3(d * 4.5 + vec3(3.0), 5);
	float n3 = fbm3(d * 3.1 + vec3(7.0), 4);
	vec3 neb = neb_a * smoothstep(0.38, 0.85, n1) * 1.3;
	neb += neb_b * smoothstep(0.45, 0.9, n2);
	neb += neb_c * pow(smoothstep(0.5, 0.92, n3), 2.0) * 0.9;
	neb *= (0.3 + band * 1.2) * nebula_power;
	float dust = smoothstep(0.48, 0.78, fbm3(d * 7.0 + vec3(11.0), 4));
	neb *= 1.0 - 0.75 * dust * band;
	vec3 glow_band = mix(neb_b, vec3(0.9, 0.85, 1.0), 0.5) * band * 0.05 * (1.0 - dust * 0.7);
	vec3 col = deep + neb * 0.55 + glow_band;
	if (AT_CUBEMAP_PASS) {
		float t = clamp(d.y * 0.5 + 0.5, 0.0, 1.0);
		COLOR = mix(refl_horizon, refl_top, t) * refl_energy + neb * 0.5;
	} else {
		col += star_layer(d, 120.0, 0.88, 0.16) * 1.4;
		col += star_layer(d, 260.0, 0.9, 0.2) * (0.35 + band * 1.6);
		col += star_layer(d, 520.0, 0.93, 0.24) * band * 1.2;
		COLOR = col;
	}
}
