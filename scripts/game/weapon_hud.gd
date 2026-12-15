class_name WeaponHud
extends Control
## Иконка текущего оружия внизу экрана (раунды 6 и 7): картинка оружия, название,
## заряды, подсказка «RB — сменить», и значки бонусов (щит, ускорение, магнит).

var hero: Hero
var index := 0
var _t := 0.0
const W := 250.0
const H := 74.0


func setup(h: Hero, i: int) -> void:
	hero = h
	index = i
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(W, H)
	match i:
		0:
			set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
			position = Vector2(16, -H - 16)
		1:
			set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
			position = Vector2(-W - 16, -H - 16)
		_:
			set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
			position = Vector2(-W * 0.5, -H - 16)


func _process(dt: float) -> void:
	_t += dt
	queue_redraw()


func _draw() -> void:
	if hero == null or not is_instance_valid(hero) or hero.weapons == null:
		return
	var k := hero.weapons
	var pc: Color = [Color("ff4a5a"), Color("4aa8ff"), Color("5aff7a")][mini(index, 2)]
	draw_style_box(_box(Color(0.04, 0.03, 0.12, 0.78), pc), Rect2(Vector2.ZERO, Vector2(W, H)))
	var font := UiKit.title_font()
	var body: Font = get_theme_default_font()
	if k.cur == "":
		draw_string(body, Vector2(14, 30), "Нет оружия", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("9aa6bd"))
		draw_string(body, Vector2(14, 54), "Ищи светящиеся ящики!", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("9aa6bd"))
	else:
		var d: Dictionary = WeaponKit.DEFS[k.cur]
		var c: Color = d.col
		# кружок с иконкой
		draw_circle(Vector2(37, 37), 27, Color(c.r * 0.25, c.g * 0.25, c.b * 0.25, 0.95))
		draw_arc(Vector2(37, 37), 27, 0, TAU, 32, c, 3.0, true)
		_icon(k.cur, Vector2(37, 37), c)
		draw_string(font, Vector2(72, 30), String(d.short).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, 120, 22, c)
		var n := int(k.ammo.get(k.cur, 0))
		var txt := "∞" if n < 0 else str(n)
		var ac := Color.WHITE if n != 0 and (n < 0 or n > 3 or int(_t * 4) % 2 == 0) else Color("ff8a8a")
		draw_string(font, Vector2(W - 62, 32), txt, HORIZONTAL_ALIGNMENT_RIGHT, 50, 26, ac)
		var btn := "RT" if hero.device >= 0 else ("U" if hero.device == Pads.KB1 else "Num4")
		var sw := "RB" if hero.device >= 0 else ("Q" if hero.device == Pads.KB1 else "Num7")
		var hint := "%s — огонь" % btn
		if k.order.size() > 1:
			hint += ",  %s — сменить (%d)" % [sw, k.order.size()]
		draw_string(body, Vector2(72, 52), hint, HORIZONTAL_ALIGNMENT_LEFT, W - 80, 13, Color("c8d0e0"))
	# бонусы
	var x := 72.0
	for b in [["shield_t", "ЩИТ", Color("6ad8ff")], ["speed_t", "БЫСТРО", Color("ffe14a")], ["magnet_t", "МАГНИТ", Color("ff6a6a")]]:
		var t: float = hero.get(b[0])
		if t > 0.0:
			var s := "%s %d" % [b[1], int(ceil(t))]
			draw_string(body, Vector2(x, 68), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, b[2])
			x += 62.0


func _box(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(12)
	sb.border_color = Color(border, 0.8)
	sb.border_width_left = 5
	sb.border_width_bottom = 2
	return sb


## Простые картинки оружия линиями.
func _icon(id: String, c0: Vector2, col: Color) -> void:
	var w := Color.WHITE
	match id:
		"rocket", "torpedo":
			draw_rect(Rect2(c0 + Vector2(-14, -4), Vector2(22, 8)), w)
			draw_colored_polygon(PackedVector2Array([c0 + Vector2(8, -6), c0 + Vector2(17, 0), c0 + Vector2(8, 6)]), col)
			draw_colored_polygon(PackedVector2Array([c0 + Vector2(-14, -4), c0 + Vector2(-19, -10), c0 + Vector2(-10, -4)]), col)
			draw_colored_polygon(PackedVector2Array([c0 + Vector2(-14, 4), c0 + Vector2(-19, 10), c0 + Vector2(-10, 4)]), col)
		"blaster", "harpoon":
			draw_rect(Rect2(c0 + Vector2(-14, -5), Vector2(20, 9)), w)
			draw_rect(Rect2(c0 + Vector2(-10, 3), Vector2(6, 10)), w)
			draw_line(c0 + Vector2(6, -1), c0 + Vector2(18, -1), col, 4.0)
		"laser":
			draw_line(c0 + Vector2(-16, 0), c0 + Vector2(16, 0), col, 5.0)
			draw_line(c0 + Vector2(-16, 0), c0 + Vector2(16, 0), w, 2.0)
		"plasma":
			draw_circle(c0, 11, col)
			draw_circle(c0, 6, w)
		"freeze":
			for i in 3:
				var a := i * PI / 3.0
				draw_line(c0 - Vector2(cos(a), sin(a)) * 15, c0 + Vector2(cos(a), sin(a)) * 15, w, 3.0)
		"bubble":
			draw_arc(c0 + Vector2(-4, 2), 10, 0, TAU, 20, w, 2.5)
			draw_arc(c0 + Vector2(9, -8), 6, 0, TAU, 16, col, 2.5)
		"sonic":
			for i in 3:
				draw_arc(c0 + Vector2(-10, 0), 6 + i * 6, -0.8, 0.8, 12, w if i % 2 == 0 else col, 2.5)
		"shock":
			draw_polyline(PackedVector2Array([c0 + Vector2(4, -16), c0 + Vector2(-6, 0), c0 + Vector2(4, 0), c0 + Vector2(-4, 16)]), w, 3.0)
		"hose":
			for i in 5:
				draw_circle(c0 + Vector2(-12 + i * 6, sin(i * 1.3 + _t * 8.0) * 3.0), 3.0, col)
