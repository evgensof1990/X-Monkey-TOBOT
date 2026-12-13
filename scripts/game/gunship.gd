class_name Gunship
extends Monkey
## Босс уровня 2: Адмирал Бабуин на летающей тарелке.
## Сбрасывает бомбы (их можно отбить ударом обратно в тарелку), стреляет лазером,
## пикирует вниз (тогда его можно бить) и зовёт ракетных мартышек.

var ship: Dictionary
var pilot_parts: Dictionary
var base_y := 4.6
var _cycle := 0
var _laser: MeshInstance3D
var _laser_z := 0.0
var intro := true
var _summons := 0


func setup(_k: String) -> void:
	kind = "admiral"
	max_hp = 600.0 * float(Game.diff().boss_hp)
	if Game.players.size() > 1:
		max_hp *= 1.0 + 0.4 * (Game.players.size() - 1)
	hp = max_hp
	size = 2.6
	speed = 4.0
	points = 8000
	heavy = true
	flying = true
	hover_y = base_y
	attack_cd = 2.0


func is_boss() -> bool:
	return true


func _build(inner: Node3D) -> Dictionary:
	ship = Models.build_gunship(inner)
	pilot_parts = ship.pilot_parts
	return pilot_parts


func chest() -> Vector3:
	return global_position + Vector3(0, 0.2, 0)


func hit_by_bomb(d: float) -> void:
	if intro or is_dead():
		return
	hp -= d
	flash_t = 0.12
	Fx.text(level, chest() + Vector3(0, 1.5, 0), "ПОПАЛ!", Color("ffe14a"), 80, 0.7)
	level.shake(0.3)
	if hp <= 0.0:
		_die()


func take_hit(attacker: Node, d: float, knock: Vector3, _launch: bool, _stun: float = 0.3) -> bool:
	if intro or is_dead() or invuln > 0.0:
		return false
	# Обычными ударами тарелку можно бить, только когда она низко.
	# Удар в прыжке и удары большого тобота достают её всегда.
	var reach_air := attacker is Node3D and ((attacker as Node3D).global_position.y > 0.5 or attacker is GiantTobot)
	if position.y > 2.8 and knock.length() < 14.0 and not reach_air:
		return false
	hp -= d
	flash_t = 0.1
	if hp <= 0.0:
		_die()
	return true


func _die() -> void:
	if state == S.DEAD:
		return
	hp = 0
	if _laser:
		_laser.queue_free()
	set_state(S.DEAD)
	for i in 6:
		var p := global_position + Vector3(randf_range(-2, 2), randf_range(-0.5, 1.0), randf_range(-1.5, 1.5))
		level.get_tree().create_timer(i * 0.25).timeout.connect(func():
			Fx.explosion(level, p, 2.5)
			Sfx.play("boom"))
	level.shake(0.8)
	on_died()


func _tick(dt: float) -> void:
	if intro:
		return
	if state == S.DEAD:
		vel = Vector3(0, -2.0, 0)
		position += vel * dt * 0.5
		model.rotation.z += dt * 0.8
		if state_t > 2.2:
			queue_free()
		return
	# Тарелка держится чуть впереди камеры
	var home_x: float = level.cam_x + 4.5 + sin(anim_t * 0.6) * 2.5
	var frac := hp / max_hp
	if (_summons == 0 and frac < 0.66) or (_summons == 1 and frac < 0.33):
		if state in [S.IDLE, S.WALK]:
			_summons += 1
			_start_special("summon")
	if state == S.SPECIAL:
		_special(dt)
		return
	if state != S.IDLE:
		set_state(S.IDLE)
	vel.x = (home_x - position.x) * 2.0
	vel.z = (sin(anim_t * 0.4) * 1.5 - position.z) * 1.5
	hover_y = base_y
	attack_cd -= dt
	if attack_cd <= 0.0:
		_cycle += 1
		match _cycle % 3:
			0:
				_start_special("bombs")
			1:
				_start_special("laser")
			_:
				_start_special("swoop")


func _special(dt: float) -> void:
	var t := state_t
	var dm := 12.0 * float(Game.diff().enemy_dmg)
	match move:
		"bombs":
			vel.x = (level.cam_x + 2.0 - position.x) * 2.0
			for k in 3:
				var at := 0.4 + k * 0.45
				if t >= at and t - dt < at:
					var h: Fighter = level.nearest_hero(self)
					if h:
						var b: Item = level.spawn_item("bomb", global_position + Vector3(0, -0.6, 0))
						var tp := h.global_position + Vector3(randf_range(-1.5, 1.5), 0, randf_range(-0.8, 0.8))
						b.throw(self, Vector3((tp.x - global_position.x) / 1.1, 0.0, (tp.z - global_position.z) / 1.1))
						b.fuse = 1.8
						Sfx.play("whoosh", 0.2, -4.0)
			if t > 2.0:
				_finish_special()
		"laser":
			if t < 0.05:
				var h: Fighter = level.nearest_hero(self)
				_laser_z = h.global_position.z if h else 0.0
				Fx.text(level, global_position + Vector3(0, 2.0, 0), "ЛАЗЕР!", Color("ff4040"), 80, 0.8)
				_laser = MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(22, 0.05, 0.9)
				_laser.mesh = bm
				_laser.material_override = Models.glow(Color(1, 0.2, 0.2, 0.3), 1.5)
				level.add_child(_laser)
			if _laser:
				_laser.global_position = Vector3(level.cam_x, 0.05 if t < 1.1 else 0.6, _laser_z)
				if t >= 1.1:
					(_laser.mesh as BoxMesh).size = Vector3(22, 1.0, 0.9)
					_laser.material_override = Models.glow(Color(1, 0.3, 0.3, 0.8), 4.0)
					for h in level.heroes_in_radius(Vector3(level.cam_x, 0, _laser_z), 30.0):
						if absf(h.global_position.z - _laser_z) < 0.7 and h.global_position.y < 0.9:
							h.take_hit(self, dm, Vector3(0, 6.0, sign(h.global_position.z - _laser_z + 0.01) * 6.0), true)
				if t > 1.7:
					_laser.queue_free()
					_laser = null
			if t > 1.8:
				_finish_special()
		"swoop":
			# Снижается — теперь его можно бить!
			hover_y = 1.3 if t > 0.6 and t < 3.8 else base_y
			if t > 0.6 and t < 0.7:
				Fx.text(level, global_position + Vector3(0, 1.0, 0), "БЕЙ ЕГО!", Color("7dff6a"), 90, 1.0)
			var h: Fighter = level.nearest_hero(self)
			if h:
				vel.x = (h.global_position.x + 1.5 * sign(position.x - h.global_position.x + 0.01) - position.x) * 1.2 + level.scroll
				vel.z = (h.global_position.z - position.z) * 1.0
			vel.y = (hover_y - position.y) * 3.0
			if t > 4.2:
				_finish_special()
		"summon":
			if t > 0.5 and not _hit_done:
				_hit_done = true
				Fx.text(level, global_position + Vector3(0, 2.0, 0), "РАКЕТНЫЙ ОТРЯД!", Color("ff7a3a"), 80, 1.2)
				for i in (2 if Game.players.size() < 2 else 3):
					var m: Monkey = level.spawn_monkey("jet", Vector3(level.cam_x + 10.0, 2.3, randf_range(-3, 3)))
					m.entering = 1.5
			if t > 1.2:
				_finish_special()


func _finish_special() -> void:
	move = ""
	hover_y = base_y
	attack_cd = randf_range(1.2, 2.2) / float(Game.diff().aggr)
	set_state(S.IDLE)


func _integrate(dt: float) -> void:
	if state == S.SPECIAL and move == "swoop":
		position += vel * dt
	else:
		if state != S.DEAD:
			vel.y = (hover_y - position.y) * 3.0
		position += vel * dt
	position.z = clampf(position.z, -Stage.PLAY_Z, Stage.PLAY_Z)


func _visuals(dt: float) -> void:
	if not model:
		return
	model.rotation.y = lerp_angle(model.rotation.y, 0.0, minf(1.0, dt * 4.0))
	model.rotation.x = sin(anim_t * 1.3) * 0.06
	(ship.ship as Node3D).rotation.y += dt * 0.6
	Models.pose(pilot_parts, "idle" if state != S.SPECIAL else "windup", anim_t, 0.0, true, minf(1.0, dt * 10.0))
	for i in ship.lights.size():
		(ship.lights[i] as Node3D).visible = int(anim_t * 6.0 + i) % 2 == 0
	if flash_t > 0.0:
		flash_t -= dt
		for m in _meshes:
			m.material_overlay = _flash_mat
	elif _meshes.size() > 0 and _meshes[0].material_overlay != null:
		for m in _meshes:
			m.material_overlay = null
	laugh_label.visible = false
	if shadow:
		shadow.position = Vector3(0, -position.y + 0.02, 0)
		shadow.scale = Vector3.ONE * 3.0
