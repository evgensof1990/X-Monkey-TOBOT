shader_type spatial;
// Водоросли: качаются в течении (чем выше, тем сильнее).
render_mode cull_disabled;

uniform vec4 albedo : source_color = vec4(0.25, 0.6, 0.3, 1.0);
uniform float sway = 0.35;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float h = max(VERTEX.y, 0.0);
	VERTEX.x += sin(TIME * 1.3 + w.x * 0.7 + h * 0.6) * sway * h * 0.25;
	VERTEX.z += cos(TIME * 1.1 + w.z * 0.5 + h * 0.5) * sway * h * 0.12;
}

void fragment() {
	ALBEDO = albedo.rgb;
	ROUGHNESS = 0.7;
}
