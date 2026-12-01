shader_type canvas_item;
render_mode blend_add, unshaded;
// Latent Space lattice floor: a perspective grid drawn entirely in the fragment shader on one
// quad (UV.y = 0 at the horizon, 1 nearest the camera), scrolling toward the viewer.
uniform vec4 line_color : source_color = vec4(0.62, 0.45, 1.0, 0.55);
uniform float speed = 0.35;
uniform float cells = 9.0;

void fragment() {
	float y = max(UV.y, 0.015);
	float depth = 1.0 / y;
	float z = depth * 0.6 + TIME * speed;
	float x = (UV.x - 0.5) * depth * cells * 0.25;
	float dz = fwidth(z);
	float dx = fwidth(x);
	float hl = 1.0 - smoothstep(0.0, dz * 1.6, abs(fract(z + 0.5) - 0.5));
	float vl = 1.0 - smoothstep(0.0, dx * 1.6, abs(fract(x + 0.5) - 0.5));
	float fade = smoothstep(0.02, 0.4, UV.y);
	COLOR = vec4(line_color.rgb, max(hl, vl) * fade * line_color.a);
}
