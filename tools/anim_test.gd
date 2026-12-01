extends Node
## Animation coverage test: `godot --headless --fixed-fps 60 -- --animtest [--seed=N]`
## 1. Every mascot has every clip the fighter can ask for, and each attack clip is exactly as
##    long as its move (move.len / 60 s).
## 2. A real seeded match runs with puppets while invariants are checked every frame:
##    - an attack clip's play position equals move_t / 60 (art stays on the hitbox frames)
##    - during hit-lag the clip does not move (the hit-stop is visible, and frozen)
##    - the puppet is hidden exactly while the fighter is dead
##    - smears only show inside the move's active window (+2 fade frames)
## The companion check that animation never changes combat is tools/animtest.sh, which runs the
## same seeded match with and without puppets and diffs the results.

const COMMON := ["idle", "run", "jump", "airjump", "fall", "land", "shield", "roll", "spotdodge", "airdodge",
	"hurt", "tumble", "helpless", "dizzy", "revive", "intro", "victory", "clap"]
const MATCH_FRAMES := 4200

var battle: Node
var frames := 0
var counts := {"sync": 0, "freeze": 0, "smear": 0, "visible": 0}
var errors: Array[String] = []
var prev: Dictionary = {}


func _ready() -> void:
	process_physics_priority = 100  # check after the battle has ticked this frame
	for id: String in FighterData.ORDER:
		var p := Puppet.make(id, {"seed": 1})
		add_child(p)
		var data := FighterData.get_data(id)
		var needed: Array = COMMON.duplicate()
		needed.append_array(data.moves.keys())
		if id == "claude":
			needed.append("counter_hit")
		for c: String in needed:
			if not p.has_clip(c):
				errors.append("%s: missing clip %s" % [id, c])
		for mid: String in data.moves:
			if p.has_clip(mid):
				var want: float = float(data.moves[mid].len) / 60.0
				var got := p.player.get_animation(mid).length
				if absf(got - want) > 0.0001:
					errors.append("%s: clip %s is %.4fs, move is %.4fs" % [id, mid, got, want])
		p.queue_free()
	Game.autotest = true
	battle = load("res://scenes/battle.tscn").instantiate()
	add_child(battle)


func _physics_process(_delta: float) -> void:
	if battle == null or not is_instance_valid(battle) or battle.fighters.is_empty():
		return
	frames += 1
	for f: Fighter in battle.fighters:
		if f.puppet == null:
			errors.append("%s has no puppet" % f.id)
			continue
		var dead := f.state == Fighter.S.DEAD
		if f.puppet.visible == dead:
			errors.append("f%d %s: puppet visible=%s while dead=%s" % [frames, f.id, f.puppet.visible, dead])
		counts.visible += 1
		var pos := f.puppet.clip_pos()
		if f.state == Fighter.S.ATTACK and f.puppet.clip == f.move_id:
			counts.sync += 1
			if absf(pos - f.move_t / 60.0) > 0.0011:
				errors.append("f%d %s %s: clip at %.4f, move_t %d" % [frames, f.id, f.move_id, pos, f.move_t])
		var p0: Array = prev.get(f, [])
		if f.hitlag > 0 and not p0.is_empty() and p0[0] == f.anim_key and int(p0[2]) > 0:
			counts.freeze += 1
			if absf(pos - float(p0[1])) > 0.000001:
				errors.append("f%d %s: clip moved during hit-lag (%s %.4f -> %.4f)" % [frames, f.id, f.anim_key, p0[1], pos])
		prev[f] = [f.anim_key, pos, f.hitlag]
		if f.smear and f.smear.visible:
			counts.smear += 1
			var wins: Array = f.move.get("win", [])
			if f.state != Fighter.S.ATTACK or wins.is_empty() or f.move_t < int(wins[0].s) or f.move_t > int(wins[wins.size() - 1].e) + 2:
				errors.append("f%d %s: smear visible outside the active window" % [frames, f.id])
	if frames >= MATCH_FRAMES or battle.ended:
		_report()


func _report() -> void:
	set_physics_process(false)
	print("ANIMTEST frames=%d sync=%d freeze=%d smear=%d visible=%d errors=%d" % [frames, counts.sync, counts.freeze, counts.smear, counts.visible, errors.size()])
	for e in errors.slice(0, 20):
		print("  ERROR ", e)
	print("ANIMTEST " + ("PASS" if errors.is_empty() and counts.sync > 100 and counts.freeze > 10 else "FAIL"))
	get_tree().quit(0 if errors.is_empty() else 1)
