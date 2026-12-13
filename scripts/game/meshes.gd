class_name Meshes
## Генератор гладких мешей: «скруглённый кубик» (как у игрушки) и кэш.

static var _cache := {}


## Кубик со скруглёнными рёбрами. r — радиус скругления, seg — плавность.
static func rbox(size: Vector3, r: float = -1.0, seg: int = 3) -> ArrayMesh:
	var h := size * 0.5
	var mn := minf(minf(h.x, h.y), h.z)
	if r < 0.0:
		r = minf(mn * 0.35, 0.09)
	r = clampf(r, 0.001, mn * 0.98)
	var key := "%.3f|%.3f|%.3f|%.3f|%d" % [size.x, size.y, size.z, r, seg]
	if _cache.has(key):
		return _cache[key]
	var coords := []
	for a in 3:
		var hv: float = h[a]
		var list: Array[float] = []
		for i in seg + 1:
			list.append(-hv + r * float(i) / seg)
		for i in seg + 1:
			list.append((hv - r) + r * float(i) / seg)
		coords.append(list)
	var inner := h - Vector3(r, r, r)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for a in 3:
		var u := (a + 1) % 3
		var v := (a + 2) % 3
		for s in [-1.0, 1.0]:
			var fn := Vector3.ZERO
			fn[a] = s
			var cu: Array[float] = coords[u]
			var cv: Array[float] = coords[v]
			for i in cu.size() - 1:
				for j in cv.size() - 1:
					var qs := [
						_q(a, u, v, s * h[a], cu[i], cv[j]),
						_q(a, u, v, s * h[a], cu[i + 1], cv[j]),
						_q(a, u, v, s * h[a], cu[i + 1], cv[j + 1]),
						_q(a, u, v, s * h[a], cu[i], cv[j + 1]),
					]
					var tris := [[0, 1, 2], [0, 2, 3]]
					for t in tris:
						var A: Vector3 = qs[t[0]]
						var B: Vector3 = qs[t[1]]
						var C: Vector3 = qs[t[2]]
						# Godot: лицевые грани идут по часовой стрелке.
						if (B - A).cross(C - A).dot(fn) > 0.0:
							var tmp := B
							B = C
							C = tmp
						for q in [A, B, C]:
							var inn := (q as Vector3).clamp(-inner, inner)
							var n := (q as Vector3) - inn
							n = n.normalized() if n.length() > 0.00001 else fn
							st.set_normal(n)
							st.set_uv(Vector2(q[u], q[v]))
							st.add_vertex(inn + n * r)
	var m := st.commit()
	_cache[key] = m
	return m


static func _q(a: int, u: int, v: int, av: float, uv: float, vv: float) -> Vector3:
	var q := Vector3.ZERO
	q[a] = av
	q[u] = uv
	q[v] = vv
	return q


## Угловатая броня: «призма» с разным низом и верхом.
## b — размер низа (x, z), t — размер верха (x, z), h — высота,
## shift — сдвиг верха (x, z). Грани плоские, как у металлических пластин.
static func hull(b: Vector2, t: Vector2, h: float, shift: Vector2 = Vector2.ZERO) -> ArrayMesh:
	var key := "hull|%.3f|%.3f|%.3f|%.3f|%.3f|%.3f|%.3f" % [b.x, b.y, t.x, t.y, h, shift.x, shift.y]
	if _cache.has(key):
		return _cache[key]
	var y0 := -h * 0.5
	var y1 := h * 0.5
	var c := [
		Vector3(-b.x / 2, y0, -b.y / 2), Vector3(b.x / 2, y0, -b.y / 2),
		Vector3(b.x / 2, y0, b.y / 2), Vector3(-b.x / 2, y0, b.y / 2),
		Vector3(shift.x - t.x / 2, y1, shift.y - t.y / 2), Vector3(shift.x + t.x / 2, y1, shift.y - t.y / 2),
		Vector3(shift.x + t.x / 2, y1, shift.y + t.y / 2), Vector3(shift.x - t.x / 2, y1, shift.y + t.y / 2),
	]
	var center := Vector3.ZERO
	for v in c:
		center += v
	center /= 8.0
	var faces := [[0, 1, 2, 3], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f in faces:
		var q: Array = [c[f[0]], c[f[1]], c[f[2]], c[f[3]]]
		var mid: Vector3 = (q[0] + q[1] + q[2] + q[3]) / 4.0
		var n: Vector3 = (q[1] - q[0]).cross(q[3] - q[0])
		if n.length() < 0.000001:
			n = (q[2] - q[1]).cross(q[0] - q[1])
		n = n.normalized()
		if n.dot(mid - center) < 0.0:
			n = -n
		for tri in [[0, 1, 2], [0, 2, 3]]:
			var A: Vector3 = q[tri[0]]
			var B: Vector3 = q[tri[1]]
			var C: Vector3 = q[tri[2]]
			if (B - A).cross(C - A).dot(n) > 0.0:
				var tmp := B
				B = C
				C = tmp
			for v in [A, B, C]:
				st.set_normal(n)
				st.set_uv(Vector2(v.x + v.z, v.y))
				st.add_vertex(v)
	var m := st.commit()
	_cache[key] = m
	return m
