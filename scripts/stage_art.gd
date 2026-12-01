class_name StageArt
extends Node2D
## Animated stage dressing (ART_DIRECTION.md section 11). Collision stays in Stage; this only draws.
## Every depth layer is a Parallax2D (scroll_scale = depth). Parallax2D ignores camera zoom, so
## each layer's "Depth" child is rescaled every frame so distant layers zoom less than the world
## (a camera dolly). Static art is drawn once; motion comes from node transforms (fans, bots,
## lights) and shaders (LEDs, cable sway, light shafts, edge pulses), so the per-frame CPU cost
## stays tiny on the web build.

const ANCHOR := Vector2(0, -150)  # world point the layers are authored around
const INK := Color("15121c")


class Paint extends Node2D:
	var fn: Callable

	func _draw() -> void:
		fn.call(self)


var id := ""
var battle: Node
var replaces_backdrop := false
var layers: Array[Dictionary] = []
var spinners: Array = []   # [Node2D, rad/s]
var bobbers: Array = []    # [Node2D, base_y, amp, freq, phase, hop]
var glows: Array = []      # [Light2D, base, amp, freq, phase]
var redraws: Array[Node2D] = []
var t := 0.0
var cheer := 0.0
var rng := RandomNumberGenerator.new()
var sh_blink: Shader
var sh_sway: Shader
var sh_ray: Shader
var sh_pulse: Shader


func setup(stage_id: String, b: Node) -> void:
	id = stage_id
	battle = b
	name = "StageArt"
	rng.seed = 4242
	sh_blink = load("res://assets/shaders/stage_blink.gdshader")
	sh_sway = load("res://assets/shaders/stage_sway.gdshader")
	sh_ray = load("res://assets/shaders/stage_ray.gdshader")
	sh_pulse = load("res://assets/shaders/stage_pulse.gdshader")
	match id:
		"rack42":
			_rack42()
			replaces_backdrop = true


## Spectators react to KOs.
func on_ko(_pos: Vector2) -> void:
	cheer = 1.0


func _process(delta: float) -> void:
	t += delta
	cheer = maxf(0.0, cheer - delta * 0.8)
	var cam := get_viewport().get_camera_2d()
	var z := cam.zoom.x if cam else 1.0
	var vs := get_viewport_rect().size
	for L in layers:
		var s: float = L.s
		var par: Parallax2D = L.par
		var c := par.screen_offset + vs * 0.5
		var ze := 1.0 / (1.0 + s * (1.0 / z - 1.0))
		var k := ze / z
		var d: Node2D = L.d
		d.scale = Vector2(k, k)
		d.position = s * (1.0 - k) * c + (1.0 - s) * (vs * 0.5 - k * ANCHOR)
	for sp: Array in spinners:
		(sp[0] as Node2D).rotation += float(sp[1]) * delta
	for b: Array in bobbers:
		var n: Node2D = b[0]
		var hop := absf(sin(t * 11.0 + float(b[4]))) * 14.0 * cheer * float(b[5])
		n.position.y = float(b[1]) + sin(t * float(b[3]) + float(b[4])) * float(b[2]) - hop
	for g: Array in glows:
		(g[0] as PointLight2D).energy = maxf(0.0, float(g[1]) + float(g[2]) * sin(t * float(g[3]) + float(g[4])))
	for n in redraws:
		n.queue_redraw()


# ================================================================ helpers
func _layer(s: float, z: int) -> Node2D:
	var par := Parallax2D.new()
	par.scroll_scale = Vector2(s, s)
	par.z_index = z
	add_child(par)
	var d := Node2D.new()
	d.name = "Depth"
	par.add_child(d)
	layers.append({"par": par, "d": d, "s": s})
	return d


func _mesh(parent: Node2D, m: PuppetMesh, shader: Shader = null, light_mask := 1) -> Polygon2D:
	var p := Polygon2D.new()
	p.texture = Puppet.white_tex()
	if shader:
		var mat := ShaderMaterial.new()
		mat.shader = shader
		p.material = mat
	p.light_mask = light_mask
	m.apply(p)
	parent.add_child(p)
	return p


func _paint(parent: Node2D, fn: Callable, light_mask := 1) -> Paint:
	var p := Paint.new()
	p.fn = fn
	p.light_mask = light_mask
	parent.add_child(p)
	return p


## Blinking LED: bright core + soft halo, blink pattern from the stage_blink shader.
func _led(m: PuppetMesh, p: Vector2, col: Color, rate: float, size := 3.0) -> void:
	var uv := Vector2(rng.randf(), rate)
	m.add_vc(PuppetGeo.rect(Rect2(p - Vector2(size, size) * 0.5, Vector2(size, size))), PackedColorArray([col]), PackedVector2Array([uv]))
	m.add_fan(p, Vector2(size, size) * 2.8, Color(col, col.a * 0.4), Color(col, 0.0), 10, uv)


## Cable hanging between two anchors (catenary-ish sag); sways via the stage_sway shader.
func _cable(m: PuppetMesh, a: Vector2, b: Vector2, sag: float, width: float, col: Color, amp: float) -> void:
	var n := 14
	var ph := rng.randf()
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var amps := PackedFloat32Array()
	for i in n + 1:
		var u := float(i) / n
		var p := a.lerp(b, u) + Vector2(0, sag * 4.0 * u * (1.0 - u))
		var nxt := a.lerp(b, minf(1.0, u + 0.01)) + Vector2(0, sag * 4.0 * minf(1.0, u + 0.01) * (1.0 - minf(1.0, u + 0.01)))
		var prv := a.lerp(b, maxf(0.0, u - 0.01)) + Vector2(0, sag * 4.0 * maxf(0.0, u - 0.01) * (1.0 - maxf(0.0, u - 0.01)))
		var nm := (nxt - prv).orthogonal().normalized()
		left.append(p + nm * width * 0.5)
		right.append(p - nm * width * 0.5)
		amps.append(amp * sin(PI * u))
	var poly := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in n + 1:
		poly.append(left[i])
		uvs.append(Vector2(ph, amps[i]))
	for i in range(n, -1, -1):
		poly.append(right[i])
		uvs.append(Vector2(ph, amps[i]))
	m.add_vc(poly, PackedColorArray([col]), uvs)


## Cable hanging from one anchor, swinging more toward its free end.
func _drop(m: PuppetMesh, top: Vector2, length: float, width: float, col: Color, amp: float, curl := 0.0) -> void:
	var n := 12
	var ph := rng.randf()
	var poly := PackedVector2Array()
	var uvs := PackedVector2Array()
	for side in 2:
		for k in n + 1:
			var i := k if side == 0 else n - k
			var u := float(i) / n
			var p := top + Vector2(curl * u * u, length * u)
			var hw := width * 0.5 * (1.0 - 0.25 * u)
			poly.append(p + Vector2(hw if side == 0 else -hw, 0))
			uvs.append(Vector2(ph, amp * u * u))
	m.add_vc(poly, PackedColorArray([col]), uvs)


## A volumetric light shaft: bright at the source, fading to nothing.
func _ray(m: PuppetMesh, top: Vector2, top_w: float, bottom_y: float, bottom_w: float, col: Color) -> void:
	var ph := rng.randf()
	var poly := PackedVector2Array([top + Vector2(-top_w * 0.5, 0), top + Vector2(top_w * 0.5, 0),
		Vector2(top.x + bottom_w * 0.5, bottom_y), Vector2(top.x - bottom_w * 0.5, bottom_y)])
	m.add_vc(poly, PackedColorArray([col, col, Color(col, 0.0), Color(col, 0.0)]),
		PackedVector2Array([Vector2(ph, 0), Vector2(ph, 0), Vector2(ph, 1), Vector2(ph, 1)]))


func _radial_tex(size := 256) -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.45, Color(1, 1, 1, 0.45))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = size
	tex.height = size
	return tex


func _light(parent: Node2D, pos: Vector2, col: Color, energy: float, scale_: float, amp: float, freq: float) -> PointLight2D:
	var l := PointLight2D.new()
	l.texture = _radial_tex()
	l.position = pos
	l.color = col
	l.energy = energy
	l.texture_scale = scale_
	l.range_item_cull_mask = 2
	l.shadow_enabled = false
	parent.add_child(l)
	glows.append([l, energy, amp, freq, rng.randf() * TAU])
	return l


## A spinning fan: frame drawn still, blades on a rotating node, a blur disc on top.
func _fan(parent: Node2D, c: Vector2, r: float, speed: float, frame_col: Color, blade_col: Color, light_mask := 1) -> void:
	var holder := Node2D.new()
	holder.position = c
	parent.add_child(holder)
	_paint(holder, func(ci: CanvasItem) -> void:
		ci.draw_circle(Vector2.ZERO, r + 5, INK)
		ci.draw_circle(Vector2.ZERO, r + 2, frame_col)
		ci.draw_circle(Vector2.ZERO, r - 1, Color("070a12")), light_mask)
	var rotor := Node2D.new()
	holder.add_child(rotor)
	_paint(rotor, func(ci: CanvasItem) -> void:
		for b in 7:
			var a := TAU * b / 7.0
			var blade := PackedVector2Array([Vector2(cos(a - 0.08), sin(a - 0.08)) * r * 0.22, Vector2(cos(a + 0.35), sin(a + 0.35)) * r * 0.92,
				Vector2(cos(a + 0.62), sin(a + 0.62)) * r * 0.9, Vector2(cos(a + 0.3), sin(a + 0.3)) * r * 0.22])
			ci.draw_colored_polygon(blade, blade_col)
		ci.draw_circle(Vector2.ZERO, r * 0.24, frame_col.lightened(0.2))
		ci.draw_circle(Vector2.ZERO, r * 0.1, INK), light_mask)
	spinners.append([rotor, speed])
	_paint(holder, func(ci: CanvasItem) -> void:
		ci.draw_circle(Vector2.ZERO, r * 0.95, Color(blade_col, 0.16))
		ci.draw_arc(Vector2.ZERO, r - 1, 0, TAU, 36, Color(1, 1, 1, 0.05), 2.0, true)
		for k in 3:
			ci.draw_line(Vector2(-r, -r * 0.5 + k * r * 0.5), Vector2(r, -r * 0.5 + k * r * 0.5), Color(frame_col, 0.55), 2.0), light_mask)


# ================================================================ Rack 42 (data center)
func _rack42() -> void:
	var cyan := Color("3dd6ff")
	var amber := Color("ffb13d")
	var green := Color("38ff9c")
	var led_cols := [cyan, cyan, green, amber, Color("8fa3ff")]
	# ---- L0 screen-fixed sky: deep blue-black with a cold-aisle haze on the horizon
	var sky := _layer(0.0, -100)
	var m := PuppetMesh.new()
	m.add_vgrad(Rect2(ANCHOR.x - 1800, ANCHOR.y - 1100, 3600, 1060), Color("03060d"), Color("0a1326"))
	m.add_vgrad(Rect2(ANCHOR.x - 1800, ANCHOR.y - 40, 3600, 1140), Color("0a1326"), Color("0d1a31"))
	m.add_vgrad(Rect2(ANCHOR.x - 1800, ANCHOR.y - 60, 3600, 150), Color(cyan, 0.0), Color(cyan, 0.07))
	m.add_vgrad(Rect2(ANCHOR.x - 1800, ANCHOR.y + 90, 3600, 240), Color(cyan, 0.07), Color(cyan, 0.0))
	_mesh(sky, m)

	# ---- L1 far: the data hall receding (rows of rack silhouettes, ceiling strips, haze)
	var far := _layer(0.12, -90)
	var fm := PuppetMesh.new()
	var fl := PuppetMesh.new()
	for row in 3:
		var y := -560.0 - row * 50.0
		fm.add_vgrad(Rect2(-2000, y, 4000, 4.0 - row), Color(0.62, 0.93, 1.0, 0.32 - row * 0.08), Color(0.62, 0.93, 1.0, 0.2 - row * 0.05))
		fm.add_vgrad(Rect2(-2000, y + 4, 4000, 26), Color(0.4, 0.85, 1.0, 0.06), Color(0.4, 0.85, 1.0, 0.0))
	for row in 2:
		var base_y := 30.0 + row * 36.0
		var col := Color("0d1528") if row == 0 else Color("111a30")
		var x := -1950.0
		while x < 1950.0:
			var w := rng.randf_range(64, 104)
			var h := rng.randf_range(230, 320) + row * 70.0
			fm.add(PuppetGeo.rect(Rect2(x, base_y - h, w, h)), col)
			fm.add(PuppetGeo.rect(Rect2(x, base_y - h, w, 3)), col.lightened(0.18))
			fm.add(PuppetGeo.rect(Rect2(x + w - 4, base_y - h, 4, h)), col.darkened(0.25))
			for k in rng.randi_range(2, 6):
				var lc: Color = led_cols[rng.randi() % led_cols.size()]
				_led(fl, Vector2(x + rng.randf_range(8, w - 8), base_y - rng.randf_range(24, h - 18)), Color(lc, 0.45 + row * 0.15), rng.randf_range(0.3, 2.5), 2.2 + row * 0.6)
			x += w + rng.randf_range(8, 26)
		fm.add_vgrad(Rect2(-2000, base_y - 230, 4000, 260), Color(0.05, 0.11, 0.22, 0.0), Color(0.05, 0.11, 0.22, 0.75 - row * 0.3))
	_mesh(far, fm, null, 2)
	_mesh(far, fl, sh_blink)

	# ---- L2 mid: cabinets with LED-studded server units and exhaust fans, cable trays,
	# ceiling lights pouring volumetric shafts through the open centre aisle
	var mid := _layer(0.32, -80)
	var mm := PuppetMesh.new()
	var ml := PuppetMesh.new()
	var cab_x := [-1300.0, -1030.0, -760.0, 760.0, 1030.0, 1300.0]
	var top := -620.0
	var bottom := 110.0
	for i in cab_x.size():
		var cx: float = cab_x[i]
		var rr := Rect2(cx - 120, top, 240, bottom - top)
		mm.add(PuppetGeo.rect(rr.grow(3)), Color("080c16"))
		mm.add(PuppetGeo.rect(rr), Color("141c32"))
		mm.add(PuppetGeo.rect(Rect2(rr.position, Vector2(rr.size.x, 10))), Color("26304f"))
		mm.add(PuppetGeo.rect(Rect2(rr.position + Vector2(0, 10), Vector2(8, rr.size.y - 10))), Color("1d2642"))
		mm.add(PuppetGeo.rect(Rect2(rr.end.x - 8, rr.position.y + 10, 8, rr.size.y - 10)), Color("0f1526"))
		for u in 13:
			var uy := top + 26.0 + u * 52.0
			if u == 6 or u == 7:
				continue
			var ur := Rect2(cx - 104, uy, 208, 42)
			mm.add(PuppetGeo.rect(ur), Color("19223b"))
			mm.add(PuppetGeo.rect(Rect2(ur.position, Vector2(ur.size.x, 3))), Color("27324f"))
			for v in 5:
				mm.add(PuppetGeo.rect(Rect2(ur.position.x + 12 + v * 22, uy + 12, 14, 3)), Color("0c111f"))
				mm.add(PuppetGeo.rect(Rect2(ur.position.x + 12 + v * 22, uy + 22, 14, 3)), Color("0c111f"))
			for k in 3:
				var lc: Color = led_cols[(u + k + i) % led_cols.size()]
				_led(ml, Vector2(ur.end.x - 16 - k * 13, uy + 14), lc, rng.randf_range(0.4, 3.0), 3.2)
			_led(ml, Vector2(ur.end.x - 16, uy + 30), green, rng.randf_range(6.0, 11.0), 2.6)
		_fan(mid, Vector2(cx, top + 26.0 + 6.5 * 52.0 + 21.0), 46.0, -7.0 - i * 0.7, Color("2a3556"), Color("3c4a72"), 2)
	# cable tray + supports
	mm.add(PuppetGeo.rect(Rect2(-2000, -700, 4000, 30)), Color("1a2340"))
	mm.add(PuppetGeo.rect(Rect2(-2000, -700, 4000, 4)), Color("2b375c"))
	for sx in range(-1950, 1951, 300):
		mm.add(PuppetGeo.rect(Rect2(sx, -1000, 10, 300)), Color("121a30"))
	var cab_m := PuppetMesh.new()
	for sx in range(-1950, 1650, 300):
		for k in 3:
			var cc: Color = [Color("1b2746"), Color("273658"), Color("3a2c1c")][k]
			_cable(cab_m, Vector2(sx + 10, -676 + k * 6), Vector2(sx + 300, -676 + k * 6), rng.randf_range(40, 95), 6.0 + k, cc, rng.randf_range(5, 10))
	_mesh(mid, mm, null, 2)
	_mesh(mid, ml, sh_blink)
	_mesh(mid, cab_m, sh_sway, 2)
	# ceiling fixtures and their light shafts
	var rays := PuppetMesh.new()
	var fix := PuppetMesh.new()
	for fx_x: float in [-640.0, -215.0, 215.0, 640.0]:
		fix.add(PuppetGeo.rect(Rect2(fx_x - 62, -716, 124, 14)), Color("dff8ff"))
		fix.add_fan(Vector2(fx_x, -706), Vector2(150, 40), Color(0.7, 0.95, 1.0, 0.45), Color(0.7, 0.95, 1.0, 0.0), 20)
		_ray(rays, Vector2(fx_x, -704), 118, 120, 430, Color(0.55, 0.9, 1.0, 0.12))
		_ray(rays, Vector2(fx_x, -704), 60, 40, 200, Color(0.75, 0.96, 1.0, 0.1))
	_mesh(mid, rays, sh_ray)
	var fix_p := _mesh(mid, fix, null)
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	fix_p.material = add_mat
	_light(mid, Vector2(-1030, -330), Color("4fd8ff"), 1.0, 3.4, 0.2, 0.9)
	_light(mid, Vector2(1030, -330), Color("4fd8ff"), 1.0, 3.4, 0.2, 1.1)
	_light(mid, Vector2(0, -200), Color("ffb13d"), 0.0, 4.0, 0.55, 0.35)
	# dust motes drifting in the shafts
	var dust := CPUParticles2D.new()
	dust.local_coords = true
	dust.position = Vector2(0, -300)
	dust.amount = 46
	dust.lifetime = 9.0
	dust.preprocess = 9.0
	dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	dust.emission_rect_extents = Vector2(760, 380)
	dust.direction = Vector2(0.3, -1)
	dust.spread = 60.0
	dust.gravity = Vector2(0, -3)
	dust.initial_velocity_min = 3.0
	dust.initial_velocity_max = 11.0
	dust.texture = load("res://assets/fx/puff.png")
	dust.scale_amount_min = 0.05
	dust.scale_amount_max = 0.13
	var dg := Gradient.new()
	dg.set_color(0, Color(0.75, 0.95, 1.0, 0.0))
	dg.set_color(1, Color(0.75, 0.95, 1.0, 0.0))
	dg.add_point(0.3, Color(0.8, 0.96, 1.0, 0.55))
	dg.add_point(0.7, Color(0.8, 0.96, 1.0, 0.4))
	dust.color_ramp = dg
	var dm := CanvasItemMaterial.new()
	dm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	dust.material = dm
	mid.add_child(dust)

	# ---- L3 near: catwalk with server-bot spectators, patch cables
	var near := _layer(0.6, -70)
	var nm := PuppetMesh.new()
	for side: float in [-1.0, 1.0]:
		var x0 := 700.0 * side
		var x1 := 2000.0 * side
		var xa := minf(x0, x1)
		var xb := maxf(x0, x1)
		nm.add(PuppetGeo.rect(Rect2(xa, 62, xb - xa, 16)), Color("1c2440"))
		nm.add(PuppetGeo.rect(Rect2(xa, 62, xb - xa, 3)), Color("33406a"))
		nm.add(PuppetGeo.rect(Rect2(xa, 18, xb - xa, 5)), Color("2a3558"))
		var px := xa
		while px <= xb:
			nm.add(PuppetGeo.rect(Rect2(px, 18, 5, 46)), Color("222c4a"))
			px += 64.0
		nm.add_vgrad(Rect2(xa, 78, xb - xa, 260), Color("0c1222"), Color(0.04, 0.07, 0.14, 0.0))
	_mesh(near, nm, null, 2)
	var bot_x := [-1520.0, -1330.0, -1150.0, -930.0, 930.0, 1120.0, 1340.0, 1560.0]
	for i in bot_x.size():
		var bot := Node2D.new()
		bot.position = Vector2(bot_x[i], 62)
		near.add_child(bot)
		var hue := [Color("6ff3ff"), Color("9cffc9"), Color("ffd27a"), Color("c8b6ff")][i % 4] as Color
		var facing := 1.0 if bot_x[i] < 0 else -1.0
		_paint(bot, func(ci: CanvasItem) -> void:
			ci.draw_rect(Rect2(-9, -14, 5, 14), Color("10162a"))
			ci.draw_rect(Rect2(4, -14, 5, 14), Color("10162a"))
			FighterArt.rrect(ci, Rect2(-15, -36, 30, 24).grow(2), 6, INK)
			FighterArt.rrect(ci, Rect2(-15, -36, 30, 24), 5, Color("27304e"))
			FighterArt.rrect(ci, Rect2(-19, -68, 38, 30).grow(2), 7, INK)
			FighterArt.rrect(ci, Rect2(-19, -68, 38, 30), 6, Color("2d375a"))
			FighterArt.rrect(ci, Rect2(-15, -64, 30, 22), 4, Color("0c2433"))
			ci.draw_rect(Rect2(-8 + facing * 2, -58, 4, 6), hue)
			ci.draw_rect(Rect2(4 + facing * 2, -58, 4, 6), hue)
			ci.draw_line(Vector2(-4 + facing * 2, -48), Vector2(5 + facing * 2, -48), Color(hue, 0.8), 2.0)
			ci.draw_line(Vector2(0, -68), Vector2(facing * 4, -80), Color("3a4670"), 2.0)
			ci.draw_circle(Vector2(facing * 4, -81), 3.0, hue), 2)
		bobbers.append([bot, 62.0, 2.0, 2.2 + i * 0.13, i * 1.7, 1.0])
	var pc := PuppetMesh.new()
	for i in 9:
		var side := -1.0 if i % 2 == 0 else 1.0
		var x := side * rng.randf_range(1450, 1950)
		var cc: Color = [Color("ffb13d"), Color("3dd6ff"), Color("ff5fa2"), Color("38ff9c"), Color("8fa3ff")][i % 5]
		_drop(pc, Vector2(x, -900), rng.randf_range(380, 640), 7.0, cc.darkened(0.35), rng.randf_range(8, 16), rng.randf_range(-40, 40))
	_mesh(near, pc, sh_sway, 2)

	# ---- L4 the stage itself: Rack 42, a server chassis
	var st := Node2D.new()
	st.z_index = -5
	add_child(st)
	var stage: Stage = battle.stage
	var main := stage.main
	var low := stage.lower
	var body := PuppetMesh.new()
	body.add_vgrad(Rect2(low.position.x, low.position.y, low.size.x, 380), Color("161d31"), Color(0.05, 0.07, 0.12, 0.0))
	for rx in range(int(low.position.x) + 30, int(low.end.x) - 20, 180):
		body.add_vgrad(Rect2(rx, low.position.y, 8, 300), Color("222b46"), Color(0.13, 0.17, 0.27, 0.0))
	_mesh(st, body)
	_paint(st, func(ci: CanvasItem) -> void:
		ci.draw_rect(main.grow(4), INK)
		ci.draw_rect(Rect2(main.position, Vector2(main.size.x, 16)), Color("39435f"))
		ci.draw_rect(Rect2(main.position, Vector2(main.size.x, 3)), Color("5b6a96"))
		ci.draw_rect(Rect2(main.position + Vector2(0, 16), Vector2(main.size.x, main.size.y - 16)), Color("1f2740"))
		ci.draw_rect(Rect2(main.position + Vector2(0, 16), Vector2(main.size.x, 2)), Color("10162a"))
		var bays := 14
		var bw := (main.size.x - 120.0) / bays
		for i in bays:
			var bx := main.position.x + 60.0 + i * bw
			if absf(bx + bw * 0.5) < 170.0:
				continue
			var br := Rect2(bx + 3, 24, bw - 6, 36)
			ci.draw_rect(br, Color("161d33"))
			ci.draw_rect(Rect2(br.position, Vector2(br.size.x, 2)), Color("2d3858"))
			for k in 3:
				ci.draw_rect(Rect2(br.position.x + 6, br.position.y + 9 + k * 8, br.size.x - 22, 3), Color("0d1220"))
		ci.draw_rect(Rect2(-158, 22, 316, 38), INK)
		ci.draw_rect(Rect2(-154, 25, 308, 32), Color("06121b"))
		for e: float in [main.position.x, main.end.x]:
			ci.draw_rect(Rect2(e - 6, -6, 12, main.size.y + 6), Color("2b3556")))
	var sl := PuppetMesh.new()
	var bays2 := 14
	var bw2 := (main.size.x - 120.0) / bays2
	for i in bays2:
		var bx := main.position.x + 60.0 + i * bw2
		if absf(bx + bw2 * 0.5) < 170.0:
			continue
		var lc: Color = led_cols[i % led_cols.size()]
		_led(sl, Vector2(bx + bw2 - 12, 33), lc, rng.randf_range(0.6, 2.8), 3.4)
		_led(sl, Vector2(bx + bw2 - 12, 47), green, rng.randf_range(5.0, 10.0), 2.8)
	for k in 10:
		_led(sl, Vector2(low.position.x + 60 + k * 106, low.position.y + 40), Color(cyan, 0.7), rng.randf_range(0.3, 1.2), 3.0)
	_mesh(st, sl, sh_blink)
	for fx_x: float in [-470.0, 470.0]:
		_fan(st, Vector2(fx_x, 41), 17.0, 14.0 if fx_x < 0 else -14.0, Color("2a3556"), Color("4a5a88"))
	# the ticker scrolls across the front display
	var ticker := _paint(st, func(ci: CanvasItem) -> void:
		var msg := "RACK 42  //  TEMP 42C  //  UPTIME 99.99%  //  TOKENS/S 9001  //  "
		var font := UiUtil.display()
		var wmsg := font.get_string_size(msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		var x := -150.0 - fmod(t * 70.0, wmsg)
		var i := 0
		while x < 150.0:
			var ch := msg.unicode_at(i % msg.length())
			var cw := font.get_char_size(ch, 22).x
			if x >= -152.0 and x + cw <= 152.0:
				ci.draw_char(font, Vector2(x, 50), String.chr(ch), 22, Color("6fe3ff"))
			x += cw
			i += 1)
	redraws.append(ticker)
	_paint(st, func(ci: CanvasItem) -> void:
		ci.draw_rect(Rect2(-158, 22, 10, 38), INK)
		ci.draw_rect(Rect2(148, 22, 10, 38), INK)
		ci.draw_rect(Rect2(-154, 25, 308, 6), Color(0.6, 0.9, 1.0, 0.08)))
	# soft platforms: pulled-out server sleds
	for i in stage.softs.size():
		var r: Rect2 = stage.softs[i]
		var idx := i
		_paint(st, func(ci: CanvasItem) -> void:
			var sled := Rect2(r.position + Vector2(8, 4), Vector2(r.size.x - 16, 26))
			ci.draw_rect(sled.grow(3), INK)
			ci.draw_rect(sled, Color("1d253f"))
			for v in 6:
				ci.draw_rect(Rect2(sled.position.x + 14 + v * 30, sled.position.y + 9, 20, 3), Color("0d1220"))
				ci.draw_rect(Rect2(sled.position.x + 14 + v * 30, sled.position.y + 16, 20, 3), Color("0d1220"))
			ci.draw_rect(Rect2(r.position + Vector2(-2, -2), Vector2(r.size.x + 4, 12)), INK)
			ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 8)), Color("3c4766"))
			ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 2)), Color("5e6d9a"))
			for e: float in [r.position.x - 6, r.end.x]:
				ci.draw_rect(Rect2(e, r.position.y + 2, 6, 16), Color("2b3556"))
			UiUtil.text_l(ci, sled.position + Vector2(10, 22), "GPU %d" % idx, 10, Color(0.55, 0.9, 1.0, 0.55)))
	# glowing edges: the stage lip and every sled rail, with a pulse running along them
	var edge := PuppetMesh.new()
	_edge(edge, main.position.x, main.end.x, main.position.y, Color("8ff0ff"), 1.0)
	for r: Rect2 in stage.softs:
		_edge(edge, r.position.x, r.end.x, r.position.y, Color("8ff0ff"), 0.7)
	var em := _mesh(st, edge, sh_pulse)
	(em.material as ShaderMaterial).set_shader_parameter("speed", 0.19)

	# ---- L5 foreground: dark cable bundles and bokeh, only visible when the camera pulls back
	var fg := _layer(1.3, 500)
	var fgm := PuppetMesh.new()
	for k in 4:
		var side := -1.0 if k % 2 == 0 else 1.0
		var fx0 := side * rng.randf_range(1050, 1350)
		var ln := rng.randf_range(560, 760)
		var wd := rng.randf_range(20, 30)
		_drop(fgm, Vector2(fx0, -1300), ln, wd, Color("0a0f1c"), rng.randf_range(4, 8), side * rng.randf_range(10, 50))
		_drop(fgm, Vector2(fx0 + side * -wd * 0.3, -1300), ln, wd * 0.18, Color(0.43, 0.89, 1.0, 0.22), rng.randf_range(4, 8), side * rng.randf_range(10, 50))
	_mesh(fg, fgm, sh_sway)
	var bok := PuppetMesh.new()
	for k in 10:
		var side := -1.0 if k % 2 == 0 else 1.0
		var bc: Color = [cyan, amber, Color("8fa3ff")][k % 3]
		bok.add_fan(Vector2(side * rng.randf_range(820, 1300), rng.randf_range(160, 420)), Vector2.ONE * rng.randf_range(16, 38), Color(bc, 0.13), Color(bc, 0.0), 18, Vector2(rng.randf(), 0.0))
	_mesh(fg, bok, sh_blink)


## Neon strip along a platform top: core line, soft glow above and below, UV.x = position.
func _edge(m: PuppetMesh, x0: float, x1: float, y: float, col: Color, strength: float) -> void:
	var n := 24
	for i in n:
		var a := lerpf(x0, x1, float(i) / n)
		var b := lerpf(x0, x1, float(i + 1) / n)
		var ua := Vector2(float(i) / n, 0)
		var ub := Vector2(float(i + 1) / n, 0)
		var uv4 := PackedVector2Array([ua, ub, ub, ua])
		m.add_vc(PackedVector2Array([Vector2(a, y - 1.5), Vector2(b, y - 1.5), Vector2(b, y + 2.5), Vector2(a, y + 2.5)]),
			PackedColorArray([Color(1, 1, 1, strength)]), uv4)
		m.add_vc(PackedVector2Array([Vector2(a, y - 22), Vector2(b, y - 22), Vector2(b, y - 1.5), Vector2(a, y - 1.5)]),
			PackedColorArray([Color(col, 0.0), Color(col, 0.0), Color(col, 0.45 * strength), Color(col, 0.45 * strength)]), uv4)
		m.add_vc(PackedVector2Array([Vector2(a, y + 2.5), Vector2(b, y + 2.5), Vector2(b, y + 14), Vector2(a, y + 14)]),
			PackedColorArray([Color(col, 0.3 * strength), Color(col, 0.3 * strength), Color(col, 0.0), Color(col, 0.0)]), uv4)
	m.add_fan(Vector2(x0, y), Vector2(22, 22), Color(col, 0.6 * strength), Color(col, 0.0), 14)
	m.add_fan(Vector2(x1, y), Vector2(22, 22), Color(col, 0.6 * strength), Color(col, 0.0), 14)
