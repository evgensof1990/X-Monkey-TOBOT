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
