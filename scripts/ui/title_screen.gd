extends Node3D
## Заставка: название игры, все герои на платформе и главное меню.
## Второй пункт — выбор уровня: стрелками влево/вправо листаем уровни 1–5.

const ITEMS := ["ИГРАТЬ", "УРОВЕНЬ", "НАСТРОЙКИ", "ВЫХОД"]
const LEVEL_NAMES := ["", "Космическая платформа", "Обезьянья шахта", "Огненная планета", "Звёздная погоня", "Ледяная Антарктида", "Город Искроград", "Подводный мир"]
const MAX_LEVEL := 7

var cam: Camera3D
var robots: Array = []
var list: VBoxContainer
var idx := 0
var t := 0.0
var pick_level := 2
var level_hint: Label


func _ready() -> void:
	Stage.build_space(self)
	Stage.build_platform(self, -14.0, 14.0)
	cam = Camera3D.new()
	cam.fov = 45.0
	add_child(cam)
	cam.current = true
	# герои в два ряда: передний и задний (со сдвигом, чтобы всех было видно)
	var n := Heroes.ORDER.size()
	var front := int(ceil(n / 2.0))
	for i in n:
		var r := Node3D.new()
		add_child(r)
		var d := Heroes.data(Heroes.ORDER[i])
		var parts := Models.build_robot(r, d)
		r.scale = Vector3.ONE * float(d.size)
		if i < front:
			r.position = Vector3((i - (front - 1) / 2.0) * 1.75, 0, 1.0)
		else:
			var j := i - front
			r.position = Vector3((j - (n - front - 1) / 2.0) * 1.75, 0, -1.2)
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
	var sub := UiKit.label("Тоботы против космических обезьян — 5 уровней", 30, Color("9fe0ff"), 8)
	sub.set_anchors_preset(Control.PRESET_CENTER_TOP)
	sub.size = Vector2(1000, 40)
	sub.position = Vector2(-500, 140)
	ui.add_child(sub)
	var panel := ColorRect.new()
	panel.color = Color(0.03, 0.03, 0.12, 0.6)
	panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	panel.position = Vector2(-230, -346)
	panel.size = Vector2(460, 296)
	ui.add_child(panel)
	list = UiKit.menu_list(ITEMS)
	list.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	list.position = Vector2(-200, -336)
	ui.add_child(list)
	var hint := UiKit.label("Джойстик: стик — выбор (влево/вправо — номер уровня), A — ОК.   Клавиатура: W/A/S/D и Enter", 20, Color("c8d0e8"), 6)
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.size = Vector2(1000, 30)
	hint.position = Vector2(-500, -36)
	ui.add_child(hint)
	level_hint = UiKit.label("", 22, Color("9fe0ff"), 6)
	level_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	level_hint.size = Vector2(800, 30)
	level_hint.position = Vector2(-400, -380)
	ui.add_child(level_hint)
	_update_level_item()
	UiKit.highlight(list, idx)
	Sfx.music("music_title")


func _update_level_item() -> void:
	(list.get_child(1) as Label).text = "УРОВЕНЬ  ◄ %d ►" % pick_level
	level_hint.text = LEVEL_NAMES[pick_level] if idx == 1 else ""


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
		elif idx == 1 and (Pads.just(d, "left") or Pads.just(d, "right")):
			pick_level = wrapi(pick_level + (1 if Pads.just(d, "right") else -1), 1, MAX_LEVEL + 1)
			Sfx.play("select", 0.0)
		_update_level_item()
	if Pads.any_just("confirm") != Pads.NONE:
		Sfx.play("confirm", 0.0)
		match idx:
			0:
				Game.start_level = 1
				Game.goto("select")
			1:
				Game.start_level = pick_level
				Game.goto("select")
			2:
				Game.goto("options")
			3:
				get_tree().quit()
