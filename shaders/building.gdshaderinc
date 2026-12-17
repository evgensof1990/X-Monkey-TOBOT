// Общая часть шейдера домов (building.gdshader и building_fade.gdshader).
#include "res://shaders/noise.gdshaderinc"

uniform float fade = 1.0;
uniform vec4 wall : source_color = vec4(0.55, 0.32, 0.24, 1.0);
uniform vec4 roof : source_color = vec4(0.2, 0.2, 0.21, 1.0);
uniform vec4 glass : source_color = vec4(0.08, 0.11, 0.14, 1.0);
uniform int style = 0;   // 0 кирпич, 1 бетонные панели, 2 стеклянный офис, 3 камень
// Режим «Максимум»: dusk — вечер (горит больше окон и витрин, ярче), bump — рельеф
// (швы кирпича, утопленные окна, карнизы) через наклон нормали по «высоте» узора.
uniform float dusk = 0.0;
uniform float bump = 0.0;
uniform float wet = 0.0;

varying vec3 wp;
varying vec3 wn;
varying float seed;

// Хеш без sin(): sin больших чисел на видеокартах неточен, и окна «рябили» по пикселям.
float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

// Рельеф без текстуры нормалей: наклоняем нормаль по производным «высоты» h на экране
// (метод «surface gradient»). pos и n — в пространстве камеры.
vec3 bump_normal(vec3 n, vec3 pos, float h) {
	vec3 dpdx = dFdx(pos);
	vec3 dpdy = dFdy(pos);
	vec3 r1 = cross(dpdy, n);
	vec3 r2 = cross(n, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	return normalize(abs(det) * n - grad);
}

// Плавный шов: 0 на шве, 1 в середине кирпича/панели (плавно — чтобы рельеф не «искрил»).
float groove(float f, float w) { return smoothstep(0.0, w, min(f, 1.0 - f)); }

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	seed = hash(NODE_POSITION_WORLD.xz * 0.37) * 100.0;
}

void fragment() {
	float dist = length(VERTEX);
	float detail = clamp(1.0 - dist / 70.0, 0.25, 1.0);
	vec3 c;
	float rough = 0.85;
	float metal = 0.0;
	vec3 emit = vec3(0.0);
	float hgt = 0.0;    // «высота» узора в метрах: швы и окна — вглубь
	if (wn.y > 0.5) {
		// крыша: битум с гравием и швами
		float n = noise3(wp * 0.9);
		c = roof.rgb * (0.75 + 0.5 * n) * (0.9 + 0.2 * hash(floor(wp.xz * 6.0)));
		vec2 t = fract(wp.xz / 3.0);
		if (t.x < 0.02 || t.y < 0.02) c *= 0.8;
		rough = 0.95;
	} else if (wn.y < -0.5) {
		c = wall.rgb * 0.5;
	} else {
		float u = abs(wn.x) > 0.5 ? wp.z : wp.x;
		float y = wp.y;
		float n = fbm3(wp * 0.6, 3);
		c = wall.rgb * (0.85 + 0.3 * n);
		// фактура стены
		if (style == 0) {
			float bh = 0.2;
			float row = floor(y / bh);
			float uu = u / 0.5 + 0.5 * mod(row, 2.0);
			float id = hash(vec2(floor(uu), row) + seed);
			c *= 0.88 + 0.24 * id;
			float mortar = max(step(fract(uu), 0.07), step(fract(y / bh), 0.14));
			c = mix(c, vec3(0.62, 0.6, 0.56), mortar * 0.55 * detail);
			hgt += 0.012 * groove(fract(uu), 0.06) * groove(fract(y / bh), 0.12);
		} else if (style == 1) {
			float pu = fract(u / 3.2);
			float pv = fract((y - 2.6) / 2.3);
			if (pu < 0.012 || pv < 0.02) c *= 0.72;
			hgt += 0.02 * groove(pu, 0.025) * groove(pv, 0.04);
			c *= 0.92 + 0.12 * hash(floor(vec2(u / 3.2, y / 2.3)) + seed);
		} else if (style == 3) {
			float row = floor(y / 0.55);
			float uu = u / 1.3 + 0.37 * mod(row, 3.0);
			c *= 0.9 + 0.16 * hash(vec2(floor(uu), row) + seed);
			if (fract(uu) < 0.02 || fract(y / 0.55) < 0.04) c *= mix(1.0, 0.78, detail);
			hgt += 0.015 * groove(fract(uu), 0.04) * groove(fract(y / 0.55), 0.08);
		}
		float ground = 2.6;
		float fh = 2.3;
		if (y > ground) {
			float fu = fract(u / 1.6);
			float fv = fract((y - ground) / fh);
			float cell = floor(u / 1.6) + floor((y - ground) / fh) * 7.0 + seed;
			float r = hash(vec2(cell, seed));
			bool office = style == 2;
			vec2 wu = office ? vec2(0.04, 0.96) : vec2(0.24, 0.76);
			vec2 wv = office ? vec2(0.14, 0.96) : vec2(0.3, 0.82);
			bool win = fu > wu.x && fu < wu.y && fv > wv.x && fv < wv.y;
			bool frame = fu > wu.x - 0.035 && fu < wu.y + 0.035 && fv > wv.x - 0.04 && fv < wv.y + 0.03;
			if (office) {
				c = mix(c, c * 0.55, step(fv, 0.14));
			}
			// окно утоплено в стену: плавный откос по краю проёма
			hgt -= 0.1 * smoothstep(0.0, 0.04, min(fu - wu.x + 0.035, wu.y + 0.035 - fu)) * smoothstep(0.0, 0.05, min(fv - wv.x + 0.04, wv.y + 0.03 - fv));
			if (frame && !win) {
				c = office ? vec3(0.2, 0.22, 0.24) : vec3(0.78, 0.76, 0.72) * (style == 0 ? 0.95 : 0.8);
			}
			// подоконник
			if (!office && fu > wu.x - 0.06 && fu < wu.y + 0.06 && fv > wv.x - 0.08 && fv < wv.x - 0.035) {
				c = vec3(0.72, 0.7, 0.66);
			}
			if (win) {
				c = glass.rgb * (0.8 + 0.4 * r);
				rough = 0.22;
				metal = 0.6;
				if (bump > 0.0) { c *= 0.6; rough = 0.08; metal = 0.0; }   // стекло — не металл: отражает по Френелю
				// переплёт рамы
				if (!office && abs(fu - 0.5) < 0.012) { c = vec3(0.75); rough = 0.6; metal = 0.0; }
				if (r < 0.2 && !office) {
					// жалюзи / шторы
					c = vec3(0.78, 0.74, 0.64);
					rough = 0.7;
					metal = 0.0;
				} else if (r > mix(0.9, 0.66, dusk)) {
					// горящее окно: тёплый свет квартир, иногда холодный — офисы и телевизоры
					vec3 lc = hash(vec2(cell, seed + 9.0)) > 0.8 ? vec3(0.7, 0.85, 1.0) : vec3(1.0, 0.78, 0.45);
					emit = lc * mix(0.35, 0.45 + 0.4 * hash(vec2(seed, cell)), dusk) * (0.75 + 0.25 * smoothstep(0.0, 0.5, fv));
					c = mix(vec3(0.5, 0.42, 0.3), vec3(0.3, 0.2, 0.12), dusk);
					emit *= mix(vec3(1.0), vec3(1.0, 0.75, 0.45), dusk);
					metal = 0.2;
				}
			}
			// межэтажный карниз у камня и бетона
			if ((style == 1 || style == 3) && fv < 0.035) c *= 0.75;
			// потёки грязи под окнами
			float streak = smoothstep(0.55, 0.85, noise3(vec3(u * 2.5, y * 0.25, seed)));
			if (!win) c *= 1.0 - 0.18 * streak;
		} else {
			// первый этаж: витрины, маркизы, тёмный цоколь
			float fu2 = fract(u / 3.2);
			float shop = floor(u / 3.2);
			float rs = hash(vec2(shop, seed + 3.0));
			if (y < 0.35) {
				c = vec3(0.22, 0.21, 0.2) * (0.9 + 0.2 * n);
			} else if (y < 2.0 && fu2 > 0.08 && fu2 < 0.92) {
				c = glass.rgb * 1.2;
				rough = 0.2;
				metal = 0.55;
				if (bump > 0.0) { rough = 0.08; metal = 0.0; }
				if (fu2 > 0.68 && fu2 < 0.88 && y < 1.9) {
					c = vec3(0.16, 0.12, 0.1);   // дверь
					rough = 0.5;
					metal = 0.1;
				}
				if (rs > mix(0.55, 0.25, dusk) && y > 0.6 && y < 1.6) {
					emit = vec3(1.0, 0.7 + 0.15 * rs, 0.4 + 0.2 * rs) * mix(0.12, 0.4, dusk) * (0.7 + 0.6 * smoothstep(1.6, 0.6, y));
					c = mix(c, vec3(0.2, 0.15, 0.1), dusk);
				}
			} else if (y > 2.02 && y < 2.45) {
				// маркиза: полоски цвета магазина
				vec3 aw = rs < 0.25 ? vec3(0.45, 0.06, 0.06) : (rs < 0.5 ? vec3(0.06, 0.24, 0.12) : (rs < 0.75 ? vec3(0.08, 0.1, 0.28) : vec3(0.1)));
				c = mix(aw, vec3(0.85), step(0.5, fract(u * 2.0)) * 0.35 * step(0.5, rs));
				rough = 0.9;
			}
			// грязь у земли
			c *= 1.0 - 0.3 * smoothstep(1.2, 0.0, y) * (0.5 + n);
		}
	}
	// после дождя: стены темнее у земли, всё чуть глянцевее
	float damp = wet * (0.35 + 0.65 * smoothstep(1.5, 0.0, wp.y));
	c *= 1.0 - 0.3 * damp;
	rough = mix(rough, rough * 0.55, damp);
	if (bump > 0.0) NORMAL = bump_normal(NORMAL, VERTEX, hgt * bump * detail);
	ALBEDO = c;
	EMISSION = emit;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.5;
#ifdef FADE
	ALPHA = fade;
#endif
}
