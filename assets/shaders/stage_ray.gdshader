shader_type canvas_item;
render_mode blend_add, unshaded;
// Volumetric light shafts: vertex alpha does the falloff, UV.x = phase, UV.y = 1 on the far
// (bottom) vertices so the shaft tips drift slightly.
void vertex() {
	VERTEX.x += sin(TIME * 0.31 + UV.x * 6.2831) * 18.0 * UV.y;
}

void fragment() {
	COLOR.a *= 0.62 + 0.38 * sin(TIME * (0.45 + UV.x * 0.3) + UV.x * 6.2831);
}
