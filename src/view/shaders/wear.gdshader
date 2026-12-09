shader_type canvas_item;
// The natural trails (ADR-0020 §4.2): TEXTURE holds the wear (0..1). Packed earth whose opacity follows the wear,
// broken by a fixed noise so the edges are ragged. show_heat (debug) shows the wear in colours instead.

uniform bool show_heat = false;
uniform vec4 earth : source_color = vec4(0.49, 0.42, 0.32, 1.0);
uniform vec4 earth_dark : source_color = vec4(0.40, 0.35, 0.25, 1.0);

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
	float u = texture(TEXTURE, UV).r;
	if (show_heat) {
		vec3 heat = mix(vec3(0.2, 0.4, 1.0), vec3(1.0, 0.85, 0.1), smoothstep(0.0, 0.5, u));
		heat = mix(heat, vec3(1.0, 0.15, 0.1), smoothstep(0.5, 1.0, u));
		COLOR = vec4(heat, u > 0.01 ? 0.65 : 0.0);
	} else {
		float n = noise(world * 0.12) * 0.6 + noise(world * 0.45) * 0.4;
		float a = smoothstep(0.15, 0.75, u + (n - 0.5) * 0.35);
		vec3 c = mix(earth_dark.rgb, earth.rgb, n);
		COLOR = vec4(c, a * 0.85);
	}
}
