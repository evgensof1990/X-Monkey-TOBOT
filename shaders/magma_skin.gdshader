// Шкура из остывшей лавы: тёмный камень с раскалёнными трещинами, которые дышат светом.
shader_type spatial;
render_mode cull_back;
#include "res://shaders/noise.gdshaderinc"

uniform vec3 rock : source_color = vec3(0.12, 0.07, 0.06);
uniform vec3 rock2 : source_color = vec3(0.22, 0.12, 0.09);
uniform vec3 hot : source_color = vec3(1.0, 0.45, 0.05);
uniform float crack_scale = 6.0;
uniform float crack_width = 0.06;
uniform float energy = 3.5;
uniform float flash = 0.0;

varying vec3 l_pos;

void vertex() {
	l_pos = VERTEX;
}

void fragment() {
	vec3 p = l_pos * crack_scale;
	float n = fbm3(p, 4);
	float n2 = noise3(p * 0.5 + vec3(7.0));
	float crack = 1.0 - smoothstep(0.0, crack_width, abs(n - 0.5));
	crack *= smoothstep(0.3, 0.6, n2 + 0.2);
	float pulse = 0.7 + 0.3 * sin(TIME * 3.0 + n2 * 9.0);
	ALBEDO = mix(rock, rock2, smoothstep(0.3, 0.7, n2));
	ROUGHNESS = 0.85;
	EMISSION = hot * crack * energy * pulse + vec3(flash);
}
