extends Node2D
## Results: the winner's mascot celebrating on a lit pedestal with confetti, ranked placement
## cards with stats, and Rematch / Character Select / Title.

var t := 0.0
var sel := 0
var sel_anim: Array[float] = [0.0, 0.0, 0.0]
var items := ["REMATCH", "CHARACTER SELECT", "TITLE"]
var rects: Array[Rect2] = []
var backdrop: Backdrop
var res: Dictionary
var confetti: Array = []
var winner_p: Puppet
var row_p: Array[Puppet] = []


func _ready() -> void:
	res = Game.last_result
	if res.is_empty():
		var rows := []
		for i in FighterData.ORDER.size():
			var id: String = FighterData.ORDER[i]
			rows.append({"id": id, "name": FighterData.get_data(id).name, "cpu": i != 0, "place": i + 1, "kos": 4 - i, "falls": i, "dealt": 200 - i * 30, "stocks": 0})
		rows[0].stocks = 2
		res = {"rows": rows, "winner": rows[0].id, "player_place": 1}
		if Game.autoshot.contains(":"):
			var w := int(Game.autoshot.get_slice(":", 1).get_slice("@", 0))
			var r0: Dictionary = rows[w]
			rows.remove_at(w)
			rows.insert(0, r0)
			for i in rows.size():
				rows[i].place = i + 1
				rows[i].cpu = i != 0
			res.winner = r0.id
	backdrop = UiUtil.add_backdrop(self)
	var acc := Brand.accent(res.winner)
	for i in 110:
		confetti.append({"p": Vector2(randf() * 1400, randf_range(-700, 650)), "v": Vector2(randf_range(-40, 40), randf_range(80, 200)),
			"r": randf() * TAU, "w": randf_range(-6, 6), "c": [acc, UiUtil.GOLD, Color.WHITE, UiUtil.RED][i % 4], "s": randf_range(0.7, 1.3)})
	Game.play("go", 0.9)
	# the winner holds a victory pose; everyone else applauds from their placement card
	var rows: Array = res.rows
	winner_p = Puppet.make(rows[0].id, {"auto": true, "ink_scale": 0.7, "feather": 0.45, "seed": 1})
	winner_p.set_rim(Brand.accent(rows[0].id).lerp(Color.WHITE, 0.5), Vector2(1, -0.4), 0.9)
	winner_p.auto_face = false
	add_child(winner_p)
	winner_p.play("victory", true)
	winner_p.set_face("happy")
	for i in rows.size():
		var rp := Puppet.make(rows[i].id, {"auto": true, "ink_scale": 0.9, "feather": 0.9, "seed": i + 3})
		rp.set_rim(Color(0.8, 0.9, 1.0), Vector2(1, -0.4), 0.6)
		rp.auto_face = i != 0
		add_child(rp)
		rp.play("victory" if i == 0 else "clap", true)
		rp.set_face("happy" if i < 3 else "dizzy")
		row_p.append(rp)


func _process(delta: float) -> void:
	t += delta
	position.y = maxf(0.0, (get_viewport_rect().size.y - 720.0) * 0.5)
	backdrop.focus = Vector2(-t * 30.0, 0)
	for c in confetti:
		c.p += c.v * delta
		c.r += c.w * delta
		if c.p.y > 760:
			c.p.y = -20
			c.p.x = randf() * 1400
	for i in sel_anim.size():
		sel_anim[i] = lerpf(sel_anim[i], 1.0 if sel == i else 0.0, 1.0 - exp(-delta * 16.0))
	_place_puppets()
	var d := Game.menu_dir("p_left", "p_right")
	if d != 0:
		sel = (sel + d + items.size()) % items.size()
		Game.play("select")
	if t > 0.9 and Input.is_action_just_pressed("m_accept"):
		_activate(sel)
	queue_redraw()


func _hero_rect() -> Rect2:
	return Rect2(24, 24, get_viewport_rect().size.x * 0.42, 540)


func _row_rect(i: int) -> Rect2:
	var vs := get_viewport_rect().size
	var rx := _hero_rect().end.x + 28
	var rk := UiUtil.ease_out((t - 0.35 - i * 0.08) / 0.35)
	return Rect2(rx + (1.0 - rk) * 500, 134.0 + i * 84, vs.x - rx - 24, 72)


func _place_puppets() -> void:
	var rows: Array = res.rows
	var hero := _hero_rect()
	var foot := Vector2(hero.get_center().x, hero.end.y - 150)
	var pk := UiUtil.ease_back((t - 0.15) / 0.45)
	var wid: String = rows[0].id
	var h := (236.0 if wid != "claude" else 168.0) * maxf(0.0, pk)
	var breathe := 1.0 + 0.012 * sin(t * 2.6)
	winner_p.visible = pk > 0.0
	winner_p.scale = Vector2(1.0 / breathe, breathe) * h / winner_p.height
	winner_p.position = foot
	for i in row_p.size():
		var rr := _row_rect(i)
		var rp := row_p[i]
		var rh := 44.0 if rows[i].id != "claude" else 32.0
		rp.visible = t > 0.35 + i * 0.08
		rp.scale = Vector2.ONE * rh / rp.height
		rp.position = rr.position + Vector2(104, 36 + 22)


func _activate(i: int) -> void:
	Game.play("confirm")
	match i:
		0: Game.goto("res://scenes/vs_splash.tscn")
		1: Game.goto("res://scenes/char_select.tscn")
		2: Game.goto("res://scenes/title.tscn")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		for i in rects.size():
			if rects[i].has_point(to_local(event.position)) and sel != i:
				sel = i
				Game.play("select")
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and t > 0.9:
		for i in rects.size():
			if rects[i].has_point(to_local(event.position)):
				_activate(i)


func _draw() -> void:
	var vs := Vector2(get_viewport_rect().size.x, 720.0)
	var full := get_viewport_rect().size
	var rows: Array = res.rows
	var win: Dictionary = rows[0]
	var wid: String = win.id
	var acc := Brand.accent(wid)
	UiUtil.vgradient(self, Rect2(Vector2(0, -position.y), full), Color(0.02, 0.03, 0.07, 0.7), Color(0.01, 0.01, 0.03, 0.9))
	# winner stage
	var hero := Rect2(24, 24, vs.x * 0.42, 540)
	UiUtil.panel(self, hero, 26, 1.0, Color("161d33"), Color("0a0f1e"))
	var foot := Vector2(hero.get_center().x, hero.end.y - 150)
	UiUtil.spotlight(self, Vector2(foot.x, hero.position.y + 4), foot + Vector2(0, 30), 80, 360, Color(acc, 0.16))
	UiUtil.glow(self, foot + Vector2(0, -120), 240, Color(acc, 0.16), 6)
	UiUtil.text_c(self, Vector2(hero.get_center().x, hero.position.y + 92), "WINNER", 108, Color(acc, 0.1), 0, UiUtil.display())
	UiUtil.pedestal(self, foot + Vector2(0, 6), 140, 24, acc)
	for c in confetti:
		if hero.grow(-6).has_point(c.p):
			draw_set_transform(c.p, c.r, Vector2(c.s, c.s))
			draw_rect(Rect2(-5, -3, 10, 6), Color(c.c, 0.85))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var player_won: bool = res.player_place == 1
	UiUtil.text_l(self, Vector2(hero.position.x + 32, hero.end.y - 62), String(win.name).to_upper(), 52, UiUtil.TEXT, -1, UiUtil.display())
	UiUtil.label(self, Vector2(hero.position.x + 34, hero.end.y - 30), ("You win  ·  " if player_won else "CPU wins  ·  ") + String(FighterData.get_data(wid).title), Color(acc.lerp(Color.WHITE, 0.4), 0.9), 11)
	UiUtil.chip(self, hero.position + Vector2(56, 40), "1ST", UiUtil.GOLD.darkened(0.15), 20)
	# headline
	var rx := hero.end.x + 28
	var hk := UiUtil.ease_out(t / 0.4)
	var head := "VICTORY!" if player_won else "DEFEATED"
	var sub := "Top of the leaderboard." if player_won else "You placed #%d. The leaderboard is not final." % res.player_place
	if Game.demo:  # attract mode: no human player, so crown the winner instead
		player_won = true
		head = "WINNER!"
		sub = "%s tops the leaderboard." % String(win.name)
	UiUtil.text_l(self, Vector2(rx + (1.0 - hk) * 80, 76), head, 64, Color(UiUtil.GOLD if player_won else UiUtil.TEXT, hk), -1, UiUtil.display())
	UiUtil.text_l(self, Vector2(rx + 2, 104), sub, 17, Color(UiUtil.MUTED, hk), -1, UiUtil.body())
	# placements
	var pw := vs.x - rx - 24
	for i in rows.size():
		var r: Dictionary = rows[i]
		var rk := UiUtil.ease_out((t - 0.35 - i * 0.08) / 0.35)
		if rk <= 0.0:
			continue
		var y := 134.0 + i * 84
		var rr := Rect2(rx + (1.0 - rk) * 500, y, pw, 72)
		var pcol := [UiUtil.GOLD, Color("cdd5e4"), Color("d9935a"), Color("6a748c"), Color("6a748c")][i] as Color
		UiUtil.panel(self, rr, 18, rk, Color("1a2238") if r.cpu else Color("3a1622"), UiUtil.SURFACE)
		UiUtil.text_c(self, rr.position + Vector2(40, 38), "%d" % r.place, 40, pcol, 0, UiUtil.display())
		UiUtil.label_c(self, rr.position + Vector2(40, 60), ["st", "nd", "rd", "th", "th"][i], Color(pcol, 0.8), 9)
		var bc := rr.position + Vector2(104, 36)
		var bcols: Array = Brand.card_colors(r.id)
		draw_circle(bc, 29, bcols[0])
		draw_arc(bc, 29, 0, TAU, 36, Color(Brand.accent(r.id), 0.8), 2.0, true)
		UiUtil.text_l(self, rr.position + Vector2(144, 38), String(r.name).to_upper(), 26, UiUtil.TEXT, -1, UiUtil.display())
		UiUtil.chip(self, rr.position + Vector2(162, 56), "CPU" if r.cpu else "P1", UiUtil.CPU_COLOR if r.cpu else UiUtil.P1_COLOR, 11)
		var sx := rr.end.x - 236
		for j in 3:
			var label: String = ["KOs", "Falls", "Damage"][j]
			var val := str([r.kos, r.falls, "%d%%" % r.dealt][j])
			UiUtil.label_c(self, Vector2(sx + j * 78, rr.position.y + 22), label, UiUtil.DIM, 10)
			UiUtil.text_c(self, Vector2(sx + j * 78, rr.position.y + 48), val, 26, UiUtil.TEXT, 0, UiUtil.display())
	# buttons
	rects.clear()
	var widths := [200.0, 250.0, 160.0]
	var x := rx
	for i in items.size():
		var bk := UiUtil.ease_out((t - 0.8 - i * 0.06) / 0.3)
		var br := Rect2(x, 610 + (1.0 - bk) * 120, widths[i], 58)
		rects.append(br)
		UiUtil.button(self, br, items[i], sel_anim[i], 24, UiUtil.RED if i == 0 else Color("4c6fff"))
		x += widths[i] + 16
	if t < 0.3:
		draw_rect(Rect2(Vector2(0, -position.y), full), Color(1, 1, 1, (0.3 - t) * 2.0))
