shader_type canvas_item;
render_mode blend_add, unshaded;
// Server LEDs: UV.x = per-LED phase (0..1), UV.y = blink rate in Hz (0 = steady glow).
// Each LED switches on/off on its own pseudo-random pattern; zero CPU per frame.
uniform float duty = 0.62;

void fragment() {
	float ph = UV.x;
	float rate = UV.y;
	float on = 1.0;
	if (rate > 0.0) {
		float n = fract(sin(floor(TIME * rate + ph * 13.7) * 91.31 + ph * 47.13) * 43758.547);
		on = step(1.0 - duty, n);
	}
	COLOR.a *= mix(0.14, 1.0, on);
}
