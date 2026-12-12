shader_type canvas_item;
// The water of a chunk (ADR-0022 §5), after the mockup docs/maquettes/eau-iles/ile.js: the depth comes from the
// height of the ground (the level of the sea is fixed) or from the distance to the bank of a river; the look and the
// animation from the type and the colour of the water body. One mockup pixel is PX world units. Everything is
// computed from the world position: no seam between chunks.

const float PX = 2.0;
const float N = 256.0;      // texels per chunk
const float BORDER = 12.0;  // texels around, taken from the neighbours
const float SEA = 128.0 / 255.0;

uniform sampler2D height_tex : filter_linear, repeat_disable;
uniform sampler2D label_tex : filter_nearest, repeat_disable; // 64²: entry of info[] (0: too small to be a water body)
uniform sampler2D river_tex : filter_linear, repeat_disable;  // RiverRaster
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable; // blobs of 75, 22, 5 and 14 px
uniform bool has_river = false;
uniform int river_type = 3;
uniform vec4 info[64];      // type, colour, chosen
uniform vec4 anim[8];       // per type: swell, ripples, current, reeds
uniform vec4 deep[8] : source_color;
uniform vec4 shallow[8] : source_color;
uniform bool grid_on = false;

const vec3 BED = vec3(132.0, 126.0, 96.0) / 255.0;
const vec3 WET = vec3(124.0, 114.0, 86.0) / 255.0;
const vec3 FOAM = vec3(226.0, 232.0, 228.0) / 255.0;

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

// Rings where a fish rises: in each cell, now and then, two circles that widen and fade.
float rings(vec2 p, float t) {
	const float CELL = 130.0;
	vec2 c = floor(p / CELL);
	float f = 0.0;
	float h = hash12(c + 5.0);
	float clock = t / 6.5 + h * 17.0;
	float turn = floor(clock);
	if (hash12(c + turn * 3.7) < 0.35) {
		vec2 at = (c + 0.35 + 0.3 * vec2(hash12(c + turn), hash12(c + turn + 9.0))) * CELL;
		float d = length((p - at) * vec2(1.0, 1.25));
		for (int j = 0; j < 2; j++) {
			float b = fract(clock) * 6.5 - float(j) * 0.45;
			if (b > 0.0 && b < 2.8) {
				f += (1.0 - smoothstep(0.5, 1.4, abs(d - b * 9.0))) * 0.32 * (1.0 - b / 2.8);
			}
		}
	}
	return f;
}

// Short flecks of sun that flicker on the open sea.
float glints(vec2 p, float t) {
	vec2 cell = vec2(34.0, 26.0);
	vec2 c = floor(p / cell);
	float clock = t / 1.1 + hash12(c + 3.0) * 13.0;
	float turn = floor(clock);
	if (hash12(c + turn * 1.9 + 21.0) > 0.16) {
		return 0.0;
	}
	vec2 at = (c + 0.2 + 0.6 * vec2(hash12(c + turn + 1.0), hash12(c + turn + 2.0))) * cell;
	vec2 d = abs(p - at);
	float len = 1.5 + 2.5 * hash12(c + turn + 4.0);
	return (1.0 - smoothstep(len, len + 1.0, d.x)) * (1.0 - smoothstep(0.3, 0.9, d.y)) * 0.55 * sin(fract(clock) * 3.14159);
}

// Bits of foam and the odd leaf carried by the current; q: along and across the river.
vec4 drift(vec2 q, float t) {
	vec2 p = vec2(q.x - t * 17.0, q.y);
	vec2 cell = vec2(26.0, 13.0);
	vec2 c = floor(p / cell);
	float h = hash12(c + 31.0);
	if (h > 0.4) {
		return vec4(0.0);
	}
	vec2 d = p - (c + 0.25 + 0.5 * vec2(hash12(c + 33.0), hash12(c + 37.0))) * cell;
	if (h < 0.05) {
		float a = hash12(c + 41.0) * 6.28 + t * 0.4;
		d = vec2(cos(a) * d.x + sin(a) * d.y, cos(a) * d.y - sin(a) * d.x);
		return vec4(vec3(124.0, 98.0, 52.0) / 255.0, 0.9 * (1.0 - smoothstep(0.75, 1.15, length(d / vec2(2.6, 1.3)))));
	}
	return vec4(FOAM, 0.5 * (1.0 - smoothstep(0.6, 1.2, length(d / vec2(2.0, 0.95)))));
}

void fragment() {
	vec2 uv = (UV * N + BORDER) / (N + 2.0 * BORDER);
	float upp = fwidth(world.x); // world units per screen pixel
	float fine = 1.0 - smoothstep(3.0, 7.0, upp); // the thin effects fade when zoomed out
	vec2 m = world / PX;
	vec4 na = texture(noise_tex, m / 256.0);
	vec4 nb = texture(noise_tex, vec2(m.y, -m.x) * 0.0013 + 0.37); // breaks the repetition seen from afar
	float n1 = mix(na.r, nb.g, 0.45);
	float n2 = na.g;
	float n3 = na.b;
	float h = texture(height_tex, uv).r + (n2 - 0.5) * 0.028 + (n3 - 0.5) * 0.01;
	float body = SEA - h; // depth over the ground

	vec4 rv = vec4(-64.0, 0.0, 0.0, 0.0);
	float river = -1.0;
	if (has_river) {
		rv = texture(river_tex, uv);
		float inside = rv.r + (n2 - 0.5) * 5.0 + (n3 - 0.5) * 3.0;
		river = inside > 0.0 ? 0.07 * smoothstep(0.0, 9.0, inside) + 0.1 * smoothstep(5.0, 34.0, inside) + 0.0005 : inside * 0.0016;
	}
	float dep = max(body, river);
	float aa = fwidth(dep) + 1e-5;
	float water = smoothstep(-aa * 0.5, aa * 0.5, dep);
	// damp sand along the shore, darker earth along a river
	int label = int(texture(label_tex, UV).r * 255.0 + 0.5);
	vec4 who = info[label];
	vec4 an = anim[int(who.x + 0.5)];
	// (the marshes lie in mud, not in sand)
	float damp = mix((1.0 - smoothstep(0.0, 0.018, -body)) * 0.75, (1.0 - smoothstep(0.07, 0.12, -body)) * 1.5, an.w);
	float bank = has_river ? smoothstep(-0.014, -0.001, river) * 0.5 : 0.0;
	float under = max(damp, bank);
	if (water <= 0.0 && under <= 0.004) {
		COLOR = vec4(0.0);
	} else {
	dep = max(dep, 0.0);
	float k = smoothstep(0.0, 0.3, dep);
	vec3 c = mix(shallow[int(who.y + 0.5)].rgb, deep[int(who.y + 0.5)].rgb, k);
	float share = 0.0; // of the river in what is seen here: it loses itself in the sea or the lake at its mouth
	if (river > 0.0) {
		share = 1.0 - smoothstep(0.0, 0.07, body);
		int rc = int(texelFetch(river_tex, ivec2(uv * (N + 2.0 * BORDER)), 0).a + 0.5);
		c = mix(c, mix(shallow[rc].rgb, deep[rc].rgb, k), share);
		an = mix(an, anim[river_type], share);
	}
	float bed = (1.0 - smoothstep(0.0, 0.085, dep)) * 0.6;
	c = mix(c, BED * (0.85 + 0.25 * n1), bed);
	float light = (n1 - 0.5) * 0.06;
	float foam = 0.0;
	float t = TIME;

	if (an.x > 0.01) {
		// Sea: swell in broad bands, crests running parallel to the coast, broken foam, glints.
		float drifting = texture(noise_tex, (m + vec2(t * 9.0, 0.0)) / 256.0).a;
		light += an.x * (sin(m.x * 0.035 + m.y * 0.022 - t * 0.9 + n1 * 5.0) * 0.06 * (0.3 + 0.7 * k) + (drifting - 0.5) * 0.1 * k);
		if (dep < 0.16) {
			float wave = pow(0.5 + 0.5 * sin(dep * 70.0 + t * 1.7 + n1 * 1.5), 10.0) * (1.0 - dep / 0.16);
			float broken = smoothstep(0.4, 0.5, texture(noise_tex, (m + vec2(t * 4.0, t * 5.0)) / 256.0).g);
			foam += an.x * wave * (0.25 + 0.5 * mix(0.3, 1.0, broken));
		}
		if (dep < 0.03) {
			float f = 1.0 - dep / 0.03;
			foam += an.x * f * f * (0.35 + 0.45 * max(0.0, sin(t * 1.7 - dep * 70.0))) * mix(0.35, 1.0, smoothstep(0.3, 0.4, drifting));
		}
		if (fine > 0.0 && dep > 0.1) {
			foam += an.x * glints(world, t) * fine;
		}
	}
	float calm = clamp((an.y - 0.3) / 0.3, 0.0, 1.0) * (1.0 - an.x) * (1.0 - an.z);
	if (calm > 0.01) {
		// Lake: the banks reflected, wind patches drifting slowly, ripple lines catching the light, rings.
		c = mix(c, vec3(40.0, 56.0, 40.0) / 255.0, (1.0 - smoothstep(0.0, 0.08, dep)) * 0.42 * calm);
		float wind = texture(noise_tex, (m + vec2(t * 7.0, 0.0)) / 256.0).r * 0.6 + texture(noise_tex, (m + vec2(t * 4.0, t * 5.0)) / 256.0).g * 0.4;
		light += calm * (wind - 0.5) * 0.18;
		float line = sin(m.x * 0.55 + m.y * 0.3 + n2 * 9.0 - t * 1.3);
		foam += calm * smoothstep(0.93, 1.0, line) * smoothstep(0.5, 0.58, wind) * smoothstep(0.42, 0.5, n3) * 0.2 * (0.4 + 0.6 * k) * fine;
		if (fine > 0.0 && dep > 0.05) {
			foam += calm * rings(world, t) * fine;
		}
	}
	if (an.z > 0.01 && has_river) {
		// River: streaks stretched along the current and carried downstream, a darker channel, white water at the banks.
		vec2 q = rv.gb / PX;
		float s1 = texture(noise_tex, vec2(q.x * 0.22 - t * 7.5, q.y * 1.1) / 256.0).a;
		float s2 = texture(noise_tex, vec2(q.x * 0.14 - t * 3.1, q.y * 0.8 + 41.0) / 256.0).g;
		float st = s1 * s2;
		light += an.z * ((st - 0.3) * 0.8 - k * 0.1);
		foam += an.z * clamp((st - 0.46) * 3.0, 0.0, 0.5);
		foam += an.z * (1.0 - smoothstep(0.0, 0.05, dep)) * mix(0.08, 0.36, smoothstep(0.4, 0.55, s1));
		if (fine > 0.0) {
			vec4 d = drift(rv.gb, t);
			c = mix(c, d.rgb, d.a * fine * an.z * smoothstep(0.02, 0.05, dep));
		}
	}
	if (an.w > 0.01) {
		// Marsh: murky and still, algae drifting very slowly, weeds in the shallows.
		float al = texture(noise_tex, (m * 1.5 + vec2(t * 1.5, 0.0)) / 256.0).r;
		c = mix(c, vec3(96.0, 104.0, 56.0) / 255.0, clamp((al * 0.6 + n2 * 0.4 - 0.52) * 6.0, 0.0, 1.0) * an.w * 0.7);
		float weeds = clamp((n3 - 0.54) * 6.0, 0.0, 1.0) * an.w * (1.0 - smoothstep(0.0, 0.13, dep));
		c = mix(c, vec3(62.0, 76.0, 42.0) / 255.0 * (0.8 + 0.35 * n2), weeds);
		light -= an.w * 0.04;
	}
	c = mix(c, FOAM, min(foam, 0.85));
	if (who.z > 0.5 && share < 0.5) { // the chosen water: its shores glow
		light += 0.08;
	}
	c *= 1.0 + light * vec3(1.0, 1.0, 0.9);
	if (who.z > 0.5 && share < 0.5) {
		c = mix(c, vec3(0.86, 0.95, 0.97), (0.5 + 0.14 * sin(t * 3.0)) * (1.0 - smoothstep(0.015, 0.075, dep)));
	}
	// Outside the water, only the damp ground.
	vec3 ground = mix(mix(WET * 0.62, vec3(0.30, 0.25, 0.17) * (0.8 + 0.4 * n3), an.w), vec3(0.2, 0.17, 0.12), bank > damp ? 1.0 : 0.0);
	float a = mix(under * 0.6, 1.0, water);
	c = mix(ground, c, water);
	if (grid_on && water > 0.5) {
		vec2 g = UV * 8.0;
		vec2 d = abs(fract(g - 0.5) - 0.5) / fwidth(g);
		c = mix(c, vec3(0.922, 0.894, 0.824), (1.0 - clamp(min(d.x, d.y), 0.0, 1.0)) * 0.16);
	}
	COLOR = vec4(c, a);
	}
}
