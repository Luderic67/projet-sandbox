// Decor element (ADR-0015 §4): composes the three atlases at the same UV. The sprite's own texture is the mass atlas
// (grey = luminance ÷ natural luminance ÷ 2), tinted by the vertex colour (self_modulate: the element's final colour
// and opacity; modulate of the layer: its opacity). The atlases hold premultiplied colours.
shader_type canvas_item;
render_mode blend_premul_alpha;

uniform sampler2D dessous_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D dessus_tex : filter_linear_mipmap, repeat_disable;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 under = texture(dessous_tex, UV);
	vec4 mass = texture(TEXTURE, UV);
	vec4 over = texture(dessus_tex, UV);
	vec4 col = vec4(mass.rgb * 2.0 * tint.rgb, mass.a);
	col = col + under * (1.0 - col.a);
	col = over + col * (1.0 - over.a);
	COLOR = col * tint.a;
}
