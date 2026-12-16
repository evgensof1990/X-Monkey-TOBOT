shader_type spatial;
// Земля города Искрограда одним большим полом: асфальт дорог, разметка, «зебры»
// у перекрёстков, тротуары вокруг кварталов, газоны в парке. Всё считается
// по мировым координатам, поэтому пол — один кусок, и это очень дёшево.

uniform float period = 28.0;   // шаг сетки: квартал + дорога
uniform float road = 8.0;      // ширина дороги
uniform float walk = 1.8;      // ширина тротуара
uniform float blocks = 5.0;    // кварталов по каждой оси
uniform vec4 asphalt : source_color = vec4(0.15, 0.155, 0.165, 1.0);
uniform vec4 sidewalk : source_color = vec4(0.5, 0.49, 0.47, 1.0);
uniform vec4 inner : source_color = vec4(0.36, 0.36, 0.35, 1.0);
uniform vec4 grass : source_color = vec4(0.24, 0.4, 0.18, 1.0);
uniform vec4 line_col : source_color = vec4(0.85, 0.7, 0.2, 1.0);
uniform vec2 park = vec2(1.0, 3.0);    // квартал-парк (номер по x и по z)
uniform vec2 plaza = vec2(2.0, 2.0);   // центральная площадь

#include "res://shaders/noise.gdshaderinc"

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	vec2 p = wp.xz;
	vec2 cell = floor(p / period);
	vec2 q = p - cell * period;          // 0..period внутри ячейки
	// дорога — первые road метров каждой ячейки
	bool rx = q.x < road;
	bool rz = q.y < road;
	vec3 c;
	float rough = 0.85;
	float wear = 0.55 + 0.45 * smoothstep(0.3, 0.6, noise3(vec3(p * 1.7, 1.0)));
	if (rx || rz) {
		// асфальт: зерно, заплатки, трещины, масляные пятна по центру полос
		float an = fbm3(vec3(p * 0.35, 0.0), 3);
		c = asphalt.rgb * (0.8 + 0.4 * an) * (0.93 + 0.1 * hash(floor(p * 9.0)));
		vec2 pc = floor(p / 3.5);
		if (hash(pc + 7.0) > 0.86) {
			vec2 pf = fract(p / 3.5);
			if (pf.x > 0.15 && pf.x < 0.8 && pf.y > 0.2 && pf.y < 0.75) c *= 0.78;
		}
		float crack = abs(noise3(vec3(p * 0.9, 3.0)) - 0.5);
		c *= 1.0 - 0.16 * smoothstep(0.012, 0.0, crack) * step(0.62, noise3(vec3(p * 0.2, 9.0)));
		float lane = rx && !rz ? abs(abs(q.x - road * 0.5) - road * 0.25) : (rz && !rx ? abs(abs(q.y - road * 0.5) - road * 0.25) : 9.0);
		c *= 1.0 - 0.25 * smoothstep(0.7, 0.0, lane) * smoothstep(0.45, 0.75, noise3(vec3(p * 0.6, 5.0)));
		// разметка: двойная жёлтая по центру и белые пунктиры по краям полос
		if (rx && !rz) {
			float d = abs(q.x - road * 0.5);
			if (d < 0.09 || (d > 0.18 && d < 0.27)) c = mix(c, line_col.rgb, 0.85 * wear);
			if (abs(abs(q.x - road * 0.5) - road * 0.25) < 0.06 && fract(p.y / 3.0) < 0.5) c = mix(c, vec3(0.85), 0.8 * wear);
		}
		if (rz && !rx) {
			float d = abs(q.y - road * 0.5);
			if (d < 0.09 || (d > 0.18 && d < 0.27)) c = mix(c, line_col.rgb, 0.85 * wear);
			if (abs(abs(q.y - road * 0.5) - road * 0.25) < 0.06 && fract(p.x / 3.0) < 0.5) c = mix(c, vec3(0.85), 0.8 * wear);
		}
		// «зебры» у перекрёстков
		if (rx && !rz && q.y > road && q.y < road + 2.2 && fract(q.x / 1.0) < 0.5) c = mix(c, vec3(0.85), 0.8 * wear);
		if (rx && !rz && q.y > period - 2.2 && fract(q.x / 1.0) < 0.5) c = mix(c, vec3(0.85), 0.8 * wear);
		if (rz && !rx && q.x > road && q.x < road + 2.2 && fract(q.y / 1.0) < 0.5) c = mix(c, vec3(0.85), 0.8 * wear);
		if (rz && !rx && q.x > period - 2.2 && fract(q.y / 1.0) < 0.5) c = mix(c, vec3(0.85), 0.8 * wear);
	} else {
		vec2 b = q - vec2(road);             // координаты внутри квартала
		float bw = period - road;
		float edge = min(min(b.x, b.y), min(bw - b.x, bw - b.y));
		bool is_park = all(equal(cell, park));
		bool is_plaza = all(equal(cell, plaza));
		if (edge < walk) {
			// тротуар из плитки и бордюр
			vec2 slab = floor(p / 1.5);
			c = sidewalk.rgb * (0.88 + 0.16 * hash(slab)) * (0.85 + 0.3 * noise3(vec3(p * 0.8, 2.0)));
			vec2 t = fract(p / 1.5);
			if (t.x < 0.025 || t.y < 0.025) c *= 0.7;
			if (edge < 0.25) c = vec3(0.58, 0.57, 0.55) * (0.9 + 0.1 * noise3(vec3(p * 4.0, 0.0)));
			if (edge < 0.05) c *= 0.55;
		} else if (is_park) {
			c = grass.rgb * (0.85 + 0.25 * hash(floor(p * 1.5)));
			// дорожки в парке
			if (abs(b.x - bw * 0.5) < 0.9 || abs(b.y - bw * 0.5) < 0.9) c = vec3(0.78, 0.7, 0.55);
		} else if (is_plaza) {
			// площадь: светлая плитка с узором кругами
			vec2 cc = b - vec2(bw * 0.5);
			float r = length(cc);
			c = vec3(0.86, 0.84, 0.78);
			if (fract(r / 2.5) < 0.08) c = vec3(0.7, 0.68, 0.62);
			vec2 t = fract(p / 1.5);
			if (t.x < 0.03 || t.y < 0.03) c *= 0.92;
		} else {
			c = inner.rgb * (0.85 + 0.25 * fbm3(vec3(p * 0.4, 4.0), 3));
		}
		rough = 0.9;
	}
	// за городом — вода залива
	vec2 maxv = vec2(blocks * period + road);
	if (p.x < 0.0 || p.y < 0.0 || p.x > maxv.x || p.y > maxv.y) {
		c = vec3(0.12, 0.42, 0.62) + 0.05 * sin(p.x * 0.7 + TIME) * sin(p.y * 0.6 - TIME * 0.8);
		rough = 0.15;
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	METALLIC = 0.0;
}
