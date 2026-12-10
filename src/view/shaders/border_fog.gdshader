// Front layer of fog (ADR-0021 §3): over the decor and the characters, around the terrain edge. The distance to the
// edge is warped by a drifting noise, so the terrain fades to black along a ragged line instead of the square of
// the chunks, and a cold fog lies over that line. Elsewhere it is fully transparent.
shader_type canvas_item;

#include "res://src/view/shaders/border_common.gdshaderinc"

uniform bool enabled = true;
uniform vec4 fog_color : source_color = vec4(0.50, 0.56, 0.64, 1.0);
uniform float fog_max = 0.55;
uniform vec4 fade_color : source_color = vec4(0.15, 0.165, 0.185, 1.0); // the void by the edge, under its fog
uniform float warp = 320.0;        // world units the large noise pushes the visible edge inwards
uniform float warp_detail = 160.0; // and the fine noise
uniform float fade_band = 220.0;   // world units over which the terrain fades into the void

varying vec2 world_pos;

void vertex() {
	world_pos = VERTEX;
}

void fragment() {
	COLOR = vec4(0.0);
	if (enabled) {
		float d = edge_distance(world_pos);
		// Past this the fog band is below 1/1000: no seam where the work stops.
		if (d > -(warp + warp_detail + 600.0) && d < 1.1 * chunk_size) {
			float n = fbm(world_pos / 520.0 - TIME * vec2(0.010, -0.007), 3);
			float m = fbm(world_pos / 900.0 + TIME * vec2(0.006, 0.004), 3);
			float wl = fbm(world_pos / 1400.0 + TIME * vec2(0.004, 0.002), 3);
			// Only ever pushed inwards: the square edge stays in the dark, the visible edge wanders inside it.
			float dw = d + smoothstep(0.25, 0.75, wl) * warp + n * warp_detail;
			// The terrain fades into the colour of the void by the edge, along the warped line.
			// The square edge itself always sits in the dark, so only the warped line shows.
			// Just outside, the same colour eases into the void (and hides the last pixel of the chunks).
			float k = d < 0.0 ? smoothstep(-fade_band, 0.0, dw) : 1.0 - smoothstep(40.0, 320.0, d + (n - 0.5) * 360.0);
			// Fog: thickest on the warped edge, with a thinner tail out into the void.
			float band = exp(-((dw + 40.0) / 220.0) * ((dw + 40.0) / 220.0));
			float tail = (1.0 - smoothstep(0.0, chunk_size, max(d, 0.0))) * 0.45 * smoothstep(-200.0, 0.0, d);
			float a = fog_max * max(band, tail) * (0.25 + 0.75 * smoothstep(0.30, 0.72, m));
			float alpha = 1.0 - (1.0 - k) * (1.0 - a);
			vec3 rgb = fade_color.rgb * k * (1.0 - a) + fog_color.rgb * a;
			COLOR = vec4(alpha > 0.0 ? rgb / alpha : vec3(0.0), alpha);
		}
	}
}
