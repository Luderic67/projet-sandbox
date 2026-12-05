// Decor element (ADR-0015 §4): composes the three atlases at the same UV. The node's own texture is the mass atlas
// (grey = luminance ÷ natural luminance ÷ 2), tinted by the vertex colour (the element's final colour and opacity —
// the instance colour of the MultiMesh or the self_modulate of the ghost — times the layer's opacity). The atlases
// hold premultiplied colours. Instanced: the quad's UV (0..1) is mapped to the element's atlas cell, given by
// INSTANCE_CUSTOM (x, y, width, height in UV).
shader_type canvas_item;
render_mode blend_premul_alpha;

uniform sampler2D dessous_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D dessus_tex : filter_linear_mipmap, repeat_disable;
uniform bool instanced = false;

varying vec4 tint;

void vertex() {
	tint = COLOR;
	if (instanced) {
		UV = INSTANCE_CUSTOM.xy + UV * INSTANCE_CUSTOM.zw;
	}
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
