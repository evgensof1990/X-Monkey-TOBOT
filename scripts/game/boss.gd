class_name BossMonkey
extends Monkey
## Король Мартышек — босс первого уровня.
## Приёмы: удар двумя кулаками, прыжок с ударной волной, разбег-таран,
## зов на помощь (мелкие мартышки) при 66% и 33% здоровья.

var _summons := 0
var _charge_dir := 1
var _jump_goal := Vector3.ZERO
var intro := true
var summon_kind := "small"
var trail_color := Color("8a4fd0")


func setup(_k: String) -> void:
	kind = "boss"
	size = 2.4
	max_hp = 650.0 * float(Game.diff().boss_hp)
	if Game.players.size() > 1:
		max_hp *= 1.0 + 0.4 * (Game.players.size() - 1)
	hp = max_hp
	speed = 2.3
	reach = 3.0
	dmg = 16.0
	points = 5000
	heavy = true
	attack_cd = 1.5


func is_boss() -> bool:
	return true


func take_hit(attacker: Node, d: float, knock: Vector3, launch: bool, stun: float = 0.3) -> bool:
	if intro:
		return false
	# Босса сбивают с ног только суперудары и тараны, обычные удары — лишь вздрагивает.
	var big := knock.length() > 13.0 or hp - d <= 0.0
	if state in [S.WINDUP, S.ATTACK, S.SPECIAL] and not big:
		if not can_be_hit():
			return false
		hp -= d
		flash_t = 0.08
		level.on_boss_hp(self)
		return true
	if not big:
		launch = false
		stun = 0.15
		knock = knock * 0.3
	var ok := super.take_hit(attacker, d, knock, launch, stun)
	if ok:
		level.on_boss_hp(self)
		if big:
			vel.x *= 0.5
	return ok


func _tick(dt: float) -> void:
	if intro:
		return
	# Зов подмоги
	var frac := hp / max_hp
	if (_summons == 0 and frac < 0.66) or (_summons == 1 and frac < 0.33):
		if state in [S.IDLE, S.WALK]:
			_summons += 1
			_start("summon")
			return
	if state == S.SPECIAL:
		_special(dt)
		return
	if state in [S.IDLE, S.WALK] and attack_cd <= 0.0:
		target = level.nearest_hero(self)
		if target:
			_start(_pick_move())
			return
	super._tick(dt)


## Какой приём сделать сейчас. Наследники (огненный босс) добавляют свои.
func _pick_move() -> String:
	var dx := absf(target.global_position.x - global_position.x)
	if dx < reach + 0.3 and absf(target.global_position.z - global_position.z) < 1.2:
		return "slam"
	return "stomp" if randf() < 0.5 else "charge"


func _start(m: String) -> void:
	move = m
	_hit_done = false
	vel = Vector3.ZERO
	set_state(S.SPECIAL)
	match m:
		"slam":
			Fx.warn_circle(level, global_position + Vector3(facing * 2.2, 0, 0), 2.6, 0.9)
		"stomp":
			Sfx.play("roar", 0.1, -6.0)
		"charge":
			_charge_dir = 1 if target and target.global_position.x > global_position.x else -1
			facing = _charge_dir
			Fx.text(level, global_position + Vector3(0, 4.8, 0), "!!!", Color("ff4040"), 120, 0.7)
		"summon":
			Sfx.play("roar", 0.0)
			Fx.text(level, global_position + Vector3(0, 4.6, 0), "КО МНЕ, МАРТЫШКИ!", Color("ff7a3a"), 80, 1.4)


func _end_move() -> void:
	move = ""
	vel = Vector3.ZERO
	attack_cd = randf_range(1.2, 2.4) / float(Game.diff().aggr)
	set_state(S.IDLE)


func _special(dt: float) -> void:
	var t := state_t
	var dm := dmg * float(Game.diff().enemy_dmg)
	match move:
		"slam":
			if t > 0.9 and not _hit_done:
				_hit_done = true
				var c := global_position + Vector3(facing * 2.2, 0, 0)
				Fx.burst(level, c + Vector3(0, 0.3, 0), Color("ffcf5a"), 2.4)
				Fx.ring(level, c, Color("ffcf5a"), 3.0)
				Sfx.play("boom")
				level.shake(0.5)
				for h in level.heroes_in_radius(c, 2.6):
					h.take_hit(self, dm, Vector3(facing * 9.0, 8.0, 0), true)
			if t > 1.5:
				_end_move()
		"stomp":
			if t < 0.5:
				vel = Vector3.ZERO
				if target and is_instance_valid(target):
					_jump_goal = target.global_position
			elif not _hit_done:
				if t - dt < 0.5:
					var flight := 1.0
					vel = Vector3((_jump_goal.x - global_position.x) / flight, GRAVITY * flight * 0.5, (_jump_goal.z - global_position.z) / flight)
					position.y = 0.05
					Fx.warn_circle(level, _jump_goal, 4.0, 1.0)
				elif on_ground():
					_hit_done = true
					vel = Vector3.ZERO
					Fx.ring(level, global_position, Color("ff5a3a"), 4.5, 0.6)
					Fx.burst(level, global_position, Color("ff8a3a"), 2.0)
					Sfx.play("boom")
					level.shake(0.6)
					for h in level.heroes_in_radius(global_position, 4.2):
						if h.on_ground():
							h.take_hit(self, dm * 0.8, Vector3(sign(h.global_position.x - global_position.x + 0.01) * 9.0, 7.0, 0), true)
			elif t > 2.2:
				_end_move()
		"charge":
			if t < 0.8:
				vel = Vector3.ZERO
			elif t < 2.6:
				vel = Vector3(_charge_dir * 11.0, 0, 0)
				if int(t * 10) % 2 == 0:
					Fx.afterimage(level, global_position, trail_color, 3.0)
				for h in level.heroes_in_radius(global_position + Vector3(0, 0, 0), 1.8):
					h.take_hit(self, dm * 0.9, Vector3(_charge_dir * 12.0, 8.0, 0), true)
				if level.at_arena_edge(self, _charge_dir):
					level.shake(0.4)
					Sfx.play("boom", 0.1, -3.0)
					vel = Vector3.ZERO
					_end_move()
			else:
				_end_move()
		"summon":
			vel = Vector3.ZERO
			if t > 0.6 and not _hit_done:
				_hit_done = true
				var n := 1 + Game.players.size()
				level.boss_summon(n, summon_kind)
			if t > 1.6:
				_end_move()


func pose_name() -> String:
	if state == S.SPECIAL:
		match move:
			"slam":
				return "windup" if state_t < 0.9 else "slam"
			"stomp":
				return "crouch" if state_t < 0.5 else ("jump" if not _hit_done else "slam")
			"charge":
				return "windup" if state_t < 0.8 else "walk"
			"summon":
				return "cheer"
	return super.pose_name()


func pose_progress() -> float:
	if state == S.SPECIAL:
		return clampf((state_t - 0.9) / 0.4, 0, 1)
	return super.pose_progress()


func _visuals(dt: float) -> void:
	super._visuals(dt)
	if state == S.SPECIAL and move == "charge" and state_t >= 0.8:
		anim_t += dt * 1.5
