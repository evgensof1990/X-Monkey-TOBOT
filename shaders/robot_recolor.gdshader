shader_type spatial;
// Перекраска готовых моделей роботов в цвета тобота:
// яркие (насыщенные) места текстуры получают основной цвет героя с той же яркостью,
// а чёрные, серые и белые детали остаются как были (или чуть подкрашиваются вторым цветом).

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform bool use_normal = false;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool use_mr = false;
uniform sampler2D mr_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float metallic = 0.5;
uniform float roughness = 0.5;
uniform vec3 primary : source_color = vec3(1.0, 0.5, 0.1);
uniform vec3 white_tint : source_color = vec3(1.0);
uniform float white_amount = 0.0;
uniform float lum_ref = -1.0;  // яркость, которая станет «чистым» цветом; <0 — авто
uniform float sat_lo = 0.18;
uniform float sat_hi = 0.42;
// «Градиент»: тёмные места текстуры -> grad_dark, светлые -> grad_light (для чёрных моделей)
uniform float grad_amount = 0.0;
uniform vec3 grad_dark : source_color = vec3(0.05, 0.1, 0.3);
uniform vec3 grad_light : source_color = vec3(1.0);
uniform float grad_lo = 0.12;
uniform float grad_hi = 0.4;

float lum(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }

void fragment() {
	vec4 t = texture(albedo_tex, UV) * albedo;
	vec3 c = t.rgb;
	float mx = max(c.r, max(c.g, c.b));
	float mn = min(c.r, min(c.g, c.b));
	float sat = (mx - mn) / max(mx, 1e-4);
	float k = smoothstep(sat_lo, sat_hi, sat) * smoothstep(0.01, 0.06, mx);
	float l = lum(c);
	float ref = lum_ref > 0.0 ? lum_ref : max(lum(primary), 0.05) / 0.9;
	vec3 painted = primary * clamp(l / ref, 0.0, 1.0);
	vec3 res = mix(c, painted, k);
	float w = (1.0 - k) * smoothstep(0.35, 0.8, l) * white_amount;
	res = mix(res, res * white_tint, w);
	if (grad_amount > 0.0) {
		float g = smoothstep(grad_lo, grad_hi, l);
		vec3 gc = mix(grad_dark * (0.55 + l * 2.5), grad_light * (0.6 + l * 0.6), g);
		res = mix(res, gc, grad_amount);
	}
	ALBEDO = res;
	if (use_mr) {
		vec4 mr = texture(mr_tex, UV);
		ROUGHNESS = mr.g * roughness;
		METALLIC = mr.b * metallic * 0.6;
	} else {
		ROUGHNESS = roughness;
		METALLIC = metallic * 0.6;
	}
	if (use_normal) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
	}
}
