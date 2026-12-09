shader_type canvas_item;
// The water of a chunk (ADR-0020 §4.4). TEXTURE is the coverage (L8, with a border taken from the neighbours).
// Two rings of 8 samples (about 16 and 40 units) estimate the depth: 1 in the middle, low near the shore. Outside
// the water, where a ring still sees water, the bank is drawn.

uniform vec4 bord : source_color = vec4(0.376, 0.471, 0.439, 1.0);
uniform vec4 milieu : source_color = vec4(0.227, 0.345, 0.361, 1.0);
uniform vec4 fond : source_color = vec4(0.110, 0.188, 0.243, 1.0);
uniform vec4 berge : source_color = vec4(0.329, 0.282, 0.227, 1.0);
uniform vec4 berge_mouillee : source_color = vec4(0.243, 0.212, 0.157, 1.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	float cov = texture(TEXTURE, UV).r;
	float r1 = 0.0;
	float r2 = 0.0;
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.785398;
		r1 += texture(TEXTURE, UV + vec2(cos(a), sin(a)) * 4.0 * px).r;
		r2 += texture(TEXTURE, UV + vec2(cos(a + 0.3927), sin(a + 0.3927)) * 10.0 * px).r;
	}
	r1 /= 8.0;
	r2 /= 8.0;
	// a fixed noise in world texels, so the shore and the bank are not ruled lines
	vec2 cell = UV / px;
	float n = noise(cell * 0.35) * 0.6 + noise(cell * 1.3) * 0.4;
	float depth = clamp(cov * (0.35 * r1 + 0.65 * r2), 0.0, 1.0);
	vec3 water = mix(bord.rgb, milieu.rgb, smoothstep(0.15, 0.55, depth));
	water = mix(water, fond.rgb, smoothstep(0.6, 1.0, depth));
	// light, still glints, a little more in the open water
	float glint = smoothstep(0.78, 0.95, noise(cell * vec2(0.18, 0.9))) * 0.07 * smoothstep(0.3, 0.8, depth);
	water += vec3(glint);
	float wet = smoothstep(0.42, 0.58, cov + (n - 0.5) * 0.12);
	float near = max(r1, r2 * 0.7);
	float bank = (1.0 - wet) * smoothstep(0.02, 0.25, near + (n - 0.5) * 0.15);
	vec3 bank_col = mix(berge.rgb, berge_mouillee.rgb, smoothstep(0.1, 0.5, r1));
	vec4 outside = vec4(bank_col, bank * 0.85);
	COLOR = mix(outside, vec4(water, 1.0), wet);
}
