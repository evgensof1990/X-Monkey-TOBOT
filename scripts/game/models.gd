class_name Models
## «Игрушечные» 3D-модели, собранные из гладких деталей.
## Все модели смотрят вперёд по оси +Z, ноги стоят на y = 0.
## pose() плавно переводит модель в нужную позу (ходьба, удар, прыжок...).

static var _mat_cache := {}


static func mat(c: Color, metal: float = 0.2, rough: float = 0.55, emit: float = 0.0) -> StandardMaterial3D:
	var key := "%s|%s|%s|%s" % [c.to_html(), metal, rough, emit]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	m.metallic_specular = 0.6
	m.rim_enabled = true
	m.rim = 0.25
	m.rim_tint = 0.4
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_cache[key] = m
	return m


## Блестящая «краска» корпуса робота.
static func paint(c: Color) -> StandardMaterial3D:
	var key := "paint|" + c.to_html()
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := mat(c, 0.35, 0.28).duplicate()
	m.clearcoat_enabled = true
	m.clearcoat = 0.6
	m.clearcoat_roughness = 0.15
	_mat_cache[key] = m
	return m


static func glow(c: Color, energy: float = 2.0) -> StandardMaterial3D:
	var key := "glow|%s|%s" % [c.to_html(), energy]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_cache[key] = m
	return m


static func box(parent: Node3D, size: Vector3, pos: Vector3, m: Material, rot: Vector3 = Vector3.ZERO, r: float = -1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = Meshes.rbox(size, r)
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func cyl(parent: Node3D, r: float, h: float, pos: Vector3, m: Material, rot: Vector3 = Vector3.ZERO, top_r: float = -1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var key := "cyl|%.3f|%.3f|%.3f" % [r, h, top_r]
	if not _mat_cache.has(key):
		var cm := CylinderMesh.new()
		cm.bottom_radius = r
		cm.top_radius = r if top_r < 0.0 else top_r
		cm.height = h
		cm.radial_segments = 20
		cm.rings = 1
		_mat_cache[key] = cm
	mi.mesh = _mat_cache[key]
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func sph(parent: Node3D, r: float, pos: Vector3, m: Material, scale: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var key := "sph|%.3f" % r
	if not _mat_cache.has(key):
		var sm := SphereMesh.new()
		sm.radius = r
		sm.height = r * 2.0
		sm.radial_segments = 20
		sm.rings = 10
		_mat_cache[key] = sm
	mi.mesh = _mat_cache[key]
	mi.material_override = m
	mi.position = pos
	mi.scale = scale
	parent.add_child(mi)
	return mi


static func cap(parent: Node3D, r: float, h: float, pos: Vector3, m: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var key := "cap|%.3f|%.3f" % [r, h]
	if not _mat_cache.has(key):
		var c := CapsuleMesh.new()
		c.radius = r
		c.height = maxf(h, r * 2.0)
		c.radial_segments = 16
		c.rings = 6
		_mat_cache[key] = c
	mi.mesh = _mat_cache[key]
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func torus(parent: Node3D, r_in: float, r_out: float, pos: Vector3, m: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = r_in
	t.outer_radius = r_out
	t.rings = 24
	t.ring_segments = 10
	mi.mesh = t
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func pivot(parent: Node3D, pos: Vector3, pname: String = "") -> Node3D:
	var n := Node3D.new()
	n.position = pos
	if pname != "":
		n.name = pname
	parent.add_child(n)
	return n


## Колесо: шина, диск, спицы.
static func wheel(parent: Node3D, r: float, w: float, pos: Vector3, rim: Color) -> Node3D:
	var p := pivot(parent, pos)
	var spin := pivot(p, Vector3.ZERO, "spin")
	cyl(spin, r, w, Vector3.ZERO, mat(Color("1b1d22"), 0.0, 0.85), Vector3(0, 0, PI / 2))
	cyl(spin, r * 0.62, w + 0.02, Vector3.ZERO, mat(rim, 0.75, 0.25), Vector3(0, 0, PI / 2))
	for i in 3:
		box(spin, Vector3(w + 0.04, r * 1.1, r * 0.16), Vector3.ZERO, mat(Color("2a2d33"), 0.6, 0.4), Vector3(i * PI / 3.0, 0, 0), r * 0.05)
	cyl(spin, r * 0.2, w + 0.06, Vector3.ZERO, mat(Color("d8dce4"), 0.9, 0.2), Vector3(0, 0, PI / 2))
	return p


# ---------------------------------------------------------------- РОБОТЫ

## Строит робота-героя. Возвращает словарь частей тела для анимации.
static func build_robot(root: Node3D, d: Dictionary) -> Dictionary:
	var P: Color = d.primary
	var S: Color = d.secondary
	var D: Color = d.dark
	var mp := paint(P)
	var ms := paint(S)
	var md := mat(D, 0.55, 0.4)
	var mj := mat(Color("30343c"), 0.8, 0.3)
	var mc := mat(Color("e4e8f0"), 0.95, 0.15)
	var mg := mat(Color(d.glass.r * 0.55, d.glass.g * 0.7, d.glass.b * 0.95), 0.2, 0.05)
	var me := glow(d.eye, 3.5)
	var ml := glow(Color("fff6c8"), 3.0)
	var id: String = d.id

	var body := pivot(root, Vector3.ZERO, "body")
	var parts := {"body": body}

	var hips := pivot(body, Vector3(0, 1.0, 0), "hips")
	parts.hips = hips
	box(hips, Vector3(0.64, 0.28, 0.42), Vector3(0, 0.02, 0), md)
	box(hips, Vector3(0.5, 0.05, 0.44), Vector3(0, 0.1, 0), me)

	for side in [-1, 1]:
		var leg := pivot(hips, Vector3(0.21 * side, -0.06, 0))
		box(leg, Vector3(0.25, 0.44, 0.28), Vector3(0, -0.22, 0), md)
		sph(leg, 0.15, Vector3(0, -0.45, 0.02), mj)
		var shin := pivot(leg, Vector3(0, -0.46, 0))
		box(shin, Vector3(0.34, 0.5, 0.4), Vector3(0, -0.21, 0.01), mp if id in ["T", "Z"] else ms)
		box(shin, Vector3(0.24, 0.16, 0.06), Vector3(0, -0.06, 0.21), mp if not id in ["T", "Z"] else ms)
		box(shin, Vector3(0.12, 0.05, 0.04), Vector3(0, -0.24, 0.215), ml)
		wheel(shin, 0.17, 0.1, Vector3(0.21 * side, -0.2, -0.05), S if id != "Y" else Color("dfe7f2"))
		var foot := pivot(shin, Vector3(0, -0.45, 0.04))
		box(foot, Vector3(0.38, 0.14, 0.56), Vector3(0, -0.02, 0.04), md)
		box(foot, Vector3(0.34, 0.08, 0.14), Vector3(0, 0.03, 0.28), mp)
		parts["leg_l" if side < 0 else "leg_r"] = leg
		parts["shin_l" if side < 0 else "shin_r"] = shin

	var torso := pivot(hips, Vector3(0, 0.14, 0), "torso")
	parts.torso = torso
	box(torso, Vector3(0.48, 0.24, 0.34), Vector3(0, 0.08, 0), mj)
	var chest := pivot(torso, Vector3(0, 0.42, 0), "chest")
	var cw := 1.0 if id != "Z" else 1.1
	box(chest, Vector3(cw, 0.62, 0.58), Vector3.ZERO, mp, Vector3.ZERO, 0.1)
	# Передок машины на груди: стекло, решётка, фары
	box(chest, Vector3(0.7, 0.24, 0.06), Vector3(0, 0.12, 0.29), mg, Vector3(-0.15, 0, 0), 0.03)
	box(chest, Vector3(0.5, 0.14, 0.05), Vector3(0, -0.15, 0.3), mj, Vector3.ZERO, 0.02)
	for i in 4:
		box(chest, Vector3(0.44, 0.015, 0.02), Vector3(0, -0.2 + i * 0.035, 0.33), mc, Vector3.ZERO, 0.005)
	box(chest, Vector3(0.18, 0.08, 0.04), Vector3(-0.34, -0.13, 0.3), ml)
	box(chest, Vector3(0.18, 0.08, 0.04), Vector3(0.34, -0.13, 0.3), ml)
	box(chest, Vector3(cw - 0.06, 0.1, 0.62), Vector3(0, -0.29, 0), ms)
	var emb := Label3D.new()
	emb.text = id
	emb.font_size = 56
	emb.pixel_size = 0.0035
	emb.modulate = d.eye
	emb.outline_size = 8
	emb.outline_modulate = Color("101018")
	emb.position = Vector3(0, -0.02, 0.33)
	emb.shaded = false
	chest.add_child(emb)
	parts.chest = chest

	match id:
		"T":
			wheel(chest, 0.36, 0.22, Vector3(-0.46, 0.34, -0.36), S)
			wheel(chest, 0.36, 0.22, Vector3(0.46, 0.34, -0.36), S)
			cyl(chest, 0.05, 0.55, Vector3(0.28, 0.6, -0.18), mc)
			cyl(chest, 0.07, 0.06, Vector3(0.28, 0.88, -0.18), mj)
			box(chest, Vector3(1.04, 0.1, 0.64), Vector3(0, 0.34, 0), ms)
		"X":
			box(chest, Vector3(0.1, 0.5, 0.36), Vector3(-0.5, 0.36, -0.3), ms, Vector3(0, 0, 0.45))
			box(chest, Vector3(0.1, 0.5, 0.36), Vector3(0.5, 0.36, -0.3), ms, Vector3(0, 0, -0.45))
			box(chest, Vector3(0.8, 0.12, 0.3), Vector3(0, 0.36, -0.18), mp)
		"D":
			box(chest, Vector3(0.74, 0.42, 0.12), Vector3(0, 0.12, -0.36), mp, Vector3(-0.35, 0, 0))
			sph(chest, 0.08, Vector3(0, 0.38, -0.3), me)
		"Y":
			box(chest, Vector3(1.2, 0.06, 0.26), Vector3(0, 0.62, -0.34), ms)
			box(chest, Vector3(0.07, 0.28, 0.12), Vector3(-0.42, 0.48, -0.34), mj)
			box(chest, Vector3(0.07, 0.28, 0.12), Vector3(0.42, 0.48, -0.34), mj)
			box(chest, Vector3(0.3, 0.5, 0.08), Vector3(-0.5, 0.2, -0.3), mp, Vector3(0.2, 0.3, 0.4))
			box(chest, Vector3(0.3, 0.5, 0.08), Vector3(0.5, 0.2, -0.3), mp, Vector3(0.2, -0.3, -0.4))
		"Z":
			# Минивэн: сдвижные двери-крылья и багажник на крыше
			box(chest, Vector3(0.12, 0.62, 0.7), Vector3(-0.62, 0.06, -0.34), mp, Vector3(0, -0.35, 0))
			box(chest, Vector3(0.12, 0.62, 0.7), Vector3(0.62, 0.06, -0.34), mp, Vector3(0, 0.35, 0))
			box(chest, Vector3(0.08, 0.3, 0.4), Vector3(-0.68, 0.14, -0.38), mg, Vector3(0, -0.35, 0))
			box(chest, Vector3(0.08, 0.3, 0.4), Vector3(0.68, 0.14, -0.38), mg, Vector3(0, 0.35, 0))
			box(chest, Vector3(0.9, 0.05, 0.06), Vector3(0, 0.36, -0.12), mc)
			box(chest, Vector3(0.9, 0.05, 0.06), Vector3(0, 0.36, 0.12), mc)
		"Pi":
			sph(chest, 0.26, Vector3(-0.34, 0.2, -0.32), mp, Vector3(1, 1, 0.5))
			sph(chest, 0.26, Vector3(0.34, 0.2, -0.32), mp, Vector3(1, 1, 0.5))
			torus(chest, 0.2, 0.26, Vector3(0, 0.1, -0.36), me, Vector3(PI / 2, 0, 0))

	var head := pivot(torso, Vector3(0, 0.82, 0.02), "head")
	parts.head = head
	cyl(head, 0.09, 0.16, Vector3(0, 0.02, 0), mj)
	var helm := D if not id in ["Y", "Pi"] else Color("eef2f8")
	box(head, Vector3(0.4, 0.38, 0.38), Vector3(0, 0.22, 0), paint(helm), Vector3.ZERO, 0.08)
	box(head, Vector3(0.3, 0.2, 0.05), Vector3(0, 0.15, 0.19), mat(Color("cfd6e2"), 0.6, 0.3), Vector3.ZERO, 0.03)
	box(head, Vector3(0.32, 0.08, 0.05), Vector3(0, 0.25, 0.205), me, Vector3.ZERO, 0.02)
	box(head, Vector3(0.12, 0.03, 0.04), Vector3(0, 0.1, 0.22), mj)
	match id:
		"T":
			box(head, Vector3(0.46, 0.12, 0.44), Vector3(0, 0.42, 0), mp)
			cyl(head, 0.025, 0.32, Vector3(0.14, 0.6, -0.05), mc)
			sph(head, 0.04, Vector3(0.14, 0.77, -0.05), me)
		"X":
			box(head, Vector3(0.08, 0.36, 0.3), Vector3(0, 0.46, -0.02), mp, Vector3(-0.35, 0, 0))
			box(head, Vector3(0.07, 0.24, 0.18), Vector3(-0.22, 0.36, 0), ms, Vector3(0, 0, 0.55))
			box(head, Vector3(0.07, 0.24, 0.18), Vector3(0.22, 0.36, 0), ms, Vector3(0, 0, -0.55))
		"D":
			sph(head, 0.1, Vector3(-0.23, 0.34, 0), mp)
			sph(head, 0.1, Vector3(0.23, 0.34, 0), mp)
			box(head, Vector3(0.42, 0.08, 0.4), Vector3(0, 0.42, 0), mp)
		"Y":
			box(head, Vector3(0.07, 0.3, 0.14), Vector3(-0.24, 0.38, 0), mp, Vector3(0, 0, 0.5))
			box(head, Vector3(0.07, 0.3, 0.14), Vector3(0.24, 0.38, 0), mp, Vector3(0, 0, -0.5))
			box(head, Vector3(0.18, 0.1, 0.1), Vector3(0, 0.44, 0.12), mp, Vector3(0.4, 0, 0))
		"Z":
			box(head, Vector3(0.46, 0.1, 0.46), Vector3(0, 0.44, 0), mp)
			box(head, Vector3(0.36, 0.05, 0.05), Vector3(0, 0.5, 0.14), mc)
			box(head, Vector3(0.36, 0.05, 0.05), Vector3(0, 0.5, -0.14), mc)
		"Pi":
			torus(head, 0.18, 0.22, Vector3(0, 0.46, 0), ms, Vector3(0, 0, 0))
			cyl(head, 0.02, 0.24, Vector3(0, 0.56, 0), mc)
			sph(head, 0.06, Vector3(0, 0.7, 0), me)

	for side in [-1, 1]:
		var arm := pivot(torso, Vector3(0.62 * side * cw, 0.62, 0))
		box(arm, Vector3(0.38, 0.28, 0.46), Vector3(0.05 * side, 0.06, 0), mp, Vector3(0, 0, -0.12 * side), 0.08)
		if id in ["T", "X"]:
			wheel(arm, 0.14, 0.08, Vector3(0.2 * side, 0.12, 0), S)
		box(arm, Vector3(0.2, 0.4, 0.22), Vector3(0, -0.2, 0), md)
		sph(arm, 0.12, Vector3(0, -0.4, 0), mj)
		var fore := pivot(arm, Vector3(0, -0.42, 0))
		box(fore, Vector3(0.28, 0.38, 0.3), Vector3(0, -0.16, 0), ms if not id in ["T", "Z"] else mp)
		box(fore, Vector3(0.06, 0.2, 0.2), Vector3(0.14 * side, -0.16, 0), mj)
		box(fore, Vector3(0.26, 0.24, 0.26), Vector3(0, -0.44, 0.01), md, Vector3.ZERO, 0.06)
		box(fore, Vector3(0.27, 0.05, 0.1), Vector3(0, -0.36, 0.11), mc, Vector3.ZERO, 0.02)
		var hand := pivot(fore, Vector3(0, -0.46, 0))
		parts["arm_l" if side < 0 else "arm_r"] = arm
		parts["fore_l" if side < 0 else "fore_r"] = fore
		parts["hand_l" if side < 0 else "hand_r"] = hand
	return parts


## Машина, в которую превращается герой.
static func build_car(root: Node3D, d: Dictionary) -> Dictionary:
	var car := pivot(root, Vector3.ZERO, "car")
	var mp := paint(d.primary)
	var ms := paint(d.secondary)
	var mg := mat(Color(d.glass.r * 0.45, d.glass.g * 0.55, d.glass.b * 0.8), 0.3, 0.05)
	var mj := mat(Color("26292f"), 0.6, 0.4)
	var mc := mat(Color("e4e8f0"), 0.95, 0.15)
	var ml := glow(Color("fff6c8"), 3.0)
	var mr := glow(Color("ff3030"), 2.5)
	var wheels: Array = []
	var back := -1.0
	match String(d.car):
		"tractor":
			box(car, Vector3(1.0, 0.55, 1.5), Vector3(0, 0.78, 0.25), mp, Vector3.ZERO, 0.12)
			box(car, Vector3(0.92, 0.72, 0.82), Vector3(0, 1.32, -0.35), mg, Vector3.ZERO, 0.06)
			box(car, Vector3(1.04, 0.1, 0.92), Vector3(0, 1.7, -0.35), mp)
			cyl(car, 0.06, 0.6, Vector3(0.25, 1.3, 0.6), mc)
			box(car, Vector3(1.12, 0.3, 0.2), Vector3(0, 0.45, 1.05), ms)
			for i in 5:
				box(car, Vector3(0.6, 0.03, 0.03), Vector3(0, 0.62 + i * 0.07, 1.01), mc)
			wheels.append(wheel(car, 0.58, 0.34, Vector3(-0.64, 0.58, -0.45), d.secondary))
			wheels.append(wheel(car, 0.58, 0.34, Vector3(0.64, 0.58, -0.45), d.secondary))
			wheels.append(wheel(car, 0.34, 0.22, Vector3(-0.56, 0.34, 0.75), d.secondary))
			wheels.append(wheel(car, 0.34, 0.22, Vector3(0.56, 0.34, 0.75), d.secondary))
			box(car, Vector3(0.16, 0.1, 0.04), Vector3(-0.3, 0.88, 1.01), ml)
			box(car, Vector3(0.16, 0.1, 0.04), Vector3(0.3, 0.88, 1.01), ml)
			back = -0.8
		"sport":
			box(car, Vector3(1.08, 0.34, 2.24), Vector3(0, 0.44, 0), mp, Vector3.ZERO, 0.14)
			box(car, Vector3(0.86, 0.3, 0.95), Vector3(0, 0.72, -0.15), mg, Vector3(0.1, 0, 0), 0.12)
			box(car, Vector3(1.14, 0.05, 0.28), Vector3(0, 0.86, -1.02), ms)
			box(car, Vector3(0.06, 0.26, 0.1), Vector3(-0.42, 0.7, -1.02), mj)
			box(car, Vector3(0.06, 0.26, 0.1), Vector3(0.42, 0.7, -1.02), mj)
			box(car, Vector3(0.6, 0.06, 0.8), Vector3(0, 0.62, 0.62), ms)
			for x in [-0.56, 0.56]:
				for z in [-0.7, 0.72]:
					wheels.append(wheel(car, 0.25, 0.22, Vector3(x, 0.25, z), Color("dfe7f2")))
			box(car, Vector3(0.24, 0.07, 0.04), Vector3(-0.36, 0.5, 1.12), ml)
			box(car, Vector3(0.24, 0.07, 0.04), Vector3(0.36, 0.5, 1.12), ml)
			back = -1.12
		"mini":
			box(car, Vector3(0.96, 0.46, 1.6), Vector3(0, 0.52, 0), mp, Vector3.ZERO, 0.16)
			box(car, Vector3(0.86, 0.44, 0.96), Vector3(0, 0.95, -0.12), mg, Vector3.ZERO, 0.14)
			box(car, Vector3(0.9, 0.08, 0.96), Vector3(0, 1.19, -0.12), ms)
			for x in [-0.48, 0.48]:
				for z in [-0.52, 0.52]:
					wheels.append(wheel(car, 0.23, 0.18, Vector3(x, 0.23, z), d.secondary))
			sph(car, 0.09, Vector3(-0.3, 0.62, 0.8), ml)
			sph(car, 0.09, Vector3(0.3, 0.62, 0.8), ml)
			back = -0.81
		"minivan":
			box(car, Vector3(1.1, 0.6, 2.1), Vector3(0, 0.62, 0), mp, Vector3.ZERO, 0.14)
			box(car, Vector3(1.04, 0.56, 1.6), Vector3(0, 1.18, -0.22), mp, Vector3.ZERO, 0.14)
			box(car, Vector3(1.08, 0.36, 1.4), Vector3(0, 1.2, -0.25), mg, Vector3.ZERO, 0.1)
			box(car, Vector3(1.0, 0.3, 0.5), Vector3(0, 0.98, 0.72), mg, Vector3(-0.6, 0, 0), 0.08)
			box(car, Vector3(0.8, 0.04, 0.04), Vector3(0, 1.5, -0.6), mc)
			box(car, Vector3(0.8, 0.04, 0.04), Vector3(0, 1.5, 0.1), mc)
			for x in [-0.56, 0.56]:
				for z in [-0.68, 0.7]:
					wheels.append(wheel(car, 0.27, 0.2, Vector3(x, 0.27, z), d.secondary))
			box(car, Vector3(0.22, 0.1, 0.04), Vector3(-0.36, 0.72, 1.06), ml)
			box(car, Vector3(0.22, 0.1, 0.04), Vector3(0.36, 0.72, 1.06), ml)
			back = -1.06
		"coupe":
			box(car, Vector3(1.0, 0.42, 1.9), Vector3(0, 0.48, 0), mp, Vector3.ZERO, 0.2)
			sph(car, 0.6, Vector3(0, 0.75, -0.1), mg, Vector3(0.8, 0.5, 1.1))
			box(car, Vector3(0.86, 0.06, 0.4), Vector3(0, 0.72, 0.62), ms)
			for x in [-0.5, 0.5]:
				for z in [-0.62, 0.62]:
					wheels.append(wheel(car, 0.24, 0.18, Vector3(x, 0.24, z), d.secondary))
			sph(car, 0.08, Vector3(-0.32, 0.56, 0.94), ml)
			sph(car, 0.08, Vector3(0.32, 0.56, 0.94), ml)
			torus(car, 0.08, 0.11, Vector3(0, 1.05, -0.1), glow(d.eye, 3.0))
			back = -0.96
		_:
			box(car, Vector3(1.06, 0.52, 1.92), Vector3(0, 0.56, 0), mp, Vector3.ZERO, 0.14)
			box(car, Vector3(0.98, 0.5, 1.16), Vector3(0, 1.06, -0.2), mg, Vector3.ZERO, 0.12)
			box(car, Vector3(1.02, 0.08, 1.16), Vector3(0, 1.33, -0.2), mp)
			box(car, Vector3(1.12, 0.16, 0.16), Vector3(0, 0.36, 0.96), mj)
			for x in [-0.54, 0.54]:
				for z in [-0.62, 0.62]:
					wheels.append(wheel(car, 0.28, 0.2, Vector3(x, 0.28, z), d.secondary))
			box(car, Vector3(0.2, 0.12, 0.04), Vector3(-0.36, 0.66, 0.97), ml)
			box(car, Vector3(0.2, 0.12, 0.04), Vector3(0.36, 0.66, 0.97), ml)
			back = -0.97
	box(car, Vector3(0.16, 0.08, 0.04), Vector3(-0.38, 0.6, back), mr)
	box(car, Vector3(0.16, 0.08, 0.04), Vector3(0.38, 0.6, back), mr)
	return {"car": car, "wheels": wheels}


## Посох с когтями для суперудара «Терра-зуб».
static func build_staff(parent: Node3D) -> Node3D:
	var st := pivot(parent, Vector3.ZERO, "staff")
	var green := glow(Color("57ff6b"), 3.0)
	cyl(st, 0.05, 2.2, Vector3.ZERO, mat(Color("4a3a2a"), 0.3, 0.6), Vector3(PI / 2, 0, 0))
	for i in 3:
		torus(st, 0.05, 0.08, Vector3(0, 0, -0.6 + i * 0.5), mat(Color("c8a040"), 0.9, 0.2), Vector3(PI / 2, 0, 0))
	var head := pivot(st, Vector3(0, 0, 1.15))
	sph(head, 0.16, Vector3.ZERO, green)
	for i in 4:
		var a := i * TAU / 4.0
		box(head, Vector3(0.06, 0.06, 0.44), Vector3(cos(a) * 0.14, sin(a) * 0.14, 0.18),
			mat(Color("d8d8d8"), 0.9, 0.15), Vector3(-sin(a) * 0.5, cos(a) * 0.5, 0))
	st.set_meta("tip", head)
	return st


## Большой соединённый тобот (два героя в одном). Цвета берутся от обоих.
static func build_giant(root: Node3D, a: Dictionary, b: Dictionary) -> Dictionary:
	var da := a.duplicate()
	da.id = "★"
	da.secondary = b.primary
	da.dark = Color("2a2e38")
	da.eye = Color("ffe14a")
	var parts := build_robot(root, da)
	# Броня второго героя на плечах и ногах + большие крылья
	var mb := paint(b.primary)
	for side in [-1, 1]:
		var arm: Node3D = parts["arm_l" if side < 0 else "arm_r"]
		box(arm, Vector3(0.5, 0.2, 0.56), Vector3(0.08 * side, 0.26, 0), mb, Vector3(0, 0, -0.25 * side))
		var shin: Node3D = parts["shin_l" if side < 0 else "shin_r"]
		box(shin, Vector3(0.4, 0.3, 0.46), Vector3(0, -0.1, 0.02), mb)
	var chest: Node3D = parts.chest
	for side in [-1, 1]:
		box(chest, Vector3(0.1, 0.9, 0.5), Vector3(0.62 * side, 0.4, -0.4), mb, Vector3(0.2, 0, 0.5 * side))
	box(chest, Vector3(0.4, 0.4, 0.06), Vector3(0, 0.02, 0.33), glow(Color("ffe14a"), 2.0), Vector3(0, 0, PI / 4))
	return parts


## Летательный аппарат (ховербайк) для полёта в конце уровня 2.
static func build_hoverbike(root: Node3D, c: Color) -> Dictionary:
	var bike := pivot(root, Vector3.ZERO, "bike")
	var mp := paint(c)
	var mj := mat(Color("2a2e36"), 0.7, 0.3)
	box(bike, Vector3(0.8, 0.3, 2.0), Vector3(0, 0, 0), mp, Vector3.ZERO, 0.14)
	box(bike, Vector3(0.6, 0.2, 0.6), Vector3(0, 0.2, 0.7), mat(Color("6fd0ff"), 0.2, 0.05), Vector3(-0.4, 0, 0))
	box(bike, Vector3(1.6, 0.08, 0.5), Vector3(0, -0.05, -0.5), mj)
	var flames := []
	for side in [-1, 1]:
		cyl(bike, 0.16, 0.6, Vector3(0.65 * side, 0, -0.55), mj, Vector3(PI / 2, 0, 0))
		var f := sph(bike, 0.14, Vector3(0.65 * side, 0, -0.95), glow(Color("6af0ff"), 4.0), Vector3(1, 1, 2.2))
		flames.append(f)
	sph(bike, 0.3, Vector3(0, -0.25, 0), glow(Color(0.4, 0.9, 1.0, 0.5), 2.5), Vector3(1.5, 0.3, 3.0))
	return {"bike": bike, "flames": flames}


static func build_bomb(root: Node3D) -> Dictionary:
	var b := pivot(root, Vector3.ZERO, "bomb")
	sph(b, 0.26, Vector3(0, 0.26, 0), mat(Color("1d1f28"), 0.5, 0.35))
	cyl(b, 0.07, 0.1, Vector3(0, 0.53, 0), mat(Color("8a8f9c"), 0.8, 0.3))
	box(b, Vector3(0.03, 0.12, 0.03), Vector3(0.03, 0.62, 0), mat(Color("c8b48a"), 0.0, 0.9), Vector3(0, 0, -0.4))
	var spark := sph(b, 0.06, Vector3(0.07, 0.69, 0), glow(Color("ffb03a"), 5.0))
	box(b, Vector3(0.2, 0.08, 0.02), Vector3(0, 0.3, 0.255), glow(Color("ff3030"), 1.5))
	return {"bomb": b, "spark": spark}


# ---------------------------------------------------------------- ОБЕЗЬЯНЫ

## kind: small, big, boss, bomber, ninja, jet, admiral
static func build_monkey(root: Node3D, kind: String) -> Dictionary:
	var fur := Color("8a4d24")
	var fur2 := Color("6a3818")
	var face := Color("efc9a0")
	var armor := Color("6b6f7c")
	var eye := Color("ff2a2a")
	match kind:
		"big":
			fur = Color("5a4a7a")
			fur2 = Color("44375e")
			face = Color("c9a4c0")
			armor = Color("3d4a66")
		"boss":
			fur = Color("3a2448")
			fur2 = Color("2a1834")
			face = Color("b48aa8")
			armor = Color("d4a82a")
		"bomber":
			fur = Color("a0602a")
			fur2 = Color("7a4418")
			armor = Color("4a5a3a")
		"ninja":
			fur = Color("303038")
			fur2 = Color("202028")
			face = Color("d8b090")
			armor = Color("c02838")
			eye = Color("ffe040")
		"jet":
			fur = Color("6a5040")
			fur2 = Color("4a3428")
			armor = Color("8090a8")
		"admiral":
			fur = Color("4a3a5a")
			fur2 = Color("342840")
			face = Color("c8a0b0")
			armor = Color("e0e4f0")
			eye = Color("40e0ff")
	var mf := mat(fur, 0.0, 0.85)
	var mf2 := mat(fur2, 0.0, 0.9)
	var mfa := mat(face, 0.0, 0.7)
	var ma := mat(armor, 0.75, 0.3)
	var me := glow(eye, 4.0)
	var mt := mat(Color("f4f0e6"), 0.0, 0.4)
	var mdark := mat(Color("1a1010"), 0.0, 0.6)

	var body := pivot(root, Vector3.ZERO, "body")
	var parts := {"body": body}
	var hips := pivot(body, Vector3(0, 0.62, 0), "hips")
	parts.hips = hips
	sph(hips, 0.28, Vector3(0, 0.0, 0), mf, Vector3(1.1, 0.8, 1.0))
	for side in [-1, 1]:
		var leg := pivot(hips, Vector3(0.18 * side, -0.05, 0))
		cap(leg, 0.12, 0.38, Vector3(0, -0.15, 0.02), mf)
		var shin := pivot(leg, Vector3(0, -0.3, 0.04))
		cap(shin, 0.1, 0.3, Vector3(0, -0.1, 0), mf2)
		box(shin, Vector3(0.2, 0.08, 0.32), Vector3(0, -0.24, 0.07), mfa, Vector3.ZERO, 0.04)
		parts["leg_l" if side < 0 else "leg_r"] = leg
		parts["shin_l" if side < 0 else "shin_r"] = shin
	var tail := pivot(hips, Vector3(0, 0.0, -0.25), "tail")
	parts.tail = tail
	var seg := tail
	for i in 6:
		var s := cap(seg, 0.045, 0.24, Vector3(0, 0.1, -0.04), mf if i % 2 == 0 else mf2, Vector3(-0.5, 0, 0))
		seg = pivot(s, Vector3(0, 0.11, 0))
		seg.rotation.x = 0.35

	var torso := pivot(hips, Vector3(0, 0.12, 0), "torso")
	parts.torso = torso
	sph(torso, 0.34, Vector3(0, 0.3, 0), mf, Vector3(1.05, 1.0, 0.9))
	sph(torso, 0.24, Vector3(0, 0.26, 0.14), mfa, Vector3(1.0, 1.1, 0.6))
	for i in 3:
		sph(torso, 0.1, Vector3(-0.15 + i * 0.15, 0.62, -0.1), mf2, Vector3(1, 0.6, 1))
	box(torso, Vector3(0.5, 0.18, 0.1), Vector3(0, 0.46, 0.26), ma)
	match kind:
		"big", "boss":
			box(torso, Vector3(0.9, 0.18, 0.52), Vector3(0, 0.6, 0), ma)
			box(torso, Vector3(0.4, 0.3, 0.08), Vector3(0, 0.3, 0.3), ma)
		"bomber":
			box(torso, Vector3(0.6, 0.1, 0.5), Vector3(0, 0.2, 0), mat(Color("5a3a20")), Vector3(0, 0, 0.5))
			for i in 3:
				sph(torso, 0.07, Vector3(-0.2 + i * 0.2, 0.18 + i * 0.08, 0.28), mat(Color("1d1f28"), 0.5, 0.35))
		"ninja":
			box(torso, Vector3(0.7, 0.1, 0.06), Vector3(0, 0.1, 0.0), ma, Vector3(0, 0, 0))
			box(torso, Vector3(0.06, 0.8, 0.06), Vector3(0, 0.4, -0.3), mat(Color("c0c4d0"), 0.9, 0.2), Vector3(0, 0, 0.7))
		"jet":
			box(torso, Vector3(0.5, 0.5, 0.26), Vector3(0, 0.36, -0.32), ma)
			for side in [-1, 1]:
				cyl(torso, 0.09, 0.4, Vector3(0.18 * side, 0.3, -0.42), mat(Color("4a4e58"), 0.8, 0.3))
				var fl := sph(torso, 0.08, Vector3(0.18 * side, 0.06, -0.42), glow(Color("ffa030"), 5.0), Vector3(1, 2.4, 1))
				fl.name = "flame"
		"admiral":
			box(torso, Vector3(0.74, 0.55, 0.5), Vector3(0, 0.34, 0.02), mat(Color("2a3a6a"), 0.2, 0.6))
			for side in [-1, 1]:
				box(torso, Vector3(0.24, 0.06, 0.3), Vector3(0.36 * side, 0.64, 0), ma)
			for i in 3:
				sph(torso, 0.04, Vector3(0.12, 0.45 - i * 0.12, 0.27), mat(Color("ffd040"), 0.9, 0.2))

	var head := pivot(torso, Vector3(0, 0.66, 0.04), "head")
	parts.head = head
	sph(head, 0.27, Vector3(0, 0.12, 0), mf)
	sph(head, 0.2, Vector3(0, 0.08, 0.13), mfa, Vector3(1.1, 0.95, 0.8))
	sph(head, 0.12, Vector3(0, -0.01, 0.25), mfa, Vector3(1.4, 0.8, 0.8))
	sph(head, 0.03, Vector3(-0.05, 0.02, 0.35), mdark)
	sph(head, 0.03, Vector3(0.05, 0.02, 0.35), mdark)
	for side in [-1, 1]:
		sph(head, 0.11, Vector3(0.28 * side, 0.16, 0), mf, Vector3(0.5, 1, 1))
		sph(head, 0.07, Vector3(0.3 * side, 0.16, 0.02), mfa, Vector3(0.4, 0.8, 0.8))
		sph(head, 0.05, Vector3(0.085 * side, 0.16, 0.27), mt)
		sph(head, 0.032, Vector3(0.085 * side, 0.16, 0.305), me)
		box(head, Vector3(0.13, 0.04, 0.05), Vector3(0.085 * side, 0.235, 0.28), mdark, Vector3(0, 0, -0.5 * side), 0.015)
	box(head, Vector3(0.16, 0.05, 0.04), Vector3(0, -0.07, 0.33), mt, Vector3.ZERO, 0.015)
	match kind:
		"small":
			box(head, Vector3(0.38, 0.08, 0.12), Vector3(0, 0.3, 0.12), ma)
			cyl(head, 0.015, 0.2, Vector3(0.1, 0.44, 0), ma)
			sph(head, 0.03, Vector3(0.1, 0.55, 0), me)
		"big":
			box(head, Vector3(0.52, 0.16, 0.52), Vector3(0, 0.33, 0), ma)
			box(head, Vector3(0.06, 0.2, 0.3), Vector3(0, 0.46, 0), glow(Color("ff3050"), 2.0))
		"boss":
			var crown := pivot(head, Vector3(0, 0.37, 0))
			cyl(crown, 0.21, 0.12, Vector3.ZERO, ma)
			for i in 5:
				var a := i * TAU / 5.0
				box(crown, Vector3(0.06, 0.18, 0.06), Vector3(cos(a) * 0.18, 0.13, sin(a) * 0.18), ma)
			sph(crown, 0.05, Vector3(0, 0.05, 0.21), glow(Color("ff3070"), 3.0))
		"bomber":
			box(head, Vector3(0.44, 0.12, 0.2), Vector3(0, 0.22, 0.2), mat(Color("303030")), Vector3.ZERO, 0.03)
			sph(head, 0.07, Vector3(-0.1, 0.22, 0.3), glow(Color("ffd040"), 1.5))
			sph(head, 0.07, Vector3(0.1, 0.22, 0.3), glow(Color("ffd040"), 1.5))
		"ninja":
			box(head, Vector3(0.58, 0.08, 0.58), Vector3(0, 0.2, 0), ma, Vector3(0, 0, 0))
			box(head, Vector3(0.06, 0.06, 0.4), Vector3(0.2, 0.2, -0.36), ma, Vector3(0.4, 0.3, 0))
		"jet":
			sph(head, 0.3, Vector3(0, 0.14, 0), mat(Color(0.7, 0.9, 1.0, 0.35), 0.2, 0.05))
		"admiral":
			box(head, Vector3(0.6, 0.1, 0.34), Vector3(0, 0.36, 0.02), mat(Color("1a2448")), Vector3.ZERO, 0.04)
			box(head, Vector3(0.4, 0.18, 0.3), Vector3(0, 0.46, 0), mat(Color("1a2448")), Vector3.ZERO, 0.04)
			sph(head, 0.06, Vector3(0, 0.46, 0.16), mat(Color("ffd040"), 0.9, 0.2))
			box(head, Vector3(0.12, 0.08, 0.04), Vector3(0.09, 0.16, 0.31), mat(Color("101010")))

	for side in [-1, 1]:
		var arm := pivot(torso, Vector3(0.38 * side, 0.5, 0))
		cap(arm, 0.12, 0.42, Vector3(0, -0.18, 0), mf)
		var fore := pivot(arm, Vector3(0, -0.38, 0))
		cap(fore, 0.11, 0.38, Vector3(0, -0.16, 0), mf2)
		sph(fore, 0.13, Vector3(0, -0.38, 0.02), mfa)
		if kind in ["big", "boss", "admiral"]:
			box(fore, Vector3(0.28, 0.2, 0.28), Vector3(0, -0.2, 0), ma)
		var hand := pivot(fore, Vector3(0, -0.4, 0))
		parts["arm_l" if side < 0 else "arm_r"] = arm
		parts["fore_l" if side < 0 else "fore_r"] = fore
		parts["hand_l" if side < 0 else "hand_r"] = hand
	return parts


## Обезьяний шагоход: большой робот на двух ногах, внутри сидит мартышка.
static func build_walker(root: Node3D) -> Dictionary:
	var body := pivot(root, Vector3.ZERO, "body")
	var parts := {"body": body}
	var mm := mat(Color("6a7060"), 0.7, 0.35)
	var md := mat(Color("343830"), 0.7, 0.4)
	var my := paint(Color("e0b020"))
	var hips := pivot(body, Vector3(0, 1.4, 0), "hips")
	parts.hips = hips
	for side in [-1, 1]:
		var leg := pivot(hips, Vector3(0.45 * side, 0, 0))
		box(leg, Vector3(0.3, 0.8, 0.34), Vector3(0, -0.35, 0.1), mm, Vector3(-0.3, 0, 0))
		sph(leg, 0.18, Vector3(0, -0.72, 0.22), md)
		var shin := pivot(leg, Vector3(0, -0.72, 0.22))
		box(shin, Vector3(0.26, 0.7, 0.3), Vector3(0, -0.3, -0.1), mm, Vector3(0.4, 0, 0))
		box(shin, Vector3(0.5, 0.12, 0.7), Vector3(0, -0.66, -0.02), md)
		box(shin, Vector3(0.1, 0.1, 0.3), Vector3(0, -0.6, 0.38), my)
		parts["leg_l" if side < 0 else "leg_r"] = leg
		parts["shin_l" if side < 0 else "shin_r"] = shin
	var torso := pivot(hips, Vector3(0, 0.1, 0), "torso")
	parts.torso = torso
	box(torso, Vector3(1.3, 0.8, 1.1), Vector3(0, 0.4, 0), mm, Vector3.ZERO, 0.18)
	box(torso, Vector3(1.32, 0.12, 0.6), Vector3(0, 0.1, 0.3), my)
	for i in 4:
		box(torso, Vector3(0.16, 0.12, 0.04), Vector3(-0.45 + i * 0.3, 0.1, 0.61), md)
	# Кабина со стеклом
	sph(torso, 0.48, Vector3(0, 0.85, 0.1), mat(Color(0.6, 0.85, 1.0, 0.35), 0.2, 0.05), Vector3(1.1, 0.8, 1.0))
	var pilot := pivot(torso, Vector3(0, 0.62, 0.1), "pilot")
	var pp := build_monkey(pilot, "small")
	pilot.scale = Vector3.ONE * 0.55
	parts.pilot_parts = pp
	for side in [-1, 1]:
		var arm := pivot(torso, Vector3(0.8 * side, 0.5, 0.1))
		box(arm, Vector3(0.3, 0.3, 0.3), Vector3.ZERO, md)
		var fore := pivot(arm, Vector3(0, -0.1, 0))
		box(fore, Vector3(0.24, 0.24, 0.9), Vector3(0, -0.1, 0.4), mm)
		cyl(fore, 0.1, 0.4, Vector3(0, -0.1, 0.95), md, Vector3(PI / 2, 0, 0))
		sph(fore, 0.08, Vector3(0, -0.1, 1.16), glow(Color("ff5030"), 3.0))
		parts["arm_l" if side < 0 else "arm_r"] = arm
		parts["fore_l" if side < 0 else "fore_r"] = fore
	return parts


## Летающий корабль Адмирала Бабуина (босс уровня 2).
static func build_gunship(root: Node3D) -> Dictionary:
	var ship := pivot(root, Vector3.ZERO, "ship")
	var mm := mat(Color("5a5068"), 0.75, 0.3)
	var md := mat(Color("2a2434"), 0.7, 0.4)
	var my := paint(Color("d4a82a"))
	sph(ship, 1.6, Vector3.ZERO, mm, Vector3(1.6, 0.45, 1.2))
	torus(ship, 2.2, 2.6, Vector3(0, -0.05, 0), my, Vector3.ZERO)
	sph(ship, 0.9, Vector3(0, 0.55, 0), mat(Color(0.6, 0.85, 1.0, 0.35), 0.2, 0.05), Vector3(1, 0.8, 1))
	var lights := []
	for i in 10:
		var a := i * TAU / 10.0
		lights.append(sph(ship, 0.12, Vector3(cos(a) * 2.4, -0.1, sin(a) * 2.4), glow(Color("ff3050") if i % 2 == 0 else Color("40e0ff"), 3.0)))
	for side in [-1, 1]:
		cyl(ship, 0.22, 1.2, Vector3(1.4 * side, -0.5, 0.8), md, Vector3(PI / 2, 0, 0))
		sph(ship, 0.14, Vector3(1.4 * side, -0.5, 1.42), glow(Color("ff5030"), 3.0))
	sph(ship, 0.6, Vector3(0, -0.7, 0), glow(Color(0.5, 0.9, 1.0, 0.5), 2.0), Vector3(2.5, 0.3, 2.0))
	var pilot := pivot(ship, Vector3(0, 0.1, 0), "pilot")
	var pp := build_monkey(pilot, "admiral")
	pilot.scale = Vector3.ONE * 1.0
	return {"ship": ship, "lights": lights, "pilot_parts": pp, "pilot": pilot}


# ---------------------------------------------------------------- ПОЗЫ

static func _ap(parts: Dictionary, key: String, rot: Vector3, k: float) -> void:
	if parts.has(key):
		var n: Node3D = parts[key]
		n.rotation = n.rotation.lerp(rot, k) if k < 1.0 else rot


static func _ease_out_back(x: float) -> float:
	var c1 := 1.70158
	var c3 := c1 + 1.0
	return 1.0 + c3 * pow(x - 1.0, 3.0) + c1 * pow(x - 1.0, 2.0)


## Удар с замахом: сначала отвод назад, потом резкий выпад с «перелётом», потом возврат.
static func _strike(p: float) -> float:
	if p < 0.22:
		return -0.35 * (p / 0.22)
	if p < 0.5:
		return lerpf(-0.35, 1.0, _ease_out_back((p - 0.22) / 0.28))
	return lerpf(1.0, 0.0, (p - 0.5) / 0.5)


## Ставит модель в позу. t — время для повторяющихся движений, p — прогресс действия 0..1,
## k — плавность перехода (1 — мгновенно, меньше — мягче).
static func pose(parts: Dictionary, name: String, t: float, p: float = 0.0, ape: bool = false, k: float = 1.0) -> void:
	var arm_base := 0.22 if not ape else 0.15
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
			var b := sin(t * 3.2)
			var sway := sin(t * 1.6)
			body_y = b * 0.025 - 0.04
			hips_rot = Vector3(0, 0.25 + sway * 0.05, sway * 0.03)
			torso = Vector3(0.08 + b * 0.03, -0.2 - sway * 0.05, 0)
			head = Vector3(-0.05, 0.15, 0)
			al = Vector3(-0.7 + b * 0.05, 0, arm_base + 0.1)
			ar = Vector3(-0.9 - b * 0.05, 0, -arm_base - 0.1)
			fl = Vector3(-1.5, 0, 0)
			fr = Vector3(-1.7, 0, 0)
			ll = Vector3(-0.35, 0, 0.1)
			lr = Vector3(0.15, 0, -0.08)
			sl = Vector3(0.45, 0, 0)
			sr = Vector3(0.3, 0, 0)
			if ape:
				hips_rot = Vector3.ZERO
				torso = Vector3(0.35 + b * 0.06, sway * 0.1, 0)
				head = Vector3(-0.3, sway * 0.3, 0)
				al = Vector3(-0.2 + b * 0.15, 0, 0.4)
				ar = Vector3(-0.2 - b * 0.15, 0, -0.4)
				fl = Vector3(-0.5, 0, 0)
				fr = Vector3(-0.5, 0, 0)
				ll = Vector3(-0.3, 0, 0.15)
				lr = Vector3(-0.3, 0, -0.15)
				sl.x = 0.5
				sr.x = 0.5
				body_y = b * 0.04 - 0.05
		"walk", "run":
			var run := name == "run"
			var f := 13.0 if run else 10.0
			var s := sin(t * f)
			var amp := 0.95 if run else 0.7
			body_y = absf(cos(t * f)) * (0.1 if run else 0.06) - (0.08 if run else 0.03)
			hips_rot = Vector3(0, s * 0.18, 0)
			torso = Vector3(0.25 if run else 0.1, -s * 0.28, 0)
			head = Vector3(-0.1 if run else 0.0, s * 0.12, 0)
			ll.x = s * amp
			lr.x = -s * amp
			sl.x = maxf(0.0, -s) * (1.4 if run else 1.0) + 0.1
			sr.x = maxf(0.0, s) * (1.4 if run else 1.0) + 0.1
			al.x = -s * (0.9 if run else 0.6) - 0.3
			ar.x = s * (0.9 if run else 0.6) - 0.3
			fl.x = -1.0 if run else -0.7
			fr.x = -1.0 if run else -0.7
			if ape:
				torso.x = 0.45
				al = Vector3(-s * 0.8 - 0.2, 0, 0.5)
				ar = Vector3(s * 0.8 - 0.2, 0, -0.5)
		"punch", "punch2":
			var e := _strike(p)
			var right: bool = name == "punch"
			var sgn := 1.0 if right else -1.0
			torso.y = -0.55 * e * sgn
			hips_rot.y = -0.2 * e * sgn
			head.y = 0.3 * e * sgn
			var ext := Vector3(lerpf(-0.8, -1.65, maxf(e, 0.0)) + minf(e, 0.0) * -0.8, 0, -0.15 * sgn)
			var efo := Vector3(lerpf(-1.7, -0.05, maxf(e, 0.0)) - minf(e, 0.0) * 0.6, 0, 0)
			var guard := Vector3(-0.8, 0, arm_base * sgn)
			if right:
				ar = ext
				fr = efo
				al = guard
				fl = Vector3(-1.6, 0, 0)
			else:
				al = Vector3(ext.x, 0, -ext.z)
				fl = efo
				ar = Vector3(-0.8, 0, -arm_base)
				fr = Vector3(-1.6, 0, 0)
			ll = Vector3(-0.5 * maxf(e, 0.2), 0, 0.1)
			lr = Vector3(0.35, 0, -0.05)
			sl.x = 0.5
			sr.x = 0.15
			body_y = -0.06
		"kick", "airkick":
			var e: float = maxf(0.0, _strike(p)) if name == "kick" else 1.0
			var chamber: float = clampf(p / 0.22, 0, 1) if name == "kick" else 1.0
			lr = Vector3(lerpf(-1.0 * chamber, -1.65, e), 0, 0)
			sr = Vector3(lerpf(1.6 * chamber, 0.05, e), 0, 0)
			ll = Vector3(0.25 * e, 0, 0.05)
			sl = Vector3(0.7 if name == "airkick" else 0.25, 0, 0)
			torso = Vector3(-0.35 * e, 0.2 * e, 0)
			hips_rot = Vector3(0, 0.3 * e, 0)
			al = Vector3(-0.5, 0, 1.0)
			ar = Vector3(-0.2, 0, -0.9)
			fl = Vector3(-0.6, 0, 0)
			fr = Vector3(-0.4, 0, 0)
		"uppercut":
			var e := maxf(0.0, _strike(p))
			ar = Vector3(lerpf(-0.4, -2.9, e), 0, -0.2)
			fr = Vector3(lerpf(-1.8, -0.2, e), 0, 0)
			al = Vector3(-0.7, 0, arm_base)
			fl = Vector3(-1.5, 0, 0)
			torso = Vector3(-0.25 * e, -0.4 * e, 0)
			ll.x = -0.6 * e
			sl.x = 0.7 * e
			body_y = 0.2 * e - 0.1
		"jump":
			ll.x = -1.1
			lr.x = -0.4
			sl.x = 1.5
			sr.x = 0.9
			al = Vector3(-2.2, 0, 0.5)
			ar = Vector3(-2.0, 0, -0.5)
			fl.x = -0.5
			fr.x = -0.5
			torso.x = 0.15
		"fall":
			ll.x = -0.3
			lr.x = 0.2
			sl.x = 0.6
			sr.x = 0.4
			al = Vector3(-0.6, 0, 1.2)
			ar = Vector3(-0.6, 0, -1.2)
			fl.x = -0.3
			fr.x = -0.3
		"hurt":
			var w := 1.0 - clampf(p * 2.0, 0, 1)
			torso = Vector3(-0.55 * w - 0.1, 0.3 * w, 0)
			head = Vector3(-0.6 * w, -0.3 * w, 0)
			al = Vector3(0.3, 0, 0.9 * w + 0.2)
			ar = Vector3(0.3, 0, -0.9 * w - 0.2)
			fl.x = -0.4
			fr.x = -0.4
			ll.x = 0.25
			lr.x = -0.35
			sr.x = 0.4
		"air":
			body_rot.x = -0.5 - p * 1.2
			torso.x = -0.4
			head.x = -0.4
			al = Vector3(-2.6, 0, 0.8)
			ar = Vector3(-2.8, 0, -0.6)
			ll.x = 0.5
			lr.x = -0.5
			sl.x = 0.8
			sr.x = 0.3
		"down":
			body_rot.x = -PI / 2
			body_y = 0.22
			al = Vector3(-2.9, 0, 0.4)
			ar = Vector3(-3.0, 0, -0.3)
			fl.x = -0.1
			fr.x = -0.3
			ll.x = 0.1
			lr.x = -0.3
			sr.x = 0.5
		"windup":
			var w := sin(t * 30.0) * 0.08
			torso = Vector3(-0.3, 0.3, 0)
			head.x = -0.2
			al = Vector3(-2.6 + w, 0, 0.6)
			ar = Vector3(-2.7 - w, 0, -0.6)
			fl.x = -0.9
			fr.x = -0.9
			ll.x = -0.4
			sl.x = 0.6
			lr.x = 0.3
			body_y = -0.06
		"slam":
			var e := clampf(p * 2.5, 0, 1)
			torso.x = lerpf(-0.3, 0.8, e)
			al = Vector3(lerpf(-2.6, -0.8, e), 0, 0.3)
			ar = Vector3(lerpf(-2.6, -0.8, e), 0, -0.3)
			fl.x = -0.15
			fr.x = -0.15
			ll.x = -0.7
			sl.x = 1.0
			lr.x = 0.35
			body_y = -0.15 * e
		"throw":
			var e := maxf(0.0, _strike(p))
			ar = Vector3(lerpf(-3.0, -1.2, e), 0, -0.2)
			fr = Vector3(lerpf(-1.4, -0.1, e), 0, 0)
			torso = Vector3(lerpf(-0.3, 0.3, e), lerpf(0.4, -0.4, e), 0)
			al = Vector3(-0.8, 0, 0.5)
			ll.x = -0.4
			sl.x = 0.4
			lr.x = 0.3
		"carry":
			al = Vector3(-2.9, 0, 0.25)
			ar = Vector3(-2.9, 0, -0.25)
			fl.x = -0.6
			fr.x = -0.6
			var s := sin(t * 10.0)
			ll.x = s * 0.4
			lr.x = -s * 0.4
		"laugh":
			var w := sin(t * 25.0)
			torso = Vector3(-0.4 + w * 0.12, sin(t * 7.0) * 0.2, 0)
			head = Vector3(-0.55 + w * 0.15, 0, sin(t * 9.0) * 0.2)
			al = Vector3(-0.2, 0, 0.3 + w * 0.2)
			ar = Vector3(-0.2, 0, -0.3 - w * 0.2)
			fl.x = -1.9
			fr.x = -1.9
			ll.x = w * 0.2
			lr.x = -w * 0.2
			body_y = absf(w) * 0.06
		"grabbed", "bubble":
			var w := sin(t * 20.0)
			al = Vector3(-2.8 + w * 0.4, 0, 0.7)
			ar = Vector3(-2.8 - w * 0.4, 0, -0.7)
			ll.x = w * 0.7
			lr.x = -w * 0.7
			sl.x = 0.6
			sr.x = 0.6
		"tickle":
			var w := sin(t * 40.0)
			al = Vector3(-1.4 + w * 0.3, 0, 0.2)
			ar = Vector3(-1.4 - w * 0.3, 0, -0.2)
			fl.x = -0.4 + w * 0.3
			fr.x = -0.4 - w * 0.3
			torso.x = 0.3
			body_y = absf(w) * 0.04
		"staff":
			ar = Vector3(-1.2 - p * 0.5, 0, -0.1)
			fr = Vector3(-0.2, 0, 0)
			al = Vector3(-1.2 - p * 0.5, 0, 0.1)
			fl = Vector3(-0.4, 0, 0)
			torso.x = -0.15
			ll.x = -0.5
			sl.x = 0.6
			lr.x = 0.35
			body_y = -0.08
		"spin":
			body_rot.x = PI / 2
			body_rot.z = t * 30.0
			body_y = 1.0
			al = Vector3(-3.1, 0, 0.1)
			ar = Vector3(-3.1, 0, -0.1)
			fl.x = 0
			fr.x = 0
			ll.x = 0
			lr.x = 0
		"tornado":
			body_rot.y = t * 28.0
			al = Vector3(-1.5, 0, 1.4)
			ar = Vector3(-1.5, 0, -1.4)
			fl.x = 0
			fr.x = 0
			ll.x = -0.2
			lr.x = 0.2
			body_y = 0.3 + sin(t * 10.0) * 0.1
		"blow":
			var w := sin(t * 12.0)
			al = Vector3(-1.6, 0, 0.3)
			ar = Vector3(-1.6, 0, -0.3)
			fl.x = -1.4 + w * 0.1
			fr.x = -1.4 - w * 0.1
			torso = Vector3(0.25 + w * 0.05, 0, 0)
			head.x = 0.2
			ll.x = -0.4
			sl.x = 0.5
			lr.x = 0.3
		"cheer":
			var b := absf(sin(t * 6.0))
			body_y = b * 0.3
			al = Vector3(-2.9, 0, 0.5)
			ar = Vector3(-2.9, 0, -0.5)
			fl.x = -0.4 * b
			fr.x = -0.4 * b
			ll.x = -0.4 * b
			sl.x = 0.8 * b
			head.x = -0.2
		"crouch":
			body_y = -0.28
			ll.x = -1.0
			lr.x = -1.0
			sl.x = 1.6
			sr.x = 1.6
			torso.x = 0.45
			al = Vector3(0.5, 0, 0.6)
			ar = Vector3(0.5, 0, -0.6)
		"ride":
			ll.x = -1.3
			lr.x = -1.3
			sl.x = 1.4
			sr.x = 1.4
			torso.x = 0.5
			al = Vector3(-1.3, 0, 0.2)
			ar = Vector3(-1.3, 0, -0.2)
			fl.x = -0.5
			fr.x = -0.5
			body_y = -0.35
		"pilot":
			ll.x = -1.4
			lr.x = -1.4
			sl.x = 1.4
			sr.x = 1.4
			al = Vector3(-1.0, 0, 0.3)
			ar = Vector3(-1.0, 0, -0.3)
			body_y = -0.3
	_ap(parts, "torso", torso, k)
	_ap(parts, "head", head, k)
	_ap(parts, "arm_l", al, k)
	_ap(parts, "arm_r", ar, k)
	_ap(parts, "fore_l", fl, k)
	_ap(parts, "fore_r", fr, k)
	_ap(parts, "leg_l", ll, k)
	_ap(parts, "leg_r", lr, k)
	_ap(parts, "shin_l", sl, k)
	_ap(parts, "shin_r", sr, k)
	if parts.has("tail"):
		(parts.tail as Node3D).rotation = Vector3(-0.6 + sin(t * 4.0) * 0.25, sin(t * 3.0) * 0.5, 0)
	if parts.has("hips"):
		var hp: Node3D = parts.hips
		hp.position.y = lerpf(hp.position.y, hips_y, k)
		hp.rotation = hp.rotation.lerp(hips_rot, k)
	var body: Node3D = parts.body
	body.position.y = lerpf(body.position.y, body_y, minf(1.0, k * 1.5))
	if name == "spin" or name == "tornado":
		body.rotation = body_rot
	else:
		body.rotation = Vector3(lerp_angle(body.rotation.x, body_rot.x, k), lerp_angle(body.rotation.y, body_rot.y, k), lerp_angle(body.rotation.z, body_rot.z, k))
