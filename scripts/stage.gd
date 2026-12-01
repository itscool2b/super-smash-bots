class_name Stage
extends Node2D
## Stage geometry + drawing. Presets: rack42 (three GPU-card platforms), latent (two drifting-glass
## platforms on a smaller island) and context (flat, no platforms).

const NEON := Color("4de1ff")

const PRESETS := {
	"rack42": {
		"name": "Rack 42", "sub": "GPU cluster, datacenter hall B",
		"main": Rect2(-560, 0, 1120, 70), "lower": Rect2(-540, 70, 1080, 100),
		"softs": [Rect2(-385, -175, 230, 14), Rect2(155, -175, 230, 14), Rect2(-115, -345, 230, 14)],
		"spawns": [Vector2(-400, 0), Vector2(400, 0), Vector2(-270, -175), Vector2(270, -175), Vector2(0, -345)],
		"blast": Rect2(-1450, -1150, 2900, 2050),
	},
	"latent": {
		"name": "Latent Space", "sub": "Somewhere between 'cat' and 'pizza'",
		"main": Rect2(-470, 0, 940, 60), "lower": Rect2(-450, 60, 900, 90),
		"softs": [Rect2(-360, -165, 250, 14), Rect2(110, -165, 250, 14)],
		"spawns": [Vector2(-330, 0), Vector2(330, 0), Vector2(-235, -165), Vector2(235, -165), Vector2(0, 0)],
		"blast": Rect2(-1350, -1120, 2700, 2000),
	},
	"context": {
		"name": "Context Window", "sub": "No platforms. No excuses.",
		"main": Rect2(-620, 0, 1240, 70), "lower": Rect2(-600, 70, 1200, 100),
		"softs": [],
		"spawns": [Vector2(-480, 0), Vector2(480, 0), Vector2(-240, 0), Vector2(240, 0), Vector2(0, 0)],
		"blast": Rect2(-1550, -1150, 3100, 2050),
	},
}
const ORDER := ["rack42", "latent", "context"]
## Stage rim light for the fighters (ART_DIRECTION.md 2.3 / 4.2): colour and world direction.
const RIM := {"rack42": [Color("6fe3ff"), Vector2(1, -0.35)], "latent": [Color("ff7be5"), Vector2(-1, -0.35)],
	"context": [Color("ffd27a"), Vector2(1, -0.4)]}

var id := "rack42"
var main := Rect2()
var lower := Rect2()
var solids: Array[Rect2] = []
var softs: Array[Rect2] = []
var blast := Rect2()
var spawns: Array[Vector2] = []
var art_drawn := false  # StageArt draws this stage's platforms
var rim_color := Color("6fe3ff")
var rim_dir := Vector2(1, -0.35)
var t := 0.0


func _init(preset := "rack42") -> void:
	id = preset if PRESETS.has(preset) else "rack42"
	var p: Dictionary = PRESETS[id]
	main = p.main
	lower = p.lower
	solids = [main, lower]
	for r in p.softs:
		softs.append(r)
	for s in p.spawns:
		spawns.append(s)
	blast = p.blast
	rim_color = RIM[id][0]
	rim_dir = RIM[id][1]


func respawn_point(slot: int) -> Vector2:
	return Vector2((slot - 2) * 110.0, -470)


func _process(delta: float) -> void:
	t += delta
	if not art_drawn:
		queue_redraw()


func _draw() -> void:
	if art_drawn:
		return
	match id:
		"latent": _draw_latent()
		"context": _draw_context()
		_: _draw_rack()


# ---------------------------------------------------------------- Rack 42
func _draw_rack() -> void:
	var lb := lower
	draw_rect(lb, Color("141a2a"))
	draw_rect(lb, Color("232a3f"), false, 3)
	var fans := int(lb.size.x / 150)
	for i in fans:
		var c := Vector2(lb.position.x + (i + 0.5) * lb.size.x / fans, lb.position.y + 50)
		draw_circle(c, 32, Color("0b0e17"))
		draw_arc(c, 32, 0, TAU, 28, Color("2a3350"), 3)
		for b in 5:
			var a := t * 9.0 + b * TAU / 5 + i
			draw_line(c, c + Vector2(cos(a), sin(a)) * 26, Color("3a4566"), 7)
		draw_circle(c, 7, Color("4a5577"))
	draw_line(Vector2(lb.position.x, lb.end.y), Vector2(lb.end.x, lb.end.y), Color(NEON, 0.35), 3)
	draw_rect(main, Color("232a3f"))
	draw_rect(Rect2(main.position + Vector2(0, 8), Vector2(main.size.x, main.size.y - 8)), Color("1b2133"))
	var units := int(main.size.x / 80)
	var uw := main.size.x / units
	for i in units:
		var ux := main.position.x + i * uw
		draw_rect(Rect2(ux + 4, 16, uw - 8, 44), Color("12172a"))
		draw_line(Vector2(ux + 10, 28), Vector2(ux + uw - 22, 28), Color("2d3754"), 3)
		draw_line(Vector2(ux + 10, 40), Vector2(ux + uw - 22, 40), Color("2d3754"), 3)
		for k in 3:
			var on := fmod(t * (1.3 + (i * 7 + k * 3) % 5 * 0.7) + i * 0.37 + k, 1.0) < 0.6
			var lc := [Color("38ff9c"), Color("4de1ff"), Color("ffb347")][(i + k) % 3] as Color
			draw_rect(Rect2(ux + uw - 17, 21 + k * 12, 6, 6), lc if on else Color(lc, 0.2))
	_edge_glow(NEON)
	for i in softs.size():
		var r := softs[i]
		var body := Rect2(r.position + Vector2(10, 6), Vector2(r.size.x - 20, 30))
		draw_rect(body, Color("1a3a2a", 0.85))
		draw_rect(Rect2(body.position + Vector2(0, body.size.y - 5), Vector2(body.size.x, 5)), Color("c9a227", 0.8))
		for f in 2:
			var c := body.position + Vector2(body.size.x * (0.28 + f * 0.44), 16)
			draw_circle(c, 13, Color("0b1410"))
			for b in 4:
				var a := t * 12.0 * (1 if f == 0 else -1) + b * TAU / 4
				draw_line(c, c + Vector2(cos(a), sin(a)) * 11, Color("2f5d46"), 4)
		draw_rect(Rect2(r.position, Vector2(r.size.x, 7)), Color("38ff9c"))
		draw_rect(Rect2(r.position + Vector2(0, -2), Vector2(r.size.x, 2)), Color(0.22, 1.0, 0.61, 0.4))
		UiUtil.text_l(self, body.position + Vector2(8, 21), "GPU %d" % i, 11, Color(0.6, 1, 0.8, 0.5))
	UiUtil.text_l(self, Vector2(main.position.x + 12, main.end.y - 4), "RACK 42", 12, Color(NEON, 0.5))


# ---------------------------------------------------------------- Latent Space
func _draw_latent() -> void:
	var lb := lower
	var pts := PackedVector2Array([lb.position, Vector2(lb.end.x, lb.position.y), lb.end, Vector2(lb.position.x, lb.end.y)])
	draw_polygon(pts, PackedColorArray([Color("2b1a5c"), Color("2b1a5c"), Color("120a2e"), Color("120a2e")]))
	# crystal facets under the island
	for i in 9:
		var x := lb.position.x + 40 + i * (lb.size.x - 80) / 8.0
		var d := 40.0 + 30.0 * sin(i * 1.7)
		draw_colored_polygon(PackedVector2Array([Vector2(x - 26, lb.end.y), Vector2(x + 26, lb.end.y), Vector2(x, lb.end.y + d)]), Color(0.45, 0.3, 0.95, 0.55))
	var m := main
	draw_polygon(PackedVector2Array([m.position, Vector2(m.end.x, m.position.y), m.end, Vector2(m.position.x, m.end.y)]),
		PackedColorArray([Color("5b3cc4"), Color("1fb5b0"), Color("12786f"), Color("3a237f")]))
	for i in 12:
		var x := m.position.x + 30 + i * (m.size.x - 60) / 11.0
		var y := m.position.y + 30 + sin(t * 1.4 + i) * 6
		draw_circle(Vector2(x, y), 3, Color(1, 1, 1, 0.35 + 0.25 * sin(t * 2.0 + i)))
	_edge_glow(Color("8ef6ff"))
	for i in softs.size():
		var r := softs[i]
		var bob := sin(t * 1.2 + i * 2.0) * 3.0
		var body := Rect2(r.position + Vector2(0, bob), Vector2(r.size.x, 16))
		FighterArt.rrect(self, body.grow(6), 10, Color(0.55, 0.9, 1.0, 0.12))
		FighterArt.rrect(self, body, 8, Color(0.6, 0.85, 1.0, 0.35))
		draw_rect(Rect2(r.position + Vector2(8, bob), Vector2(r.size.x - 16, 4)), Color(1, 1, 1, 0.8))
	UiUtil.text_l(self, Vector2(m.position.x + 14, m.end.y - 6), "dim 4096  |  cos 0.97", 12, Color(1, 1, 1, 0.45))


# ---------------------------------------------------------------- Context Window
func _draw_context() -> void:
	var lb := lower
	draw_rect(lb, Color("191714"))
	for i in 5:
		var y := lb.position.y + 18 + i * 16
		draw_line(Vector2(lb.position.x + 30, y), Vector2(lb.position.x + 30 + (lb.size.x - 60) * (0.4 + 0.5 * absf(sin(i * 2.3))), y), Color(1, 1, 1, 0.06), 6)
	var m := main
	FighterArt.rrect(self, Rect2(m.position, m.size + Vector2(0, 20)), 12, Color("262420"))
	draw_rect(Rect2(m.position + Vector2(0, 0), Vector2(m.size.x, 22)), Color("34312b"))
	for k in 3:
		draw_circle(m.position + Vector2(20 + k * 18, 11), 5, [Color("ff5f57"), Color("febc2e"), Color("28c840")][k])
	UiUtil.text_l(self, m.position + Vector2(84, 16), "context_window.txt   tokens: %d / 200000" % (int(t * 731.0) % 200000), 12, Color(1, 1, 1, 0.5))
	var caret := fmod(t, 1.0) < 0.5
	UiUtil.text_l(self, m.position + Vector2(24, 52), "> The last model standing tops the leaderboard." + ("_" if caret else ""), 15, Color(1, 1, 1, 0.55))
	_edge_glow(Color("faf9f5"))


func _edge_glow(col: Color) -> void:
	draw_rect(Rect2(main.position + Vector2(0, -3), Vector2(main.size.x, 3)), Color(col, 0.35))
	draw_rect(Rect2(main.position, Vector2(main.size.x, 6)), col)
	for e in [main.position.x, main.end.x]:
		draw_circle(Vector2(e, 3), 6, Color.WHITE)
