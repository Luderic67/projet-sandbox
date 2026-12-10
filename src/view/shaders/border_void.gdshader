// The void around the world (ADR-0021 §2): dark background, pale dots everywhere at the grid crossings,
// dots near the terrain that light up now and then, the back layer of fog, and the mouse halo.
// Replaces locked_grid.gdshader (ADR-0010). Only visible outside the terrain: the chunks are drawn above it.
shader_type canvas_item;

#include "res://src/view/shaders/border_common.gdshaderinc"

uniform bool enabled = true; // false: background and dots only (measures)
uniform float cell_size = 128.0;
uniform vec4 near_color : source_color = vec4(0.106, 0.122, 0.137, 1.0); // #1b1f23
uniform vec4 mid_color : source_color = vec4(0.047, 0.055, 0.067, 1.0);  // #0c0e11
uniform vec4 far_color : source_color = vec4(0.016, 0.020, 0.024, 1.0);  // #040506
uniform vec4 dot_color : source_color = vec4(0.804, 0.796, 0.769, 1.0);  // #cdcbc4
uniform float dot_alpha = 0.30;
uniform float dot_radius_px = 1.5;
uniform vec4 lit_color : source_color = vec4(0.933, 0.949, 0.965, 1.0);  // #eef2f6
uniform vec4 fog_color : source_color = vec4(0.50, 0.56, 0.64, 1.0);
uniform float fog_alpha = 0.32;
uniform vec2 pointer_world = vec2(0.0);
uniform bool pointer_on = false;
uniform float halo_radius_px = 230.0;

varying vec2 world_pos;

void vertex() {
	world_pos = VERTEX;
}

void fragment() {
	float px = max(fwidth(world_pos).x, 1e-4); // world units per screen pixel
	float d = edge_distance(world_pos);
	float t = clamp(d / (2.0 * chunk_size), 0.0, 1.0);
	vec3 col = mix(near_color.rgb, mid_color.rgb, smoothstep(0.0, 0.45, t));
	col = mix(col, far_color.rgb, smoothstep(0.45, 1.0, t));

	// The nearest grid crossing and this fragment's distance to it, in screen pixels.
	vec2 id = floor(world_pos / cell_size + 0.5);
	float dp = length(world_pos - id * cell_size) / px;
	float lit = 0.0;
	if (enabled) {
		// A few dots near the terrain light up faintly, each on its own cycle (0.25 exp(-d/900), none past two chunks).
		float chance = d < 2.0 * chunk_size ? 0.25 * exp(-d / 900.0) : 0.0;
		if (hash12(id + 5.0) < chance) {
			float period = 11.0 + hash12(id + 2.0) * 12.0;
			float ph = fract(TIME / period + hash12(id + 3.0));
			float env = ph < 0.14 ? ph / 0.14 : (ph < 0.34 ? 1.0 - (ph - 0.14) / 0.2 : 0.0);
			lit = 0.35 * env;
		}
		if (pointer_on) {
			float r = length(world_pos - pointer_world) / px / halo_radius_px;
			float h = 1.0 - smoothstep(0.0, 1.0, r);
			lit = max(lit, h * h);
		}
	}
	float radius = dot_radius_px * (1.0 + 0.35 * lit);
	float body = 1.0 - smoothstep(radius - 0.5, radius + 0.5, dp);
	float glow = lit * 0.45 * exp(-dp * dp / (radius * radius * 6.0));
	vec3 dc = mix(dot_color.rgb, lit_color.rgb, lit);
	col = mix(col, dc, body * mix(dot_alpha, 0.95, lit));
	col += vec3(0.745, 0.843, 0.941) * glow * (1.0 - body);

	if (enabled && d > 0.0) {
		// Back layer of fog: thick at the edge, gone at a chunk and a half.
		float profile = 1.0 - smoothstep(0.0, 1.5 * chunk_size, d);
		float n = fbm(world_pos / 700.0 + TIME * vec2(0.012, 0.005), 4);
		col = mix(col, fog_color.rgb, profile * profile * (0.35 + 0.65 * n) * fog_alpha);
	}
	COLOR = vec4(col, 1.0);
}
