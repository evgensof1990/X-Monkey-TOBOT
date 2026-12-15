class_name Item
extends Node3D
## Предметы и снаряды на уровне: бомбы, пузыри Pi, бананаранг ниндзя,
## энергошар шагохода, батарейка (лечение) и ящик (ломается, внутри бомбы).
## Уровень 5: пингвин во льду (разбей лёд — пингвин спасён) и снежный ком лавины
## (катится на героев, его можно разбить тремя ударами).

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
			Models.build_medkit(model)
			life = 12.0
		"crate":
			Models.build_crate(model)
			hp = 2
		"penguin":
			_build_penguin()
			hp = 2
		"snowball":
			_build_snowball()
			hp = 3
			state = "flying"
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
	if kind == "snowball":
		_shadow.scale = Vector3(3.2, 1, 3.2)
	elif kind == "penguin":
		_shadow.scale = Vector3(1.8, 1, 1.8)


func _build_penguin() -> void:
	var p := Models.pivot(model, Vector3.ZERO, "bird")
	var black := Models.mat(Color("1a1c26"), 0.1, 0.45)
	var white := Models.mat(Color("f4f6fa"), 0.0, 0.6)
	var orange := Models.mat(Color("ff9a1a"), 0.1, 0.5)
	Models.sph(p, 0.3, Vector3(0, 0.45, 0), black, Vector3(1.0, 1.45, 0.9))
	Models.sph(p, 0.25, Vector3(0, 0.42, 0.1), white, Vector3(0.95, 1.4, 0.8))
	Models.sph(p, 0.2, Vector3(0, 0.95, 0.02), black)
	Models.sph(p, 0.11, Vector3(0, 0.93, 0.12), white, Vector3(1.3, 0.9, 0.7))
	for sd in [-1, 1]:
		Models.sph(p, 0.04, Vector3(0.07 * sd, 0.99, 0.17), Models.mat(Color.WHITE, 0.0, 0.3))
		Models.sph(p, 0.022, Vector3(0.075 * sd, 0.99, 0.2), black)
		Models.box(p, Vector3(0.07, 0.36, 0.14), Vector3(0.3 * sd, 0.5, 0.0), black, Vector3(0, 0, 0.35 * sd), 0.03)
		Models.box(p, Vector3(0.12, 0.04, 0.18), Vector3(0.1 * sd, 0.02, 0.08), orange, Vector3.ZERO, 0.02)
	Models.cyl(p, 0.06, 0.16, Vector3(0, 0.92, 0.24), orange, Vector3(PI / 2, 0, 0), 0.0)
	# ледяная глыба вокруг
	var ice := Models.box(model, Vector3(1.0, 1.4, 0.9), Vector3(0, 0.66, 0), IceHazard.block_mat(), Vector3(0, 0.2, 0), 0.1)
	ice.name = "ice"
	ice.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lbl := Label3D.new()
	lbl.name = "help"
	lbl.text = "SOS"
	lbl.font_size = 64
	lbl.pixel_size = 0.006
	lbl.modulate = Color("9ee8ff")
	lbl.outline_size = 12
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(0, 1.75, 0)
	model.add_child(lbl)


func _build_snowball() -> void:
	var p := Models.pivot(model, Vector3(0, 1.1, 0), "roll")
	var snow := Models.mat(Color("eef6ff"), 0.0, 0.85)
	Models.sph(p, 1.1, Vector3.ZERO, snow)
	# комья и куски льда на поверхности — видно, что ком катится
	for i in 9:
		var a := TAU * i / 9.0
		var b := (i % 3 - 1) * 0.7
		var dir := Vector3(cos(a) * cos(b), sin(a) * cos(b), sin(b))
		if i % 3 == 0:
			Models.box(p, Vector3(0.35, 0.3, 0.3), dir * 1.0, IceHazard.ice_mat(), Vector3(a, b, 0.4), 0.05)
		else:
			Models.sph(p, 0.38, dir * 0.92, snow)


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
		"penguin":
			if state != "lying":
				return false
			hp -= 1
			Fx.particles(level, global_position + Vector3(0, 0.8, 0), Color("dff6ff"), 10, 5.0, 0.4, 0.1)
			Sfx.play("hit", 0.2, -4.0)
			if hp <= 0:
				_free_penguin(by)
			return true
		"snowball":
			hp -= 1
			Fx.particles(level, global_position + Vector3(0, 1.2, 0), Color("eef6ff"), 14, 6.0, 0.5, 0.14)
			Fx.spark(level, global_position + Vector3(-sign(vel.x) * 1.0, 1.1, 0), Color.WHITE, 1.3)
			Sfx.play("hit", 0.2)
			vel.x *= 0.6
			if hp <= 0:
				Fx.burst(level, global_position + Vector3(0, 1.0, 0), Color("eef6ff"), 2.2, 0.4)
				Fx.particles(level, global_position + Vector3(0, 1.0, 0), Color("ffffff"), 30, 8.0, 0.7, 0.16)
				Fx.text(level, global_position + Vector3(0, 2.6, 0), "РАЗБИЛ!", Color("9ee8ff"), 72, 0.7)
				Sfx.play("boom", 0.1, -5.0)
				if by and "score" in by:
					by.score += 150
				queue_free()
			return true
		"bubble":
			return false
	return false


func _free_penguin(by: Node) -> void:
	state = "free"
	var ice := model.get_node("ice") as Node3D
	ice.visible = false
	(model.get_node("help") as Node3D).visible = false
	Fx.burst(level, global_position + Vector3(0, 0.7, 0), Color("bfefff"), 1.4, 0.35)
	Fx.particles(level, global_position + Vector3(0, 0.7, 0), Color("e8f8ff"), 24, 6.0, 0.6, 0.12)
	Fx.text(level, global_position + Vector3(0, 2.0, 0), "СПАСИБО! +500", Color("ffe14a"), 72, 1.2)
	Sfx.play("confirm", 0.0)
	if by and "score" in by:
		by.score += 500
	if randf() < 0.5:
		level.spawn_item("battery", global_position + Vector3(0.6, 0.3, 0.4))
	if level.has_method("on_penguin_freed"):
		level.on_penguin_freed()
	vel = Vector3(randf_range(1.5, 3.0), 0, -2.5)
	t = 0.0


func _penguin(dt: float) -> void:
	var bird := model.get_node("bird") as Node3D
	if state == "lying":
		bird.rotation.z = sin(t * 7.0) * 0.12
		return
	# спасённый пингвин радостно прыгает и уходит в снег
	position += vel * dt
	bird.position.y = absf(sin(t * 9.0)) * 0.35
	bird.rotation.z = sin(t * 9.0) * 0.25
	model.rotation.y = atan2(vel.x, vel.z)
	if t > 2.2:
		model.scale = model.scale.move_toward(Vector3.ZERO, dt * 3.0)
		if model.scale.x <= 0.01:
			queue_free()


func _snowball(dt: float) -> void:
	position += vel * dt
	var roll := model.get_node("roll") as Node3D
	roll.rotation.z -= vel.x * dt / 1.1
	if int(t * 20.0) % 3 == 0:
		Fx.particles(level, global_position + Vector3(-sign(vel.x) * 0.6, 0.2, 0), Color("eef6ff"), 2, 3.0, 0.5, 0.14, -6.0)
	for h in level.heroes_in_radius(global_position, 1.3):
		if not _hit.has(h) and h.global_position.y < 2.0:
			_hit[h] = true
			h.take_hit(self, 14.0 * float(Game.diff().enemy_dmg), Vector3(sign(vel.x) * 9.0, 9.0, 0), true)
			level.shake(0.2)
	# ком сбивает и обезьян — можно заманить их под лавину
	for e in level.enemies:
		if is_instance_valid(e) and not _hit.has(e) and not e.is_boss() and e.can_be_hit():
			var d: Vector3 = e.global_position - global_position
			if absf(d.x) < 1.3 and absf(d.z) < 1.1 and e.global_position.y < 2.0:
				_hit[e] = true
				e.take_hit(null, 45.0, Vector3(sign(vel.x) * 10.0, 9.0, 0), true)
	if absf(global_position.x - float(level.cam_x)) > 16.0 and t > 1.0:
		queue_free()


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
		"penguin":
			_penguin(dt)
		"snowball":
			_snowball(dt)
		"battery":
			model.rotation.y += dt * 1.6
			model.position.y = 0.12 + sin(t * 3.0) * 0.07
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
	if not level.get("free_z"):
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
