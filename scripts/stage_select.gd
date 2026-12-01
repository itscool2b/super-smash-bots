extends Node2D
## Stage select: three live layout previews on rounded cards; Enter starts the match.

const CARD := Vector2(372, 232)

var t := 0.0
var cursor := 0
var lift: Array[float] = [0.0, 0.0, 0.0]
var rects: Array[Rect2] = []
var back_rect := Rect2()
var go_rect := Rect2()
var backdrop: Backdrop
var leaving := false


func _ready() -> void:
	cursor = maxi(0, Stage.ORDER.find(Game.stage_id))
	if Game.autoshot.contains(":"):
		cursor = int(Game.autoshot.get_slice(":", 1).get_slice("@", 0))
	backdrop = UiUtil.add_backdrop(self, Stage.ORDER[cursor])


func _process(delta: float) -> void:
	t += delta
	position.y = maxf(0.0, (get_viewport_rect().size.y - 720.0) * 0.5)
	backdrop.focus = Vector2(t * 40.0, 0)
	backdrop.theme_id = Stage.ORDER[cursor]
	for i in lift.size():
		lift[i] = lerpf(lift[i], 1.0 if i == cursor else 0.0, 1.0 - exp(-delta * 14.0))
	if not leaving:
		var d := Game.menu_dir("p_left", "p_right")
		if d != 0:
			cursor = (cursor + d + Stage.ORDER.size()) % Stage.ORDER.size()
			Game.play("select")
		if Input.is_action_just_pressed("m_accept"):
			_go()
		elif Input.is_action_just_pressed("m_back"):
			Game.play("back")
			Game.goto("res://scenes/char_select.tscn")
	queue_redraw()


func _go() -> void:
	if leaving:
		return
	leaving = true
	Game.stage_id = Stage.ORDER[cursor]
	Game.play("go")
	Game.goto("res://scenes/vs_splash.tscn")


func _unhandled_input(event: InputEvent) -> void:
	if leaving:
		return
	if event is InputEventMouseMotion:
		var mp := to_local(event.position)
		for i in rects.size():
			if rects[i].has_point(mp) and cursor != i:
				cursor = i
				Game.play("select")
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var p := to_local(event.position)
		if back_rect.has_point(p):
			Game.play("back")
			Game.goto("res://scenes/char_select.tscn")
			return
		if go_rect.has_point(p):
			_go()
			return
		for i in rects.size():
			if rects[i].has_point(p):
				cursor = i
				_go()


func _draw() -> void:
	var vs := Vector2(get_viewport_rect().size.x, 720.0)
	var full := get_viewport_rect().size
	var cx := vs.x * 0.5
	UiUtil.vgradient(self, Rect2(Vector2(0, -position.y), full), Color(0.02, 0.03, 0.07, 0.55), Color(0.01, 0.01, 0.03, 0.85))
	UiUtil.text_l(self, Vector2(32, 58), "CHOOSE A STAGE", 46, UiUtil.TEXT, -1, UiUtil.display())
	draw_rect(Rect2(34, 68, 72, 3), UiUtil.RED)
	UiUtil.label(self, Vector2(118, 72), "Step 2 of 2  ·  Stage", UiUtil.DIM, 11)
	back_rect = Rect2(vs.x - 104, 22, 80, 44)
	UiUtil.button(self, back_rect, "BACK", 0.0, 18)
	# player reminder
	var pid := Game.player_fighter
	var pr := Rect2(vs.x - 330, 22, 210, 44)
	UiUtil.rrect_grad(self, pr, 22, UiUtil.SURFACE_HI, UiUtil.SURFACE)
	UiUtil.chip(self, pr.position + Vector2(30, 22), "P1", UiUtil.P1_COLOR, 15)
	PuppetPortraits.draw(self, pid, "happy", pr.position + Vector2(76, 20), 46.0)
	UiUtil.text_l(self, pr.position + Vector2(100, 30), String(FighterData.get_data(pid).name).to_upper(), 20, UiUtil.TEXT, -1, UiUtil.display())
	rects.clear()
	var n := Stage.ORDER.size()
	var x0 := cx - (n * CARD.x + (n - 1) * 22) * 0.5
	for i in n:
		var sid: String = Stage.ORDER[i]
		var k := lift[i]
		var r := Rect2(x0 + i * (CARD.x + 22), 120 - 10 * k, CARD.x, CARD.y)
		rects.append(r)
		UiUtil.shadow(self, r, 18, 0.8 + 0.6 * k)
		_preview(r, sid)
		UiUtil.rrect_stroke(self, r, 18, UiUtil.GOLD if i == cursor else Color(1, 1, 1, 0.1), 3.0 if i == cursor else 1.0)
		var p: Dictionary = Stage.PRESETS[sid]
		UiUtil.text_l(self, Vector2(r.position.x + 6, r.end.y + 40), String(p.name).to_upper(), 30, UiUtil.TEXT if i == cursor else Color(1, 1, 1, 0.6), -1, UiUtil.display())
		UiUtil.text_l(self, Vector2(r.position.x + 8, r.end.y + 62), p.sub, 15, UiUtil.MUTED, -1, UiUtil.body())
	var sel: Dictionary = Stage.PRESETS[Stage.ORDER[cursor]]
	var bar := Rect2(24, 578, vs.x - 48, 110)
	UiUtil.panel(self, bar, 20)
	UiUtil.section(self, bar.position + Vector2(20, 30), "Match")
	var plats := "%d platforms" % sel.softs.size() if sel.softs.size() > 0 else "Flat, no platforms"
	var facts := [["Stage", String(sel.name)], ["Layout", plats], ["Stock", str(Game.stocks)], ["CPU", Game.LEVEL_NAMES[Game.cpu_level]]]
	for j in facts.size():
		var fx := bar.position.x + 20 + j * 190
		UiUtil.label(self, Vector2(fx, bar.position.y + 62), facts[j][0], UiUtil.DIM, 10)
		UiUtil.text_l(self, Vector2(fx, bar.position.y + 92), String(facts[j][1]).to_upper(), 26, UiUtil.TEXT, -1, UiUtil.display())
	go_rect = Rect2(bar.end.x - 260, bar.position.y + 26, 236, 60)
	UiUtil.button(self, go_rect, "FIGHT!", 0.75 + 0.25 * (0.5 + 0.5 * sin(t * 5.0)), 30, UiUtil.RED)
	UiUtil.label_c(self, Vector2(go_rect.get_center().x, go_rect.end.y + 12), "Enter to start  ·  Esc back", UiUtil.DIM, 10)


## Mini drawing of a stage layout inside `r`, with each fighter's mascot on its spawn point.
func _preview(r: Rect2, sid: String) -> void:
	var p: Dictionary = Stage.PRESETS[sid]
	var top := Color("0c1228")
	var bot := Color("1a2550")
	match sid:
		"latent":
			top = Color("150b36")
			bot = Color("0b2d38")
		"context":
			top = Color("171512")
			bot = Color("2a2722")
	UiUtil.rrect_grad(self, r, 18, top, bot)
	var sc := r.size.x / 1500.0
	var origin := r.position + Vector2(r.size.x * 0.5, r.size.y * 0.68)
	if sid == "latent":
		for i in 22:
			var sp := r.position + Vector2(fposmod(i * 97.0, r.size.x - 40) + 20, fposmod(i * 53.0, r.size.y * 0.55) + 14)
			draw_rect(Rect2(sp, Vector2(2, 2)), Color(1, 1, 1, 0.35 + 0.3 * sin(t * 2.0 + i)))
		UiUtil.glow(self, r.get_center() + Vector2(0, -30), 120, Color(0.5, 0.35, 1.0, 0.12))
	elif sid == "rack42":
		for i in 8:
			UiUtil.rrect(self, Rect2(r.position.x + 22 + i * 44, r.position.y + 22, 30, r.size.y * 0.5), 4, Color(1, 1, 1, 0.04))
	else:
		for i in 6:
			UiUtil.rrect(self, Rect2(r.position.x + 36, r.position.y + 26 + i * 18, 260 * absf(sin(i * 1.7)) + 40, 6), 3, Color(1, 1, 1, 0.06))
	var m: Rect2 = p.main
	var lb: Rect2 = p.lower
	var edge := {"rack42": Color("4de1ff"), "latent": Color("8ef6ff"), "context": Color("faf9f5")}[sid] as Color
	draw_rect(Rect2(origin + lb.position * sc, lb.size * sc), Color(1, 1, 1, 0.08))
	draw_rect(Rect2(origin + m.position * sc, m.size * sc), Color(1, 1, 1, 0.16))
	draw_rect(Rect2(origin + m.position * sc, Vector2(m.size.x * sc, 3)), edge)
	for s in p.softs:
		var sr: Rect2 = s
		UiUtil.rrect(self, Rect2(origin + sr.position * sc, Vector2(sr.size.x * sc, 4)), 2, Color("38ff9c") if sid == "rack42" else Color(0.7, 0.9, 1.0))
	for i in FighterData.ORDER.size():
		var sp2: Vector2 = p.spawns[i]
		var id: String = FighterData.ORDER[i]
		PuppetPortraits.draw(self, id, "idle", origin + sp2 * sc + Vector2(0, -15 + sin(t * 3.0 + i) * 1.0), 38.0)
