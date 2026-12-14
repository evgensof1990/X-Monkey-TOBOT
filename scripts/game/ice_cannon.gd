class_name IceCannon
extends Monkey
## Ледяная пушка обезьян (уровень 5, задание «Сломай ледяные пушки»).
## Стоит на месте, поворачивает ствол к герою и стреляет ледяными шарами по дуге
## (попадание замораживает). Её не сбить с ног и не схватить — только разбить ударами.
## Над пушкой — метка «ЦЕЛЬ», чтобы было видно, что ломать.

var _barrel: Node3D
var _shot_t := 2.0
var _core: MeshInstance3D
var _mark: Label3D
var home := Vector3.INF


func setup(_k: String) -> void:
	kind = "cannon"
	max_hp = 150.0 * float(Game.diff().enemy_hp)
	if Game.players.size() > 1:
		max_hp *= 1.0 + 0.3 * (Game.players.size() - 1)
	hp = max_hp
	size = 1.2
	points = 800
	heavy = true
	dmg = 11.0
	_shot_t = randf_range(1.5, 3.0)


## Как босс: суперприёмы не хватают и не уносят пушку.
func is_boss() -> bool:
	return true


func _build(inner: Node3D) -> Dictionary:
	var metal := Models.mat(Color("5a6a80"), 0.7, 0.35)
	var dark := Models.mat(Color("2a3240"), 0.6, 0.4)
	var ice := IceHazard.ice_mat()
	# ледяной постамент и бронированная турель
	Models.cyl(inner, 0.95, 0.5, Vector3(0, 0.25, 0), ice, Vector3.ZERO, 0.8)
	Models.cyl(inner, 0.7, 0.55, Vector3(0, 0.75, 0), metal, Vector3.ZERO, 0.6)
	Models.box(inner, Vector3(1.3, 0.12, 1.3), Vector3(0, 0.52, 0), dark, Vector3(0, 0.78, 0), 0.04)
	_barrel = Models.pivot(inner, Vector3(0, 1.15, 0), "barrel")
	Models.sph(_barrel, 0.5, Vector3.ZERO, metal)
	Models.cyl(_barrel, 0.2, 1.3, Vector3(0, 0, 0.75), dark, Vector3(PI / 2, 0, 0), 0.22)
	Models.cyl(_barrel, 0.27, 0.22, Vector3(0, 0, 1.38), metal, Vector3(PI / 2, 0, 0), 0.27)
	_core = Models.sph(_barrel, 0.17, Vector3(0, 0, 1.45), Models.glow(Color("6ad8ff"), 3.5))
	# ледяные кристаллы на броне
	for i in 3:
		var a := TAU * i / 3.0 + 0.4
		Models.cyl(inner, 0.12, 0.6, Vector3(cos(a) * 0.6, 0.85, sin(a) * 0.6), ice, Vector3(sin(a) * 0.4, 0, -cos(a) * 0.4), 0.02)
	_mark = Label3D.new()
	_mark.text = "◎ ЦЕЛЬ"
	_mark.font_size = 64
	_mark.pixel_size = 0.007
	_mark.modulate = Color("ff5a5a")
	_mark.outline_size = 12
	_mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_mark.no_depth_test = true
	_mark.position = Vector3(0, 2.4, 0)
	inner.add_child(_mark)
	return {}


func take_hit(attacker: Node, d: float, knock: Vector3, launch: bool, stun: float = 0.3) -> bool:
	if is_dead() or state == S.DEAD:
		return false
	hp -= d
	flash_t = 0.1
	Fx.particles(level, chest(), Color("cfefff"), 6, 4.0, 0.3, 0.08)
	if hp <= 0.0:
		hp = 0.0
		Fx.explosion(level, global_position + Vector3(0, 1.0, 0), 2.4)
		Fx.particles(level, global_position + Vector3(0, 1.0, 0), Color("e8f8ff"), 30, 8.0, 0.7, 0.16)
		Sfx.play("boom")
		level.shake(0.4)
		set_state(S.DEAD)
		on_died()
	return true


func _tick(dt: float) -> void:
	if state == S.DEAD:
		model.scale = model.scale.move_toward(Vector3(1.2, 0.05, 1.2), dt * 3.0)
		if state_t > 0.6:
			queue_free()
		return
	vel = Vector3.ZERO
	state = S.IDLE
	target = level.nearest_hero(self)
	if target == null:
		return
	var d := target.global_position - global_position
	# ствол смотрит на героя (модель повёрнута сама, поэтому считаем в её осях)
	var yaw := atan2(d.x, d.z)
	_barrel.global_rotation = Vector3(-0.5, yaw, 0)
	_shot_t -= dt
	_core.scale = Vector3.ONE * (1.0 + clampf(1.0 - _shot_t, 0.0, 1.0) * 0.8)
	if _shot_t <= 0.0:
		_shot_t = randf_range(2.6, 3.8) / float(Game.diff().aggr)
		var tp := target.global_position + target.vel * 0.7
		IceHazard.spawn(level, "iceball", tp, {"from": _core.global_position, "flight": 1.2, "radius": 1.4, "dmg": dmg})
		Fx.burst(level, _core.global_position, Color("9ee8ff"), 0.8, 0.25)
		Sfx.play("energy", 0.1, -8.0)


## Пушка вморожена в лёд: что бы ни случилось, стоит на своём месте.
func _integrate(_dt: float) -> void:
	if home == Vector3.INF:
		home = position
	position = home
	model.rotation.z = 0.0


func _visuals(dt: float) -> void:
	model.rotation.y = 0.0
	_mark.position.y = 2.4 + sin(anim_t * 4.0) * 0.1
	if flash_t > 0.0:
		flash_t -= dt
		for m in _meshes:
			m.material_overlay = _flash_mat
	elif _meshes.size() > 0 and _meshes[0].material_overlay != null:
		for m in _meshes:
			m.material_overlay = null
	if shadow:
		shadow.scale = Vector3(2.0, 1, 2.0)


func pose_name() -> String:
	return "idle"
