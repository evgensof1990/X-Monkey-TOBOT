shader_type spatial;
// Земля города Искрограда одним большим полом: асфальт дорог, разметка, «зебры»
// у перекрёстков, тротуары вокруг кварталов, газоны в парке. Всё считается
// по мировым координатам, поэтому пол — один кусок, и это очень дёшево.

uniform float period = 28.0;   // шаг сетки: квартал + дорога
uniform float road = 8.0;      // ширина дороги
uniform float walk = 1.8;      // ширина тротуара
uniform float blocks = 5.0;    // кварталов по каждой оси
uniform vec4 asphalt : source_color = vec4(0.18, 0.19, 0.22, 1.0);
uniform vec4 sidewalk : source_color = vec4(0.62, 0.62, 0.6, 1.0);
uniform vec4 inner : source_color = vec4(0.5, 0.52, 0.5, 1.0);
uniform vec4 grass : source_color = vec4(0.32, 0.62, 0.26, 1.0);
uniform vec4 line_col : source_color = vec4(0.98, 0.84, 0.2, 1.0);
uniform vec2 park = vec2(1.0, 3.0);    // квартал-парк (номер по x и по z)
uniform vec2 plaza = vec2(2.0, 2.0);   // центральная площадь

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
	if (rx || rz) {
		c = asphalt.rgb * (0.92 + 0.08 * hash(floor(p * 3.0)));
		// разметка: двойная жёлтая по центру и белые пунктиры по краям полос
		if (rx && !rz) {
			float d = abs(q.x - road * 0.5);
			if (d < 0.09 || (d > 0.18 && d < 0.27)) c = mix(c, line_col.rgb, 0.9);
			if (abs(abs(q.x - road * 0.5) - road * 0.25) < 0.06 && fract(p.y / 3.0) < 0.5) c = mix(c, vec3(0.92), 0.85);
		}
		if (rz && !rx) {
			float d = abs(q.y - road * 0.5);
			if (d < 0.09 || (d > 0.18 && d < 0.27)) c = mix(c, line_col.rgb, 0.9);
			if (abs(abs(q.y - road * 0.5) - road * 0.25) < 0.06 && fract(p.x / 3.0) < 0.5) c = mix(c, vec3(0.92), 0.85);
		}
		// «зебры» у перекрёстков
		if (rx && !rz && q.y > road && q.y < road + 2.2 && fract(q.x / 1.0) < 0.5) c = mix(c, vec3(0.95), 0.85);
		if (rx && !rz && q.y > period - 2.2 && fract(q.x / 1.0) < 0.5) c = mix(c, vec3(0.95), 0.85);
		if (rz && !rx && q.x > road && q.x < road + 2.2 && fract(q.y / 1.0) < 0.5) c = mix(c, vec3(0.95), 0.85);
		if (rz && !rx && q.x > period - 2.2 && fract(q.y / 1.0) < 0.5) c = mix(c, vec3(0.95), 0.85);
	} else {
		vec2 b = q - vec2(road);             // координаты внутри квартала
		float bw = period - road;
		float edge = min(min(b.x, b.y), min(bw - b.x, bw - b.y));
		bool is_park = all(equal(cell, park));
		bool is_plaza = all(equal(cell, plaza));
		if (edge < walk) {
			// тротуар из плитки и бордюр
			c = sidewalk.rgb;
			vec2 t = fract(p / 1.2);
			if (t.x < 0.04 || t.y < 0.04) c *= 0.85;
			if (edge < 0.18) c = vec3(0.78);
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
			c = inner.rgb * (0.92 + 0.1 * hash(floor(p * 0.7)));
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
