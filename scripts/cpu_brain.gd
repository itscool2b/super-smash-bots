class_name CpuBrain
extends RefCounted
## CPU opponent. It produces the same input dictionary a human controller does, so bots obey all the rules.
## It re-plans every few frames (reaction time by difficulty) and recovers when it is off-stage.

const REACT := [20, 11, 5]
const ACCURACY := [0.55, 0.8, 0.95]
const DEFENSE := [0.3, 1.0, 1.7]
const PLAYER_FOCUS := 0.2
const CROWD_PENALTY := 220.0  # spread bots out instead of all piling on one fighter

var f: Fighter
var level := 1
var ai: Dictionary
var target: Fighter
var retarget_t := 0
var think_t := 0
var move_x := 0.0
var hold_jump := 0
var hold_shd := 0
var hold_spc := 0
var hold_down := 0
var jump_cool := 0
var rng := RandomNumberGenerator.new()


func _init(fighter: Fighter, lvl: int) -> void:
	f = fighter
	level = clampi(lvl, 0, 2)
	ai = f.data.ai
	if Game.sim_seed >= 0:
		rng.seed = hash(Game.sim_seed * 31 + f.slot)
	else:
		rng.randomize()
	think_t = rng.randi_range(0, 10)


func think(battle: Node) -> Dictionary:
	var inp: Dictionary = Fighter.EMPTY_INPUT.duplicate()
	if f.state == Fighter.S.DEAD:
		return inp
	if f.state == Fighter.S.REVIVE:
		if f.state_t > 30 + level * 10 and rng.randf() < 0.05:
			inp.x = 0.6 * (1 if rng.randf() < 0.5 else -1)
		return inp
	jump_cool = maxi(0, jump_cool - 1)
	if hold_jump > 0:
		inp.jump = true
		hold_jump -= 1
	if hold_shd > 0:
		inp.shd = true
		hold_shd -= 1
	if hold_spc > 0:
		inp.spc = true
		hold_spc -= 1
	_update_target(battle)
	var main: Rect2 = battle.stage.main
	var off := f.position.x < main.position.x - 4 or f.position.x > main.end.x + 4 or (not f.grounded and f.position.y > main.position.y + 10)
	if f.state == Fighter.S.HITSTUN:
		# survival DI: up and toward the stage center
		if level > 0 and f.kb_vel.length() > 700:
			inp.x = -signf(f.position.x) * 0.8
			inp.y = -0.6
		return inp
	if off:
		return _recover(inp, main)
	if hold_down > 0:
		hold_down -= 1
		inp.y = 1.0
		inp.x = 0.0
		return inp
	think_t -= 1
	if think_t <= 0:
		think_t = REACT[level] + rng.randi_range(-2, 3)
		_decide(inp, battle, main)
	else:
		inp.x = move_x
	# never walk off the main stage while the target is off-stage
	if f.grounded and f.plat == main and target != null:
		var nx: float = f.position.x + signf(inp.x) * 70.0
		if (nx < main.position.x + 10 or nx > main.end.x - 10) and not inp.atk_p and not inp.spc_p:
			inp.x = 0.0
	return inp


func _update_target(battle: Node) -> void:
	retarget_t -= 1
	if target != null and (target.stocks <= 0 or target.state == Fighter.S.DEAD):
		target = null
	if retarget_t > 0 and target != null:
		return
	retarget_t = 45
	var best: Fighter = null
	var best_s := INF
	for o: Fighter in battle.fighters:
		if o == f or o.stocks <= 0 or o.state == Fighter.S.DEAD:
			continue
		var s := f.position.distance_to(o.position) - o.percent * (1.8 if Game.demo_ai else 0.9) + rng.randf() * 150.0
		if not o.is_cpu:
			s -= PLAYER_FOCUS * 400.0
		if o.state == Fighter.S.REVIVE:
			s += 500.0
		for other: Fighter in battle.fighters:
			if other != f and other.is_cpu and other.brain != null and other.brain.target == o:
				s += CROWD_PENALTY
		if s < best_s:
			best_s = s
			best = o
	target = best


func _threatened(battle: Node) -> bool:
	for o: Fighter in battle.fighters:
		if o == f or o.state != Fighter.S.ATTACK:
			continue
		if o.position.distance_to(f.position) > 170.0:
			continue
		var wins: Array = o.move.get("win", [])
		if not wins.is_empty() and o.move_t < wins[0].s:
			return true
	for p: Projectile in battle.projectiles:
		if p.owner_f == f or not p.can_hit() and not p.pd.has("fuse"):
			continue
		var to := f.center() - p.position
		if to.length() < 190.0 and (p.vel.length() < 10.0 or p.vel.dot(to) > 0):
			return true
	return false


func _decide(inp: Dictionary, battle: Node, main: Rect2) -> void:
	move_x = 0.0
	if target == null:
		return
	var can_act := f.state == Fighter.S.GROUND or f.state == Fighter.S.AIR
	var dx := target.position.x - f.position.x
	var dy := target.position.y - f.position.y
	var adx := absf(dx)
	var sx := 1.0 if dx >= 0 else -1.0
	var acc: float = ACCURACY[level]
	# demo/trailer mode only: trade defense for aggression so the footage is wall-to-wall action
	var def_k := 0.4 if Game.demo_ai else 1.0
	var atk_k := 1.45 if Game.demo_ai else 1.0
	var target_off := target.position.x < main.position.x or target.position.x > main.end.x

	# --- defense
	if can_act and _threatened(battle) and rng.randf() < ai.shield * DEFENSE[level] * 1.6 * def_k:
		if ai.counter > 0.0 and rng.randf() < ai.counter * 1.5:
			inp.spc_p = true
			inp.y = 1.0
		elif f.grounded:
			hold_shd = rng.randi_range(8, 20)
			inp.shd = true
			inp.shd_p = true
		elif not f.airdodge_used:
			inp.shd_p = true
			inp.shd = true
		return
	if not can_act:
		move_x = sx * 0.5
		inp.x = move_x
		return

	# --- close range
	if adx < 95.0 and dy > -60.0 and dy < 50.0:
		if rng.randf() < acc * (0.45 + ai.aggro * 0.6) * atk_k:
			var r := rng.randf()
			if f.grounded:
				if f.facing == int(sx) and r < 0.35:
					_atk(inp, 0, 0)
				elif r < 0.8 or f.facing != int(sx):
					_atk(inp, sx, 0)
				else:
					_atk(inp, 0, 1)
			else:
				if f.facing != int(sx) or r < 0.6:
					_atk(inp, 0, 0)
				else:
					_atk(inp, sx, 0)
			return
		move_x = -sx * 0.6 if rng.randf() < 0.3 else 0.0
		inp.x = move_x
		return
	# --- target above
	if adx < 90.0 and dy < -60.0 and dy > -220.0:
		if dy > -140.0 and rng.randf() < acc:
			_atk(inp, 0, -1)
			return
		if f.grounded or f.air_jumps_left > 0:
			_jump(inp, 14)
			return
	# --- target below while airborne
	if not f.grounded and adx < 70.0 and dy > 20.0 and dy < 190.0 and rng.randf() < acc:
		var over_stage := f.position.x > main.position.x and f.position.x < main.end.x
		if f.id == "grok" and over_stage and rng.randf() < 0.5:
			_spc(inp, 0, 1)
		elif f.id == "hermes" and rng.randf() < 0.4:
			_spc(inp, 0, 1)
		else:
			_atk(inp, 0, 1)
		return
	# --- character-specific specials
	match f.id:
		"dot":
			if adx < 220.0 and absf(dy) < 80 and rng.randf() < 0.08:
				_spc(inp, 0, 1)
				return
		"muse":
			if adx > 160.0 and adx < 320.0 and rng.randf() < 0.05:
				_spc(inp, 0, 1)
				return
		"grok":
			if adx < 170.0 and absf(dy) < 60 and f.facing == int(sx) and rng.randf() < 0.15:
				_spc(inp, 0, 0)
				return
	# --- zoning / approach specials
	if adx > 200.0 and adx < 760.0 and absf(dy) < 150.0 and rng.randf() < ai.zoning * 0.45 * acc:
		if f.facing == int(sx) and f.id != "grok":
			_spc(inp, 0, 0)
			if f.id == "claude":
				hold_spc = rng.randi_range(6, 70)
		elif f.id in ["claude", "dot"]:
			_spc(inp, sx, 0)
		else:
			move_x = sx
			inp.x = sx
		return
	if adx > 200.0 and adx < 480.0 and absf(dy) < 50.0 and f.grounded and f.id in ["grok", "hermes", "muse"] and rng.randf() < 0.07 * ai.aggro and not target_off:
		_spc(inp, sx, 0)
		return

	# --- movement
	move_x = sx if adx > 70.0 else 0.0
	if target_off and f.grounded:
		move_x = sx * 0.5
	inp.x = move_x
	if dy < -110.0 and adx < 300.0 and (f.grounded or f.air_jumps_left > 0) and rng.randf() < 0.6:
		_jump(inp, 14)
	elif f.grounded and f.plat_soft and dy > 60.0:
		hold_down = 7
		inp.down_p = true
		inp.y = 1.0
		inp.x = 0.0
	elif f.grounded and rng.randf() < 0.05 * ai.aggro * atk_k:
		_jump(inp, 4 if rng.randf() < 0.5 else 14)


func _atk(inp: Dictionary, x: float, y: float) -> void:
	inp.atk_p = true
	inp.x = x
	inp.y = y


func _spc(inp: Dictionary, x: float, y: float) -> void:
	inp.spc_p = true
	inp.spc = true
	inp.x = x
	inp.y = y


func _jump(inp: Dictionary, frames: int) -> void:
	if jump_cool > 0:
		return
	inp.jump_p = true
	inp.jump = true
	hold_jump = frames
	jump_cool = 10


func _recover(inp: Dictionary, main: Rect2) -> Dictionary:
	var toward := -1.0 if f.position.x > 0 else 1.0
	var edge_x := main.position.x if f.position.x < 0 else main.end.x
	var below := f.position.y - main.position.y
	var under := f.position.x > main.position.x - f.w * 0.5 and f.position.x < main.end.x + f.w * 0.5 and below > 10
	inp.x = toward
	if under:
		inp.x = -toward
	if f.state == Fighter.S.ATTACK and f.move.get("kind", "") == "teleport":
		var goal := Vector2(edge_x + toward * 40.0, main.position.y - 30.0)
		var d := (goal - f.center()).normalized()
		if d.y > -0.25:
			d.y = -0.25
		d = d.normalized()
		inp.x = d.x
		inp.y = d.y
		return inp
	if f.state != Fighter.S.AIR:
		return inp
	var hdist := absf(f.position.x - edge_x)
	var falling := f.vel.y > 40.0
	if (falling or below > 140.0) and jump_cool <= 0 and f.air_jumps_left > 0 and below > -60.0:
		inp.jump_p = true
		inp.jump = true
		jump_cool = 16
		return inp
	if under:
		return inp
	if f.air_jumps_left == 0 and falling and jump_cool <= 0 and (below > 20.0 or hdist > 360.0):
		if f.id == "hermes" and hdist > 300.0 and below < 40.0 and rng.randf() < 0.5:
			_spc(inp, toward, 0)
		else:
			_spc(inp, toward * 0.5, -1)
			inp.x = toward * 0.4
		jump_cool = 30
	return inp
