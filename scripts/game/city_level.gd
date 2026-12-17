extends "res://scripts/game/level.gd"
## РАУНД 6 «ИСКРОГРАД» — большой город, камера сверху.
## Тоботы ходят по улицам во все стороны и превращаются в машины (X).
## По городу ездят мирные машины (стоят на красный свет) и гуляют роботы-жители (♥) —
## их обижать нельзя: за это штраф.
##
## Задания идут по очереди (после каждого — контрольная точка):
##   1. Догнать машину грабителей банка и разбить её.
##   2. Пожар: подъехать к пожарной части, взять водомёт и потушить 3 дома.
##   3. Собрать 8 деталей по дворам (их охраняют дроны).
##   4. Освободить заложников из 3 клеток в гаражах (сначала победить охрану).
##   5. Пойти за дроном-разведчиком к секретной базе и взорвать генератор.
##   6. Гонка: проехать 8 ворот, пока не кончилось время.
## Финал — кайдзю ГРОМОЗАВР выходит из залива на Площадь Искр.

const CityFoeScript := preload("res://scripts/game/city_foe.gd")
const KaijuScript := preload("res://scripts/game/kaiju.gd")
const CAM_H := 16.5
const CAM_BACK := 11.0
const ARENA := Rect2(58.0, 58.0, 32.0, 32.0)    # Площадь Искр с улицами вокруг
const LEASH := 13.0                              # как далеко игроки могут разойтись

const MISSIONS := [
	{"title": "ДОГОНИ ГРАБИТЕЛЕЙ!", "radio": "Грабители удирают от банка! Догони их машину и разбей!"},
	{"title": "ПОЖАР!", "radio": "Горят дома! Водомёт уже у тебя: держи ВЫСТРЕЛ и лей воду на огонь. Красный кран у дома тоже тушит — просто подойди к нему!"},
	{"title": "СОБЕРИ ДЕТАЛИ", "radio": "Дроны банды раскидали детали по дворам. Собери 8 штук!"},
	{"title": "ОСВОБОДИ ЗАЛОЖНИКОВ", "radio": "Банда заперла жителей в клетках у гаражей! Победи охрану и открой клетки!"},
	{"title": "НАЙДИ СЕКРЕТНУЮ БАЗУ", "radio": "Наш дрон-разведчик знает, где база банды. Иди за ним!"},
	{"title": "ГОНКА ПО ВОРОТАМ", "radio": "Проверим скорость! Проедь все ворота, пока не кончилось время. Лучше — машиной (X)!"},
	{"title": "ПОБЕДИ ГРОМОЗАВРА!", "radio": "ТРЕВОГА! Из залива вышел огромный ящер ГРОМОЗАВР! Защити Площадь Искр!"},
]
const RACE := [Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1), Vector2i(3, 2), Vector2i(3, 3), Vector2i(2, 3), Vector2i(1, 3), Vector2i(1, 2)]

var map: CityMap
var traffic: CityTraffic
var minimap: MiniMap
var objective: Label
var counter_l: Label
var radio_l: Label
var weapon_huds: Array = []
var mission := -1
var m_step := 0
var m_t := 0.0
var cp_pos := Vector3.ZERO          # контрольная точка: здесь появляются тоботы
var focus := Vector3.ZERO
var getaway: CityFoe = null
var fires: Array = []               # {node, pos, hp, r, flames, light}
var parts_left: Array = []          # Pickup деталей
var parts_got := 0
var cages: Array = []               # {node, pos, guards, open_t, done, label, bars}
var scout: Node3D = null
var scout_path: Array = []
var scout_i := 0
var gen: CityFoe = null
var gates: Array = []               # MeshInstance3D ворот гонки
var gate_i := 0
var race_t := -1.0
var kaiju: Kaiju = null
var ped_hurts := 0
var _radio_t := 0.0
var _fade_t := 0.0
var _gang_t := 25.0
var _supply_t := 30.0
var _ram_cd := {}
var _boss_intro_t := 0.0
## Кинопролёт в начале раунда (режим «Максимум»): камера с уровня улицы поднимается
## над перекрёстком и переходит в обычный вид сверху.
const FLY_T := 5.5
var _fly_t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	level_id = 6
	free_z = true
	weapons_on = true
	boss_top = true
	car_speed_k = 1.35
	cfg = {"name": "РАУНД 6\nИСКРОГРАД", "end": 99999.0, "waves": []}
	continues_left = int(Game.diff().continues)
	_env()
	map = CityMap.new()
	map.look_max = Game.gfx_max()
	map.build(self)
	traffic = CityTraffic.new()
	traffic.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(traffic)
	traffic.setup(self, map, 14, 18)
	cam = Camera3D.new()
	cam.fov = 50.0
	cam.far = 260.0
	add_child(cam)
	cam.current = true
	cp_pos = Vector3(CityMap.road_center(1), 0, CityMap.road_center(1))
	for i in Game.players.size():
		make_hero(i, cp_pos + Vector3(i * 1.6 - 1.0, 0, i * 0.8))
	# у каждого тобота в городе — своя пушка (бесконечная), стреляет и из машины
	for hh in heroes + partners:
		if is_instance_valid(hh) and hh.weapons:
			hh.weapons.give("cannon")
	focus = cp_pos
	_update_camera(1.0)
	if Game.gfx_max():
		_fly_t = FLY_T
	hud = HudScript.new()
	hud.level = self
	add_child(hud)
	_build_ui()
	_build_pause()
	hud.banner(String(cfg.name), 2.5)
	_place_loot()
	Sfx.music("music_level6")
	phase = "city"
	var first := clampi(start_wave - 1, 0, MISSIONS.size() - 1) if start_wave > 0 else 0
	if start_at_boss:
		first = MISSIONS.size() - 1
	get_tree().create_timer(1.6 + (FLY_T if _fly_t > 0.0 else 0.0), false).timeout.connect(func(): _start_mission(first))


# ------------------------------------------------------------------ МИР

func _env() -> void:
	CityLook.setup(self, Game.gfx_max())


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 6
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	objective = UiKit.label("", 34, Color("ffe14a"), 10)
	objective.set_anchors_preset(Control.PRESET_CENTER_TOP)
	objective.size = Vector2(900, 46)
	objective.position = Vector2(-450, 54 if heroes.size() < 3 else 96)
	root.add_child(objective)
	counter_l = UiKit.label("", 28, Color("ffffff"), 8)
	counter_l.set_anchors_preset(Control.PRESET_CENTER_TOP)
	counter_l.size = Vector2(900, 36)
	counter_l.position = Vector2(-450, objective.position.y + 40)
	root.add_child(counter_l)
	radio_l = UiKit.label("", 24, Color("aef0ff"), 8)
	radio_l.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	radio_l.size = Vector2(1100, 70)
	radio_l.position = Vector2(-550, -170)
	radio_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(radio_l)
	minimap = MiniMap.new()
	minimap.setup(self, Rect2(0, 0, CityMap.SIZE, CityMap.SIZE), 180.0)
	minimap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	minimap.position = Vector2(-16 - 180, 96 if heroes.size() < 2 else 100)
	root.add_child(minimap)
	for i in heroes.size():
		var wh := WeaponHud.new()
		root.add_child(wh)
		wh.setup(heroes[i], i)
		weapon_huds.append(wh)


func radio(text: String, t: float = 5.0) -> void:
	radio_l.text = "ШТАБ: " + text
	radio_l.modulate.a = 1.0
	_radio_t = t
	Sfx.play("select", 0.0, -4.0)


## Оружие, бонусы, монетки и тайники по всему городу.
func _place_loot() -> void:
	var spots: Array = []
	for b in map.lots:
		if b == CityMap.PLAZA:
			continue
		for p in map.lots[b]:
			spots.append(p)
	var rng := RandomNumberGenerator.new()
	rng.seed = 66
	# оружие сразу рядом со стартом — чтобы было с чем начать
	Pickup.spawn(self, "weapon", cp_pos + Vector3(3.0, 0.6, 0), {"weapon": "blaster"})
	Pickup.spawn(self, "weapon", cp_pos + Vector3(-3.0, 0.6, 2.0), {"weapon": "rocket"})
	var guns := ["laser", "plasma", "freeze", "bubble", "rocket", "blaster", "laser", "freeze"]
	var bonus := ["medkit", "shield", "speed", "magnet", "charge", "medkit", "shield", "speed", "charge", "medkit"]
	for i in spots.size():
		var p: Vector3 = spots[(i * 7) % spots.size()] + Vector3(0, 0.6, 0)
		if i < guns.size():
			Pickup.spawn(self, "weapon", p, {"weapon": guns[i]})
		elif i < guns.size() + bonus.size():
			Pickup.spawn(self, String(bonus[i - guns.size()]), p)
	# тайники с сокровищами — в парке и в дальних дворах
	for p in [CityMap.block_center(CityMap.PARK) + Vector3(-6.5, 0.6, 6.5), Vector3(CityMap.SIZE - 3.0, 0.6, 3.0), Vector3(3.0, 0.6, CityMap.SIZE - 3.0)]:
		Pickup.spawn(self, "chest", p, {"tag": "secret"})
	# дорожки монеток вдоль улиц
	for k in [1, 3, 4]:
		var z := CityMap.road_center(k)
		var x0 := rng.randf_range(10.0, 90.0)
		for j in 7:
			Pickup.spawn(self, "coin", Vector3(x0 + j * 2.2, 0.6, z))
		var x := CityMap.road_center(k)
		var z0 := rng.randf_range(10.0, 90.0)
		for j in 7:
			Pickup.spawn(self, "coin", Vector3(x, 0.6, z0 + j * 2.2))


# ------------------------------------------------------------------ КАДР

func _physics_process(dt: float) -> void:
	_pause_input()
	if paused:
		return
	_combine_tick()
	if heroes.size() > 1 and giant == null:
		combine_meter = minf(100.0, combine_meter + dt * 100.0 / COMBINE_TIME)
	traffic.tick(dt)
	_ram_tick(dt)
	_radio_tick(dt)
	loot = loot.filter(func(p): return is_instance_valid(p))
	match phase:
		"city":
			m_t += dt
			_mission_tick(dt)
			_ambient_tick(dt)
		"boss":
			_boss_tick(dt)
		"win":
			win_t += dt
			for h in heroes:
				if not h.out:
					h.vel = Vector3.ZERO
			if win_t > 4.5:
				_finish(true)
		"over":
			_over_phase(dt)
	if smoke:
		_smoke_assist(dt)
	_update_camera(dt)
	_fade_t -= dt
	if _fade_t <= 0.0:
		_fade_t = 0.1
		var pts: Array = []
		for h in _targets():
			pts.append((h as Node3D).global_position)
		map.fade_near(pts, cam.global_position)


func _radio_tick(dt: float) -> void:
	if _radio_t > 0.0:
		_radio_t -= dt
		radio_l.modulate.a = clampf(_radio_t, 0.0, 1.0)


func _update_camera(dt: float) -> void:
	var pts: Array = []
	for h in _targets():
		pts.append((h as Node3D).global_position)
	if phase == "boss" and kaiju and is_instance_valid(kaiju) and kaiju.intro:
		pts = [kaiju.global_position]
	var c := focus
	if not pts.is_empty():
		c = Vector3.ZERO
		for p in pts:
			c += p
		c /= pts.size()
		c.y = 0.0
	var spread := 0.0
	for p in pts:
		spread = maxf(spread, (p as Vector3).distance_to(c))
	focus = focus.lerp(c, minf(1.0, dt * 5.0)) if dt < 1.0 else c
	cam_x = focus.x
	var k := 1.0 + spread * 0.04 + (0.25 if phase == "boss" else 0.0) + (0.25 if giant else 0.0)
	zoom = move_toward(zoom, 0.0, dt * 2.0)
	k -= zoom * 0.15
	var target := focus + Vector3(0, CAM_H * k, CAM_BACK * k)
	cam.position = cam.position.lerp(target, minf(1.0, dt * 6.0)) if dt < 1.0 else target
	var off := Vector3.ZERO
	if shake_t > 0.0:
		shake_t -= dt
		off = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * shake_amp * (shake_t / 0.3)
	cam.look_at(focus + Vector3(0, 0.5, 0) + off * 0.5, Vector3.UP)
	if _fly_t > 0.0:
		_fly_t = maxf(0.0, _fly_t - minf(dt, 0.1))
		var u := smoothstep(0.0, 1.0, 1.0 - _fly_t / FLY_T)
		# дуга: низко по улице к перекрёстку, потом вверх
		var p0 := cp_pos + Vector3(-1.2, 1.7, 30.0)
		var p1 := cp_pos + Vector3(6.0, 6.0, 16.0)
		var pos := p0.lerp(p1, u).lerp(p1.lerp(target, u), u)
		var look := (cp_pos + Vector3(0, 2.2, -18.0)).lerp(focus + Vector3(0, 0.5, 0), u)
		cam.position = pos
		cam.look_at(look, Vector3.UP)


## Держим бойцов вне домов, в городе и (во время боя с кайдзю) на площади.
func clamp_fighter(f: Fighter) -> void:
	if f is Kaiju:
		return
	f.position = map.push_out(f.position, 0.42 * f.size, f.position.y)
	if phase == "boss" and kaiju and not kaiju.intro:
		f.position.x = clampf(f.position.x, ARENA.position.x, ARENA.end.x)
		f.position.z = clampf(f.position.z, ARENA.position.y, ARENA.end.y)
	elif f.team == 0 and heroes.size() > 1 and f is Hero and not (f as Hero).twin_leader:
		var d := f.position - focus
		d.y = 0.0
		if d.length() > LEASH:
			var y := f.position.y
			f.position = focus + d.normalized() * LEASH
			f.position.y = y


func at_arena_edge(_f: Fighter, _dir: int) -> bool:
	return false


func respawn_pos(h: Hero) -> Vector3:
	var p := cp_pos
	for o in heroes:
		if o != h and o.is_active():
			p = o.global_position
			break
	if phase == "boss":
		p = Vector3(ARENA.position.x + 3.0 + h.player_index * 2.0, 0, ARENA.end.y - 3.0)
	p = map.push_out(p + Vector3(1.5, 0, 1.0), 0.6)
	p.y = 6.0
	return p


## Бот (на проверке и напарники) идёт к цели задания, если рядом нет врагов.
func bot_goal(h: Hero) -> Vector3:
	if phase != "city":
		return Vector3.INF
	var g := _goals()
	if g.is_empty():
		return Vector3.INF
	var best: Vector3 = g[0]
	for p in g:
		if (p as Vector3).distance_to(h.global_position) < best.distance_to(h.global_position):
			best = p
	if mission == 1 and m_step == 1:
		# к пожару подходим с улицы, не вплотную
		best = CityMap.snap_to_road(best)
	if mission == 4 and scout:
		best = scout.global_position + Vector3(-2.0, 0, 0)
	return map.push_out(best, 0.8)


## Водяная пушка Огнеборца L: гасит пожары, до которых достаёт струя.
func douse(from: Vector3, dir: Vector3, reach: float, dt: float) -> void:
	if mission != 1 or m_step != 1:
		return
	for f in fires:
		if float(f.hp) <= 0.0:
			continue
		var d: Vector3 = (f.pos as Vector3) - from
		d.y = 0.0
		if d.length() > reach + float(f.r) or (d.length() > 1.0 and d.normalized().dot(dir) < 0.6):
			continue
		f.hp = float(f.hp) - 45.0 * dt
		if float(f.hp) <= 0.0:
			_fire_out(f)


## Бот стреляет водой в ближайший пожар, если стоит рядом.
func bot_target(h: Hero) -> Vector3:
	if mission != 1 or m_step != 1 or not h.weapons or h.weapons.cur != "hose":
		return Vector3.INF
	for f in fires:
		if float(f.hp) > 0.0 and h.global_position.distance_to(f.pos) < float(f.r) + 5.0:
			return f.pos
	return Vector3.INF


# ------------------------------------------------------------------ ЗАДАНИЯ

func _start_mission(i: int) -> void:
	mission = i
	m_step = 0
	m_t = 0.0
	var m: Dictionary = MISSIONS[i]
	objective.text = String(m.title)
	counter_l.text = ""
	radio(String(m.radio), 6.0)
	hud.banner("ЗАДАНИЕ %d\n%s" % [i + 1, m.title] if i < MISSIONS.size() - 1 else "ФИНАЛ!\n" + String(m.title), 2.5)
	# контрольная точка: после поражения тоботы вернутся сюда
	var alive := _alive_heroes()
	if not alive.is_empty():
		cp_pos = map.push_out((alive[0] as Hero).global_position, 0.8)
	match i:
		0:
			var at := CityMap.snap_to_road(CityMap.block_center(CityMap.BANK) + Vector3(0, 0, -12))
			getaway = spawn_foe("getaway", at)
			getaway.crew = 2 + mini(1, heroes.size() - 1)
		1:
			_start_fire()
		2:
			_start_parts()
		3:
			_start_cages()
		4:
			_start_scout()
		5:
			_start_race()
		6:
			_start_kaiju()


func _mission_done() -> void:
	Sfx.play("win", 0.0, -4.0)
	hud.banner("ЗАДАНИЕ ВЫПОЛНЕНО!", 2.0)
	for h in heroes:
		if not h.out:
			h.score += 1000
			h.add_super(30.0)
	combine_meter = minf(100.0, combine_meter + 20.0)
	counter_l.text = ""
	var next := mission + 1
	mission = -1
	# награда: бонус рядом с тоботами
	var c := focus
	Pickup.spawn(self, ["medkit", "charge", "shield"][next % 3], map.push_out(c + Vector3(2.0, 0, 1.0), 0.8) + Vector3(0, 0.6, 0))
	get_tree().create_timer(3.0, false).timeout.connect(func(): _start_mission(next))


func _mission_tick(dt: float) -> void:
	match mission:
		0:
			if getaway and (not is_instance_valid(getaway) or getaway.is_dead()):
				getaway = null
			var robbers := enemies.filter(func(e): return is_instance_valid(e) and e is Monkey and (e as Monkey).kind == "robber")
			if getaway == null and robbers.is_empty() and m_t > 1.0:
				_mission_done()
			elif getaway == null:
				counter_l.text = "Поймай грабителей: %d" % robbers.size()
			else:
				counter_l.text = "Машина грабителей: %d%%" % int(getaway.hp / getaway.max_hp * 100.0)
		1:
			_fire_tick(dt)
		2:
			counter_l.text = "Детали: %d / 8" % parts_got
			if parts_got >= 8:
				_mission_done()
		3:
			_cages_tick(dt)
		4:
			_scout_tick(dt)
		5:
			_race_tick(dt)


## Цели задания для мини-карты и для ботов.
func _goals() -> Array:
	var g: Array = []
	match mission:
		0:
			if getaway and is_instance_valid(getaway):
				g.append(getaway.global_position)
			else:
				for e in enemies:
					if is_instance_valid(e) and e is Monkey and (e as Monkey).kind == "robber":
						g.append((e as Node3D).global_position)
		1:
			if m_step == 0:
				g.append(_fire_station_door())
			else:
				for f in fires:
					if float(f.hp) > 0.0:
						g.append(f.hyd_pos)
		2:
			for p in parts_left:
				if is_instance_valid(p):
					g.append((p as Node3D).global_position)
		3:
			for c in cages:
				if c.done:
					continue
				# сначала охрана клетки, потом сама клетка
				var guard_at := []
				for gd in c.guards:
					if is_instance_valid(gd) and not (gd as Fighter).is_dead():
						guard_at.append((gd as Node3D).global_position)
				if guard_at.is_empty():
					g.append(c.pos)
				else:
					g.append_array(guard_at)
		4:
			if scout:
				g.append(scout.global_position)
			elif gen and is_instance_valid(gen):
				g.append(gen.global_position)
		5:
			if gate_i < gates.size():
				g.append((gates[gate_i] as Node3D).global_position)
	return g


# --- 1. погоня — см. _start_mission

# --- 2. пожар

func _fire_station_door() -> Vector3:
	var c := CityMap.block_center(CityMap.FIRE_STATION)
	var lot := (CityMap.PERIOD - CityMap.ROAD - CityMap.WALK * 2.0) * 0.5
	return Vector3(c.x - lot * 0.5, 0, CityMap.road_center(CityMap.FIRE_STATION.y))


func _fire_tick(dt: float) -> void:
	if m_step == 0:
		counter_l.text = "Иди к пожарной части (жёлтая звезда на карте)"
		var door := _fire_station_door()
		for h in _targets():
			if (h as Node3D).global_position.distance_to(door) < 5.0:
				m_step = 1
				for hh in heroes + partners:
					if is_instance_valid(hh) and hh.weapons:
						hh.weapons.give("hose")
						hh.weapons.cur = "hose"
				hud.banner("ВОДОМЁТ!\nжми ВЫСТРЕЛ и туши огонь", 2.5)
				radio("Водомёт у тебя! Держи кнопку выстрела и направь воду на огонь.", 5.0)
				Sfx.play("powerup", 0.0)
				_light_fires()
				break
		return
	var left := 0
	for f in fires:
		if float(f.hp) <= 0.0:
			continue
		left += 1
		var k: float = float(f.hp) / 100.0
		for fl in f.flames:
			var n := fl as Node3D
			var base: Vector3 = n.get_meta("s")
			n.scale = base * (0.35 + 0.65 * k) * (1.0 + sin(m_t * 13.0 + n.position.x * 3.0) * 0.15)
		(f.light as OmniLight3D).light_energy = 2.0 * k + sin(m_t * 20.0) * 0.3
		f.smoke_t = float(f.smoke_t) - dt
		if float(f.smoke_t) <= 0.0:
			f.smoke_t = 0.25
			Fx.dust(self, (f.pos as Vector3) + Vector3(randf_range(-1.5, 1.5), float(f.top), randf_range(-1.5, 1.5)), 2, 0.4)
		# кран: рядом стоит тобот — струя воды бьёт в огонь
		var near_hyd := not heroes_in_radius(f.hyd_pos, 2.2).is_empty()
		if near_hyd:
			f.hp = float(f.hp) - 16.0 * dt
			f.spray_t = float(f.spray_t) - dt
			if float(f.spray_t) <= 0.0:
				f.spray_t = 0.07
				var from: Vector3 = (f.hyd_pos as Vector3) + Vector3(0, 1.2, 0)
				var to: Vector3 = (f.pos as Vector3) + Vector3(randf_range(-1, 1), float(f.top) * 0.5, randf_range(-1, 1))
				Shot.fire(self, from, (to - from).normalized() + Vector3(0, 0.25, 0), {"kind": "water", "dmg": 0.0, "speed": 12.0, "col": Color(0.6, 0.85, 1.0, 0.8), "life": 0.5, "radius": 0.5})
			if float(f.hp) <= 0.0:
				_fire_out(f)
				continue
		# огонь обжигает того, кто стоит вплотную (чуть-чуть)
		for h in heroes_in_radius(f.pos, float(f.r) - 0.5):
			if randf() < dt * 1.5:
				(h as Hero).take_hit(null, 4.0, Vector3.ZERO, false, 0.1)
	counter_l.text = "Пожаров осталось: %d" % left
	if left == 0:
		for hh in heroes + partners:
			if is_instance_valid(hh) and hh.weapons:
				hh.weapons.take_away("hose")
		_mission_done()


## Пожар: водомёт выдаём сразу, у каждого горящего дома — пожарный кран.
func _start_fire() -> void:
	m_step = 1
	for hh in heroes + partners:
		if is_instance_valid(hh) and hh.weapons:
			hh.weapons.give("hose")
			hh.weapons.cur = "hose"
	hud.banner("ВОДОМЁТ!\nжми ВЫСТРЕЛ и туши огонь", 2.5)
	Sfx.play("powerup", 0.0)
	_light_fires()


func _light_fires() -> void:
	fires.clear()
	var blocks := [Vector2i(1, 0), Vector2i(2, 1), Vector2i(1, 2)]
	for b in blocks:
		var best: Array = []
		for idx in map.by_block.get(b, []):
			var r: Array = map.rects[idx]
			if r[2] is MeshInstance3D:
				best = r
				break
		if best.is_empty():
			continue
		var rr: Rect2 = best[0]
		var h: float = best[1]
		var c := Vector3(rr.get_center().x, 0, rr.get_center().y)
		var node := Node3D.new()
		add_child(node)
		node.position = c
		var flames: Array = []
		var mat := Models.glow(Color("ff7a1a"), 3.0)
		var mat2 := Models.glow(Color("ffd23a"), 3.5)
		for i in 7:
			var a := i * TAU / 7.0
			var p := Vector3(cos(a) * rr.size.x * 0.5, randf_range(0.5, h * 0.8), sin(a) * rr.size.y * 0.5)
			var s := Vector3(1.0, 1.8, 1.0) * randf_range(0.8, 1.3)
			var f := Models.sph(node, 0.7, p, mat if i % 2 == 0 else mat2, s)
			f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			f.set_meta("s", s)
			flames.append(f)
		var top := Models.sph(node, 1.2, Vector3(0, h + 0.8, 0), mat, Vector3(1.4, 1.6, 1.4))
		top.set_meta("s", Vector3(1.4, 1.6, 1.4))
		flames.append(top)
		var light := OmniLight3D.new()
		light.light_color = Color("ff8a3a")
		light.omni_range = 9.0
		light.position = Vector3(0, 2.0, 0)
		node.add_child(light)
		var lbl := Label3D.new()
		lbl.text = "ПОЖАР!"
		lbl.font = UiKit.title_font()
		lbl.font_size = 110
		lbl.pixel_size = 0.012
		lbl.modulate = Color("ffb04a")
		lbl.outline_size = 18
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.position = Vector3(0, h + 3.0, 0)
		node.add_child(lbl)
		# пожарный кран на тротуаре у горящего дома (со стороны улицы)
		var road := CityMap.snap_to_road(c)
		var hyd_at := road + (c - road).normalized() * 4.9
		hyd_at.y = 0.0
		var hyd := _hydrant(hyd_at)
		fires.append({"node": node, "pos": c, "hp": 100.0, "r": maxf(rr.size.x, rr.size.y) * 0.5 + 2.2, "flames": flames, "light": light, "smoke_t": 0.0, "top": h, "label": lbl,
			"hyd": hyd, "hyd_pos": hyd_at, "spray_t": 0.0})


## Красный пожарный кран: подошёл тобот — кран сам бьёт струёй в горящий дом.
func _hydrant(at: Vector3) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	n.position = at
	var red := Models.mat(Color("d02a1e"), 0.4, 0.4)
	var steel := Models.mat(Color("c8ccd2"), 0.8, 0.3)
	Models.cyl(n, 0.32, 0.9, Vector3(0, 0.45, 0), red)
	Models.sph(n, 0.3, Vector3(0, 0.92, 0), red, Vector3(1, 0.7, 1))
	Models.cyl(n, 0.1, 0.25, Vector3(0, 1.15, 0), steel)
	for s in [-1.0, 1.0]:
		Models.cyl(n, 0.12, 0.3, Vector3(0.32 * s, 0.6, 0), steel, Vector3(0, 0, PI / 2))
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.6
	tm.outer_radius = 1.8
	ring.mesh = tm
	ring.material_override = Models.glow(Color("6ad8ff"), 1.5)
	ring.position.y = 0.05
	ring.name = "ring"
	n.add_child(ring)
	var l := Label3D.new()
	l.text = "КРАН"
	l.font = UiKit.title_font()
	l.font_size = 90
	l.pixel_size = 0.012
	l.modulate = Color("8ad8ff")
	l.outline_size = 16
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = Vector3(0, 2.0, 0)
	n.add_child(l)
	return n


func _water_hit(p: Vector3) -> bool:
	for f in fires:
		if float(f.hp) <= 0.0:
			continue
		var d := p - (f.pos as Vector3)
		d.y = 0.0
		if d.length() < float(f.r):
			f.hp = float(f.hp) - 1.6
			if randf() < 0.3:
				Fx.particles(self, p, Color(0.9, 0.95, 1.0), 3, 2.0, 0.4, 0.1, 2.0)
			if float(f.hp) <= 0.0:
				_fire_out(f)
			return true
	return false


func _fire_out(f: Dictionary) -> void:
	for fl in f.flames:
		(fl as Node3D).visible = false
	(f.light as Node3D).visible = false
	(f.label as Label3D).text = "ПОТУШЕНО!"
	if f.has("hyd") and is_instance_valid(f.hyd):
		var r := (f.hyd as Node3D).get_node_or_null("ring")
		if r:
			r.visible = false
	(f.label as Label3D).modulate = Color("7dffb0")
	Fx.burst(self, (f.pos as Vector3) + Vector3(0, 2, 0), Color(0.85, 0.95, 1.0), 4.0, 0.6)
	Fx.text(self, (f.pos as Vector3) + Vector3(0, 3, 0), "+300", Color("ffe14a"), 64, 1.0)
	Sfx.play("powerup", 0.1)
	for h in heroes:
		h.score += 300
	var n: Node3D = f.node
	get_tree().create_timer(2.0, false).timeout.connect(func():
		if is_instance_valid(n):
			n.queue_free())


# --- 3. детали

func _start_parts() -> void:
	parts_got = 0
	parts_left.clear()
	var spots: Array = []
	for b in map.lots:
		if b == CityMap.PLAZA:
			continue
		for p in map.lots[b]:
			spots.append(p)
	spots.sort_custom(func(a, b): return (a as Vector3).distance_to(focus) < (b as Vector3).distance_to(focus))
	var picked: Array = []
	for i in spots.size():
		if picked.size() >= 8:
			break
		var p: Vector3 = spots[i]
		var far_enough := true
		for q in picked:
			if (q as Vector3).distance_to(p) < 12.0:
				far_enough = false
		if far_enough:
			picked.append(p)
	var i := 0
	while picked.size() < 8:
		picked.append(spots[i])
		i += 1
	for j in picked.size():
		var p: Vector3 = picked[j]
		parts_left.append(Pickup.spawn(self, "part", p + Vector3(0, 0.6, 0), {"tag": "part"}))
		if j % 2 == 0:
			spawn_foe("drone", p + Vector3(2.0, 1.8, 2.0))
		if j == 3 or j == 6:
			spawn_foe("rover", CityMap.snap_to_road(p))


# --- 4. заложники

func _start_cages() -> void:
	cages.clear()
	for b in CityMap.GARAGES:
		var lots: Array = map.lots.get(b, [])
		if lots.is_empty():
			continue
		var at: Vector3 = lots[lots.size() - 1]
		var node := Node3D.new()
		add_child(node)
		node.position = at
		var bar_m := Models.mat(Color("5a5e68"), 0.8, 0.35)
		Models.box(node, Vector3(2.4, 0.2, 2.4), Vector3(0, 0.1, 0), bar_m)
		Models.box(node, Vector3(2.4, 0.2, 2.4), Vector3(0, 2.3, 0), bar_m)
		var bars := Node3D.new()
		node.add_child(bars)
		for k in 12:
			var side := k / 3
			var t := (k % 3 - 1) * 0.7
			var p := [Vector3(t, 1.2, -1.1), Vector3(t, 1.2, 1.1), Vector3(-1.1, 1.2, t), Vector3(1.1, 1.2, t)][side] as Vector3
			Models.cyl(bars, 0.06, 2.1, p, bar_m)
		var lock := Models.box(node, Vector3(0.5, 0.5, 0.25), Vector3(0, 1.2, 1.2), Models.mat(Color("e0b020"), 0.8, 0.3, 0.4))
		lock.name = "lock"
		# внутри — житель-робот
		var inner := Node3D.new()
		node.add_child(inner)
		var parts := MechRig.build(inner, {"id": "host%d" % cages.size(), "rig": ["patrol", "medic", "d_light"][cages.size() % 3], "primary": [Color("ffb0d8"), Color("8ad8ff"), Color("b8ff8a")][cages.size() % 3], "scale": 0.6})
		var lbl := Label3D.new()
		lbl.font = UiKit.title_font()
		lbl.font_size = 64
		lbl.pixel_size = 0.01
		lbl.outline_size = 14
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.position = Vector3(0, 3.4, 0)
		node.add_child(lbl)
		var guards: Array = []
		var road := CityMap.snap_to_road(at + Vector3(0, 0, 6))
		guards.append(spawn_monkey("bandit", road + Vector3(-2, 0, 0)))
		guards.append(spawn_monkey("bandit", road + Vector3(2, 0, 0)))
		if cages.size() != 1:
			guards.append(spawn_foe("turret", road + Vector3(0, 0, 2.0)))
		else:
			guards.append(spawn_monkey("gunbot", road + Vector3(0, 0, 1.5)))
		cages.append({"node": node, "pos": at, "guards": guards, "open_t": 0.0, "done": false, "label": lbl, "bars": bars, "parts": parts, "inner": inner, "lock": lock})


func _cages_tick(dt: float) -> void:
	var left := 0
	for c in cages:
		if c.done:
			continue
		left += 1
		var guards_alive := 0
		for g in c.guards:
			if is_instance_valid(g) and not (g as Fighter).is_dead():
				guards_alive += 1
		Models.pose(c.parts, "idle", m_t)
		var lbl: Label3D = c.label
		if guards_alive > 0:
			lbl.text = "ОХРАНА: %d" % guards_alive
			lbl.modulate = Color("ff8a8a")
			continue
		var near := false
		for h in _targets():
			if (h as Node3D).global_position.distance_to(c.pos) < 3.0:
				near = true
		if near:
			c.open_t = float(c.open_t) + dt
			lbl.text = "ОТКРЫВАЮ... %d%%" % int(minf(1.0, float(c.open_t) / 1.2) * 100.0)
			lbl.modulate = Color("ffe14a")
			if float(c.open_t) >= 1.2:
				_open_cage(c)
		else:
			lbl.text = "ПОДОЙДИ — ОТКРОЮ!"
			lbl.modulate = Color("7dffb0")
	counter_l.text = "Клеток осталось: %d" % left
	if left == 0 and not cages.is_empty():
		cages.clear()
		_mission_done()


func _open_cage(c: Dictionary) -> void:
	c.done = true
	var bars: Node3D = c.bars
	var tw := create_tween()
	tw.tween_property(bars, "position:y", 2.6, 0.4).set_trans(Tween.TRANS_BACK)
	(c.lock as Node3D).visible = false
	Fx.burst(self, (c.pos as Vector3) + Vector3(0, 1.2, 0), Color("ffe14a"), 2.5, 0.4)
	Fx.text(self, (c.pos as Vector3) + Vector3(0, 3.0, 0), "СПАСИБО, ТОБОТ!", Color("7dffb0"), 64, 1.6)
	(c.label as Label3D).text = ""
	Sfx.play("powerup", 0.0)
	for h in heroes:
		h.score += 800
	var inner: Node3D = c.inner
	var tw2 := create_tween()
	tw2.tween_property(inner, "position:y", 1.5, 0.3).set_ease(Tween.EASE_OUT)
	tw2.tween_property(inner, "position:y", 0.0, 0.3).set_ease(Tween.EASE_IN)
	tw2.tween_property(inner, "position:z", 8.0, 1.6)
	var n: Node3D = c.node
	get_tree().create_timer(4.0, false).timeout.connect(func():
		if is_instance_valid(n):
			n.queue_free())


# --- 5. разведчик и секретная база

func _start_scout() -> void:
	scout = Node3D.new()
	add_child(scout)
	var body := Models.sph(scout, 0.45, Vector3.ZERO, Models.mat(Color("3a8aff"), 0.6, 0.3), Vector3(1.2, 0.6, 1.2))
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Models.sph(scout, 0.18, Vector3(0, -0.05, 0.45), Models.glow(Color("7dffea"), 4.0))
	for k in 4:
		var a := k * TAU / 4.0 + PI / 4
		var r := Models.cyl(scout, 0.32, 0.04, Vector3(cos(a) * 0.7, 0.2, sin(a) * 0.7), Models.mat(Color("d8e0f0"), 0.3, 0.4))
		r.name = "rotor%d" % k
	var lbl := Label3D.new()
	lbl.text = "ИДИ ЗА МНОЙ!"
	lbl.font = UiKit.title_font()
	lbl.font_size = 64
	lbl.pixel_size = 0.01
	lbl.modulate = Color("7dffea")
	lbl.outline_size = 14
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(0, 1.2, 0)
	scout.add_child(lbl)
	# маршрут: ближайший перекрёсток → вдоль улиц → к воротам секретного гаража
	var start := focus
	var kx := clampi(int(round((start.x - CityMap.ROAD * 0.5) / CityMap.PERIOD)), 0, CityMap.N)
	var kz := clampi(int(round((start.z - CityMap.ROAD * 0.5) / CityMap.PERIOD)), 0, CityMap.N)
	var base_lot: Vector3 = (map.lots[CityMap.SECRET] as Array).back()
	var rz := CityMap.road_center(CityMap.SECRET.y + 1)
	scout_path = [
		Vector3(CityMap.road_center(kx), 2.4, CityMap.road_center(kz)),
		Vector3(CityMap.road_center(kx), 2.4, rz),
		Vector3(base_lot.x, 2.4, rz),
	]
	scout.position = start + Vector3(2.0, 2.4, 0)
	scout_i = 0


func _scout_tick(dt: float) -> void:
	if scout:
		for k in 4:
			(scout.get_node("rotor%d" % k) as Node3D).rotate_y(dt * 30.0)
		var tgt: Vector3 = scout_path[scout_i]
		var near := false
		for h in _targets():
			if (h as Node3D).global_position.distance_to(scout.position) < 10.0:
				near = true
		counter_l.text = "Не отставай от разведчика!" if not near else "Разведчик ведёт к базе..."
		if near:
			scout.position = scout.position.move_toward(tgt, dt * 5.5)
		scout.position.y = 2.4 + sin(m_t * 3.0) * 0.2
		var d := tgt - scout.position
		d.y = 0
		if d.length() > 0.1:
			scout.rotation.y = lerp_angle(scout.rotation.y, atan2(d.x, d.z), dt * 5.0)
		if Vector2(d.x, d.z).length() < 0.3:
			scout_i += 1
			if scout_i >= scout_path.size():
				_reveal_base()
		return
	if gen == null or not is_instance_valid(gen) or gen.is_dead():
		gen = null
		_mission_done()
	else:
		counter_l.text = "Взорви генератор базы: %d%%" % int(gen.hp / gen.max_hp * 100.0)


func _reveal_base() -> void:
	var base_lot: Vector3 = (map.lots[CityMap.SECRET] as Array).back()
	Fx.text(self, scout.position + Vector3(0, 1.5, 0), "ВОТ ОНА!", Color("ffe14a"), 80, 1.4)
	scout.queue_free()
	scout = null
	hud.banner("СЕКРЕТНАЯ БАЗА!\nВзорви генератор", 2.5)
	radio("База найдена! Генератор в гараже — разбей его, но берегись турелей!", 5.0)
	shake(0.4)
	gen = spawn_foe("generator", base_lot)
	var rz := CityMap.road_center(CityMap.SECRET.y + 1)
	spawn_foe("turret", Vector3(base_lot.x - 5.0, 0, rz + 1.5))
	spawn_foe("turret", Vector3(base_lot.x + 5.0, 0, rz + 1.5))
	spawn_foe("gangcar", CityMap.snap_to_road(base_lot + Vector3(-20, 0, 10)))
	spawn_foe("rover", Vector3(base_lot.x - 12.0, 0, rz))
	spawn_monkey("bandit", Vector3(base_lot.x - 2.0, 0, rz - 1.0))
	spawn_monkey("gunbot", Vector3(base_lot.x + 2.0, 0, rz - 1.0))
	Pickup.spawn(self, "weapon", Vector3(base_lot.x - 8.0, 0.6, rz), {"weapon": "plasma"})


# --- 6. гонка

func _start_race() -> void:
	for g in gates:
		if is_instance_valid(g):
			g.queue_free()
	gates.clear()
	var mat := Models.glow(Color("ffe14a"), 2.5)
	for i in RACE.size():
		var a: Vector2i = RACE[i]
		var b: Vector2i = RACE[(i + 1) % RACE.size()]
		var p := Vector3(CityMap.road_center(a.x), 0, CityMap.road_center(a.y))
		var gate := Node3D.new()
		add_child(gate)
		gate.position = p
		var tm := TorusMesh.new()
		tm.inner_radius = 2.6
		tm.outer_radius = 3.0
		var ring := MeshInstance3D.new()
		ring.mesh = tm
		ring.material_override = mat
		ring.rotation = Vector3(PI / 2, 0, 0)
		ring.position = Vector3(0, 2.4, 0)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gate.add_child(ring)
		var dir := Vector3(b.x - a.x, 0, b.y - a.y)
		gate.rotation.y = atan2(dir.x, dir.z)
		var l := Label3D.new()
		l.text = str(i + 1)
		l.font = UiKit.title_font()
		l.font_size = 120
		l.pixel_size = 0.012
		l.outline_size = 18
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position = Vector3(0, 5.6, 0)
		gate.add_child(l)
		gates.append(gate)
	gate_i = 0
	race_t = -1.0
	_gates_look()


func _gates_look() -> void:
	for i in gates.size():
		var g: Node3D = gates[i]
		g.visible = i >= gate_i
		g.scale = Vector3.ONE * (1.0 if i == gate_i else 0.7)


func _race_limit() -> float:
	return [75.0, 60.0, 50.0][Game.difficulty]


func _race_tick(dt: float) -> void:
	if gate_i >= gates.size():
		return
	var g: Node3D = gates[gate_i]
	g.rotation.y += 0.0
	(g.get_child(0) as Node3D).rotation.z += dt * 2.0
	if race_t >= 0.0:
		race_t += dt
		var left := _race_limit() - race_t
		counter_l.text = "Ворота %d / %d   Время: %d" % [gate_i, gates.size(), int(ceil(left))]
		if left <= 0.0:
			hud.banner("ВРЕМЯ ВЫШЛО!\nЕщё разок!", 2.0)
			Sfx.play("ko", 0.0)
			gate_i = 0
			race_t = -1.0
			_gates_look()
			return
	else:
		counter_l.text = "Въезжай в ворота 1 — время пойдёт!"
	for h in _targets():
		var d := (h as Node3D).global_position - g.global_position
		d.y = 0
		if d.length() < 3.2:
			if race_t < 0.0:
				race_t = 0.0
				hud.banner("СТАРТ!", 1.0)
			Fx.ring(self, g.global_position + Vector3(0, 2.4, 0), Color("ffe14a"), 3.5, 0.4, true)
			Sfx.play("coin", 0.0)
			gate_i += 1
			_gates_look()
			if gate_i >= gates.size():
				var bonus := int(maxf(0.0, _race_limit() - race_t) * 50.0)
				for hh in heroes:
					hh.score += bonus
				Fx.text(self, (h as Node3D).global_position + Vector3(0, 3, 0), "ФИНИШ! +%d" % bonus, Color("ffe14a"), 72, 1.5)
				for gg in gates:
					(gg as Node).queue_free()
				gates.clear()
				_mission_done()
			break


# --- 7. кайдзю

func _start_kaiju() -> void:
	phase = "boss"
	traffic.calm = false
	Sfx.music("music_boss6")
	objective.text = "ПОБЕДИ ГРОМОЗАВРА!"
	counter_l.text = "Бей в светящийся кристалл на груди, когда он открыт!"
	# убираем мелких врагов — сейчас главное кайдзю
	for e in enemies.duplicate():
		if is_instance_valid(e) and not e.is_dead():
			(e as Node).queue_free()
	enemies.clear()
	var center := _arena_c()
	for h in heroes + partners:
		if is_instance_valid(h) and not h.out:
			(h as Hero).global_position = center + Vector3(-6.0 + h.player_index * 2.0, 0, 9.0)
			(h as Hero).vel = Vector3.ZERO
	focus = center
	kaiju = KaijuScript.new()
	kaiju.setup("kaiju")
	kaiju.level = self
	kaiju.process_mode = Node.PROCESS_MODE_PAUSABLE
	kaiju.position = Vector3(center.x, 0, CityMap.SIZE + 2.0)
	kaiju._goal = center + Vector3(0, 0, -2.0)
	kaiju.smash = _smash
	add_child(kaiju)
	enemies.append(kaiju)
	boss = kaiju
	_boss_intro_t = 0.0
	shake(0.6)
	Sfx.play("roar", 0.0)
	# для боя — запас оружия на площади
	Pickup.spawn(self, "weapon", center + Vector3(-10, 0.6, -10), {"weapon": "rocket"})
	Pickup.spawn(self, "weapon", center + Vector3(10, 0.6, -10), {"weapon": "plasma"})
	Pickup.spawn(self, "weapon", center + Vector3(10, 0.6, 10), {"weapon": "laser"})
	Pickup.spawn(self, "medkit", center + Vector3(-10, 0.6, 10))


func _boss_tick(dt: float) -> void:
	if kaiju == null or not is_instance_valid(kaiju):
		return
	if kaiju.intro:
		_boss_intro_t += dt
		var to := kaiju._goal - kaiju.global_position
		to.y = 0
		if to.length() < 1.0 or _boss_intro_t > 30.0:
			kaiju.intro = false
			kaiju.global_position = kaiju._goal
			hud.banner("БОСС\nГРОМОЗАВР", 2.5)
			hud.show_boss(kaiju, "ГРОМОЗАВР")
			Sfx.play("roar", 0.0)
			shake(0.8)


## Кайдзю идёт и ломает дома: дом оседает в облаке пыли (жители заранее убежали).
func _smash(p: Vector3, r: float) -> void:
	for mi in map.buildings:
		if not is_instance_valid(mi) or (mi as Node).has_meta("down"):
			continue
		var m := mi as MeshInstance3D
		var sz := (m.mesh as BoxMesh).size
		var dx := maxf(0.0, absf(p.x - m.position.x) - sz.x * 0.5)
		var dz := maxf(0.0, absf(p.z - m.position.z) - sz.z * 0.5)
		if Vector2(dx, dz).length() > r:
			continue
		m.set_meta("down", true)
		map.remove_rect_of(m)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(m, "scale:y", 0.08, 0.9).set_ease(Tween.EASE_IN)
		tw.tween_property(m, "position:y", sz.y * 0.04, 0.9).set_ease(Tween.EASE_IN)
		Fx.dust(self, m.position - Vector3(0, m.position.y - 0.5, 0), 10, 0.9)
		Fx.debris(self, m.position, m.get_meta("wall", Color(0.6, 0.6, 0.6)), 10, 1.4)
		Sfx.play("boom", 0.1, -2.0)
		shake(0.35)


func kaiju_summon(n: int) -> void:
	var c := _arena_c()
	for i in n:
		var a := randf() * TAU
		var m := spawn_monkey("minimon", c + Vector3(cos(a), 0, sin(a)) * 13.0)
		m.entering = 1.0
	Fx.text(self, kaiju.global_position + Vector3(0, 8, 0), "МАЛЫШИ, В АТАКУ!", Color("b8ff8a"), 72, 1.2)


func on_kaiju_stage(st: int) -> void:
	hud.banner("ФАЗА %d!" % st, 1.8)
	radio(["", "", "Он разозлился и зовёт малышей! Держись!", "Последняя фаза! Он быстрый — прыгай через волны!"][st], 4.0)
	# контрольная точка фазы: подлечим тоботов
	for h in heroes:
		if h.is_active():
			h.hp = minf(h.max_hp, h.hp + h.max_hp * 0.35)
	Pickup.spawn(self, "medkit", _arena_c() + Vector3(randf_range(-10, 10), 0.6, 12.0))


func on_boss_hp(_b: Fighter) -> void:
	pass


# ------------------------------------------------------------------ ВРАГИ

func spawn_foe(kind: String, at: Vector3) -> CityFoe:
	var f: CityFoe = CityFoeScript.new()
	f.setup(kind)
	f.map = map
	f.level = self
	f.process_mode = Node.PROCESS_MODE_PAUSABLE
	if kind == "drone":
		at.y = maxf(at.y, 1.8)
	f.position = at
	add_child(f)
	enemies.append(f)
	return f


func spawn_monkey(kind: String, at: Vector3 = Vector3.INF) -> Monkey:
	if at == Vector3.INF:
		at = CityMap.snap_to_road(focus + Vector3(randf_range(-12, 12), 0, randf_range(-10, 10)))
	at = map.push_out(at, 0.6)
	var m := super.spawn_monkey(kind, at)
	m.entering = 0.6
	return m


func boss_summon(n: int, kind: String = "small") -> void:
	for i in n:
		spawn_monkey(kind)


## Иногда по городу носятся бандитские машины, и появляются ящики с оружием.
func _ambient_tick(dt: float) -> void:
	_gang_t -= dt
	if _gang_t <= 0.0 and mission in [1, 2, 3, 5]:
		_gang_t = randf_range(28.0, 40.0) / (1.0 + 0.2 * Game.difficulty)
		var cars := enemies.filter(func(e): return is_instance_valid(e) and e is CityFoe and (e as CityFoe).kind == "gangcar")
		if cars.size() < 1 + Game.difficulty:
			var a := randf() * TAU
			spawn_foe("gangcar", CityMap.snap_to_road(focus + Vector3(cos(a), 0, sin(a)) * 22.0))
			radio("Бандитская машина! Стреляй пушкой (кнопка ВЫСТРЕЛ) — и роботом, и из машины. Или тарань!", 4.0)
	_supply_t -= dt
	if _supply_t <= 0.0:
		_supply_t = 25.0
		var empty := false
		for h in heroes:
			if h.weapons and not h.weapons.has_any():
				empty = true
		var nweap := loot.filter(func(p): return p.kind == "weapon" and (p as Node3D).global_position.distance_to(focus) < 25.0).size()
		if empty and nweap == 0:
			var p := map.push_out(focus + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6)), 0.8)
			Pickup.spawn(self, "weapon", p + Vector3(0, 0.6, 0), {"weapon": ["blaster", "rocket", "laser", "freeze", "bubble"][randi() % 5], "life": 30.0})


## Тоботы-машины таранят врагов. Мирных жителей таранить нельзя.
func _ram_tick(dt: float) -> void:
	for k in _ram_cd.keys():
		_ram_cd[k] = float(_ram_cd[k]) - dt
	for h in _targets():
		if not (h is Hero) or (h as Hero).state != Fighter.S.CAR:
			continue
		var hh := h as Hero
		var sp := Vector2(hh.vel.x, hh.vel.z).length()
		if sp < 5.0:
			continue
		traffic.hurt_ped_at(hh.global_position, 1.1, hh)
		for e in enemies.duplicate():
			if not is_instance_valid(e) or e.is_dead() or e is Kaiju:
				continue
			var d: Vector3 = (e as Node3D).global_position - hh.global_position
			d.y = 0
			if d.length() < 1.4 + 0.5 * e.size and float(_ram_cd.get(e, 0.0)) <= 0.0 and (e as Fighter).position.y < 2.5:
				_ram_cd[e] = 0.6
				var dmg := 18.0 + sp * 1.5
				e.take_hit(hh, dmg, d.normalized() * 9.0 + Vector3(0, 6, 0), true)
				Fx.spark(self, (e as Fighter).chest(), Color("ffe14a"), 1.2)
				Fx.text(self, (e as Node3D).global_position + Vector3(0, 2.5, 0), "ТАРАН!", Color("ffb020"), 56, 0.6)
				Sfx.play("kick", 0.1)
				shake(0.2)
				hh.vel *= 0.5
				hh.add_super(4.0)


# ------------------------------------------------------------------ ПОПАДАНИЯ

## Каждый выстрел героев: вода тушит пожар, дома останавливают выстрелы, жителей задевать нельзя.
func shot_probe(s: Node) -> bool:
	var p: Vector3 = (s as Node3D).global_position
	if String(s.kind) == "water" and mission == 1 and _water_hit(p):
		return true
	if traffic.hurt_ped_at(p, 0.6, s.owner_n):
		return true
	if p.y < 9.0 and map.push_out(p, 0.0, p.y).distance_to(p) > 0.01:
		if String(s.kind) != "water":
			Fx.spark(self, p, s.col, 0.5)
		return true
	return false


func blast_probe(p: Vector3, r: float, s: Node) -> void:
	traffic.hurt_ped_at(p, r * 0.6, s.owner_n if s else null)


func ray_probe(from: Vector3, dir: Vector3, length: float, by: Node) -> void:
	var t := 1.0
	while t < length:
		if traffic.hurt_ped_at(from + dir * t, 0.5, by):
			return
		t += 1.0


func on_ped_hurt() -> void:
	ped_hurts += 1
	if ped_hurts % 3 == 1:
		radio("Аккуратнее! Жители с сердечком ♥ — наши друзья.", 3.0)


func on_pickup(p: Node, h: Node) -> bool:
	match String(p.kind):
		"part":
			parts_got += 1
			parts_left.erase(p)
			Fx.text(self, (p as Node3D).global_position + Vector3(0, 1.5, 0), "ДЕТАЛЬ %d/8" % parts_got, Color("7dffea"), 56, 0.9)
			Sfx.play("coin", 0.0)
			(h as Hero).score += 200
			return true
		"chest":
			Fx.text(self, (p as Node3D).global_position + Vector3(0, 1.8, 0), "ТАЙНИК! +1000", Color("ffe14a"), 64, 1.4)
			(h as Hero).score += 1000
			for i in 6:
				var a := i * TAU / 6.0
				Pickup.spawn(self, "coin", map.push_out((p as Node3D).global_position + Vector3(cos(a), 0, sin(a)) * 1.6, 0.4) + Vector3(0, 0.6, 0))
			return true
	return false


func on_enemy_died(m: Monkey) -> void:
	super.on_enemy_died(m)
	if m is CityFoe and randf() < 0.35:
		var kinds := ["coin", "coin", "medkit", "charge", "weapon"]
		var k: String = kinds[randi() % kinds.size()]
		Pickup.spawn(self, k, map.push_out(m.global_position, 0.6) + Vector3(0, 0.6, 0),
			{"weapon": ["blaster", "rocket", "laser", "freeze", "bubble", "plasma"][randi() % 6], "life": 20.0})


func swap_twins(h: Hero) -> void:
	super.swap_twins(h)
	for wh in weapon_huds:
		var i := weapon_huds.find(wh)
		if i < heroes.size():
			(wh as WeaponHud).hero = heroes[i]


# ------------------------------------------------------------------ МИНИ-КАРТА

func map_info() -> Dictionary:
	var hs: Array = []
	for i in heroes.size():
		var h: Hero = heroes[i]
		if not h.out:
			hs.append([h.global_position, HudScript.PCOL[mini(i, 2)]])
	var en: Array = []
	for e in enemies:
		if is_instance_valid(e) and not e.is_dead() and not (e is Kaiju):
			en.append((e as Node3D).global_position)
	var it: Array = []
	for p in loot:
		if not is_instance_valid(p):
			continue
		var k := String(p.kind)
		if k == "weapon":
			it.append([(p as Node3D).global_position, Color("ff8a2a")])
		elif k in ["medkit", "shield", "speed", "magnet", "charge"]:
			it.append([(p as Node3D).global_position, Color("5aff7a")])
	var info := {"heroes": hs, "enemies": en, "items": it, "goals": _goals(),
		"title": String(MISSIONS[mission].title) if mission >= 0 else "ИСКРОГРАД"}
	if kaiju and is_instance_valid(kaiju):
		info["boss"] = kaiju.global_position
	return info


# ------------------------------------------------------------------ ПРОИГРЫШ / ПРОВЕРКА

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
					hh.global_position = respawn_pos(hh)
				phase = "boss" if boss else "city"
				hud.hide_continue()
				return
	if left <= 0.0 or continues_left == 0 and over_t > 3.0:
		_finish(false)


## Автопроверка (--smoke): боты сами не умеют искать дорогу по городу,
## поэтому, если они долго не могут дойти до цели, переносим их поближе.
var _assist_t := 0.0
func _smoke_assist(dt: float) -> void:
	_assist_t += dt
	if Engine.get_physics_frames() % 900 == 0:
		print("SMOKE city mission=%d step=%d phase=%s enemies=%d t=%.0f" % [mission, m_step, phase, enemies.size(), Engine.get_physics_frames() / 30.0])
	if _assist_t < 8.0:
		return
	_assist_t = 0.0
	if phase != "city":
		return
	var g := _goals()
	if g.is_empty():
		return
	for h in heroes:
		if h.bot and h.is_active():
			var best: Vector3 = g[0]
			for p in g:
				if (p as Vector3).distance_to(h.global_position) < best.distance_to(h.global_position):
					best = p
			if best.distance_to(h.global_position) > 6.0:
				var to := CityMap.snap_to_road(best)
				if mission == 1 and m_step == 1:
					to = to.move_toward(best, 2.0)
				h.global_position = map.push_out(to, 0.8) + Vector3(0, 0.5, 0)
				h.vel = Vector3.ZERO


func _arena_c() -> Vector3:
	return Vector3(ARENA.get_center().x, 0, ARENA.get_center().y)
