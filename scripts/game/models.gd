class_name Models
## Простые «игрушечные» 3D-модели из кубиков, цилиндров и шаров.
## Все модели смотрят вперёд по оси +Z. Ноги стоят на y = 0.
## Позы (ходьба, удар, прыжок...) задаются функцией pose().

static var _mat_cache := {}


static func mat(c: Color, metal: float = 0.2, rough: float = 0.55, emit: float = 0.0) -> StandardMaterial3D:
	var key := "%s|%s|%s|%s" % [c.to_html(), metal, rough, emit]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_cache[key] = m
	return m


static func glow(c: Color, energy: float = 2.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


static func box(parent: Node3D, size: Vector3, pos: Vector3, m: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func cyl(parent: Node3D, r: float, h: float, pos: Vector3, m: Material, rot: Vector3 = Vector3.ZERO, top_r: float = -1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.bottom_radius = r
	cm.top_radius = r if top_r < 0.0 else top_r
	cm.height = h
	cm.radial_segments = 16
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func sph(parent: Node3D, r: float, pos: Vector3, m: Material, scale: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 16
	sm.rings = 8
	mi.mesh = sm
	mi.material_override = m
	mi.position = pos
	mi.scale = scale
	parent.add_child(mi)
	return mi


static func pivot(parent: Node3D, pos: Vector3, pname: String = "") -> Node3D:
	var n := Node3D.new()
	n.position = pos
	if pname != "":
		n.name = pname
	parent.add_child(n)
	return n


static func wheel(parent: Node3D, r: float, w: float, pos: Vector3, rim: Color) -> Node3D:
	var p := pivot(parent, pos)
	cyl(p, r, w, Vector3.ZERO, mat(Color("1d1f24"), 0.0, 0.9), Vector3(0, 0, PI / 2))
	cyl(p, r * 0.55, w + 0.02, Vector3.ZERO, mat(rim, 0.6, 0.3), Vector3(0, 0, PI / 2))
	return p


# ---------------------------------------------------------------- РОБОТЫ

## Строит робота-героя. Возвращает словарь частей тела для анимации.
static func build_robot(root: Node3D, d: Dictionary) -> Dictionary:
	var P: Color = d.primary
	var S: Color = d.secondary
	var D: Color = d.dark
	var mp := mat(P, 0.35, 0.35)
	var ms := mat(S, 0.3, 0.45)
	var md := mat(D, 0.4, 0.5)
	var mg := mat(d.glass, 0.1, 0.1)
	var me := glow(d.eye, 3.0)
	var ml := glow(Color("fff6c8"), 2.5)
	var id: String = d.id

	var body := pivot(root, Vector3.ZERO, "body")
	var parts := {"body": body}

	var hips := pivot(body, Vector3(0, 1.0, 0), "hips")
	parts.hips = hips
	box(hips, Vector3(0.62, 0.26, 0.4), Vector3(0, 0.02, 0), md)

	for side in [-1, 1]:
		var leg := pivot(hips, Vector3(0.21 * side, -0.05, 0))
		box(leg, Vector3(0.26, 0.46, 0.3), Vector3(0, -0.22, 0), md)
		var shin := pivot(leg, Vector3(0, -0.45, 0))
		box(shin, Vector3(0.32, 0.46, 0.38), Vector3(0, -0.2, 0.01), ms if id != "T" else mp)
		box(shin, Vector3(0.36, 0.12, 0.52), Vector3(0, -0.44, 0.06), md)
		wheel(shin, 0.16, 0.1, Vector3(0.2 * side, -0.18, -0.04), S)
		parts["leg_l" if side < 0 else "leg_r"] = leg
		parts["shin_l" if side < 0 else "shin_r"] = shin

	var torso := pivot(hips, Vector3(0, 0.14, 0), "torso")
	parts.torso = torso
	# Грудь — как капот машины.
	box(torso, Vector3(0.92, 0.66, 0.56), Vector3(0, 0.36, 0), mp)
	box(torso, Vector3(0.62, 0.26, 0.05), Vector3(0, 0.48, 0.29), mg)
	box(torso, Vector3(0.16, 0.09, 0.05), Vector3(-0.3, 0.16, 0.29), ml)
	box(torso, Vector3(0.16, 0.09, 0.05), Vector3(0.3, 0.16, 0.29), ml)
	box(torso, Vector3(0.5, 0.18, 0.5), Vector3(0, 0.04, 0), ms)
	# Эмблема-буква на груди
	var emb := Label3D.new()
	emb.text = id
	emb.font_size = 64
	emb.pixel_size = 0.004
	emb.modulate = d.eye
	emb.outline_size = 8
	emb.position = Vector3(0, 0.28, 0.295)
	emb.shaded = false
	torso.add_child(emb)

	match id:
		"T":
			# Колёса трактора за плечами и выхлопная труба.
			wheel(torso, 0.34, 0.2, Vector3(-0.42, 0.62, -0.38), S)
			wheel(torso, 0.34, 0.2, Vector3(0.42, 0.62, -0.38), S)
			cyl(torso, 0.05, 0.5, Vector3(0.3, 0.9, -0.15), md)
			box(torso, Vector3(1.0, 0.1, 0.6), Vector3(0, 0.72, 0), ms)
		"Y":
			# Спойлер-крылья.
			box(torso, Vector3(0.12, 0.5, 0.06), Vector3(-0.42, 0.85, -0.3), ms, Vector3(0, 0, 0.5))
			box(torso, Vector3(0.12, 0.5, 0.06), Vector3(0.42, 0.85, -0.3), ms, Vector3(0, 0, -0.5))
			box(torso, Vector3(1.1, 0.06, 0.24), Vector3(0, 1.05, -0.32), mp)
		"D":
			box(torso, Vector3(0.7, 0.4, 0.12), Vector3(0, 0.48, -0.34), mp, Vector3(-0.3, 0, 0))
		"X":
			box(torso, Vector3(0.94, 0.12, 0.5), Vector3(0, 0.75, -0.05), md)
			box(torso, Vector3(0.12, 0.12, 0.6), Vector3(-0.38, 0.84, -0.05), ms)
			box(torso, Vector3(0.12, 0.12, 0.6), Vector3(0.38, 0.84, -0.05), ms)

	var head := pivot(torso, Vector3(0, 0.74, 0.02), "head")
	parts.head = head
	box(head, Vector3(0.38, 0.36, 0.36), Vector3(0, 0.18, 0), md if id != "Y" else mat(Color("e8edf5"), 0.3, 0.4))
	box(head, Vector3(0.3, 0.09, 0.04), Vector3(0, 0.2, 0.19), me)
	match id:
		"T":
			box(head, Vector3(0.44, 0.12, 0.42), Vector3(0, 0.38, 0), mp)
			cyl(head, 0.03, 0.3, Vector3(0.12, 0.55, 0), me)
		"Y":
			box(head, Vector3(0.08, 0.34, 0.3), Vector3(0, 0.42, -0.02), mp, Vector3(-0.3, 0, 0))
			box(head, Vector3(0.08, 0.22, 0.2), Vector3(-0.2, 0.35, 0), ms, Vector3(0, 0, 0.5))
			box(head, Vector3(0.08, 0.22, 0.2), Vector3(0.2, 0.35, 0), ms, Vector3(0, 0, -0.5))
		"D":
			sph(head, 0.09, Vector3(-0.22, 0.3, 0), mp)
			sph(head, 0.09, Vector3(0.22, 0.3, 0), mp)
			box(head, Vector3(0.4, 0.08, 0.38), Vector3(0, 0.38, 0), mp)
		"X":
			box(head, Vector3(0.08, 0.26, 0.14), Vector3(-0.23, 0.3, 0), mp, Vector3(0, 0, 0.4))
			box(head, Vector3(0.08, 0.26, 0.14), Vector3(0.23, 0.3, 0), mp, Vector3(0, 0, -0.4))
			box(head, Vector3(0.42, 0.08, 0.4), Vector3(0, 0.38, 0), ms)

	for side in [-1, 1]:
		var arm := pivot(torso, Vector3(0.6 * side, 0.58, 0))
		box(arm, Vector3(0.34, 0.24, 0.42), Vector3(0.04 * side, 0.06, 0), mp)
		box(arm, Vector3(0.2, 0.4, 0.22), Vector3(0, -0.2, 0), md)
		var fore := pivot(arm, Vector3(0, -0.4, 0))
		box(fore, Vector3(0.26, 0.38, 0.28), Vector3(0, -0.17, 0), ms if id != "T" else mp)
		box(fore, Vector3(0.24, 0.22, 0.24), Vector3(0, -0.44, 0), md)
		var hand := pivot(fore, Vector3(0, -0.46, 0))
		parts["arm_l" if side < 0 else "arm_r"] = arm
		parts["fore_l" if side < 0 else "fore_r"] = fore
		parts["hand_l" if side < 0 else "hand_r"] = hand
	return parts


## Машина, в которую превращается герой.
static func build_car(root: Node3D, d: Dictionary) -> Dictionary:
	var car := pivot(root, Vector3.ZERO, "car")
	var mp := mat(d.primary, 0.45, 0.3)
	var ms := mat(d.secondary, 0.3, 0.4)
	var mg := mat(Color(d.glass.r * 0.5, d.glass.g * 0.6, d.glass.b * 0.8), 0.2, 0.1)
	var ml := glow(Color("fff6c8"), 3.0)
	var mr := glow(Color("ff3030"), 2.0)
	var wheels: Array = []
	match String(d.car):
		"tractor":
			box(car, Vector3(1.0, 0.55, 1.5), Vector3(0, 0.75, 0.25), mp)
			box(car, Vector3(0.9, 0.7, 0.8), Vector3(0, 1.3, -0.35), mg)
			box(car, Vector3(1.0, 0.1, 0.9), Vector3(0, 1.68, -0.35), mp)
			cyl(car, 0.06, 0.6, Vector3(0.25, 1.3, 0.6), mat(Color("2b2f36")))
			box(car, Vector3(1.1, 0.3, 0.2), Vector3(0, 0.45, 1.05), ms)
			wheels.append(wheel(car, 0.55, 0.32, Vector3(-0.62, 0.55, -0.45), d.secondary))
			wheels.append(wheel(car, 0.55, 0.32, Vector3(0.62, 0.55, -0.45), d.secondary))
			wheels.append(wheel(car, 0.32, 0.22, Vector3(-0.55, 0.32, 0.75), d.secondary))
			wheels.append(wheel(car, 0.32, 0.22, Vector3(0.55, 0.32, 0.75), d.secondary))
			box(car, Vector3(0.14, 0.1, 0.04), Vector3(-0.3, 0.85, 1.01), ml)
			box(car, Vector3(0.14, 0.1, 0.04), Vector3(0.3, 0.85, 1.01), ml)
		"sport":
			box(car, Vector3(1.05, 0.32, 2.2), Vector3(0, 0.42, 0), mp)
			box(car, Vector3(0.85, 0.28, 0.9), Vector3(0, 0.7, -0.15), mg, Vector3(0.12, 0, 0))
			box(car, Vector3(1.1, 0.05, 0.25), Vector3(0, 0.82, -1.0), ms)
			box(car, Vector3(0.06, 0.25, 0.1), Vector3(-0.4, 0.68, -1.0), ms)
			box(car, Vector3(0.06, 0.25, 0.1), Vector3(0.4, 0.68, -1.0), ms)
			box(car, Vector3(0.6, 0.06, 0.8), Vector3(0, 0.6, 0.6), ms)
			for x in [-0.55, 0.55]:
				for z in [-0.7, 0.72]:
					wheels.append(wheel(car, 0.24, 0.2, Vector3(x, 0.24, z), d.secondary))
			box(car, Vector3(0.22, 0.07, 0.04), Vector3(-0.35, 0.48, 1.1), ml)
			box(car, Vector3(0.22, 0.07, 0.04), Vector3(0.35, 0.48, 1.1), ml)
		"mini":
			box(car, Vector3(0.95, 0.45, 1.6), Vector3(0, 0.5, 0), mp)
			box(car, Vector3(0.85, 0.42, 0.95), Vector3(0, 0.93, -0.12), mg)
			box(car, Vector3(0.9, 0.08, 0.95), Vector3(0, 1.17, -0.12), ms)
			for x in [-0.48, 0.48]:
				for z in [-0.52, 0.52]:
					wheels.append(wheel(car, 0.22, 0.18, Vector3(x, 0.22, z), d.secondary))
			sph(car, 0.09, Vector3(-0.3, 0.6, 0.8), ml)
			sph(car, 0.09, Vector3(0.3, 0.6, 0.8), ml)
		_:
			box(car, Vector3(1.05, 0.5, 1.9), Vector3(0, 0.55, 0), mp)
			box(car, Vector3(0.98, 0.5, 1.15), Vector3(0, 1.05, -0.2), mg)
			box(car, Vector3(1.02, 0.08, 1.15), Vector3(0, 1.32, -0.2), mp)
			box(car, Vector3(1.1, 0.15, 0.15), Vector3(0, 0.35, 0.95), mat(d.dark))
			for x in [-0.53, 0.53]:
				for z in [-0.62, 0.62]:
					wheels.append(wheel(car, 0.27, 0.2, Vector3(x, 0.27, z), d.secondary))
			box(car, Vector3(0.2, 0.12, 0.04), Vector3(-0.35, 0.65, 0.96), ml)
			box(car, Vector3(0.2, 0.12, 0.04), Vector3(0.35, 0.65, 0.96), ml)
	box(car, Vector3(0.15, 0.08, 0.04), Vector3(-0.38, 0.55, -1.0 if d.car != "tractor" else -0.75), mr)
	box(car, Vector3(0.15, 0.08, 0.04), Vector3(0.38, 0.55, -1.0 if d.car != "tractor" else -0.75), mr)
	return {"car": car, "wheels": wheels}


## Посох с когтями для суперудара «Терра-зуб».
static func build_staff(parent: Node3D) -> Node3D:
	var st := pivot(parent, Vector3.ZERO, "staff")
	var green := glow(Color("57ff6b"), 3.0)
	cyl(st, 0.05, 2.2, Vector3(0, 0, 0.0), mat(Color("4a3a2a"), 0.3, 0.6), Vector3(PI / 2, 0, 0))
	var head := pivot(st, Vector3(0, 0, 1.15))
	sph(head, 0.16, Vector3.ZERO, green)
	for i in 4:
		var a := i * TAU / 4.0
		var claw := box(head, Vector3(0.06, 0.06, 0.42), Vector3(cos(a) * 0.14, sin(a) * 0.14, 0.18),
			mat(Color("d8d8d8"), 0.8, 0.2), Vector3(-sin(a) * 0.5, cos(a) * 0.5, 0))
		claw.name = "claw%d" % i
	st.set_meta("tip", head)
	return st


# ---------------------------------------------------------------- ОБЕЗЬЯНЫ

## kind: "small" — мелкая мартышка, "big" — крупная, "boss" — Король Мартышек.
static func build_monkey(root: Node3D, kind: String) -> Dictionary:
	var fur: Color
	var face := Color("e9c39a")
	var armor := Color("6b6f7c")
	var eye := Color("ff2a2a")
	match kind:
		"small":
			fur = Color("8a4d24")
		"big":
			fur = Color("5a4a7a")
			face = Color("c9a4c0")
			armor = Color("3d4a66")
		_:
			fur = Color("3a2448")
			face = Color("b48aa8")
			armor = Color("d4a82a")
	var mf := mat(fur, 0.0, 0.9)
	var mfa := mat(face, 0.0, 0.8)
	var ma := mat(armor, 0.7, 0.3)
	var me := glow(eye, 4.0)
	var mt := mat(Color("f4f0e6"), 0.0, 0.5)

	var body := pivot(root, Vector3.ZERO, "body")
	var parts := {"body": body}
	var hips := pivot(body, Vector3(0, 0.62, 0), "hips")
	parts.hips = hips
	sph(hips, 0.28, Vector3(0, 0.0, 0), mf, Vector3(1.1, 0.8, 1.0))
	for side in [-1, 1]:
		var leg := pivot(hips, Vector3(0.18 * side, -0.05, 0))
		sph(leg, 0.13, Vector3(0, -0.15, 0.02), mf, Vector3(1, 1.6, 1))
		var shin := pivot(leg, Vector3(0, -0.3, 0.04))
		sph(shin, 0.1, Vector3(0, -0.1, 0), mf, Vector3(1, 1.4, 1))
		box(shin, Vector3(0.2, 0.08, 0.3), Vector3(0, -0.24, 0.06), mfa)
		parts["leg_l" if side < 0 else "leg_r"] = leg
		parts["shin_l" if side < 0 else "shin_r"] = shin
	# Хвост-пружинка
	var tail := pivot(hips, Vector3(0, 0.0, -0.25), "tail")
	parts.tail = tail
	var seg := tail
	for i in 5:
		var s := cyl(seg, 0.045, 0.22, Vector3(0, 0.1, -0.05), mf, Vector3(-0.5, 0, 0))
		seg = pivot(s, Vector3(0, 0.11, 0))
		seg.rotation.x = 0.35

	var torso := pivot(hips, Vector3(0, 0.12, 0), "torso")
	parts.torso = torso
	sph(torso, 0.34, Vector3(0, 0.3, 0), mf, Vector3(1.05, 1.0, 0.9))
	sph(torso, 0.24, Vector3(0, 0.26, 0.14), mfa, Vector3(1.0, 1.1, 0.6))
	# Космический нагрудник злодеев
	box(torso, Vector3(0.5, 0.18, 0.1), Vector3(0, 0.46, 0.26), ma)
	if kind != "small":
		box(torso, Vector3(0.9, 0.16, 0.5), Vector3(0, 0.6, 0), ma)

	var head := pivot(torso, Vector3(0, 0.66, 0.04), "head")
	parts.head = head
	sph(head, 0.26, Vector3(0, 0.12, 0), mf)
	sph(head, 0.19, Vector3(0, 0.08, 0.13), mfa, Vector3(1.1, 0.95, 0.8))
	sph(head, 0.11, Vector3(0, 0.0, 0.25), mfa, Vector3(1.4, 0.8, 0.8))
	for side in [-1, 1]:
		sph(head, 0.1, Vector3(0.27 * side, 0.16, 0), mfa, Vector3(0.5, 1, 1))
		sph(head, 0.045, Vector3(0.08 * side, 0.16, 0.27), me)
		# Злые брови
		box(head, Vector3(0.12, 0.035, 0.04), Vector3(0.08 * side, 0.23, 0.27), mat(Color("1a1010")), Vector3(0, 0, -0.45 * side))
	# Оскал
	box(head, Vector3(0.14, 0.04, 0.03), Vector3(0, -0.04, 0.33), mt)
	match kind:
		"small":
			box(head, Vector3(0.36, 0.07, 0.1), Vector3(0, 0.3, 0.12), ma)
			cyl(head, 0.015, 0.2, Vector3(0.1, 0.42, 0), ma)
			sph(head, 0.03, Vector3(0.1, 0.53, 0), me)
		"big":
			box(head, Vector3(0.5, 0.14, 0.5), Vector3(0, 0.32, 0), ma)
		_:
			# Корона короля
			var crown := pivot(head, Vector3(0, 0.36, 0))
			cyl(crown, 0.2, 0.12, Vector3.ZERO, ma)
			for i in 5:
				var a := i * TAU / 5.0
				box(crown, Vector3(0.06, 0.16, 0.06), Vector3(cos(a) * 0.17, 0.12, sin(a) * 0.17), ma)
			sph(crown, 0.05, Vector3(0, 0.05, 0.2), glow(Color("ff3070"), 3.0))

	for side in [-1, 1]:
		var arm := pivot(torso, Vector3(0.38 * side, 0.48, 0))
		sph(arm, 0.12, Vector3(0, -0.18, 0), mf, Vector3(1, 1.9, 1))
		var fore := pivot(arm, Vector3(0, -0.38, 0))
		sph(fore, 0.11, Vector3(0, -0.16, 0), mf, Vector3(1, 1.8, 1))
		sph(fore, 0.13, Vector3(0, -0.38, 0.02), mfa)
		if kind != "small":
			box(fore, Vector3(0.26, 0.2, 0.26), Vector3(0, -0.2, 0), ma)
		var hand := pivot(fore, Vector3(0, -0.4, 0))
		parts["arm_l" if side < 0 else "arm_r"] = arm
		parts["fore_l" if side < 0 else "fore_r"] = fore
		parts["hand_l" if side < 0 else "hand_r"] = hand
	return parts


# ---------------------------------------------------------------- ПОЗЫ

static func _r(parts: Dictionary, key: String, rot: Vector3) -> void:
	if parts.has(key):
		(parts[key] as Node3D).rotation = rot


## Ставит модель в позу. t — время для повторяющихся движений, p — прогресс действия 0..1.
static func pose(parts: Dictionary, name: String, t: float, p: float = 0.0, ape: bool = false) -> void:
	var arm_base := 0.25 if not ape else 0.15
	var torso := Vector3.ZERO
	var hips_y := 1.0 if not ape else 0.62
	var hips_rot := Vector3.ZERO
	var al := Vector3(-0.2, 0, arm_base)
	var ar := Vector3(-0.2, 0, -arm_base)
	var fl := Vector3(-0.6, 0, 0)
	var fr := Vector3(-0.6, 0, 0)
	var ll := Vector3.ZERO
	var lr := Vector3.ZERO
	var sl := Vector3.ZERO
	var sr := Vector3.ZERO
	var head := Vector3.ZERO
	var body_rot := Vector3.ZERO
	var body_y := 0.0
	match name:
		"idle":
			var b := sin(t * 3.0)
			body_y = b * 0.02
			torso.x = 0.05 + b * 0.02
			al = Vector3(-0.5, 0, arm_base)
			ar = Vector3(-0.7, 0, -arm_base)
			fl = Vector3(-1.2, 0, 0)
			fr = Vector3(-1.4, 0, 0)
			ll = Vector3(-0.15, 0, 0.04)
			lr = Vector3(-0.15, 0, -0.04)
			sl = Vector3(0.3, 0, 0)
			sr = Vector3(0.3, 0, 0)
			if ape:
				torso.x = 0.3 + b * 0.05
				al = Vector3(-0.2 + b * 0.1, 0, 0.35)
				ar = Vector3(-0.2 - b * 0.1, 0, -0.35)
				fl = Vector3(-0.4, 0, 0)
				fr = Vector3(-0.4, 0, 0)
		"walk":
			var s := sin(t * 11.0)
			body_y = abs(cos(t * 11.0)) * 0.06
			ll.x = s * 0.7
			lr.x = -s * 0.7
			sl.x = max(0.0, -s) * 0.9
			sr.x = max(0.0, s) * 0.9
			al.x = -s * 0.6 - 0.2
			ar.x = s * 0.6 - 0.2
			fl.x = -0.7
			fr.x = -0.7
			torso.x = 0.1 if not ape else 0.35
			if ape:
				al.z = 0.4
				ar.z = -0.4
		"punch", "punch2":
			var k: float = sin(clampf(p, 0, 1) * PI)
			var right: bool = name == "punch"
			torso.y = (-0.5 if right else 0.5) * k
			if right:
				ar = Vector3(lerpf(-0.7, -1.6, k), 0, -0.1)
				fr = Vector3(lerpf(-1.4, 0.0, k), 0, 0)
				al = Vector3(-0.6, 0, arm_base)
				fl = Vector3(-1.4, 0, 0)
			else:
				al = Vector3(lerpf(-0.7, -1.6, k), 0, 0.1)
				fl = Vector3(lerpf(-1.4, 0.0, k), 0, 0)
				ar = Vector3(-0.6, 0, -arm_base)
				fr = Vector3(-1.4, 0, 0)
			ll = Vector3(-0.4, 0, 0)
			lr = Vector3(0.3, 0, 0)
			sl.x = 0.4
		"kick", "airkick":
			var k: float = sin(clampf(p, 0, 1) * PI) if name == "kick" else 1.0
			lr = Vector3(-1.5 * k, 0, 0)
			sr = Vector3(0.2 * (1.0 - k), 0, 0)
			ll = Vector3(0.2 * k, 0, 0)
			sl = Vector3(0.6 * k if name == "airkick" else 0.2, 0, 0)
			torso.x = -0.3 * k
			al = Vector3(-0.3, 0, 0.9)
			ar = Vector3(-0.3, 0, -0.9)
			fl = Vector3(-0.3, 0, 0)
			fr = Vector3(-0.3, 0, 0)
		"uppercut":
			var k: float = sin(clampf(p, 0, 1) * PI)
			ar = Vector3(lerpf(-0.4, -2.9, k), 0, -0.2)
			fr = Vector3(lerpf(-1.6, -0.2, k), 0, 0)
			al = Vector3(-0.6, 0, arm_base)
			fl = Vector3(-1.4, 0, 0)
			torso = Vector3(-0.2 * k, -0.4 * k, 0)
			ll.x = -0.5 * k
			sl.x = 0.6 * k
			body_y = 0.15 * k
		"jump":
			ll.x = -0.9
			lr.x = -0.4
			sl.x = 1.3
			sr.x = 0.8
			al = Vector3(-2.4, 0, 0.3)
			ar = Vector3(-2.4, 0, -0.3)
			fl.x = -0.3
			fr.x = -0.3
		"hurt":
			torso.x = -0.4
			head.x = -0.4
			al = Vector3(0.3, 0, 0.8)
			ar = Vector3(0.3, 0, -0.8)
			fl.x = -0.3
			fr.x = -0.3
			ll.x = 0.2
			lr.x = -0.3
		"air":
			body_rot.x = -0.6 - p * 0.6
			torso.x = -0.4
			al = Vector3(-2.8, 0, 0.6)
			ar = Vector3(-2.8, 0, -0.6)
			ll.x = 0.4
			lr.x = -0.4
			sl.x = 0.6
		"down":
			body_rot.x = -PI / 2
			body_y = 0.25
			al = Vector3(-3.0, 0, 0.3)
			ar = Vector3(-3.0, 0, -0.3)
			fl.x = 0
			fr.x = 0
		"windup":
			var w := sin(t * 30.0) * 0.08
			torso.x = -0.25
			al = Vector3(-2.6 + w, 0, 0.5)
			ar = Vector3(-2.6 - w, 0, -0.5)
			fl.x = -0.8
			fr.x = -0.8
			ll.x = -0.3
			sl.x = 0.5
		"slam":
			var k: float = clampf(p * 2.0, 0, 1)
			torso.x = lerpf(-0.25, 0.7, k)
			al = Vector3(lerpf(-2.6, -0.9, k), 0, 0.3)
			ar = Vector3(lerpf(-2.6, -0.9, k), 0, -0.3)
			fl.x = -0.2
			fr.x = -0.2
			ll.x = -0.6
			sl.x = 0.9
			lr.x = 0.3
		"laugh":
			var w := sin(t * 25.0)
			torso.x = -0.35 + w * 0.1
			head.x = -0.5 + w * 0.15
			al = Vector3(-0.2, 0, 0.3 + w * 0.2)
			ar = Vector3(-0.2, 0, -0.3 - w * 0.2)
			fl.x = -1.8
			fr.x = -1.8
			body_y = abs(w) * 0.05
		"grabbed":
			var w := sin(t * 20.0)
			al = Vector3(-2.8 + w * 0.4, 0, 0.6)
			ar = Vector3(-2.8 - w * 0.4, 0, -0.6)
			ll.x = w * 0.6
			lr.x = -w * 0.6
		"tickle":
			var w := sin(t * 40.0)
			al = Vector3(-1.4 + w * 0.3, 0, 0.2)
			ar = Vector3(-1.4 - w * 0.3, 0, -0.2)
			fl.x = -0.4 + w * 0.3
			fr.x = -0.4 - w * 0.3
			torso.x = 0.3
			body_y = abs(w) * 0.04
		"staff":
			ar = Vector3(-1.2 - p * 0.5, 0, -0.1)
			fr = Vector3(-0.2, 0, 0)
			al = Vector3(-1.2 - p * 0.5, 0, 0.1)
			fl = Vector3(-0.4, 0, 0)
			torso.x = -0.15
			ll.x = -0.4
			sl.x = 0.5
			lr.x = 0.3
		"spin":
			body_rot.x = PI / 2
			body_rot.z = t * 30.0
			body_y = 1.0
			al = Vector3(-3.1, 0, 0.1)
			ar = Vector3(-3.1, 0, -0.1)
			fl.x = 0
			fr.x = 0
		"cheer":
			var b := absf(sin(t * 6.0))
			body_y = b * 0.25
			al = Vector3(-2.9, 0, 0.4)
			ar = Vector3(-2.9, 0, -0.4)
			fl.x = -0.3 * b
			fr.x = -0.3 * b
		"crouch":
			body_y = -0.25
			ll.x = -0.9
			lr.x = -0.9
			sl.x = 1.4
			sr.x = 1.4
			torso.x = 0.4
			al = Vector3(0.6, 0, 0.5)
			ar = Vector3(0.6, 0, -0.5)
	_r(parts, "torso", torso)
	_r(parts, "head", head)
	_r(parts, "arm_l", al)
	_r(parts, "arm_r", ar)
	_r(parts, "fore_l", fl)
	_r(parts, "fore_r", fr)
	_r(parts, "leg_l", ll)
	_r(parts, "leg_r", lr)
	_r(parts, "shin_l", sl)
	_r(parts, "shin_r", sr)
	if parts.has("tail"):
		(parts.tail as Node3D).rotation = Vector3(-0.6 + sin(t * 4.0) * 0.2, sin(t * 3.0) * 0.4, 0)
	if parts.has("hips"):
		(parts.hips as Node3D).position.y = hips_y
		(parts.hips as Node3D).rotation = hips_rot
	var body: Node3D = parts.body
	body.position.y = body_y
	body.rotation = body_rot
