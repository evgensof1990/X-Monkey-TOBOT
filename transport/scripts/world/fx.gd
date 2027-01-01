class_name Fx
## Частицы: дым, брызги, пыль, искры, фонтаны, пузыри.

static var _mats := {}


static func puff_mat(kind: String) -> StandardMaterial3D:
	if _mats.has(kind):
		return _mats[kind]
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 0.9 if kind != "spark" else 1.0), Color(1, 1, 1, 0.34 if kind != "spark" else 0.55), Color(1, 1, 1, 0)])
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	var m := StandardMaterial3D.new()
	m.albedo_texture = t
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX if kind == "puff" else BaseMaterial3D.SHADING_MODE_UNSHADED
	m.proximity_fade_enabled = kind != "spark"
	m.proximity_fade_distance = 0.5
	if kind == "spark":
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats[kind] = m
	return m


## Источник частиц с плавным ростом и затуханием.
static func make(parent: Node3D, kind: String, amount: int, life: float, size: float, c: Color) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	q.material = puff_mat(kind)
	p.mesh = q
	p.color = c
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.35))
	sc.add_point(Vector2(1, 1.0))
	p.scale_amount_curve = sc
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.3
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	g.offsets = PackedFloat32Array([0.0, 0.12, 1.0])
	p.color_ramp = g
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emitting = false
	p.local_coords = false
	parent.add_child(p)
	return p


static func smoke(parent: Node3D, pos: Vector3) -> CPUParticles3D:
	var p := make(parent, "puff", 34, 2.2, 1.5, Color(0.10, 0.10, 0.11, 0.6))
	p.position = pos
	p.direction = Vector3.UP
	p.spread = 14
	p.initial_velocity_min = 1.2
	p.initial_velocity_max = 2.4
	p.gravity = Vector3(0.5, 1.0, 0.2)
	return p


static func dust(parent: Node3D, pos: Vector3) -> CPUParticles3D:
	var p := make(parent, "puff", 22, 1.1, 1.3, Color(0.72, 0.68, 0.62, 0.30))
	p.position = pos
	p.direction = Vector3(0, 0.6, 1)
	p.spread = 28
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 2.2
	p.gravity = Vector3(0, 0.3, 0)
	return p


static func fountain(parent: Node, pos: Vector3, park: bool = false) -> void:
	var p := make(parent, "puff", 90 if not park else 130, 1.5, 0.42, Color(0.85, 0.93, 1.0, 0.55))
	p.global_position = pos
	p.direction = Vector3.UP
	p.spread = 7 if not park else 16
	p.initial_velocity_min = 8 if not park else 5.5
	p.initial_velocity_max = 10 if not park else 7.5
	p.gravity = Vector3(0, -9.8, 0)
	p.visibility_range_end = 220
	p.emitting = true
	if not park:
		p.get_tree().create_timer(40.0).timeout.connect(p.queue_free)


## Разовая вспышка: искры, брызги, пыль от удара.
static func burst(parent: Node, pos: Vector3, kind: String, power: float = 1.0) -> void:
	var p: CPUParticles3D
	match kind:
		"spark":
			p = make(parent, "spark", int(14 + 20 * power), 0.55, 0.10, Color(1.0, 0.65, 0.25, 1.0))
			p.initial_velocity_min = 3
			p.initial_velocity_max = 9 * power + 3
			p.gravity = Vector3(0, -9, 0)
		"splash":
			p = make(parent, "wet", int(110 + 90 * power), 1.2, 0.30 * sqrt(power), Color(0.86, 0.94, 1.0, 0.5))
			p.initial_velocity_min = 2
			p.initial_velocity_max = 8 * sqrt(power)
			p.gravity = Vector3(0, -9, 0)
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
			p.emission_sphere_radius = 1.2 * sqrt(power)
			if power > 0.5:
				burst(parent, pos, "mist", power)
		"mist":
			p = make(parent, "wet", int(10 + 8 * power), 1.5, 2.6 * sqrt(power), Color(0.86, 0.94, 1.0, 0.16))
			p.initial_velocity_min = 1
			p.initial_velocity_max = 5 * sqrt(power)
			p.gravity = Vector3(0, -3, 0)
		"bubbles":
			p = make(parent, "wet", 20, 1.0, 0.14, Color(0.9, 1.0, 1.0, 0.5))
			p.initial_velocity_min = 0.5
			p.initial_velocity_max = 1.6
			p.gravity = Vector3(0, 1.6, 0)
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
			p.emission_sphere_radius = 1.4
		_:
			p = make(parent, "puff", int(16 + 20 * power), 1.2, 1.6, Color(0.6, 0.56, 0.5, 0.4))
			p.initial_velocity_min = 1
			p.initial_velocity_max = 4 * power
	p.global_position = pos
	p.direction = Vector3.UP
	p.spread = 70 if kind != "splash" else 35
	p.one_shot = true
	p.explosiveness = 0.95
	p.emitting = true
	p.get_tree().create_timer(p.lifetime + 0.3).timeout.connect(p.queue_free)
