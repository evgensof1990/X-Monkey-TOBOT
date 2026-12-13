// Текущая лава: яркие жилы, тёмная корка, медленное течение и пульсация жара.
shader_type spatial;
render_mode cull_back;
#include "res://shaders/noise.gdshaderinc"

uniform vec2 flow = vec2(0.18, 0.05);
uniform float scale = 0.35;
uniform float heat = 3.2;
uniform vec3 hot : source_color = vec3(1.0, 0.55, 0.08);
uniform vec3 warm : source_color = vec3(0.9, 0.16, 0.02);
uniform vec3 crust : source_color = vec3(0.08, 0.03, 0.025);

varying vec3 w_pos;

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = w_pos.xz * scale;
	float t = TIME;
	float n1 = fbm3(vec3(p + flow * t, t * 0.05), 5);
	float n2 = fbm3(vec3(p * 2.3 - flow * t * 1.7, 3.0 + t * 0.08), 4);
	float n = n1 * 0.65 + n2 * 0.35;
	float glow = smoothstep(0.38, 0.62, n);
	float veins = 1.0 - smoothstep(0.0, 0.06, abs(n2 - 0.5));
	vec3 col = mix(crust, warm, glow);
	col = mix(col, hot, smoothstep(0.6, 0.8, n) + veins * 0.6);
	float pulse = 0.85 + 0.15 * sin(t * 2.0 + n1 * 12.0);
	ALBEDO = col * 0.25;
	ROUGHNESS = mix(0.9, 0.4, glow);
	EMISSION = (mix(warm, hot, smoothstep(0.55, 0.8, n)) * glow + hot * veins * 0.8) * heat * pulse;
}
