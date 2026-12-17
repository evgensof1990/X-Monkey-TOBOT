shader_type sky;
// Закатное небо Искрограда (режим «Максимум»): плавный переход от тёплого горизонта
// к синему зениту, солнце с ореолом и слоистые облака, подсвеченные солнцем снизу.
// Небо же светит на город (окружающий свет и отражения в лужах).

uniform vec4 top_col : source_color = vec4(0.16, 0.25, 0.48, 1.0);
uniform vec4 hor_col : source_color = vec4(0.94, 0.6, 0.38, 1.0);
uniform vec4 ground_col : source_color = vec4(0.16, 0.14, 0.19, 1.0);
uniform vec4 cloud_dark : source_color = vec4(0.32, 0.24, 0.36, 1.0);
uniform float cover = 0.5;
uniform float energy = 1.1;

#include "res://shaders/noise.gdshaderinc"

void sky() {
	vec3 d = EYEDIR;
	float h = d.y;
	vec3 col = mix(hor_col.rgb, top_col.rgb, pow(clamp(h, 0.0, 1.0), 0.5));
	if (h < 0.0) col = mix(hor_col.rgb * 0.55, ground_col.rgb, clamp(-h * 5.0, 0.0, 1.0));
	vec3 sd = LIGHT0_ENABLED ? LIGHT0_DIRECTION : normalize(vec3(0.4, 0.3, 0.8));
	vec3 sc = LIGHT0_ENABLED ? LIGHT0_COLOR : vec3(1.0, 0.75, 0.5);
	float s = max(dot(d, sd), 0.0);
	// ореол вокруг солнца
	col += sc * (0.55 * pow(s, 6.0) + 0.35 * pow(s, 40.0));
	// облака: проекция на «потолок», несколько слоёв шума
	if (h > 0.0 && !AT_CUBEMAP_PASS) {
		vec2 uv = d.xz / (h + 0.08) * 0.9 + vec2(TIME * 0.004, TIME * 0.0015);
		float n = fbm3(vec3(uv * 1.3, 0.5), 5);
		float c = smoothstep(1.0 - cover - 0.1, 1.0 - cover + 0.22, n);
		float lit = pow(s * 0.5 + 0.5, 4.0);
		vec3 cc = mix(cloud_dark.rgb, sc * 1.3 + vec3(0.25, 0.1, 0.05), lit);
		// края облаков светятся у солнца
		cc += sc * pow(s, 10.0) * (1.0 - c) * 1.5;
		col = mix(col, cc, c * smoothstep(0.0, 0.12, h) * 0.9);
	}
	// диск солнца — только в кадре, не в отражениях (иначе «вспышки» в лужах)
	if (!AT_CUBEMAP_PASS) col += sc * 25.0 * smoothstep(0.9993, 0.9997, s);
	COLOR = col * energy;
}
