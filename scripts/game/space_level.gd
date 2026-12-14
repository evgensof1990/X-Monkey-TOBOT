extends "res://scripts/game/level.gd"
## Уровень 4 «Звёздная погоня» — космический бой на кораблях.
##
## Обезьяны украли энергокристаллы тоботов и улетают к своему Флагману.
## Тоботы садятся в летающие тарелки своих цветов и мчатся в погоню. Задания:
## 1. Сбей разведчиков.
## 2. Спаси капсулы с кристаллами: тарелки-похитители тащат их лучом — сбей похитителя
##    и подлети к выпавшей капсуле.
## 3. Пролети пояс астероидов.
## 4. Взорви три генератора щита (камера стоит, пока генератор цел).
## Босс — «Обезьяний Флагман»: сначала четыре турели, потом открытый реактор.

const FoeScript := preload("res://scripts/game/space_foe.gd")
const FlagshipScript := preload("res://scripts/game/flagship.gd")
const SCROLL := 4.0
const CAM_Y := 4.5
const CAM_DIST := 15.0

## Сценарий полёта: [секунда, событие, параметры].
const TIMELINE := [
	[0.5, "mission", 1],
	[2.5, "line", "scout", 4, 6.5],
	[6.0, "line", "scout", 4, 2.5],
	[9.5, "vee", "scout", 5, 4.5],
	[13.0, "foe", "jet", 7.5],
	[13.5, "foe", "jet", 2.0],
	[16.5, "line", "scout", 5, 5.0],
	[19.0, "foe", "gunner", 4.5],
	[22.5, "line", "scout", 3, 7.5],
	[26.0, "mission", 2],
	[28.0, "foe", "carrier", 6.0],
	[30.0, "line", "scout", 3, 2.5],
	[32.5, "foe", "carrier", 3.0],
	[34.0, "mines", 3],
	[36.5, "foe", "carrier", 7.0],
	[38.0, "foe", "jet", 4.0],
	[40.5, "foe", "carrier", 2.5],
	[42.0, "vee", "scout", 5, 6.0],
	[44.5, "foe", "carrier", 5.0],
	[46.0, "foe", "gunner", 3.0],
	[48.5, "foe", "carrier", 7.5],
	[53.0, "mission", 3],
	[55.0, "rocks", 16.0],
	[60.0, "mines", 3],
	[63.0, "foe", "jet", 7.0],
	[66.0, "mines", 4],
	[68.0, "foe", "jet", 2.5],
	[72.5, "mission", 4],
	[75.0, "gen", 6.5],
	[76.0, "gen", 2.5],
	[77.0, "gen", 5.0],
	[79.0, "mission", 5],
	[81.0, "boss"],
]
const MISSIONS := {
	1: ["ЗАДАНИЕ 1\nСБЕЙ РАЗВЕДЧИКОВ!", "Сбей разведчиков: %d / 14"],
	2: ["ЗАДАНИЕ 2\nСПАСИ КАПСУЛЫ С КРИСТАЛЛАМИ!", "Сбей похитителя и подлети к капсуле: %d / 6"],
	3: ["ЗАДАНИЕ 3\nПОЯС АСТЕРОИДОВ!", "Стреляй по камням и уворачивайся (A — вираж)"],
	4: ["ЗАДАНИЕ 4\nВЗОРВИ ГЕНЕРАТОРЫ ЩИТА!", "Генераторы щита: %d / 3"],
	5: ["ВНИМАНИЕ!\nОБЕЗЬЯНИЙ ФЛАГМАН!", "Взорви 4 турели, потом бей в реактор"],
}

var foes: Array = []
var shots: Array = []
var pickups: Array = []
var flight_t := 0.0
var ev_i := 0
var mission := 0
var counter := 0
var hold := false
var gens_queue: Array = []
var gens_alive := 0
var escort_t := 0.0
var kills := 0
var saved := 0
var flag: Flagship = null
var objective: Label
var streaks: Array = []
var _prev_phase := "flight"
var _rocks_left := 0.0
var _rock_t := 0.0
var _shot_mesh: Mesh
var _orb_mesh: Mesh
var _shot_mats := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	level_id = 4
	cfg = {"name": "УРОВЕНЬ 4\nЗВЁЗДНАЯ ПОГОНЯ", "end": 99999.0, "waves": []}
	continues_left = int(Game.diff().continues)
	space = Stage.build_space(self)
	_build_streaks()
	cam = Camera3D.new()
	cam.fov = 50.0
	add_child(cam)
	cam.current = true
	cam_x = 0.0
	_update_camera(1.0)
	for i in Game.players.size():
		var p: Dictionary = Game.players[i]
		var h: Hero = HeroScript.new()
		h.setup(String(p.hero), int(p.device), i)
		h.bot = bool(p.get("bot", false))
		h.level = self
		h.process_mode = Node.PROCESS_MODE_PAUSABLE
		h.position = Vector3(-8.0 + i * 0.6, 3.0 + i * 2.0, 0)
		h.score = int(p.get("score", 0))
		add_child(h)
		heroes.append(h)
		h.board_ship()
	hud = HudScript.new()
	hud.level = self
	add_child(hud)
	hud.combine_box.visible = false
	_build_objective()
	_build_pause()
	hud.banner(String(cfg.name), 2.5)
	phase = "flight"
	Sfx.music("music_level4")
	_warmup_space()
	if start_at_boss:
		flight_t = 80.0
		ev_i = TIMELINE.size() - 2


func _build_objective() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	objective = UiKit.label("", 26, Color("aef0ff"), 8)
	objective.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	objective.size = Vector2(1000, 40)
	objective.position = Vector2(-500, -150)
	layer.add_child(objective)


## Разогрев шейдеров: все модели уровня один раз показываются под заставкой.
func _warmup_space() -> void:
	var cover := CanvasLayer.new()
	cover.layer = 90
	var bg := ColorRect.new()
	bg.color = Color("06070f")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.add_child(bg)
	var lbl := UiKit.label("ЗАГРУЗКА...", 48, Color("ffe14a"), 10)
	lbl.set_anchors_preset(Control.PRESET_CENTER)
	lbl.size = Vector2(600, 80)
	lbl.position = Vector2(-300, -40)
	cover.add_child(lbl)
	add_child(cover)
	var warm := Node3D.new()
	add_child(warm)
	warm.position = Vector3(cam_x, CAM_Y, 0)
	var x := -8.0
	for k in ["scout", "gunner", "carrier", "mine", "rock", "jet", "generator"]:
		var f: SpaceFoe = FoeScript.new()
		f.setup(k)
		f.level = self
		f.process_mode = Node.PROCESS_MODE_DISABLED
		f.position = Vector3(x, 0, 0)
		warm.add_child(f)
		x += 2.4
	var fl: Node3D = load("res://assets/models/space/flagship.glb").instantiate()
	warm.add_child(fl)
	fl.position = Vector3(0, 0, -6)
	fl.scale = Vector3.ONE * 4.0
	var d: Dictionary = (Monkey.RIGS["boss"] as Dictionary).duplicate()
	d["id"] = "boss"
	d["scale"] = 0.3
	var bn := Node3D.new()
	warm.add_child(bn)
	MechRig.build(bn, d)
	shoot(warm.global_position, Vector3.ZERO, 1, 0.0, Color.WHITE, null, true)
	shoot(warm.global_position, Vector3.ZERO, 0, 0.0, Color.WHITE, null)
	Fx.explosion(warm, warm.global_position, 1.0, false)
	Fx.ring(warm, warm.global_position, Color.WHITE, 1.0, 0.2)
	Fx.burst(warm, warm.global_position, Color.WHITE, 1.0, 0.2)
	Fx.spark(warm, warm.global_position, Color.WHITE)
	Fx.text(warm, warm.global_position, "!", Color.WHITE, 96, 0.1)
	for i in 3:
		await get_tree().process_frame
	warm.queue_free()
	for s in shots:
		if is_instance_valid(s.n):
			(s.n as Node).queue_free()
	shots.clear()
	var tw := cover.create_tween()
	tw.tween_property(bg, "color:a", 0.0, 0.25)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.2)
	tw.tween_callback(cover.queue_free)


## Звёздная пыль, пролетающая мимо, — чувство скорости.
func _build_streaks() -> void:
	var mat := Models.glow(Color(0.7, 0.85, 1.0, 0.8), 2.0)
	var bm := BoxMesh.new()
	bm.size = Vector3(1.0, 0.03, 0.03)
	for i in 70:
		var m := MeshInstance3D.new()
		m.mesh = bm
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.position = Vector3(randf_range(-20, 20), randf_range(-4, 13), randf_range(-14, 3))
		add_child(m)
		streaks.append(m)


# ------------------------------------------------------------------ ЦИКЛ

func _physics_process(dt: float) -> void:
	_pause_input()
	if paused:
		return
	match phase:
		"flight":
			scroll = 0.0 if hold else SCROLL
			cam_x += scroll * dt
			if not hold:
				flight_t += dt
			_timeline()
			_rocks_tick(dt)
			_hold_tick(dt)
		"boss":
			scroll = 0.0
		"win":
			scroll = 0.0
			win_t += dt
			if win_t > 5.0:
				_finish(true)
		"over":
			_over_phase(dt)
	_shots_tick(dt)
	_pickups_tick(dt)
	_contacts()
	if flag and is_instance_valid(flag) and flag.pulling():
		for h in heroes:
			if h.pilot and h.is_active():
				h.vel += (flag.core.global_position - h.global_position).normalized() * 18.0 * dt
	_streaks_tick(dt)
	_update_camera(dt)


func _update_camera(dt: float) -> void:
	zoom = move_toward(zoom, 0.0, dt * 2.0)
	var off := Vector3.ZERO
	if shake_t > 0.0:
		shake_t -= dt
		off = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake_amp * (shake_t / 0.3)
	cam.position = Vector3(cam_x, CAM_Y, CAM_DIST - zoom * 1.5) + off * 0.3
	cam.look_at(Vector3(cam_x, CAM_Y, 0) + off * 0.2, Vector3.UP)
	if space.has("far"):
		(space.far as Node3D).position.x = cam.position.x * 0.97
		(space.mid as Node3D).position.x = cam.position.x * 0.7


func _streaks_tick(dt: float) -> void:
	var sp := 26.0 if phase == "flight" and not hold else 6.0
	for m in streaks:
		var n := m as MeshInstance3D
		n.position.x -= sp * dt * (0.6 + (n.position.z + 14.0) / 17.0 * 0.4)
		n.scale.x = 0.4 + sp / 26.0 * 1.6
		if n.position.x < cam_x - 22.0:
			n.position = Vector3(cam_x + randf_range(18, 24), randf_range(-4, 13), randf_range(-14, 3))


## Где могут летать корабли (видимая часть экрана).
func play_rect() -> Rect2:
	return Rect2(cam_x - 11.0, -1.0, 22.0, 10.5)


func try_combine(h: Hero) -> void:
	Fx.text(self, h.global_position + Vector3(0, 1.6, 0), "В КОСМОСЕ НЕ СОЕДИНИТЬСЯ", Color("9aa6bd"), 40, 0.8)


# ------------------------------------------------------------------ СЦЕНАРИЙ

func _timeline() -> void:
	while ev_i < TIMELINE.size() and flight_t >= float(TIMELINE[ev_i][0]):
		_event(TIMELINE[ev_i])
		ev_i += 1


func _event(e: Array) -> void:
	var r := play_rect()
	var x := r.end.x + 3.0
	match String(e[1]):
		"mission":
			_mission(int(e[2]))
		"line":
			for i in int(e[3]):
				spawn_foe(String(e[2]), Vector3(x + i * 1.8, float(e[4]), 0), {"vel": Vector3(-6.0, 0, 0), "phase": i * 0.7})
		"vee":
			for i in int(e[3]):
				var k := i - int(e[3]) / 2
				spawn_foe(String(e[2]), Vector3(x + absf(k) * 1.6, float(e[4]) + k * 1.3, 0), {"vel": Vector3(-5.5, 0, 0), "phase": 0.0})
		"foe":
			spawn_foe(String(e[2]), Vector3(x, float(e[3]), 0), {"vel": Vector3(-3.5 if String(e[2]) == "carrier" else -4.0, 0, 0)})
		"mines":
			for i in int(e[2]):
				spawn_foe("mine", Vector3(x + i * 2.5, randf_range(0.5, 8.5), 0), {"vel": Vector3(-1.5, randf_range(-0.4, 0.4), 0)})
		"rocks":
			_rocks_left = float(e[2])
			_rock_t = 0.0
		"gen":
			gens_queue.append(float(e[2]))
		"boss":
			_start_flagship()


func _mission(id: int) -> void:
	if mission == 1 or mission == 2 or mission == 4:
		_mission_done()
	mission = id
	counter = 0
	var m: Array = MISSIONS[id]
	hud.banner(String(m[0]), 2.6)
	Sfx.play("confirm", 0.0)
	_update_objective()


func _mission_done() -> void:
	var ok := false
	match mission:
		1:
			ok = counter >= 14
		2:
			ok = counter >= 4
		4:
			ok = true
	var bonus := 2000 if ok else 500
	for h in heroes:
		if not h.out:
			h.score += bonus / maxi(1, heroes.size())
	Fx.text(self, Vector3(cam_x, CAM_Y + 2.0, 0), "ЗАДАНИЕ ВЫПОЛНЕНО! +%d" % bonus if ok else "ЗАДАНИЕ ПРОЙДЕНО +%d" % bonus, Color("7dffb0"), 80, 1.6)


func _update_objective() -> void:
	if mission == 0:
		objective.text = ""
		return
	var f: String = MISSIONS[mission][1]
	var c := mini(counter, int({1: 14, 2: 6, 4: 3}.get(mission, 999)))
	objective.text = "► " + (f % c if "%d" in f else f)


func _rocks_tick(dt: float) -> void:
	if _rocks_left <= 0.0:
		return
	_rocks_left -= dt
	_rock_t -= dt
	if _rock_t <= 0.0:
		_rock_t = randf_range(0.7, 1.2)
		var r := play_rect()
		var big := randf() < 0.55
		spawn_foe("rock", Vector3(r.end.x + 3.0, randf_range(0.0, 9.0), 0), {"small": not big, "vel": Vector3(randf_range(-4.5, -2.5), randf_range(-0.8, 0.8), 0)})


## Генераторы щита: камера останавливается, пока генератор на экране цел.
func _hold_tick(dt: float) -> void:
	if not gens_queue.is_empty() and gens_alive == 0:
		var y: float = gens_queue.pop_front()
		var g := spawn_foe("generator", Vector3(play_rect().end.x + 3.0, y, 0), {"vel": Vector3.ZERO})
		g.set_meta("gen", true)
		gens_alive += 1
		escort_t = 3.0
	hold = false
	for f in foes:
		if is_instance_valid(f) and f.kind == "generator":
			# генератор подплывает в правую часть экрана и ждёт
			var gx := cam_x + 6.5
			if f.position.x > gx:
				f.position.x = move_toward(f.position.x, gx, 5.0 * dt)
			hold = true
	if hold:
		escort_t -= dt
		if escort_t <= 0.0:
			escort_t = 5.0 / float(Game.diff().aggr)
			var r := play_rect()
			var y := randf_range(1.0, 8.0)
			for i in 3:
				spawn_foe("scout", Vector3(r.end.x + 2.0 + i * 1.5, y, 0), {"vel": Vector3(-5.5, 0, 0), "phase": i * 0.8})


func _start_flagship() -> void:
	if flag:
		return
	if mission == 4:
		_mission_done()
	phase = "boss"
	Sfx.music("music_boss")
	flag = FlagshipScript.new()
	flag.level = self
	flag.process_mode = Node.PROCESS_MODE_PAUSABLE
	flag.position = Vector3(cam_x + 26.0, 4.5, 0)
	add_child(flag)
	boss = flag
	hud.banner("БОСС\nОБЕЗЬЯНИЙ ФЛАГМАН", 2.8)
	hud.show_boss(flag, "ОБЕЗЬЯНИЙ ФЛАГМАН — ГЕНЕРАЛ ГОРИЛЛ")
	mission = 5
	_update_objective()
	get_tree().create_timer(3.0, false).timeout.connect(func():
		if is_instance_valid(flag):
			flag.intro = false
			Sfx.play("roar"))


# ------------------------------------------------------------------ ВРАГИ

func spawn_foe(kind: String, at: Vector3, opts: Dictionary = {}) -> SpaceFoe:
	var f: SpaceFoe = FoeScript.new()
	f.setup(kind, opts)
	f.level = self
	f.process_mode = Node.PROCESS_MODE_PAUSABLE
	f.position = at
	add_child(f)
	foes.append(f)
	return f


func remove_foe(f: Node) -> void:
	foes.erase(f)


func on_foe_killed(f: SpaceFoe, from: Node) -> void:
	foes.erase(f)
	kills += 1
	var pts := f.points
	if from is Hero:
		(from as Hero).score += pts
	for h in heroes:
		h.add_super(4.0)
	Fx.text(self, f.global_position + Vector3(0, 1.0, 0), str(pts), Color("ffe14a"), 48, 0.6)
	if mission == 1 and f.kind == "scout":
		counter += 1
		_update_objective()
	if f.kind == "generator":
		gens_alive = maxi(0, gens_alive - 1)
		counter += 1
		_update_objective()
		level_text("ГЕНЕРАТОР ВЗОРВАН!", f.global_position)
		shake(0.5)
	# награды: красные тарелки всегда роняют усиление пушки, иногда — аптечку
	if f.kind == "gunner" or f.kind == "generator":
		_spawn_pickup("power", f.global_position)
	elif kills % 11 == 0:
		_spawn_pickup("heal" if randf() < 0.5 else "power", f.global_position)


func level_text(t: String, at: Vector3) -> void:
	Fx.text(self, at + Vector3(0, 2.0, 0), t, Color("7dffb0"), 72, 1.2)


func on_pod_destroyed(_f: Flagship, from: Node) -> void:
	if from is Hero:
		(from as Hero).score += 1500
	for h in heroes:
		h.add_super(20.0)
	_spawn_pickup("heal", _f.global_position + Vector3(-6.0, 0, 0))


func on_flagship_dead(_f: Flagship) -> void:
	for f in foes.duplicate():
		if is_instance_valid(f):
			f.die(null)
	for s in shots:
		if is_instance_valid(s.n):
			(s.n as Node).queue_free()
	shots.clear()
	phase = "win"
	win_t = 0.0
	objective.text = ""
	hud.banner("ПОБЕДА!\nКРИСТАЛЛЫ ВОЗВРАЩЕНЫ!", 4.5)
	Sfx.stop_music()
	Sfx.play("win", 0.0)
	for h in heroes:
		if not h.out:
			h.score += 3000 + saved * 500 / maxi(1, heroes.size())
	Engine.time_scale = 0.4
	get_tree().create_timer(1.4, true, false, true).timeout.connect(func(): Engine.time_scale = 1.0)


func nearest_ship(p: Vector3) -> Node3D:
	var best: Node3D = null
	var bd := INF
	for h in heroes:
		if h.pilot and h.is_active():
			var d: float = h.global_position.distance_to(p)
			if d < bd:
				bd = d
				best = h
	return best


func nearest_foe(p: Vector3) -> Node3D:
	var best: Node3D = null
	var bd := INF
	for f in foes:
		if is_instance_valid(f) and not f.dead and f.position.x < play_rect().end.x + 1.0:
			var d: float = f.global_position.distance_to(p)
			if d < bd:
				bd = d
				best = f
	if flag and not flag.intro and not flag.dead:
		for tg in flag.targets():
			var d: float = (tg.pos as Vector3).distance_to(p)
			if d < bd and (tg.pod != null or flag.pods_alive() == 0):
				bd = d
				best = (tg.pod.node if tg.pod != null else flag.core)
	return best


func nearest_capsule(p: Vector3) -> Node3D:
	for c in pickups:
		if is_instance_valid(c.n) and c.kind == "capsule":
			return c.n
	return null


func nearest_enemy_shot(p: Vector3) -> Vector3:
	var best := Vector3.INF
	var bd := INF
	for s in shots:
		if s.team == 1 and is_instance_valid(s.n):
			var q: Vector3 = (s.n as Node3D).position
			var d := q.distance_to(p)
			if d < bd:
				bd = d
				best = q
	return best


# ------------------------------------------------------------------ СНАРЯДЫ

func shoot(at: Vector3, v: Vector3, team_id: int, dmg: float, col: Color, owner_n: Node, banana: bool = false) -> void:
	if _shot_mesh == null:
		var cm := CapsuleMesh.new()
		cm.radius = 0.055
		cm.height = 1.0
		_shot_mesh = cm
		var sm := SphereMesh.new()
		sm.radius = 0.2
		sm.height = 0.4
		sm.radial_segments = 12
		sm.rings = 6
		_orb_mesh = sm
	var key := col.to_html() + ("b" if banana else "")
	if not _shot_mats.has(key):
		_shot_mats[key] = Models.glow(col, 4.0)
	var m := MeshInstance3D.new()
	m.mesh = _shot_mesh if team_id == 0 else _orb_mesh
	m.material_override = _shot_mats[key]
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	m.position = at
	if team_id == 0 and v.length() > 0.1:
		m.rotation.z = atan2(v.y, v.x) - PI / 2
	if banana:
		# банан-бомба: жёлтый полумесяц из двух шариков
		m.scale = Vector3(1.4, 0.7, 0.7)
	shots.append({"n": m, "v": v, "team": team_id, "dmg": dmg, "owner": owner_n, "life": 3.0, "banana": banana})


func _shots_tick(dt: float) -> void:
	var r := play_rect().grow(3.0)
	var keep: Array = []
	for s in shots.duplicate():
		# снаряд мог исчезнуть прямо во время этого цикла (например, флагман взорвался
		# и убрал все выстрелы) — такие пропускаем
		if not is_instance_valid(s.n):
			continue
		var n: MeshInstance3D = s.n
		n.position += (s.v as Vector3) * dt
		s.life -= dt
		if s.banana:
			n.rotation.z += dt * 8.0
		var hit := false
		if s.team == 0:
			for f in foes:
				if not is_instance_valid(f) or f.dead:
					continue
				if f.position.distance_to(n.position) < f.radius + 0.25:
					f.take_damage(s.dmg, s.owner)
					Fx.spark(self, n.position, (s.n as MeshInstance3D).material_override.albedo_color, 0.5)
					if s.owner is Hero:
						(s.owner as Hero).add_super(0.5)
					hit = true
					break
			if not hit and flag and not flag.dead and not flag.intro:
				for tg in flag.targets():
					if (tg.pos as Vector3).distance_to(n.position) < float(tg.r) + 0.2:
						flag.take_damage(s.dmg, tg.pod, s.owner)
						Fx.spark(self, n.position, Color("ffd080"), 0.6)
						if s.owner is Hero:
							(s.owner as Hero).add_super(0.5)
							(s.owner as Hero).score += 10
						hit = true
						break
		else:
			for h in heroes:
				if h.pilot and h.is_active() and h.global_position.distance_to(n.position) < 0.62:
					if h.take_hit(null, s.dmg, Vector3.ZERO, false):
						Fx.explosion(self, n.position, 0.6, false)
					hit = true
					break
		if hit or s.life <= 0.0 or not r.has_point(Vector2(n.position.x, n.position.y)):
			n.queue_free()
		else:
			keep.append(s)
	shots = keep.filter(func(k): return is_instance_valid(k.n))


## Мега-залп тобота: урон всем на экране и стирание вражеских снарядов.
func mega_volley(h: Hero, dmg: float) -> void:
	var r := play_rect().grow(1.0)
	for f in foes.duplicate():
		if is_instance_valid(f) and not f.dead and r.has_point(Vector2(f.position.x, f.position.y)):
			Fx.hit_flash(self, f.global_position, h.data.primary, 1.4)
			f.take_damage(dmg, h)
	if flag and not flag.dead and not flag.intro:
		# по флагману — один сильный удар в ближайшую уязвимую цель
		var tl: Array = flag.targets()
		var tg: Dictionary = tl[0]
		for o in tl:
			if (o.pos as Vector3).distance_to(h.global_position) < (tg.pos as Vector3).distance_to(h.global_position) and (o.pod != null or flag.pods_alive() == 0):
				tg = o
		flag.take_damage(dmg * 1.3, tg.pod, h)
		Fx.hit_flash(self, tg.pos, h.data.primary, 2.5)
	for s in shots:
		if s.team == 1 and is_instance_valid(s.n):
			Fx.spark(self, (s.n as Node3D).position, Color("ffffff"), 0.4)
			(s.n as Node).queue_free()
	shots = shots.filter(func(s): return s.team == 0 and is_instance_valid(s.n))


## Мега-лазер флагмана — бьёт по всем кораблям на этой высоте.
func laser_row(y: float, half: float, dmg: float) -> void:
	for h in heroes:
		if h.pilot and h.is_active() and absf(h.global_position.y - y) < half:
			h.take_hit(null, dmg, Vector3.ZERO, false)


func _contacts() -> void:
	for h in heroes:
		if not h.pilot or not h.is_active():
			continue
		for f in foes:
			if not is_instance_valid(f) or f.dead:
				continue
			if f.global_position.distance_to(h.global_position) < f.radius + 0.5:
				if h.take_hit(null, f.contact_dmg * float(Game.diff().enemy_dmg), Vector3.ZERO, false):
					if f.kind == "mine":
						f.die(null)
					elif f.kind != "generator":
						f.take_damage(3.0, h)


# ------------------------------------------------------------------ КАПСУЛЫ И УСИЛЕНИЯ

func drop_capsule(at: Vector3) -> void:
	_spawn_pickup("capsule", at)


func capsule_lost() -> void:
	Fx.text(self, Vector3(cam_x - 6.0, CAM_Y + 3.0, 0), "КАПСУЛУ УТАЩИЛИ!", Color("ff8a8a"), 56, 1.2)


func _spawn_pickup(kind: String, at: Vector3) -> void:
	var n := Node3D.new()
	add_child(n)
	n.position = Vector3(at.x, clampf(at.y, 0.0, 9.0), 0)
	match kind:
		"capsule":
			Models.cap(n, 0.32, 1.0, Vector3.ZERO, Models.mat(Color("e8ecf2"), 0.8, 0.2), Vector3(0, 0, PI / 2))
			Models.sph(n, 0.3, Vector3.ZERO, Models.glow(Color("5affd0"), 4.0), Vector3(1.4, 0.9, 0.9))
		"power":
			Models.sph(n, 0.42, Vector3.ZERO, Models.glow(Color(1.0, 0.6, 0.1, 0.5), 2.5))
			var l := Label3D.new()
			l.text = "P"
			l.font_size = 96
			l.pixel_size = 0.008
			l.outline_size = 14
			l.modulate = Color("fff2a0")
			l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			l.no_depth_test = true
			n.add_child(l)
		"heal":
			Models.sph(n, 0.42, Vector3.ZERO, Models.glow(Color(0.2, 1.0, 0.4, 0.5), 2.5))
			Models.box(n, Vector3(0.5, 0.15, 0.15), Vector3.ZERO, Models.glow(Color("ffffff"), 3.0))
			Models.box(n, Vector3(0.15, 0.5, 0.15), Vector3.ZERO, Models.glow(Color("ffffff"), 3.0))
	pickups.append({"n": n, "kind": kind, "t": 0.0})


func _pickups_tick(dt: float) -> void:
	var keep: Array = []
	for p in pickups:
		var n: Node3D = p.n
		p.t += dt
		n.rotation.y += dt * 2.0
		n.position.y += sin(p.t * 3.0) * dt * 0.4
		n.position.x -= dt * 1.0
		var taken := false
		for h in heroes:
			if h.pilot and h.is_active() and h.global_position.distance_to(n.position) < 1.1:
				_take_pickup(h, String(p.kind), n.position)
				taken = true
				break
		if taken or n.position.x < cam_x - 13.0:
			if not taken and p.kind == "capsule":
				capsule_lost()
			n.queue_free()
		else:
			keep.append(p)
	pickups = keep


func _take_pickup(h: Hero, kind: String, at: Vector3) -> void:
	match kind:
		"capsule":
			saved += 1
			if mission == 2:
				counter += 1
				_update_objective()
			h.score += 500
			h.hp = minf(h.max_hp, h.hp + 12.0)
			Fx.text(self, at + Vector3(0, 1.2, 0), "КАПСУЛА СПАСЕНА!", Color("5affd0"), 64, 1.0)
			Fx.burst(self, at, Color("5affd0"), 1.6, 0.3)
			Sfx.play("win", 0.05, -6.0)
		"power":
			h.pilot.power_lv = mini(3, h.pilot.power_lv + 1)
			Fx.text(self, at + Vector3(0, 1.2, 0), "ПУШКА x%d!" % h.pilot.power_lv, Color("ffd060"), 64, 1.0)
			Sfx.play("confirm", 0.0)
		"heal":
			h.hp = minf(h.max_hp, h.hp + 40.0)
			Fx.text(self, at + Vector3(0, 1.2, 0), "+ЗДОРОВЬЕ", Color("7dff9a"), 64, 1.0)
			Sfx.play("confirm", 0.0)


# ------------------------------------------------------------------ ПРОИГРЫШ И ПРОДОЛЖЕНИЕ

func on_hero_out(_h: Hero) -> void:
	if _alive_heroes().is_empty():
		_prev_phase = phase
		phase = "over"
		over_t = 0.0
		hud.show_continue(continues_left)


func _over_phase(dt: float) -> void:
	over_t += dt
	var left := 10.0 - over_t
	hud.update_continue(left, continues_left)
	if continues_left != 0 and over_t > 0.6:
		for h in heroes:
			if Pads.just(h.device, "confirm") or Pads.just(h.device, "start") or (smoke and over_t > 1.0):
				if continues_left > 0:
					continues_left -= 1
				for hh in heroes:
					hh.revive()
				phase = _prev_phase
				hud.hide_continue()
				return
	if left <= 0.0 or continues_left == 0 and over_t > 3.0:
		_finish(false)
