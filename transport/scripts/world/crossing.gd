class_name Crossing
extends Node3D
## Железнодорожный переезд: шлагбаумы и мигающие огни. Дорога идёт вдоль местной оси z.

var closed := false
var _k := 0.0
var _arms: Array[Node3D] = []
var _lights: Array[MeshInstance3D] = []
var _t := 0.0


func _ready() -> void:
	var wm := Kit.mat(Color(0.85, 0.85, 0.83), 0.5)
	var rm := Kit.mat(Color(0.75, 0.06, 0.04), 0.5)
	for s in [-1.0, 1.0]:
		# столб справа от каждой полосы
		var o := Node3D.new()
		o.position = Vector3(s * 7.4, 0, s * 6.0)
		o.rotation.y = 0.0 if s > 0 else PI
		add_child(o)
		Kit.box(o, Vector3(0.5, 1.2, 0.5), Vector3(0, 0.6, 0), Kit.mat(Color(0.3, 0.3, 0.3), 0.6))
		Kit.cyl(o, 0.07, 3.6, Vector3(0.5, 1.8, 0), wm)
		for a in [-0.8, 0.8]:
			Kit.box(o, Vector3(1.5, 0.16, 0.04), Vector3(0.5, 3.4, 0.06), wm, Vector3(0, 0, a))
		for a in [-0.28, 0.28]:
			var l := Kit.cyl(o, 0.14, 0.1, Vector3(0.5 + a, 2.6, 0.06), rm, Vector3(PI / 2, 0, 0))
			_lights.append(l)
		var arm := Node3D.new()
		arm.position = Vector3(0, 1.1, 0)
		o.add_child(arm)
		for i in 7:
			Kit.box(arm, Vector3(1.0, 0.12, 0.08), Vector3(-0.5 - i, 0, 0), rm if i % 2 == 0 else wm)
		_arms.append(arm)


func _process(dt: float) -> void:
	_k = move_toward(_k, 1.0 if closed else 0.0, dt * 0.7)
	_t += dt
	for a in _arms:
		a.rotation.z = lerpf(-1.35, 0.0, smoothstep(0.0, 1.0, _k))
	for i in _lights.size():
		var on := closed and (int(_t * 2.5) + i) % 2 == 0
		_lights[i].material_override = Kit.mat(Color(1.0, 0.06, 0.03), 0.3, 0, 6.0) if on else Kit.mat(Color(0.25, 0.03, 0.03), 0.3)
