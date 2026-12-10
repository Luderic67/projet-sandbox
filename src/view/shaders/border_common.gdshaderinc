// Shared by the border shaders (ADR-0021 §1): the chunk mask, the signed distance to the terrain edge,
// and a value-noise fbm. Drawn on the world rectangle (node at origin, unscaled), so VERTEX is in world units.

uniform sampler2D mask : filter_nearest, repeat_disable;
uniform float chunk_size = 1024.0;
uniform int max_chunks = 16;

bool chunk_open(ivec2 c) {
	if (c.x < 0 || c.y < 0 || c.x >= max_chunks || c.y >= max_chunks) {
		return false;
	}
	return texelFetch(mask, c, 0).r > 0.5;
}

float rect_distance(vec2 p, vec2 lo, vec2 hi) {
	vec2 q = max(max(lo - p, p - hi), vec2(0.0));
	return length(q);
}

// Signed distance to the edge of the unlocked terrain: positive outside, negative inside,
// exact up to two chunks, clamped to +-2 chunks beyond.
float edge_distance(vec2 p) {
	ivec2 c = ivec2(floor(p / chunk_size));
	float far = 2.0 * chunk_size;
	float to_open = far;
	float to_closed = far;
	for (int dy = -2; dy <= 2; dy++) {
		for (int dx = -2; dx <= 2; dx++) {
			ivec2 k = c + ivec2(dx, dy);
			vec2 lo = vec2(k) * chunk_size;
			float d = rect_distance(p, lo, lo + vec2(chunk_size));
			if (chunk_open(k)) {
				to_open = min(to_open, d);
			} else {
				to_closed = min(to_closed, d);
			}
		}
	}
	return to_open > 0.0 ? to_open : -to_closed;
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash12(i);
	float b = hash12(i + vec2(1.0, 0.0));
	float c = hash12(i + vec2(0.0, 1.0));
	float d = hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p, int octaves) {
	float v = 0.0;
	float amp = 0.5;
	float total = 0.0;
	for (int i = 0; i < octaves; i++) {
		v += amp * value_noise(p);
		total += amp;
		p = p * 2.03 + vec2(17.0, 9.0);
		amp *= 0.5;
	}
	return v / total; // 0..1
}
