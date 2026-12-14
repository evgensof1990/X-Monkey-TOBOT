shader_type spatial;
// Корабль тобота: корпус из текстуры, а светящиеся полосы (карта свечения)
// окрашиваются в цвет героя.

uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D emission_tex : source_color, hint_default_black, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool use_normal = false;
uniform vec3 glow_color : source_color = vec3(0.2, 0.9, 1.0);
uniform float glow_energy = 3.0;
uniform float hull_tint = 0.62;
uniform float flash = 0.0;

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb;
	// корпус перекрашиваем в цвет героя, сохраняя светотень текстуры
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	ALBEDO = mix(c, glow_color * (l * 1.5 + 0.12), hull_tint);
	float e = dot(texture(emission_tex, UV).rgb, vec3(0.333));
	EMISSION = glow_color * e * glow_energy + vec3(flash);
	METALLIC = 0.7;
	ROUGHNESS = 0.35;
	if (use_normal) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
	}
}
