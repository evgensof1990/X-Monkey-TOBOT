class_name FlightRoute
## Рейс грузового самолёта: стоит с открытой рампой, потом взлетает, делает круг
## над морем и городом, садится и возвращается на место. Всё, что тайно загрузили, летит с ним.

const PTS := [  # позиция, скорость
	[Vector3(-398, 0, 20), 0.0], [Vector3(-430, 0, 20), 9.0], [Vector3(-462, 0, -5), 9.0], [Vector3(-470, 0, -60), 15.0], [Vector3(-470, 0, -290), 15.0],
	[Vector3(-464, 0, -322), 7.0], [Vector3(-470, 0, -338), 6.0], [Vector3(-476, 0, -322), 6.0], [Vector3(-470, 0, -290), 12.0], [Vector3(-470, 0, -60), 46.0],
	[Vector3(-470, 1, 40), 54.0], [Vector3(-470, 34, 250), 58.0], [Vector3(-450, 80, 480), 60.0], [Vector3(-280, 115, 680), 60.0], [Vector3(0, 125, 700), 60.0], [Vector3(260, 125, 520), 60.0],
	[Vector3(350, 125, 200), 60.0], [Vector3(240, 125, -90), 60.0], [Vector3(20, 122, -180), 60.0], [Vector3(-130, 120, 20), 60.0], [Vector3(-120, 118, 330), 60.0], [Vector3(-200, 110, 620), 58.0],
	[Vector3(-360, 92, 760), 54.0], [Vector3(-466, 66, 660), 50.0], [Vector3(-470, 30, 440), 46.0], [Vector3(-470, 0, 190), 42.0], [Vector3(-470, 0, 80), 26.0],
	[Vector3(-470, 0, -20), 10.0], [Vector3(-452, 0, -52), 8.0], [Vector3(-420, 0, -50), 8.0], [Vector3(-392, 0, -25), 7.0], [Vector3(-380, 0, 8), 5.0], [Vector3(-398, 0, 20), 2.5],
]

var plane: Airplane
var curve := Curve3D.new()
var marks := PackedFloat32Array()
var L := 0.0
var d := 0.0
var v := 0.0
var wait := 70.0
var flying := false
var velocity := Vector3.ZERO
var sign: Label3D
var _prev := Vector3.ZERO


func _init(p: Airplane) -> void:
	plane = p
	curve.bake_interval = 2.0
	for i in PTS.size():
		var a: Vector3 = PTS[maxi(i - 1, 0)][0]
		var b: Vector3 = PTS[i][0]
		var c: Vector3 = PTS[mini(i + 1, PTS.size() - 1)][0]
		var t := (c - a)
		if t.length() > 0.01:
			t = t.normalized()
		var la := a.distance_to(b) * 0.36
		var lc := c.distance_to(b) * 0.36
		if b.y == 0.0:
			t.y = 0.0
		curve.add_point(b, -t * la, t * lc)
	L = curve.get_baked_length()
	var o := 0.0
	for i in PTS.size():
		if i == 0:
			marks.append(0.0)
			continue
		# отметки расстояния по порядку точек
		var best := o
		var bd := 1e9
		var s := o
		while s < minf(o + 700.0, L):
			var q := curve.sample_baked(s).distance_to(PTS[i][0])
			if q < bd:
				bd = q
				best = s
			elif bd < 4.0 and q > bd + 20.0:
				break
			s += 2.0
		marks.append(best)
		o = best + 1.0
	marks[-1] = L
	p.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	p.freeze = true
	p.global_transform = _pose(0.0)


func stop() -> void:
	plane.freeze = false
	plane.linear_velocity = Vector3.ZERO
	if sign:
		sign.text = "УГНАЛИ!"


func _pose(s: float) -> Transform3D:
	var p := curve.sample_baked(s, true)
	var a := curve.sample_baked(maxf(s - 6.0, 0.0), true)
	var b := curve.sample_baked(minf(s + 6.0, L), true)
	if s < 6.0:
		a = p
	if s > L - 6.0:
		b = p
	var f := (b - a).normalized()
	var f2 := (curve.sample_baked(minf(s + 46.0, L), true) - p)
	var bank := 0.0
	if p.y > 6.0 and f2.length() > 1.0:
		bank = clampf(f.cross(f2.normalized()).y * 2.2, -0.7, 0.7) * smoothstep(6.0, 30.0, p.y)
	return Transform3D(Basis.looking_at(f, Vector3.UP) * Basis(Vector3.BACK, bank), p)


func _target_v(s: float) -> float:
	for i in range(1, marks.size()):
		if s <= marks[i]:
			var k := (s - marks[i - 1]) / maxf(marks[i] - marks[i - 1], 1.0)
			return lerpf(PTS[i - 1][1], PTS[i][1], k)
	return 0.0


func step(dt: float) -> void:
	if not flying:
		plane.throttle = 0.0
		plane.engine_sound("prop", 1.0, 0.0)
		wait -= dt
		if sign:
			sign.text = "РЕЙС ЧЕРЕЗ %d с" % maxi(0, int(ceilf(wait)))
		if wait < 4.0 and plane.ramp_to > 0.5:
			plane.toggle_ramp()
		if wait <= 0.0 and plane.ramp == 0.0:
			flying = true
			d = 0.0
			v = 1.0
			if Game.world and not plane.bay.items.is_empty():
				Game.world.on_takeoff(plane)
		velocity = Vector3.ZERO
		return
	if sign:
		sign.text = "В ПОЛЁТЕ"
	v = move_toward(v, maxf(_target_v(d), 1.5), dt * 8.0)
	d = minf(d + v * dt, L)
	var t := _pose(d)
	velocity = (t.origin - plane.global_position) / dt
	plane.global_transform = t
	plane.throttle = clampf(v / 50.0, 0.25, 1.0)
	plane.engine_sound("prop", 0.6 + v * 0.011, 0.7, 24.0)
	if d >= L - 0.5:
		flying = false
		wait = 60.0
		velocity = Vector3.ZERO
		if Game.world:
			Game.world.on_landed(plane)
		plane.toggle_ramp()
