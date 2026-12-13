class_name GiantTobot
extends Fighter
## Большой соединённый тобот.
## Двое: первый игрок ходит и прыгает, второй бьёт и делает Мега-удар.
## Трое: первый ходит, второй бьёт, третий прыгает и делает Мега-удар.

const DURATION := 25.0

var driver: Hero
var puncher: Hero
var jumper: Hero       # кто прыгает и делает Мега-удар (при троих — третий игрок)
var members: Array = []
var time_left := DURATION
var combo := 0
var combo_queued := false
var hit_done := false
var mega := 100.0
var _hits := {}
var board: Node3D       # большая летающая платформа (на уровне полёта)


func setup(crew: Array) -> void:
	members = crew.duplicate()
	driver = crew[0]
	puncher = crew[1]
	jumper = crew[2] if crew.size() > 2 else driver
	max_hp = 220.0 if crew.size() < 3 else 300.0
	hp = max_hp
	size = 1.8 if crew.size() < 3 else 2.05
	team = 0
	heavy = true


func _ready() -> void:
	super._ready()
	model = Node3D.new()
	add_child(model)
	var inner := Node3D.new()
	model.add_child(inner)
	parts = Models.build_giant(inner, driver.data, puncher.data, members[2].data if members.size() > 2 else {})
	inner.scale = Vector3.ONE * size
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.0
	tm.outer_radius = 1.15
	ring.mesh = tm
	ring.material_override = Models.glow(Color("ffe14a"), 2.0)
	ring.scale = Vector3(1, 0.2, 1)
	ring.position.y = 0.03
	add_child(ring)
	board = Node3D.new()
	add_child(board)
	Models.build_hoverbike(board, Color("ffe14a"))
	board.scale = Vector3(2.4, 1.6, 2.0)
	board.rotation.y = PI / 2
	board.visible = false
	collect_meshes()
	shadow.scale = Vector3.ONE * 2.0


func chest() -> Vector3:
	return global_position + Vector3(0, 2.4, 0)


func take_hit(_attacker: Node, dmg: float, knock: Vector3, _launch: bool, _stun: float = 0.3) -> bool:
	if invuln > 0.0:
		return false
	hp -= dmg * 0.6
	flash_t = 0.1
	position.x += sign(knock.x) * 0.15
	Sfx.play("hurt", 0.1, -4.0)
	if hp <= 0.0:
		level.split_giant()
	return true


func _tick(dt: float) -> void:
	time_left -= dt
	if time_left <= 0.0:
		level.split_giant()
		return
	mega = minf(100.0, mega + dt * 4.0)
	var mv := Pads.get_move(driver.device)
	var sc: float = level.scroll
	board.visible = sc > 0.0 or level.phase in ["hover", "boss"] and level.level_id == 2
	if board.visible:
		board.position.y = 0.35 + sin(anim_t * 4.0) * 0.06
		model.position.y = board.position.y + 0.25
	match state:
		S.IDLE, S.WALK, S.JUMP:
			vel.x = sc + mv.x * (5.0 if sc == 0.0 else 8.0)
			vel.z = mv.y * 3.8
			if absf(mv.x) > 0.15:
				facing = 1 if mv.x > 0 else -1
			if state != S.JUMP:
				var want: int = S.WALK if mv.length() > 0.15 else S.IDLE
				if state != want:
					set_state(want)
				if Pads.just(jumper.device, "jump"):
					vel.y = 11.0
					position.y = 0.01
					set_state(S.JUMP)
					Sfx.play("jump", 0.0, -2.0)
			elif on_ground() and state_t > 0.05:
				_land_quake()
				set_state(S.IDLE)
			if Pads.just(puncher.device, "attack"):
				_start_attack(0)
			elif Pads.just(jumper.device if members.size() > 2 else puncher.device, "super") and mega >= 100.0:
				mega = 0.0
				set_state(S.SUPER)
				Sfx.play("super", 0.0)
				level.super_flash_text("БОЛЬШОЙ ТОБОТ: МЕГА-УДАР!", Color("ffe14a"))
		S.ATTACK:
			vel.x = move_toward(vel.x, sc, 20 * dt)
			vel.z = mv.y * 2.0
			if Pads.just(puncher.device, "attack"):
				combo_queued = true
			var hit_at := 0.12 if combo < 2 else 0.18
			if not hit_done and state_t >= hit_at:
				hit_done = true
				var last := combo == 2
				Fx.swoosh(level, chest() + Vector3(facing * 1.2, -0.3, 0.4), facing, Color("ffe14a"), 1.6)
				var n := _hit(2.8, 18.0 if not last else 30.0, Vector3(facing * (6.0 if not last else 15.0), 5.0 if not last else 9.0, 0), last)
				Sfx.play("punch" if not last else "kick", 0.1, 0.0 if n > 0 else -8.0)
				if last:
					Fx.ring(level, global_position + Vector3(facing * 2.0, 0, 0), Color("ffe14a"), 2.5, 0.4)
					level.shake(0.25)
			if state_t > (0.32 if combo < 2 else 0.5):
				if combo_queued and combo < 2:
					_start_attack(combo + 1)
				else:
					set_state(S.IDLE)
		S.SUPER:
			vel = Vector3(sc, 0, 0)
			if state_t < 0.7:
				if int(state_t * 30) % 2 == 0:
					Fx.particles(level, chest() + Vector3(facing * 1.0, 0, 0), Color("ffe14a"), 3, 3.0, 0.3, 0.1, 0.0)
			elif not hit_done:
				hit_done = true
				Sfx.play("boom", 0.0)
				level.shake(0.7)
				level.hitstop(0.15)
				for i in 6:
					var p := global_position + Vector3(facing * (2.0 + i * 2.0), 0, 0)
					Fx.ring(level, p, Color("ffe14a"), 2.5, 0.3 + i * 0.06)
					Fx.particles(level, p + Vector3(0, 0.6, 0), Color("ffe14a"), 10, 8.0, 0.5, 0.12)
				for e in level.enemies.duplicate():
					if not is_instance_valid(e):
						continue
					var d: Vector3 = e.global_position - global_position
					if d.x * facing > -0.5 and d.x * facing < 14.0 and absf(d.z) < 2.6:
						e.take_hit(self, 80.0 if not e.is_boss() else 120.0, Vector3(facing * 18.0, 10.0, 0), true)
			if state_t > 1.2:
				hit_done = false
				set_state(S.IDLE)


func _start_attack(step: int) -> void:
	combo = step
	combo_queued = false
	hit_done = false
	vel = Vector3(level.scroll + facing * 2.0, 0, 0)
	set_state(S.ATTACK)


func _hit(reach: float, dmg: float, knock: Vector3, launch: bool) -> int:
	var n := 0
	for e in level.enemies.duplicate():
		if not is_instance_valid(e):
			continue
		var d: Vector3 = e.global_position - global_position
		if d.x * facing > -0.5 and d.x * facing < reach + 0.3 * e.size and absf(d.z) < 1.6 and absf(d.y) < 5.5:
			if e.take_hit(self, dmg, knock, launch, 0.45):
				n += 1
				Fx.spark(level, e.chest(), Color("ffe14a"), 1.4)
				Fx.particles(level, e.chest(), Color("ffe14a"), 10, 6.0, 0.4, 0.1)
				mega = minf(100.0, mega + 6.0)
				for m in members:
					m.score += 10
	n += level.deflect_items(self, reach)
	if n > 0:
		level.hitstop(0.07)
	return n


func _land_quake() -> void:
	squash = 0.3
	Fx.dust(level, global_position, 14, 0.4)
	Fx.ring(level, global_position, Color("ffe14a"), 3.0, 0.4)
	level.shake(0.4)
	Sfx.play("boom", 0.2, -4.0)
	for e in level.enemies_in_radius(global_position, 3.0):
		e.take_hit(self, 20.0, Vector3(sign(e.global_position.x - global_position.x + 0.01) * 8.0, 8.0, 0), true)


func pose_name() -> String:
	match state:
		S.ATTACK:
			return ["punch", "punch2", "uppercut"][combo]
		S.SUPER:
			return "windup" if state_t < 0.7 else "punch"
		S.JUMP:
			return "jump" if vel.y > 0 else "fall"
	return super.pose_name()


func pose_progress() -> float:
	if state == S.ATTACK:
		return clampf(state_t / (0.32 if combo < 2 else 0.5), 0, 1)
	if state == S.SUPER:
		return clampf((state_t - 0.7) / 0.4, 0, 1) * 0.5 + 0.25
	return super.pose_progress()
