class_name Kit
## Строительный набор: материалы из PBR-текстур и сборка сеток из коробок и труб.

static var _tex := {}
static var _mats := {}


static func tex(n: String) -> Texture2D:
	if not _tex.has(n):
		_tex[n] = load("res://assets/tex/%s.png" % n)
	return _tex[n]


## Простой материал с процедурной грязью: цвет, металл, шероховатость.
static func mat(c: Color, rough: float = 0.6, metal: float = 0.0, emit: float = 0.0) -> StandardMaterial3D:
	var key := "%s|%s|%s|%s" % [c.to_html(), rough, metal, emit]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	else:
		m.normal_enabled = true
		m.normal_texture = tex("concrete_n")
		m.normal_scale = 0.25
		m.uv1_triplanar = true
		m.uv1_world_triplanar = false
		m.uv1_scale = Vector3.ONE * 0.5
	_mats[key] = m
	return m


## Текстурный материал (бетон, асфальт…) по мировым координатам модели.
static func tmat(n: String, tint: Color = Color.WHITE, scale: float = 0.3, rough: float = 0.85) -> StandardMaterial3D:
	var key := "t|%s|%s|%s|%s" % [n, tint.to_html(), scale, rough]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex(n + "_a")
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = tex(n + "_n")
	m.roughness = rough
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	_mats[key] = m
	return m


static func glass() -> StandardMaterial3D:
	if not _mats.has("glass"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.02, 0.035, 0.045, 1.0)
		m.roughness = 0.04
		m.metallic_specular = 0.9
		_mats["glass"] = m
	return _mats["glass"]


static func ground_mat(deck: bool = false) -> ShaderMaterial:
	var key := "ground%s" % deck
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/ground.gdshader")
	for n in ["asphalt", "concrete", "grass", "sand", "rock"]:
		m.set_shader_parameter(n + "_a", tex(n + "_a"))
		m.set_shader_parameter(n + "_n", tex(n + "_n"))
	m.set_shader_parameter("dirt_a", tex("dirt_a"))
	m.set_shader_parameter("gravel_a", tex("gravel_a"))
	m.set_shader_parameter("noise_t", tex("noise"))
	var rs := PackedVector4Array()
	var ws := PackedFloat32Array()
	for r in Layout.roads():
		rs.append(Vector4(r[0], r[1], r[2], r[3]))
		ws.append(r[4])
	m.set_shader_parameter("road_n", rs.size())
	while rs.size() < 24:
		rs.append(Vector4(1e5, 1e5, 1e5, 1e5))
		ws.append(0.0)
	m.set_shader_parameter("roads", rs)
	m.set_shader_parameter("road_w", ws)
	var rc := Layout.RAIL.get_center()
	m.set_shader_parameter("rail_rect", Vector4(rc.x, rc.y, Layout.RAIL.size.x * 0.5, Layout.RAIL.size.y * 0.5))
	m.set_shader_parameter("rail_r", Layout.RAIL_R)
	m.set_shader_parameter("runway", _r4(Layout.RUNWAY))
	m.set_shader_parameter("apron", _r4(Layout.APRON))
	m.set_shader_parameter("quay", _r4(Layout.QUAY))
	m.set_shader_parameter("city", Vector4(Layout.XS[0], Layout.ZS[0], Layout.XS[-1], Layout.ZS[-1]))
	m.set_shader_parameter("stunt", Vector4(177.0 + 6, 57.0 + 6, 243.0 - 6, 123.0 - 6))
	m.set_shader_parameter("lot", Vector4(103, -17, 157, 37))
	var gb := PackedFloat32Array()
	for i in 20:
		gb.append(1.0 if Vector2i(i % 4, i / 4) in City.GREEN else 0.0)
	m.set_shader_parameter("green_block", gb)
	m.set_shader_parameter("water_y", Layout.WATER)
	m.set_shader_parameter("deck", deck)
	_mats[key] = m
	return m


static func _r4(r: Rect2) -> Vector4:
	return Vector4(r.position.x, r.position.y, r.end.x, r.end.y)


static func building_mat() -> ShaderMaterial:
	if not _mats.has("bld"):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/building.gdshader")
		m.set_shader_parameter("concrete_a", tex("concrete_a"))
		m.set_shader_parameter("concrete_n", tex("concrete_n"))
		m.set_shader_parameter("noise_t", tex("noise"))
		_mats["bld"] = m
	return _mats["bld"]


static func box(parent: Node3D, size: Vector3, pos: Vector3, m: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func cyl(parent: Node3D, r: float, h: float, pos: Vector3, m: Material, rot: Vector3 = Vector3.ZERO, top: float = -1.0, seg: int = 20) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.bottom_radius = r
	c.top_radius = r if top < 0.0 else top
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	mi.mesh = c
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func sph(parent: Node3D, r: float, pos: Vector3, m: Material, scale: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 24
	s.rings = 12
	mi.mesh = s
	mi.material_override = m
	mi.position = pos
	mi.scale = scale
	parent.add_child(mi)
	return mi


static func col_box(body: Node3D, size: Vector3, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> CollisionShape3D:
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	c.shape = b
	c.position = pos
	c.rotation = rot
	body.add_child(c)
	return c


static func static_box(parent: Node3D, size: Vector3, pos: Vector3, m: Material, rot: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var s := StaticBody3D.new()
	s.position = pos
	s.rotation = rot
	parent.add_child(s)
	if m:
		box(s, size, Vector3.ZERO, m)
	col_box(s, size, Vector3.ZERO)
	return s


## Коробка в SurfaceTool с «оконными» UV: n_w окон по ширине, n_f этажей.
static func st_box(st: SurfaceTool, c: Vector3, s: Vector3, color: Color, seed: float, style: int, floor0: float = 0.0, pitch: float = 3.0, fh: float = 3.2, yaw: float = 0.0) -> void:
	var b := Basis(Vector3.UP, yaw)
	var h := s * 0.5
	st.set_color(color)
	for i in 4:
		var n: Vector3 = [Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT][i]
		var t := Vector3.UP.cross(n)
		var hw: float = h.x if i % 2 == 0 else h.z
		var hd: float = h.z if i % 2 == 0 else h.x
		var cells := maxf(1.0, roundf(hw * 2.0 / pitch))
		var fl := maxf(1.0, roundf(s.y / fh))
		if style >= 20:
			cells = hw * 2.0
			fl = s.y
		var p0 := n * hd - t * hw - Vector3.UP * h.y
		var vs := [p0, p0 + t * hw * 2.0, p0 + t * hw * 2.0 + Vector3.UP * s.y, p0 + Vector3.UP * s.y]
		var uv := [Vector2(i * 37, floor0), Vector2(i * 37 + cells, floor0), Vector2(i * 37 + cells, floor0 + fl), Vector2(i * 37, floor0 + fl)]
		for k in [0, 2, 1, 0, 3, 2]:
			st.set_normal(b * n)
			st.set_uv(uv[k])
			st.set_uv2(Vector2(seed, style))
			st.add_vertex(c + b * vs[k])
	for sy in [1.0, -1.0]:
		var q := [Vector3(-h.x, h.y * sy, -h.z), Vector3(h.x, h.y * sy, -h.z), Vector3(h.x, h.y * sy, h.z), Vector3(-h.x, h.y * sy, h.z)]
		for k in ([0, 1, 2, 0, 2, 3] if sy > 0.0 else [0, 2, 1, 0, 3, 2]):
			st.set_normal(b * Vector3(0, sy, 0))
			st.set_uv(Vector2.ZERO)
			st.set_uv2(Vector2(seed, style))
			st.add_vertex(c + b * q[k])


static func commit(st: SurfaceTool, parent: Node3D, m: Material, shadows: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


## Корпус по сечениям: sections = [[z, ширина, высота, центр_y, квадратность]], для самолётов и кораблей.
static func loft(sections: Array, seg: int = 24, cap: bool = true) -> ArrayMesh:
	var st := begin()
	var rings := []
	for s in sections:
		var ring := PackedVector3Array()
		for i in seg:
			var a := TAU * i / seg
			var ca := cos(a)
			var sa := sin(a)
			var e: float = 2.0 / (s[4] if s.size() > 4 else 2.0)
			ring.append(Vector3(signf(ca) * pow(absf(ca), e) * s[1] * 0.5, s[3] + signf(sa) * pow(absf(sa), e) * s[2] * 0.5, s[0]))
		rings.append(ring)
	st.set_smooth_group(0)
	for r in rings.size() - 1:
		for i in seg:
			var j := (i + 1) % seg
			for v in [rings[r][i], rings[r + 1][j], rings[r][j], rings[r][i], rings[r + 1][i], rings[r + 1][j]]:
				st.add_vertex(v)
	if cap:
		for q in [[0, true], [rings.size() - 1, false]]:
			var ring: PackedVector3Array = rings[q[0]]
			var c := Vector3.ZERO
			for v in ring:
				c += v
			c /= seg
			st.set_smooth_group(1 + int(q[1]))
			for i in seg:
				var j := (i + 1) % seg
				for v in ([c, ring[i], ring[j]] if q[1] else [c, ring[j], ring[i]]):
					st.add_vertex(v)
	st.index()
	st.generate_normals()
	return st.commit()


static func mesh(parent: Node3D, m: Mesh, mt: Material, pos: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mt
	mi.position = pos
	parent.add_child(mi)
	return mi


static func label(parent: Node3D, text: String, pos: Vector3, size: float, c: Color = Color.WHITE, billboard: bool = false) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = load("res://assets/fonts/RussoOne-Regular.ttf")
	l.font_size = 96
	l.pixel_size = size / 96.0
	l.modulate = c
	l.outline_size = 0 if not billboard else 24
	l.outline_modulate = Color(0, 0, 0, 0.85)
	l.position = pos
	if billboard:
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(l)
	return l
