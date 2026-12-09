shader_type canvas_item;
// The map blurred behind a glass panel (ADR-0019 §1): 9 taps of the screen around each pixel, no mipmaps
// (Compatibility does not promise them), cut to the panel's rounded corners.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform vec2 size = vec2(100.0, 100.0);
uniform float radius = 16.0;
uniform float spread = 6.0; // screen pixels between taps

float rounded_alpha(vec2 p) {
	vec2 q = abs(p - size * 0.5) - (size * 0.5 - vec2(radius));
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
	return clamp(0.5 - d, 0.0, 1.0);
}

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * spread;
	vec3 sum = vec3(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			sum += texture(screen_tex, SCREEN_UV + vec2(float(x), float(y)) * px).rgb;
		}
	}
	COLOR = vec4(sum / 9.0, rounded_alpha(UV * size));
}
