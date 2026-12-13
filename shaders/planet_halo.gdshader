// Сияние атмосферы вокруг планеты (сфера чуть больше планеты, видна изнутри).
shader_type spatial;
render_mode unshaded, cull_front, blend_add, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 light_dir = vec3(-0.7, 0.45, 0.55);
uniform vec3 atmo : source_color = vec3(0.4, 0.7, 1.0);
uniform float power = 1.6;
uniform float energy = 1.4;
varying vec3 w_normal;

void vertex() {
	w_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float k = pow(clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), power);
	float edge = smoothstep(0.0, 0.25, abs(dot(NORMAL, VIEW)));
	float lit = smoothstep(-0.5, 0.6, dot(normalize(w_normal), normalize(light_dir)));
	ALBEDO = atmo * k * edge * (0.15 + lit) * energy;
}
