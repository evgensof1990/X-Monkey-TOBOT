extends Node3D
## Выбор героя. Каждый игрок нажимает A (или удар/прыжок на клавиатуре),
## чтобы присоединиться, выбирает тобота стрелками и подтверждает.
## Двое игроков не могут взять одного и того же тобота.

var cam: Camera3D
var robots: Array = []
var slots: Array = []   # [{device, cursor, locked}]
var slot_labels: Array = []
var rings: Array = []
var start_t := -1.0
var t := 0.0
var name_labels: Array = []


func _ready() -> void:
	Stage.build_space(self)
	Stage.build_platform(self, -14.0, 14.0)
	cam = Camera3D.new()
	cam.fov = 42.0
	add_child(cam)
	cam.current = true
	cam.position = Vector3(0, 2.8, 12.5)
	cam.look_at(Vector3(0, 1.3, 0), Vector3.UP)
	for i in Heroes.ORDER.size():
		var root := Node3D.new()
		add_child(root)
		root.position = Vector3(-6.65 + i * 1.9, 0, 0)
		var d := Heroes.data(Heroes.ORDER[i])
		var robot := Node3D.new()
		root.add_child(robot)
		var parts := Models.build_robot(robot, d)
		robot.scale = Vector3.ONE * float(d.size)
		var car_root := Node3D.new()
		root.add_child(car_root)
		Models.build_car(car_root, d)
		car_root.visible = false
		car_root.rotation.y = 0.6
		var pad := Models.cyl(root, 0.85, 0.12, Vector3(0, 0.06, 0), Models.mat(Color("4b5368"), 0.7, 0.3))
		pad.name = "pad"
		var nl := Label3D.new()
		nl.text = String(d.name)
		nl.font_size = 52
		nl.pixel_size = 0.006
		nl.outline_size = 14
		nl.modulate = d.primary.lightened(0.25)
		nl.position = Vector3(0, -0.45, 1.1)
		nl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		root.add_child(nl)
		name_labels.append(nl)
		robots.append({"root": root, "robot": robot, "car": car_root, "parts": parts, "pose": "idle", "pose_t": 0.0})
	for p in 2:
		var r := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.86 + p * 0.12
		tm.outer_radius = 0.96 + p * 0.12
		r.mesh = tm
		r.material_override = Models.glow(Color("ff4a5a") if p == 0 else Color("4aa8ff"), 3.0)
		r.scale = Vector3(1, 0.3, 1)
		r.visible = false
		add_child(r)
		rings.append(r)

	var ui := CanvasLayer.new()
	add_child(ui)
	var title := UiKit.label("ВЫБЕРИ ТОБОТА — УРОВЕНЬ %d" % Game.start_level, 56, Color("ffe14a"), 16)
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.size = Vector2(1000, 90)
	title.position = Vector2(-500, 14)
	ui.add_child(title)
	for p in 2:
		var l := UiKit.label("", 24, Color.WHITE, 8)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
		l.size = Vector2(600, 180)
		if p == 0:
			l.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
			l.position = Vector2(20, -200)
		else:
			l.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
			l.position = Vector2(-620, -200)
		ui.add_child(l)
		slot_labels.append(l)
	var hint := UiKit.label("Влево/вправо — выбрать,  A — готов,  B — назад", 20, Color("8a96b8"), 6)
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.size = Vector2(1000, 30)
	hint.position = Vector2(-500, -36)
	ui.add_child(hint)
	Sfx.music("music_title")
	_refresh()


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


func _physics_process(_dt: float) -> void:
	for dev in Pads.devices():
		var s := _slot_of(dev)
		if s < 0:
			if Pads.just(dev, "confirm") and slots.size() < 2:
				var c: int = 0 if slots.is_empty() else (slots[0].cursor + 1) % Heroes.ORDER.size()
				slots.append({"device": dev, "cursor": c, "locked": false})
				Sfx.play("confirm", 0.0)
				start_t = -1.0
				_refresh()
			elif Pads.just(dev, "back") and slots.is_empty():
				Game.goto("title")
			continue
		var slot: Dictionary = slots[s]
		if not slot.locked:
			if Pads.just(dev, "left"):
				slot.cursor = (slot.cursor + Heroes.ORDER.size() - 1) % Heroes.ORDER.size()
				Sfx.play("select", 0.0)
				_refresh()
			elif Pads.just(dev, "right"):
				slot.cursor = (slot.cursor + 1) % Heroes.ORDER.size()
				Sfx.play("select", 0.0)
				_refresh()
			elif Pads.just(dev, "confirm") and not _taken(slot.cursor, s):
				slot.locked = true
				Sfx.play("transform", 0.0)
				_celebrate(slot.cursor)
				_refresh()
			elif Pads.just(dev, "back"):
				slots.remove_at(s)
				_refresh()
		elif Pads.just(dev, "back"):
			slot.locked = false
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


func _celebrate(i: int) -> void:
	var r: Dictionary = robots[i]
	r.pose = "transform"
	r.pose_t = 0.0
	Fx.burst(self, r.root.global_position + Vector3(0, 1.2, 0), Heroes.data(Heroes.ORDER[i]).secondary, 1.8, 0.4)


func _refresh() -> void:
	for p in 2:
		var l: Label = slot_labels[p]
		var col := Color("ff7a8a") if p == 0 else Color("7ab8ff")
		l.add_theme_color_override("font_color", col)
		if p >= slots.size():
			l.text = "%d ИГРОК\nНажми A на джойстике\n(или J/K на клавиатуре)" % (p + 1) if p == 0 or slots.size() == 1 else ""
			if p == 1 and slots.size() == 1:
				l.text = "2 ИГРОК\nНажми A на втором джойстике,\nчтобы играть вдвоём"
			rings[p].visible = false
			continue
		var sl: Dictionary = slots[p]
		var d := Heroes.data(Heroes.ORDER[sl.cursor])
		var status := "ГОТОВ!" if sl.locked else ("Занят другим игроком!" if _taken(sl.cursor, p) else "Нажми A, чтобы выбрать")
		l.text = "%d ИГРОК (%s): %s\n%s\nСуперудар «%s»: %s\n%s" % [p + 1, Pads.device_name(sl.device), d.name, d.desc, d.super_name, d.super_desc, status]
		rings[p].visible = true
		rings[p].position = (robots[sl.cursor].root as Node3D).position + Vector3(0, 0.15 + p * 0.03, 0)


func _process(dt: float) -> void:
	t += dt
	for i in robots.size():
		var r: Dictionary = robots[i]
		var chosen := false
		for sl in slots:
			if sl.cursor == i:
				chosen = true
		r.pose_t += dt
		if r.pose == "transform":
			# Показываем превращение: робот -> машина -> робот
			var show_car: bool = r.pose_t > 0.2 and r.pose_t < 1.0
			r.robot.visible = not show_car
			r.car.visible = show_car
			if r.pose_t > 1.0:
				r.pose = "cheer"
		var pn := "cheer" if r.pose == "cheer" else ("idle" if not chosen else "walk")
		if chosen and r.pose != "cheer":
			pn = "idle"
		Models.pose(r.parts, pn, t * (1.0 if not chosen else 1.6) + i, 0.0)
		var target_yaw := 0.0 if not chosen else sin(t * 1.5) * 0.4
		(r.robot as Node3D).rotation.y = lerp_angle((r.robot as Node3D).rotation.y, target_yaw, dt * 5.0)
		var sc := 1.0 if not chosen else 1.0 + 0.04 * sin(t * 6.0)
		(r.root as Node3D).scale = Vector3.ONE * sc
		var locked_here := false
		for sl in slots:
			if sl.cursor == i and sl.locked:
				locked_here = true
		if not locked_here and r.pose == "cheer":
			r.pose = "idle"
