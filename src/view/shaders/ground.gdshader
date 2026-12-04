// Procedural ground (ADR-0012): blend of the combined palette's types, each with its own computed grain
// (motif + parameters, from data/ground_types.json), irregular transitions, and the reference grid
// on blank play space only (or everywhere with G). All noise is in world coordinates: no seams.
shader_type canvas_item;

// Combined result of the chunk's layers (ADR-0013), 258 x 774: band 0 = weights 0-3, band 1 = weights 4-7,
// band 2 = details. Each band is 258 x 258 with a 1-texel border from the neighbours.
uniform sampler2D result : filter_linear, repeat_disable;
uniform vec4 palette_colors[8];
uniform int motifs[8];          // 0 prairie, 1 cailloux, 2 fissures, 3 grain, 4 aplat
uniform vec4 tex_params[8];     // nuance, grain, densite, contraste
uniform float tex_tint[8];      // teinte: 0 cool .. 1 warm
uniform float type_seeds[8];    // index of the type in the registry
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

float vnoise(vec2 x, float s) {
	vec2 i = floor(x);
	vec2 f = x - i;
	vec2 u = f * f * (3.0 - 2.0 * f);
	vec2 o = vec2(s * 17.13, s * 31.71);
	float a = hash12(i + o);
	float b = hash12(i + vec2(1.0, 0.0) + o);
	float c = hash12(i + vec2(0.0, 1.0) + o);
	float d = hash12(i + vec2(1.0, 1.0) + o);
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

// Grain of one type at this point. B: large shade, F: fine noise, S: tufts/streaks.
vec3 shade(int slot, vec2 wp, float B, float F, float S, float detail) {
	vec3 base = palette_colors[slot].rgb;
	vec4 p = tex_params[slot] * 2.0; // 0.5 in the data = the mockup's look
	float nu = p.x;
	float gr = p.y * detail;
	float de = tex_params[slot].z * 2.0;
	float co = p.w * detail;
	float k = 1.0;
	int m = motifs[slot];
	if (m == 0) { // prairie: shades and tufts
		float tuft = smoothstep(0.58, 0.75, S);
		k = 0.78 + B * 0.38 * nu + 0.19 * (1.0 - nu) + (F - 0.5) * 0.22 * gr
			+ tuft * 0.05 * co * de - spot(wp, 5.0, 11.0, 0.05 * de) * 0.14 * co;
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

void fragment() {
	vec2 wuv = (1.0 + UV * 256.0) / 258.0;
	wuv.y = clamp(wuv.y, 0.5 / 258.0, 257.5 / 258.0); // never sample outside the band
	vec4 w0 = texture(result, vec2(wuv.x, wuv.y / 3.0));
	vec4 w1 = texture(result, vec2(wuv.x, (1.0 + wuv.y) / 3.0));
	float w[8] = float[8](w0.r, w0.g, w0.b, w0.a, w1.r, w1.g, w1.b, w1.a);

	vec2 wp = world_pos;
	float upp = length(fwidth(wp)); // world units per pixel
	float detail = clamp(2.5 - upp * 0.5, 0.0, 1.0); // fades the finest grain when zoomed out
	float B = fbm(wp / 140.0, 91.0, 4);
	float F = fbm(wp / 9.0, 37.0, 3);
	float S = fbm(vec2(wp.x / 5.0 + wp.y / 16.0, wp.y / 22.0), 55.0, 3);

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
	float vierge_share = 0.0;
	if (tot > 0.0) {
		for (int i = 0; i < 8; i++) {
			if (sel[i] <= 0.0) {
				continue;
			}
			float s = sel[i] / tot;
			col += shade(i, wp, B, F, S, detail) * s;
			if (i == vierge_slot) {
				vierge_share = s;
			}
		}
	} else {
		col = palette_colors[0].rgb;
		vierge_share = vierge_slot == 0 ? 1.0 : 0.0;
	}

	// Reference grid: on blank play space only, or everywhere with G (1 px at any zoom).
	vec2 g = UV * grid_cells;
	vec2 d = abs(fract(g - 0.5) - 0.5) / fwidth(g);
	float line = 1.0 - clamp(min(d.x, d.y), 0.0, 1.0);
	vec2 de = min(UV, 1.0 - UV) / fwidth(UV);
	float edge = 1.0 - clamp(min(de.x, de.y), 0.0, 1.0);
	float vg = grid_everywhere ? 1.0 : vierge_share;
	float boost = (grid_everywhere && vierge_share < 0.5) ? 1.6 : 1.0;
	float a = max(line * grid_alpha, edge * edge_alpha) * vg * boost;
	COLOR = vec4(mix(col, grid_color.rgb, a), 1.0);
}
