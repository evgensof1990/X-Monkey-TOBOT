class_name Models
## «Игрушечные» 3D-модели, собранные из гладких деталей.
## Все модели смотрят вперёд по оси +Z, ноги стоят на y = 0.
## pose() плавно переводит модель в нужную позу (ходьба, удар, прыжок...).

static var _mat_cache := {}


## Общие «потёртости» металла: шумовая карта нормалей и шероховатости.
## Накладываются трипланарно, поэтому не зависят от формы детали.
static func _scuff_normal() -> Texture2D:
	if _mat_cache.has("tex|n"):
		return _mat_cache["tex|n"]
	var t := NoiseTexture2D.new()
	t.width = 256
	t.height = 256
	t.seamless = true
	t.as_normal_map = true
	t.bump_strength = 3.0
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.045
	n.fractal_octaves = 5
	t.noise = n
	_mat_cache["tex|n"] = t
	return t


static func _scuff_rough() -> Texture2D:
	if _mat_cache.has("tex|r"):
		return _mat_cache["tex|r"]
	var t := NoiseTexture2D.new()
	t.width = 256
	t.height = 256
	t.seamless = true
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.03
	n.fractal_octaves = 4
	t.noise = n
	var g := Gradient.new()
	g.set_color(0, Color(0.55, 0.55, 0.55))
	g.set_color(1, Color(1.0, 1.0, 1.0))
	t.color_ramp = g
	_mat_cache["tex|r"] = t
	return t


static func _add_scuffs(m: StandardMaterial3D, strength: float) -> void:
	m.normal_enabled = true
	m.normal_texture = _scuff_normal()
	m.normal_scale = strength
	m.roughness_texture = _scuff_rough()
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(2.5, 2.5, 2.5)
	m.uv1_world_triplanar = false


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
	m.rim = 0.2
	m.rim_tint = 0.4
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	elif metal >= 0.5 and rough >= 0.2:
		_add_scuffs(m, 0.18)
	_mat_cache[key] = m
	return m


## Блестящая «краска» корпуса робота: лак поверх металла с лёгкими потёртостями.
static func paint(c: Color) -> StandardMaterial3D:
	var key := "paint|" + c.to_html()
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = 0.4
	m.roughness = 0.38
	m.metallic_specular = 0.6
	m.rim_enabled = true
	m.rim = 0.2
	m.rim_tint = 0.4
	m.clearcoat_enabled = true
	m.clearcoat = 0.7
	m.clearcoat_roughness = 0.12
	_add_scuffs(m, 0.08)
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


static var _glb_cache := {}


## Готовая модель из .glb: ставим в parent и запускаем её первое движение по кругу
## (с разной фазой, чтобы стая рыб не махала хвостами в такт). Нет файла — null.
static func glb(parent: Node3D, path: String, anim_speed: float = 1.0, anim: String = "") -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	if not _glb_cache.has(path):
		_glb_cache[path] = load(path)
	var inst: Node3D = (_glb_cache[path] as PackedScene).instantiate()
	parent.add_child(inst)
	var ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap and ap.get_animation_list().size() > 0:
		var n: StringName = ap.get_animation_list()[0]
		if anim != "" and ap.has_animation(anim):
			n = anim
		ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR
		ap.play(n)
		ap.speed_scale = anim_speed
		ap.seek(randf() * ap.current_animation_length, true)
	return inst


static func pivot(parent: Node3D, pos: Vector3, pname: String = "") -> Node3D:
	var n := Node3D.new()
	n.position = pos
	if pname != "":
		n.name = pname
	parent.add_child(n)
	return n


## Угловатая бронепластина (см. Meshes.hull).
static func plate(parent: Node3D, b: Vector2, t: Vector2, h: float, pos: Vector3, m: Material, rot: Vector3 = Vector3.ZERO, shift: Vector2 = Vector2.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = Meshes.hull(b, t, h, shift)
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


## Болт (маленькая шляпка) — для механических деталей.
static func bolt(parent: Node3D, pos: Vector3, normal_rot: Vector3, r: float = 0.022) -> void:
	cyl(parent, r, 0.02, pos, mat(Color("b8bec8"), 0.9, 0.3), normal_rot)


## Гидравлический поршень: толстая гильза и блестящий шток.
static func piston(parent: Node3D, a: Vector3, b: Vector3, r: float = 0.035) -> void:
	var mid := (a + b) * 0.5
	var len := a.distance_to(b)
	var holder := pivot(parent, mid)
	holder.transform = Transform3D(Basis.looking_at(b - a, Vector3.UP if absf((b - a).normalized().y) < 0.95 else Vector3.FORWARD), mid)
	cyl(holder, r * 1.4, len * 0.55, Vector3(0, 0, len * 0.2), mat(Color("2a2d33"), 0.8, 0.35), Vector3(PI / 2, 0, 0))
	cyl(holder, r * 0.7, len * 0.6, Vector3(0, 0, -len * 0.2), mat(Color("e4e8f0"), 0.95, 0.1), Vector3(PI / 2, 0, 0))


## Шланг: цепочка коротких сегментов между двумя точками с провисанием.
static func hose(parent: Node3D, a: Vector3, b: Vector3, sag: Vector3, r: float = 0.03, segs: int = 5) -> void:
	var m := mat(Color("1c1e22"), 0.3, 0.6)
	var prev := a
	for i in range(1, segs + 1):
		var t := float(i) / segs
		var p := a.lerp(b, t) + sag * sin(t * PI)
		var mid := (prev + p) * 0.5
		var h := pivot(parent, mid)
		if prev.distance_to(p) > 0.001:
			h.transform = Transform3D(Basis.looking_at(p - prev, Vector3.UP if absf((p - prev).normalized().y) < 0.95 else Vector3.FORWARD), mid)
		cyl(h, r, prev.distance_to(p) + r, Vector3.ZERO, m, Vector3(PI / 2, 0, 0))
		prev = p


## Колесо: шина с боковиной, диск с пятью спицами, ступица.
static func wheel(parent: Node3D, r: float, w: float, pos: Vector3, rim: Color, tire: Color = Color("17181c")) -> Node3D:
	var p := pivot(parent, pos)
	var spin := pivot(p, Vector3.ZERO, "spin")
	var rz := Vector3(0, 0, PI / 2)
	cyl(spin, r, w, Vector3.ZERO, mat(tire, 0.0, 0.9), rz)
	cyl(spin, r * 0.9, w + 0.012, Vector3.ZERO, mat(tire.lightened(0.08), 0.0, 0.8), rz)
	cyl(spin, r * 0.66, w + 0.02, Vector3.ZERO, mat(rim.darkened(0.45), 0.7, 0.35), rz)
	var mr := mat(rim, 0.85, 0.2)
	for i in 5:
		box(spin, Vector3(w + 0.03, r * 1.22, r * 0.13), Vector3.ZERO, mr, Vector3(i * TAU / 5.0, 0, 0), 0.01)
	torus(spin, r * 0.6, r * 0.68, Vector3.ZERO, mr, rz)
	cyl(spin, r * 0.17, w + 0.05, Vector3.ZERO, mat(Color("cfd4dc"), 0.9, 0.2), rz)
	return p


# ---------------------------------------------------------------- РОБОТЫ

## Как выглядит каждый робот: цвета деталей и «машинные» детали на спине.
const STYLE := {
	"T": {"cw": 1.14, "legs": "p", "fore": "p", "helm": "d", "back": "tractor", "crest": "horns", "front": "tractor"},
	"X": {"cw": 1.05, "legs": "p", "fore": "s", "helm": "p", "back": "doors", "crest": "fin", "front": "suv"},
	"D": {"cw": 0.96, "legs": "p", "fore": "p", "helm": "p", "back": "hatch", "crest": "ears", "front": "hatch"},
	"Y": {"cw": 1.0, "legs": "p", "fore": "p", "helm": "s", "back": "spoiler", "crest": "blades", "front": "sport"},
	"Z": {"cw": 1.12, "legs": "p", "fore": "p", "helm": "d", "back": "doors", "crest": "visor", "front": "van"},
	"Pi": {"cw": 0.98, "legs": "a", "fore": "p", "helm": "p", "back": "scissor", "crest": "fin", "front": "lambo"},
	"W": {"cw": 1.06, "legs": "a", "fore": "s", "helm": "s", "back": "doors", "crest": "blades", "front": "cross"},
	"H": {"cw": 1.1, "legs": "p", "fore": "p", "helm": "a", "back": "rotor", "crest": "fin", "front": "heli"},
}


## Строит робота-героя в «боевом» стиле: угловатая броня, машина на груди,
## колёса на плечах и голенях, детали машины на спине. Возвращает части тела для анимации.
static func build_robot(root: Node3D, d: Dictionary) -> Dictionary:
	if MechRig.SCENES.has(d.get("rig", "")):
		return MechRig.build(root, d)
	var id: String = d.id
	var sty: Dictionary = STYLE.get(id, STYLE["X"])
	var P: Color = d.primary
	var S: Color = d.secondary
	var A: Color = d.get("accent", S)
	var mp := paint(P)
	var ms := paint(S)
	var ma := paint(A)
	var mframe := mat(Color("4a505a"), 0.75, 0.38)
	var mj := mat(Color("23262c"), 0.8, 0.3)
	var mc := mat(Color("dfe3ea"), 0.95, 0.12)
	var mg := mat(Color(d.glass.r * 0.1, d.glass.g * 0.13, d.glass.b * 0.2), 0.7, 0.03)
	var me := glow(d.eye, 4.0)
	var ml := glow(Color("fff6d8"), 3.5)
	var mr := glow(Color("ff3a3a"), 2.5)
	var cw: float = sty.cw
	var pick := func(k: String) -> Material:
		return mp if k == "p" else (ms if k == "s" else (ma if k == "a" else mframe))
	var m_legs: Material = pick.call(sty.legs)
	var m_fore: Material = pick.call(sty.fore)
	var rim: Color = d.get("rim", Color("c9ced6"))

	var body := pivot(root, Vector3.ZERO, "body")
	var parts := {"body": body}

	# --- Таз
	var hips := pivot(body, Vector3(0, 1.0, 0), "hips")
	parts.hips = hips
	plate(hips, Vector2(0.46, 0.34), Vector2(0.66, 0.4), 0.26, Vector3(0, 0.02, 0), mframe)
	plate(hips, Vector2(0.16, 0.06), Vector2(0.34, 0.08), 0.24, Vector3(0, -0.02, 0.2), m_legs, Vector3(-0.15, 0, 0))
	box(hips, Vector3(0.7, 0.06, 0.44), Vector3(0, 0.13, 0), mj, Vector3.ZERO, 0.02)
	box(hips, Vector3(0.12, 0.04, 0.02), Vector3(0, 0.13, 0.225), me)

	# --- Ноги
	for side in [-1, 1]:
		var leg := pivot(hips, Vector3(0.22 * side, -0.06, 0))
		box(leg, Vector3(0.2, 0.42, 0.24), Vector3(0, -0.22, 0), mframe, Vector3.ZERO, 0.03)
		cyl(leg, 0.035, 0.36, Vector3(0.12 * side, -0.22, -0.04), mc)
		plate(leg, Vector2(0.24, 0.05), Vector2(0.28, 0.07), 0.3, Vector3(0.02 * side, -0.16, 0.13), m_legs, Vector3(-0.08, 0, 0))
		sph(leg, 0.13, Vector3(0, -0.45, 0.0), mj)
		var shin := pivot(leg, Vector3(0, -0.46, 0))
		# мощная голень, шире книзу
		plate(shin, Vector2(0.44, 0.46), Vector2(0.32, 0.36), 0.56, Vector3(0, -0.24, 0.01), m_legs)
		plate(shin, Vector2(0.22, 0.1), Vector2(0.3, 0.12), 0.2, Vector3(0, 0.02, 0.17), m_legs, Vector3(0.25, 0, 0))
		for i in 3:
			box(shin, Vector3(0.2, 0.025, 0.02), Vector3(0, -0.2 - i * 0.06, 0.235), mj, Vector3(0.18, 0, 0), 0.005)
		box(shin, Vector3(0.1, 0.05, 0.03), Vector3(0.1 * side, -0.38, 0.24), ml)
		for by in [-0.06, -0.44]:
			for bx in [-0.13, 0.13]:
				bolt(shin, Vector3(bx, by, 0.225), Vector3(PI / 2, 0, 0))
		piston(shin, Vector3(-0.08 * side, 0.02, -0.2), Vector3(-0.1 * side, -0.4, -0.22), 0.03)
		box(shin, Vector3(0.24, 0.3, 0.04), Vector3(0, -0.24, -0.235), mframe, Vector3.ZERO, 0.01)
		if sty.back == "rotor":
			cyl(shin, 0.035, 0.7, Vector3(0.25 * side, -0.32, 0.0), mat(Color("c8ccd4"), 0.6, 0.3), Vector3(PI / 2, 0, 0))
		else:
			wheel(shin, 0.17, 0.11, Vector3(0.23 * side, -0.26, -0.1), rim)
		var foot := pivot(shin, Vector3(0, -0.47, 0.03))
		plate(foot, Vector2(0.42, 0.62), Vector2(0.32, 0.38), 0.16, Vector3(0, -0.01, 0.06), mframe, Vector3.ZERO, Vector2(0, -0.06))
		plate(foot, Vector2(0.36, 0.16), Vector2(0.3, 0.1), 0.1, Vector3(0, 0.03, 0.3), m_legs)
		parts["leg_l" if side < 0 else "leg_r"] = leg
		parts["shin_l" if side < 0 else "shin_r"] = shin

	# --- Корпус
	var torso := pivot(hips, Vector3(0, 0.14, 0), "torso")
	parts.torso = torso
	box(torso, Vector3(0.44, 0.26, 0.3), Vector3(0, 0.1, 0), mframe, Vector3.ZERO, 0.03)
	for i in 3:
		box(torso, Vector3(0.36, 0.035, 0.05), Vector3(0, 0.02 + i * 0.07, 0.15), mj, Vector3.ZERO, 0.01)
	for s in [-1, 1]:
		hose(torso, Vector3(0.18 * s, -0.02, 0.1), Vector3(0.26 * s, 0.3, 0.12), Vector3(0.05 * s, 0, 0.06), 0.028)
		piston(torso, Vector3(0.14 * s, -0.02, -0.12), Vector3(0.2 * s, 0.3, -0.14), 0.03)
	var chest := pivot(torso, Vector3(0, 0.44, 0), "chest")
	parts.chest = chest
	for s in [-1, 1]:
		for i in 3:
			box(chest, Vector3(0.03, 0.035, 0.3), Vector3((0.44 + i * 0.015) * s * cw, -0.12 + i * 0.07, 0.0), mj, Vector3(0, 0, -0.5 * s), 0.008)
		bolt(chest, Vector3(0.42 * s * cw, 0.26, 0.29), Vector3(PI / 2 - 0.2, 0, 0))
		bolt(chest, Vector3(0.3 * s * cw, -0.24, 0.24), Vector3(PI / 2, 0, 0))
	box(chest, Vector3(0.02, 0.5, 0.02), Vector3(0, 0.0, -0.3), mj, Vector3.ZERO, 0.005)
	# грудь-«капот»: шире вверху, как у героя-трансформера
	plate(chest, Vector2(0.72 * cw, 0.46), Vector2(1.08 * cw, 0.6), 0.64, Vector3.ZERO, mp)
	plate(chest, Vector2(0.78 * cw, 0.5), Vector2(0.86 * cw, 0.52), 0.12, Vector3(0, -0.3, 0), mframe)
	_robot_front(chest, String(sty.front), cw, mp, ms, ma, mg, mframe, mj, mc, ml, me)
	_robot_back(chest, String(sty.back), cw, mp, ms, ma, mg, mframe, mj, mc, mr, rim)
	var emb := Label3D.new()
	emb.text = id
	emb.font_size = 40
	emb.pixel_size = 0.0035
	emb.modulate = d.eye
	emb.outline_size = 8
	emb.outline_modulate = Color("101018")
	emb.position = Vector3(0, -0.12, 0.33)
	emb.shaded = false
	chest.add_child(emb)

	# --- Голова
	var head := pivot(torso, Vector3(0, 0.86, 0.02), "head")
	parts.head = head
	cyl(head, 0.08, 0.16, Vector3(0, 0.0, 0), mj)
	var helm_m: Material = pick.call(sty.helm)
	plate(head, Vector2(0.3, 0.32), Vector2(0.36, 0.34), 0.26, Vector3(0, 0.2, -0.01), helm_m)
	plate(head, Vector2(0.38, 0.36), Vector2(0.3, 0.3), 0.08, Vector3(0, 0.37, -0.02), helm_m)
	# лицо: серебряная маска, светящиеся глаза-визор
	plate(head, Vector2(0.16, 0.06), Vector2(0.24, 0.07), 0.14, Vector3(0, 0.12, 0.16), mc)
	box(head, Vector3(0.24, 0.055, 0.04), Vector3(0, 0.235, 0.17), me, Vector3.ZERO, 0.01)
	for i in 3:
		box(head, Vector3(0.012, 0.07, 0.02), Vector3(-0.04 + i * 0.04, 0.1, 0.2), mj)
	plate(head, Vector2(0.08, 0.06), Vector2(0.04, 0.05), 0.08, Vector3(0, 0.3, 0.16), mc)
	box(head, Vector3(0.05, 0.16, 0.12), Vector3(-0.17, 0.16, 0.1), helm_m, Vector3(0, 0.3, 0), 0.01)
	box(head, Vector3(0.05, 0.16, 0.12), Vector3(0.17, 0.16, 0.1), helm_m, Vector3(0, -0.3, 0), 0.01)
	match String(sty.crest):
		"horns":
			for s in [-1, 1]:
				plate(head, Vector2(0.06, 0.08), Vector2(0.02, 0.03), 0.22, Vector3(0.16 * s, 0.46, 0), ms, Vector3(0, 0, -0.35 * s))
			cyl(head, 0.02, 0.18, Vector3(0.1, 0.5, -0.1), mc)
		"fin":
			plate(head, Vector2(0.06, 0.3), Vector2(0.03, 0.14), 0.16, Vector3(0, 0.46, -0.02), pick.call("s" if sty.helm == "p" else "p"), Vector3.ZERO, Vector2(0, 0.06))
			for s in [-1, 1]:
				plate(head, Vector2(0.05, 0.12), Vector2(0.02, 0.06), 0.18, Vector3(0.19 * s, 0.36, 0), mc, Vector3(0, 0, -0.5 * s))
		"ears":
			for s in [-1, 1]:
				cyl(head, 0.07, 0.06, Vector3(0.2 * s, 0.22, 0), me, Vector3(0, 0, PI / 2))
			plate(head, Vector2(0.18, 0.2), Vector2(0.1, 0.1), 0.08, Vector3(0, 0.44, 0.02), ms)
		"blades":
			for s in [-1, 1]:
				plate(head, Vector2(0.05, 0.14), Vector2(0.02, 0.05), 0.3, Vector3(0.2 * s, 0.42, -0.02), pick.call("p" if sty.helm != "p" else "s"), Vector3(0, 0, -0.45 * s))
			plate(head, Vector2(0.12, 0.06), Vector2(0.04, 0.03), 0.14, Vector3(0, 0.36, 0.16), mc, Vector3(0.4, 0, 0))
		"visor":
			box(head, Vector3(0.4, 0.05, 0.4), Vector3(0, 0.42, 0.02), mp, Vector3.ZERO, 0.01)
			plate(head, Vector2(0.1, 0.06), Vector2(0.04, 0.03), 0.16, Vector3(0, 0.5, 0.06), mc)
			for s in [-1, 1]:
				cyl(head, 0.015, 0.22, Vector3(0.16 * s, 0.54, -0.1), mc)

	# --- Руки
	for side in [-1, 1]:
		var arm := pivot(torso, Vector3(0.62 * side * cw, 0.66, 0))
		# наплечник из крыла машины, в нём колесо
		plate(arm, Vector2(0.46, 0.5), Vector2(0.34, 0.42), 0.3, Vector3(0.07 * side, 0.12, 0), mp, Vector3(0, 0, -0.18 * side), Vector2(-0.04 * side, 0))
		plate(arm, Vector2(0.48, 0.04), Vector2(0.38, 0.04), 0.08, Vector3(0.08 * side, 0.0, 0.25), mframe, Vector3(0, 0, -0.18 * side))
		if sty.back != "rotor" and sty.back != "tractor":
			wheel(arm, 0.15, 0.08, Vector3(0.27 * side, 0.06, -0.02), rim)
		box(arm, Vector3(0.18, 0.36, 0.2), Vector3(0, -0.22, 0), mframe, Vector3.ZERO, 0.03)
		cyl(arm, 0.03, 0.3, Vector3(0.1 * side, -0.2, 0.06), mc)
		sph(arm, 0.11, Vector3(0, -0.42, 0), mj)
		var fore := pivot(arm, Vector3(0, -0.43, 0))
		plate(fore, Vector2(0.36, 0.38), Vector2(0.26, 0.28), 0.42, Vector3(0, -0.2, 0), m_fore)
		plate(fore, Vector2(0.04, 0.3), Vector2(0.04, 0.14), 0.36, Vector3(0.18 * side, -0.2, -0.02), mframe, Vector3(0, 0, 0.1 * side))
		box(fore, Vector3(0.2, 0.03, 0.03), Vector3(0, -0.12, 0.19), me, Vector3.ZERO, 0.005)
		piston(fore, Vector3(-0.06 * side, 0.08, -0.16), Vector3(-0.06 * side, -0.32, -0.17), 0.028)
		bolt(fore, Vector3(0.0, -0.06, 0.185), Vector3(PI / 2, 0, 0))
		# кулак: ладонь, четыре пальца из фаланг и большой палец
		box(fore, Vector3(0.24, 0.16, 0.24), Vector3(0, -0.45, -0.01), mj, Vector3.ZERO, 0.03)
		for i in 4:
			var fx := -0.085 + i * 0.057
			box(fore, Vector3(0.05, 0.07, 0.08), Vector3(fx, -0.5, 0.1), mframe, Vector3(0.3, 0, 0), 0.012)
			box(fore, Vector3(0.05, 0.08, 0.06), Vector3(fx, -0.57, 0.06), mframe, Vector3(0.9, 0, 0), 0.012)
			cyl(fore, 0.012, 0.06, Vector3(fx, -0.47, 0.13), mc, Vector3(0, 0, PI / 2))
		box(fore, Vector3(0.06, 0.12, 0.07), Vector3(-0.13 * side, -0.48, 0.08), mframe, Vector3(0.3, 0, 0.4 * side), 0.012)
		box(fore, Vector3(0.27, 0.05, 0.1), Vector3(0, -0.39, 0.11), mc, Vector3.ZERO, 0.015)
		var hand := pivot(fore, Vector3(0, -0.47, 0))
		parts["arm_l" if side < 0 else "arm_r"] = arm
		parts["fore_l" if side < 0 else "fore_r"] = fore
		parts["hand_l" if side < 0 else "hand_r"] = hand
	return parts


## Передок машины на груди робота.
static func _robot_front(chest: Node3D, front: String, cw: float, mp: Material, ms: Material, ma: Material, mg: Material,
		mframe: Material, mj: Material, mc: Material, ml: Material, me: Material) -> void:
	var z := 0.3
	match front:
		"van":
			# широкая полоса стекла и световая линия, как у минивэна
			plate(chest, Vector2(0.92 * cw, 0.06), Vector2(1.0 * cw, 0.05), 0.26, Vector3(0, 0.16, z + 0.02), mg, Vector3(-0.2, 0, 0))
			box(chest, Vector3(0.84 * cw, 0.025, 0.03), Vector3(0, -0.02, z + 0.04), ml, Vector3.ZERO, 0.005)
			box(chest, Vector3(0.56, 0.14, 0.05), Vector3(0, -0.16, z + 0.02), mj, Vector3.ZERO, 0.015)
			for i in 3:
				box(chest, Vector3(0.5, 0.012, 0.02), Vector3(0, -0.2 + i * 0.04, z + 0.05), mc)
		"suv":
			plate(chest, Vector2(0.4, 0.06), Vector2(0.46, 0.05), 0.24, Vector3(-0.22, 0.15, z + 0.02), mg, Vector3(-0.15, 0.12, 0))
			plate(chest, Vector2(0.4, 0.06), Vector2(0.46, 0.05), 0.24, Vector3(0.22, 0.15, z + 0.02), mg, Vector3(-0.15, -0.12, 0))
			plate(chest, Vector2(0.3, 0.05), Vector2(0.62, 0.05), 0.2, Vector3(0, -0.14, z + 0.02), ms)
			for s in [-1, 1]:
				box(chest, Vector3(0.16, 0.05, 0.03), Vector3(0.36 * s, -0.08, z + 0.03), ml, Vector3(0, 0, 0.2 * s))
		"sport":
			plate(chest, Vector2(0.8 * cw, 0.06), Vector2(0.6, 0.05), 0.24, Vector3(0, 0.14, z + 0.02), mg, Vector3(-0.3, 0, 0))
			plate(chest, Vector2(0.3, 0.06), Vector2(0.56, 0.06), 0.22, Vector3(0, -0.14, z + 0.02), mj)
			for s in [-1, 1]:
				plate(chest, Vector2(0.18, 0.03), Vector2(0.12, 0.03), 0.04, Vector3(0.3 * s, -0.02, z + 0.04), ml, Vector3(0, 0, -0.25 * s))
		"hatch":
			plate(chest, Vector2(0.7, 0.06), Vector2(0.6, 0.05), 0.24, Vector3(0, 0.14, z + 0.02), mg, Vector3(-0.25, 0, 0))
			box(chest, Vector3(0.44, 0.1, 0.05), Vector3(0, -0.17, z + 0.02), mj, Vector3.ZERO, 0.03)
			for s in [-1, 1]:
				sph(chest, 0.07, Vector3(0.3 * s, -0.06, z + 0.02), ml, Vector3(1.4, 0.8, 0.5))
		"lambo":
			plate(chest, Vector2(0.84 * cw, 0.05), Vector2(0.4, 0.05), 0.3, Vector3(0, 0.1, z + 0.03), ms, Vector3(-0.25, 0, 0))
			plate(chest, Vector2(0.4, 0.05), Vector2(0.2, 0.04), 0.14, Vector3(0, 0.22, z + 0.0), mg, Vector3(-0.4, 0, 0))
			for s in [-1, 1]:
				plate(chest, Vector2(0.2, 0.03), Vector2(0.08, 0.03), 0.05, Vector3(0.28 * s, -0.05, z + 0.05), ml, Vector3(0, 0, -0.4 * s))
				plate(chest, Vector2(0.14, 0.05), Vector2(0.04, 0.05), 0.14, Vector3(0.34 * s, -0.2, z + 0.03), mj, Vector3(0, 0, 0.5 * s))
		"cross":
			plate(chest, Vector2(0.82 * cw, 0.06), Vector2(0.7, 0.05), 0.2, Vector3(0, 0.18, z + 0.02), ms, Vector3(-0.2, 0, 0))
			box(chest, Vector3(0.86 * cw, 0.025, 0.03), Vector3(0, 0.0, z + 0.04), ml, Vector3.ZERO, 0.005)
			box(chest, Vector3(0.5, 0.12, 0.05), Vector3(0, -0.15, z + 0.02), mj, Vector3.ZERO, 0.02)
			box(chest, Vector3(0.6, 0.03, 0.03), Vector3(0, -0.24, z + 0.04), ma, Vector3.ZERO, 0.005)
		"heli":
			sph(chest, 0.3, Vector3(0, 0.08, z - 0.05), mg, Vector3(1.25, 0.8, 0.55))
			plate(chest, Vector2(0.8, 0.05), Vector2(0.6, 0.05), 0.12, Vector3(0, -0.2, z + 0.02), ms)
			box(chest, Vector3(0.14, 0.05, 0.03), Vector3(0, -0.08, z + 0.1), ml)
		_:
			# трактор: решётка радиатора и фары
			box(chest, Vector3(0.5, 0.36, 0.05), Vector3(0, -0.04, z + 0.02), mj, Vector3.ZERO, 0.02)
			for i in 6:
				box(chest, Vector3(0.44, 0.015, 0.02), Vector3(0, -0.18 + i * 0.055, z + 0.05), mc)
			for s in [-1, 1]:
				box(chest, Vector3(0.14, 0.1, 0.04), Vector3(0.38 * s, 0.12, z + 0.02), ml, Vector3.ZERO, 0.02)
			plate(chest, Vector2(0.9 * cw, 0.3), Vector2(0.9 * cw, 0.2), 0.08, Vector3(0, 0.34, 0.06), ms)


## «Кибл» — детали машины на спине робота.
static func _robot_back(chest: Node3D, back: String, cw: float, mp: Material, ms: Material, ma: Material, mg: Material,
		mframe: Material, mj: Material, mc: Material, mr: Material, rim: Color) -> void:
	match back:
		"doors":
			for s in [-1, 1]:
				var door := pivot(chest, Vector3(0.42 * s * cw, 0.2, -0.32))
				door.rotation = Vector3(0.15, 0.5 * s, 0.3 * s)
				plate(door, Vector2(0.06, 0.62), Vector2(0.06, 0.5), 0.6, Vector3(0.0, 0.1, -0.2), mp)
				plate(door, Vector2(0.065, 0.34), Vector2(0.065, 0.26), 0.24, Vector3(0.0, 0.24, -0.18), mg)
		"tractor":
			for s in [-1, 1]:
				var w := wheel(chest, 0.34, 0.22, Vector3(0.5 * s * cw, 0.3, -0.36), rim)
				w.rotation.y = 0.0
			cyl(chest, 0.05, 0.7, Vector3(0.3, 0.62, -0.2), mj)
			cyl(chest, 0.07, 0.08, Vector3(0.3, 0.98, -0.2), ms)
			box(chest, Vector3(0.7 * cw, 0.34, 0.24), Vector3(0, 0.12, -0.36), mframe, Vector3.ZERO, 0.03)
		"spoiler":
			box(chest, Vector3(1.3 * cw, 0.05, 0.26), Vector3(0, 0.7, -0.4), mj, Vector3(0.12, 0, 0), 0.01)
			for s in [-1, 1]:
				box(chest, Vector3(0.05, 0.36, 0.1), Vector3(0.4 * s, 0.5, -0.38), mj, Vector3.ZERO, 0.01)
				plate(chest, Vector2(0.06, 0.5), Vector2(0.06, 0.36), 0.44, Vector3(0.48 * s * cw, 0.12, -0.36), mp, Vector3(0, 0.4 * s, 0.25 * s))
		"hatch":
			plate(chest, Vector2(0.7 * cw, 0.1), Vector2(0.6 * cw, 0.08), 0.5, Vector3(0, 0.12, -0.34), mp, Vector3(0.2, 0, 0))
			plate(chest, Vector2(0.5 * cw, 0.11), Vector2(0.44 * cw, 0.09), 0.24, Vector3(0, 0.22, -0.35), mg, Vector3(0.2, 0, 0))
			for s in [-1, 1]:
				box(chest, Vector3(0.1, 0.06, 0.04), Vector3(0.3 * s, -0.02, -0.38), mr)
		"scissor":
			# двери-«ножницы» поднимаются вверх
			for s in [-1, 1]:
				var door := pivot(chest, Vector3(0.36 * s * cw, 0.3, -0.26))
				door.rotation = Vector3(-0.35, 0.25 * s, 0.32 * s)
				plate(door, Vector2(0.05, 0.42), Vector2(0.05, 0.18), 0.8, Vector3(0, 0.4, -0.05), ms, Vector3.ZERO, Vector2(0, -0.1))
				plate(door, Vector2(0.055, 0.22), Vector2(0.055, 0.1), 0.34, Vector3(0, 0.36, -0.04), mp)
		"rotor":
			cyl(chest, 0.08, 0.3, Vector3(0, 0.46, -0.32), mj)
			var hub := pivot(chest, Vector3(0, 0.62, -0.32), "rotor")
			cyl(hub, 0.12, 0.08, Vector3.ZERO, mc)
			for i in 4:
				box(hub, Vector3(0.14, 0.025, 1.5), Vector3(0, 0, 0), mat(Color("e6e9ee"), 0.4, 0.4), Vector3(0, i * PI / 2.0 + PI / 4.0, 0), 0.01)
			for s in [-1, 1]:
				plate(chest, Vector2(0.08, 0.3), Vector2(0.08, 0.16), 0.6, Vector3(0.46 * s * cw, 0.0, -0.36), ms, Vector3(0, 0, 0.35 * s))
			cyl(chest, 0.08, 0.7, Vector3(0, -0.2, -0.42), mp, Vector3(0.3, 0, 0), 0.04)
		_:
			box(chest, Vector3(0.6 * cw, 0.4, 0.2), Vector3(0, 0.1, -0.36), mframe, Vector3.ZERO, 0.03)


# ---------------------------------------------------------------- МАШИНЫ

## Машина (или вертолёт), в которую превращается герой. Смотрит вперёд по +Z.
## Машины из готовых 3D-моделей (авторы — в assets/models/CREDITS.md).
## Краска кузова в файле помечена материалом PAINT и перекрашивается в цвет тобота.
const CAR_MODELS := {
	"minivan": "res://assets/models/cars/minivan.glb",
	"mini": "res://assets/models/cars/mini.glb",
	"lambo": "res://assets/models/cars/lambo.glb",
	"sport": "res://assets/models/cars/sport.glb",
	"heli": "res://assets/models/cars/heli.glb",
	"tractor": "res://assets/models/cars/tractor.glb",
	"suv": "res://assets/models/cars/suv.glb",
	"cross": "res://assets/models/cars/cross.glb",
	"moped": "res://assets/models/cars/moped.glb",
	"plane": "res://assets/models/cars/plane.glb",
	"tank": "res://assets/models/cars/tank.glb",
	"train": "res://assets/models/cars/train.glb",
	"griffon": "res://assets/models/cars/griffon.glb",
	"ioniq": "res://assets/models/cars/ioniq.glb",
	"firetruck": "res://assets/models/cars/firetruck.glb",
}


## Машины, у которых модель повёрнута задом наперёд.
const CAR_FLIP := ["plane"]


static func _model_car(root: Node3D, d: Dictionary) -> Dictionary:
	var car := pivot(root, Vector3.ZERO, "car")
	var key := "scene|" + String(d.car)
	if not _mat_cache.has(key):
		_mat_cache[key] = load(CAR_MODELS[String(d.car)])
	var inst: Node3D = (_mat_cache[key] as PackedScene).instantiate()
	car.add_child(inst)
	var rotors: Array = []
	if String(d.car) in ["heli", "griffon"]:
		inst.position.y = 0.45
	elif String(d.car) == "plane":
		inst.position.y = 0.7      # самолёт летит низко над полом
	if String(d.car) in CAR_FLIP:
		inst.rotation.y = PI       # модель смотрела назад — разворачиваем носом вперёд
	var mp := paint(d.primary)
	var m2 := mat(Color("2a2e36"), 0.6, 0.4)
	var mg := mat(Color(d.glass.r * 0.08, d.glass.g * 0.1, d.glass.b * 0.15), 0.75, 0.03)
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for i in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(i)
			if src == null:
				continue
			var nm := src.resource_name.to_lower()
			if src.resource_name.begins_with("PAINT") and not src.resource_name.begins_with("PAINT2"):
				m.set_surface_override_material(i, mp)
			elif ("glass" in nm or "window" in nm) and not "red" in nm and not "light" in nm:
				m.set_surface_override_material(i, mg)
			elif src.resource_name.begins_with("PAINT2"):
				m.set_surface_override_material(i, m2)
			elif src.resource_name == "TINT" and src is BaseMaterial3D:
				# текстура остаётся, светлые части окрашиваются в цвет тобота
				var t := (src as BaseMaterial3D).duplicate() as BaseMaterial3D
				t.albedo_color = (d.primary as Color).lightened(0.35)
				m.set_surface_override_material(i, t)
	var rotor := inst.find_child("rotor", true, false)
	if rotor:
		rotors.append(rotor)
	var muzzles := car_guns(car, inst, d)
	return {"car": car, "wheels": [], "rotors": rotors, "muzzles": muzzles}


## Габариты модели в координатах её родителя (до добавления в дерево сцены).
static func local_aabb(inst: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var tr := m.transform
		var n: Node = m.get_parent()
		while n != null and n != inst:
			if n is Node3D:
				tr = (n as Node3D).transform * tr
			n = n.get_parent()
		var a := inst.transform * tr * m.get_aabb()
		out = a if first else out.merge(a)
		first = false
	return out


static var _roof_cache := {}


## Высота крыши: самая высокая точка модели в середине кузова (антенны, спойлеры
## и лопасти по краям не считаются).
static func roof_y(inst: Node3D, bb: AABB, key: String) -> float:
	if _roof_cache.has(key):
		return _roof_cache[key]
	var best := -INF
	var cz := bb.get_center().z
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var tr := m.transform
		var n: Node = m.get_parent()
		while n != null and n != inst:
			if n is Node3D:
				tr = (n as Node3D).transform * tr
			n = n.get_parent()
		tr = inst.transform * tr
		for si in m.mesh.get_surface_count():
			var arr: Array = m.mesh.surface_get_arrays(si)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var step := maxi(1, vs.size() / 20000)
			for i in range(0, vs.size(), step):
				var v: Vector3 = tr * vs[i]
				if absf(v.x - bb.get_center().x) < bb.size.x * 0.18 and absf(v.z - cz) < bb.size.z * 0.15 and v.y > best:
					best = v.y
	if best == -INF:
		best = bb.end.y
	_roof_cache[key] = best
	return best


## Оружие машины: башенка на крыше, ракетные блоки у вертолётов, пулемёты
## у самолёта, ствол танка. Возвращает точки вылета снарядов (смотрят вперёд, +Z).
static func car_guns(car: Node3D, inst: Node3D, d: Dictionary) -> Array:
	var bb := local_aabb(inst)
	var kind := String(d.car)
	var dark := mat(Color("2a2e36"), 0.75, 0.35)
	var steel := mat(Color("9aa3ad"), 0.9, 0.25)
	var acc := paint(d.get("accent", Color("3a3d44")))
	var top := bb.end.y
	if not kind in ["tank", "heli", "griffon", "plane"]:
		top = roof_y(inst, bb, kind) - (0.22 if kind == "firetruck" else 0.0)
	var front := bb.end.z
	var mz: Array = []
	var g := pivot(car, Vector3.ZERO, "guns")
	match kind:
		"tank":
			# у танка уже есть пушка — только точка вылета у конца ствола
			mz.append(pivot(g, Vector3(0, top * 0.72, front + 0.2), "muzzle"))
		"heli", "griffon":
			for sx in [-1.0, 1.0]:
				var pod := pivot(g, Vector3(sx * (bb.size.z * 0.09 + 0.12), bb.position.y + bb.size.y * 0.3, bb.get_center().z + 0.3), "pod")
				box(pod, Vector3(0.12, 0.05, 0.5), Vector3(-sx * 0.12, 0.0, 0), dark)
				for i in 3:
					var a := i * TAU / 3.0
					cyl(pod, 0.055, 0.7, Vector3(cos(a) * 0.08, sin(a) * 0.08, 0), steel, Vector3(PI / 2, 0, 0))
				cyl(pod, 0.15, 0.06, Vector3(0, 0, 0.35), acc, Vector3(PI / 2, 0, 0))
				mz.append(pivot(pod, Vector3(0, 0, 0.45), "muzzle"))
		"plane":
			for sx in [-1.0, 1.0]:
				var gun := pivot(g, Vector3(sx * bb.size.x * 0.22, bb.position.y + bb.size.y * 0.35, bb.get_center().z + 0.2), "gun")
				cyl(gun, 0.07, 0.55, Vector3.ZERO, dark, Vector3(PI / 2, 0, 0))
				cyl(gun, 0.035, 0.5, Vector3(0, 0, 0.45), steel, Vector3(PI / 2, 0, 0))
				mz.append(pivot(gun, Vector3(0, 0, 0.72), "muzzle"))
		_:
			# башенка на крыше: основание, купол-корпус, два ствола
			var small := kind == "moped"
			var k := 0.6 if small else (1.25 if kind in ["train", "firetruck"] else 1.0)
			var at := Vector3(0, top - 0.02, bb.get_center().z - bb.size.z * (0.05 if kind != "firetruck" else 0.25))
			if small:
				at = Vector3(0, top - 0.05, bb.get_center().z)
			var tur := pivot(g, at, "turret")
			tur.scale = Vector3.ONE * k
			cyl(tur, 0.26, 0.08, Vector3(0, 0.04, 0), dark)
			var dome := sph(tur, 0.22, Vector3(0, 0.16, 0), acc, Vector3(1.0, 0.6, 1.15))
			dome.name = "dome"
			box(tur, Vector3(0.3, 0.1, 0.16), Vector3(0, 0.2, 0.18), dark)
			if kind == "firetruck":
				# водяная пушка: один толстый ствол с насадкой
				cyl(tur, 0.06, 0.75, Vector3(0, 0.22, 0.5), steel, Vector3(PI / 2, 0, 0))
				cyl(tur, 0.09, 0.12, Vector3(0, 0.22, 0.88), acc, Vector3(PI / 2, 0, 0), 0.06)
				mz.append(pivot(tur, Vector3(0, 0.22, 0.95), "muzzle"))
			else:
				for sx in [-1.0, 1.0]:
					cyl(tur, 0.04, 0.6, Vector3(sx * 0.07, 0.2, 0.45), steel, Vector3(PI / 2, 0, 0))
					cyl(tur, 0.055, 0.08, Vector3(sx * 0.07, 0.2, 0.76), dark, Vector3(PI / 2, 0, 0))
				mz.append(pivot(tur, Vector3(0, 0.2, 0.82), "muzzle"))
	return mz


static func build_car(root: Node3D, d: Dictionary) -> Dictionary:
	if CAR_MODELS.has(String(d.car)):
		return _model_car(root, d)
	var car := pivot(root, Vector3.ZERO, "car")
	var P: Color = d.primary
	var S: Color = d.secondary
	var A: Color = d.get("accent", S)
	var mp := paint(P)
	var ms := paint(S)
	var ma := paint(A)
	var mg := mat(Color(d.glass.r * 0.08, d.glass.g * 0.1, d.glass.b * 0.15), 0.75, 0.03)
	var mj := mat(Color("1e2126"), 0.5, 0.45)
	var mc := mat(Color("e4e8f0"), 0.95, 0.12)
	var ml := glow(Color("fff6d8"), 3.5)
	var mr := glow(Color("ff3030"), 2.5)
	var rim: Color = d.get("rim", Color("c9ced6"))
	var wheels: Array = []
	var rotors: Array = []
	var muzzles: Array = []
	match String(d.car):
		"tractor":
			# капот с решёткой, кабина со стёклами, огромные задние колёса
			box(car, Vector3(0.7, 0.22, 2.0), Vector3(0, 0.4, 0.05), mj, Vector3.ZERO, 0.03)
			plate(car, Vector2(0.78, 1.1), Vector2(0.7, 1.0), 0.52, Vector3(0, 0.82, 0.52), mp, Vector3.ZERO, Vector2(0, -0.04))
			box(car, Vector3(0.62, 0.4, 0.05), Vector3(0, 0.78, 1.09), mj, Vector3.ZERO, 0.02)
			for i in 5:
				box(car, Vector3(0.54, 0.02, 0.03), Vector3(0, 0.64 + i * 0.07, 1.12), mc)
			for s in [-1, 1]:
				box(car, Vector3(0.12, 0.1, 0.04), Vector3(0.3 * s, 1.02, 1.08), ml, Vector3.ZERO, 0.02)
			plate(car, Vector2(0.98, 0.9), Vector2(0.92, 0.84), 0.76, Vector3(0, 1.25, -0.42), mg)
			for x in [-0.47, 0.47]:
				for zz in [-0.83, -0.01]:
					box(car, Vector3(0.06, 0.76, 0.06), Vector3(x, 1.25, zz), mp, Vector3.ZERO, 0.01)
			plate(car, Vector2(1.08, 1.0), Vector2(1.0, 0.92), 0.1, Vector3(0, 1.68, -0.42), mp)
			cyl(car, 0.06, 0.8, Vector3(0.24, 1.4, 0.76), mj)
			cyl(car, 0.09, 0.1, Vector3(0.24, 1.84, 0.76), ms)
			for s in [-1, 1]:
				plate(car, Vector2(0.4, 0.9), Vector2(0.4, 0.7), 0.08, Vector3(0.66 * s, 1.0, -0.45), mp)
				wheels.append(wheel(car, 0.62, 0.38, Vector3(0.68 * s, 0.62, -0.45), S, Color("22242a")))
				wheels.append(wheel(car, 0.36, 0.24, Vector3(0.56 * s, 0.36, 0.78), S, Color("22242a")))
			box(car, Vector3(0.16, 0.08, 0.04), Vector3(-0.3, 0.98, -0.88), mr)
			box(car, Vector3(0.16, 0.08, 0.04), Vector3(0.3, 0.98, -0.88), mr)
		"suv":
			# угловатый внедорожник: стёкла по кругу, рейлинги, светлая «маска» спереди
			plate(car, Vector2(1.12, 2.0), Vector2(1.1, 1.92), 0.52, Vector3(0, 0.6, 0), mp)
			plate(car, Vector2(1.04, 1.3), Vector2(0.98, 1.14), 0.46, Vector3(0, 1.09, -0.18), mg, Vector3.ZERO, Vector2(0, -0.04))
			for x in [-0.5, 0.5]:
				box(car, Vector3(0.05, 0.46, 0.08), Vector3(x, 1.09, 0.44), mp, Vector3(-0.1, 0, 0), 0.01)
				box(car, Vector3(0.05, 0.46, 0.08), Vector3(x, 1.09, -0.2), mp, Vector3.ZERO, 0.01)
				box(car, Vector3(0.05, 0.04, 1.0), Vector3(x * 0.8, 1.38, -0.2), mj, Vector3.ZERO, 0.01)
			plate(car, Vector2(1.0, 1.16), Vector2(0.96, 1.08), 0.06, Vector3(0, 1.34, -0.2), mp)
			plate(car, Vector2(0.7, 0.05), Vector2(0.5, 0.05), 0.3, Vector3(0, 0.62, 1.01), ms)
			for s in [-1, 1]:
				plate(car, Vector2(0.22, 0.04), Vector2(0.12, 0.04), 0.07, Vector3(0.38 * s, 0.76, 1.0), ml, Vector3(0, 0, -0.3 * s))
				box(car, Vector3(0.08, 0.06, 0.12), Vector3(0.58 * s, 1.0, 0.4), mp, Vector3.ZERO, 0.02)
			for x in [-0.55, 0.55]:
				for zz in [-0.62, 0.62]:
					box(car, Vector3(0.14, 0.12, 0.66), Vector3(x * 1.02, 0.7, zz), mp, Vector3.ZERO, 0.04)
					wheels.append(wheel(car, 0.3, 0.24, Vector3(x, 0.3, zz), rim))
			box(car, Vector3(0.16, 0.12, 0.04), Vector3(-0.42, 0.74, -1.0), mr)
			box(car, Vector3(0.16, 0.12, 0.04), Vector3(0.42, 0.74, -1.0), mr)
		"mini":
			# маленький городской хэтчбек
			box(car, Vector3(1.0, 0.46, 1.66), Vector3(0, 0.5, 0), mp, Vector3.ZERO, 0.16)
			plate(car, Vector2(0.92, 1.12), Vector2(0.8, 0.78), 0.4, Vector3(0, 0.93, -0.16), mg, Vector3.ZERO, Vector2(0, -0.06))
			plate(car, Vector2(0.82, 0.8), Vector2(0.78, 0.74), 0.05, Vector3(0, 1.15, -0.22), mp)
			plate(car, Vector2(0.9, 0.36), Vector2(0.86, 0.3), 0.1, Vector3(0, 0.76, 0.62), mp, Vector3(0.15, 0, 0))
			box(car, Vector3(0.5, 0.12, 0.05), Vector3(0, 0.38, 0.84), mj, Vector3.ZERO, 0.04)
			box(car, Vector3(0.24, 0.04, 0.04), Vector3(0, 0.56, 0.84), mc, Vector3.ZERO, 0.01)
			for s in [-1, 1]:
				sph(car, 0.09, Vector3(0.3 * s, 0.62, 0.8), ml, Vector3(1.4, 0.8, 0.6))
				box(car, Vector3(0.08, 0.06, 0.1), Vector3(0.48 * s, 0.86, 0.3), mp, Vector3.ZERO, 0.02)
			for x in [-0.47, 0.47]:
				for zz in [-0.52, 0.54]:
					wheels.append(wheel(car, 0.23, 0.18, Vector3(x, 0.23, zz), rim))
			box(car, Vector3(0.14, 0.1, 0.04), Vector3(-0.36, 0.66, -0.83), mr)
			box(car, Vector3(0.14, 0.1, 0.04), Vector3(0.36, 0.66, -0.83), mr)
		"minivan":
			# высокий минивэн: сплошное тёмное остекление и световая полоса спереди
			plate(car, Vector2(1.14, 2.24), Vector2(1.12, 2.14), 0.5, Vector3(0, 0.56, 0), mp)
			plate(car, Vector2(1.1, 2.0), Vector2(1.02, 1.72), 0.58, Vector3(0, 1.1, -0.08), mp, Vector3.ZERO, Vector2(0, -0.08))
			plate(car, Vector2(1.12, 1.94), Vector2(1.04, 1.66), 0.36, Vector3(0, 1.1, -0.08), mg, Vector3.ZERO, Vector2(0, -0.08))
			plate(car, Vector2(1.0, 0.1), Vector2(0.96, 0.08), 0.4, Vector3(0, 1.04, 0.96), mg, Vector3(-0.5, 0, 0))
			box(car, Vector3(1.0, 0.025, 0.03), Vector3(0, 0.78, 1.12), ml, Vector3.ZERO, 0.005)
			box(car, Vector3(0.84, 0.26, 0.04), Vector3(0, 0.52, 1.12), mj, Vector3.ZERO, 0.03)
			for i in 4:
				box(car, Vector3(0.76, 0.012, 0.02), Vector3(0, 0.44 + i * 0.05, 1.14), mc)
			for s in [-1, 1]:
				box(car, Vector3(0.1, 0.22, 0.04), Vector3(0.48 * s, 0.52, 1.12), ml, Vector3.ZERO, 0.01)
				box(car, Vector3(0.08, 0.1, 0.14), Vector3(0.6 * s, 1.0, 0.62), mj, Vector3.ZERO, 0.02)
				box(car, Vector3(0.04, 0.04, 1.2), Vector3(0.36 * s, 1.42, -0.15), mj, Vector3.ZERO, 0.01)
			for x in [-0.56, 0.56]:
				for zz in [-0.72, 0.72]:
					wheels.append(wheel(car, 0.29, 0.2, Vector3(x, 0.29, zz), Color("2c2f36")))
			box(car, Vector3(1.0, 0.04, 0.04), Vector3(0, 0.9, -1.12), mr, Vector3.ZERO, 0.01)
		"lambo":
			# низкий клиновидный суперкар
			plate(car, Vector2(1.16, 2.34), Vector2(1.02, 1.6), 0.34, Vector3(0, 0.4, 0), mp, Vector3.ZERO, Vector2(0, -0.2))
			plate(car, Vector2(0.88, 1.24), Vector2(0.5, 0.42), 0.28, Vector3(0, 0.71, -0.18), mg, Vector3.ZERO, Vector2(0, -0.12))
			plate(car, Vector2(0.92, 0.7), Vector2(0.8, 0.5), 0.12, Vector3(0, 0.62, -0.78), mp)
			for s in [-1, 1]:
				plate(car, Vector2(0.24, 0.03), Vector2(0.1, 0.03), 0.06, Vector3(0.36 * s, 0.5, 1.14), ml, Vector3(0, 0, -0.25 * s))
				plate(car, Vector2(0.06, 0.5), Vector2(0.06, 0.1), 0.24, Vector3(0.58 * s, 0.46, -0.3), mj, Vector3.ZERO, Vector2(0, -0.15))
				plate(car, Vector2(0.2, 0.06), Vector2(0.08, 0.04), 0.16, Vector3(0.34 * s, 0.32, 1.15), mj, Vector3(0, 0, 0.5 * s))
				box(car, Vector3(0.18, 0.04, 0.04), Vector3(0.36 * s, 0.56, -1.12), mr, Vector3.ZERO, 0.01)
				box(car, Vector3(0.06, 0.05, 0.12), Vector3(0.5 * s, 0.74, 0.25), mp, Vector3.ZERO, 0.02)
			for x in [-0.56, 0.56]:
				for zz in [-0.74, 0.72]:
					wheels.append(wheel(car, 0.27, 0.24, Vector3(x, 0.27, zz), rim))
			box(car, Vector3(0.6, 0.08, 0.06), Vector3(0, 0.3, -1.16), mj, Vector3.ZERO, 0.02)
		"sport":
			# спорткар с чёрной «мордой» и большим спойлером
			plate(car, Vector2(1.14, 2.3), Vector2(1.0, 1.9), 0.34, Vector3(0, 0.42, 0), mp, Vector3.ZERO, Vector2(0, -0.08))
			plate(car, Vector2(0.84, 1.1), Vector2(0.6, 0.5), 0.3, Vector3(0, 0.74, -0.2), mg, Vector3.ZERO, Vector2(0, -0.08))
			plate(car, Vector2(0.98, 0.5), Vector2(0.9, 0.34), 0.06, Vector3(0, 0.61, 0.66), mp, Vector3(0.12, 0, 0))
			plate(car, Vector2(0.4, 0.08), Vector2(0.8, 0.1), 0.3, Vector3(0, 0.38, 1.12), mj)
			box(car, Vector3(1.3, 0.05, 0.3), Vector3(0, 0.94, -1.02), mj, Vector3(-0.08, 0, 0), 0.01)
			for s in [-1, 1]:
				box(car, Vector3(0.06, 0.32, 0.12), Vector3(0.42 * s, 0.76, -1.0), mj, Vector3.ZERO, 0.01)
				plate(car, Vector2(0.22, 0.04), Vector2(0.12, 0.04), 0.06, Vector3(0.34 * s, 0.52, 1.13), ml, Vector3(0, 0, -0.2 * s))
				box(car, Vector3(0.08, 0.06, 0.12), Vector3(0.48 * s, 0.76, 0.2), mj, Vector3.ZERO, 0.02)
				box(car, Vector3(0.2, 0.05, 0.04), Vector3(0.38 * s, 0.54, -1.15), mr, Vector3.ZERO, 0.01)
			for x in [-0.56, 0.56]:
				for zz in [-0.72, 0.74]:
					wheels.append(wheel(car, 0.26, 0.22, Vector3(x, 0.26, zz), rim))
		"cross":
			# белый кроссовер с чёрной крышей и тонкой LED-полосой
			plate(car, Vector2(1.12, 2.1), Vector2(1.08, 1.96), 0.5, Vector3(0, 0.6, 0), mp)
			plate(car, Vector2(1.02, 1.3), Vector2(0.9, 1.0), 0.42, Vector3(0, 1.06, -0.18), mg, Vector3.ZERO, Vector2(0, -0.06))
			plate(car, Vector2(0.92, 1.02), Vector2(0.88, 0.96), 0.05, Vector3(0, 1.29, -0.24), mj)
			plate(car, Vector2(1.0, 0.5), Vector2(0.94, 0.36), 0.08, Vector3(0, 0.88, 0.75), mp, Vector3(0.12, 0, 0))
			box(car, Vector3(1.02, 0.025, 0.03), Vector3(0, 0.78, 1.05), ml, Vector3.ZERO, 0.005)
			box(car, Vector3(0.7, 0.18, 0.04), Vector3(0, 0.5, 1.05), mj, Vector3.ZERO, 0.03)
			box(car, Vector3(1.14, 0.05, 1.3), Vector3(0, 0.38, 0), ma, Vector3.ZERO, 0.01)
			for x in [-0.56, 0.56]:
				for zz in [-0.66, 0.66]:
					box(car, Vector3(0.14, 0.14, 0.7), Vector3(x * 1.02, 0.68, zz), mj, Vector3.ZERO, 0.05)
					wheels.append(wheel(car, 0.3, 0.22, Vector3(x, 0.3, zz), rim))
			box(car, Vector3(1.0, 0.04, 0.04), Vector3(0, 0.8, -1.04), mr, Vector3.ZERO, 0.01)
		"heli":
			# вертолёт висит низко над землёй, винты крутятся
			var heli := pivot(car, Vector3(0, 0.55, 0), "heli")
			sph(heli, 0.6, Vector3(0, 0.62, 0.15), mp, Vector3(1.0, 0.95, 1.6))
			sph(heli, 0.42, Vector3(0, 0.62, 0.72), mat(Color("8a9098"), 0.6, 0.3), Vector3(1.1, 0.95, 1.1))
			sph(heli, 0.4, Vector3(0, 0.72, 0.62), mg, Vector3(1.15, 0.8, 1.05))
			box(heli, Vector3(1.22, 0.1, 0.9), Vector3(0, 0.5, 0.0), ms, Vector3.ZERO, 0.03)
			cyl(heli, 0.16, 1.7, Vector3(0, 0.78, -1.2), mp, Vector3(PI / 2 - 0.08, 0, 0), 0.08)
			plate(heli, Vector2(0.06, 0.4), Vector2(0.05, 0.2), 0.6, Vector3(0, 1.12, -2.0), mp, Vector3.ZERO, Vector2(0, -0.12))
			box(heli, Vector3(0.7, 0.04, 0.22), Vector3(0, 0.88, -1.8), ms, Vector3.ZERO, 0.01)
			var tail := pivot(heli, Vector3(0.09, 1.1, -2.0), "tail_rotor")
			for i in 2:
				box(tail, Vector3(0.02, 0.5, 0.06), Vector3.ZERO, mat(Color("e6e9ee"), 0.4, 0.4), Vector3(i * PI / 2.0, 0, 0), 0.005)
			cyl(heli, 0.07, 0.22, Vector3(0, 1.26, 0.1), mj)
			var main := pivot(heli, Vector3(0, 1.38, 0.1), "rotor")
			cyl(main, 0.12, 0.08, Vector3.ZERO, mc)
			for i in 4:
				box(main, Vector3(0.14, 0.025, 2.6), Vector3.ZERO, mat(Color("e6e9ee"), 0.4, 0.4), Vector3(0, i * PI / 2.0, 0), 0.01)
			for s in [-1, 1]:
				cyl(heli, 0.04, 1.6, Vector3(0.5 * s, -0.12, 0.1), mat(Color("d0d4dc"), 0.6, 0.3), Vector3(PI / 2, 0, 0))
				for zz in [-0.3, 0.5]:
					box(heli, Vector3(0.04, 0.4, 0.04), Vector3(0.42 * s, 0.1, zz), mat(Color("d0d4dc"), 0.6, 0.3), Vector3(0, 0, 0.3 * s), 0.01)
				box(heli, Vector3(0.04, 0.12, 1.0), Vector3(0.61 * s, 0.6, 0.1), ms, Vector3.ZERO, 0.01)
			box(heli, Vector3(0.12, 0.06, 0.04), Vector3(0, 0.5, 1.08), ml)
			rotors = [main, tail]
		"firetruck":
			# запасная своя пожарная машина (если нет файла модели): кабина, закрытый кузов с отсеками-шторками, лестница на крыше
			var red := paint(Color("d81e24"))
			var white := paint(Color("f2f2ee"))
			var yel := glow(Color("ffd21a"), 0.6)
			var chrome := mat(Color("d6dbe2"), 0.95, 0.15)
			var dark := mat(Color("26292f"), 0.5, 0.5)
			# рама и бамперы
			box(car, Vector3(1.0, 0.2, 3.1), Vector3(0, 0.36, -0.05), dark, Vector3.ZERO, 0.03)
			box(car, Vector3(1.24, 0.16, 0.14), Vector3(0, 0.38, 1.6), chrome, Vector3.ZERO, 0.04)
			box(car, Vector3(1.2, 0.14, 0.1), Vector3(0, 0.38, -1.62), dark, Vector3.ZERO, 0.03)
			# кабина
			box(car, Vector3(1.24, 1.0, 0.78), Vector3(0, 0.98, 1.17), red, Vector3.ZERO, 0.1)
			plate(car, Vector2(1.16, 0.08), Vector2(1.0, 0.06), 0.02, Vector3(0, 1.49, 1.17), red)
			box(car, Vector3(1.08, 0.42, 0.04), Vector3(0, 1.17, 1.56), mg, Vector3(-0.12, 0, 0), 0.03)
			for sx in [-1.0, 1.0]:
				box(car, Vector3(0.04, 0.36, 0.52), Vector3(0.62 * sx, 1.18, 1.17), mg, Vector3.ZERO, 0.02)
				box(car, Vector3(0.03, 0.02, 0.6), Vector3(0.625 * sx, 0.93, 1.17), dark)        # линия двери
				box(car, Vector3(0.05, 0.03, 0.1), Vector3(0.635 * sx, 0.86, 1.0), chrome)        # ручка
				box(car, Vector3(0.08, 0.2, 0.06), Vector3(0.67 * sx, 1.2, 1.5), dark, Vector3.ZERO, 0.01)   # зеркало
				box(car, Vector3(0.2, 0.1, 0.04), Vector3(0.42 * sx, 0.66, 1.58), ml, Vector3.ZERO, 0.02)  # фары
			box(car, Vector3(0.6, 0.22, 0.04), Vector3(0, 0.68, 1.58), chrome, Vector3.ZERO, 0.02)     # решётка
			for i in 4:
				box(car, Vector3(0.56, 0.02, 0.05), Vector3(0, 0.6 + i * 0.055, 1.6), dark)
			box(car, Vector3(1.26, 0.07, 0.8), Vector3(0, 0.74, 1.17), white)                         # белая полоса
			# мигалка на кабине
			box(car, Vector3(0.9, 0.08, 0.2), Vector3(0, 1.53, 1.2), dark, Vector3.ZERO, 0.03)
			for i in 4:
				box(car, Vector3(0.2, 0.1, 0.16), Vector3(-0.33 + i * 0.22, 1.6, 1.2), glow(Color("ff2a2a") if i % 2 == 0 else Color("2a7aff"), 3.0), Vector3.ZERO, 0.03)
			# кузов с закрытыми отсеками
			box(car, Vector3(1.22, 1.1, 2.12), Vector3(0, 1.0, -0.56), red, Vector3.ZERO, 0.06)
			box(car, Vector3(1.24, 0.08, 2.14), Vector3(0, 0.5, -0.56), white)
			box(car, Vector3(1.245, 0.05, 2.15), Vector3(0, 0.6, -0.56), yel)
			for sx in [-1.0, 1.0]:
				for j in 3:
					var zc := -1.25 + j * 0.69
					box(car, Vector3(0.02, 0.78, 0.6), Vector3(0.615 * sx, 1.08, zc), mat(Color("c01a20"), 0.3, 0.4), Vector3.ZERO, 0.02)
					for k in 7:
						box(car, Vector3(0.025, 0.012, 0.58), Vector3(0.622 * sx, 0.76 + k * 0.1, zc), dark)
					box(car, Vector3(0.04, 0.04, 0.18), Vector3(0.635 * sx, 0.72, zc), chrome, Vector3.ZERO, 0.01)
			# крыша кузова: лестница и катушка рукава
			box(car, Vector3(1.1, 0.06, 2.0), Vector3(0, 1.58, -0.56), dark, Vector3.ZERO, 0.02)
			for sx in [-1.0, 1.0]:
				box(car, Vector3(0.06, 0.08, 2.3), Vector3(0.3 * sx, 1.68, -0.5), chrome, Vector3.ZERO, 0.02)
			for i in 10:
				box(car, Vector3(0.6, 0.04, 0.04), Vector3(0, 1.68, -1.55 + i * 0.23), chrome)
			cyl(car, 0.18, 0.5, Vector3(-0.32, 1.1, -1.66), white, Vector3(0, 0, PI / 2))
			# задние фонари и ступени
			for sx in [-1.0, 1.0]:
				box(car, Vector3(0.14, 0.24, 0.04), Vector3(0.5 * sx, 0.72, -1.63), glow(Color("ff2020"), 2.0), Vector3.ZERO, 0.02)
			for i in 3:
				box(car, Vector3(0.36, 0.03, 0.12), Vector3(0.3, 0.55 + i * 0.25, -1.66), chrome)
			# колёса: одна передняя ось, две задние
			for sx in [-1.0, 1.0]:
				for zz in [1.12, -0.55, -1.15]:
					wheels.append(wheel(car, 0.32, 0.24, Vector3(0.56 * sx, 0.32, zz), Color("d6dbe2")))
			# водяная пушка над кабиной
			var wc := pivot(car, Vector3(0, 1.62, 0.55), "turret")
			cyl(wc, 0.16, 0.08, Vector3(0, 0.04, 0), dark)
			sph(wc, 0.13, Vector3(0, 0.14, 0), chrome)
			cyl(wc, 0.05, 0.6, Vector3(0, 0.18, 0.32), chrome, Vector3(PI / 2 - 0.15, 0, 0))
			cyl(wc, 0.08, 0.1, Vector3(0, 0.22, 0.62), red, Vector3(PI / 2 - 0.15, 0, 0), 0.05)
			muzzles.append(pivot(wc, Vector3(0, 0.24, 0.7), "muzzle"))
		_:
			box(car, Vector3(1.06, 0.52, 1.92), Vector3(0, 0.56, 0), mp, Vector3.ZERO, 0.08)
			plate(car, Vector2(0.98, 1.16), Vector2(0.9, 0.9), 0.46, Vector3(0, 1.05, -0.2), mg)
			for x in [-0.54, 0.54]:
				for zz in [-0.62, 0.62]:
					wheels.append(wheel(car, 0.28, 0.2, Vector3(x, 0.28, zz), rim))
	return {"car": car, "wheels": wheels, "rotors": rotors, "muzzles": muzzles}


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
static func build_giant(root: Node3D, a: Dictionary, b: Dictionary, c: Dictionary = {}) -> Dictionary:
	var da := a.duplicate()
	da.id = "★"
	da.erase("rig")  # большой тобот всегда собирается из деталей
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
	if not c.is_empty():
		# третий герой: шлем-гребень, наплечные пушки и реактивный ранец его цвета
		var mc := paint(c.primary)
		var ms := paint(c.secondary)
		box(chest, Vector3(0.7, 0.5, 0.3), Vector3(0, 0.25, -0.42), mc, Vector3.ZERO, 0.06)
		for side in [-1, 1]:
			cyl(chest, 0.1, 0.36, Vector3(0.22 * side, 0.0, -0.55), ms, Vector3.ZERO, 0.14)
			sph(chest, 0.08, Vector3(0.22 * side, -0.2, -0.55), glow(Color("ffb040"), 3.0))
			var arm2: Node3D = parts["arm_l" if side < 0 else "arm_r"]
			cyl(arm2, 0.07, 0.5, Vector3(0.12 * side, 0.42, -0.08), mc, Vector3(PI / 2, 0, 0))
		for side in [-1, 1]:
			box(chest, Vector3(0.16, 0.42, 0.08), Vector3(0.36 * side, 0.02, 0.32), mc, Vector3(0, 0, 0.15 * side), 0.03)
			var thigh: Node3D = parts.get("leg_l" if side < 0 else "leg_r", null)
			if thigh:
				box(thigh, Vector3(0.36, 0.26, 0.42), Vector3(0, -0.15, 0.04), mc, Vector3.ZERO, 0.04)
		var head: Node3D = parts.get("head", chest)
		box(head, Vector3(0.08, 0.22, 0.42), Vector3(0, 0.36, -0.02), mc, Vector3.ZERO, 0.03)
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


## Материал с текстурами из assets/textures (их делает tools/make_textures.py).
## Текстура ложится «трипланарно» — по всем сторонам без развёртки.
static func tex_mat(name: String, tint: Color = Color.WHITE, metal: float = 0.0, rough: float = 0.75, tex_scale: float = 1.0) -> StandardMaterial3D:
	var key := "tex|%s|%s|%s|%s|%s" % [name, tint.to_html(), metal, rough, tex_scale]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/textures/%s_albedo.png" % name)
	m.albedo_color = tint
	var nrm := "res://assets/textures/%s_normal.png" % name
	if ResourceLoader.exists(nrm):
		m.normal_enabled = true
		m.normal_texture = load(nrm)
		m.normal_scale = 1.2
	var orm := "res://assets/textures/%s_orm.png" % name
	if ResourceLoader.exists(orm):
		m.roughness_texture = load(orm)
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.metallic_texture = load(orm)
		m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	m.metallic = metal
	m.roughness = rough
	m.uv1_triplanar = true
	m.uv1_world_triplanar = false
	m.uv1_scale = Vector3.ONE * tex_scale
	_mat_cache[key] = m
	return m


## Бомба: старое чугунное ядро с латунной горловиной и тлеющим фитилём.
static func build_bomb(root: Node3D) -> Dictionary:
	var b := pivot(root, Vector3.ZERO, "bomb")
	var iron := tex_mat("iron", Color(1, 1, 1), 1.0, 1.0, 2.0)
	var brass := mat(Color("b08a3a"), 0.9, 0.32)
	var rope := mat(Color("a8875a"), 0.0, 0.95)
	sph(b, 0.27, Vector3(0, 0.27, 0), iron)
	# пояс с заклёпками
	torus(b, 0.262, 0.29, Vector3(0, 0.27, 0), tex_mat("metal", Color(0.8, 0.8, 0.85), 0.8, 0.45, 3.0))
	for i in 8:
		var a := i * TAU / 8.0
		sph(b, 0.022, Vector3(cos(a) * 0.29, 0.27, sin(a) * 0.29), brass)
	# горловина
	cyl(b, 0.085, 0.09, Vector3(0, 0.55, 0), brass)
	torus(b, 0.06, 0.1, Vector3(0, 0.6, 0), brass)
	# фитиль из трёх изогнутых кусочков верёвки
	var p := Vector3(0, 0.6, 0)
	var dirs := [Vector3(0.02, 0.07, 0), Vector3(0.04, 0.06, 0), Vector3(0.06, 0.03, 0)]
	for d in dirs:
		var seg := cyl(b, 0.018, d.length(), p + d * 0.5, rope)
		seg.look_at_from_position(seg.position, seg.position + d, Vector3.FORWARD if absf(d.normalized().y) > 0.99 else Vector3.UP)
		seg.rotate_object_local(Vector3.RIGHT, PI / 2)
		p += d
	var spark := pivot(b, p, "spark")
	sph(spark, 0.045, Vector3.ZERO, glow(Color("fff2a0"), 6.0))
	sph(spark, 0.09, Vector3.ZERO, glow(Color(1.0, 0.55, 0.15, 0.45), 3.0))
	var li := OmniLight3D.new()
	li.light_color = Color("ffa040")
	li.light_energy = 1.2
	li.omni_range = 1.6
	li.shadow_enabled = false
	spark.add_child(li)
	return {"bomb": b, "spark": spark}


## Аптечка: белый пластиковый чемоданчик с красным крестом и ручкой.
static func build_medkit(root: Node3D) -> Node3D:
	var k := pivot(root, Vector3(0, 0.4, 0), "medkit")
	var plastic := mat(Color("f2f4f6"), 0.0, 0.32)
	plastic.clearcoat_enabled = true
	plastic.clearcoat = 0.6
	var red := mat(Color("e0242c"), 0.0, 0.4, 0.4)
	var dark := mat(Color("2a2d33"), 0.3, 0.5)
	var steel := mat(Color("c8ccd4"), 0.9, 0.25)
	box(k, Vector3(0.62, 0.44, 0.24), Vector3.ZERO, plastic, Vector3.ZERO, 0.06)
	box(k, Vector3(0.64, 0.035, 0.26), Vector3(0, 0.0, 0), dark, Vector3.ZERO, 0.015)   # шов крышки
	for side in [-1, 1]:
		box(k, Vector3(0.24, 0.07, 0.03), Vector3(0, 0, 0.125 * side), red, Vector3.ZERO, 0.01)
		box(k, Vector3(0.07, 0.24, 0.03), Vector3(0, 0, 0.125 * side), red, Vector3.ZERO, 0.01)
		box(k, Vector3(0.05, 0.08, 0.04), Vector3(0.22 * side, 0.02, 0.125), steel, Vector3.ZERO, 0.01)  # защёлки
	# ручка
	for side in [-1, 1]:
		box(k, Vector3(0.03, 0.08, 0.05), Vector3(0.11 * side, 0.26, 0), dark, Vector3.ZERO, 0.01)
	box(k, Vector3(0.26, 0.035, 0.06), Vector3(0, 0.3, 0), dark, Vector3.ZERO, 0.015)
	# мягкое зелёное свечение вокруг — видно, что это можно подобрать
	var aura := sph(k, 0.5, Vector3.ZERO, glow(Color(0.35, 1.0, 0.5, 0.12), 1.5))
	aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return k


## Деревянный ящик: доски, рама из брусьев, раскосы, железные уголки и надпись.
static func build_crate(root: Node3D) -> void:
	var c := pivot(root, Vector3(0, 0.5, 0), "crate")
	var planks := tex_mat("wood", Color(1.0, 0.95, 0.88), 0.0, 0.85, 1.0)
	var beams := tex_mat("wood", Color(0.72, 0.6, 0.48), 0.0, 0.8, 1.6)
	var metal := tex_mat("metal", Color(0.9, 0.9, 0.95), 0.85, 0.45, 2.0)
	var bolt := mat(Color("8a8e98"), 0.9, 0.3)
	box(c, Vector3(0.94, 0.94, 0.94), Vector3.ZERO, planks)
	var e := 0.5 - 0.055
	for a in [-1, 1]:
		for b in [-1, 1]:
			box(c, Vector3(1.0, 0.11, 0.11), Vector3(0, a * e, b * e), beams)
			box(c, Vector3(0.11, 1.0, 0.11), Vector3(a * e, 0, b * e), beams)
			box(c, Vector3(0.11, 0.11, 1.0), Vector3(a * e, b * e, 0), beams)
	# раскосы на четырёх боковых гранях
	for i in 4:
		var ang := i * PI / 2
		var n := Vector3(sin(ang), 0, cos(ang))
		var br := box(c, Vector3(0.1, 1.08, 0.06), n * 0.48, beams)
		br.rotation = Vector3(0, ang, PI / 4 * (1 if i % 2 == 0 else -1))
	# железные уголки с болтами
	for x in [-1, 1]:
		for y in [-1, 1]:
			for z in [-1, 1]:
				var p := Vector3(x, y, z) * 0.47
				box(c, Vector3(0.16, 0.16, 0.16), p, metal, Vector3.ZERO, 0.02)
				sph(c, 0.022, p + Vector3(x, 0, 0) * 0.085, bolt)
				sph(c, 0.022, p + Vector3(0, 0, z) * 0.085, bolt)
	# трафаретная надпись спереди и сзади
	for side in [-1, 1]:
		var l := Label3D.new()
		l.text = "ОПАСНО!"
		l.font = load("res://assets/fonts/exo2_title.tres")
		l.font_size = 44
		l.pixel_size = 0.004
		l.modulate = Color(0.12, 0.08, 0.05, 0.75)
		l.outline_size = 0
		l.double_sided = false
		l.position = Vector3(0, -0.02, 0.476 * side)
		l.rotation.y = 0.0 if side > 0 else PI
		c.add_child(l)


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
		"ember", "lava", "magma", "magmaboss":
			face = Color("4a2e26")
			armor = Color("1c1518")
			eye = Color("ffd040") if kind != "magmaboss" else Color("fff0a0")
	var mf: Material = mat(fur, 0.0, 0.85)
	var mf2: Material = mat(fur2, 0.0, 0.9)
	var mfa: Material = mat(face, 0.0, 0.7)
	var ma := mat(armor, 0.75, 0.3)
	var fire := kind in ["ember", "lava", "magma", "magmaboss"]
	var flames: Array = []
	if fire:
		# шкура из остывшей лавы с раскалёнными трещинами
		var heat: float = {"ember": 2.0, "lava": 3.0, "magma": 4.0, "magmaboss": 5.5}[kind]
		mf = magma_mat(heat, 6.0, Color("ff6a10") if kind != "ember" else Color("ffa030"))
		mf2 = magma_mat(heat * 0.8, 8.0, Color("ff4a08"))
		ma = mat(armor, 0.35, 0.15)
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
		"lava":
			# за спиной — котёл с кипящей лавой, из него она черпает огненные шары
			cyl(torso, 0.22, 0.3, Vector3(0, 0.4, -0.34), ma)
			sph(torso, 0.2, Vector3(0, 0.56, -0.34), glow(Color("ff7a1a"), 4.0), Vector3(1, 0.4, 1))
		"magma", "magmaboss":
			# раскалённое ядро в груди и обсидиановые наплечники с шипами
			sph(torso, 0.1, Vector3(0, 0.34, 0.29), glow(Color("ffc040"), 3.0))
			torus(torso, 0.1, 0.15, Vector3(0, 0.34, 0.28), ma, Vector3(PI / 2, 0, 0))
			for side in [-1, 1]:
				box(torso, Vector3(0.36, 0.16, 0.5), Vector3(0.36 * side, 0.64, 0), ma, Vector3(0, 0, -0.35 * side), 0.04)
				for k in 2:
					cyl(torso, 0.07, 0.3, Vector3((0.3 + k * 0.14) * side, 0.82, -0.05 + k * 0.08), ma, Vector3(0, 0, -0.5 * side), 0.0)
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
		"ember":
			# огненный хохолок
			for i in 3:
				flames.append(flame(head, Vector3(0, 0.3 + i * 0.03, 0.06 - i * 0.1), 0.08 - i * 0.012, 0.32 - i * 0.05, Vector3(-0.35 - i * 0.25, 0, 0)))
		"lava":
			box(head, Vector3(0.46, 0.12, 0.42), Vector3(0, 0.3, 0), ma, Vector3.ZERO, 0.04)
			for side in [-1, 1]:
				cyl(head, 0.06, 0.26, Vector3(0.2 * side, 0.42, 0), ma, Vector3(0, 0, -0.5 * side), 0.0)
		"magma":
			box(head, Vector3(0.5, 0.14, 0.5), Vector3(0, 0.32, 0), ma, Vector3.ZERO, 0.04)
			box(head, Vector3(0.08, 0.12, 0.34), Vector3(0, 0.44, 0), glow(Color("ff6a10"), 4.0))
		"magmaboss":
			# корона из пламени и огненная грива
			for i in 7:
				var a := -PI * 0.85 + i * PI * 1.7 / 6.0
				var h := 0.22 + 0.1 * (1.0 - absf(i - 3.0) / 3.0)
				flames.append(flame(head, Vector3(sin(a) * 0.22, 0.32, cos(a) * 0.22 - 0.02), 0.07, h + 0.12, Vector3(cos(a) * 0.25, 0, -sin(a) * 0.25)))
			for i in 9:
				var a2 := PI * 0.3 + i * PI * 1.4 / 8.0
				flames.append(flame(head, Vector3(sin(a2) * 0.26, 0.05 + sin(i * 1.7) * 0.06, cos(a2) * 0.26 - 0.06), 0.08, 0.3, Vector3(cos(a2) * 1.1, 0, -sin(a2) * 1.1)))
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
		if kind in ["big", "boss", "admiral", "magma", "magmaboss"]:
			box(fore, Vector3(0.28, 0.2, 0.28), Vector3(0, -0.2, 0), ma)
		if kind in ["magma", "magmaboss"]:
			sph(fore, 0.16, Vector3(0, -0.38, 0.02), magma_mat(9.0, 9.0, Color("ff7a1a")))
		var hand := pivot(fore, Vector3(0, -0.4, 0))
		parts["arm_l" if side < 0 else "arm_r"] = arm
		parts["fore_l" if side < 0 else "fore_r"] = fore
		parts["hand_l" if side < 0 else "hand_r"] = hand
	if flames.size() > 0:
		parts.flames = flames
	return parts


## Материал «остывшая лава»: тёмный камень и светящиеся трещины (шейдер magma_skin).
## Язык пламени: внешний оранжевый конус и внутренний жёлтый. Пивот — у основания,
## так что его можно «дёргать» по высоте (scale.y), и пламя будет дрожать.
static func flame(parent: Node3D, pos: Vector3, r: float, h: float, rot: Vector3 = Vector3.ZERO) -> Node3D:
	var pv := pivot(parent, pos)
	pv.rotation = rot
	var outer := cyl(pv, r, h, Vector3(0, h * 0.5, 0), glow(Color("ff5a10"), 3.5), Vector3.ZERO, 0.0)
	outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var inner := cyl(pv, r * 0.55, h * 0.7, Vector3(0, h * 0.35, 0), glow(Color("ffd040"), 4.5), Vector3.ZERO, 0.0)
	inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return pv


static func magma_mat(energy: float, crack_scale: float, hot: Color) -> ShaderMaterial:
	var key := "magma|%s|%s|%s" % [energy, crack_scale, hot.to_html()]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/magma_skin.gdshader")
	m.set_shader_parameter("energy", energy)
	m.set_shader_parameter("crack_scale", crack_scale)
	m.set_shader_parameter("hot", hot)
	_mat_cache[key] = m
	return m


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
	# --- детали: поршни на ногах, бронепластины с заклёпками, фары, антенны,
	# камеры по бокам, выхлопные трубы (их анимирует WalkerMech)
	var steel := mat(Color("a0a4ac"), 0.9, 0.25)
	for side in [-1, 1]:
		var leg: Node3D = parts["leg_l" if side < 0 else "leg_r"]
		cyl(leg, 0.06, 0.6, Vector3(0.18 * side, -0.35, -0.1), steel, Vector3(-0.3, 0, 0))
		cyl(leg, 0.09, 0.25, Vector3(0.18 * side, -0.15, -0.05), md, Vector3(-0.3, 0, 0))
		var shin: Node3D = parts["shin_l" if side < 0 else "shin_r"]
		for k in 3:
			box(shin, Vector3(0.1, 0.06, 0.16), Vector3(-0.15 + k * 0.15, -0.7, 0.36), md)
		sph(shin, 0.04, Vector3(0.14 * side, -0.25, 0.06), steel)
	for sx in [-1, 1]:
		for sy in [0, 1]:
			sph(torso, 0.035, Vector3(0.6 * sx, 0.2 + sy * 0.45, 0.56), steel)
		box(torso, Vector3(0.05, 0.55, 0.9), Vector3(0.66 * sx, 0.4, 0), mat(Color("5a6050"), 0.7, 0.35))
		# фары
		sph(torso, 0.08, Vector3(0.42 * sx, 0.55, 0.56), glow(Color("fff2c0"), 3.0))
	var lights: Array = []
	var ants: Array = []
	for sx in [-1, 1]:
		var ant := pivot(torso, Vector3(0.45 * sx, 0.8, -0.4))
		cyl(ant, 0.02, 0.9, Vector3(0, 0.45, 0), steel)
		lights.append(sph(ant, 0.05, Vector3(0, 0.92, 0), glow(Color("ff3a3a") if sx < 0 else Color("4aff6a"), 3.0)))
		ants.append(ant)
		# выхлоп сзади
		cyl(torso, 0.08, 0.5, Vector3(0.35 * sx, 0.85, -0.5), md)
	var cams: Array = []
	for sx in [-1, 1]:
		var cam := pivot(torso, Vector3(0.7 * sx, 0.75, 0.2))
		box(cam, Vector3(0.14, 0.14, 0.24), Vector3.ZERO, mm)
		sph(cam, 0.045, Vector3(0, 0, 0.13), glow(Color("ff5030"), 3.0))
		cams.append(cam)
	parts.walker_lights = lights
	parts.walker_ants = ants
	parts.walker_cams = cams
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
	if parts.has("mech"):
		(parts.mech as MechRig).pose(name, t, p, k)
		return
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
		"carry", "carry_walk":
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
