shader_type spatial;
render_mode cull_back;
// Дома. UV.x — номер окна вдоль стены, UV.y — номер этажа; COLOR.rgb — цвет стены,
// UV2.x — «зерно» дома, UV2.y — стиль. За стёклами настоящая глубина: комнаты
// рисуются приёмом interior mapping, поэтому при движении видны стены и потолок.

uniform sampler2D concrete_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D concrete_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;
uniform float night = 0.35;   // сколько окон горит

varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float groove(float f, float w) { return smoothstep(0.0, w, min(f, 1.0 - f)); }

vec3 room(vec2 f, vec3 rd, float r, out float lit) {
	// f — точка в окне (0..1), rd — луч внутрь (x вдоль стены, y вверх, z вглубь)
	float depth = 1.3;
	vec3 o = vec3(f, 0.0);
	vec3 inv = 1.0 / (rd + vec3(1e-4));
	vec3 t3 = vec3((step(0.0, rd.x) - o.x) * inv.x, (step(0.0, rd.y) - o.y) * inv.y, depth * inv.z);
	float t = min(t3.x, min(t3.y, t3.z));
	vec3 h = o + rd * t;
	vec3 wall = mix(vec3(0.62, 0.56, 0.48), vec3(0.45, 0.52, 0.56), step(0.5, fract(r * 7.0)));
	vec3 c = wall;
	if (t == t3.y) c = rd.y > 0.0 ? vec3(0.8) : vec3(0.30, 0.20, 0.13);
	else if (t == t3.z) {
		// мебель у задней стены: шкаф, картина
		float q = fract(r * 13.0);
		if (h.x > q * 0.6 && h.x < q * 0.6 + 0.28 && h.y < 0.62) c = vec3(0.26, 0.17, 0.10);
		if (abs(h.x - 0.75) < 0.1 && abs(h.y - 0.62) < 0.1) c = vec3(0.20, 0.30, 0.42);
	} else c *= 0.85;
	c *= mix(1.0, 0.45, h.z / depth);
	lit = smoothstep(1.3, 0.0, length(h - vec3(0.5, 0.95, 0.5))) * 1.6 + 0.35;
	return c;
}

void fragment() {
	float seed = UV2.x;
	int style = int(UV2.y + 0.5);
	float dist = length(VERTEX);
	float px = fwidth(UV.x) + fwidth(UV.y);
	float detail = clamp(1.6 - dist / 110.0, 0.0, 1.0);
	float u = abs(wn.x) > 0.5 ? wp.z : wp.x;
	float y = wp.y;
	vec2 tuv = abs(wn.y) > 0.5 ? wp.xz * 0.2 : vec2(u, -y) * 0.2;
	vec4 k = texture(concrete_a, tuv);
	vec3 kn = texture(concrete_n, tuv).rgb;
	vec4 nz = texture(noise_t, tuv * 0.16 + seed * 0.13);
	vec3 c = COLOR.rgb * (k.rgb * 1.75);
	float rough = k.a;
	float metal = 0.0;
	vec3 emit = vec3(0.0);
	float h = 0.0;
	float ao = 1.0;
	float spec = 0.4;

	if (wn.y > 0.5) {
		c *= 0.8 + 0.5 * (nz.g - 0.5);
		rough = 0.95;
	} else if (style < 20) {
		int st = style % 10;
		bool shop = style >= 10;
		// --- материал стены
		if (st == 0) {
			float row = floor(y / 0.085);
			float uu = u / 0.27 + 0.5 * mod(row, 2.0);
			float id = hash(vec2(floor(uu), row) + seed);
			float fine = clamp(1.0 - dist / 45.0, 0.0, 1.0);
			c *= 1.0 + (0.34 * id - 0.17) * fine;
			float g = groove(fract(uu), 0.07) * groove(fract(y / 0.085), 0.16);
			c = mix(c, mix(vec3(0.50, 0.47, 0.43), c, g), 0.75 * fine + 0.12);
			h += 0.5 * g * fine;
		} else if (st == 1) {
			float a = groove(fract(UV.x), 0.008) * groove(fract(UV.y), 0.012);
			c *= mix(0.72, 1.0, a);
			h += a;
		} else if (st == 3) {
			float row = floor(y / 0.5);
			float uu = u / 1.1 + 0.37 * mod(row, 3.0);
			c *= 0.9 + 0.2 * hash(vec2(floor(uu), row) + seed);
			float a = groove(fract(uu), 0.02) * groove(fract(y / 0.5), 0.04);
			c *= mix(0.72, 1.0, mix(1.0, a, detail));
			h += a * detail;
		}
		// потёки и копоть
		c *= 1.0 - 0.28 * smoothstep(0.5, 0.8, texture(noise_t, vec2(u * 0.11, y * 0.012 + seed)).g);
		c *= 1.0 - 0.3 * smoothstep(1.6, 0.0, y);

		// --- окна
		vec2 cell = floor(UV);
		vec2 f = fract(UV);
		float r = hash(cell + seed * 17.0);
		vec4 w = vec4(0.22, 0.78, 0.26, 0.84);
		if (st == 2) w = vec4(0.03, 0.97, 0.10, 0.97);
		if (shop) w = vec4(0.06, 0.94, 0.12, 0.74);
		if (st == 3 && !shop) w = vec4(0.28, 0.72, 0.18, 0.86);
		vec2 a = vec2(f.x - w.x, f.y - w.z);
		vec2 b = vec2(w.y - f.x, w.w - f.y);
		float in_d = min(min(a.x, b.x), min(a.y, b.y));
		float aa = max(px * 0.5, 0.002);
		float fr = st == 2 ? 0.0 : 0.035;
		float trim_k = smoothstep(-0.045 - aa, -0.045 + aa, in_d);
		float win = smoothstep(fr - aa, fr + aa, in_d);
		if (st != 2) {
			vec3 tc = st == 0 ? vec3(0.66, 0.63, 0.57) : c * 1.22;
			c = mix(c, tc, trim_k * (1.0 - win) * 0.85);
			h += 0.6 * trim_k;
			// тень от верхнего откоса
			ao *= 1.0 - 0.0 * trim_k;
		}
		float bar = st == 2 ? smoothstep(0.012 + aa, 0.012, abs(fract(f.x * 2.0) - 0.5) * 0.5) * 0.0 : smoothstep(0.014 + aa, 0.014, abs(f.x - 0.5));
		if (shop) bar = smoothstep(0.008 + aa, 0.008, abs(fract(f.x * 3.0) - 0.0 - step(0.5, fract(f.x * 3.0))) / 3.0);
		vec3 frame_c = st == 0 || shop ? vec3(0.06, 0.065, 0.07) : vec3(0.72);
		float edge = smoothstep(fr + 0.022 + aa, fr + 0.022, in_d);
		float fk = clamp(max(bar, edge), 0.0, 1.0) * win;
		if (win > 0.0) {
			vec3 V = -normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
			vec3 T = cross(vec3(0.0, 1.0, 0.0), wn);
			vec3 rd = vec3(dot(V, T) / 3.0, V.y / 3.2, max(-dot(V, wn), 0.02) / 3.0);
			float lit;
			vec3 rc = room(f, rd, r, lit);
			bool on = hash(cell * 1.7 + seed) < (shop ? 0.75 : night);
			vec3 lc = hash(cell + 3.3 + seed) > 0.75 ? vec3(0.78, 0.9, 1.0) : vec3(1.0, 0.74, 0.42);
			vec3 gl = rc * 0.10;
			vec3 ge = on ? rc * lc * lit * (shop ? 1.15 : 0.9) : vec3(0.0);
			// шторы
			float cu = r * 1.7;
			if (!shop && st != 2 && (f.x - w.x < 0.14 * cu || w.y - f.x < 0.14 * cu)) {
				float fold = 0.85 + 0.12 * sin(f.x * 90.0) * detail;
				gl = vec3(0.50, 0.46, 0.40) * fold * 0.5;
				ge *= 0.45 * fold;
			}
			if (st == 2) { gl *= 0.5; ge *= 0.6; gl += vec3(0.01, 0.022, 0.03); }
			// верх проёма затенён откосом
			float shade = smoothstep(0.0, 0.16, w.w - f.y);
			gl *= 0.4 + 0.6 * shade;
			c = mix(c, mix(gl, frame_c, fk), win);
			emit = ge * win * (1.0 - fk);
			rough = mix(rough, mix(0.04 + 0.05 * r, 0.5, fk), win);
			spec = mix(spec, 0.9, win * (1.0 - fk));
			h = mix(h, 0.3 * fk, win);
			kn = mix(kn, vec3(0.5, 0.5, 1.0), win);
			// стёкла чуть «гуляют», каждое под своим углом
			kn.xy += (vec2(r, fract(r * 17.0)) - 0.5) * 0.035 * win * (1.0 - fk);
			if (st == 2) metal = 0.0;
		}
		if (shop && f.y > 0.76 && f.y < 0.95) {
			// вывеска
			float s = hash(vec2(floor(UV.x / 2.0), seed));
			vec3 sc = s < 0.25 ? vec3(0.50, 0.05, 0.05) : (s < 0.5 ? vec3(0.03, 0.22, 0.14) : (s < 0.75 ? vec3(0.04, 0.10, 0.32) : vec3(0.06)));
			c = sc * (0.8 + 0.4 * nz.g);
			rough = 0.4;
			vec2 lt = vec2(fract(UV.x / 2.0) * 14.0, (f.y - 0.80) / 0.11);
			if (lt.y > 0.0 && lt.y < 1.0 && lt.x > 3.0 && lt.x < 11.0 && hash(floor(lt) + s) > 0.15) {
				float ch = step(0.2, fract(lt.x)) * step(0.3, hash(floor(vec2(lt.x * 4.0, lt.y * 4.0)) + s * 9.0) + step(fract(lt.x), 0.45));
				emit = vec3(1.0, 0.86, 0.6) * ch * 0.9;
			}
		}
	}
	// рельеф по «высоте»
	vec3 N = NORMAL;
	if (abs(wn.y) < 0.5) {
		vec3 dpx = dFdx(VERTEX); vec3 dpy = dFdy(VERTEX);
		vec3 r1 = cross(dpy, N); vec3 r2 = cross(N, dpx);
		float det = dot(dpx, r1);
		float hh = h * 0.012;
		vec3 g = sign(det) * (dFdx(hh) * r1 + dFdy(hh) * r2);
		N = normalize(abs(det) * N - g * detail);
		vec3 T = normalize((VIEW_MATRIX * vec4(cross(vec3(0.0, 1.0, 0.0), wn), 0.0)).xyz);
		vec3 B = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
		vec2 t2 = (kn.xy * 2.0 - 1.0) * 0.6;
		N = normalize(N + T * t2.x + B * t2.y);
	}
	NORMAL = N;
	ALBEDO = c;
	EMISSION = emit;
	ROUGHNESS = rough;
	SPECULAR = spec;
	METALLIC = metal;
	AO = ao;
}
