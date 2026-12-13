// Газовый гигант: полосы с завихрениями, большое пятно-шторм, мягкая граница дня и ночи
// и светящаяся атмосфера по краю.
shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;
#include "res://shaders/noise.gdshaderinc"

uniform vec3 light_dir = vec3(-0.7, 0.45, 0.55);
uniform vec3 c1 : source_color = vec3(0.12, 0.25, 0.62);
uniform vec3 c2 : source_color = vec3(0.45, 0.66, 0.95);
uniform vec3 c3 : source_color = vec3(0.85, 0.55, 0.95);
uniform vec3 atmo : source_color = vec3(0.4, 0.7, 1.0);
uniform float band_freq = 16.0;
uniform float spin = 0.004;

varying vec3 w_normal;
varying vec3 l_pos;

void vertex() {
	w_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	l_pos = VERTEX;
}

void fragment() {
	vec3 p = normalize(l_pos);
	float a = TIME * spin;
	p = vec3(p.x * cos(a) - p.z * sin(a), p.y, p.x * sin(a) + p.z * cos(a));
	float turb = fbm3(p * 3.0 + vec3(0.0, p.y * 6.0, 0.0), 5);
	float lat = p.y + (turb - 0.5) * 0.25;
	float b1 = sin(lat * band_freq) * 0.5 + 0.5;
	float b2 = sin(lat * band_freq * 2.7 + turb * 5.0) * 0.5 + 0.5;
	vec3 base = mix(c1, c2, smoothstep(0.2, 0.8, b1));
	base = mix(base, c3, b2 * 0.3);
	vec2 spot = vec2(atan(p.z, p.x) - 0.6, (p.y + 0.25) * 2.2);
	float storm = smoothstep(0.32, 0.0, length(spot) + (turb - 0.5) * 0.25);
	base = mix(base, c3 * 1.15, storm * 0.8);
	float ndl = dot(normalize(w_normal), normalize(light_dir));
	float lit = smoothstep(-0.2, 0.7, ndl);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	vec3 col = base * (0.03 + lit * 0.72);
	col += atmo * fres * (0.08 + smoothstep(-0.3, 0.6, ndl) * 1.4);
	ALBEDO = col;
}
