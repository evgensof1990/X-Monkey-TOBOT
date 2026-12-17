extends CanvasLayer
## Настройки: сложность, музыка, звуки, качество графики.

var idx := 0
var rows: VBoxContainer
var info: Label


var root: Control


func _ready() -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var bg := ColorRect.new()
	bg.color = Color("0b1030")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var title := UiKit.label("НАСТРОЙКИ", 72, Color("ffe14a"), 16)
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.size = Vector2(800, 100)
	title.position = Vector2(-400, 50)
	root.add_child(title)
	rows = UiKit.menu_list(["", "", "", "", "НАЗАД"])
	rows.custom_minimum_size = Vector2(700, 0)
	for c in rows.get_children():
		c.custom_minimum_size = Vector2(700, 56)
	rows.set_anchors_preset(Control.PRESET_CENTER)
	rows.position = Vector2(-350, -130)
	root.add_child(rows)
	info = UiKit.label("", 24, Color("c8d0e8"), 6)
	info.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	info.size = Vector2(1100, 120)
	info.position = Vector2(-550, -170)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD
	root.add_child(info)
	var hint := UiKit.label("Влево/вправо — изменить,  B или Esc — назад", 20, Color("8a96b8"), 6)
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.size = Vector2(1000, 30)
	hint.position = Vector2(-500, -40)
	root.add_child(hint)
	_refresh()


func _refresh() -> void:
	(rows.get_child(0) as Label).text = "Сложность:  < %s >" % Game.DIFF_NAMES[Game.difficulty]
	(rows.get_child(1) as Label).text = "Музыка:  < %s >" % ("ВКЛ" if Game.music_on else "ВЫКЛ")
	(rows.get_child(2) as Label).text = "Звуки:  < %s >" % ("ВКЛ" if Game.sound_on else "ВЫКЛ")
	(rows.get_child(3) as Label).text = "Графика:  < %s >" % Game.GFX_NAMES[Game.gfx]
	var d := Game.diff()
	var cont := "без ограничений" if int(d.continues) < 0 else str(d.continues)
	info.text = "Жизней: %d.  Продолжений: %s.  Обезьяны бьют %s." % [d.lives, cont,
		["слабо", "как обычно", "сильно"][Game.difficulty]]
	if idx == 3:
		info.text = ["Самая плавная игра: картинка попроще, без теней-затенений и отражений.",
			"Плавно и красиво. Подходит почти всем компьютерам.",
			"Все эффекты и отражения. Может подтормаживать на ноутбуке.",
			"Пробный режим для Искрограда: живой свет, туман, лужи. Нужна мощная видеокарта."][Game.gfx]
	UiKit.highlight(rows, idx)


func _change(dir: int) -> void:
	match idx:
		0:
			Game.difficulty = clampi(Game.difficulty + dir, 0, 2)
		1:
			Game.music_on = not Game.music_on
			if Game.music_on:
				Sfx.music("music_title")
			else:
				Sfx.stop_music()
		2:
			Game.sound_on = not Game.sound_on
		3:
			Game.gfx = clampi(Game.gfx + dir, 0, Game.GFX.size() - 1)
			Game.apply_gfx()
	Game.save_settings()
	Sfx.play("select", 0.0)
	_refresh()


func _physics_process(_dt: float) -> void:
	for d in Pads.devices():
		if Pads.just(d, "up"):
			idx = (idx + 4) % 5
			Sfx.play("select", 0.0)
			_refresh()
		elif Pads.just(d, "down"):
			idx = (idx + 1) % 5
			Sfx.play("select", 0.0)
			_refresh()
		elif Pads.just(d, "left") and idx < 4:
			_change(-1)
		elif Pads.just(d, "right") and idx < 4:
			_change(1)
	if Pads.any_just("back") != Pads.NONE or (idx == 4 and Pads.any_just("confirm") != Pads.NONE):
		Sfx.play("confirm", 0.0)
		Game.goto("title")
	elif idx < 4 and Pads.any_just("confirm") != Pads.NONE:
		_change(1)
