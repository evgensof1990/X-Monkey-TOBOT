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
var combine_fill: Panel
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
	super_label.position = Vector2(-500, 110 if level.heroes.size() < 3 else 150)
	root.add_child(super_label)

	go_label = UiKit.label("ВПЕРЁД! >>>", 56, Color("7dff6a"), 14)
	go_label.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	go_label.size = Vector2(420, 80)
	go_label.position = Vector2(-460, -40)
	go_label.visible = false
	root.add_child(go_label)

	boss_box = Control.new()
	if level.get("boss_top"):
		# раунды 6–7: большая полоска здоровья босса сверху экрана
		boss_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
		boss_box.position = Vector2(-360, 176 if level.heroes.size() < 3 else 214)
	else:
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
	combine_box.position = Vector2(-120, 14 if level.heroes.size() < 3 else 84)
	combine_box.visible = level.heroes.size() > 1
	root.add_child(combine_box)
	combine_box.add_child(_panel(Vector2.ZERO, Vector2(240, 34), Color(0.04, 0.03, 0.12, 0.72), 9, Color(1, 0.88, 0.3, 0.55), 1))
	combine_label = UiKit.label("СОЕДИНЕНИЕ", 13, Color("ffe14a"), 4)
	combine_label.position = Vector2(0, 1)
	combine_label.size = Vector2(240, 18)
	combine_box.add_child(combine_label)
	combine_box.add_child(_panel(Vector2(12, 20), Vector2(216, 8), Color("2a2410"), 4))
	var cf := _panel(Vector2(12, 20), Vector2(0, 8), Color("ffe14a"), 4)
	combine_box.add_child(cf)
	combine_fill = cf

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


const PW := 262.0
const BAR := 186.0
const PCOL := [Color("ff4a5a"), Color("4aa8ff"), Color("5aff7a")]


## Панель со скруглёнными углами (StyleBoxFlat) — из неё сделаны все полоски.
func _panel(pos: Vector2, sz: Vector2, col: Color, radius: int, border: Color = Color(0, 0, 0, 0), bw: int = 0) -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	sb.corner_detail = 6
	if bw > 0:
		sb.border_color = border
		sb.set_border_width_all(bw)
	p.add_theme_stylebox_override("panel", sb)
	p.position = pos
	p.size = sz
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _fill_color(p: Panel, c: Color) -> void:
	(p.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = c


func _make_panel(root: Control, h: Hero, i: int) -> Dictionary:
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if i == 0:
		box.position = Vector2(16, 14)
	elif i == 2:
		box.set_anchors_preset(Control.PRESET_CENTER_TOP)
		box.position = Vector2(-PW / 2, 14)
	else:
		box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		box.position = Vector2(-16 - PW, 14)
	root.add_child(box)
	var pc: Color = PCOL[mini(i, 2)]
	var bg := _panel(Vector2.ZERO, Vector2(PW, 62), Color(0.04, 0.03, 0.12, 0.72), 12, Color(pc, 0.8), 2)
	(bg.get_theme_stylebox("panel") as StyleBoxFlat).border_width_top = 0
	(bg.get_theme_stylebox("panel") as StyleBoxFlat).border_width_right = 0
	(bg.get_theme_stylebox("panel") as StyleBoxFlat).border_width_left = 5
	box.add_child(bg)
	var badge := _panel(Vector2(12, 7), Vector2(48, 48), Color.WHITE, 24, Color(1, 1, 1, 0.85), 2)
	box.add_child(badge)
	var letter := UiKit.label("", 26, Color.WHITE, 6)
	letter.position = Vector2(12, 7)
	letter.size = Vector2(48, 48)
	box.add_child(letter)
	var pl := UiKit.label("P%d" % (i + 1), 12, pc, 4)
	pl.position = Vector2(40, 40)
	pl.size = Vector2(26, 18)
	box.add_child(pl)
	var name_l := UiKit.label("", 15, Color.WHITE, 4)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_l.position = Vector2(68, 3)
	name_l.size = Vector2(130, 20)
	name_l.clip_text = true
	box.add_child(name_l)
	var lives := []
	for k in 5:
		var d := _panel(Vector2(PW - 14 - k * 11, 9), Vector2(8, 8), Color("ff5a7a"), 4)
		box.add_child(d)
		lives.append(d)
	var lives_l := UiKit.label("", 13, Color("ff7a9a"), 4)
	lives_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lives_l.position = Vector2(PW - 80, 3)
	lives_l.size = Vector2(70, 20)
	box.add_child(lives_l)
	box.add_child(_panel(Vector2(68, 25), Vector2(BAR, 11), Color(0.25, 0.06, 0.12, 0.9), 5))
	var hp_ghost := _panel(Vector2(68, 25), Vector2(BAR, 11), Color(1, 1, 1, 0.55), 5)
	box.add_child(hp_ghost)
	var hp_fill := _panel(Vector2(68, 25), Vector2(BAR, 11), Color("5aff7a"), 5)
	box.add_child(hp_fill)
	box.add_child(_panel(Vector2(68, 40), Vector2(BAR, 6), Color(0.06, 0.14, 0.26, 0.9), 3))
	var sp_fill := _panel(Vector2(68, 40), Vector2(0, 6), Color("39d8ff"), 3)
	box.add_child(sp_fill)
	for k in range(1, 4):
		box.add_child(UiKit.rect(Color(0.04, 0.03, 0.12, 0.9), Vector2(68 + BAR * k / 4.0 - 1, 40), Vector2(2, 6)))
	var sp_l := UiKit.label("", 11, Color("7dffea"), 3)
	sp_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sp_l.position = Vector2(118, 46)
	sp_l.size = Vector2(PW - 126, 15)
	box.add_child(sp_l)
	var score_l := UiKit.label("", 12, Color("ffe14a"), 3)
	score_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	score_l.position = Vector2(68, 46)
	score_l.size = Vector2(110, 15)
	box.add_child(score_l)
	var p := {"hero": h, "id": "", "box": box, "badge": badge, "letter": letter, "name": name_l,
		"hp": hp_fill, "ghost": hp_ghost, "ghost_k": 1.0, "sp": sp_fill, "sp_l": sp_l,
		"lives": lives, "lives_l": lives_l, "score": score_l}
	_set_hero_look(p, h.hero_id)
	return p


func _set_hero_look(p: Dictionary, id: String) -> void:
	p.id = id
	var d := Heroes.data(id)
	_fill_color(p.badge, d.primary)
	var letter: Label = p.letter
	letter.text = String(d.id)
	letter.add_theme_color_override("font_color", d.eye if d.id != "T" else Color("1d3a12"))
	letter.add_theme_font_size_override("font_size", 26 if String(d.id).length() < 2 else 20)
	(p.name as Label).text = String(d.name)


func _process(dt: float) -> void:
	_t += dt
	for p in panels:
		var h: Hero = p.hero
		var picking: bool = h.respawn_t >= 0.0 and not h.out and h.pick_id != ""
		var show_id: String = h.pick_id if picking else h.hero_id
		if show_id != p.id:
			_set_hero_look(p, show_id)
		var name_l: Label = p.name
		if picking:
			name_l.text = "< %s >" % Heroes.data(show_id).name
			name_l.modulate.a = 0.55 + 0.45 * absf(sin(_t * 5.0))
		elif name_l.modulate.a < 1.0:
			name_l.text = String(h.data.name)
			name_l.modulate.a = 1.0
		var k := clampf(h.hp / h.max_hp, 0, 1)
		(p.hp as Panel).size.x = maxf(10.0, BAR * k) if k > 0.0 else 0.0
		_fill_color(p.hp, Color("5aff7a") if k > 0.5 else (Color("ffd23a") if k > 0.25 else Color("ff4a4a")))
		p.ghost_k = k if k > p.ghost_k else move_toward(p.ghost_k, k, dt * 0.6)
		(p.ghost as Panel).size.x = maxf(10.0, BAR * p.ghost_k) if p.ghost_k > 0.0 else 0.0
		var s := clampf(h.super_meter / Hero.SUPER_COST, 0, 1)
		(p.sp as Panel).size.x = BAR * s
		var ready := s >= 1.0
		_fill_color(p.sp, Color("7dffea") if not ready or int(_t * 6) % 2 == 0 else Color.WHITE)
		var btn := "Y" if h.device >= 0 else ("I" if h.device == Pads.KB1 else "Num5")
		var sp_l: Label = p.sp_l
		if picking:
			sp_l.text = "ВЫБЕРИ ГЕРОЯ, удар — в бой"
			sp_l.add_theme_color_override("font_color", Color("ffe14a"))
		else:
			sp_l.text = ("СУПЕР! жми %s" % btn) if ready else ""
			sp_l.add_theme_color_override("font_color", Color("7dffea"))
		var lv := maxi(0, h.lives)
		for j in 5:
			(p.lives[j] as Panel).visible = not h.out and lv <= 5 and j < lv
		(p.lives_l as Label).text = "ВЫБЫЛ" if h.out else ("x%d" % lv if lv > 5 else "")
		(p.score as Label).text = "" if picking else str(h.score)
		(p.box as Control).modulate.a = 0.55 if h.out else 1.0
	if combine_box.visible:
		if level.giant:
			combine_fill.size.x = 216.0 * clampf(level.giant.time_left / GiantTobot.DURATION, 0, 1)
			combine_label.text = "БОЛЬШОЙ ТОБОТ (LB — разъединиться)"
		else:
			var c: float = level.combine_meter / 100.0
			combine_fill.size.x = 216.0 * c
			combine_label.text = "СОЕДИНЕНИЕ ГОТОВО! жмите LB вместе" if c >= 1.0 else "СОЕДИНЕНИЕ"
			_fill_color(combine_fill, Color("ffe14a") if c < 1.0 or int(_t * 6) % 2 == 0 else Color.WHITE)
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
	_pop(banner_label)


## Надпись «выпрыгивает»: появляется крупной и быстро садится на место.
func _pop(l: Label) -> void:
	l.pivot_offset = l.size / 2.0
	l.scale = Vector2.ONE * 1.35
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func super_banner(h: Hero, name: String) -> void:
	super_label.text = "%s: %s!" % [h.data.name, name.to_upper()]
	super_label.add_theme_color_override("font_color", h.data.primary.lightened(0.3))
	_super_t = 1.6
	_pop(super_label)


func show_go() -> void:
	_go = true


func hide_go() -> void:
	_go = false


## Тобот Твинс: игрок переключился на другого брата — панель теперь показывает его.
func rebind_hero(old: Node, new: Node) -> void:
	for p in panels:
		if p.hero == old:
			p.hero = new


func show_boss(b: Node, bname: String = "") -> void:
	boss_ref = b
	boss_box.visible = true
	if bname != "":
		(boss_box.get_node("boss_name") as Label).text = bname


func super_text(text: String, color: Color) -> void:
	super_label.text = text
	super_label.add_theme_color_override("font_color", color)
	_super_t = 1.8
	_pop(super_label)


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
