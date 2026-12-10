shader_type canvas_item;
// A drawn path (ADR-0020 §4.3). UV.x runs from -1 to 1 across the strip, UV.y along it. The edge pass is a widened
// strip that fades out with a noisy border; the core pass is the earth, lighter in the middle, with ruts for roads.

uniform bool edge_pass = false;
uniform bool ruts = false;
uniform vec4 bord : source_color = vec4(0.42, 0.39, 0.25, 1.0);
uniform vec4 coeur : source_color = vec4(0.49, 0.42, 0.32, 1.0);
uniform vec4 usure : source_color = vec4(0.53, 0.45, 0.35, 1.0);
uniform vec4 orniere : source_color = vec4(0.37, 0.31, 0.23, 1.0);
// One texel per chunk, white where unlocked: nothing is drawn on a locked chunk.
uniform sampler2D open_chunks : filter_nearest, repeat_disable;
uniform float world_size = 16384.0;

varying vec2 world;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	if (texture(open_chunks, world / world_size).r < 0.5) {
		discard;
	}
	float end_fade = COLOR.a; // vertex colour: the two ends of the trace fade out
	float x = abs(UV.x);
	float n = noise(world * 0.09) * 0.6 + noise(world * 0.35) * 0.4;
	if (edge_pass) {
		float a = 1.0 - smoothstep(0.35, 1.0, x + (n - 0.5) * 0.5);
		COLOR = vec4(bord.rgb, a * 0.75 * end_fade);
	} else {
		vec3 c = mix(usure.rgb, coeur.rgb, smoothstep(0.0, 0.8, x));
		c *= 0.92 + n * 0.16;
		// gravel specks
		float speck = step(0.93, hash(floor(world * 0.7)));
		c = mix(c, c * 0.78, speck * 0.5);
		if (ruts) {
			float r = 1.0 - smoothstep(0.06, 0.16, abs(x - 0.5) + (n - 0.5) * 0.06);
			c = mix(c, orniere.rgb, r * 0.55);
		}
		float a = 1.0 - smoothstep(0.82, 1.0, x + (n - 0.5) * 0.25);
		COLOR = vec4(c, a * end_fade);
	}
}
