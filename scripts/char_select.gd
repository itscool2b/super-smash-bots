extends Node2D
## Character select: big animated mascot render on a lit pedestal, roster grid with live mascot cards,
## move list, CPU opponents, rule chips and a READY TO FIGHT banner.

const CARD := Vector2(166, 148)

var t := 0.0
var cursor := 0
var focus := 0          # 0 = roster, 1 = stock chip, 2 = cpu chip
var locked := false
var lock_t := 0.0
var swap_t := 10.0      # time since the hovered fighter changed (hop-in animation)
var token_pos := Vector2.ZERO
var lift: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var card_rects: Array[Rect2] = []
var chip_rects: Dictionary = {}
var go_rect := Rect2()
var backdrop: Backdrop
var leaving := false


func _ready() -> void:
	backdrop = UiUtil.add_backdrop(self)
	cursor = maxi(0, FighterData.ORDER.find(Game.player_fighter))
	if Game.autoshot.contains(":"):
		var arg := Game.autoshot.get_slice(":", 1).get_slice("@", 0)
		cursor = int(arg.trim_suffix("r"))
		if arg.ends_with("r"):
			locked = true
			lock_t = 2.0
	token_pos = _card_rect(cursor).position


func _card_rect(i: int) -> Rect2:
	var x0 := get_viewport_rect().size.x * 0.5 + 72.0
	if i < 3:
		return Rect2(x0 + i * (CARD.x + 12), 96, CARD.x, CARD.y)
	return Rect2(x0 + (CARD.x + 12) * 0.5 + (i - 3) * (CARD.x + 12), 96 + CARD.y + 12, CARD.x, CARD.y)


func _process(delta: float) -> void:
	t += delta
	swap_t += delta
	position.y = maxf(0.0, (get_viewport_rect().size.y - 720.0) * 0.5)
	backdrop.focus = Vector2(t * 40.0, 0)
	if locked:
		lock_t += delta
	token_pos = token_pos.lerp(_card_rect(cursor).position + Vector2(-8, -8), 1.0 - exp(-delta * 18.0))
	for i in lift.size():
		lift[i] = lerpf(lift[i], 1.0 if i == cursor else 0.0, 1.0 - exp(-delta * 14.0))
	if leaving:
		queue_redraw()
		return
	var h := Game.menu_dir("p_left", "p_right")
	var v := Game.menu_dir("p_up", "p_down")
	if focus == 0:
		if h != 0:
			locked = false
			_move_cursor(cursor + h)
		if v != 0:
			if v == -1 and cursor < 3:
				focus = 1
				Game.play("select")
			elif not locked:
				var nxt := cursor + (3 if v == 1 else -3)
				if v == 1 and cursor < 3:
					nxt = clampi(cursor + 3 if cursor < 2 else 4, 3, 4)
				elif v == -1 and cursor >= 3:
					nxt = cursor - 3 + (0 if cursor == 3 else 1)
				_move_cursor(clampi(nxt, 0, 4))
		if Input.is_action_just_pressed("m_accept"):
			if locked:
				_go()
			else:
				_lock()
		elif Input.is_action_just_pressed("m_back"):
			if locked:
				locked = false
				Game.play("back")
			else:
				Game.play("back")
				Game.goto("res://scenes/title.tscn")
	else:
		if h != 0:
			_change(focus, h)
		if v == -1 and focus == 1:
			focus = 2
			Game.play("select")
		elif v == 1:
			focus -= 1
			Game.play("select")
		if Input.is_action_just_pressed("m_accept") or Input.is_action_just_pressed("m_back"):
			focus = 0
			Game.play("select")
	queue_redraw()


func _move_cursor(i: int) -> void:
	i = (i + FighterData.ORDER.size()) % FighterData.ORDER.size()
	if i != cursor:
		cursor = i
		swap_t = 0.0
		Game.play("select")


func _change(which: int, d: int) -> void:
	if which == 1:
		Game.stocks = clampi(Game.stocks + d, 1, 5)
	else:
		Game.cpu_level = clampi(Game.cpu_level + d, 0, 2)
	Game.play("select")


func _lock() -> void:
	locked = true
	lock_t = 0.0
	swap_t = 0.0
	Game.player_fighter = FighterData.ORDER[cursor]
	Game.play("confirm")
	Game.play("boom", 1.6, -10.0)


func _go() -> void:
	if leaving:
		return
	leaving = true
	Game.player_fighter = FighterData.ORDER[cursor]
	Game.play("go")
	Game.goto("res://scenes/stage_select.tscn")


func _unhandled_input(event: InputEvent) -> void:
	if leaving:
		return
	if event is InputEventMouseMotion:
		var mp := to_local(event.position)
		for i in card_rects.size():
			if card_rects[i].has_point(mp) and not locked:
				focus = 0
				_move_cursor(i)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var p := to_local(event.position)
		if go_rect.has_point(p):
			if locked:
				_go()
			else:
				_lock()
			return
		for i in card_rects.size():
			if card_rects[i].has_point(p):
				focus = 0
				if locked and cursor == i:
					_go()
				else:
					_move_cursor(i)
					_lock()
				return
		for key in chip_rects:
			if chip_rects[key].has_point(p):
				if key == "back":
					Game.play("back")
					Game.goto("res://scenes/title.tscn")
				else:
					_change(1 if key.begins_with("stock") else 2, -1 if key.ends_with("-") else 1)


# ================================================================ drawing
func _draw() -> void:
	var vs := Vector2(get_viewport_rect().size.x, 720.0)
	var full := get_viewport_rect().size
	var id: String = FighterData.ORDER[cursor]
	var acc := Brand.accent(id)
	UiUtil.vgradient(self, Rect2(Vector2(0, -position.y), full), Color(0.02, 0.03, 0.07, 0.7), Color(0.01, 0.01, 0.03, 0.85))
	_draw_header(vs)
	_draw_hero(Rect2(24, 84, vs.x * 0.5 + 24, 476), id, acc)
	_draw_roster()
	_draw_moves(Rect2(vs.x * 0.5 + 64, 412, vs.x * 0.5 - 92, 150), id, acc)
	_draw_bottom(vs, id)
	if locked:
		_draw_ready(vs)


func _draw_header(vs: Vector2) -> void:
	UiUtil.text_l(self, Vector2(32, 58), "CHOOSE YOUR FIGHTER", 46, UiUtil.TEXT, -1, UiUtil.display())
	draw_rect(Rect2(34, 68, 72, 3), UiUtil.RED)
	UiUtil.label(self, Vector2(118, 72), "Step 1 of 2  ·  Fighter", UiUtil.DIM, 11)
	chip_rects.clear()
	var x := vs.x - 560.0
	_rule_chip(Rect2(x, 22, 196, 44), "Stock", str(Game.stocks), focus == 1, "stock")
	_rule_chip(Rect2(x + 208, 22, 236, 44), "CPU", Game.LEVEL_NAMES[Game.cpu_level].to_upper(), focus == 2, "cpu")
	var back := Rect2(vs.x - 104, 22, 80, 44)
	chip_rects["back"] = back
	UiUtil.button(self, back, "BACK", 0.0, 18)


func _rule_chip(r: Rect2, label: String, value: String, focused: bool, key: String) -> void:
	UiUtil.rrect_grad(self, r, 22, UiUtil.SURFACE_HI.lerp(Color("2a3760"), 1.0 if focused else 0.0), UiUtil.SURFACE)
	UiUtil.rrect_stroke(self, r, 22, Color(1, 1, 1, 0.45 if focused else 0.1), 1.0 + (1.0 if focused else 0.0))
	UiUtil.label(self, r.position + Vector2(18, 27), label, UiUtil.MUTED, 11)
	var lr := Rect2(r.position.x + 70, r.position.y + 8, 28, 28)
	var rr := Rect2(r.end.x - 40, r.position.y + 8, 28, 28)
	chip_rects[key + "-"] = lr
	chip_rects[key + "+"] = rr
	for b in [[lr, "<"], [rr, ">"]]:
		var br: Rect2 = b[0]
		UiUtil.rrect(self, br, 14, Color(1, 1, 1, 0.06))
		UiUtil.text_c(self, br.get_center(), b[1], 18, UiUtil.TEXT, 0, UiUtil.display())
	UiUtil.text_c(self, Vector2((lr.end.x + rr.position.x) * 0.5, r.get_center().y + 1), value, 22, UiUtil.TEXT, 0, UiUtil.display())


func _draw_hero(r: Rect2, id: String, acc: Color) -> void:
	var d := FighterData.get_data(id)
	UiUtil.panel(self, r, 24, 1.0, Color("141b30"), Color("0b1020"))
	# giant ghost name behind the mascot
	var nm := String(d.name).to_upper()
	var gsize := int(clampf(r.size.x / maxf(1.0, nm.length()) * 1.9, 90, 190))
	UiUtil.text_c(self, Vector2(r.get_center().x, r.position.y + 150), nm, gsize, Color(acc, 0.09), 0, UiUtil.display())
	var foot := Vector2(r.position.x + r.size.x * 0.5, r.end.y - 128)
	UiUtil.spotlight(self, Vector2(foot.x, r.position.y + 4), foot + Vector2(0, 30), 90, 380, Color(acc, 0.13))
	UiUtil.glow(self, foot + Vector2(0, -120), 230, Color(acc, 0.12), 6)
	UiUtil.pedestal(self, foot + Vector2(0, 6), 150, 26, acc)
	# the mascot: hops in on change, breathes, blinks; happy when locked in
	var k := swap_t
	var hop := maxf(0.0, sin(clampf(k / 0.32, 0.0, 1.0) * PI)) * 40.0
	var sq := Vector2(1.0 + 0.02 * sin(t * 3.0), 1.0 - 0.025 * sin(t * 3.0))
	if k < 0.32:
		sq = Vector2(0.9, 1.12)
	elif k < 1.2:
		var since := k - 0.32
		var amp := exp(-since * 6.0) * cos(since * 20.0)
		sq = Vector2(1.0 + 0.24 * amp, 1.0 - 0.24 * amp)
	var face := "blink" if fmod(t, 3.3) < 0.12 else "idle"
	if locked:
		face = "happy"
	elif k < 0.5:
		face = "attack"
	var h := 250.0 if id != "claude" else 176.0
	Mascot.draw(self, id, foot + Vector2(0, -hop), h, {"t": t, "face": face, "sq": sq, "facing": 1, "walk": t * 6.0 if k < 0.32 else 0.0})
	# name block
	var nb := Vector2(r.position.x + 32, r.end.y - 72)
	UiUtil.text_l(self, nb, String(d.name).to_upper(), 50, UiUtil.TEXT, -1, UiUtil.display())
	UiUtil.text_l(self, nb + Vector2(2, 26), d.title, 16, Color(acc.lerp(Color.WHITE, 0.35), 0.95), -1, UiUtil.ui())
	UiUtil.label(self, nb + Vector2(2, 48), "Mascot of " + String(Brand.spec(id).owner), UiUtil.DIM, 10)
	# stats
	var sx := r.end.x - 196
	var sy := r.end.y - 112
	for key in d.stats:
		UiUtil.label(self, Vector2(sx, sy + 7), key, UiUtil.MUTED, 10)
		UiUtil.meter(self, Vector2(sx + 64, sy), d.stats[key], 5, acc, 18.0, 7.0)
		sy += 22


func _draw_roster() -> void:
	card_rects.clear()
	for i in FighterData.ORDER.size():
		var id: String = FighterData.ORDER[i]
		var base := _card_rect(i)
		card_rects.append(base)
		var l := lift[i]
		var r := Rect2(base.position + Vector2(0, -6 * l), base.size)
		var cols: Array = Brand.card_colors(id)
		var acc := Brand.accent(id)
		UiUtil.shadow(self, r, 16, 0.8 + 0.6 * l)
		UiUtil.rrect_grad(self, r, 16, cols[0].lerp(acc, 0.12 * l), cols[1])
		UiUtil.glow(self, r.get_center() + Vector2(0, 8), 70 + 20 * l, Color(acc, 0.1 + 0.16 * l))
		var mh := (96.0 if id != "claude" else 66.0) * (1.0 + 0.06 * l)
		var face := "idle"
		if i == cursor:
			face = "happy" if locked else ("blink" if fmod(t + 1.0, 3.3) < 0.12 else "idle")
		elif fmod(t + i * 0.8, 4.1) < 0.12:
			face = "blink"
		Mascot.draw(self, id, r.position + Vector2(r.size.x * 0.5, r.size.y - 34), mh, {"t": t + i, "face": face, "sq": Vector2(1.0 + 0.015 * sin(t * 3.0 + i), 1.0 - 0.02 * sin(t * 3.0 + i))})
		UiUtil.rrect_grad(self, Rect2(r.position.x, r.end.y - 30, r.size.x, 30), 0, Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.55))
		UiUtil.text_c(self, Vector2(r.get_center().x, r.end.y - 14), String(FighterData.get_data(id).name).to_upper(), 20, UiUtil.TEXT, 0, UiUtil.display())
		var hot := i == cursor
		var oc := UiUtil.GOLD if (hot and locked) else (UiUtil.P1_COLOR if hot else Color(1, 1, 1, 0.08))
		UiUtil.rrect_stroke(self, r, 16, oc, 3.0 if hot else 1.0)
	# P1 token
	var tp := token_pos + Vector2(0, sin(t * 5.0) * 2.0)
	UiUtil.shadow(self, Rect2(tp - Vector2(22, 14), Vector2(44, 28)), 14, 0.6, Vector2(0, 4))
	UiUtil.rrect(self, Rect2(tp - Vector2(22, 14), Vector2(44, 28)), 14, UiUtil.P1_COLOR)
	UiUtil.text_c(self, tp + Vector2(0, 1), "P1", 18, Color.WHITE, 0, UiUtil.display())


func _draw_moves(r: Rect2, id: String, acc: Color) -> void:
	var d := FighterData.get_data(id)
	UiUtil.panel(self, r, 18)
	UiUtil.section(self, r.position + Vector2(20, 28), "Moveset", acc)
	var rows := [["A", "jab"], ["A>", "side"], ["A^", "up"], ["Av", "down"], ["Air", "down_air"],
		["B", "special_n"], ["B>", "special_s"], ["B^", "special_u"], ["Bv", "special_d"], ["Air", "nair"]]
	for i in rows.size():
		var col := int(i / 5.0)
		var row := i % 5
		var p := r.position + Vector2(20 + col * (r.size.x * 0.5), 48 + row * 19)
		var key: String = rows[i][0]
		var is_spc := key.begins_with("B")
		UiUtil.text_l(self, p + Vector2(0, 10), key, 13, acc if is_spc else UiUtil.MUTED, -1, UiUtil.display())
		UiUtil.text_l(self, p + Vector2(34, 10), d.moves[rows[i][1]].name, 14, UiUtil.TEXT if is_spc else Color(1, 1, 1, 0.82), -1, UiUtil.ui())


func _draw_bottom(vs: Vector2, pid: String) -> void:
	var bar := Rect2(24, 578, vs.x - 48, 110)
	UiUtil.panel(self, bar, 20)
	UiUtil.section(self, bar.position + Vector2(20, 28), "Opponents  ·  CPU " + Game.LEVEL_NAMES[Game.cpu_level], UiUtil.CPU_COLOR)
	var x := bar.position.x + 20
	for id: String in FighterData.ORDER:
		if id == pid:
			continue
		var r := Rect2(x, bar.position.y + 40, 170, 56)
		UiUtil.rrect(self, r, 14, Color(1, 1, 1, 0.04))
		var bc := r.position + Vector2(28, 28)
		draw_circle(bc, 22, Brand.icon_bg(id))
		draw_arc(bc, 22, 0, TAU, 32, Color(Brand.accent(id), 0.7), 2.0, true)
		Brand.draw_icon(self, id, bc + Vector2(0, 1), 32)
		UiUtil.text_l(self, r.position + Vector2(58, 27), String(FighterData.get_data(id).name).to_upper(), 19, UiUtil.TEXT, -1, UiUtil.display())
		UiUtil.label(self, r.position + Vector2(58, 44), "CPU  LV %d" % (Game.cpu_level + 1), UiUtil.DIM, 10)
		x += 180
	go_rect = Rect2(bar.end.x - 260, bar.position.y + 26, 236, 60)
	var pulse := 0.55 + 0.45 * sin(t * 5.0)
	UiUtil.button(self, go_rect, "FIGHT!" if locked else "SELECT", 0.75 + 0.25 * pulse if locked else 0.45, 30, UiUtil.RED)
	UiUtil.label_c(self, Vector2(go_rect.get_center().x, go_rect.end.y + 12), "Enter to continue" if locked else "Enter to lock in", UiUtil.DIM, 10)


func _draw_ready(vs: Vector2) -> void:
	var k := UiUtil.ease_out(lock_t / 0.35)
	var y := 336.0
	draw_set_transform(Vector2((1.0 - k) * -vs.x, 0), 0.0, Vector2.ONE)
	UiUtil.banner(self, y, 96, vs.x, t, Color("c81e32"), UiUtil.GOLD)
	var pulse := 1.0 + 0.025 * sin(t * 7.0)
	UiUtil.text_c(self, Vector2(vs.x * 0.5, y + 2), "READY TO FIGHT!", int(64 * pulse), Color.WHITE, 0, UiUtil.display(), Color.BLACK, 4)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
