extends Node2D
## Contact sheet of the baked VFX frames, tinted like in game.
var frame := 0

func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("1a2238"))
	var sh := load("res://assets/shaders/fx_tint.gdshader")
	var rows := [["smear_arc_%d", 4, 256, Color("ffd166")], ["smear_spin_%d", 4, 256, Color("7df9ff")], ["smear_thrust_%d", 4, 256, Color("8fa3ff")], ["spark_%d", 6, 128, Color("ff4757")]]
	var y := 70.0
	for r in rows:
		for i in int(r[1]):
			var s := Sprite2D.new()
			s.texture = load("res://assets/fx/" + (r[0] as String) % i + ".png")
			var m := ShaderMaterial.new()
			m.shader = sh
			m.set_shader_parameter("tint", r[3])
			s.material = m
			var sc := 150.0 / float(r[2])
			s.scale = Vector2(sc, sc)
			s.position = Vector2(90 + i * 165, y)
			add_child(s)
		y += 150 if r[2] == 256 and not String(r[0]).begins_with("smear_thrust") else 60
	var marks := ["mark_sweat", "mark_anger_0", "mark_exclaim_0", "mark_sparkle_0", "mark_dizzy_0", "puff", "shard", "twinkle", "streak"]
	for i in marks.size():
		var s2 := Sprite2D.new()
		s2.texture = load("res://assets/fx/%s.png" % marks[i])
		s2.position = Vector2(80 + i * 130, 660)
		s2.scale = Vector2(1.5, 1.5)
		add_child(s2)

func _process(_d: float) -> void:
	frame += 1
	if frame == 3:
		get_viewport().get_texture().get_image().save_png("/tmp/fx_preview.png")
		get_tree().quit()
