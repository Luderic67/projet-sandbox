// Ground: flat blend of the palette's base colors by weight (ADR-0003),
// with a fine fixed grid on top so the play space reads as editable (ADR-0010).
// Painted textures and irregular edges come with palier 1.
shader_type canvas_item;

uniform sampler2D ground0 : filter_linear, repeat_disable;
uniform sampler2D ground1 : filter_linear, repeat_disable;
uniform vec4 palette_colors[8];
uniform float grid_cells = 8.0;                // grid cells per chunk side
uniform vec4 grid_color : source_color = vec4(0.922, 0.894, 0.824, 1.0); // #ebe4d2
uniform float grid_alpha = 0.10;
uniform float edge_alpha = 0.18;              // chunk border

void fragment() {
	vec4 w0 = texture(ground0, UV);
	vec4 w1 = texture(ground1, UV);
	vec3 c = w0.r * palette_colors[0].rgb + w0.g * palette_colors[1].rgb
		+ w0.b * palette_colors[2].rgb + w0.a * palette_colors[3].rgb
		+ w1.r * palette_colors[4].rgb + w1.g * palette_colors[5].rgb
		+ w1.b * palette_colors[6].rgb + w1.a * palette_colors[7].rgb;

	vec2 g = UV * grid_cells;
	vec2 px = fwidth(g);
	vec2 d = abs(fract(g - 0.5) - 0.5) / px;  // pixels to the nearest grid line
	float line = 1.0 - clamp(min(d.x, d.y), 0.0, 1.0);
	vec2 de = min(UV, 1.0 - UV) / fwidth(UV); // pixels to the chunk border
	float edge = 1.0 - clamp(min(de.x, de.y), 0.0, 1.0);
	float a = max(line * grid_alpha, edge * edge_alpha);
	COLOR = vec4(mix(c, grid_color.rgb, a), 1.0);
}
