extends Node3D
## Итоги: победа или поражение, очки, возврат в меню.

var t := 0.0
var bots: Array = []


func _ready() -> void:
	var res: Dictionary = Game.last_result
	var won := bool(res.get("won", false))
	Stage.build_space(self)
	Stage.build_platform(self, -14.0, 14.0)
	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	cam.position = Vector3(0, 2.4, 8.0)
	cam.look_at(Vector3(0, 1.2, 0), Vector3.UP)
	var heroes: Array = res.get("heroes", [])
	for i in heroes.size():
		var r := Node3D.new()
		add_child(r)
		r.position = Vector3((i - (heroes.size() - 1) / 2.0) * 2.8, 0, 0)
		var parts := Models.build_robot(r, Heroes.data(String(heroes[i].hero)))
		bots.append(parts)
	if won:
		var m := Node3D.new()
		add_child(m)
		var mp := Models.build_monkey(m, "small")
		m.position = Vector3(4.5, 0, -1)
		m.rotation = Vector3(0, -0.8, 0)
		Models.pose(mp, "down", 0.0)
	var ui := CanvasLayer.new()
	add_child(ui)
	var title := UiKit.label("ПОБЕДА!" if won else "ИГРА ОКОНЧЕНА", 96, Color("ffe14a") if won else Color("ff6a6a"), 20)
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.size = Vector2(1000, 130)
	title.position = Vector2(-500, 30)
	ui.add_child(title)
	var lv := int(res.get("level", 1))
	var txt := "Обезьяны оказались сильнее. Попробуйте ещё раз!"
	if won and lv == 1:
		txt = "Уровень 1 пройден! Король Мартышек побеждён.\nДальше — Обезьянья шахта!"
	elif won and lv == 2:
		txt = "Уровень 2 пройден! Адмирал Бабуин побеждён.\nДальше — Огненная планета!"
	elif won and lv == 3:
		txt = "Уровень 3 пройден! Лавовый Владыка остыл и рассыпался.\nДальше — в космос, за обезьяньим флагманом!"
	elif won and lv == 4:
		txt = "Уровень 4 пройден! Флагман Генерала Горилла взорван.\nНо Король Мартышек бежал в Антарктиду..."
	elif won and lv == 5:
		txt = "Уровень 5 пройден! Ледяной Император повержен.\nНо в городе Искрограде объявилась банда и чудовище..."
	elif won and lv == 6:
		txt = "Раунд 6 пройден! Громозавр убежал обратно в залив.\nДальше — Подводный мир и самый древний монстр!"
	elif won:
		txt = "ИГРА ПРОЙДЕНА! Древний Глубинный Царь побеждён, океан спасён.\nТоботы — настоящие герои!"
	var sub := UiKit.label("%s\nОЧКИ: %d" % [txt, int(res.get("score", 0))], 32, Color.WHITE, 8)
	sub.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	sub.size = Vector2(1100, 160)
	sub.position = Vector2(-550, -230)
	ui.add_child(sub)
	var hint := UiKit.label("Нажми A — уровень %d!" % (lv + 1) if won and lv < 7 else "Нажми A, чтобы вернуться в меню", 24, Color("9fe0ff"), 6)
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.size = Vector2(1000, 40)
	hint.position = Vector2(-500, -60)
	ui.add_child(hint)
	Sfx.music("music_title")


func _process(dt: float) -> void:
	t += dt
	var won := bool(Game.last_result.get("won", false))
	for i in bots.size():
		Models.pose(bots[i], "cheer" if won else "idle", t + i * 0.3)


func _physics_process(_dt: float) -> void:
	if t > 1.0 and Pads.any_just("confirm") != Pads.NONE:
		Sfx.play("confirm", 0.0)
		var res: Dictionary = Game.last_result
		var lv := int(res.get("level", 1))
		if bool(res.get("won", false)) and lv < 7:
			# Те же герои идут на следующий уровень, очки сохраняются
			for i in Game.players.size():
				if i < (res.heroes as Array).size():
					Game.players[i]["score"] = int(res.heroes[i].score)
			Game.goto("level", {"level": lv + 1})
		else:
			Game.goto("title")
