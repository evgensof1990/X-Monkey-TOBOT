class_name TrafficLight
extends Node3D
## Светофоры на всех перекрёстках города, рисуются пачками.
var tr: Traffic
var mm := {}

func build(t: Traffic) -> void:
	tr = t
	var pole := Kit.mat(Color(0.14, 0.15, 0.16), 0.45, 0.6)
	var at := {true: [], false: []}
	for i in 5:
		for j in 6:
			var p := Traffic.node(i, j)
			for k in 4:
				var d := Vector3.FORWARD.rotated(Vector3.UP, k * PI / 2)
				# ближний правый угол для тех, кто едет в сторону d
				var q := p - d * (Layout.HW + 0.9) + d.cross(Vector3.UP) * (Layout.HW + 0.9)
				at[k % 2 == 0].append(Transform3D(Basis(Vector3.UP, k * PI / 2), q))
	var all: Array = at[true] + at[false]
	_multi(_cyl(0.07, 4.2), pole, all, Vector3(0, 2.1, 0))
	_multi(_box(Vector3(0.36, 1.05, 0.3)), pole, all, Vector3(0, 3.9, 0.1))
	for z in [true, false]:
		for c in 3:
			var m := StandardMaterial3D.new()
			m.emission_enabled = true
			mm["%s%d" % [z, c]] = m
			_multi(_box(Vector3(0.2, 0.2, 0.04)), m, at[z], Vector3(0, 4.22 - c * 0.32, 0.27))

func _cyl(r: float, h: float) -> Mesh:
	var c := CylinderMesh.new(); c.top_radius = r; c.bottom_radius = r; c.height = h; c.radial_segments = 8
	return c

func _box(s: Vector3) -> Mesh:
	var b := BoxMesh.new(); b.size = s
	return b

func _multi(mesh: Mesh, m: Material, list: Array, o: Vector3) -> void:
	var x := MultiMesh.new()
	x.transform_format = MultiMesh.TRANSFORM_3D
	x.mesh = mesh
	x.instance_count = list.size()
	for i in list.size():
		x.set_instance_transform(i, list[i] * Transform3D(Basis(), o))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = x
	mi.material_override = m
	add_child(mi)

func _process(_dt: float) -> void:
	for z in [true, false]:
		var g := tr.green(z)
		var k := fmod(tr.t, 18.0)
		var y := not g and (k >= 7.5 and k < 9.0 if z else k >= 16.5)
		for c in 3:
			var on: bool = [not g and not y, y, g][c]
			var col: Color = [Color(1, 0.05, 0.02), Color(1, 0.6, 0.02), Color(0.05, 1, 0.25)][c]
			var m: StandardMaterial3D = mm["%s%d" % [z, c]]
			m.albedo_color = col * 0.12
			m.emission = col
			m.emission_energy_multiplier = 5.0 if on else 0.05
