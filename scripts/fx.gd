class_name Fx
extends Node2D
## World-space effects: hit sparks, speed lines, knockback smoke trails, rings, dust,
## afterimages, floating text and KO blasts.

var parts: Array = []
var puffs: Array = []
var rings: Array = []
var texts: Array = []
var blasts: Array = []
var ghosts: Array = []
var sparks: Array = []
var lines: Array = []


func burst(pos: Vector2, col: Color, n: int, speed: float, size: float, life: float) -> void:
	if parts.size() > 500:
		return
	for i in n:
		var a := randf() * TAU
		var v := Vector2(cos(a), sin(a)) * speed * randf_range(0.3, 1.0)
		parts.append({"p": pos, "v": v, "c": col, "s": size * randf_range(0.6, 1.3), "life": life, "max": life})


func dust(pos: Vector2, n: int) -> void:
	for i in n:
		var dir := -1.0 if i % 2 == 0 else 1.0
		puffs.append({"p": pos + Vector2(randf_range(-6, 6), -4), "v": Vector2(dir * randf_range(60, 240), randf_range(-90, -20)),
			"c": Color(0.85, 0.88, 1.0, 0.55), "r0": randf_range(3, 6), "r1": randf_range(10, 16), "life": 0.4, "max": 0.4})


## Smoke puff left behind by a launched fighter.
func trail(pos: Vector2, col: Color) -> void:
	if puffs.size() > 300:
		return
	puffs.append({"p": pos + Vector2(randf_range(-5, 5), randf_range(-5, 5)), "v": Vector2.ZERO, "c": Color(col, 0.55),
		"r0": 6.0, "r1": 18.0, "life": 0.45, "max": 0.45})


func ring(pos: Vector2, col: Color, r0: float, r1: float, life: float, width := 4.0) -> void:
	rings.append({"p": pos, "c": col, "r0": r0, "r1": r1, "life": life, "max": life, "w": width})


func text(pos: Vector2, s: String, col: Color, size := 26) -> void:
	texts.append({"p": pos, "s": s, "c": col, "size": size, "life": 1.0, "max": 1.0})


## A fading port-coloured silhouette of the fighter's current pose.
func afterimage(f: Fighter) -> void:
	if f.puppet == null or ghosts.size() > 24:
		return
	ghosts.append({"polys": f.puppet.silhouette(self), "c": f.port_color().lerp(Color.WHITE, 0.25), "life": 0.24, "max": 0.24})


## Hit spark scaled by knockback: a star flash, an expanding ring, speed lines and particles.
func hit_spark(pos: Vector2, col: Color, strength: float) -> void:
	var k := clampf(strength / 160.0, 0.25, 1.6)
	sparks.append({"p": pos, "c": col, "r": 26.0 + 34.0 * k, "rot": randf() * TAU, "life": 0.16 + 0.06 * k, "max": 0.16 + 0.06 * k})
	ring(pos, Color(1, 1, 1, 0.95), 8, 34 + 40 * k, 0.2 + 0.05 * k, 3.0 + 2.0 * k)
	var n := int(6 + 8 * k)
	for i in n:
		var a := randf() * TAU
		lines.append({"p": pos, "d": Vector2(cos(a), sin(a)), "len": randf_range(18, 40) * (0.7 + k), "c": col.lerp(Color.WHITE, 0.5),
			"life": 0.18, "max": 0.18, "off": randf_range(8, 20)})
	burst(pos, Color.WHITE, int(4 + 6 * k), 260 + 200 * k, 5, 0.25)
	burst(pos, col, int(4 + 6 * k), 200 + 160 * k, 6, 0.35)


func ko_blast(pos: Vector2, col: Color) -> void:
	var dir := -pos.normalized()
	blasts.append({"p": pos, "dir": dir, "c": col, "life": 1.1, "max": 1.1})
	burst(pos, col, 36, 1000, 11, 0.9)
	burst(pos, Color.WHITE, 24, 760, 8, 0.7)
	ring(pos, Color.WHITE, 20, 260, 0.45, 8.0)


func tick(dt: float) -> void:
	for arr in [parts, puffs, rings, texts, blasts, ghosts, sparks, lines]:
		for i in range(arr.size() - 1, -1, -1):
			var e: Dictionary = arr[i]
			e.life -= dt
			if e.life <= 0:
				arr.remove_at(i)
				continue
			if e.has("v"):
				e.p += e.v * dt
				e.v *= 0.9
			if e.has("size"):
				e.p.y -= 40 * dt
	queue_redraw()


func _draw() -> void:
	for b in blasts:
		var k: float = b.life / b.max
		var d: Vector2 = b.dir
		var n := d.orthogonal()
		var p: Vector2 = b.p
		var length := 1800.0
		var width := 160.0 * k
		draw_colored_polygon(PackedVector2Array([p + n * width * 0.15, p + d * length + n * width, p + d * length - n * width, p - n * width * 0.15]), Color(b.c, 0.55 * k))
		draw_colored_polygon(PackedVector2Array([p + n * width * 0.05, p + d * length + n * width * 0.32, p + d * length - n * width * 0.32, p - n * width * 0.05]), Color(1, 1, 1, 0.85 * k))
		draw_circle(p, 160 * (1.0 - k) + 34, Color(b.c, 0.4 * k))
	for e in puffs:
		var k: float = 1.0 - e.life / e.max
		var c: Color = e.c
		draw_circle(e.p, lerpf(e.r0, e.r1, k), Color(c, c.a * (1.0 - k)))
	for g in ghosts:
		var gc: Color = g.c
		var ga: float = 0.42 * g.life / g.max
		for poly: PackedVector2Array in g.polys:
			draw_colored_polygon(poly, Color(gc, ga))
	for e in parts:
		var k: float = e.life / e.max
		var c: Color = e.c
		draw_circle(e.p, e.s * k, Color(c, c.a * k))
	for e in lines:
		var k: float = 1.0 - e.life / e.max
		var d: Vector2 = e.d
		var a: Vector2 = e.p + d * (e.off + 40.0 * k)
		draw_line(a, a + d * e.len * (1.0 - k), Color(e.c, 1.0 - k), 3.0)
	for e in sparks:
		var k: float = e.life / e.max
		var r: float = e.r * (0.6 + 0.6 * (1.0 - k))
		_star(e.p, r, r * 0.32, 8, e.rot, Color(e.c, 0.9 * k))
		_star(e.p, r * 0.62, r * 0.22, 8, e.rot + 0.4, Color(1, 1, 1, k))
	for e in rings:
		var k: float = 1.0 - e.life / e.max
		var c: Color = e.c
		draw_arc(e.p, lerpf(e.r0, e.r1, k), 0, TAU, 40, Color(c, c.a * (1.0 - k)), e.w, true)
	for e in texts:
		var k: float = e.life / e.max
		var c: Color = e.c
		var pop := 1.0 + 0.4 * clampf((k - 0.85) / 0.15, 0.0, 1.0)
		UiUtil.text_c(self, e.p, e.s, int(e.size * pop), Color(c, minf(1.0, k * 2.0)), 7, UiUtil.heavy())


func _star(c: Vector2, r_out: float, r_in: float, points: int, rot: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in points * 2:
		var a := rot + PI * i / points
		pts.append(c + Vector2(cos(a), sin(a)) * (r_out if i % 2 == 0 else r_in))
	draw_colored_polygon(pts, col)
