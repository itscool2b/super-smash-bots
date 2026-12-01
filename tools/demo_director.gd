extends Node
## Attract / trailer mode (`-- --demo`), built for Godot's Movie Maker so footage renders at a locked
## frame rate regardless of machine speed:
##   godot --path . --write-movie out.avi --fixed-fps 60 --resolution 1920x1080 -- --demo --cpu=2 \
##         --stocks=2 --stage=rack42 --fighter=claude --seed=4 [--menus]
## With --menus it walks title -> character select -> stage select -> VS with simulated presses;
## otherwise it jumps straight to the VS splash. All five fighters are CPUs (Game.demo); after the
## results screen has played for a few seconds the game quits so Movie Maker closes the file.
## Only loaded when --demo is passed; live gameplay never touches it.

const RESULTS_HOLD := 8.0
const BATTLE_CAP := 60.0 * 6.0

var menus := false
var menus_only := false  # --menus-only: quit a few seconds into the battle (menu b-roll)
var target_fighter := ""
var target_stage := ""
var scene_path := ""
var st := 0.0          # seconds in the current scene (fixed-fps time)
var steps: Array = []  # [time, action] for the current scene
var held: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg == "--menus":
			menus = true
		elif arg == "--menus-only":
			menus = true
			menus_only = true
	if Game.cpu_level < 2 and not "--cpu=" in " ".join(OS.get_cmdline_user_args()):
		Game.cpu_level = 2
	target_fighter = Game.player_fighter
	target_stage = Game.stage_id
	if menus:
		# start the cursors one past the targets so the menus visibly scroll the whole roster
		var fi := FighterData.ORDER.find(target_fighter)
		Game.player_fighter = FighterData.ORDER[(fi + 1) % FighterData.ORDER.size()]
		var si := Stage.ORDER.find(target_stage)
		Game.stage_id = Stage.ORDER[(si + 1) % Stage.ORDER.size()]
	else:
		Game.goto.call_deferred("res://scenes/vs_splash.tscn")


func _process(delta: float) -> void:
	var cur := get_tree().current_scene
	var path := cur.scene_file_path if cur else ""
	if path != scene_path:
		scene_path = path
		st = 0.0
		_plan(path)
	st += delta
	for k in held.keys():
		held[k] -= 1
		if held[k] <= 0:
			Input.action_release(k)
			held.erase(k)
	while not steps.is_empty() and st >= steps[0][0]:
		var s: Array = steps.pop_front()
		var act: String = s[1]
		if act == "quit":
			get_tree().quit()
			return
		Input.action_press(act)
		held[act] = 3
	if path.ends_with("battle.tscn") and st > BATTLE_CAP:
		get_tree().quit()


func _plan(path: String) -> void:
	steps = []
	match path.get_file():
		"title.tscn":
			if menus:
				steps = [[3.2, "m_accept"], [4.6, "p_down"], [5.0, "p_up"], [5.8, "m_accept"]]
		"char_select.tscn":
			if menus:
				# scroll a full lap of the roster, landing on the target fighter, lock, go
				var t := 1.2
				for i in FighterData.ORDER.size() - 1:
					steps.append([t, "p_right"])
					t += 0.75
				steps.append([t + 0.5, "m_accept"])
				steps.append([t + 2.4, "m_accept"])
		"stage_select.tscn":
			if menus:
				var t := 1.4
				for i in Stage.ORDER.size() - 1:
					steps.append([t, "p_right"])
					t += 1.5
				steps.append([t + 1.7, "m_accept"])
		"battle.tscn":
			if menus_only:
				steps = [[4.6, "quit"]]
		"results.tscn":
			steps = [[RESULTS_HOLD, "quit"]]
