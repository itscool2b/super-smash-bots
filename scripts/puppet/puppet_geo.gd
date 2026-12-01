class_name PuppetGeo
extends RefCounted
## Vector geometry for puppet parts: primitive shapes, plush fur edges, ink offsets and the
## cel-band cuts (shadow / highlight / rim crescents) described in ART_DIRECTION.md section 5.
## Every polygon here is in Godot's y-down space and uses the orientation of `ellipse()`
## (positive shoelace area), so outward normals are (d.y, -d.x) for an edge direction d.


static func ellipse(c: Vector2, rx: float, ry: float, n := 32, rot := 0.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry).rotated(rot))
	return pts


static func circle(c: Vector2, r: float, n := 32) -> PackedVector2Array:
	return ellipse(c, r, r, n)


## |x/rx|^p + |y/ry|^p = 1. `top_p` (if >= 0) gives the upper half a different exponent,
## for bean / dome shapes.
static func superellipse(c: Vector2, rx: float, ry: float, p := 2.6, n := 48, top_p := -1.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		var ca := cos(a)
		var sa := sin(a)
		var e := p if (top_p < 0.0 or sa > 0.0) else top_p
		pts.append(c + Vector2(signf(ca) * pow(absf(ca), 2.0 / e) * rx, signf(sa) * pow(absf(sa), 2.0 / e) * ry))
	return pts


static func rect(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])


static func rrect(r: Rect2, rad: float, seg := 5) -> PackedVector2Array:
	return round_corners(rect(r), rad, seg)


## Replaces every corner with a smooth (quadratic) round of radius `rad`.
static func round_corners(pts: PackedVector2Array, rad: float, seg := 5) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := pts.size()
	for i in n:
		var p0 := pts[(i - 1 + n) % n]
		var p1 := pts[i]
		var p2 := pts[(i + 1) % n]
		var r := minf(rad, minf(p0.distance_to(p1), p2.distance_to(p1)) * 0.48)
		var a := p1 + (p0 - p1).normalized() * r
		var b := p1 + (p2 - p1).normalized() * r
		for k in seg + 1:
			var t := float(k) / seg
			out.append(a * (1.0 - t) * (1.0 - t) + p1 * 2.0 * (1.0 - t) * t + b * t * t)
	return out


static func capsule(a: Vector2, b: Vector2, r: float, seg := 10) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var d := (b - a)
	var ang := d.angle()
	for i in seg + 1:
		var t := -PI / 2 + PI * i / seg
		pts.append(b + Vector2(cos(ang + t), sin(ang + t)) * r)
	for i in seg + 1:
		var t := PI / 2 + PI * i / seg
		pts.append(a + Vector2(cos(ang + t), sin(ang + t)) * r)
	return pts


## Closed polyline through `pts` (in order) with a smooth Catmull-Rom resample, for organic
## hand-designed outlines (hair, skirts, bangs).
static func smooth(pts: PackedVector2Array, per_seg := 4) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := pts.size()
	for i in n:
		var p0 := pts[(i - 1 + n) % n]
		var p1 := pts[i]
		var p2 := pts[(i + 1) % n]
		var p3 := pts[(i + 2) % n]
		for k in per_seg:
			var t := float(k) / per_seg
			var t2 := t * t
			var t3 := t2 * t
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	return out


static func area(pts: PackedVector2Array) -> float:
	var s := 0.0
	var n := pts.size()
	for i in n:
		var a := pts[i]
		var b := pts[(i + 1) % n]
		s += a.x * b.y - b.x * a.y
	return s * 0.5


## Returns `pts` in the canonical orientation (positive area).
static func canon(pts: PackedVector2Array) -> PackedVector2Array:
	if area(pts) < 0.0:
		var r := pts.duplicate()
		r.reverse()
		return r
	return pts


static func normals(pts: PackedVector2Array) -> PackedVector2Array:
	var n := pts.size()
	var en := PackedVector2Array()
	en.resize(n)
	for i in n:
		var d := pts[(i + 1) % n] - pts[i]
		en[i] = Vector2(d.y, -d.x).normalized() if d.length_squared() > 1e-8 else Vector2.ZERO
	var vn := PackedVector2Array()
	vn.resize(n)
	for i in n:
		var v := en[(i - 1 + n) % n] + en[i]
		vn[i] = v.normalized() if v.length_squared() > 1e-8 else en[i]
	return vn


## Plush edge: a soft scalloped outline (rounded tufts with cusps between them, like a cloud),
## tuft size jittered per tuft. `spacing` is the tuft length in px.
static func fur(pts: PackedVector2Array, amp: float, spacing := 7.0, seed := 1) -> PackedVector2Array:
	pts = canon(pts)
	var n := pts.size()
	var total := 0.0
	for i in n:
		total += pts[i].distance_to(pts[(i + 1) % n])
	var tufts := maxi(6, int(round(total / spacing)))
	var tl := total / tufts
	var per := 5
	var count := tufts * per
	var step := total / count
	var samples := PackedVector2Array()
	var seg := 0
	var seg_pos := 0.0
	var seg_len := pts[0].distance_to(pts[1 % n])
	for k in count:
		var target := k * step
		while seg_pos + seg_len < target and seg < n - 1:
			seg_pos += seg_len
			seg += 1
			seg_len = pts[seg].distance_to(pts[(seg + 1) % n])
		var t := 0.0 if seg_len <= 0.0 else clampf((target - seg_pos) / seg_len, 0.0, 1.0)
		samples.append(pts[seg].lerp(pts[(seg + 1) % n], t))
	var nm := normals(samples)
	var out := PackedVector2Array()
	for k in samples.size():
		var along := k * step
		var ti := int(along / tl)
		var local := fmod(along, tl) / tl
		var h := sin(ti * 12.9898 + seed * 78.233) * 43758.5453
		h = h - floorf(h)
		var a := amp * (0.6 + 0.4 * h)
		out.append(samples[k] + nm[k] * (a * sin(PI * local) - amp * 0.3))
	return out


## The polygon grown by `d` (ink outline). Round joins, or miter joins for pixel art.
static func grow(pts: PackedVector2Array, d: float, miter := false) -> PackedVector2Array:
	var res := Geometry2D.offset_polygon(pts, d, Geometry2D.JOIN_MITER if miter else Geometry2D.JOIN_ROUND)
	return _largest(res, pts)


static func shift(pts: PackedVector2Array, v: Vector2) -> PackedVector2Array:
	var out := pts.duplicate()
	for i in out.size():
		out[i] += v
	return out


## `pts` minus a copy of itself shifted by `v`: a crescent on the side opposite to `v`.
static func cut(pts: PackedVector2Array, v: Vector2) -> Array[PackedVector2Array]:
	return _outer(Geometry2D.clip_polygons(pts, shift(pts, v)))


## Shadow band: crescent on the lower side (key light from above).
static func band_below(pts: PackedVector2Array, depth: float) -> Array[PackedVector2Array]:
	return cut(pts, Vector2(0, -depth))


## Highlight band: crescent on the upper side.
static func band_above(pts: PackedVector2Array, depth: float) -> Array[PackedVector2Array]:
	return cut(pts, Vector2(0, depth))


## Rim crescent on the side `dir` points to.
static func rim(pts: PackedVector2Array, dir: Vector2, width: float) -> Array[PackedVector2Array]:
	return cut(pts, -dir.normalized() * width)


static func intersect(a: PackedVector2Array, b: PackedVector2Array) -> Array[PackedVector2Array]:
	return _outer(Geometry2D.intersect_polygons(a, b))


static func clip(a: PackedVector2Array, b: PackedVector2Array) -> Array[PackedVector2Array]:
	return _outer(Geometry2D.clip_polygons(a, b))


## Drops holes (Geometry2D returns them with the opposite winding of the outer polygons;
## the largest polygon is always an outer one) and slivers.
static func _outer(res: Array) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	var big := 0.0
	var outer_sign := 1.0
	for p: PackedVector2Array in res:
		var a := area(p)
		if absf(a) > big:
			big = absf(a)
			outer_sign = signf(a)
	for p: PackedVector2Array in res:
		var a := area(p)
		if p.size() >= 3 and signf(a) == outer_sign and absf(a) > 1.5:
			out.append(p)
	return out


static func _largest(res: Array, fallback: PackedVector2Array) -> PackedVector2Array:
	var best := fallback
	var best_a := -1.0
	for p: PackedVector2Array in res:
		var a := absf(area(p))
		if a > best_a:
			best_a = a
			best = p
	return best


## Thick arc (annular sector) with round caps: closed eyes, smiles, glasses rims, headbands.
static func arc_band(c: Vector2, r: float, a0: float, a1: float, w: float, n := 16) -> PackedVector2Array:
	var line := PackedVector2Array()
	for i in n + 1:
		var a := lerpf(a0, a1, float(i) / n)
		line.append(c + Vector2(cos(a), sin(a)) * r)
	return stroke(line, w)


## A polyline thickened into a polygon (round joins and caps).
static func stroke(line: PackedVector2Array, w: float, square := false) -> PackedVector2Array:
	var res := Geometry2D.offset_polyline(line, w * 0.5, Geometry2D.JOIN_MITER if square else Geometry2D.JOIN_ROUND,
		Geometry2D.END_SQUARE if square else Geometry2D.END_ROUND)
	return _largest(res, PackedVector2Array())


static func spiral(c: Vector2, r: float, turns := 1.6, n := 24) -> PackedVector2Array:
	var line := PackedVector2Array()
	for i in n + 1:
		var t := float(i) / n
		var a := t * TAU * turns
		line.append(c + Vector2(cos(a), sin(a)) * r * (0.15 + 0.85 * t))
	return line


static func star(c: Vector2, r_out: float, r_in: float, points := 4, rot := -PI / 2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in points * 2:
		var a := rot + PI * i / points
		pts.append(c + Vector2(cos(a), sin(a)) * (r_out if i % 2 == 0 else r_in))
	return pts


static func mirror_x(pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(pts.size() - 1, -1, -1):
		out.append(Vector2(-pts[i].x, pts[i].y))
	return out


static func bounds(pts: PackedVector2Array) -> Rect2:
	if pts.is_empty():
		return Rect2()
	var r := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		r = r.expand(p)
	return r


static func xform(pts: PackedVector2Array, t: Transform2D) -> PackedVector2Array:
	return t * pts
