shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
#include "res://shaders/car_common.gdshaderinc"

void vertex() {
	lp = VERTEX;
	vec3 v = VERTEX;
	dent_k = car_vertex(v);
	VERTEX = v;
}

// трещины: рёбра ячеек Вороного
float cracks(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	float a = 8.0, b = 8.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y));
		vec2 o = vec2(h3(vec3(i + g, 1.0)), h3(vec3(i + g, 5.0)));
		float d = length(g + o - f);
		if (d < a) { b = a; a = d; } else if (d < b) b = d;
	}
	return 1.0 - smoothstep(0.0, 0.06, b - a);
}

void fragment() {
	vec4 t = texture(albedo_tex, UV) * albedo;
	vec3 c = mix(t.rgb, vec3(0.015, 0.02, 0.025), is_glass);
	float a = mix(t.a, 0.72, is_glass);
	vec3 q = lp / uv_s;
	float br = max(smoothstep(0.3, 0.7, state.x), smoothstep(0.1, 0.4, dent_k)) * is_glass;
	if (br > 0.0) {
		float cr = max(cracks(q.xy * 9.0 + q.z * 5.0), cracks(q.zy * 5.0 + 3.0) * 0.8) * br;
		c = mix(c, vec3(0.75), cr);
		a = max(a, cr * 0.95);
		a = max(a, 0.72 + 0.1 * br);
	}
	ALBEDO = c;
	ALPHA = a;
	ROUGHNESS = mix(roughness, 0.04, is_glass);
	METALLIC = metallic * (1.0 - is_glass);
	SPECULAR = 0.7;
	EMISSION = emission * texture(emission_tex, UV).rgb;
}
