class_name Fighter
extends Node2D
## One fighter: state machine, kinematic movement against the stage, moves, damage and knockback.
## Driven by an input dictionary that comes from the keyboard/gamepad or from a CpuBrain.

enum S { GROUND, AIR, ATTACK, HITSTUN, SHIELD, DODGE, HELPLESS, SHIELDBREAK, LANDING, DEAD, REVIVE }

const DT := 1.0 / 60.0
const KB_SCALE := 12.0
const KB_DECAY := 1200.0
const SHIELD_MAX := 50.0
const BUF := 6
const EMPTY_INPUT := {"x": 0.0, "y": 0.0, "jump": false, "jump_p": false, "atk_p": false, "spc_p": false,
	"spc": false, "shd": false, "shd_p": false, "down_p": false}

var id := ""
var data: Dictionary
var slot := 0
var is_cpu := true
var brain: CpuBrain
var battle: Node

var vel := Vector2.ZERO
var kb_vel := Vector2.ZERO
var facing := 1
var grounded := false
var plat := Rect2()
var plat_soft := false
var state := S.AIR
var state_t := 0
var hitstun := 0
var hitlag := 0
var percent := 0.0
var stocks := 3
var air_jumps_left := 1
var airdodge_used := false
var invuln := 0
var shield_hp := SHIELD_MAX
var shield_stun := 0
var move_id := ""
var move: Dictionary = {}
var move_t := 0
var move_air := false
var hit_sets: Array = []
var charge := 0
var charging := false
var fastfall := false
var short_hop_done := true
var drop_t := 0
var down_hold := 0
var dead_t := 0
var land_lag := 0
var ledge_invuln_ready := true  # ledge-climb invulnerability refreshes only after a real landing
var dodge_kind := ""
var dodge_dir := Vector2.ZERO
var counter_hit := false
var last_hit_by: Fighter = null
var last_hit_frame := -9999
var flash := 0
var anim_t := 0.0
var walk_phase := 0.0
var land_squash := 0.0
var tumble := 0.0
var input: Dictionary = EMPTY_INPUT.duplicate()
var buf_atk := 0
var buf_spc := 0
var buf_jump := 0
var buf_atk_dir := Vector2.ZERO  # stick direction when attack/special was pressed (used by buffered moves)
var buf_spc_dir := Vector2.ZERO
var kos := 0
var falls := 0
var dealt := 0.0
var w := 58.0
var h := 70.0
# animation bookkeeping (display only: combat never reads these)
var puppet: Puppet
var back_fx: Node2D
var front_fx: Node2D
var anim_key := ""
var move_serial := 0
var hit_serial := 0
var land_serial := 0
var jump_serial := 0
var land_frame := -999
var airjump_frame := -999
var hit_kb := 0.0
var prev_vel := Vector2.ZERO
var smear: AnimatedSprite2D
var smear2: AnimatedSprite2D
var mark: AnimatedSprite2D
var impact_frames := 0      # inverted impact frame: "paper" (victim) or "ink" (attacker) silhouette
var frozen_tick := false    # this tick was swallowed by hit-lag (the animation freezes with it)
var impact_role := ""


func setup(fighter_id: String, slot_i: int, cpu: bool, b: Node, stock_count: int) -> void:
	id = fighter_id
	data = FighterData.get_data(id)
	slot = slot_i
	is_cpu = cpu
	battle = b
	stocks = stock_count
	w = data.w
	h = data.h
	air_jumps_left = data.air_jumps
	mark_size = Brand.mascot_size(id)
	if cpu:
		brain = CpuBrain.new(self, Game.cpu_level)
	z_index = 30 + slot * 40
	back_fx = FighterFx.new()
	back_fx.f = self
	back_fx.z_index = -20
	add_child(back_fx)
	if not Game.no_puppets:
		puppet = Puppet.make(id, {"seed": slot, "feather": 1.6})
		add_child(puppet)
		for i in 2:
			var sm := AnimatedSprite2D.new()
			sm.sprite_frames = Fx.frames()
			sm.animation = "arc"
			sm.material = Fx.tint_material(vfx_color())
			sm.visible = false
			sm.z_index = 6
			puppet.flip.add_child(sm)
			if i == 0:
				smear = sm
			else:
				smear2 = sm
		mark = AnimatedSprite2D.new()
		mark.sprite_frames = Fx.frames()
		mark.animation = "sweat"
		mark.visible = false
		mark.z_index = 12
		add_child(mark)
	front_fx = FighterFx.new()
	front_fx.f = self
	front_fx.front = true
	front_fx.z_index = 20
	add_child(front_fx)


func hurtbox() -> Rect2:
	return Rect2(position.x - w * 0.5, position.y - h, w, h)


func center() -> Vector2:
	return position + Vector2(0, -h * 0.5)


func is_dead() -> bool:
	return state == S.DEAD


func is_invuln() -> bool:
	if invuln > 0 or state == S.REVIVE or state == S.DEAD:
		return true
	if state == S.DODGE:
		match dodge_kind:
			"roll": return state_t >= 3 and state_t <= 17
			"spot": return state_t >= 2 and state_t <= 16
			"air": return state_t >= 2 and state_t <= 20
	if state == S.ATTACK and move.get("kind", "") == "teleport" and move_t < move.teleport.f:
		return true
	return false


func counter_active() -> bool:
	if state != S.ATTACK or move.get("kind", "") != "counter" or counter_hit:
		return false
	return move_t >= move.counter.s and move_t <= move.counter.e


# ================================================================ main tick
func tick() -> void:
	frozen_tick = false
	_sim()


## Display pass, run by the battle after every fighter has ticked AND hits are resolved, so the
## contact frame already shows the hurt pose and impact flash. Never changes combat state.
func animate() -> void:
	if puppet != null:
		_animate()


func _sim() -> void:
	anim_t += DT
	if flash > 0:
		flash -= 1
	if land_squash > 0.0:
		land_squash = maxf(0.0, land_squash - DT * 5.0)
	if state == S.DEAD:
		dead_t -= 1
		if dead_t <= 0 and stocks > 0:
			_respawn()
		return
	_buffer_inputs()
	if hitlag > 0:
		hitlag -= 1
		frozen_tick = true
		return
	if invuln > 0:
		invuln -= 1
	if drop_t > 0:
		drop_t -= 1
	state_t += 1
	if state != S.SHIELD:
		shield_hp = minf(SHIELD_MAX, shield_hp + 0.16)
	match state:
		S.GROUND: _st_ground()
		S.AIR: _st_air()
		S.ATTACK: _st_attack()
		S.HITSTUN: _st_hitstun()
		S.SHIELD: _st_shield()
		S.DODGE: _st_dodge()
		S.HELPLESS: _air_drift(0.6)
		S.SHIELDBREAK:
			if grounded:
				vel.x = move_toward(vel.x, 0, 2400 * DT)
			if state_t > 140:
				_set_state(S.GROUND if grounded else S.AIR)
		S.LANDING:
			vel.x = move_toward(vel.x, 0, 2600 * DT)
			if state_t >= land_lag:
				_set_state(S.GROUND)
		S.REVIVE:
			var i := input
			if state_t > 150 or absf(i.x) > 0.5 or i.jump_p or i.atk_p or i.spc_p or i.y > 0.5:
				_set_state(S.AIR)
				invuln = 100
			return
	_physics()
	_check_blast()


func _buffer_inputs() -> void:
	if input.atk_p:
		buf_atk = BUF
		buf_atk_dir = Vector2(input.x, input.y)
	else:
		buf_atk = maxi(0, buf_atk - 1)
	if input.spc_p:
		buf_spc = BUF
		buf_spc_dir = Vector2(input.x, input.y)
	else:
		buf_spc = maxi(0, buf_spc - 1)
	buf_jump = BUF if input.jump_p else maxi(0, buf_jump - 1)


## Direction for a buffered move: the one held when the button was pressed, so a quick
## Up+Special tapped during another move still comes out as Up+Special. If the stick was
## neutral at the press, a direction pressed a moment later still counts.
func _move_dir(pressed: Vector2) -> Vector2:
	return pressed if pressed.length() > 0.4 else Vector2(input.x, input.y)


func _set_state(s: int) -> void:
	state = s
	state_t = 0
	state_serial += 1


# ================================================================ states
func _st_ground() -> void:
	var x: float = input.x
	if buf_jump > 0:
		_jump_ground()
		return
	if input.shd:
		vel.x *= 0.5
		_set_state(S.SHIELD)
		return
	if buf_atk > 0:
		buf_atk = 0
		_start_move(_attack_id())
		return
	if buf_spc > 0:
		buf_spc = 0
		_start_move(_special_id())
		return
	# holding down for a few frames drops through a thin platform (down + attack in that window = down tilt)
	down_hold = down_hold + 1 if input.y > 0.5 else 0
	if plat_soft and down_hold >= 5:
		down_hold = 0
		drop_t = 14
		grounded = false
		position.y += 3
		_set_state(S.AIR)
		return
	if absf(x) > 0.15:
		facing = 1 if x > 0 else -1
		vel.x = move_toward(vel.x, x * data.walk, 3600 * DT)
		walk_phase += DT * 14.0 * absf(x)
	else:
		vel.x = move_toward(vel.x, 0, 3000 * DT)
		walk_phase = lerpf(walk_phase, roundf(walk_phase / PI) * PI, 0.3)


func _jump_ground() -> void:
	buf_jump = 0
	vel.y = -data.jump
	grounded = false
	short_hop_done = false
	_set_state(S.AIR)
	land_squash = -0.6
	Game.play("jump", 1.0, -6.0)
	battle.fx.dust(position, 6)


func _st_air() -> void:
	if not short_hop_done:
		if vel.y < 0 and not input.jump and state_t < 10:
			vel.y *= 0.55
			short_hop_done = true
		elif state_t >= 10 or vel.y >= 0:
			short_hop_done = true
	if buf_jump > 0 and air_jumps_left > 0:
		buf_jump = 0
		air_jumps_left -= 1
		jump_serial += 1
		airjump_frame = battle.frame
		vel.y = -data.air_jump
		vel.x = input.x * data.air
		fastfall = false
		short_hop_done = true
		land_squash = -0.5
		Game.play("jump", 1.25, -8.0)
		battle.fx.ring(position + Vector2(0, -6), Color(1, 1, 1, 0.6), 10, 36, 0.25)
		return
	if buf_atk > 0:
		buf_atk = 0
		_start_move(_attack_id())
		return
	if buf_spc > 0:
		buf_spc = 0
		_start_move(_special_id())
		return
	if input.shd_p and not airdodge_used:
		_start_dodge("air")
		return
	if input.down_p and vel.y > -150:
		fastfall = true
	_air_drift(1.0)


func _air_drift(mult: float) -> void:
	var x: float = input.x
	if absf(x) > 0.15:
		vel.x = move_toward(vel.x, x * data.air, 2100 * DT * mult)
	else:
		vel.x = move_toward(vel.x, 0, 500 * DT)


func _st_hitstun() -> void:
	hitstun -= 1
	if grounded:
		vel.x = move_toward(vel.x, 0, 2000 * DT)
	if hitstun <= 0:
		_set_state(S.GROUND if grounded else S.AIR)


func _st_shield() -> void:
	shield_hp -= 0.13
	vel.x = move_toward(vel.x, 0, 2600 * DT)
	if shield_hp <= 0:
		_shield_break()
		return
	if shield_stun > 0:
		shield_stun -= 1
		return
	if buf_jump > 0:
		_jump_ground()
	elif not input.shd:
		_set_state(S.GROUND)
	elif input.y > 0.7:
		_start_dodge("spot")
	elif absf(input.x) > 0.7:
		_start_dodge("roll")


func _shield_break() -> void:
	shield_hp = SHIELD_MAX * 0.5
	_set_state(S.SHIELDBREAK)
	vel = Vector2(0, -760)
	grounded = false
	Game.play("boom", 1.4)
	battle.fx.burst(center(), Color(0.6, 0.9, 1.0), 18, 380, 7, 0.6)
	battle.fx.text(center() + Vector2(0, -60), "SHIELD BREAK!", Color(0.6, 0.9, 1.0))


func _start_dodge(kind: String) -> void:
	dodge_kind = kind
	_set_state(S.DODGE)
	match kind:
		"roll":
			dodge_dir = Vector2(signf(input.x), 0)
			if dodge_dir.x == 0:
				dodge_dir.x = facing
		"air":
			airdodge_used = true
			fastfall = false
			dodge_dir = Vector2(input.x, input.y)
			if dodge_dir.length() < 0.3:
				dodge_dir = Vector2.ZERO
				vel *= 0.3
			else:
				dodge_dir = dodge_dir.normalized()
				vel = dodge_dir * 760.0
			kb_vel = Vector2.ZERO
		"spot":
			dodge_dir = Vector2.ZERO


func _st_dodge() -> void:
	match dodge_kind:
		"roll":
			if state_t <= 16:
				vel.x = dodge_dir.x * 640.0
			else:
				vel.x = move_toward(vel.x, 0, 4000 * DT)
			if state_t >= 26:
				_set_state(S.GROUND if grounded else S.AIR)
		"spot":
			vel.x = move_toward(vel.x, 0, 4000 * DT)
			if state_t >= 22:
				_set_state(S.GROUND)
		"air":
			if dodge_dir != Vector2.ZERO:
				vel = vel.move_toward(Vector2.ZERO, 2600 * DT)
			if state_t >= 30:
				_set_state(S.AIR)


# ================================================================ moves
func _dir(v: Vector2) -> String:
	var x: float = v.x
	var y: float = v.y
	if y < -0.5 and absf(y) >= absf(x) * 0.8:
		return "up"
	if y > 0.5 and absf(y) >= absf(x) * 0.8:
		return "down"
	if absf(x) > 0.4:
		return "side"
	return "neutral"


func _attack_id() -> String:
	var v := _move_dir(buf_atk_dir)
	var dr := _dir(v)
	if dr == "side":
		facing = 1 if v.x > 0 else -1
	if grounded:
		return {"neutral": "jab", "side": "side", "up": "up", "down": "down"}[dr]
	return {"neutral": "nair", "side": "side", "up": "up", "down": "down_air"}[dr]


func _special_id() -> String:
	var v := _move_dir(buf_spc_dir)
	var dr := _dir(v)
	if dr == "side":
		facing = 1 if v.x > 0 else -1
	return {"neutral": "special_n", "side": "special_s", "up": "special_u", "down": "special_d"}[dr]


func _start_move(mid: String) -> void:
	if not data.moves.has(mid):
		mid = {"down_air": "down", "nair": "jab"}.get(mid, "jab")
	move_id = mid
	move = data.moves[mid]
	move_t = 0
	move_serial += 1
	move_air = not grounded
	hit_sets = []
	for _w in move.get("win", []):
		hit_sets.append({})
	var kind: String = move.get("kind", "normal")
	charging = kind == "charge"
	charge = 0
	counter_hit = false
	fastfall = false
	if move.get("max_one", false):
		battle.clear_projectiles(self, move.proj.style)
	_set_state(S.ATTACK)
	if mid.begins_with("special"):
		Game.play("special", 1.0 + slot * 0.05, -8.0)
	else:
		Game.play("swing", 1.0, -10.0)


func _st_attack() -> void:
	move_t += 1
	var kind: String = move.get("kind", "normal")
	var free_drift := true
	match kind:
		"charge":
			if charging and move_t >= move.charge_f:
				if input.spc and charge < move.charge_max:
					charge += 1
					move_t = move.charge_f
					if charge % 20 == 0:
						Game.play("select", 0.6 + charge / 60.0, -14.0)
				else:
					charging = false
			if charging and input.shd_p:
				charging = false
				_set_state(S.GROUND if grounded else S.AIR)
				return
		"dash":
			free_drift = false
			var ds: Dictionary = move.dash
			if move_t >= ds.s and move_t <= ds.e:
				vel = Vector2(ds.v.x * facing, ds.v.y)
				if move_t % 3 == 0:
					battle.fx.afterimage(self)
			elif move_t == ds.e + 1:
				vel.x *= 0.35
		"recover":
			free_drift = false
			var rc: Dictionary = move.recover
			if move_t >= rc.s and move_t <= rc.e:
				if absf(input.x) > 0.2:
					facing = 1 if input.x > 0 else -1
				vel = Vector2(input.x * rc.vx, rc.vy)
				grounded = false
				if move_t % 2 == 0:
					battle.fx.trail(center(), FighterArt.ui_color(id))
			elif move_t == rc.e + 1:
				vel.y *= 0.4
			else:
				_air_drift(0.5)
		"teleport":
			free_drift = false
			var tp: Dictionary = move.teleport
			if move_t < tp.f:
				vel = Vector2.ZERO
				kb_vel = Vector2.ZERO
			elif move_t == tp.f:
				var dir := Vector2(input.x, input.y)
				dir = Vector2.UP if dir.length() < 0.3 else dir.normalized()
				battle.fx.ring(center(), Color(1, 1, 1, 0.8), 40, 4, 0.25)
				grounded = false
				_move(dir * tp.dist)
				vel = dir * 200.0
				battle.fx.ring(center(), Color(0.7, 0.8, 1.0, 0.9), 4, 60, 0.3)
			else:
				_air_drift(0.5)
		"slam":
			free_drift = false
			var sl: Dictionary = move.slam
			if move_t < sl.f:
				vel *= 0.8
			elif move_t == sl.f and grounded:
				move_t = sl.land
				_slam_impact()
			elif move_t > sl.f and move_t < sl.land:
				if grounded:
					move_t = sl.land
					_slam_impact()
				else:
					move_t = sl.f
					vel = Vector2(0, sl.vy)
			if move_t == sl.f:
				vel = Vector2(0, sl.vy)
	# projectile spawns
	if move.has("proj_f") and move_t == move.proj_f and not charging:
		_spawn_proj()
	elif move.has("proj_s") and move_t >= move.proj_s and move_t <= move.proj_e and (move_t - move.proj_s) % move.proj_every == 0:
		_spawn_proj()
	# movement while attacking
	if free_drift:
		if grounded:
			vel.x = move_toward(vel.x, 0, 2400 * DT)
		else:
			_air_drift(0.7)
	if move_t >= move.len:
		if move.get("helpless", false) and not grounded:
			_set_state(S.HELPLESS)
		else:
			_set_state(S.GROUND if grounded else S.AIR)


func _slam_impact() -> void:
	battle.fx.ring(position, FighterArt.ui_color(id), 10, 110, 0.35)
	battle.fx.dust(position, 14)
	battle.add_shake(8)
	Game.play("boom", 1.0, -2.0)


func _spawn_proj() -> void:
	var pd: Dictionary = move.proj.duplicate()
	if move.get("kind", "") == "charge":
		var k := clampf(float(charge) / move.charge_max, 0.0, 1.0)
		pd.r = lerpf(pd.r, pd.r_max, k)
		pd.d = roundf(lerpf(pd.d, pd.d_max, k))
		pd.g = lerpf(pd.g, pd.g_max, k)
	battle.spawn_projectile(self, pd)


func active_windows() -> Array:
	var res := []
	if state != S.ATTACK:
		return res
	var wins: Array = move.get("win", [])
	for i in wins.size():
		if move_t >= wins[i].s and move_t <= wins[i].e:
			res.append(i)
	return res


## Called when another fighter's counter triggers or a projectile is reflected.
func on_counter_success() -> void:
	counter_hit = true
	invuln = 20
	move_t = maxi(move_t, move.counter.e + 1)


# ================================================================ physics & collision
func _no_gravity() -> bool:
	match state:
		S.ATTACK:
			match move.get("kind", ""):
				"dash": return move_t >= move.dash.s and move_t <= move.dash.e
				"recover": return move_t >= move.recover.s and move_t <= move.recover.e
				"teleport": return move_t <= move.teleport.f
				"slam": return true
		S.DODGE:
			return dodge_kind == "air" and dodge_dir != Vector2.ZERO and state_t < 18
	return false


func _physics() -> void:
	if not grounded and not _no_gravity():
		var maxf_: float = data.fall
		if fastfall and state != S.HITSTUN:
			maxf_ = data.ff
			if vel.y > 0:
				vel.y = maxf_
		vel.y = minf(vel.y + data.gravity * DT, maxf_)
	kb_vel = kb_vel.move_toward(Vector2.ZERO, KB_DECAY * DT)
	_move((vel + kb_vel) * DT)
	_ledge_check()
	if state == S.HITSTUN and kb_vel.length() > 500:
		tumble += DT * 14.0 * (1 if kb_vel.x >= 0 else -1)
		if Engine.get_physics_frames() % 2 == 0:
			battle.fx.trail(center(), Color(1, 1, 1, 0.5))
	else:
		tumble = lerp_angle(tumble, 0.0, 0.3)


func _body_overlaps(r: Rect2) -> bool:
	return Rect2(position.x - w * 0.5, position.y - h, w, h - 1).intersects(r)


func _move(m: Vector2) -> void:
	var stage: Stage = battle.stage
	var hw := w * 0.5
	position.x += m.x
	for r in stage.solids:
		if _body_overlaps(r):
			position.x = r.position.x - hw if position.x < r.get_center().x else r.end.x + hw
			if state == S.HITSTUN and absf(kb_vel.x) > 350:
				kb_vel.x = -kb_vel.x * 0.6
				battle.fx.burst(position + Vector2(-signf(kb_vel.x) * hw, -h * 0.5), Color.WHITE, 8, 260, 5, 0.3)
			else:
				kb_vel.x = 0
			vel.x = 0
	var prev_y := position.y
	position.y += m.y
	if grounded:
		if position.x < plat.position.x - 2 or position.x > plat.end.x + 2 or m.y < 0:
			grounded = false
			if state == S.GROUND:
				_set_state(S.AIR)
		else:
			position.y = plat.position.y
			return
	if m.y > 0:
		var best: Rect2
		var found := false
		var soft := false
		for pass_i in 2:
			var rects: Array = stage.solids if pass_i == 0 else stage.softs
			if pass_i == 1 and (drop_t > 0 or (fastfall and input.y > 0.5)):
				continue
			for r in rects:
				if prev_y <= r.position.y + 0.5 and position.y >= r.position.y and position.x >= r.position.x - 2 and position.x <= r.end.x + 2:
					if not found or r.position.y < best.position.y:
						best = r
						found = true
						soft = pass_i == 1
		if found:
			position.y = best.position.y
			_land(best, soft)
	elif m.y < 0:
		for r in stage.solids:
			var head := position.y - h
			if prev_y - h >= r.end.y - 0.5 and head < r.end.y and position.x + hw > r.position.x and position.x - hw < r.end.x:
				position.y = r.end.y + h
				vel.y = 0
				kb_vel.y = absf(kb_vel.y) * 0.4


func _land(r: Rect2, soft: bool) -> void:
	if state == S.HITSTUN and kb_vel.y > 450:
		kb_vel.y = -kb_vel.y * 0.55
		vel.y = 0
		position.y -= 1
		battle.fx.dust(position, 8)
		Game.play("land", 0.8)
		return
	grounded = true
	plat = r
	plat_soft = soft
	ledge_invuln_ready = true
	vel.y = 0
	kb_vel.y = 0
	air_jumps_left = data.air_jumps
	airdodge_used = false
	fastfall = false
	land_squash = 1.0
	match state:
		S.ATTACK:
			var kind: String = move.get("kind", "normal")
			if kind == "slam":
				if move_t <= move.slam.land:
					move_t = move.slam.land
					_slam_impact()
			elif move_air and kind == "normal":
				land_lag = move.get("ll", 6)
				_set_state(S.LANDING)
		S.HELPLESS:
			land_lag = 14
			_set_state(S.LANDING)
		S.DODGE:
			if dodge_kind == "air":
				land_lag = 8
				_set_state(S.LANDING)
		S.AIR:
			_set_state(S.GROUND)
			land_serial += 1
			land_frame = battle.frame
			battle.fx.dust(position, 4)
			Game.play("land", 1.0, -10.0)


func _ledge_check() -> void:
	if grounded or state in [S.HITSTUN, S.DODGE, S.DEAD, S.REVIVE, S.SHIELDBREAK, S.LANDING]:
		return
	if state == S.ATTACK and not move.get("kind", "") in ["recover", "teleport"]:
		return
	var r: Rect2 = battle.stage.main
	var top := r.position.y
	if position.y <= top or position.y > top + 95:
		return
	var hw := w * 0.5
	var side := 0
	if position.x <= r.position.x + 2 and position.x >= r.position.x - hw - 30:
		side = -1
	elif position.x >= r.end.x - 2 and position.x <= r.end.x + hw + 30:
		side = 1
	if side == 0:
		return
	# Only climb when holding toward the stage or while recovering (up-special / helpless).
	# Without this, walking off the edge snapped you straight back on with fresh invulnerability.
	var toward: bool = (input.x * -side) > 0.2
	var recovering := state == S.HELPLESS or state == S.ATTACK
	if not toward and not recovering:
		return
	position = Vector2((r.position.x + hw + 6) if side < 0 else (r.end.x - hw - 6), top)
	facing = -side
	vel = Vector2.ZERO
	kb_vel = Vector2.ZERO
	grounded = true
	plat = r
	plat_soft = false
	air_jumps_left = data.air_jumps
	airdodge_used = false
	if ledge_invuln_ready:
		invuln = maxi(invuln, 24)
		ledge_invuln_ready = false
	_set_state(S.GROUND)
	land_squash = 1.0
	battle.fx.ring(position + Vector2(0, -20), Color(1, 1, 1, 0.7), 8, 46, 0.25)


func _check_blast() -> void:
	if not battle.stage.blast.has_point(position):
		_die()


func _die() -> void:
	stocks -= 1
	falls += 1
	if last_hit_by and battle.frame - last_hit_frame < 600:
		last_hit_by.kos += 1
	battle.on_ko(self)
	_set_state(S.DEAD)
	dead_t = 90
	vel = Vector2.ZERO
	kb_vel = Vector2.ZERO
	hitstun = 0
	grounded = false
	last_hit_by = null


func _respawn() -> void:
	position = battle.stage.respawn_point(slot)
	ledge_invuln_ready = true
	percent = 0.0
	vel = Vector2.ZERO
	kb_vel = Vector2.ZERO
	air_jumps_left = data.air_jumps
	airdodge_used = false
	shield_hp = SHIELD_MAX
	fastfall = false
	_set_state(S.REVIVE)


# ================================================================ getting hit
## Returns "miss", "hit", "shield" or "counter".
func receive_hit(attacker: Fighter, hit: Dictionary, dir_sign: int) -> String:
	if state == S.DEAD or is_invuln():
		return "miss"
	if counter_active():
		return "counter"
	var d: float = hit.d
	if state == S.SHIELD:
		shield_hp -= d * 1.4
		shield_stun = int(d * 0.8) + 4
		hitlag = int(d * 0.25) + 3
		vel.x += dir_sign * (d * 14.0 + 60.0)
		if shield_hp <= 0:
			_shield_break()
		return "shield"
	percent = minf(999.0, percent + d)
	var kb := knockback(hit, percent, data.weight)
	var ang := deg_to_rad(hit.a)
	var dir := Vector2(cos(ang) * dir_sign, -sin(ang))
	var di := Vector2(input.x, input.y)
	if di.length() > 0.3 and kb > 40:
		dir = dir.rotated(clampf(dir.cross(di.normalized()), -1.0, 1.0) * deg_to_rad(14))
	if grounded and dir.y > 0.1:
		dir.y = -dir.y * 0.6
	kb_vel = dir * kb * KB_SCALE
	vel = Vector2.ZERO
	hitstun = maxi(6, int(kb * 0.4))
	hitlag = int(d * 0.35) + 3
	if kb_vel.y < -60:
		grounded = false
	charging = false
	fastfall = false
	move = {}
	_set_state(S.HITSTUN)
	last_hit_by = attacker
	last_hit_frame = battle.frame
	flash = 10
	hit_kb = kb
	hit_serial += 1
	return "hit"


static func knockback(hit: Dictionary, p: float, weight: float) -> float:
	var d: float = hit.d
	return ((p / 10.0 + p * d / 20.0) * (200.0 / (weight + 100.0)) * 1.4 + 18.0) * (hit.g / 100.0) + hit.b


# ================================================================ animation & drawing (display only)
var mark_size := Vector2(70, 70)  # on-screen size of this fighter's mascot (HUD, push-apart)
var face_now := "idle"            # current expression (the HUD avatar mirrors it)
var landed_flash := 0             # attacker's 1-frame flash when a hit connects
var state_serial := 0

## Mascots that do a forward flip on their air jump, and the moves that spin the whole body
## (turns over the active window).
const FLIPS := {"claude": true, "dot": false, "grok": true, "hermes": true, "muse": false}
const SPINS := {"claude": {"nair": 2.0, "special_u": 3.0}, "hermes": {"nair": 1.0}, "muse": {"nair": 1.0}, "dot": {"airdodge": 0.0}}
const LOCO := ["idle", "run", "jump", "fall"]


func _process(_delta: float) -> void:
	back_fx.queue_redraw()
	front_fx.queue_redraw()


func port_color() -> Color:
	return UiUtil.port_color(slot)


## This fighter's effect colour (ART_DIRECTION.md 2.2): smears and hit sparks.
func vfx_color() -> Color:
	if puppet:
		if id == "grok" and move_id == "side" and state == S.ATTACK:
			return Color("ff7a2f")
		return puppet.accent
	return FighterArt.ui_color(id)


func _smear_kind() -> String:
	if move.get("kind", "normal") != "normal":
		return ""
	match move_id:
		"jab": return "thrust"
		"side": return "arc"
		"up": return "up"
		"down": return "low"
		"nair": return "spin"
		"down_air": return "stomp"
	return ""


## Smear overlay over the active window: lead, full, tail frames, then a fade frame.
func _update_smear() -> void:
	smear.visible = false
	smear2.visible = false
	if state != S.ATTACK:
		return
	var kind := _smear_kind()
	var wins: Array = move.get("win", [])
	if kind == "" or wins.is_empty():
		return
	var s0: int = wins[0].s
	var e0: int = wins[wins.size() - 1].e
	if move_t < s0 or move_t > e0 + 2:
		return
	var span := maxi(1, e0 - s0 + 1)
	var fr := 3 if move_t > e0 else clampi(int(3.0 * (move_t - s0) / span), 0, 2)
	var hit: Dictionary = wins[0].hits[0]
	var hp: Vector2 = hit.p
	var r: float = hit.r
	var pivot := Vector2(0, -h * 0.55)
	(smear.material as ShaderMaterial).set_shader_parameter("tint", vfx_color())
	smear.offset = Vector2.ZERO
	match kind:
		"arc", "up", "low":
			smear.animation = "arc"
			if kind == "low":
				pivot = Vector2(0, -h * 0.3)
			var d := hp - pivot
			var sc := (d.length() + r * 0.35) / 108.0
			smear.position = pivot
			if kind == "up":
				smear.scale = Vector2(sc, -sc)
				smear.rotation = d.angle() + deg_to_rad(12)
			else:
				smear.scale = Vector2(sc, sc)
				smear.rotation = d.angle() - deg_to_rad(12)
			if kind == "low" and (hit_count_first_window() > 1):
				smear2.animation = "arc"
				smear2.offset = Vector2.ZERO
				smear2.position = pivot
				smear2.scale = Vector2(-sc, sc)
				smear2.rotation = -(d.angle() - deg_to_rad(12))
				(smear2.material as ShaderMaterial).set_shader_parameter("tint", vfx_color())
				smear2.frame = fr
				smear2.visible = true
		"spin":
			smear.animation = "spin"
			smear.position = pivot
			smear.rotation = 0.0
			smear.scale = Vector2.ONE * (hp.distance_to(pivot) + r) / 104.0
		"thrust", "stomp":
			smear.animation = "thrust"
			var from := pivot if kind == "thrust" else Vector2(0, -h * 0.45)
			var d2 := hp - from
			smear.position = from
			smear.offset = Vector2(128, 0)
			smear.rotation = d2.angle()
			smear.scale = Vector2((d2.length() + r * 0.7) / 236.0, 0.6 + r / 55.0)
	smear.frame = fr
	smear.visible = true


func hit_count_first_window() -> int:
	var wins: Array = move.get("win", [])
	return 0 if wins.is_empty() else (wins[0].hits as Array).size()


## Manga marks: dizzy birds on shield break, sweat when helpless, "!" when launched hard,
## an anger cross while charging, sparkles on the revival platform.
func _update_mark() -> void:
	var m := ""
	match state:
		S.SHIELDBREAK: m = "dizzy"
		S.HELPLESS: m = "sweat"
		S.HITSTUN:
			if hit_kb >= 110.0 and state_t < 45:
				m = "exclaim"
		S.ATTACK:
			if charging:
				m = "anger"
		S.REVIVE: m = "sparkle"
	if m == "":
		mark.visible = false
		return
	mark.visible = true
	if mark.animation != m:
		mark.animation = m
	var count := mark.sprite_frames.get_frame_count(m)
	mark.frame = int(anim_t * 8.0) % count
	var top := -mark_size.y
	match m:
		"dizzy":
			mark.position = Vector2(0, top - 10)
			mark.scale = Vector2.ONE * 0.85
		"sweat":
			mark.position = Vector2(-facing * mark_size.x * 0.42, top * 0.85)
			mark.scale = Vector2.ONE * 0.6
		"exclaim":
			mark.position = Vector2(facing * mark_size.x * 0.5, top - 8)
			mark.scale = Vector2.ONE * (0.75 + 0.35 * clampf(1.0 - state_t / 6.0, 0.0, 1.0))
		"anger":
			mark.position = Vector2(facing * mark_size.x * 0.42, top * 0.9)
			mark.scale = Vector2.ONE * 0.6
		"sparkle":
			mark.position = Vector2(mark_size.x * 0.45, top * 0.9)
			mark.scale = Vector2.ONE * 0.7


func anim_clip() -> String:
	match state:
		S.GROUND:
			if battle.frame - land_frame < 6:
				return "land"
			return "run" if absf(vel.x) > 60.0 else "idle"
		S.AIR:
			if battle.frame - airjump_frame < 18:
				return "airjump"
			return "jump" if vel.y < -150.0 else "fall"
		S.ATTACK:
			if move.get("kind", "") == "counter" and counter_hit:
				return "counter_hit"
			return move_id
		S.HITSTUN:
			return "tumble" if hit_kb >= 60.0 else "hurt"
		S.SHIELD:
			return "shield"
		S.DODGE:
			return {"roll": "roll", "spot": "spotdodge", "air": "airdodge"}.get(dodge_kind, "roll")
		S.HELPLESS:
			return "helpless"
		S.SHIELDBREAK:
			return "dizzy"
		S.LANDING:
			return "land"
		S.REVIVE:
			return "revive"
	return "idle"


## Runs once per simulation tick, after the sim. Reads fighter state, never writes it.
func _animate() -> void:
	if state == S.DEAD:
		puppet.visible = false
		mark.visible = false
		return
	puppet.visible = true
	var c := anim_clip()
	var key := c
	if c == "airjump":
		key = "airjump#%d" % jump_serial
	elif not (c in LOCO):
		key = "%s#%d" % [c, state_serial]
	if key != anim_key:
		puppet.play(c, key.contains("#"))
		anim_key = key
	var frozen := frozen_tick or hitlag > 0
	var dt := 0.0 if frozen else DT
	if state == S.ATTACK and c == move_id:
		puppet.sync_to(move_t / 60.0, dt)
	else:
		puppet.step(dt)
	var v := vel + kb_vel
	if not frozen:
		puppet.push((v - prev_vel) / DT)
		prev_vel = v
	puppet.set_facing(facing)
	_root_pose()
	_face_and_flash()
	_update_smear()
	_update_mark()


func _root_pose() -> void:
	var sq := Vector2.ONE
	var spin := 0.0
	var off := Vector2.ZERO
	match state:
		S.AIR, S.HELPLESS:
			var vy := clampf(vel.y / 1000.0, -1.0, 1.0)
			sq = Vector2(1.0 - 0.07 * absf(vy), 1.0 + 0.09 * absf(vy))
			var aj: int = battle.frame - airjump_frame
			if aj < 18 and FLIPS.get(id, false):
				spin = TAU * ease(aj / 18.0, -1.6) * facing
		S.HITSTUN:
			spin = tumble
		S.DODGE:
			if dodge_kind == "roll" and state_t >= 3 and state_t <= 17:
				spin = TAU * (state_t - 3) / 14.0 * dodge_dir.x
			elif dodge_kind == "air" and state_t >= 2 and state_t <= 20:
				spin = TAU * ease((state_t - 2) / 18.0, -1.4) * facing
		S.ATTACK:
			var turns: float = SPINS.get(id, {}).get(move_id, 0.0)
			if turns > 0.0:
				var ce := PuppetAnims.contact(move)
				var k := clampf(float(move_t - ce.x) / maxf(1.0, ce.y - ce.x), 0.0, 1.0)
				spin = TAU * turns * ease(k, -1.4) * facing
	if land_squash > 0.0:
		sq *= Vector2(1.0 + 0.26 * land_squash, 1.0 - 0.24 * land_squash)
	elif land_squash < 0.0:
		sq *= Vector2(1.0 + 0.16 * land_squash, 1.0 - 0.2 * land_squash)
	if hitlag > 0 and state == S.HITSTUN:
		off = Vector2(randf_range(-3.0, 3.0), randf_range(-1.5, 1.5))
	if charging:
		off.x += randf_range(-1.2, 1.2)
	var cs := Vector2(0, -h * 0.5) * sq
	puppet.rotation = spin
	puppet.scale = sq
	puppet.position = off + cs - cs.rotated(spin)


func _face_and_flash() -> void:
	var face := "idle"
	match state:
		S.AIR, S.HELPLESS:
			if state == S.HELPLESS:
				face = "dizzy"
		S.HITSTUN:
			face = "hurt" if state_t < 16 else ("dizzy" if kb_vel.length() > 500 else "hurt")
		S.SHIELD, S.DODGE:
			face = "guard"
		S.SHIELDBREAK:
			face = "dizzy"
		S.LANDING:
			face = "attack"
		S.REVIVE:
			face = "happy"
		S.ATTACK:
			face = "charge" if charging else "attack"
	face_now = face
	puppet.set_face(face)
	# impact frame: solid white for the first hit-lag frames (ink stays), then a fading tint
	var fl := 0.0
	if flash >= 9:
		fl = 1.0
	elif flash > 0:
		fl = flash / 8.0 * 0.5
	if landed_flash > 0:
		landed_flash -= 1
		fl = maxf(fl, 0.4)
	puppet.set_flash(fl)
	if impact_frames > 0:
		impact_frames -= 1
		puppet.set_sil(1.0 if impact_role == "paper" else 0.0, 1.0 if impact_role == "ink" else 0.0)
	else:
		puppet.set_sil(0.0, 0.0)
	var a := 1.0
	if state == S.ATTACK and move.get("kind", "") == "teleport" and move_t < move.teleport.f:
		a = clampf(1.0 - move_t / 6.0, 0.08, 1.0)
	elif state == S.DODGE and is_invuln():
		a = 0.5
	elif invuln > 0 and state != S.REVIVE:
		a = 0.55 if int(anim_t * 20.0) % 2 == 0 else 0.9
	puppet.set_fade(a)


func _ground_y() -> float:
	if grounded:
		return position.y
	var best := position.y + 420.0
	var found := false
	for r in battle.stage.solids + battle.stage.softs:
		if position.x >= r.position.x and position.x <= r.end.x and r.position.y >= position.y and r.position.y < best:
			best = r.position.y
			found = true
	return best if found else INF


func _body_center() -> Vector2:
	return Vector2(0, -mark_size.y * 0.5)


func draw_back(ci: CanvasItem) -> void:
	if state == S.DEAD:
		return
	var acc := Brand.accent(id)
	var gy := _ground_y()
	if gy != INF:
		var height := gy - position.y
		var k := clampf(1.0 - height / 420.0, 0.15, 1.0)
		FighterArt.ellipse(ci, Vector2(0, height + 2), mark_size.x * 0.46 * k, 7.0 * k, Color(0.02, 0.02, 0.06, 0.5 * k))
	if state == S.REVIVE:
		var pr := Rect2(-54, 2, 108, 12)
		UiUtil.glow(ci, Vector2(0, 8), 70, Color(port_color(), 0.35))
		FighterArt.rrect(ci, pr, 6, Color(port_color(), 0.9))
		FighterArt.rrect(ci, Rect2(-46, 4, 92, 4), 2, Color(1, 1, 1, 0.55))
	if state == S.SHIELD:
		var sk := shield_hp / SHIELD_MAX
		ci.draw_circle(_body_center(), 24 + 36 * sk, Color(port_color(), 0.16))
	if charging:
		var ck := clampf(float(charge) / move.charge_max, 0.0, 1.0)
		UiUtil.glow(ci, _body_center(), mark_size.x * (0.6 + 0.5 * ck), Color(acc, 0.22 + 0.25 * ck))


func draw_front(ci: CanvasItem) -> void:
	if state == S.DEAD:
		return
	var acc := Brand.accent(id)
	var t := anim_t
	var center := _body_center()
	_draw_attack_fx(ci, acc)
	if charging:
		var ck2 := clampf(float(charge) / move.charge_max, 0.0, 1.0)
		var oc := center + Vector2(0, -mark_size.y * 0.5 - 22)
		ci.draw_circle(oc, 6.0 + 12.0 * ck2, Color(acc, 0.55 + 0.3 * sin(t * 30.0)))
		ci.draw_arc(oc, 12.0 + 12.0 * ck2, -PI / 2, -PI / 2 + TAU * ck2, 32, Color.WHITE, 3.0, true)
	if state == S.SHIELD:
		var sk2 := shield_hp / SHIELD_MAX
		var r := 24 + 36 * sk2
		ci.draw_circle(center, r, Color(port_color(), 0.14))
		ci.draw_arc(center, r, 0, TAU, 48, Color(port_color().lightened(0.5), 0.85), 3.0, true)
		ci.draw_arc(center, r - 5, -2.3, -1.4, 12, Color(1, 1, 1, 0.6), 3.0, true)
	if counter_active():
		ci.draw_arc(center, mark_size.x * 0.7, 0, TAU, 40, Color(1, 1, 1, 0.9), 3.0, true)
		UiUtil.text_c(ci, center + Vector2(0, -mark_size.y * 0.5 - 26), "I can't help with that.", 13, Color.WHITE, 4, UiUtil.bold())
	# player tag in the port colour
	var ty := center.y - mark_size.y * 0.5 - 16
	if counter_active():
		ty -= 22
	var tag_col := port_color()
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-6, ty + 8), Vector2(6, ty + 8), Vector2(0, ty + 15)]), tag_col)
	UiUtil.chip(ci, Vector2(0, ty), "CPU" if is_cpu else "P1", tag_col, 13)
	if Game.show_hitboxes:
		ci.draw_rect(Rect2(-w * 0.5, -h, w, h), Color(1, 1, 0, 0.6), false, 1.0)


func _star(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_colored_polygon(PuppetGeo.star(c, r, r * 0.45, 5), col)


## Move props that are not part of the puppet (Claw'd's artifact panel and context window,
## Jollybot's notes). Swing arcs are smear overlays now.
func _draw_attack_fx(ci: CanvasItem, _acc: Color) -> void:
	var wins := active_windows()
	if wins.is_empty():
		return
	var fxk: String = move.get("fx", "")
	var body := _body_center()
	for wi in wins:
		for hit in move.win[wi].hits:
			var p := Vector2(hit.p.x * facing, hit.p.y)
			var r: float = hit.r
			if Game.show_hitboxes:
				ci.draw_circle(p, r, Color(1, 0, 0, 0.35))
			match fxk:
				"panel":
					var rr := Rect2(p - Vector2(18, 24), Vector2(36, 48))
					FighterArt.rrect(ci, rr.grow(3), 6, Puppet.INK)
					FighterArt.rrect(ci, rr, 4, Color("faf9f5"))
					ci.draw_rect(Rect2(rr.position, Vector2(rr.size.x, 8)), Color("d97757"))
					for k in 4:
						ci.draw_line(rr.position + Vector2(6, 15 + k * 8), rr.position + Vector2(30 - (k % 2) * 8, 15 + k * 8), Color("141413"), 2)
				"window":
					var wr := Rect2(p - Vector2(r, r * 0.8), Vector2(r * 2, r * 1.6))
					ci.draw_rect(wr, Color(0.98, 0.97, 0.96, 0.2))
					ci.draw_rect(wr.grow(2), Puppet.INK, false, 3)
					ci.draw_rect(wr, Color("faf9f5"), false, 3)
					ci.draw_rect(Rect2(wr.position, Vector2(wr.size.x, 9)), Color("d97757"))
				"notes":
					for k in 3:
						var np := p + Vector2(cos(anim_t * 8 + k * 2.1) * r * 0.6, sin(anim_t * 8 + k * 2.1) * r * 0.5)
						ci.draw_circle(np, 6, Color("0082fb"))
						ci.draw_line(np + Vector2(5, 0), np + Vector2(5, -16), Color("0082fb"), 2)
