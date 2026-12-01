class_name Fx
extends Node2D
## World-space effects (ART_DIRECTION.md section 9).
## Particles are pooled one-shot CPUParticles2D emitters (web-safe, restarted instead of created per
## hit); the hit spark is a baked 6-frame AnimatedSprite2D tinted in the attacker's colour that holds
## its impact frame during hit-stop; launched fighters leave a smoke stream and, when flying fast,
## a port-coloured ribbon (Line2D). Rings, speed lines, floating text and KO blast lines are drawn.

const FX_DIR := "res://assets/fx/"

static var _frames: SpriteFrames
static var _tint: Shader

var battle: Node
var puffs: Array = []
var rings: Array = []
var texts: Array = []
var blasts: Array = []
var ghosts: Array = []
var lines: Array = []
var sparks: Array = []          # active hit sparks {s, t, hold}
var spark_pool: Array[AnimatedSprite2D] = []
var spark_i := 0
var pools: Dictionary = {}      # name -> {list, i}
var trails: Dictionary = {}     # Fighter -> {line, smoke}
var veil: Polygon2D
var veil_t := 0
var tex: Dictionary = {}


static func frames() -> SpriteFrames:
	if _frames == null:
		_frames = SpriteFrames.new()
		_frames.remove_animation("default")
		var anims := {"spark": ["spark_%d", 6], "arc": ["smear_arc_%d", 4], "thrust": ["smear_thrust_%d", 4], "spin": ["smear_spin_%d", 4],
			"sweat": ["mark_sweat", 1], "anger": ["mark_anger_%d", 2], "exclaim": ["mark_exclaim_%d", 2], "sparkle": ["mark_sparkle_%d", 3],
			"dizzy": ["mark_dizzy_%d", 4]}
		for a: String in anims:
			_frames.add_animation(a)
			_frames.set_animation_loop(a, false)
			var pat: String = anims[a][0]
			for i in int(anims[a][1]):
				var path := FX_DIR + (pat % i if pat.contains("%") else pat) + ".png"
				_frames.add_frame(a, load(path))
	return _frames


static func tint_material(col: Color) -> ShaderMaterial:
	if _tint == null:
		_tint = load("res://assets/shaders/fx_tint.gdshader")
	var m := ShaderMaterial.new()
	m.shader = _tint
	m.set_shader_parameter("tint", col)
	return m


func _ready() -> void:
	for n: String in ["puff", "shard", "twinkle", "streak"]:
		tex[n] = load(FX_DIR + n + ".png")
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_make_pool("shard", 8, func() -> CPUParticles2D: return _shard_emitter(12, 0.42))
	_make_pool("shard_big", 4, func() -> CPUParticles2D: return _shard_emitter(26, 0.6))
	_make_pool("glint", 8, func() -> CPUParticles2D:
		var e := _emitter(tex.twinkle, 8, 0.28)
		e.material = add
		e.initial_velocity_min = 260.0
		e.initial_velocity_max = 640.0
		e.damping_min = 900.0
		e.damping_max = 1300.0
		e.scale_amount_min = 0.22
		e.scale_amount_max = 0.42
		return e)
	_make_pool("dust", 10, func() -> CPUParticles2D:
		var e := _emitter(tex.puff, 9, 0.55)
		e.direction = Vector2.UP
		e.spread = 80.0
		e.gravity = Vector2(0, -30)
		e.initial_velocity_min = 50.0
		e.initial_velocity_max = 230.0
		e.damping_min = 260.0
		e.damping_max = 420.0
		e.scale_amount_min = 0.28
		e.scale_amount_max = 0.6
		e.scale_amount_curve = _curve(0.45, 1.0)
		e.color_ramp = _fade(0.6)
		return e)
	_make_pool("ko", 3, func() -> CPUParticles2D:
		var e := _shard_emitter(44, 1.0)
		e.initial_velocity_min = 420.0
		e.initial_velocity_max = 1250.0
		e.damping_min = 500.0
		e.damping_max = 800.0
		e.scale_amount_min = 0.55
		e.scale_amount_max = 1.2
		return e)
	_make_pool("ko_glint", 3, func() -> CPUParticles2D:
		var e := _emitter(tex.twinkle, 18, 0.95)
		e.material = add
		e.initial_velocity_min = 200.0
		e.initial_velocity_max = 900.0
		e.damping_min = 400.0
		e.damping_max = 700.0
		e.scale_amount_min = 0.4
		e.scale_amount_max = 0.9
		return e)
	var sf := frames()
	for i in 10:
		var s := AnimatedSprite2D.new()
		s.sprite_frames = sf
		s.animation = "spark"
		s.visible = false
		s.material = tint_material(Color.WHITE)
		add_child(s)
		spark_pool.append(s)
	veil = Polygon2D.new()
	veil.polygon = PuppetGeo.rect(Rect2(-6000, -6000, 12000, 12000))
	veil.color = Color(0.03, 0.02, 0.06, 0.86)
	veil.visible = false
	veil.z_as_relative = false
	veil.z_index = 15
	add_child(veil)


# ================================================================ pools
func _curve(a: float, b: float) -> Curve:
	var c := Curve.new()
	c.add_point(Vector2(0, a))
	c.add_point(Vector2(1, b))
	return c


func _fade(a0: float) -> Gradient:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, a0))
	g.set_color(1, Color(1, 1, 1, 0))
	return g


func _emitter(t: Texture2D, amount: int, life: float) -> CPUParticles2D:
	var e := CPUParticles2D.new()
	e.emitting = false
	e.one_shot = true
	e.explosiveness = 1.0
	e.amount = amount
	e.lifetime = life
	e.texture = t
	e.local_coords = false
	e.gravity = Vector2.ZERO
	e.direction = Vector2.RIGHT
	e.spread = 180.0
	e.scale_amount_curve = _curve(1.0, 0.0)
	e.color_ramp = _fade(1.0)
	return e


func _shard_emitter(amount: int, life: float) -> CPUParticles2D:
	var e := _emitter(tex.shard, amount, life)
	e.initial_velocity_min = 240.0
	e.initial_velocity_max = 620.0
	e.damping_min = 700.0
	e.damping_max = 1100.0
	e.angle_min = 0.0
	e.angle_max = 360.0
	e.angular_velocity_min = -720.0
	e.angular_velocity_max = 720.0
	e.scale_amount_min = 0.32
	e.scale_amount_max = 0.7
	e.gravity = Vector2(0, 500)
	return e


func _make_pool(n: String, count: int, make: Callable) -> void:
	var list: Array[CPUParticles2D] = []
	for i in count:
		var e: CPUParticles2D = make.call()
		add_child(e)
		list.append(e)
	pools[n] = {"list": list, "i": 0}


func _fire(n: String, pos: Vector2, col: Color, dir := Vector2.ZERO, spread := 180.0) -> CPUParticles2D:
	var p: Dictionary = pools[n]
	var list: Array = p.list
	var e: CPUParticles2D = list[p.i]
	p.i = (int(p.i) + 1) % list.size()
	e.global_position = pos
	e.color = col
	if dir != Vector2.ZERO:
		e.direction = dir.normalized()
		e.spread = spread
	elif n != "dust":
		e.direction = Vector2.RIGHT
		e.spread = 180.0
	e.restart()
	return e


# ================================================================ effects API
func burst(pos: Vector2, col: Color, n: int, speed: float, _size: float, _life: float) -> void:
	var e := _fire("shard_big" if n >= 16 else "shard", pos, col)
	e.initial_velocity_max = maxf(260.0, speed * 1.2)
	e.initial_velocity_min = speed * 0.35


func dust(pos: Vector2, n: int) -> void:
	var e := _fire("dust", pos + Vector2(0, -4), Color(0.84, 0.88, 0.98))
	e.direction = Vector2.UP
	e.spread = 80.0 if n < 10 else 88.0
	e.initial_velocity_max = 160.0 + n * 14.0


## Soft smoke puff left behind by a recovering fighter.
func trail(pos: Vector2, col: Color) -> void:
	if puffs.size() > 260:
		return
	puffs.append({"p": pos + Vector2(randf_range(-5, 5), randf_range(-5, 5)), "c": Color(col, 0.5), "r0": 10.0, "r1": 26.0, "life": 0.5, "max": 0.5})


func ring(pos: Vector2, col: Color, r0: float, r1: float, life: float, width := 4.0) -> void:
	rings.append({"p": pos, "c": col, "r0": r0, "r1": r1, "life": life, "max": life, "w": width})


func text(pos: Vector2, s: String, col: Color, size := 26) -> void:
	texts.append({"p": pos, "s": s, "c": col, "size": size, "life": 1.0, "max": 1.0})


## A fading port-coloured silhouette of the fighter's current pose.
func afterimage(f: Fighter) -> void:
	if f.puppet == null or ghosts.size() > 24:
		return
	ghosts.append({"polys": f.puppet.silhouette(self), "c": f.port_color().lerp(Color.WHITE, 0.25), "life": 0.24, "max": 0.24})


## Hit spark in the attacker's colour, scaled by knockback: a baked star burst that holds its
## impact frame while `hold` fighters are in hit-lag, shards flying along the hit, glints, a ring
## and speed lines.
func hit_spark(pos: Vector2, col: Color, strength: float, hold: Array = [], dir := Vector2.ZERO) -> void:
	var k := clampf(strength / 160.0, 0.25, 1.6)
	var s := spark_pool[spark_i]
	spark_i = (spark_i + 1) % spark_pool.size()
	for i in range(sparks.size() - 1, -1, -1):
		if sparks[i].s == s:
			sparks.remove_at(i)
	s.global_position = pos
	s.rotation = randf() * TAU
	s.scale = Vector2.ONE * (0.55 + 0.75 * k)
	(s.material as ShaderMaterial).set_shader_parameter("tint", col)
	s.frame = 0
	s.visible = true
	sparks.append({"s": s, "t": 0, "hold": hold})
	var d := dir.normalized() if dir != Vector2.ZERO else Vector2.ZERO
	var sh := _fire("shard_big" if k > 0.8 else "shard", pos, col, d, 55.0 if d != Vector2.ZERO else 180.0)
	sh.initial_velocity_max = 420.0 + 360.0 * k
	_fire("glint", pos, Color(1, 1, 1, 0.95), d, 70.0 if d != Vector2.ZERO else 180.0)
	ring(pos, Color(1, 1, 1, 0.9), 8, 30 + 44 * k, 0.18 + 0.05 * k, 3.0 + 2.5 * k)
	var n := int(6 + 8 * k)
	for i in n:
		var a := randf() * TAU
		if d != Vector2.ZERO and i % 2 == 0:
			a = d.angle() + randf_range(-0.7, 0.7)
		lines.append({"p": pos, "d": Vector2(cos(a), sin(a)), "len": randf_range(18, 44) * (0.7 + k), "c": col.lerp(Color.WHITE, 0.55),
			"life": 0.18, "max": 0.18, "off": randf_range(10, 22), "w": 2.5 + 2.0 * k})


func ko_blast(pos: Vector2, col: Color) -> void:
	var dir := -pos.normalized()
	blasts.append({"p": pos, "dir": dir, "c": col, "life": 1.1, "max": 1.1})
	_fire("ko", pos, col, dir, 75.0)
	_fire("ko", pos, Color.WHITE, dir, 40.0)
	_fire("ko_glint", pos, col.lerp(Color.WHITE, 0.4), dir, 90.0)
	ring(pos, Color.WHITE, 20, 280, 0.45, 9.0)
	ring(pos, col, 10, 200, 0.6, 5.0)


## The inverted "impact frame" for KO-strength hits: a dark veil behind the fighters for a few frames.
func impact_frame(frame_count: int) -> void:
	veil_t = maxi(veil_t, frame_count)
	veil.visible = true


# ================================================================ update
func tick(dt: float) -> void:
	for arr: Array in [puffs, rings, texts, blasts, ghosts, lines]:
		for i in range(arr.size() - 1, -1, -1):
			var e: Dictionary = arr[i]
			e.life -= dt
			if e.life <= 0:
				arr.remove_at(i)
				continue
			if e.has("size"):
				e.p.y -= 40 * dt
	for i in range(sparks.size() - 1, -1, -1):
		var sp: Dictionary = sparks[i]
		var held := false
		for f: Fighter in sp.hold:
			if is_instance_valid(f) and f.hitlag > 0:
				held = true
		if held:
			sp.t = mini(int(sp.t), 2)
		else:
			sp.t = int(sp.t) + 1
		var fr := int(sp.t) / 2
		var s: AnimatedSprite2D = sp.s
		if fr >= 6:
			s.visible = false
			sparks.remove_at(i)
		else:
			s.frame = fr
	if veil_t > 0:
		veil_t -= 1
		if veil_t == 0:
			veil.visible = false
	if battle:
		_update_trails()
	queue_redraw()


## Launch smoke and ribbon for every fighter flying from a hit.
func _update_trails() -> void:
	for f: Fighter in battle.fighters:
		if not trails.has(f):
			_make_trail(f)
		var tr: Dictionary = trails[f]
		var ln: Line2D = tr.line
		var sm: CPUParticles2D = tr.smoke
		var speed := f.kb_vel.length()
		var launched := f.state == Fighter.S.HITSTUN and speed > 480.0
		sm.global_position = f.center()
		sm.emitting = launched
		if launched and speed > 820.0:
			ln.add_point(f.center())
			if ln.get_point_count() > 16:
				ln.remove_point(0)
		elif ln.get_point_count() > 0:
			ln.remove_point(0)
			if ln.get_point_count() > 0:
				ln.remove_point(0)


func _make_trail(f: Fighter) -> void:
	var pc := f.port_color()
	var line := Line2D.new()
	line.width = 30.0
	line.width_curve = _curve(0.0, 1.0)
	var g := Gradient.new()
	g.set_color(0, Color(pc, 0.0))
	g.set_color(1, Color(pc.lerp(Color.WHITE, 0.35), 0.85))
	line.gradient = g
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	line.antialiased = true
	line.z_as_relative = false
	line.z_index = 16
	add_child(line)
	var smoke := CPUParticles2D.new()
	smoke.emitting = false
	smoke.amount = 34
	smoke.lifetime = 0.6
	smoke.local_coords = false
	smoke.texture = tex.puff
	smoke.gravity = Vector2(0, -30)
	smoke.spread = 180.0
	smoke.initial_velocity_min = 0.0
	smoke.initial_velocity_max = 30.0
	smoke.scale_amount_min = 0.35
	smoke.scale_amount_max = 0.55
	smoke.scale_amount_curve = _curve(0.5, 1.3)
	var sg := Gradient.new()
	sg.set_color(0, Color(pc.lerp(Color.WHITE, 0.5), 0.75))
	sg.set_color(1, Color(0.6, 0.62, 0.7, 0.0))
	sg.add_point(0.4, Color(0.75, 0.78, 0.86, 0.45))
	smoke.color_ramp = sg
	smoke.z_as_relative = false
	smoke.z_index = 16
	add_child(smoke)
	trails[f] = {"line": line, "smoke": smoke}


func _draw() -> void:
	for b in blasts:
		var k: float = b.life / b.max
		var d: Vector2 = b.dir
		var n := d.orthogonal()
		var p: Vector2 = b.p
		var length := 1900.0
		var width := 170.0 * k
		draw_colored_polygon(PackedVector2Array([p + n * width * 0.15, p + d * length + n * width, p + d * length - n * width, p - n * width * 0.15]), Color(b.c, 0.6 * k))
		draw_colored_polygon(PackedVector2Array([p + n * width * 0.05, p + d * length + n * width * 0.32, p + d * length - n * width * 0.32, p - n * width * 0.05]), Color(1, 1, 1, 0.9 * k))
		draw_circle(p, 170 * (1.0 - k) + 36, Color(b.c, 0.4 * k))
	var puff_tex: Texture2D = tex.get("puff")
	for e in puffs:
		var k: float = 1.0 - e.life / e.max
		var c: Color = e.c
		var r := lerpf(e.r0, e.r1, k)
		draw_texture_rect(puff_tex, Rect2(e.p - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(c, c.a * (1.0 - k)))
	for g in ghosts:
		var gc: Color = g.c
		var ga: float = 0.42 * g.life / g.max
		for poly: PackedVector2Array in g.polys:
			draw_colored_polygon(poly, Color(gc, ga))
	for e in lines:
		var k: float = 1.0 - e.life / e.max
		var d: Vector2 = e.d
		var a: Vector2 = e.p + d * (e.off + 46.0 * k)
		draw_line(a, a + d * e.len * (1.0 - k), Color(e.c, 1.0 - k), e.w * (1.0 - k * 0.6))
	for e in rings:
		var k: float = 1.0 - e.life / e.max
		var c: Color = e.c
		draw_arc(e.p, lerpf(e.r0, e.r1, ease(k, 0.4)), 0, TAU, 44, Color(c, c.a * (1.0 - k)), e.w * (1.0 - k * 0.5), true)
	for e in texts:
		var k: float = e.life / e.max
		var c: Color = e.c
		var pop := 1.0 + 0.4 * clampf((k - 0.85) / 0.15, 0.0, 1.0)
		UiUtil.text_c(self, e.p, e.s, int(e.size * pop), Color(c, minf(1.0, k * 2.0)), 7, UiUtil.heavy())
