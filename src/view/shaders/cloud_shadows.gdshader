// Cloud shadows (ADR-0021 §4): large soft dark patches drifting slowly over the unlocked terrain only
// (about one chunk a minute), at most 18 % darker. Over the decor and the characters, under the front fog.
shader_type canvas_item;

#include "res://src/view/shaders/border_common.gdshaderinc"

uniform bool enabled = true;
uniform vec4 shadow_color : source_color = vec4(0.027, 0.035, 0.047, 1.0); // #07090c
uniform float strength = 0.18;
uniform float scale = 2048.0;          // world units per noise unit: patches about two chunks wide
uniform vec2 drift = vec2(0.0083, 0.0031); // noise units per second: a chunk in about a minute

varying vec2 world_pos;

void vertex() {
	world_pos = VERTEX;
}

void fragment() {
	COLOR = vec4(0.0);
	if (enabled && chunk_open(ivec2(floor(world_pos / chunk_size)))) {
		float n = fbm(world_pos / scale + TIME * drift, 3);
		COLOR = vec4(shadow_color.rgb, smoothstep(0.48, 0.78, n) * strength);
	}
}
