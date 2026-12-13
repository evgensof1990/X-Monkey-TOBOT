extends Node3D
## Заставка: название игры, четыре героя на платформе и главное меню.

const ITEMS := ["ИГРАТЬ", "УРОВЕНЬ 2", "УРОВЕНЬ 3", "НАСТРОЙКИ", "ВЫХОД"]

var cam: Camera3D
var robots: Array = []
var list: VBoxContainer
var idx := 0
var t := 0.0


func _ready() -> void:
	Stage.build_space(self)
	Stage.build_platform(self, -14.0, 14.0)
	cam = Camera3D.new()
	cam.fov = 45.0
	add_child(cam)
	cam.current = true
	for i in Heroes.ORDER.size():
		var r := Node3D.new()
		add_child(r)
		var d := Heroes.data(Heroes.ORDER[i])
		var parts := Models.build_robot(r, d)
		r.scale = Vector3.ONE * float(d.size)
		r.position = Vector3(-6.3 + i * 1.8, 0, 0.5)
		robots.append({"node": r, "parts": parts})
	# Пара злобных мартышек сбоку
	for i in 2:
		var m := Node3D.new()
		add_child(m)
		var mp := Models.build_monkey(m, "small")
		m.position = Vector3(8.1 + i * 1.3, 0, -1.0 + i)
		m.rotation.y = -0.9
		robots.append({"node": m, "parts": mp, "ape": true})

	var ui := CanvasLayer.new()
	add_child(ui)
	var title := UiKit.label("X-MONKEY & TOBOT", 92, Color("ffe14a"), 22)
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.size = Vector2(1200, 130)
	title.position = Vector2(-600, 20)
	ui.add_child(title)
	var sub := UiKit.label("Битва на космической платформе", 30, Color("9fe0ff"), 8)
	sub.set_anchors_preset(Control.PRESET_CENTER_TOP)
	sub.size = Vector2(1000, 40)
	sub.position = Vector2(-500, 140)
	ui.add_child(sub)
	var panel := ColorRect.new()
	panel.color = Color(0.03, 0.03, 0.12, 0.6)
	panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	panel.position = Vector2(-230, -300)
	panel.size = Vector2(460, 258)
	ui.add_child(panel)
	list = UiKit.menu_list(ITEMS)
	list.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	list.position = Vector2(-200, -290)
	ui.add_child(list)
	var hint := UiKit.label("Джойстик: стик — выбор, A — ОК.   Клавиатура: W/S и Enter", 20, Color("c8d0e8"), 6)
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.size = Vector2(1000, 30)
	hint.position = Vector2(-500, -36)
	ui.add_child(hint)
	UiKit.highlight(list, idx)
	Sfx.music("music_title")


func _process(dt: float) -> void:
	t += dt
	cam.position = Vector3(sin(t * 0.15) * 2.0, 1.6, 11.5)
	cam.look_at(Vector3(0, 0.6, 0), Vector3.UP)
	for i in robots.size():
		var r: Dictionary = robots[i]
		var ape := bool(r.get("ape", false))
		Models.pose(r.parts, "idle" if (i + int(t / 3.0)) % 4 != 0 or ape else "cheer", t + i, 0.0, ape)


func _physics_process(_dt: float) -> void:
	for d in Pads.devices():
		if Pads.just(d, "up"):
			idx = (idx + ITEMS.size() - 1) % ITEMS.size()
			Sfx.play("select", 0.0)
			UiKit.highlight(list, idx)
		elif Pads.just(d, "down"):
			idx = (idx + 1) % ITEMS.size()
			Sfx.play("select", 0.0)
			UiKit.highlight(list, idx)
	if Pads.any_just("confirm") != Pads.NONE:
		Sfx.play("confirm", 0.0)
		match idx:
			0:
				Game.start_level = 1
				Game.goto("select")
			1:
				Game.start_level = 2
				Game.goto("select")
			2:
				Game.start_level = 3
				Game.goto("select")
			3:
				Game.goto("options")
			4:
				get_tree().quit()
