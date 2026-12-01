class_name Mascot
extends RefCounted
## Animated mascot rigs for every fighter.
##
##   Claw'd (claude) : rebuilt block-for-block from the official 12x8 pixel grid (claude-clawd.png)
##   OpenAI Dot (dot): official plush art (openai-dot.png cutout) + expression overlays in the lenses
##   Grok Bot (grok) : shaded vector ball with slanted pill eyes, from grokbot-mascot-ref.png
##   Nous Girl (hermes): official art (hermes-white.svg) + manga emotion marks
##   Jollybot (muse) : official plush art (muse-jollybot-avatar.png cutout) + expression overlays
##
## draw() puts the mascot's feet on `foot`. pose keys (all optional):
##   t (seconds), face ("idle" "blink" "attack" "charge" "hurt" "dizzy" "happy" "guard"),
##   sq (Vector2 squash/stretch, pivot at the feet), rot, facing (+1 / -1), walk (phase), alpha, arm (0..1 raise)

const TEX := {
	"dot": preload("res://assets/derived/openai-dot-cutout.png"),
	"muse": preload("res://assets/derived/muse-jollybot-cutout.png"),
	"hermes": preload("res://assets/logos/hermes-white.svg"),
}

## Width / height of each mascot's design, used to fit it into boxes.
const ASPECT := {"claude": 1.5, "dot": 1.046, "grok": 1.0, "hermes": 0.93, "muse": 1.08}

# Claw'd: rows of the official pixel grid (# body, E eye). Legs are the last two rows.
const CLAWD := [
	"..########..",
	"..#E####E#..",
	"############",
	"############",
	"..########..",
	"..########..",
	"..#.#..#.#..",
	"..#.#..#.#..",
]
const CLAY := Color("d97757")
const CLAY_DARK := Color("b85f42")
const CLAY_LIGHT := Color("e8957a")


static func fit_height(id: String, box: Vector2) -> float:
	return minf(box.y, box.x / ASPECT[id])


## Draws the mascot fitted inside `box`, centered on `center`.
static func draw_fit(ci: CanvasItem, id: String, center: Vector2, box: Vector2, pose := {}) -> void:
	var h := fit_height(id, box)
	draw(ci, id, center + Vector2(0, h * 0.5), h, pose)


static func draw(ci: CanvasItem, id: String, foot: Vector2, height: float, pose := {}) -> void:
	var sq: Vector2 = pose.get("sq", Vector2.ONE)
	var rot: float = pose.get("rot", 0.0)
	var facing: int = pose.get("facing", 1)
	match id:
		"claude": _clawd(ci, foot, height, sq, rot, facing, pose)
		"grok": _grok(ci, foot, height, sq, rot, facing, pose)
		"dot": _dot(ci, foot, height, sq, rot, facing, pose)
		"muse": _jolly(ci, foot, height, sq, rot, facing, pose)
		"hermes": _nous(ci, foot, height, sq, rot, facing, pose)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _xf(ci: CanvasItem, foot: Vector2, unit: float, sq: Vector2, rot: float, flip: int) -> void:
	ci.draw_set_transform(foot, rot, Vector2(unit * sq.x * flip, unit * sq.y))


# ================================================================ Claw'd (pixel rig)
static func _clawd(ci: CanvasItem, foot: Vector2, height: float, sq: Vector2, rot: float, facing: int, pose: Dictionary) -> void:
	var a: float = pose.get("alpha", 1.0)
	var face: String = pose.get("face", "idle")
	var walk: float = pose.get("walk", 0.0)
	var arm: float = pose.get("arm", 0.0)
	var t: float = pose.get("t", 0.0)
	_xf(ci, foot, height / 8.0, sq, rot, facing)
	var body := Color(CLAY, a)
	var shade := Color(CLAY_DARK, a)
	var lift_a := maxf(0.0, sin(walk)) * 0.45
	var lift_b := maxf(0.0, -sin(walk)) * 0.45
	for r in 8:
		var row: String = CLAWD[r]
		for c in 12:
			var ch := row[c]
			if ch == ".":
				continue
			var x := c - 6.0
			var y := r - 8.0
			var dy := 0.0
			if r >= 6:
				dy = -(lift_a if (c == 2 or c == 7) else lift_b)
			elif (c <= 1 or c >= 10) and r in [2, 3]:
				# claws: the front claw (+x) raises with `arm`, both wave slightly at idle
				var front := c >= 10
				dy = -arm * (1.2 if front else 0.4) + sin(t * 3.0 + (0.0 if front else 1.5)) * 0.06
			var col := body
			if r == 5 or (r >= 6) or (r == 3 and (c <= 1 or c >= 10)):
				col = shade
			ci.draw_rect(Rect2(x, y + dy, 1.02, 1.02), col)
	# subtle top highlight row
	ci.draw_rect(Rect2(-4.0, -8.0, 8.0, 0.18), Color(CLAY_LIGHT, 0.8 * a))
	for ex in [-3.0, 2.0]:
		_clawd_eye(ci, Vector2(ex, -7.0), face, a, t)


static func _clawd_eye(ci: CanvasItem, p: Vector2, face: String, a: float, t: float) -> void:
	var k := Color(0, 0, 0, a)
	var s := 1.0 / 3.0
	match face:
		"blink":
			ci.draw_rect(Rect2(p.x, p.y + 0.42, 1.0, 0.22), k)
		"guard":
			ci.draw_rect(Rect2(p.x, p.y + 0.36, 1.0, 0.34), k)
		"attack":
			ci.draw_rect(Rect2(p.x, p.y + 0.34, 1.0, 0.66), k)
		"hurt":
			for q in [Vector2(0, 0), Vector2(1, 1), Vector2(2, 2), Vector2(2, 0), Vector2(0, 2)]:
				ci.draw_rect(Rect2(p + q * s, Vector2(s, s)), k)
		"happy":
			for q in [Vector2(0, 2), Vector2(1, 1), Vector2(2, 2)]:
				ci.draw_rect(Rect2(p + q * s, Vector2(s, s)), k)
		"dizzy":
			for q in [Vector2(0, 0), Vector2(1, 0), Vector2(2, 0), Vector2(2, 1), Vector2(2, 2), Vector2(1, 2), Vector2(0, 2), Vector2(0, 1)]:
				ci.draw_rect(Rect2(p + q * s, Vector2(s, s)), k)
		"charge":
			ci.draw_rect(Rect2(p, Vector2(1, 1)), k)
			ci.draw_rect(Rect2(p + Vector2(0.12, 0.12), Vector2(s, s)), Color(1, 1, 1, 0.9 * a * (0.6 + 0.4 * sin(t * 20.0))))
		_:
			ci.draw_rect(Rect2(p, Vector2(1, 1)), k)


# ================================================================ Grok Bot (vector ball)
static func _grok(ci: CanvasItem, foot: Vector2, height: float, sq: Vector2, rot: float, facing: int, pose: Dictionary) -> void:
	var a: float = pose.get("alpha", 1.0)
	var face: String = pose.get("face", "idle")
	var t: float = pose.get("t", 0.0)
	_xf(ci, foot, height / 2.0, sq, rot, facing)
	var c := Vector2(0, -1)
	# body with soft key light from the top-left and a rim light at the bottom-right
	ci.draw_circle(c, 1.0, Color(0.36, 0.36, 0.37, a))
	ci.draw_circle(c + Vector2(-0.03, -0.04), 0.96, Color(0.47, 0.47, 0.47, a))
	ci.draw_circle(c + Vector2(-0.12, -0.15), 0.78, Color(0.53, 0.53, 0.54, a))
	ci.draw_circle(c + Vector2(-0.24, -0.3), 0.52, Color(0.6, 0.6, 0.61, a))
	ci.draw_circle(c + Vector2(-0.38, -0.46), 0.22, Color(0.85, 0.85, 0.86, 0.55 * a))
	ci.draw_arc(c, 0.95, 0.15, 1.45, 24, Color(0.75, 0.75, 0.78, 0.45 * a), 0.07, true)
	# pill eyes: big near eye + smaller far eye, slanted toward the upper right
	var ang := deg_to_rad(52.0)
	var e1 := c + Vector2(0.1, -0.36)
	var e2 := c + Vector2(0.5, -0.46)
	match face:
		"blink":
			_pill(ci, e1, ang, 0.18, 0.2, a)
			_pill(ci, e2, ang, 0.1, 0.15, a)
		"guard":
			_pill(ci, e1, deg_to_rad(10.0), 0.3, 0.16, a)
			_pill(ci, e2, deg_to_rad(10.0), 0.18, 0.12, a)
		"attack":
			_pill(ci, e1 + Vector2(0, 0.04), deg_to_rad(68.0), 0.6, 0.25, a)
			_pill(ci, e2 + Vector2(0, 0.04), deg_to_rad(68.0), 0.38, 0.19, a)
			ci.draw_line(e1 + Vector2(-0.22, -0.34), e1 + Vector2(0.14, -0.22), Color(0, 0, 0, a), 0.09)
		"hurt":
			for e in [e1, e2]:
				var s: float = 0.16 if e == e1 else 0.1
				ci.draw_line(e + Vector2(-s, -s), e + Vector2(s, s), Color(0, 0, 0, a), 0.1)
				ci.draw_line(e + Vector2(-s, s), e + Vector2(s, -s), Color(0, 0, 0, a), 0.1)
		"dizzy":
			for e in [e1, e2]:
				var s2: float = 0.16 if e == e1 else 0.1
				_spiral(ci, e, s2, t * 8.0, Color(0, 0, 0, a), 0.06)
		"happy":
			ci.draw_arc(e1 + Vector2(0, 0.1), 0.16, PI * 1.1, PI * 1.9, 10, Color(0, 0, 0, a), 0.1, true)
			ci.draw_arc(e2 + Vector2(0, 0.08), 0.1, PI * 1.1, PI * 1.9, 10, Color(0, 0, 0, a), 0.08, true)
		"charge":
			_pill(ci, e1, ang, 0.78, 0.3, a)
			_pill(ci, e2, ang, 0.5, 0.22, a)
			ci.draw_circle(e1 + Vector2(-0.05, -0.12), 0.05, Color(1, 1, 1, a * (0.6 + 0.4 * sin(t * 20.0))))
		_:
			_pill(ci, e1, ang, 0.72, 0.29, a)
			_pill(ci, e2, ang, 0.46, 0.21, a)


static func _pill(ci: CanvasItem, c: Vector2, ang: float, length: float, width: float, a: float) -> void:
	var d := Vector2(cos(ang), sin(ang)) * maxf(0.0, length - width) * 0.5
	var col := Color(0.02, 0.02, 0.02, a)
	ci.draw_line(c - d, c + d, col, width)
	ci.draw_circle(c - d, width * 0.5, col)
	ci.draw_circle(c + d, width * 0.5, col)


static func _spiral(ci: CanvasItem, c: Vector2, r: float, spin: float, col: Color, w: float) -> void:
	var pts := PackedVector2Array()
	for i in 16:
		var k := float(i) / 15.0
		var an := spin + k * TAU * 1.6
		pts.append(c + Vector2(cos(an), sin(an)) * r * k)
	ci.draw_polyline(pts, col, w, true)


# ================================================================ OpenAI Dot (official plush + lens overlays)
static func _dot(ci: CanvasItem, foot: Vector2, height: float, sq: Vector2, rot: float, facing: int, pose: Dictionary) -> void:
	var a: float = pose.get("alpha", 1.0)
	var face: String = pose.get("face", "idle")
	var t: float = pose.get("t", 0.0)
	var tex: Texture2D = TEX.dot
	# texture space: 253 x 247, feet at (126.5, 243)
	_xf(ci, foot, height / 239.0, sq, rot, facing)
	ci.draw_texture_rect(tex, Rect2(Vector2(-126.5, -243.0), Vector2(253, 247)), false, Color(1, 1, 1, a))
	if face == "idle" or face == "blink":
		return
	var eyes := [[Vector2(71.0 - 126.5, 86.0 - 243.0), Color(0.93, 0.8, 0.31, a), Vector2(18, 10)],
		[Vector2(137.0 - 126.5, 90.0 - 243.0), Color(0.88, 0.68, 0.1, a), Vector2(16, 10)]]
	for e in eyes:
		var p: Vector2 = e[0]
		var patch: Vector2 = e[2]
		_ellipse(ci, p, patch.x, patch.y, e[1])
		_face_eye(ci, p, face, 7.0, a, t, 3.4)


# ================================================================ Jollybot (official plush + face overlays)
static func _jolly(ci: CanvasItem, foot: Vector2, height: float, sq: Vector2, rot: float, facing: int, pose: Dictionary) -> void:
	var a: float = pose.get("alpha", 1.0)
	var face: String = pose.get("face", "idle")
	var t: float = pose.get("t", 0.0)
	var tex: Texture2D = TEX.muse
	# texture space: 134 x 124, feet at (67, 124)
	_xf(ci, foot, height / 122.0, sq, rot, facing)
	ci.draw_texture_rect(tex, Rect2(Vector2(-67.0, -124.0), Vector2(134, 124)), false, Color(1, 1, 1, a))
	if face == "idle":
		return
	var le := Vector2(49.5 - 67.0, 41.5 - 124.0)
	var re := Vector2(83.5 - 67.0, 41.5 - 124.0)
	var mouth := Vector2(66.5 - 67.0, 50.5 - 124.0)
	_ellipse(ci, le, 5.8, 5.2, Color(0.84, 0.74, 0.61, a))
	_ellipse(ci, re, 5.8, 5.2, Color(0.93, 0.83, 0.69, a))
	var ink := Color(0.12, 0.09, 0.08, a)
	for p in [le, re]:
		_face_eye(ci, p, face, 3.0, a, t, 1.4)
	if face != "blink":
		_ellipse(ci, mouth, 7.5, 3.6, Color(0.89, 0.8, 0.66, a))
		match face:
			"hurt", "charge":
				_ellipse(ci, mouth + Vector2(0, 0.5), 2.3, 2.6, ink)
			"dizzy":
				var pts := PackedVector2Array()
				for i in 7:
					pts.append(mouth + Vector2(-4.5 + i * 1.5, sin(i * 1.6 + t * 6.0) * 0.9))
				ci.draw_polyline(pts, ink, 1.0, true)
			"happy":
				ci.draw_arc(mouth + Vector2(0, -1.5), 4.2, 0.25, PI - 0.25, 12, ink, 1.4, true)
			"attack":
				ci.draw_line(mouth + Vector2(-3.5, 0.5), mouth + Vector2(3.5, 0.5), ink, 1.2)
			_:
				ci.draw_arc(mouth + Vector2(0, -2.0), 3.6, 0.45, PI - 0.45, 10, ink, 1.1, true)
	# rosy cheeks glow brighter when happy or hurt
	if face in ["happy", "hurt", "charge"]:
		for cpos in [Vector2(48.0 - 67.0, 50.0 - 124.0), Vector2(85.0 - 67.0, 50.0 - 124.0)]:
			_ellipse(ci, cpos, 5.5, 3.2, Color(1.0, 0.55, 0.55, 0.45 * a))


# ================================================================ Nous Girl (official art + manga marks)
static func _nous(ci: CanvasItem, foot: Vector2, height: float, sq: Vector2, rot: float, facing: int, pose: Dictionary) -> void:
	var a: float = pose.get("alpha", 1.0)
	var face: String = pose.get("face", "idle")
	var t: float = pose.get("t", 0.0)
	var tex: Texture2D = TEX.hermes
	var ts := tex.get_size()
	var content := Rect2(0.0228 * ts.x, 0.018 * ts.y, 0.9255 * ts.x, 0.982 * ts.y)
	var unit := height / content.size.y
	# the art looks to the left, so it mirrors when the fighter faces right
	_xf(ci, foot, unit, sq, rot, -facing)
	var origin := Vector2(content.position.x + content.size.x * 0.5, content.end.y)
	ci.draw_texture_rect(tex, Rect2(-origin, ts), false, Color(1, 1, 1, a))
	var h := content.size.y
	var w := content.size.x
	var cheek := Vector2(-0.16 * w, -0.42 * h)
	var head := Vector2(0.18 * w, -0.86 * h)
	var eye := Vector2(-0.13 * w, -0.55 * h)
	match face:
		"happy":
			for k in 3:
				ci.draw_line(cheek + Vector2(-0.05 * w + k * 0.035 * w, -0.01 * h), cheek + Vector2(-0.07 * w + k * 0.035 * w, 0.03 * h), Color(1, 0.45, 0.55, 0.9 * a), 0.012 * w)
			_sparkle(ci, head + Vector2(0.12 * w, 0.05 * h), 0.07 * w, t, Color(1, 0.95, 0.6, a))
		"hurt":
			_vein(ci, head + Vector2(0.06 * w, 0.06 * h), 0.09 * w, Color(1, 0.25, 0.3, a))
			_drop(ci, head + Vector2(-0.3 * w, 0.22 * h), 0.06 * w, Color(0.55, 0.8, 1.0, 0.95 * a))
		"dizzy":
			_spiral(ci, eye, 0.07 * w, t * 8.0, Color(1, 1, 1, a), 0.012 * w)
			for k in 3:
				var an := t * 4.0 + k * TAU / 3.0
				_sparkle(ci, head + Vector2(cos(an) * 0.28 * w, sin(an) * 0.08 * h + 0.02 * h), 0.045 * w, 0.0, Color(1, 0.92, 0.4, a))
		"attack", "charge":
			_sparkle(ci, eye + Vector2(0.02 * w, -0.02 * h), 0.06 * w, t, Color(1, 1, 1, a))
		"guard":
			_drop(ci, head + Vector2(-0.3 * w, 0.22 * h), 0.05 * w, Color(0.55, 0.8, 1.0, 0.9 * a))


# ================================================================ shared face pieces
## Cartoon eye for the overlay faces (Dot, Jollybot). `r` = eye size in the current units.
static func _face_eye(ci: CanvasItem, p: Vector2, face: String, r: float, a: float, t: float, w: float) -> void:
	var ink := Color(0.08, 0.06, 0.04, a)
	match face:
		"blink", "guard":
			ci.draw_line(p + Vector2(-r, 0), p + Vector2(r, 0), ink, w * 0.7)
		"hurt":
			ci.draw_line(p + Vector2(-r * 0.8, -r * 0.8), p + Vector2(r * 0.8, r * 0.8), ink, w * 0.7)
			ci.draw_line(p + Vector2(-r * 0.8, r * 0.8), p + Vector2(r * 0.8, -r * 0.8), ink, w * 0.7)
		"dizzy":
			_spiral(ci, p, r, t * 8.0, ink, w * 0.5)
		"happy":
			ci.draw_arc(p + Vector2(0, r * 0.45), r * 0.9, PI * 1.12, PI * 1.88, 12, ink, w * 0.7, true)
		"attack":
			_ellipse(ci, p + Vector2(0, r * 0.15), r * 0.62, r * 0.72, ink)
			ci.draw_line(p + Vector2(-r * 1.1, -r * 0.95), p + Vector2(r * 1.0, -r * 0.35), ink, w * 0.6)
		"charge":
			_ellipse(ci, p, r * 0.85, r * 0.95, ink)
			ci.draw_circle(p + Vector2(-r * 0.3, -r * 0.35), r * 0.28, Color(1, 1, 1, a * (0.6 + 0.4 * sin(t * 20.0))))
		_:
			_ellipse(ci, p, r * 0.7, r * 0.85, ink)
			ci.draw_circle(p + Vector2(-r * 0.25, -r * 0.3), r * 0.22, Color(1, 1, 1, 0.9 * a))


static func _ellipse(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 20:
		var an := TAU * i / 20.0
		pts.append(c + Vector2(cos(an) * rx, sin(an) * ry))
	ci.draw_colored_polygon(pts, col)


static func _sparkle(ci: CanvasItem, c: Vector2, r: float, t: float, col: Color) -> void:
	var s := r * (0.8 + 0.2 * sin(t * 10.0))
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s), c + Vector2(s * 0.22, -s * 0.22), c + Vector2(s, 0), c + Vector2(s * 0.22, s * 0.22),
		c + Vector2(0, s), c + Vector2(-s * 0.22, s * 0.22), c + Vector2(-s, 0), c + Vector2(-s * 0.22, -s * 0.22)]), col)


static func _vein(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	for k in 4:
		var an := PI * 0.25 + k * PI * 0.5
		var d := Vector2(cos(an), sin(an))
		ci.draw_arc(c + d * r * 0.75, r * 0.45, an + PI * 0.6, an + PI * 1.4, 8, col, r * 0.2, true)


static func _drop(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_circle(c, r, col)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.75, -r * 0.6), c + Vector2(0, -r * 2.1), c + Vector2(r * 0.75, -r * 0.6)]), col)
