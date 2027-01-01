class_name Car
extends Vehicle
## Машина: четыре колеса на пружинах (лучи вниз), сцепление шин, занос, отрыв колёс.

const SPEC := {
	"cross": {"t": "Кроссовер", "len": 4.7, "m": 1700.0, "v": 44.0, "a": 7.5, "g": 1.05},
	"suv": {"t": "Внедорожник", "len": 4.95, "m": 2300.0, "v": 42.0, "a": 7.5, "g": 1.05, "tough": 1.3},
	"mini": {"t": "Мини-купер", "len": 3.9, "m": 1250.0, "v": 46.0, "a": 8.5, "g": 1.2},
	"lambo": {"t": "Суперкар", "len": 4.9, "m": 1600.0, "v": 68.0, "a": 14.0, "g": 1.4},
	"sport": {"t": "Гоночный спорткар", "len": 4.65, "m": 1450.0, "v": 66.0, "a": 13.0, "g": 1.45},
	"ioniq": {"t": "Электромобиль", "len": 4.85, "m": 1900.0, "v": 52.0, "a": 10.0, "g": 1.15},
	"firetruck": {"t": "Пожарная машина", "len": 7.4, "m": 7500.0, "v": 34.0, "a": 6.0, "g": 1.0, "tough": 2.0},
	"tractor": {"t": "Трактор", "len": 4.7, "m": 4200.0, "v": 17.0, "a": 5.5, "g": 1.2, "tough": 2.0},
	"tank": {"t": "Танк", "len": 7.2, "m": 22000.0, "v": 16.0, "a": 5.0, "g": 1.5, "tough": 8.0},
}
const COLORS := [Color(0.62, 0.03, 0.02), Color(0.02, 0.10, 0.36), Color(0.78, 0.78, 0.76), Color(0.03, 0.03, 0.035),
	Color(0.85, 0.42, 0.02), Color(0.02, 0.26, 0.13), Color(0.80, 0.62, 0.04), Color(0.26, 0.28, 0.30), Color(0.02, 0.33, 0.42), Color(0.36, 0.06, 0.30)]

var sp: Dictionary
var wheels: Array = []        # {pos, r, node, front, left, y, spin, off}
var steer := 0.0
var grounded := 0
var skirt: CollisionShape3D
var lights: Array[SpotLight3D] = []
var nitro := 1.0
var _skid: AudioStreamPlayer3D
var _dust: Array[CPUParticles3D] = []
var _flip_t := 0.0
var _rpm := 0.0
var _slip := 0.0
var active := false           # едет сама или с водителем: работает подвеска


static func make(k: String, c: Color) -> Car:
	var v := Car.new()
	v.kind = k
	v.color = c
	v.sp = SPEC[k]
	return v


func _ready() -> void:
	title = sp.t
	mass = sp.m
	toughness = sp.get("tough", 1.0)
	model = CarSkin.load_model(self, kind, sp.len, true, kind != "tank" and kind != "tractor")
	meshes = model.meshes
	size = model.size
	cam = [4.2 + size.z * 0.72, 1.5 + size.y * 0.72, size.y * 0.72]
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, size.y * 0.24, 0)
	var pm := PhysicsMaterial.new()
	pm.friction = 0.45
	pm.bounce = 0.08
	physics_material_override = pm
	linear_damp = 0.02
	angular_damp = 0.25
	# кузов: низ и кабина
	var clear := 0.32 if size.z < 6.0 else 0.5
	var mid := size.y * 0.58
	Kit.col_box(self, Vector3(size.x * 0.94, mid - clear, size.z * 0.98), Vector3(0, (mid + clear) * 0.5, 0))
	if kind == "firetruck":
		Kit.col_box(self, Vector3(size.x * 0.9, size.y - mid, size.z * 0.92), Vector3(0, (size.y + mid) * 0.5, 0))
	else:
		Kit.col_box(self, Vector3(size.x * 0.78, size.y - mid, size.z * 0.5), Vector3(0, (size.y + mid) * 0.5, size.z * 0.04))
	# «юбка»: стоящая машина опирается на неё и спокойно спит
	skirt = Kit.col_box(self, Vector3(size.x * 0.86, clear, size.z * 0.74), Vector3(0, clear * 0.5 + 0.005, 0))
	_find_wheels()
	setup_common()


func _find_wheels() -> void:
	var root: Node3D = model.root
	var found := []
	for m in meshes:
		if m.name.begins_with("wheel"):
			found.append(m)
	if found.size() == 4:
		for m in found:
			var bb: AABB = m.get_aabb()
			var c := bb.get_center()
			# ось вращения — в центре колеса
			var piv := Node3D.new()
			m.get_parent().add_child(piv)
			piv.position = c
			m.reparent(piv, false)
			m.position = -c
			var p: Vector3 = root.transform * c
			var r: float = bb.size.y * 0.5 * float(model.k)
			wheels.append({"pos": p, "r": r, "node": piv, "mesh": m, "base": c, "front": p.z < 0.0, "left": p.x < 0.0, "x": 0.0, "spin": 0.0, "off": false})
	else:
		for s in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			var r := 0.42
			wheels.append({"pos": Vector3(s.x * size.x * 0.38, r, s.y * size.z * 0.34), "r": r, "node": null, "mesh": null, "base": Vector3.ZERO, "front": s.y < 0, "left": s.x < 0, "x": 0.0, "spin": 0.0, "off": false})
	for w in wheels:
		# у трактора задние колёса больше: опора считается от низа колеса
		w.pos.y = w.r
	# опоры строго симметричны, иначе машину уводит в сторону
	for f in [true, false]:
		var ax := wheels.filter(func(w): return w.front == f)
		if ax.size() == 2:
			var hx: float = (absf(ax[0].pos.x) + absf(ax[1].pos.x)) * 0.5
			var hz: float = (ax[0].pos.z + ax[1].pos.z) * 0.5
			var r: float = (ax[0].r + ax[1].r) * 0.5
			for w in ax:
				w.pos = Vector3(-hx if w.left else hx, r, hz)
				w.r = r


func hint() -> String:
	return "RB — поставить на колёса" if global_basis.y.y < 0.4 else ""


func enter(p: Node) -> void:
	super.enter(p)
	set_active(true)
	if lights.is_empty():
		for s in [-1.0, 1.0]:
			var l := SpotLight3D.new()
			l.position = Vector3(s * size.x * 0.36, size.y * 0.42, -size.z * 0.5)
			l.rotation.x = -0.06
			l.light_color = Color(1.0, 0.93, 0.80)
			l.light_energy = 5.0
			l.light_volumetric_fog_energy = 5.0
			l.spot_range = 42.0
			l.spot_angle = 30.0
			l.spot_attenuation = 1.2
			l.shadow_enabled = false
			add_child(l)
			lights.append(l)
	for l in lights:
		l.visible = damage < 85.0


func leave() -> void:
	super.leave()
	for l in lights:
		l.visible = false


func set_active(on: bool) -> void:
	active = on
	skirt.set_deferred("disabled", on)
	if on:
		sleeping = false


func drive(dt: float) -> void:
	if driver == null and not has_meta("ai"):
		# без водителя: докатились — встали на «юбку»
		if active:
			ctl = {"hand": true}
			if linear_velocity.length() < 0.4 or in_water:
				set_active(false)
		if not active:
			engine_sound("car", 1.0, 0.0)
			_fx(0.0)
			return
	var v := speed()
	var gas := float(ctl.get("gas", 0.0))
	var brake := float(ctl.get("brake", 0.0))
	var hand := bool(ctl.get("hand", false))
	var dead := damage >= 100.0 or flood > 0.35
	var power := 0.0 if dead else lerpf(1.0, 0.35, smoothstep(50.0, 100.0, damage))
	if damage > 80.0 and not dead and sin(Time.get_ticks_msec() * 0.011 + _seed * 9.0) > 0.55:
		power *= 0.1          # мотор чихает
	var lost := 0
	for w in wheels:
		if w.off:
			lost += 1
	var vmax: float = sp.v * lerpf(1.0, 0.55, damage / 100.0) * (1.0 - 0.22 * lost)
	if bool(ctl.get("act", false)) and nitro > 0.05 and not dead and gas > 0.1 and kind != "tank" and kind != "tractor":
		nitro = maxf(0.0, nitro - dt * 0.35)
		power *= 1.8
		vmax *= 1.3
	else:
		nitro = minf(1.0, nitro + dt * 0.08)
	var drive_a := 0.0
	var brake_a := 0.0
	if gas > 0.02:
		if v < -1.0:
			brake_a = 12.0 * gas
		else:
			drive_a = sp.a * power * gas * clampf(1.0 - pow(maxf(v, 0.0) / vmax, 2.0), -0.3, 1.0)
	if brake > 0.02:
		if v > 1.0:
			brake_a = 13.0 * brake
		else:
			drive_a = -sp.a * 0.6 * power * brake * clampf(1.0 - absf(v) / (vmax * 0.3), 0.0, 1.0)
	if gas < 0.02 and brake < 0.02:
		brake_a = 1.2 if absf(v) > 0.6 else 6.0
	var ang := lerpf(0.62, 0.11, smoothstep(4.0, 40.0, absf(v)))
	steer = move_toward(steer, float(ctl.get("steer", 0.0)) * ang, dt * (2.6 if absf(v) < 20 else 1.5))
	if kind == "tank" and absf(v) < 4.0 and absf(steer) > 0.05:
		apply_torque(-global_basis.y * steer * mass * 14.0 * (1.0 - angular_velocity.length() * 0.8))
	_suspension(dt, drive_a, brake_a, hand, v, lost)
	# на скорости машина слушается руля, а не виляет сама
	if grounded >= 3 and v > 6.0 and not hand:
		var yr := -v * tan(steer) / (size.z * 0.6)
		yr = clampf(yr, -9.8 * float(sp.g) / v, 9.8 * float(sp.g) / v)
		angular_velocity += global_basis.y * (yr - angular_velocity.dot(global_basis.y)) * (1.0 - exp(-3.5 * dt))
	# лёгкая прижимная сила и помощь в воздухе, чтобы реже переворачиваться
	if grounded >= 2:
		apply_central_force(-global_basis.y * mass * 0.012 * v * v * 0.5)
	elif not in_water:
		var fix := global_basis.y.cross(Vector3.UP)
		apply_torque(fix * mass * 1.6 - angular_velocity * mass * 0.6)
	if global_basis.y.y < 0.35 and linear_velocity.length() < 2.0 and not in_water:
		_flip_t += dt
		if _flip_t > 2.5 or bool(ctl.get("flip", false)):
			upright()
	else:
		_flip_t = 0.0
	dirt = minf(0.85, dirt + absf(v) * dt * 0.00035 * (1.0 if Layout.road_d(global_position.x, global_position.z) < 0 else 14.0))
	if Engine.get_physics_frames() % 45 == 0:
		refresh_skin()
	# звук
	var gear := fmod(absf(v), 15.0) / 15.0 * 0.55 + 0.35 * minf(absf(v) / 15.0, 1.0)
	_rpm = lerpf(_rpm, 0.55 + gear + gas * 0.35, 1.0 - exp(-8.0 * dt))
	if kind == "ioniq":
		engine_sound("electric", 0.5 + absf(v) * 0.035, 0.0 if dead else 0.12 + 0.3 * gas)
	else:
		engine_sound("diesel" if kind in ["firetruck", "tractor", "tank"] else "car", _rpm, 0.0 if dead else (0.22 + 0.45 * gas) * (0.5 if has_meta("ai") else 1.0))
	_fx(_slip)


func upright() -> void:
	_flip_t = 0.0
	var y := global_rotation.y
	var f := -global_basis.z
	if Vector2(f.x, f.z).length() > 0.2:
		y = atan2(-f.x, -f.z)
	global_transform = Transform3D(Basis(Vector3.UP, y), global_position + Vector3.UP * 1.0)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO


func _suspension(dt: float, drive_a: float, brake_a: float, hand: bool, v: float, lost: int) -> void:
	var ss := get_world_3d().direct_space_state
	var B := global_basis
	var up := B.y
	var m4 := mass * 0.25
	var k := mass * 9.8 * 0.25 / 0.13
	var c := 2.0 * sqrt(k * m4) * 0.42
	grounded = 0
	var slip := 0.0
	var com := global_position + B * center_of_mass
	for w in wheels:
		var hub: Vector3 = global_position + B * w.pos
		var q := PhysicsRayQueryParameters3D.create(hub + up * 0.45, hub - up * (w.r + 0.22))
		q.exclude = [get_rid()]
		q.hit_from_inside = false
		var h := ss.intersect_ray(q)
		w.hit = not h.is_empty()
		if h.is_empty():
			w.x = move_toward(w.x, -0.2, dt * 2.0)
			_place(w, dt, v, brake_a, hand)
			continue
		grounded += 1
		var n: Vector3 = h.normal
		var dist: float = (hub + up * 0.45 - h.position).length()
		var x: float = w.r + 0.45 - dist        # сжатие от спокойного положения
		if w.off:
			x -= w.r * 0.75
		var rel: Vector3 = h.position - com
		var pv := linear_velocity + angular_velocity.cross(rel)
		if h.collider is RigidBody3D and not (h.collider as RigidBody3D).freeze:
			pv -= (h.collider as RigidBody3D).linear_velocity
		elif h.collider.has_method("carry_velocity"):
			pv -= h.collider.carry_velocity()
		var N := clampf(m4 * 9.8 + k * x - c * pv.dot(n), 0.0, mass * 9.8 * 2.2)
		if x < -0.13:
			N = 0.0
		w.x = clampf(x, -0.2, 0.28)
		var f := -B.z
		if w.front:
			f = f.rotated(up, -steer)
		f = (f - n * f.dot(n)).normalized()
		var s := f.cross(n)
		var vl := pv.dot(s)
		var vf := pv.dot(f)
		var mu: float = sp.g * 1.15
		if wetness > 0.3:
			mu *= 0.85
		if h.position.y < -0.3 or Layout.road_d(h.position.x, h.position.z) > 5.0 and not Layout.in_city(h.position.x, h.position.z, 20):
			mu *= 0.78
		if w.off:
			mu *= 0.35
		if hand and not w.front:
			mu *= 0.45
		var fy := -vl * m4 / dt * 0.32
		var fx := drive_a * m4
		if brake_a > 0.0:
			fx -= clampf(vf * m4 / dt * 0.5, -brake_a * m4, brake_a * m4)
		if hand and not w.front:
			fx -= clampf(vf * m4 / dt * 0.5, -9.0 * m4, 9.0 * m4)
		var lim := mu * maxf(N, m4 * 2.0)
		var F := Vector2(fx, fy)
		if F.length() > lim:
			slip = maxf(slip, clampf((absf(vl) - 2.0) / 7.0, 0.0, 1.0))
			if hand and absf(v) > 6.0 and not w.front:
				slip = maxf(slip, 0.6)
			F = F.normalized() * lim
		apply_force(n * N, h.position - global_position)
		# боковую силу прикладываем ближе к центру масс — машина меньше кренится
		apply_force(f * F.x + s * F.y, h.position + up * size.y * 0.17 - global_position)
		_place(w, dt, v, brake_a, hand)
	_slip = slip


func _place(w: Dictionary, dt: float, v: float, brake_a: float, hand: bool) -> void:
	if w.node == null or w.off:
		return
	if not (hand and not w.front and absf(v) > 2.0):
		w.spin = fmod(w.spin + v / w.r * dt, TAU)
	var n: Node3D = w.node
	n.position = w.base + Vector3.UP * w.x / float(model.k)
	# модель повёрнута на 180°, поэтому знаки обратные
	n.basis = Basis(Vector3.UP, -steer if w.front else 0.0) * Basis(Vector3.RIGHT, w.spin)


func _fx(slip: float) -> void:
	if _dust.is_empty():
		if slip <= 0.0 and driver == null:
			return
		for w in wheels:
			if not w.front:
				_dust.append(Fx.dust(self, Vector3(w.pos.x, 0.15, w.pos.z)))
		_skid = Snd.loop(self, "skid", 10.0)
	var road := Layout.road_d(global_position.x, global_position.z) < 0.0 or Layout.in_city(global_position.x, global_position.z, 10)
	var fast := absf(speed()) > 7.0 and grounded > 1
	for d in _dust:
		d.emitting = (slip > 0.25 or (fast and not road)) and not in_water
		d.color = Color(0.85, 0.85, 0.87, 0.30) if road else Color(0.52, 0.43, 0.32, 0.38)
	if slip > 0.25 and grounded > 1 and road:
		if not _skid.playing:
			_skid.play()
		_skid.volume_db = linear_to_db(slip * 0.5)
	elif _skid.playing:
		_skid.stop()


func set_damage(x: float) -> void:
	var old := damage
	super.set_damage(x)
	if damage >= 70.0 and old < 70.0:
		_lose_wheel()
	if damage >= 92.0 and old < 92.0:
		_lose_wheel()
	for l in lights:
		l.visible = driver != null and damage < 85.0


func _lose_wheel() -> void:
	var c := []
	for w in wheels:
		if not w.off and w.mesh != null:
			c.append(w)
	if c.is_empty():
		return
	var w: Dictionary = c[randi() % c.size()]
	w.off = true
	var piv: Node3D = w.node
	var b := RigidBody3D.new()
	b.mass = 22.0
	Game.world.add_child(b)
	b.global_transform = Transform3D(Basis(Vector3.UP, global_rotation.y), piv.global_position + Vector3.UP * 0.15)
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = w.r
	cy.height = 0.24
	cs.shape = cy
	cs.rotation.z = PI / 2
	b.add_child(cs)
	b.add_collision_exception_with(self)
	var copy := MeshInstance3D.new()
	copy.mesh = w.mesh.mesh
	for i in copy.mesh.get_surface_count():
		copy.set_surface_override_material(i, w.mesh.get_surface_override_material(i))
	b.add_child(copy)
	copy.scale = Vector3.ONE * float(model.k)
	copy.position = -w.base * float(model.k)
	piv.visible = false
	b.linear_velocity = linear_velocity * 1.1 + global_basis.x * (-4.0 if w.left else 4.0) + Vector3.UP * 3.0
	b.angular_velocity = global_basis.x * -12.0
	b.get_tree().create_timer(60.0).timeout.connect(b.queue_free)


func repair(c: Color) -> void:
	for w in wheels:
		w.off = false
		if w.node:
			w.node.visible = true
	super.repair(c)


func _horn_sound() -> String:
	return "siren" if kind == "firetruck" else ("bighorn" if kind in ["tractor", "tank"] else "beep")
