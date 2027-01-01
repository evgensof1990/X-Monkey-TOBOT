class_name Terrain
extends StaticBody3D
## Рельеф: сетка 4x4 м, разбитая на куски, и столкновения той же формы.

var nx := 0
var nz := 0
var hs := PackedFloat32Array()


func build() -> void:
	nx = int((Layout.X1 - Layout.X0) / Layout.CELL) + 1
	nz = int((Layout.Z1 - Layout.Z0) / Layout.CELL) + 1
	hs.resize(nx * nz)
	for j in nz:
		for i in nx:
			hs[j * nx + i] = Layout.height(Layout.X0 + i * Layout.CELL, Layout.Z0 + j * Layout.CELL)
	var m := Kit.ground_mat()
	var step := 40
	for cj in range(0, nz - 1, step):
		for ci in range(0, nx - 1, step):
			_chunk(ci, cj, mini(step, nx - 1 - ci), mini(step, nz - 1 - cj), m)
	# столкновения: карта высот (масштаб одинаковый по всем осям, высоты поделены)
	var sh := HeightMapShape3D.new()
	sh.map_width = nx
	sh.map_depth = nz
	var d := PackedFloat32Array()
	d.resize(hs.size())
	for i in hs.size():
		d[i] = hs[i] / Layout.CELL
	sh.map_data = d
	var c := CollisionShape3D.new()
	c.shape = sh
	c.scale = Vector3.ONE * Layout.CELL
	c.position = Vector3((Layout.X0 + Layout.X1) * 0.5, 0, (Layout.Z0 + Layout.Z1) * 0.5)
	add_child(c)
	var pm := PhysicsMaterial.new()
	pm.friction = 0.9
	physics_material_override = pm


func _h(i: int, j: int) -> float:
	return hs[clampi(j, 0, nz - 1) * nx + clampi(i, 0, nx - 1)]


func _chunk(ci: int, cj: int, w: int, d: int, m: Material) -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	var C := Layout.CELL
	var o := Vector3(Layout.X0 + ci * C, 0, Layout.Z0 + cj * C)
	for j in d + 1:
		for i in w + 1:
			var a := ci + i
			var b := cj + j
			v.append(Vector3(i * C, _h(a, b), j * C))
			n.append(Vector3(_h(a - 1, b) - _h(a + 1, b), 2.0 * C, _h(a, b - 1) - _h(a, b + 1)).normalized())
	for j in d:
		for i in w:
			var q := j * (w + 1) + i
			idx.append_array([q, q + 1, q + w + 1, q + 1, q + w + 2, q + w + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = o
	add_child(mi)
