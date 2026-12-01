class_name Projectile
extends Node2D
## A thrown/fired object. Behaviour comes from the move's `proj` dictionary:
## grav, wave, grow, boomerang, fuse/boom_r (delayed explosion), wall (blocks projectiles), land (stops on ground), pierce.

var owner_f: Fighter
var battle: Node
var pd: Dictionary
var vel := Vector2.ZERO
var base := Vector2.ZERO
var age := 0.0
var life := 1.0
var r := 16.0
var hit_set := {}
var dead := false
var landed := false
var exploded := false
var returning := false
var color := Color.WHITE
var dir_sign := 1


func setup(f: Fighter, data: Dictionary, b: Node) -> void:
	owner_f = f
	battle = b
	pd = data
	dir_sign = f.facing
	var off: Vector2 = pd.get("off", Vector2(30, -35))
	base = f.position + Vector2(off.x * dir_sign, off.y)
	position = base
	var v: Vector2 = pd.v
	vel = Vector2(v.x * dir_sign, v.y)
	life = pd.life
	r = pd.r
	color = FighterArt.ui_color(f.id)


func is_wall() -> bool:
	return pd.get("wall", false)


func can_hit() -> bool:
	if dead or landed:
		return false
	if pd.has("fuse"):
		return exploded
	return true


func hit_dict() -> Dictionary:
	return {"p": Vector2.ZERO, "r": r, "d": pd.d, "a": pd.a, "b": pd.b, "g": pd.g}


func hit_dir(target: Fighter) -> int:
	if absf(vel.x) > 20 and not exploded:
		return 1 if vel.x > 0 else -1
	return 1 if target.position.x >= position.x else -1


func reflect(new_owner: Fighter) -> void:
	owner_f = new_owner
	color = FighterArt.ui_color(new_owner.id)
	vel.x = -vel.x * 1.2
	vel.y = -absf(vel.y) * 0.5
	dir_sign = -dir_sign
	returning = false
	pd = pd.duplicate()
	pd.d = pd.d * 1.25
	pd.erase("boomerang")
	hit_set.clear()
	age = 0.0


func tick(dt: float) -> void:
	age += dt
	if age >= life:
		dead = true
		if exploded:
			return
		battle.fx.burst(position, color, 5, 120, 4, 0.25)
		return
	if pd.has("fuse") and not exploded and age >= pd.fuse:
		exploded = true
		r = pd.boom_r
		battle.fx.ring(position, color.lightened(0.4), 10, pd.boom_r * 1.3, 0.3)
		battle.fx.burst(position, Color(1, 1, 1), 16, 420, 6, 0.4)
		battle.add_shake(7)
		Game.play("boom", 1.2, -3.0)
	if pd.has("grow"):
		r = pd.r + pd.grow * age / life
	if pd.get("boomerang", false):
		if age > life * 0.38:
			returning = true
		if returning:
			var to := owner_f.center() - position
			vel = vel.move_toward(to.normalized() * 950.0, 3000.0 * dt)
			if to.length() < 40.0 and age > life * 0.5:
				dead = true
				return
	if landed:
		return
	vel.y += pd.get("grav", 0.0) * dt
	base += vel * dt
	position = base
	if pd.has("wave"):
		position.y += sin(age * TAU * 1.6) * pd.wave
	if vel != Vector2.ZERO and not returning:
		for sr in battle.stage.solids:
			if sr.has_point(position + Vector2(0, r * 0.5)):
				if pd.get("land", false):
					landed = true
					position.y = sr.position.y - r * 0.6
					battle.fx.dust(position + Vector2(0, r * 0.6), 10)
					battle.add_shake(4)
					Game.play("land", 0.6)
					life = age + 0.6
				else:
					dead = true
					battle.fx.burst(position, color, 6, 160, 4, 0.25)
				return


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var a := 1.0
	if age > life - 0.2:
		a = clampf((life - age) / 0.2, 0.0, 1.0)
	var c := color
	c.a = a
	var t := age
	match pd.get("style", ""):
		"thought":
			draw_circle(Vector2.ZERO, r, Color(0.98, 0.976, 0.96, 0.92 * a))
			draw_circle(Vector2(-r * 0.3, -r * 0.3), r * 0.35, Color(1, 1, 1, 0.8 * a))
			for i in 6:
				var ang := t * 6.0 + i * TAU / 6
				draw_line(Vector2(cos(ang), sin(ang)) * r * 0.5, Vector2(cos(ang), sin(ang)) * r * 1.15, Color(0.851, 0.467, 0.341, a), 3)
			draw_circle(Vector2(-dir_sign * r * 1.3, r * 0.4), r * 0.22, Color(1, 0.93, 0.85, 0.7 * a))
			draw_circle(Vector2(-dir_sign * r * 1.75, r * 0.7), r * 0.13, Color(1, 0.93, 0.85, 0.5 * a))
		"artifact":
			draw_set_transform(Vector2.ZERO, sin(t * 10.0) * 0.15, Vector2.ONE)
			draw_rect(Rect2(-20, -26, 40, 52), Color(0.98, 0.95, 0.9, a))
			draw_rect(Rect2(-20, -26, 40, 8), Color(0.85, 0.47, 0.34, a))
			for k in 4:
				draw_line(Vector2(-13, -10 + k * 9), Vector2(13 - (k % 2) * 9, -10 + k * 9), Color(0.25, 0.25, 0.3, a), 2)
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		"wave":
			for k in 3:
				var rr := r * (0.5 + k * 0.28)
				draw_arc(Vector2.ZERO, rr, -0.9 + (PI if dir_sign < 0 else 0.0), 0.9 + (PI if dir_sign < 0 else 0.0), 16, Color(1, 1, 1, (0.95 - k * 0.25) * a), 4, true)
		"canvas":
			draw_set_transform(Vector2.ZERO, t * 5.0 * dir_sign, Vector2.ONE)
			draw_rect(Rect2(-26, -22, 52, 44), Color(0.55, 0.38, 0.2, a))
			draw_rect(Rect2(-21, -17, 42, 34), Color(0.95, 0.95, 1, a))
			draw_circle(Vector2(-8, -4), 6, Color(1, 0.8, 0.2, a))
			draw_colored_polygon(PackedVector2Array([Vector2(-21, 17), Vector2(-4, 0), Vector2(8, 10), Vector2(14, 4), Vector2(21, 17)]), Color(0.3, 0.6, 0.4, a))
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		"research":
			if exploded:
				var k := clampf((age - pd.fuse) / (life - pd.fuse), 0.0, 1.0)
				draw_circle(Vector2.ZERO, r * (0.7 + 0.3 * k), Color(0.7, 0.8, 1.0, 0.55 * (1.0 - k)))
				draw_arc(Vector2.ZERO, r, 0, TAU, 32, Color(1, 1, 1, 1.0 - k), 4)
			else:
				var pulse := 0.5 + 0.5 * sin(t * (8.0 + t * 20.0))
				draw_circle(Vector2.ZERO, r, Color(0.08, 0.08, 0.1, a))
				draw_arc(Vector2.ZERO, r + 3, -PI / 2, -PI / 2 + TAU * clampf(age / pd.fuse, 0, 1), 24, Color(1, 1, 1, a), 3)
				draw_circle(Vector2.ZERO, r * 0.35, Color(0.6 + 0.4 * pulse, 0.6 + 0.4 * pulse, 0.6 + 0.4 * pulse, a))
		"fire":
			var k := age / life
			draw_circle(Vector2.ZERO, r * (0.6 + k * 0.6), Color(1.0, 0.45 + 0.4 * (1 - k), 0.1, (1.0 - k) * 0.85))
			draw_circle(Vector2.ZERO, r * 0.4 * (1 - k), Color(1, 1, 0.7, (1.0 - k)))
		"brackets":
			draw_set_transform(Vector2.ZERO, t * 14.0, Vector2.ONE)
			var font := ThemeDB.fallback_font
			draw_circle(Vector2.ZERO, r, Color(0, 0, 0, 0.75 * a))
			draw_arc(Vector2.ZERO, r, 0, TAU, 24, Color(1, 1, 1, a), 2.0, true)
			draw_string(font, Vector2(-17, 9), "{ }", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1, 1, 1, a))
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		"weight":
			var pts := PackedVector2Array([Vector2(-20, -24), Vector2(20, -24), Vector2(32, 22), Vector2(-32, 22)])
			draw_colored_polygon(pts, Color(0.25, 0.25, 0.3, a))
			draw_rect(Rect2(-10, -34, 20, 10), Color(0.25, 0.25, 0.3, a), false, 4)
			var font2 := ThemeDB.fallback_font
			draw_string(font2, Vector2(-30, 10), "1T", HORIZONTAL_ALIGNMENT_CENTER, 60, 20, Color(1, 1, 1, a))
		"note":
			draw_circle(Vector2.ZERO, r * 0.7, Color(0.0, 0.51, 0.984, a))
			draw_line(Vector2(r * 0.6, 0), Vector2(r * 0.6, -r * 1.8), Color(0.0, 0.51, 0.984, a), 3)
			draw_line(Vector2(r * 0.6, -r * 1.8), Vector2(r * 1.3, -r * 1.3), Color(0.0, 0.392, 0.878, a), 3)
			draw_circle(Vector2.ZERO, r * 1.1, Color(0.0, 0.51, 0.984, 0.18 * a))
		"block":
			UiUtil.vgradient(self, Rect2(-r, -r, r * 2, r * 2), Color(0.0, 0.51, 0.984, 0.9 * a), Color(0.0, 0.251, 0.863, 0.9 * a))
			draw_rect(Rect2(-r + 6, -r + 6, r * 2 - 12, r * 2 - 12), Color(1, 1, 1, 0.9 * a), false, 2)
			var font3 := ThemeDB.fallback_font
			draw_string(font3, Vector2(-r, 6), "BLOCK", HORIZONTAL_ALIGNMENT_CENTER, r * 2, 14, Color(1, 1, 1, a))
		_:
			draw_circle(Vector2.ZERO, r, c)
	if Game.show_hitboxes and can_hit():
		draw_circle(Vector2.ZERO, r, Color(1, 0, 0, 0.35))
