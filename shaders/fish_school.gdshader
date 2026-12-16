shader_type spatial;
// Рыбки стаи (MultiMesh): виляют хвостом, окраска по узору стаи.
// INSTANCE_CUSTOM: rgb — основной цвет, a — узор (0 серебро, 1/3 полоски-клоун, 2/3 жёлтый с тёмным хвостом, 1 неоновая полоса).
// COLOR вершины: r — брюшко, b — плавники.
render_mode cull_disabled;

varying vec3 lp;
varying vec3 vc;
varying vec4 ic;

void vertex() {
	lp = VERTEX;
	vc = COLOR.rgb;
	ic = INSTANCE_CUSTOM;
	float k = clamp((VERTEX.z + 0.2) / 0.44, 0.0, 1.0);
	float ph = float(INSTANCE_ID) * 1.73;
	float spd = 13.0 + fract(ph) * 5.0;
	VERTEX.x += sin(TIME * spd + ph - VERTEX.z * 12.0) * 0.07 * k * k;
}

void fragment() {
	vec3 base = ic.rgb;
	int pat = int(ic.a * 3.0 + 0.5);
	float belly = vc.r;
	float fin = vc.b;
	vec3 back = base * 0.45;
	vec3 c = mix(base, back, smoothstep(0.02, 0.07, lp.y) * (1.0 - fin));
	c = mix(c, vec3(0.92, 0.95, 1.0), belly * (pat == 0 ? 0.9 : 0.55));
	if (pat == 1) {
		// клоун: белые полоски с тёмной окантовкой
		float s = abs(fract((lp.z + 0.2) * 4.2) - 0.5);
		float band = smoothstep(0.1, 0.07, s);
		float edge = smoothstep(0.13, 0.1, s) - band;
		c = mix(c, vec3(1.0), band * (1.0 - fin));
		c = mix(c, vec3(0.05), edge * (1.0 - fin));
		c = mix(c, vec3(0.08), fin * 0.35);
	} else if (pat == 2) {
		c = mix(c, vec3(0.1, 0.12, 0.25), fin);
	} else if (pat == 3) {
		float line = smoothstep(0.014, 0.006, abs(lp.y - 0.012));
		c = mix(c, vec3(0.2, 1.0, 1.0), line * (1.0 - fin));
		c = mix(c, base * 1.2, fin);
	} else {
		c = mix(c, base * 0.8, fin);
	}
	// глаз
	float e = length(vec2(lp.z + 0.155, lp.y - 0.012));
	if (abs(lp.x) > 0.004) {
		c = mix(c, vec3(0.95), smoothstep(0.016, 0.012, e));
		c = mix(c, vec3(0.02), smoothstep(0.01, 0.007, e));
	}
	ALBEDO = c;
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = base * fr * 0.35 + c * 0.08;
	METALLIC = pat == 0 ? 0.55 : 0.15;
	ROUGHNESS = 0.3;
	SPECULAR = 0.7;
}
