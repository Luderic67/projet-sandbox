// Combines the layer slices of one chunk (ADR-0013), from bottom to top, starting from 100 % vierge.
// Output 258 × 774: band 0 = combined weights 0-3, band 1 = weights 4-7, band 2 = combined details.
// Rules: coverage a = o (1 - t); weights res (1 - a) + o w; details det (1 - a), then max with o d (the
// distribution bit follows the max). Types left out (more than 8) are removed and the rest renormalised.
shader_type canvas_item;
render_mode blend_disabled, unshaded;

uniform sampler2DArray g0_layers : filter_nearest;
uniform sampler2DArray g1_layers : filter_nearest;
uniform sampler2DArray det_layers : filter_nearest;
uniform int slice_count = 0;
uniform int g0_index[32];
uniform int g1_index[32];  // -1: the slice has no second weight image
uniform int det_index[32]; // -1: the slice has no details
uniform float opacity[32];
// remap[i * 8 + s]: combined slot of the slice's slot s; -1 transparent, -2 left out.
uniform int remap[256];

void fragment() {
	float band = floor(UV.y * 3.0);
	vec2 uv = vec2(UV.x, fract(UV.y * 3.0));
	float res[8];
	res[0] = 1.0;
	for (int k = 1; k < 8; k++) { res[k] = 0.0; }
	float dropped = 0.0;
	vec4 det = vec4(0.0);
	vec4 reg = vec4(0.0);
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
		det *= 1.0 - a;
		int di = det_index[i];
		if (di >= 0) {
			vec4 d = texture(det_layers, vec3(uv, float(di)));
			ivec4 b = ivec4(round(d * 255.0));
			vec4 dens = vec4(b >> ivec4(1)) / 127.0 * o;
			vec4 r = vec4(b & ivec4(1));
			bvec4 up = greaterThan(dens, det);
			det = mix(det, dens, vec4(up));
			reg = mix(reg, r, vec4(up));
		}
	}
	float keep = max(1.0 - dropped, 1e-6);
	for (int k = 0; k < 8; k++) { res[k] /= keep; }
	if (band < 0.5) {
		COLOR = vec4(res[0], res[1], res[2], res[3]);
	} else if (band < 1.5) {
		COLOR = vec4(res[4], res[5], res[6], res[7]);
	} else {
		vec4 bytes = round(det * 127.0) * 2.0 + reg;
		COLOR = bytes / 255.0;
	}
}
