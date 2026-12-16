shader_type spatial;
// Обшивка затонувшего корабля: ржавые потёки, клёпаные листы, водоросли и ракушки сверху.
render_mode cull_disabled;
#include "res://shaders/noise.gdshaderinc"

uniform vec4 paint : source_color = vec4(0.22, 0.27, 0.3, 1.0);
uniform vec4 rust : source_color = vec4(0.55, 0.28, 0.12, 1.0);
uniform vec4 algae : source_color = vec4(0.2, 0.38, 0.2, 1.0);
uniform float plates = 1.0;

varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float n = fbm3(wp * 0.6, 4);
	// потёки ржавчины тянутся вниз
	float streak = fbm3(vec3(wp.x * 2.2, wp.y * 0.25, wp.z * 2.2), 3);
	float r = smoothstep(0.45, 0.75, streak * 0.7 + n * 0.5);
	vec3 c = mix(paint.rgb * (0.75 + n * 0.5), rust.rgb * (0.7 + n * 0.6), r);
	// стыки листов обшивки и заклёпки
	float seam = (1.0 - smoothstep(0.0, 0.04, abs(fract(wp.y * 0.5) - 0.5) - 0.46)) * plates;
	float vseam = (1.0 - smoothstep(0.0, 0.03, abs(fract(wp.x * 0.25) - 0.5) - 0.47)) * plates;
	c *= 1.0 - max(seam, vseam) * 0.45;
	// сверху — водоросли и ракушки
	float up = smoothstep(0.35, 0.9, wn.y) + smoothstep(0.55, 0.8, fbm3(wp * 1.7 + 4.0, 3)) * 0.6;
	c = mix(c, algae.rgb * (0.6 + n * 0.8), clamp(up, 0.0, 1.0));
	float spots = smoothstep(0.86, 0.9, noise3(wp * 6.0));
	c = mix(c, vec3(0.75, 0.72, 0.62), spots * 0.35);
	ALBEDO = c;
	ROUGHNESS = 0.75 - r * 0.1;
	METALLIC = 0.25 * (1.0 - r);
}
