extends Node
## Главный узел: переключает экраны (заставка, выбор героя, уровень, итоги).

const SCREENS := {
	"title": preload("res://scripts/ui/title_screen.gd"),
	"options": preload("res://scripts/ui/options_screen.gd"),
	"select": preload("res://scripts/ui/select_screen.gd"),
	"level": preload("res://scripts/game/level.gd"),
	"result": preload("res://scripts/ui/result_screen.gd"),
}

var current: Node = null


func _ready() -> void:
	Game.main = self
	var args := OS.get_cmdline_user_args()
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
		Game.players = [{"device": 100, "hero": a, "bot": true}, {"device": 101, "hero": b, "bot": true}]
		if args.has("--three"):
			Pads.virtual[102] = {}
			Game.players.append({"device": 102, "hero": "B" if args.has("--v8-heroes") else "D", "bot": true})
		var lv := 3 if args.has("--level3") else (2 if args.has("--level2") else 1)
		show_screen("level", {"smoke": true, "boss": args.has("--boss"), "level": lv})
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
	var s: Node = SCREENS[screen].new()
	if s.has_method("setup"):
		s.setup(data)
	add_child(s)
	current = s
	Game.tune_scene(s)
