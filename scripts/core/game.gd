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

var difficulty := 0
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


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("game", "difficulty", difficulty)
	cfg.set_value("audio", "music", music_on)
	cfg.set_value("audio", "sound", sound_on)
	cfg.save(SETTINGS_PATH)
