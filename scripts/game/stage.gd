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


static func build_space(parent: Node3D) -> void:
	var env := make_env(Color("070a1c"), Color("8090c0"), 0.5, Color("1a2a6a"), Color("6a4ab0"))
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


# ---------------------------------------------------------------- УРОВЕНЬ 2

## Свет и фон для шахты на астероиде: тёплый оранжево-фиолетовый.
static func build_mine_env(parent: Node3D) -> void:
	var env := make_env(Color("120a1c"), Color("a07a9a"), 0.48, Color("3a1a4a"), Color("a0603a"))
	env.fog_enabled = true
	env.fog_light_color = Color("3a2040")
	env.fog_density = 0.008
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
	_stars(parent)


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
