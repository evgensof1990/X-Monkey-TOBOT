// Машины: краска с лаком, вмятины, царапины, грязь, битые стёкла.
// Повреждения у каждой машины свои — через instance uniform, материалы общие.
uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D mr_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;
uniform vec3 emission : source_color = vec3(0.0);
uniform sampler2D emission_tex : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float metallic = 0.0;
uniform float roughness = 0.5;
uniform float is_paint = 0.0;
uniform float is_glass = 0.0;
uniform float uv_s = 1.0;      // 1 метр в единицах модели

instance uniform vec4 paint : source_color = vec4(0.6, 0.1, 0.08, 1.0);
instance uniform vec4 state = vec4(0.0, 0.15, 0.0, 0.0);   // повреждение, грязь, намокание, зерно
instance uniform vec4 d0 = vec4(0.0);
instance uniform vec4 d1 = vec4(0.0);
instance uniform vec4 d2 = vec4(0.0);
instance uniform vec4 d3 = vec4(0.0);
instance uniform vec4 d4 = vec4(0.0);
instance uniform vec4 d5 = vec4(0.0);

varying vec3 lp;
varying float dent_k;

float h3(vec3 p) { p = fract(p * 0.3183 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }

void dent(inout vec3 v, vec4 d, inout float k) {
	if (d.w <= 0.001) return;
	float R = uv_s * (0.55 + d.w * 0.9);
	float r = distance(v, d.xyz) / R;
	if (r >= 1.0) return;
	float w = (1.0 - r * r) * (1.0 - r * r);
	vec3 c = vec3(0.0, 0.45 * uv_s, d.z * 0.45);
	vec3 dir = normalize(c - d.xyz);
	// смятый металл: складки, а не гладкая ямка
	vec3 cell = floor(v / (0.16 * uv_s));
	float j = 0.55 + 0.9 * h3(cell);
	v += dir * w * d.w * uv_s * 0.62 * j;
	v += (vec3(h3(cell + 3.1), h3(cell + 7.7), h3(cell + 1.3)) - 0.5) * w * d.w * uv_s * 0.22;
	k = max(k, w * min(d.w * 2.2, 1.0));
}

float car_vertex(inout vec3 v) {
	float k = 0.0;
	dent(v, d0, k); dent(v, d1, k); dent(v, d2, k); dent(v, d3, k); dent(v, d4, k); dent(v, d5, k);
	return k;
}
