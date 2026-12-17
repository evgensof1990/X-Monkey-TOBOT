class_name CityFoe
extends Monkey
## Машины и автоматы банды в городе (раунд 6):
## * gangcar  — бандитская машина: носится по улицам, таранит, с крыши стреляет пушка.
##              Разбитая — дымится, а из неё выпрыгивают робо-бандиты.
## * getaway  — машина грабителей банка (задание «Догони грабителей»): удирает по дорогам.
## * drone    — летающий дрон: кружит над тоботом и стреляет сверху.
## * turret   — турель на тумбе: поворачивается и стреляет очередями (перед очередью мигает).
## * generator — генератор секретной базы: не бьёт, но его охраняют.

const STATS := {
	"gangcar": {"hp": 75.0, "size": 1.3, "points": 600},
	"getaway": {"hp": 130.0, "size": 1.3, "points": 1000},
	"drone": {"hp": 30.0, "size": 0.8, "points": 200},
	"turret": {"hp": 85.0, "size": 1.0, "points": 300},
	"generator": {"hp": 220.0, "size": 1.6, "points": 1500},
	"rover": {"hp": 95.0, "size": 1.0, "points": 500},
}

var map: CityMap
var gun: Node3D
var rotor_nodes: Array = []
var fire_t := 2.0
var heading := 0.0
var drive_dir := Vector3(1, 0, 0)
var crew := 2
var _smoke_t := 0.0
var _route_t := 0.0
var _beam: MeshInstance3D
var rover := {}            # детали ровера (колёса, мачта с камерой...)
var _rover_root: Node3D


func setup(k: String) -> void:
	super.setup("small")
	kind = k
	var st: Dictionary = STATS[k]
	max_hp = float(st.hp) * float(Game.diff().enemy_hp)
	hp = max_hp
	size = float(st.size)
	points = int(st.points)
	heavy = true
	dodge_chance = 0.0
	leap_chance = 0.0
	flying = k == "drone"
	hover_y = 1.8
	fire_t = randf_range(1.5, 3.0)


func is_boss() -> bool:
	return false


func _build(inner: Node3D) -> Dictionary:
	match kind:
		"rover":
			# модель ровера смотрит вдоль +X, а машины банды — вдоль +Z
			_rover_root = Models.pivot(inner, Vector3.ZERO)
			_rover_root.rotation.y = -PI / 2
			rover = RoverModel.build(_rover_root, Color("5a3a8a"))
		"gangcar", "getaway":
			var d := {"car": "suv" if kind == "gangcar" else "minivan", "primary": Color("2a2632") if kind == "gangcar" else Color("6a4a8a"),
				"secondary": Color("2a2e36"), "glass": Color("402040"), "rim": Color("3a3d44")}
			var car := Node3D.new()
			inner.add_child(car)
			Models.build_car(car, d)
			# пушка на крыше и красная мигалка банды
			gun = Models.pivot(inner, Vector3(0, 1.55, -0.2), "gun")
			Models.cyl(gun, 0.22, 0.25, Vector3.ZERO, Models.mat(Color("3a3e48"), 0.8, 0.3))
			Models.cyl(gun, 0.07, 0.8, Vector3(0, 0.05, 0.4), Models.mat(Color("2a2d33"), 0.8, 0.3), Vector3(PI / 2, 0, 0))
			Models.sph(inner, 0.12, Vector3(0.4, 1.5, 0.3), Models.glow(Color("ff2a4a"), 4.0))
			if kind == "getaway":
				# мешки с «деньгами» на крыше (жёлтые с символом)
				for i in 2:
					Models.sph(inner, 0.32, Vector3(-0.3 + i * 0.6, 1.75, -0.6), Models.mat(Color("c8a860"), 0.0, 0.9), Vector3(1, 0.8, 1))
		"drone":
			var body := Models.pivot(inner, Vector3.ZERO, "body")
			Models.sph(body, 0.35, Vector3.ZERO, Models.mat(Color("3a3e48"), 0.8, 0.3), Vector3(1, 0.6, 1))
			Models.sph(body, 0.14, Vector3(0, -0.1, 0.3), Models.glow(Color("ff3a3a"), 4.0))
			for i in 4:
				var a := i * TAU / 4.0 + PI / 4
				var arm := Vector3(cos(a), 0, sin(a)) * 0.6
				Models.box(body, Vector3(0.6, 0.06, 0.08), arm * 0.5, Models.mat(Color("2a2d33"), 0.8, 0.3), Vector3(0, -a, 0))
				var r := Models.pivot(body, arm + Vector3(0, 0.08, 0))
				Models.box(r, Vector3(0.5, 0.02, 0.07), Vector3.ZERO, Models.mat(Color("c8ccd6"), 0.6, 0.3))
				rotor_nodes.append(r)
		"turret":
			Models.cyl(inner, 0.6, 0.9, Vector3(0, 0.45, 0), Models.mat(Color("4a4e58"), 0.8, 0.35))
			Models.cyl(inner, 0.66, 0.1, Vector3(0, 0.92, 0), Models.paint(Color("e0b020")))
			gun = Models.pivot(inner, Vector3(0, 1.2, 0), "gun")
			Models.sph(gun, 0.45, Vector3.ZERO, Models.mat(Color("5a5e68"), 0.8, 0.3), Vector3(1, 0.8, 1))
			for s in [-1, 1]:
				Models.cyl(gun, 0.08, 0.9, Vector3(0.15 * s, 0, 0.55), Models.mat(Color("2a2d33"), 0.8, 0.3), Vector3(PI / 2, 0, 0))
			Models.sph(gun, 0.1, Vector3(0, 0.15, 0.38), Models.glow(Color("ff3a3a"), 3.0))
		"generator":
			Models.box(inner, Vector3(1.6, 0.4, 1.6), Vector3(0, 0.2, 0), Models.mat(Color("3a3e48"), 0.8, 0.35))
			Models.cyl(inner, 0.5, 2.2, Vector3(0, 1.4, 0), Models.mat(Color("5a5e68"), 0.8, 0.3))
			var core := Models.sph(inner, 0.55, Vector3(0, 2.7, 0), Models.glow(Color("b26aff"), 4.0))
			core.name = "core"
			for i in 3:
				Models.torus(inner, 0.62, 0.72, Vector3(0, 0.8 + i * 0.6, 0), Models.glow(Color("b26aff"), 2.5))
	return {}


func chest() -> Vector3:
	match kind:
		"drone":
			return global_position
		"generator":
			return global_position + Vector3(0, 1.6, 0)
	return global_position + Vector3(0, 0.8, 0)


func take_hit(attacker: Node, d: float, knock: Vector3, launch: bool, stun: float = 0.3) -> bool:
	if hp <= 0.0 or invuln > 0.0:
		return false
	# машины и турели не отлетают и не падают — только получают урон
	hp -= d
	flash_t = 0.1
	if kind in ["gangcar", "getaway"]:
		vel *= 0.6
	if kind == "drone" and knock.length() > 1.0:
		vel += knock.normalized() * 3.0
	if hp <= 0.0:
		hp = 0.0
		_break_apart()
	return true


func _break_apart() -> void:
	set_state(S.DEAD)
	Fx.explosion(level, chest(), 1.6 * size)
	Fx.debris(level, chest(), Color("6a6e78"), 14, size)
	Sfx.play("boom", 0.1)
	level.shake(0.3)
	if kind in ["gangcar", "getaway"]:
		# из разбитой машины выпрыгивают бандиты
		for i in crew:
			var m: Monkey = level.spawn_monkey("robber" if kind == "getaway" else "bandit", global_position + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)))
			m.vel = Vector3(randf_range(-4, 4), 8.0, randf_range(-4, 4))
			m.set_state(S.JUMP)
			m.entering = 0.5
		Fx.text(level, chest() + Vector3(0, 2.0, 0), "ВЫХОДИТЕ!", Color("ffe14a"), 64, 1.0)
	if kind == "generator":
		Fx.burst(level, chest(), Color("b26aff"), 5.0, 0.6)
	_drop_token()
	if level:
		level.on_enemy_died(self)
	visible = false
	get_tree().create_timer(0.1, false).timeout.connect(queue_free)


func _tick(dt: float) -> void:
	if state == S.DEAD:
		return
	fire_t -= dt
	var tgt: Fighter = level.nearest_hero(self)
	match kind:
		"gangcar":
			_drive_at(dt, tgt, 7.0)
			_shoot_from_roof(dt, tgt, 9.0)
		"getaway":
			_flee(dt, tgt)
		"rover":
			_drive_at(dt, tgt, 3.6)
			_rover_shoot(tgt)
		"drone":
			_drone(dt, tgt)
		"turret":
			_turret(dt, tgt)
		"generator":
			var core := model.find_child("core", true, false) as Node3D
			if core:
				core.scale = Vector3.ONE * (1.0 + sin(anim_t * 6.0) * 0.12)
	if hp < max_hp * 0.4 and kind in ["gangcar", "getaway"]:
		_smoke_t -= dt
		if _smoke_t <= 0.0:
			_smoke_t = 0.12
			Fx.dust(level, global_position + Vector3(0, 1.2, 0), 2, 0.25)


## Бандитская машина едет к тоботу (с упреждением), проезжает мимо и разворачивается.
func _drive_at(dt: float, tgt: Fighter, spd: float) -> void:
	if tgt == null:
		vel = vel.move_toward(Vector3.ZERO, dt * 8.0)
		return
	var to := tgt.global_position + tgt.vel * 0.4 - global_position
	to.y = 0
	_route_t -= dt
	if _route_t <= 0.0 or to.length() > 18.0:
		_route_t = 1.2
		if to.length() > 2.0:
			drive_dir = to.normalized()
	var want := atan2(drive_dir.x, drive_dir.z)
	heading = rotate_toward(heading, want, dt * 2.2)
	var fwd := Vector3(sin(heading), 0, cos(heading))
	vel = vel.move_toward(fwd * spd, dt * 12.0)
	model.rotation.y = heading
	# таран
	for h in level.heroes_in_radius(global_position, 1.5):
		if h.invuln <= 0.0 and vel.length() > 4.0:
			h.take_hit(self, 7.0 * float(Game.diff().enemy_dmg), fwd * 7.0 + Vector3(0, 5, 0), true)
			Sfx.play("boom", 0.1, -6.0)
			# после тарана бандит уезжает подальше и только потом разворачивается
			drive_dir = -drive_dir
			_route_t = 3.0


func _shoot_from_roof(_dt: float, tgt: Fighter, range_m: float) -> void:
	if gun == null or tgt == null:
		return
	var d := tgt.chest() - gun.global_position
	gun.global_rotation.y = atan2(d.x, d.z)
	if fire_t <= 0.0 and d.length() < range_m:
		fire_t = randf_range(2.8, 4.2) / float(Game.diff().aggr)
		Shot.fire(level, gun.global_position + d.normalized() * 0.6, d, {"kind": "bolt", "team": 1, "dmg": 5.0, "speed": 13.0, "col": Color("ff3a3a"), "owner": self})
		Sfx.play("blaster", 0.1, -8.0)


## Ровер стреляет из пушки на крыше; перед выстрелом мигает «!».
func _rover_shoot(tgt: Fighter) -> void:
	if tgt == null or rover.is_empty():
		return
	var g: Node3D = rover.gun
	var d := tgt.chest() - g.global_position
	if d.length() > 11.0:
		return
	if fire_t <= 0.5 and fire_t > 0.45:
		Fx.text(level, g.global_position + Vector3(0, 0.9, 0), "!", Color("ff4a4a"), 64, 0.4)
	if fire_t <= 0.0:
		fire_t = randf_range(2.2, 3.0) / float(Game.diff().aggr)
		Shot.fire(level, g.global_position + d.normalized() * 0.7, d, {"kind": "bolt", "team": 1, "dmg": 7.0, "speed": 14.0, "col": Color("ff3a3a"), "owner": self})
		Sfx.play("blaster", 0.1, -8.0)


## Машина грабителей удирает по улицам от тоботов (держится дорог).
func _flee(dt: float, tgt: Fighter) -> void:
	_route_t -= dt
	var pos := global_position
	if _route_t <= 0.0:
		_route_t = randf_range(1.5, 2.5)
		# выбираем дорожное направление, уводящее от ближайшего тобота
		var away := Vector3(1, 0, 0)
		if tgt:
			away = pos - tgt.global_position
			away.y = 0
		var opts := [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]
		var best := drive_dir
		var bs := -99.0
		for o in opts:
			var ahead: Vector3 = pos + o * 10.0
			if ahead.x < 3 or ahead.z < 3 or ahead.x > CityMap.SIZE - 3 or ahead.z > CityMap.SIZE - 3:
				continue
			if not CityMap.on_road(pos + o * 4.0):
				continue
			var sc: float = o.dot(away.normalized()) + randf() * 0.6 - (1.5 if o.dot(drive_dir) < -0.5 else 0.0)
			if sc > bs:
				bs = sc
				best = o
		drive_dir = best
	# держимся середины дороги
	var snap := CityMap.snap_to_road(pos)
	var side := snap - pos
	side.y = 0
	var near := tgt != null and tgt.global_position.distance_to(pos) < 14.0
	var spd := 8.0 if near else 5.5
	if hp < max_hp * 0.3:
		spd *= 0.7
	vel = vel.move_toward(drive_dir * spd + side * 2.0, dt * 10.0)
	heading = rotate_toward(heading, atan2(vel.x, vel.z), dt * 6.0)
	model.rotation.y = heading
	if randf() < dt * 0.8 and near:
		Fx.text(level, global_position + Vector3(0, 2.4, 0), ["НЕ ДОГОНИШЬ!", "ХА-ХА!", "ГАЗУ!"][randi() % 3], Color("ffb0ff"), 48, 0.8)


func _drone(dt: float, tgt: Fighter) -> void:
	for r in rotor_nodes:
		(r as Node3D).rotate_y(dt * 40.0)
	if tgt == null:
		vel = vel.move_toward(Vector3.ZERO, dt * 4.0)
		return
	var ang := anim_t * 0.9 + phase
	var want := tgt.global_position + Vector3(cos(ang) * 4.5, 0, sin(ang) * 4.5)
	var to := want - global_position
	to.y = 0
	vel.x = move_toward(vel.x, to.x * 1.5, dt * 10.0)
	vel.z = move_toward(vel.z, to.z * 1.5, dt * 10.0)
	model.rotation.z = -vel.x * 0.04
	if fire_t <= 0.0:
		fire_t = randf_range(2.2, 3.4) / float(Game.diff().aggr)
		var from := chest() + Vector3(0, -0.2, 0)
		Shot.fire(level, from, tgt.chest() - from, {"kind": "bolt", "team": 1, "dmg": 6.0, "speed": 13.0, "col": Color("ff5a3a"), "owner": self})
		Sfx.play("blaster", 0.1, -10.0)


func _turret(_dt: float, tgt: Fighter) -> void:
	vel = Vector3.ZERO
	if tgt == null or gun == null:
		return
	var d := tgt.chest() - gun.global_position
	if d.length() > 12.0:
		return
	gun.global_rotation.y = lerp_angle(gun.global_rotation.y, atan2(d.x, d.z), 0.08)
	if fire_t <= 0.6 and fire_t > 0.55:
		Fx.text(level, gun.global_position + Vector3(0, 0.9, 0), "!", Color("ff4a4a"), 64, 0.4)
	if fire_t <= 0.0:
		fire_t = randf_range(2.4, 3.2) / float(Game.diff().aggr)
		for k in 3:
			get_tree().create_timer(k * 0.15, false).timeout.connect(func():
				if is_instance_valid(self) and not is_dead() and is_instance_valid(tgt):
					var dd: Vector3 = tgt.chest() - gun.global_position
					Shot.fire(level, gun.global_position + dd.normalized() * 0.7, dd, {"kind": "bolt", "team": 1, "dmg": 6.0, "speed": 15.0, "col": Color("ff3a3a"), "owner": self})
					Sfx.play("blaster", 0.1, -9.0))


func _integrate(dt: float) -> void:
	if state == S.DEAD:
		return
	if flying:
		vel.y = (hover_y - position.y) * 4.0
	else:
		vel.y = 0.0
		position.y = 0.0
	position += vel * dt
	if level:
		level.clamp_fighter(self)


func _visuals(dt: float) -> void:
	if not model:
		return
	if flash_t > 0.0:
		flash_t -= dt
		for m in _meshes:
			m.material_overlay = _flash_mat
	elif _meshes.size() > 0 and _meshes[0].material_overlay != null:
		for m in _meshes:
			m.material_overlay = null
	if not rover.is_empty():
		var look := 0.0
		var tgt: Fighter = level.nearest_hero(self) if level else null
		if tgt:
			var l: Vector3 = _rover_root.global_transform.basis.inverse() * (tgt.global_position - global_position)
			look = atan2(-l.z, l.x)
		RoverModel.animate(rover, dt, vel.length(), look)
	if kind == "drone" and shadow:
		shadow.position = Vector3(0, -position.y + 0.02, 0)
	if laugh_label:
		laugh_label.visible = false


func pose_name() -> String:
	return "idle"
