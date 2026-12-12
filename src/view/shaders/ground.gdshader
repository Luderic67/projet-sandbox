// Procedural ground (ADR-0012): blend of the combined palette's types, each with its own computed grain
// (motif + parameters, from data/ground_types.json), irregular transitions, and the reference grid
// on blank play space only (or everywhere with G). All noise is in world coordinates: no seams.
shader_type canvas_item;

// Combined result of the chunk's layers (ADR-0013, ADR-0014), 258 x 1290: band 0 = weights 0-3, band 1 = weights
// 4-7, band 2 = details slots 0-3, band 3 = details slots 4-7, band 4 = stroke trace. Each band is 258 x 258
// with a 1-texel border from the neighbours.
uniform sampler2D result : filter_linear, repeat_disable;
// Details and trace are read with texelFetch (never interpolated): a second sampler on the same texture would
// share its filter with the weights in the Compatibility renderer.
// Detail kind of each combined details slot (data/detail_types.json): motif (DetailTypeDef.Motif, -1 empty
// slot), quantity and size; detail_order = slots in drawing order, -1 after the last.
uniform int detail_motif[8];
uniform float detail_quantite[8];
uniform float detail_taille[8];
uniform int detail_order[8];
// How each ground type receives marks (ADR-0014 §2): (depth, soft, rim, water) and the shadow tint.
uniform vec4 tex_marks[8];
uniform vec4 mark_shadow[8];
uniform vec4 palette_colors[8];
uniform int motifs[8];          // 0 prairie, 1 cailloux, 2 fissures, 3 grain, 4 aplat
uniform vec4 tex_params[8];     // nuance, grain, densite, contraste
uniform float tex_tint[8];      // teinte: 0 cool .. 1 warm
uniform float type_seeds[8];    // index of the type in the registry
// Height of the ground (ADR-0022 §3), with a border of 12 texels: the painted grounds only show on firm ground, the
// base (slot vierge_slot, the sand) shows below.
uniform sampler2D height_tex : filter_linear, repeat_disable;
uniform int vierge_slot = -1;
uniform float grid_cells = 8.0;
uniform bool grid_everywhere = false;
uniform vec4 grid_color : source_color = vec4(0.922, 0.894, 0.824, 1.0); // #ebe4d2
uniform float grid_alpha = 0.10;
uniform float edge_alpha = 0.18;
uniform float edge_noise_scale = 34.0; // world units
uniform float sharpen = 3.0;

varying vec2 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

// The seed offset is a whole number: every corner is then an exact integer, the same whichever cell computes it
// (a fractional offset rounds differently from one cell to the next, and the hash turns that into seams).
float vnoise(vec2 x, float s) {
	vec2 i = floor(x);
	vec2 f = x - i;
	vec2 u = f * f * (3.0 - 2.0 * f);
	i += floor(vec2(s * 17.13, s * 31.71));
	float a = hash12(i);
	float b = hash12(i + vec2(1.0, 0.0));
	float c = hash12(i + vec2(0.0, 1.0));
	float d = hash12(i + vec2(1.0, 1.0));
	return a + (b - a) * u.x + (c - a) * u.y + (a - b - c + d) * u.x * u.y;
}

float fbm(vec2 x, float s, int octaves) {
	float f = 0.0;
	float amp = 0.5;
	for (int i = 0; i < octaves; i++) {
		f += amp * vnoise(x, s + float(i) * 13.0);
		x *= 2.03;
		amp *= 0.5;
	}
	return f / (1.0 - pow(0.5, float(octaves)));
}

// Soft round spot in a cell grid (pebbles, specks): 1 at the spot centre, 0 outside.
float spot(vec2 p, float cell, float seed, float density) {
	vec2 q = p / cell;
	vec2 c = floor(q);
	vec2 f = q - c;
	if (hash12(c + seed) > density) {
		return 0.0;
	}
	vec2 center = vec2(hash12(c + seed + 7.1), hash12(c + seed + 3.3)) * 0.5 + 0.25;
	return smoothstep(0.32, 0.08, length(f - center));
}

const vec2 WIND = vec2(0.55, -0.35);

#include "res://src/view/shaders/ground_motifs.gdshaderinc"
#include "res://src/view/shaders/detail_motifs.gdshaderinc"


// Grain of one type at this point. B: large shade, F: fine noise, S: tufts/streaks.
vec3 shade(int slot, vec2 wp, float B, float F, float S, float detail) {
	vec3 base = palette_colors[slot].rgb;
	int mm = motifs[slot];
	if (mm >= 5) { // palier 1c motifs (ADR-0014): the mockup look, scaled by base colour / mockup base
		vec3 c;
		vec3 ref;
		if (mm == 5) { c = terreBattue(wp, B, F, detail); ref = vec3(124.0, 102.0, 74.0) / 255.0; }
		else if (mm == 6) { c = terreCraquelee(wp, B, F, detail); ref = vec3(138.0, 114.0, 82.0) / 255.0; }
		else if (mm == 7) { c = rocheDalles(wp, B, F, detail); ref = vec3(128.0, 124.0, 116.0) / 255.0; }
		else if (mm == 8) { c = sableRides(wp, B, F, detail); ref = vec3(190.0, 170.0, 128.0) / 255.0; }
		else if (mm == 9) { c = sableFin(wp, B, F, detail); ref = vec3(200.0, 183.0, 144.0) / 255.0; }
		else if (mm == 10) { c = boueRetournee(wp, B, F, detail); ref = vec3(98.0, 78.0, 56.0) / 255.0; }
		else if (mm == 11) { c = boueArgile(wp, B, F, detail); ref = vec3(116.0, 104.0, 86.0) / 255.0; }
		else if (mm == 12) { c = neigePoudreuse(wp, B, F, detail); ref = vec3(0.95, 0.95, 0.93); }
		else if (mm == 13) { c = neigeSoufflee(wp, B, F, detail); ref = vec3(0.95, 0.95, 0.93); }
		else { c = neigeTassee(wp, B, F, detail); ref = vec3(0.84, 0.85, 0.85); }
		return c * base / ref;
	}
	vec4 p = tex_params[slot] * 2.0; // 0.5 in the data = the mockup's look
	float nu = p.x;
	float gr = p.y * detail;
	float de = tex_params[slot].z * 2.0;
	float co = p.w * detail;
	float k = 1.0;
	int m = motifs[slot];
	if (m == 0) { // prairie: dry and lush zones, shades, clumps (Voronoi) with soft edges, fine irregularities
		float D = fbm(wp / 260.0, 71.0, 4);
		base = mix(base, base * vec3(1.34, 1.07, 1.08), smoothstep(0.55, 0.75, D) * 0.6);
		base = mix(base, base * vec3(0.72, 0.87, 0.80), (1.0 - smoothstep(0.22, 0.42, D)) * 0.45);
		float tuft = smoothstep(0.58, 0.75, S);
		k = 0.78 + B * 0.38 * nu + 0.19 * (1.0 - nu) + (F - 0.5) * 0.22 * gr
			+ tuft * 0.05 * co * de - spot(wp, 5.0, 11.0, 0.05 * de) * 0.14 * co;
		vec2 wq = wp / 9.0 + (vec2(vnoise(wp / 14.0, 3.0), vnoise(wp / 14.0, 4.0)) - 0.5) * 1.4;
		vec3 vr = voro(wq);
		float gap = (1.0 - smoothstep(0.0, 0.12, vr.y - vr.x)) * smoothstep(0.35, 0.65, vnoise(wp / 7.0, 8.0));
		k += (vr.z - 0.5) * 0.16 * smoothstep(0.0, 0.35, vr.y - vr.x) - gap * 0.06 * co + (0.5 - vr.x) * 0.05 * co;
		k += (hash12(floor(wp / 1.3) + 7.0) - 0.5) * 0.08 * detail;
		k += (vnoise(wp / 2.2, 19.0) - 0.5) * 0.08 * detail;
		base = vec3(base.r * (0.95 + B * 0.1), base.g, base.b * (1.05 - B * 0.2));
	} else if (m == 1) { // cailloux: light and dark pebbles
		k = 0.80 + B * 0.25 * nu + 0.125 * (1.0 - nu) + (F - 0.5) * 0.30 * gr
			- spot(wp, 6.0, 21.0, 0.18 * de) * 0.20 * co + spot(wp, 5.0, 29.0, 0.12 * de) * 0.15 * co;
	} else if (m == 2) { // fissures: thin dark lines along the noise contours
		float Fc = fbm(wp / 30.0, 63.0, 3);
		float w = 0.012 * de + fwidth(Fc);
		float crack = 1.0 - smoothstep(0.0, w, abs(Fc - 0.5));
		k = 0.82 + B * 0.22 * nu + 0.11 * (1.0 - nu) + (S - 0.5) * 0.20 * gr - crack * 0.26 * co
			+ spot(wp, 7.0, 41.0, 0.08 * de) * 0.15 * co;
	} else if (m == 3) { // grain: fine regular grain
		k = 0.90 + B * 0.12 * nu + 0.06 * (1.0 - nu) + (F - 0.5) * 0.12 * gr
			+ spot(wp, 2.5, 51.0, 0.20 * de) * 0.08 * co - spot(wp, 3.0, 57.0, 0.12 * de) * 0.08 * co;
	} else { // aplat
		k = 1.0 + (B - 0.5) * 0.24 * nu;
	}
	vec3 c = base * k;
	float t = (tex_tint[slot] - 0.5) * 0.12;
	return c * vec3(1.0 + t, 1.0, 1.0 - t);
}

// Details (ADR-0013), drawn over the ground. d: density at this texel (0..1, × quantité); reg: regular
// distribution instead of the natural patches; ts: size factor (taille); aa: anti-aliasing width.
// Each returns rgb + coverage and raises the common shadow.

// Small sprigs seen from above: 3 to 5 blades from one root, bent by the wind.
vec4 detail_brins(vec2 wp, float d, bool reg, float ts, float aa, inout float shadow) {
	float cell = 5.0 * ts;
	vec2 n = floor(wp / cell);
	vec4 acc = vec4(0.0);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 c = n + vec2(float(i), float(j));
			float h = hash12(c + 101.0);
			float zone = smoothstep(0.5, 0.68, fbm(c * cell / 60.0, 97.0, 3));
			if (h > (reg ? d * 0.35 : d * (0.03 + 0.55 * zone))) {
				continue;
			}
			vec2 root = (c + vec2(hash12(c + 103.0), hash12(c + 107.0))) * cell;
			float size = (1.6 + hash12(c + 109.0) * 1.6) * ts;
			float nb = 3.0 + floor(hash12(c + 113.0) * 3.0);
			float rot = hash12(c + 127.0) * 6.2832;
			shadow = max(shadow, (1.0 - smoothstep(0.0, size * 0.7, length(wp - root - vec2(0.25, 0.35)))) * 0.3);
			for (int k = 0; k < 5; k++) {
				if (float(k) >= nb) {
					break;
				}
				float hk = hash12(c + float(k) * 7.3 + 131.0);
				float ang = rot + float(k) * 6.2832 / nb + (hk - 0.5) * 0.8;
				vec2 dir = vec2(cos(ang), sin(ang));
				float L = size * (0.6 + 0.4 * hk);
				vec2 tip = root + dir * L + WIND * L * 0.45;
				float t;
				float dist = segDist(wp, root, tip, t);
				float w = 0.26 * ts * (1.0 - t * 0.7);
				float m = 1.0 - smoothstep(w - aa, w + aa, dist);
				if (m > acc.a) {
					vec3 col = mix(vec3(0.33, 0.43, 0.19), vec3(0.64, 0.73, 0.35), t) * (0.88 + 0.24 * h);
					acc = vec4(col, m);
				}
			}
		}
	}
	return acc;
}

// Five-petal flowers with a yellow heart, in patches; one dominant species per patch.
vec4 detail_fleurs(vec2 wp, float d, bool reg, float ts, float aa, inout float shadow) {
	float fz = reg ? 1.0 : smoothstep(0.45, 0.62, fbm(wp / 45.0, 83.0, 3));
	if (fz <= 0.0) {
		return vec4(0.0);
	}
	float cell = 3.5 * ts;
	vec2 n = floor(wp / cell);
	vec4 acc = vec4(0.0);
	float species = hash12(floor(wp / 40.0) + 211.0);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 c = n + vec2(float(i), float(j));
			float h = hash12(c + 61.0);
			if (h > (reg ? d * 0.2 : d * 0.38 * fz)) {
				continue;
			}
			vec2 ctr = (c + vec2(hash12(c + 63.0), hash12(c + 67.0))) * cell;
			float R = (0.55 + hash12(c + 73.0) * 0.4) * ts;
			vec2 q = wp - ctr;
			float r = length(q);
			if (r > R * 1.6) {
				continue;
			}
			shadow = max(shadow, (1.0 - smoothstep(0.0, R * 1.3, length(q - vec2(0.2, 0.3)))) * 0.4);
			float a = atan(q.y, q.x) + hash12(c + 79.0) * 6.2832;
			float rr = R * (0.72 + 0.28 * cos(5.0 * a));
			float m = 1.0 - smoothstep(rr - aa, rr + aa, r);
			if (m <= 0.0) {
				continue;
			}
			float pick = hash12(c + 71.0) < 0.75 ? species : hash12(c + 83.0);
			vec3 petal = pick < 0.35 ? vec3(0.93, 0.92, 0.86) : (pick < 0.6 ? vec3(0.90, 0.80, 0.32)
				: (pick < 0.82 ? vec3(0.70, 0.58, 0.82) : vec3(0.55, 0.66, 0.88)));
			petal *= 0.92 + 0.12 * (1.0 - r / R);
			float heart = 1.0 - smoothstep(R * 0.26 - aa, R * 0.26 + aa, r);
			vec3 col = mix(petal, vec3(0.95, 0.72, 0.20), heart);
			if (m > acc.a) {
				acc = vec4(col, m);
			}
		}
	}
	return acc;
}

// Small pebbles lit from the top left, with a drop shadow; rare, sometimes in twos or threes.
vec4 detail_cailloux(vec2 wp, float d, bool reg, float ts, float aa0, inout float shadow) {
	float cell = 4.0 * ts;
	vec2 n = floor(wp / cell);
	vec4 acc = vec4(0.0);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 c = n + vec2(float(i), float(j));
			float h = hash12(c + 151.0);
			float cl = smoothstep(0.55, 0.8, vnoise(c * cell / 30.0, 17.0));
			if (h > (reg ? d * 0.08 : d * (0.025 + 0.16 * cl))) {
				continue;
			}
			vec2 ctr = (c + vec2(hash12(c + 153.0), hash12(c + 157.0))) * cell;
			float r = (0.45 + hash12(c + 159.0) * 0.9) * ts;
			float asp = 0.6 + hash12(c + 163.0) * 0.4;
			float ang = hash12(c + 167.0) * 3.1416;
			vec2 p = wp - ctr;
			vec2 q = vec2(cos(ang) * p.x + sin(ang) * p.y, -sin(ang) * p.x + cos(ang) * p.y) / vec2(r, r * asp);
			float aa = aa0 / (r * asp);
			float dist = length(q);
			vec2 sp = p - vec2(0.3, 0.4) * r;
			vec2 sq = vec2(cos(ang) * sp.x + sin(ang) * sp.y, -sin(ang) * sp.x + cos(ang) * sp.y) / vec2(r, r * asp);
			shadow = max(shadow, 1.0 - smoothstep(0.75, 1.35, length(sq)));
			float m = 1.0 - smoothstep(1.0 - aa, 1.0 + aa, dist);
			if (m <= 0.0) {
				continue;
			}
			vec3 stone = mix(vec3(0.56, 0.55, 0.51), vec3(0.64, 0.59, 0.49), hash12(c + 171.0)) * (0.82 + 0.3 * hash12(c + 173.0));
			vec2 lp = p / r;
			float lit = clamp(0.5 - 0.5 * dot(lp, normalize(vec2(1.0, 1.3))), 0.0, 1.0);
			vec3 col = stone * (0.72 + 0.45 * lit) * (1.0 - 0.18 * smoothstep(0.6, 1.0, dist));
			if (m > acc.a) {
				acc = vec4(col, m);
			}
		}
	}
	return acc;
}

// The stroke trace of this texel (band 4), rebuilt at this pixel from the offset to the texel centre.
TR read_trace(vec2 uv, ivec2 tc) {
	vec4 t = texelFetch(result, ivec2(tc.x, 4 * 258 + tc.y), 0);
	if (t.a < 0.5) {
		return TR(false, 0.0, 0.0, vec2(1.0, 0.0));
	}
	float ang = round(t.r * 255.0) / 256.0 * 6.2832;
	vec2 T = vec2(cos(ang), sin(ang));
	vec2 N = vec2(-T.y, T.x);
	vec2 off = (uv - (min(floor(uv * 256.0), vec2(255.0)) + 0.5) / 256.0) * 1024.0; // pixel - texel centre
	float across = (round(t.g * 255.0) - 128.0) / 4.0 + dot(off, N);
	float along = mod(round(t.b * 255.0) / 4.0 + dot(off, T), 64.0);
	return TR(true, across, along, T);
}

// One mark pressed into the ground (motif 14 to 21, ADR-0014 §2 and §5).
vec3 draw_mark(int m, vec3 col, vec2 wp, float d, float ts, float aa, GP g, TR t) {
	if (m == 14) { // steps
		float walkers = 1.0 + floor(clamp(d, 0.0, 1.0) * 2.99);
		return t.on ? stepsAt(col, wp, d, aa, g, t, 1e6, walkers) : trailsScattered(0, col, wp, d, aa, g);
	} else if (m == 15) { // hooves
		return t.on ? hoovesAt(col, wp, d, aa, g, t, 1e6) : trailsScattered(1, col, wp, d, aa, g);
	} else if (m == 16) { // ruts: without a painted stroke, lanes running east-west
		if (!t.on) {
			t = TR(true, mod(wp.y + 32.0, 64.0) - 32.0 + (vnoise(wp / 50.0, 77.0) - 0.5) * 6.0, 0.0, vec2(1.0, 0.0));
		}
		return rutsAt(col, wp, d, aa, g, t);
	} else if (m == 17) {
		return animals(col, wp / ts, d, aa / ts, g);
	} else if (m == 18) {
		return fracturesA(col, wp / ts, d, g);
	} else if (m == 19) {
		return fissuresA(col, wp / ts, d, g);
	} else if (m == 20) {
		return puddles(col, wp / ts, d, aa / ts);
	} else if (m == 21) {
		return icePatches(col, wp / ts, d, aa / ts);
	}
	return col;
}

// One plant or object (motif 0 to 13): rgb + coverage, raising the common shadow.
vec4 draw_object(int m, vec2 wp, float d, bool reg, float ts, float aa, inout float sh, GP g) {
	vec2 q = wp / ts;
	float a = aa / ts;
	if (m == 0) { return detail_brins(wp, d, reg, ts, aa, sh); }
	if (m == 1) { return detail_fleurs(wp, d, reg, ts, aa, sh); }
	if (m == 7) { return detail_cailloux(wp, d, reg, ts, aa, sh); }
	if (m == 2) { return dryTufts(q, d, a, sh); }
	if (m == 3) { return duneGrass(q, d, a, sh); }
	if (m == 4) { return moss(q, d, a, sh); }
	if (m == 5) { return roots(q, d, a, sh); }
	if (m == 6) { return seaweed(q, d, a, sh); }
	if (m == 8) { return gravel(q, d, a, sh); }
	if (m == 9) { return galets(q, d, a, sh); }
	if (m == 10) { return boulders(q, d, a, sh); }
	if (m == 11) { return shells(q, d, a, sh); }
	if (m == 12) { return driftwood(q, d, a, sh); }
	if (m == 13) { // leaves, darker where the ground holds water
		vec4 l = leaves(q, d, a, sh);
		l.rgb = mix(l.rgb, l.rgb * vec3(0.55, 0.5, 0.45), g.water);
		return l;
	}
	return vec4(0.0);
}

// Draws the details of this texel over col, slot by slot in drawing order (detail_order): marks pressed into
// the ground first, then plants and objects, each with its own shadow.
vec3 draw_details(vec3 col, vec2 wp, vec2 uv, float upp, GP g) {
	float vis = clamp(2.2 - upp * 0.8, 0.0, 1.0); // details fade out when zoomed out
	if (vis <= 0.0 || detail_order[0] < 0) {
		return col;
	}
	ivec2 tc = ivec2(1.0 + min(floor(uv * 256.0), vec2(255.0))); // this texel in a band (1-texel border)
	ivec4 b0 = ivec4(round(texelFetch(result, ivec2(tc.x, 2 * 258 + tc.y), 0) * 255.0));
	ivec4 b1 = ivec4(round(texelFetch(result, ivec2(tc.x, 3 * 258 + tc.y), 0) * 255.0));
	int bytes[8] = int[8](b0.x, b0.y, b0.z, b0.w, b1.x, b1.y, b1.z, b1.w);
	float aa = max(upp * 0.7, 0.03);
	bool traced = false;
	TR t = TR(false, 0.0, 0.0, vec2(1.0, 0.0));
	for (int o = 0; o < 8; o++) {
		int s = detail_order[o];
		if (s < 0) {
			break;
		}
		int bv = bytes[s];
		int m = detail_motif[s];
		if (m < 0 || bv < 2) {
			continue;
		}
		float d = float(bv >> 1) / 127.0 * detail_quantite[s];
		float ts = max(detail_taille[s], 0.05);
		if (m >= 14) {
			if (!traced && m <= 16) {
				t = read_trace(uv, tc);
				traced = true;
			}
			col = mix(col, draw_mark(m, col, wp, d, ts, aa, g, t), vis);
		} else {
			float sh = 0.0;
			vec4 got = draw_object(m, wp, d, (bv & 1) == 1, ts, aa, sh, g);
			col = mix(col, col * g.tint, clamp(sh, 0.0, 1.0) * 0.85 * vis);
			col = mix(col, got.rgb, got.a * vis);
		}
	}
	return col;
}

void fragment() {
	vec2 wuv = (1.0 + UV * 256.0) / 258.0;
	wuv.y = clamp(wuv.y, 0.5 / 258.0, 257.5 / 258.0); // never sample outside the band
	vec4 w0 = texture(result, vec2(wuv.x, wuv.y / 5.0));
	vec4 w1 = texture(result, vec2(wuv.x, (1.0 + wuv.y) / 5.0));
	float w[8] = float[8](w0.r, w0.g, w0.b, w0.a, w1.r, w1.g, w1.b, w1.a);

	vec2 wp = world_pos;
	float upp = length(fwidth(wp)); // world units per pixel
	float detail = clamp(2.5 - upp * 0.5, 0.0, 1.0); // fades the finest grain when zoomed out
	float B = fbm(wp / 140.0, 91.0, 4);
	float F = fbm(wp / 9.0, 37.0, 3);
	float S = fbm(vec2(wp.x / 5.0 + wp.y / 16.0, wp.y / 22.0), 55.0, 3);

	float h = texture(height_tex, (UV * 256.0 + 12.0) / 280.0).r * 255.0;
	float firm = smoothstep(134.0, 148.0, h + (vnoise(wp / 22.0, 5.0) - 0.5) * 9.0 + (vnoise(wp / 6.0, 9.0) - 0.5) * 4.0);
	if (vierge_slot >= 0) {
		for (int i = 0; i < 8; i++) {
			if (i != vierge_slot) { w[i] *= firm; }
		}
		float painted = 0.0;
		for (int i = 0; i < 8; i++) {
			if (i != vierge_slot) { painted += w[i]; }
		}
		w[vierge_slot] = max(1.0 - painted, 0.0);
	}

	float sel[8];
	float tot = 0.0;
	for (int i = 0; i < 8; i++) {
		float v = w[i];
		if (v <= 0.002) {
			sel[i] = 0.0;
			continue;
		}
		float e = fbm(wp / edge_noise_scale, type_seeds[i] * 5.0 + 1.0, 4);
		v = pow(v * (0.45 + e * 1.1), sharpen);
		sel[i] = v;
		tot += v;
	}
	vec3 col = vec3(0.0);
	if (tot > 0.0) {
		for (int i = 0; i < 8; i++) {
			if (sel[i] <= 0.0) {
				continue;
			}
			float s = sel[i] / tot;
			col += shade(i, wp, B, F, S, detail) * s;
		}
	} else {
		col = palette_colors[0].rgb;
	}

	// How the ground under this pixel receives marks: the "marques" of its types, mixed like their colours.
	GP gp = GP(0.0, vec3(0.0), 0.0, 0.0, 0.0);
	if (tot > 0.0) {
		for (int i = 0; i < 8; i++) {
			float s = sel[i] / tot;
			gp.depth += tex_marks[i].x * s;
			gp.soft += tex_marks[i].y * s;
			gp.rim += tex_marks[i].z * s;
			gp.water += tex_marks[i].w * s;
			gp.tint += mark_shadow[i].rgb * s;
		}
	} else {
		gp = GP(tex_marks[0].x, mark_shadow[0].rgb, tex_marks[0].y, tex_marks[0].z, tex_marks[0].w);
	}
	col = draw_details(col, wp, UV, fwidth(wp).x, gp);

	// Reference grid, with G (1 px at any zoom); the water shader draws it over the water.
	vec2 g = UV * grid_cells;
	vec2 d = abs(fract(g - 0.5) - 0.5) / fwidth(g);
	float line = 1.0 - clamp(min(d.x, d.y), 0.0, 1.0);
	vec2 de = min(UV, 1.0 - UV) / fwidth(UV);
	float edge = 1.0 - clamp(min(de.x, de.y), 0.0, 1.0);
	float a = grid_everywhere ? max(line * grid_alpha, edge * edge_alpha) * 1.6 : 0.0;
	COLOR = vec4(mix(col, grid_color.rgb, a), 1.0);
}
