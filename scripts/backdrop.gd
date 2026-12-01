class_name Backdrop
extends Node2D
## Screen-space parallax background. Themes match the stages: rack42 (datacenter racks),
## latent (embedding nebula) and context (scrolling document). Kept low-contrast ("calm") so the
## fighters' official marks are never placed over a busy image.

var focus := Vector2.ZERO
var zoom := 1.0
var show_monitor := true
var calm := false
var theme_id := "rack42"
var t := 0.0
var drops: Array = []
var stars: Array = []


func _ready() -> void:
	for i in 40:
		drops.append({"x": randf(), "y": randf(), "s": randf_range(0.04, 0.12), "len": randi_range(4, 10)})
	for i in 90:
		stars.append({"x": randf(), "y": randf(), "z": randf_range(0.2, 1.0), "p": randf() * TAU})


func _process(delta: float) -> void:
	t += delta
	for d in drops:
		d.y += d.s * delta
		if d.y > 1.2:
			d.y = -0.2
			d.x = randf()
	queue_redraw()


func _draw() -> void:
	var vs := get_viewport_rect().size
	match theme_id:
		"latent": _draw_latent(vs)
		"context": _draw_context(vs)
		_: _draw_rack(vs)
	# vignette keeps the middle calm and the edges dark
	var v := Color(0, 0, 0, 0.5 if calm else 0.35)
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(vs.x, 0), Vector2(vs.x, vs.y * 0.18), Vector2(0, vs.y * 0.18)]),
		PackedColorArray([v, v, Color(0, 0, 0, 0), Color(0, 0, 0, 0)]))
	draw_polygon(PackedVector2Array([Vector2(0, vs.y * 0.8), Vector2(vs.x, vs.y * 0.8), vs, Vector2(0, vs.y)]),
		PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), v, v]))


func _draw_rack(vs: Vector2) -> void:
	var top := Color("060914")
	var bot := Color("10162e")
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(vs.x, 0), vs, Vector2(0, vs.y)]), PackedColorArray([top, top, bot, bot]))
	var font := ThemeDB.fallback_font
	# binary rain drawn as tiny bars (cheap, batched) instead of hundreds of text glyphs
	var rain_a := 0.08 if calm else 0.14
	for d in drops:
		var x: float = fposmod(d.x * vs.x - focus.x * 0.05, vs.x)
		for k in int(d.len):
			var y: float = d.y * vs.y - k * 16
			var one := ((int(t * 8.0) + k + int(d.x * 100)) % 2) == 1
			var c := Color(0.25, 1, 0.6, rain_a * (1.0 - float(k) / d.len))
			draw_rect(Rect2(x, y - 10, 2.5, 10) if one else Rect2(x - 2, y - 9, 7, 8), c, one)
	_racks(vs, 0.15, 150.0, 0.55, Color("0b1022"), 0.18)
	if show_monitor:
		_monitor(vs, font)
	_racks(vs, 0.35, 210.0, 0.72, Color("0e1429"), 0.35)
	draw_rect(Rect2(0, vs.y * 0.86, vs.x, vs.y * 0.14), Color(0.3, 0.9, 1.0, 0.03))


func _draw_latent(vs: Vector2) -> void:
	var top := Color("0b0620")
	var bot := Color("061a24")
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(vs.x, 0), vs, Vector2(0, vs.y)]), PackedColorArray([top, top, bot, bot]))
	# nebula blobs
	for i in 4:
		var c := Vector2(vs.x * (0.2 + 0.22 * i), vs.y * (0.35 + 0.15 * sin(i * 1.9))) - focus * (0.05 + 0.02 * i) * zoom
		var col := [Color(0.45, 0.25, 0.95, 0.06), Color(0.1, 0.8, 0.75, 0.05), Color(0.9, 0.3, 0.7, 0.04), Color(0.2, 0.5, 1.0, 0.05)][i] as Color
		UiUtil.glow(self, c, 260 + 40 * sin(t * 0.3 + i), col, 8)
	for s in stars:
		var p := Vector2(fposmod(s.x * vs.x - focus.x * 0.08 * s.z, vs.x), fposmod(s.y * vs.y - focus.y * 0.05 * s.z, vs.y))
		var sz: float = 1.5 + 2.0 * s.z
		draw_rect(Rect2(p - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), Color(1, 1, 1, (0.25 + 0.35 * sin(t * 2.0 + s.p)) * s.z))
	# slowly rotating embedding rings
	var center := vs * Vector2(0.5, 0.42) - focus * 0.1 * zoom
	for k in 3:
		var r := 180.0 + k * 90.0
		draw_arc(center, r, t * (0.1 + 0.05 * k), t * (0.1 + 0.05 * k) + 4.2, 64, Color(0.6, 0.8, 1.0, 0.06), 2.0, true)


func _draw_context(vs: Vector2) -> void:
	var top := Color("12110f")
	var bot := Color("1c1a17")
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(vs.x, 0), vs, Vector2(0, vs.y)]), PackedColorArray([top, top, bot, bot]))
	var scroll := fmod(t * 18.0 + focus.y * 0.05, 34.0)
	var i := 0
	var y := -scroll
	while y < vs.y:
		var x0 := 80.0 - focus.x * 0.04 * zoom
		var wl := (0.35 + 0.55 * absf(sin(i * 1.37))) * (vs.x - 160)
		draw_line(Vector2(x0, y), Vector2(x0 + wl, y), Color(0.98, 0.97, 0.96, 0.035), 10)
		y += 34.0
		i += 1
	for k in 6:
		var gx := fposmod(k * 260.0 - focus.x * 0.12 * zoom, vs.x + 260) - 130
		draw_line(Vector2(gx, 0), Vector2(gx, vs.y), Color(0.85, 0.47, 0.34, 0.035), 2)


func _monitor(vs: Vector2, font: Font) -> void:
	var mon_x := vs.x * 0.5 - focus.x * 0.22 * zoom
	var mon := Rect2(mon_x - 170, vs.y * 0.1 - focus.y * 0.1, 340, 140)
	draw_rect(mon, Color("080c19"))
	draw_rect(mon, Color("1f2a4d"), false, 3)
	var pts := PackedVector2Array()
	for i in 40:
		var u := float(i) / 39.0
		var v := 0.15 + 0.7 * exp(-u * 3.5) + 0.04 * sin(u * 40.0 + t * 2.0)
		pts.append(mon.position + Vector2(16 + u * (mon.size.x - 32), 28 + v * (mon.size.y - 44)))
	draw_polyline(pts, Color(1, 0.55, 0.35, 0.6), 2.5)
	draw_string(font, mon.position + Vector2(12, 20), "train/loss   step %d" % (int(t * 37.0) + 41200), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.6, 0.7, 1, 0.55))


func _racks(vs: Vector2, par: float, spacing: float, height: float, col: Color, led_a: float) -> void:
	var off := fposmod(-focus.x * par * zoom, spacing)
	var base_y := vs.y * 0.95 - focus.y * par * 0.4
	var rh := vs.y * height
	var n := int(vs.x / spacing) + 2
	for i in range(-1, n):
		var x := off + i * spacing
		var rr := Rect2(x + 10, base_y - rh, spacing - 40, rh)
		draw_rect(rr, col)
		draw_rect(rr, Color(col.lightened(0.1), 0.8), false, 2)
		var idx := i + int(floor(focus.x * par * zoom / spacing))
		for k in int(rh / 26):
			var ly := rr.position.y + 12 + k * 26
			var blink := fmod(t * (0.7 + ((idx * 31 + k * 17) % 7) * 0.3) + k * 0.3, 1.0) < 0.5
			if blink:
				var lc := Color(0.3, 1, 0.6, led_a) if (idx + k) % 3 else Color(0.3, 0.85, 1, led_a)
				draw_rect(Rect2(rr.end.x - 16, ly - 2, 5, 4), lc)
