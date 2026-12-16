shader_type spatial;
// Купол медузы: полупрозрачный, светится по краям, ритмично «дышит».
render_mode cull_disabled, depth_draw_never, specular_schlick_ggx;

uniform vec4 tint : source_color = vec4(1.0, 0.55, 0.85, 1.0);
uniform float glow = 1.0;

varying float rim_k;

void vertex() {
	float ph = MODEL_MATRIX[3].x * 1.3 + MODEL_MATRIX[3].y * 0.7;
	float p = sin(TIME * 3.0 + ph);
	float low = clamp(1.0 - VERTEX.y / 0.45, 0.0, 1.0);
	VERTEX.xz *= 1.0 + p * 0.12 * low;
	VERTEX.y *= 1.0 - p * 0.08;
	rim_k = low;
}

void fragment() {
	float fr = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	ALBEDO = tint.rgb * 0.6;
	EMISSION = tint.rgb * (0.25 + fr * 1.6 + rim_k * rim_k * 0.8) * glow;
	ALPHA = clamp(0.18 + fr * 0.65 + rim_k * 0.15, 0.0, 0.9);
	ROUGHNESS = 0.15;
	SPECULAR = 0.9;
}
