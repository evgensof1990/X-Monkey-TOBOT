class_name MiniMap
extends Control
## Мини-карта в углу экрана (раунды 6 и 7): улицы, тоботы (цветные кружки), задание
## (мигающая жёлтая звезда), оружие и бонусы (маленькие ромбики), враги рядом (красные точки).
## Уровень сам говорит, что рисовать, через функцию map_info().

var level: Node
var world := Rect2(0, 0, 148, 148)   # какая часть мира помещается на карту
var px := 190.0
var _t := 0.0
var _redraw_t := 0.0
var draw_city := true


func setup(lv: Node, w: Rect2, size_px: float) -> void:
	level = lv
	world = w
	px = size_px
	size = Vector2(px, px + 22)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(dt: float) -> void:
	_t += dt
	_redraw_t -= dt
	if _redraw_t <= 0.0:
		_redraw_t = 0.08
		queue_redraw()


func to_map(p: Vector3) -> Vector2:
	return Vector2((p.x - world.position.x) / world.size.x * px, (p.z - world.position.y) / world.size.y * px)


func _draw() -> void:
	draw_rect(Rect2(-4, -4, px + 8, px + 8), Color(0.02, 0.02, 0.08, 0.8))
	var info: Dictionary = level.map_info() if level.has_method("map_info") else {}
	if draw_city:
		_draw_city()
	else:
		draw_rect(Rect2(0, 0, px, px), Color(0.05, 0.2, 0.32, 0.9))
		for r in info.get("rocks", []):
			var rr: Rect2 = r
			draw_rect(Rect2(to_map(Vector3(rr.position.x, 0, rr.position.y)), rr.size / world.size * px), Color(0.25, 0.2, 0.18))
	for e in info.get("enemies", []):
		var p := to_map(e)
		if Rect2(0, 0, px, px).has_point(p):
			draw_circle(p, 2.5, Color("ff4a4a"))
	for it in info.get("items", []):
		var p2 := to_map(it[0])
		var c: Color = it[1]
		draw_colored_polygon(PackedVector2Array([p2 + Vector2(0, -4), p2 + Vector2(4, 0), p2 + Vector2(0, 4), p2 + Vector2(-4, 0)]), c)
	for f in info.get("friends", []):
		draw_circle(to_map(f), 2.5, Color("7dffb0"))
	var blink := int(_t * 3.0) % 2 == 0
	for g in info.get("goals", []):
		var p3 := to_map(g)
		p3 = p3.clamp(Vector2(4, 4), Vector2(px - 4, px - 4))
		_star(p3, 8.0 if blink else 6.0, Color("ffe14a"))
	if info.has("zone"):
		var z: Array = info.zone
		draw_arc(to_map(z[0]), float(z[1]) / world.size.x * px, 0, TAU, 32, Color(1, 0.9, 0.3, 0.8 if blink else 0.4), 2.0)
		draw_string(get_theme_default_font(), to_map(z[0]) + Vector2(-5, 6), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("ffe14a"))
	if info.has("boss"):
		var pb := to_map(info.boss)
		draw_circle(pb, 7.0, Color("ff2a2a"))
		draw_arc(pb, 9.0, 0, TAU, 16, Color.WHITE, 1.5)
	var heroes: Array = info.get("heroes", [])
	for i in heroes.size():
		var h: Array = heroes[i]
		var p4 := to_map(h[0])
		draw_circle(p4, 5.0, Color.WHITE)
		draw_circle(p4, 3.8, h[1])
	if info.has("title"):
		draw_string(get_theme_default_font(), Vector2(0, px + 18), String(info.title), HORIZONTAL_ALIGNMENT_CENTER, px, 14, Color("c8d8f0"))


func _draw_city() -> void:
	draw_rect(Rect2(0, 0, px, px), Color(0.12, 0.38, 0.55))
	var k := px / world.size.x
	# кварталы
	for bx in CityMap.N:
		for bz in CityMap.N:
			var r := Rect2(Vector2(bx * CityMap.PERIOD + CityMap.ROAD, bz * CityMap.PERIOD + CityMap.ROAD) * k,
				Vector2(CityMap.PERIOD - CityMap.ROAD, CityMap.PERIOD - CityMap.ROAD) * k)
			var c := Color(0.42, 0.42, 0.46)
			if Vector2i(bx, bz) == CityMap.PARK:
				c = Color(0.3, 0.6, 0.3)
			elif Vector2i(bx, bz) == CityMap.PLAZA:
				c = Color(0.75, 0.7, 0.55)
			draw_rect(r, c)
	# дороги — светлые полосы между кварталами
	for i in CityMap.N + 1:
		var a := i * CityMap.PERIOD * k
		draw_rect(Rect2(a, 0, CityMap.ROAD * k, CityMap.SIZE * k), Color(0.2, 0.21, 0.25))
		draw_rect(Rect2(0, a, CityMap.SIZE * k, CityMap.ROAD * k), Color(0.2, 0.21, 0.25))


func _star(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2 + i * PI / 5.0
		var rr := r if i % 2 == 0 else r * 0.45
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	draw_colored_polygon(pts, col)
	draw_polyline(pts + PackedVector2Array([pts[0]]), Color(0.1, 0.05, 0.0), 1.0)
