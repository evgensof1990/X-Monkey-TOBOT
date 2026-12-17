extends Node3D
## Выбор героя. Внизу — сетка карточек со всеми тоботами (влезает сколько угодно героев),
## наверху — две подставки: на каждой большой робот того, кого сейчас выбирает игрок,
## и его машина рядом. Каждый игрок нажимает A (или J/K на клавиатуре), чтобы присоединиться,
## выбирает стрелками (влево/вправо, вверх/вниз по рядам) и подтверждает.
## Играть можно до трёх игроков (например, клавиатура и два джойстика).
## Двое игроков не могут взять одного и того же тобота.

const MAX_PLAYERS := 3
const STAND_POS := [Vector3(-3.6, 0, 0), Vector3(3.6, 0, 0), Vector3(0, 0, -1.6)]
const PLAYER_COL := [Color("ff4a5a"), Color("4aa8ff"), Color("5aff7a")]
const CARD := Vector2(82, 90)
const GAP := 18.0
const CAR_NAMES := {
	"tractor": "Трактор", "suv": "Джип", "mini": "Мини", "sport": "Спорткар",
	"minivan": "Минивэн", "lambo": "Суперкар", "cross": "Кроссовер", "heli": "Вертолёт",
	"moped": "Мопед", "plane": "Самолёт", "tank": "Танк", "train": "Поезд", "griffon": "Спасатель", "ioniq": "Электрокар", "firetruck": "Пожарная машина",
}

var cam: Camera3D
var slots: Array = []   # [{device, cursor, locked}]
var stands: Array = []  # [{root, holder, car_holder, ring, cache: {hero_i: {...}}, shown, label3d}]
var slot_labels: Array = []
var cards: Array = []   # [{panel, frames: [Panel, Panel], ready: Label}]
var cols := 8
var start_t := -1.0
var t := 0.0


func _ready() -> void:
	Stage.build_space(self)
	Stage.build_platform(self, -14.0, 14.0)
	cam = Camera3D.new()
	cam.fov = 40.0
	add_child(cam)
	cam.current = true
	cam.position = Vector3(0, 2.6, 11.8)
	cam.look_at(Vector3(0, 1.55, 0), Vector3.UP)
	for p in MAX_PLAYERS:
		stands.append(_make_stand(p))
	_build_ui()
	Sfx.music("music_title")
	if OS.get_cmdline_user_args().has("--select-demo"):
		# для проверки экрана: два игрока, первый уже выбрал
		slots = [{"device": -10, "cursor": 2, "locked": true}, {"device": -11, "cursor": 6, "locked": false}]
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--demo-heroes="):
				var ids: PackedStringArray = a.trim_prefix("--demo-heroes=").split(",")
				slots[0].cursor = Heroes.ORDER.find(ids[0])
				slots[1].cursor = Heroes.ORDER.find(ids[1])
		if OS.get_cmdline_user_args().has("--three"):
			slots.append({"device": -12, "cursor": 4, "locked": true})
			_celebrate(2)
		_celebrate(0)
	_refresh()


# ------------------------------------------------------------------ ПОДСТАВКИ

func _make_stand(p: int) -> Dictionary:
	var root := Node3D.new()
	root.position = STAND_POS[p]
	add_child(root)
	Models.cyl(root, 1.25, 0.16, Vector3(0, 0.08, 0), Models.mat(Color("3a4054"), 0.8, 0.28))
	Models.cyl(root, 1.05, 0.18, Vector3(0, 0.1, 0), Models.mat(Color("596179"), 0.7, 0.32))
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.2
	tm.outer_radius = 1.3
	ring.mesh = tm
	ring.material_override = Models.glow(PLAYER_COL[p], 3.0)
	ring.scale = Vector3(1, 0.4, 1)
	ring.position.y = 0.17
	root.add_child(ring)
	var light := OmniLight3D.new()
	light.light_color = PLAYER_COL[p].lightened(0.3)
	light.light_energy = 1.2
	light.omni_range = 4.0
	light.position = Vector3(0, 0.6, 1.2)
	root.add_child(light)
	var holder := Node3D.new()
	holder.position.y = 0.19
	root.add_child(holder)
	var car_holder := Node3D.new()
	var side: float = [-1.0, 1.0, 0.0][p]
	car_holder.position = Vector3(1.55 * side, 0.0, -2.0) if p < 2 else Vector3(-1.9, 0.0, -1.2)
	car_holder.rotation.y = 0.9 * side if p < 2 else -0.9
	car_holder.scale = Vector3.ONE * 0.8
	root.add_child(car_holder)
	var lbl := Label3D.new()
	lbl.font_size = 64
	lbl.pixel_size = 0.006
	lbl.outline_size = 16
	lbl.modulate = PLAYER_COL[p].lightened(0.2)
	lbl.position = Vector3(0, 1.6, 0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	root.add_child(lbl)
	return {"root": root, "holder": holder, "car_holder": car_holder, "ring": ring, "label": lbl,
		"cache": {}, "shown": -1, "pose": "idle", "pose_t": 0.0}


func _hero_view(st: Dictionary, i: int) -> Dictionary:
	if st.cache.has(i):
		return st.cache[i]
	var d := Heroes.data(Heroes.ORDER[i])
	var r := Node3D.new()
	(st.holder as Node3D).add_child(r)
	var parts := Models.build_robot(r, d)
	r.scale = Vector3.ONE * float(d.size) * 1.22
	var c := Node3D.new()
	(st.car_holder as Node3D).add_child(c)
	var car := Models.build_car(c, d)
	var v := {"robot": r, "parts": parts, "car": c, "rotors": car.rotors}
	if d.get("twins", false):
		# Тобот Твинс: рядом стоит второй брат (красный) и его красный мини-купер
		var d2 := Heroes.data("TR")
		var r2 := Node3D.new()
		r.add_child(r2)
		r2.position = Vector3(1.15, 0, -0.5)
		r2.rotation.y = -0.35
		v["parts2"] = Models.build_robot(r2, d2)
		r.position.x -= 0.45
		var c2 := Node3D.new()
		c.add_child(c2)
		c2.position = Vector3(0.0, 0, -2.4)
		var car2 := Models.build_car(c2, d2)
		v.rotors = (v.rotors as Array) + (car2.rotors as Array)
	st.cache[i] = v
	return v


func _show(p: int, i: int, pop: bool) -> void:
	var st: Dictionary = stands[p]
	if st.shown == i:
		return
	for k in st.cache:
		st.cache[k].robot.visible = false
		st.cache[k].car.visible = false
	st.shown = i
	if i < 0:
		return
	var v := _hero_view(st, i)
	v.robot.visible = true
	v.car.visible = true
	st.pose = "idle"
	if pop:
		var r: Node3D = v.robot
		var target := r.scale
		r.scale = target * 0.6
		create_tween().tween_property(r, "scale", target, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var c: Node3D = v.car
		c.scale = Vector3.ONE * 0.5
		create_tween().tween_property(c, "scale", Vector3.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		Fx.burst(self, (st.root as Node3D).global_position + Vector3(0, 1.0, 0), Heroes.data(Heroes.ORDER[i]).primary, 1.2, 0.25)


# ------------------------------------------------------------------ КАРТОЧКИ

func _build_ui() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	var title := UiKit.label("ВЫБЕРИ ТОБОТА — УРОВЕНЬ %d" % Game.start_level, 52, Color("ffe14a"), 16)
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.size = Vector2(1000, 80)
	title.position = Vector2(-500, 8)
	ui.add_child(title)

	var n := Heroes.ORDER.size()
	var rows := 2 if n > 4 else 1
	cols = int(ceil(float(n) / rows))
	var grid_w := cols * CARD.x + (cols - 1) * GAP
	var grid := Control.new()
	grid.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	grid.position = Vector2(-grid_w / 2.0, -46 - rows * (CARD.y + GAP))
	ui.add_child(grid)
	for i in n:
		var d := Heroes.data(Heroes.ORDER[i])
		var pos := Vector2((i % cols) * (CARD.x + GAP), (i / cols) * (CARD.y + GAP))
		var panel := Panel.new()
		panel.position = pos
		panel.size = CARD
		panel.pivot_offset = CARD / 2
		var sb := StyleBoxFlat.new()
		sb.bg_color = d.primary
		sb.set_corner_radius_all(12)
		sb.shadow_color = Color(0, 0, 0, 0.5)
		sb.shadow_size = 6
		panel.add_theme_stylebox_override("panel", sb)
		grid.add_child(panel)
		if d.get("twins", false):
			# карточка братьев: наполовину синяя, наполовину красная
			panel.add_child(UiKit.rect(Heroes.data("TR").primary, Vector2(CARD.x * 0.5, 8), Vector2(CARD.x * 0.5 - 8, CARD.y - 16)))
		var shine := UiKit.rect(Color(1, 1, 1, 0.12), Vector2(5, 5), Vector2(CARD.x - 10, 22))
		panel.add_child(shine)
		var letter := UiKit.label(String(d.id), 44, d.eye if d.id != "T" else Color("1d3a12"), 7)
		letter.position = Vector2(0, 2)
		letter.size = Vector2(CARD.x, 62)
		panel.add_child(letter)
		var strip := Panel.new()
		var ss := StyleBoxFlat.new()
		ss.bg_color = Color(0.05, 0.04, 0.15, 0.82)
		ss.corner_radius_bottom_left = 12
		ss.corner_radius_bottom_right = 12
		strip.add_theme_stylebox_override("panel", ss)
		strip.position = Vector2(0, CARD.y - 26)
		strip.size = Vector2(CARD.x, 26)
		panel.add_child(strip)
		var nm := UiKit.label(String(CAR_NAMES.get(String(d.car), "")), 13, Color.WHITE, 4)
		nm.position = Vector2(0, CARD.y - 26)
		nm.size = Vector2(CARD.x, 26)
		nm.clip_text = true
		panel.add_child(nm)
		var frames: Array = []
		for p in MAX_PLAYERS:
			var f := Panel.new()
			var fs := StyleBoxFlat.new()
			fs.draw_center = false
			fs.border_color = PLAYER_COL[p]
			fs.set_border_width_all(5)
			fs.set_corner_radius_all(16)
			fs.expand_margin_left = 7.0
			fs.expand_margin_right = 7.0
			fs.expand_margin_top = 7.0
			fs.expand_margin_bottom = 7.0
			f.add_theme_stylebox_override("panel", fs)
			f.size = CARD
			f.visible = false
			panel.add_child(f)
			var tag := UiKit.label("%dИ" % (p + 1), 13, Color.WHITE, 4)
			tag.position = Vector2([-6.0, CARD.x - 26.0, CARD.x / 2.0 - 16.0][p], -13)
			tag.size = Vector2(32, 18)
			f.add_child(tag)
			frames.append(f)
		var ready := UiKit.label("ГОТОВ!", 15, Color("ffe14a"), 5)
		ready.position = Vector2(0, CARD.y - 26)
		ready.size = Vector2(CARD.x, 26)
		ready.visible = false
		panel.add_child(ready)
		cards.append({"panel": panel, "frames": frames, "ready": ready, "car": nm})

	for p in MAX_PLAYERS:
		var l := UiKit.label("", 20, Color.WHITE, 7)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
		l.size = Vector2(400, 200)
		l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		if p == 2:
			l.set_anchors_preset(Control.PRESET_CENTER_TOP)
			l.size = Vector2(440, 60)
			l.position = Vector2(-220, 76)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		elif p == 0:
			l.position = Vector2(20, 84)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		else:
			l.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			l.position = Vector2(-420, 84)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		ui.add_child(l)
		slot_labels.append(l)
	var hint := UiKit.label("Стрелки — выбрать,  A — готов,  B — назад", 20, Color("8a96b8"), 6)
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.size = Vector2(1000, 30)
	hint.position = Vector2(-500, -36)
	ui.add_child(hint)


# ------------------------------------------------------------------ УПРАВЛЕНИЕ

func _slot_of(dev: int) -> int:
	for i in slots.size():
		if slots[i].device == dev:
			return i
	return -1


func _taken(hero_i: int, except_slot: int) -> bool:
	for i in slots.size():
		if i != except_slot and slots[i].locked and slots[i].cursor == hero_i:
			return true
	return false


func _move(slot: Dictionary, dx: int, dy: int) -> void:
	var n := Heroes.ORDER.size()
	var c: int = slot.cursor
	if dx != 0:
		c = (c + dx + n) % n
	if dy != 0:
		var nc := c + dy * cols
		if nc >= 0 and nc < n:
			c = nc
		elif dy > 0 and c / cols < (n - 1) / cols:
			c = n - 1
	if c != slot.cursor:
		slot.cursor = c
		Sfx.play("select", 0.0)
		_refresh(true)


func _physics_process(_dt: float) -> void:
	for dev in Pads.devices():
		var s := _slot_of(dev)
		if s < 0:
			if Pads.just(dev, "confirm") and slots.size() < MAX_PLAYERS:
				var c: int = 0 if slots.is_empty() else (slots[slots.size() - 1].cursor + 1) % Heroes.ORDER.size()
				slots.append({"device": dev, "cursor": c, "locked": false})
				Sfx.play("confirm", 0.0)
				start_t = -1.0
				_refresh(true)
			elif Pads.just(dev, "back") and slots.is_empty():
				Game.goto("title")
			continue
		var slot: Dictionary = slots[s]
		if not slot.locked:
			if Pads.just(dev, "left"):
				_move(slot, -1, 0)
			elif Pads.just(dev, "right"):
				_move(slot, 1, 0)
			elif Pads.just(dev, "up"):
				_move(slot, 0, -1)
			elif Pads.just(dev, "down"):
				_move(slot, 0, 1)
			elif Pads.just(dev, "confirm") and not _taken(slot.cursor, s):
				slot.locked = true
				Sfx.play("transform", 0.0)
				_celebrate(s)
				_refresh()
			elif Pads.just(dev, "back"):
				slots.remove_at(s)
				_refresh()
		elif Pads.just(dev, "back"):
			slot.locked = false
			stands[s].pose = "idle"
			start_t = -1.0
			_refresh()
	if start_t < 0.0 and not slots.is_empty() and slots.all(func(x): return x.locked):
		start_t = 1.4
	if start_t >= 0.0:
		start_t -= _dt
		if start_t <= 0.0:
			Game.players = []
			for sl in slots:
				Game.players.append({"device": sl.device, "hero": Heroes.ORDER[sl.cursor]})
			Game.goto("level", {"level": Game.start_level})


func _celebrate(p: int) -> void:
	var st: Dictionary = stands[p]
	st.pose = "cheer"
	st.pose_t = 0.0
	var d := Heroes.data(Heroes.ORDER[slots[p].cursor])
	Fx.burst(self, (st.root as Node3D).global_position + Vector3(0, 1.4, 0), d.secondary, 2.0, 0.4)
	Fx.particles(self, (st.root as Node3D).global_position + Vector3(0, 1.4, 0), d.primary, 18, 6.0, 0.5, 0.1)


func _refresh(pop: bool = false) -> void:
	for p in MAX_PLAYERS:
		var l: Label = slot_labels[p]
		l.add_theme_color_override("font_color", [Color("ffb0ba"), Color("b0d4ff"), Color("b8ffc4")][p])
		var st: Dictionary = stands[p]
		if p >= slots.size():
			if p == 0:
				l.text = "1 ИГРОК\nНажми A на джойстике\n(или J/K на клавиатуре)"
				_show(0, 0, false)
				st.label.text = "?"
			elif p == 1:
				l.text = "2 ИГРОК\nНажми A на втором джойстике,\nчтобы играть вдвоём" if slots.size() == 1 else ""
				_show(1, -1, false)
				st.label.text = "2 ИГРОК\nжми A" if slots.size() == 1 else ""
			else:
				l.text = "3 ИГРОК: нажми A, чтобы играть втроём" if slots.size() == 2 else ""
				_show(2, -1, false)
				st.label.text = "3 ИГРОК\nжми A" if slots.size() == 2 else ""
			continue
		var sl: Dictionary = slots[p]
		var d := Heroes.data(Heroes.ORDER[sl.cursor])
		var status := "ГОТОВ!" if sl.locked else ("Занят другим игроком!" if _taken(sl.cursor, p) else "Нажми A, чтобы выбрать")
		if p == 2:
			l.text = "3 ИГРОК (%s): %s\n%s" % [Pads.device_name(sl.device), d.name, status]
		else:
			l.text = "%d ИГРОК (%s)\n%s — %s\nСуперудар «%s»: %s\n%s" % [p + 1, Pads.device_name(sl.device), d.name, d.desc, d.super_name, d.super_desc, status]
		_show(p, sl.cursor, pop)
		st.label.text = ""
	for i in cards.size():
		var c: Dictionary = cards[i]
		var any_here := false
		var locked_here := false
		for p in MAX_PLAYERS:
			var on: bool = p < slots.size() and slots[p].cursor == i
			(c.frames[p] as Panel).visible = on
			if on:
				any_here = true
				if slots[p].locked:
					locked_here = true
		(c.ready as Label).visible = locked_here
		(c.car as Label).visible = not locked_here
		var pn: Panel = c.panel
		pn.scale = Vector2.ONE * (1.1 if any_here else 1.0)
		pn.modulate = Color.WHITE if any_here or slots.is_empty() else Color(0.75, 0.75, 0.82)
		pn.z_index = 1 if any_here else 0


func _process(dt: float) -> void:
	t += dt
	for p in MAX_PLAYERS:
		var st: Dictionary = stands[p]
		if st.shown < 0:
			continue
		var v: Dictionary = st.cache[st.shown]
		st.pose_t += dt
		var pn: String = st.pose
		Models.pose(v.parts, pn, t + p * 0.7, 0.0)
		if v.has("parts2"):
			Models.pose(v.parts2, pn, t + p * 0.7 + 0.4, 0.0)
		var r: Node3D = v.robot
		var base_yaw: float = [0.35, -0.35, 0.0][p]
		r.rotation.y = base_yaw + sin(t * 0.7 + p) * 0.45
		for rt in v.rotors:
			(rt as Node3D).rotate_y(dt * 25.0)
		(st.ring as Node3D).rotation.y += dt * 0.8
	var pulse := 1.0 + 0.05 * sin(t * 6.0)
	for i in cards.size():
		var any_on := false
		for p in MAX_PLAYERS:
			var f: Panel = cards[i].frames[p]
			if f.visible:
				f.modulate.a = 0.75 + 0.25 * sin(t * 8.0 + p * 1.5)
				any_on = true
		if any_on:
			(cards[i].panel as Panel).scale = Vector2.ONE * 1.1 * pulse / 1.05
