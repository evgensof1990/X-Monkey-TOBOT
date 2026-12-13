shader_type spatial;
// Огненный шар взрыва: от бело-жёлтого ядра к оранжевому пламени и тёмному дыму.
// t — время жизни 0..1 (у каждого взрыва своё, задаётся через instance uniform).
render_mode unshaded, cull_back, depth_draw_never;

instance uniform float t = 0.0;
instance uniform float seed = 0.0;
uniform vec3 hot : source_color = vec3(1.0, 0.95, 0.6);
uniform vec3 mid : source_color = vec3(1.0, 0.38, 0.06);
uniform vec3 smoke : source_color = vec3(0.13, 0.11, 0.11);

varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	float n = sin(lp.x * 13.0 + seed + t * 9.0) * sin(lp.y * 11.0 - t * 7.0 + seed * 0.7) * sin(lp.z * 12.0 + t * 5.0);
	n = n * 0.5 + 0.5;
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float heat = clamp(1.25 - t * 1.7 + n * 0.45 - rim * 0.55, 0.0, 1.0);
	vec3 c = mix(smoke, mid, smoothstep(0.05, 0.45, heat));
	c = mix(c, hot, smoothstep(0.55, 1.0, heat));
	ALBEDO = c * (1.0 + heat * 2.2);
	ALPHA = clamp((1.0 - t) * 1.6, 0.0, 1.0) * (0.55 + 0.45 * n) * (1.0 - rim * 0.35);
}
