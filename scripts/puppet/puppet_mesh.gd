class_name PuppetMesh
extends RefCounted
## Accumulates many sub-polygons (each with its own colour and shader role) into ONE Polygon2D,
## drawn in insertion order. One Polygon2D per bone layer keeps a whole puppet at a few dozen
## canvas items, and the geometry is built once: animation only moves bones.

const ROLE_FILL := 0.0
const ROLE_RIM := 1.0
const ROLE_INK := 2.0

var pts := PackedVector2Array()
var cols := PackedColorArray()
var uvs := PackedVector2Array()
var polys: Array = []


func add(poly: PackedVector2Array, col: Color, role := ROLE_FILL, role_y := 0.0) -> void:
	if poly.size() < 3:
		return
	var base := pts.size()
	var idx := PackedInt32Array()
	for i in poly.size():
		pts.append(poly[i])
		cols.append(col)
		uvs.append(Vector2(role, role_y))
		idx.append(base + i)
	polys.append(idx)


func add_all(list: Array, col: Color, role := ROLE_FILL, role_y := 0.0) -> void:
	for p: PackedVector2Array in list:
		add(p, col, role, role_y)


## A thin outward strip that fades `col` to transparent: cheap anti-aliasing for the polygon edge
## (MSAA 2D is not available in the Compatibility renderer).
func add_feather(poly: PackedVector2Array, col: Color, width: float, role := ROLE_FILL) -> void:
	if poly.size() < 3 or width <= 0.0:
		return
	poly = PuppetGeo.canon(poly)
	var nm := PuppetGeo.normals(poly)
	var n := poly.size()
	var base := pts.size()
	var c0 := Color(col, 0.0)
	for i in n:
		pts.append(poly[i])
		cols.append(col)
		uvs.append(Vector2(role, 0.0))
	for i in n:
		pts.append(poly[i] + nm[i] * width)
		cols.append(c0)
		uvs.append(Vector2(role, 0.0))
	for i in n:
		var j := (i + 1) % n
		polys.append(PackedInt32Array([base + i, base + j, base + n + j, base + n + i]))


## A polygon with per-vertex colours and UVs (gradients, shader parameters per vertex).
func add_vc(poly: PackedVector2Array, colors: PackedColorArray, uv_list: PackedVector2Array) -> void:
	if poly.size() < 3:
		return
	var base := pts.size()
	var idx := PackedInt32Array()
	for i in poly.size():
		pts.append(poly[i])
		cols.append(colors[i] if i < colors.size() else colors[colors.size() - 1])
		uvs.append(uv_list[i] if i < uv_list.size() else uv_list[uv_list.size() - 1])
		idx.append(base + i)
	polys.append(idx)


## Radial gradient disc (centre colour -> edge colour): soft glows and halos.
func add_fan(c: Vector2, r: Vector2, c_in: Color, c_out: Color, n := 18, uv := Vector2.ZERO) -> void:
	var base := pts.size()
	pts.append(c)
	cols.append(c_in)
	uvs.append(uv)
	for i in n:
		var a := TAU * i / n
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
		cols.append(c_out)
		uvs.append(uv)
	for i in n:
		polys.append(PackedInt32Array([base, base + 1 + i, base + 1 + (i + 1) % n]))


## Axis-aligned quad with a vertical gradient.
func add_vgrad(r: Rect2, top: Color, bottom: Color, uv := Vector2.ZERO) -> void:
	add_vc(PuppetGeo.rect(r), PackedColorArray([top, top, bottom, bottom]), PackedVector2Array([uv, uv, uv, uv]))


func is_empty() -> bool:
	return polys.is_empty()


func apply(p: Polygon2D) -> void:
	p.polygon = pts
	p.vertex_colors = cols
	p.uv = uvs
	p.polygons = polys
