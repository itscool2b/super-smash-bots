class_name PuppetDesigns
extends RefCounted
## The five mascot design sheets from ART_DIRECTION.md section 6, as code. Puppet space: feet at
## (0, 0), facing right, y down. Every shape is built from the official mascot designs in
## assets/logos/ (never the flat logos).

const G = preload("res://scripts/puppet/puppet_geo.gd")
const INK := Color("15121c")
const PAPER := Color("fbf8f2")


static func shade_of(c: Color) -> Color:
	return c.lerp(Color("4b3f7a"), 0.24).darkened(0.16)


static func build(p: Puppet, id: String) -> void:
	match id:
		"claude": _clawd(p)
		"dot": _dot(p)
		"grok": _grok(p)
		"hermes": _hermes(p)
		"muse": _jolly(p)
		_: _grok(p)


# ================================================================ Claw'd (12x8 pixel crab)
static func _clawd(p: Puppet) -> void:
	var c := 7.0
	var clay := Color("d97757")
	var sh := Color("a9513a")
	var hi := Color("f0a07f")
	p.height = 56.0
	p.pixel = 3.5
	p.accent = Color("f6e7d8")
	p.info = {"hands": ["claw_f", "claw_b"], "kind": "crab", "cell": c}
	var px := {"miter": true, "shade": sh, "rim_w": 3.0}
	# legs (behind the shell): grid cols 2, 4, 7, 9 on rows 6-7
	var cols := [2, 4, 7, 9]
	for i in 4:
		var x: float = -42.0 + cols[i] * c + c * 0.5
		p.bone("leg_%d" % (i + 1), "", Vector2(x, -14))
		var o := px.duplicate()
		o["shade_k"] = 0.5
		p.part("leg_%d" % (i + 1), G.rect(Rect2(-3.5, 0, 7, 14)), clay if i in [1, 2] else clay.darkened(0.06), o)
	# shell: cols 2-9, rows 0-5 (pivot at its bottom centre)
	p.bone("body", "", Vector2(0, -14))
	var ob := px.duplicate()
	ob.merge({"shade_k": 1.0 / 6.0, "hi": hi, "hi_k": 1.0 / 6.0, "rim_w": 3.5})
	p.part("body", G.rect(Rect2(-28, -42, 56, 42)), clay, ob)
	# arm segments that fill the gap when a claw reaches out (shown by a constraint)
	for side: String in ["f", "b"]:
		var sx := 1.0 if side == "f" else -1.0
		for k in 3:
			var nm := "arm_%s%d" % [side, k]
			p.bone(nm, "body", Vector2(sx * (28.0 + 3.5 + k * 7.0), -21))
			var oa := px.duplicate()
			oa["shade_k"] = 0.0
			oa["rim"] = false
			p.part(nm, G.rect(Rect2(-3.5, -2.5, 7, 5)), clay.darkened(0.08), oa)
			p.bones[nm].visible = false
	# claws: 2x2 cells split into jaws so they can pinch
	for side: String in ["b", "f"]:
		var sx := 1.0 if side == "f" else -1.0
		var cl := "claw_" + side
		p.bone(cl, "body", Vector2(sx * 28.0, -21))
		var x0 := 0.0 if side == "f" else -14.0
		p.bone("jaw_%st" % side, cl, Vector2.ZERO)
		p.bone("jaw_%sb" % side, cl, Vector2.ZERO)
		var oj := px.duplicate()
		oj.merge({"shade_k": 0.0, "hi": hi, "hi_k": 0.5})
		p.part("jaw_%st" % side, G.rect(Rect2(x0, -7, 14, 7)), clay, oj)
		var oj2 := px.duplicate()
		oj2.merge({"shade_k": 0.5})
		p.part("jaw_%sb" % side, G.rect(Rect2(x0, 0, 14, 7)), clay, oj2)
	p.links.append(func() -> void:
		for side: String in ["f", "b"]:
			var cl: Node2D = p.bones["claw_" + side]
			var reach := absf(cl.position.x) - 28.0
			var straight := absf(cl.position.y + 21.0) < 8.0
			for k in 3:
				p.bones["arm_%s%d" % [side, k]].visible = straight and reach > 4.0 + k * 7.0
	)
	# face: eyes are single cells (col 3 / col 8, row 1)
	p.face_bone = "body"
	var ex := [-21.0, 14.0]
	for x: float in ex:
		p.face_shape("idle", G.rect(Rect2(x, -35, 7, 7)))
		p.face_shape("blink", G.rect(Rect2(x, -30.5, 7, 2.5)))
		p.face_shape("attack", G.rect(Rect2(x + 1.75, -33.5, 7, 4.5)))
		p.face_shape("guard", G.rect(Rect2(x, -33, 7, 4)))
		p.face_shape("charge", G.rect(Rect2(x, -35, 7, 7)))
		p.face_shape("charge", G.rect(Rect2(x + 4.2, -34.2, 2.2, 2.2)), Color("f6e7d8"), PuppetMesh.ROLE_INK, false)
		p.face_shape("ko", G.rect(Rect2(x - 0.5, -36, 8, 8)))
		p.face_shape("ko", G.rect(Rect2(x + 2.5, -33, 2.0, 2.0)), PAPER, PuppetMesh.ROLE_INK, false)
		p.face_shape("happy", G.stroke(PackedVector2Array([Vector2(x, -29.5), Vector2(x + 3.5, -34), Vector2(x + 7, -29.5)]), 2.6, true))
		p.face_shape("dizzy", G.stroke(PackedVector2Array([Vector2(x, -35), Vector2(x + 7, -28)]), 2.2, true))
		p.face_shape("dizzy", G.stroke(PackedVector2Array([Vector2(x + 7, -35), Vector2(x, -28)]), 2.2, true))
	p.face_shape("hurt", G.stroke(PackedVector2Array([Vector2(-21, -35), Vector2(-15, -31.5), Vector2(-21, -28)]), 2.6, true))
	p.face_shape("hurt", G.stroke(PackedVector2Array([Vector2(21, -35), Vector2(15, -31.5), Vector2(21, -28)]), 2.6, true))


# ================================================================ OpenAI Dot (yellow plush professor)
static func _dot(p: Puppet) -> void:
	var y := Color("f5c518")
	var ys := Color("cf8f12")
	var yh := Color("ffe680")
	p.height = 76.0
	p.accent = Color("8fa3ff")
	p.info = {"hands": ["hand_f", "hand_b"], "kind": "blob"}
	p.bone("hand_b", "", Vector2(-31, -24))
	p.part("hand_b", G.circle(Vector2.ZERO, 8.5, 20), y.darkened(0.05), {"fur": 1.1, "fur_spacing": 5.0, "seed": 4, "shade": ys, "shade_k": 0.35})
	p.bone("body", "", Vector2.ZERO)
	var tri := G.round_corners(PackedVector2Array([Vector2(0, -78), Vector2(40, -2), Vector2(-40, -2)]), 16.0, 7)
	p.part("body", tri, y, {"fur": 1.7, "fur_spacing": 6.5, "seed": 2, "shade": ys, "shade_k": 0.27, "hi": yh, "hi_k": 0.2})
	# bow tie
	p.bone("bow", "body", Vector2(0, -13))
	var wing := G.round_corners(PackedVector2Array([Vector2(-2, -1.5), Vector2(-15, -8), Vector2(-15, 7.5), Vector2(-2, 2)]), 2.5, 3)
	p.inked("bow", wing)
	p.inked("bow", G.mirror_x(wing))
	p.inked("bow", G.rrect(Rect2(-3.8, -4.6, 7.6, 9.2), 2.6))
	p.flat("bow", G.round_corners(PackedVector2Array([Vector2(-4, -2), Vector2(-12.5, -6), Vector2(-12, -2.5)]), 1.5, 2), Color("3a3846"))
	p.flat("bow", G.round_corners(PackedVector2Array([Vector2(4, -2), Vector2(12, -2.5), Vector2(12.5, -6)]), 1.5, 2), Color("3a3846"))
	# glasses (their own bone: they lag the body a little)
	p.bone("glasses", "body", Vector2(1, -38))
	var lens_r := 9.6
	for lx: float in [-12.5, 12.5]:
		p.flat("glasses", G.circle(Vector2(lx, 0), lens_r, 28), Color(PAPER, 0.2), 0, false)
	p.face_bone = "glasses"
	for lx: float in [-12.5, 12.5]:
		var ce := Vector2(lx, -1)
		p.face_shape("idle", G.arc_band(ce + Vector2(0, -2.5), 4.6, 0.18 * PI, 0.82 * PI, 2.3))
		p.face_shape("blink", G.stroke(PackedVector2Array([ce + Vector2(-4.5, 1), ce + Vector2(4.5, 1)]), 2.2))
		p.face_shape("attack", G.ellipse(ce + Vector2(1.2, 0.5), 3.0, 3.8, 14))
		p.face_shape("attack", G.circle(ce + Vector2(2.2, -0.8), 1.0, 8), PAPER, PuppetMesh.ROLE_INK, false)
		p.face_shape("charge", G.ellipse(ce + Vector2(1.2, 0.5), 3.2, 4.0, 14))
		p.face_shape("charge", G.star(ce + Vector2(2.2, -1.2), 2.4, 0.7), PAPER, PuppetMesh.ROLE_INK, false)
		p.face_shape("guard", G.arc_band(ce + Vector2(0.5, 2.5), 3.6, PI * 1.05, PI * 1.95, 2.4))
		p.face_shape("guard", G.ellipse(ce + Vector2(0.8, 1.6), 2.6, 1.6, 12))
		p.face_shape("happy", G.arc_band(ce + Vector2(0, 2.5), 4.4, 1.15 * PI, 1.85 * PI, 2.3))
		p.face_shape("dizzy", G.stroke(G.spiral(ce, 4.6), 1.5))
		p.face_shape("ko", G.circle(ce, 4.6, 16))
		p.face_shape("ko", G.circle(ce + Vector2(0.6, 0.4), 1.6, 10), PAPER, PuppetMesh.ROLE_INK, false)
	p.face_shape("hurt", G.stroke(PackedVector2Array([Vector2(-16, -5), Vector2(-9.5, -1), Vector2(-16, 3)]), 2.3))
	p.face_shape("hurt", G.stroke(PackedVector2Array([Vector2(16, -5), Vector2(9.5, -1), Vector2(16, 3)]), 2.3))
	# brows only on the determined faces
	for e: String in ["attack", "charge"]:
		p.face_shape(e, G.stroke(PackedVector2Array([Vector2(-18, -14), Vector2(-8, -11)]), 2.4))
		p.face_shape(e, G.stroke(PackedVector2Array([Vector2(18, -14), Vector2(8, -11)]), 2.4))
	# rims drawn on top of the eyes, with a glint
	for lx: float in [-12.5, 12.5]:
		p.inked("glasses", G.arc_band(Vector2(lx, 0), lens_r + 1.4, 0.0, PI, 3.0, 18), INK, 1)
		p.inked("glasses", G.arc_band(Vector2(lx, 0), lens_r + 1.4, PI, TAU, 3.0, 18), INK, 1)
		p.flat("glasses", G.round_corners(PackedVector2Array([Vector2(lx - 5.5, -4.5), Vector2(lx - 2.5, -7.5), Vector2(lx - 0.5, -6.5), Vector2(lx - 4.5, -2.5)]), 1.0, 2), Color(1, 1, 1, 0.75), 1)
	p.inked("glasses", G.stroke(PackedVector2Array([Vector2(-1.6, -1.5), Vector2(1.6, -1.5)]), 2.6), INK, 1)
	p.inked("glasses", G.stroke(PackedVector2Array([Vector2(-24.5, -1), Vector2(-27, 1)]), 2.4), INK, 1)
	p.inked("glasses", G.stroke(PackedVector2Array([Vector2(24.5, -1), Vector2(27, 1)]), 2.4), INK, 1)
	p.spring("glasses", "y", 260.0, 16.0, 0.0, 0.0025, 3.0)
	p.spring("glasses", "r", 200.0, 12.0, 0.004, 0.0, 6.0)
	p.bone("hand_f", "", Vector2(31, -26))
	p.part("hand_f", G.circle(Vector2.ZERO, 8.5, 20), y, {"fur": 1.1, "fur_spacing": 5.0, "seed": 7, "shade": ys, "shade_k": 0.35, "hi": yh, "hi_k": 0.25})


# ================================================================ Grok Bot (round ball, slanted pill eyes)
static func _grok(p: Puppet) -> void:
	var s := Color("8b8f97")
	var ss := Color("5b5e69")
	var sh := Color("d2d5dc")
	p.height = 68.0
	p.accent = Color("7df9ff")
	p.info = {"hands": ["hand_f", "hand_b"], "kind": "blob"}
	p.bone("hand_b", "", Vector2(-35, -25))
	p.part("hand_b", G.circle(Vector2.ZERO, 9.5, 22), s.darkened(0.08), {"shade": ss, "shade_k": 0.34, "hi": sh, "hi_mode": "gloss",
		"gloss": [Vector2(-3, -4), 3.5, 2.2, -0.5]})
	p.bone("body", "", Vector2(0, -34))
	p.part("body", G.circle(Vector2.ZERO, 33, 48), s, {"shade": ss, "shade_k": 0.3, "hi": sh, "hi_mode": "gloss",
		"gloss": [Vector2(-13, -16), 10.5, 6.5, -0.62]})
	p.flat("body", G.circle(Vector2(-20, -8), 2.2, 10), Color(1, 1, 1, 0.65))
	# seam (rotates when rolling, so spin reads on a ball)
	p.bone("seam", "body", Vector2.ZERO)
	p.flat("seam", G.arc_band(Vector2(26, 0), 40, 0.78 * PI, 1.22 * PI, 1.6), Color(ss, 0.42))
	p.flat("seam", G.arc_band(Vector2(-58, 0), 40, -0.2 * PI, 0.2 * PI, 1.4), Color(sh, 0.25))
	# thruster flame (Rocket Mode / Trending Rush)
	p.bone("jet", "body", Vector2(0, 30))
	var flame := G.smooth(PackedVector2Array([Vector2(-11, -2), Vector2(11, -2), Vector2(7, 14), Vector2(0, 30), Vector2(-7, 14)]), 3)
	p.part("jet", flame, Color("ff7a2f"), {"shade_k": 0.0, "rim": false})
	p.flat("jet", G.smooth(PackedVector2Array([Vector2(-6, -1), Vector2(6, -1), Vector2(3, 9), Vector2(0, 18), Vector2(-3, 9)]), 3), Color("ffe08a"))
	p.bones["jet"].visible = false
	p.bone("face", "body", Vector2.ZERO)
	p.face_bone = "face"
	var e1 := [Vector2(-7, -23), Vector2(2, -9)]
	var e2 := [Vector2(9, -27), Vector2(18, -13)]
	for e: Array in [e1, e2]:
		var a: Vector2 = e[0]
		var b: Vector2 = e[1]
		var m := (a + b) * 0.5
		p.face_shape("idle", G.capsule(a, b, 3.7))
		p.face_shape("blink", G.capsule(m + (a - m) * 0.55 + Vector2(0, 3), m + (b - m) * 0.55 + Vector2(0, 3), 1.3))
		var rot := (b - a).rotated(deg_to_rad(16)) * 0.5
		p.face_shape("attack", G.capsule(m - rot + Vector2(0, 2), m + rot + Vector2(0, 2), 3.7))
		p.face_shape("charge", G.capsule(a, b, 3.9))
		p.face_shape("charge", G.capsule(m + (a - m) * 0.45, m + (b - m) * 0.45, 1.6), Color("ff9a3d"), PuppetMesh.ROLE_INK, false)
		p.face_shape("hurt", G.capsule(m + Vector2(-4, -1), m + Vector2(4, 1), 2.4))
		p.face_shape("guard", G.capsule(m + (a - m) * 0.7 + Vector2(0, 2), m + (b - m) * 0.7 + Vector2(0, 2), 2.8))
		p.face_shape("happy", G.arc_band(m + Vector2(0, 2), 4.6, 1.12 * PI, 1.88 * PI, 2.8))
		p.face_shape("dizzy", G.stroke(G.spiral(m, 5.2), 1.6))
		p.face_shape("ko", G.circle(m, 5.4, 16))
		p.face_shape("ko", G.circle(m + Vector2(1, -1), 1.7, 8), PAPER, PuppetMesh.ROLE_INK, false)
	p.bone("hand_f", "", Vector2(35, -27))
	p.part("hand_f", G.circle(Vector2.ZERO, 9.5, 22), s, {"shade": ss, "shade_k": 0.34, "hi": sh, "hi_mode": "gloss",
		"gloss": [Vector2(-3, -4), 3.5, 2.2, -0.5]})


# ================================================================ Nous Girl (Hermes)
static func _hermes(p: Puppet) -> void:
	var hair := Color("1b1826")
	var hair_sh := Color("0f0d16")
	var skin := Color("fbefe6")
	var skin_sh := Color("e8c3b5")
	var dress := Color("2a2540")
	var dress_sh := Color("181526")
	var violet := Color("7b5cff")
	var gold := Color("ffd166")
	p.height = 88.0
	p.accent = Color("ffd166")
	p.info = {"hands": ["farm_f", "farm_b"], "kind": "girl"}
	var limb := {"shade": dress_sh, "shade_k": 0.0, "rim_w": 2.0}
	p.bone("hips", "", Vector2(0, -30))
	# legs: dark tights, gold winged sandals (talaria)
	for side: String in ["b", "f"]:
		var sx := -4.0 if side == "b" else 4.0
		var col := dress.darkened(0.12) if side == "b" else dress
		p.bone("leg_" + side, "hips", Vector2(sx, -1))
		p.part("leg_" + side, G.capsule(Vector2(0, 0), Vector2(0, 13), 4.6, 8), col, limb)
		p.bone("shin_" + side, "leg_" + side, Vector2(0, 13))
		p.part("shin_" + side, G.capsule(Vector2(0, 0), Vector2(0, 12), 4.0, 8), col, limb)
		p.part("shin_" + side, G.rrect(Rect2(-3.5, 11.5, 10.5, 5.5), 2.2), gold, {"shade_k": 0.4, "rim_w": 1.6})
		p.bone("wing_" + side, "shin_" + side, Vector2(-3, 10))
		var wing := G.smooth(PackedVector2Array([Vector2(0, 0), Vector2(-4, -6), Vector2(-6.5, -5), Vector2(-5, -2.5), Vector2(-7.5, -1), Vector2(-4, 1)]), 3)
		p.part("wing_" + side, wing, PAPER, {"shade_k": 0.0, "hi": gold, "hi_k": 0.3, "rim": false})
	# skirt
	p.bone("skirt", "hips", Vector2(0, -4))
	var skirt := G.round_corners(PackedVector2Array([Vector2(-11, 0), Vector2(11, 0), Vector2(17, 15), Vector2(-17, 15)]), 3.0, 3)
	p.part("skirt", skirt, dress, {"shade": dress_sh, "shade_k": 0.3, "rim_w": 2.5})
	p.flat("skirt", G.round_corners(PackedVector2Array([Vector2(-16.2, 12.2), Vector2(16.2, 12.2), Vector2(17, 15), Vector2(-17, 15)]), 0.8, 2), violet)
	# torso
	p.bone("torso", "hips", Vector2(0, -3))
	var tor := G.round_corners(PackedVector2Array([Vector2(-9, -20), Vector2(9, -20), Vector2(11, 1), Vector2(-11, 1)]), 4.0, 3)
	p.part("torso", tor, dress, {"shade": dress_sh, "shade_k": 0.22, "rim_w": 2.5})
	p.flat("torso", G.round_corners(PackedVector2Array([Vector2(-9, -20), Vector2(9, -20), Vector2(5.5, -11), Vector2(0, -7), Vector2(-5.5, -11)]), 1.5, 2), PAPER)
	p.flat("torso", G.stroke(PackedVector2Array([Vector2(-7.5, -18.5), Vector2(-4.2, -11.8), Vector2(0, -9), Vector2(4.2, -11.8), Vector2(7.5, -18.5)]), 1.3), violet)
	p.flat("torso", G.round_corners(PackedVector2Array([Vector2(0, -9), Vector2(-5, -12), Vector2(-5, -6), Vector2(0, -8), Vector2(5, -6), Vector2(5, -12)]), 1.2, 2), violet)
	# back arm (behind the torso)
	p.bone("arm_b", "torso", Vector2(-8, -17), 8.0, -1)
	p.part("arm_b", G.capsule(Vector2.ZERO, Vector2(0, 10), 3.7, 8), dress.darkened(0.12), limb)
	p.bone("farm_b", "arm_b", Vector2(0, 10))
	p.part("farm_b", G.capsule(Vector2.ZERO, Vector2(0, 8.5), 3.2, 8), skin.darkened(0.06), {"shade": skin_sh, "shade_k": 0.0, "rim_w": 1.6})
	p.part("farm_b", G.circle(Vector2(0, 10), 3.7, 12), skin.darkened(0.06), {"shade": skin_sh, "shade_k": 0.0, "rim": false})
	# head
	p.bone("head", "torso", Vector2(1, -20))
	p.bone("hair_back", "head", Vector2(0, -1), 0.0, -1)
	var hb := G.smooth(PackedVector2Array([Vector2(-21, -22), Vector2(-16, -37), Vector2(-4, -43), Vector2(10, -42), Vector2(20, -35),
		Vector2(24, -20), Vector2(23, -3), Vector2(19, 7), Vector2(9, 5), Vector2(-8, 5), Vector2(-18, 8), Vector2(-23, -4)]), 3)
	p.part("hair_back", hb, hair, {"shade": hair_sh, "shade_k": 0.25, "rim_w": 3.0})
	var face := G.smooth(PackedVector2Array([Vector2(-13, -25), Vector2(13, -27), Vector2(16, -13), Vector2(12, -4), Vector2(5, 1), Vector2(-3, -1), Vector2(-11, -7), Vector2(-14, -15)]), 3)
	p.part("head", face, skin, {"shade": skin_sh, "shade_k": 0.18, "rim_w": 2.2})
	p.face_bone = "head"
	_hermes_faces(p)
	p.bone("lock_b", "head", Vector2(-15, -17))
	p.part("lock_b", G.smooth(PackedVector2Array([Vector2(-3, -2), Vector2(3, -2), Vector2(2.5, 12), Vector2(-0.5, 22), Vector2(-4, 12)]), 3), hair, {"shade_k": 0.0, "rim_w": 1.8})
	p.bone("bangs", "head", Vector2.ZERO)
	var bangs := PackedVector2Array([Vector2(-19, -20), Vector2(-16, -34), Vector2(-5, -41), Vector2(10, -40), Vector2(19, -32), Vector2(21, -21),
		Vector2(17, -15), Vector2(14, -20), Vector2(10.5, -14.5), Vector2(6.5, -19), Vector2(2.5, -14), Vector2(-1.5, -18.5), Vector2(-5.5, -14),
		Vector2(-9.5, -18.5), Vector2(-13.5, -15), Vector2(-17, -18)])
	p.part("bangs", G.round_corners(bangs, 2.2, 2), hair, {"shade_k": 0.0, "rim_w": 2.4})
	# the signature jagged hair shine
	var shine := PackedVector2Array([Vector2(-15, -30), Vector2(-11, -33.5), Vector2(-9, -31.5), Vector2(-5, -35.5), Vector2(-2.5, -33), Vector2(2, -36),
		Vector2(5, -33.5), Vector2(9, -35.5), Vector2(11, -32.5), Vector2(15.5, -31), Vector2(17, -28.5), Vector2(12, -29), Vector2(9, -30.5),
		Vector2(5, -29.5), Vector2(1.5, -31), Vector2(-2.5, -29.5), Vector2(-6, -31), Vector2(-9.5, -28.5), Vector2(-13, -27.5)])
	p.flat("bangs", shine, Color(PAPER, 0.92))
	p.inked("bangs", G.arc_band(Vector2(1, -19), 21.5, 1.13 * PI, 1.87 * PI, 3.2), PAPER)
	p.bone("lock_f", "head", Vector2(17, -16))
	p.part("lock_f", G.smooth(PackedVector2Array([Vector2(-2.5, -2), Vector2(3.5, -2), Vector2(4, 12), Vector2(1, 23), Vector2(-2, 12)]), 3), hair, {"shade_k": 0.0, "rim_w": 1.8})
	# front arm
	p.bone("arm_f", "torso", Vector2(8, -17), -8.0)
	p.part("arm_f", G.capsule(Vector2.ZERO, Vector2(0, 10), 3.7, 8), dress, limb)
	p.bone("farm_f", "arm_f", Vector2(0, 10))
	p.part("farm_f", G.capsule(Vector2.ZERO, Vector2(0, 8.5), 3.2, 8), skin, {"shade": skin_sh, "shade_k": 0.0, "rim_w": 1.6})
	p.part("farm_f", G.circle(Vector2(0, 10), 3.7, 12), skin, {"shade": skin_sh, "shade_k": 0.0, "rim": false})
	# caduceus (only visible during staff moves)
	p.bone("staff", "farm_f", Vector2(0, 10))
	p.part("staff", G.rrect(Rect2(-1.7, -30, 3.4, 44), 1.6), gold, {"shade_k": 0.0, "rim_w": 1.2})
	for k in 4:
		var yy := -24.0 + k * 9.0
		p.flat("staff", G.stroke(PackedVector2Array([Vector2(-4, yy), Vector2(4, yy + 4.5)]), 1.8), violet if k % 2 == 0 else PAPER)
	p.part("staff", G.circle(Vector2(0, -32), 3.6, 12), gold, {"shade_k": 0.0, "rim": false})
	for sx: float in [-1.0, 1.0]:
		p.part("staff", G.smooth(PackedVector2Array([Vector2(0, -31), Vector2(sx * 9, -38), Vector2(sx * 11, -34), Vector2(sx * 6, -30)]), 2), PAPER, {"shade_k": 0.0, "rim": false})
	p.bones["staff"].visible = false
	# hair / cloth follow-through
	p.spring("lock_f", "r", 140.0, 7.0, 0.012, 0.004, 35.0)
	p.spring("lock_b", "r", 120.0, 6.0, 0.012, 0.004, 35.0)
	p.spring("hair_back", "r", 160.0, 9.0, 0.006, 0.0, 10.0)
	p.spring("skirt", "r", 180.0, 9.0, 0.008, 0.0, 14.0)
	p.spring("wing_f", "r", 220.0, 6.0, 0.0, 0.01, 30.0)
	p.spring("wing_b", "r", 220.0, 6.0, 0.0, 0.01, 30.0)


static func _hermes_faces(p: Puppet) -> void:
	var iris := Color("3b2f6b")
	var eyes := [[Vector2(8, -13), 3.3, 4.6, 5.4], [Vector2(-4.5, -13), 2.6, 4.2, 4.6]]
	for e: Array in eyes:
		var c: Vector2 = e[0]
		var rx: float = e[1]
		var ry: float = e[2]
		var lr: float = e[3]
		# idle: half-lidded cool gaze (as in the reference art)
		p.face_shape("idle", G.intersect(G.ellipse(c + Vector2(0, 0.6), rx, ry, 18), G.rect(Rect2(c.x - 8, c.y - 2.2, 16, 12)))[0], iris)
		p.face_shape("idle", G.arc_band(c + Vector2(0, 0.6), lr, 1.08 * PI, 1.92 * PI, 2.2))
		p.face_shape("idle", G.stroke(PackedVector2Array([c + Vector2(-lr * 0.95, -1.5), c + Vector2(lr * 0.95, -1.2)]), 2.0))
		p.face_shape("idle", G.circle(c + Vector2(1.0, 0.4), 1.1, 8), PAPER, PuppetMesh.ROLE_INK, false)
		# attack: sharp, angled
		p.face_shape("attack", G.intersect(G.ellipse(c + Vector2(0.4, 0.8), rx, ry * 0.85, 18), G.rect(Rect2(c.x - 8, c.y - 2.5, 16, 12)))[0], iris)
		var inner_low := c.x > 0.0  # brows angle down toward the nose
		p.face_shape("attack", G.stroke(PackedVector2Array([c + Vector2(-lr, -2.2 if inner_low else -4.4), c + Vector2(lr, -4.4 if inner_low else -2.2)]), 2.3))
		p.face_shape("attack", G.circle(c + Vector2(1.4, 0.3), 1.0, 8), PAPER, PuppetMesh.ROLE_INK, false)
		# charge: wide, shiny
		p.face_shape("charge", G.ellipse(c, rx, ry, 18), iris)
		p.face_shape("charge", G.arc_band(c, lr, 1.1 * PI, 1.9 * PI, 2.2))
		p.face_shape("charge", G.star(c + Vector2(1.2, -1.2), 2.4, 0.7), PAPER, PuppetMesh.ROLE_INK, false)
		p.face_shape("charge", G.circle(c + Vector2(-1.2, 2.0), 0.8, 6), PAPER, PuppetMesh.ROLE_INK, false)
		# ko: tiny pupils in white eyes
		p.face_shape("ko", G.ellipse(c, rx + 0.6, ry + 0.4, 18), PAPER, PuppetMesh.ROLE_FILL)
		p.face_shape("ko", G.arc_band(c, lr + 0.4, 0.0, TAU, 1.4, 24))
		p.face_shape("ko", G.circle(c, 1.2, 8))
		# closed / squint variants
		p.face_shape("blink", G.arc_band(c + Vector2(0, -2.5), lr * 0.9, 0.2 * PI, 0.8 * PI, 2.0))
		p.face_shape("happy", G.arc_band(c + Vector2(0, 2.0), lr * 0.85, 1.15 * PI, 1.85 * PI, 2.2))
		p.face_shape("guard", G.intersect(G.ellipse(c, rx, ry, 18), G.rect(Rect2(c.x - 8, c.y - 1.0, 16, 3.2)))[0], iris)
		p.face_shape("guard", G.stroke(PackedVector2Array([c + Vector2(-lr, -1.2), c + Vector2(lr, -1.0)]), 2.3))
		p.face_shape("dizzy", G.stroke(G.spiral(c, lr * 0.9), 1.3))
	# mouths
	p.face_shape("idle", G.stroke(PackedVector2Array([Vector2(3.5, -3.5), Vector2(6.5, -3.8)]), 1.4))
	p.face_shape("blink", G.stroke(PackedVector2Array([Vector2(3.5, -3.5), Vector2(6.5, -3.8)]), 1.4))
	p.face_shape("guard", G.stroke(PackedVector2Array([Vector2(3.0, -3.6), Vector2(7.0, -3.6)]), 1.6))
	p.face_shape("attack", G.round_corners(PackedVector2Array([Vector2(2.5, -4.6), Vector2(8.0, -4.6), Vector2(6.0, -1.6), Vector2(4.0, -1.8)]), 0.8, 2))
	p.face_shape("attack", PackedVector2Array([Vector2(6.6, -4.4), Vector2(7.6, -4.4), Vector2(7.0, -3.0)]), PAPER, PuppetMesh.ROLE_INK, false)
	p.face_shape("charge", G.ellipse(Vector2(5, -3.4), 2.0, 1.4, 10))
	p.face_shape("happy", G.arc_band(Vector2(5, -6.5), 3.6, 0.2 * PI, 0.8 * PI, 1.6))
	p.face_shape("happy", G.stroke(PackedVector2Array([Vector2(-8, -7.5), Vector2(-5, -8.5)]), 1.0), Color("f29a9a"))
	p.face_shape("happy", G.stroke(PackedVector2Array([Vector2(10, -7.5), Vector2(13, -8.5)]), 1.0), Color("f29a9a"))
	p.face_shape("ko", G.ellipse(Vector2(5, -3.2), 1.8, 2.4, 10))
	p.face_shape("dizzy", G.stroke(PackedVector2Array([Vector2(2, -3.4), Vector2(3.5, -4.6), Vector2(5, -3.4), Vector2(6.5, -4.6), Vector2(8, -3.4)]), 1.2))
	for c: Vector2 in [Vector2(8, -13), Vector2(-4.5, -13)]:
		p.face_shape("hurt", G.stroke(PackedVector2Array([c + Vector2(-3.5 * signf(c.x - 2), -3.5), c + Vector2(2.5 * signf(c.x - 2), 0), c + Vector2(-3.5 * signf(c.x - 2), 3.5)]), 2.0))
	p.face_shape("hurt", G.round_corners(PackedVector2Array([Vector2(2.5, -5), Vector2(8, -5.5), Vector2(7, -1.5), Vector2(3.5, -1.5)]), 1.0, 2))


# ================================================================ Jollybot (Muse)
static func _jolly(p: Puppet) -> void:
	var fur := Color("ecd9c2")
	var fur_sh := Color("c9ad90")
	var fur_hi := Color("fbf1e4")
	var peach := Color("f7dcc8")
	var phones := Color("24252c")
	p.height = 82.0
	p.accent = Color("0082fb")
	p.info = {"hands": ["arm_f", "arm_b"], "kind": "jolly"}
	p.bone("arm_b", "", Vector2(-27, -42), 14.0)
	p.part("arm_b", G.capsule(Vector2.ZERO, Vector2(0, 24), 7.0, 10), fur.darkened(0.08), {"fur": 1.2, "fur_spacing": 5.5, "seed": 11, "shade": fur_sh, "shade_k": 0.3})
	for side: String in ["b", "f"]:
		var sx := -13.0 if side == "b" else 13.0
		p.bone("foot_" + side, "", Vector2(sx, -5))
		p.part("foot_" + side, G.ellipse(Vector2.ZERO, 10.5, 6.5, 20), fur.darkened(0.05 if side == "b" else 0.0), {"fur": 1.2, "fur_spacing": 5.0, "seed": 13, "shade": fur_sh, "shade_k": 0.45})
	p.bone("body", "", Vector2.ZERO)
	var bean := G.superellipse(Vector2(0, -42), 34, 40, 2.8, 56, 2.05)
	p.part("body", bean, fur, {"fur": 2.0, "fur_spacing": 7.5, "seed": 5, "shade": fur_sh, "shade_k": 0.26, "hi": fur_hi, "hi_k": 0.14})
	var panel := G.rrect(Rect2(-18, -66, 42, 31), 13.0, 6)
	p.part("body", panel, peach, {"outer": false, "line": false, "shade": Color("e9c0a8"), "shade_k": 0.22, "hi": Color("fff1e6"), "hi_k": 0.2, "rim": false})
	p.flat("body", G.ellipse(Vector2(-11, -45), 5.6, 3.6, 16), Color(Color("f29a9a"), 0.6))
	p.flat("body", G.ellipse(Vector2(17, -45), 5.6, 3.6, 16), Color(Color("f29a9a"), 0.6))
	p.face_bone = "body"
	for ex: float in [-4.5, 11.0]:
		var c := Vector2(ex, -52)
		p.face_shape("idle", G.circle(c, 3.4, 14))
		p.face_shape("idle", G.circle(c + Vector2(1.0, -1.0), 0.9, 6), PAPER, PuppetMesh.ROLE_INK, false)
		p.face_shape("blink", G.stroke(PackedVector2Array([c + Vector2(-3, 0.5), c + Vector2(3, 0.5)]), 1.9))
		p.face_shape("attack", G.ellipse(c, 2.6, 3.9, 14))
		p.face_shape("charge", G.circle(c, 3.6, 14))
		p.face_shape("charge", G.star(c + Vector2(0.9, -0.9), 2.2, 0.6), PAPER, PuppetMesh.ROLE_INK, false)
		p.face_shape("guard", G.stroke(PackedVector2Array([c + Vector2(-3, 0), c + Vector2(3, 0)]), 2.3))
		p.face_shape("happy", G.arc_band(c + Vector2(0, 2), 3.6, 1.15 * PI, 1.85 * PI, 2.0))
		p.face_shape("dizzy", G.stroke(G.spiral(c, 3.8), 1.3))
		p.face_shape("ko", G.circle(c, 4.0, 14))
		p.face_shape("ko", G.circle(c, 1.4, 8), PAPER, PuppetMesh.ROLE_INK, false)
	p.face_shape("hurt", G.stroke(PackedVector2Array([Vector2(-7, -55), Vector2(-2.5, -52), Vector2(-7, -49)]), 2.0))
	p.face_shape("hurt", G.stroke(PackedVector2Array([Vector2(13.5, -55), Vector2(9, -52), Vector2(13.5, -49)]), 2.0))
	var smile := G.arc_band(Vector2(3.2, -48.5), 3.0, 0.2 * PI, 0.8 * PI, 1.5)
	for e: String in ["idle", "blink", "charge"]:
		p.face_shape(e, smile)
	p.face_shape("happy", G.arc_band(Vector2(3.2, -49.5), 4.2, 0.12 * PI, 0.88 * PI, 1.8))
	p.face_shape("attack", G.stroke(PackedVector2Array([Vector2(0.5, -46.5), Vector2(6, -46.5)]), 1.6))
	p.face_shape("guard", G.stroke(PackedVector2Array([Vector2(1, -46.5), Vector2(5.5, -46.5)]), 1.6))
	p.face_shape("hurt", G.stroke(PackedVector2Array([Vector2(0, -46), Vector2(1.6, -47.2), Vector2(3.2, -46), Vector2(4.8, -47.2), Vector2(6.4, -46)]), 1.3))
	p.face_shape("dizzy", G.stroke(PackedVector2Array([Vector2(0, -46), Vector2(1.6, -47.2), Vector2(3.2, -46), Vector2(4.8, -47.2), Vector2(6.4, -46)]), 1.3))
	p.face_shape("ko", G.ellipse(Vector2(3.2, -46), 1.8, 2.4, 10))
	# headphones (music is Jollybot's whole moveset)
	p.bone("phones", "body", Vector2(1, -50))
	p.part("phones", G.arc_band(Vector2(0, 3), 37.5, 1.07 * PI, 1.93 * PI, 5.5, 24), phones, {"shade_k": 0.0, "hi": Color("44464f"), "hi_k": 0.35, "rim_w": 2.0})
	for sx: float in [-1.0, 1.0]:
		p.part("phones", G.rrect(Rect2(-6 + sx * 36.5, -10, 12, 21), 4.5), phones, {"shade": Color("15161b"), "shade_k": 0.3,
			"hi": Color("5a5c66"), "hi_mode": "gloss", "gloss": [Vector2(sx * 36.5 - 2, -5), 2.5, 4.0, 0.0], "rim_w": 2.0})
	p.spring("phones", "y", 220.0, 11.0, 0.0, 0.003, 4.0)
	p.bone("arm_f", "", Vector2(27, -42), -14.0)
	p.part("arm_f", G.capsule(Vector2.ZERO, Vector2(0, 24), 7.0, 10), fur, {"fur": 1.2, "fur_spacing": 5.5, "seed": 12, "shade": fur_sh, "shade_k": 0.3, "hi": fur_hi, "hi_k": 0.15})
	p.bone("brush", "arm_f", Vector2(0, 25))
	p.part("brush", G.rrect(Rect2(-1.8, -14, 3.6, 22), 1.6), Color("b07a4a"), {"shade_k": 0.0, "rim": false})
	p.part("brush", G.rrect(Rect2(-2.6, 7, 5.2, 4), 1.0), Color("c9ccd3"), {"shade_k": 0.0, "rim": false})
	p.part("brush", G.smooth(PackedVector2Array([Vector2(-3, 11), Vector2(3, 11), Vector2(2.5, 17), Vector2(0, 22), Vector2(-2.5, 17)]), 3), Color("0082fb"), {"shade_k": 0.0, "rim": false})
	p.bones["brush"].visible = false
	p.spring("arm_b", "r", 160.0, 8.0, 0.01, 0.004, 18.0)
	p.spring("arm_f", "r", 160.0, 8.0, 0.01, 0.004, 18.0)
