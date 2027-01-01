extends Node
## Общее состояние: настройки, число игроков, устройства, счёт проказ.

var players := 2
var devs := [-1, -2]                 # устройство каждого игрока (см. Pads)
var quality := 1                     # 0 быстро, 1 красиво, 2 максимум
var music_on := true
var invert := false                  # самолёт: стик на себя — вверх
var world                            # сцена игры (scripts/play.gd)
var args := {}


func _ready() -> void:
	get_window().title = "Транспорт"
	# шрифт ставим здесь, а не в настройках проекта: иначе первый импорт в Godot падает
	var fnt: Font = load("res://assets/fonts/Exo2.ttf")
	ThemeDB.get_default_theme().default_font = fnt
	ThemeDB.fallback_font = fnt
	var f := ConfigFile.new()
	if f.load("user://settings.cfg") == OK:
		quality = clampi(int(f.get_value("s", "quality", 1)), 0, 2)
		music_on = bool(f.get_value("s", "music", true))
		invert = bool(f.get_value("s", "invert", false))
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if args.has("gfx"):
		quality = clampi(int(args.gfx), 0, 2)


func save() -> void:
	var f := ConfigFile.new()
	f.set_value("s", "quality", quality)
	f.set_value("s", "music", music_on)
	f.set_value("s", "invert", invert)
	f.save("user://settings.cfg")
