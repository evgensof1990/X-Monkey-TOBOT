class_name PauseUi
extends Control
## Пауза: список проказ и настройки.

var play
var dev := -1
var sel := 0
var bold: Font = load("res://assets/fonts/RussoOne-Regular.ttf")
var font: Font = load("res://assets/fonts/Exo2.ttf")
var _rep := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	visible = false


func open(d: int) -> void:
	dev = d
	sel = 0
	visible = true
	_rep = 0.3
	get_tree().paused = true


func items() -> Array:
	return ["Продолжить", "Графика: " + ["быстрая", "красивая", "максимум"][Game.quality], "Музыка: " + ("есть" if Game.music_on else "нет"),
		"Самолёт: " + ("стик на себя — вверх" if Game.invert else "стик вверх — вверх"), "Вернуть меня на парковку", "Выйти из игры"]


func _physics_process(dt: float) -> void:
	if not visible:
		return
	_rep -= dt
	var m: Vector2 = Pads.state(dev).move
	if absf(m.y) < 0.4:
		_rep = minf(_rep, 0.0)
	elif _rep <= 0.0:
		_rep = 0.22
		sel = posmod(sel + int(signf(m.y)), items().size())
		Snd.ui("select", -6.0)
	if Pads.just(dev, "start") or Pads.just(dev, "b"):
		_close()
	elif Pads.just(dev, "a") or Pads.just(dev, "y"):
		Snd.ui("confirm", -4.0)
		match sel:
			0: _close()
			1:
				Game.quality = (Game.quality + 1) % 3
				play.apply_quality()
			2:
				Game.music_on = not Game.music_on
				Snd.music("music_level6")
			3: Game.invert = not Game.invert
			4:
				for p in play.players:
					if p.dev == dev:
						if p.ride:
							p.leave()
						p.chute = false
						p._close_chute()
						p.global_position = play.SPAWN[p.idx]
						p.velocity = Vector3.ZERO
				_close()
			5: get_tree().quit()
		Game.save()
	queue_redraw()


func _close() -> void:
	visible = false
	get_tree().paused = false


func _draw() -> void:
	var S := size
	draw_rect(Rect2(Vector2.ZERO, S), Color(0.01, 0.02, 0.04, 0.78))
	draw_string(bold, Vector2(S.x * 0.06, S.y * 0.14), "ПАУЗА", HORIZONTAL_ALIGNMENT_LEFT, -1, int(S.y * 0.07), Color.WHITE)
	var l := items()
	for i in l.size():
		var y := S.y * 0.25 + i * S.y * 0.07
		if i == sel:
			draw_rect(Rect2(S.x * 0.05, y - S.y * 0.042, S.x * 0.34, S.y * 0.06), Color(1, 0.75, 0.2, 0.9))
		draw_string(font, Vector2(S.x * 0.065, y), l[i], HORIZONTAL_ALIGNMENT_LEFT, -1, int(S.y * 0.031), Color(0.05, 0.05, 0.05) if i == sel else Color.WHITE)
	draw_string(bold, Vector2(S.x * 0.45, S.y * 0.12), "Проказы", HORIZONTAL_ALIGNMENT_LEFT, -1, int(S.y * 0.045), Color(1, 0.85, 0.4))
	var i := 0
	for id in play.PRANKS:
		var y := S.y * 0.175 + i * S.y * 0.045
		for p in play.players:
			var c := Vector2(S.x * 0.455 + p.idx * S.y * 0.03, y - S.y * 0.009)
			draw_circle(c, S.y * 0.010, p.color() if p.done.has(id) else Color(1, 1, 1, 0.15))
		draw_string(bold, Vector2(S.x * 0.50, y), play.PRANKS[id][0], HORIZONTAL_ALIGNMENT_LEFT, S.x * 0.17, int(S.y * 0.020), Color.WHITE)
		draw_string(font, Vector2(S.x * 0.67, y), play.PRANKS[id][1], HORIZONTAL_ALIGNMENT_LEFT, S.x * 0.32, int(S.y * 0.019), Color(1, 1, 1, 0.72))
		i += 1
