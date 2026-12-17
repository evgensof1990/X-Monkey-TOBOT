extends Node
## Главный узел: переключает экраны (заставка, выбор героя, уровень, итоги).

const SCREENS := {
	"title": preload("res://scripts/ui/title_screen.gd"),
	"options": preload("res://scripts/ui/options_screen.gd"),
	"select": preload("res://scripts/ui/select_screen.gd"),
	"level": preload("res://scripts/game/level.gd"),
	"result": preload("res://scripts/ui/result_screen.gd"),
}

const SpaceLevelScript := preload("res://scripts/game/space_level.gd")
const IceLevelScript := preload("res://scripts/game/ice_level.gd")
const CityLevelScript := preload("res://scripts/game/city_level.gd")
const SeaLevelScript := preload("res://scripts/game/sea_level.gd")

var current: Node = null


func _ready() -> void:
	Game.main = self
	var args := OS.get_cmdline_user_args()
	_setup_shots(args)
	# --gfx=3 — запустить с выбранным качеством графики (0..3), не меняя настройки
	for ag in args:
		if String(ag).begins_with("--gfx="):
			Game.gfx = clampi(int(String(ag).substr(6)), 0, Game.GFX.size() - 1)
			Game.apply_gfx()
	if args.has("--smoke"):
		# Автотест: два героя-бота сразу на уровне.
		Pads.virtual[100] = {}
		Pads.virtual[101] = {}
		var a := "Z" if args.has("--level2") else "T"
		var b := "Pi" if args.has("--level2") else "Y"
		if args.has("--new-heroes"):
			a = "W"
			b = "H"
		if args.has("--v8-heroes"):
			a = "P"
			b = "L"
		if args.has("--train"):
			a = "E"
		if args.has("--new-hero"):
			a = "S"
		if args.has("--twins"):
			a = "TW"
		if args.has("--hero-a"):
			a = "A"
		Game.players = [{"device": 100, "hero": a, "bot": true}, {"device": 101, "hero": b, "bot": true}]
		if args.has("--three"):
			Pads.virtual[102] = {}
			Game.players.append({"device": 102, "hero": "B" if args.has("--v8-heroes") else "D", "bot": true})
		var lv := 3 if args.has("--level3") else (2 if args.has("--level2") else 1)
		if args.has("--level4"):
			lv = 4
		if args.has("--level5"):
			lv = 5
		if args.has("--level6"):
			lv = 6
		if args.has("--level7"):
			lv = 7
		var wv := 0
		for a2 in args:
			if String(a2).begins_with("--wave="):
				wv = int(String(a2).substr(7))
		show_screen("level", {"smoke": true, "boss": args.has("--boss"), "level": lv, "wave": wv})
		# --giant: через 3 секунды тоботы сами соединяются в большого тобота (проверка интеграции)
		if args.has("--giant"):
			get_tree().create_timer(3.0).timeout.connect(func():
				if current and current.has_method("_combine") and current.giant == null:
					current._combine(current.heroes.filter(func(h): return h.is_active())))
	elif args.has("--options"):
		show_screen("options")
	elif args.has("--select"):
		show_screen("select")
	else:
		show_screen("title")


func show_screen(screen: String, data: Dictionary = {}) -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	if current:
		current.queue_free()
		current = null
	var s: Node
	if screen == "level" and int(data.get("level", 1)) == 4:
		s = SpaceLevelScript.new()
	elif screen == "level" and int(data.get("level", 1)) == 5:
		s = IceLevelScript.new()
	elif screen == "level" and int(data.get("level", 1)) == 6:
		s = CityLevelScript.new()
	elif screen == "level" and int(data.get("level", 1)) == 7:
		s = SeaLevelScript.new()
	else:
		s = SCREENS[screen].new()
	if s.has_method("setup"):
		s.setup(data)
	add_child(s)
	current = s
	Game.tune_scene(s)


## Для проверки картинки: --shot=10,20 — сохранить кадры на 10-й и 20-й секунде в /tmp/shot_<сек>.png
func _setup_shots(args: PackedStringArray) -> void:
	for a3 in args:
		if String(a3).begins_with("--shot="):
			for sec in String(a3).substr(7).split(","):
				var t := float(sec)
				get_tree().create_timer(t, true, false, true).timeout.connect(func():
					get_viewport().get_texture().get_image().save_png("/tmp/shot_%d.png" % int(t))
					print("SHOT ", t))
