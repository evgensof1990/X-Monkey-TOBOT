shader_type sky;
// Небо высокого диапазона (HDRI): золотой вечер. Им же освещается весь мир и
// отражаются лак машин, стёкла и лужи. Не зависит от времени — считается один раз.
#include "res://shaders/noise.gdshaderinc"

uniform vec3 zenith : source_color = vec3(0.13, 0.27, 0.56);
uniform vec3 mid_col : source_color = vec3(0.42, 0.56, 0.74);
uniform vec3 horizon : source_color = vec3(0.98, 0.78, 0.56);
uniform vec3 sun_col : source_color = vec3(1.0, 0.72, 0.42);
uniform vec3 sun_dir = vec3(0.5, 0.3, 0.6);
uniform float energy = 1.0;

void sky() {
	vec3 d = EYEDIR;
	vec3 sd = normalize(sun_dir);
	float h = max(d.y, 0.0);
	float s = max(dot(d, sd), 0.0);
	float az = pow(max(dot(normalize(vec3(d.x, 0.001, d.z)), normalize(vec3(sd.x, 0.001, sd.z))) * 0.5 + 0.5, 0.0), 2.0);
	vec3 hor = mix(vec3(0.60, 0.62, 0.72), horizon, 0.25 + 0.75 * az);
	vec3 col = mix(hor, mid_col, smoothstep(0.0, 0.28, h));
	col = mix(col, zenith, smoothstep(0.12, 0.9, h));
	col += sun_col * (0.35 * pow(s, 5.0) + 0.5 * pow(s, 32.0) + 1.5 * pow(s, 300.0));
	if (d.y > 0.0) {
		// кучевые облака: плотность и подсветка со стороны солнца
		vec2 uv = d.xz / (d.y + 0.11) * 1.25;
		vec2 so = sd.xz * 0.16;
		float n = fbm3(vec3(uv, 0.7), 6);
		float n1 = fbm3(vec3(uv + so, 0.7), 4);
		float cov = smoothstep(0.50, 0.74, n);
		float lit = clamp(0.55 + (n - n1) * 3.2, 0.0, 1.0);
		vec3 shade = mix(vec3(0.40, 0.42, 0.52), hor * 0.75, 1.0 - smoothstep(0.0, 0.4, h));
		vec3 cc = mix(shade, vec3(1.25, 1.08, 0.90) + sun_col * 0.9 * pow(s, 3.0), lit);
		cc += sun_col * pow(s, 9.0) * (1.0 - cov) * 2.2;
		// перистые, высоко
		float ci = fbm3(vec3(uv.x * 0.35, uv.y * 1.6, 4.0), 5);
		col = mix(col, vec3(1.0, 0.9, 0.82) * (0.9 + 0.5 * pow(s, 3.0)), smoothstep(0.55, 0.85, ci) * 0.35 * smoothstep(0.1, 0.35, d.y));
		col = mix(col, cc, cov * smoothstep(0.015, 0.14, d.y) * 0.94);
	} else {
		col = mix(hor * 0.75, vec3(0.20, 0.20, 0.19), smoothstep(0.0, -0.12, d.y));
	}
	if (!AT_CUBEMAP_PASS) col += sun_col * 40.0 * smoothstep(0.99965, 0.9999, dot(d, sd));
	COLOR = col * energy;
}
