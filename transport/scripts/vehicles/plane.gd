class_name Airplane
extends Vehicle
## Самолёты: реактивный и грузовой (с рампой и отсеком, куда заезжают машины).
## Грузовой сам летает по расписанию, пока его никто не угнал.

const SPEC := {
	"jet": {"t": "Реактивный самолёт", "m": 4200.0, "v": 95.0, "v0": 26.0, "a": 13.0, "roll": 1.15, "pitch": 0.95},
	"cargo": {"t": "Грузовой самолёт", "m": 26000.0, "v": 62.0, "v0": 27.0, "a": 7.0, "roll": 0.7, "pitch": 0.55},
}
const FLOOR := 1.55       # высота пола отсека

var sp: Dictionary
var throttle := 0.0
var grounded := false
var ramp := 1.0           # 1 — открыта, 0 — закрыта
var ramp_to := 1.0
var props: Array[Node3D] = []
var gear: Array = []      # точки шасси [pos, r]
var skirt: Array[CollisionShape3D] = []
var _ramp_col: CollisionShape3D
var _ramp_node: Node3D
var _spin := 0.0
var _roll := 0.0
var active := false
# рейс по расписанию
var route: FlightRoute = null


static func make(k: String) -> Airplane:
	var p := Airplane.new()
	p.kind = k
	p.sp = SPEC[k]
	return p


func _ready() -> void:
	title = sp.t
	mass = sp.m
	gravity_scale = 1.0
	linear_damp = 0.0
	angular_damp = 1.0
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	if kind == "jet":
		_build_jet()
	else:
		_build_cargo()
	setup_common()


func _build_jet() -> void:
	toughness = 1.6
	model = CarSkin.load_model(self, "plane", 10.5, false, false)
	meshes = model.meshes
	size = model.size
	cam = [14.0, 4.2, 2.2]
	center_of_mass = Vector3(0, 1.4, 0)
	var s := size
	Kit.col_box(self, Vector3(1.5, 1.7, s.z * 0.92), Vector3(0, s.y * 0.42, 0))
	Kit.col_box(self, Vector3(s.x * 0.96, 0.3, 2.6), Vector3(0, s.y * 0.34, 0.3))
	Kit.col_box(self, Vector3(0.3, 1.8, 1.8), Vector3(0, s.y * 0.8, s.z * 0.4))
	gear = [[Vector3(0, 0, -s.z * 0.34)], [Vector3(-1.5, 0, 0.8)], [Vector3(1.5, 0, 0.8)]]
	skirt = [Kit.col_box(self, Vector3(2.6, s.y * 0.3, 4.0), Vector3(0, s.y * 0.15 + 0.01, -0.4))]


func _build_cargo() -> void:
	toughness = 3.0
	size = Vector3(38, 11, 34)
	cam = [34.0, 9.0, 4.5]
	center_of_mass = Vector3(0, 2.6, 0)
	var skin := Kit.mat(Color(0.74, 0.76, 0.77), 0.34, 0.45).duplicate() as StandardMaterial3D
	skin.cull_mode = BaseMaterial3D.CULL_DISABLED
	var blue := Kit.mat(Color(0.05, 0.19, 0.42), 0.32, 0.3)
	var dark := Kit.mat(Color(0.10, 0.11, 0.12), 0.5, 0.4)
	var inner := Kit.mat(Color(0.36, 0.40, 0.38), 0.7, 0.2).duplicate() as StandardMaterial3D
	inner.cull_mode = BaseMaterial3D.CULL_DISABLED
	# фюзеляж: [z, ширина, высота, центр y]
	var sec := [[-18.35, 0.02, 0.02, 3.0], [-18.2, 0.6, 0.6, 3.0], [-17.6, 1.9, 1.8, 3.1], [-16.2, 3.7, 3.7, 3.4], [-14.0, 5.1, 5.1, 3.8], [-11.5, 5.9, 5.9, 4.05],
		[8.5, 5.9, 5.9, 4.05], [11.5, 5.3, 5.0, 4.7], [14.5, 3.9, 3.5, 5.6], [17.5, 2.2, 2.0, 6.4], [19.5, 0.9, 0.9, 6.9], [20.0, 0.5, 0.5, 7.0], [20.15, 0.02, 0.02, 7.0]]
	var st := Kit.begin()
	var seg := 32
	var rings := []
	for q in sec:
		var ring := PackedVector3Array()
		for i in seg:
			var a := TAU * i / seg
			var e := 2.0 / 2.6
			ring.append(Vector3(signf(cos(a)) * pow(absf(cos(a)), e) * q[1] * 0.5, q[3] + signf(sin(a)) * pow(absf(sin(a)), e) * q[2] * 0.5, q[0]))
		rings.append(ring)
	st.set_smooth_group(0)
	for r in rings.size() - 1:
		for i in seg:
			var j := (i + 1) % seg
			var mid: Vector3 = (rings[r][i] + rings[r + 1][j]) * 0.5
			# снизу сзади — проём рампы
			if sec[r][0] >= 8.5 and sec[r][0] < 17.0 and mid.y < lerpf(sec[r][3], sec[r + 1][3], 0.5) - 0.2 and absf(mid.x) < lerpf(2.5, 1.2, (mid.z - 8.5) / 9.0):
				continue
			for v in [rings[r][i], rings[r + 1][j], rings[r][j], rings[r][i], rings[r + 1][i], rings[r + 1][j]]:
				st.add_vertex(v)
	st.index()
	st.generate_normals()
	var body := Kit.commit(st, self, skin)
	meshes = [body]
	# синяя полоса и окна
	for s in [-1.0, 1.0]:
		Kit.box(self, Vector3(0.04, 0.55, 20.0), Vector3(s * 2.955, 4.0, -1.5), blue)
		for i in 9:
			Kit.cyl(self, 0.22, 0.05, Vector3(s * 2.94, 4.95, -9.5 + i * 2.1), Kit.glass(), Vector3(0, 0, PI / 2), -1, 14)
		Kit.label(self, "ТРАНСПОРТ", Vector3(s * 3.0, 5.7, -3.5), 1.1, Color(0.05, 0.19, 0.42)).rotation.y = s * PI / 2
	# кабина
	for i in 5:
		var a := (i - 2) * 0.42
		Kit.box(self, Vector3(0.92, 0.75, 0.06), Vector3(sin(a) * 2.18, 4.75, -14.2 - cos(a) * 1.55), Kit.glass(), Vector3(-0.55, -a, 0))
	# отсек внутри
	Kit.box(self, Vector3(5.0, 0.16, 20.2), Vector3(0, FLOOR - 0.08, -1.4), Kit.tmat("concrete", Color(0.55, 0.57, 0.58), 0.4))
	Kit.box(self, Vector3(5.0, 4.6, 0.12), Vector3(0, 3.8, -11.4), inner)
	for i in 10:
		for s in [-1.0, 1.0]:
			Kit.box(self, Vector3(0.14, 4.2, 0.18), Vector3(s * 2.72, 3.6, -10.5 + i * 2.0), inner)
	for z in [-8.0, -2.0, 4.0]:
		var l := OmniLight3D.new()
		l.position = Vector3(0, 5.8, z)
		l.light_color = Color(1.0, 0.85, 0.65)
		l.light_energy = 1.6
		l.omni_range = 7.0
		l.distance_fade_enabled = true
		l.distance_fade_begin = 80.0
		add_child(l)
		Kit.box(self, Vector3(0.8, 0.06, 0.2), Vector3(0, 6.72, z), Kit.mat(Color(1.0, 0.9, 0.7), 0.4, 0, 3.0))
	# крылья, хвост
	_wing(Vector3(0, 6.7, -3.0), 19.0, 5.2, 2.4, 1.2, 0.62, skin)
	_wing(Vector3(0, 12.0, 17.6), 6.6, 3.0, 1.8, 0.8, 0.3, skin)
	var fin := Kit.begin()
	_airfoil(fin, [Vector3(0, 6.6, 12.5), Vector3(0, 12.2, 16.4)], [6.4, 3.4], [0.55, 0.35], Vector3.RIGHT)
	Kit.commit(fin, self, blue)
	# двигатели с винтами
	for x in [-11.5, -6.2, 6.2, 11.5]:
		var n := Node3D.new()
		n.position = Vector3(x, 6.35, -4.2)
		add_child(n)
		Kit.mesh(n, Kit.loft([[-2.4, 0.5, 0.5, 0], [-2.0, 1.05, 1.1, 0], [0.0, 1.25, 1.35, 0], [2.6, 0.7, 0.8, 0.1]], 20), skin)
		var p := Node3D.new()
		p.position = Vector3(0, 0, -2.5)
		n.add_child(p)
		Kit.cyl(p, 0.28, 0.7, Vector3(0, 0, -0.1), blue, Vector3(-PI / 2, 0, 0), 0.05)
		for b in 4:
			var bl := Node3D.new()
			bl.rotation.z = b * PI / 2
			p.add_child(bl)
			Kit.box(bl, Vector3(0.26, 1.9, 0.06), Vector3(0, 1.05, 0), dark, Vector3(0, 0.5, 0))
			Kit.box(bl, Vector3(0.26, 0.2, 0.065), Vector3(0, 1.92, 0), Kit.mat(Color(0.9, 0.7, 0.05), 0.5), Vector3(0, 0.5, 0))
		props.append(p)
	# шасси
	for s in [-1.0, 1.0]:
		Kit.mesh(self, Kit.loft([[-3.0, 0.4, 0.5, 1.5], [-1.5, 1.3, 1.5, 1.5], [3.0, 1.3, 1.5, 1.5], [4.6, 0.4, 0.5, 1.6]], 14), skin, Vector3(s * 3.0, 0, 0))
		for z in [-0.6, 1.0, 2.6]:
			Kit.cyl(self, 0.62, 0.45, Vector3(s * 3.2, 0.62, z), Kit.mat(Color(0.03, 0.03, 0.03), 0.9), Vector3(0, 0, PI / 2))
			Kit.cyl(self, 0.3, 0.47, Vector3(s * 3.2, 0.62, z), Kit.mat(Color(0.6, 0.6, 0.6), 0.4, 0.8), Vector3(0, 0, PI / 2))
	for s in [-0.3, 0.3]:
		Kit.cyl(self, 0.45, 0.3, Vector3(s, 0.45, -13.6), Kit.mat(Color(0.03, 0.03, 0.03), 0.9), Vector3(0, 0, PI / 2))
	Kit.cyl(self, 0.12, 1.4, Vector3(0, 1.1, -13.6), dark)
	# огни на концах крыла
	Kit.sph(self, 0.14, Vector3(-19.0, 6.95, -1.6), Kit.mat(Color(1, 0.05, 0.02), 0.3, 0, 8.0))
	Kit.sph(self, 0.14, Vector3(19.0, 6.95, -1.6), Kit.mat(Color(0.05, 1, 0.2), 0.3, 0, 8.0))
	# рампа
	_ramp_node = Node3D.new()
	_ramp_node.position = Vector3(0, FLOOR, 8.7)
	add_child(_ramp_node)
	Kit.box(_ramp_node, Vector3(4.6, 0.16, 8.6), Vector3(0, -0.08, 4.3), inner)
	for i in 8:
		Kit.box(_ramp_node, Vector3(4.4, 0.03, 0.1), Vector3(0, 0.01, 0.8 + i), dark)
	_ramp_col = Kit.col_box(self, Vector3(4.6, 0.16, 8.6), Vector3.ZERO)
	# столкновения
	Kit.col_box(self, Vector3(5.0, 0.3, 20.2), Vector3(0, FLOOR - 0.15, -1.4))
	for s in [-1.0, 1.0]:
		Kit.col_box(self, Vector3(0.3, 5.0, 24.0), Vector3(s * 2.85, 4.0, 0.4))
	Kit.col_box(self, Vector3(5.2, 0.4, 20.0), Vector3(0, 6.9, -1.5))
	Kit.col_box(self, Vector3(4.6, 5.0, 5.6), Vector3(0, 3.8, -14.2))
	Kit.col_box(self, Vector3(3.0, 1.6, 7.0), Vector3(0, 7.0, 15.5))
	Kit.col_box(self, Vector3(38, 0.5, 4.0), Vector3(0, 6.9, -2.4))
	Kit.col_box(self, Vector3(0.5, 5.6, 4.0), Vector3(0, 9.6, 16.0))
	gear = [[Vector3(0, 0, -13.6)], [Vector3(-3.2, 0, 1.0)], [Vector3(3.2, 0, 1.0)]]
	skirt = [Kit.col_box(self, Vector3(7.0, 1.2, 4.0), Vector3(0, 0.61, 1.0)), Kit.col_box(self, Vector3(1.0, 1.2, 1.0), Vector3(0, 0.61, -13.6))]
	bay = CargoBay.new(self, AABB(Vector3(-2.6, FLOOR - 0.4, -11.4), Vector3(5.2, 5.0, 21.0)))
	_set_ramp()


func _wing(c: Vector3, span: float, root: float, tip: float, sweep: float, thick: float, m: Material) -> void:
	var st := Kit.begin()
	for s in [-1.0, 1.0]:
		_airfoil(st, [c, c + Vector3(s * span, span * 0.012, sweep)], [root, tip], [thick, thick * 0.45], Vector3.UP)
	var mi := Kit.commit(st, self, m)
	meshes.append(mi)


func _airfoil(st: SurfaceTool, p: Array, chord: Array, th: Array, up: Vector3) -> void:
	# профиль крыла: передняя кромка при z = -chord/2
	var prof := [Vector2(-0.5, 0), Vector2(-0.44, 0.4), Vector2(-0.25, 0.55), Vector2(0.1, 0.42), Vector2(0.5, 0.02), Vector2(0.1, -0.28), Vector2(-0.3, -0.4), Vector2(-0.46, -0.28)]
	var a := PackedVector3Array()
	var b := PackedVector3Array()
	for q in prof:
		a.append(p[0] + Vector3(0, 0, q.x * chord[0]) + up * q.y * th[0])
		b.append(p[1] + Vector3(0, 0, q.x * chord[1]) + up * q.y * th[1])
	var flip: bool = (p[1] - p[0]).cross(up).z < 0.0
	for i in prof.size():
		var j := (i + 1) % prof.size()
		var n: Vector3 = (b[i] - a[i]).cross(a[j] - a[i]).normalized() * (1.0 if flip else -1.0)
		var tri := [a[i], b[j], a[j], a[i], b[i], b[j]]
		if flip:
			tri = [a[i], a[j], b[j], a[i], b[j], b[i]]
		for v in tri:
			st.set_normal(-n if false else n)
			st.add_vertex(v)
	for i in range(1, prof.size() - 1):
		for v in ([b[0], b[i], b[i + 1]] if flip else [b[0], b[i + 1], b[i]]):
			st.set_normal((p[1] - p[0]).normalized())
			st.add_vertex(v)


func hint() -> String:
	if kind == "cargo":
		return "X — %s рампу" % ("закрыть" if ramp_to > 0.5 else "открыть")
	return ""


func carry_velocity() -> Vector3:
	return route.velocity if route and route.flying else linear_velocity


func enter(p: Node) -> void:
	if route:
		route.stop()
		route = null
	super.enter(p)
	set_active(true)
	throttle = 0.0


func can_enter() -> bool:
	return super.can_enter() and (route == null or not route.flying)


func leave() -> void:
	super.leave()
	throttle = 0.0


func set_active(on: bool) -> void:
	active = on
	for s in skirt:
		s.set_deferred("disabled", on)
	if on:
		sleeping = false


func toggle_ramp() -> void:
	if kind != "cargo":
		return
	ramp_to = 0.0 if ramp_to > 0.5 else 1.0
	Snd.at("servo", global_position, 2.0)
	if ramp_to > 0.5:
		var n := bay.items.size()
		bay.release()
		if n > 0 and not grounded and global_position.y > 12.0 and Game.world:
			Game.world.on_airdrop(self, n)


func _set_ramp() -> void:
	var a := lerpf(-0.50, 0.182, smoothstep(0.0, 1.0, ramp))
	_ramp_node.rotation.x = a
	_ramp_col.transform = _ramp_node.transform * Transform3D(Basis(), Vector3(0, -0.08, 4.3))


func _process(dt: float) -> void:
	_spin += dt * (throttle * 32.0 + (4.0 if active or (route and route.flying) else 0.0))
	for p in props:
		p.rotation.z = _spin
	if kind == "cargo" and ramp != ramp_to:
		ramp = move_toward(ramp, ramp_to, dt * 0.45)
		_set_ramp()
		if ramp == 0.0:
			bay.stow()
			if Game.world and not bay.items.is_empty():
				Game.world.on_loaded(self, bay.items)


func drive(dt: float) -> void:
	if route:
		route.step(dt)
		return
	if bool(ctl.get("act_just", false)):
		toggle_ramp()
	if driver == null and active:
		throttle = 0.0
		if linear_velocity.length() < 0.5 and grounded:
			set_active(false)
	if not active:
		engine_sound("jet", 1.0, 0.0)
		return
	var dead := damage >= 100.0 or flood > 0.3
	var gas := float(ctl.get("gas", 0.0))
	var brake := float(ctl.get("brake", 0.0))
	var s := speed()
	# газ: держишь — быстрее; отпустил в воздухе — крейсерская скорость
	var want := gas
	if not grounded and gas < 0.05 and brake < 0.05:
		want = 0.62
	if brake > 0.05:
		want = 0.0
	if dead or (driver == null):
		want = 0.0
	throttle = move_toward(throttle, want, dt * 0.8)
	_gear(dt)
	var v0: float = sp.v0
	var lift := clampf((s - v0 * 0.55) / (v0 * 0.45), 0.0, 1.0)
	var acc: float = sp.a * throttle - sp.a * 0.9 * s * absf(s) / (float(sp.v) * float(sp.v))
	if brake > 0.05:
		if grounded:
			acc += -9.0 * brake if s > 0.5 else -2.0 * brake
			if s < -5.0:
				acc = 0.0
		elif s > v0 * 0.9:
			acc -= 7.0 * brake
	elif grounded and throttle < 0.05:
		acc -= clampf(s, -1, 1) * 1.5
	apply_central_force(-global_basis.z * acc * mass)
	var st := float(ctl.get("steer", 0.0))
	var pi := float(ctl.get("pitch", 0.0))      # + — нос вверх
	var ya := float(ctl.get("yaw", 0.0))
	var B := global_basis
	if grounded and lift < 1.0 or (grounded and pi < 0.2):
		# рулёжка
		var vl := linear_velocity.dot(B.x)
		apply_central_force(-B.x * vl * mass * 4.0)
		var w := -(st + ya) * clampf(absf(s) / 5.0, 0.0, 1.0) * 0.7 * (1.0 if s >= 0 else -1.0)
		angular_velocity.y = lerpf(angular_velocity.y, w * lerpf(1.0, 0.35, clampf(s / 40.0, 0, 1)), 1.0 - exp(-5.0 * dt))
		if lift > 0.0:
			apply_central_force(Vector3.UP * mass * 9.8 * lift * 0.9)
			if pi > 0.1 and s > v0 * 0.9:
				apply_torque(B.x * mass * 26.0 * pi * size.z * 0.12)
	else:
		# в воздухе: крен сам тянет самолёт в поворот, без ручек — выравнивается
		if global_position.length() > 1500.0:
			var h := (-global_position).normalized()
			var side := (-B.z).cross(h).y
			st = clampf(-side * 2.0 if (-B.z).dot(h) > -0.3 else 1.0, -1.0, 1.0)
		if global_position.y > 420.0:
			pi = minf(pi, -0.2)
		var fw := -B.z
		var cur_roll := atan2(B.x.y, B.y.y)     # + — левое крыло вниз
		var cur_pitch := asin(clampf(fw.y, -1, 1))
		var want_roll := -st * float(sp.roll)
		var wr := clampf((want_roll - cur_roll) * 2.6, -2.2, 2.2)
		var want_pitch_rate := pi * float(sp.pitch) if absf(pi) > 0.08 else clampf(-cur_pitch * 0.9, -0.4, 0.4)
		want_pitch_rate -= (1.0 - lift) * 0.9 * clampf(cur_pitch + 0.9, 0.0, 1.0)
		if absf(cur_pitch) > 1.05 and signf(want_pitch_rate) == signf(cur_pitch):
			want_pitch_rate = 0.0
		var turn := -sin(-cur_roll) * 9.8 * 2.0 / maxf(s, 18.0) - ya * 0.5
		var target := B.z * wr + Vector3.UP.cross(B.z).normalized() * want_pitch_rate + Vector3.UP * turn
		angular_velocity = angular_velocity.lerp(target, 1.0 - exp(-4.5 * dt))
		apply_central_force(Vector3.UP * mass * 9.8 * lift)
		var v := linear_velocity
		# у самой земли воздушная подушка смягчает посадку
		var alt := _alt()
		if alt < 19.0 and cur_pitch > -0.85 and v.y < -1.5 - alt * 0.35 and not dead:
			linear_velocity.y = lerpf(v.y, -1.5 - alt * 0.35, 1.0 - exp(-7.0 * dt))
			if cur_pitch < 0.05:
				angular_velocity += Vector3.UP.cross(B.z).normalized() * (0.05 - cur_pitch) * 2.5 * (1.0 - alt / 19.0)
		var aligned := fw * v.length()
		linear_velocity = linear_velocity.lerp(aligned, (1.0 - exp(-2.4 * dt)) * lift)
	engine_sound("jet" if kind == "jet" else "prop", 0.55 + throttle * 0.6 + s * 0.003, 0.0 if dead else 0.25 + throttle * 0.6, 22.0)


func _alt() -> float:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP, global_position + Vector3.DOWN * 20.0)
	q.exclude = [get_rid()]
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	return 99.0 if h.is_empty() else global_position.y - h.position.y


func _gear(_dt: float) -> void:
	var ss := get_world_3d().direct_space_state
	var up := global_basis.y
	grounded = false
	var n := gear.size()
	for g in gear:
		var hub: Vector3 = global_position + global_basis * (g[0] + Vector3.UP * 0.9)
		var q := PhysicsRayQueryParameters3D.create(hub, hub - up * 1.25)
		var ex := [get_rid()]
		if bay:
			for v in bay.items:
				ex.append(v.get_rid())
		q.exclude = ex
		var h := ss.intersect_ray(q)
		if h.is_empty():
			continue
		grounded = true
		var x: float = 0.9 - (hub - h.position).length()
		var share := mass / n
		# ближе к центру масс — больше нагрузка
		var rel: Vector3 = h.position - (global_position + global_basis * center_of_mass)
		var pv := linear_velocity + angular_velocity.cross(rel)
		var F := clampf(share * 9.8 + share * 80.0 * x - share * 9.0 * pv.dot(h.normal), 0.0, share * 9.8 * 4.0)
		if x < -0.13:
			F = 0.0
		apply_force(h.normal * F, h.position - global_position)


func _horn_sound() -> String:
	return "bighorn"
