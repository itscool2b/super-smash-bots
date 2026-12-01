shader_type canvas_item;
// One material per fighter puppet, shared by every polygon of that puppet (ART_DIRECTION.md sections 4-5).
// UV.x carries the polygon's role, so one material can draw the whole puppet:
//   0 = fill: base, shadow and highlight cel bands (colour comes from the vertex colour)
//   1 = rim crescent: UV.y is the crescent's outward direction (radians, part-local space).
//       It glows only while that direction faces the stage's rim light in WORLD space, so
//       bone rotation and facing flips keep the rim on the correct side.
//   2 = ink: outlines and pupils, never lit or flashed.

uniform vec4 rim_color : source_color = vec4(0.44, 0.89, 1.0, 1.0);
uniform vec2 rim_dir = vec2(1.0, -0.35);
uniform float rim_strength = 0.9;
uniform float flash = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0);
uniform float sil_paper = 0.0;
uniform float sil_ink = 0.0;
uniform vec4 ink_color : source_color = vec4(0.082, 0.071, 0.11, 1.0);
uniform vec4 paper_color : source_color = vec4(0.984, 0.973, 0.949, 1.0);
uniform float fade = 1.0;

varying float v_rim;
varying float v_role;

void vertex() {
	v_role = UV.x;
	v_rim = 0.0;
	if (UV.x > 0.5 && UV.x < 1.5) {
		vec2 local_n = vec2(cos(UV.y), sin(UV.y));
		vec2 world_n = (MODEL_MATRIX * vec4(local_n, 0.0, 0.0)).xy;
		float l = length(world_n);
		world_n = l > 0.0001 ? world_n / l : vec2(1.0, 0.0);
		v_rim = smoothstep(0.15, 0.7, dot(world_n, normalize(rim_dir)));
	}
}

void fragment() {
	vec4 c = COLOR;
	float sil = max(sil_paper, sil_ink);
	if (v_role > 1.5) {
		c.rgb = mix(c.rgb, paper_color.rgb, sil);
	} else if (v_role > 0.5) {
		c = vec4(mix(rim_color.rgb, flash_color.rgb, flash), c.a * v_rim * rim_strength * (1.0 - sil));
	} else {
		c.rgb = mix(c.rgb, flash_color.rgb, flash);
		c.rgb = mix(c.rgb, paper_color.rgb, sil_paper);
		c.rgb = mix(c.rgb, ink_color.rgb, sil_ink);
	}
	c.a *= fade;
	COLOR = c;
}
