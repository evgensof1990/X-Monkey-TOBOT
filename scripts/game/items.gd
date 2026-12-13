class_name Item
extends Node3D
## Предметы и снаряды на уровне: бомбы, пузыри Pi, бананаранг ниндзя,
## энергошар шагохода, батарейка (лечение) и ящик (ломается, внутри бомбы).

var level: Node
var kind := "bomb"
var team := 1            # 1 — опасно героям, 0 — опасно обезьянам
var vel := Vector3.ZERO
var owner_f: Node = null
var state := "lying"     # lying, carried, flying, armed
var fuse := -1.0
var life := 0.0
var t := 0.0
var trapped: Fighter = null
var hp := 1
var _hit := {}
var model: Node3D
var spark: Node3D
var _shadow: MeshInstance3D


func setup(k: String) -> void:
	kind = k


func _ready() -> void:
	model = Node3D.new()
	add_child(model)
	match kind:
		"bomb":
			var b := Models.build_bomb(model)
			spark = b.spark
		"bubble":
			var s := Models.sph(model, 0.7, Vector3(0, 0.7, 0), _bubble_mat())
			s.name = "ball"
			Models.sph(model, 0.15, Vector3(-0.25, 1.05, 0.45), Models.glow(Color(1, 1, 1, 0.6), 1.5))
			life = 3.0
		"boomerang":
			var p := Models.pivot(model, Vector3(0, 0.0, 0), "spin")
			Models.box(p, Vector3(0.7, 0.08, 0.16), Vector3(0.25, 0, 0), Models.mat(Color("ffd83a"), 0.1, 0.4), Vector3(0, 0.5, 0))
			Models.box(p, Vector3(0.7, 0.08, 0.16), Vector3(-0.25, 0, 0), Models.mat(Color("ffd83a"), 0.1, 0.4), Vector3(0, -0.5, 0))
			life = 3.0
		"energy":
			Models.sph(model, 0.32, Vector3.ZERO, Models.glow(Color("ff5030"), 4.0))
			Models.sph(model, 0.5, Vector3.ZERO, Models.glow(Color(1, 0.4, 0.2, 0.3), 2.0))
			life = 4.0
		"battery":
			Models.cyl(model, 0.22, 0.55, Vector3(0, 0.45, 0), Models.paint(Color("38d860")))
			Models.cyl(model, 0.1, 0.1, Vector3(0, 0.78, 0), Models.mat(Color("d8dce4"), 0.9, 0.2))
			Models.box(model, Vector3(0.24, 0.07, 0.05), Vector3(0, 0.45, 0.22), Models.glow(Color.WHITE, 2.0))
			Models.box(model, Vector3(0.07, 0.24, 0.05), Vector3(0, 0.45, 0.22), Models.glow(Color.WHITE, 2.0))
			life = 12.0
		"crate":
			Models.box(model, Vector3(1.0, 1.0, 1.0), Vector3(0, 0.5, 0), Models.mat(Color("8a6a3a"), 0.1, 0.8), Vector3.ZERO, 0.06)
			for i in 2:
				Models.box(model, Vector3(1.04, 0.1, 1.04), Vector3(0, 0.15 + i * 0.7, 0), Models.mat(Color("4a4e58"), 0.8, 0.3))
			Models.box(model, Vector3(0.5, 0.4, 0.02), Vector3(0, 0.5, 0.51), Models.glow(Color("ff3030"), 1.2))
			hp = 2
	_shadow = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.35
	cm.bottom_radius = 0.35
	cm.height = 0.01
	_shadow.mesh = cm
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0, 0, 0, 0.3)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow.material_override = sm
	add_child(_shadow)


func _bubble_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.5, 0.8, 0.35)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.metallic = 0.3
	m.roughness = 0.05
	m.rim_enabled = true
	m.rim = 1.0
	m.emission_enabled = true
	m.emission = Color("ff6fb4")
	m.emission_energy_multiplier = 0.6
	return m


## Бросить (герой или обезьяна).
func throw(by: Node, v: Vector3) -> void:
	owner_f = by
	team = by.team
	vel = v
	state = "flying"
	if kind == "bomb" and fuse < 0.0:
		fuse = 2.5
	_hit.clear()


func pick(by: Node) -> void:
	owner_f = by
	state = "carried"
	if fuse > 0.0:
		fuse = maxf(fuse, 1.5)


func drop() -> void:
	state = "lying"
	vel = Vector3(0, 2, 0)


func pickable() -> bool:
	return kind == "bomb" and state in ["lying", "armed"]


## Отбить ударом героя. Возвращает true, если что-то произошло.
func deflect(by: Node) -> bool:
	match kind:
		"crate":
			hp -= 1
			Fx.particles(level, global_position + Vector3(0, 0.5, 0), Color("c8a060"), 8, 5.0, 0.4, 0.1)
			if hp <= 0:
				_break_crate()
			return true
		"bomb", "energy":
			if state == "flying" and team == 1:
				team = 0
				owner_f = by
				var target: Node = level.nearest_enemy_any(global_position)
				if target:
					var d: Vector3 = (target.chest() - global_position)
					vel = d.normalized() * 16.0 + Vector3(0, 2, 0)
				else:
					vel = Vector3(-vel.x, absf(vel.y) + 3.0, -vel.z) * 1.3
				Fx.spark(level, global_position, Color.WHITE, 1.0)
				Fx.text(level, global_position + Vector3(0, 1, 0), "ОТБИЛ!", Color("7dffea"), 64, 0.6)
				return true
		"boomerang":
			if team == 1:
				Fx.spark(level, global_position, Color("ffd83a"), 1.0)
				queue_free()
				return true
		"bubble":
			return false
	return false


func _break_crate() -> void:
	Fx.explosion(level, global_position + Vector3(0, 0.5, 0), 1.2)
	Sfx.play("boom", 0.1, -6.0)
	for i in 2:
		var b: Item = level.spawn_item("bomb", global_position + Vector3(randf_range(-0.6, 0.6), 0.5, randf_range(-0.4, 0.4)))
		b.vel = Vector3(randf_range(-2, 2), 5, randf_range(-1, 1))
		b.state = "flying"
		b.team = 0
		b.fuse = -1.0
		b._hit.clear()
		b.owner_f = null
		b.set_meta("soft", true)
	if randf() < 0.5:
		level.spawn_item("battery", global_position + Vector3(0, 0.5, 0))
	queue_free()


func explode() -> void:
	if is_queued_for_deletion():
		return
	Fx.explosion(level, global_position + Vector3(0, 0.4, 0), 2.2)
	Sfx.play("boom")
	level.shake(0.35)
	var r := 2.4
	if team == 1:
		for h in level.heroes_in_radius(global_position, r):
			h.take_hit(owner_f, 14.0 * float(Game.diff().enemy_dmg), Vector3(sign(h.global_position.x - global_position.x + 0.01) * 8.0, 8.0, 0), true)
	else:
		for e in level.enemies_in_radius(global_position, r):
			if e.has_method("hit_by_bomb"):
				e.hit_by_bomb(30.0)  # летающий корабль-босс: бомба попадает всегда
			else:
				e.take_hit(owner_f, 40.0 if not e.is_boss() else 35.0, Vector3(sign(e.global_position.x - global_position.x + 0.01) * 9.0, 9.0, 0), true)
			if owner_f and is_instance_valid(owner_f) and owner_f.has_method("add_super"):
				owner_f.add_super(6.0)
	queue_free()


func _physics_process(dt: float) -> void:
	t += dt
	if life > 0.0:
		life -= dt
		if life <= 0.0:
			if kind == "bubble" and trapped:
				_pop(false)
			queue_free()
			return
	if _shadow:
		_shadow.position.y = -position.y + 0.02
		_shadow.visible = state != "carried" and kind != "energy"
	match kind:
		"bomb":
			_bomb(dt)
		"bubble":
			_bubble(dt)
		"boomerang":
			_boomerang(dt)
		"energy":
			_energy(dt)
		"battery":
			model.rotation.y += dt * 2.0
			model.position.y = 0.1 + sin(t * 3.0) * 0.08
			for h in level.heroes_in_radius(global_position, 0.9):
				h.hp = minf(h.max_hp, h.hp + h.max_hp * 0.4)
				Fx.text(level, h.chest() + Vector3(0, 1.2, 0), "+ЗДОРОВЬЕ", Color("5aff7a"), 64, 0.8)
				Fx.particles(level, h.chest(), Color("5aff7a"), 14, 4.0, 0.5, 0.08, 2.0)
				Sfx.play("confirm", 0.0)
				queue_free()
				return


func _bomb(dt: float) -> void:
	if state == "carried":
		return
	if fuse > 0.0:
		fuse -= dt
		if spark:
			spark.visible = int(t * (8.0 if fuse > 0.8 else 20.0)) % 2 == 0
		model.scale = Vector3.ONE * (1.0 + (0.15 * sin(t * 30.0) if fuse < 0.8 else 0.0))
		if fuse <= 0.0:
			explode()
			return
	elif spark:
		spark.visible = false
	if state == "flying":
		vel.y -= 26.0 * dt
		position += vel * dt
		model.rotation.z -= dt * 8.0 * sign(vel.x + 0.001)
		# Попадание брошенной бомбы
		if team == 0:
			for e in level.enemies:
				if not is_instance_valid(e) or not e.can_be_hit():
					continue
				var d: Vector3 = e.global_position - global_position
				if absf(d.x) < 0.9 * e.size and absf(d.z) < 0.9 and position.y < e.global_position.y + 2.2 * e.size:
					explode()
					return
		else:
			for h in level.heroes_in_radius(global_position, 0.8):
				if position.y < 2.0:
					explode()
					return
		if position.y <= 0.0:
			position.y = 0.0
			if team == 0 and owner_f != null:
				explode()
				return
			if vel.length() > 4.0:
				vel = Vector3(vel.x * 0.4, -vel.y * 0.35, vel.z * 0.4)
				Sfx.play("land", 0.2, -10.0)
			else:
				vel = Vector3.ZERO
				state = "armed" if fuse > 0.0 else "lying"
				model.rotation.z = 0
	position.z = clampf(position.z, -Stage.PLAY_Z, Stage.PLAY_Z)


func _bubble(dt: float) -> void:
	var ball := model.get_node("ball") as Node3D
	ball.scale = Vector3.ONE * (1.0 + sin(t * 6.0) * 0.06)
	if trapped == null:
		vel = vel.move_toward(Vector3(0, 0.6, 0), 6.0 * dt)
		position += vel * dt
		for e in level.enemies:
			if not is_instance_valid(e) or e.is_dead() or e.state in [Fighter.S.AIR, Fighter.S.DOWN, Fighter.S.GRABBED, Fighter.S.DEAD]:
				continue
			if (e.global_position + Vector3(0, 0.8, 0)).distance_to(global_position + Vector3(0, 0.7, 0)) < 1.2 * e.size:
				if e.is_boss():
					e.take_hit(owner_f, 25.0, Vector3(sign(vel.x + 0.01) * 2.0, 0, 0), false, 0.2)
					_pop(false)
					return
				trapped = e
				e.set_state(Fighter.S.GRABBED)
				e.vel = Vector3.ZERO
				e.set_meta("bubbled", true)
				life = 4.0
				Sfx.play("tickle", 0.3, -4.0)
				break
	else:
		if not is_instance_valid(trapped) or trapped.state != Fighter.S.GRABBED:
			queue_free()
			return
		position = position.lerp(Vector3(position.x, 2.4, position.z), dt * 1.5)
		trapped.global_position = global_position + Vector3(0, 0.1, 0)
		trapped.model.rotation.z = sin(t * 3.0) * 0.4
		scale = Vector3.ONE * trapped.size * 1.1
		# Удар героя лопает пузырь
		if trapped.flash_t > 0.05:
			_pop(true)


func _pop(bonus: bool) -> void:
	Fx.particles(level, global_position + Vector3(0, 0.7, 0), Color("ff6fb4"), 24, 6.0, 0.5, 0.1, -4.0)
	Fx.text(level, global_position + Vector3(0, 1.4, 0), "ПОП!", Color("ff8fc8"), 80, 0.6)
	Sfx.play("hit", 0.2)
	if trapped and is_instance_valid(trapped):
		trapped.remove_meta("bubbled")
		trapped.model.rotation.z = 0
		trapped.set_state(Fighter.S.IDLE)
		trapped.invuln = 0.0
		trapped.take_hit(owner_f, 25.0 + (30.0 if bonus else 0.0), Vector3(0, 3.0, 0), true)
	trapped = null
	queue_free()


func _boomerang(dt: float) -> void:
	var spin := model.get_node("spin") as Node3D
	spin.rotation.y += dt * 25.0
	position.y = 1.2
	var back := t > 1.0
	if back and owner_f and is_instance_valid(owner_f):
		var to: Vector3 = owner_f.global_position + Vector3(0, 1.2, 0) - global_position
		vel = vel.move_toward(to.normalized() * 11.0, 30.0 * dt)
		if to.length() < 0.8:
			queue_free()
			return
		if t > 1.0 and not _hit.has("back"):
			_hit.clear()
			_hit["back"] = true
	position += vel * dt
	for h in level.heroes_in_radius(global_position, 0.9):
		if not _hit.has(h):
			_hit[h] = true
			h.take_hit(owner_f, 8.0 * float(Game.diff().enemy_dmg), Vector3(sign(vel.x) * 4.0, 2.0, 0), false, 0.35)


func _energy(dt: float) -> void:
	position += vel * dt
	model.scale = Vector3.ONE * (1.0 + sin(t * 20.0) * 0.1)
	if team == 1:
		for h in level.heroes_in_radius(global_position, 0.8):
			if absf(h.global_position.y + 1.0 - global_position.y) < 1.4:
				h.take_hit(owner_f, 12.0 * float(Game.diff().enemy_dmg), Vector3(sign(vel.x) * 8.0, 6.0, 0), true)
				Fx.burst(level, global_position, Color("ff5030"), 1.2)
				queue_free()
				return
	else:
		for e in level.enemies:
			if not is_instance_valid(e):
				continue
			if e.chest().distance_to(global_position) < 1.2 * e.size:
				e.take_hit(owner_f, 35.0, Vector3(sign(vel.x) * 10.0, 7.0, 0), true)
				Fx.burst(level, global_position, Color("7dffea"), 1.5)
				queue_free()
				return
