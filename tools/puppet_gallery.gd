extends Node2D
## Visual QA: all five puppets side by side. Args (after --):
##   --clips=idle,run  --t=0.25 (seconds into each clip)  --face=attack  --scale=2.4  --out=/tmp/gallery.png
##   --facing=-1  --rim=1,0.9,0.4
var shots: Array = []
var puppets: Array[Puppet] = []
var frame := 0
var args := {}

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and a.contains("="):
			args[a.substr(2).get_slice("=", 0)] = a.get_slice("=", 1)
	var sc := float(args.get("scale", "2.3"))
	var ids := ["claude", "dot", "grok", "hermes", "muse"]
	RenderingServer.set_default_clear_color(Color("1a2238"))
	for i in ids.size():
		var p := Puppet.make(ids[i], {"ink_scale": 1.0, "feather": 1.4 / sc, "seed": i})
		p.position = Vector2(140 + i * 250, 520)
		p.scale = Vector2(sc, sc)
		p.set_facing(int(args.get("facing", "1")))
		if args.has("face"):
			p.set_face(args.face)
			p.auto_face = false
		add_child(p)
		puppets.append(p)
	var clips: PackedStringArray = String(args.get("clips", "idle")).split(",")
	for c in clips:
		shots.append(c)

func _process(_d: float) -> void:
	frame += 1
	if frame == 2:
		_pose(shots[0])
	if frame == 4:
		var out := String(args.get("out", "/tmp/gallery.png"))
		var img := get_viewport().get_texture().get_image()
		img.save_png(out.replace(".png", "_%s.png" % shots[0]))
		print("saved ", shots[0])
		shots.remove_at(0)
		if shots.is_empty():
			get_tree().quit()
		else:
			frame = 1

func _pose(c: String) -> void:
	var t := float(args.get("t", "0.0"))
	for p in puppets:
		p.play(c, true)
		var steps := int(round(t * 60.0))
		for k in steps:
			p.step(1.0 / 60.0)
		if steps == 0:
			p.step(0.0)

func _draw() -> void:
	for i in 5:
		draw_line(Vector2(20 + i * 250, 520), Vector2(260 + i * 250, 520), Color(1, 1, 1, 0.25), 1.0)
