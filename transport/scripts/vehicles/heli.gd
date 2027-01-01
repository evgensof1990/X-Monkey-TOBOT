class_name Heli
extends Vehicle
## Вертолёт с магнитом на тросе: можно поднять любую машину, лодку или даже самолёт.

var rotor: Node3D
var load_v: Vehicle = null
var rope: MeshInstance3D
var magnet: MeshInstance3D
var active := false
var grounded := false
var _spin := 0.0
var _k := 0.0          # обороты
var skirt: CollisionShape3D
const ROPE := 7.0


func _ready() -> void:
	kind = "heli"
	title = "Вертолёт"
	mass = 4500.0
	toughness = 1.8
	model = CarSkin.load_model(self, "griffon", 15.0, true, false)
	meshes = model.meshes
	size = Vector3(3.0, 4.2, 13.0)
	cam = [17.0, 5.0, 2.0]
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, 1.6, 0)
	linear_damp = 0.0
	angular_damp = 1.5
	Kit.col_box(self, Vector3(2.5, 2.3, 6.4), Vector3(0, 1.75, -1.6))
	Kit.col_box(self, Vector3(0.6, 0.8, 7.0), Vector3(0, 2.4, 5.0))
	skirt = Kit.col_box(self, Vector3(2.5, 0.6, 4.6), Vector3(0, 0.3, -1.4))
	rotor = (model.inst as Node3D).find_child("rotor", true, false)
	rope = Kit.cyl(self, 0.03, 1.0, Vector3.ZERO, Kit.mat(Color(0.05, 0.05, 0.05), 0.8))
	rope.top_level = true
	magnet = Kit.cyl(self, 0.55, 0.3, Vector3.ZERO, Kit.mat(Color(0.7, 0.1, 0.05), 0.4, 0.6))
	magnet.top_level = true
	rope.visible = false
	magnet.visible = false
	setup_common()


func hint() -> String:
	if load_v:
		return "X — отпустить груз"
	var v := _below()
	return "X — поднять магнитом: %s" % v.title if v else "X — магнит (зависни над машиной)"


func enter(p: Node) -> void:
	super.enter(p)
	active = true


func _hook() -> Vector3:
	return global_position + global_basis * Vector3(0, 0.5, -1.0)


func _below() -> Vehicle:
	var best: Vehicle = null
	var bd := 1e9
	var h := _hook()
	for r in get_tree().get_nodes_in_group("rides"):
		if r is Vehicle and r != self and r.carrier == null and r.mass < 30000.0:
			var d: Vector3 = r.global_position - h
			var side := Vector2(d.x, d.z).length()
			if d.y < -1.0 and d.y > -16.0 and side < 5.0 + r.size.x * 0.3 and side < bd:
				bd = side
				best = r
	return best


func drive(dt: float) -> void:
	if driver == null:
		if active and linear_velocity.length() < 0.5 and _touch():
			active = false
		if load_v and not active:
			load_v = null
	if bool(ctl.get("act_just", false)):
		if load_v:
			load_v = null
			Snd.at("servo", global_position, 0.0)
		else:
			load_v = _below()
			if load_v:
				Snd.at("hit", load_v.global_position, 0.0, 0.7)
				load_v.sleeping = false
				load_v.last_driver = driver
				if load_v is Boat:
					(load_v as Boat).moored = false
				if load_v is Airplane and (load_v as Airplane).route:
					load_v = null
				elif Game.world:
					Game.world.on_lifted(self, load_v)
	var dead := damage >= 100.0 or flood > 0.2
	_k = move_toward(_k, 1.0 if driver and not dead else (0.45 if active and not dead else 0.0), dt * 0.5)
	engine_sound("rotor", 0.55 + _k * 0.5, _k * 0.8, 20.0)
	grounded = _touch()
	if _k > 0.3 and not dead:
		var yaw := global_rotation.y
		var F := Basis(Vector3.UP, yaw)
		var st := float(ctl.get("steer", 0.0))
		var pi := float(ctl.get("pitch", 0.0))
		var up := float(ctl.get("gas", 0.0)) - float(ctl.get("brake", 0.0))
		if driver == null:
			up = -0.35
		var turn := float(ctl.get("yaw", 0.0)) + st * 0.55
		var want := F * Vector3(st * 12.0, 0, pi * 34.0)     # стик от себя — вперёд
		if grounded:
			want *= 0.1
		want.y = up * 9.0
		if global_position.y > 300.0:
			want.y = minf(want.y, 0.0)
		if global_position.length() > 1400.0:
			want = -global_position.normalized() * 20.0
		var acc := (want - linear_velocity) * 1.1
		acc = acc.limit_length(11.0)
		var lift := (_k - 0.3) / 0.7
		apply_central_force((Vector3.UP * 9.8 + acc) * mass * lift)
		var tilt := F.inverse() * acc
		var tb := Basis(Vector3.UP, yaw) * Basis.from_euler(Vector3(clampf(tilt.z * 0.035, -0.4, 0.4), 0, clampf(-tilt.x * 0.035, -0.4, 0.4)))
		if grounded:
			tb = Basis(Vector3.UP, yaw)
		var e := (tb * global_basis.inverse()).get_rotation_quaternion()
		var w := e.get_axis() * wrapf(e.get_angle(), -PI, PI) * 4.0 if e.get_angle() > 0.001 else Vector3.ZERO
		w.y = -turn * 1.5
		angular_velocity = angular_velocity.lerp(w, 1.0 - exp(-5.0 * dt))
	_rope(dt)


func _touch() -> bool:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.5, global_position + Vector3.DOWN * 0.5)
	q.exclude = [get_rid()]
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _rope(_dt: float) -> void:
	if load_v and (not is_instance_valid(load_v) or load_v.carrier != null):
		load_v = null
	if load_v == null:
		return
	var h := _hook()
	var lp := load_v.global_position + load_v.global_basis.y * load_v.size.y
	var d := h - lp
	var L := d.length()
	if L > 45.0:
		load_v = null
		return
	# машина висит; вес берёт на себя трос, вертолёт чувствует часть
	var m := load_v.mass
	if load_v.in_water:
		load_v.flood = maxf(0.0, load_v.flood - 0.004)
		load_v.sunk = false
	var n := d / L
	var rv := load_v.linear_velocity - linear_velocity
	var f := clampf((L - ROPE) * m * 9.0 + rv.dot(n) * -m * 4.0 + m * 9.8 * clampf(L - ROPE + 1.0, 0.0, 1.0), 0.0, m * 30.0)
	load_v.apply_force(n * f, lp - load_v.global_position)
	load_v.apply_central_force(-Vector3(rv.x, 0, rv.z) * m * 0.9)
	load_v.apply_torque(-load_v.angular_velocity * m * 1.2)
	apply_central_force(-n * minf(f, mass * 2.5) * 0.25)


func _process(dt: float) -> void:
	_spin += dt * _k * 26.0
	if rotor:
		rotor.rotation.y = _spin
	var on := load_v != null and is_instance_valid(load_v)
	rope.visible = on
	magnet.visible = on
	if on:
		var a := _hook()
		var b := load_v.global_position + load_v.global_basis.y * load_v.size.y
		var d := b - a
		var y := d.normalized()
		var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
		rope.global_transform = Transform3D(Basis(x, y * d.length(), x.cross(y)), (a + b) * 0.5)
		magnet.global_position = b


func _horn_sound() -> String:
	return "beep"
