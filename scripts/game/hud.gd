extends CanvasLayer
## Экранная информация: здоровье, жизни, шкала суперудара, сообщения.

var level: Node
var panels := []
var banner_label: Label
var go_label: Label
var super_label: Label
var boss_box: Control
var boss_fill: ColorRect
var boss_ref: Node = null
var cont_box: Control
var combine_box: Control
var combine_label: Label
var combine_fill: ColorRect
var cont_label: Label
var _banner_t := 0.0
var _super_t := 0.0
var _go := false
var _t := 0.0


func _ready() -> void:
	layer = 5
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	for i in level.heroes.size():
		panels.append(_make_panel(root, level.heroes[i], i))

	banner_label = UiKit.label("", 64, Color("ffe14a"), 14)
	banner_label.set_anchors_preset(Control.PRESET_CENTER)
	banner_label.size = Vector2(1000, 220)
	banner_label.position = Vector2(-500, -200)
	root.add_child(banner_label)

	super_label = UiKit.label("", 56, Color("7dffea"), 14)
	super_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	super_label.size = Vector2(1000, 80)
	super_label.position = Vector2(-500, 150 if level.heroes.size() < 3 else 210)
	root.add_child(super_label)

	go_label = UiKit.label("ВПЕРЁД! >>>", 56, Color("7dff6a"), 14)
	go_label.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	go_label.size = Vector2(420, 80)
	go_label.position = Vector2(-460, -40)
	go_label.visible = false
	root.add_child(go_label)

	boss_box = Control.new()
	boss_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	boss_box.position = Vector2(-360, -80)
	boss_box.visible = false
	root.add_child(boss_box)
	var bl := UiKit.label("КОРОЛЬ МАРТЫШЕК", 26, Color("ff9ad0"))
	bl.name = "boss_name"
	bl.position = Vector2(0, -36)
	bl.size = Vector2(720, 34)
	boss_box.add_child(bl)
	boss_box.add_child(UiKit.rect(Color("120a26"), Vector2(-4, -4), Vector2(728, 34)))
	boss_box.add_child(UiKit.rect(Color("3a1030"), Vector2(0, 0), Vector2(720, 26)))
	boss_fill = UiKit.rect(Color("ff3a6a"), Vector2(0, 0), Vector2(720, 26))
	boss_box.add_child(boss_fill)

	combine_box = Control.new()
	combine_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	combine_box.position = Vector2(-160, 20 if level.heroes.size() < 3 else 142)
	combine_box.visible = level.heroes.size() > 1
	root.add_child(combine_box)
	combine_box.add_child(UiKit.rect(Color(0.05, 0.04, 0.15, 0.7), Vector2(0, 0), Vector2(320, 56)))
	combine_label = UiKit.label("СОЕДИНЕНИЕ", 18, Color("ffe14a"), 6)
	combine_label.position = Vector2(0, 2)
	combine_label.size = Vector2(320, 26)
	combine_box.add_child(combine_label)
	combine_box.add_child(UiKit.rect(Color("2a2410"), Vector2(10, 32), Vector2(300, 14)))
	combine_fill = UiKit.rect(Color("ffe14a"), Vector2(10, 32), Vector2(0, 14))
	combine_box.add_child(combine_fill)

	cont_box = Control.new()
	cont_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	cont_box.visible = false
	root.add_child(cont_box)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0.08, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	cont_box.add_child(dim)
	cont_label = UiKit.label("", 60, Color("ffe14a"), 14)
	cont_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	cont_box.add_child(cont_label)


func _make_panel(root: Control, h: Hero, i: int) -> Dictionary:
	var box := Control.new()
	if i == 0:
		box.position = Vector2(24, 18)
	elif i == 2:
		box.set_anchors_preset(Control.PRESET_CENTER_TOP)
		box.position = Vector2(-190, 18)
	else:
		box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		box.position = Vector2(-24 - 380, 18)
	root.add_child(box)
	var d: Dictionary = h.data
	box.add_child(UiKit.rect(Color(0.05, 0.04, 0.15, 0.7), Vector2(0, 0), Vector2(380, 104)))
	box.add_child(UiKit.rect(d.primary, Vector2(8, 8), Vector2(88, 88)))
	var letter := UiKit.label(String(d.id), 64, d.eye if d.id != "T" else Color("1d3a12"), 8)
	letter.position = Vector2(8, 8)
	letter.size = Vector2(88, 88)
	box.add_child(letter)
	var pl := UiKit.label("%d ИГРОК" % (i + 1), 16, [Color("ff4a5a"), Color("4aa8ff"), Color("5aff7a")][mini(i, 2)], 6)
	pl.position = Vector2(8, 78)
	pl.size = Vector2(88, 24)
	box.add_child(pl)
	var name_l := UiKit.label(String(d.name), 24, Color.WHITE, 6)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_l.position = Vector2(108, 4)
	name_l.size = Vector2(170, 32)
	box.add_child(name_l)
	var lives_l := UiKit.label("", 24, Color("ff7a9a"), 6)
	lives_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lives_l.position = Vector2(270, 4)
	lives_l.size = Vector2(100, 32)
	box.add_child(lives_l)
	box.add_child(UiKit.rect(Color("2a1020"), Vector2(108, 40), Vector2(260, 20)))
	var hp_fill := UiKit.rect(Color("5aff7a"), Vector2(108, 40), Vector2(260, 20))
	box.add_child(hp_fill)
	box.add_child(UiKit.rect(Color("10203a"), Vector2(108, 68), Vector2(260, 14)))
	var sp_fill := UiKit.rect(Color("39d8ff"), Vector2(108, 68), Vector2(0, 14))
	box.add_child(sp_fill)
	var sp_l := UiKit.label("", 15, Color("7dffea"), 5)
	sp_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	sp_l.position = Vector2(108, 82)
	sp_l.size = Vector2(270, 20)
	box.add_child(sp_l)
	var score_l := UiKit.label("", 18, Color("ffe14a"), 5)
	score_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	score_l.position = Vector2(8, 110)
	score_l.size = Vector2(300, 24)
	box.add_child(score_l)
	return {"hero": h, "hp": hp_fill, "sp": sp_fill, "sp_l": sp_l, "lives": lives_l, "score": score_l}


func _process(dt: float) -> void:
	_t += dt
	for p in panels:
		var h: Hero = p.hero
		var k := clampf(h.hp / h.max_hp, 0, 1)
		(p.hp as ColorRect).size.x = 260.0 * k
		(p.hp as ColorRect).color = Color("5aff7a") if k > 0.5 else (Color("ffd23a") if k > 0.25 else Color("ff4a4a"))
		var s := h.super_meter / Hero.SUPER_COST
		(p.sp as ColorRect).size.x = 260.0 * s
		var ready := s >= 1.0
		(p.sp as ColorRect).color = Color("7dffea") if not ready or int(_t * 6) % 2 == 0 else Color("ffffff")
		var btn := "Y" if h.device >= 0 else ("I" if h.device == Pads.KB1 else "Num5")
		(p.sp_l as Label).text = ("СУПЕР ГОТОВ! Жми %s" % btn) if ready else String(h.data.super_name)
		(p.lives as Label).text = "x%d" % maxi(0, h.lives) if not h.out else "ВЫБЫЛ"
		(p.score as Label).text = "ОЧКИ: %d" % h.score
	if combine_box.visible:
		if level.giant:
			combine_fill.size.x = 300.0 * clampf(level.giant.time_left / GiantTobot.DURATION, 0, 1)
			combine_label.text = "БОЛЬШОЙ ТОБОТ  (LB — разъединиться)"
		else:
			var c: float = level.combine_meter / 100.0
			combine_fill.size.x = 300.0 * c
			combine_label.text = "СОЕДИНЕНИЕ ГОТОВО! Оба жмите LB" if c >= 1.0 else "СОЕДИНЕНИЕ"
			combine_fill.color = Color("ffe14a") if c < 1.0 or int(_t * 6) % 2 == 0 else Color.WHITE
	if _banner_t > 0.0:
		_banner_t -= dt
		banner_label.modulate.a = clampf(_banner_t * 2.0, 0, 1)
	if _super_t > 0.0:
		_super_t -= dt
		super_label.modulate.a = clampf(_super_t * 2.0, 0, 1)
	go_label.visible = _go and int(_t * 3) % 2 == 0
	if boss_ref and is_instance_valid(boss_ref):
		boss_fill.size.x = 720.0 * clampf(boss_ref.hp / boss_ref.max_hp, 0, 1)
	elif boss_box.visible and boss_ref != null:
		boss_fill.size.x = 0


func banner(text: String, t: float) -> void:
	banner_label.text = text
	_banner_t = t
	banner_label.modulate.a = 1.0


func super_banner(h: Hero, name: String) -> void:
	super_label.text = "%s: %s!" % [h.data.name, name.to_upper()]
	super_label.add_theme_color_override("font_color", h.data.primary.lightened(0.3))
	_super_t = 1.6


func show_go() -> void:
	_go = true


func hide_go() -> void:
	_go = false


func show_boss(b: Node, bname: String = "") -> void:
	boss_ref = b
	boss_box.visible = true
	if bname != "":
		(boss_box.get_node("boss_name") as Label).text = bname


func super_text(text: String, color: Color) -> void:
	super_label.text = text
	super_label.add_theme_color_override("font_color", color)
	_super_t = 1.8


func show_continue(left: int) -> void:
	cont_box.visible = true
	update_continue(10.0, left)


func update_continue(t: float, left: int) -> void:
	if left == 0:
		cont_label.text = "ИГРА ОКОНЧЕНА"
	else:
		var extra := "" if left < 0 else "\nОсталось продолжений: %d" % left
		cont_label.text = "ПРОДОЛЖИТЬ?\n%d\nНажми A (или Enter)%s" % [maxi(0, ceili(t)), extra]


func hide_continue() -> void:
	cont_box.visible = false
