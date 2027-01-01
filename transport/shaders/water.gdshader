shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx, shadows_disabled;
// Вода: волны из двух слоёв нормалей, планарное отражение (вторая камера под водой
// снимает мир зеркально), цвет зависит от глубины, у берега пена.

uniform sampler2D waves_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D refl_tex : source_color, filter_linear, repeat_disable;
uniform float refl_on = 0.0;
uniform vec4 shallow : source_color = vec4(0.10, 0.30, 0.30, 1.0);
uniform vec4 deep : source_color = vec4(0.012, 0.065, 0.095, 1.0);
uniform float wave_t = 0.0;

varying vec3 wp;
varying float amp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// в море волны выше, в реке почти ровно. Та же формула — в Layout.wave() для лодок.
	amp = smoothstep(300.0, 420.0, wp.z);
	float h = amp * (0.32 * sin(wp.x * 0.055 + wave_t * 1.1) * cos(wp.z * 0.047 - wave_t * 0.9) + 0.16 * sin(wp.x * 0.13 - wp.z * 0.11 + wave_t * 1.7));
	VERTEX.y += h;
	wp.y += h;
}

void fragment() {
	vec2 p = wp.xz;
	float dist = length(VERTEX);
	vec2 flow = vec2(0.0, -1.0) * wave_t * 0.012;
	vec3 a = texture(waves_n, p * 0.021 + flow + vec2(wave_t * 0.006, 0.0)).xyz * 2.0 - 1.0;
	vec3 b = texture(waves_n, mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 0.067 - vec2(wave_t * 0.011, wave_t * 0.014)).xyz * 2.0 - 1.0;
	vec3 d = texture(waves_n, p * 0.21 + vec2(wave_t * 0.03, -wave_t * 0.021)).xyz * 2.0 - 1.0;
	float far = clamp(dist / 260.0, 0.0, 1.0);
	vec2 s = (a.xy * 0.55 + b.xy * 0.5) * mix(0.45, 1.0, amp) + d.xy * 0.28 * (1.0 - far);
	s *= 0.42;
	vec3 n = normalize(vec3(s.x, 1.0, s.y));
	vec3 vn = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	bool below = !FRONT_FACING;
	NORMAL = below ? -vn : vn;

	// глубина воды под точкой
	float zd = texture(depth_tex, SCREEN_UV).r;
	vec4 up = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, zd, 1.0);
	float bed = -up.z / up.w;
	float thick = max(bed + VERTEX.z, 0.0);
	vec2 ruv = SCREEN_UV + s * 0.10 * clamp(thick * 0.3, 0.0, 1.0);
	float zd2 = texture(depth_tex, ruv).r;
	vec4 up2 = INV_PROJECTION_MATRIX * vec4(ruv * 2.0 - 1.0, zd2, 1.0);
	float thick2 = -up2.z / up2.w + VERTEX.z;
	if (thick2 < 0.0) { ruv = SCREEN_UV; thick2 = thick; }
	vec3 under = textureLod(screen_tex, ruv, clamp(thick2 * 0.25, 0.0, 3.0)).rgb;
	float abs_k = 1.0 - exp(-thick2 * 0.24);
	vec3 tint = mix(shallow.rgb, deep.rgb, 1.0 - exp(-thick2 * 0.13));
	vec3 body = mix(under * mix(vec3(1.0), vec3(0.55, 0.85, 0.85), clamp(thick2 * 0.4, 0.0, 1.0)), tint, abs_k);

	float fres = 0.02 + 0.98 * pow(1.0 - clamp(dot(vn, VIEW), 0.0, 1.0), 5.0);
	float foam = 0.0;
	if (!below) {
		float fn = texture(noise_t, p * 0.16 + s * 0.6 + vec2(wave_t * 0.02)).b;
		float edge = 1.0 - smoothstep(0.0, 1.1, thick);
		foam = smoothstep(0.45, 0.8, edge * 0.9 + fn * 0.55 - 0.15) * step(0.0005, thick);
		foam = max(foam, amp * smoothstep(0.80, 0.97, texture(noise_t, p * 0.013 + wave_t * 0.004).a * 0.6 + fn * 0.42) * 0.5);
	}
	if (refl_on > 0.5 && !below) {
		vec2 uv = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + vec2(s.x, abs(s.y)) * 0.16;
		vec3 r = textureLod(refl_tex, clamp(uv, 0.002, 0.998), 0.0).rgb;
		r = pow(r, vec3(1.15)) * 1.05;
		EMISSION = mix(body, r, clamp(fres * 1.15, 0.0, 1.0)) * (1.0 - foam);
		ALBEDO = vec3(0.85) * foam;
		ROUGHNESS = mix(0.16, 0.9, foam);
		SPECULAR = 0.28;
	} else {
		EMISSION = body * (1.0 - fres) * (1.0 - foam);
		ALBEDO = vec3(0.85) * foam;
		ROUGHNESS = mix(0.05 + 0.15 * far, 0.9, foam);
		SPECULAR = 0.5;
	}
	if (below) { EMISSION = mix(vec3(0.05, 0.2, 0.22), under, 0.35); ALBEDO = vec3(0.0); SPECULAR = 0.1; }
	METALLIC = 0.0;
}
