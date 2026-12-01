class_name Puppet
extends Node2D
## A cutout mascot puppet (ART_DIRECTION.md section 5):
##   Puppet (procedural squash/stretch, lean, shake)
##   └ Flip (scale.x = facing)
##     └ bone chains (Node2D) carrying Polygon2D layers: outer ink (z -10) + inner ink, fill,
##       shadow / highlight bands and world-space rim crescents (one shared ShaderMaterial)
##   AnimationPlayer (AnimationLibrary built in code, shared per mascot) + AnimationTree
##   (AnimationNodeStateMachine per instance, advanced manually in lock-step with the sim).
## Geometry is built once; animation only moves bones.

const INK := Color("15121c")
const PAPER := Color("fbf8f2")
const OUTER_W := 4.0
const LINE_W := 2.25

## Clips that cross-fade into each other (everything else cuts instantly, like a fighting game).
const BLENDS := {
	"idle": ["run", "jump", "fall", "shield"], "run": ["idle", "jump", "fall"],
	"jump": ["fall"], "airjump": ["fall", "jump"], "fall": ["jump"],
	"land": ["idle", "run"], "shield": ["idle"], "hurt": ["idle", "fall"], "tumble": ["fall", "idle"],
	"revive": ["fall", "idle"], "helpless": ["fall"],
}

static var _white: Texture2D
static var _shader: Shader
static var _libs: Dictionary = {}

var id := ""
var flip: Node2D
var bones: Dictionary = {}      # name -> Node2D
var order: Array[String] = []   # creation order
var rest: Dictionary = {}       # name -> [pos: Vector2, rot: float, scale: Vector2]
var paths: Dictionary = {}      # name -> String (relative to Flip)
var parent_of: Dictionary = {}  # name -> parent bone name ("" = Flip)
var channels: Dictionary = {}   # name -> {"r": bool, "p": bool, "s": bool} animated channels
var faces: Dictionary = {}      # expression -> Node2D
var face := ""
var face_bone := ""
var mat: ShaderMaterial
var player: AnimationPlayer
var tree: AnimationTree
var sm: AnimationNodeStateMachine
var playback: AnimationNodeStateMachinePlayback
var clip := ""
var auto := false               # menus: advance by itself in _process
var ink_scale := 1.0
var feather := 1.4
var base: Dictionary = {}       # name -> [pos, rot, scale] as last written by the mixer
var springs: Array = []         # secondary motion, see spring()
var links: Array = []           # [callable] constraints applied after each advance
var pixel := 0.0                # >0: snap bone offsets to this grid (Claw'd)
var info: Dictionary = {}       # design extras: strike bones, sizes, palette
var vis_t := 0.0
var blink_seed := 0.0
var auto_face := true           # idle -> blink on a timer
var height := 70.0
var accent := Color.WHITE

var _meshes: Dictionary = {}    # "bone|z" -> PuppetMesh
var _backs: Dictionary = {}     # bone -> PuppetMesh (outer ink)
var _face_meshes: Dictionary = {}  # expr -> {"bone": name, "mesh": PuppetMesh}
var _outer: Dictionary = {}     # bone -> Array[PackedVector2Array] (silhouette, for ghosts)
var _acc := Vector2.ZERO


static func white_tex() -> Texture2D:
	if _white == null:
		var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_white = ImageTexture.create_from_image(img)
	return _white


## Builds a ready-to-use puppet. opts: ink_scale (line weight multiplier), feather (AA width in
## local px), auto (process by itself), face.
static func make(mascot_id: String, opts := {}) -> Puppet:
	var p := Puppet.new()
	p.setup(mascot_id, opts)
	return p


func setup(mascot_id: String, opts := {}) -> void:
	id = mascot_id
	name = "Puppet"
	ink_scale = opts.get("ink_scale", 1.0)
	feather = opts.get("feather", 1.4)
	auto = opts.get("auto", false)
	blink_seed = float(opts.get("seed", randi() % 1000)) * 0.37
	if _shader == null:
		_shader = load("res://assets/shaders/puppet.gdshader")
	mat = ShaderMaterial.new()
	mat.shader = _shader
	flip = Node2D.new()
	flip.name = "Flip"
	add_child(flip)
	PuppetDesigns.build(self, id)
	_finalize()
	if opts.get("static", false):
		set_face(opts.get("face", "idle"))
		return
	_build_animation()
	set_face(opts.get("face", "idle"))
	_pending = opts.get("clip", "idle")


var _pending := ""


func _ready() -> void:
	if _pending != "":
		var c := _pending
		var th := _then
		_pending = ""
		play(c, true)
		_then = th


# ================================================================ builder API (used by PuppetDesigns)
func bone(bname: String, parent: String, pos: Vector2, rot_deg := 0.0, z := 0) -> Node2D:
	var b := Node2D.new()
	b.name = bname
	b.position = pos
	b.rotation = deg_to_rad(rot_deg)
	b.z_index = z
	var par: Node2D = flip if parent == "" else bones[parent]
	par.add_child(b)
	bones[bname] = b
	order.append(bname)
	parent_of[bname] = parent
	paths[bname] = bname if parent == "" else "%s/%s" % [paths[parent], bname]
	rest[bname] = [pos, b.rotation, Vector2.ONE]
	channels[bname] = {"r": false, "p": false, "s": false}
	return b


func _front(bname: String, z: int) -> PuppetMesh:
	var key := "%s|%d" % [bname, z]
	if not _meshes.has(key):
		_meshes[key] = PuppetMesh.new()
	return _meshes[key]


func _back(bname: String) -> PuppetMesh:
	if not _backs.has(bname):
		_backs[bname] = PuppetMesh.new()
		_outer[bname] = []
	return _backs[bname]


## A shaded body part. opts:
##   shade: Color | shade_k (band depth as a fraction of the part height, default 0.3, 0 = none)
##   hi: Color, hi_mode "band"|"gloss", hi_k, gloss: [center, rx, ry, rot]
##   fur: tuft amplitude, seed | miter: pixel corners | z: layer | outer/line/rim: bool | rim_w
func part(bname: String, poly: PackedVector2Array, col: Color, o := {}) -> PackedVector2Array:
	var smooth := PuppetGeo.canon(poly)
	var p := smooth
	var furry := o.has("fur")
	if furry:
		p = PuppetGeo.fur(smooth, o.fur, o.get("fur_spacing", 7.0), o.get("seed", 1))
	var miter: bool = o.get("miter", false)
	var z: int = o.get("z", 0)
	var bb := PuppetGeo.bounds(smooth)
	if o.get("outer", true):
		var out := PuppetGeo.grow(p, OUTER_W * ink_scale, miter)
		var bk := _back(bname)
		bk.add(out, INK, PuppetMesh.ROLE_INK)
		bk.add_feather(out, INK, feather, PuppetMesh.ROLE_INK)
		_outer[bname].append(out)
	var m := _front(bname, z)
	if o.get("line", true):
		m.add(PuppetGeo.grow(p, LINE_W * ink_scale, miter), INK, PuppetMesh.ROLE_INK)
	m.add(p, col)
	if o.get("line", true):
		m.add_feather(p, col, feather * 0.7)
	# cel bands are cut from the smooth shape (grown over the tufts) and clipped to the real edge,
	# so a plush edge stays fuzzy while the band boundary stays clean
	var src := PuppetGeo.grow(smooth, o.fur * 1.2, false) if furry else smooth
	var sk: float = o.get("shade_k", 0.3)
	if sk > 0.0:
		var sc: Color = o.get("shade", PuppetDesigns.shade_of(col))
		m.add_all(_clip_to(PuppetGeo.band_below(src, bb.size.y * sk + (o.fur * 1.2 if furry else 0.0)), p, furry), sc)
	if o.has("hi"):
		var hc: Color = o.hi
		var inset := PuppetGeo.grow(smooth, -2.2 * ink_scale - (o.fur * 0.5 if furry else 0.0), miter)
		if o.get("hi_mode", "band") == "gloss":
			var g: Array = o.get("gloss", [bb.get_center() + Vector2(-bb.size.x * 0.18, -bb.size.y * 0.24), bb.size.x * 0.2, bb.size.y * 0.12, -0.5])
			m.add_all(PuppetGeo.intersect(inset, PuppetGeo.ellipse(g[0], g[1], g[2], 20, g[3])), hc)
		else:
			m.add_all(PuppetGeo.band_above(inset, bb.size.y * o.get("hi_k", 0.16)), hc)
	if o.get("rim", true):
		var rw: float = minf(o.get("rim_w", maxf(2.0, minf(bb.size.x, bb.size.y) * 0.08)), 3.0) * ink_scale
		for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP]:
			var rims := PuppetGeo.rim(src, d, rw + (o.fur * 1.2 if furry else 0.0))
			m.add_all(_clip_to(rims, p, furry), Color.WHITE, PuppetMesh.ROLE_RIM, d.angle())
	return p


func _clip_to(list: Array[PackedVector2Array], shape: PackedVector2Array, needed: bool) -> Array[PackedVector2Array]:
	if not needed:
		return list
	var out: Array[PackedVector2Array] = []
	for poly in list:
		out.append_array(PuppetGeo.intersect(poly, shape))
	return out


## A flat (unshaded) detail polygon on a bone: lenses, cheeks, trims, shines.
func flat(bname: String, poly: PackedVector2Array, col: Color, z := 0, aa := true) -> void:
	var m := _front(bname, z)
	m.add(poly, col)
	if aa:
		m.add_feather(poly, col, feather * 0.6)


## A flat ink detail (never lit): pupils, mouths, bow tie, glasses rims.
func inked(bname: String, poly: PackedVector2Array, col := INK, z := 0) -> void:
	var m := _front(bname, z)
	m.add(poly, col, PuppetMesh.ROLE_INK)
	m.add_feather(poly, col, feather * 0.6, PuppetMesh.ROLE_INK)


## Shapes belonging to one expression (only one expression group is visible at a time).
func face_shape(expr: String, poly: PackedVector2Array, col := INK, role := PuppetMesh.ROLE_INK, aa := true) -> void:
	if not _face_meshes.has(expr):
		_face_meshes[expr] = {"bone": face_bone, "mesh": PuppetMesh.new()}
	var m: PuppetMesh = _face_meshes[expr].mesh
	m.add(poly, col, role)
	if aa:
		m.add_feather(poly, col, feather * 0.6, role)


## Secondary motion: a damped spring on one channel of a bone ("r" rotation in degrees, "x"/"y"
## position), driven by the root's acceleration (gx, gy) and settling with stiffness k / damping d.
func spring(bname: String, ch: String, k: float, d: float, gx: float, gy: float, lim := 40.0) -> void:
	springs.append({"b": bname, "ch": ch, "k": k, "d": d, "gx": gx, "gy": gy, "lim": lim, "x": 0.0, "v": 0.0})


func _finalize() -> void:
	for bname in order:
		var b: Node2D = bones[bname]
		var idx := 0
		if _backs.has(bname):
			var bk := _poly_node("Ink", -10)
			_backs[bname].apply(bk)
			b.add_child(bk)
			b.move_child(bk, idx)
			idx += 1
		var zs: Array[int] = []
		for key: String in _meshes:
			if key.get_slice("|", 0) == bname:
				zs.append(int(key.get_slice("|", 1)))
		zs.sort()
		for z in zs:
			var fr := _poly_node("Part%d" % z, z)
			_meshes["%s|%d" % [bname, z]].apply(fr)
			b.add_child(fr)
			b.move_child(fr, idx)
			idx += 1
		for expr: String in _face_meshes:
			var fm: Dictionary = _face_meshes[expr]
			if fm.bone != bname:
				continue
			var g := _poly_node("Face_" + expr, 0)
			fm.mesh.apply(g)
			g.visible = false
			b.add_child(g)
			b.move_child(g, idx)
			idx += 1
			faces[expr] = g


func _poly_node(nm: String, z: int) -> Polygon2D:
	var p := Polygon2D.new()
	p.name = nm
	p.texture = white_tex()
	p.material = mat
	p.z_index = z
	return p


# ================================================================ animation
func _build_animation() -> void:
	var lib: AnimationLibrary = _libs.get(id)
	var built := PuppetAnims.build(self, lib == null)
	if lib == null:
		lib = built.lib
		_libs[id] = lib
	channels = built.channels
	player = AnimationPlayer.new()
	player.name = "AnimationPlayer"
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	add_child(player)
	player.root_node = NodePath("../Flip")
	player.add_animation_library("", lib)
	sm = AnimationNodeStateMachine.new()
	for an_name: StringName in lib.get_animation_list():
		var node := AnimationNodeAnimation.new()
		node.animation = an_name
		sm.add_node(an_name, node)
	for from: String in BLENDS:
		for to: String in BLENDS[from]:
			if lib.has_animation(from) and lib.has_animation(to):
				var tr := AnimationNodeStateMachineTransition.new()
				tr.xfade_time = 0.07
				tr.switch_mode = AnimationNodeStateMachineTransition.SWITCH_MODE_IMMEDIATE
				tr.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_ENABLED
				sm.add_transition(from, to, tr)
	tree = AnimationTree.new()
	tree.name = "AnimationTree"
	tree.tree_root = sm
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	add_child(tree)
	tree.root_node = NodePath("../Flip")
	tree.anim_player = NodePath("../AnimationPlayer")
	tree.active = true
	playback = tree.get("parameters/playback")


func has_clip(n: String) -> bool:
	return sm != null and sm.has_node(n)


## Switches clip. Locomotion pairs listed in BLENDS cross-fade; everything else cuts.
func play(n: String, restart := false) -> void:
	_then = ""
	if sm == null:
		return
	if not is_inside_tree():
		_pending = n
		return
	if _pending != "":
		_pending = ""
		restart = true
	if not has_clip(n):
		n = "idle"
	if n == clip and not restart:
		return
	if clip != "" and not restart and sm.has_transition(clip, n) and playback.is_playing():
		playback.travel(n)
	else:
		playback.start(n, true)
	clip = n
	tree.advance(0.0)
	_capture()
	_apply(0.0)


var _then := ""


## Plays clip `a`, then `b` once `a` has finished (menus: intro -> idle, victory -> hold).
func play_then(a: String, b: String) -> void:
	play(a, true)
	_then = b


## Advances the current clip by dt seconds (0 = frozen, e.g. hit-lag) and re-applies the
## procedural layer.
func step(dt: float) -> void:
	if not is_inside_tree() or tree == null:
		return
	if _then != "" and _pending == "" and playback.get_current_play_position() >= playback.get_current_length() - 0.001:
		var nxt := _then
		_then = ""
		play(nxt, true)
	if dt > 0.0:
		tree.advance(dt)
		_capture()
	vis_t += dt
	_apply(dt)


## Keeps the current (non-looping) clip exactly at time t (attack clips follow move frames).
func sync_to(t: float, dt: float) -> void:
	if not is_inside_tree():
		return
	var cur := playback.get_current_play_position()
	var d := t - cur
	if d > 0.0005:
		tree.advance(d)
		_capture()
	elif d < -0.0005:
		playback.start(clip, true)
		tree.advance(0.0)
		tree.advance(maxf(0.0, t))
		_capture()
	vis_t += dt
	_apply(dt)


func clip_pos() -> float:
	return playback.get_current_play_position() if playback else 0.0


func _process(delta: float) -> void:
	if auto:
		step(delta)


func _capture() -> void:
	for bname: String in channels:
		var b: Node2D = bones[bname]
		var ch: Dictionary = channels[bname]
		var r: Array = rest[bname]
		base[bname] = [b.position if ch.p else r[0], b.rotation if ch.r else r[1], b.scale if ch.s else r[2]]


func _apply(dt: float) -> void:
	var off := {}
	if dt > 0.0:
		for s: Dictionary in springs:
			var f: float = -s.k * s.x - s.d * s.v - (s.gx * _acc.x + s.gy * _acc.y)
			s.v += f * dt
			s.x = clampf(s.x + s.v * dt, -s.lim, s.lim)
		_acc = Vector2.ZERO
	for s: Dictionary in springs:
		if not off.has(s.b):
			off[s.b] = [Vector2.ZERO, 0.0]
		match s.ch:
			"r": off[s.b][1] += deg_to_rad(s.x)
			"x": off[s.b][0].x += s.x
			"y": off[s.b][0].y += s.x
	for bname: String in base:
		var b: Node2D = bones[bname]
		var bs: Array = base[bname]
		var pos: Vector2 = bs[0]
		if pixel > 0.0:
			var r0: Vector2 = rest[bname][0]
			pos = r0 + ((pos - r0) / pixel).round() * pixel
		var o: Array = off.get(bname, [Vector2.ZERO, 0.0])
		b.position = pos + o[0]
		b.rotation = bs[1] + o[1]
		b.scale = bs[2]
	for bname: String in off:
		if not base.has(bname):
			var b2: Node2D = bones[bname]
			var r: Array = rest[bname]
			b2.position = r[0] + off[bname][0]
			b2.rotation = r[1] + off[bname][1]
	for l: Callable in links:
		l.call()
	if auto_face and (face == "idle" or face == "blink"):
		var ph := fmod(vis_t + blink_seed, 3.3)
		_show_face("blink" if ph < 0.11 or (ph > 0.24 and ph < 0.33 and int(blink_seed) % 3 == 0) else "idle")


## Root acceleration in Flip space (px/s^2), feeds the secondary-motion springs.
func push(acc: Vector2) -> void:
	_acc += Vector2(acc.x * flip.scale.x, acc.y)


func kick(bname: String, amount: float) -> void:
	for s: Dictionary in springs:
		if s.b == bname or bname == "*":
			s.v += amount


# ================================================================ look
func set_face(f: String) -> void:
	face = f
	_show_face(f)


func _show_face(f: String) -> void:
	if not faces.has(f):
		f = "idle" if faces.has("idle") else f
	for k: String in faces:
		faces[k].visible = k == f


func set_facing(dir: int) -> void:
	flip.scale.x = -1.0 if dir < 0 else 1.0


func set_flash(v: float, col := Color.WHITE) -> void:
	mat.set_shader_parameter("flash", v)
	mat.set_shader_parameter("flash_color", col)


func set_sil(paper: float, ink: float) -> void:
	mat.set_shader_parameter("sil_paper", paper)
	mat.set_shader_parameter("sil_ink", ink)


func set_fade(a: float) -> void:
	mat.set_shader_parameter("fade", a)


func set_rim(col: Color, dir: Vector2, strength := 0.9) -> void:
	mat.set_shader_parameter("rim_color", col)
	mat.set_shader_parameter("rim_dir", dir)
	mat.set_shader_parameter("rim_strength", strength)


## World-space silhouette polygons of the current pose (for afterimages / screen-KO).
func silhouette(to: CanvasItem) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	var inv := to.get_global_transform().affine_inverse()
	for bname: String in _outer:
		var b: Node2D = bones[bname]
		if not b.is_visible_in_tree():
			continue
		var t := inv * b.get_global_transform()
		for poly: PackedVector2Array in _outer[bname]:
			out.append(t * poly)
	return out


## Position of a bone in this puppet's parent space (e.g. where a hand is right now).
func bone_pos(bname: String) -> Vector2:
	if not bones.has(bname):
		return position
	return get_parent().get_global_transform().affine_inverse() * bones[bname].get_global_transform().origin if get_parent() else bones[bname].global_position
