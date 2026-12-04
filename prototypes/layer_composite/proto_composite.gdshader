// Prototype jetable (ADR-0013, tâche 1) : combinaison des tranches de calques d'un bloc.
// Sortie 258 × 774 : bande 0 = poids 0-3, bande 1 = poids 4-7, bande 2 = détails.
shader_type canvas_item;
render_mode blend_disabled, unshaded;

uniform sampler2DArray g0_layers : filter_nearest;
uniform sampler2DArray g1_layers : filter_nearest;
uniform sampler2DArray det_layers : filter_nearest;
uniform int slice_count = 0;
uniform float opacity[32];
uniform int det_index[32];
// remap[i * 8 + s] : emplacement combiné du slot s de la tranche i ; -1 transparent, -2 écarté.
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
		vec4 a0 = texture(g0_layers, vec3(uv, float(i)));
		vec4 a1 = texture(g1_layers, vec3(uv, float(i)));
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
