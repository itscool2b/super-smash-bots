class_name PuppetAnims
extends RefCounted
## Builds each mascot's AnimationLibrary in code (ART_DIRECTION.md sections 7-8).
##
## A pose is {bone: [rot_deg, dx, dy, sx, sy]} relative to the bone's rest pose (trailing values
## may be omitted; bones not listed are at rest). A clip is {len (frames), loop, keys:
## [[frame, pose, ease], ...], show: [prop bones visible for the whole clip]}.
## Attack clips are generated from the move frame data in FighterData: anticipation [0, s),
## contact [s, e] with the striking part ON the hitbox, follow-through (e, len].

const CH := {"r": "rotation", "p": "position", "s": "scale"}
const SNAP := 0.35  # ease for the anticipation -> contact key (fast)
const SMOOTH := -1.8

static func build(p: Puppet, make_lib: bool) -> Dictionary:
	var specs := specs_for(p)
	var chans := {}
	var vis := {}
	for bn: String in p.bones:
		chans[bn] = {"r": false, "p": false, "s": false}
	for cn: String in specs:
		for vb: String in specs[cn].get("show", []):
			vis[vb] = true
		for k: Array in specs[cn].keys:
			var pose: Dictionary = k[1]
			for bn: String in pose:
				if bn == "_vis":
					for vb: String in pose._vis:
						vis[vb] = true
					continue
				if not chans.has(bn):
					continue  # shared blob clips mention Grok-only bones (seam, jet)
				var v: Array = pose[bn]
				if v.size() >= 1:
					chans[bn].r = true
				if v.size() >= 3:
					chans[bn].p = true
				if v.size() >= 5:
					chans[bn].s = true
	var lib: AnimationLibrary = null
	if make_lib:
		lib = AnimationLibrary.new()
		for cn: String in specs:
			lib.add_animation(cn, _make(p, specs[cn], chans, vis))
	return {"lib": lib, "channels": chans, "specs": specs}


static func _make(p: Puppet, spec: Dictionary, chans: Dictionary, vis: Dictionary) -> Animation:
	var a := Animation.new()
	var frames := float(spec.len)
	a.length = frames / 60.0
	var loop: bool = spec.get("loop", false)
	a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var keys: Array = spec.keys
	keys.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	for bn: String in chans:
		for ch: String in ["r", "p", "s"]:
			if not chans[bn][ch]:
				continue
			var tr := a.add_track(Animation.TYPE_VALUE)
			a.track_set_path(tr, NodePath("%s:%s" % [p.paths[bn], CH[ch]]))
			a.track_set_interpolation_type(tr, Animation.INTERPOLATION_LINEAR)
			a.value_track_set_update_mode(tr, Animation.UPDATE_CONTINUOUS)
			var last_f := -1.0
			for k: Array in keys:
				var f := minf(float(k[0]), frames)
				if f <= last_f:
					continue
				last_f = f
				a.track_insert_key(tr, f / 60.0, _val(p, bn, ch, k[1]), k[2] if k.size() > 2 else SMOOTH)
			if loop and last_f < frames:
				a.track_insert_key(tr, a.length, _val(p, bn, ch, keys[0][1]), 1.0)
	var shown: Array = spec.get("show", [])
	for vb: String in vis:
		var tr := a.add_track(Animation.TYPE_VALUE)
		a.track_set_path(tr, NodePath("%s:visible" % p.paths[vb]))
		a.value_track_set_update_mode(tr, Animation.UPDATE_DISCRETE)
		var cur: bool = vb in shown
		var last_f := -1.0
		for k: Array in keys:
			var f := minf(float(k[0]), frames)
			if f <= last_f:
				continue
			last_f = f
			var pv: Dictionary = k[1].get("_vis", {})
			if pv.has(vb):
				cur = pv[vb]
			elif not (vb in shown) and f == 0.0:
				cur = false
			a.track_insert_key(tr, f / 60.0, cur)
	return a


static func _val(p: Puppet, bn: String, ch: String, pose: Dictionary) -> Variant:
	var r: Array = p.rest[bn]
	var v: Array = pose.get(bn, [])
	match ch:
		"r":
			return r[1] + deg_to_rad(v[0] if v.size() > 0 else 0.0)
		"p":
			return r[0] + (Vector2(v[1], v[2]) if v.size() > 2 else Vector2.ZERO)
		_:
			return Vector2(v[3], v[4]) if v.size() > 4 else Vector2.ONE


# ================================================================ helpers
static func K(f: float, pose: Dictionary, ease := SMOOTH) -> Array:
	return [f, pose, ease]


static func merge(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := a.duplicate(true)
	for k: String in b:
		out[k] = b[k]
	return out


## Rest position of a bone's origin in puppet (Flip) space.
static func rest_global(p: Puppet, bn: String) -> Vector2:
	return rest_xform(p, bn).origin


static func rest_xform(p: Puppet, bn: String) -> Transform2D:
	var t := Transform2D.IDENTITY
	var cur := bn
	while cur != "":
		var r: Array = p.rest[cur]
		t = Transform2D(r[1], r[0]) * t
		cur = p.parent_of[cur]
	return t


## [rot, dx, dy] that rotates a bone (pivot at its origin) by `deg` around point `c`
## (given relative to the bone's pivot, in its parent's space).
static func about(deg: float, c: Vector2) -> Array:
	var off := c - c.rotated(deg_to_rad(deg))
	return [deg, off.x, off.y]


## Rotation offset (degrees, relative to rest) that points a limb whose rest direction is +y
## toward `target` (puppet space).
static func aim(p: Puppet, bn: String, target: Vector2) -> float:
	var t := rest_xform(p, bn)
	var d := target - t.origin
	var parent_rot := t.get_rotation() - (p.rest[bn][1] as float)
	return rad_to_deg(wrapf(d.angle() - PI / 2 - parent_rot - (p.rest[bn][1] as float), -PI, PI))


static func first_hit(mv: Dictionary) -> Dictionary:
	var wins: Array = mv.get("win", [])
	if wins.is_empty() or (wins[0].hits as Array).is_empty():
		return {}
	return wins[0].hits[0]


## [s, e] contact frames for a move (active window, projectile release, dash...).
static func contact(mv: Dictionary) -> Vector2i:
	var kind: String = mv.get("kind", "normal")
	match kind:
		"charge":
			return Vector2i(mv.proj_f, mv.proj_f + 2)
		"projectile":
			if mv.has("proj_f"):
				return Vector2i(mv.proj_f, mv.proj_f + 3)
			return Vector2i(mv.proj_s, mv.proj_e)
		"dash":
			return Vector2i(mv.dash.s, mv.dash.e)
		"recover":
			return Vector2i(mv.recover.s, mv.recover.e)
		"teleport":
			return Vector2i(mv.teleport.f, mv.teleport.f + 3)
		"counter":
			return Vector2i(mv.counter.s, mv.counter.e)
		"slam":
			return Vector2i(mv.slam.land, mv.slam.land + 5)
	var wins: Array = mv.get("win", [])
	if wins.is_empty():
		return Vector2i(6, 9)
	return Vector2i(wins[0].s, wins[wins.size() - 1].e)


## The standard attack timeline: start, anticipation, contact, hold, follow-through, settle.
static func strike(mv: Dictionary, pre: Dictionary, antic: Dictionary, hit: Dictionary, hold: Dictionary, follow: Dictionary, extra := {}) -> Dictionary:
	var L: int = mv.len
	var ce := contact(mv)
	var s := ce.x
	var e := mini(ce.y, L - 2)
	var a := maxi(1, s - maxi(1, int(s * 0.3)))
	if s <= 1:
		a = 0
	var ft := e + clampi(int((L - e) * 0.3), 2, 7)
	var keys := [K(0, pre)]
	if a > 0:
		keys.append(K(a, antic, SNAP if a == s - 1 else SMOOTH))
	if s - 1 > a:
		keys.append(K(s - 1, antic, SNAP))
	keys.append(K(s, hit, -1.4))
	if e > s:
		keys.append(K(e, hold, -1.4))
	if ft < L - 1:
		keys.append(K(ft, follow))
	keys.append(K(L, {}))
	var spec := {"len": L, "keys": keys}
	spec.merge(extra, true)
	return spec


static func specs_for(p: Puppet) -> Dictionary:
	var data := FighterData.get_data(p.id)
	match p.info.get("kind", "blob"):
		"crab": return _crab(p, data)
		"girl": return _girl(p, data)
		"jolly": return _jolly(p, data)
	return _blob(p, data)


# ================================================================ Claw'd
static func _crab(p: Puppet, data: Dictionary) -> Dictionary:
	var c := 7.0
	var h := c * 0.5
	var L4 := ["leg_1", "leg_2", "leg_3", "leg_4"]
	var claws := func(dy: float, dxf := 0.0, dxb := 0.0) -> Dictionary:
		return {"claw_f": [0, dxf, dy], "claw_b": [0, dxb, dy]}
	var open := {"jaw_ft": [0, 0, -h], "jaw_fb": [0, 0, h], "jaw_bt": [0, 0, -h], "jaw_bb": [0, 0, h]}
	var legs_up := {}
	for l: String in L4:
		legs_up[l] = [0, 0, -h]
	var sp := {}
	sp.idle = {"len": 72, "loop": true, "keys": [K(0, {}), K(18, {"body": [0, 0, -h]}), K(36, merge(claws.call(-c), {"body": [0, 0, -h]})),
		K(44, merge(merge(claws.call(-c), {"body": [0, 0, -h]}), {"jaw_ft": [0, 0, -h], "jaw_fb": [0, 0, h]})),
		K(50, merge(claws.call(-c), {"body": [0, 0, -h]})), K(56, {"body": [0, 0, 0]})]}
	sp.run = {"len": 16, "loop": true, "keys": [
		K(0, merge({"leg_1": [0, 0, -c], "leg_3": [0, 0, -c]}, claws.call(0, h, h)), 1.0),
		K(4, merge({"body": [0, 0, h]}, claws.call(h, 0, 0)), 1.0),
		K(8, merge({"leg_2": [0, 0, -c], "leg_4": [0, 0, -c]}, claws.call(0, -h, -h)), 1.0),
		K(12, merge({"body": [0, 0, h]}, claws.call(h, 0, 0)), 1.0)]}
	sp.jump = {"len": 10, "keys": [K(0, merge(claws.call(-h), legs_up)), K(4, claws.call(-c * 2, h, -h)), K(10, claws.call(-c * 2, h, -h))]}
	sp.airjump = {"len": 18, "keys": [K(0, merge(claws.call(-c), legs_up)), K(9, merge(claws.call(0, c, -c), legs_up)), K(18, claws.call(-c))]}
	sp.fall = {"len": 16, "loop": true, "keys": [K(0, claws.call(-c * 2)), K(8, merge(claws.call(-c), {"leg_1": [0, 0, h], "leg_4": [0, 0, h]}))]}
	sp.land = {"len": 6, "keys": [K(0, merge({"body": [0, 0, h]}, claws.call(h, h, -h))), K(3, {"body": [0, 0, h]}), K(6, {})]}
	sp.shield = {"len": 24, "loop": true, "keys": [K(0, merge({"body": [0, 0, h]}, claws.call(-c, -c, c))), K(12, merge({"body": [0, 0, h]}, claws.call(-c - h, -c, c)))]}
	sp.roll = {"len": 26, "keys": [K(0, claws.call(h, -h, h)), K(3, merge(claws.call(0, -c * 2, c * 2), legs_up)), K(17, merge(claws.call(0, -c * 2, c * 2), legs_up)), K(26, {})]}
	sp.spotdodge = {"len": 22, "keys": [K(0, {}), K(2, merge({"body": [0, 0, c]}, claws.call(c, -c, c))), K(16, merge({"body": [0, 0, c]}, claws.call(c, -c, c))), K(22, {})]}
	sp.airdodge = {"len": 30, "keys": [K(0, {}), K(2, merge(claws.call(0, -c * 2, c * 2), legs_up)), K(20, merge(claws.call(0, -c * 2, c * 2), legs_up)), K(30, {})]}
	sp.hurt = {"len": 18, "keys": [K(0, merge(merge({"body": [0, -h, 0]}, claws.call(-c * 2, c, -c)), open)), K(4, merge(merge({"body": [0, -h, 0]}, claws.call(-c * 2, c, -c)), open)), K(18, {})]}
	sp.tumble = {"len": 16, "loop": true, "keys": [K(0, merge(merge(claws.call(-c * 2, c, -c), open), legs_up)), K(8, merge(claws.call(c, -c, c), open))]}
	sp.helpless = {"len": 24, "loop": true, "keys": [K(0, merge(claws.call(c), open)), K(12, merge(claws.call(c + h), {"leg_2": [0, 0, h], "leg_3": [0, 0, h]}))]}
	sp.dizzy = {"len": 30, "loop": true, "keys": [K(0, merge({"body": [0, -h, 0]}, claws.call(c))), K(15, merge({"body": [0, h, 0]}, claws.call(c)))]}
	sp.revive = {"len": 40, "loop": true, "keys": [K(0, claws.call(-c)), K(20, merge(claws.call(-c * 2), open))]}
	sp.intro = {"len": 48, "keys": [K(0, merge({"body": [0, 0, -c * 3]}, claws.call(-c * 2)), 1.0), K(8, {}), K(10, {"body": [0, 0, h]}), K(14, {}),
		K(20, merge(claws.call(-c), open)), K(24, claws.call(-c)), K(28, merge(claws.call(-c), open)), K(32, claws.call(-c)), K(48, {})]}
	sp.victory = {"len": 90, "keys": [K(0, {}), K(8, {"leg_1": [0, 0, -c], "leg_3": [0, 0, -c]}), K(16, {"leg_2": [0, 0, -c], "leg_4": [0, 0, -c]}),
		K(24, {"leg_1": [0, 0, -c], "leg_3": [0, 0, -c]}), K(32, merge(claws.call(-c * 2, h, -h), open)), K(44, merge(claws.call(-c * 2 - h, h, -h), {"body": [0, 0, -h]})),
		K(56, merge(merge(claws.call(-c * 3, c, -c), {"body": [0, 0, -h]}), open)), K(90, merge(merge(claws.call(-c * 3, c, -c), {"body": [0, 0, -h]}), open))]}
	sp.clap = {"len": 32, "loop": true, "keys": [K(0, claws.call(-c, -c, c)), K(8, claws.call(-c, -c * 2, c * 2)), K(16, claws.call(-c, -c, c)), K(24, claws.call(-c, -c * 2, c * 2))]}
	# attacks: the front claw lands on the hitbox (its 2x2 box centre sits 7 px out from the bone)
	var cf := rest_global(p, "claw_f") + Vector2(7, 0)
	var cb := rest_global(p, "claw_b") + Vector2(-7, 0)
	var to_hit := func(mv: Dictionary, which := "f") -> Array:
		var hd := first_hit(mv)
		if hd.is_empty():
			return [0, c * 2, 0]
		var hp: Vector2 = hd.p
		var d: Vector2 = hp - (cf if which == "f" else cb)
		return [0, d.x, d.y]
	var mv: Dictionary = data.moves
	var hf: Array = to_hit.call(mv.jab)
	sp.jab = strike(mv.jab, {}, merge({"claw_f": [0, -h, 0], "body": [0, -h, 0]}, open), {"claw_f": hf, "body": [0, h, 0]}, {"claw_f": hf}, {"claw_f": [0, hf[1] * 0.5, 0]})
	hf = to_hit.call(mv.side)
	sp.side = strike(mv.side, {}, merge({"claw_f": [0, -c, -h], "claw_b": [0, -h, -h], "body": [0, -c, 0]}, open), {"claw_f": hf, "claw_b": [0, c, 0], "body": [0, h, 0]},
		{"claw_f": [0, hf[1] + h, hf[2]], "body": [0, h, 0]}, {"claw_f": [0, hf[1] * 0.4, 0]})
	var up_t: Vector2 = first_hit(mv.up).p
	var ufa := up_t + Vector2(8, 0) - cf
	var uba := up_t + Vector2(-8, 0) - cb
	sp.up = strike(mv.up, {}, merge(merge({"body": [0, 0, h]}, claws.call(h)), open), {"claw_f": [0, ufa.x, ufa.y], "claw_b": [0, uba.x, uba.y], "body": [0, 0, -c]},
		{"claw_f": [0, ufa.x, ufa.y - h], "claw_b": [0, uba.x, uba.y - h], "body": [0, 0, -c]}, claws.call(-c))
	var dfa := (first_hit(mv.down).p as Vector2) - cf
	var dba := Vector2(-(first_hit(mv.down).p as Vector2).x, (first_hit(mv.down).p as Vector2).y) - cb
	sp.down = strike(mv.down, {}, merge({"body": [0, 0, h]}, claws.call(-h, -h, h)), {"claw_f": [0, dfa.x, dfa.y], "claw_b": [0, dba.x, dba.y], "body": [0, 0, c]},
		{"claw_f": [0, dfa.x + h, dfa.y], "claw_b": [0, dba.x - h, dba.y], "body": [0, 0, c]}, {"body": [0, 0, h]})
	sp.nair = strike(mv.nair, {}, merge(claws.call(0, -h, h), legs_up), merge(claws.call(0, c, -c), legs_up), merge(claws.call(0, c + h, -c - h), legs_up), claws.call(0, h, -h))
	var dair_legs := {}
	for l: String in L4:
		dair_legs[l] = [0, 0, c]
	sp.down_air = strike(mv.down_air, {}, merge(merge({"body": [0, 0, -h]}, legs_up), claws.call(-c)), merge(merge({"body": [0, 0, -h]}, dair_legs), claws.call(-c * 2, h, -h)),
		merge(merge({"body": [0, 0, -h]}, dair_legs), claws.call(-c * 2, h, -h)), claws.call(-c))
	var sn: Dictionary = mv.special_n
	sp.special_n = {"len": sn.len, "keys": [K(0, {}), K(4, merge({"claw_f": [0, -c * 2, -h], "claw_b": [0, c * 2, -h]}, open)),
		K(sn.charge_f, merge({"claw_f": [0, -c * 2 - h, -h], "claw_b": [0, c * 2 + h, -h], "body": [0, 0, h]}, open), SNAP),
		K(sn.proj_f, {"claw_f": [0, c * 2, -h], "claw_b": [0, c, 0], "body": [0, h, 0]}), K(sn.proj_f + 8, {"claw_f": [0, c, 0]}), K(sn.len, {})]}
	sp.special_s = strike(mv.special_s, {}, merge({"claw_f": [0, -c * 2, -c], "body": [0, -h, 0]}, open), {"claw_f": [0, c * 2 + h, -h], "body": [0, h, 0]},
		{"claw_f": [0, c * 2 + h, 0]}, {"claw_f": [0, c, 0]})
	sp.special_u = {"len": mv.special_u.len, "keys": [K(0, {}), K(4, merge({"body": [0, 0, h]}, claws.call(h))), K(6, merge(claws.call(-c * 3, -c, c), open), SNAP),
		K(27, merge(claws.call(-c * 3, -c, c), open)), K(30, merge(claws.call(-c * 4, -h, h), legs_up)), K(34, claws.call(-c * 4, -h, h)), K(46, claws.call(-c))]}
	var sd: Dictionary = mv.special_d
	var cross := {"claw_f": [0, -c * 3, -h], "claw_b": [0, c * 3, -h]}
	sp.special_d = {"len": sd.len, "keys": [K(0, {}), K(sd.counter.s, cross, SNAP), K(sd.counter.e, merge(cross, {"body": [0, 0, h]})), K(sd.len, {})]}
	sp.counter_hit = {"len": 17, "keys": [K(0, merge(cross, open)), K(3, merge({"claw_f": [0, c * 3, -h], "body": [0, c, 0]}, {"jaw_bt": [0, 0, -h], "jaw_bb": [0, 0, h]}), SNAP),
		K(8, {"claw_f": [0, c * 3, -h], "body": [0, h, 0]}), K(17, {})]}
	return sp


# ================================================================ Dot and Grok Bot (body + floating hands)
static func _blob(p: Puppet, data: Dictionary) -> Dictionary:
	var dot := p.id == "dot"
	var hf0 := rest_global(p, "hand_f")
	var hb0 := rest_global(p, "hand_b")
	# body scale keeps the base planted: Dot pivots at its feet, Grok at its centre
	var bs := func(sx: float, sy: float, rot := 0.0, dx := 0.0, dy := 0.0) -> Array:
		var lift := 0.0 if dot else 33.0 * (1.0 - sy)
		return [rot, dx, dy + lift, sx, sy]
	var hands := func(fx: float, fy: float, bx: float, by: float) -> Dictionary:
		return {"hand_f": [0, fx, fy], "hand_b": [0, bx, by]}
	var at := func(bn: String, target: Vector2) -> Array:
		var d := target - (hf0 if bn == "hand_f" else hb0)
		return [0, d.x, d.y]
	var sp := {}
	sp.idle = {"len": 72, "loop": true, "keys": [K(0, merge({"body": bs.call(1.0, 1.0)}, hands.call(0, 0, 0, 0))),
		K(24, merge({"body": bs.call(1.03, 0.97)}, hands.call(1, -3, -1, 2))), K(48, merge({"body": bs.call(0.985, 1.02)}, hands.call(-1, 2, 1, -3)))]}
	if dot:
		sp.run = {"len": 20, "loop": true, "keys": [K(0, merge({"body": bs.call(1.1, 0.9, 6)}, hands.call(-6, 2, 6, -2)), 0.6),
			K(5, merge({"body": bs.call(0.94, 1.08, 8, 0, -8)}, hands.call(4, -5, -4, 3)), 1.6), K(10, merge({"body": bs.call(1.1, 0.9, 6)}, hands.call(6, 2, -6, -2)), 0.6),
			K(15, merge({"body": bs.call(0.94, 1.08, 8, 0, -8)}, hands.call(-4, 3, 4, -5)), 1.6)]}
	else:
		sp.run = {"len": 18, "loop": true, "keys": [K(0, merge({"body": bs.call(1.06, 0.94), "seam": [0]}, hands.call(-6, 3, 6, -3)), 1.0),
			K(5, merge({"body": bs.call(0.96, 1.05, 0, 0, -6), "seam": [120]}, hands.call(4, -4, -4, 3)), 1.0),
			K(9, merge({"body": bs.call(1.06, 0.94), "seam": [180]}, hands.call(6, 3, -6, -3)), 1.0),
			K(14, merge({"body": bs.call(0.96, 1.05, 0, 0, -6), "seam": [300]}, hands.call(-4, 3, 4, -4)), 1.0),
			K(18, merge({"body": bs.call(1.06, 0.94), "seam": [360]}, hands.call(-6, 3, 6, -3)), 1.0)]}
	sp.jump = {"len": 10, "keys": [K(0, merge({"body": bs.call(0.88, 1.14)}, hands.call(2, 6, -2, 6))), K(5, merge({"body": bs.call(0.96, 1.05)}, hands.call(6, -10, -6, -10))),
		K(10, merge({"body": bs.call(1.0, 1.0)}, hands.call(6, -12, -6, -12)))]}
	sp.airjump = {"len": 18, "keys": [K(0, merge({"body": bs.call(0.9, 1.1)}, hands.call(8, -4, -8, -4))), K(9, merge({"body": bs.call(1.06, 0.95)}, hands.call(12, 0, -12, 0))),
		K(18, hands.call(6, -10, -6, -10))]}
	sp.fall = {"len": 16, "loop": true, "keys": [K(0, merge({"body": bs.call(0.97, 1.04)}, hands.call(4, -14, -4, -12))), K(8, merge({"body": bs.call(0.97, 1.04)}, hands.call(6, -10, -6, -15)))]}
	sp.land = {"len": 6, "keys": [K(0, merge({"body": bs.call(1.18, 0.82)}, hands.call(6, 8, -6, 8))), K(3, {"body": bs.call(1.06, 0.95)}), K(6, {})]}
	var guard_pose := merge({"body": bs.call(1.05, 0.95, -4)}, {"hand_f": at.call("hand_f", Vector2(24, -34)), "hand_b": at.call("hand_b", Vector2(16, -22))})
	sp.shield = {"len": 24, "loop": true, "keys": [K(0, guard_pose), K(12, merge(guard_pose, {"body": bs.call(1.06, 0.94, -4)}))]}
	var tuck := merge({"body": bs.call(0.86, 0.86)}, {"hand_f": at.call("hand_f", Vector2(10, -30)), "hand_b": at.call("hand_b", Vector2(-10, -30))})
	sp.roll = {"len": 26, "keys": [K(0, {"body": bs.call(1.1, 0.9)}), K(3, tuck), K(17, tuck), K(26, {})]}
	sp.spotdodge = {"len": 22, "keys": [K(0, {}), K(2, merge({"body": bs.call(1.25, 0.72)}, hands.call(10, 14, -10, 14))), K(16, merge({"body": bs.call(1.2, 0.76)}, hands.call(10, 14, -10, 14))), K(22, {})]}
	sp.airdodge = {"len": 30, "keys": [K(0, {}), K(2, tuck), K(20, tuck), K(30, {})]}
	sp.hurt = {"len": 18, "keys": [K(0, merge({"body": bs.call(0.88, 1.12, -12)}, hands.call(-8, -14, -6, -16))), K(4, merge({"body": bs.call(0.92, 1.08, -10)}, hands.call(-10, -12, -8, -14))), K(18, {})]}
	sp.tumble = {"len": 16, "loop": true, "keys": [K(0, merge({"body": bs.call(0.92, 1.08)}, hands.call(10, -16, -12, 8))), K(8, merge({"body": bs.call(1.06, 0.94)}, hands.call(-6, 10, 10, -16)))]}
	sp.helpless = {"len": 24, "loop": true, "keys": [K(0, merge({"body": bs.call(0.96, 1.04, -4)}, hands.call(2, -18, -2, -16))), K(12, merge({"body": bs.call(0.96, 1.04, 4)}, hands.call(4, -16, -4, -18)))]}
	sp.dizzy = {"len": 30, "loop": true, "keys": [K(0, merge({"body": bs.call(1.0, 1.0, -7)}, hands.call(-2, 10, 2, 10))), K(15, merge({"body": bs.call(1.0, 1.0, 7)}, hands.call(2, 10, -2, 10)))]}
	sp.revive = {"len": 40, "loop": true, "keys": [K(0, hands.call(0, -6, 0, 0)), K(10, hands.call(6, -16, 0, 0)), K(20, hands.call(0, -6, 0, 0)), K(30, hands.call(6, -16, 0, 0))]}
	var wave := {"hand_f": at.call("hand_f", Vector2(30, -70))}
	if dot:
		var glasses_hand: Array = at.call("hand_f", Vector2(14, -40))
		sp.intro = {"len": 48, "keys": [K(0, {"body": bs.call(0.2, 0.2)}, 0.5), K(8, {"body": bs.call(1.18, 1.18)}), K(14, {"body": bs.call(0.95, 0.95)}), K(18, {}),
			K(26, {"hand_f": glasses_hand}), K(32, {"hand_f": glasses_hand, "glasses": [0, 0, -3]}), K(36, {"hand_f": glasses_hand}), K(48, {})]}
		sp.victory = {"len": 90, "keys": [K(0, {}), K(6, {"body": bs.call(1.15, 0.85)}), K(12, merge({"body": bs.call(0.9, 1.12, 0, 0, -20)}, {"bow": [180]})),
			K(18, merge({"body": bs.call(1.0, 1.0, 0, 0, -26)}, {"bow": [360]})), K(26, {"body": bs.call(1.15, 0.87), "bow": [360]}), K(34, {"bow": [360]}),
			K(44, merge(wave, {"bow": [360], "hand_b": at.call("hand_b", Vector2(-20, -16))})), K(90, merge(wave, {"bow": [360], "hand_b": at.call("hand_b", Vector2(-20, -16))}))]}
	else:
		sp.intro = {"len": 48, "keys": [K(0, {"body": bs.call(1.0, 1.0, -720, -90), "seam": [-720]}, 1.0), K(14, merge({"body": bs.call(1.2, 0.82, 0, 6), "seam": [0]}, hands.call(8, 6, -8, 6))),
			K(20, {"body": bs.call(0.95, 1.05)}), K(26, {}), K(48, {})]}
		sp.victory = {"len": 90, "keys": [K(0, {}), K(8, {"body": bs.call(1.15, 0.86)}), K(14, {"body": bs.call(0.92, 1.1, 0, 0, -22)}), K(20, {"body": bs.call(1.15, 0.86)}),
			K(26, {"body": bs.call(0.92, 1.1, 0, 0, -22)}), K(32, {"body": bs.call(1.1, 0.9)}), K(40, merge({"body": bs.call(1.0, 1.0, 8)}, {"hand_f": at.call("hand_f", Vector2(34, -84))})),
			K(46, merge({"body": bs.call(1.0, 1.0, 8)}, {"hand_f": at.call("hand_f", Vector2(34, -78))})), K(90, merge({"body": bs.call(1.0, 1.0, 8)}, {"hand_f": at.call("hand_f", Vector2(34, -84))}))]}
	var clap_in := {"hand_f": at.call("hand_f", Vector2(14, -36)), "hand_b": at.call("hand_b", Vector2(-2, -36))}
	var clap_out := {"hand_f": at.call("hand_f", Vector2(22, -38)), "hand_b": at.call("hand_b", Vector2(-10, -38))}
	sp.clap = {"len": 32, "loop": true, "keys": [K(0, clap_out), K(6, clap_in, 0.4), K(16, clap_out), K(22, clap_in, 0.4)]}
	# ---------------------------------------------------------------- attacks
	var mv: Dictionary = data.moves
	var reach := func(m: Dictionary, bn := "hand_f", flip_x := false) -> Array:
		var hd := first_hit(m)
		var hp: Vector2 = hd.get("p", Vector2(40, -36))
		if flip_x:
			hp.x = -hp.x
		var origin := (hf0 if bn == "hand_f" else hb0)
		var d := hp - origin
		var r: float = hd.get("r", 24.0)
		d -= d.normalized() * minf(r * 0.3, d.length() * 0.3)
		return [0, d.x, d.y]
	var jb: Array = reach.call(mv.jab)
	sp.jab = strike(mv.jab, {}, merge({"body": bs.call(1.04, 0.97, -4)}, {"hand_f": [0, -6, 2]}), merge({"body": bs.call(0.97, 1.02, 8)}, {"hand_f": jb}), {"hand_f": jb},
		{"hand_f": [0, jb[1] * 0.4, jb[2] * 0.4]})
	var sd: Array = reach.call(mv.side)
	if dot:
		sp.side = strike(mv.side, {}, merge({"body": bs.call(1.14, 0.88, -10, -4)}, {"hand_f": [0, -10, 4], "hand_b": [0, 6, 2]}),
			merge({"body": bs.call(1.35, 0.8, 6, 8)}, {"hand_f": sd, "hand_b": [0, sd[1] + 46, sd[2] + 6]}),
			merge({"body": bs.call(1.3, 0.82, 6, 8)}, {"hand_f": [0, sd[1] + 3, sd[2]], "hand_b": [0, sd[1] + 44, sd[2] + 6]}), merge({"body": bs.call(0.92, 1.08, 2)}, {"hand_f": [0, sd[1] * 0.3, 0]}))
	else:
		sp.side = strike(mv.side, {}, merge({"body": bs.call(1.08, 0.92, -25, -6)}, {"hand_f": [0, -24, 6], "hand_b": [0, 10, -4]}),
			merge({"body": bs.call(0.92, 1.06, 14, 10)}, {"hand_f": [0, sd[1], sd[2], 1.7, 1.7], "hand_b": [0, 18, 2]}),
			merge({"body": bs.call(0.94, 1.04, 16, 12)}, {"hand_f": [0, sd[1] + 4, sd[2], 1.6, 1.6], "hand_b": [0, 18, 2]}),
			merge({"body": bs.call(1.04, 0.96, 6, 4)}, {"hand_f": [0, sd[1] * 0.5, 2, 1.2, 1.2]}))
	var up: Array = reach.call(mv.up)
	if dot:
		sp.up = strike(mv.up, {}, merge({"body": bs.call(1.2, 0.8)}, hands.call(-4, 10, 4, 10)), merge({"body": bs.call(1.45, 1.45), "bow": [180]}, hands.call(10, -24, -10, -24)),
			merge({"body": bs.call(1.42, 1.42), "bow": [360]}, hands.call(12, -26, -12, -26)), merge({"body": bs.call(0.95, 1.05), "bow": [360]}, hands.call(4, -8, -4, -8)))
	else:
		sp.up = strike(mv.up, {}, merge({"body": bs.call(1.15, 0.85)}, {"hand_f": [0, -4, 12]}), merge({"body": bs.call(0.86, 1.18, 6)}, {"hand_f": up}),
			merge({"body": bs.call(0.88, 1.15, 6)}, {"hand_f": [0, up[1], up[2] - 4]}), merge({"body": bs.call(1.0, 1.0)}, {"hand_f": [0, up[1] * 0.5, up[2] * 0.5]}))
	var dn: Array = reach.call(mv.down)
	var dnb: Array = reach.call(mv.down, "hand_b", true)
	if dot and (mv.down.win[0].hits as Array).size() == 1:
		sp.down = strike(mv.down, {}, merge({"body": bs.call(0.9, 1.1, -6, 0, -10)}, hands.call(-4, -10, 4, -10)), merge({"body": bs.call(1.28, 0.74, 10, 6)}, {"hand_f": dn}),
			merge({"body": bs.call(1.25, 0.76, 10, 6)}, {"hand_f": dn}), {"body": bs.call(1.05, 0.95)})
	else:
		sp.down = strike(mv.down, {}, merge({"body": bs.call(1.1, 0.9)}, hands.call(-6, 6, 6, 6)), merge({"body": bs.call(1.18, 0.82), "seam": [180]}, {"hand_f": dn, "hand_b": dnb}),
			merge({"body": bs.call(1.18, 0.82), "seam": [270]}, {"hand_f": [0, dn[1] + 4, dn[2]], "hand_b": [0, dnb[1] - 4, dnb[2]]}), {"body": bs.call(1.05, 0.95), "seam": [360]})
	var ring := func(deg: float, rad: float) -> Dictionary:
		var c := Vector2(0, -34 if dot else -34)
		var a := deg_to_rad(deg)
		var pf := c + Vector2(cos(a), sin(a)) * rad
		var pb := c + Vector2(cos(a + PI), sin(a + PI)) * rad
		return {"hand_f": [0, pf.x - hf0.x, pf.y - hf0.y], "hand_b": [0, pb.x - hb0.x, pb.y - hb0.y]}
	var na: Dictionary = mv.nair
	var ns: int = na.win[0].s
	var ne: int = na.win[0].e
	sp.nair = {"len": na.len, "keys": [K(0, {}), K(maxi(1, ns - 2), merge({"body": bs.call(0.9, 0.9)}, ring.call(200, 26))), K(ns, merge(ring.call(0, 40), {"seam": [0]}), SNAP),
		K(ns + (ne - ns) / 3, merge(ring.call(120, 42), {"seam": [240]}), 1.0), K(ns + 2 * (ne - ns) / 3, merge(ring.call(240, 42), {"seam": [480]}), 1.0),
		K(ne, merge(ring.call(360, 40), {"seam": [720]})), K(ne + 4, merge(ring.call(400, 30), {"seam": [720]})), K(na.len, {"seam": [720]})]}
	var da: Dictionary = mv.down_air
	if dot:
		var flipped := about(180, Vector2(0, -38))
		var half := about(100, Vector2(0, -38))
		sp.down_air = strike(da, {}, merge({"body": [half[0], half[1], half[2]]}, hands.call(-6, -16, 6, -16)), merge({"body": [flipped[0], flipped[1], flipped[2], 0.92, 1.1]}, hands.call(-10, -30, 10, -30)),
			merge({"body": [flipped[0], flipped[1], flipped[2], 0.9, 1.12]}, hands.call(-10, -32, 10, -32)), {"body": [about(330, Vector2(0, -38))[0], about(330, Vector2(0, -38))[1], about(330, Vector2(0, -38))[2]]})
		sp.down_air.keys[-1] = K(da.len, {"body": [360, 0, 0]})
	else:
		var under := {"hand_f": at.call("hand_f", Vector2(8, 4)), "hand_b": at.call("hand_b", Vector2(-8, 4))}
		sp.down_air = strike(da, {}, merge({"body": bs.call(0.92, 1.08, 0, 0, -6)}, {"hand_f": at.call("hand_f", Vector2(8, -78)), "hand_b": at.call("hand_b", Vector2(-8, -78))}),
			merge({"body": bs.call(1.1, 0.9)}, under), merge({"body": bs.call(1.1, 0.9)}, under), {"body": bs.call(1.0, 1.0)})
	# specials
	var sn: Dictionary = mv.special_n
	var cup := {"hand_f": at.call("hand_f", Vector2(18, -30)), "hand_b": at.call("hand_b", Vector2(14, -40))}
	var push := {"hand_f": at.call("hand_f", Vector2(44, -34)), "hand_b": at.call("hand_b", Vector2(36, -40))}
	if dot:
		sp.special_n = strike(sn, {}, merge(cup, {"body": bs.call(1.06, 0.94, -6)}), merge(push, {"body": bs.call(0.96, 1.04, 8)}), push, cup)
	else:
		var flame := {"hand_f": at.call("hand_f", Vector2(42, -38)), "hand_b": at.call("hand_b", Vector2(36, -30))}
		sp.special_n = {"len": sn.len, "keys": [K(0, {}), K(5, merge(cup, {"body": bs.call(1.08, 0.92, -6)})), K(sn.proj_s, merge(flame, {"body": bs.call(0.96, 1.04, 6)}), SNAP),
			K(sn.proj_s + 4, merge(flame, {"body": bs.call(1.0, 1.0, 4)})), K(sn.proj_e - 4, merge(flame, {"body": bs.call(0.96, 1.04, 6)})),
			K(sn.proj_e, merge(flame, {"body": bs.call(1.0, 1.0, 4)})), K(sn.len, {})]}
	var ss: Dictionary = mv.special_s
	if dot:
		var frame := {"hand_f": at.call("hand_f", Vector2(30, -50)), "hand_b": at.call("hand_b", Vector2(14, -30))}
		var toss := {"hand_f": at.call("hand_f", Vector2(30, -80)), "hand_b": at.call("hand_b", Vector2(10, -76))}
		sp.special_s = strike(ss, {}, merge(frame, {"body": bs.call(1.05, 0.95, -4)}), merge(toss, {"body": bs.call(0.92, 1.1, 6)}), toss, frame)
	else:
		var ball := merge({"body": bs.call(0.95, 0.95, 0), "seam": [0]}, {"hand_f": at.call("hand_f", Vector2(10, -30)), "hand_b": at.call("hand_b", Vector2(-14, -30))})
		sp.special_s = {"len": ss.len, "show": [], "keys": [K(0, {}), K(5, merge(ball, {"body": bs.call(1.12, 0.88, 0, -6)})),
			K(ss.dash.s, merge(ball, {"body": bs.call(1.15, 0.9, 0, 4), "seam": [0], "_vis": {"jet": true}}), SNAP),
			K(ss.dash.e, merge(ball, {"body": bs.call(1.15, 0.9, 0, 4), "seam": [1440], "_vis": {"jet": true}}), 1.0),
			K(ss.dash.e + 1, merge(ball, {"seam": [1440], "_vis": {"jet": false}})), K(ss.len, {"seam": [1440]})]}
	var su: Dictionary = mv.special_u
	if dot:
		var tf: int = su.teleport.f
		sp.special_u = {"len": su.len, "keys": [K(0, {}), K(4, {"body": bs.call(1.15, 0.86)}), K(tf - 3, {"body": bs.call(0.05, 1.35)}, 0.5),
			K(tf, {"body": bs.call(0.05, 1.35)}), K(tf + 2, merge({"body": bs.call(1.25, 1.25)}, hands.call(10, -16, -10, -16))), K(tf + 6, {"body": bs.call(0.95, 1.05)}), K(su.len, {})]}
	else:
		var rk := merge({"body": bs.call(0.86, 1.16)}, {"hand_f": at.call("hand_f", Vector2(14, -78)), "hand_b": at.call("hand_b", Vector2(-14, -78))})
		sp.special_u = {"len": su.len, "keys": [K(0, {}), K(5, merge({"body": bs.call(1.2, 0.8)}, hands.call(-4, 8, 4, 8))),
			K(su.recover.s, merge(rk, {"_vis": {"jet": true}}), SNAP), K(su.recover.e, merge(rk, {"_vis": {"jet": true}})),
			K(su.recover.e + 2, {"_vis": {"jet": false}}), K(su.len, {})]}
	var sdm: Dictionary = mv.special_d
	if dot:
		var push_up := {"hand_f": at.call("hand_f", Vector2(14, -40)), "glasses": [0, 0, -3]}
		var plant := merge({"hand_f": at.call("hand_f", Vector2(50, -30))}, {"body": bs.call(1.0, 1.0, 6)})
		sp.special_d = strike(sdm, {}, push_up, plant, plant, {"hand_f": at.call("hand_f", Vector2(30, -26))})
	else:
		var sl: Dictionary = sdm.slam
		var dive := merge({"body": bs.call(0.84, 1.2)}, {"hand_f": at.call("hand_f", Vector2(10, -86)), "hand_b": at.call("hand_b", Vector2(-10, -86))})
		var smash := merge({"body": bs.call(1.35, 0.7)}, {"hand_f": at.call("hand_f", Vector2(40, -6)), "hand_b": at.call("hand_b", Vector2(-40, -6))})
		sp.special_d = {"len": sdm.len, "keys": [K(0, {}), K(6, merge({"body": bs.call(1.2, 0.82)}, hands.call(-4, 8, 4, 8))), K(sl.f, dive, SNAP), K(sl.land - 1, dive),
			K(sl.land, smash, 0.4), K(sl.land + 6, merge(smash, {"body": bs.call(1.2, 0.84)})), K(sdm.len, {})]}
	return sp


# ================================================================ Jollybot (Muse)
static func _jolly(p: Puppet, data: Dictionary) -> Dictionary:
	var arm := func(bn: String, target: Vector2) -> Array:
		return [aim(p, bn, target)]
	var arms := func(fdeg: float, bdeg: float) -> Dictionary:
		return {"arm_f": [fdeg], "arm_b": [bdeg]}
	var body := func(sx: float, sy: float, rot := 0.0, dx := 0.0, dy := 0.0) -> Array:
		return [rot, dx, dy, sx, sy]
	var feet := func(f: float, b: float) -> Dictionary:
		return {"foot_f": [0, 0, f], "foot_b": [0, 0, b]}
	var sp := {}
	sp.idle = {"len": 72, "loop": true, "keys": [K(0, {"body": body.call(1, 1)}), K(18, merge({"body": body.call(1.02, 0.98)}, arms.call(-14, 6))),
		K(30, merge({"body": body.call(1.0, 1.0)}, arms.call(-4, 2))), K(42, merge({"body": body.call(1.02, 0.98)}, arms.call(-16, 8))), K(56, {"body": body.call(0.99, 1.01)})]}
	sp.run = {"len": 24, "loop": true, "keys": [K(0, merge(merge({"body": body.call(1.06, 0.94, -6)}, arms.call(28, 22)), feet.call(-5, 0))),
		K(6, merge({"body": body.call(0.96, 1.05, 0, 0, -5)}, arms.call(4, -4))), K(12, merge(merge({"body": body.call(1.06, 0.94, 6)}, arms.call(-22, -28)), feet.call(0, -5))),
		K(18, merge({"body": body.call(0.96, 1.05, 0, 0, -5)}, arms.call(-4, 4)))]}
	sp.jump = {"len": 10, "keys": [K(0, merge({"body": body.call(0.88, 1.14)}, arms.call(30, -30))), K(5, merge({"body": body.call(0.96, 1.04)}, arms.call(-120, 120))),
		K(10, merge({"body": body.call(1, 1)}, arms.call(-140, 140)))]}
	sp.airjump = {"len": 18, "keys": [K(0, merge({"body": body.call(0.9, 1.1)}, arms.call(-60, 60))), K(4, arms.call(-150, 150)), K(8, arms.call(-60, 60)),
		K(12, arms.call(-150, 150)), K(18, arms.call(-120, 120))]}
	sp.fall = {"len": 16, "loop": true, "keys": [K(0, merge(merge({"body": body.call(0.97, 1.04)}, arms.call(-140, 130)), feet.call(3, 1))), K(8, merge(arms.call(-125, 145), feet.call(1, 3)))]}
	sp.land = {"len": 6, "keys": [K(0, merge({"body": body.call(1.18, 0.82)}, arms.call(-40, 40))), K(3, {"body": body.call(1.05, 0.95)}), K(6, {})]}
	sp.shield = {"len": 24, "loop": true, "keys": [K(0, merge({"body": body.call(1.05, 0.95, -4)}, arms.call(70, -40))), K(12, merge({"body": body.call(1.06, 0.94, -4)}, arms.call(74, -44)))]}
	var tuck := merge({"body": body.call(0.88, 0.88)}, arms.call(60, -60))
	sp.roll = {"len": 26, "keys": [K(0, {"body": body.call(1.1, 0.9)}), K(3, tuck), K(17, tuck), K(26, {})]}
	sp.spotdodge = {"len": 22, "keys": [K(0, {}), K(2, merge({"body": body.call(1.24, 0.74)}, arms.call(-70, 70))), K(16, merge({"body": body.call(1.2, 0.76)}, arms.call(-70, 70))), K(22, {})]}
	sp.airdodge = {"len": 30, "keys": [K(0, {}), K(2, tuck), K(20, tuck), K(30, {})]}
	sp.hurt = {"len": 18, "keys": [K(0, merge({"body": body.call(0.88, 1.12, -12)}, arms.call(-130, 120))), K(4, merge({"body": body.call(0.92, 1.08, -10)}, arms.call(-120, 110))), K(18, {})]}
	sp.tumble = {"len": 16, "loop": true, "keys": [K(0, merge({"body": body.call(0.94, 1.06)}, arms.call(-150, 40))), K(8, merge({"body": body.call(1.05, 0.95)}, arms.call(-40, 150)))]}
	sp.helpless = {"len": 24, "loop": true, "keys": [K(0, merge({"body": body.call(0.97, 1.03, -5)}, arms.call(-160, 150))), K(12, merge({"body": body.call(0.97, 1.03, 5)}, arms.call(-150, 160)))]}
	sp.dizzy = {"len": 30, "loop": true, "keys": [K(0, merge({"body": body.call(1, 1, -7)}, arms.call(10, -10))), K(15, merge({"body": body.call(1, 1, 7)}, arms.call(-10, 10)))]}
	sp.revive = {"len": 40, "loop": true, "keys": [K(0, arms.call(-100, 10)), K(10, arms.call(-150, 10)), K(20, arms.call(-100, 10)), K(30, arms.call(-150, 10))]}
	var phones_on := {"arm_f": [-150], "arm_b": [150], "phones": [0, 0, -16]}
	sp.intro = {"len": 48, "keys": [K(0, merge(merge({"body": body.call(1, 1, -8, -40)}, feet.call(-5, 0)), phones_on), 1.0), K(8, merge({"body": body.call(1, 1, 6, -26)}, feet.call(0, -5))),
		K(16, merge({"body": body.call(1, 1, -6, -12)}, feet.call(-5, 0))), K(24, merge({"body": body.call(1.05, 0.95)}, phones_on)), K(34, merge({"body": body.call(1.0, 1.0)}, {"arm_f": [-150], "arm_b": [150], "phones": [0, 0, -2]})),
		K(38, {}), K(48, {})]}
	var paint := func(deg: float) -> Dictionary:
		return {"arm_f": [deg], "_vis": {"brush": true}}
	sp.victory = {"len": 90, "show": ["brush"], "keys": [K(0, {}), K(8, merge({"body": body.call(1.15, 0.86)}, paint.call(-60))),
		K(14, merge({"body": body.call(0.92, 1.1, 0, 0, -16)}, paint.call(-150))), K(22, merge({"body": body.call(1.1, 0.9)}, paint.call(-110))),
		K(30, paint.call(-170)), K(38, paint.call(-130)), K(46, paint.call(-160)), K(56, merge({"body": body.call(1.05, 0.95)}, paint.call(-140))),
		K(90, merge({"body": body.call(1.0, 1.0)}, paint.call(-145)))]}
	sp.clap = {"len": 32, "loop": true, "keys": [K(0, arms.call(48, -48)), K(6, arms.call(70, -70), 0.4), K(16, arms.call(48, -48)), K(22, arms.call(70, -70), 0.4)]}
	var mv: Dictionary = data.moves
	var hitp := func(m: Dictionary) -> Vector2:
		return first_hit(m).get("p", Vector2(40, -36))
	var jb: float = arm.call("arm_f", hitp.call(mv.jab))[0]
	sp.jab = strike(mv.jab, {}, merge({"body": body.call(1.03, 0.97, -5)}, {"arm_f": [jb + 40]}), merge({"body": body.call(0.97, 1.03, 8, 4)}, {"arm_f": [jb]}), {"arm_f": [jb]}, {"arm_f": [jb + 20]})
	var sdv: float = arm.call("arm_f", hitp.call(mv.side))[0]
	sp.side = strike(mv.side, {}, merge({"body": body.call(1.05, 0.95, -10, -4)}, {"arm_f": [-170], "_vis": {"brush": true}}),
		merge({"body": body.call(0.97, 1.04, 10, 10)}, {"arm_f": [sdv], "_vis": {"brush": true}}), merge({"body": body.call(0.97, 1.04, 12, 12)}, {"arm_f": [sdv + 20], "_vis": {"brush": true}}),
		merge({"body": body.call(1.0, 1.0, 4)}, {"arm_f": [sdv + 60], "_vis": {"brush": true}}), {"show": ["brush"]})
	var upv: float = arm.call("arm_f", hitp.call(mv.up))[0]
	var upb: float = aim(p, "arm_b", hitp.call(mv.up) + Vector2(-10, 0))
	sp.up = strike(mv.up, {}, merge({"body": body.call(1.15, 0.86)}, arms.call(30, -30)), merge({"body": body.call(0.88, 1.14)}, arms.call(upv, upb)),
		merge({"body": body.call(0.9, 1.12)}, arms.call(upv - 10, upb + 10)), merge({"body": body.call(1, 1)}, arms.call(upv * 0.5, upb * 0.5)))
	var dfv: float = arm.call("arm_f", hitp.call(mv.down))[0]
	var dbv: float = aim(p, "arm_b", Vector2(-(hitp.call(mv.down) as Vector2).x, (hitp.call(mv.down) as Vector2).y))
	sp.down = strike(mv.down, {}, merge({"body": body.call(0.92, 1.08, 0, 0, -4), "phones": [0, 0, -6]}, arms.call(-60, 60)),
		merge({"body": body.call(1.25, 0.76), "phones": [0, 0, 6]}, arms.call(dfv, dbv)), merge({"body": body.call(1.22, 0.78), "phones": [0, 0, 4]}, arms.call(dfv, dbv)),
		{"body": body.call(1.05, 0.95)})
	sp.nair = strike(mv.nair, {}, merge({"body": body.call(0.92, 0.92)}, arms.call(40, -40)), merge({"body": body.call(1.04, 0.96)}, arms.call(-95, 95)),
		merge({"body": body.call(1.04, 0.96)}, arms.call(-100, 100)), arms.call(-40, 40))
	sp.down_air = strike(mv.down_air, {}, merge(merge({"body": body.call(0.94, 1.06, 0, 0, -4)}, arms.call(-160, 160)), feet.call(-6, -6)),
		merge(merge({"body": body.call(0.9, 1.12)}, arms.call(-170, 170)), feet.call(8, 8)), merge(merge({"body": body.call(0.9, 1.12)}, arms.call(-170, 170)), feet.call(8, 8)), arms.call(-90, 90))
	var sn: Dictionary = mv.special_n
	var flick := func(up_: bool) -> Dictionary:
		return merge({"body": body.call(1.0, 1.0, 4 if up_ else 0)}, arms.call(-150 if up_ else -70, 20))
	var sn_keys := [K(0, {}), K(6, merge({"body": body.call(1.04, 0.96, -4)}, arms.call(-100, 30)))]
	var f := int(sn.proj_s)
	while f <= int(sn.proj_e):
		sn_keys.append(K(f, flick.call(true), SNAP))
		sn_keys.append(K(f + 3, flick.call(false)))
		f += int(sn.proj_every)
	sn_keys.append(K(sn.len, {}))
	sp.special_n = {"len": sn.len, "keys": sn_keys}
	var ss: Dictionary = mv.special_s
	var slide := merge(merge({"body": [about(70, Vector2(0, -42))[0], about(70, Vector2(0, -42))[1], about(70, Vector2(0, -42))[2] + 30, 1.0, 1.0]}, arms.call(120, -150)), feet.call(-4, -4))
	sp.special_s = {"len": ss.len, "keys": [K(0, {}), K(4, merge({"body": body.call(1.1, 0.9, -10)}, arms.call(40, -40))), K(ss.dash.s, slide, SNAP), K(ss.dash.e, slide),
		K(ss.dash.e + 6, merge({"body": body.call(1.1, 0.9)}, arms.call(-40, 40))), K(ss.len, {})]}
	var su: Dictionary = mv.special_u
	var su_keys := [K(0, {}), K(4, merge({"body": body.call(1.15, 0.86)}, arms.call(40, -40)))]
	f = int(su.recover.s)
	var flap := true
	while f < int(su.recover.e):
		su_keys.append(K(f, merge({"body": body.call(0.92, 1.08)}, arms.call(-160 if flap else -60, 160 if flap else 60)), 0.6))
		flap = not flap
		f += 4
	su_keys.append(K(su.recover.e, arms.call(-120, 120)))
	su_keys.append(K(su.len, {}))
	sp.special_u = {"len": su.len, "keys": su_keys}
	var sdm: Dictionary = mv.special_d
	sp.special_d = strike(sdm, {}, merge({"body": body.call(1.06, 0.94, -6)}, arms.call(30, -10)), merge({"body": body.call(0.96, 1.04, 8, 6)}, arms.call(-80, -60)),
		merge({"body": body.call(0.96, 1.04, 8, 6)}, arms.call(-82, -62)), arms.call(-30, -20))
	return sp


# ================================================================ Nous Girl (Hermes)
static func _girl(p: Puppet, data: Dictionary) -> Dictionary:
	var sp := {}
	var legs := func(f: float, fs: float, b: float, bs: float) -> Dictionary:
		return {"leg_f": [f], "shin_f": [fs], "leg_b": [b], "shin_b": [bs]}
	var arms := func(f: float, ff: float, b: float, bf: float) -> Dictionary:
		return {"arm_f": [f], "farm_f": [ff], "arm_b": [b], "farm_b": [bf]}
	sp.idle = {"len": 72, "loop": true, "keys": [K(0, {}), K(24, merge({"torso": [1, 0, -0.8], "head": [-2], "hips": [0, 0, 0.6]}, arms.call(-3, -6, 3, -4))),
		K(48, merge({"torso": [0, 0, -0.4], "head": [2]}, arms.call(2, -2, -2, -8)))]}
	var c0 := merge(merge({"torso": [12], "head": [-8], "hips": [0, 0, 0]}, legs.call(-38, 12, 30, 45)), arms.call(30, -10, -40, -50))
	var p0 := merge(merge({"torso": [12], "head": [-8], "hips": [0, 0, -2.5]}, legs.call(8, 10, -8, 75)), arms.call(0, -20, -5, -30))
	var c1 := merge(merge({"torso": [12], "head": [-8], "hips": [0, 0, 0]}, legs.call(30, 45, -38, 12)), arms.call(-40, -50, 30, -10))
	var p1 := merge(merge({"torso": [12], "head": [-8], "hips": [0, 0, -2.5]}, legs.call(-8, 75, 8, 10)), arms.call(-5, -30, 0, -20))
	sp.run = {"len": 20, "loop": true, "keys": [K(0, c0, 1.0), K(5, p0, 1.0), K(10, c1, 1.0), K(15, p1, 1.0)]}
	var tuck := merge(legs.call(-50, 95, -30, 100), {"torso": [8]})
	sp.jump = {"len": 10, "keys": [K(0, merge(merge({"hips": [0, 0, 2]}, legs.call(-10, 20, 10, 25)), arms.call(-20, 0, 20, 0))),
		K(4, merge(legs.call(-20, 10, 15, 30), arms.call(-150, -10, -130, -20))), K(10, merge(legs.call(-25, 40, 10, 60), arms.call(-120, -20, -100, -30)))]}
	sp.airjump = {"len": 18, "keys": [K(0, merge(tuck, arms.call(-60, -60, -50, -60))), K(12, merge(tuck, arms.call(-60, -60, -50, -60))),
		K(18, merge(legs.call(-20, 30, 10, 50), arms.call(-110, -20, -90, -30)))]}
	sp.fall = {"len": 16, "loop": true, "keys": [K(0, merge(legs.call(-12, 20, 16, 30), arms.call(-125, -10, -100, -20))), K(8, merge(legs.call(-8, 26, 12, 22), arms.call(-115, -16, -112, -12)))]}
	sp.land = {"len": 6, "keys": [K(0, merge(merge({"hips": [0, 0, 5], "torso": [10]}, legs.call(-30, 60, 25, 55)), arms.call(-30, -20, 30, -20))), K(3, merge({"hips": [0, 0, 2]}, legs.call(-12, 24, 10, 20))), K(6, {})]}
	var guard := merge(merge({"torso": [-4], "hips": [0, 0, 2]}, legs.call(-12, 20, 14, 18)), arms.call(-80, -100, -60, -90))
	sp.shield = {"len": 24, "loop": true, "keys": [K(0, guard), K(12, merge(guard, {"torso": [-5, 0, 0.6]}))]}
	sp.roll = {"len": 26, "keys": [K(0, merge({"hips": [0, 0, 3]}, legs.call(-20, 40, 20, 40))), K(3, merge(tuck, arms.call(-60, -80, -50, -80))), K(17, merge(tuck, arms.call(-60, -80, -50, -80))), K(26, {})]}
	sp.spotdodge = {"len": 22, "keys": [K(0, {}), K(2, merge(merge({"torso": [-16], "head": [-6], "hips": [0, -4, 2]}, legs.call(-10, 10, 20, 20)), arms.call(30, -10, 40, -10))),
		K(16, merge(merge({"torso": [-16], "head": [-6], "hips": [0, -4, 2]}, legs.call(-10, 10, 20, 20)), arms.call(30, -10, 40, -10))), K(22, {})]}
	sp.airdodge = {"len": 30, "keys": [K(0, {}), K(2, merge(tuck, arms.call(-60, -80, -50, -80))), K(20, merge(tuck, arms.call(-60, -80, -50, -80))), K(30, {})]}
	sp.hurt = {"len": 18, "keys": [K(0, merge(merge({"torso": [-20], "head": [-16]}, legs.call(-25, 20, 25, 20)), arms.call(-130, 20, 70, 10))),
		K(5, merge(merge({"torso": [-16], "head": [-12]}, legs.call(-20, 18, 20, 18)), arms.call(-120, 10, 60, 10))), K(18, {})]}
	sp.tumble = {"len": 16, "loop": true, "keys": [K(0, merge(merge({"torso": [-12], "head": [-10]}, legs.call(-60, 40, 40, 70)), arms.call(-160, 20, 80, 20))),
		K(8, merge(merge({"torso": [-6], "head": [8]}, legs.call(20, 60, -50, 30)), arms.call(70, 20, -150, 20)))]}
	sp.helpless = {"len": 24, "loop": true, "keys": [K(0, merge(merge({"head": [-6]}, legs.call(-6, 30, 10, 36)), arms.call(-165, 0, -170, 0))),
		K(12, merge(merge({"head": [4]}, legs.call(-12, 36, 6, 30)), arms.call(-172, 0, -162, 0)))]}
	sp.dizzy = {"len": 30, "loop": true, "keys": [K(0, merge({"torso": [-6], "head": [-10]}, arms.call(10, 0, -10, 0))), K(15, merge({"torso": [6], "head": [10]}, arms.call(-10, 0, 10, 0)))]}
	var cute: Dictionary = arms.call(30, -60, 20, -70)
	sp.revive = {"len": 40, "loop": true, "keys": [K(0, merge(cute, {"head": [-4]})), K(20, merge(cute, {"head": [4], "hips": [0, 0, -1]}))]}
	sp.intro = {"len": 48, "keys": [K(0, merge(merge({"hips": [0, 0, -46], "wing_f": [-40], "wing_b": [-40]}, legs.call(-10, 20, 10, 30)), arms.call(-150, -10, -130, -10)), 0.6),
		K(10, merge({"hips": [0, 0, 4], "torso": [8]}, legs.call(-25, 50, 20, 50)), 0.6), K(16, merge(merge({"head": [-14], "lock_f": [-30]}, legs.call(-6, 10, 6, 10)), arms.call(-20, -40, 10, -20))),
		K(24, merge({"head": [10]}, arms.call(-150, -40, 10, -10))), K(34, merge({"head": [2]}, arms.call(-40, -100, 10, -20))), K(48, {})]}
	sp.victory = {"len": 90, "keys": [K(0, {}), K(10, merge(merge({"hips": [0, 0, 3]}, legs.call(-20, 40, 20, 40)), arms.call(-60, -40, -40, -40))),
		K(18, merge({"hips": [0, 0, -14]}, arms.call(-170, -10, -160, -10))), K(28, merge({"hips": [0, 0, 2]}, legs.call(-10, 20, 10, 20))),
		K(40, merge(merge({"head": [6], "torso": [-4]}, legs.call(-4, 6, 12, 10)), arms.call(-150, -40, 25, -60))),
		K(90, merge(merge({"head": [6], "torso": [-4]}, legs.call(-4, 6, 12, 10)), arms.call(-150, -40, 25, -60)))]}
	sp.clap = {"len": 32, "loop": true, "keys": [K(0, arms.call(-50, -60, -30, -70)), K(6, arms.call(-62, -70, -46, -82), 0.4), K(16, arms.call(-50, -60, -30, -70)), K(22, arms.call(-62, -70, -46, -82), 0.4)]}
	var mv: Dictionary = data.moves
	var hp := func(m: Dictionary) -> Vector2:
		return first_hit(m).get("p", Vector2(40, -36))
	var jb := aim(p, "arm_f", hp.call(mv.jab))
	sp.jab = strike(mv.jab, {}, merge({"torso": [-4]}, arms.call(jb + 70, -60, 10, -20)), merge({"torso": [10], "hips": [0, 3, 0]}, arms.call(jb, 0, 20, -20)),
		merge({"torso": [10], "hips": [0, 3, 0]}, arms.call(jb, 0, 20, -20)), merge({"torso": [4]}, arms.call(jb + 30, -20, 10, -20)))
	var sw := aim(p, "arm_f", hp.call(mv.side))
	var staff := {"staff": [180], "_vis": {"staff": true}}
	sp.side = strike(mv.side, merge(staff, arms.call(-40, 0, 0, 0)), merge(merge(merge({"torso": [-12], "head": [-6]}, staff), legs.call(-20, 10, 20, 10)), arms.call(-200, -10, 30, -20)),
		merge(merge(merge({"torso": [14], "hips": [0, 4, 0]}, staff), legs.call(-30, 15, 25, 15)), arms.call(sw, 0, 50, -20)),
		merge(merge(merge({"torso": [16], "hips": [0, 5, 0]}, staff), legs.call(-30, 15, 25, 15)), arms.call(sw + 25, 0, 50, -20)),
		merge(merge({"torso": [6]}, staff), arms.call(sw + 70, -10, 20, -20)), {"show": ["staff"]})
	sp.up = strike(mv.up, {}, merge(merge({"torso": [-6], "hips": [0, 0, 2]}, legs.call(-10, 40, 10, 30)), arms.call(30, -20, 20, -20)),
		merge(merge({"torso": [-22], "head": [-12], "wing_f": [-50]}, legs.call(-175, 0, 20, 30)), arms.call(60, -30, 80, -30)),
		merge(merge({"torso": [-24], "head": [-12], "wing_f": [-40]}, legs.call(-185, 0, 25, 30)), arms.call(60, -30, 80, -30)),
		merge({"torso": [-8]}, legs.call(-60, 30, 10, 20)))
	sp.down = strike(mv.down, {}, merge(merge({"hips": [0, 0, 3]}, legs.call(-10, 30, 10, 30)), arms.call(-30, -20, 30, -20)),
		merge(merge({"hips": [0, 0, 11], "torso": [4]}, legs.call(-82, 0, 82, 0)), arms.call(-100, -20, 100, -20)),
		merge(merge({"hips": [0, 0, 12], "torso": [4]}, legs.call(-86, 0, 86, 0)), arms.call(-100, -20, 100, -20)),
		merge({"hips": [0, 0, 4]}, legs.call(-30, 20, 30, 20)))
	sp.nair = strike(mv.nair, {}, merge(tuck, arms.call(-40, -40, 40, -40)), merge(legs.call(-40, 20, 40, 20), arms.call(-95, 0, 95, 0)),
		merge(legs.call(-45, 20, 45, 20), arms.call(-100, 0, 100, 0)), arms.call(-40, -20, 40, -20))
	sp.down_air = strike(mv.down_air, {}, merge(merge({"torso": [6]}, legs.call(-70, 110, -50, 115)), arms.call(-150, -20, -130, -20)),
		merge(merge({"hips": [0, 0, 6], "wing_f": [-50], "wing_b": [-50]}, legs.call(-4, 0, 4, 0)), arms.call(-160, -10, -150, -10)),
		merge(merge({"hips": [0, 0, 7], "wing_f": [-40], "wing_b": [-40]}, legs.call(-4, 0, 4, 0)), arms.call(-160, -10, -150, -10)),
		merge(legs.call(-20, 30, 10, 30), arms.call(-120, -20, -100, -20)))
	var sn: Dictionary = mv.special_n
	sp.special_n = strike(sn, {}, merge({"torso": [-10]}, arms.call(70, -60, 10, -20)), merge({"torso": [12], "hips": [0, 4, 0]}, arms.call(-110, 0, 30, -20)),
		merge({"torso": [12], "hips": [0, 4, 0]}, arms.call(-105, 0, 30, -20)), arms.call(-40, -20, 10, -20))
	var ss: Dictionary = mv.special_s
	var dash := merge(merge({"torso": [28], "head": [-14], "hips": [0, 0, 3]}, legs.call(-30, 30, 45, 60)), arms.call(70, -10, 80, -10))
	sp.special_s = {"len": ss.len, "keys": [K(0, {}), K(4, merge(merge({"torso": [-6], "hips": [0, 0, 3]}, legs.call(-20, 40, 20, 40)), arms.call(-30, -30, 30, -30))),
		K(ss.dash.s, dash, SNAP), K(ss.dash.e, dash), K(ss.dash.e + 6, merge({"torso": [8]}, legs.call(-20, 20, 10, 20))), K(ss.len, {})]}
	var su: Dictionary = mv.special_u
	var su_keys := [K(0, {}), K(3, merge(merge({"hips": [0, 0, 3]}, legs.call(-20, 50, 20, 50)), arms.call(-20, -20, 20, -20)))]
	var f := int(su.recover.s)
	var up_ := true
	while f < int(su.recover.e):
		su_keys.append(K(f, merge(merge({"wing_f": [-60 if up_ else 20], "wing_b": [-60 if up_ else 20], "torso": [-4]}, legs.call(-6, 10, 6, 14)), arms.call(-168, -6, -160, -10)), 0.7))
		up_ = not up_
		f += 4
	su_keys.append(K(su.recover.e, merge(legs.call(-6, 10, 6, 14), arms.call(-150, -10, -140, -10))))
	su_keys.append(K(su.len, {}))
	sp.special_u = {"len": su.len, "keys": su_keys}
	var sdm: Dictionary = mv.special_d
	sp.special_d = strike(sdm, {}, merge(merge({"hips": [0, 0, 3]}, legs.call(-14, 20, 14, 20)), arms.call(-170, -30, -165, -30)),
		merge({"torso": [10]}, arms.call(-60, -20, -50, -20)), merge({"torso": [10]}, arms.call(-55, -20, -45, -20)), arms.call(-20, -20, 10, -20))
	return sp
