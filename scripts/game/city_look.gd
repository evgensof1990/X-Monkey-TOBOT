class_name CityLook
extends RefCounted
## Свет, небо и «атмосфера» Искрограда (раунд 6). Обычный режим — ясный день;
## режим графики «Максимум» — закат после дождя со всеми дорогими эффектами Godot.


static func setup(parent: Node3D, max_gfx: bool) -> void:
	if max_gfx:
		_evening(parent)
	else:
		_day(parent)


static func _day(parent: Node3D) -> void:
	# чистый ясный город: без дымки и тумана, яркое небо
	var env := Stage.make_env(Color("4f8fd8"), Color("a9d2f5"), 0.55, Color("6f9ccc"), Color("e2e8ec"))
	env.background_mode = Environment.BG_SKY
	env.fog_enabled = false
	env.glow_intensity = 0.35
	env.adjustment_enabled = false
	var we := WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)
	var sun := Stage.make_sun(parent, Vector3(deg_to_rad(-48), deg_to_rad(-30), 0), 1.35, Color("fff4e0"))
	sun.light_energy = 1.3
	sun.directional_shadow_max_distance = 60.0


## Режим «Максимум»: Искроград на закате после дождя. Низкое тёплое солнце и длинные тени,
## глобальное освещение (SDFGI: свет отражается от стен и асфальта), объёмный туман
## с лучами солнца между домами, лужи-зеркала (SSR), горящие окна и фонари, мягкое свечение.
static func _evening(parent: Node3D) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/city_sky.gdshader")
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_512
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.0
	env.ambient_light_sky_contribution = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.15
	env.tonemap_white = 8.0
	# глобальное освещение: тёплый свет солнца отражается от стен на улицы
	env.sdfgi_enabled = true
	env.sdfgi_use_occlusion = true
	env.sdfgi_read_sky_light = true
	env.sdfgi_cascades = 4
	env.sdfgi_min_cell_size = 0.25
	env.sdfgi_energy = 1.1
	env.sdfgi_bounce_feedback = 0.5
	env.sdfgi_normal_bias = 1.1
	# отражения в лужах и на мокром асфальте
	env.ssr_enabled = true
	env.ssr_max_steps = 96
	env.ssr_fade_in = 0.1
	env.ssr_fade_out = 1.5
	env.ssr_depth_tolerance = 0.3
	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.2
	env.ssao_power = 1.5
	env.ssao_detail = 0.8
	env.ssil_enabled = true
	env.ssil_radius = 4.0
	env.ssil_intensity = 0.8
	# объёмный туман: золотая дымка, лучи солнца между домами, конусы света фонарей
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.006
	env.volumetric_fog_albedo = Color("ffe2c4")
	env.volumetric_fog_emission = Color("2a2440")
	env.volumetric_fog_emission_energy = 0.15
	env.volumetric_fog_anisotropy = 0.65
	env.volumetric_fog_length = 140.0
	env.volumetric_fog_detail_spread = 1.6
	env.volumetric_fog_gi_inject = 0.6
	env.volumetric_fog_sky_affect = 0.25
	env.volumetric_fog_temporal_reprojection_enabled = true
	# дальняя воздушная перспектива
	env.fog_enabled = true
	env.fog_light_color = Color("c88a6a")
	env.fog_density = 0.0012
	env.fog_aerial_perspective = 0.6
	env.fog_sky_affect = 0.0
	env.glow_enabled = true
	env.glow_normalized = true
	env.glow_intensity = 0.9
	env.glow_strength = 1.1
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.set_glow_level(0, 0.0)
	env.set_glow_level(1, 0.6)
	env.set_glow_level(2, 1.0)
	env.set_glow_level(3, 0.8)
	env.set_glow_level(4, 0.6)
	env.set_glow_level(5, 0.4)
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.1
	env.adjustment_saturation = 1.12
	var we := WorldEnvironment.new()
	we.environment = env
	# лёгкое размытие самого дальнего плана — как в кино
	var ca := CameraAttributesPractical.new()
	ca.dof_blur_far_enabled = true
	ca.dof_blur_far_distance = 120.0
	ca.dof_blur_far_transition = 40.0
	ca.dof_blur_amount = 0.04
	we.camera_attributes = ca
	parent.add_child(we)
	# низкое закатное солнце: длинные тени через всю улицу
	var sun := Stage.make_sun(parent, Vector3(deg_to_rad(-34), deg_to_rad(-38), 0), 2.8, Color("ffbe82"))
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY
	sun.light_angular_distance = 0.8
	sun.shadow_blur = 0.8
	sun.light_volumetric_fog_energy = 1.6
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_max_distance = 90.0
	sun.shadow_normal_bias = 1.2
	# холодный «свет неба» с другой стороны — контраст тёплого и синего
	var fill := DirectionalLight3D.new()
	fill.rotation = Vector3(deg_to_rad(-55), deg_to_rad(150), 0)
	fill.light_color = Color("7a9ad8")
	fill.light_energy = 0.35
	fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	fill.light_volumetric_fog_energy = 0.0
	parent.add_child(fill)
