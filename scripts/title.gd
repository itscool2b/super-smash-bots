extends Node2D
## Title screen: wordmark slam-in, the five mascots dropping onto a lit stage floor (squash & stretch),
## PRESS START, then the main menu. Also hosts the controls page.

var t := 0.0
var sel := 0
var sel_anim: Array[float] = [0.0, 0.0, 0.0]
var page := "press"
var menu_t := 0.0
var items := ["FIGHT", "CONTROLS", "CREDITS"]
var rects: Array[Rect2] = []
var backdrop: Backdrop
var shake := 0.0
var slammed := false
var lineup: Array[Puppet] = []
var beat_t := 5.0
var beat_rng := RandomNumberGenerator.new()


func _ready() -> void:
	backdrop = UiUtil.add_backdrop(self)
	for i in FighterData.ORDER.size():
		var p := Puppet.make(FighterData.ORDER[i], {"auto": true, "ink_scale": 0.8, "feather": 0.7, "seed": i * 7})
		p.set_rim(Color(0.75, 0.85, 1.0), Vector2(1, -0.4), 0.8)
		p.visible = false
		add_child(p)
		lineup.append(p)
	beat_rng.seed = 7
	if Game.autoshot.contains(":controls"):
		page = "controls"
		t = 3.0
	elif Game.autoshot.contains(":menu"):
		page = "menu"
		t = 3.0
		menu_t = 1.0


func _process(delta: float) -> void:
	t += delta
	menu_t += delta
	backdrop.focus = Vector2(sin(t * 0.1) * 700.0, 0)
	if t > 0.42 and not slammed:
		slammed = true
		shake = 12.0
		Game.play("boom", 1.3, -6.0)
	shake = maxf(0.0, shake - delta * 40.0)
	_place_lineup(delta)
	for i in sel_anim.size():
		sel_anim[i] = lerpf(sel_anim[i], 1.0 if (page == "menu" and sel == i) else 0.0, 1.0 - exp(-delta * 16.0))
	match page:
		"press":
			if Input.is_action_just_pressed("m_accept") or Input.is_action_just_pressed("p_pause"):
				_open_menu()
		"menu":
			var d := Game.menu_dir("p_left", "p_right") + Game.menu_dir("p_up", "p_down")
			if d != 0:
				sel = (sel + signi(d) + items.size()) % items.size()
				Game.play("select")
			if Input.is_action_just_pressed("m_accept") and menu_t > 0.15:
				_activate(sel)
			elif Input.is_action_just_pressed("m_back"):
				page = "press"
				Game.play("back")
		"controls":
			if Input.is_action_just_pressed("m_accept") or Input.is_action_just_pressed("m_back"):
				page = "menu"
				menu_t = 1.0
				Game.play("back")
	queue_redraw()


func _open_menu() -> void:
	page = "menu"
	menu_t = 0.0
	t = maxf(t, 1.6)
	Game.play("confirm")


func _activate(i: int) -> void:
	Game.play("confirm")
	match i:
		0: Game.goto("res://scenes/char_select.tscn")
		1: page = "controls"
		2: Game.goto("res://scenes/credits.tscn")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and page == "menu":
		for i in rects.size():
			if rects[i].has_point(event.position) and sel != i:
				sel = i
				Game.play("select")
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		match page:
			"press": _open_menu()
			"controls":
				page = "menu"
				Game.play("back")
			"menu":
				for i in rects.size():
					if rects[i].has_point(event.position):
						sel = i
						_activate(i)


## The five mascots drop onto the floor one by one, land with a squash, then idle; every few
## seconds one of them does its intro or victory beat.
func _place_lineup(delta: float) -> void:
	var vs := get_viewport_rect().size
	var floor_y := vs.y * 0.66
	var n := lineup.size()
	var spacing := minf(210.0, vs.x / (n + 0.4))
	beat_t -= delta
	if beat_t <= 0.0 and t > 2.0:
		beat_t = beat_rng.randf_range(2.5, 4.5)
		var who := lineup[beat_rng.randi() % n]
		who.play_then("victory" if beat_rng.randf() < 0.5 else "intro", "idle")
	for i in n:
		var p := lineup[i]
		p.visible = page != "controls" and t - 0.75 - i * 0.1 >= 0.0
		var drop_t := t - 0.75 - i * 0.1
		var x := vs.x * 0.5 + (i - (n - 1) * 0.5) * spacing
		var fall := clampf(drop_t / 0.28, 0.0, 1.0)
		var sq := Vector2(0.88, 1.14)
		if fall >= 1.0:
			var since := drop_t - 0.28
			var amp := exp(-since * 6.0) * cos(since * 20.0)
			sq = Vector2(1.0 + 0.26 * amp, 1.0 - 0.26 * amp)
			if since < 0.4 and p.face != "happy":
				p.set_face("happy")
				p.auto_face = false
			elif since >= 0.4 and not p.auto_face:
				p.auto_face = true
				p.set_face("idle")
		var h := (118.0 if FighterData.ORDER[i] != "claude" else 88.0) / p.height
		p.scale = sq * h
		p.position = Vector2(x, floor_y - 260.0 * (1.0 - fall * fall))
		p.set_facing(1 if x < vs.x * 0.5 else -1)


func _draw() -> void:
	var vs := get_viewport_rect().size
	var off := Vector2(randf_range(-shake, shake), randf_range(-shake, shake))
	# depth: darken top and bottom, warm and cool light pools
	UiUtil.vgradient(self, Rect2(0, 0, vs.x, vs.y * 0.5), Color(0.02, 0.03, 0.07, 0.75), Color(0.02, 0.03, 0.07, 0.15))
	UiUtil.vgradient(self, Rect2(0, vs.y * 0.5, vs.x, vs.y * 0.5), Color(0.02, 0.03, 0.07, 0.15), Color(0.01, 0.01, 0.03, 0.85))
	UiUtil.glow(self, Vector2(vs.x * 0.3 + sin(t * 0.3) * 60, vs.y * 0.3), 420, Color(1.0, 0.3, 0.3, 0.1), 14)
	UiUtil.glow(self, Vector2(vs.x * 0.72 + cos(t * 0.25) * 60, vs.y * 0.35), 460, Color(0.25, 0.45, 1.0, 0.1), 14)
	if page == "controls":
		_draw_controls(vs)
		return
	draw_set_transform(off, 0.0, Vector2.ONE)
	_draw_wordmark(vs)
	_draw_stage(vs)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if page == "press":
		if t > 1.6:
			var pulse := 0.55 + 0.45 * sin(t * 4.0)
			UiUtil.text_c(self, Vector2(vs.x * 0.5, vs.y * 0.86), "PRESS START", 30, Color(1, 1, 1, pulse), 0, UiUtil.display())
			UiUtil.label_c(self, Vector2(vs.x * 0.5, vs.y * 0.86 + 30), "Enter  ·  Space  ·  Start  ·  Click", UiUtil.DIM, 11)
	else:
		_draw_menu(vs)
	UiUtil.label_c(self, Vector2(vs.x * 0.5, vs.y - 14), "Unofficial fan game  ·  All mascots belong to their respective owners", Color(1, 1, 1, 0.3), 10)
	if t < 0.55:
		draw_rect(Rect2(Vector2.ZERO, vs), Color(1, 1, 1, (0.55 - t) * 1.4))


func _draw_wordmark(vs: Vector2) -> void:
	var c := Vector2(vs.x * 0.5, vs.y * 0.2)
	var f := UiUtil.display()
	var k1 := UiUtil.ease_out((t - 0.05) / 0.4)
	UiUtil.text_c(self, c + Vector2(0, -78 + (1.0 - k1) * -30), "SUPER  SMASH", 44, Color(1, 1, 1, 0.92 * k1), 0, f, Color.BLACK, 3)
	var k2 := clampf((t - 0.22) / 0.2, 0.0, 1.0)
	if k2 <= 0.0:
		return
	var sc := lerpf(2.4, 1.0, UiUtil.ease_out(k2))
	var size := int(176 * sc)
	var base := c + Vector2(0, 30)
	UiUtil.glow(self, base, 300 * k2, Color(1.0, 0.75, 0.25, 0.12), 16)
	UiUtil.text_c(self, base + Vector2(0, 9), "BOTS", size, Color(0.35, 0.12, 0.02, 0.9), 0, f)
	UiUtil.text_c(self, base + Vector2(0, 4), "BOTS", size, Color("d9861c"), 0, f)
	UiUtil.text_c(self, base, "BOTS", size, UiUtil.GOLD, 0, f)
	var lk := UiUtil.ease_out((t - 0.55) / 0.4)
	var lw := 380.0 * lk
	draw_rect(Rect2(c.x - lw * 0.5, base.y + 76, lw, 2), Color(UiUtil.RED, 0.9))
	UiUtil.label_c(self, Vector2(c.x, base.y + 98), "Prompt.   Fight.   Top the leaderboard.", Color(1, 1, 1, 0.7 * lk), 13)


func _draw_stage(vs: Vector2) -> void:
	var floor_y := vs.y * 0.66
	var fk := UiUtil.ease_out((t - 0.5) / 0.5)
	if fk <= 0.0:
		return
	# glossy floor
	var fl := Rect2(0, floor_y, vs.x, 70)
	UiUtil.vgradient(self, fl, Color(0.16, 0.2, 0.34, 0.55 * fk), Color(0.05, 0.06, 0.12, 0.0))
	draw_rect(Rect2(vs.x * 0.5 - 520 * fk, floor_y, 1040 * fk, 2), Color(1, 1, 1, 0.25))
	var n := FighterData.ORDER.size()
	var spacing := minf(210.0, vs.x / (n + 0.4))
	for i in n:
		var id: String = FighterData.ORDER[i]
		var x := vs.x * 0.5 + (i - (n - 1) * 0.5) * spacing
		var drop_t := t - 0.75 - i * 0.1
		if drop_t < 0.0:
			continue
		var acc := Brand.accent(id)
		UiUtil.spotlight(self, Vector2(x, floor_y - 300), Vector2(x, floor_y + 10), 30, 170, Color(acc, 0.1 * fk))
		FighterArt.ellipse(self, Vector2(x, floor_y + 4), 62, 10, Color(0, 0, 0, 0.55), 28)
		FighterArt.ellipse(self, Vector2(x, floor_y + 2), 50, 7, Color(acc, 0.22), 28)
		UiUtil.label_c(self, Vector2(x, floor_y + 34), String(FighterData.get_data(id).name), Color(1, 1, 1, 0.55 * clampf(drop_t * 3.0, 0, 1)), 11)


func _draw_menu(vs: Vector2) -> void:
	rects.clear()
	var widths := [260.0, 210.0, 210.0]
	var total := 0.0
	for w in widths:
		total += w
	total += 2 * 18.0
	var x := vs.x * 0.5 - total * 0.5
	for i in items.size():
		var k := UiUtil.ease_out((menu_t - i * 0.06) / 0.3)
		var r := Rect2(x, vs.y * 0.83 + (1.0 - k) * 40, widths[i], 56)
		rects.append(r)
		UiUtil.button(self, r, items[i], sel_anim[i], 28 if i == 0 else 24, UiUtil.RED if i == 0 else Color("4c6fff"))
		x += widths[i] + 18.0


func _draw_controls(vs: Vector2) -> void:
	var panel := Rect2(vs.x * 0.5 - 480, 56, 960, vs.y - 112)
	UiUtil.panel(self, panel, 22)
	UiUtil.text_l(self, panel.position + Vector2(40, 66), "CONTROLS", 44, UiUtil.TEXT, -1, UiUtil.display())
	draw_rect(Rect2(panel.position + Vector2(40, 80), Vector2(60, 3)), UiUtil.RED)
	var rows := [
		["Move / aim", "W A S D", "Arrow keys", "Left stick / D-pad"],
		["Jump  (again in the air)", "Space", "C", "A / Y"],
		["Attack", "J", "Z", "X"],
		["Special", "K", "X", "B"],
		["Shield / dodge", "L", "V or Shift", "LB / RB"],
		["Pause", "Esc", "P", "Start"],
	]
	var x0 := panel.position.x + 40
	var cols := [0.0, 300.0, 470.0, 660.0]
	var heads := ["ACTION", "KEYBOARD", "ARROWS LAYOUT", "GAMEPAD"]
	for c in 4:
		UiUtil.label(self, Vector2(x0 + cols[c], panel.position.y + 120), heads[c], UiUtil.MUTED, 11)
	for r in rows.size():
		var y := panel.position.y + 158 + r * 40
		if r % 2 == 0:
			UiUtil.rrect(self, Rect2(x0 - 14, y - 27, 880, 38), 10, Color(1, 1, 1, 0.035))
		for c in 4:
			var font := UiUtil.ui() if c == 0 else UiUtil.bold()
			UiUtil.text_l(self, Vector2(x0 + cols[c], y), rows[r][c], 19, UiUtil.TEXT if c > 0 else Color(1, 1, 1, 0.8), -1, font)
	var tips := [
		"Attack + direction gives four attacks. Down + Attack in the air spikes.",
		"Special + direction gives four specials. Up + Special is your recovery.",
		"Shield + left/right rolls, Shield + down spot-dodges, Shield in the air air-dodges.",
		"Hold down on a thin platform to drop through. Tap down in the air to fast-fall.",
		"Higher % means farther launches. Hold a direction when hit to bend your launch (DI).",
	]
	UiUtil.section(self, Vector2(x0, panel.position.y + 420), "Tips")
	for i in tips.size():
		UiUtil.text_l(self, Vector2(x0, panel.position.y + 450 + i * 26), tips[i], 16, UiUtil.MUTED, 880, UiUtil.body())
	UiUtil.label_c(self, Vector2(vs.x * 0.5, panel.end.y - 22), "Enter / Esc / click to go back", UiUtil.DIM, 11)
