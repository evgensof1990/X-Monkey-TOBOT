shader_type spatial;
// Дальний фон под водой: снизу тёмная глубина, сверху — светлая толща у поверхности.
render_mode unshaded, cull_disabled, depth_draw_never;

uniform vec4 deep : source_color = vec4(0.01, 0.09, 0.16, 1.0);
uniform vec4 mid : source_color = vec4(0.035, 0.26, 0.37, 1.0);
uniform vec4 shallow : source_color = vec4(0.07, 0.36, 0.48, 1.0);
uniform float dark = 0.0;

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float y = wp.y;
	vec3 c = mix(deep.rgb, mid.rgb, smoothstep(-6.0, 8.0, y));
	c = mix(c, shallow.rgb, smoothstep(14.0, 40.0, y));
	// мягкие колышущиеся полосы света сверху
	float ray = sin(wp.x * 0.15 + sin(TIME * 0.2 + wp.x * 0.03) * 2.0) * 0.5 + 0.5;
	c += vec3(0.02, 0.05, 0.06) * ray * smoothstep(4.0, 22.0, y);
	ALBEDO = c * (1.0 - dark * 0.92);
}
