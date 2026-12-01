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
var scrollers: Array = []  # [Node2D, velocity, wrap_rect] drifting props that wrap around
var blinkers: Array = []   # [CanvasItem, period, duty, Light2D or null]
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
		"latent":
			_latent()
		"context":
			_context()
	replaces_backdrop = id in ["rack42", "latent", "context"]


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
	for sc: Array in scrollers:
		var nd: Node2D = sc[0]
		var wr: Rect2 = sc[2]
		nd.position += (sc[1] as Vector2) * delta
		if nd.position.y < wr.position.y:
			nd.position.y += wr.size.y
		elif nd.position.y > wr.end.y:
			nd.position.y -= wr.size.y
		if nd.position.x < wr.position.x:
			nd.position.x += wr.size.x
		elif nd.position.x > wr.end.x:
			nd.position.x -= wr.size.x
	for bl: Array in blinkers:
		var on := fmod(t, float(bl[1])) < float(bl[1]) * float(bl[2])
		(bl[0] as CanvasItem).visible = on
		if bl[3] != null:
			(bl[3] as PointLight2D).energy = 1.1 if on else 0.35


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


func _add_mat() -> CanvasItemMaterial:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return m


func _particles(parent: Node2D, pos: Vector2, extents: Vector2, amount: int, life: float, col: Color, vel: Vector2, scale_: float) -> CPUParticles2D:
	var e := CPUParticles2D.new()
	e.local_coords = true
	e.position = pos
	e.amount = amount
	e.lifetime = life
	e.preprocess = life
	e.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	e.emission_rect_extents = extents
	e.direction = vel.normalized()
	e.spread = 25.0
	e.gravity = Vector2.ZERO
	e.initial_velocity_min = vel.length() * 0.5
	e.initial_velocity_max = vel.length()
	e.texture = load("res://assets/fx/puff.png")
	e.scale_amount_min = scale_ * 0.5
	e.scale_amount_max = scale_
	var g := Gradient.new()
	g.set_color(0, Color(col, 0.0))
	g.set_color(1, Color(col, 0.0))
	g.add_point(0.25, Color(col, col.a))
	g.add_point(0.75, Color(col, col.a * 0.7))
	e.color_ramp = g
	e.material = _add_mat()
	parent.add_child(e)
	return e


# ================================================================ Latent Space
func _latent() -> void:
	var magenta := Color("ff5fd2")
	var violet := Color("8d6bff")
	var teal := Color("3df2d0")
	var cols := [magenta, violet, teal]
	# ---- L0 nebula sky
	var sky := _layer(0.0, -100)
	var m := PuppetMesh.new()
	m.add_vgrad(Rect2(ANCHOR.x - 1800, ANCHOR.y - 1100, 3600, 800), Color("05021a"), Color("150a36"))
	m.add_vgrad(Rect2(ANCHOR.x - 1800, ANCHOR.y - 300, 3600, 620), Color("150a36"), Color("1f1148"))
	m.add_vgrad(Rect2(ANCHOR.x - 1800, ANCHOR.y + 320, 3600, 800), Color("1f1148"), Color("0b3440"))
	_mesh(sky, m)
	var neb := PuppetMesh.new()
	for k in 10:
		var nc: Color = cols[k % 3]
		neb.add_fan(ANCHOR + Vector2(rng.randf_range(-950, 950), rng.randf_range(-430, 330)), Vector2(rng.randf_range(260, 560), rng.randf_range(130, 300)),
			Color(nc, 0.09), Color(nc, 0.0), 28)
	_mesh(sky, neb).material = _add_mat()
	# ---- L1 stars (twinkling)
	var stars := _layer(0.05, -95)
	var sm := PuppetMesh.new()
	for k in 240:
		var tw := rng.randf_range(0.2, 1.4) if rng.randf() < 0.45 else 0.0
		_led(sm, Vector2(rng.randf_range(-1900, 1900), rng.randf_range(-1200, 520)), Color(1, 1, 1, rng.randf_range(0.3, 0.85)), tw, rng.randf_range(1.2, 2.8))
	_mesh(stars, sm, sh_blink)
	# ---- L2 far: drifting embedding clusters with attention links, and a slow ring
	var far := _layer(0.18, -90)
	var centers := [Vector2(-780, -430), Vector2(840, -300), Vector2(40, -660)]
	for k in 3:
		var cc: Color = cols[k]
		var cl := Node2D.new()
		cl.position = centers[k]
		far.add_child(cl)
		var glow := PuppetMesh.new()
		glow.add_fan(Vector2.ZERO, Vector2(260, 200), Color(cc, 0.12), Color(cc, 0.0), 24)
		_mesh(cl, glow).material = _add_mat()
		var dots := PuppetMesh.new()
		var links := PuppetMesh.new()
		var pts: Array[Vector2] = []
		for i in 46:
			var a := rng.randf() * TAU
			var r := pow(rng.randf(), 0.6) * 170.0
			var pp := Vector2(cos(a) * r, sin(a) * r * 0.72)
			pts.append(pp)
			_led(dots, pp, Color(cc.lerp(Color.WHITE, rng.randf() * 0.4), rng.randf_range(0.55, 1.0)), rng.randf_range(0.3, 1.2) if rng.randf() < 0.5 else 0.0, rng.randf_range(2.6, 5.2))
		for i in 34:
			var pa := pts[rng.randi() % pts.size()]
			var pb := pts[rng.randi() % pts.size()]
			if pa.distance_to(pb) < 120.0:
				links.add(PuppetGeo.stroke(PackedVector2Array([pa, pb]), 1.3), Color(cc, 0.22))
		_mesh(cl, links).material = _add_mat()
		_mesh(cl, dots, sh_blink)
		spinners.append([cl, (0.05 + k * 0.025) * (1.0 if k % 2 == 0 else -1.0)])
	var ring_holder := Node2D.new()
	ring_holder.position = Vector2(0, -260)
	ring_holder.scale = Vector2(1.0, 0.3)
	far.add_child(ring_holder)
	var ring_rot := Node2D.new()
	ring_holder.add_child(ring_rot)
	var rd := PuppetMesh.new()
	for i in 90:
		var a := TAU * i / 90.0
		_led(rd, Vector2(cos(a), sin(a)) * 980.0, Color(violet.lerp(teal, 0.5 + 0.5 * sin(a * 3.0)), 0.55), 0.0, 4.0)
	_mesh(ring_rot, rd, sh_blink)
	spinners.append([ring_rot, 0.04])
	_light(far, centers[0], magenta, 0.9, 4.5, 0.25, 0.4)
	# ---- L3 mid: lattice floor scrolling toward the camera, drifting vector arrows, rising dots
	var mid := _layer(0.4, -80)
	var gm := PuppetMesh.new()
	gm.add_vc(PuppetGeo.rect(Rect2(-2600, 30, 5200, 900)), PackedColorArray([Color.WHITE]),
		PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]))
	var grid := _mesh(mid, gm)
	var gmat := ShaderMaterial.new()
	gmat.shader = load("res://assets/shaders/stage_grid.gdshader")
	grid.material = gmat
	var hz := PuppetMesh.new()
	hz.add_vgrad(Rect2(-2600, -10, 5200, 40), Color(teal, 0.0), Color(teal, 0.22))
	hz.add_vgrad(Rect2(-2600, 30, 5200, 70), Color(teal, 0.22), Color(teal, 0.0))
	_mesh(mid, hz).material = _add_mat()
	for i in 9:
		var arrow := Node2D.new()
		arrow.position = Vector2(rng.randf_range(-1500, 1500), rng.randf_range(-560, -60))
		var ang := rng.randf_range(-0.6, 0.6) + (PI if rng.randf() < 0.5 else 0.0)
		var ac: Color = cols[i % 3]
		var ln := rng.randf_range(60, 130)
		mid.add_child(arrow)
		_paint(arrow, func(ci: CanvasItem) -> void:
			var d := Vector2(cos(ang), sin(ang))
			ci.draw_line(-d * ln * 0.5, d * ln * 0.5, Color(ac, 0.55), 3.0, true)
			ci.draw_colored_polygon(PackedVector2Array([d * (ln * 0.5 + 12), d * ln * 0.5 + d.orthogonal() * 7, d * ln * 0.5 - d.orthogonal() * 7]), Color(ac, 0.7))
			ci.draw_circle(-d * ln * 0.5, 3.5, Color(ac, 0.6)))
		bobbers.append([arrow, arrow.position.y, rng.randf_range(6, 14), rng.randf_range(0.4, 0.9), rng.randf() * TAU, 0.0])
	_particles(mid, Vector2(0, -200), Vector2(1300, 420), 60, 7.0, Color(0.75, 0.6, 1.0, 0.65), Vector2(0, -16), 0.11)
	_light(mid, Vector2(0, 160), teal, 0.8, 5.0, 0.25, 0.55)
	# ---- L4 the stage: an obsidian glass slab with glowing seams and a crystal underside
	var st := Node2D.new()
	st.z_index = -5
	add_child(st)
	var stage: Stage = battle.stage
	var main := stage.main
	var low := stage.lower
	var under := Node2D.new()
	st.add_child(under)
	var um := PuppetMesh.new()
	for i in 11:
		var x := low.position.x + 30 + i * (low.size.x - 60) / 10.0
		var dep := 70.0 + 60.0 * absf(sin(i * 1.9)) + (40.0 if i % 3 == 0 else 0.0)
		var wdt := 34.0 + 16.0 * absf(cos(i * 1.3))
		var shard := PackedVector2Array([Vector2(x - wdt, low.end.y - 6), Vector2(x + wdt, low.end.y - 6), Vector2(x + wdt * 0.15, low.end.y + dep)])
		um.add(PuppetGeo.grow(shard, 3.0), INK)
		um.add(shard, Color("2c1d63"))
		um.add_all(PuppetGeo.cut(shard, Vector2(wdt * 0.35, 0)), Color("4a33a3"))
	_mesh(under, um)
	bobbers.append([under, 0.0, 3.0, 0.8, 0.0, 0.0])
	_paint(st, func(ci: CanvasItem) -> void:
		var slab := PackedVector2Array([Vector2(main.position.x, 0), Vector2(main.end.x, 0), Vector2(main.end.x - 6, main.end.y), Vector2(low.end.x, low.end.y),
			Vector2(low.position.x, low.end.y), Vector2(main.position.x + 6, main.end.y)])
		ci.draw_colored_polygon(PuppetGeo.grow(slab, 4.0), INK)
		ci.draw_colored_polygon(slab, Color("1c1438"))
		ci.draw_rect(Rect2(main.position, Vector2(main.size.x, 14)), Color("33266a"))
		ci.draw_rect(Rect2(main.position, Vector2(main.size.x, 3)), Color("6e58c9"))
		for i in 9:
			var x0 := main.position.x + 40 + i * 105.0
			ci.draw_colored_polygon(PackedVector2Array([Vector2(x0, 14), Vector2(x0 + 60, 14), Vector2(x0 + 30, 60)]), Color(0.29, 0.2, 0.6, 0.35))
		UiUtil.text_l(ci, Vector2(main.position.x + 18, main.end.y - 8), "dim 4096  |  cos 0.97", 12, Color(0.8, 0.75, 1.0, 0.45)))
	var seams := PuppetMesh.new()
	var sx := main.position.x + 20.0
	var sy := 30.0
	var line := PackedVector2Array()
	while sx < main.end.x - 20.0:
		line.append(Vector2(sx, sy))
		sx += rng.randf_range(40, 80)
		sy = clampf(sy + rng.randf_range(-16, 16), 20.0, 52.0)
	seams.add(PuppetGeo.stroke(line, 2.4), Color(0.78, 0.6, 1.0, 0.7), PuppetMesh.ROLE_FILL, 0.0)
	seams.add(PuppetGeo.stroke(line, 9.0), Color(0.6, 0.4, 1.0, 0.18))
	_mesh(st, seams).material = _add_mat()
	for r: Rect2 in stage.softs:
		_paint(st, func(ci: CanvasItem) -> void:
			var plate := PackedVector2Array([r.position + Vector2(-8, 4), r.position + Vector2(10, -2), Vector2(r.end.x - 10, r.position.y - 2), Vector2(r.end.x + 8, r.position.y + 4),
				Vector2(r.end.x - 24, r.position.y + 20), Vector2(r.position.x + 24, r.position.y + 20)])
			ci.draw_colored_polygon(PuppetGeo.grow(plate, 4.0), INK)
			ci.draw_colored_polygon(plate, Color("2a1f59"))
			ci.draw_colored_polygon(PackedVector2Array([plate[0], plate[1], plate[2], plate[3], Vector2(r.end.x - 4, r.position.y + 8), Vector2(r.position.x + 4, r.position.y + 8)]), Color("4b37a6")))
	var edge := PuppetMesh.new()
	_edge(edge, main.position.x, main.end.x, main.position.y, Color("b48bff"), 1.0)
	for r: Rect2 in stage.softs:
		_edge(edge, r.position.x, r.end.x, r.position.y, teal, 0.75)
	_mesh(st, edge, sh_pulse)
	# ---- L5 foreground motes
	var fg := _layer(1.3, 500)
	var fm := PuppetMesh.new()
	for k in 12:
		var fc: Color = cols[k % 3]
		fm.add_fan(Vector2(rng.randf_range(-1400, 1400), rng.randf_range(-900, 420)), Vector2.ONE * rng.randf_range(14, 36), Color(fc, 0.12), Color(fc, 0.0), 18)
	var fmn := _mesh(fg, fm)
	fmn.material = _add_mat()
	scrollers.append([fmn, Vector2(6, -10), Rect2(-200, -300, 400, 600)])


# ================================================================ Context Window
func _context() -> void:
	var gold := Color("ffc83d")
	var paper := Color("f3ead8")
	# ---- L0 warm IDE dark
	var sky := _layer(0.0, -100)
	var m := PuppetMesh.new()
	m.add_vgrad(Rect2(ANCHOR.x - 1800, ANCHOR.y - 1100, 3600, 1100), Color("0b0907"), Color("1a140e"))
	m.add_vgrad(Rect2(ANCHOR.x - 1800, ANCHOR.y, 3600, 1100), Color("1a140e"), Color("241b12"))
	m.add_fan(ANCHOR + Vector2(0, 40), Vector2(900, 420), Color(gold, 0.05), Color(gold, 0.0), 32)
	_mesh(sky, m)
	# ---- L1 far: the context itself, giant faded lines scrolling up like a document being read
	var far := _layer(0.1, -90)
	var doc := Node2D.new()
	far.add_child(doc)
	var dm := PuppetMesh.new()
	for copy in 2:
		var y := -1300.0 + copy * 1300.0
		for i in 26:
			var x := -1500.0 + (rng.randi() % 3) * 60.0
			var ln := rng.randf_range(400, 1900)
			var c := Color(paper, 0.045) if i % 5 != 0 else Color(gold, 0.06)
			dm.add(PuppetGeo.rrect(Rect2(x, y + i * 50.0, ln, 22), 11.0), c)
			if rng.randf() < 0.5:
				dm.add(PuppetGeo.rrect(Rect2(x + ln + 30, y + i * 50.0, rng.randf_range(120, 500), 22), 11.0), Color(paper, 0.03))
	_mesh(doc, dm)
	scrollers.append([doc, Vector2(0, -14), Rect2(-10, -1300, 20, 1300)])
	# ---- L2 mid: floating panes and chat bubbles, the giant caret, a context meter
	var mid := _layer(0.3, -80)
	var panes := [[Vector2(-1180, -520), Vector2(380, 230)], [Vector2(-860, -170), Vector2(300, 170)], [Vector2(760, -560), Vector2(420, 250)],
		[Vector2(980, -190), Vector2(280, 160)], [Vector2(-260, -760), Vector2(520, 150)]]
	for i in panes.size():
		var pane := Node2D.new()
		pane.position = panes[i][0]
		mid.add_child(pane)
		var sz: Vector2 = panes[i][1]
		var seed_i := i
		_paint(pane, func(ci: CanvasItem) -> void:
			var r := Rect2(Vector2.ZERO, sz)
			FighterArt.rrect(ci, r.grow(3), 14, Color(0, 0, 0, 0.4))
			FighterArt.rrect(ci, r.grow(1.5), 13, Color(gold, 0.18))
			FighterArt.rrect(ci, r, 12, Color("231c14"))
			FighterArt.rrect(ci, Rect2(r.position, Vector2(sz.x, 26)), 12, Color("2f261b"))
			ci.draw_rect(Rect2(0, 14, sz.x, 12), Color("2f261b"))
			for k in 3:
				ci.draw_circle(Vector2(18 + k * 16, 13), 5, [Color("ff5f57"), Color("febc2e"), Color("28c840")][k])
			var yy := 44.0
			var rr := RandomNumberGenerator.new()
			rr.seed = 77 + seed_i
			while yy < sz.y - 14:
				var lw := rr.randf_range(0.3, 0.9) * (sz.x - 40)
				FighterArt.rrect(ci, Rect2(20, yy, lw, 9), 4, Color(paper, 0.13) if rr.randf() < 0.8 else Color(gold, 0.3))
				yy += 18.0)
		bobbers.append([pane, pane.position.y, rng.randf_range(5, 10), rng.randf_range(0.3, 0.6), rng.randf() * TAU, 0.0])
	for b in 4:
		var bub := Node2D.new()
		bub.position = Vector2([-640.0, 560.0, -1350.0, 1300.0][b], [-420.0, -380.0, -60.0, -460.0][b])
		mid.add_child(bub)
		var bw := [190.0, 230.0, 160.0, 200.0][b] as float
		var mine := b % 2 == 0
		_paint(bub, func(ci: CanvasItem) -> void:
			var col := Color("3a2c18") if mine else Color("26303a")
			FighterArt.rrect(ci, Rect2(0, 0, bw, 54), 22, col)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(22 if mine else bw - 22, 50), Vector2(10 if mine else bw - 10, 66), Vector2(36 if mine else bw - 36, 50)]), col)
			FighterArt.rrect(ci, Rect2(18, 15, bw * 0.7, 8), 4, Color(paper, 0.25))
			FighterArt.rrect(ci, Rect2(18, 31, bw * 0.45, 8), 4, Color(paper, 0.18)))
		bobbers.append([bub, bub.position.y, rng.randf_range(4, 9), rng.randf_range(0.4, 0.8), rng.randf() * TAU, 0.0])
	var caret := Node2D.new()
	caret.position = Vector2(560, -360)
	mid.add_child(caret)
	_paint(caret, func(ci: CanvasItem) -> void:
		ci.draw_rect(Rect2(-9, -210, 18, 420), gold)
		ci.draw_rect(Rect2(-9, -210, 6, 420), gold.lightened(0.3)))
	var cl := _light(mid, Vector2(560, -360), gold, 1.1, 3.0, 0.0, 0.0)
	glows.pop_back()
	blinkers.append([caret, 1.06, 0.5, cl])
	var meter := _paint(mid, func(ci: CanvasItem) -> void:
		var k := fmod(t * 0.012, 1.0)
		var r := Rect2(-1180, -690, 420, 18)
		UiUtil.text_l(ci, r.position + Vector2(0, -12), "CONTEXT  %dK / 200K" % int(8 + k * 192), 20, Color(gold, 0.55), -1, UiUtil.display())
		FighterArt.rrect(ci, r, 9, Color(1, 1, 1, 0.06))
		FighterArt.rrect(ci, Rect2(r.position, Vector2(maxf(18.0, r.size.x * k), r.size.y)), 9, Color(gold, 0.45)))
	redraws.append(meter)
	_light(mid, Vector2(0, 220), Color("ffb070"), 0.7, 5.0, 0.15, 0.4)
	# warm light pouring down through the context, and a horizon glow behind the slab
	var rays := PuppetMesh.new()
	for rx: float in [-520.0, -60.0, 420.0]:
		_ray(rays, Vector2(rx, -980), 90, 160, 520, Color(1.0, 0.8, 0.45, 0.1))
		_ray(rays, Vector2(rx + 40, -980), 40, 60, 240, Color(1.0, 0.86, 0.6, 0.08))
	_mesh(mid, rays, sh_ray)
	var hz := PuppetMesh.new()
	hz.add_vgrad(Rect2(-2400, -160, 4800, 170), Color(gold, 0.0), Color(gold, 0.13))
	hz.add_vgrad(Rect2(-2400, 10, 4800, 160), Color(gold, 0.13), Color(gold, 0.0))
	_mesh(mid, hz).material = _add_mat()
	_particles(mid, Vector2(0, -300), Vector2(1200, 420), 40, 8.0, Color(1.0, 0.85, 0.55, 0.5), Vector2(4, -10), 0.09)
	# ---- L3 near: token chips drifting upward
	var near := _layer(0.6, -70)
	var toks := ["th", "e ", "lo", "ss", "is", " d", "ow", "n.", "AI", "ok", "en", "re", "as", "on", "ing", "cl"]
	for i in 16:
		var chip := Node2D.new()
		chip.position = Vector2(rng.randf_range(-1700, 1700), rng.randf_range(-900, 300))
		near.add_child(chip)
		var word: String = toks[i]
		var hue := gold if i % 4 == 0 else paper
		_paint(chip, func(ci: CanvasItem) -> void:
			FighterArt.rrect(ci, Rect2(-24, -15, 48, 30), 9, Color(hue, 0.12))
			FighterArt.rrect(ci, Rect2(-24, -15, 48, 3), 2, Color(hue, 0.25))
			UiUtil.text_c(ci, Vector2(0, 7), word, 18, Color(hue, 0.55), 0, UiUtil.display()))
		scrollers.append([chip, Vector2(rng.randf_range(-6, 6), -rng.randf_range(16, 34)), Rect2(-1800, -1000, 3600, 1400)])
	# ---- L4 the stage: a minimal slab drawn as a text box
	var st := Node2D.new()
	st.z_index = -5
	add_child(st)
	var stage: Stage = battle.stage
	var main := stage.main
	var low := stage.lower
	var bm := PuppetMesh.new()
	bm.add_vgrad(Rect2(low.position.x, low.position.y, low.size.x, 320), Color("1b1610"), Color(0.08, 0.06, 0.05, 0.0))
	_mesh(st, bm)
	_paint(st, func(ci: CanvasItem) -> void:
		var box := Rect2(main.position, Vector2(main.size.x, main.size.y + 30))
		FighterArt.rrect(ci, box.grow(4), 16, INK)
		FighterArt.rrect(ci, box, 14, Color("2a231b"))
		FighterArt.rrect(ci, Rect2(main.position, Vector2(main.size.x, 24)), 14, Color("3a3126"))
		ci.draw_rect(Rect2(main.position + Vector2(0, 12), Vector2(main.size.x, 12)), Color("3a3126"))
		ci.draw_rect(Rect2(main.position + Vector2(0, 24), Vector2(main.size.x, 2)), Color("181410"))
		for k in 3:
			ci.draw_circle(main.position + Vector2(24 + k * 20, 12), 6, [Color("ff5f57"), Color("febc2e"), Color("28c840")][k])
		UiUtil.text_l(ci, main.position + Vector2(96, 18), "context_window.txt", 14, Color(paper, 0.55), -1, UiUtil.bold())
		UiUtil.text_l(ci, main.position + Vector2(main.size.x - 240, 18), "tokens 200,000", 14, Color(gold, 0.55), -1, UiUtil.bold())
		UiUtil.text_l(ci, main.position + Vector2(28, 56), "> The last model standing tops the leaderboard.", 17, Color(paper, 0.6), -1, UiUtil.body())
		UiUtil.text_l(ci, main.position + Vector2(28, 80), "  Remember: everything you do stays in context.", 15, Color(paper, 0.3), -1, UiUtil.body()))
	var lip_caret := Node2D.new()
	lip_caret.position = Vector2(main.position.x + 400, 41)
	st.add_child(lip_caret)
	_paint(lip_caret, func(ci: CanvasItem) -> void:
		ci.draw_rect(Rect2(0, -2, 10, 20), gold))
	blinkers.append([lip_caret, 1.06, 0.5, null])
	var edge := PuppetMesh.new()
	_edge(edge, main.position.x + 6, main.end.x - 6, main.position.y, Color("ffd27a"), 0.9)
	var em := _mesh(st, edge, sh_pulse)
	(em.material as ShaderMaterial).set_shader_parameter("speed", 0.12)
	# ---- L5 foreground: big blurred punctuation drifting past
	var fg := _layer(1.25, 500)
	var glyphs := ["{", "}", ";", "/", "<", ">"]
	for i in 6:
		var g := Node2D.new()
		g.position = Vector2([-1250.0, 1180.0, -980.0, 1320.0, -1420.0, 1050.0][i], [-700.0, -620.0, 260.0, 180.0, -260.0, -900.0][i])
		fg.add_child(g)
		var glyph: String = glyphs[i]
		_paint(g, func(ci: CanvasItem) -> void:
			UiUtil.text_c(ci, Vector2.ZERO, glyph, 260, Color(0.06, 0.05, 0.04, 0.85), 0, UiUtil.display()))
		bobbers.append([g, g.position.y, 18.0, 0.25 + i * 0.04, i * 1.3, 0.0])
