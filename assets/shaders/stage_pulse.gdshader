shader_type canvas_item;
render_mode blend_add, unshaded;
// Glowing floor edge: UV.x = position along the edge (0..1). A bright pulse runs along it.
uniform float speed = 0.22;
uniform float base = 0.75;

void fragment() {
	float d = abs(fract(TIME * speed) - UV.x);
	d = min(d, 1.0 - d);
	float pulse = smoothstep(0.09, 0.0, d);
	float d2 = abs(fract(TIME * speed + 0.5) - UV.x);
	d2 = min(d2, 1.0 - d2);
	pulse = max(pulse, smoothstep(0.05, 0.0, d2) * 0.6);
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0), pulse * 0.6);
	COLOR.a *= base + (1.0 - base) * sin(TIME * 2.1) * 0.5 + pulse * 0.8;
}
