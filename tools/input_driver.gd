extends RefCounted
## Test-only driver (excluded from exports): presses real input actions on a schedule so the
## human control path can be checked headlessly:
##   godot --headless --fixed-fps 60 -- --inputtest [--fighter=<id>]

# [start_frame, end_frame, action]   (frames counted after the countdown)
const SCRIPT := [
	[0, 40, "p_right"],
	[45, 57, "p_jump"],
	[62, 63, "p_attack"],
	[100, 150, "p_special"],
	[175, 200, "p_up"],
	[176, 177, "p_special"],
	[250, 280, "p_shield"],
	[300, 312, "p_down"],
	[301, 302, "p_attack"],
	[360, 372, "p_left"],
	[361, 362, "p_special"],
	[410, 411, "p_jump"],
	[414, 415, "p_shield"],
	[450, 470, "p_down"],
]

var t := 0
var last_state := -1


func step(battle: Node) -> void:
	for e in SCRIPT:
		if t == e[0]:
			Input.action_press(e[2])
		elif t == e[1]:
			Input.action_release(e[2])
	t += 1


func log_state(battle: Node) -> void:
	var f: Fighter = battle.human
	if f.state != last_state or t % 20 == 0:
		var st: String = Fighter.S.keys()[f.state]
		print("  t=%3d %-11s move=%-10s pos=(%4d,%4d) vel=(%5d,%5d) proj=%d inv=%d" % [t, st, f.move_id if f.state == Fighter.S.ATTACK else "-",
			f.position.x, f.position.y, f.vel.x, f.vel.y, battle.projectiles.size(), f.invuln])
		last_state = f.state
