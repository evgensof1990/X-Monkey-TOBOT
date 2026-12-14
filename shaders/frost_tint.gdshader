shader_type spatial;
// Ледяная перекраска злодеев пятого уровня: текстура шерсти светлеет до
// снежно-голубого, по краям — холодное свечение (как иней на солнце).

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool has_tex = false;
uniform vec3 frost : source_color = vec3(0.82, 0.93, 1.0);
uniform float amount = 0.6;
uniform vec3 glow : source_color = vec3(0.25, 0.6, 1.0);
uniform float glow_energy = 0.4;
uniform float roughness = 0.45;

void fragment() {
	vec4 c = albedo;
	if (has_tex) {
		c *= texture(albedo_tex, UV);
	}
	float l = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	ALBEDO = mix(c.rgb, frost * (0.5 + l * 1.1), amount);
	ROUGHNESS = roughness;
	METALLIC = 0.0;
	SPECULAR = 0.6;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = glow * (rim * glow_energy * 2.0 + glow_energy * 0.12);
}
