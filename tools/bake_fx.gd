extends SceneTree
## Bakes the VFX overlay frames into assets/fx/ (run headless, no renderer needed):
##   godot --headless --script res://tools/bake_fx.gd
## Every shape is evaluated as a signed distance field, so edges are anti-aliased at any size.
##
## Tintable frames (smears, hit spark) use channels as masks for assets/shaders/fx_tint.gdshader:
##   R = white core, G = ink rim, A = coverage. Anything else is the fighter's tint colour.
## Particle sprites are white with alpha; manga marks are pre-coloured.

const OUT := "res://assets/fx/"
const INK := Color("15121c")


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for i in 4:
		_save(_smear_arc(i), "smear_arc_%d" % i)
		_save(_smear_thrust(i), "smear_thrust_%d" % i)
		_save(_smear_spin(i), "smear_spin_%d" % i)
	for i in 6:
		_save(_spark(i), "spark_%d" % i)
	_save(_puff(), "puff")
	_save(_shard(), "shard")
	_save(_twinkle(), "twinkle")
	_save(_streak(), "streak")
	_save(_sweat(), "mark_sweat")
	for i in 2:
		_save(_anger(i), "mark_anger_%d" % i)
		_save(_exclaim(i), "mark_exclaim_%d" % i)
	for i in 3:
		_save(_sparkle(i), "mark_sparkle_%d" % i)
	for i in 4:
		_save(_dizzy(i), "mark_dizzy_%d" % i)
	print("bake_fx: done")
	quit()


func _save(img: Image, n: String) -> void:
	img.save_png(OUT + n + ".png")


# ---------------------------------------------------------------- SDF helpers
static func cov(d: float) -> float:
	return clampf(0.5 - d, 0.0, 1.0)


static func seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
	return p.distance_to(a + ab * t)


static func poly_sd(p: Vector2, poly: PackedVector2Array) -> float:
	var d := INF
	for i in poly.size():
		d = minf(d, seg_dist(p, poly[i], poly[(i + 1) % poly.size()]))
	return -d if Geometry2D.is_point_in_polygon(p, poly) else d


static func star_poly(c: Vector2, ro: float, ri: float, n: int, rot: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n * 2:
		var a := rot + PI * i / n
		pts.append(c + Vector2(cos(a), sin(a)) * (ro if i % 2 == 0 else ri))
	return pts


## Builds an image from a per-pixel function returning Color (R core, G ink, B, A).
static func paint(w: int, h: int, f: Callable) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			img.set_pixel(x, y, f.call(Vector2(x + 0.5, y + 0.5)))
	return img


# ---------------------------------------------------------------- smears
## Crescent swept clockwise from -115 deg to +45 deg around the texture centre (the attack's pivot).
## The thick end leads; ink on the outer rim; white core on the inner half.
static func _crescent(p: Vector2, c: Vector2, r_out: float, a0: float, a1: float, thick: float, lead: float, alpha: float) -> Color:
	var d := p - c
	var rho := d.length()
	var th := d.angle()
	if th < a0 - 0.3:
		th += TAU
	if th < a0 or th > a1:
		return Color(0, 0, 0, 0)
	var u := (th - a0) / (a1 - a0)
	# thickness: tapered at both ends, swelling toward the leading end
	var prof := pow(sin(PI * clampf(u, 0.0, 1.0)), 0.75) * lerpf(0.55, 1.0, pow(u, lead))
	var t := thick * prof
	if t < 0.6:
		return Color(0, 0, 0, 0)
	var dist := maxf(rho - r_out, (r_out - t) - rho)
	var a := cov(dist) * alpha * clampf(u * 4.0, 0.0, 1.0)
	if a <= 0.0:
		return Color(0, 0, 0, 0)
	var s := (r_out - rho) / t
	var ink := clampf((3.2 - (r_out - rho)) / 1.2, 0.0, 1.0) * clampf(u * 3.0, 0.0, 1.0)
	var core := smoothstep(0.32, 0.5, s) * smoothstep(0.15, 0.55, u)
	return Color(core, ink, 0, a)


func _smear_arc(i: int) -> Image:
	var c := Vector2(128, 128)
	var cfg := [[-1.95, -0.35, 26.0, 2.0, 1.0], [-1.95, 0.75, 38.0, 1.6, 1.0], [-1.0, 0.8, 30.0, 0.8, 0.95], [-0.2, 0.82, 16.0, 0.6, 0.6]][i] as Array
	return paint(256, 256, func(p: Vector2) -> Color: return _crescent(p, c, 108.0, cfg[0], cfg[1], cfg[2], cfg[3], cfg[4]))


func _smear_spin(i: int) -> Image:
	var c := Vector2(128, 128)
	var spans := [[-PI, PI * 0.1], [-PI, PI * 0.95], [-PI * 0.2, PI * 1.0], [PI * 0.4, PI * 1.0]]
	var th := [22.0, 28.0, 24.0, 14.0][i] as float
	var al := [1.0, 1.0, 0.9, 0.55][i] as float
	var s: Array = spans[i]
	return paint(256, 256, func(p: Vector2) -> Color: return _crescent(p, c, 104.0, s[0], s[1], th, 1.2, al))


## Thrust / stab: a lens-shaped streak pointing +x with a white core and speed lines.
func _smear_thrust(i: int) -> Image:
	var x0 := [96.0, 40.0, 70.0, 150.0][i] as float
	var x1 := [200.0, 236.0, 240.0, 244.0][i] as float
	var hh := [10.0, 15.0, 11.0, 5.0][i] as float
	var al := [1.0, 1.0, 0.85, 0.5][i] as float
	return paint(256, 64, func(p: Vector2) -> Color:
		if p.x < x0 or p.x > x1:
			return Color(0, 0, 0, 0)
		var u := (p.x - x0) / (x1 - x0)
		var half := hh * pow(sin(PI * clampf(u * 0.82 + 0.1, 0.0, 1.0)), 0.6) * lerpf(0.5, 1.0, u)
		var dy := absf(p.y - 32.0)
		var d := dy - half
		var a := cov(d) * al * clampf(u * 3.0, 0.0, 1.0)
		var lines := 0.0
		for k in 3:
			var ly := 32.0 + (k - 1) * hh * 1.9
			var lx0 := x0 - 30.0 + k * 14.0
			if p.x > lx0 and p.x < x1 - 40.0:
				lines = maxf(lines, cov(absf(p.y - ly) - 0.9) * 0.7 * al)
		if a <= 0.0 and lines <= 0.0:
			return Color(0, 0, 0, 0)
		var ink := clampf((2.6 - (half - dy)) / 1.0, 0.0, 1.0) if a > 0.0 else 0.0
		var core := smoothstep(0.6, 0.25, dy / maxf(half, 0.01)) * smoothstep(0.2, 0.6, u)
		if a <= 0.0:
			return Color(1, 0, 0, lines)
		return Color(core, ink * 0.85, 0, maxf(a, lines)))


# ---------------------------------------------------------------- hit spark (6 frames)
func _spark(i: int) -> Image:
	var c := Vector2(64, 64)
	var ro := [16.0, 44.0, 58.0, 60.0, 54.0, 40.0][i] as float
	var ri := [8.0, 11.0, 14.0, 10.0, 6.0, 3.0][i] as float
	var ring_r := [0.0, 22.0, 40.0, 52.0, 58.0, 61.0][i] as float
	var ring_w := [0.0, 5.0, 4.0, 3.0, 2.0, 1.2][i] as float
	var al := [1.0, 1.0, 1.0, 0.85, 0.6, 0.35][i] as float
	var star := star_poly(c, ro, ri, 8, -PI / 2 + i * 0.12)
	var star2 := star_poly(c, ro * 0.62, ri * 0.7, 8, -PI / 2 + PI / 8 + i * 0.12)
	return paint(128, 128, func(p: Vector2) -> Color:
		var a := 0.0
		var core := 0.0
		if i < 5:
			var d := poly_sd(p, star)
			a = cov(d) * al
			core = cov(poly_sd(p, star2) + 1.0)
		if i == 0:
			var dc := p.distance_to(c) - 18.0
			a = maxf(a, cov(dc))
			core = maxf(core, cov(dc + 5.0))
		if ring_w > 0.0:
			var dr := absf(p.distance_to(c) - ring_r) - ring_w
			var ra := cov(dr) * al
			if ra > a:
				core = maxf(core, ra * 0.85)
			a = maxf(a, ra)
		return Color(core, 0, 0, a))


# ---------------------------------------------------------------- particle sprites (white)
func _puff() -> Image:
	return paint(64, 64, func(p: Vector2) -> Color:
		var r := p.distance_to(Vector2(32, 32)) / 30.0
		var a := clampf(1.0 - r, 0.0, 1.0)
		return Color(1, 1, 1, pow(a, 1.2) * smoothstep(0.0, 0.25, a) * 0.95))


func _shard() -> Image:
	var poly := PackedVector2Array([Vector2(16, 2), Vector2(27, 18), Vector2(16, 30), Vector2(6, 16)])
	return paint(32, 32, func(p: Vector2) -> Color: return Color(1, 1, 1, cov(poly_sd(p, poly))))


func _twinkle() -> Image:
	var c := Vector2(32, 32)
	var st := star_poly(c, 30, 5, 4, -PI / 2)
	return paint(64, 64, func(p: Vector2) -> Color:
		var a := cov(poly_sd(p, st))
		var glow := clampf(1.0 - p.distance_to(c) / 20.0, 0.0, 1.0) * 0.5
		return Color(1, 1, 1, maxf(a, glow)))


func _streak() -> Image:
	return paint(64, 16, func(p: Vector2) -> Color:
		var u := p.x / 64.0
		var half := 5.5 * u
		var d := absf(p.y - 8.0) - half
		return Color(1, 1, 1, cov(d) * smoothstep(0.0, 0.5, u)))


# ---------------------------------------------------------------- manga marks (pre-coloured)
static func _outlined(fill_d: float, fill: Color, ink_w := 2.6) -> Color:
	var a := cov(fill_d - ink_w)
	if a <= 0.0:
		return Color(0, 0, 0, 0)
	var inner := cov(fill_d)
	var col := INK.lerp(fill, inner)
	return Color(col, a)


func _sweat() -> Image:
	return paint(48, 48, func(p: Vector2) -> Color:
		var c := Vector2(24, 29)
		var d := p.distance_to(c) - 11.0
		var tip := poly_sd(p, PackedVector2Array([Vector2(24, 5), Vector2(33.5, 24), Vector2(14.5, 24)]))
		var body := minf(d, tip)
		var col := _outlined(body, Color("9fdcff"))
		var hi := cov(p.distance_to(Vector2(19, 27)) - 3.2)
		if hi > 0.0 and col.a > 0.0:
			col = Color(col.lerp(Color.WHITE, hi), col.a)
		return col)


func _anger(i: int) -> Image:
	var s := 1.0 if i == 0 else 1.12
	return paint(48, 48, func(p: Vector2) -> Color:
		var c := Vector2(24, 24)
		var q := (p - c) / s
		var d := INF
		for k in 4:
			var a := k * PI / 2 + PI / 4
			var cc := Vector2(cos(a), sin(a)) * 13.0
			var dd := absf(q.distance_to(cc) - 8.0) - 2.4
			var rel := (q - cc).angle() - (a + PI)
			rel = wrapf(rel, -PI, PI)
			if absf(rel) > 1.0:
				dd = INF
			d = minf(d, dd)
		return _outlined(d * s, Color("ff3b4d"), 2.2))


func _exclaim(i: int) -> Image:
	var s := 1.0 if i == 0 else 1.15
	return paint(48, 48, func(p: Vector2) -> Color:
		var q := (p - Vector2(24, 24)) / s + Vector2(24, 24)
		var bar := poly_sd(q, PackedVector2Array([Vector2(19, 4), Vector2(30, 4), Vector2(27, 30), Vector2(22, 30)]))
		var dot := q.distance_to(Vector2(24.5, 39)) - 4.8
		return _outlined(minf(bar, dot) * s, Color("ffd23d")))


func _sparkle(i: int) -> Image:
	var pos := [[Vector2(20, 22), 13.0], [Vector2(38, 12), 7.0], [Vector2(36, 36), 6.0]]
	return paint(56, 56, func(p: Vector2) -> Color:
		var best := Color(0, 0, 0, 0)
		for k in 3:
			var e: Array = pos[k]
			var sc: float = e[1] * (1.0 if (k + i) % 3 != 0 else 0.55)
			var st := star_poly(e[0], sc, sc * 0.28, 4, -PI / 2)
			var col := _outlined(poly_sd(p, st), Color("fff4b0"), 1.6)
			if col.a > best.a:
				best = col
		return best)


func _dizzy(i: int) -> Image:
	return paint(96, 40, func(p: Vector2) -> Color:
		var best := Color(0, 0, 0, 0)
		for k in 3:
			var a := TAU * (k / 3.0 + i / 12.0)
			var c := Vector2(48 + cos(a) * 34, 20 + sin(a) * 9)
			var sc := 7.0 + 2.0 * sin(a)
			var st := star_poly(c, sc, sc * 0.45, 5, -PI / 2 + a)
			var col := _outlined(poly_sd(p, st), Color("ffd23d"), 1.8)
			if col.a > best.a:
				best = col
		return best)
