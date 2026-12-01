class_name FighterArt
extends RefCounted
## Fighter rendering on top of the official brand marks (see Brand and assets/logos/SOURCES.md),
## plus small shape helpers shared by the UI.


static func ellipse(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color, seg := 18) -> void:
	var pts := PackedVector2Array()
	for i in seg:
		var a := TAU * i / seg
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	ci.draw_colored_polygon(pts, col)


static func rrect(ci: CanvasItem, r: Rect2, rad: float, col: Color) -> void:
	ci.draw_colored_polygon(rrect_points(r, rad), col)


static func rrect_points(r: Rect2, rad: float) -> PackedVector2Array:
	rad = minf(rad, minf(r.size.x, r.size.y) * 0.5)
	var pts := PackedVector2Array()
	var corners := [r.position + Vector2(r.size.x - rad, rad), r.position + Vector2(r.size.x - rad, r.size.y - rad),
		r.position + Vector2(rad, r.size.y - rad), r.position + Vector2(rad, rad)]
	var starts := [-PI / 2, 0.0, PI / 2, PI]
	for k in 4:
		for i in 6:
			var a: float = starts[k] + (PI / 2) * i / 5.0
			pts.append(corners[k] + Vector2(cos(a), sin(a)) * rad)
	return pts


static func rrect_outline(ci: CanvasItem, r: Rect2, rad: float, col: Color, width := 2.0) -> void:
	var p := rrect_points(r, rad)
	p.append(p[0])
	ci.draw_polyline(p, col, width, true)


## Draws a fighter's official mark centered on `c`. `facing` is ignored on purpose:
## marks are never mirrored. pose keys: rot, alpha, scale.
static func draw_fighter(ci: CanvasItem, id: String, c: Vector2, s: float, _facing: int, _t: float, pose := {}) -> void:
	Brand.draw_sprite(ci, id, c, s * pose.get("scale", 1.0), pose.get("rot", 0.0), pose.get("alpha", 1.0))


static func ui_color(id: String) -> Color:
	return Brand.accent(id)
