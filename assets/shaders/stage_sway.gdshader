shader_type canvas_item;
// Hanging cables: UV.x = phase, UV.y = sway amplitude in px for this vertex (0 at the anchors).
uniform float speed = 0.9;

void vertex() {
	VERTEX.x += sin(TIME * speed * (0.8 + fract(UV.x * 7.0) * 0.5) + UV.x * 6.2831) * UV.y;
	VERTEX.y += cos(TIME * speed * 0.7 + UV.x * 3.0) * UV.y * 0.15;
}
