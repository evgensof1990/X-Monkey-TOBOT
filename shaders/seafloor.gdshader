shader_type spatial;
// Песчаное морское дно с рябью и бегущими бликами света («каустика»).
// Без instance uniform — работает и в режиме совместимости (планшеты).

uniform vec4 sand : source_color = vec4(0.56, 0.53, 0.42, 1.0);
uniform vec4 sand_dark : source_color = vec4(0.36, 0.37, 0.31, 1.0);
uniform float caustics = 0.45;

varying vec3 wp;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

// «ячейки» бликов: две сдвинутые сетки дают переливающийся узор
float cells(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d = 1.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = vec2(hash(i + g), hash(i + g + 7.3));
			o = 0.5 + 0.45 * sin(TIME * 0.9 + 6.28 * o);
			d = min(d, length(g + o - f));
		}
	}
	return d;
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float rip = sin(wp.x * 2.2 + noise(wp.xz * 0.6) * 4.0) * 0.5 + 0.5;
	vec3 c = mix(sand_dark.rgb, sand.rgb, 0.55 + 0.45 * noise(wp.xz * 0.35));
	c *= 0.84 + rip * 0.16;
	// тёмные пятна ила и зелёный налёт водорослей
	float silt = smoothstep(0.55, 0.8, noise(wp.xz * 0.08 + 3.0));
	c = mix(c, vec3(0.24, 0.28, 0.24), silt * 0.55);
	c = mix(c, c * 0.8, smoothstep(0.6, 0.9, noise(wp.xz * 1.3)));
	float cs = pow(1.0 - cells(wp.xz * 0.45), 6.0) + pow(1.0 - cells(wp.xz * 0.7 + 3.1), 6.0) * 0.6;
	ALBEDO = c;
	EMISSION = vec3(0.55, 0.85, 1.0) * cs * caustics;
	ROUGHNESS = 0.95;
}
