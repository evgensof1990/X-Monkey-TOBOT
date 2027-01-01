shader_type canvas_item;
// Последний слой для каждой половины экрана: размытие в движении (от центра к краям,
// чем быстрее едем), цветокоррекция «как в кино», виньетка и подводный вид.
uniform float speed : hint_range(0, 1) = 0.0;
uniform vec2 dir = vec2(0.0);      // поворот камеры: размытие вбок
uniform float under : hint_range(0, 1) = 0.0;
uniform float grade : hint_range(0, 1) = 1.0;
uniform float flash : hint_range(0, 1) = 0.0;
uniform vec2 focus = vec2(0.5, 0.56);

void fragment() {
	vec2 uv = UV;
	if (under > 0.0) uv += under * 0.004 * vec2(sin(uv.y * 24.0 + TIME * 2.0), cos(uv.x * 20.0 + TIME * 1.7));
	vec3 c = texture(TEXTURE, uv).rgb;
	vec2 v = (uv - focus) * vec2(1.0, 0.9);
	float m = smoothstep(0.16, 0.62, length(v)) * speed;
	vec2 st = v * m * 0.085 + dir * 0.03 * smoothstep(0.1, 0.4, length(v));
	if (dot(st, st) > 1e-7) {
		float j = fract(52.9829 * fract(dot(FRAGCOORD.xy, vec2(0.06711, 0.00584)))) - 0.5;
		vec3 a = c;
		for (int i = 1; i < 9; i++) a += texture(TEXTURE, clamp(uv - st * (float(i) + j) / 8.0, 0.001, 0.999)).rgb;
		c = a / 9.0;
	}
	// цветокоррекция: тени чуть в синеву, свет в золото, мягкая S-кривая
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
	vec3 g = mix(vec3(l), c, 1.10);
	g *= mix(vec3(0.93, 0.99, 1.09), vec3(1.05, 1.00, 0.92), smoothstep(0.08, 0.7, l));
	g = clamp(g, 0.0, 1.0);
	g = mix(g, g * g * (3.0 - 2.0 * g), 0.30);
	c = mix(c, g, grade);
	c = mix(c, c * vec3(0.35, 0.75, 0.80) + vec3(0.0, 0.05, 0.07), under);
	vec2 q = UV - 0.5;
	c *= 1.0 - dot(q, q) * 0.55;
	c = mix(c, vec3(1.0), flash);
	COLOR = vec4(c, 1.0);
}
