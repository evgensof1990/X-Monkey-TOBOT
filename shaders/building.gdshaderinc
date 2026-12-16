// Общая часть шейдера домов (building.gdshader и building_fade.gdshader).
#include "res://shaders/noise.gdshaderinc"

uniform float fade = 1.0;
uniform vec4 wall : source_color = vec4(0.55, 0.32, 0.24, 1.0);
uniform vec4 roof : source_color = vec4(0.2, 0.2, 0.21, 1.0);
uniform vec4 glass : source_color = vec4(0.08, 0.11, 0.14, 1.0);
uniform int style = 0;   // 0 кирпич, 1 бетонные панели, 2 стеклянный офис, 3 камень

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
	float dist = length(VERTEX);
	float detail = clamp(1.0 - dist / 70.0, 0.25, 1.0);
	vec3 c;
	float rough = 0.85;
	float metal = 0.0;
	vec3 emit = vec3(0.0);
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
		} else if (style == 1) {
			float pu = fract(u / 3.2);
			float pv = fract((y - 2.6) / 2.3);
			if (pu < 0.012 || pv < 0.02) c *= 0.72;
			c *= 0.92 + 0.12 * hash(floor(vec2(u / 3.2, y / 2.3)) + seed);
		} else if (style == 3) {
			float row = floor(y / 0.55);
			float uu = u / 1.3 + 0.37 * mod(row, 3.0);
			c *= 0.9 + 0.16 * hash(vec2(floor(uu), row) + seed);
			if (fract(uu) < 0.02 || fract(y / 0.55) < 0.04) c *= mix(1.0, 0.78, detail);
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
				// переплёт рамы
				if (!office && abs(fu - 0.5) < 0.012) { c = vec3(0.75); rough = 0.6; metal = 0.0; }
				if (r < 0.2 && !office) {
					// жалюзи / шторы
					c = vec3(0.78, 0.74, 0.64);
					rough = 0.7;
					metal = 0.0;
				} else if (r > 0.9) {
					emit = vec3(1.0, 0.82, 0.5) * 0.35;
					c = vec3(0.5, 0.42, 0.3);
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
				if (fu2 > 0.68 && fu2 < 0.88 && y < 1.9) {
					c = vec3(0.16, 0.12, 0.1);   // дверь
					rough = 0.5;
					metal = 0.1;
				}
				if (rs > 0.55 && y > 0.6 && y < 1.6) {
					emit = vec3(1.0, 0.9, 0.7) * 0.12;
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
	ALBEDO = c;
	EMISSION = emit;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.5;
#ifdef FADE
	ALPHA = fade;
#endif
}
