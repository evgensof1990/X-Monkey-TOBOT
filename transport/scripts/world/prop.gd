class_name Prop
extends RigidBody3D
## Уличный предмет (фонарь, урна, ограждение…). Стоит намертво, пока в него
## не врежутся: тогда отрывается и летит по-настоящему.

static var _cache := {}
var kind := ""
var loose := false


static func make(k: String) -> Prop:
	var p := Prop.new()
	p.kind = k
	p.freeze = true
	p.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	if not _cache.has(k):
		_cache[k] = _build(k)
	var d: Dictionary = _cache[k]
	for q in d.parts:
		var mi := MeshInstance3D.new()
		mi.mesh = q[0]
		mi.material_override = q[1]
		mi.transform = q[2]
		if k in ["hydrant", "cone", "bin", "bench"]:
			mi.visibility_range_end = 160.0
		else:
			mi.visibility_range_end = 420.0
		p.add_child(mi)
	for c in d.cols:
		Kit.col_box(p, c[0], c[1])
	p.mass = d.mass
	return p


static func _build(k: String) -> Dictionary:
	var n := Node3D.new()
	var steel := Kit.mat(Color(0.16, 0.18, 0.19), 0.45, 0.7)
	var zinc := Kit.mat(Color(0.55, 0.57, 0.58), 0.4, 0.8)
	var cols := []
	var mass := 60.0
	match k:
		"lamp":
			Kit.cyl(n, 0.16, 0.9, Vector3(0, 0.45, 0), steel, Vector3.ZERO, 0.12)
			Kit.cyl(n, 0.085, 7.0, Vector3(0, 3.9, 0), steel, Vector3.ZERO, 0.06)
			Kit.cyl(n, 0.045, 1.9, Vector3(0, 7.5, -0.85), steel, Vector3(PI / 2 + 0.15, 0, 0))
			Kit.box(n, Vector3(0.28, 0.12, 0.75), Vector3(0, 7.62, -1.9), steel)
			Kit.box(n, Vector3(0.2, 0.03, 0.6), Vector3(0, 7.55, -1.9), Kit.mat(Color(1.0, 0.8, 0.5), 0.4, 0.0, 5.0))
			cols = [[Vector3(0.25, 7.4, 0.25), Vector3(0, 3.7, 0)]]
			mass = 120.0
		"bin":
			Kit.cyl(n, 0.3, 0.85, Vector3(0, 0.47, 0), Kit.mat(Color(0.05, 0.16, 0.10), 0.5, 0.4))
			Kit.cyl(n, 0.34, 0.07, Vector3(0, 0.92, 0), steel)
			cols = [[Vector3(0.6, 0.95, 0.6), Vector3(0, 0.48, 0)]]
			mass = 25.0
		"hydrant":
			var red := Kit.mat(Color(0.62, 0.04, 0.03), 0.38, 0.3)
			Kit.cyl(n, 0.17, 0.62, Vector3(0, 0.33, 0), red)
			Kit.cyl(n, 0.22, 0.07, Vector3(0, 0.05, 0), red)
			Kit.sph(n, 0.18, Vector3(0, 0.66, 0), red)
			Kit.cyl(n, 0.07, 0.5, Vector3(0, 0.45, 0), zinc, Vector3(0, 0, PI / 2))
			Kit.cyl(n, 0.05, 0.12, Vector3(0, 0.87, 0), zinc)
			cols = [[Vector3(0.45, 0.9, 0.45), Vector3(0, 0.45, 0)]]
			mass = 70.0
		"cone":
			Kit.box(n, Vector3(0.42, 0.04, 0.42), Vector3(0, 0.02, 0), Kit.mat(Color(0.05, 0.05, 0.05), 0.8))
			Kit.cyl(n, 0.16, 0.66, Vector3(0, 0.36, 0), Kit.mat(Color(0.95, 0.25, 0.03), 0.5), Vector3.ZERO, 0.03)
			Kit.cyl(n, 0.112, 0.14, Vector3(0, 0.4, 0), Kit.mat(Color(0.9, 0.9, 0.9), 0.4), Vector3.ZERO, 0.085)
			cols = [[Vector3(0.36, 0.66, 0.36), Vector3(0, 0.33, 0)]]
			mass = 5.0
		"bench":
			var wood := Kit.tmat("bark", Color(1.6, 1.2, 0.85), 1.2, 0.6)
			for i in 4:
				Kit.box(n, Vector3(1.8, 0.05, 0.1), Vector3(0, 0.46, -0.18 + i * 0.125), wood)
			for i in 3:
				Kit.box(n, Vector3(1.8, 0.1, 0.04), Vector3(0, 0.62 + i * 0.14, 0.27 + i * 0.03), wood)
			for s in [-0.75, 0.75]:
				Kit.box(n, Vector3(0.06, 0.46, 0.5), Vector3(s, 0.23, 0), steel)
				Kit.box(n, Vector3(0.06, 0.55, 0.05), Vector3(s, 0.7, 0.3), steel, Vector3(0.18, 0, 0))
			cols = [[Vector3(1.8, 0.95, 0.6), Vector3(0, 0.48, 0.05)]]
			mass = 45.0
		"rail":
			Kit.box(n, Vector3(5.9, 0.3, 0.06), Vector3(0, 0.62, 0), zinc)
			Kit.box(n, Vector3(5.9, 0.08, 0.1), Vector3(0, 0.62, 0.03), zinc)
			for s in [-2.4, 0.0, 2.4]:
				Kit.box(n, Vector3(0.1, 0.8, 0.12), Vector3(s, 0.4, -0.08), zinc)
			cols = [[Vector3(5.9, 0.85, 0.25), Vector3(0, 0.43, 0)]]
			mass = 90.0
		"boxes":
			var card := Kit.tmat("concrete", Color(0.85, 0.58, 0.34), 0.8, 0.9)
			Kit.box(n, Vector3(0.9, 0.8, 0.9), Vector3(0, 0.4, 0), card)
			Kit.box(n, Vector3(0.14, 0.81, 0.91), Vector3(0, 0.4, 0), Kit.mat(Color(0.5, 0.35, 0.18), 0.4))
			cols = [[Vector3(0.9, 0.8, 0.9), Vector3(0, 0.4, 0)]]
			mass = 8.0
	var parts := []
	for c in n.get_children():
		parts.append([c.mesh, c.material_override, c.transform])
	n.free()
	return {"parts": parts, "cols": cols, "mass": mass}


## В предмет врезались со скоростью v. Возвращает true, если он сорвался с места.
func knock(v: Vector3) -> bool:
	if loose:
		return false
	if v.length() < (2.0 if kind in ["cone", "boxes"] else 4.0):
		return false
	loose = true
	set_deferred("freeze", false)
	(func():
		linear_velocity = v * 0.9 + Vector3.UP * minf(v.length() * 0.2, 4.0)
		angular_velocity = Vector3(randf_range(-3, 3), randf_range(-2, 2), randf_range(-3, 3))
	).call_deferred()
	if kind == "hydrant":
		Fx.fountain(get_parent(), global_position)
	Snd.at("hit", global_position, -4.0, 1.3)
	return true
