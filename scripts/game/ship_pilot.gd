class_name ShipPilot
extends Node3D
## Космический корабль тобота (уровень 4 «Звёздная погоня»).
## Тобот садится в летающую тарелку своего цвета: стик — лететь по всему экрану,
## X (держать) — лазеры, A — вираж (короткий рывок, во время которого не попадают),
## Y — «Мега-залп», когда шкала суперудара полная: волна цвета героя бьёт по всем врагам
## на экране и стирает вражеские снаряды.

const SPEED := 9.0
const FIRE_CD := 0.16
const ROLL_CD := 1.1

static var _scene: PackedScene
static var _mats := {}

var hero: Hero
var level: Node
var ship: Node3D
var glow: ShaderMaterial
var engine_glow: MeshInstance3D
var fire_cd := 0.0
var roll_t := -1.0
var roll_cd := 0.0
var power_lv := 1          # уровень пушки: 1 — двойной лазер, 2 — тройной, 3 — веер из пяти
var bank := 0.0
var _bot_dodge := 0.0


static func ship_material(src: BaseMaterial3D, col: Color) -> ShaderMaterial:
	var key := "%s|%s" % [src.get_instance_id(), col.to_html()]
	if _mats.has(key):
		return _mats[key]
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/ship_glow.gdshader")
	sm.set_shader_parameter("albedo_tex", src.albedo_texture)
	sm.set_shader_parameter("emission_tex", src.emission_texture)
	if src.normal_enabled and src.normal_texture:
		sm.set_shader_parameter("use_normal", true)
		sm.set_shader_parameter("normal_tex", src.normal_texture)
	sm.set_shader_parameter("glow_color", col)
	_mats[key] = sm
	return sm


## Модель корабля в цвете героя (её же показываем на экране выбора уровня).
static func build_ship(parent: Node3D, col: Color, scale_k: float = 2.4) -> Node3D:
	if _scene == null:
		_scene = load("res://assets/models/space/ship.glb")
	var root := Node3D.new()
	parent.add_child(root)
	var inst: Node3D = _scene.instantiate()
	root.add_child(inst)
	inst.scale = Vector3.ONE * scale_k
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for i in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(i) as BaseMaterial3D
			if src:
				m.set_surface_override_material(i, ship_material(src, col))
	# свет снизу и «выхлоп» сзади
	var li := OmniLight3D.new()
	li.light_color = col
	li.light_energy = 1.4
	li.omni_range = 3.0
	li.position = Vector3(0, -0.4, 0)
	root.add_child(li)
	return root


func setup(h: Hero, lv: Node) -> void:
	hero = h
	level = lv
	name = "pilot"
	rebuild()


func rebuild() -> void:
	for c in get_children():
		c.queue_free()
	ship = Node3D.new()
	add_child(ship)
	var body := build_ship(ship, hero.data.primary)
	body.name = "body"
	engine_glow = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.12
	sm.height = 0.24
	engine_glow.mesh = sm
	engine_glow.material_override = Models.glow((hero.data.primary as Color).lightened(0.3), 4.0)
	engine_glow.position = Vector3(-1.05, 0, 0)
	ship.add_child(engine_glow)
	# буква героя над кабиной — чтобы игроки отличали свои корабли
	var tag := Label3D.new()
	tag.text = String(hero.hero_id)
	tag.font_size = 72
	tag.pixel_size = 0.006
	tag.outline_size = 14
	tag.modulate = (hero.data.primary as Color).lightened(0.25)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.position = Vector3(0, 1.15, 0)
	add_child(tag)


## Каждый кадр вместо обычного управления героем.
func tick(dt: float) -> void:
	if hero.is_dead():
		return
	var mv := hero._mv()
	fire_cd -= dt
	roll_cd -= dt
	var sc: float = level.scroll
	var want := Vector3(sc + mv.x * SPEED, -mv.y * SPEED * 0.9, 0)
	if roll_t >= 0.0:
		roll_t += dt
		want.x += 9.0 * hero.facing
		if roll_t > 0.45:
			roll_t = -1.0
	hero.vel = hero.vel.move_toward(want, 70.0 * dt)
	if absf(mv.x) > 0.3 and roll_t < 0.0:
		hero.facing = 1 if mv.x > 0 else -1
	if Pads.held(hero.device, "attack") or hero.bot:
		if fire_cd <= 0.0:
			_fire()
	if hero._just("jump") and roll_cd <= 0.0:
		roll_t = 0.0
		roll_cd = ROLL_CD
		hero.invuln = maxf(hero.invuln, 0.5)
		Sfx.play("whoosh", 0.1)
	if hero._just("super"):
		_mega_volley()
	# суперудар копится и сам по себе, как на земле
	bank = lerpf(bank, -hero.vel.y * 0.05, minf(1.0, dt * 6.0))


func _fire() -> void:
	fire_cd = FIRE_CD
	var c: Color = (hero.data.primary as Color).lightened(0.35)
	var p := hero.global_position + Vector3(hero.facing * 0.9, 0.05, 0)
	var dmg := 1.0 * float(hero.data.power)
	var spread := [0.0]
	match power_lv:
		1:
			spread = [0.0]
		2:
			spread = [-0.12, 0.0, 0.12]
		_:
			spread = [-0.26, -0.12, 0.0, 0.12, 0.26]
	for a in spread:
		var dir := Vector3(cos(a) * hero.facing, sin(a), 0)
		level.shoot(p + Vector3(0, 0.18 if power_lv == 1 else 0.0, 0), dir * 26.0, 0, dmg, c, hero)
		if power_lv == 1:
			level.shoot(p - Vector3(0, 0.18, 0), dir * 26.0, 0, dmg, c, hero)
	Sfx.play("punch2", 0.15, -16.0)


func _mega_volley() -> void:
	if hero.super_meter < Hero.SUPER_COST:
		Fx.text(level, hero.global_position + Vector3(0, 1.6, 0), "ЕЩЁ НЕ ГОТОВ", Color("9aa6bd"), 48, 0.5)
		return
	hero.super_meter = 0.0
	hero.invuln = maxf(hero.invuln, 1.2)
	var c: Color = hero.data.primary
	level.super_flash(hero, "МЕГА-ЗАЛП")
	Sfx.play("super", 0.0)
	Sfx.play("boom", 0.0, -2.0)
	level.shake(0.5)
	for k in 3:
		Fx.ring(level, hero.global_position, c.lerp(Color.WHITE, 0.3 * k), 3.0 + k * 2.5, 0.45 + k * 0.12, true)
	Fx.burst(level, hero.global_position, c.lerp(Color.WHITE, 0.4), 1.6, 0.35)
	level.mega_volley(hero, 30.0 * float(hero.data.power))


func integrate(dt: float) -> void:
	var p := hero.position + hero.vel * dt
	var r: Rect2 = level.play_rect()
	p.x = clampf(p.x, r.position.x, r.end.x)
	p.y = clampf(p.y, r.position.y, r.end.y)
	p.z = 0.0
	hero.position = p


func visuals(dt: float) -> void:
	if ship == null:
		return
	var t := hero.anim_t
	ship.position.y = sin(t * 3.0) * 0.08
	# тарелка наклонена к камере, чтобы был виден купол, и кренится при манёврах
	ship.rotation = Vector3(0.55 + bank * 0.6, 0, -hero.facing * 0.12 + (roll_t * TAU / 0.45 if roll_t >= 0.0 else 0.0))
	var body := ship.get_node_or_null("body") as Node3D
	if body:
		body.rotation.y += dt * 1.6
	engine_glow.position = Vector3(-1.05 * hero.facing, -0.05, 0)
	engine_glow.scale = Vector3(1.8 + randf() * 0.8 + maxf(0.0, hero.vel.x * hero.facing - level.scroll) * 0.12, 0.8, 0.8)
	# мигание при неуязвимости и вспышка при попадании
	var blink := hero.invuln > 0.0 and int(hero.invuln * 14.0) % 2 == 0
	ship.visible = not blink
	var f := 0.0
	if hero.flash_t > 0.0:
		hero.flash_t -= dt
		f = 2.0
	for m in ship.find_children("*", "MeshInstance3D", true, false):
		var mat := (m as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial
		if mat:
			mat.set_shader_parameter("flash", f)


## Попадание по кораблю. Возвращает true, если урон прошёл.
func hit(dmg: float) -> bool:
	if hero.invuln > 0.0 or hero.is_dead() or hero.respawn_t >= 0.0 or hero.out:
		return false
	hero.hp -= dmg
	hero.flash_t = 0.12
	hero.invuln = 0.9
	Sfx.play("hurt", 0.1)
	Fx.spark(level, hero.global_position, Color("ff6a6a"), 1.2)
	level.shake(0.15)
	if power_lv > 1 and hero.hp < hero.max_hp * 0.35:
		power_lv -= 1
	if hero.hp <= 0.0:
		hero.hp = 0.0
		Fx.explosion(level, hero.global_position, 2.0)
		Sfx.play("boom", 0.0)
		level.shake(0.4)
		hero.set_state(Fighter.S.DEAD)
		hero.vel = Vector3.ZERO
		power_lv = 1
		visible = false
		hero.on_died()
	return true


func on_respawn() -> void:
	visible = true
	var r: Rect2 = level.play_rect()
	hero.global_position = Vector3(r.position.x + 1.5, r.get_center().y + (hero.player_index - 1) * 2.0, 0)
	hero.vel = Vector3.ZERO
	hero.invuln = 2.5
	hero.set_state(Fighter.S.IDLE)
	Fx.burst(level, hero.global_position, hero.data.primary, 2.0, 0.4)


## Автопилот для автотеста: держится слева, ловит капсулы, целится в ближайшего врага.
func bot_think(dt: float) -> void:
	var v: Dictionary = Pads.virtual[hero.device]
	for a in ["attack", "jump", "dash", "super", "combine"]:
		v[a] = false
	var r: Rect2 = level.play_rect()
	var goal := Vector2(r.position.x + 4.0 + hero.player_index * 1.5, r.get_center().y)
	var cap: Node3D = level.nearest_capsule(hero.global_position)
	var foe: Node3D = level.nearest_foe(hero.global_position)
	if cap:
		goal = Vector2(cap.global_position.x, cap.global_position.y)
	elif foe:
		goal.y = foe.global_position.y
	# уворот от ближайшего вражеского снаряда
	_bot_dodge -= dt
	var danger: Vector3 = level.nearest_enemy_shot(hero.global_position)
	if danger != Vector3.INF and danger.distance_to(hero.global_position) < 2.2:
		goal.y = hero.global_position.y + (2.5 if danger.y < hero.global_position.y else -2.5)
	var d := goal - Vector2(hero.global_position.x, hero.global_position.y)
	v["move"] = Vector2(clampf(d.x * 0.5, -1, 1), clampf(-d.y * 0.6, -1, 1))
	if hero.super_meter >= Hero.SUPER_COST and randf() < 0.02:
		v["super"] = true
