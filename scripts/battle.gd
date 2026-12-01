extends Node2D
## Match manager: builds the stage and fighters, runs the fixed 60 Hz simulation,
## resolves hits, moves the camera and decides the winner.

const DT := 1.0 / 60.0

var stage: Stage
var fx: Fx
var cam: Camera2D
var hud: Hud
var backdrop: Backdrop
var fighters: Array[Fighter] = []
var projectiles: Array[Projectile] = []
var proj_layer: Node2D
var human: Fighter
var frame := 0
var countdown := 200
var ended := false
var end_t := 0
var paused := false
var pause_sel := 0
var elim_order: Array[Fighter] = []
var driver: RefCounted = null  # test-only input driver
var end_phase := ""          # "" while playing, then "slowmo" (final KO) -> "game" (GAME! banner)
var slowmo_until := 0
var slowmo_frame := 0
var final_ko_pos := Vector2.ZERO
var has_final_ko := false
var punch := 0.0             # camera zoom punch on heavy hits
# camera (ART_DIRECTION.md section 10): fighter-framing fit, critically damped follow,
# trauma shake with a slight roll, KO zoom punch
var cam_vel := Vector2.ZERO
var cam_z := 1.0
var zoom_v := 0.0
var trauma := 0.0
var shake_t := 0.0
var ko_punch := 0.0
var ko_focus := Vector2.ZERO
var noise := FastNoiseLite.new()
var art: StageArt


func _ready() -> void:
	_track("match_start")
	var bg_layer := CanvasLayer.new()
	bg_layer.layer = -5
	add_child(bg_layer)
	backdrop = Backdrop.new()
	stage = Stage.new(Game.stage_id)
	backdrop.theme_id = stage.id
	backdrop.show_monitor = false
	backdrop.calm = true
	bg_layer.add_child(backdrop)
	add_child(stage)
	art = StageArt.new()
	art.setup(stage.id, self)
	add_child(art)
	if art.replaces_backdrop:
		backdrop.visible = false
		stage.art_drawn = true
	proj_layer = Node2D.new()
	proj_layer.z_index = 300
	var fighter_layer := Node2D.new()
	fx = Fx.new()
	fx.battle = self
	fx.z_index = 400
	add_child(proj_layer)
	add_child(fighter_layer)
	add_child(fx)

	var ids: Array = [Game.player_fighter]
	for fid in FighterData.ORDER:
		if fid != Game.player_fighter:
			ids.append(fid)
	var spawn_order := [0, 1, 2, 3, 4]
	for i in ids.size():
		var f := Fighter.new()
		var cpu := i != 0 or (Game.autotest and not Game.idle_player) or Game.demo
		f.setup(ids[i], i, cpu, self, Game.stocks)
		f.position = stage.spawns[spawn_order[i]]
		f.facing = 1 if f.position.x < 0 else -1
		f.grounded = true
		f.plat = stage.main
		f.plat_soft = false
		for r in stage.softs:
			if is_equal_approx(r.position.y, f.position.y) and f.position.x >= r.position.x and f.position.x <= r.end.x:
				f.plat = r
				f.plat_soft = true
		f.state = Fighter.S.GROUND
		fighter_layer.add_child(f)
		fighters.append(f)
		if f.puppet:
			f.puppet.set_rim(stage.rim_color, stage.rim_dir, 0.85)
	human = fighters[0]
	if not Game.autotest and not Game.no_puppets and DisplayServer.get_name() != "headless":
		PuppetPortraits.warm(ids)

	cam = Camera2D.new()
	cam.position = Vector2(0, -150)
	cam_z = 0.9
	cam.zoom = Vector2(cam_z, cam_z)
	cam.ignore_rotation = false
	add_child(cam)
	cam.make_current()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.25

	var ui := CanvasLayer.new()
	ui.layer = 5
	add_child(ui)
	hud = Hud.new()
	hud.battle = self
	ui.add_child(hud)
	if Game.autotest:
		countdown = 0
		Engine.max_fps = 0
	if Game.input_test:
		countdown = 0
		driver = load("res://tools/input_driver.gd").new()


## Adds camera trauma (amount in the old 0-28 "pixels" scale; shake grows with trauma squared).
# Anonymous site analytics (web build only): tells the page shell a match started/ended.
func _track(event: String) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.ssbTrack && window.ssbTrack('%s')" % event, true)


func add_shake(amount: float) -> void:
	trauma = minf(1.0, trauma + amount / 30.0)


func spawn_projectile(f: Fighter, pd: Dictionary) -> void:
	var p := Projectile.new()
	p.setup(f, pd, self)
	proj_layer.add_child(p)
	projectiles.append(p)


func clear_projectiles(f: Fighter, style: String) -> void:
	for p in projectiles:
		if p.owner_f == f and p.pd.get("style", "") == style:
			p.dead = true


func on_ko(f: Fighter) -> void:
	if Game.autotest:
		print("  KO f=%d %s at %d%% pos=(%d,%d) by %s" % [frame, f.data.name, f.percent, f.position.x, f.position.y,
			f.last_hit_by.data.name if f.last_hit_by else "self"])
	var p := f.position
	var b := stage.blast
	p.x = clampf(p.x, b.position.x + 20, b.end.x - 20)
	p.y = clampf(p.y, b.position.y + 20, b.end.y - 20)
	# pull the blast origin toward what the camera can see
	var view := _view_rect().grow(-30)
	p.x = clampf(p.x, view.position.x, view.end.x)
	p.y = clampf(p.y, view.position.y, view.end.y)
	fx.ko_blast(p, f.port_color().lightened(0.15))
	# KOs off the top smash into the "camera" (screen-KO sting); not the match-deciding one,
	# which gets the slow-motion zoom instead
	if f.position.y < b.position.y + 60.0 and f.stocks > 0 and not Game.autotest:
		hud.screen_ko(f)
	add_shake(26)
	ko_punch = 1.0
	ko_focus = p
	if art:
		art.on_ko(p)
	hud.flash(0.35)
	Game.play("ko", 1.0, 0.0)
	# the KO that decides the match gets a slow-motion zoom before GAME!
	var alive := fighters.filter(func(x: Fighter) -> bool: return x.stocks > 0).size()
	if not Game.autotest and not has_final_ko and (alive <= 1 or (f == human and f.stocks <= 0 and not Game.demo)):
		has_final_ko = true
		final_ko_pos = p.lerp(stage.main.get_center() + Vector2(0, -120), 0.45)
		slowmo_until = Time.get_ticks_msec() + 1100
		slowmo_frame = frame + 14  # demo/Movie Maker: wall-clock time is meaningless offline
		Engine.time_scale = 0.2
		hud.flash(0.8)
	if f.stocks <= 0:
		elim_order.append(f)
		hud.announce("%s ELIMINATED" % String(f.data.name).to_upper(), FighterArt.ui_color(f.id), f.id)
	hud.on_ko(f)


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _view_rect() -> Rect2:
	var vs := get_viewport_rect().size / cam.zoom
	return Rect2(cam.position - vs * 0.5, vs)


# ================================================================ loop
func _physics_process(_delta: float) -> void:
	if paused:
		_pause_input()
		return
	if Input.is_action_just_pressed("p_pause") and not ended and not Game.autotest:
		paused = true
		pause_sel = 0
		Game.play("select")
		return
	frame += 1
	if countdown > 0:
		countdown -= 1
		if countdown in [180, 120, 60]:
			Game.play("count")
		elif countdown == 0:
			Game.play("go")
		for f in fighters:
			f.animate()
		_update_camera()
		fx.tick(DT)
		return
	if end_phase == "game":
		for f in fighters:
			f.animate()
		fx.tick(DT)
		_update_camera()
		_check_end()
		return
	if driver != null:
		driver.step(self)
		if driver.t > 480:
			get_tree().quit()
	for f in fighters:
		if driver != null and f.is_cpu:
			f.input = Fighter.EMPTY_INPUT.duplicate()
			continue
		f.input = f.brain.think(self) if f.is_cpu else (Fighter.EMPTY_INPUT.duplicate() if Game.idle_player else _human_input())
	for f in fighters:
		f.tick()
	for p in projectiles:
		p.tick(DT)
	if driver != null:
		driver.log_state(self)
	_resolve_hits()
	_resolve_projectiles()
	_push_apart()
	for f in fighters:
		f.animate()
	for i in range(projectiles.size() - 1, -1, -1):
		if projectiles[i].dead:
			projectiles[i].queue_free()
			projectiles.remove_at(i)
	fx.tick(DT)
	_update_camera()
	_check_end()


func _human_input() -> Dictionary:
	return {
		"x": Input.get_axis("p_left", "p_right"),
		"y": Input.get_axis("p_up", "p_down"),
		"jump": Input.is_action_pressed("p_jump"),
		"jump_p": Input.is_action_just_pressed("p_jump"),
		"atk_p": Input.is_action_just_pressed("p_attack"),
		"spc_p": Input.is_action_just_pressed("p_special"),
		"spc": Input.is_action_pressed("p_special"),
		"shd": Input.is_action_pressed("p_shield"),
		"shd_p": Input.is_action_just_pressed("p_shield"),
		"down_p": Input.is_action_just_pressed("p_down"),
	}


static func circle_rect(c: Vector2, r: float, rect: Rect2) -> bool:
	var q := Vector2(clampf(c.x, rect.position.x, rect.end.x), clampf(c.y, rect.position.y, rect.end.y))
	return c.distance_squared_to(q) <= r * r


func _resolve_hits() -> void:
	for a in fighters:
		var wins := a.active_windows()
		if wins.is_empty() or a.hitlag > 0:
			continue
		for wi in wins:
			if a.state != Fighter.S.ATTACK:
				break
			for h in a.move.win[wi].hits:
				if a.state != Fighter.S.ATTACK:
					break
				var c := a.position + Vector2(h.p.x * a.facing, h.p.y)
				for v in fighters:
					if v == a or v.is_dead() or a.hit_sets[wi].has(v):
						continue
					if not circle_rect(c, h.r, v.hurtbox()):
						continue
					var res := _apply_hit(a, v, h, a.facing, c, true)
					if res != "miss":
						a.hit_sets[wi][v] = true
					if a.state != Fighter.S.ATTACK:
						break


func _apply_hit(a: Fighter, v: Fighter, h: Dictionary, dir_sign: int, c: Vector2, melee: bool) -> String:
	var res := v.receive_hit(a, h, dir_sign)
	match res:
		"hit":
			a.dealt += h.d
			if melee:
				a.hitlag = v.hitlag
				a.landed_flash = 2
			var kb := Fighter.knockback(h, v.percent, v.data.weight)
			var hold: Array = [a, v] if melee else [v]
			fx.hit_spark(c.lerp(v.center(), 0.5), a.vfx_color(), kb, hold, v.kb_vel)
			add_shake(clampf(kb * 0.07, 2.5, 15.0))
			if kb > 90.0:
				punch = maxf(punch, minf(0.1, kb / 1800.0))
				Game.play("hit_heavy", 1.0, -2.0)
			else:
				Game.play("hit_light", 1.0, -4.0)
			if kb > 120.0:
				hud.flash(0.08 + minf(0.14, (kb - 120.0) / 600.0))
			if kb > 160.0:
				fx.ring(v.center(), Color(1, 1, 1, 0.9), 20, 170, 0.3, 6.0)
			if kb >= 160.0:
				# KO-strength hit: inverted impact frame (dark veil, paper victim, ink attacker)
				fx.impact_frame(4)
				v.impact_frames = 4
				v.impact_role = "paper"
				if melee:
					a.impact_frames = 4
					a.impact_role = "ink"
		"shield":
			if melee:
				a.hitlag = v.hitlag
				a.vel.x -= dir_sign * 140.0
			fx.burst(c, Color(0.7, 0.9, 1.0), 6, 200, 4, 0.2)
			Game.play("shield", 1.0, -6.0)
		"counter":
			_counter(v, a, h)
	return res


func _counter(defender: Fighter, attacker: Fighter, h: Dictionary) -> void:
	defender.on_counter_success()
	defender.facing = 1 if attacker.position.x >= defender.position.x else -1
	var ch := {"p": Vector2.ZERO, "r": 0.0, "d": maxf(h.d * 1.3, 8.0), "a": 40.0, "b": 55.0, "g": 82.0}
	var res := attacker.receive_hit(defender, ch, defender.facing)
	if res == "hit":
		defender.dealt += ch.d
	defender.hitlag = 14
	fx.text(defender.center() + Vector2(0, -70), "REFUSED!", Color(1, 0.85, 0.75))
	fx.hit_spark(attacker.center(), defender.vfx_color(), 150, [defender, attacker])
	add_shake(12)
	Game.play("counter")


func _resolve_projectiles() -> void:
	for p in projectiles:
		if not p.can_hit():
			continue
		for v in fighters:
			if v == p.owner_f or v.is_dead() or p.hit_set.has(v) or v.is_invuln():
				continue
			if not circle_rect(p.position, p.r, v.hurtbox()):
				continue
			if v.counter_active() and not p.is_wall() and not p.pd.has("fuse"):
				v.on_counter_success()
				p.reflect(v)
				fx.text(v.center() + Vector2(0, -70), "REFLECTED!", Color(1, 0.85, 0.75))
				Game.play("counter")
				break
			p.hit_set[v] = true
			var res := _apply_hit(p.owner_f, v, p.hit_dict(), p.hit_dir(v), p.position, false)
			if res != "miss" and not p.pd.get("pierce", false) and not p.pd.has("fuse"):
				p.dead = true
				break
	# Writer's Block (wall) projectiles eat enemy projectiles
	for wl in projectiles:
		if not wl.is_wall() or wl.dead:
			continue
		for o in projectiles:
			if o == wl or o.dead or o.is_wall() or o.owner_f == wl.owner_f:
				continue
			if o.position.distance_to(wl.position) < wl.r + o.r:
				o.dead = true
				fx.burst(o.position, Color(0.0, 0.51, 0.984), 8, 200, 4, 0.3)


func _push_apart() -> void:
	for i in fighters.size():
		var a := fighters[i]
		if not a.grounded or a.is_dead():
			continue
		for j in range(i + 1, fighters.size()):
			var b := fighters[j]
			if not b.grounded or b.is_dead() or absf(a.position.y - b.position.y) > 4:
				continue
			var dx := b.position.x - a.position.x
			# keep grounded fighters' marks from stacking on top of each other
			var minimal := (a.mark_size.x + b.mark_size.x) * 0.36
			if absf(dx) < minimal:
				var s := 1.0 if dx >= 0 else -1.0
				var push := (minimal - absf(dx)) * 0.22
				a.position.x -= s * push
				b.position.x += s * push


func _update_camera() -> void:
	var vs := get_viewport_rect().size
	var rect := Rect2()
	var have := false
	for f in fighters:
		if f.is_dead():
			continue
		var p := f.position
		p.x = clampf(p.x, stage.blast.position.x + 380, stage.blast.end.x - 380)
		p.y = clampf(p.y, stage.blast.position.y + 380, stage.blast.end.y - 260)
		var r := Rect2(p + Vector2(-165, -225), Vector2(330, 320))
		rect = r if not have else rect.merge(r)
		have = true
	if not have:
		rect = Rect2(stage.main.get_center() + Vector2(-520, -420), Vector2(1040, 540))
	# the stage floor stays in shot so the play plane always reads
	rect = rect.expand(Vector2(rect.get_center().x, stage.main.position.y + 66.0))
	var hud_h := 112.0
	var z := minf(vs.x / rect.size.x, (vs.y - hud_h) / rect.size.y)
	z = clampf(z, 0.5, 1.5)
	var c := rect.get_center() + Vector2(0, hud_h * 0.5 / z)
	# when everyone fits with room to spare, sit the play plane low (just above the HUD) and give
	# the spare room to the sky, like Smash, instead of centring and showing the stage's underside
	var c_low := rect.end.y - (vs.y - hud_h - 14.0 - vs.y * 0.5) / z
	if c_low < c.y:
		c.y = lerpf(c.y, c_low, 0.65)
	var w := 5.0
	if end_phase == "slowmo" or (has_final_ko and end_phase == ""):
		c = final_ko_pos
		z = 1.3
		w = 7.0
	if ko_punch > 0.0:
		c = c.lerp(ko_focus, 0.2 * ko_punch)
		z *= 1.0 + 0.09 * ko_punch
		ko_punch = maxf(0.0, ko_punch - DT / 0.4)
	z *= 1.0 + punch
	punch = maxf(0.0, punch - 0.008)
	# critically damped spring: big moves settle instead of lerping
	cam_vel += ((c - cam.position) * w * w - cam_vel * 2.0 * w) * DT
	cam.position += cam_vel * DT
	var wz := 3.6
	zoom_v += ((z - cam_z) * wz * wz - zoom_v * 2.0 * wz) * DT
	cam_z = clampf(cam_z + zoom_v * DT, 0.4, 1.6)
	cam.zoom = Vector2(cam_z, cam_z)
	trauma = maxf(0.0, trauma - 1.5 * DT)
	shake_t += DT
	var s := trauma * trauma
	cam.offset = Vector2(noise.get_noise_2d(shake_t * 60.0, 0.0), noise.get_noise_2d(0.0, shake_t * 60.0)) * 32.0 * s / cam_z
	cam.rotation = noise.get_noise_2d(shake_t * 40.0, 77.0) * deg_to_rad(1.5) * s
	backdrop.focus = cam.position
	backdrop.zoom = cam.zoom.x


func _check_end() -> void:
	if ended:
		if end_phase == "slowmo":
			if (Game.demo and frame >= slowmo_frame) or (not Game.demo and Time.get_ticks_msec() >= slowmo_until):
				_show_game()
			return
		end_t += 1
		if end_t == 170:
			if Game.autotest:
				_print_autotest()
				get_tree().quit()
				return
			Game.goto("res://scenes/results.tscn")
		return
	var alive := fighters.filter(func(f: Fighter) -> bool: return f.stocks > 0)
	var player_out := human.stocks <= 0 and (not Game.autotest or Game.idle_player) and not Game.demo
	var timeout := Game.autotest and frame > 60 * 60 * 6
	if alive.size() <= 1 or player_out or timeout:
		ended = true
		_build_result()
		if has_final_ko:
			end_phase = "slowmo"
		else:
			_show_game()


func _show_game() -> void:
	_track("match_end")
	end_phase = "game"
	end_t = 0
	Engine.time_scale = 1.0
	Game.play("go", 0.7)
	Game.play("boom", 0.8, -4.0)
	add_shake(14)
	hud.show_game()


func _build_result() -> void:
	var alive := fighters.filter(func(f: Fighter) -> bool: return f.stocks > 0)
	alive.sort_custom(func(a: Fighter, b: Fighter) -> bool:
		return a.stocks > b.stocks or (a.stocks == b.stocks and a.percent < b.percent))
	var ranking: Array = []
	for f in alive:
		ranking.append(f)
	for i in range(elim_order.size() - 1, -1, -1):
		ranking.append(elim_order[i])
	var rows: Array = []
	var place := 0
	for f: Fighter in ranking:
		place += 1
		rows.append({"id": f.id, "name": f.data.name, "cpu": f.is_cpu, "place": place, "kos": f.kos, "falls": f.falls,
			"dealt": int(f.dealt), "stocks": maxi(0, f.stocks)})
	var player_place := 0
	for r in rows:
		if not r.cpu:
			player_place = r.place
	Game.last_result = {"rows": rows, "winner": rows[0].id, "player_place": player_place, "frames": frame}


func _print_autotest() -> void:
	print("AUTOTEST frames=%d (%.1fs)" % [frame, frame / 60.0])
	for r in Game.last_result.rows:
		print("  #%d %-9s KOs=%d falls=%d dealt=%d stocks=%d" % [r.place, r.name, r.kos, r.falls, r.dealt, r.stocks])


func _pause_input() -> void:
	var d := Game.menu_dir("p_up", "p_down")
	if d != 0:
		pause_sel = (pause_sel + d + 2) % 2
		Game.play("select")
	if Input.is_action_just_pressed("p_pause"):
		paused = false
	elif Input.is_action_just_pressed("m_accept"):
		Game.play("confirm")
		if pause_sel == 0:
			paused = false
		else:
			Game.goto("res://scenes/title.tscn")


func pause_click(i: int) -> void:
	pause_sel = i
	if i == 0:
		paused = false
	else:
		Game.goto("res://scenes/title.tscn")
