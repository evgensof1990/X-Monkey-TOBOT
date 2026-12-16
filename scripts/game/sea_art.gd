class_name SeaArt
## Подводная «живность», нарисованная кодом: рыбка для стай и медуза.
## Меши строятся один раз и кэшируются.

static var _fish: ArrayMesh
static var _fish_mat: ShaderMaterial
static var _bell: ArrayMesh
static var _tent: ArrayMesh
static var _arms: ArrayMesh


## Рыбка длиной ~0.44: нос смотрит в −Z, хвост в +Z.
## COLOR: r — брюшко, b — плавники (используется шейдером fish_school).
static func fish_mesh() -> ArrayMesh:
	if _fish:
		return _fish
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const RINGS := 12
	const SEG := 12
	var z0 := -0.2
	var z1 := 0.1
	var rows: Array = []
	for i in RINGS + 1:
		var t := float(i) / RINGS
		var f := maxf(sin(PI * pow(t, 0.62)), 0.1)
		if i == 0:
			f = 0.04
		var hh := 0.072 * f
		var ww := 0.03 * f
		var z := lerpf(z0, z1, t)
		var ring: Array = []
		for j in SEG:
			var a := TAU * j / SEG
			var p := Vector3(cos(a) * ww, sin(a) * hh, z)
			var n := Vector3(cos(a) / maxf(ww, 0.001), sin(a) / maxf(hh, 0.001), (0.6 if i < 2 else 0.0)).normalized()
			ring.append([p, n, clampf(-sin(a) * 1.4, 0.0, 1.0)])
		rows.append(ring)
	for i in RINGS:
		for j in SEG:
			var j2 := (j + 1) % SEG
			var q := [rows[i][j], rows[i + 1][j], rows[i + 1][j2], rows[i][j], rows[i + 1][j2], rows[i][j2]]
			for v in q:
				st.set_color(Color(float(v[2]), 0, 0))
				st.set_normal(v[1])
				st.add_vertex(v[0])
	var fin := func(pts: Array) -> void:
		for k in range(1, pts.size() - 1):
			for p in [pts[0], pts[k], pts[k + 1]]:
				st.set_color(Color(0, 0, 1))
				st.set_normal(Vector3.RIGHT)
				st.add_vertex(p)
	# хвост-«вилка»
	fin.call([Vector3(0, 0, 0.08), Vector3(0, 0.1, 0.25), Vector3(0, 0.02, 0.19)])
	fin.call([Vector3(0, 0, 0.08), Vector3(0, 0.02, 0.19), Vector3(0, -0.02, 0.19)])
	fin.call([Vector3(0, 0, 0.08), Vector3(0, -0.02, 0.19), Vector3(0, -0.1, 0.25)])
	# спинной и брюшной плавники
	fin.call([Vector3(0, 0.065, -0.07), Vector3(0, 0.12, 0.0), Vector3(0, 0.05, 0.06)])
	fin.call([Vector3(0, -0.06, -0.02), Vector3(0, -0.06, 0.05), Vector3(0, -0.095, 0.04)])
	# грудные плавнички
	for s in [-1.0, 1.0]:
		var b := Vector3(0.028 * s, -0.01, -0.09)
		for p in [b, b + Vector3(0.05 * s, -0.03, 0.05), b + Vector3(0.01 * s, -0.035, 0.03)]:
			st.set_color(Color(0, 0, 1))
			st.set_normal(Vector3(0, -1, 0))
			st.add_vertex(p)
	_fish = st.commit()
	return _fish


static func fish_material() -> ShaderMaterial:
	if _fish_mat:
		return _fish_mat
	_fish_mat = ShaderMaterial.new()
	_fish_mat.shader = load("res://shaders/fish_school.gdshader")
	return _fish_mat


## Купол: полусфера с волнистым краем, высота ~0.45, радиус ~0.6.
static func _bell_mesh() -> ArrayMesh:
	if _bell:
		return _bell
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const RINGS := 10
	const SEG := 32
	var rows: Array = []
	for i in RINGS + 1:
		var th := lerpf(0.0, 1.75, float(i) / RINGS)
		var ring: Array = []
		for j in SEG + 1:
			var a := TAU * j / SEG
			var scal := 1.0 + (0.07 * sin(a * 16.0) if i == RINGS else 0.0)
			var r := sin(th) * 0.6 * scal
			var y := cos(th) * 0.45
			var p := Vector3(cos(a) * r, y, sin(a) * r)
			ring.append([p, Vector3(cos(a) * sin(th) / 0.6, cos(th) / 0.45, sin(a) * sin(th) / 0.6).normalized()])
		rows.append(ring)
	for i in RINGS:
		for j in SEG:
			for v in [rows[i][j], rows[i + 1][j], rows[i + 1][j + 1], rows[i][j], rows[i + 1][j + 1], rows[i][j + 1]]:
				st.set_normal(v[1])
				st.add_vertex(v[0])
	_bell = st.commit()
	return _bell


## Пучок «лент» (каждая — две скрещенные полоски), висящих вниз из точек starts.
static func _ribbons(starts: Array, length: float, width: float, segs: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var k := 0
	for s in starts:
		var ph := fmod(k * 0.37, 1.0)
		k += 1
		for side in [Vector3(1, 0, 0), Vector3(0, 0, 1)]:
			for i in segs:
				var t0 := float(i) / segs
				var t1 := float(i + 1) / segs
				var w0: float = width * (1.0 - t0 * 0.7)
				var w1: float = width * (1.0 - t1 * 0.7)
				var a: Vector3 = s + side * -w0 + Vector3(0, -length * t0, 0)
				var b: Vector3 = s + side * w0 + Vector3(0, -length * t0, 0)
				var c: Vector3 = s + side * w1 + Vector3(0, -length * t1, 0)
				var d: Vector3 = s + side * -w1 + Vector3(0, -length * t1, 0)
				for v in [[a, 0.0, t0], [b, 1.0, t0], [c, 1.0, t1], [a, 0.0, t0], [c, 1.0, t1], [d, 0.0, t1]]:
					st.set_color(Color(ph, 0, 0))
					st.set_uv(Vector2(v[1], v[2]))
					st.set_normal(Vector3.UP)
					st.add_vertex(v[0])
	return st.commit()


## Медуза в parent. Возвращает {"bell": Node3D, "mats": [ShaderMaterial…]} — для вспышек/свечения.
static func jelly(parent: Node3D, col: Color) -> Dictionary:
	var root := Node3D.new()
	root.name = "jelly"
	parent.add_child(root)
	var bell_m := ShaderMaterial.new()
	bell_m.shader = load("res://shaders/jelly_bell.gdshader")
	bell_m.set_shader_parameter("tint", col)
	bell_m.render_priority = 1
	var tent_m := ShaderMaterial.new()
	tent_m.shader = load("res://shaders/jelly_tent.gdshader")
	tent_m.set_shader_parameter("tint", col.lightened(0.2))
	var bell := MeshInstance3D.new()
	bell.mesh = _bell_mesh()
	bell.material_override = bell_m
	bell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(bell)
	# внутри — четыре светящихся «лепестка», как у медузы-аурелии
	var core := Models.glow(col.lightened(0.45), 1.6)
	for i in 4:
		var a := i * TAU / 4.0 + 0.4
		var s := Models.sph(root, 0.12, Vector3(cos(a) * 0.2, 0.2, sin(a) * 0.2), core, Vector3(1.3, 0.5, 0.7))
		s.rotation.y = -a
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _tent == null:
		var pts: Array = []
		for i in 14:
			var a := i * TAU / 14.0
			pts.append(Vector3(cos(a) * 0.56, 0.02, sin(a) * 0.56))
		_tent = _ribbons(pts, 1.9, 0.012, 14)
		var arms: Array = []
		for i in 4:
			var a := i * TAU / 4.0
			arms.append(Vector3(cos(a) * 0.08, 0.1, sin(a) * 0.08))
		_arms = _ribbons(arms, 1.2, 0.09, 12)
	for pair in [[_tent, 1.0], [_arms, 0.8]]:
		var mi := MeshInstance3D.new()
		mi.mesh = pair[0]
		var m := tent_m if pair[1] == 1.0 else tent_m.duplicate() as ShaderMaterial
		m.set_shader_parameter("glow", pair[1])
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	return {"bell": root, "mats": [bell_m, tent_m]}


## Корпус корабля длиной len (ось X), высотой h, шириной w. Нос в +X сужается и задирается.
static func hull_mesh(length: float, h: float, w: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const NX := 24
	const NS := 10
	var rows: Array = []
	for i in NX + 1:
		var t := float(i) / NX
		var x := lerpf(-length * 0.5, length * 0.5, t)
		var bow := clampf((t - 0.72) / 0.28, 0.0, 1.0)
		var wk := w * 0.5 * (1.0 - pow(bow, 1.6) * 0.97)
		var lift := bow * bow * h * 0.35
		var sheer := h + bow * h * 0.18
		var ring: Array = []
		# половина сечения от палубы левого борта через киль к палубе правого
		for j in NS * 2 + 1:
			var a := lerpf(-PI * 0.5, PI * 0.5, float(j) / (NS * 2))
			var z := sin(a) * wk
			var y := lift + (1.0 - pow(cos(a), 0.55)) * (sheer - lift)
			if absf(a) > PI * 0.49:
				y = sheer
			ring.append(Vector3(x, y, z))
		rows.append(ring)
	for i in NX:
		for j in NS * 2:
			for v in [rows[i][j], rows[i + 1][j], rows[i + 1][j + 1], rows[i][j], rows[i + 1][j + 1], rows[i][j + 1]]:
				st.add_vertex(v)
	# палуба
	for i in NX:
		var a: Vector3 = rows[i][0]
		var b: Vector3 = rows[i + 1][0]
		var c: Vector3 = rows[i + 1][NS * 2]
		var d: Vector3 = rows[i][NS * 2]
		for v in [a, c, b, a, d, c]:
			st.add_vertex(v)
	# транец (корма)
	var r0: Array = rows[0]
	var mid: Vector3 = (r0[0] + r0[NS * 2]) * 0.5
	for j in NS * 2:
		for v in [mid, r0[j + 1], r0[j]]:
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()
