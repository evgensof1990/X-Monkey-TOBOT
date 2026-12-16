class_name SwimPilot
extends ShipPilot
## Тобот под водой (раунд 7 «Подводный мир»). Вид сбоку, плавать можно во все стороны.
##   стик  — плыть (вверх/вниз тоже),
##   A/B   — удар (в форме подлодки — маленькая торпеда),
##   X     — превратиться в подлодку и обратно (подлодка быстрее и таранит),
##   прыжок — рывок вперёд,
##   RT/RB — оружие (торпеды, звуковая пушка, гарпун...), смена оружия,
##   Y     — «Сонар-удар», когда шкала суперудара полная: волна бьёт всех врагов вокруг.
## Воздух (кислород) хранит уровень: его пополняют пузыри и станции.

const SWIM := 6.0
const SUB := 10.5
const PUNCH_CD := 0.32

var sub_mode := false
var sub: Node3D
var prop: Node3D
var lamp: SpotLight3D
var aura: OmniLight3D
var punch_t := -1.0
var punch_cd := 0.0
var dash_t := -1.0
var dash_cd := 0.0
var _punch_hit := false
var _bubble_t := 0.0
var _bot_t := 0.0
var _tilt := 0.0


func setup(h: Hero, lv: Node) -> void:
	hero = h
	level = lv
	name = "pilot"
	rebuild()


## Модель подлодки в цветах героя (робот прячется внутрь).
func rebuild() -> void:
	for c in get_children():
		c.queue_free()
	var d: Dictionary = hero.data
	var prim: Color = d.primary
	var sec: Color = d.get("secondary", prim.darkened(0.4))
	sub = Node3D.new()
	add_child(sub)
	var hull := Models.paint(prim)
	var dark := Models.mat(sec.darkened(0.2), 0.7, 0.35)
	var metal := Models.mat(Color("8a8e98"), 0.85, 0.3)
	var ready_sub := Models.glb(sub, "res://assets/models/sea/sub.glb")
	if ready_sub:
		# готовая подлодка-батискаф, корпус подкрашен в цвет героя
		_tint_sub(ready_sub, prim)
		prop = Models.pivot(sub, Vector3(-1.38, 0, 0), "prop")
		Models.sph(sub, 0.12, Vector3(1.4, -0.1, 0), Models.glow(Color("fff2c0"), 3.0))
	else:
		_own_sub(prim, hull, dark, metal)
	sub.visible = false
	lamp = SpotLight3D.new()
	lamp.light_color = Color("fff2d0")
	lamp.spot_range = 11.0
	lamp.spot_angle = 32.0
	lamp.light_energy = 0.0
	lamp.shadow_enabled = false
	add_child(lamp)
	# мягкий свет вокруг тобота — чтобы его было видно в темноте
	aura = OmniLight3D.new()
	aura.light_color = (prim as Color).lightened(0.5)
	aura.omni_range = 3.5
	aura.light_energy = 0.0
	aura.position = Vector3(0, 1.0, 1.2)
	add_child(aura)
	var tag := Label3D.new()
	tag.text = String(hero.hero_id)
	tag.font_size = 64
	tag.pixel_size = 0.006
	tag.outline_size = 14
	tag.modulate = prim.lightened(0.25)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.position = Vector3(0, 2.3, 0)
	add_child(tag)
	_set_sub(sub_mode)


func _set_sub(on: bool) -> void:
	sub_mode = on
	sub.visible = on
	hero.model.visible = not on
	if hero.shadow:
		hero.shadow.visible = false


## Каждый кадр вместо обычного управления.
func tick(dt: float) -> void:
	if hero.is_dead():
		return
	if not visible:
		# брат-напарник вернулся с ремонта
		visible = true
		_set_sub(false)
	var mv := hero._mv()
	punch_cd -= dt
	dash_cd -= dt
	var sp := SUB if sub_mode else SWIM
	if hero.speed_t > 0.0:
		sp *= 1.4
	var want := Vector3(mv.x, -mv.y, 0) * sp
	if dash_t >= 0.0:
		dash_t += dt
		want = Vector3(hero.facing * sp * 2.2, want.y * 0.5, 0)
		if dash_t > 0.35:
			dash_t = -1.0
	if level.has_method("current_at"):
		want += level.current_at(hero.global_position)
	var acc := 22.0 if sub_mode else 30.0
	hero.vel = hero.vel.move_toward(want, acc * dt)
	if absf(mv.x) > 0.25:
		hero.facing = 1 if mv.x > 0 else -1
	if mv.length() > 0.25:
		hero.aim = Vector3(mv.x, -mv.y, 0).normalized()
	elif hero.aim.length() < 0.1 or absf(hero.aim.x) < 0.01 and hero.aim.y == 0.0:
		hero.aim = Vector3(hero.facing, 0, 0)
	# превращение
	if hero._just("dash") and hero.car_cd <= 0.0:
		hero.car_cd = 0.5
		_set_sub(not sub_mode)
		Sfx.play("transform", 0.05)
		Fx.burst(level, hero.chest(), hero.data.primary, 1.6, 0.3)
		Fx.particles(level, hero.chest(), Color(0.85, 0.97, 1.0), 12, 4.0, 0.5, 0.08, 2.0)
	if hero._just("jump") and dash_cd <= 0.0:
		dash_t = 0.0
		dash_cd = 0.8
		Sfx.play("whoosh", 0.1)
		Fx.particles(level, hero.global_position, Color(0.85, 0.97, 1.0), 8, 3.0, 0.4, 0.06, 2.0)
	# удар / торпедка
	if hero._just("attack") and punch_cd <= 0.0:
		punch_cd = PUNCH_CD if not sub_mode else 0.5
		if sub_mode:
			var dir := Vector3(hero.facing, 0, 0)
			Shot.fire(level, hero.global_position + dir * 1.4, dir, {"kind": "torpedo", "dmg": 9.0 * hero.power(), "speed": 14.0, "blast": 1.2, "col": hero.data.primary, "owner": hero, "water": true, "life": 1.2})
			Sfx.play("blaster", 0.1, -6.0)
		else:
			punch_t = 0.0
			_punch_hit = false
			Sfx.play("whoosh", 0.2, -8.0)
	if punch_t >= 0.0:
		punch_t += dt
		if punch_t > 0.1 and not _punch_hit:
			_punch_hit = true
			_melee()
		if punch_t > 0.3:
			punch_t = -1.0
	if hero.weapons:
		hero.weapons.tick(dt)
	if hero._just(hero._super_btn()) and hero.super_meter >= Hero.SUPER_COST:
		_sonar_blast()
	if sub_mode:
		_ram()
	_bubble_t -= dt
	if _bubble_t <= 0.0:
		_bubble_t = 0.45 if not sub_mode else 0.12
		var at := hero.global_position + Vector3(-hero.facing * (1.3 if sub_mode else 0.0), 1.4 if not sub_mode else 0.0, 0)
		Fx.particles(level, at, Color(0.85, 0.97, 1.0), 1 if not sub_mode else 2, 0.6, 1.0, 0.07, 1.6)


## Удар кулаком под водой: бьёт всех врагов впереди.
func _melee() -> void:
	var from := hero.chest()
	var n := 0
	for e in level.enemies.duplicate():
		if not is_instance_valid(e) or e.is_dead():
			continue
		var c: Vector3 = e.hit_center(from) if e.has_method("hit_center") else e.chest()
		var r: float = e.hit_radius() if e.has_method("hit_radius") else 0.5 * e.size
		var d: Vector3 = c - from
		if d.x * hero.facing > -0.4 and absf(d.x) < 1.7 + r and absf(d.y) < 1.2 + r:
			if e.take_hit(hero, 13.0 * hero.power(), Vector3(hero.facing * 7.0, 1.0, 0), false, 0.35):
				n += 1
				Fx.hit_flash(level, from + Vector3(hero.facing * 0.9, 0, 0.3), hero.data.primary)
				hero.add_super(3.0)
	Fx.swoosh(level, from + Vector3(hero.facing * 0.7, 0, 0.3), hero.facing, hero.data.secondary.lerp(Color.WHITE, 0.4), 0.8)
	Sfx.play("punch", 0.12, 0.0 if n > 0 else -10.0)
	if level.has_method("melee_probe"):
		level.melee_probe(from + Vector3(hero.facing * 1.0, 0, 0), 1.4, hero)
	if n > 0:
		level.hitstop(0.05)


## Подлодка на скорости таранит врагов.
func _ram() -> void:
	if hero.vel.length() < 7.0:
		return
	for e in level.enemies.duplicate():
		if not is_instance_valid(e) or e.is_dead() or e.has_meta("ram_cd") and float(e.get_meta("ram_cd")) > hero.anim_t:
			continue
		var c: Vector3 = e.hit_center(hero.global_position) if e.has_method("hit_center") else e.chest()
		var r: float = e.hit_radius() if e.has_method("hit_radius") else 0.5 * e.size
		if c.distance_to(hero.global_position) < 1.3 + r:
			e.set_meta("ram_cd", hero.anim_t + 0.6)
			e.take_hit(hero, 16.0 + hero.vel.length(), hero.vel.normalized() * 8.0, false, 0.4)
			Fx.spark(level, c, Color("ffe14a"), 1.2)
			Fx.text(level, c + Vector3(0, 1.6, 0), "ТАРАН!", Color("ffb020"), 52, 0.6)
			Sfx.play("kick", 0.1)
			level.shake(0.15)
			hero.vel *= 0.4
			hero.add_super(4.0)


## Суперудар под водой: волна сонара отбрасывает и бьёт всех врагов вокруг.
func _sonar_blast() -> void:
	hero.super_meter = 0.0
	Sfx.play("sonar", 0.0)
	Sfx.play("super", 0.0, -4.0)
	level.super_flash(hero, "Сонар-удар")
	var c := hero.chest()
	for i in 3:
		level.get_tree().create_timer(i * 0.12, false).timeout.connect(func():
			Fx.ring(level, c, hero.data.primary.lightened(0.3), 4.0 + i * 2.5, 0.5, true))
	for e in level.enemies.duplicate():
		if not is_instance_valid(e) or e.is_dead():
			continue
		var p: Vector3 = e.hit_center(c) if e.has_method("hit_center") else e.chest()
		if p.distance_to(c) < 8.5:
			e.take_hit(hero, 45.0 * hero.power(), (p - c).normalized() * 12.0, true, 0.8)
	hero.invuln = maxf(hero.invuln, 1.0)
	level.shake(0.5)


func integrate(dt: float) -> void:
	var p := hero.position + hero.vel * dt
	p.z = move_toward(p.z, 0.0, dt * 4.0)
	if level.has_method("swim_clamp"):
		p = level.swim_clamp(hero, p)
	hero.position = p


func visuals(dt: float) -> void:
	var t := hero.anim_t
	var moving := Vector2(hero.vel.x, hero.vel.y).length() > 1.0
	if sub_mode:
		sub.rotation.y = 0.0 if hero.facing > 0 else PI
		var pitch := clampf(hero.vel.y * 0.06, -0.5, 0.5)
		sub.rotation.z = pitch * hero.facing
		sub.position.y = sin(t * 2.0) * 0.05 + 0.6
		prop.rotate_x(dt * (8.0 + hero.vel.length() * 3.0))
	else:
		# робот плывёт «лёжа», загребая руками и ногами
		var yaw := deg_to_rad(90.0) * hero.facing
		hero.model.rotation.y = lerp_angle(hero.model.rotation.y, yaw, minf(1.0, dt * 12.0))
		var want_tilt := (-1.05 if moving else -0.25)
		if absf(hero.vel.y) > 2.0 and absf(hero.vel.x) < 2.0:
			want_tilt = -0.15
		_tilt = lerpf(_tilt, want_tilt, minf(1.0, dt * 6.0))
		hero.model.rotation.x = 0.0
		hero.model.rotation.z = 0.0
		hero.model.rotate_object_local(Vector3(1, 0, 0), -_tilt)
		hero.model.position.y = 0.9 if moving else 0.0
		var pn := "walk" if moving else "idle"
		var pp := 0.0
		if punch_t >= 0.0:
			pn = "punch"
			pp = clampf(punch_t / 0.3, 0.0, 1.0)
		Models.pose(hero.parts, pn, t * (1.4 if moving else 1.0), pp, false, minf(1.0, dt * 14.0))
	# фонарь: светит туда, куда смотрит тобот (сильнее в темноте)
	var dark: float = level.get("darkness") if level.get("darkness") != null else 0.0
	lamp.light_energy = 3.0 * dark
	lamp.visible = dark > 0.05
	aura.light_energy = 1.6 * dark
	aura.visible = dark > 0.05
	lamp.position = Vector3(hero.facing * 0.8, 1.0, 0.3)
	lamp.rotation = Vector3(-0.2, -PI / 2 * hero.facing, 0)
	var blink := hero.invuln > 0.0 and int(hero.invuln * 14.0) % 2 == 0
	if sub_mode:
		sub.visible = not blink
	else:
		hero.model.visible = not blink
	if hero.flash_t > 0.0:
		hero.flash_t -= dt


## Попадание под водой. Возвращает true, если урон прошёл.
func hit(dmg: float) -> bool:
	if hero.invuln > 0.0 or hero.is_dead() or hero.respawn_t >= 0.0 or hero.out or hero.twin_away > 0.0:
		return false
	if hero.shield_t > 0.0 and dmg > 0.0:
		hero.invuln = 0.4
		Fx.ring(level, hero.chest(), Color("6ad8ff"), 1.4, 0.25, true)
		return false
	hero.hp -= dmg
	hero.flash_t = 0.12
	hero.invuln = 0.8
	Sfx.play("hurt", 0.1)
	Fx.particles(level, hero.chest(), Color("ff8a8a"), 6, 3.0, 0.3, 0.08, 1.0)
	level.shake(0.12)
	if sub_mode:
		_set_sub(false)
	if hero.hp <= 0.0:
		hero.hp = 0.0
		Fx.burst(level, hero.chest(), hero.data.primary, 2.0, 0.4)
		Fx.particles(level, hero.chest(), Color(0.85, 0.97, 1.0), 20, 4.0, 0.8, 0.1, 2.0)
		Sfx.play("ko", 0.0)
		hero.set_state(Fighter.S.DEAD)
		hero.vel = Vector3.ZERO
		visible = false
		hero.model.visible = false
		hero.on_died()
	return true


func on_respawn() -> void:
	visible = true
	_set_sub(false)
	hero.global_position = level.respawn_pos(hero) if level.has_method("respawn_pos") else Vector3(level.cam_x, 6, 0)
	hero.vel = Vector3.ZERO
	hero.invuln = 2.5
	hero.set_state(Fighter.S.IDLE)
	Fx.burst(level, hero.global_position, hero.data.primary, 2.0, 0.4)
	if level.has_method("add_air"):
		level.add_air(hero, 100.0)


## Бот (проверка и брат-напарник): плывёт к цели, бьёт и стреляет по врагам.
func bot_think(dt: float) -> void:
	var v: Dictionary = Pads.virtual[hero.device]
	for a in ["attack", "jump", "dash", "super", "combine", "fire", "weapon", "swap"]:
		v[a] = false
	_bot_t -= dt
	var me := hero.global_position
	var goal := Vector3.INF
	if hero.twin_leader and is_instance_valid(hero.twin_leader):
		goal = hero.twin_leader.global_position + Vector3(-1.8 * hero.twin_leader.facing, 0.8, 0)
	elif level.has_method("bot_goal"):
		goal = level.bot_goal(hero)
	var e: Fighter = null
	var best := 9.0
	for f in level.enemies:
		if not is_instance_valid(f) or f.is_dead() or f.get("harmless"):
			continue
		var c: Vector3 = f.hit_center(me) if f.has_method("hit_center") else f.chest()
		var dd := c.distance_to(me)
		if dd < best:
			best = dd
			e = f
	var to := Vector3.ZERO
	if e:
		var c: Vector3 = e.hit_center(me) if e.has_method("hit_center") else e.chest()
		var d := c - hero.chest()
		var r: float = e.hit_radius() if e.has_method("hit_radius") else 0.5
		to = d - Vector3(signf(d.x) * (1.2 + r), 0, 0)
		if absf(d.x) < 1.8 + r and absf(d.y) < 1.1 + r and _bot_t <= 0.0:
			v["attack"] = true
			_bot_t = 0.25
			hero.facing = 1 if d.x > 0 else -1
		if hero.weapons and hero.weapons.has_any() and d.length() < 9.0 and randf() < 0.4:
			v["fire"] = true
			hero.aim = d.normalized()
		if hero.super_meter >= Hero.SUPER_COST and best < 5.0 and randf() < 0.05:
			v[hero._super_btn()] = true
	elif goal != Vector3.INF:
		to = goal - me
		# у цели задания (например, сеть с дельфинёнком) — бьём по ней
		if to.length() < 1.2 and level.has_method("bot_punch_dir"):
			var pd: int = level.bot_punch_dir(hero)
			if pd != 0 and _bot_t <= 0.0:
				hero.facing = pd
				v["attack"] = true
				_bot_t = 0.3
	var mv := Vector2(to.x, -to.y)
	v["move"] = mv.normalized() if mv.length() > 0.6 else Vector2.ZERO


## Рисованная подлодка (если нет готовой модели).
func _own_sub(prim: Color, hull: Material, dark: Material, metal: Material) -> void:
	# корпус-«сигара» смотрит вдоль оси X
	Models.sph(sub, 0.55, Vector3(0, 0, 0), hull, Vector3(2.3, 0.95, 0.95))
	Models.sph(sub, 0.45, Vector3(0.95, 0, 0), hull, Vector3(0.9, 0.9, 0.9))
	Models.box(sub, Vector3(1.6, 0.08, 0.08), Vector3(0, 0.35, 0.42), dark)
	Models.box(sub, Vector3(1.6, 0.08, 0.08), Vector3(0, 0.35, -0.42), dark)
	# рубка с окном и перископом
	Models.box(sub, Vector3(0.6, 0.45, 0.42), Vector3(0.05, 0.62, 0), hull, Vector3.ZERO, 0.12)
	Models.sph(sub, 0.13, Vector3(0.3, 0.66, 0.0), Models.glow(Color("9fe8ff"), 1.5), Vector3(0.6, 1, 1.6))
	Models.cyl(sub, 0.04, 0.5, Vector3(-0.1, 1.05, 0), metal)
	Models.box(sub, Vector3(0.22, 0.07, 0.07), Vector3(0.0, 1.3, 0), metal)
	# иллюминаторы по бортам
	for i in 3:
		for s in [-1.0, 1.0]:
			Models.cyl(sub, 0.1, 0.04, Vector3(-0.5 + i * 0.45, 0.05, 0.5 * s), Models.glow(Color("ffe8a0"), 1.6), Vector3(PI / 2, 0, 0))
	# рули сзади и винт
	Models.box(sub, Vector3(0.4, 0.5, 0.05), Vector3(-1.15, 0.2, 0), dark)
	Models.box(sub, Vector3(0.4, 0.05, 0.8), Vector3(-1.15, 0, 0), dark)
	prop = Models.pivot(sub, Vector3(-1.38, 0, 0), "prop")
	for k in 3:
		Models.box(prop, Vector3(0.05, 0.5, 0.12), Vector3.ZERO, metal, Vector3(k * TAU / 3.0, 0, 0))
	# прожектор спереди: им же светим в тёмной пещере
	Models.sph(sub, 0.12, Vector3(1.35, -0.1, 0), Models.glow(Color("fff2c0"), 3.0))


func _tint_sub(inst: Node, prim: Color) -> void:
	var tint := prim.lerp(Color.WHITE, 0.3)
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for i in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(i) as BaseMaterial3D
			if src == null:
				continue
			var t := src.duplicate() as BaseMaterial3D
			# дерево и медь корпуса окрашиваются, тёмные винты почти не меняются
			t.albedo_color = src.albedo_color * tint * 1.6
			m.set_surface_override_material(i, t)
