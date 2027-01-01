shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, diffuse_burley;
// Листва и хвоя: карточки с прозрачностью, качаются от ветра, солнце просвечивает
// их насквозь (subsurface scattering через BACKLIGHT).
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 glow_col : source_color = vec4(0.55, 0.60, 0.12, 1.0);
uniform float wind = 1.0;
varying float vr;
void vertex() {
	vec3 o = NODE_POSITION_WORLD + MODEL_MATRIX[3].xyz;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vr = fract(MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].z * 0.73);
	float k = COLOR.r * wind;
	VERTEX.x += sin(TIME * 1.3 + w.x * 0.35 + w.y * 0.5) * 0.10 * k;
	VERTEX.z += cos(TIME * 1.1 + w.z * 0.4 + w.y * 0.4) * 0.08 * k;
	VERTEX.y += sin(TIME * 3.1 + w.x * 1.7 + w.z * 1.3) * 0.035 * k;
}
void fragment() {
	vec4 t = texture(tex, UV);
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ALBEDO = t.rgb * tint.rgb * mix(0.35, 1.15, COLOR.g) * mix(vec3(0.85, 1.0, 0.85), vec3(1.25, 1.05, 0.8), vr);
	ALPHA = clamp(t.a * 1.3, 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ROUGHNESS = 0.62;
	SPECULAR = 0.25;
	BACKLIGHT = glow_col.rgb * 0.55 * COLOR.g;
	AO = COLOR.g;
}
