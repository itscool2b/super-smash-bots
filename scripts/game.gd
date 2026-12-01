extends Node
## Global state: menu selections, input map, synthesized sound effects, scene flow.

const LEVEL_NAMES := ["Easy", "Normal", "Hard"]

var player_fighter := "claude"
var stocks := 3
var cpu_level := 1
var stage_id := "rack42"
var transitioning := false
var _wipe: Wipe
var last_result: Dictionary = {}
var show_hitboxes := false
var autotest := false     # run a 5-CPU match headlessly and quit (--autotest)
var input_test := false   # drive the human controls from tools/input_driver.gd (--inputtest)
var idle_player := false  # with --autotest: slot 0 stays a human that never presses anything (--idle)
var autoshot := ""        # save a screenshot and quit (--shot=<scene>)
var no_puppets := false   # skip building fighter puppets (--nopuppets, determinism test)
var sim_seed := -1        # >= 0: seed every CPU brain from it (--seed=N, reproducible matches)
var anim_test := false    # run the animation/combat coverage test and quit (--animtest)
var demo := false         # attract/trailer mode: all-CPU matches driven by tools/demo_director.gd (--demo)
var demo_ai := false      # aggressive "showcase" CPU tuning, demo only (--demo, or --demoai for headless tests)

var sfx: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input()
	_make_sfx()
	for i in 10:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)
	var layer := CanvasLayer.new()
	layer.layer = 120
	add_child(layer)
	_wipe = Wipe.new()
	layer.add_child(_wipe)
	var demo_cpu := -1
	var demo_stocks := -1
	for arg in OS.get_cmdline_user_args():
		if arg == "--autotest":
			autotest = true
		elif arg == "--inputtest":
			input_test = true
			call_deferred("goto", "res://scenes/battle.tscn")
		elif arg == "--idle":
			idle_player = true
		elif arg.begins_with("--shot="):
			autoshot = arg.substr(7)
		elif arg.begins_with("--fighter="):
			player_fighter = arg.substr(10)
		elif arg.begins_with("--stage="):
			stage_id = arg.substr(8)
		elif arg == "--nopuppets":
			no_puppets = true
		elif arg.begins_with("--seed="):
			sim_seed = int(arg.substr(7))
		elif arg == "--demo":
			demo = true
			demo_ai = true
		elif arg == "--demoai":
			demo_ai = true
		elif arg.begins_with("--cpu="):
			demo_cpu = clampi(int(arg.substr(6)), 0, 2)
		elif arg.begins_with("--stocks="):
			demo_stocks = clampi(int(arg.substr(9)), 1, 5)
		elif arg == "--animtest":
			anim_test = true
			call_deferred("goto", "res://tools/anim_test.tscn")
	# --cpu / --stocks only apply to the demo and headless test modes, never to a normal launch
	if demo or demo_ai or autotest:
		if demo_cpu >= 0:
			cpu_level = demo_cpu
		if demo_stocks >= 0:
			stocks = demo_stocks
	if demo:
		add_child(load("res://tools/demo_director.gd").new())
	elif autotest:
		call_deferred("goto", "res://scenes/battle.tscn")
	elif autoshot != "":
		call_deferred("goto", "res://scenes/%s.tscn" % autoshot.get_slice(":", 0).get_slice("@", 0))
		_take_shot.call_deferred()


## Debug helper: --shot=<scene>[:page][@frames] saves tools/shot_<name>.png after N frames and quits.
func _take_shot() -> void:
	var frames := 40
	if autoshot.contains("@"):
		frames = int(autoshot.get_slice("@", 1))
	for i in frames:
		await get_tree().process_frame
	var base := "res://tools/shot_%s" % autoshot.get_slice("@", 0).replace(":", "_")
	var img := get_viewport().get_texture().get_image()
	img.save_png(base + ".png")
	# --burst=N,step also saves N more frames, `step` frames apart (VFX review)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--burst="):
			var n := int(arg.substr(8).get_slice(",", 0))
			var step := maxi(1, int(arg.substr(8).get_slice(",", 1)))
			for k in n:
				for j in step:
					await get_tree().process_frame
				get_viewport().get_texture().get_image().save_png("/tmp/burst_%02d.png" % k)
	get_tree().quit()


## Changes scene behind an animated diagonal wipe (instant in test modes).
func goto(path: String) -> void:
	if autotest or autoshot != "" or input_test or not is_inside_tree():
		get_tree().change_scene_to_file(path)
		return
	if transitioning:
		return
	transitioning = true
	_wipe.active = true
	_wipe.p = 0.0
	play("swing", 0.7, -4.0)
	var tw := create_tween()
	tw.tween_property(_wipe, "p", 1.0, 0.32).set_trans(Tween.TRANS_LINEAR)
	tw.tween_callback(func() -> void: get_tree().change_scene_to_file(path))
	tw.tween_interval(0.08)
	tw.tween_property(_wipe, "p", 2.0, 0.4).set_trans(Tween.TRANS_LINEAR)
	tw.tween_callback(func() -> void:
		_wipe.active = false
		transitioning = false)


## Three slanted bands (gold, red, ink) sweep across to cover the screen, then sweep off.
class Wipe extends Node2D:
	var p := 0.0
	var active := false

	func _process(_delta: float) -> void:
		if active:
			queue_redraw()

	func _draw() -> void:
		if not active:
			return
		var vs := get_viewport_rect().size
		var slant := vs.y * 0.35
		var cols := [UiUtil.GOLD, UiUtil.RED, UiUtil.INK]
		for i in 3:
			var xt := -vs.x - slant
			var xf := vs.x + slant
			if p <= 1.0:
				var k := clampf(p * 1.3 - i * 0.15, 0.0, 1.0)
				xf = lerpf(-slant - 20.0, vs.x + 20.0, UiUtil.ease_out(k))
			else:
				var q := clampf((p - 1.0) * 1.3 - (2 - i) * 0.15, 0.0, 1.0)
				xt = lerpf(-slant - 20.0, vs.x + 20.0, UiUtil.ease_out(q))
			if xf <= xt:
				continue
			draw_colored_polygon(PackedVector2Array([Vector2(xt + slant, 0), Vector2(xf + slant, 0), Vector2(xf, vs.y), Vector2(xt, vs.y)]), cols[i])


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F1:
		show_hitboxes = not show_hitboxes


# ---------------------------------------------------------------- input
func _setup_input() -> void:
	_action("p_left", [KEY_A, KEY_LEFT], [JOY_BUTTON_DPAD_LEFT], JOY_AXIS_LEFT_X, -1.0)
	_action("p_right", [KEY_D, KEY_RIGHT], [JOY_BUTTON_DPAD_RIGHT], JOY_AXIS_LEFT_X, 1.0)
	_action("p_up", [KEY_W, KEY_UP], [JOY_BUTTON_DPAD_UP], JOY_AXIS_LEFT_Y, -1.0)
	_action("p_down", [KEY_S, KEY_DOWN], [JOY_BUTTON_DPAD_DOWN], JOY_AXIS_LEFT_Y, 1.0)
	_action("p_jump", [KEY_SPACE, KEY_C], [JOY_BUTTON_A, JOY_BUTTON_Y])
	_action("p_attack", [KEY_J, KEY_Z], [JOY_BUTTON_X])
	_action("p_special", [KEY_K, KEY_X], [JOY_BUTTON_B])
	_action("p_shield", [KEY_L, KEY_V, KEY_SHIFT], [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER])
	_action("p_pause", [KEY_ESCAPE, KEY_P], [JOY_BUTTON_START])
	_action("m_accept", [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_J, KEY_Z], [JOY_BUTTON_A, JOY_BUTTON_START])
	_action("m_back", [KEY_ESCAPE, KEY_BACKSPACE, KEY_K, KEY_X], [JOY_BUTTON_B])


func _action(name: String, keys: Array, buttons: Array, axis := -1, axis_dir := 0.0) -> void:
	if InputMap.has_action(name):
		InputMap.erase_action(name)
	InputMap.add_action(name, 0.3)
	for k in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(name, e)
	for b in buttons:
		var j := InputEventJoypadButton.new()
		j.button_index = b
		InputMap.action_add_event(name, j)
	if axis >= 0:
		var m := InputEventJoypadMotion.new()
		m.axis = axis
		m.axis_value = axis_dir
		InputMap.action_add_event(name, m)


## Menu direction helper: returns -1/0/1 for a pair of directional actions (keys, d-pad and stick).
func menu_dir(neg: String, pos: String) -> int:
	if Input.is_action_just_pressed(neg):
		return -1
	if Input.is_action_just_pressed(pos):
		return 1
	return 0


# ---------------------------------------------------------------- sound
func play(name: String, pitch := 1.0, volume_db := 0.0) -> void:
	if not sfx.has(name) or autotest:
		return
	var p := _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	p.stream = sfx[name]
	p.pitch_scale = pitch * randf_range(0.95, 1.05)
	p.volume_db = volume_db
	p.play()


func _make_sfx() -> void:
	sfx["hit_light"] = _synth(0.09, 520.0, 180.0, 0.55, 0.7, "square")
	sfx["hit_heavy"] = _synth(0.22, 260.0, 60.0, 0.65, 0.9, "square")
	sfx["swing"] = _synth(0.08, 900.0, 400.0, 0.85, 0.25, "noise")
	sfx["jump"] = _synth(0.12, 300.0, 720.0, 0.0, 0.35, "sine")
	sfx["land"] = _synth(0.05, 160.0, 90.0, 0.6, 0.25, "noise")
	sfx["shield"] = _synth(0.12, 1200.0, 900.0, 0.1, 0.35, "sine")
	sfx["special"] = _synth(0.18, 400.0, 1100.0, 0.1, 0.35, "triangle")
	sfx["ko"] = _synth(0.7, 180.0, 40.0, 0.7, 1.0, "square")
	sfx["counter"] = _synth(0.25, 1400.0, 700.0, 0.0, 0.5, "triangle")
	sfx["select"] = _synth(0.05, 880.0, 880.0, 0.0, 0.3, "square")
	sfx["confirm"] = _synth(0.18, 520.0, 1040.0, 0.0, 0.4, "square")
	sfx["back"] = _synth(0.12, 600.0, 300.0, 0.0, 0.35, "square")
	sfx["count"] = _synth(0.15, 660.0, 660.0, 0.0, 0.4, "square")
	sfx["go"] = _synth(0.4, 880.0, 1320.0, 0.0, 0.45, "square")
	sfx["boom"] = _synth(0.35, 120.0, 40.0, 0.9, 0.8, "noise")


## Builds a short 16-bit mono sample: a frequency sweep mixed with noise, with a fast decay envelope.
func _synth(dur: float, f0: float, f1: float, noise: float, vol: float, shape: String) -> AudioStreamWAV:
	var rate := 22050
	var n := int(dur * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / n
		var f := lerpf(f0, f1, t)
		phase += f / rate
		var ph := fmod(phase, 1.0)
		var v := 0.0
		match shape:
			"sine": v = sin(ph * TAU)
			"square": v = 1.0 if ph < 0.5 else -1.0
			"triangle": v = 4.0 * absf(ph - 0.5) - 1.0
			"noise": v = 0.0
		var nz := randf_range(-1.0, 1.0)
		lp = lerpf(lp, nz, 0.35)
		v = lerpf(v, lp * 1.6, noise if shape != "noise" else 1.0)
		var env := pow(1.0 - t, 2.0) * minf(1.0, t * 80.0 + 0.05)
		var s := int(clampf(v * env * vol * 0.6, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, s)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = data
	return w
