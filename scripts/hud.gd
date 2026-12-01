class_name Hud
extends Node2D
## Battle HUD: glass damage cards with live mascot avatars (they mirror each fighter's expression),
## countdown, GAME!, elimination toasts, screen flash, off-screen bubbles and the pause menu.

var battle: Node
var shake: Dictionary = {}
var pop: Dictionary = {}
var last_pct: Dictionary = {}
var game_t := -1.0
var t := 0.0
var flash_a := 0.0
var banners: Array = []
var pause_rects: Array[Rect2] = []
var pause_anim: Array[float] = [0.0, 0.0]


func on_ko(f: Fighter) -> void:
	shake[f] = 22.0


func announce(text: String, col: Color, id := "") -> void:
	banners.append({"text": text, "col": col, "t": 0.0, "id": id})


func show_game() -> void:
	game_t = 0.0


func flash(a: float) -> void:
	flash_a = maxf(flash_a, a)


func _process(delta: float) -> void:
	var rd := delta / maxf(Engine.time_scale, 0.01)
	t += rd
	if game_t >= 0:
		game_t += rd
	flash_a = maxf(0.0, flash_a - rd * 2.5)
	for f: Fighter in battle.fighters:
		var p: float = last_pct.get(f, 0.0)
		if f.percent > p:
			shake[f] = minf(14.0, (f.percent - p) * 1.2 + 5.0)
			pop[f] = 1.0
		last_pct[f] = f.percent
		shake[f] = maxf(0.0, shake.get(f, 0.0) - rd * 45.0)
		pop[f] = maxf(0.0, pop.get(f, 0.0) - rd * 4.0)
	for i in range(banners.size() - 1, -1, -1):
		banners[i].t += rd
		if banners[i].t > 2.4:
			banners.remove_at(i)
	for i in 2:
		pause_anim[i] = lerpf(pause_anim[i], 1.0 if battle.pause_sel == i else 0.0, 1.0 - exp(-rd * 16.0))
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not battle.paused:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for i in pause_rects.size():
			if pause_rects[i].has_point(event.position):
				battle.pause_click(i)
	elif event is InputEventMouseMotion:
		for i in pause_rects.size():
			if pause_rects[i].has_point(event.position):
				battle.pause_sel = i


static func pct_color(p: float) -> Color:
	if p < 50:
		return Color.WHITE.lerp(Color("ffe98a"), p / 50.0)
	if p < 100:
		return Color("ffe98a").lerp(Color("ff9f43"), (p - 50) / 50.0)
	if p < 150:
		return Color("ff9f43").lerp(Color("ff4757"), (p - 100) / 50.0)
	return Color("ff4757").lerp(Color("b3132b"), clampf((p - 150) / 80.0, 0, 1))


func _draw() -> void:
	var vs := get_viewport_rect().size
	_draw_offscreen(vs)
	_draw_cards(vs)
	_draw_countdown(vs)
	_draw_toasts(vs)
	if game_t >= 0:
		_draw_game(vs)
	if flash_a > 0.0:
		draw_rect(Rect2(Vector2.ZERO, vs), Color(1, 1, 1, flash_a * 0.55))
	if battle.paused:
		_draw_pause(vs)


func _draw_cards(vs: Vector2) -> void:
	var n: int = battle.fighters.size()
	var pw := minf(232.0, (vs.x - 48) / n - 10)
	var total := n * pw + (n - 1) * 10
	var x0 := (vs.x - total) * 0.5
	for i in n:
		var f: Fighter = battle.fighters[i]
		var r := Rect2(x0 + i * (pw + 10), vs.y - 94, pw, 80)
		var out := f.stocks <= 0
		var a := 0.5 if out else 1.0
		var acc := Brand.accent(f.id)
		var slot := UiUtil.CPU_COLOR if f.is_cpu else UiUtil.P1_COLOR
		UiUtil.shadow(self, r, 18, 0.9 * a)
		UiUtil.rrect_grad(self, r, 18, Color(0.1, 0.13, 0.22, 0.88 * a), Color(0.04, 0.05, 0.1, 0.9 * a))
		UiUtil.rrect_stroke(self, r, 18, Color(1, 1, 1, 0.08), 1.0)
		draw_rect(Rect2(r.position.x + 18, r.position.y, r.size.x - 36, 2), Color(acc, 0.85 * a))
		# avatar with the fighter's live expression
		var bc := r.position + Vector2(40, 40)
		var cols: Array = Brand.card_colors(f.id)
		draw_circle(bc, 30, Color(cols[0], a))
		draw_arc(bc, 30, 0, TAU, 40, Color(acc, 0.85 * a), 2.5, true)
		var face := "dizzy" if out else f.face_now
		var mh := 44.0 if f.id != "claude" else 32.0
		Mascot.draw(self, f.id, bc + Vector2(0, mh * 0.5), mh, {"t": t + i, "face": face, "alpha": a,
			"sq": Vector2(1.0 + 0.02 * sin(t * 3.0 + i), 1.0 - 0.025 * sin(t * 3.0 + i))})
		UiUtil.chip(self, bc + Vector2(0, 31), "CPU" if f.is_cpu else "P1", Color(slot, a), 11)
		UiUtil.label(self, r.position + Vector2(80, 22), String(f.data.name), Color(1, 1, 1, 0.65 * a), 10)
		if out:
			UiUtil.text_l(self, r.position + Vector2(80, 62), "OUT", 40, Color(1, 1, 1, 0.4), -1, UiUtil.display())
		else:
			var sk: float = shake.get(f, 0.0)
			var off := Vector2(randf_range(-sk, sk), randf_range(-sk, sk)) * 0.45
			var pp: float = pop.get(f, 0.0)
			var size := int(48 * (1.0 + 0.3 * pp))
			var txt := str(int(f.percent))
			var pc := pct_color(f.percent)
			if f.is_dead():
				txt = "--"
				pc = Color(1, 1, 1, 0.45)
			var font := UiUtil.display()
			var base := r.position + Vector2(80, 66) + off
			draw_string(font, base + Vector2(0, 3), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0, 0, 0, 0.5))
			draw_string(font, base, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size, pc)
			var nw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
			draw_string(font, base + Vector2(nw + 3, 0), "%", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(pc, 0.8))
		# stock pips: tiny mascots
		var stocks := maxi(0, f.stocks)
		var px := r.end.x - 18
		if stocks > 4:
			UiUtil.text_r(self, Vector2(px, r.position.y + 24), "x%d" % stocks, 15, UiUtil.TEXT, UiUtil.display())
			px -= 26
			stocks = 1
		for s in stocks:
			var sc := Vector2(px - s * 19, r.position.y + 19)
			draw_circle(sc, 8.5, Color(cols[0], 0.95))
			Mascot.draw_fit(self, f.id, sc, Vector2(14, 14), {"face": "idle"})


func _draw_countdown(vs: Vector2) -> void:
	var c: int = battle.countdown
	var font := UiUtil.display()
	var center := vs * 0.5 + Vector2(0, -40)
	if c > 0:
		if c <= 180:
			var n := int(ceil(c / 60.0))
			var k := 1.0 - fmod(c, 60.0) / 60.0
			var sc := lerpf(1.7, 1.0, UiUtil.ease_out(k * 3.0))
			draw_arc(center, 90 + 120 * k, 0, TAU, 64, Color(1, 1, 1, 0.35 * (1.0 - k)), 4.0, true)
			UiUtil.text_c(self, center + Vector2(0, 6), str(n), int(170 * sc), Color(0, 0, 0, 0.35), 0, font)
			UiUtil.text_c(self, center, str(n), int(170 * sc), Color(1, 1, 1, 1.0 - k * k * 0.4), 0, font)
		var stage_name: String = Stage.PRESETS[battle.stage.id].name
		var tag := Rect2(24, 24, 300, 54)
		UiUtil.panel(self, tag, 16, 0.9)
		UiUtil.label(self, tag.position + Vector2(18, 20), "Stage", UiUtil.DIM, 10)
		UiUtil.text_l(self, tag.position + Vector2(18, 44), String(stage_name).to_upper(), 24, UiUtil.TEXT, -1, font)
	elif battle.frame < 320 and battle.frame > 0:
		var since: int = battle.frame - 200
		if since < 55:
			var k := clampf(since / 55.0, 0.0, 1.0)
			var sc := lerpf(1.6, 1.0, UiUtil.ease_out(k * 2.5))
			for j in 2:
				draw_arc(center, 60 + 400 * UiUtil.ease_out(k + j * 0.15), 0, TAU, 72, Color(UiUtil.GOLD, 0.5 * (1.0 - k)), 6.0 - j * 3.0, true)
			UiUtil.text_c(self, center + Vector2(0, 7), "GO!", int(180 * sc), Color(0, 0, 0, 0.35 * (1.0 - k * k)), 0, font)
			UiUtil.text_c(self, center, "GO!", int(180 * sc), Color(UiUtil.GOLD, 1.0 - k * k), 0, font)
		var a := clampf(1.0 - (since - 60) / 60.0, 0.0, 1.0)
		if a > 0:
			UiUtil.label_c(self, Vector2(vs.x * 0.5, 30), "Move WASD · Jump Space · Attack J · Special K · Shield L · Pause Esc", Color(1, 1, 1, 0.7 * a), 11)


func _draw_toasts(vs: Vector2) -> void:
	for i in banners.size():
		var b: Dictionary = banners[i]
		var ba := clampf(minf(b.t * 6.0, (2.4 - b.t) * 3.0), 0.0, 1.0)
		var y := 86.0 + i * 54
		var k := UiUtil.ease_back(b.t / 0.35)
		var w := 360.0
		var r := Rect2(vs.x * 0.5 - w * 0.5, y - 22 + (1.0 - k) * -20, w, 44)
		UiUtil.shadow(self, r, 22, 0.8 * ba)
		UiUtil.rrect(self, r, 22, Color(0.04, 0.05, 0.1, 0.9 * ba))
		UiUtil.rrect_stroke(self, r, 22, Color(b.col, 0.6 * ba), 1.5)
		if b.id != "":
			Mascot.draw_fit(self, b.id, r.position + Vector2(26, 22), Vector2(28, 28), {"face": "dizzy", "alpha": ba, "t": t})
		UiUtil.text_c(self, r.get_center() + Vector2(10, 1), b.text, 24, Color(1, 1, 1, ba), 0, UiUtil.display())


func _draw_game(vs: Vector2) -> void:
	var k := UiUtil.ease_out(game_t / 0.25)
	var font := UiUtil.display()
	var y := vs.y * 0.42
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.35 * k))
	draw_set_transform(Vector2((1.0 - k) * vs.x, 0), 0.0, Vector2.ONE)
	UiUtil.banner(self, y, 150, vs.x, t, Color("1a1030"), UiUtil.GOLD)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for j in 2:
		draw_arc(Vector2(vs.x * 0.5, y), 80 + 500 * UiUtil.ease_out(game_t * 1.4 - j * 0.12), 0, TAU, 72, Color(UiUtil.GOLD, maxf(0.0, 0.5 - game_t * 0.5)), 6.0, true)
	var sc := lerpf(2.6, 1.0, UiUtil.ease_out(game_t / 0.2))
	UiUtil.text_c(self, Vector2(vs.x * 0.5, y + 8), "GAME!", int(170 * sc), Color(0, 0, 0, 0.45), 0, font)
	UiUtil.text_c(self, Vector2(vs.x * 0.5, y), "GAME!", int(170 * sc), UiUtil.GOLD, 0, font)


func _draw_pause(vs: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.01, 0.01, 0.03, 0.7))
	var panel := Rect2(vs.x * 0.5 - 220, vs.y * 0.5 - 170, 440, 330)
	UiUtil.panel(self, panel, 24)
	UiUtil.text_c(self, Vector2(vs.x * 0.5, panel.position.y + 70), "PAUSED", 60, UiUtil.TEXT, 0, UiUtil.display())
	draw_rect(Rect2(vs.x * 0.5 - 30, panel.position.y + 104, 60, 3), UiUtil.RED)
	pause_rects.clear()
	var items := ["RESUME", "QUIT TO TITLE"]
	for i in 2:
		var rr := Rect2(vs.x * 0.5 - 160, panel.position.y + 140 + i * 72, 320, 56)
		pause_rects.append(rr)
		UiUtil.button(self, rr, items[i], pause_anim[i], 24, UiUtil.RED if i == 0 else Color("4c6fff"))
	UiUtil.label_c(self, Vector2(vs.x * 0.5, panel.end.y - 22), "F1 toggles hitbox view", UiUtil.DIM, 10)


## Bubbles at the screen edge for fighters outside the camera view.
func _draw_offscreen(vs: Vector2) -> void:
	var xf: Transform2D = battle.get_viewport().get_canvas_transform()
	for f: Fighter in battle.fighters:
		if f.is_dead():
			continue
		var sp: Vector2 = xf * f.center()
		if sp.x > -10 and sp.x < vs.x + 10 and sp.y > -10 and sp.y < vs.y + 10:
			continue
		var margin := 46.0
		var cp := Vector2(clampf(sp.x, margin, vs.x - margin), clampf(sp.y, margin, vs.y - 136))
		var dir := (sp - cp).normalized()
		var acc := Brand.accent(f.id)
		draw_colored_polygon(PackedVector2Array([cp + dir * 50, cp + dir * 34 + dir.orthogonal() * 11, cp + dir * 34 - dir.orthogonal() * 11]), acc)
		draw_circle(cp + Vector2(0, 4), 36, Color(0, 0, 0, 0.45))
		draw_circle(cp, 36, Color(0.05, 0.06, 0.12, 0.94))
		draw_arc(cp, 36, 0, TAU, 40, acc, 2.5, true)
		Mascot.draw_fit(self, f.id, cp, Vector2(48, 44), {"face": f.face_now, "t": t})
		UiUtil.text_c(self, cp + Vector2(0, 50), "%d%%" % int(f.percent), 18, pct_color(f.percent), 0, UiUtil.display())
