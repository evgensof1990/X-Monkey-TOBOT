class_name UiKit
## Общие элементы интерфейса: надписи и списки меню.


## Шрифты: основной — Exo 2 (жирный), для крупных надписей — Exo 2 Black Italic.
static var _title_font: Font


static func title_font() -> Font:
	if _title_font == null:
		_title_font = load("res://assets/fonts/exo2_title.tres")
	return _title_font


static func label(text: String, size: int = 32, color: Color = Color.WHITE, outline: int = 10) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	if size >= 40:
		# крупные надписи: наклонный «спортивный» шрифт и мягкая тень
		l.add_theme_font_override("font", title_font())
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
		l.add_theme_constant_override("shadow_offset_x", 0)
		l.add_theme_constant_override("shadow_offset_y", maxi(3, size / 14))
		l.add_theme_constant_override("shadow_outline_size", outline + 2)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color("120a26"))
	l.add_theme_constant_override("outline_size", outline)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


static func menu_list(items: Array) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(400, 0)
	v.add_theme_constant_override("separation", 14)
	for it in items:
		var l := label(String(it), 40)
		l.custom_minimum_size = Vector2(400, 56)
		v.add_child(l)
	return v


static func highlight(list: Container, idx: int) -> void:
	for i in list.get_child_count():
		var l: Label = list.get_child(i)
		var on := i == idx
		l.add_theme_color_override("font_color", Color("ffe14a") if on else Color("c8d0e8"))
		l.scale = Vector2.ONE * (1.12 if on else 1.0)
		l.pivot_offset = l.size / 2


static func rect(color: Color, pos: Vector2, size: Vector2) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.position = pos
	r.size = size
	return r
