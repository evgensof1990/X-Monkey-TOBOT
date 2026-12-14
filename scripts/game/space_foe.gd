class_name SpaceFoe
extends Node3D
## Враги уровня 4 «Звёздная погоня».
## * scout     — зелёная тарелка-разведчик, летит волной, иногда стреляет;
## * gunner    — большая красная тарелка: зависает и бьёт веером;
## * carrier   — тарелка-похититель тащит лучом капсулу с энергокристаллом;
## * mine      — космическая мина с шипами, медленно тянется к кораблю;
## * rock      — астероид (большой раскалывается на два маленьких);
## * jet       — обезьяна с ракетным ранцем кидает бананы-бомбы;
## * generator — генератор щита флагмана (цель задания).

static var _saucer: PackedScene
static var _rock_mesh: Mesh

var level: Node
var kind := "scout"
var hp := 3.0
var max_hp := 3.0
var radius := 0.7
var t := 0.0
var points := 100
var contact_dmg := 10.0
var vel := Vector3.ZERO
var base_y := 4.0
var phase := 0.0
var fire_t := 2.0
var model: Node3D
var capsule: Node3D
var beam: MeshInstance3D
var flash_t := 0.0
var dead := false
var parts := {}
var _meshes: Array = []
var _flash_mat: StandardMaterial3D


static func saucer_scene() -> PackedScene:
	if _saucer == null:
		_saucer = load("res://assets/models/space/saucer.glb")
	return _saucer


static func rock_mesh() -> Mesh:
	if _rock_mesh == null:
		var rock := SphereMesh.new()
		rock.radius = 1.0
		rock.height = 2.0
		rock.radial_segments = 12
		rock.rings = 8
		var arr := rock.get_mesh_arrays()
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var fn := FastNoiseLite.new()
		fn.frequency = 1.1
		for i in verts.size():
			verts[i] = verts[i] * (1.0 + fn.get_noise_3dv(verts[i] * 1.7) * 0.4)
		arr[Mesh.ARRAY_VERTEX] = verts
		arr[Mesh.ARRAY_NORMAL] = null
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var st := SurfaceTool.new()
		st.create_from(am, 0)
		st.deindex()
		st.generate_normals()
		_rock_mesh = st.commit()
	return _rock_mesh


func setup(k: String, opts: Dictionary = {}) -> void:
	kind = k
	phase = float(opts.get("phase", randf() * TAU))
	var hpk: float = float(Game.diff().enemy_hp)
	match kind:
		"scout":
			hp = 3.0; radius = 0.75; points = 150
		"gunner":
			hp = 14.0; radius = 1.2; points = 600; contact_dmg = 14.0
		"carrier":
			hp = 6.0; radius = 1.0; points = 400
		"mine":
			hp = 2.0; radius = 0.6; points = 100; contact_dmg = 14.0
		"rock":
			hp = 9.0 if not opts.get("small", false) else 2.5
			radius = 1.3 if not opts.get("small", false) else 0.6
			points = 200; contact_dmg = 10.0
		"jet":
			hp = 5.0; radius = 0.8; points = 300
		"generator":
			hp = 40.0; radius = 1.5; points = 2000; contact_dmg = 12.0
	hp *= hpk
	max_hp = hp
	vel = opts.get("vel", Vector3(-3.0, 0, 0))


func _ready() -> void:
	_flash_mat = Models.glow(Color(1, 1, 1), 2.5)
	model = Node3D.new()
	add_child(model)
	base_y = position.y
	match kind:
		"scout", "gunner", "carrier":
			var s: Node3D = saucer_scene().instantiate()
			model.add_child(s)
			var sc := {"scout": 1.4, "gunner": 2.4, "carrier": 2.0}[kind] as float
			s.scale = Vector3.ONE * sc
			model.rotation.x = 0.45
			if kind == "gunner":
				# красный обод — сразу видно, что эта тарелка опасная
				var ring := MeshInstance3D.new()
				var tm := TorusMesh.new()
				tm.inner_radius = 1.08
				tm.outer_radius = 1.2
				ring.mesh = tm
				ring.material_override = Models.glow(Color("ff3a3a"), 3.0)
				ring.scale = Vector3(1, 0.5, 1)
				model.add_child(ring)
			if kind == "carrier":
				capsule = Node3D.new()
				add_child(capsule)
				capsule.position = Vector3(0, -2.0, 0)
				Models.cap(capsule, 0.32, 1.0, Vector3.ZERO, Models.mat(Color("e8ecf2"), 0.8, 0.2), Vector3(0, 0, PI / 2))
				Models.sph(capsule, 0.3, Vector3.ZERO, Models.glow(Color("5affd0"), 4.0), Vector3(1.4, 0.9, 0.9))
				beam = MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.35
				cm.bottom_radius = 0.75
				cm.height = 1.7
				beam.mesh = cm
				beam.material_override = Models.glow(Color(1.0, 0.95, 0.4, 0.35), 2.0)
				beam.position = Vector3(0, -1.05, 0)
				beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(beam)
		"mine":
			var core := Models.sph(model, 0.42, Vector3.ZERO, Models.mat(Color("2a2434"), 0.8, 0.3))
			for i in 8:
				var d := Vector3(cos(i * TAU / 8.0), sin(i * TAU / 8.0), (i % 2) * 0.6 - 0.3).normalized()
				var sp := Models.cyl(core, 0.06, 0.5, d * 0.5, Models.mat(Color("8a8f9c"), 0.9, 0.3), Vector3.ZERO, 0.0)
				sp.look_at_from_position(d * 0.5, d * 2.0, Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT)
				sp.rotate_object_local(Vector3.RIGHT, PI / 2)
			parts["light"] = Models.sph(core, 0.14, Vector3(0, 0, 0.38), Models.glow(Color("ff3030"), 5.0))
		"rock":
			var m := MeshInstance3D.new()
			m.mesh = rock_mesh()
			m.material_override = Models.mat(Color("6a6070"), 0.1, 0.85)
			m.scale = Vector3.ONE * radius * Vector3(1.1, 0.9, 1.0)
			model.add_child(m)
		"jet":
			var d: Dictionary = (Monkey.RIGS["jet"] as Dictionary).duplicate()
			d["id"] = "jet"
			d["scale"] = 0.7
			parts = MechRig.build(model, d)
			model.rotation.y = -PI / 2
			var pack := Node3D.new()
			pack.position = Vector3(0, 0.95, -0.24)
			model.add_child(pack)
			Models.box(pack, Vector3(0.42, 0.42, 0.2), Vector3.ZERO, Models.mat(Color("6b6f7c"), 0.7, 0.35))
			for sd in [-1, 1]:
				Models.sph(pack, 0.08, Vector3(0.15 * sd, -0.32, -0.1), Models.glow(Color("ffa030"), 5.0), Vector3(1, 3.0, 1))
			# стеклянный шлем — обезьяна в открытом космосе
			Models.sph(model, 0.42, Vector3(0, 1.62, 0.05), Models.glow(Color(0.6, 0.9, 1.0, 0.18), 0.6))
		"generator":
			var core := Models.sph(model, 0.9, Vector3.ZERO, Models.mat(Color("3a4258"), 0.9, 0.3))
			Models.sph(core, 0.55, Vector3(0, 0, 0.55), Models.glow(Color("3ab0ff"), 4.0))
			for sd in [-1, 1]:
				Models.box(core, Vector3(1.6, 0.05, 0.8), Vector3(1.7 * sd, 0, 0), Models.mat(Color("2a4a9a"), 0.6, 0.3))
				Models.cyl(core, 0.06, 0.8, Vector3(1.0 * sd, 0, 0), Models.mat(Color("8a8f9c"), 0.9, 0.3), Vector3(0, 0, PI / 2), 0.0)
			var sh := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 1.55
			tm.outer_radius = 1.68
			sh.mesh = tm
			sh.material_override = Models.glow(Color(0.3, 0.7, 1.0, 0.7), 3.0)
			sh.rotation.x = PI / 2
			model.add_child(sh)
			parts["ring"] = sh
			# метка-прицел: эту цель надо взорвать
			var mark := Label3D.new()
			mark.text = "◎ ЦЕЛЬ"
			mark.font_size = 64
			mark.pixel_size = 0.01
			mark.outline_size = 16
			mark.modulate = Color("ffe14a")
			mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			mark.no_depth_test = true
			mark.position = Vector3(0, 2.4, 0)
			add_child(mark)
	_collect(model)


func _collect(n: Node) -> void:
	if n is MeshInstance3D:
		_meshes.append(n)
	for c in n.get_children():
		_collect(c)


func is_dead() -> bool:
	return dead


func _physics_process(dt: float) -> void:
	if dead:
		return
	t += dt
	fire_t -= dt
	var dm := float(Game.diff().enemy_dmg)
	match kind:
		"scout":
			position.x += vel.x * dt
			position.y = base_y + sin(t * 2.2 + phase) * 1.4
			model.rotation.y += dt * 3.0
			if fire_t <= 0.0 and _on_screen():
				fire_t = randf_range(2.6, 4.2) / float(Game.diff().aggr)
				_aim_shot(6.5, Color("7dff6a"), 7.0)
		"gunner":
			var goal_x: float = level.cam_x + 7.5
			if t < 9.0:
				position.x = move_toward(position.x, goal_x, 6.0 * dt) if position.x > goal_x else position.x + level.scroll * dt
			else:
				position.x += -6.0 * dt
			position.y = base_y + sin(t * 1.2 + phase) * 1.8
			model.rotation.y += dt * 1.5
			if fire_t <= 0.0 and _on_screen():
				fire_t = randf_range(1.8, 2.6) / float(Game.diff().aggr)
				for a in [-0.35, -0.17, 0.0, 0.17, 0.35]:
					var dir := Vector3(-cos(a), sin(a), 0)
					level.shoot(global_position + dir * 1.2, dir * 7.0, 1, 8.0 * dm, Color("ff5a3a"), self)
				Sfx.play("energy", 0.2, -10.0)
		"carrier":
			position.x += vel.x * dt
			position.y = base_y + sin(t * 1.4 + phase) * 0.8
			model.rotation.y += dt * 2.0
			if capsule:
				capsule.rotation.z = sin(t * 3.0) * 0.3
		"mine":
			var h: Node3D = level.nearest_ship(global_position)
			var v := vel
			if h and h.global_position.distance_to(global_position) < 6.0:
				v += (h.global_position - global_position).normalized() * 2.2
			position += v * dt
			model.rotation.z += dt * 1.2
			(parts.light as Node3D).visible = int(t * 4.0) % 2 == 0
		"rock":
			position += vel * dt
			model.rotation += Vector3(0.6, 0.9, 0.3) * dt
		"jet":
			var goal_x: float = level.cam_x + 5.0 + sin(phase) * 2.0
			position.x = move_toward(position.x, goal_x, 5.0 * dt) if t < 10.0 else position.x - 7.0 * dt
			position.y = base_y + sin(t * 1.7 + phase) * 1.6
			(parts.mech as MechRig).pose("fall", t, 0.5)
			if fire_t <= 0.0 and _on_screen():
				fire_t = randf_range(2.2, 3.2) / float(Game.diff().aggr)
				_aim_shot(7.5, Color("ffe14a"), 8.0, true)
		"generator":
			position.y = base_y + sin(t * 0.9) * 0.4
			(parts.ring as Node3D).rotation.z += dt * 2.0
			if fire_t <= 0.0 and _on_screen():
				fire_t = randf_range(1.6, 2.4) / float(Game.diff().aggr)
				for i in 8:
					var a := i * TAU / 8.0 + t
					level.shoot(global_position, Vector3(cos(a), sin(a), 0) * 5.0, 1, 7.0 * dm, Color("5ab0ff"), self)
	if flash_t > 0.0:
		flash_t -= dt
		if flash_t <= 0.0:
			for m in _meshes:
				(m as MeshInstance3D).material_overlay = null
	# улетел за левый край — больше не нужен
	if position.x < level.cam_x - 16.0 or position.y < -6.0 or position.y > 16.0:
		if kind == "carrier" and capsule:
			level.capsule_lost()
		level.remove_foe(self)
		queue_free()


func _on_screen() -> bool:
	var r: Rect2 = level.play_rect()
	return position.x < r.end.x + 1.0 and position.x > r.position.x


func _aim_shot(speed: float, col: Color, dmg: float, banana: bool = false) -> void:
	var h: Node3D = level.nearest_ship(global_position)
	if h == null:
		return
	var dir := (h.global_position - global_position).normalized()
	level.shoot(global_position + dir * radius, dir * speed, 1, dmg * float(Game.diff().enemy_dmg), col, self, banana)


func take_damage(d: float, from: Node) -> void:
	if dead:
		return
	hp -= d
	flash_t = 0.06
	for m in _meshes:
		(m as MeshInstance3D).material_overlay = _flash_mat
	if hp <= 0.0:
		die(from)


func die(from: Node) -> void:
	if dead:
		return
	dead = true
	var p := global_position
	Fx.explosion(level, p, radius * 1.6, false)
	Sfx.play("boom", 0.15, -4.0 if kind != "generator" else 0.0)
	if kind == "rock" and radius > 1.0:
		for s in [-1, 1]:
			level.spawn_foe("rock", p + Vector3(0, s * 0.6, 0), {"small": true, "vel": Vector3(-2.0 + randf(), s * 2.0, 0)})
	if kind == "carrier" and capsule:
		level.drop_capsule(capsule.global_position)
		capsule.queue_free()
		capsule = null
	if beam:
		beam.queue_free()
	level.on_foe_killed(self, from)
	queue_free()
