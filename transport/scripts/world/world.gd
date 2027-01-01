class_name World
extends Node3D
## Весь мир: рельеф, город, природа, вода, небо и солнце.

const SUN := Vector3(0.62, 0.40, 0.66)

var terrain: Terrain
var city: City
var infra: Infra
var nature: Nature
var water: Water
var env: Environment
var sun: DirectionalLight3D


func build(players: int) -> void:
	terrain = Terrain.new()
	add_child(terrain)
	terrain.build()
	city = City.new()
	add_child(city)
	city.build()
	infra = Infra.new()
	add_child(infra)
	infra.build()
	nature = Nature.new()
	add_child(nature)
	nature.build(city.tree_spots)
	water = Water.new()
	add_child(water)
	water.build(players)
	_light()


func _light() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/sky.gdshader")
	sm.set_shader_parameter("sun_dir", SUN)
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0
	env.ambient_light_energy = 0.85
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.95
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.15
	env.fog_enabled = true
	env.fog_light_color = Color(0.80, 0.70, 0.62)
	env.fog_light_energy = 0.75
	env.fog_sun_scatter = 0.35
	env.fog_density = 0.0009
	env.fog_aerial_perspective = 0.55
	env.fog_sky_affect = 0.15
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.82, 0.60)
	sun.light_energy = 2.3
	sun.light_angular_distance = 0.6     # мягкие тени: чем дальше от предмета, тем размытее
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 260.0
	sun.directional_shadow_split_1 = 0.06
	sun.directional_shadow_split_2 = 0.17
	sun.directional_shadow_split_3 = 0.42
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.4
	sun.look_at_from_position(SUN * 100.0, Vector3.ZERO)
	add_child(sun)
	apply_quality()


func apply_quality() -> void:
	var q: int = Game.quality
	env.ssao_enabled = q >= 1
	env.ssao_radius = 1.6
	env.ssao_intensity = 2.2
	env.ssil_enabled = q >= 2
	env.volumetric_fog_enabled = q >= 1
	env.volumetric_fog_density = 0.0035
	env.volumetric_fog_albedo = Color(1.0, 0.92, 0.84)
	env.volumetric_fog_anisotropy = 0.65
	env.volumetric_fog_length = 180.0
	env.volumetric_fog_ambient_inject = 0.15
	env.volumetric_fog_sky_affect = 0.0
	env.ssr_enabled = q >= 2
	env.ssr_max_steps = 48
	sun.light_angular_distance = 0.6 if q >= 1 else 0.0
	sun.directional_shadow_max_distance = [140.0, 220.0, 300.0][q]
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 8192][q], true)
