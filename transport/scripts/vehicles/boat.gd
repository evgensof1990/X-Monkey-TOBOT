class_name Boat
extends Vehicle
## Катер, паром с рампой для машин и подводная лодка.

var moored := true
var moor := Vector3.ZERO
var moor_yaw := 0.0
var draft := 0.5            # осадка
var pts: Array[Vector3] = []
var thrust := 8.0
var vmax := 22.0
var turn := 0.9
var ramp := 1.0
var ramp_to := 1.0
var _ramp_node: Node3D
var _ramp_col: CollisionShape3D
var depth_to := 0.0          # подлодка: на сколько погрузиться
var _wake: Array[CPUParticles3D] = []


static func make(k: String) -> Boat:
	var b := Boat.new()
	b.kind = k
	return b


func _ready() -> void:
	linear_damp = 0.0
	angular_damp = 0.4
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	match kind:
		"speedboat": _speedboat()
		"ferry": _ferry()
		"sub": _sub()
	for x in [-0.4, 0.4]:
		for z in [-0.42, 0.0, 0.42]:
			pts.append(Vector3(x * size.x, 0, z * size.z))
	moor = global_position
	moor_yaw = global_rotation.y
	for s in [-1.0, 1.0]:
		var p := Fx.make(self, "wet", 48, 1.2, 0.9 if kind != "ferry" else 2.4, Color(0.92, 0.97, 1.0, 0.32))
		p.position = Vector3(s * size.x * 0.35, 0.3, size.z * 0.48)
		p.direction = Vector3(s * 0.4, 0.5, 1)
		p.spread = 20
		p.initial_velocity_min = 1.0
		p.initial_velocity_max = 3.0
		p.gravity = Vector3(0, -2, 0)
		_wake.append(p)
	setup_common()


func _speedboat() -> void:
	title = "Катер"
	mass = 1400.0
	size = Vector3(2.5, 1.7, 7.0)
	cam = [9.0, 3.2, 1.4]
	thrust = 14.0
	vmax = 30.0
	turn = 1.25
	draft = 0.45
	center_of_mass = Vector3(0, 0.1, 0.5)
	var hull := Kit.mat(Color(0.82, 0.83, 0.82), 0.16, 0.0)
	var red := Kit.mat(Color(0.55, 0.05, 0.04), 0.2, 0.2)
	var wood := Kit.tmat("bark", Color(1.1, 0.78, 0.55), 1.0, 0.35)
	Kit.mesh(self, Kit.loft([[-3.6, 0.12, 0.3, 1.0, 2.0], [-2.9, 1.15, 0.85, 0.72, 2.2], [-1.6, 2.15, 1.15, 0.5, 2.6], [0.5, 2.5, 1.25, 0.4, 3.0], [3.3, 2.35, 1.2, 0.42, 3.4]], 28), hull)
	Kit.mesh(self, Kit.loft([[-3.45, 0.2, 0.2, 0.98, 2.0], [-2.8, 1.2, 0.3, 0.9, 2.4], [-1.6, 2.2, 0.3, 0.84, 2.8], [0.5, 2.54, 0.3, 0.78, 3.0], [3.32, 2.38, 0.3, 0.78, 3.4]], 28), red)
	Kit.box(self, Vector3(1.9, 0.1, 3.3), Vector3(0, 1.0, 1.4), wood)
	Kit.box(self, Vector3(1.75, 0.55, 0.06), Vector3(0, 1.45, -0.6), Kit.glass(), Vector3(0.6, 0, 0))
	for s in [-0.5, 0.5]:
		Kit.box(self, Vector3(0.7, 0.3, 0.7), Vector3(s, 1.2, 0.7), hull)
		Kit.box(self, Vector3(0.7, 0.6, 0.16), Vector3(s, 1.5, 1.05), hull, Vector3(-0.15, 0, 0))
	Kit.box(self, Vector3(1.9, 0.3, 0.7), Vector3(0, 1.2, 2.5), red)
	Kit.box(self, Vector3(0.5, 0.9, 0.5), Vector3(0, 1.2, 3.5), Kit.mat(Color(0.06, 0.06, 0.07), 0.3, 0.3))
	Kit.cyl(self, 0.03, 0.8, Vector3(0, 1.5, 3.0), Kit.mat(Color(0.8, 0.8, 0.8), 0.2, 0.9))
	Kit.col_box(self, Vector3(2.3, 1.1, 5.2), Vector3(0, 0.5, 0.8))
	Kit.col_box(self, Vector3(1.3, 0.8, 1.6), Vector3(0, 0.7, -2.5))


func _ferry() -> void:
	title = "Паром"
	mass = 160000.0
	toughness = 6.0
	size = Vector3(14, 9, 46)
	cam = [46.0, 17.0, 6.0]
	thrust = 1.6
	vmax = 11.0
	turn = 0.16
	draft = 2.6
	center_of_mass = Vector3(0, 0.2, 0)
	var hull := Kit.mat(Color(0.04, 0.14, 0.28), 0.4, 0.2)
	var white := Kit.mat(Color(0.84, 0.84, 0.82), 0.45, 0.05)
	var deck := Kit.tmat("asphalt", Color(1.5, 1.7, 1.6), 0.3, 0.8)
	# палуба на 2.6 м выше воды — вровень с причалом; y=0 — низ осадки
	var H := 5.2
	Kit.mesh(self, Kit.loft([[-22.5, 9.5, 3.4, 3.2, 5.0], [-19, 12.6, 4.6, 2.75, 5.0], [-10, 14.0, 5.1, 2.6, 6.0], [18, 14.0, 5.1, 2.6, 6.0], [22.5, 11.5, 4.4, 2.9, 5.0]], 36), hull)
	Kit.box(self, Vector3(11.6, 0.12, 45), Vector3(0, H - 0.02, 0), deck)
	Kit.box(self, Vector3(14.1, 0.35, 36), Vector3(0, 4.3, 0), Kit.mat(Color(0.75, 0.1, 0.06), 0.4))
	for x in [-3.0, 0.0, 3.0]:
		Kit.box(self, Vector3(0.14, 0.02, 30), Vector3(x, H + 0.05, -6), Kit.mat(Color(0.85, 0.7, 0.1), 0.6))
	for s in [-1.0, 1.0]:
		Kit.box(self, Vector3(0.35, 1.3, 42), Vector3(s * 6.3, H + 0.6, 0), white)
		for i in 9:
			Kit.cyl(self, 0.09, 1.0, Vector3(s * 6.3, H + 1.7, -19 + i * 4), white)
		Kit.box(self, Vector3(0.08, 0.08, 36), Vector3(s * 6.3, H + 2.2, -2), white)
		# опоры надстройки
		Kit.box(self, Vector3(1.0, 4.6, 12), Vector3(s * 5.9, H + 2.3, 14), white)
	Kit.box(self, Vector3(13.4, 0.5, 14), Vector3(0, H + 4.8, 14), white)
	Kit.box(self, Vector3(9.5, 2.9, 8), Vector3(0, H + 6.4, 14), white)
	Kit.box(self, Vector3(9.7, 1.1, 8.2), Vector3(0, H + 6.8, 14), Kit.glass())
	Kit.box(self, Vector3(10.6, 0.3, 9.4), Vector3(0, H + 8.0, 14), white)
	Kit.cyl(self, 0.9, 3.4, Vector3(2.6, H + 9.7, 16), Kit.mat(Color(0.75, 0.1, 0.06), 0.4), Vector3.ZERO, 0.8)
	Kit.cyl(self, 0.08, 5, Vector3(-1, H + 10.5, 13), white)
	Kit.label(self, "ПАРОМ «ТИМА»", Vector3(0, H + 5.0, 6.9), 0.9, Color(0.04, 0.14, 0.28)).rotation.y = PI
	for s in [-1.0, 1.0]:
		Kit.label(self, "ТИМА", Vector3(s * 7.08, 3.3, -8), 1.3).rotation.y = s * PI / 2
		for i in 3:
			Kit.cyl(self, 0.5, 0.2, Vector3(s * 6.75, H + 1.6, 8 + i * 4), Kit.mat(Color(0.95, 0.35, 0.05), 0.6), Vector3(0, 0, PI / 2), -1, 18)
	Kit.col_box(self, Vector3(13.0, H, 43), Vector3(0, H * 0.5, 0))
	for s in [-1.0, 1.0]:
		Kit.col_box(self, Vector3(0.35, 2.2, 42), Vector3(s * 6.3, H + 1.0, 0))
		Kit.col_box(self, Vector3(1.0, 4.6, 12), Vector3(s * 5.9, H + 2.3, 14))
	Kit.col_box(self, Vector3(11.6, 1.6, 0.4), Vector3(0, H + 0.8, 22))
	Kit.col_box(self, Vector3(13.4, 3.5, 14), Vector3(0, H + 6.3, 14))
	_ramp_node = Node3D.new()
	_ramp_node.position = Vector3(0, H + 0.03, -22.2)
	add_child(_ramp_node)
	Kit.box(_ramp_node, Vector3(9.0, 0.25, 7.5), Vector3(0, -0.125, -3.75), Kit.tmat("concrete", Color(0.5, 0.52, 0.55), 0.4))
	_ramp_col = Kit.col_box(self, Vector3(9.0, 0.25, 7.5), Vector3.ZERO)
	bay = CargoBay.new(self, AABB(Vector3(-6.2, H - 0.5, -22.3), Vector3(12.4, 6, 44.5)))
	_set_ramp()


func _sub() -> void:
	title = "Подводная лодка"
	mass = 9000.0
	toughness = 2.5
	model = CarSkin.load_model(self, "sub", 1.0, false, false)
	# модель из прошлой игры: разворачиваем носом вперёд и растягиваем до 9 метров
	var inst: Node3D = model.inst
	(model.root as Node3D).scale = Vector3.ONE
	var bb := CarSkin.aabb(inst)
	inst.rotation.y += deg_to_rad(float(Game.args.get("subyaw", "90")))
	bb = inst.transform * bb
	var k := 9.0 / maxf(bb.size.x, bb.size.z)
	(model.root as Node3D).scale = Vector3.ONE * k
	(model.root as Node3D).position = -Vector3(bb.get_center().x, bb.position.y, bb.get_center().z) * k
	meshes = []
	size = Vector3(3.6, 3.8, 9.0)
	cam = [13.0, 3.6, 1.8]
	thrust = 7.0
	vmax = 15.0
	turn = 0.8
	draft = 2.2
	center_of_mass = Vector3(0, 1.2, 0)
	Kit.col_box(self, Vector3(2.8, 2.6, 7.0), Vector3(0, 1.5, 0))
	Kit.col_box(self, Vector3(1.2, 1.4, 1.6), Vector3(0, 3.3, 0))
	for s in [-0.7, 0.7]:
		var l := SpotLight3D.new()
		l.position = Vector3(s, 1.4, -4.6)
		l.light_energy = 9.0
		l.spot_range = 45.0
		l.spot_angle = 32.0
		l.light_color = Color(0.8, 0.95, 1.0)
		l.light_volumetric_fog_energy = 6.0
		add_child(l)


func hint() -> String:
	if kind == "ferry":
		return "X — %s рампу" % ("закрыть" if ramp_to > 0.5 else "открыть")
	if kind == "sub":
		return "RB — погружение, LB — всплытие"
	return ""


func enter(p: Node) -> void:
	super.enter(p)
	moored = false


func leave() -> void:
	super.leave()


func toggle_ramp() -> void:
	if kind != "ferry":
		return
	ramp_to = 0.0 if ramp_to > 0.5 else 1.0
	Snd.at("servo", global_position, 2.0)
	if ramp_to > 0.5:
		bay.release()


func _set_ramp() -> void:
	_ramp_node.rotation.x = lerpf(1.25, -0.02, smoothstep(0.0, 1.0, ramp))
	_ramp_col.transform = _ramp_node.transform * Transform3D(Basis(), Vector3(0, -0.125, -3.75))


func _process(dt: float) -> void:
	if kind == "ferry" and ramp != ramp_to:
		ramp = move_toward(ramp, ramp_to, dt * 0.35)
		_set_ramp()
		if ramp == 0.0:
			bay.stow()
			if Game.world and not bay.items.is_empty():
				Game.world.on_loaded(self, bay.items)


func float_in_water(_dt: float, _deep: float) -> void:
	pass


func drive(dt: float) -> void:
	if bool(ctl.get("act_just", false)):
		toggle_ramp()
	# плавучесть по шести точкам
	var wet := 0
	if kind == "sub":
		depth_to = clampf(depth_to + (float(ctl.get("down", 0.0)) - float(ctl.get("up", 0.0))) * dt * 4.0, 0.0, 9.5)
		if driver == null:
			depth_to = move_toward(depth_to, 0.0, dt * 2.0)
	var hole := clampf((damage - 99.0), 0.0, 1.0)
	flood = move_toward(flood, hole, dt * 0.06)
	var n := pts.size()
	for p in pts:
		var w := global_position + global_basis * p
		var lv := Water.level(w.x, w.z)
		var sub := lv - w.y - depth_to
		if sub > 0.0:
			wet += 1
			var f := clampf(sub / draft, 0.0, 1.7) * (1.0 - flood * 0.75)
			var vel := linear_velocity + angular_velocity.cross(w - global_position)
			apply_force(Vector3.UP * (mass / n) * (9.8 * f - vel.y * 2.2), w - global_position)
	if flood > 0.9 and not sunk and global_position.y < Layout.WATER - size.y:
		sunk = true
	if wet == 0:
		return
	var k := float(wet) / n
	var fwd := -global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var right := fwd.cross(Vector3.UP)
	var v := linear_velocity.dot(fwd)
	var side := linear_velocity.dot(right)
	apply_central_force(-right * side * mass * 1.4 * k)
	if driver == null and moored:
		# на привязи у причала
		var d := moor - global_position
		d.y = 0
		apply_central_force((d * 0.6 - Vector3(linear_velocity.x, 0, linear_velocity.z) * 1.2) * mass)
		angular_velocity.y = lerpf(angular_velocity.y, wrapf(moor_yaw - global_rotation.y, -PI, PI) * 0.8, 1.0 - exp(-2.0 * dt))
		engine_sound("boat", 1, 0)
		_set_wake(0.0)
		return
	var gas := float(ctl.get("gas", 0.0)) - float(ctl.get("brake", 0.0)) * 0.6
	if flood > 0.5:
		gas = 0.0
	if driver == null:
		apply_central_force(-Vector3(linear_velocity.x, 0, linear_velocity.z) * mass * 0.35)
	var acc := thrust * gas - v * absf(v) * thrust / (vmax * vmax) - v * 0.08
	apply_central_force(fwd * acc * mass * k)
	var st := float(ctl.get("steer", 0.0))
	var w := -st * turn * clampf(absf(v) / (vmax * 0.3) + 0.25 * absf(gas), 0.0, 1.0) * (1.0 if v > -0.5 else -1.0)
	angular_velocity.y = lerpf(angular_velocity.y, w, 1.0 - exp(-2.2 * dt))
	if kind == "speedboat":
		# глиссирование: нос вверх, крен в поворот
		apply_torque(global_basis.x * mass * 3.0 * clampf(acc / 10.0, -0.5, 1.0) + global_basis.z * mass * 3.0 * -st * clampf(v / 15.0, 0, 1))
	engine_sound("boat" if kind != "ferry" else "diesel", 0.6 + absf(v) / vmax * 0.8, 0.15 + absf(gas) * 0.55 if driver else 0.0, 14.0)
	_set_wake(clampf(absf(v) / vmax * 1.4, 0.0, 1.0) if depth_to < 1.0 else 0.0)


func _set_wake(k: float) -> void:
	for p in _wake:
		p.emitting = k > 0.12
		p.initial_velocity_max = 2.0 + 6.0 * k
		p.global_position.y = Layout.WATER + 0.3


func _horn_sound() -> String:
	return "bighorn"
