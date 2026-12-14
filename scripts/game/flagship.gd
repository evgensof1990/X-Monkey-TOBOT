class_name Flagship
extends Node3D
## Босс уровня 4 — «Обезьяний Флагман»: огромная летающая тарелка (во много раз
## больше кораблей тоботов). В куполе сидит командир — Генерал Горилл.
##
## Фаза 1: четыре пушки-турели по краю тарелки (их надо взорвать). Пока они целы,
## реактор в центре закрыт синим щитом.
## Фаза 2: щит падает, реактор открыт. Флагман злится: кольца снарядов,
## зелёный мега-лазер (сначала тонкая красная линия — успей улететь с неё),
## притягивающий луч и вызов разведчиков.

const SIZE := 13.0

static var _scene: PackedScene

var level: Node
var hp := 1.0
var max_hp := 1.0
var intro := true
var dead := false
var t := 0.0
var attack_t := 3.0
var move := ""
var move_t := 0.0
var _laser_y := 0.0
var _laser_line: MeshInstance3D
var _laser_beam: MeshInstance3D
var _pull := false
var pods: Array = []        # [{node, hp, max, alive, off}]
var core_hp := 1.0
var core_max := 1.0
var core: Node3D
var shield: MeshInstance3D
var disc: Node3D
var boss_y := 4.5
var _pattern := 0
var _flash_mat: StandardMaterial3D
var _death_t := -1.0


func _ready() -> void:
	_flash_mat = Models.glow(Color(1, 1, 1), 2.5)
	if _scene == null:
		_scene = load("res://assets/models/space/flagship.glb")
	var k := float(Game.diff().boss_hp) * (1.0 + 0.45 * (Game.players.size() - 1))
	disc = Node3D.new()
	add_child(disc)
	disc.position = Vector3(0, 0, -5.0)
	disc.rotation.x = 0.42
	var m: Node3D = _scene.instantiate()
	disc.add_child(m)
	m.scale = Vector3.ONE * SIZE
	m.name = "hull"
	# огни по краю тарелки
	for i in 16:
		var a := i * TAU / 16.0
		Models.sph(m, 0.012, Vector3(cos(a) * 0.49, -0.04, sin(a) * 0.49), Models.glow(Color("7dff6a") if i % 2 else Color("ff4fb0"), 5.0))
	# командир в стеклянном куполе
	var cmd := Node3D.new()
	disc.add_child(cmd)
	cmd.position = Vector3(0, SIZE * 0.17, 0)
	var d: Dictionary = (Monkey.RIGS["boss"] as Dictionary).duplicate()
	d["id"] = "boss"
	d["scale"] = 0.75
	var cp := MechRig.build(cmd, d)
	cmd.set_meta("rig", cp.mech)
	Models.sph(cmd, 1.5, Vector3(0, 1.3, 0), Models.glow(Color(0.5, 0.9, 1.0, 0.16), 0.5))
	disc.set_meta("cmd", cmd)
	# реактор (в плоскости, где летают корабли) и его щит
	core = Node3D.new()
	add_child(core)
	core.position = Vector3(-3.4, -0.6, 0)
	var glow_ball := Models.sph(core, 0.75, Vector3.ZERO, Models.glow(Color("4aff3a"), 2.2))
	Models.sph(glow_ball, 0.42, Vector3.ZERO, Models.glow(Color("eaffd0"), 5.0))
	var housing := MeshInstance3D.new()
	var tmh := TorusMesh.new()
	tmh.inner_radius = 0.8
	tmh.outer_radius = 1.15
	housing.mesh = tmh
	housing.material_override = Models.mat(Color("5a5f6e"), 0.9, 0.3)
	housing.rotation.x = PI / 2
	core.add_child(housing)
	for i in 6:
		var a := i * TAU / 6.0
		Models.box(core, Vector3(0.18, 0.5, 0.3), Vector3(cos(a) * 1.15, sin(a) * 1.15, 0), Models.mat(Color("3a3e4a"), 0.9, 0.3), Vector3(0, 0, a + PI / 2))
	shield = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.6
	sm.height = 3.2
	shield.mesh = sm
	shield.material_override = Models.glow(Color(0.3, 0.6, 1.0, 0.35), 1.5)
	core.add_child(shield)
	core_max = 900.0 * k
	core_hp = core_max
	# четыре турели по краю
	for off in [Vector3(-5.4, 1.4, 0), Vector3(-5.6, -1.8, 0), Vector3(-3.0, 3.4, 0), Vector3(-2.6, -3.6, 0)]:
		var p := Node3D.new()
		add_child(p)
		p.position = off
		Models.cyl(p, 0.75, 0.45, Vector3(0.45, 0, -0.2), Models.mat(Color("3a3444"), 0.8, 0.3), Vector3(0, 0, PI / 2), 0.1)
		Models.sph(p, 0.62, Vector3(0, 0, -0.1), Models.mat(Color("6a6f7e"), 0.9, 0.28))
		Models.sph(p, 0.26, Vector3(-0.35, 0.05, 0.3), Models.glow(Color("ff5a1a"), 5.0))
		for sd in [-1, 1]:
			Models.cyl(p, 0.1, 1.1, Vector3(-0.75, sd * 0.22, 0), Models.mat(Color("2a2834"), 0.9, 0.3), Vector3(0, 0, PI / 2), 0.0)
		var mk := Label3D.new()
		mk.text = "◎"
		mk.font_size = 96
		mk.pixel_size = 0.01
		mk.modulate = Color("ffe14a")
		mk.outline_size = 12
		mk.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		mk.no_depth_test = true
		mk.position = Vector3(0, 1.0, 0)
		p.add_child(mk)
		var pm := 120.0 * k
		pods.append({"node": p, "hp": pm, "max": pm, "alive": true})
	max_hp = core_max
	for pd in pods:
		max_hp += float(pd.max)
	hp = max_hp


func pods_alive() -> int:
	var n := 0
	for p in pods:
		if p.alive:
			n += 1
	return n


func is_dead() -> bool:
	return dead


## Цели для снарядов: живые турели, а когда их нет — реактор.
func targets() -> Array:
	var out := []
	for p in pods:
		if p.alive:
			out.append({"pos": (p.node as Node3D).global_position, "r": 0.75, "pod": p})
	out.append({"pos": core.global_position, "r": 1.6 if pods_alive() > 0 else 1.1, "pod": null})
	return out


func take_damage(d: float, pod, from: Node) -> void:
	if intro or dead:
		return
	if pod == null:
		if pods_alive() > 0:
			Fx.spark(level, core.global_position + Vector3(-1.4, randf_range(-0.6, 0.6), 0), Color("6ab0ff"), 0.8)
			return
		core_hp -= d
		_flash(core)
		if core_hp <= 0.0:
			core_hp = 0.0
			_die()
	else:
		pod.hp -= d
		_flash(pod.node)
		if pod.hp <= 0.0 and pod.alive:
			pod.alive = false
			var p: Vector3 = (pod.node as Node3D).global_position
			Fx.explosion(level, p, 2.4, false)
			Sfx.play("boom", 0.0)
			level.shake(0.5)
			(pod.node as Node3D).visible = false
			level.on_pod_destroyed(self, from)
			if pods_alive() == 0:
				shield.visible = false
				level.hud.banner("ЩИТ РЕАКТОРА СНЯТ!\nБЕЙ В ЗЕЛЁНОЕ ЯДРО!", 2.5)
				Sfx.play("roar", 0.0)
				attack_t = 1.5
	hp = maxf(0.0, core_hp)
	for p in pods:
		hp += maxf(0.0, float(p.hp))


func _flash(n: Node3D) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_overlay = _flash_mat
	get_tree().create_timer(0.06).timeout.connect(func():
		if is_instance_valid(n):
			for mi in n.find_children("*", "MeshInstance3D", true, false):
				(mi as MeshInstance3D).material_overlay = null)


func _die() -> void:
	dead = true
	_death_t = 0.0
	_end_laser()
	_pull = false
	level.on_flagship_dead(self)


func _physics_process(dt: float) -> void:
	t += dt
	var cmd: Node3D = disc.get_meta("cmd")
	(cmd.get_meta("rig") as MechRig).pose("laugh" if move in ["ring", "summon"] else "idle", t, 0.5)
	(disc.get_node("hull") as Node3D).rotation.y += dt * 0.25
	if _death_t >= 0.0:
		_death_t += dt
		position.y -= dt * 1.2
		rotation.z += dt * 0.15
		if int(_death_t * 8.0) != int((_death_t - dt) * 8.0):
			Fx.explosion(level, global_position + Vector3(randf_range(-6, 2), randf_range(-3, 3), randf_range(-2, 1)), randf_range(1.5, 3.0), false)
			Sfx.play("boom", 0.2, -3.0)
		return
	if intro:
		position.x = move_toward(position.x, level.cam_x + 9.5, 8.0 * dt)
		return
	position.y = boss_y + sin(t * 0.6) * 1.2
	position.x = level.cam_x + 9.5
	shield.rotation.y += dt
	(core.get_child(0) as Node3D).scale = Vector3.ONE * (1.0 + sin(t * 6.0) * 0.06)
	var angry := pods_alive() == 0
	var dm := float(Game.diff().enemy_dmg)
	if move == "":
		attack_t -= dt * float(Game.diff().aggr) * (1.25 if angry else 1.0)
		# турели постреливают сами по себе
		for p in pods:
			if p.alive and randf() < dt * 0.35 * float(Game.diff().aggr):
				var from: Vector3 = (p.node as Node3D).global_position
				var h: Node3D = level.nearest_ship(from)
				if h:
					var dir := (h.global_position - from).normalized()
					level.shoot(from + dir, dir * 7.0, 1, 7.0 * dm, Color("ffa040"), self)
		if attack_t <= 0.0:
			var list := ["ring", "aimed", "laser", "summon"] if not angry else ["ring", "laser", "tractor", "ring", "laser", "summon"]
			move = list[_pattern % list.size()]
			_pattern += 1
			move_t = 0.0
			_start(move)
		return
	move_t += dt
	match move:
		"ring":
			var waves := 3 if angry else 2
			if int(move_t / 0.6) != int((move_t - dt) / 0.6) and move_t < 0.6 * waves + 0.1:
				var n := 16 if angry else 12
				var rot := move_t * 0.7
				for i in n:
					var a := rot + i * TAU / n
					var dir := Vector3(cos(a), sin(a), 0)
					level.shoot(core.global_position + dir * 1.4, dir * 5.5, 1, 7.0 * dm, Color("c07aff"), self)
				Sfx.play("energy", 0.1, -6.0)
			if move_t > 0.6 * waves + 0.8:
				_end()
		"aimed":
			if int(move_t / 0.35) != int((move_t - dt) / 0.35) and move_t < 2.0:
				for p in pods:
					if p.alive:
						var from: Vector3 = (p.node as Node3D).global_position
						var h: Node3D = level.nearest_ship(from)
						if h:
							var dir := (h.global_position - from).normalized()
							level.shoot(from + dir, dir * 8.5, 1, 7.0 * dm, Color("ffa040"), self)
			if move_t > 2.4:
				_end()
		"laser":
			if move_t < 1.2:
				var h: Node3D = level.nearest_ship(core.global_position)
				if h and move_t < 0.6:
					_laser_y = lerpf(_laser_y, h.global_position.y, minf(1.0, dt * 4.0))
				_place_line(_laser_line, _laser_y, 0.05 + move_t * 0.04)
			elif move_t < 2.2:
				if _laser_beam == null:
					_laser_beam = _bar(Color(0.4, 1.0, 0.3, 0.9), 4.0)
					Sfx.play("boom", 0.0, -2.0)
					level.shake(0.4)
					if _laser_line:
						_laser_line.queue_free()
						_laser_line = null
				_place_line(_laser_beam, _laser_y, 0.9 + sin(move_t * 40.0) * 0.1)
				level.laser_row(_laser_y, 0.8, 16.0 * dm)
			else:
				_end()
		"summon":
			if move_t > 0.5 and move_t - dt <= 0.5:
				for i in 2 + Game.players.size():
					level.spawn_foe("scout", core.global_position + Vector3(-1.0, (i - 1.5) * 1.6, 0), {"vel": Vector3(-4.5, 0, 0), "phase": i * 1.2})
				Sfx.play("monkey", 0.1)
			if move_t > 1.4:
				_end()
		"tractor":
			_pull = move_t < 3.0
			if _pull:
				if int(move_t * 10.0) % 2 == 0:
					Fx.particles(level, core.global_position + Vector3(randf_range(-9, -2), randf_range(-4, 4), 0), Color("aef0ff"), 2, 3.0, 0.5, 0.08, 0.0)
				if int(move_t / 0.9) != int((move_t - dt) / 0.9):
					for i in 10:
						var a := move_t + i * TAU / 10.0
						var dir := Vector3(cos(a), sin(a), 0)
						level.shoot(core.global_position + dir * 1.4, dir * 4.5, 1, 7.0 * dm, Color("c07aff"), self)
			else:
				_end()


func _start(m: String) -> void:
	match m:
		"laser":
			var h: Node3D = level.nearest_ship(core.global_position)
			_laser_y = h.global_position.y if h else 4.0
			_laser_line = _bar(Color(1, 0.2, 0.2, 0.6), 2.0)
			Fx.text(level, core.global_position + Vector3(-2, 2.2, 0), "ЛАЗЕР!", Color("ff5a5a"), 80, 0.8)
		"tractor":
			Fx.text(level, core.global_position + Vector3(-2, 2.2, 0), "ПРИТЯГИВАЮЩИЙ ЛУЧ!", Color("aef0ff"), 72, 1.0)
			Sfx.play("energy", 0.0)
		"summon":
			Fx.text(level, core.global_position + Vector3(-2, 2.2, 0), "В АТАКУ, МАРТЫШКИ!", Color("ff7a3a"), 72, 1.0)
			Sfx.play("roar", 0.1, -4.0)


func _end() -> void:
	_end_laser()
	_pull = false
	move = ""
	attack_t = randf_range(1.6, 2.6)


func _end_laser() -> void:
	for b in [_laser_line, _laser_beam]:
		if b and is_instance_valid(b):
			b.queue_free()
	_laser_line = null
	_laser_beam = null


func pulling() -> bool:
	return _pull


func _bar(c: Color, energy: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1, 1, 0.3)
	m.mesh = bm
	m.material_override = Models.glow(c, energy)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level.add_child(m)
	return m


func _place_line(m: MeshInstance3D, y: float, thick: float) -> void:
	if m == null:
		return
	var x1: float = core.global_position.x - 1.0
	var x0: float = level.cam_x - 13.0
	m.global_position = Vector3((x0 + x1) * 0.5, y, 0.2)
	m.scale = Vector3(x1 - x0, thick, 1)
