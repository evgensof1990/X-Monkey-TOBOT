shader_type spatial;
render_mode cull_back, diffuse_burley;
// Вся земля мира одним материалом. Дороги, разметка, тротуары, рельсовая насыпь,
// аэродром и причал считаются по мировым координатам, материалы — PBR-текстуры
// (цвет, шероховатость, нормали), пятна и износ — процедурный шум.

uniform sampler2D asphalt_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D concrete_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D concrete_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_a : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_a : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D gravel_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;

uniform vec4 roads[24];
uniform float road_w[24];
uniform int road_n = 0;
uniform vec4 rail_rect;     // центр, половина размера
uniform float rail_r = 60.0;
uniform vec4 runway;
uniform vec4 apron;
uniform vec4 quay;
uniform vec4 city;          // x0 z0 x1 z1
uniform vec4 stunt;         // асфальтовая площадка для трюков
uniform vec4 lot;           // парковка у мастерской
uniform float green_block[20];
uniform float water_y = -2.6;
uniform float wet : hint_range(0, 1) = 0.35;
uniform bool deck = false;  // мост: всегда дорога

varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

float rectd(vec4 r, vec2 p) {  // расстояние: <0 внутри
	vec2 a = max(r.xy - p, p - r.zw);
	return length(max(a, 0.0)) + min(max(a.x, a.y), 0.0);
}
float line(float d, float w, float aa) { return 1.0 - smoothstep(w - aa, w + aa, abs(d)); }

void fragment() {
	vec2 p = wp.xz;
	float px = max(fwidth(p.x) + fwidth(p.y), 0.003);
	vec4 nz = texture(noise_t, p * 0.004);
	vec4 n2 = texture(noise_t, p * 0.031);
	vec4 n3 = texture(noise_t, p * 0.17);

	// --- природа: трава, лесная подстилка, песок, скала
	vec2 gp = p * 0.33;
	vec4 g1 = texture(grass_a, gp);
	vec4 g2 = texture(grass_a, mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 0.071);
	vec3 c = g1.rgb * mix(vec3(0.75), g2.rgb * 3.0, 0.55);
	c *= mix(vec3(0.72, 0.85, 0.66), vec3(1.22, 1.10, 0.86), nz.r);
	float rough = mix(0.82, 0.95, g1.a);
	vec3 nm = texture(grass_n, gp).rgb;
	float nk = 0.9;
	float dirt_k = smoothstep(0.52, 0.66, nz.g * 0.55 + n2.g * 0.3 + n3.b * 0.2);
	vec4 dt = texture(dirt_a, p * 0.3);
	c = mix(c, dt.rgb * (0.7 + 0.6 * n2.r), dirt_k * 0.85);
	float slope = 1.0 - wn.y;
	float rk = smoothstep(0.12, 0.25, slope + (n2.g - 0.5) * 0.12) * smoothstep(1.5, 5.0, wp.y);
	if (rk > 0.0) {
		vec2 rp = abs(wn.x) > abs(wn.z) ? wp.zy : wp.xy;
		vec4 r1 = mix(texture(rock_a, rp * 0.09), texture(rock_a, p * 0.07), smoothstep(0.4, 0.8, wn.y));
		c = mix(c, r1.rgb * 1.5 * (0.7 + 0.6 * nz.g), rk);
		rough = mix(rough, r1.a, rk);
		nm = mix(nm, texture(rock_n, rp * 0.09).rgb, rk);
		nk = mix(nk, 1.6, rk);
	}
	float sk = 1.0 - smoothstep(-0.9, -0.25, wp.y + (n2.g - 0.5) * 0.9);
	if (sk > 0.0) {
		vec4 s1 = texture(sand_a, p * 0.16);
		c = mix(c, s1.rgb * (0.85 + 0.3 * n2.r), sk);
		rough = mix(rough, s1.a, sk);
		nm = mix(nm, texture(sand_n, p * 0.16).rgb, sk);
	}
	// мокрая полоса у воды
	float shore = smoothstep(0.75, 0.0, wp.y - water_y);
	c *= mix(1.0, 0.5, shore);
	rough = mix(rough, 0.25, shore * step(water_y - 0.1, wp.y));

	// --- всё построенное
	float built = smoothstep(-1.2, -0.25, wp.y);
	float pave = 0.0;     // бетон
	float asph = 0.0;
	vec3 paint = vec3(0.0);
	float pk = 0.0;       // сколько краски
	float curb = 0.0;
	float gutter = 0.0;
	if (built > 0.0 || deck) {
		float worn = 0.45 + 0.55 * smoothstep(0.35, 0.6, n3.g * 0.6 + n3.b * 0.5);
		// дороги
		float rd = 1e5;
		int hits = 0;
		vec2 lp = vec2(0.0);  // поперёк, вдоль
		float hw = 7.0;
		float along_end = 0.0;
		for (int i = 0; i < road_n; i++) {
			vec4 r = roads[i];
			float w = road_w[i];
			vec2 a = max(r.xy - p, p - r.zw);
			float d = length(max(a, 0.0)) - w;
			if (d < rd) rd = d;
			if (d < 0.0) {
				bool vert = r.x == r.z;
				float across = vert ? p.x - r.x : p.y - r.y;
				hits++;
				lp = vec2(across, vert ? p.y : p.x);
				hw = w;
			}
		}
		float cd = rectd(city, p);
		bool in_city = cd < 0.0;
		float rw = rectd(runway, p);
		float ap = rectd(apron, p);
		float qd = rectd(quay, p);
		float st = min(rectd(stunt, p), rectd(lot, p));
		// тротуары и дворы
		if (in_city || (cd < 7.0 + 3.6 && rd < 3.6)) {
			float sw = 1.0 - smoothstep(3.55, 3.65, rd);
			vec2 blk = floor((p - city.xy) / 80.0);
			int bi = clamp(int(blk.x), 0, 3) + clamp(int(blk.y), 0, 4) * 4;
			float yard = 1.0 - green_block[bi];
			if (!in_city) yard = 0.0;
			pave = max(sw, yard);
			curb = (1.0 - smoothstep(0.26, 0.30, rd)) * step(0.0, rd);
			gutter = smoothstep(0.55, 0.0, abs(rd));
		}
		// обочина загородных дорог
		float shoulder = (1.0 - smoothstep(0.3, 1.8 + 1.5 * n2.g, rd)) * (1.0 - pave);
		c = mix(c, texture(gravel_a, p * 0.5).rgb * 1.1, shoulder * 0.9);
		rough = mix(rough, 0.9, shoulder);
		pave = max(pave, 1.0 - smoothstep(-0.05, 0.05, min(qd, ap)));
		if (rd < 0.0) pave = 0.0;
		asph = 1.0 - smoothstep(-0.03, 0.03, min(rd, min(rw, st)));
		// трава пробивается на краю полосы
		asph *= 1.0 - step(0.0, rw - 0.0) * 0.0;

		// --- разметка
		if (hits == 1) {
			float ax = abs(lp.x);
			float near_x = 1e5;
			for (int i = 0; i < road_n; i++) {
				vec4 r = roads[i];
				bool v = r.x == r.z;
				bool mine = (v ? p.x - r.x : p.y - r.y) == lp.x && rectd(vec4(r.xy - road_w[i], r.zw + road_w[i]), p) < 0.0;
				if (!mine) near_x = min(near_x, rectd(vec4(r.xy - road_w[i], r.zw + road_w[i]), p));
			}
			bool big = hw > 6.0;
			float open = smoothstep(7.0, 7.1, near_x);
			float white = 0.0;
			float dash = step(fract(lp.y / 8.0), 0.45);
			if (big) {
				white = max(white, line(ax - 0.14, 0.06, px * 0.5) * open);
				white = max(white, line(ax - 4.3, 0.05, px * 0.5) * open * step(fract(lp.y / 2.0), 0.5));
				// места у тротуара
				if (ax > 4.3 && ax < 6.9) white = max(white, line(mod(lp.y, 6.5) - 3.25, 0.05, px * 0.5) * open);
				// «зебра» и стоп-линия
				if (near_x > 1.2 && near_x < 4.4) white = max(white, step(fract(lp.x / 1.1 + 0.25), 0.5));
				if (near_x > 5.2 && near_x < 5.65 && ax < 4.3) white = max(white, step(0.3, ax));
			} else {
				white = max(white, line(ax, 0.07, px * 0.5) * dash * open);
				white = max(white, line(ax - hw + 0.5, 0.07, px * 0.5) * smoothstep(0.5, 0.6, near_x));
			}
			paint = vec3(0.78, 0.78, 0.74);
			pk = white * worn;
		}
		// взлётная полоса
		if (rw < 0.0) {
			float ax = p.x - (runway.x + runway.z) * 0.5;
			float a0 = p.y - runway.y;
			float a1 = runway.w - p.y;
			float e = min(a0, a1);
			float w = line(ax, 0.45, px * 0.5) * step(fract(p.y / 50.0), 0.6) * step(50.0, e);
			w = max(w, line(abs(ax) - 18.0, 0.45, px * 0.5));
			if (e > 8.0 && e < 38.0) w = max(w, step(fract(abs(ax) / 3.0), 0.55) * step(1.2, abs(ax)) * step(abs(ax), 16.0));
			if (e > 80.0 && e < 110.0) w = max(w, step(5.0, abs(ax)) * step(abs(ax), 9.0));
			paint = vec3(0.82); pk = w * worn;
			// следы шин
			c *= 1.0;
		}
		// перрон: жёлтые линии
		if (ap < 0.0 && rw > 0.0) {
			float w = line(p.y - 25.0, 0.12, px * 0.5);
			w = max(w, line(p.x - apron.x - 30.0, 0.12, px * 0.5));
			paint = vec3(0.85, 0.62, 0.08); pk = w * worn;
		}
		if (qd < 0.0) {
			float w = step(quay.w - p.y, 1.0) * step(0.5, fract((p.x + p.y) * 0.5));
			paint = vec3(0.85, 0.6, 0.06); pk = w * worn;
		}
		if (st < 0.0) {
			float w = line(st + 0.6, 0.12, px * 0.5);
			paint = vec3(0.8); pk = w * worn;
		}
		// бетонные плиты / тротуарная плитка
		if (pave > 0.0) {
			bool big_slab = qd < 0.0 || ap < 0.0;
			float sz = big_slab ? 6.0 : 0.6;
			vec4 k1 = texture(concrete_a, p * 0.22);
			vec3 cc = k1.rgb * (big_slab ? 0.95 : 0.9) * (0.8 + 0.4 * n2.r);
			vec2 cell = floor(p / sz);
			cc *= 0.9 + 0.2 * fract(sin(dot(cell, vec2(12.98, 78.23))) * 43758.5);
			vec2 f = abs(fract(p / sz) - 0.5) * sz;
			float seam = smoothstep(sz * 0.5 - 0.012 - px * 0.5, sz * 0.5, max(f.x, f.y));
			cc *= 1.0 - 0.45 * seam * clamp(0.05 / px, 0.0, 1.0);
			if (curb > 0.0) cc = mix(cc, k1.rgb * 1.25, curb);
			// пятна и подтёки
			cc *= 1.0 - 0.35 * smoothstep(0.62, 0.8, n3.r * 0.5 + n2.b * 0.5);
			c = mix(c, cc, pave * built);
			rough = mix(rough, k1.a, pave * built);
			nm = mix(nm, texture(concrete_n, p * 0.22).rgb, pave * built);
			nk = mix(nk, 0.8, pave * built);
		}
		if (asph > 0.0) {
			vec4 a1 = texture(asphalt_a, p * 0.42);
			vec3 ac = a1.rgb * 1.9 * (0.95 + 0.5 * (n2.r - 0.3));
			// колеи темнее, заплатки, трещины
			float lane = hits == 1 ? abs(abs(abs(lp.x) - 2.3) - 0.85) : 2.0;
			ac *= 1.0 - 0.22 * smoothstep(0.55, 0.0, lane);
			float crack = smoothstep(0.965, 0.985, texture(noise_t, p * 0.045).a) * step(0.5, nz.g + 0.05);
			ac *= 1.0 - 0.6 * crack;
			vec2 pc = floor(p / 9.0);
			float ph = fract(sin(dot(pc, vec2(41.3, 17.7))) * 9731.1);
			vec2 pf = fract(p / 9.0);
			if (ph > 0.84 && pf.x > 0.2 && pf.x < 0.5 + 0.3 * fract(ph * 31.0) && pf.y > 0.3 && pf.y < 0.7) ac *= 0.72;
			float ar = a1.a;
			if (rw < 0.0) {
				float e = min(p.y - runway.y, runway.w - p.y);
				float ax = abs(p.x - (runway.x + runway.z) * 0.5);
				ac = mix(ac * 1.25, ac * 0.55, smoothstep(9.0, 2.0, ax) * smoothstep(200.0, 90.0, e) * (0.4 + 0.6 * n3.g));
			}
			ac = mix(ac, paint, pk);
			ar = mix(ar, 0.55, pk);
			// лужи после дождя: почти зеркало
			float pud = smoothstep(0.55, 0.62, n2.g * 0.62 + nz.b * 0.18 + gutter * 0.16) * wet * 1.6 * step(rw + 0.0, 1e5);
			pud = clamp(pud, 0.0, 1.0) * (1.0 - pk * 0.5);
			ac *= mix(1.0, 0.45, pud);
			ar = mix(ar * mix(1.0, 0.8, wet), 0.03, pud);
			c = mix(c, ac, asph * max(built, float(deck)));
			rough = mix(rough, ar, asph);
			nm = mix(nm, texture(asphalt_n, p * 0.42).rgb, asph);
			nk = mix(nk, 1.1 * (1.0 - pud), asph);
		} else if (pk > 0.0) {
			c = mix(c, paint, pk);
		}
		// рельсы: щебень и шпалы
		vec2 q = abs(p - rail_rect.xy) - (rail_rect.zw - rail_r);
		float rl = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - rail_r;
		float ar = abs(rl);
		if (ar < 4.0 && asph < 0.5) {
			float bal = 1.0 - smoothstep(2.2, 2.6 + n2.g, ar);
			vec3 gc = texture(gravel_a, p * 0.55).rgb * (0.75 + 0.4 * n2.r) * mix(vec3(1.0), vec3(0.95, 0.72, 0.55), smoothstep(1.3, 0.4, abs(ar - 0.76)) * 0.6);
			float al = q.x > 0.0 && q.y > 0.0 ? atan(q.y, q.x) * rail_r : (q.x > q.y ? p.y : p.x);
			float sl = step(fract(al / 0.65), 0.38) * step(ar, 1.3);
			vec3 wc = texture(concrete_a, p * 0.4).rgb * 0.62;
			gc = mix(gc, wc, sl);
			c = mix(c, gc, bal * built);
			rough = mix(rough, 0.9, bal);
		}
	}
	ALBEDO = c;
	ROUGHNESS = clamp(rough, 0.03, 1.0);
	SPECULAR = 0.45;
	// нормаль текстуры -> мир (земля почти горизонтальна)
	vec3 tn = nm * 2.0 - 1.0;
	tn.xy *= nk * clamp(1.0 - px * 1.5, 0.15, 1.0);
	vec3 w = normalize(wn + vec3(tn.x, 0.0, -tn.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(w, 0.0)).xyz);
	AO = mix(1.0, 0.75, gutter * 0.6);
	AO_LIGHT_AFFECT = 0.3;
}
