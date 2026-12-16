shader_type spatial;
// Щупальца и ротовые «ленты» медузы: волнами колышутся в воде, к концу тают.
render_mode cull_disabled, depth_draw_never, unshaded, blend_add;

uniform vec4 tint : source_color = vec4(1.0, 0.6, 0.9, 1.0);
uniform float glow = 1.0;

void vertex() {
	float ph = COLOR.r * 6.28 + MODEL_MATRIX[3].x * 1.3;
	float d = UV.y;
	float amp = d * d;
	VERTEX.x += sin(TIME * 2.2 + d * 7.0 + ph) * 0.22 * amp;
	VERTEX.z += cos(TIME * 1.7 + d * 6.0 + ph) * 0.16 * amp;
}

void fragment() {
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	float fade = (1.0 - UV.y) * (0.4 + 0.6 * across);
	ALBEDO = tint.rgb * fade * 0.9 * glow;
	ALPHA = fade;
}
