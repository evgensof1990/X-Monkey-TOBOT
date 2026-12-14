class_name Stage
## Космическая платформа, звёзды, планета и свет. Всё строится кодом.

const PLATFORM_HALF_WIDTH := 4.6
const PLAY_Z := 3.6


## Общие настройки «картинки»: тонировка, свечение, мягкие тени в углах (SSAO),
## отражения неба на металле. На слабом режиме (Compatibility) лишнее просто выключается.
static func make_env(bg: Color, ambient: Color, ambient_energy: float, sky_top: Color, sky_horizon: Color) -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = bg
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = ambient
	env.ambient_light_energy = ambient_energy
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = sky_top
	sm.sky_horizon_color = sky_horizon
	sm.ground_bottom_color = bg
	sm.ground_horizon_color = sky_horizon.darkened(0.4)
	sm.sun_angle_max = 8.0
	sm.energy_multiplier = 0.55
	sky.sky_material = sm
	env.sky = sky
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.95
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_strength = 1.0
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.2
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.ssao_enabled = true
	env.ssao_radius = 1.1
	env.ssao_intensity = 1.8
	env.ssao_power = 1.4
	env.ssil_enabled = true
	env.ssil_radius = 3.0
	env.ssil_intensity = 0.6
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.08
	return env


## Солнце с мягкими тенями.
static func make_sun(parent: Node3D, rot: Vector3, energy: float, color: Color) -> DirectionalLight3D:
	var sun := DirectionalLight3D.new()
	sun.rotation = rot
	sun.light_energy = energy
	sun.light_color = color
	sun.shadow_enabled = true
	sun.light_specular = 0.6
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY  # без яркого «солнца» в отражениях
	sun.light_angular_distance = 1.2
	sun.shadow_blur = 1.2
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 40.0
	parent.add_child(sun)
	return sun


## Глубокий космос: небо с туманностями, газовый гигант с кольцами и атмосферой,
## луна, яркие далёкие звёзды и пояс астероидов на среднем плане.
## Возвращает {"far": ..., "mid": ...} — уровень двигает их медленнее камеры (параллакс).
static func build_space(parent: Node3D) -> Dictionary:
	var env := make_env(Color("070a1c"), Color("8090c0"), 0.5, Color("1a2a6a"), Color("6a4ab0"))
	env.background_mode = Environment.BG_SKY
	env.sky = space_sky({})
	env.fog_enabled = true
	env.fog_light_color = Color("1c2458")
	env.fog_density = 0.0045
	env.fog_sky_affect = 0.0
	env.ssr_enabled = true   # блестящий пол отражает роботов (на слабом режиме само выключится)
	env.ssr_max_steps = 48
	env.ssr_fade_in = 0.2
	env.ssr_fade_out = 2.0
	var we := WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)

	make_sun(parent, Vector3(deg_to_rad(-55), deg_to_rad(-30), 0), 1.35, Color("fff1dc"))

	var rim := DirectionalLight3D.new()
	rim.rotation = Vector3(deg_to_rad(-20), deg_to_rad(150), 0)
	rim.light_energy = 0.45
	rim.light_color = Color("7a8cff")
	rim.light_specular = 0.25
	rim.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	parent.add_child(rim)

	var far := Node3D.new()
	far.name = "far"
	parent.add_child(far)
	# Газовый гигант справа внизу, наполовину ушёл за край
	var light := Vector3(-0.75, 0.42, 0.5)
	build_planet(far, Vector3(62, -52, -200), 60.0, {
		"c1": Color("1e3c9a"), "c2": Color("6ea8f2"), "c3": Color("d58cf0"), "atmo": Color("6ab8ff"),
		"light": light, "ring": true,
	})
	# Маленькая каменная луна слева вверху
	build_planet(far, Vector3(-62, -6, -170), 7.0, {
		"c1": Color("4a4658"), "c2": Color("9c98ac"), "c3": Color("6c687c"), "atmo": Color("9ab0ff"),
		"light": light, "band_freq": 5.0, "halo": 0.5,
	})
	# Яркие далёкие звёзды
	star_glow(far, Vector3(-100, -14, -200), 18.0, Color("a8c8ff"), 1.6)
	star_glow(far, Vector3(10, -6, -230), 9.0, Color("ffd2a0"), 1.3)
	star_glow(far, Vector3(-28, -48, -230), 6.0, Color("c8a8ff"), 1.2)

	var mid := Node3D.new()
	mid.name = "mid"
	parent.add_child(mid)
	asteroids(mid, 90, Vector2(-110, 130), Vector2(-50, -120), 7)
	return {"far": far, "mid": mid}


## Небо-шейдер для космоса. opts может поменять цвета туманностей.
static func space_sky(opts: Dictionary) -> Sky:
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/space_sky.gdshader")
	for k in opts:
		sm.set_shader_parameter(k, opts[k])
	var sky := Sky.new()
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	return sky


static func build_planet(parent: Node3D, pos: Vector3, radius: float, o: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 96
	sm.rings = 48
	var body := MeshInstance3D.new()
	body.mesh = sm
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/planet.gdshader")
	for k in ["c1", "c2", "c3", "atmo"]:
		m.set_shader_parameter(k, o[k])
	m.set_shader_parameter("light_dir", o.light)
	m.set_shader_parameter("band_freq", float(o.get("band_freq", 16.0)))
	body.material_override = m
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.rotation = Vector3(0.15, 0, -0.25)
	root.add_child(body)
	var halo := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = radius * 1.1
	hm.height = radius * 2.2
	hm.radial_segments = 64
	hm.rings = 32
	halo.mesh = hm
	var h := ShaderMaterial.new()
	h.shader = load("res://shaders/planet_halo.gdshader")
	h.set_shader_parameter("atmo", o.atmo)
	h.set_shader_parameter("light_dir", o.light)
	h.set_shader_parameter("energy", 1.4 * float(o.get("halo", 1.0)))
	halo.material_override = h
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(halo)
	if o.get("ring", false):
		var ring := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(radius * 4.0, radius * 4.0)
		ring.mesh = pm
		var r := ShaderMaterial.new()
		r.shader = load("res://shaders/planet_ring.gdshader")
		ring.material_override = r
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.rotation = Vector3(0.09, 0.0, -0.2)
		root.add_child(ring)
	return root


static func star_glow(parent: Node3D, pos: Vector3, size: float, c: Color, energy: float) -> void:
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(size, size)
	q.mesh = qm
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/star_glow.gdshader")
	m.set_shader_parameter("color", c)
	m.set_shader_parameter("energy", energy)
	q.material_override = m
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.position = pos
	parent.add_child(q)


## Пояс астероидов: камни неправильной формы, медленно вращаются.
static func asteroids(parent: Node3D, count: int, xr: Vector2, zr: Vector2, seed_v: int) -> void:
	var rock := SphereMesh.new()
	rock.radius = 1.0
	rock.height = 2.0
	rock.radial_segments = 9
	rock.rings = 6
	# неровная поверхность: сдвигаем вершины шумом
	var arr := rock.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var fn := FastNoiseLite.new()
	fn.frequency = 1.3
	for i in verts.size():
		var v := verts[i]
		verts[i] = v * (1.0 + fn.get_noise_3dv(v * 1.7) * 0.45)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = null
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var st := SurfaceTool.new()
	st.create_from(am, 0)
	st.deindex()
	st.generate_normals()
	var mesh := st.commit()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	for i in count:
		var x := rng.randf_range(xr.x, xr.y)
		var z := rng.randf_range(zr.y, zr.x)
		var y := rng.randf_range(-40.0, -4.0) + x * 0.04
		var s := rng.randf_range(0.3, 1.6) * (1.0 if rng.randf() > 0.1 else 2.0)
		var b := Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU))
		b = b.scaled(Vector3(s * rng.randf_range(0.7, 1.3), s * rng.randf_range(0.6, 1.0), s))
		mm.set_instance_transform(i, Transform3D(b, Vector3(x, y, z)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = Models.mat(Color("4a4652"), 0.1, 0.9)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	var tw := parent.create_tween().set_loops()
	tw.tween_property(mmi, "rotation:x", 0.03, 30.0).set_trans(Tween.TRANS_SINE)
	tw.tween_property(mmi, "rotation:x", -0.03, 30.0).set_trans(Tween.TRANS_SINE)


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


# ---------------------------------------------------------------- УРОВЕНЬ 3

## Огненная планета: красное небо, раскалённое солнце, лавовое море, вулканы, летящие искры.
static func build_fire_env(parent: Node3D) -> Dictionary:
	var env := make_env(Color("1a0604"), Color("c07050"), 0.55, Color("3a0a06"), Color("c0401a"))
	env.background_mode = Environment.BG_SKY
	env.sky = space_sky({
		"neb_a": Color("a0200a"), "neb_b": Color("e06a10"), "neb_c": Color("6a0a2a"),
		"deep": Color("140302"), "nebula_power": 1.4,
		"refl_top": Color("3a0a06"), "refl_horizon": Color("c0401a"), "refl_energy": 0.6,
	})
	env.fog_enabled = true
	env.fog_light_color = Color("5a1a0a")
	env.fog_density = 0.006
	env.fog_sky_affect = 0.0
	env.glow_intensity = 0.75
	env.glow_bloom = 0.1
	env.ssr_enabled = true
	env.ssr_max_steps = 48
	var we := WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)
	make_sun(parent, Vector3(deg_to_rad(-50), deg_to_rad(-35), 0), 1.25, Color("ffc090"))
	# снизу подсвечивает лава
	var under := DirectionalLight3D.new()
	under.rotation = Vector3(deg_to_rad(60), deg_to_rad(10), 0)
	under.light_energy = 0.55
	under.light_color = Color("ff6a20")
	under.light_specular = 0.2
	under.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	parent.add_child(under)

	var far := Node3D.new()
	far.name = "far"
	parent.add_child(far)
	# огромное красное солнце
	star_glow(far, Vector3(-40, -4, -240), 90.0, Color("ff5a1a"), 1.6)
	star_glow(far, Vector3(-40, -4, -238), 30.0, Color("ffd080"), 1.4)
	# вулканы на горизонте
	var rock := Models.mat(Color("2a1a18"), 0.05, 0.9)
	for i in 6:
		var x := -120.0 + i * 52.0 + (i % 2) * 14.0
		var h := 26.0 + (i * 37 % 5) * 5.0
		var z := -150.0 - (i % 3) * 25.0
		volcano(far, Vector3(x, -30.0, z), h, rock)

	var mid := Node3D.new()
	mid.name = "mid"
	parent.add_child(mid)
	# скалы-шпили посреди лавового моря
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var spire := Models.mat(Color("241614"), 0.1, 0.85)
	for i in 26:
		var x := rng.randf_range(-90.0, 150.0)
		var z := rng.randf_range(-70.0, -22.0)
		var h := rng.randf_range(4.0, 16.0)
		var c := Models.cyl(mid, rng.randf_range(1.0, 2.6), h, Vector3(x, -2.0 + h * 0.5, z), spire, Vector3(rng.randf_range(-0.15, 0.15), 0, rng.randf_range(-0.15, 0.15)), rng.randf_range(0.1, 0.6))
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return {"far": far, "mid": mid}


static func volcano(parent: Node3D, pos: Vector3, h: float, rock: Material) -> void:
	var c := Models.cyl(parent, h * 0.9, h, pos + Vector3(0, h * 0.5, 0), rock, Vector3.ZERO, h * 0.12)
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# раскалённый кратер и лава, стекающая по склону
	var top := pos + Vector3(0, h, 0)
	var lava := lava_mat(0.6, 4.0)
	var crater := Models.cyl(parent, h * 0.12, 0.6, top, lava)
	crater.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	star_glow(parent, top + Vector3(0, 2.0, 0), h * 0.9, Color("ff6a1a"), 1.2)
	for k in 3:
		var a := -0.6 + k * 0.6
		var stream := Models.box(parent, Vector3(h * 0.08, h * 0.75, 0.3), top + Vector3(sin(a) * h * 0.38, -h * 0.4, h * 0.38), lava, Vector3(-0.75, a, 0))
		stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# дым над вулканом
	var smoke := CPUParticles3D.new()
	smoke.amount = 24
	smoke.lifetime = 8.0
	smoke.preprocess = 8.0
	smoke.position = top + Vector3(0, 2.0, 0)
	smoke.direction = Vector3(0.3, 1, 0)
	smoke.spread = 12.0
	smoke.initial_velocity_min = 2.0
	smoke.initial_velocity_max = 4.0
	smoke.gravity = Vector3(0.6, 0.4, 0)
	smoke.scale_amount_min = 6.0
	smoke.scale_amount_max = 12.0
	var qm := QuadMesh.new()
	qm.size = Vector2(1, 1)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.vertex_color_use_as_albedo = true
	sm.albedo_texture = _soft_dot()
	sm.disable_fog = true
	qm.material = sm
	smoke.mesh = qm
	var g := Gradient.new()
	g.set_color(0, Color(0.9, 0.35, 0.1, 0.5))
	g.add_point(0.3, Color(0.25, 0.12, 0.1, 0.45))
	g.set_color(g.get_point_count() - 1, Color(0.1, 0.06, 0.06, 0.0))
	smoke.color_ramp = g
	parent.add_child(smoke)


static func _soft_dot() -> Texture2D:
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	gt.gradient = g
	gt.width = 64
	gt.height = 64
	return gt


static func lava_mat(scale: float, heat: float) -> ShaderMaterial:
	var key := "lava|%s|%s" % [scale, heat]
	if Models._mat_cache.has(key):
		return Models._mat_cache[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/lava.gdshader")
	m.set_shader_parameter("scale", scale)
	m.set_shader_parameter("heat", heat)
	Models._mat_cache[key] = m
	return m


## Базальтовая площадка над лавой: каменные плиты с раскалёнными швами,
## впереди и сзади — течёт лава, по краям обсидиановые глыбы и летят искры.
static func build_fire_ground(parent: Node3D, x0: float, x1: float) -> void:
	var w := PLATFORM_HALF_WIDTH * 2.0
	var basalt_a := Models.mat(Color("3a2c2a"), 0.15, 0.7)
	var basalt_b := Models.mat(Color("30242a"), 0.15, 0.75)
	var obsidian := Models.mat(Color("16101a"), 0.5, 0.12)
	var lava := lava_mat(0.35, 3.2)
	var seam := lava_mat(1.2, 4.0)
	var x := x0
	var i := 0
	while x < x1:
		var len := 4.0
		Models.box(parent, Vector3(len - 0.12, 0.5, w), Vector3(x + len / 2, -0.25, 0), basalt_a if i % 2 == 0 else basalt_b)
		# светящийся шов между плитами
		Models.box(parent, Vector3(0.14, 0.45, w), Vector3(x + 0.0, -0.26, 0), seam)
		# трещины на плите
		if i % 2 == 1:
			Models.box(parent, Vector3(len * 0.5, 0.02, 0.08), Vector3(x + len * 0.5, 0.005, randf_range(-2.0, 2.0)), seam, Vector3(0, randf_range(-0.5, 0.5), 0))
		# передний и задний бортики из обсидиана
		Models.box(parent, Vector3(len, 0.35, 0.4), Vector3(x + len / 2, -0.1, PLATFORM_HALF_WIDTH + 0.2), obsidian, Vector3.ZERO, 0.08)
		Models.box(parent, Vector3(len, 0.7, 0.5), Vector3(x + len / 2, 0.0, -PLATFORM_HALF_WIDTH - 0.25), obsidian, Vector3.ZERO, 0.1)
		# опоры из застывшей лавы под площадкой
		Models.cyl(parent, 1.2, 3.0, Vector3(x + len / 2, -2.0, 0), basalt_b, Vector3.ZERO, 0.8)
		# декор позади: глыбы, кристаллы, огненные чаши
		match i % 4:
			0:
				Models.box(parent, Vector3(2.2, 2.6, 1.6), Vector3(x + 1.5, 1.0, -PLATFORM_HALF_WIDTH - 1.6), obsidian, Vector3(0.1, 0.4, 0.15), 0.3)
			1:
				for k in 3:
					Models.cyl(parent, 0.22, 1.4 + k * 0.6, Vector3(x + 1.0 + k * 0.5, 0.6 + k * 0.3, -PLATFORM_HALF_WIDTH - 1.1), Models.glow(Color("ff5a10"), 2.2), Vector3(0.2 - k * 0.2, 0, 0.3 - k * 0.3), 0.0)
			2:
				Models.cyl(parent, 0.5, 1.2, Vector3(x + 2.0, 0.6, -PLATFORM_HALF_WIDTH - 1.0), obsidian, Vector3.ZERO, 0.7)
				var bowl := Models.cyl(parent, 0.55, 0.2, Vector3(x + 2.0, 1.25, -PLATFORM_HALF_WIDTH - 1.0), lava)
				bowl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var l := OmniLight3D.new()
				l.light_color = Color("ff7a2a")
				l.light_energy = 2.0
				l.omni_range = 6.0
				l.position = Vector3(x + 2.0, 2.0, -PLATFORM_HALF_WIDTH - 1.0)
				parent.add_child(l)
		x += len
		i += 1
	# лавовые реки впереди и позади площадки
	var front := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(x1 - x0 + 80.0, 16.0)
	pm.subdivide_width = 0
	front.mesh = pm
	front.material_override = lava
	front.position = Vector3((x0 + x1) / 2.0, -0.9, PLATFORM_HALF_WIDTH + 8.0)
	front.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(front)
	var back := MeshInstance3D.new()
	var pm2 := PlaneMesh.new()
	pm2.size = Vector2(x1 - x0 + 260.0, 140.0)
	back.mesh = pm2
	back.material_override = lava_mat(0.12, 2.6)
	back.position = Vector3((x0 + x1) / 2.0, -2.0, -PLATFORM_HALF_WIDTH - 70.0)
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(back)
	# искры и пепел в воздухе
	var sparks := CPUParticles3D.new()
	sparks.amount = 260
	sparks.lifetime = 5.0
	sparks.preprocess = 5.0
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	sparks.emission_box_extents = Vector3((x1 - x0) / 2.0, 0.5, 7.0)
	sparks.position = Vector3((x0 + x1) / 2.0, -0.5, -4.0)
	sparks.direction = Vector3(0.2, 1, 0)
	sparks.spread = 25.0
	sparks.initial_velocity_min = 1.0
	sparks.initial_velocity_max = 2.5
	sparks.gravity = Vector3(0.3, 0.2, 0)
	sparks.scale_amount_min = 0.5
	sparks.scale_amount_max = 1.0
	var qm := QuadMesh.new()
	qm.size = Vector2(0.09, 0.09)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.vertex_color_use_as_albedo = true
	sm.albedo_texture = _soft_dot()
	qm.material = sm
	sparks.mesh = qm
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.8, 0.3, 1.0))
	g.add_point(0.5, Color(1.0, 0.4, 0.1, 0.9))
	g.set_color(g.get_point_count() - 1, Color(0.6, 0.1, 0.05, 0.0))
	sparks.color_ramp = g
	parent.add_child(sparks)


# ---------------------------------------------------------------- УРОВЕНЬ 5

## Антарктида полярной ночью: северное (южное!) сияние на небе, низкое бледное солнце,
## ледяные горы на горизонте, айсберги в тёмном море, луна. Возвращает far/mid для параллакса.
static func build_ice_env(parent: Node3D) -> Dictionary:
	var env := make_env(Color("0a1628"), Color("8aa8d8"), 0.42, Color("10305a"), Color("3a78b0"))
	env.tonemap_exposure = 0.88
	env.glow_hdr_threshold = 1.5
	env.background_mode = Environment.BG_SKY
	env.sky = space_sky({
		"neb_a": Color("18e08a"), "neb_b": Color("1a8ad0"), "neb_c": Color("b04ad0"),
		"deep": Color("020a18"), "nebula_power": 1.25, "band_dir": Vector3(0.9, 0.6, 0.2),
		"refl_top": Color("2a5080"), "refl_horizon": Color("a0d0f0"), "refl_energy": 0.8,
	})
	env.fog_enabled = true
	env.fog_light_color = Color("3a5a88")
	env.fog_density = 0.0055
	env.fog_sky_affect = 0.0
	env.glow_intensity = 0.6
	env.ssr_enabled = true
	env.ssr_max_steps = 48
	env.ssr_fade_in = 0.2
	env.ssr_fade_out = 2.0
	var we := WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)
	make_sun(parent, Vector3(deg_to_rad(-38), deg_to_rad(-28), 0), 0.95, Color("dfe8ff"))
	# зелёный отсвет сияния сверху-сзади
	var aur := DirectionalLight3D.new()
	aur.rotation = Vector3(deg_to_rad(-30), deg_to_rad(160), 0)
	aur.light_energy = 0.3
	aur.light_color = Color("5ae8c8")
	aur.light_specular = 0.3
	aur.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	parent.add_child(aur)

	var far := Node3D.new()
	far.name = "far"
	parent.add_child(far)
	build_planet(far, Vector3(-58, 30, -190), 9.0, {
		"c1": Color("8a96b0"), "c2": Color("e0e8f8"), "c3": Color("b0bcd8"), "atmo": Color("bfe0ff"),
		"light": Vector3(-0.6, 0.5, 0.6), "band_freq": 4.0, "halo": 0.7,
	})
	star_glow(far, Vector3(70, 6, -230), 40.0, Color("ffe8c8"), 1.2)
	# ледяные горы на горизонте
	var snow_far := Models.mat(Color("b8c8e0"), 0.0, 0.8)
	var rock_far := Models.mat(Color("2a3448"), 0.05, 0.9)
	for i in 9:
		var x := -150.0 + i * 38.0 + (i % 3) * 9.0
		var h := 30.0 + float((i * 41) % 7) * 6.0
		var z := -170.0 - float(i % 3) * 22.0
		var c := Models.cyl(far, h * 0.75, h, Vector3(x, -22.0 + h * 0.5, z), rock_far, Vector3(0, i * 0.7, 0), 0.0)
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var cap := Models.cyl(far, h * 0.38, h * 0.5, Vector3(x, -22.0 + h * 0.75 + 0.3, z), snow_far, Vector3(0, i * 0.7, 0), 0.0)
		cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var mid := Node3D.new()
	mid.name = "mid"
	parent.add_child(mid)
	# айсберги в море
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var berg := Models.mat(Color("a8c4e0"), 0.05, 0.3)
	var berg_side := Models.mat(Color("5a90c8"), 0.1, 0.15)
	for i in 18:
		var x := rng.randf_range(-90.0, 170.0)
		var z := rng.randf_range(-95.0, -40.0)
		var w := rng.randf_range(5.0, 14.0)
		var h := rng.randf_range(3.0, 10.0)
		# айсберг: широкая плоская глыба, наполовину в воде
		var b := Models.cyl(mid, w * 0.5, h * 0.5, Vector3(x, -3.0 + h * 0.2, z), berg_side if i % 3 == 0 else berg, Vector3(rng.randf_range(-0.08, 0.08), rng.randf() * TAU, rng.randf_range(-0.08, 0.08)), w * 0.38)
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var top := Models.cyl(mid, w * 0.36, h * 0.25, Vector3(x + w * 0.08, -3.0 + h * 0.45 + h * 0.1, z), berg, Vector3(0.05, rng.randf() * TAU, 0), w * 0.2)
		top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return {"far": far, "mid": mid}


## Ледяной шельф: плиты плотного снега с голубыми ледяными краями, сугробы,
## обезьяний ледовый лагерь (палатки, бочки, флаги) позади, впереди — тёмная ледяная вода
## с плавающими льдинами. patches — скользкие участки льда [[x, ширина], ...].
static func build_ice_ground(parent: Node3D, x0: float, x1: float, patches: Array) -> void:
	var w := PLATFORM_HALF_WIDTH * 2.0
	var snow_a := Models.mat(Color("c4d4e8"), 0.0, 0.8)
	var snow_b := Models.mat(Color("b8cae0"), 0.0, 0.85)
	var ice_edge := Models.mat(Color("7cc4f0"), 0.1, 0.12)
	var ice_deep := Models.mat(Color("2e78b8"), 0.1, 0.1)
	var drift := Models.mat(Color("d0dcec"), 0.0, 0.9)
	var tent := Models.mat(Color("c8462a"), 0.0, 0.7)
	var barrel := Models.mat(Color("3a4a5a"), 0.6, 0.4)
	var x := x0
	var i := 0
	while x < x1:
		var len := 4.0
		Models.box(parent, Vector3(len - 0.04, 0.5, w), Vector3(x + len / 2, -0.25, 0), snow_a if i % 2 == 0 else snow_b, Vector3.ZERO, 0.06)
		# передний ледяной обрыв (видно толщу льда)
		Models.box(parent, Vector3(len, 2.6, 0.6), Vector3(x + len / 2, -1.5, PLATFORM_HALF_WIDTH + 0.05), ice_edge, Vector3(0.0, 0.0, 0.02 * (i % 3 - 1)), 0.15)
		Models.box(parent, Vector3(len * 0.8, 1.4, 0.4), Vector3(x + len / 2 + 0.3, -2.4, PLATFORM_HALF_WIDTH + 0.25), ice_deep, Vector3.ZERO, 0.2)
		# задний бортик — снежный вал
		var d := Models.sph(parent, 1.0, Vector3(x + len / 2, 0.0, -PLATFORM_HALF_WIDTH - 0.6), drift, Vector3(len * 0.6, 0.55, 0.9))
		d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		match i % 6:
			0:
				# палатка обезьяньего лагеря
				var tx := x + 1.6
				Models.cyl(parent, 1.1, 1.6, Vector3(tx, 0.8, -PLATFORM_HALF_WIDTH - 2.2), tent, Vector3.ZERO, 0.0)
				Models.cyl(parent, 0.05, 2.4, Vector3(tx, 1.2, -PLATFORM_HALF_WIDTH - 2.2), barrel)
				Models.box(parent, Vector3(0.6, 0.4, 0.02), Vector3(tx + 0.3, 2.2, -PLATFORM_HALF_WIDTH - 2.2), Models.mat(Color("ffd83a"), 0.0, 0.6))
			1:
				# ледяные кристаллы
				for k in 3:
					var cr := Models.cyl(parent, 0.3, 1.2 + k * 0.7, Vector3(x + 1.0 + k * 0.6, 0.4 + k * 0.35, -PLATFORM_HALF_WIDTH - 1.6), Models.glow(Color(0.55, 0.85, 1.0, 0.85), 1.1), Vector3(0.25 - k * 0.25, 0, 0.3 - k * 0.3), 0.02)
					cr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			2:
				for k in 3:
					Models.cyl(parent, 0.32, 0.8, Vector3(x + 1.2 + k * 0.7, 0.4, -PLATFORM_HALF_WIDTH - 1.4 - (k % 2) * 0.5), barrel)
			4:
				var big := Models.sph(parent, 1.0, Vector3(x + 2.0, 0.3, -PLATFORM_HALF_WIDTH - 2.4), drift, Vector3(2.2, 1.3, 1.4))
				big.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		x += len
		i += 1
	# скользкий лёд: гладкие голубые участки (на них герои скользят)
	var slick := StandardMaterial3D.new()
	slick.albedo_color = Color("5aa0d8")
	slick.metallic = 0.0
	slick.roughness = 0.2
	slick.metallic_specular = 0.35
	slick.emission_enabled = true
	slick.emission = Color("2a6aa0")
	slick.emission_energy_multiplier = 0.25
	for p in patches:
		var px := float(p[0])
		var pw := float(p[1])
		var m := Models.box(parent, Vector3(pw, 0.04, w - 1.0), Vector3(px, 0.01, 0), slick, Vector3.ZERO, 0.02)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for k in 4:
			var cr := Models.box(parent, Vector3(pw * 0.35, 0.01, 0.04), Vector3(px + randf_range(-pw * 0.3, pw * 0.3), 0.035, randf_range(-3.0, 3.0)), Models.mat(Color("e8f6ff"), 0.0, 0.2), Vector3(0, randf_range(-0.8, 0.8), 0))
			cr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# тёмная ледяная вода впереди и позади, на ней льдины
	var water := StandardMaterial3D.new()
	water.albedo_color = Color("0c2238")
	water.metallic = 0.4
	water.roughness = 0.05
	var front := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(x1 - x0 + 80.0, 20.0)
	front.mesh = pm
	front.material_override = water
	front.position = Vector3((x0 + x1) / 2.0, -1.6, PLATFORM_HALF_WIDTH + 10.0)
	front.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(front)
	var back := MeshInstance3D.new()
	var pm2 := PlaneMesh.new()
	pm2.size = Vector2(x1 - x0 + 260.0, 150.0)
	back.mesh = pm2
	back.material_override = water
	back.position = Vector3((x0 + x1) / 2.0, -2.5, -PLATFORM_HALF_WIDTH - 75.0)
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(back)
	var floe := Models.mat(Color("e6f0fa"), 0.0, 0.6)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var fx := x0
	while fx < x1 + 20.0:
		var f := Models.cyl(parent, rng.randf_range(0.8, 2.0), 0.3, Vector3(fx, -1.5, PLATFORM_HALF_WIDTH + rng.randf_range(2.0, 7.0)), floe, Vector3(0, rng.randf(), 0), -1.0)
		f.scale = Vector3(1.0, 1.0, rng.randf_range(0.5, 0.9))
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fx += rng.randf_range(4.0, 9.0)
	# ледяная арена босса: замёрзшее озеро с трещинами
	var lake := StandardMaterial3D.new()
	lake.albedo_color = Color("6ab0e0")
	lake.metallic = 0.0
	lake.roughness = 0.22
	lake.metallic_specular = 0.35
	lake.emission_enabled = true
	lake.emission = Color("1a4a80")
	lake.emission_energy_multiplier = 0.3
	var bx := x1 - 22.0
	var lm := Models.box(parent, Vector3(20.0, 0.04, w - 0.6), Vector3(bx, 0.012, 0), lake, Vector3.ZERO, 0.02)
	lm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for k in 10:
		var cr := Models.box(parent, Vector3(randf_range(2.0, 5.0), 0.01, 0.05), Vector3(bx + randf_range(-9, 9), 0.04, randf_range(-3.6, 3.6)), Models.mat(Color("f0faff"), 0.0, 0.2), Vector3(0, randf_range(-1.2, 1.2), 0))
		cr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# ледяной трон-дворец Императора позади арены
	var palace := Models.mat(Color("9fd0f4"), 0.15, 0.1)
	for k in 5:
		var px := bx - 6.0 + k * 3.0
		var ph := 6.0 + (2 - absi(k - 2)) * 3.5
		var sp := Models.cyl(parent, 1.1, ph, Vector3(px, ph * 0.5 - 0.3, -PLATFORM_HALF_WIDTH - 4.5), palace, Vector3.ZERO, 0.05)
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	star_glow(parent, Vector3(bx, 9.0, -PLATFORM_HALF_WIDTH - 5.5), 9.0, Color("6ad8ff"), 1.0)


## Снег. Эмиттер ставится у камеры и ездит вместе с ней.
static func snowfall(amount: int, strong: bool) -> CPUParticles3D:
	var sn := CPUParticles3D.new()
	sn.amount = amount
	sn.lifetime = 3.0 if strong else 6.0
	sn.preprocess = 4.0
	sn.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	sn.emission_box_extents = Vector3(16.0, 0.5, 8.0)
	sn.direction = Vector3(-1.0 if strong else -0.15, -1, 0)
	sn.spread = 12.0
	sn.initial_velocity_min = 6.0 if strong else 1.0
	sn.initial_velocity_max = 10.0 if strong else 2.0
	sn.gravity = Vector3(-10.0 if strong else -0.3, -1.5, 0)
	sn.scale_amount_min = 0.6
	sn.scale_amount_max = 1.4
	var qm := QuadMesh.new()
	qm.size = Vector2(0.09, 0.09) if not strong else Vector2(0.22, 0.06)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.vertex_color_use_as_albedo = true
	sm.albedo_texture = _soft_dot()
	qm.material = sm
	sn.mesh = qm
	sn.color = Color(1, 1, 1, 0.9 if not strong else 0.7)
	return sn


# ---------------------------------------------------------------- УРОВЕНЬ 2

## Свет и фон для шахты на астероиде: тёплый оранжево-фиолетовый.
static func build_mine_env(parent: Node3D) -> void:
	var env := make_env(Color("120a1c"), Color("a07a9a"), 0.48, Color("3a1a4a"), Color("a0603a"))
	env.fog_enabled = true
	env.fog_light_color = Color("3a2040")
	env.fog_density = 0.008
	env.fog_sky_affect = 0.0
	env.background_mode = Environment.BG_SKY
	env.sky = space_sky({
		"neb_a": Color("8a2a4a"), "neb_b": Color("c06a2a"), "neb_c": Color("6a3ac0"),
		"refl_top": Color("3a1a4a"), "refl_horizon": Color("a0603a"), "nebula_power": 0.9,
	})
	var we := WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)
	make_sun(parent, Vector3(deg_to_rad(-60), deg_to_rad(-25), 0), 1.2, Color("ffe0c0"))
	var rim := DirectionalLight3D.new()
	rim.rotation = Vector3(deg_to_rad(-15), deg_to_rad(160), 0)
	rim.light_energy = 0.6
	rim.light_color = Color("c070ff")
	rim.light_specular = 0.25
	rim.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	parent.add_child(rim)


## Коридор шахты: решётчатый пол, стены с трубами, лампы.
static func build_mine(parent: Node3D, x0: float, x1: float) -> void:
	var floor_a := Models.mat(Color("6a6470"), 0.7, 0.4)
	var floor_b := Models.mat(Color("5a5462"), 0.7, 0.45)
	var trim := Models.mat(Color("3a3444"), 0.7, 0.35)
	var rock := Models.mat(Color("4a3a40"), 0.0, 0.95)
	var pipe := Models.mat(Color("8a6a3a"), 0.8, 0.3)
	var warn := Models.paint(Color("e0b020"))
	var lamp := Models.glow(Color("ffb050"), 3.0)
	var cyan := Models.glow(Color("38e0ff"), 2.5)
	var w := PLATFORM_HALF_WIDTH * 2.0
	var x := x0
	var i := 0
	while x < x1:
		var len := 4.0
		Models.box(parent, Vector3(len - 0.05, 0.4, w), Vector3(x + len / 2, -0.2, 0), floor_a if i % 2 == 0 else floor_b)
		for k in 4:
			Models.box(parent, Vector3(0.06, 0.02, w), Vector3(x + 0.5 + k, 0.005, 0), trim)
		Models.box(parent, Vector3(len, 0.15, 0.3), Vector3(x + len / 2, 0.06, PLATFORM_HALF_WIDTH + 0.1), warn)
		# Задняя стена со скалой, трубами и лампами
		Models.box(parent, Vector3(len, 7.0, 0.6), Vector3(x + len / 2, 3.3, -PLATFORM_HALF_WIDTH - 0.5), trim)
		Models.box(parent, Vector3(len - 0.4, 5.6, 0.1), Vector3(x + len / 2, 3.0, -PLATFORM_HALF_WIDTH - 0.15), floor_b)
		Models.cyl(parent, 0.16, len, Vector3(x + len / 2, 1.2, -PLATFORM_HALF_WIDTH - 0.05), pipe, Vector3(0, 0, PI / 2))
		Models.cyl(parent, 0.1, len, Vector3(x + len / 2, 1.6, -PLATFORM_HALF_WIDTH - 0.05), Models.mat(Color("5a7a8a"), 0.8, 0.3), Vector3(0, 0, PI / 2))
		if i % 2 == 0:
			Models.box(parent, Vector3(0.6, 0.2, 0.3), Vector3(x + 2, 4.6, -PLATFORM_HALF_WIDTH), lamp)
		if i % 3 == 1:
			Models.box(parent, Vector3(1.6, 1.0, 0.05), Vector3(x + 2, 2.8, -PLATFORM_HALF_WIDTH - 0.08), Models.glow(Color("40ff90"), 1.2))
		if i % 4 == 2:
			Models.box(parent, Vector3(2.0, 0.3, 0.05), Vector3(x + 2, 3.8, -PLATFORM_HALF_WIDTH - 0.08), cyan)
		# Скалы под полом и сверху
		Models.sph(parent, 2.2, Vector3(x + 2, -2.6, randf_range(-2, 2)), rock, Vector3(1.4, 0.8, 1.6))
		Models.sph(parent, 2.4, Vector3(x + 2, 7.6, -PLATFORM_HALF_WIDTH - 1.0), rock, Vector3(1.4, 0.8, 1.0))
		x += len
		i += 1


## Пол кабины лифта (без задней стены, чтобы была видна шахта).
static func build_elevator_floor(parent: Node3D, x0: float, x1: float) -> void:
	var w := PLATFORM_HALF_WIDTH * 2.0
	Models.box(parent, Vector3(x1 - x0, 0.4, w), Vector3((x0 + x1) / 2.0, -0.2, 0), Models.mat(Color("5a5462"), 0.75, 0.35))
	var x := x0
	while x < x1:
		Models.box(parent, Vector3(0.06, 0.02, w), Vector3(x, 0.005, 0), Models.mat(Color("3a3444"), 0.7, 0.35))
		Models.box(parent, Vector3(0.8, 0.02, 0.1), Vector3(x + 1.0, 0.01, 0), Models.glow(Color("e0b020"), 1.5))
		x += 2.0
	Models.box(parent, Vector3(x1 - x0, 1.2, 0.6), Vector3((x0 + x1) / 2.0, -0.8, PLATFORM_HALF_WIDTH + 0.3), Models.mat(Color("3a3444"), 0.7, 0.35))


## Шахта лифта: стены, которые «едут» вверх, пока лифт спускается.
static func build_shaft(parent: Node3D) -> Node3D:
	var shaft := Node3D.new()
	shaft.name = "shaft"
	parent.add_child(shaft)
	var wall := Models.mat(Color("4a4252"), 0.6, 0.5)
	var dark := Models.mat(Color("2a2432"), 0.6, 0.5)
	var warn := Models.paint(Color("e0b020"))
	var lamp := Models.glow(Color("ffb050"), 3.0)
	for k in 12:
		var y := -24.0 + k * 4.0
		Models.box(shaft, Vector3(22.0, 3.9, 0.5), Vector3(0, y, -PLATFORM_HALF_WIDTH - 0.6), wall if k % 2 == 0 else dark)
		Models.box(shaft, Vector3(22.0, 0.2, 0.6), Vector3(0, y + 1.95, -PLATFORM_HALF_WIDTH - 0.5), warn)
		for s in [-1, 1]:
			Models.box(shaft, Vector3(0.6, 3.9, 0.6), Vector3(9.5 * s, y, -PLATFORM_HALF_WIDTH - 0.2), dark)
			Models.box(shaft, Vector3(0.3, 0.3, 0.3), Vector3(9.5 * s, y + 1.0, -PLATFORM_HALF_WIDTH + 0.15), lamp)
		if k % 3 == 0:
			var lbl := Label3D.new()
			lbl.text = "Ярус %d" % (12 - k)
			lbl.font_size = 96
			lbl.pixel_size = 0.01
			lbl.modulate = Color("ffd040")
			lbl.position = Vector3(-4, y, -PLATFORM_HALF_WIDTH - 0.3)
			shaft.add_child(lbl)
	return shaft


## Лифт: платформа с перилами и тросами.
static func build_elevator(parent: Node3D) -> Node3D:
	var el := Node3D.new()
	el.name = "elevator"
	parent.add_child(el)
	var warn := Models.paint(Color("e0b020"))
	var trim := Models.mat(Color("3a3444"), 0.7, 0.35)
	Models.box(el, Vector3(18.0, 0.3, 0.3), Vector3(0, 0.05, PLATFORM_HALF_WIDTH + 0.15), warn)
	for s in [-1, 1]:
		Models.cyl(el, 0.08, 30.0, Vector3(8.8 * s, 15.0, -PLATFORM_HALF_WIDTH + 0.2), trim)
		Models.box(el, Vector3(0.4, 1.4, 0.4), Vector3(8.8 * s, 0.7, -PLATFORM_HALF_WIDTH + 0.2), warn)
	return el


const HIGHWAY_SEG := 6.0


## Космический энергомост для полёта на ховербайках.
## Возвращает куски, чтобы уровень переносил их вперёд — так дорога не кончается.
static func build_highway(parent: Node3D, x0: float, x1: float) -> Array:
	var road := Models.glow(Color(0.25, 0.6, 1.0, 0.25), 1.2)
	var line := Models.glow(Color("38e0ff"), 3.0)
	var pink := Models.glow(Color("ff4fb0"), 3.0)
	var rock := Models.mat(Color("5a4a50"), 0.0, 0.95)
	var segs: Array = []
	var x := x0
	var i := 0
	while x < x1:
		var seg := Node3D.new()
		seg.position.x = x
		parent.add_child(seg)
		segs.append(seg)
		Models.box(seg, Vector3(HIGHWAY_SEG, 0.05, PLATFORM_HALF_WIDTH * 2.0), Vector3(3.0, -0.6, 0), road)
		Models.box(seg, Vector3(3.0, 0.03, 0.1), Vector3(1.5, -0.55, 0), line)
		Models.box(seg, Vector3(HIGHWAY_SEG, 0.1, 0.1), Vector3(3.0, -0.55, PLATFORM_HALF_WIDTH), pink)
		Models.box(seg, Vector3(HIGHWAY_SEG, 0.1, 0.1), Vector3(3.0, -0.55, -PLATFORM_HALF_WIDTH), pink)
		if i % 2 == 0:
			var r := randf_range(1.0, 3.5)
			Models.sph(seg, r, Vector3(randf_range(0, 6), randf_range(-6, 6), randf_range(-22, -9)), rock, Vector3(1, randf_range(0.6, 1.0), 1))
		x += HIGHWAY_SEG
		i += 1
	return segs
