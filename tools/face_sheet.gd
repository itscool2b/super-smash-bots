extends Node2D
## Test-only: draws every mascot with every expression, saves tools/shot_faces.png and quits.
##   godot --path . res://tools/face_sheet.tscn

const FACES := ["idle", "blink", "attack", "charge", "hurt", "dizzy", "happy", "guard"]
var frames := 0


func _process(_d: float) -> void:
	frames += 1
	queue_redraw()
	if frames == 12:
		get_viewport().get_texture().get_image().save_png("res://tools/shot_faces.png")
		get_tree().quit()


func _draw() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color("0e1324"))
	for c in FACES.size():
		UiUtil.label_c(self, Vector2(150 + c * 140, 24), FACES[c], UiUtil.MUTED, 12)
	for r in FighterData.ORDER.size():
		var id: String = FighterData.ORDER[r]
		for c in FACES.size():
			var center := Vector2(150 + c * 140, 110 + r * 134)
			draw_circle(center, 60, Color(1, 1, 1, 0.04))
			Mascot.draw_fit(self, id, center, Vector2(120, 112), {"face": FACES[c], "t": 0.35, "facing": 1})
