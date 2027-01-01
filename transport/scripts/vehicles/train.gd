class_name Train
extends Node3D
## Поезд: локомотив, вагоны и платформа для машин. Сам ходит по кругу со станцией,
## но можно залезть в кабину и вести. Всё, что стоит на рельсах, разлетается.

const STOP := 231.0          # где голова поезда останавливается у перрона (по ходу)

var kind := "train"
var title := "Поезд"
var driver: Node = null
var ctl := {}
var damage := 0.0
var carrier: Node3D = null
var cam := [26.0, 9.0, 3.5]
var size := Vector3(3, 4, 18)
var curve: Curve3D
var L := 0.0
var d := STOP
var v := 0.0
var wait := 20.0
var cars: Array = []          # {body, off, half}
var bay: CargoBay
var in_water := false
var _horn: AudioStreamPlayer3D
var _eng: AudioStreamPlayer3D
var _hit := {}
var _honk := 0.0
var _leaving := false


func _ready() -> void:
	add_to_group("rides")
	curve = Layout.rail_curve()
	L = curve.get_baked_length()
	var off := 9.0
	for k in ["loco", "wagon", "wagon", "flat"]:
		var b := AnimatableBody3D.new()
		b.sync_to_physics = false
		b.set_script(load("res://scripts/vehicles/train_car.gd"))
		b.train = self
		add_child(b)
		var ln := 18.0
		match k:
			"loco": _loco(b)
			"wagon": _wagon(b)
			"flat": _flat(b)
		cars.append({"body": b, "off": off, "half": ln * 0.5 - 2.5, "kind": k})
		off += ln + 0.9
	bay = CargoBay.new(cars[3].body, AABB(Vector3(-1.8, 1.0, -9), Vector3(3.6, 4, 18)))
	_place(0.016)


func _loco(b: Node3D) -> void:
	var m := CarSkin.load_model(b, "train", 18.0, true, false)
	(m.root as Node3D).scale = Vector3(5.6, 5.5, 5.62)
	m.root.position.y = 0.12
	Kit.col_box(b, Vector3(2.9, 3.7, 17.6), Vector3(0, 2.05, 0))
	for s in [-0.7, 0.7]:
		var l := SpotLight3D.new()
		l.position = Vector3(s, 1.6, -9.0)
		l.light_energy = 7.0
		l.spot_range = 60.0
		l.spot_angle = 22.0
		l.light_volumetric_fog_energy = 5.0
		l.light_color = Color(1, 0.94, 0.8)
		b.add_child(l)


func _bogies(b: Node3D) -> void:
	var dark := Kit.mat(Color(0.06, 0.06, 0.065), 0.6, 0.5)
	for z in [-6.0, 6.0]:
		Kit.box(b, Vector3(2.3, 0.4, 3.4), Vector3(0, 0.75, z), dark)
		for dz in [-1.1, 1.1]:
			for s in [-0.76, 0.76]:
				Kit.cyl(b, 0.46, 0.14, Vector3(s, 0.62, z + dz), Kit.mat(Color(0.3, 0.28, 0.27), 0.35, 0.9), Vector3(0, 0, PI / 2))


func _wagon(b: Node3D) -> void:
	_bogies(b)
	var body := Kit.mat(Color(0.20, 0.21, 0.23), 0.3, 0.35)
	var cream := Kit.mat(Color(0.80, 0.76, 0.66), 0.35, 0.1)
	var red := Kit.mat(Color(0.62, 0.05, 0.04), 0.35, 0.2)
	Kit.mesh(b, Kit.loft([[-8.9, 2.75, 3.0, 2.55, 5.5], [-8.7, 2.9, 3.1, 2.55, 5.5], [8.7, 2.9, 3.1, 2.55, 5.5], [8.9, 2.75, 3.0, 2.55, 5.5]], 40), body)
	for s in [-1.0, 1.0]:
		Kit.box(b, Vector3(0.03, 0.5, 17.4), Vector3(s * 1.452, 1.65, 0), cream)
		Kit.box(b, Vector3(0.035, 0.1, 17.4), Vector3(s * 1.453, 1.98, 0), red)
		for i in 8:
			Kit.box(b, Vector3(0.04, 0.85, 1.5), Vector3(s * 1.452, 2.75, -6.4 + i * 1.83), Kit.mat(Color(1.0, 0.82, 0.52), 0.12, 0.0, 0.55) if i % 3 else Kit.glass())
		for z in [-8.0, 8.0]:
			Kit.box(b, Vector3(0.05, 2.1, 0.95), Vector3(s * 1.455, 2.3, z), cream)
	Kit.box(b, Vector3(1.6, 0.25, 12), Vector3(0, 4.15, 0), Kit.mat(Color(0.3, 0.3, 0.3), 0.6, 0.3))
	Kit.col_box(b, Vector3(2.9, 3.6, 17.8), Vector3(0, 2.3, 0))


func _flat(b: Node3D) -> void:
	_bogies(b)
	Kit.box(b, Vector3(3.3, 0.3, 17.6), Vector3(0, 1.05, 0), Kit.tmat("bark", Color(1.5, 1.2, 0.9), 0.6, 0.8))
	Kit.box(b, Vector3(3.36, 0.25, 17.7), Vector3(0, 0.86, 0), Kit.mat(Color(0.5, 0.12, 0.06), 0.5, 0.3))
	for z in [-8.7, 8.7]:
		Kit.box(b, Vector3(3.3, 0.9, 0.12), Vector3(0, 1.6, z), Kit.mat(Color(0.5, 0.12, 0.06), 0.5, 0.3))
		Kit.col_box(b, Vector3(3.3, 0.9, 0.12), Vector3(0, 1.6, z))
	Kit.col_box(b, Vector3(3.3, 0.7, 17.6), Vector3(0, 0.85, 0))
	Kit.label(b, "МАШИНЫ — СЮДА", Vector3(1.69, 0.87, 0), 0.24).rotation.y = PI / 2


func head() -> Node3D:
	return cars[0].body


func speed() -> float:
	return v


func hint() -> String:
	return "B — гудок"


func can_enter() -> bool:
	return driver == null


func enter(p: Node) -> void:
	driver = p
	ctl = {}


func leave() -> void:
	driver = null
	ctl = {}
	wait = 6.0


func exit_pos() -> Vector3:
	var b := head()
	return b.global_position + b.global_basis.x * 3.2 + Vector3.UP * (0.4 if absf(d - STOP) > 40 else 1.4)


func horn(on: bool) -> void:
	if _horn == null:
		_horn = Snd.loop(head(), "trainhorn", 30.0)
	if on and not _horn.playing:
		_horn.volume_db = 2.0
		_horn.play()
	elif not on and _horn.playing:
		_horn.stop()


func _at(s: float) -> Vector3:
	return curve.sample_baked(fposmod(s, L), true)


func _place(dt: float) -> void:
	for c in cars:
		var s: float = d - c.off
		var a := _at(s + c.half)
		var b := _at(s - c.half)
		var t := Transform3D(Basis.looking_at(a - b, Vector3.UP), (a + b) * 0.5 + Vector3.UP * 0.04)
		var body: Node3D = c.body
		body.vel = (t.origin - body.global_position) / dt if body.placed else Vector3.ZERO
		body.placed = true
		body.global_transform = t


func _physics_process(dt: float) -> void:
	if _eng == null:
		_eng = Snd.loop(head(), "diesel", 26.0)
		_eng.play()
	var target := 0.0
	_honk = maxf(0.0, _honk - dt)
	if driver:
		var g := float(ctl.get("gas", 0.0))
		var br := float(ctl.get("brake", 0.0))
		if g > 0.05:
			v = move_toward(v, 46.0 * g, dt * 3.2)
		elif br > 0.05:
			v = move_toward(v, -8.0, dt * (9.0 if v > 0 else 2.5) * br)
		else:
			v = move_toward(v, 0.0, dt * 0.5)
		horn(bool(ctl.get("horn", false)))
	else:
		# автомат: подъезжаем к станции, стоим, едем дальше
		if wait > 0.0:
			wait -= dt
			v = move_toward(v, 0.0, dt * 6.0)
			if wait <= 0.0:
				_honk = 1.2
				_leaving = true
		else:
			target = 21.0
			var left := fposmod(STOP - d, L)
			if _leaving:
				_leaving = left < 20.0 or left > L - 100.0
			elif left < 110.0:
				target = clampf(sqrt(maxf(left - 0.5, 0.0) * 3.6), 0.6, 21.0)
			if not _leaving and left < 1.0 and v < 3.0:
				wait = 22.0
				target = 0.0
			v = move_toward(v, target, dt * (2.2 if target > v else 5.0))
		for c in Layout.crossings():
			var q := curve.get_closest_offset(c[0])
			if absf(fposmod(q - d, L) - 70.0) < 2.0 and v > 5.0:
				_honk = 1.4
		horn(_honk > 0.0)
	# машины на платформе закрепляем, пока поезд едет
	if absf(v) > 1.2 and bay.items.is_empty() and Engine.get_physics_frames() % 20 == 0:
		bay.stow()
		if not bay.items.is_empty() and Game.world:
			Game.world.on_loaded(self, bay.items)
	elif absf(v) < 0.3 and not bay.items.is_empty():
		bay.release()
	d = fposmod(d + v * dt, L)
	_place(dt)
	_eng.pitch_scale = clampf(0.6 + absf(v) * 0.022, 0.5, 2.0)
	_eng.volume_db = linear_to_db(0.35 + minf(absf(v) * 0.015, 0.4))
	if absf(v) > 1.0:
		_ram()


func _ram() -> void:
	# удар поезда: машину сносит вперёд и вбок
	var h := head()
	var now := Time.get_ticks_msec()
	var dir := -h.global_basis.z * signf(v)
	for r in get_tree().get_nodes_in_group("rides"):
		if not r is Vehicle or r.carrier != null or r.freeze:
			continue
		var l: Vector3 = h.to_local(r.global_position + Vector3.UP)
		if absf(l.x) < 1.6 + r.size.x * 0.45 and absf(l.y) < 5.0 and l.z * signf(v) < -6.0 and absf(l.z) < 9.6 + r.size.z * 0.4 + absf(v) * 0.03:
			if now - int(_hit.get(r, 0)) < 900:
				continue
			_hit[r] = now
			var s := 1.0 if l.x >= 0.0 else -1.0
			var k := clampf(4000.0 / r.mass, 0.15, 1.0)
			r.sleeping = false
			r.linear_velocity = dir * absf(v) * 1.15 * lerpf(0.7, 1.0, k) + h.global_basis.x * s * (4.0 + absf(v) * 0.25) + Vector3.UP * (2.5 + absf(v) * 0.16)
			r.angular_velocity = Vector3(randf_range(-2, 2), randf_range(-3, 3), randf_range(-2, 2)) * (0.4 + absf(v) * 0.05)
			r.take_hit(r.to_local(h.global_position + dir * 9.0 + Vector3.UP * 1.0), clampf(absf(v) * 0.9, 3.0, 26.0), self)
			r._hit_cd = 0.5
			if Game.world:
				Game.world.on_train_hit(self, r)
