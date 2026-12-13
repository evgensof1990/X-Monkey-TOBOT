shader_type spatial;
// Светящиеся искры и лазеры: складываются со сценой (чёрное — прозрачно).
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

instance uniform vec4 col : source_color = vec4(1.0, 0.9, 0.5, 1.0);
instance uniform float fade = 1.0;
uniform sampler2D tex : source_color, hint_default_white;
uniform float power = 3.0;

void fragment() {
	vec4 tx = texture(tex, UV);
	ALBEDO = col.rgb * tx.rgb * tx.a * power * fade;
}
