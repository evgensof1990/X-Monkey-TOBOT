class_name Stage
## Космическая платформа, звёзды, планета и свет. Всё строится кодом.

const PLATFORM_HALF_WIDTH := 4.6
const PLAY_Z := 3.6


static func build_space(parent: Node3D) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("070a1c")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8090c0")
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.1
	var we := WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-55), deg_to_rad(-30), 0)
	sun.light_energy = 1.25
	sun.light_color = Color("fff1dc")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	parent.add_child(sun)

	var rim := DirectionalLight3D.new()
	rim.rotation = Vector3(deg_to_rad(-20), deg_to_rad(150), 0)
	rim.light_energy = 0.45
	rim.light_color = Color("7a8cff")
	parent.add_child(rim)

	_stars(parent)

	# Большая планета и луна вдалеке.
	var planet := Models.sph(parent, 26.0, Vector3(40, -6, -95), _planet_mat(Color("3a6fd8"), Color("8a4fd0")))
	planet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 33.0
	tm.outer_radius = 40.0
	ring.mesh = tm
	ring.material_override = Models.glow(Color(0.8, 0.7, 1.0, 0.35), 0.8)
	ring.position = planet.position
	ring.rotation = Vector3(0.35, 0, 0.25)
	ring.scale = Vector3(1, 0.05, 1)
	parent.add_child(ring)
	var moon := Models.sph(parent, 5.0, Vector3(-30, 22, -80), _planet_mat(Color("c8c4d8"), Color("8a86a0")))
	moon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _planet_mat(a: Color, b: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var g := Gradient.new()
	g.set_color(0, a)
	g.set_color(1, b)
	var nt := NoiseTexture2D.new()
	nt.noise = FastNoiseLite.new()
	nt.color_ramp = g
	nt.width = 256
	nt.height = 128
	m.albedo_texture = nt
	m.emission_enabled = true
	m.emission = a
	m.emission_energy_multiplier = 0.25
	return m


static func _stars(parent: Node3D) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var sm := SphereMesh.new()
	sm.radius = 0.12
	sm.height = 0.24
	sm.radial_segments = 4
	sm.rings = 2
	mm.mesh = sm
	mm.instance_count = 1400
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in mm.instance_count:
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.6, 1), rng.randf_range(-1, 0.15)).normalized()
		var pos := dir * rng.randf_range(70, 120) + Vector3(60, 0, 0)
		var s := rng.randf_range(0.5, 2.2)
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(s, s, s)), pos))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = Models.glow(Color("ffffff"), 2.0)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)


## Длинная металлическая платформа от x0 до x1.
static func build_platform(parent: Node3D, x0: float, x1: float) -> void:
	var w := PLATFORM_HALF_WIDTH * 2.0
	var panel_a := Models.mat(Color("b9c3d6"), 0.6, 0.35)
	var panel_b := Models.mat(Color("9aa6bd"), 0.6, 0.4)
	var trim := Models.mat(Color("4b5368"), 0.7, 0.35)
	var under := Models.mat(Color("2a3042"), 0.5, 0.6)
	var cyan := Models.glow(Color("38e0ff"), 2.5)
	var pink := Models.glow(Color("ff4fb0"), 2.5)
	var x := x0
	var i := 0
	while x < x1:
		var len := 4.0
		Models.box(parent, Vector3(len - 0.06, 0.4, w), Vector3(x + len / 2, -0.2, 0), panel_a if i % 2 == 0 else panel_b)
		# Швы и светящиеся полосы
		Models.box(parent, Vector3(0.08, 0.02, w), Vector3(x + 0.04, 0.005, 0), trim)
		if i % 3 == 0:
			Models.box(parent, Vector3(len * 0.6, 0.03, 0.12), Vector3(x + len / 2, 0.01, 0), cyan)
		# Края платформы
		Models.box(parent, Vector3(len, 0.55, 0.4), Vector3(x + len / 2, -0.05, PLATFORM_HALF_WIDTH + 0.2), trim)
		Models.box(parent, Vector3(len, 0.08, 0.08), Vector3(x + len / 2, 0.25, PLATFORM_HALF_WIDTH + 0.4), pink if i % 2 == 0 else cyan)
		Models.box(parent, Vector3(len, 1.0, 0.5), Vector3(x + len / 2, 0.1, -PLATFORM_HALF_WIDTH - 0.25), trim)
		# Низ платформы с опорами
		Models.box(parent, Vector3(len * 0.7, 1.6, w * 0.6), Vector3(x + len / 2, -1.2, 0), under)
		if i % 2 == 0:
			Models.cyl(parent, 0.35, 5.0, Vector3(x + len / 2, -4.0, 0), under)
			Models.sph(parent, 0.3, Vector3(x + len / 2, -6.5, 0), Models.glow(Color("ff9a3a"), 3.0))
		# Декор за платформой: ступени, башни, антенны
		match i % 5:
			0:
				for s in 3:
					Models.box(parent, Vector3(3.0, 0.35, 0.8), Vector3(x + 2, 0.75 + s * 0.35, -PLATFORM_HALF_WIDTH - 0.9 - s * 0.8), panel_a)
			1:
				Models.box(parent, Vector3(1.4, 6.0, 1.4), Vector3(x + 2, 2.5, -PLATFORM_HALF_WIDTH - 2.5), trim)
				Models.box(parent, Vector3(1.5, 0.2, 1.5), Vector3(x + 2, 5.0, -PLATFORM_HALF_WIDTH - 2.5), cyan)
				Models.sph(parent, 0.35, Vector3(x + 2, 5.9, -PLATFORM_HALF_WIDTH - 2.5), pink)
			2:
				Models.cyl(parent, 0.08, 5.0, Vector3(x + 1, 2.5, -PLATFORM_HALF_WIDTH - 1.2), trim)
				Models.sph(parent, 0.7, Vector3(x + 1, 5.2, -PLATFORM_HALF_WIDTH - 1.2), panel_a, Vector3(1, 0.4, 1))
			3:
				Models.box(parent, Vector3(2.5, 1.2, 1.8), Vector3(x + 2, 0.6, -PLATFORM_HALF_WIDTH - 1.6), panel_b)
				Models.box(parent, Vector3(2.0, 0.6, 0.05), Vector3(x + 2, 0.8, -PLATFORM_HALF_WIDTH - 0.68), Models.glow(Color("6bff9a"), 1.5))
		x += len
		i += 1
