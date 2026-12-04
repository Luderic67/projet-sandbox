// Combines the layer slices of one chunk (ADR-0013, details palettes ADR-0014), from bottom to top, starting
// from 100 % vierge. Output 258 × 1290: band 0 = combined weights 0-3, band 1 = weights 4-7, band 2 = details
// slots 0-3, band 3 = details slots 4-7, band 4 = stroke trace.
// Rules: coverage a = o (1 - t); weights res (1 - a) + o w; details det (1 - a), then max with o d kind by kind
// (the distribution bit follows the max). The trace comes from the layer giving the max of a kind that follows
// the stroke. Types left out (more than 8) are removed and the rest renormalised.
shader_type canvas_item;
render_mode blend_disabled, unshaded;

uniform sampler2DArray g0_layers : filter_nearest;
uniform sampler2DArray g1_layers : filter_nearest;
uniform sampler2DArray det_layers : filter_nearest;   // 258 × 516 slices: details bands 0-3 and 4-7
uniform sampler2DArray trace_layers : filter_nearest; // 258 × 258 slices
uniform int slice_count = 0;
uniform int g0_index[32];
uniform int g1_index[32];    // -1: the slice has no second weight image
uniform int det_index[32];   // -1: the slice has no details
uniform int trace_index[32]; // -1: the slice has no stroke trace
uniform float opacity[32];
// remap[i * 8 + s]: combined slot of the slice's slot s; -1 transparent, -2 left out.
uniform int remap[256];
// det_src[i * 8 + o]: details slot of slice i feeding combined details slot o; -1 none.
uniform int det_src[256];
// out_dir[o]: 1 when the combined details slot o follows the stroke.
uniform int out_dir[8];
// Number of combined details slots in use, and whether one of them follows the stroke: bands left empty skip
// the details loop.
uniform int det_count = 0;
uniform bool any_dir = false;

void fragment() {
	float band = floor(UV.y * 5.0);
	vec2 uv = vec2(UV.x, fract(UV.y * 5.0));
	if ((band > 1.5 && det_count == 0) || (band > 2.5 && band < 3.5 && det_count <= 4) || (band > 3.5 && !any_dir)) {
		COLOR = vec4(0.0); // nothing in this band
	} else {
	float res[8];
	res[0] = 1.0;
	for (int k = 1; k < 8; k++) { res[k] = 0.0; }
	float dropped = 0.0;
	float det[8];
	float reg[8];
	for (int k = 0; k < 8; k++) { det[k] = 0.0; reg[k] = 0.0; }
	float best = 0.0;
	vec4 trace = vec4(0.0);
	for (int i = 0; i < slice_count; i++) {
		vec4 a0 = texture(g0_layers, vec3(uv, float(g0_index[i])));
		vec4 a1 = vec4(0.0);
		if (g1_index[i] >= 0) {
			a1 = texture(g1_layers, vec3(uv, float(g1_index[i])));
		}
		float w[8] = float[8](a0.r, a0.g, a0.b, a0.a, a1.r, a1.g, a1.b, a1.a);
		float o = opacity[i];
		float t = 0.0;
		for (int s = 0; s < 8; s++) {
			if (remap[i * 8 + s] == -1) { t += w[s]; }
		}
		float a = o * (1.0 - t);
		for (int k = 0; k < 8; k++) { res[k] *= 1.0 - a; }
		dropped *= 1.0 - a;
		for (int s = 0; s < 8; s++) {
			int m = remap[i * 8 + s];
			if (m >= 0) { res[m] += o * w[s]; }
			else if (m == -2) { dropped += o * w[s]; }
		}
		if (band < 1.5) {
			continue; // weights only
		}
		for (int k = 0; k < 8; k++) { det[k] *= 1.0 - a; }
		best *= 1.0 - a;
		int di = det_index[i];
		if (di >= 0) {
			ivec4 b0 = ivec4(round(texture(det_layers, vec3(uv.x, uv.y * 0.5, float(di))) * 255.0));
			ivec4 b1 = ivec4(round(texture(det_layers, vec3(uv.x, 0.5 + uv.y * 0.5, float(di))) * 255.0));
			int bytes[8] = int[8](b0.r, b0.g, b0.b, b0.a, b1.r, b1.g, b1.b, b1.a);
			float ldir = 0.0;
			for (int k = 0; k < 8; k++) {
				int s = det_src[i * 8 + k];
				if (s < 0) { continue; }
				int byte = bytes[s];
				float dens = float(byte >> 1) / 127.0 * o;
				if (out_dir[k] == 1) { ldir = max(ldir, dens); }
				if (dens > det[k]) {
					det[k] = dens;
					reg[k] = float(byte & 1);
				}
			}
			if (ldir > 0.0 && ldir >= best) {
				best = ldir;
				if (trace_index[i] >= 0) {
					trace = texture(trace_layers, vec3(uv, float(trace_index[i])));
				}
			}
		}
	}
	if (band < 1.5) {
		float keep = max(1.0 - dropped, 1e-6);
		for (int k = 0; k < 8; k++) { res[k] /= keep; }
		COLOR = band < 0.5 ? vec4(res[0], res[1], res[2], res[3]) : vec4(res[4], res[5], res[6], res[7]);
	} else if (band < 3.5) {
		int base = band < 2.5 ? 0 : 4;
		vec4 bytes;
		for (int q = 0; q < 4; q++) {
			float v = round(det[base + q] * 127.0);
			bytes[q] = v > 0.0 ? v * 2.0 + reg[base + q] : 0.0;
		}
		COLOR = bytes / 255.0;
	} else {
		COLOR = trace;
	}
	}
}
