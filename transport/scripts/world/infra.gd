class_name Infra
extends Node3D
## Мосты, рельсы, вокзал, порт и аэродром.

var crossings: Array[Crossing] = []
var rng := RandomNumberGenerator.new()


func build() -> void:
	rng.seed = 8
	_bridges()
	_rails()
	_station()
	_port()
	_airport()
	for c in Layout.crossings():
		var x := Crossing.new()
		x.position = c[0]
		x.rotation.y = 0.0 if c[1] else PI / 2
		add_child(x)
		crossings.append(x)


func _bridges() -> void:
	var conc := Kit.tmat("concrete", Color(0.95, 0.92, 0.86), 0.25)
	var steel := Kit.mat(Color(0.20, 0.27, 0.25), 0.5, 0.6)
	for b in Layout.bridges():
		var z: float = b[0]
		var w: float = b[1]
		var x := Layout.river_x(z)
		var L := 92.0
		# проезжая часть продолжает дорогу тем же материалом земли
		Kit.static_box(self, Vector3(L, 0.8, w * 2.0), Vector3(x, -0.39, z), Kit.ground_mat(not b[2]))
		for s in [-1.0, 1.0]:
			Kit.box(self, Vector3(L, 1.1, 0.5), Vector3(x, -0.50, z + s * (w + 0.2)), conc)
			Kit.box(self, Vector3(L, 1.0, 0.7), Vector3(x, -1.1, z + s * w * 0.6), conc)
		for px in [-22.0, 0.0, 22.0]:
			Kit.static_box(self, Vector3(1.8, 12, w * 1.7), Vector3(x + px, -7.2, z), conc)
			Kit.box(self, Vector3(2.6, 0.8, w * 2.0 + 0.8), Vector3(x + px, -1.5, z), conc)
		if b[2]:
			# решётчатые фермы железнодорожного моста
			for s in [-1.0, 1.0]:
				var zz: float = z + s * (w + 0.1)
				Kit.static_box(self, Vector3(66, 0.3, 0.3), Vector3(x, 6.0, zz), steel)
				Kit.static_box(self, Vector3(74, 0.5, 0.3), Vector3(x, 0.3, zz), steel)
				for i in 12:
					var x0 := x - 33 + i * 6.0
					var up := i % 2 == 0
					var a := atan2(5.7, 6.0) * (1 if up else -1)
					if i < 11:
						Kit.box(self, Vector3(8.3, 0.22, 0.22), Vector3(x0 + 3, 3.15, zz), steel, Vector3(0, 0, -a if not up else -a))
					Kit.box(self, Vector3(0.2, 5.7, 0.22), Vector3(x0, 3.15, zz), steel)
			for i in 12:
				Kit.box(self, Vector3(0.2, 0.25, w * 2.0), Vector3(x - 33 + i * 6.0, 6.0, z), steel)
		else:
			# перила из секций: сильный удар — и секция летит в реку вместе с машиной
			for i in 15:
				for s in [-1.0, 1.0]:
					var p := Prop.make("rail")
					p.position = Vector3(x - 42 + i * 6.0, 0, z + s * (w - 0.3))
					p.rotation.y = 0.0 if s > 0 else PI
					add_child(p)


func _rails() -> void:
	var curve := Layout.rail_curve()
	var L := curve.get_baked_length()
	var st := Kit.begin()
	var n := int(L / 1.5)
	var prof := [Vector2(-0.075, 0.0), Vector2(-0.03, 0.05), Vector2(-0.036, 0.16), Vector2(0.036, 0.16), Vector2(0.03, 0.05), Vector2(0.075, 0.0)]
	for off in [-0.76, 0.76]:
		var prev: Array = []
		for i in n + 1:
			var d := fmod(L * i / n, L)
			var p := curve.sample_baked(d)
			var q := curve.sample_baked(fmod(d + 0.5, L))
			var t := (q - p).normalized()
			var r := t.cross(Vector3.UP)
			var cur := []
			for v in prof:
				cur.append(p + r * (off + v.x) + Vector3.UP * v.y)
			if not prev.is_empty():
				for k in prof.size() - 1:
					var e: Vector3 = (r * (prof[k + 1].x - prof[k].x) + Vector3.UP * (prof[k + 1].y - prof[k].y)).normalized()
					var nn := t.cross(e) * -1.0
					for v in [prev[k], cur[k + 1], prev[k + 1], prev[k], cur[k], cur[k + 1]]:
						st.set_normal(nn)
						st.add_vertex(v)
			prev = cur
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.42, 0.37, 0.34)
	m.metallic = 0.85
	m.roughness = 0.32
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	Kit.commit(st, self, m, false)


func _station() -> void:
	var conc := Kit.tmat("concrete", Color(1, 0.97, 0.92), 0.3)
	Kit.static_box(self, Vector3(84, 1.1, 6), Vector3(36, 0.55, -245.0), conc)
	Kit.box(self, Vector3(84, 0.02, 0.3), Vector3(36, 1.11, -247.5), Kit.mat(Color(0.9, 0.75, 0.1), 0.6))
	var steel := Kit.mat(Color(0.12, 0.25, 0.22), 0.4, 0.5)
	for i in 8:
		Kit.cyl(self, 0.12, 4.0, Vector3(8 + i * 8, 3.1, -244.2), steel)
	Kit.box(self, Vector3(64, 0.2, 5.5), Vector3(36, 5.2, -244.6), steel, Vector3(0.06, 0, 0))
	Kit.label(self, "ВОКЗАЛ", Vector3(36, 4.5, -247.0), 0.9).rotation.y = PI
	# ступени-пандус к перрону
	var s := Kit.static_box(self, Vector3(8, 0.2, 7), Vector3(12, 0.45, -238.8), conc, Vector3(0.158, 0, 0))
	s.name = "pandus"
	var st := Kit.begin()
	var body := StaticBody3D.new()
	add_child(body)
	Kit.st_box(st, Vector3(36, 3.2, -222), Vector3(34, 6.4, 12), Color(0.62, 0.36, 0.25), 3.3, 3, 0.0, 4.0, 6.4)
	Kit.st_box(st, Vector3(36, 6.6, -222), Vector3(35, 0.5, 13), Color(0.75, 0.7, 0.62), 3.3, 20)
	Kit.st_box(st, Vector3(36, 9, -222), Vector3(8, 5, 8), Color(0.62, 0.36, 0.25), 4.3, 0, 0.0, 4.0, 5.0)
	Kit.col_box(body, Vector3(34, 11, 12), Vector3(36, 5.5, -222))
	Kit.commit(st, self, Kit.building_mat())
	Kit.cyl(self, 1.4, 0.15, Vector3(36, 10.2, -217.9), Kit.mat(Color(0.95, 0.93, 0.85), 0.4, 0, 0.6), Vector3(PI / 2, 0, 0))
	Kit.box(self, Vector3(0.1, 1.1, 0.05), Vector3(36, 10.6, -217.8), Kit.mat(Color(0.05, 0.05, 0.05)))
	Kit.box(self, Vector3(0.8, 0.1, 0.05), Vector3(36.35, 10.2, -217.8), Kit.mat(Color(0.05, 0.05, 0.05)))


func _container(p: Vector3, yaw: float, c: Color) -> void:
	var m := Kit.mat(c, 0.55, 0.4)
	var s := StaticBody3D.new()
	s.position = p
	s.rotation.y = yaw
	add_child(s)
	var st := Kit.begin()
	# гофрированные стенки
	for side in [-1.0, 1.0]:
		for i in 30:
			var x := -5.9 + i * 0.4
			Kit.st_box(st, Vector3(x, 1.3, side * 1.2), Vector3(0.2, 2.5, 0.08), Color.WHITE, 0, 20)
	Kit.st_box(st, Vector3(0, 1.3, 0), Vector3(12.0, 2.5, 2.34), Color.WHITE, 0, 20)
	for e in [[0.0, 1], [2.6, 1]]:
		Kit.st_box(st, Vector3(0, 0.06 + e[0] * 0.96, 0), Vector3(12.2, 0.14, 2.5), Color.WHITE, 0, 20)
	Kit.commit(st, s, m)
	Kit.col_box(s, Vector3(12.2, 2.6, 2.5), Vector3(0, 1.3, 0))


func _port() -> void:
	var conc := Kit.tmat("concrete", Color(0.85, 0.83, 0.78), 0.2)
	var q := Layout.QUAY
	# стенка причала: южная и боковые
	Kit.static_box(self, Vector3(q.size.x + 2, 14, 4), Vector3(q.get_center().x, -6.97, 300.4), conc)
	for i in 34:
		Kit.cyl(self, 0.45, 2.6, Vector3(q.position.x + 4 + i * 6.8, -1.4, 302.6), Kit.mat(Color(0.04, 0.04, 0.045), 0.9), Vector3.ZERO, 0.45, 12)
	for i in 14:
		var b := Kit.cyl(self, 0.22, 0.6, Vector3(q.position.x + 8 + i * 19, 0.3, 300.6), Kit.mat(Color(0.1, 0.1, 0.1), 0.5, 0.6), Vector3.ZERO, 0.28)
		b.name = "bollard%d" % i
	# контейнеры
	var cols := [Color(0.55, 0.12, 0.08), Color(0.08, 0.22, 0.42), Color(0.10, 0.34, 0.20), Color(0.72, 0.42, 0.08), Color(0.5, 0.5, 0.5)]
	for i in 3:
		for j in 4:
			for k in rng.randi_range(1, 3):
				_container(Vector3(194 + i * 13.2, k * 2.62 - 2.62, 251 + j * 3.2), 0, cols[rng.randi() % 5])
	for j in 3:
		for k in rng.randi_range(1, 2):
			_container(Vector3(-30 + j * 3.3, k * 2.62 - 2.62, 260), PI / 2, cols[rng.randi() % 5])
	# портовый кран
	var yel := Kit.mat(Color(0.78, 0.45, 0.05), 0.45, 0.4)
	for cx in [205.0]:
		for sx in [-7.0, 7.0]:
			for z in [270.0, 294.0]:
				Kit.static_box(self, Vector3(1.2, 24, 1.2), Vector3(cx + sx, 12, z), yel)
			Kit.box(self, Vector3(1.0, 1.0, 24), Vector3(cx + sx, 23, 282), yel)
			Kit.box(self, Vector3(0.6, 0.6, 30), Vector3(cx + sx, 14, 282), yel, Vector3(0.6, 0, 0))
			Kit.box(self, Vector3(1.0, 1.4, 74), Vector3(cx + sx * 0.3, 25, 298), yel)
			Kit.box(self, Vector3(0.25, 0.25, 38), Vector3(cx + sx * 0.3, 31, 312), yel, Vector3(0.38, 0, 0))
		Kit.box(self, Vector3(16, 1.2, 1.2), Vector3(cx, 24, 270), yel)
		Kit.box(self, Vector3(16, 1.2, 1.2), Vector3(cx, 24, 294), yel)
		Kit.box(self, Vector3(1, 16, 1), Vector3(cx, 32, 294), yel)
		Kit.box(self, Vector3(4, 2.4, 3.4), Vector3(cx, 23, 304), Kit.mat(Color(0.8, 0.8, 0.78), 0.5))
	# склад
	var st := Kit.begin()
	Kit.st_box(st, Vector3(52, 4, 256), Vector3(36, 8, 13), Color(0.45, 0.52, 0.55), 9, 21)
	Kit.st_box(st, Vector3(52, 8.2, 256), Vector3(37, 0.5, 14), Color(0.3, 0.33, 0.35), 9, 21)
	Kit.commit(st, self, Kit.building_mat())
	var wb := StaticBody3D.new()
	add_child(wb)
	Kit.col_box(wb, Vector3(36, 8, 13), Vector3(52, 4, 256))
	for i in 3:
		Kit.box(self, Vector3(6, 5, 0.2), Vector3(41 + i * 11, 2.5, 262.6), Kit.mat(Color(0.62, 0.63, 0.6), 0.5, 0.5))
	Kit.label(self, "МОРСКОЙ ПОРТ", Vector3(52, 6.5, 262.7), 1.5)
	# мол с маяком
	for i in 16:
		var z := 306.0 + i * 7.5
		Kit.static_box(self, Vector3(6, 9, 7.6), Vector3(-36, -4.0, z), conc)
	Kit.cyl(self, 3.4, 22, Vector3(-36, 11, 424), Kit.mat(Color(0.85, 0.83, 0.78), 0.6), Vector3.ZERO, 2.1, 28)
	for i in 3:
		Kit.cyl(self, 3.1 - i * 0.38, 3.2, Vector3(-36, 5 + i * 6.5, 424), Kit.mat(Color(0.65, 0.07, 0.05), 0.5), Vector3.ZERO, 2.92 - i * 0.38, 28)
	Kit.cyl(self, 2.8, 0.4, Vector3(-36, 22.2, 424), Kit.mat(Color(0.2, 0.2, 0.2), 0.4, 0.6), Vector3.ZERO, 2.8, 24)
	Kit.cyl(self, 1.4, 2.4, Vector3(-36, 23.6, 424), Kit.mat(Color(1.0, 0.85, 0.5), 0.2, 0, 4.0))
	Kit.cyl(self, 1.9, 1.5, Vector3(-36, 25.5, 424), Kit.mat(Color(0.65, 0.07, 0.05), 0.5), Vector3.ZERO, 0.1)
	var lb := StaticBody3D.new()
	add_child(lb)
	Kit.col_box(lb, Vector3(5.5, 24, 5.5), Vector3(-36, 12, 424))
	# деревянный причал для катеров
	var wood := Kit.tmat("bark", Color(0.95, 0.85, 0.72), 0.5, 0.8)
	Kit.static_box(self, Vector3(3.4, 0.3, 34), Vector3(20, -0.9, 318), wood)
	Kit.static_box(self, Vector3(3.4, 0.3, 6.4), Vector3(20, -0.45, 303), wood, Vector3(0.155, 0, 0))
	for i in 6:
		for s in [-1.5, 1.5]:
			Kit.cyl(self, 0.16, 26, Vector3(20 + s, -13.1, 304 + i * 6), wood)


func _airport() -> void:
	var white := Kit.mat(Color(0.82, 0.83, 0.84), 0.45, 0.2)
	# ангары: сквозь них видно и можно заехать
	for h in [[-345.0, -46.0], [-345.0, -14.0]]:
		var o := Vector3(h[0], 0, h[1])
		var st := Kit.begin()
		var seg := 16
		for i in seg:
			var a0 := PI * i / seg
			var a1 := PI * (i + 1) / seg
			for s in [13.0, 12.7]:
				var v := [Vector3(-12, sin(a0) * s * 0.85, cos(a0) * s), Vector3(12, sin(a0) * s * 0.85, cos(a0) * s), Vector3(12, sin(a1) * s * 0.85, cos(a1) * s), Vector3(-12, sin(a1) * s * 0.85, cos(a1) * s)]
				var n := Vector3(0, sin((a0 + a1) * 0.5), cos((a0 + a1) * 0.5)) * (1.0 if s > 12.9 else -1.0)
				for k in ([0, 2, 1, 0, 3, 2] if s > 12.9 else [0, 1, 2, 0, 2, 3]):
					st.set_normal(n)
					st.add_vertex(v[k])
		var mi := Kit.commit(st, self, Kit.mat(Color(0.58, 0.62, 0.64), 0.45, 0.6))
		mi.position = o
		(mi.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.create_trimesh_collision()
		Kit.static_box(self, Vector3(0.3, 10.5, 24), o + Vector3(11.9, 5.2, 0), Kit.mat(Color(0.5, 0.53, 0.55), 0.5, 0.5))
		Kit.label(self, "АНГАР %d" % (1 if h[1] < -30 else 2), o + Vector3(-12.1, 9.6, 0), 1.6, Color(0.9, 0.5, 0.1)).rotation.y = -PI / 2
	# терминал
	var st2 := Kit.begin()
	Kit.st_box(st2, Vector3(-342, 4.5, 88), Vector3(18, 9, 54), Color(0.5, 0.52, 0.54), 5, 2, 0.0, 2.0, 4.5)
	Kit.st_box(st2, Vector3(-342, 9.3, 88), Vector3(24, 0.6, 58), Color(0.85, 0.85, 0.85), 5, 20)
	Kit.commit(st2, self, Kit.building_mat())
	var tb := StaticBody3D.new()
	add_child(tb)
	Kit.col_box(tb, Vector3(18, 9.5, 54), Vector3(-342, 4.7, 88))
	Kit.label(self, "АЭРОПОРТ", Vector3(-354.2, 9.5, 88), 2.6, Color(0.2, 0.5, 0.9)).rotation.y = -PI / 2
	# вышка
	Kit.static_box(self, Vector3(5, 20, 5), Vector3(-342, 10, 30), Kit.tmat("concrete", Color(1, 0.98, 0.94), 0.25))
	Kit.cyl(self, 4.4, 3.2, Vector3(-342, 21.6, 30), Kit.glass(), Vector3.ZERO, 5.4, 8)
	Kit.cyl(self, 5.8, 0.6, Vector3(-342, 23.5, 30), white, Vector3.ZERO, 5.2, 8)
	Kit.cyl(self, 0.1, 6, Vector3(-342, 26.5, 30), Kit.mat(Color(0.8, 0.1, 0.1), 0.5))
	# огни полосы
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var sm := SphereMesh.new()
	sm.radius = 0.14
	sm.height = 0.28
	sm.radial_segments = 8
	sm.rings = 4
	mm.mesh = sm
	var r := Layout.RUNWAY
	mm.instance_count = 60
	for i in 60:
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(r.position.x - 1.2 if i % 2 == 0 else r.end.x + 1.2, 0.15, r.position.y + (i / 2) * 20.0 + 4)))
	var ml := MultiMeshInstance3D.new()
	ml.multimesh = mm
	ml.material_override = Kit.mat(Color(1.0, 0.85, 0.55), 0.4, 0, 6.0)
	ml.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ml)
	# ветроуказатель
	Kit.cyl(self, 0.08, 6, Vector3(-440, 3, 128), white)
	Kit.cyl(self, 0.5, 3, Vector3(-440, 5.8, 129.6), Kit.mat(Color(0.95, 0.3, 0.05), 0.8), Vector3(PI / 2 + 0.2, 0, 0), 0.22)
