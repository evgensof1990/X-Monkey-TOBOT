shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/car_common.gdshaderinc"

void vertex() {
	lp = VERTEX;
	vec3 v = VERTEX;
	dent_k = car_vertex(v);
	VERTEX = v;
}

void fragment() {
	vec4 t = texture(albedo_tex, UV) * albedo;
	vec3 c = t.rgb;
	vec4 mr = texture(mr_tex, UV);
	float rough = roughness * mr.g;
	float metal = metallic * mr.b;
	vec3 q = lp / uv_s;
	vec4 n = texture(noise_t, q.zy * 0.33 + state.w);
	vec4 n2 = texture(noise_t, q.xz * 0.5 + state.w * 1.7);
	float coat = 0.0;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = 1.0;
	if (is_paint > 0.5) {
		c = paint.rgb;
		metal = 0.35;
		rough = 0.38;
		coat = 1.0;
		// царапины: сперва светлый грунт, в глубине голый металл
		float dmg = state.x;
		float scr = smoothstep(0.90 - 0.35 * max(dent_k, dmg * 0.35), 1.0, n.a * 0.75 + n2.b * 0.35);
		scr = max(scr * step(0.03, dmg), smoothstep(0.35, 0.8, dent_k * (0.55 + n.b * 0.9)));
		c = mix(c, mix(vec3(0.42, 0.40, 0.38), vec3(0.20, 0.19, 0.19), n.g), scr * 0.9);
		rough = mix(rough, 0.62, scr);
		metal = mix(metal, 0.75, scr);
		coat *= 1.0 - scr;
	}
	// пыль и грязь снизу
	float low = smoothstep(1.0, 0.1, q.y);
	float dirt = clamp(state.y * (0.25 + 1.4 * low) * (0.35 + 1.0 * n.g), 0.0, 0.92);
	c = mix(c, vec3(0.26, 0.21, 0.155) * (0.7 + 0.5 * n2.g), dirt);
	rough = mix(rough, 0.9, dirt);
	metal *= 1.0 - dirt;
	coat *= 1.0 - dirt;
	// копоть от сильных ударов
	c *= 1.0 - 0.45 * smoothstep(0.6, 1.0, state.x) * n.r;
	// мокрая машина блестит
	rough = mix(rough, rough * 0.35, state.z);
	c *= 1.0 - 0.25 * state.z;
	ALBEDO = c;
	ROUGHNESS = clamp(rough, 0.03, 1.0);
	METALLIC = metal;
	SPECULAR = 0.5;
	CLEARCOAT = coat;
	CLEARCOAT_ROUGHNESS = 0.05;
	EMISSION = emission * texture(emission_tex, UV).rgb * (1.0 - step(0.85, state.x));
	AO = 1.0 - 0.3 * dent_k;
}
