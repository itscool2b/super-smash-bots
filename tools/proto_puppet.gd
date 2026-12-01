extends Node2D
## Throwaway prototype: checks Polygon2D custom UVs + the puppet shader, rim in world space,
## feathered edges, and how Parallax2D positions layers under Camera2D zoom.

var frames := 0
var cam: Camera2D
var par: Parallax2D
var marker: Node2D

var white: ImageTexture

func _ready() -> void:
	var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	white = ImageTexture.create_from_image(img)
	var mat := ShaderMaterial.new()
	mat.shader = load(OS.get_environment("PSHADER") if OS.get_environment("PSHADER") != "" else "res://assets/shaders/puppet.gdshader")
	for i in 3:
		var root := Node2D.new()
		root.position = Vector2(200 + i * 220, 260)
		if i == 1:
			root.rotation = PI / 2
		if i == 2:
			root.scale = Vector2(-1, 1)
		add_child(root)
		var body := PuppetGeo.ellipse(Vector2.ZERO, 60, 60, 40)
		var back := Polygon2D.new()
		back.material = mat
		back.texture = white
		back.z_index = -10
		var mb := PuppetMesh.new()
		var outer := PuppetGeo.grow(body, 4.0)
		mb.add(outer, Color("15121c"), PuppetMesh.ROLE_INK)
		mb.add_feather(outer, Color("15121c"), 1.4, PuppetMesh.ROLE_INK)
		mb.apply(back)
		root.add_child(back)
		var front := Polygon2D.new()
		front.material = mat
		front.texture = white
		var m := PuppetMesh.new()
		m.add(PuppetGeo.grow(body, 2.25), Color("15121c"), PuppetMesh.ROLE_INK)
		m.add(body, Color("8b8f97"))
		m.add_feather(body, Color("8b8f97"), 1.2)
		m.add_all(PuppetGeo.band_below(body, 34), Color("5b5e69"))
		m.add_all(PuppetGeo.intersect(body, PuppetGeo.ellipse(Vector2(-22, -30), 18, 11, 20, -0.5)), Color("c9ccd3"))
		m.add_all(PuppetGeo.rim(body, Vector2.RIGHT, 7), Color.WHITE, PuppetMesh.ROLE_RIM, 0.0)
		m.add_all(PuppetGeo.rim(body, Vector2.LEFT, 7), Color.WHITE, PuppetMesh.ROLE_RIM, PI)
		m.add_all(PuppetGeo.rim(body, Vector2.UP, 7), Color.WHITE, PuppetMesh.ROLE_RIM, -PI / 2)
		m.add(PuppetGeo.capsule(Vector2(14, -20), Vector2(24, -2), 6), Color("15121c"), PuppetMesh.ROLE_INK)
		m.apply(front)
		root.add_child(front)
	# fur blob
	var fb := Polygon2D.new()
	fb.position = Vector2(860, 260)
	fb.material = mat
	fb.texture = white
	var fm := PuppetMesh.new()
	var furp := PuppetGeo.fur(PuppetGeo.superellipse(Vector2.ZERO, 55, 70, 2.4, 48, 2.0), 3.5, 7.0, 3)
	fm.add(PuppetGeo.grow(furp, 4.0), Color("15121c"), PuppetMesh.ROLE_INK)
	fm.add(furp, Color("ecd9c2"))
	fm.add_all(PuppetGeo.band_below(furp, 40), Color("c9ad90"))
	fm.add_all(PuppetGeo.rim(furp, Vector2.RIGHT, 6), Color.WHITE, PuppetMesh.ROLE_RIM, 0.0)
	fm.apply(fb)
	add_child(fb)
	# parallax probe
	par = Parallax2D.new()
	par.scroll_scale = Vector2(0.5, 0.5)
	add_child(par)
	marker = Node2D.new()
	par.add_child(marker)
	cam = Camera2D.new()
	cam.position = Vector2(640, 360)
	add_child(cam)
	cam.make_current()

func _process(_d: float) -> void:
	frames += 1
	if frames == 4:
		get_viewport().get_texture().get_image().save_png("/tmp/proto_puppet.png")
		print("SHOT saved")
	if frames == 5:
		cam.position = Vector2(640 + 400, 360)
	if frames == 7:
		print("cam x+400 zoom1: par.pos=", par.position, " marker global=", marker.global_position, " screen_offset=", par.screen_offset)
		cam.zoom = Vector2(0.5, 0.5)
	if frames == 9:
		print("cam x+400 zoom0.5: par.pos=", par.position, " marker global=", marker.global_position, " screen_offset=", par.screen_offset)
		cam.position = Vector2(640, 360)
	if frames == 11:
		print("cam x0 zoom0.5: par.pos=", par.position, " marker global=", marker.global_position, " screen_offset=", par.screen_offset)
		get_tree().quit()
