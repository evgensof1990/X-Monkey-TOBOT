class_name Hero
extends Fighter
## Герой-тобот: ходьба, прыжок, серия ударов, превращение в машину и суперудар.

const COMBO_DUR := [0.26, 0.26, 0.4]
const COMBO_HIT := [0.09, 0.09, 0.15]
const COMBO_DMG := [8.0, 8.0, 14.0]
const COMBO_POSE := ["punch", "punch2", "kick"]
const JUMP_SPEED := 11.5
const CAR_SPEED := 11.0
const CAR_TIME := 4.0
const SUPER_COST := 100.0

var hero_id := "T"
var data := {}
var device := -1
var player_index := 0
var bot := false
var lives := 3
var score := 0
var super_meter := 0.0
var out := false

var combo := 0
var combo_queued := false
var hit_done := false
var air_attacked := false
var car_cd := 0.0
var car_rammed := {}
var robot: Node3D
var car_root: Node3D
var car_wheels: Array = []
var staff: Node3D
var beam: MeshInstance3D
var super_target: Fighter = null
var super_start := Vector3.ZERO
var super_dir := Vector3.ZERO
var super_hits := {}
var respawn_t := -1.0
var _engine_t := 0.0
var _bot_t := 0.0


func setup(id: String, dev: int, index: int) -> void:
	hero_id = id
	device = dev
	player_index = index
	data = Heroes.data(id)
	max_hp = data.hp
	hp = max_hp
	size = data.size
	lives = int(Game.diff().lives)


func _ready() -> void:
	super._ready()
	team = 0
	model = Node3D.new()
	add_child(model)
	robot = Node3D.new()
	model.add_child(robot)
	parts = Models.build_robot(robot, data)
	robot.scale = Vector3.ONE * size
	car_root = Node3D.new()
	model.add_child(car_root)
	var c := Models.build_car(car_root, data)
	car_wheels = c.wheels
	car_root.visible = false
	car_root.rotation.y = 0.0
	if hero_id == "T":
		staff = Models.build_staff(parts.hand_r)
		staff.rotation = Vector3(PI / 2, 0, 0)
		staff.visible = false
	# Кольцо под героем: цвет игрока (1 — красный, 2 — синий)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.55
	tm.outer_radius = 0.65
	ring.mesh = tm
	ring.material_override = Models.glow(Color("ff4a5a") if player_index == 0 else Color("4aa8ff"), 2.0)
	ring.scale = Vector3(1, 0.2, 1)
	ring.position.y = 0.03
	ring.name = "ring"
	add_child(ring)
	collect_meshes()


func power() -> float:
	return float(data.power)


func add_super(v: float) -> void:
	var was_ready := super_meter >= SUPER_COST
	super_meter = minf(SUPER_COST, super_meter + v)
	if not was_ready and super_meter >= SUPER_COST and level:
		Fx.text(level, global_position + Vector3(0, 2.8, 0), "СУПЕР!", Color("7dffea"), 72)


# ------------------------------------------------------------------ ВВОД

func _mv() -> Vector2:
	return Pads.get_move(device)


func _just(a: String) -> bool:
	return Pads.just(device, a)


func _tick(dt: float) -> void:
	if out:
		return
	if bot:
		_bot_think(dt)
	car_cd = maxf(0.0, car_cd - dt)
	if state != S.SUPER and state != S.DEAD:
		add_super(float(Game.diff().super_regen) * dt)
	if respawn_t >= 0.0:
		respawn_t -= dt
		if respawn_t < 0.0:
			_respawn()
		return
	match state:
		S.IDLE, S.WALK:
			_ground_move(dt, float(data.speed))
			if _just("jump"):
				vel.y = JUMP_SPEED
				position.y = 0.01
				air_attacked = false
				set_state(S.JUMP)
				Sfx.play("jump")
			elif _just("attack"):
				_start_attack(0)
			elif _just("dash") and car_cd <= 0.0:
				_to_car()
			elif _just("super"):
				_try_super()
		S.JUMP:
			var mv := _mv()
			vel.x = move_toward(vel.x, mv.x * float(data.speed), 30 * dt)
			vel.z = move_toward(vel.z, mv.y * float(data.speed) * 0.7, 30 * dt)
			if absf(mv.x) > 0.2 and not air_attacked:
				facing = 1 if mv.x > 0 else -1
			if _just("attack") and not air_attacked:
				air_attacked = true
				hit_done = false
				Sfx.play("kick")
			if air_attacked and not hit_done:
				if _hit_front(1.5, 12.0, Vector3(facing * 9.0, 6.0, 0), true, 1.0) > 0:
					hit_done = true
			if _just("super"):
				_try_super()
			if on_ground() and state_t > 0.05:
				Sfx.play("land", 0.1, -8.0)
				set_state(S.IDLE)
		S.ATTACK:
			_attack_tick(dt)
		S.CAR:
			_car_tick(dt)
		S.SUPER:
			_super_tick(dt)


func _ground_move(_dt: float, speed: float) -> void:
	var mv := _mv()
	vel.x = mv.x * speed
	vel.z = mv.y * speed * 0.75
	if absf(mv.x) > 0.15:
		facing = 1 if mv.x > 0 else -1
	var want: int = S.WALK if mv.length() > 0.15 else S.IDLE
	if state != want:
		set_state(want)


# ------------------------------------------------------------------ УДАРЫ

func _start_attack(step: int) -> void:
	combo = step
	combo_queued = false
	hit_done = false
	vel = Vector3(facing * 1.5, 0, 0)
	set_state(S.ATTACK)
	Sfx.play("punch" if step < 2 else "kick", 0.12)


func _attack_tick(dt: float) -> void:
	vel.x = move_toward(vel.x, 0, 12 * dt)
	vel.z = 0
	if _just("attack"):
		combo_queued = true
	if not hit_done and state_t >= COMBO_HIT[combo]:
		hit_done = true
		var last := combo == 2
		var knock := Vector3(facing * (10.0 if last else 2.5), 7.0 if last else 0.0, 0)
		_hit_front(1.6 if last else 1.35, COMBO_DMG[combo], knock, last, 0.35)
	if state_t >= COMBO_DUR[combo]:
		if combo_queued and combo < 2:
			_start_attack(combo + 1)
		else:
			set_state(S.IDLE)


## Бьёт всех врагов перед собой. Возвращает число попаданий.
func _hit_front(reach: float, dmg: float, knock: Vector3, launch: bool, stun: float = 0.3) -> int:
	if not level:
		return 0
	var n := 0
	for e in level.enemies:
		var d: Vector3 = e.global_position - global_position
		var r: float = reach + 0.35 * (e.size - 1.0)
		if d.x * facing > -0.3 and d.x * facing < r and absf(d.z) < 0.75 * maxf(1.0, e.size * 0.7) and absf(d.y - position.y) < 1.8 * e.size:
			if e.take_hit(self, dmg * power(), knock, launch, stun):
				n += 1
				_on_landed_hit(e, dmg)
	if n > 0:
		Sfx.play("hit", 0.15)
		level.hitstop(0.045 if not launch else 0.08)
	return n


func _on_landed_hit(e: Fighter, dmg: float) -> void:
	Fx.spark(level, e.chest() + Vector3(-facing * 0.3, 0, 0.3), Color("fff27a"), 0.8 + dmg * 0.03)
	add_super(5.0)
	score += 10


# ------------------------------------------------------------------ МАШИНА

func _to_car() -> void:
	set_state(S.CAR)
	car_rammed.clear()
	Sfx.play("transform")
	Fx.burst(level, global_position + Vector3(0, 1, 0), data.secondary, 1.4, 0.3)
	robot.visible = false
	car_root.visible = true
	car_root.scale = Vector3.ONE * 0.3
	var tw := create_tween()
	tw.tween_property(car_root, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _to_robot() -> void:
	set_state(S.IDLE)
	car_cd = 0.6
	Sfx.play("transform", 0.05, -3.0)
	Fx.burst(level, global_position + Vector3(0, 1, 0), data.primary, 1.4, 0.3)
	car_root.visible = false
	robot.visible = true
	robot.scale = Vector3.ONE * size * 0.4
	var tw := create_tween()
	tw.tween_property(robot, "scale", Vector3.ONE * size, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _car_tick(dt: float) -> void:
	var mv := _mv()
	var dir := Vector3(mv.x, 0, mv.y * 0.6)
	if dir.length() < 0.2:
		dir = Vector3(facing, 0, 0)
	elif absf(mv.x) > 0.15:
		facing = 1 if mv.x > 0 else -1
	vel = vel.move_toward(dir.normalized() * CAR_SPEED, 40 * dt)
	for w in car_wheels:
		(w as Node3D).rotate_x(vel.length() * dt * 3.0)
	_engine_t -= dt
	if _engine_t <= 0.0:
		_engine_t = 0.35
		Sfx.play("engine", 0.05, -10.0)
	# Таран
	for e in level.enemies:
		if car_rammed.has(e):
			continue
		var d: Vector3 = e.global_position - global_position
		if absf(d.x) < 1.3 * e.size and absf(d.z) < 0.9 and absf(d.y) < 1.5:
			car_rammed[e] = true
			if e.take_hit(self, 10.0 * power(), Vector3(sign(vel.x + 0.001) * 11.0, 7.0, 0), true):
				_on_landed_hit(e, 12.0)
				Sfx.play("boom", 0.1, -4.0)
				level.shake(0.15)
	if _just("dash") or _just("attack") or state_t > CAR_TIME:
		_to_robot()


func _visuals(dt: float) -> void:
	super._visuals(dt)
	if state == S.CAR and model:
		model.rotation.y = lerp_angle(model.rotation.y, PI / 2 * facing, minf(1.0, dt * 14.0))
		car_root.rotation.x = sin(anim_t * 30.0) * 0.015


# ------------------------------------------------------------------ СУПЕРУДАРЫ

func _try_super() -> void:
	if super_meter < SUPER_COST:
		Fx.text(level, global_position + Vector3(0, 2.6, 0), "ЕЩЁ НЕ ГОТОВ", Color("9aa6bd"), 48, 0.5)
		return
	super_meter = 0.0
	super_hits.clear()
	super_target = level.nearest_enemy(self, 12.0)
	if super_target:
		facing = 1 if super_target.global_position.x >= global_position.x else -1
	super_start = global_position
	vel = Vector3.ZERO
	invuln = 99.0
	set_state(S.SUPER)
	Sfx.play("super", 0.0)
	level.super_flash(self, String(data.super_name))


func _end_super() -> void:
	invuln = 0.5
	if staff:
		staff.visible = false
	if beam:
		beam.queue_free()
		beam = null
	if model:
		model.rotation.x = 0
	if super_target and is_instance_valid(super_target) and super_target.state == S.GRABBED:
		super_target.set_state(S.AIR)
	super_target = null
	set_state(S.JUMP if position.y > 0.05 else S.IDLE)


func _target_ok() -> bool:
	return super_target != null and is_instance_valid(super_target) and not super_target.is_dead()


func _super_tick(dt: float) -> void:
	match hero_id:
		"T":
			_super_t(dt)
		"D":
			_super_d(dt)
		"X":
			_super_x(dt)
		_:
			_super_y(dt)


## T: «Терра-зуб» — посох с когтями, зелёная энергия хватает злодея и уничтожает.
func _super_t(_dt: float) -> void:
	vel = Vector3.ZERO
	var t := state_t
	if t < 0.05:
		staff.visible = true
		staff.scale = Vector3.ONE * 0.1
		create_tween().tween_property(staff, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK)
	if not _target_ok():
		# Нет цели — бьём посохом по земле вокруг себя.
		if t > 0.5 and not super_hits.has("slam"):
			super_hits["slam"] = true
			Fx.ring(level, global_position, Color("57ff6b"), 4.0)
			Fx.burst(level, global_position + Vector3(facing * 1.5, 0.3, 0), Color("57ff6b"), 2.5)
			Sfx.play("boom")
			level.shake(0.3)
			for e in level.enemies_in_radius(global_position, 4.0):
				e.take_hit(self, 35.0 * power(), Vector3(sign(e.global_position.x - global_position.x + 0.01) * 10, 8, 0), true)
		if t > 1.0:
			_end_super()
		return
	var tip: Node3D = staff.get_meta("tip")
	if t >= 0.4 and t < 1.5:
		if super_target.state != S.GRABBED:
			super_target.set_state(S.GRABBED)
			super_target.vel = Vector3.ZERO
			Sfx.play("energy")
			beam = Fx.beam(level, Color("57ff6b"))
		var hold := global_position + Vector3(facing * 2.4, 1.6, 0)
		var k := clampf((t - 0.4) / 0.6, 0, 1)
		super_target.global_position = super_target.global_position.lerp(hold, k * 0.15)
		super_target.model.rotation.z = sin(t * 20.0) * 0.4
		Fx.place_beam(beam, tip.global_position, super_target.chest())
		if int(t * 20) % 3 == 0:
			Fx.spark(level, super_target.chest(), Color("57ff6b"), 0.6)
	elif t >= 1.5 and not super_hits.has("boom"):
		super_hits["boom"] = true
		if beam:
			beam.queue_free()
			beam = null
		super_target.model.rotation.z = 0
		super_target.set_state(S.AIR)
		super_target.invuln = 0
		var dmg := 999.0 if not super_target.is_boss() else 110.0
		super_target.take_hit(self, dmg, Vector3(facing * 6, 9, 0), true)
		Fx.burst(level, super_target.chest(), Color("57ff6b"), 3.0, 0.6)
		Fx.text(level, super_target.chest() + Vector3(0, 1, 0), "ТЕРРА-ЗУБ!", Color("57ff6b"), 96)
		Sfx.play("boom")
		level.shake(0.4)
		for e in level.enemies_in_radius(super_target.global_position, 3.0):
			if e != super_target:
				e.take_hit(self, 20.0 * power(), Vector3(sign(e.global_position.x - super_target.global_position.x + 0.01) * 9, 7, 0), true)
	if t > 1.9:
		_end_super()


## D: «Щекотка и скорость» — забегает за спину, щекочет, злодей хохочет и не дерётся.
func _super_d(_dt: float) -> void:
	var t := state_t
	if not _target_ok():
		if t > 0.6:
			_end_super()
		return
	var tp := super_target.global_position
	var side := -1.0 if global_position.x < tp.x else 1.0
	if t < 0.35:
		# Молниеносная пробежка вокруг злодея
		if not super_hits.has("side"):
			super_hits["side"] = -side
		var goal := Vector3(tp.x + float(super_hits["side"]) * (0.9 + 0.4 * super_target.size), 0, tp.z + 0.01)
		global_position = global_position.lerp(goal, 0.35)
		Fx.afterimage(level, global_position, data.primary, 1.9 * size)
		facing = 1 if tp.x > global_position.x else -1
		if t < 0.03:
			Sfx.play("whoosh")
	elif t < 1.4:
		facing = 1 if tp.x > global_position.x else -1
		if not super_hits.has("tickle"):
			super_hits["tickle"] = true
			Sfx.play("tickle", 0.0)
			Fx.text(level, super_target.chest() + Vector3(0, 1.2, 0), "ЩЕКОТКА!", Color("d8ff4a"), 90)
			super_target.laugh(6.0 if not super_target.is_boss() else 3.0)
			for e in level.enemies_in_radius(tp, 3.5):
				if e != super_target:
					e.laugh(4.0 if not e.is_boss() else 2.0)
	else:
		_end_super()


## X: «Энергетический удар» — прыжок, вращение и полёт головой в злодея.
func _super_x(_dt: float) -> void:
	var t := state_t
	if t < 0.35:
		vel = Vector3(0, 9.0, 0)
		return
	if not super_hits.has("dir"):
		super_hits["dir"] = true
		var goal := (super_target.chest() if _target_ok() else global_position + Vector3(facing * 9.0, -1.5, 0))
		super_dir = (goal - global_position).normalized()
		if absf(super_dir.x) < 0.3:
			super_dir.x = facing * 0.3
		super_dir = super_dir.normalized()
		Sfx.play("energy")
	vel = super_dir * 19.0
	model.rotation.x = 0
	var trail := Color("ff9a2a")
	Fx.afterimage(level, global_position + Vector3(0, -0.8, 0), trail, 1.0)
	for e in level.enemies:
		if super_hits.has(e):
			continue
		var d: Vector3 = e.chest() - (global_position + Vector3(0, 1.0, 0))
		if d.length() < 1.5 * maxf(1.0, e.size * 0.8):
			super_hits[e] = true
			var dmg := 60.0 * power() if not e.is_boss() else 90.0
			e.take_hit(self, dmg, Vector3(facing * 18.0, 9.0, 0), true)
			Fx.burst(level, e.chest(), Color("ffb03a"), 2.2)
			Fx.text(level, e.chest() + Vector3(0, 1, 0), "БАБАХ!", Color("ffb03a"), 90)
			Sfx.play("boom")
			level.shake(0.35)
			level.hitstop(0.1)
	if (on_ground() and t > 0.5) or t > 1.4 or global_position.distance_to(super_start) > 16.0:
		vel = Vector3(facing * 3.0, 4.0, 0)
		position.y = maxf(position.y, 0.05)
		_end_super()


## Y: «Скоростной пинок» — молниеносный разбег и пинок, злодей улетает очень далеко.
func _super_y(_dt: float) -> void:
	var t := state_t
	if t < 0.3:
		vel = Vector3.ZERO
		if int(t * 30) % 2 == 0:
			Fx.spark(level, global_position + Vector3(randf_range(-0.5, 0.5), randf_range(0.3, 1.8), 0.3), Color("39d8ff"), 0.5)
		return
	if not super_hits.has("kicked"):
		var goal_z := super_target.global_position.z if _target_ok() else global_position.z
		vel = Vector3(facing * 26.0, 0, (goal_z - global_position.z) * 6.0)
		Fx.afterimage(level, global_position, data.primary, 1.9)
		var hit_any := false
		for e in level.enemies:
			var d: Vector3 = e.global_position - global_position
			if d.x * facing > -0.2 and d.x * facing < 1.6 * maxf(1.0, e.size * 0.7) and absf(d.z) < 1.0:
				var dmg := 55.0 * power() if not e.is_boss() else 90.0
				if e.take_hit(self, dmg, Vector3(facing * 30.0, 7.0, 0), true):
					e.projectile = true
					e.projectile_dmg = 30.0
					e.projectile_owner = self
					hit_any = true
					Fx.burst(level, e.chest(), Color("39d8ff"), 2.4)
		if hit_any or global_position.distance_to(super_start) > 10.0 or t > 0.9:
			super_hits["kicked"] = state_t
			vel = Vector3.ZERO
			Sfx.play("kick", 0.0)
			if hit_any:
				Fx.text(level, global_position + Vector3(facing * 1.5, 2.5, 0), "ПИНОК!", Color("39d8ff"), 96)
				Sfx.play("boom")
				level.shake(0.35)
				level.hitstop(0.12)
	elif state_t - float(super_hits["kicked"]) > 0.4:
		_end_super()


func pose_name() -> String:
	match state:
		S.ATTACK:
			return COMBO_POSE[combo]
		S.JUMP:
			return "airkick" if air_attacked and state_t < 0.6 else "jump"
		S.SUPER:
			match hero_id:
				"T":
					return "staff"
				"D":
					return "tickle" if state_t > 0.35 else "walk"
				"X":
					return "jump" if state_t < 0.35 else "spin"
				_:
					if state_t < 0.3:
						return "crouch"
					return "kick"
	return super.pose_name()


func pose_progress() -> float:
	match state:
		S.ATTACK:
			return clampf(state_t / COMBO_DUR[combo], 0, 1)
		S.SUPER:
			if hero_id == "Y":
				return 0.5
			return clampf(state_t / 0.5, 0, 1)
	return super.pose_progress()


# ------------------------------------------------------------------ ЖИЗНИ

func take_hit(attacker: Node, dmg: float, knock: Vector3, launch: bool, stun: float = 0.3) -> bool:
	if state == S.SUPER or out or respawn_t >= 0.0:
		return false
	if state == S.CAR:
		_to_robot()
	var ok := super.take_hit(attacker, dmg, knock, launch, stun)
	if ok:
		Sfx.play("hurt", 0.1)
		if level:
			level.shake(0.12)
	return ok


func on_died() -> void:
	lives -= 1
	Sfx.play("ko", 0.0)
	if lives > 0:
		respawn_t = 1.2
	else:
		out = true
		visible = false
		if level:
			level.on_hero_out(self)


func _respawn() -> void:
	respawn_t = -1.0
	hp = max_hp
	visible = true
	if level:
		global_position = Vector3(level.cam_x - 3.0 + player_index * 2.0, 7.0, 0.0)
	vel = Vector3.ZERO
	invuln = 2.5
	set_state(S.JUMP)
	air_attacked = true
	hit_done = true


func revive() -> void:
	out = false
	lives = int(Game.diff().lives)
	hp = max_hp
	respawn_t = 0.01


# ------------------------------------------------------------------ БОТ (для автотеста)

func _bot_think(dt: float) -> void:
	var v: Dictionary = Pads.virtual[device]
	for a in ["attack", "jump", "dash", "super"]:
		v[a] = false
	_bot_t -= dt
	var e: Fighter = level.nearest_enemy(self, 40.0)
	if e == null:
		v["move"] = Vector2(1, 0)
		return
	var d := e.global_position - global_position
	var want := Vector2(d.x - sign(d.x) * 1.1, d.z * 2.0)
	v["move"] = want.normalized() if want.length() > 0.3 else Vector2(sign(d.x) * 0.2, 0)
	if absf(d.x) < 1.6 and absf(d.z) < 0.6 and _bot_t <= 0.0:
		v["attack"] = true
		_bot_t = 0.12
	if super_meter >= SUPER_COST and randf() < 0.02:
		v["super"] = true
	if randf() < 0.003:
		v["dash"] = true
