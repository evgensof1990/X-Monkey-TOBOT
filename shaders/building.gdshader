shader_type spatial;
// Дома Искрограда: стены цвета дома, ряды окон (часть светится), тёмная крыша.
// Окна рисуются по мировым координатам — сетка одна на все дома.
// fade < 1 — дом становится «сетчатым», чтобы не закрывать героев от камеры.

// Обычные uniform (не instance): так шейдер работает и в режиме совместимости (планшеты).
// У каждого цвета стен — свой материал, «прозрачный» вариант — отдельный материал.
uniform vec4 wall : source_color = vec4(0.8, 0.7, 0.6, 1.0);
uniform float fade = 1.0;
uniform vec4 roof : source_color = vec4(0.28, 0.3, 0.34, 1.0);
uniform vec4 glass : source_color = vec4(0.25, 0.45, 0.65, 1.0);

varying vec3 wp;
varying vec3 wn;
varying float seed;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	seed = fract(sin(dot(NODE_POSITION_WORLD.xz, vec2(12.9898, 78.233))) * 43758.5453) * 100.0;
}

void fragment() {
	// «сетчатая» прозрачность без сортировки: точки отбрасываются по узору
	if (fade < 0.99) {
		vec2 sc = floor(FRAGCOORD.xy);
		float d = fract((sc.x + sc.y * 2.0) * 0.25 + sc.y * 0.5);
		if (d > fade) discard;
	}
	vec3 c = wall.rgb;
	float emit = 0.0;
	if (wn.y > 0.5) {
		c = roof.rgb;
		vec2 t = fract(wp.xz / 2.0);
		if (t.x < 0.05 || t.y < 0.05) c *= 0.85;
	} else {
		float u = abs(wn.x) > 0.5 ? wp.z : wp.x;
		float fu = fract(u / 1.6);
		float fv = fract((wp.y - 0.4) / 2.0);
		float cell = floor(u / 1.6) + floor((wp.y - 0.4) / 2.0) * 7.0 + seed;
		bool win = fu > 0.22 && fu < 0.78 && fv > 0.3 && fv < 0.8 && wp.y > 1.2;
		if (win) {
			float lit = step(0.72, hash(vec2(cell, seed)));
			c = mix(glass.rgb, vec3(1.0, 0.9, 0.55), lit * 0.8);
			c += vec3(0.25) * smoothstep(0.6, 0.8, fv);
			emit = lit * 0.6;
		}
		// первый этаж: витрина
		if (wp.y < 1.25 && wp.y > 0.15 && fu > 0.08 && fu < 0.92) {
			c = mix(c, glass.rgb * 1.3, 0.8);
		}
		// карниз
		if (fv < 0.06 && wp.y > 1.0) c *= 0.8;
	}
	ALBEDO = c;
	EMISSION = c * emit;
	ROUGHNESS = wn.y > 0.5 ? 0.9 : 0.7;
	METALLIC = 0.05;
}
