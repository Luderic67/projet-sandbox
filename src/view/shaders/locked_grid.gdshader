// Locked area: dark neutral background with a light grey grid that breathes,
// and grid intersections that twinkle at random (ADR-0010).
// Drawn on a rectangle in world coordinates (node at origin, unscaled).
shader_type canvas_item;

uniform vec4 base_color : source_color = vec4(0.149, 0.145, 0.137, 1.0); // #262523
uniform vec4 line_color : source_color = vec4(0.804, 0.796, 0.769, 1.0); // #cdcbc4
uniform float cell_size = 128.0;      // world units between grid lines
uniform float line_alpha = 0.16;
uniform float breathe_amount = 0.25;  // relative alpha swing
uniform float breathe_speed = 1.2;    // radians per second
uniform float twinkle_alpha = 0.55;
uniform float twinkle_window = 0.06;  // fraction of its cycle an intersection stays lit

varying vec2 world_pos;

void vertex() {
	world_pos = VERTEX;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 px = fwidth(world_pos); // world units per screen pixel
	vec2 g = world_pos / cell_size;
	vec2 d = abs(fract(g - 0.5) - 0.5) * cell_size / px; // distance to nearest line, in pixels
	float line = 1.0 - clamp(min(d.x, d.y), 0.0, 1.0);
	float breathe = 0.8 + breathe_amount * sin(TIME * breathe_speed);
	float a = line * line_alpha * breathe;

	// Twinkle: each intersection lights up briefly on its own random cycle.
	vec2 id = floor(g + 0.5);
	float h = hash(id);
	float period = 10.0 + h * 25.0;
	float phase = fract(TIME / period + hash(id + 17.0));
	float on = phase < twinkle_window ? sin(phase / twinkle_window * PI) : 0.0;
	vec2 dp = abs(world_pos - id * cell_size) / px;
	float dot_mask = 1.0 - clamp(max(dp.x, dp.y) - 1.0, 0.0, 1.0);
	a = max(a, dot_mask * on * twinkle_alpha);

	COLOR = vec4(mix(base_color.rgb, line_color.rgb, a), 1.0);
}
