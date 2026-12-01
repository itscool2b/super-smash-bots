class_name FighterFx
extends Node2D
## Draws a fighter's non-puppet visuals on two layers: behind the puppet (contact shadow,
## shield bubble fill, charge glow, revive platform) and in front of it (shield rim, status
## rings, charge orb, move props, the player tag).

var f: Fighter
var front := false


func _draw() -> void:
	if f == null:
		return
	if front:
		f.draw_front(self)
	else:
		f.draw_back(self)
