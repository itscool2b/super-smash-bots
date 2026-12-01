extends Node2D
## VS splash before every match (ART_DIRECTION.md section 12): the player's mascot on a big
## slanted panel in its port colour, the four CPU opponents stacked opposite in theirs, names
## slamming in, a VS lockup that lands with a flash and a shake, and the stage strip.
## Skippable with confirm after a beat; continues to the battle on its own.

const DURATION := 2.8

var t := 0.0
var ids: Array[String] = []
var puppets: Array[Puppet] = []
var overlay: Node2D
var backdrop: Backdrop
var leaving := false
var shake := 0.0
var slammed := false


class Overlay extends Node2D:
	var vs_node: Node2D

	func _draw() -> void:
		vs_node.draw_overlay(self)


func _ready() -> void:
	backdrop = UiUtil.add_backdrop(self)
	ids.append(Game.player_fighter)
	for fid: String in FighterData.ORDER:
		if fid != Game.player_fighter:
			ids.append(fid)
	for i in ids.size():
		var big := i == 0
		var p := Puppet.make(ids[i], {"auto": true, "ink_scale": 0.65 if big else 0.85, "feather": 0.4 if big else 0.9, "seed": i})
		p.set_rim(UiUtil.port_color(i).lerp(Color.WHITE, 0.4), Vector2(-1 if big else 1, -0.4), 0.95)
		p.set_facing(1 if big else -1)
		add_child(p)
		p.play_then("intro", "idle")
		puppets.append(p)
	overlay = Overlay.new()
	overlay.vs_node = self
	overlay.z_index = 10
	add_child(overlay)
	Game.play("go", 0.8, -4.0)
	if Game.autoshot.contains(":"):
		t = float(Game.autoshot.get_slice(":", 1).get_slice("@", 0))


func _process(delta: float) -> void:
	t += delta
	position.y = maxf(0.0, (get_viewport_rect().size.y - 720.0) * 0.5)
	backdrop.focus = Vector2(t * 120.0, 0)
	if t >= 0.62 and not slammed:
		slammed = true
		shake = 18.0
		Game.play("boom", 1.1, -2.0)
	shake = maxf(0.0, shake - delta * 60.0)
	_place()
	queue_redraw()
	overlay.queue_redraw()
	if leaving:
		return
	if t >= DURATION or (t > 0.7 and (Input.is_action_just_pressed("m_accept") or Input.is_action_just_pressed("m_back"))):
		leaving = true
		Game.goto("res://scenes/battle.tscn")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and t > 0.7 and not leaving:
		leaving = true
		Game.goto("res://scenes/battle.tscn")


func _vs() -> Vector2:
	return Vector2(get_viewport_rect().size.x, 720.0)


func _shake() -> Vector2:
	return Vector2(randf_range(-shake, shake), randf_range(-shake, shake))


## Slide-in progress for an element that starts at `t0` and takes `dur` seconds.
func _k(t0: float, dur := 0.32) -> float:
	return UiUtil.ease_out(clampf((t - t0) / dur, 0.0, 1.0))


func _strip(i: int) -> Rect2:
	var vs := _vs()
	return Rect2(vs.x * 0.5 + 70.0, 34.0 + i * 166.0, vs.x * 0.5 - 70.0, 150.0)


func _place() -> void:
	var vs := _vs()
	var sh := _shake()
	var k0 := _k(0.0, 0.34)
	var p0 := puppets[0]
	var h0 := 320.0 if ids[0] != "claude" else 230.0
	p0.scale = Vector2.ONE * h0 / p0.height
	p0.position = Vector2(vs.x * 0.26 - (1.0 - k0) * 600.0, 610.0) + sh
	for i in range(1, puppets.size()):
		var r := _strip(i - 1)
		var k := _k(0.12 + (i - 1) * 0.07)
		var p := puppets[i]
		var h := 116.0 if ids[i] != "claude" else 84.0
		p.scale = Vector2.ONE * h / p.height
		p.position = Vector2(r.position.x + 130.0 + (1.0 - k) * 700.0, r.end.y - 14.0) + sh


func _draw() -> void:
	var vs := _vs()
	var full := get_viewport_rect().size
	var sh := _shake()
	draw_rect(Rect2(Vector2(0, -position.y), full), Color(0.02, 0.02, 0.05, 0.82))
	# speed streaks
	for i in 14:
		var y := fmod(i * 97.0 + t * 40.0, 760.0) - 20.0
		var x := fmod(i * 173.0 - t * 900.0 * (0.6 + (i % 3) * 0.3), vs.x + 600.0)
		if x < -300.0:
			x += vs.x + 600.0
		draw_line(Vector2(x, y), Vector2(x + 260.0, y - 70.0), Color(1, 1, 1, 0.05), 3.0)
	# player panel (slanted, port colour)
	var k0 := _k(0.0, 0.34)
	var pc := UiUtil.port_color(0)
	var off := -(1.0 - k0) * vs.x * 0.7
	var pts := PackedVector2Array([Vector2(off, -position.y), Vector2(vs.x * 0.5 + 60 + off, -position.y), Vector2(vs.x * 0.5 - 60 + off, full.y), Vector2(off, full.y)])
	draw_polygon(pts, PackedColorArray([pc.darkened(0.55), pc.darkened(0.2), pc.darkened(0.35), pc.darkened(0.7)]))
	for s in 6:
		var x0 := off + 40.0 + s * 90.0
		draw_line(Vector2(x0, -position.y), Vector2(x0 - 220.0, full.y), Color(1, 1, 1, 0.04), 18.0)
	UiUtil.glow(self, Vector2(vs.x * 0.26 + off, 430) + sh, 300, Color(pc.lightened(0.3), 0.22), 7)
	draw_line(pts[1], pts[2], Color(1, 1, 1, 0.85), 5.0)
	FighterArt.ellipse(self, Vector2(vs.x * 0.26 + off, 612) + sh, 150, 22, Color(0, 0, 0, 0.45))
	# CPU strips
	for i in 4:
		var r := _strip(i)
		var k := _k(0.12 + i * 0.07)
		var col := UiUtil.port_color(i + 1)
		var o := (1.0 - k) * (vs.x * 0.6)
		var q := PackedVector2Array([Vector2(r.position.x + 30 + o, r.position.y), Vector2(r.end.x + 40 + o, r.position.y),
			Vector2(r.end.x + 40 + o, r.end.y), Vector2(r.position.x - 10 + o, r.end.y)])
		draw_polygon(q, PackedColorArray([col.darkened(0.45), col.darkened(0.7), col.darkened(0.78), col.darkened(0.55)]))
		draw_line(q[0], q[3], Color(col.lightened(0.4), 0.9), 4.0)
		FighterArt.ellipse(self, Vector2(r.position.x + 130 + o, r.end.y - 12), 60, 9, Color(0, 0, 0, 0.4))


## Names, the VS lockup, the stage strip and the slam flash: drawn above the puppets.
func draw_overlay(ci: CanvasItem) -> void:
	var vs := _vs()
	var sh := _shake()
	var kn := _k(0.32, 0.28)
	var d0 := FighterData.get_data(ids[0])
	var nx := 40.0 - (1.0 - kn) * 500.0
	UiUtil.text_l(ci, Vector2(nx, 676) + sh, String(d0.name).to_upper(), 76, Color.WHITE, -1, UiUtil.display(), 5, Color.BLACK)
	UiUtil.chip(ci, Vector2(nx + 46, 600) + sh, "P1", UiUtil.port_color(0), 18)
	UiUtil.label(ci, Vector2(nx + 4, 702) + sh, String(d0.title), Color(1, 1, 1, 0.75), 13)
	for i in 4:
		var r := _strip(i)
		var k := _k(0.24 + i * 0.07, 0.26)
		var d := FighterData.get_data(ids[i + 1])
		var x := r.position.x + 230.0 + (1.0 - k) * 600.0
		UiUtil.text_l(ci, Vector2(x, r.position.y + 86) + sh, String(d.name).to_upper(), 44, Color.WHITE, -1, UiUtil.display(), 4, Color.BLACK)
		UiUtil.chip(ci, Vector2(x + 30, r.position.y + 112) + sh, "CPU  LV %d" % (Game.cpu_level + 1), UiUtil.port_color(i + 1), 12)
	# VS lockup: slams in from huge, with a flash
	if t > 0.45:
		var kv := clampf((t - 0.45) / 0.17, 0.0, 1.0)
		var sc := lerpf(3.2, 1.0, ease(kv, 0.4))
		var c := Vector2(vs.x * 0.5, 372) + sh
		ci.draw_set_transform(c, -0.08, Vector2(sc, sc))
		UiUtil.text_c(ci, Vector2(6, 10), "VS", 190, Color(0, 0, 0, 0.55 * kv), 0, UiUtil.display())
		UiUtil.text_c(ci, Vector2.ZERO, "VS", 190, UiUtil.GOLD.lerp(Color.WHITE, 0.15), 9, UiUtil.display(), Puppet.INK)
		UiUtil.text_c(ci, Vector2(0, -4), "VS", 190, Color(1, 1, 1, 0.25 * kv), 0, UiUtil.display())
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if t > 0.62:
			var ring_k := clampf((t - 0.62) / 0.4, 0.0, 1.0)
			ci.draw_arc(c, 60 + 260 * ring_k, 0, TAU, 64, Color(1, 1, 1, 0.8 * (1.0 - ring_k)), 10.0 * (1.0 - ring_k) + 1.0, true)
	# stage strip
	var ks := _k(0.85, 0.3)
	var sr := Rect2(vs.x * 0.5 - 190, 676 + (1.0 - ks) * 80.0, 380, 34)
	UiUtil.rrect(ci, sr, 17, Color(0.03, 0.04, 0.08, 0.85))
	UiUtil.rrect_stroke(ci, sr, 17, Color(1, 1, 1, 0.2), 1.5)
	var stage_names := {"rack42": "RACK 42", "latent": "LATENT SPACE", "context": "CONTEXT WINDOW"}
	UiUtil.text_c(ci, sr.get_center() + Vector2(0, 8), "STAGE  /  " + String(stage_names.get(Game.stage_id, "RACK 42")), 22, Color.WHITE, 0, UiUtil.display())
	if t > 0.62 and t < 0.8:
		ci.draw_rect(Rect2(Vector2(0, -position.y), get_viewport_rect().size), Color(1, 1, 1, (0.8 - t) / 0.18 * 0.55))
