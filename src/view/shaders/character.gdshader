// Character parts (ADR-0016 §3, update of task 7): one instance per part, a quad of CharacterAtlas.UNITS units
// centred on the part's anchor. VERTEX is that local quad: the instance transform is applied after vertex(). The
// transform only scales, mirrors and moves, so the animations are applied here in local units. Compatibility keeps
// the custom data in half floats (integers exact up to 2048), hence the packing:
//   INSTANCE_CUSTOM.x = cell + 128 × segment + 1024 × mirror, segment 0 ground, 1 left leg, 2 right leg, 3 body,
//     4 head, 5 eyes;
//   INSTANCE_CUSTOM.y = phase step (0..15, phase = step ÷ 16) + 16 × blink step (0..15, period 2.5 to 6 s)
//     + 256 × anim;
//   INSTANCE_CUSTOM.z = the individual's scale over the part's vertical scale (1 ÷ tete for the head parts, else 1);
//   INSTANCE_CUSTOM.w = the part's vertical over horizontal scale, signed by the mirrors.
// The lean is a shear around the foot: dx = lean × w × (h × z − VERTEX.y), h the anchor's height above the foot
// in character units (12 for the body, 16.2 for the head). The fragment composes the three atlases like
// decor.gdshader: mass tinted by the instance colour, outline under, fixed colours over; premultiplied.
shader_type canvas_item;
render_mode blend_premul_alpha;

uniform sampler2D dessous_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D dessus_tex : filter_linear_mipmap, repeat_disable;
uniform int columns = 8;
uniform vec2 cell_uv = vec2(0.125, 0.125);
uniform bool blink = true;
uniform int closed_cell = 0;

varying vec4 tint;

void vertex() {
	tint = COLOR;
	int x = int(INSTANCE_CUSTOM.x + 0.5);
	int y = int(INSTANCE_CUSTOM.y + 0.5);
	int cell = x % 128;
	int seg = (x / 128) % 8;
	int anim = (y / 256) % 4;
	float period = 2.5 + float((y / 16) % 16) * (3.5 / 15.0);
	float tt = TIME + float(y % 16) / 16.0 * 10.0;
	if (seg == 5 && blink && mod(tt, period) < 0.12) {
		cell = closed_cell;
	}
	if (seg > 0) {
		float bob = 0.0;
		float lean = 0.0;
		float lift_l = 0.0;
		float lift_r = 0.0;
		if (anim == 0) {
			bob = sin(tt * 2.4) * 0.35;
		} else if (anim == 1 || anim == 2) {
			bool run = anim == 2;
			float p = sin(tt * (run ? 13.0 : 8.0));
			float amp = run ? 1.6 : 1.0;
			lift_l = max(0.0, p) * amp;
			lift_r = max(0.0, -p) * amp;
			bob = -abs(p) * (run ? 0.9 : 0.5);
			lean = run ? 0.12 : 0.0;
		} else {
			float u = fract(tt / 1.4);
			float k = max(0.0, sin(u * TAU));
			lean = k * 0.22;
			bob = -k * 0.8;
		}
		float dy = bob;
		if (seg == 1) {
			dy -= lift_l;
		} else if (seg == 2) {
			dy -= lift_r;
		}
		VERTEX.y += dy * INSTANCE_CUSTOM.z;
		if (seg >= 3) {
			float h = seg == 3 ? 12.0 : 16.2;
			VERTEX.x += lean * INSTANCE_CUSTOM.w * (h * INSTANCE_CUSTOM.z - VERTEX.y);
		}
	}
	UV = (vec2(float(cell % columns), float(cell / columns)) + UV) * cell_uv;
}

void fragment() {
	vec4 under = texture(dessous_tex, UV);
	vec4 mass = texture(TEXTURE, UV);
	vec4 over = texture(dessus_tex, UV);
	vec4 col = vec4(mass.rgb * 2.0 * tint.rgb, mass.a);
	col = col + under * (1.0 - col.a);
	col = over + col * (1.0 - over.a);
	COLOR = col * tint.a;
}
