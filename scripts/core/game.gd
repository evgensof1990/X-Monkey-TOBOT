extends Node
## Глобальное состояние игры: сложность, выбранные игроки, настройки.
## Доступно из любого скрипта как `Game`.

const DIFF_NAMES := ["Лёгкая", "Обычная", "Трудная"]

## Параметры сложности. 0 — лёгкая (по умолчанию, щадящая для ребёнка).
const DIFFS := [
	{"lives": 5, "enemy_dmg": 0.5, "enemy_hp": 0.8, "aggr": 0.6, "super_regen": 6.0, "continues": -1, "max_attackers": 1, "boss_hp": 0.7},
	{"lives": 3, "enemy_dmg": 1.0, "enemy_hp": 1.0, "aggr": 1.0, "super_regen": 2.5, "continues": 3, "max_attackers": 2, "boss_hp": 1.0},
	{"lives": 2, "enemy_dmg": 1.5, "enemy_hp": 1.3, "aggr": 1.4, "super_regen": 1.0, "continues": 1, "max_attackers": 3, "boss_hp": 1.3},
]

const SETTINGS_PATH := "user://settings.cfg"

## Качество графики. На экранах Retina игра рисует очень много точек,
## поэтому «Обычная» рисует 3D чуть меньше и растягивает через FSR — почти незаметно,
## зато в разы легче для видеокарты. «Быстрая» — для самых слабых компьютеров.
## «Максимум» — пробный режим для города: глобальное освещение (SDFGI), объёмный туман
## с лучами солнца, мокрый асфальт с лужами-зеркалами, настоящий свет фонарей.
const GFX_NAMES := ["Быстрая", "Обычная", "Красивая", "Максимум"]
const GFX := [
	{"scale": 0.6, "msaa": 0, "ssao": false, "ssil": false, "ssr": false, "glow": true, "shadow_q": 0, "shadow_size": 2048},
	{"scale": 0.77, "msaa": 0, "ssao": true, "ssil": false, "ssr": false, "glow": true, "shadow_q": 1, "shadow_size": 4096},
	{"scale": 1.0, "msaa": 2, "ssao": true, "ssil": true, "ssr": true, "glow": true, "shadow_q": 3, "shadow_size": 4096},
	{"scale": 1.0, "msaa": 4, "ssao": true, "ssil": true, "ssr": true, "glow": true, "shadow_q": 5, "shadow_size": 8192, "max": true, "taa": true},
]
const GFX_MAX := 3

var difficulty := 0
var gfx := 1
var music_on := true
var sound_on := true

## Игроки в текущей игре: [{"device": int, "hero": "T"}]
var players: Array = []
## С какого уровня начать (1 или 2).
var start_level := 1
## Итог последней игры для экрана результатов.
var last_result := {}

var main: Node = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()
	apply_gfx()


func diff() -> Dictionary:
	return DIFFS[difficulty]


func goto(screen: String, data: Dictionary = {}) -> void:
	if main:
		main.call_deferred("show_screen", screen, data)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		difficulty = clampi(int(cfg.get_value("game", "difficulty", 0)), 0, 2)
		music_on = bool(cfg.get_value("audio", "music", true))
		sound_on = bool(cfg.get_value("audio", "sound", true))
		gfx = clampi(int(cfg.get_value("video", "gfx", 1)), 0, GFX.size() - 1)


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("game", "difficulty", difficulty)
	cfg.set_value("audio", "music", music_on)
	cfg.set_value("audio", "sound", sound_on)
	cfg.set_value("video", "gfx", gfx)
	cfg.save(SETTINGS_PATH)


## Применяет качество графики к окну: размер 3D-картинки, сглаживание, тени.
func apply_gfx() -> void:
	var g: Dictionary = GFX[gfx]
	var vp := get_viewport()
	if vp == null:
		return
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if float(g.scale) < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = float(g.scale)
	vp.msaa_3d = Viewport.MSAA_4X if int(g.msaa) >= 4 else (Viewport.MSAA_2X if int(g.msaa) >= 2 else Viewport.MSAA_DISABLED)
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	# TAA сглаживает «искры» мелкого рельефа и шум тумана/SDFGI
	vp.use_taa = bool(g.get("taa", false))
	RenderingServer.directional_soft_shadow_filter_set_quality(int(g.shadow_q))
	RenderingServer.directional_shadow_atlas_set_size(int(g.shadow_size), true)
	if g.get("max", false):
		# объёмный туман точнее (лучи между домами не «ступеньками»), больше лучей у SDFGI
		RenderingServer.environment_set_volumetric_fog_volume_size(160, 128)
		RenderingServer.environment_set_volumetric_fog_filter_active(true)
		RenderingServer.environment_set_sdfgi_ray_count(RenderingServer.ENV_SDFGI_RAY_COUNT_96)
		RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_HIGH, true, 0.5, 2, 50, 300)
		RenderingServer.environment_set_ssr_roughness_quality(RenderingServer.ENV_SSR_ROUGHNESS_QUALITY_HIGH)


## Включён ли режим «Максимум».
func gfx_max() -> bool:
	return bool(GFX[gfx].get("max", false))


## Подстраивает «дорогие» эффекты окружения (отражения, затенение) под качество.
func tune_env(env: Environment) -> void:
	var g: Dictionary = GFX[gfx]
	env.ssao_enabled = bool(g.ssao) and env.ssao_enabled
	env.ssil_enabled = bool(g.ssil) and env.ssil_enabled
	env.ssr_enabled = bool(g.ssr) and env.ssr_enabled
	env.glow_enabled = bool(g.glow) and env.glow_enabled


## Пройтись по сцене и подстроить все окружения.
func tune_scene(root: Node) -> void:
	for n in root.find_children("*", "WorldEnvironment", true, false):
		var we := n as WorldEnvironment
		if we.environment:
			tune_env(we.environment)
