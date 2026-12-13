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
		Game.players = [{"device": 100, "hero": "T", "bot": true}, {"device": 101, "hero": "Y", "bot": true}]
		show_screen("level", {"smoke": true, "boss": args.has("--boss")})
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
