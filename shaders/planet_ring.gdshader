// Кольца планеты: много тонких полос разной прозрачности.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://shaders/noise.gdshaderinc"

uniform vec3 ring_a : source_color = vec3(0.85, 0.78, 1.0);
uniform vec3 ring_b : source_color = vec3(0.55, 0.65, 0.95);
uniform float inner = 0.58;
uniform float outer = 0.98;
uniform float alpha_mul = 0.32;

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	if (r < inner || r > outer) {
		discard;
	}
	float t = (r - inner) / (outer - inner);
	float bands = noise3(vec3(t * 60.0, 0.0, 0.0)) * 0.6 + noise3(vec3(t * 180.0, 3.0, 0.0)) * 0.4;
	float gap = smoothstep(0.02, 0.0, abs(t - 0.62)) * 0.9;
	float fade = smoothstep(0.0, 0.08, t) * smoothstep(1.0, 0.85, t);
	ALBEDO = mix(ring_a, ring_b, bands) * 0.75;
	ALPHA = clamp(bands * fade * (1.0 - gap) * alpha_mul, 0.0, 1.0);
}
