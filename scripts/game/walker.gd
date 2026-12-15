class_name WalkerMech
extends Monkey
## Обезьяний шагоход: медленный бронированный робот на двух ногах.
## Топает (ударная волна вокруг) и стреляет энергошарами, которые можно отбить ударом.
## Когда ломается — взрывается, и из кабины выпрыгивает мартышка-пилот.


func setup(_k: String) -> void:
	kind = "walker"
	max_hp = 170.0 * float(Game.diff().enemy_hp)
	hp = max_hp
	speed = 1.9
	dmg = 14.0
	reach = 2.4
	size = 1.7
	points = 600
	heavy = true
	attack_cd = 1.5
	phase = randf() * TAU


func _build(inner: Node3D) -> Dictionary:
	return Models.build_walker(inner)


func chest() -> Vector3:
	return global_position + Vector3(0, 2.0, 0)


func take_hit(attacker: Node, d: float, knock: Vector3, launch: bool, stun: float = 0.3) -> bool:
	# Шагоход не падает от обычных ударов, только вздрагивает.
	if state == S.SPECIAL:
		if not can_be_hit():
			return false
		hp -= d
		flash_t = 0.08
		if hp <= 0.0:
			_explode()
		return true
	if hp - d * damage_mult <= 0.0:
		hp = 0
		_explode()
		return true
	return super.take_hit(attacker, d, knock * 0.2, false, 0.12)


func _explode() -> void:
	if state == S.DEAD:
		return
	hp = 0
	Fx.explosion(level, chest(), 3.2)
	Sfx.play("boom", 0.0)
	level.shake(0.6)
	var pilot: Monkey = level.spawn_monkey("small", global_position + Vector3(0, 2.0, 0))
	pilot.vel = Vector3(randf_range(-3, 3), 10, 0)
	pilot.position.y = 2.0
	pilot.set_state(S.AIR)
	_drop_token()
	set_state(S.DEAD)
	on_died()


func _think(dt: float) -> void:
	target = level.nearest_hero(self)
	if target == null:
		return
	var d := target.global_position - global_position
	facing = 1 if d.x > 0 else -1
	if attack_cd <= 0.0:
		if absf(d.x) < 3.0 and absf(d.z) < 2.0:
			_start_special("stomp")
		else:
			_start_special("shoot")
		return
	var want := target.global_position + Vector3(-sign(d.x) * 4.5, 0, sin(anim_t * 0.5 + phase) * 1.5)
	var dir := want - global_position
	dir.y = 0
	if dir.length() > 0.5:
		_walk_dir(dir.normalized(), speed)
	else:
		vel = vel.move_toward(Vector3.ZERO, 10 * dt)
		if state != S.IDLE:
			set_state(S.IDLE)


func _start_special(m: String) -> void:
	super._start_special(m)
	if m == "stomp":
		Fx.warn_circle(level, global_position, 3.0, 0.9)
		Sfx.play("roar", 0.3, -8.0)


func _special(_dt: float) -> void:
	var t := state_t
	match move:
		"stomp":
			if t > 0.9 and not _hit_done:
				_hit_done = true
				Fx.ring(level, global_position, Color("ffcf5a"), 3.5, 0.5)
				Fx.dust(level, global_position, 16, 0.4)
				Sfx.play("boom", 0.2, -2.0)
				level.shake(0.45)
				for h in level.heroes_in_radius(global_position, 3.0):
					if h.on_ground():
						h.take_hit(self, dmg * float(Game.diff().enemy_dmg), Vector3(sign(h.global_position.x - global_position.x + 0.01) * 8.0, 7.0, 0), true)
			if t > 1.5:
				_finish_special()
		"shoot":
			if (t > 0.5 and t - _dt <= 0.5) or (t > 0.9 and t - _dt <= 0.9):
				if target and is_instance_valid(target):
					var muzzle := global_position + Vector3(facing * 1.6, 1.6, 0)
					var b: Item = level.spawn_item("energy", muzzle)
					var dv := target.chest() - muzzle
					dv.y *= 0.3
					b.vel = dv.normalized() * 7.0
					b.team = 1
					b.owner_f = self
					b.state = "flying"
					Sfx.play("energy", 0.2, -6.0)
			if t > 1.3:
				_finish_special()


func _finish_special() -> void:
	move = ""
	_drop_token()
	attack_cd = randf_range(1.8, 3.0) / float(Game.diff().aggr)
	set_state(S.IDLE)


func pose_name() -> String:
	match state:
		S.WALK:
			return "walk"
		S.SPECIAL:
			if move == "stomp":
				return "crouch" if state_t < 0.9 else "idle"
			return "idle"
		S.HURT:
			return "hurt"
		S.DEAD, S.DOWN, S.AIR:
			return "idle"
	return "idle"


func _visuals(dt: float) -> void:
	super._visuals(dt)
	if parts.has("pilot_parts"):
		Models.pose(parts.pilot_parts, "pilot", anim_t, 0.0, true)
	if parts.has("walker_lights"):
		# мигалки, качающиеся антенны, камеры «осматриваются», из труб идёт дым
		for i in parts.walker_lights.size():
			(parts.walker_lights[i] as Node3D).visible = int(anim_t * 3.0 + i) % 2 == 0
		for i in parts.walker_ants.size():
			(parts.walker_ants[i] as Node3D).rotation.z = sin(anim_t * 4.0 + i) * 0.12 * (1.0 + absf(vel.x) * 0.3)
		for i in parts.walker_cams.size():
			(parts.walker_cams[i] as Node3D).rotation.y = sin(anim_t * 0.8 + i * 2.0) * 0.6
		if level and int(anim_t * 4.0) != int((anim_t - dt) * 4.0) and state != S.DEAD:
			Fx.dust(level, global_position + Vector3(-0.4 * facing, 3.4, -0.5), 1, 0.12)
	if model:
		model.rotation.y = lerp_angle(model.rotation.y, deg_to_rad(70.0) * facing, minf(1.0, dt * 6.0))
