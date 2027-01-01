class_name TitleUi
extends Control
## Заставка: кто чем управляет и старт.

var play
var slots: Array = []
var bold: Font = load("res://assets/fonts/RussoOne-Regular.ttf")
var font: Font = load("res://assets/fonts/Exo2.ttf")
var _t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


func _physics_process(dt: float) -> void:
	if not visible:
		return
	_t += dt
	for d in Pads.devices():
		var ok: bool = Pads.just(d, "a") or Pads.just(d, "y")
		if ok and not slots.has(d) and slots.size() < 2:
			slots.append(d)
			Snd.ui("confirm", -4.0)
		elif (Pads.just(d, "start") or ok) and slots.has(d):
			Snd.ui("win", -8.0)
			play.start(slots.duplicate())
			return
		elif Pads.just(d, "b") and slots.has(d):
			slots.erase(d)
			Snd.ui("select", -4.0)
		if Pads.just(d, "rb"):
			Game.quality = (Game.quality + 1) % 3
			Game.save()
			play.apply_quality()
			Snd.ui("select", -4.0)
	queue_redraw()


func _draw() -> void:
	var S := size
	if S.y < 50.0:
		return
	# затемнение снизу и сверху, чтобы читались надписи
	var g := PackedColorArray([Color(0, 0.02, 0.05, 0.55), Color(0, 0.02, 0.05, 0.55), Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.0)])
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(S.x, 0), Vector2(S.x, S.y * 0.45), Vector2(0, S.y * 0.45)]), g)
	var g2 := PackedColorArray([Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.0), Color(0, 0.02, 0.05, 0.75), Color(0, 0.02, 0.05, 0.75)])
	draw_polygon(PackedVector2Array([Vector2(0, S.y * 0.5), Vector2(S.x, S.y * 0.5), S, Vector2(0, S.y)]), g2)
	var ts := int(S.y * 0.145)
	_c(bold, S.y * 0.24, "ТРАНСПОРТ", ts, Color.WHITE)
	_c(font, S.y * 0.30, "Езди, летай, плавай и устраивай проказы вдвоём", int(S.y * 0.032), Color(1, 0.93, 0.8))
	var w := minf(S.x * 0.36, 520.0)
	var h := S.y * 0.2
	for i in 2:
		var x := S.x * 0.5 + (i - 1) * (w + 24) + 12
		var r := Rect2(x, S.y * 0.64, w, h)
		var pc := Color(0.2, 0.5, 1.0) if i == 0 else Color(1.0, 0.33, 0.22)
		var on := i < slots.size()
		draw_rect(r, Color(pc.r * 0.35, pc.g * 0.35, pc.b * 0.35, 0.85) if on else Color(0.03, 0.05, 0.08, 0.7))
		draw_rect(Rect2(r.position, Vector2(6, h)), pc)
		draw_string(bold, r.position + Vector2(26, h * 0.34), "Игрок %d, %s половина" % [i + 1, "левая" if i == 0 else "правая"], HORIZONTAL_ALIGNMENT_LEFT, w - 36, int(h * 0.15), Color.WHITE)
		if on:
			draw_string(font, r.position + Vector2(26, h * 0.62), Pads.title(slots[i]), HORIZONTAL_ALIGNMENT_LEFT, w - 36, int(h * 0.15), Color(0.8, 1.0, 0.8))
		else:
			var a := 0.6 + 0.4 * sin(_t * 4.0)
			draw_string(font, r.position + Vector2(26, h * 0.58), "Нажми A на джойстике", HORIZONTAL_ALIGNMENT_LEFT, w - 36, int(h * 0.15), Color(1, 1, 1, a))
			draw_string(font, r.position + Vector2(26, h * 0.80), "или E / Enter на клавиатуре", HORIZONTAL_ALIGNMENT_LEFT, w - 36, int(h * 0.12), Color(1, 1, 1, 0.65))
	var s := "Подключите одного или двух игроков"
	if slots.size() > 0:
		s = "Ещё раз A (E / Enter) — поехали!" + ("  Или пусть подключится второй игрок" if slots.size() == 1 else "")
	_c(font, S.y * 0.905, s, int(S.y * 0.03), Color(1, 0.85, 0.4))
	_c(font, S.y * 0.955, "RB (V) — графика: " + ["быстрая", "красивая", "максимум"][Game.quality], int(S.y * 0.023), Color(1, 1, 1, 0.75))


func _c(f: Font, y: float, s: String, sz: int, c: Color) -> void:
	draw_string_outline(f, Vector2(0, y), s, HORIZONTAL_ALIGNMENT_CENTER, size.x, sz, maxi(4, sz / 12), Color(0, 0, 0, 0.5))
	draw_string(f, Vector2(0, y), s, HORIZONTAL_ALIGNMENT_CENTER, size.x, sz, c)
