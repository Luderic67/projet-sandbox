// Palier 0 ground: flat blend of the palette's base colors by weight (ADR-0003).
// Painted textures and irregular edges come with palier 1.
shader_type canvas_item;

uniform sampler2D ground0 : filter_linear, repeat_disable;
uniform sampler2D ground1 : filter_linear, repeat_disable;
uniform vec4 palette_colors[8];

void fragment() {
	vec4 w0 = texture(ground0, UV);
	vec4 w1 = texture(ground1, UV);
	vec3 c = w0.r * palette_colors[0].rgb + w0.g * palette_colors[1].rgb
		+ w0.b * palette_colors[2].rgb + w0.a * palette_colors[3].rgb
		+ w1.r * palette_colors[4].rgb + w1.g * palette_colors[5].rgb
		+ w1.b * palette_colors[6].rgb + w1.a * palette_colors[7].rgb;
	COLOR = vec4(c, 1.0);
}
