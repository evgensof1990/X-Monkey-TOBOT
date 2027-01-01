class_name Nature
extends Node3D
## Деревья: ели и лиственные, собраны из ствола и карточек с листвой, рисуются пачками.

var rng := RandomNumberGenerator.new()
var body: StaticBody3D


func build(city_spots: Array) -> void:
	rng.seed = 4
	body = StaticBody3D.new()
	add_child(body)
	var spots := city_spots.duplicate()
	var nz := FastNoiseLite.new()
	nz.seed = 3
	nz.frequency = 0.008
	var tries := 0
	while spots.size() < 2300 and tries < 14000:
		tries += 1
		var x := rng.randf_range(Layout.X0 + 20, Layout.X1 - 20)
		var z := rng.randf_range(Layout.Z0 + 20, 300)
		var n := nz.get_noise_2d(x, z)
		if n < rng.randf_range(-0.35, 0.15) or Layout.built_d(x, z) < 5.0:
			continue
		if Layout.rect_d(Layout.RUNWAY.grow(25), x, z) < 1.0 or Layout.rect_d(Layout.APRON.grow(12), x, z) < 1.0:
			continue
		if absf(x + 470) < 60 and z > 200:
			continue
		var h := Layout.height(x, z)
		if h < 0.1 or h > 62.0:
			continue
		var kind := 0 if z < -270 or x > 330 or x < -520 or rng.randf() < 0.25 else 1
		spots.append([Vector3(x, h - 0.15, z), kind, rng.randf_range(0.75, 1.5)])
	var meshes := [_spruce(), _oak()]
	var cells := {}
	for s in spots:
		var key := Vector3i(int(floorf(s[0].x / 160.0)), int(s[1]), int(floorf(s[0].z / 160.0)))
		if not cells.has(key):
			cells[key] = []
		cells[key].append(s)
		if Layout.built_d(s[0].x, s[0].z) < 60.0:
			var c := CollisionShape3D.new()
			var sh := CylinderShape3D.new()
			sh.radius = 0.28 * s[2]
			sh.height = 5.0
			c.shape = sh
			c.position = s[0] + Vector3.UP * 2.5
			body.add_child(c)
	for key in cells:
		var list: Array = cells[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[key.y]
		mm.instance_count = list.size()
		for i in list.size():
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * list[i][2] * Vector3(1, rng.randf_range(0.9, 1.15), 1))
			mm.set_instance_transform(i, Transform3D(b, list[i][0]))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		add_child(mi)


func _leaf_mat(tex: String, glow: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/leaves.gdshader")
	m.set_shader_parameter("tex", Kit.tex(tex))
	m.set_shader_parameter("glow_col", glow)
	return m


func _trunk(st: SurfaceTool, a: Vector3, b: Vector3, r0: float, r1: float, seg: int = 7) -> void:
	var d := (b - a).normalized()
	var u := d.cross(Vector3.FORWARD if absf(d.z) < 0.9 else Vector3.RIGHT).normalized()
	var v := d.cross(u)
	var L := a.distance_to(b)
	for i in seg:
		var q := [TAU * i / seg, TAU * (i + 1) / seg]
		var n0 := u * cos(q[0]) + v * sin(q[0])
		var n1 := u * cos(q[1]) + v * sin(q[1])
		var vs := [[a + n0 * r0, n0, Vector2(float(i) / seg, 0)], [a + n1 * r0, n1, Vector2(float(i + 1) / seg, 0)],
			[b + n1 * r1, n1, Vector2(float(i + 1) / seg, L * 0.4)], [b + n0 * r1, n0, Vector2(float(i) / seg, L * 0.4)]]
		for k in [0, 2, 1, 0, 3, 2]:
			st.set_normal(vs[k][1])
			st.set_uv(vs[k][2])
			st.add_vertex(vs[k][0])


func _card(st: SurfaceTool, o: Vector3, along: Vector3, side: Vector3, n: Vector3, ao0: float, ao1: float, wind: float, mid_drop: float = 0.0) -> void:
	# карточка от точки o вдоль along, ширина side; изломана посередине, чтобы не быть плоской
	var drop := Vector3.DOWN * mid_drop
	var p := [o - side, o + side, o + along * 0.55 + side, o + along * 0.55 - side, o + along + side + drop, o + along - side + drop]
	var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0.45), Vector2(0, 0.45), Vector2(1, 0), Vector2(0, 0)]
	var ao := [ao0, ao0, lerpf(ao0, ao1, 0.6), lerpf(ao0, ao1, 0.6), ao1, ao1]
	for k in [0, 1, 2, 0, 2, 3, 3, 2, 4, 3, 4, 5]:
		st.set_normal(n)
		st.set_uv(uv[k])
		st.set_color(Color(wind * (1.0 - uv[k].y), ao[k], 0))
		st.add_vertex(p[k])


func _finish(trunk: SurfaceTool, leaves: SurfaceTool, lm: Material) -> ArrayMesh:
	var m := trunk.commit()
	var bm := StandardMaterial3D.new()
	bm.albedo_texture = Kit.tex("bark_a")
	bm.normal_enabled = true
	bm.normal_texture = Kit.tex("bark_n")
	bm.roughness = 0.95
	m.surface_set_material(0, bm)
	leaves.commit(m)
	m.surface_set_material(1, lm)
	return m


func _spruce() -> ArrayMesh:
	var t := Kit.begin()
	var H := 13.0
	_trunk(t, Vector3.ZERO, Vector3(0, H * 0.96, 0), 0.24, 0.03)
	var l := Kit.begin()
	var tiers := 19
	for i in tiers:
		var k := float(i) / (tiers - 1)
		var y := lerpf(1.5, H - 0.9, pow(k, 0.92))
		var L := lerpf(3.3, 0.55, pow(k, 0.85)) * rng.randf_range(0.88, 1.1)
		var n := 8 if i < 12 else 6
		for q in n:
			var a := TAU * (q + 0.5 * (i % 2)) / n + rng.randf_range(-0.2, 0.2)
			var d := Vector3(cos(a), 0, sin(a))
			var s := Vector3.UP.cross(d)
			var al := (d * L * rng.randf_range(0.85, 1.1)) + Vector3.UP * L * lerpf(-0.22, 0.25, k)
			_card(l, Vector3(0, y + rng.randf_range(-0.15, 0.15), 0), al, s * L * 0.36, (d * 0.55 + Vector3.UP).normalized(), 0.25, 1.0, 1.0, L * 0.10)
	# макушка
	for q in 3:
		var a := PI * q / 3
		_card(l, Vector3(0, H - 1.5, 0), Vector3.UP * 1.9, Vector3(cos(a), 0, sin(a)) * 0.4, Vector3(sin(a), 0.5, -cos(a)).normalized(), 0.8, 1.0, 0.6)
	return _finish(t, l, _leaf_mat("spruce", Color(0.28, 0.42, 0.10)))


func _oak() -> ArrayMesh:
	var t := Kit.begin()
	_trunk(t, Vector3.ZERO, Vector3(0.1, 3.4, 0), 0.30, 0.20, 9)
	var clumps := [[Vector3(0, 6.6, 0), 2.3], [Vector3(1.7, 5.3, 0.5), 1.8], [Vector3(-1.6, 5.5, 0.8), 1.8], [Vector3(0.3, 5.2, -1.8), 1.8], [Vector3(-0.3, 5.0, 1.9), 1.6]]
	for c in clumps:
		_trunk(t, Vector3(0.1, 3.3, 0), c[0], 0.15, 0.04, 6)
	var l := Kit.begin()
	var mid := Vector3(0, 5.4, 0)
	for c in clumps:
		for i in 26:
			var d := Vector3(rng.randfn(), rng.randfn() * 0.85, rng.randfn()).normalized()
			var p: Vector3 = c[0] + d * c[1] * rng.randf_range(0.55, 1.0)
			var n := ((p - mid).normalized() * 0.8 + d * 0.5 + Vector3.UP * 0.25).normalized()
			var u := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).cross(d + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.5).normalized()
			var v := u.cross(d).normalized()
			var S := rng.randf_range(0.95, 1.35)
			var ao := clampf((p - mid).length() / 3.2, 0.25, 1.0) * clampf(remap(p.y, 3.4, 7.0, 0.6, 1.05), 0.5, 1.0)
			_card(l, p - v * S, v * S * 2.0, u * S, n, ao, ao, 0.8)
	return _finish(t, l, _leaf_mat("leaves", Color(0.55, 0.58, 0.10)))
