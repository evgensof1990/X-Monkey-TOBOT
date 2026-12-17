extends Node3D
## Уровни игры.
## Уровень 1 «Космическая платформа»: арены с обезьянами и босс Король Мартышек.
## Уровень 2 «Обезьянья шахта»: спуск на лифте, коридор с шагоходами, ящиками и лазерами,
## полёт на ховербайках и босс Адмирал Бабуин на летающей тарелке.

const HeroScript := preload("res://scripts/game/hero.gd")
const MonkeyScript := preload("res://scripts/game/monkey.gd")
const BossScript := preload("res://scripts/game/boss.gd")
const MagmaBossScript := preload("res://scripts/game/magma_boss.gd")
const WalkerScript := preload("res://scripts/game/walker.gd")
const GunshipScript := preload("res://scripts/game/gunship.gd")
const GiantScript := preload("res://scripts/game/giant.gd")
const ItemScript := preload("res://scripts/game/items.gd")
const HudScript := preload("res://scripts/game/hud.gd")

const VIEW_HALF := 8.0
const COMBINE_TIME := 30.0

## Волны врагов: где останавливается камера и кто выбегает.
## Каждая группа: [задержка в секундах, [типы обезьян]].
const LEVELS := {
	1: {
		"name": "УРОВЕНЬ 1\nКОСМИЧЕСКАЯ ПЛАТФОРМА",
		"end": 118.0, "boss_x": 104.0,
		"waves": [
			{"x": 12.0, "groups": [[0.0, ["small", "small"]], [3.0, ["small", "small"]]]},
			{"x": 32.0, "groups": [[0.0, ["small", "small", "small"]], [4.0, ["big"]]]},
			{"x": 54.0, "groups": [[0.0, ["big", "small"]], [3.5, ["bomber", "small"]], [7.0, ["small"]]]},
			{"x": 78.0, "groups": [[0.0, ["big", "big"]], [4.0, ["small", "bomber", "small"]]]},
		],
		"crates": [48.0, 74.0],
	},
	2: {
		"name": "УРОВЕНЬ 2\nОБЕЗЬЯНЬЯ ШАХТА",
		"end": 96.0, "hangar_x": 92.0,
		"elevator": [
			[0.0, ["small", "small"]], [5.0, ["small", "bomber"]], [11.0, ["ninja", "small"]], [17.0, ["big", "small"]],
		],
		"waves": [
			{"x": 22.0, "groups": [[0.0, ["ninja", "small"]], [3.5, ["small", "small"]]]},
			{"x": 40.0, "groups": [[0.0, ["walker"]], [4.0, ["bomber", "small"]]]},
			{"x": 58.0, "groups": [[0.0, ["ninja", "big"]], [4.0, ["bomber", "ninja"]]]},
			{"x": 76.0, "groups": [[0.0, ["walker", "small"]], [5.0, ["jet", "jet", "small"]]]},
		],
		"crates": [34.0, 50.0, 70.0],
		"lasers": [47.0, 66.0],
		"hover_len": 210.0,
		"hover_waves": [[3.0, ["jet", "jet"]], [11.0, ["jet", "jet"]], [19.0, ["jet", "jet", "jet"]]],
	},
	3: {
		"name": "УРОВЕНЬ 3\nОГНЕННАЯ ПЛАНЕТА",
		"end": 132.0, "boss_x": 118.0,
		"waves": [
			{"x": 12.0, "groups": [[0.0, ["ember", "ember"]], [3.0, ["ember", "small", "ember"]]]},
			{"x": 32.0, "groups": [[0.0, ["lava", "ember"]], [3.5, ["ember", "ember"]], [7.0, ["big"]]]},
			{"x": 54.0, "groups": [[0.0, ["magma"]], [4.0, ["ember", "lava"]]]},
			{"x": 76.0, "groups": [[0.0, ["lava", "lava", "ember"]], [4.0, ["ninja", "ember"]], [8.0, ["ember", "ember"]]]},
			{"x": 98.0, "groups": [[0.0, ["magma", "ember"]], [4.5, ["lava", "magma"]]]},
		],
		"crates": [44.0, 68.0, 92.0],
		"geysers": true,
	},
	5: {
		"name": "УРОВЕНЬ 5\nЛЕДЯНАЯ АНТАРКТИДА",
		"end": 150.0, "boss_x": 136.0,
		"waves": [
			{"x": 12.0, "groups": [[0.0, ["snow", "snow"]], [3.0, ["snow", "small", "snow"]], [6.5, ["frost"]]]},
			{"x": 34.0, "hail": true, "groups": [[0.0, ["frost", "snow"]], [3.5, ["yeti"]], [7.0, ["snow", "frost"]]]},
			{"x": 56.0, "cannons": 3, "groups": [[0.0, ["snow", "frost"]], [6.0, ["snow", "snow"]], [11.0, ["ninja"]]]},
			{"x": 80.0, "avalanche": 16.0, "groups": [[1.5, ["snow", "snow"]], [7.0, ["frost", "snow"]], [12.0, ["snow"]]]},
			{"x": 104.0, "blizzard": true, "groups": [[0.0, ["yeti", "frost"]], [4.5, ["ninja", "snow"]], [9.0, ["yeti", "snow", "frost"]]]},
		],
		"crates": [46.0, 72.0, 96.0, 124.0],
		"penguins": [[7.0, -1.8], [27.0, 1.6], [47.0, -2.2], [69.0, 2.0], [93.0, -1.0], [120.0, 1.8]],
		"ice_patches": [[22.0, 6.0], [42.0, 5.0], [66.0, 6.0], [88.0, 5.0], [114.0, 7.0]],
	},
}

var level_id := 1
var cfg: Dictionary
var heroes: Array = []
var enemies: Array = []
var items: Array = []
var cam: Camera3D
var space := {}   # дальний и средний план космоса (параллакс)
var cam_x := 0.0
var cam_lock := false
var lock_x := 0.0
var wave := -1
var group := 0
var group_t := 0.0
var phase := "walk"    # walk, fight, elevator, hover, boss, win, over
var tokens: Array = []
var ranged_tokens: Array = []
var boss: Node = null
var hud: Node
var shake_t := 0.0
var shake_amp := 0.0
var spawn_side := 0
var over_t := 0.0
var continues_left := 0
var smoke := false
var paused := false
var pause_ui: Control
var pause_idx := 0
var win_t := 0.0
var start_at_boss := false
var start_wave := 0     # для проверки: начать сразу с этой волны (уровни 1, 3, 5)
var zoom := 0.0

var giant: GiantTobot = null
var combine_meter := 0.0
var _combine_req := {}

var shaft: Node3D
var elevator_t := 0.0
var elevator_speed := 0.0
var lasers: Array = []
var hover_t := 0.0
var hover_start_x := 0.0
var obstacles: Array = []
var scroll := 0.0           # скорость полёта (камера едет сама) — её добавляем к скорости героев
var geyser_t := 5.0          # таймер лавовых гейзеров (уровень 3)
var highway: Array = []     # куски дороги, которые переставляются вперёд (дорога бесконечная)

# Раунды 6 и 7: свободное движение по всей карте, оружие, подводный мир
var free_z := false          # город: ходить можно во все стороны, без «полосы» платформы
var weapons_on := false      # у тоботов есть оружие (RT — выстрел, RB — смена)
var underwater := false
var car_speed_k := 1.0
var partners: Array = []     # братья-напарники Тобот Твинс (их ведёт компьютер)
var loot: Array = []          # предметы для подбора (Pickup)
var boss_top := false       # полоска здоровья босса сверху экрана (раунды 6–7)


func setup(d: Dictionary) -> void:
	smoke = bool(d.get("smoke", false))
	start_at_boss = bool(d.get("boss", false))
	start_wave = int(d.get("wave", 0))
	level_id = int(d.get("level", 1))


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	cfg = LEVELS[level_id]
	continues_left = int(Game.diff().continues)
	if level_id == 1:
		space = Stage.build_space(self)
		Stage.build_platform(self, -12.0, float(cfg.end) + 14.0)
		_build_end_gate(float(cfg.end))
	elif level_id == 3:
		space = Stage.build_fire_env(self)
		Stage.build_fire_ground(self, -12.0, float(cfg.end) + 14.0)
	elif level_id == 5:
		space = Stage.build_ice_env(self)
		Stage.build_ice_ground(self, -12.0, float(cfg.end) + 14.0, cfg.get("ice_patches", []))
	else:
		Stage.build_mine_env(self)
		Stage.build_mine(self, 10.0, float(cfg.hangar_x) + 10.0)
		Stage.build_elevator_floor(self, -12.0, 10.0)
		highway = Stage.build_highway(self, float(cfg.hangar_x) + 8.0, float(cfg.hangar_x) + 8.0 + 96.0)
		shaft = Stage.build_shaft(self)
		Stage.build_elevator(self)
		_build_hangar(float(cfg.hangar_x))
		for lx in cfg.lasers:
			_build_laser(float(lx))
	for cx in cfg.get("crates", []):
		spawn_item("crate", Vector3(float(cx), 0, randf_range(-2.5, 2.5)))
	cam = Camera3D.new()
	cam.fov = 48.0
	add_child(cam)
	cam.current = true
	cam_x = 0.0
	_update_camera(1.0)

	for i in Game.players.size():
		make_hero(i, Vector3(-4.0 + i * 1.6, 0, -0.8 + i * 1.6))

	hud = HudScript.new()
	hud.level = self
	add_child(hud)
	_build_pause()
	hud.banner(String(cfg.name), 2.5)
	_warmup()

	if level_id == 2:
		phase = "elevator"
		cam_lock = true
		lock_x = 0.0
		elevator_speed = 5.0
		group = 0
		group_t = 0.0
		Sfx.music("music_level2")
	elif level_id == 3:
		Sfx.music("music_level3")
	else:
		Sfx.music("music_level")
	if start_wave > 0 and not start_at_boss and level_id != 2:
		wave = start_wave - 1
		cam_x = float(cfg.waves[start_wave].x) - 3.0
		for h in heroes:
			h.position.x += cam_x
		_update_camera(1.0)
	if start_at_boss:
		if level_id != 2:
			wave = cfg.waves.size() - 1
			cam_x = float(cfg.boss_x) - 0.5
			phase = "walk"
		else:
			phase = "walk"
			elevator_speed = 0.0
			cam_lock = false
			wave = cfg.waves.size() - 1
			cam_x = float(cfg.hangar_x) - 4.0
		for h in heroes:
			h.position.x += cam_x
		_update_camera(1.0)


## «Разогрев»: в первые кадры уровня под тёмной заставкой показываем камере
## всех обезьян, босса, машины героев и эффекты этого уровня. Видеокарта
## заранее готовит для них шейдеры, и потом игра не подвисает,
## когда кто-то из них впервые появляется на экране.
func _warmup() -> void:
	var kinds := {}
	for w in cfg.waves:
		for g in w.groups:
			for k in g[1]:
				kinds[String(k)] = true
	for g in cfg.get("elevator", []):
		for k in g[1]:
			kinds[String(k)] = true
	for g in cfg.get("hover_waves", []):
		for k in g[1]:
			kinds[String(k)] = true
	kinds["small"] = true
	match level_id:
		1:
			kinds["boss"] = true
		3:
			kinds["magmaboss"] = true
		5:
			kinds["iceboss"] = true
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
	warm.position = Vector3(cam_x, 0, 0)
	var x := -6.0
	for k in kinds:
		var n := Node3D.new()
		warm.add_child(n)
		n.position = Vector3(x, 0, 0)
		x += 1.2
		if k == "walker":
			Models.build_walker(n)
		elif MonkeyScript.RIGS.has(String(k)):
			# модели со скелетом: грузим заранее, чтобы не было рывка при появлении
			var d: Dictionary = (MonkeyScript.RIGS[String(k)] as Dictionary).duplicate()
			d["id"] = k
			d["scale"] = 0.1
			MechRig.build(n, d)
		else:
			Models.build_monkey(n, String(k))
	# огонь, искры и лазер — шейдеры компилируются один раз здесь
	Fx.fireball(warm, Vector3(cam_x, 1, 0), 0.3, 0.2)
	Fx.hit_flash(warm, Vector3(cam_x, 1, 0), Color.WHITE, 0.3)
	Fx.laser(warm, Vector3(cam_x, 1, 0), Vector3(cam_x + 1, 1, 0), Color.WHITE, 0.1, 0.2)
	if level_id == 2:
		var gs := Node3D.new()
		warm.add_child(gs)
		gs.position = Vector3(0, 3, -2)
		Models.build_gunship(gs)
		var hb := Node3D.new()
		warm.add_child(hb)
		Models.build_hoverbike(hb, Color("ff4fb0"))
	for h in heroes:
		var c := Node3D.new()
		warm.add_child(c)
		c.position = Vector3(x, 0, 1)
		x += 2.0
		Models.build_car(c, h.data)
	var b := Node3D.new()
	warm.add_child(b)
	Models.build_bomb(b)
	for c in [Color("fff27a"), Color("ff6a10")]:
		Fx.spark(warm, warm.position + Vector3(0, 1, 0), c)
		Fx.burst(warm, warm.position + Vector3(1, 1, 0), c, 1.0, 0.2)
		Fx.ring(warm, warm.position, c, 1.0, 0.2)
		Fx.particles(warm, warm.position + Vector3(0, 1, 0), c, 4)
	Fx.dust(warm, warm.position)
	Fx.text(warm, warm.position + Vector3(0, 2, 0), "!", Color.WHITE, 96, 0.1)
	if level_id == 5:
		var ice := Node3D.new()
		warm.add_child(ice)
		Models.box(ice, Vector3(1, 1, 1), Vector3(0, 1, 1), IceHazard.ice_mat())
		Models.box(ice, Vector3(1, 1, 1), Vector3(1, 1, 1), IceHazard.block_mat())
	if level_id == 3:
		var lava := Node3D.new()
		warm.add_child(lava)
		Models.sph(lava, 0.5, Vector3(0, 1, 1), Stage.lava_mat(0.6, 4.0))
	for i in 3:
		await get_tree().process_frame
	warm.queue_free()
	var tw := cover.create_tween()
	tw.tween_property(bg, "color:a", 0.0, 0.25)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.2)
	tw.tween_callback(cover.queue_free)


## Создать героя игрока i (и брата-напарника, если выбран Тобот Твинс).
func make_hero(i: int, at: Vector3) -> Hero:
	var p: Dictionary = Game.players[i]
	var id := String(p.hero)
	var h: Hero = HeroScript.new()
	h.setup("TB" if id == "TW" else id, int(p.device), i)
	h.bot = bool(p.get("bot", false))
	h.level = self
	h.process_mode = Node.PROCESS_MODE_PAUSABLE
	h.position = at
	h.score = int(p.get("score", 0))
	add_child(h)
	heroes.append(h)
	if weapons_on:
		_give_kit(h)
	if id == "TW":
		_spawn_twin(h)
	return h


func _give_kit(h: Hero) -> void:
	if h.weapons:
		return
	var k := WeaponKit.new()
	k.setup(h, self)
	h.add_child(k)
	h.weapons = k


## Брат-напарник Тобота Твинс: другого цвета, его ведёт компьютер.
func _spawn_twin(lead: Hero) -> Hero:
	var dev := 300 + lead.player_index
	Pads.virtual[dev] = {}
	var t: Hero = HeroScript.new()
	t.setup("TR" if lead.hero_id == "TB" else "TB", dev, lead.player_index)
	t.bot = true
	t.twin_leader = lead
	t.level = self
	t.process_mode = Node.PROCESS_MODE_PAUSABLE
	t.position = lead.position + Vector3(-1.4, 0, 0.8)
	t.lives = 99
	add_child(t)
	lead.twin = t
	partners.append(t)
	if weapons_on:
		_give_kit(t)
	(t.get_node("ring") as Node3D).scale = Vector3(0.7, 0.14, 0.7)
	return t


## Игрок сменил героя во время возвращения в бой: добавить или убрать брата.
func twin_changed(h: Hero) -> void:
	if h.twin_leader:
		return
	var is_twin := h.hero_id in ["TB", "TR"]
	if is_twin and h.twin == null:
		_spawn_twin(h)
	elif not is_twin and h.twin:
		partners.erase(h.twin)
		h.twin.queue_free()
		h.twin = null


## Переключиться на другого брата: управление переходит к нему, а этим ведёт компьютер.
func swap_twins(h: Hero) -> void:
	var t: Hero = h.twin
	if t == null or not is_instance_valid(t) or t.twin_away > 0.0 or t.state == Fighter.S.SUPER or h.state == Fighter.S.SUPER:
		return
	var i := heroes.find(h)
	if i < 0:
		return
	var dev_h := h.device
	var bot_h := h.bot
	var dev_t := t.device
	h.device = dev_t
	h.bot = true
	t.device = dev_h
	t.bot = bot_h
	t.twin_leader = null
	t.twin = h
	h.twin_leader = t
	h.twin = null
	t.lives = h.lives
	h.lives = 99
	t.score += h.score
	h.score = 0
	t.super_meter = h.super_meter
	t.weapons_swap(h)
	heroes[i] = t
	partners.erase(t)
	partners.append(h)
	var hr := h.get_node_or_null("ring") as Node3D
	var tr := t.get_node_or_null("ring") as Node3D
	if hr and tr:
		var m := (hr as MeshInstance3D).material_override
		(hr as MeshInstance3D).material_override = (tr as MeshInstance3D).material_override
		(tr as MeshInstance3D).material_override = m
		hr.scale = Vector3(0.7, 0.14, 0.7)
		tr.scale = Vector3(1, 0.2, 1)
	if hud and hud.has_method("rebind_hero"):
		hud.rebind_hero(h, t)
	Fx.ring(self, t.global_position, t.data.primary, 1.8, 0.3)
	Fx.text(self, t.global_position + Vector3(0, 2.6, 0), String(t.data.name).to_upper(), t.data.primary.lightened(0.3), 52, 0.8)
	Sfx.play("select", 0.0)


## Точка, где герой появляется после потери жизни.
func respawn_pos(h: Hero) -> Vector3:
	return Vector3(cam_x - 3.0 + h.player_index * 2.0, 7.0, 0.0)


func _build_end_gate(x0: float) -> void:
	var trim := Models.mat(Color("4b5368"), 0.7, 0.35)
	var glow := Models.glow(Color("ff4fb0"), 2.5)
	var x := x0 + 2.0
	Models.box(self, Vector3(1.0, 7.0, 1.0), Vector3(x, 3.5, -4.0), trim)
	Models.box(self, Vector3(1.0, 7.0, 1.0), Vector3(x, 3.5, 4.0), trim)
	Models.box(self, Vector3(1.2, 1.0, 9.0), Vector3(x, 7.0, 0), trim)
	Models.box(self, Vector3(0.2, 0.3, 8.0), Vector3(x - 0.6, 6.5, 0), glow)


func _build_hangar(x: float) -> void:
	var lbl := Label3D.new()
	lbl.text = "АНГАР\nХОВЕРБАЙКОВ"
	lbl.font_size = 96
	lbl.pixel_size = 0.01
	lbl.modulate = Color("38e0ff")
	lbl.outline_size = 16
	lbl.position = Vector3(x, 4.5, -Stage.PLATFORM_HALF_WIDTH - 0.1)
	add_child(lbl)
	for i in 2:
		var b := Node3D.new()
		add_child(b)
		Models.build_hoverbike(b, Color("ff4fb0") if i == 0 else Color("38e0ff"))
		b.position = Vector3(x + 2.0, 0.5, -1.2 + i * 2.4)
		b.rotation.y = PI / 2
		b.name = "parked_bike_%d" % i


func _build_laser(x: float) -> void:
	var node := Node3D.new()
	add_child(node)
	node.position = Vector3(x, 0, 0)
	for s in [-1, 1]:
		Models.box(node, Vector3(0.5, 2.6, 0.5), Vector3(0, 1.3, (Stage.PLATFORM_HALF_WIDTH - 0.3) * s), Models.mat(Color("3a3444"), 0.7, 0.35))
		Models.sph(node, 0.18, Vector3(0, 2.0, (Stage.PLATFORM_HALF_WIDTH - 0.6) * s), Models.glow(Color("ff3030"), 3.0))
	# лазерная стена (модель futuristic sci-fi laser barrier) и тонкий яркий луч в середине
	var beam := Node3D.new()
	node.add_child(beam)
	var wall := MeshInstance3D.new()
	wall.mesh = Fx.fx_mesh("laser_barrier")
	wall.material_override = Fx.add_mat("laser_barrier")
	wall.set_instance_shader_parameter("col", Color(1.0, 0.25, 0.2))
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wall.rotation.y = PI / 2
	wall.scale = Vector3((Stage.PLATFORM_HALF_WIDTH * 2.0 - 1.0) / 4.0, 1.25, 1.0)
	wall.position = Vector3(0, 0.05, 0)
	beam.add_child(wall)
	var core := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.05, 1.7, Stage.PLATFORM_HALF_WIDTH * 2.0 - 1.0)
	core.mesh = bm
	core.material_override = Models.glow(Color(1, 0.3, 0.25, 0.5), 3.0)
	core.position = Vector3(0, 0.95, 0)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.add_child(core)
	lasers.append({"x": x, "beam": beam, "t": randf() * 3.0})


# ------------------------------------------------------------------ ЦИКЛ

func _physics_process(dt: float) -> void:
	_pause_input()
	if paused:
		return
	_combine_tick()
	if heroes.size() > 1 and giant == null:
		combine_meter = minf(100.0, combine_meter + dt * 100.0 / COMBINE_TIME)
	_lasers_tick(dt)
	match phase:
		"elevator":
			_elevator_phase(dt)
		"walk":
			_walk_phase()
		"fight":
			_fight_phase(dt)
		"hover":
			scroll = 9.0
			_hover_phase(dt)
		"boss":
			if level_id == 2:
				scroll = 8.0
				cam_x += scroll * dt
				_hover_obstacles_tick(dt)
		"win":
			win_t += dt
			if level_id == 2:
				scroll = 6.0 * maxf(0.0, 1.0 - win_t / 3.0)
				cam_x += scroll * dt
			for h in heroes:
				if not h.out and not h.riding:
					h.vel = Vector3.ZERO
			if win_t > 4.5:
				_finish(true)
		"over":
			_over_phase(dt)
	if phase not in ["hover", "boss", "win"] or level_id != 2:
		scroll = 0.0
	_recycle_highway()
	items = items.filter(func(i): return is_instance_valid(i))
	_update_camera(dt)


func _alive_heroes() -> Array:
	return heroes.filter(func(h): return not h.out)


func _walk_phase() -> void:
	var alive := _alive_heroes()
	if alive.is_empty():
		return
	var lead := -INF
	for h in alive:
		lead = maxf(lead, h.global_position.x)
	if giant:
		lead = maxf(lead, giant.global_position.x)
	var next_x: float
	if wave + 1 < cfg.waves.size():
		next_x = cfg.waves[wave + 1].x
	elif level_id != 2:
		next_x = cfg.boss_x
	else:
		next_x = float(cfg.hangar_x) - 2.0
	cam_x = maxf(cam_x, minf(lead - 2.0, next_x))
	if cam_x >= next_x - 0.01:
		cam_x = next_x
		if wave + 1 < cfg.waves.size():
			_start_wave(wave + 1)
		elif level_id != 2:
			_start_boss()
		else:
			_start_hover()


func _start_wave(i: int) -> void:
	wave = i
	group = 0
	group_t = 0.0
	phase = "fight"
	cam_lock = true
	lock_x = cfg.waves[i].x
	hud.hide_go()


func _spawn_group(kinds: Array) -> void:
	var list := kinds.duplicate()
	if group == 0:
		for i in Game.players.size() - 1:
			list.append("small")
	for k in list:
		spawn_monkey(String(k))


func _fight_phase(dt: float) -> void:
	group_t += dt
	_geyser_tick(dt)
	var groups: Array = cfg.waves[wave].groups
	if group < groups.size():
		var g: Array = groups[group]
		if group_t >= float(g[0]) or (enemies.is_empty() and group > 0):
			_spawn_group(g[1])
			group += 1
			group_t = maxf(group_t, float(g[0]))
	elif enemies.is_empty():
		phase = "walk"
		cam_lock = false
		hud.show_go()
		Sfx.play("win", 0.0, -6.0)


## На огненной планете во время драки из пола иногда бьют лавовые гейзеры —
## перед ними появляется светящийся круг, есть время отбежать.
func _geyser_tick(dt: float) -> void:
	if not cfg.get("geysers", false):
		return
	geyser_t -= dt
	if geyser_t > 0.0:
		return
	geyser_t = randf_range(4.5, 7.5) / maxf(0.6, float(Game.diff().enemy_dmg))
	var alive := _alive_heroes()
	var at := Vector3(cam_x + randf_range(-6.0, 6.0), 0, randf_range(-3.0, 3.0))
	if not alive.is_empty() and randf() < 0.5:
		var h: Node3D = alive.pick_random()
		at = Vector3(h.global_position.x + randf_range(-1.5, 1.5), 0, h.global_position.z + randf_range(-1.0, 1.0))
	LavaHazard.spawn(self, "geyser", at, {"dmg": 9.0})


# ------------------------------------------------------------------ ЛИФТ

func _elevator_phase(dt: float) -> void:
	elevator_t += dt
	if shaft:
		shaft.position.y = fmod(shaft.position.y + elevator_speed * dt, 8.0)
	var groups: Array = cfg.elevator
	if group < groups.size():
		var g: Array = groups[group]
		if elevator_t >= float(g[0]) + 2.0 or (enemies.is_empty() and group > 0 and elevator_t > 3.0):
			for k in g[1]:
				# Обезьяны спрыгивают сверху на лифт
				var m := spawn_monkey(String(k), Vector3(cam_x + randf_range(-6, 6), 9.0, randf_range(-3, 3)))
				m.set_state(Fighter.S.JUMP)
				m.vel = Vector3(0, -2, 0)
			group += 1
			elevator_t = maxf(elevator_t, float(g[0]) + 2.0)
	elif enemies.is_empty():
		elevator_speed = move_toward(elevator_speed, 0.0, dt * 3.0)
		if elevator_speed <= 0.0:
			phase = "walk"
			cam_lock = false
			shake(0.4)
			Sfx.play("boom", 0.0, -4.0)
			hud.banner("ПРИЕХАЛИ!", 1.5)
			hud.show_go()


# ------------------------------------------------------------------ ЛАЗЕРЫ

func _lasers_tick(dt: float) -> void:
	for l in lasers:
		l.t += dt
		var on := fmod(l.t, 3.6) < 1.8
		(l.beam as Node3D).visible = on
		if not on:
			continue
		for h in heroes:
			if h.out or h.merged:
				continue
			if absf(h.global_position.x - float(l.x)) < 0.45 and h.global_position.y < 1.8:
				if h.take_hit(null, 8.0 * float(Game.diff().enemy_dmg), Vector3(-sign(h.vel.x + 0.01) * 7.0, 5.0, 0), true):
					Fx.spark(self, h.chest(), Color("ff3030"), 1.0)
		if giant and absf(giant.global_position.x - float(l.x)) < 0.6:
			giant.take_hit(null, 6.0, Vector3(-sign(giant.vel.x + 0.01) * 4.0, 0, 0), false)


# ------------------------------------------------------------------ ПОЛЁТ

func _start_hover() -> void:
	if giant:
		split_giant()
	phase = "hover"
	hover_t = 0.0
	group = 0
	hover_start_x = cam_x
	cam_lock = false
	hud.hide_go()
	hud.banner("НА ХОВЕРБАЙКИ!", 2.0)
	Sfx.music("music_hover")
	for i in 2:
		var b := get_node_or_null("parked_bike_%d" % i)
		if b:
			b.queue_free()
	for h in heroes:
		if not h.out:
			h.mount_bike()
	_build_obstacles()


func _build_obstacles() -> void:
	var x0 := hover_start_x + 22.0
	var x := x0
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	while x < hover_start_x + float(cfg.hover_len) - 20.0:
		var kind: String = ["low", "wall", "mines"][rng.randi() % 3]
		var node := Node3D.new()
		add_child(node)
		node.position = Vector3(x, 0, 0)
		var ob := {"x": x, "kind": kind, "node": node, "z0": 0.0, "z1": 0.0, "hit": {}}
		match kind:
			"low":
				Models.box(node, Vector3(0.6, 0.9, Stage.PLAY_Z * 2.0 + 1.0), Vector3(0, 0.45, 0), Models.paint(Color("e0b020")))
				Models.box(node, Vector3(0.65, 0.12, Stage.PLAY_Z * 2.0 + 1.0), Vector3(0, 0.75, 0), Models.glow(Color("ff3030"), 2.0))
			"wall":
				var top := rng.randf() < 0.5
				ob.z0 = 0.0 if top else -Stage.PLAY_Z - 0.5
				ob.z1 = Stage.PLAY_Z + 0.5 if top else 0.0
				var zc: float = (float(ob.z0) + float(ob.z1)) * 0.5
				Models.box(node, Vector3(0.8, 3.5, float(ob.z1) - float(ob.z0)), Vector3(0, 1.75, zc), Models.mat(Color("5a5068"), 0.7, 0.3))
				Models.box(node, Vector3(0.85, 0.2, float(ob.z1) - float(ob.z0)), Vector3(0, 3.3, zc), Models.glow(Color("ff4fb0"), 2.5))
			"mines":
				var mines := []
				for k in 3:
					var mz := rng.randf_range(-Stage.PLAY_Z, Stage.PLAY_Z)
					var mx := rng.randf_range(-2.0, 2.0)
					var m := Models.sph(node, 0.35, Vector3(mx, 0.5, mz), Models.mat(Color("2a2434"), 0.7, 0.3))
					Models.sph(m, 0.12, Vector3(0, 0.3, 0), Models.glow(Color("ff3030"), 4.0))
					mines.append(m)
				ob.mines = mines
		obstacles.append(ob)
		x += rng.randf_range(12.0, 18.0)


func _hover_phase(dt: float) -> void:
	hover_t += dt
	cam_x += scroll * dt
	var groups: Array = cfg.hover_waves
	if group < groups.size() and hover_t >= float(groups[group][0]):
		for k in groups[group][1]:
			var m := spawn_monkey(String(k), Vector3(cam_x + VIEW_HALF + 3.0, 2.3, randf_range(-3, 3)))
			m.entering = 1.0
		group += 1
	_hover_obstacles_tick(dt)
	if cam_x >= hover_start_x + float(cfg.hover_len):
		_start_gunship()


## Дорога для полёта собрана из кусков: те, что остались позади, переносятся вперёд.
func _recycle_highway() -> void:
	if highway.is_empty():
		return
	var span := float(highway.size()) * Stage.HIGHWAY_SEG
	for seg in highway:
		var n := seg as Node3D
		if n.position.x < cam_x - 30.0:
			n.position.x += span


func _hover_obstacles_tick(_dt: float) -> void:
	obstacles = obstacles.filter(func(o): return is_instance_valid(o.node))
	for ob in obstacles:
		var node: Node3D = ob.node
		if float(ob.x) < cam_x - VIEW_HALF - 6.0:
			node.queue_free()
			continue
		for h in heroes:
			if h.out or h.merged or not h.riding or (ob.hit as Dictionary).has(h):
				continue
			var p: Vector3 = h.global_position
			var hit := false
			match String(ob.kind):
				"low":
					hit = absf(p.x - float(ob.x)) < 0.6 and p.y < 0.9
				"wall":
					hit = absf(p.x - float(ob.x)) < 0.7 and p.z > float(ob.z0) and p.z < float(ob.z1)
				"mines":
					for m in ob.mines:
						if is_instance_valid(m) and (m as Node3D).global_position.distance_to(p + Vector3(0, 0.5, 0)) < 0.9:
							Fx.explosion(self, (m as Node3D).global_position, 1.5)
							Sfx.play("boom", 0.1, -3.0)
							(m as Node3D).queue_free()
							hit = true
			if hit:
				ob.hit[h] = true
				h.take_hit(null, 10.0 * float(Game.diff().enemy_dmg), Vector3(-6.0, 4.0, 0), false, 0.5)
				h.position.x -= 1.0
				shake(0.3)


func _start_gunship() -> void:
	phase = "boss"
	Sfx.music("music_boss")
	var b: Gunship = GunshipScript.new()
	b.setup("admiral")
	b.level = self
	b.process_mode = Node.PROCESS_MODE_PAUSABLE
	b.position = Vector3(cam_x + 14.0, 6.0, 0)
	add_child(b)
	enemies.append(b)
	boss = b
	hud.banner("БОСС\nАДМИРАЛ БАБУИН", 2.5)
	hud.show_boss(b, "АДМИРАЛ БАБУИН")
	get_tree().create_timer(2.4).timeout.connect(func():
		if is_instance_valid(b):
			b.intro = false
			Sfx.play("roar"))


# ------------------------------------------------------------------ БОСС УРОВНЯ 1

func _start_boss() -> void:
	phase = "boss"
	cam_lock = true
	lock_x = cfg.boss_x
	Sfx.music("music_boss")
	var b: BossMonkey = (MagmaBossScript if level_id == 3 else BossScript).new()
	b.setup("boss")
	b.level = self
	b.process_mode = Node.PROCESS_MODE_PAUSABLE
	b.position = Vector3(float(cfg.boss_x) + 5.0, 14.0, 0)
	b.facing = -1
	add_child(b)
	enemies.append(b)
	boss = b
	b.set_state(Fighter.S.AIR)
	b.vel = Vector3(0, -5, 0)
	var bname := "ЛАВОВЫЙ ВЛАДЫКА" if level_id == 3 else "КОРОЛЬ МАРТЫШЕК"
	hud.banner("БОСС\n" + bname, 2.5)
	hud.show_boss(b, bname)
	get_tree().create_timer(2.2).timeout.connect(func():
		if is_instance_valid(b):
			b.intro = false
			Sfx.play("roar"))


# ------------------------------------------------------------------ ВРАГИ И ПРЕДМЕТЫ

func spawn_monkey(kind: String, at: Vector3 = Vector3.INF) -> Monkey:
	var m: Monkey
	if kind == "walker":
		m = WalkerScript.new()
	else:
		m = MonkeyScript.new()
	m.setup(kind)
	m.level = self
	m.process_mode = Node.PROCESS_MODE_PAUSABLE
	if at == Vector3.INF:
		spawn_side = (spawn_side + 1) % 3
		var z := randf_range(-Stage.PLAY_Z + 0.5, Stage.PLAY_Z - 0.5)
		match spawn_side:
			0:
				at = Vector3(cam_x + VIEW_HALF + 3.0, 0, z)
			1:
				at = Vector3(cam_x - VIEW_HALF - 3.0, 0, z)
			_:
				at = Vector3(cam_x + randf_range(-5, 5), -3.0, -Stage.PLAY_Z) if kind != "walker" else Vector3(cam_x + VIEW_HALF + 3.0, 0, z)
		if kind == "jet":
			at.y = 2.3
	m.position = at
	add_child(m)
	enemies.append(m)
	m.entering = 2.0
	if at.y < 0.0:
		m.vel = Vector3(0, 13.0, 1.5)
		m.set_state(Fighter.S.JUMP)
		Sfx.play("monkey", 0.2)
	return m


func boss_summon(n: int, kind: String = "small") -> void:
	for i in n:
		var m := spawn_monkey(kind, Vector3(cam_x + (VIEW_HALF + 2.0) * (1 if i % 2 == 0 else -1), 0, randf_range(-3, 3)))
		m.entering = 2.5


func spawn_item(kind: String, at: Vector3) -> Item:
	var it: Item = ItemScript.new()
	it.setup(kind)
	it.level = self
	it.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(it)
	it.global_position = at
	items.append(it)
	return it


func spawn_bubble(owner_h: Node, at: Vector3, v: Vector3) -> void:
	var b := spawn_item("bubble", at - Vector3(0, 0.7, 0))
	b.owner_f = owner_h
	b.team = 0
	b.vel = v
	b.state = "flying"


func item_near(p: Vector3, r: float) -> Item:
	for it in items:
		if is_instance_valid(it) and it.pickable() and Vector2(it.global_position.x - p.x, it.global_position.z - p.z).length() < r:
			return it
	return null


## Удар героя по предметам впереди (ящики, летящие бомбы, бананаранги).
func deflect_items(f: Node3D, reach: float) -> int:
	var n := 0
	var facing: int = f.facing
	for it in items.duplicate():
		if not is_instance_valid(it):
			continue
		var d: Vector3 = it.global_position - f.global_position
		if d.x * facing > -0.4 and d.x * facing < reach + 0.6 and absf(d.z) < 1.1 and d.y < 2.8:
			if it.deflect(f):
				n += 1
	return n


func nearest_enemy_any(p: Vector3) -> Fighter:
	var best: Fighter = null
	var bd := INF
	for e in enemies:
		if not is_instance_valid(e) or e.is_dead():
			continue
		var dd: float = e.global_position.distance_to(p)
		if dd < bd:
			bd = dd
			best = e
	return best


# ------------------------------------------------------------------ СОЕДИНЕНИЕ

func try_combine(h: Hero) -> void:
	if heroes.size() < 2:
		Fx.text(self, h.global_position + Vector3(0, 2.8, 0), "НУЖНЫ ДВА ИГРОКА", Color("9aa6bd"), 48, 0.8)
		return
	if giant or phase in ["over", "win", "elevator"]:
		return
	if combine_meter < 100.0:
		Fx.text(self, h.global_position + Vector3(0, 2.8, 0), "СОЕДИНЕНИЕ ЗАРЯЖАЕТСЯ", Color("9aa6bd"), 44, 0.8)
		return
	if not h.is_active():
		return
	_combine_req[h] = Time.get_ticks_msec()
	if _combine_pressers().size() < 2:
		Fx.text(self, h.global_position + Vector3(0, 2.8, 0), "ЖМИ ВМЕСТЕ С ДРУГОМ!", Color("ffe14a"), 52, 1.2)


## Кто из активных героев нажал «соединение» за последние 1,5 секунды.
func _combine_pressers() -> Array:
	var now := Time.get_ticks_msec()
	return heroes.filter(func(x): return x.is_active() and _combine_req.has(x) and now - int(_combine_req[x]) <= 1500)


## Проверяется каждый кадр. Если нажали все активные герои — соединяются все.
## Если нажали двое из троих, а третий за полсекунды не присоединился — соединяются двое,
## третий остаётся обычным тоботом.
func _combine_tick() -> void:
	if _combine_req.is_empty() or giant or combine_meter < 100.0 or phase in ["over", "win", "elevator"]:
		return
	var pressed := _combine_pressers()
	if pressed.size() < 2:
		return
	var active: Array = heroes.filter(func(x): return x.is_active())
	var last := 0
	for x in pressed:
		last = maxi(last, int(_combine_req[x]))
	if pressed.size() < active.size() and Time.get_ticks_msec() - last < 600:
		return   # ждём, вдруг третий тоже нажмёт
	var mid := Vector3.ZERO
	for o in pressed:
		mid += o.global_position
	mid /= pressed.size()
	var near: Array = pressed.filter(func(o): return Vector2(o.global_position.x - mid.x, o.global_position.z - mid.z).length() <= 3.2)
	if near.size() < 2:
		for o in pressed:
			Fx.text(self, o.global_position + Vector3(0, 2.8, 0), "ПОДОЙДИТЕ БЛИЖЕ!", Color("ffe14a"), 56, 0.8)
		_combine_req.clear()
		return
	near.sort_custom(func(x, y): return heroes.find(x) < heroes.find(y))
	_combine(near)


## Двое: первый ходит и прыгает, второй бьёт и делает Мега-удар.
## Трое: первый ходит, второй бьёт, третий прыгает и делает Мега-удар.
func _combine(team: Array, twins: bool = false) -> void:
	_combine_req.clear()
	combine_meter = 0.0
	var mid := Vector3.ZERO
	for h in team:
		mid += h.global_position
	mid /= team.size()
	mid.y = 0
	for h in team:
		if h.state == Fighter.S.CAR:
			h._to_robot()
		if h.carrying and is_instance_valid(h.carrying):
			h.carrying.drop()
			h.carrying = null
		h.merged = true
		h.visible = false
		h.vel = Vector3.ZERO
		h.set_state(Fighter.S.IDLE)
	giant = GiantScript.new()
	giant.setup(team)
	giant.twins = twins
	giant.level = self
	giant.process_mode = Node.PROCESS_MODE_PAUSABLE
	giant.position = mid
	giant.facing = team[0].facing
	add_child(giant)
	giant.invuln = 1.0
	Fx.burst(self, mid + Vector3(0, 2, 0), Color("ffe14a"), 4.0, 0.6)
	Fx.particles(self, mid + Vector3(0, 2, 0), Color("ffe14a"), 40, 10.0, 0.8, 0.14, 0.0)
	Sfx.play("transform", 0.0)
	Sfx.play("super", 0.0, -3.0)
	shake(0.5)
	if smoke:
		print("SMOKE_COMBINE ", team.size())
	if twins:
		return
	super_flash_text("СОЕДИНЕНИЕ! БОЛЬШОЙ ТОБОТ!" if team.size() == 2 else "ТРОЙНОЕ СОЕДИНЕНИЕ! МЕГА-ТОБОТ!", Color("ffe14a"))


## Тобот Твинс: братья соединяются в один большой робот (суперудар Y).
## Управляет игрок; гигант держится 12 секунд, его суперудар бьёт по кругу.
func twins_merge(h: Hero) -> void:
	var t: Hero = h.twin
	if t == null or not is_instance_valid(t) or giant:
		return
	if t.global_position.distance_to(h.global_position) > 6.0:
		t.global_position = h.global_position + Vector3(-1.2 * h.facing, 0, 0.4)
	_combine([h, t], true)
	giant.puncher = h
	giant.jumper = h
	giant.time_left = 12.0
	giant.mega = 100.0
	super_flash_text("СОЕДИНЕНИЕ БРАТЬЕВ! ТОБОТ ТВИНС!", Color("ff5af0"))
	if smoke:
		print("SMOKE_TWINS_MERGE")


func split_giant() -> void:
	if giant == null:
		return
	var p := giant.global_position
	Fx.burst(self, p + Vector3(0, 2, 0), Color("ffe14a"), 3.0, 0.5)
	Sfx.play("transform", 0.0)
	var n: int = giant.members.size()
	var i := 0
	for h in giant.members:
		h.merged = false
		h.visible = true
		h.global_position = Vector3(p.x + (i - (n - 1) / 2.0) * 1.8, 0, p.z)
		h.invuln = 1.5
		h.vel = Vector3.ZERO
		h.set_state(Fighter.S.IDLE)
		if giant.hp <= 0.0:
			h.hp = maxf(1.0, h.hp * 0.6)
		i += 1
	giant.queue_free()
	giant = null


# ------------------------------------------------------------------ КАМЕРА

func _update_camera(dt: float) -> void:
	if cam_lock:
		cam_x = move_toward(cam_x, lock_x, 12.0 * dt)
	var height := 5.6
	var dist := 10.8
	if phase == "boss":
		height = 6.6
		dist = 12.6
	var look_y := 1.1
	if giant:
		# камера отъезжает тем дальше, чем больше робот (втроём он огромный)
		var big := maxf(0.0, float(giant.size) - 1.8)
		height += 0.8 + big * 2.0
		dist += 1.2 + big * 4.0
		look_y += big * 1.4
	if phase in ["hover"] or (level_id == 2 and phase in ["boss", "win"]):
		height = 6.2
		dist = 12.0
	zoom = move_toward(zoom, 0.0, dt * 2.0)
	var target := Vector3(cam_x, height - zoom * 1.5, dist - zoom * 3.0)
	cam.position = cam.position.lerp(target, minf(1.0, dt * 6.0)) if dt < 1.0 else target
	var off := Vector3.ZERO
	if shake_t > 0.0:
		shake_t -= dt
		off = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake_amp * (shake_t / 0.3)
	cam.look_at(Vector3(cam.position.x, look_y, -0.8) + off * 0.4, Vector3.UP)
	cam.position += off * 0.25
	if space.has("far"):
		(space.far as Node3D).position.x = cam.position.x * 0.96
		(space.mid as Node3D).position.x = cam.position.x * 0.55


func shake(amount: float) -> void:
	shake_amp = maxf(shake_amp if shake_t > 0.0 else 0.0, amount)
	shake_t = 0.3


func hitstop(t: float) -> void:
	if Engine.time_scale < 1.0:
		return
	Engine.time_scale = 0.05
	get_tree().create_timer(t, true, false, true).timeout.connect(func(): Engine.time_scale = 1.0)


func super_flash(h: Hero, super_name: String) -> void:
	hud.super_banner(h, super_name)
	zoom = 1.0


func super_flash_text(text: String, color: Color) -> void:
	hud.super_text(text, color)
	zoom = 1.0


## Держит героев в кадре, а врагов — на платформе.
func clamp_fighter(f: Fighter) -> void:
	if f.team == 0:
		var lo := cam_x - VIEW_HALF + 0.6
		var hi := cam_x + VIEW_HALF - 0.6
		if not cam_lock and phase == "walk":
			hi = minf(hi + 4.0, float(cfg.end))
		f.position.x = clampf(f.position.x, lo, hi)
	else:
		f.position.x = clampf(f.position.x, -14.0, float(cfg.end) + 400.0)
		if f.state in [Fighter.S.IDLE, Fighter.S.WALK] and f.position.y <= 0.0 and phase != "walk":
			f.position.x = clampf(f.position.x, cam_x - VIEW_HALF - 4.0, cam_x + VIEW_HALF + 4.0)
		if f is BossMonkey:
			f.position.x = clampf(f.position.x, cam_x - VIEW_HALF + 1.5, cam_x + VIEW_HALF - 1.5)
		if phase in ["hover", "boss"] and level_id == 2 and f.flying:
			f.position.x = clampf(f.position.x, cam_x - VIEW_HALF - 2.0, cam_x + VIEW_HALF + 4.0)


func at_arena_edge(f: Fighter, dir: int) -> bool:
	if dir > 0:
		return f.position.x >= cam_x + VIEW_HALF - 1.6
	return f.position.x <= cam_x - VIEW_HALF + 1.6


# ------------------------------------------------------------------ ПОИСК ЦЕЛЕЙ

func nearest_enemy(from: Fighter, max_d: float) -> Fighter:
	var best: Fighter = null
	var best_d := max_d
	for e in enemies:
		if not is_instance_valid(e) or e.is_dead() or e.state == Fighter.S.DEAD:
			continue
		var d: Vector3 = e.global_position - from.global_position
		var dist := Vector2(d.x, d.z * 1.5).length()
		if sign(d.x) != from.facing:
			dist += 2.0
		if dist < best_d:
			best_d = dist
			best = e
	return best


func _targets() -> Array:
	var t: Array = []
	for h in heroes:
		if h.is_active():
			t.append(h)
	for h in partners:
		if is_instance_valid(h) and h.is_active() and h.twin_away <= 0.0:
			t.append(h)
	if giant:
		t.append(giant)
	return t


func nearest_hero(from: Fighter) -> Fighter:
	var best: Fighter = null
	var best_d := INF
	for h in _targets():
		var dist: float = h.global_position.distance_to(from.global_position)
		if dist < best_d:
			best_d = dist
			best = h
	return best


## Сколько обезьян уже стоит с этой стороны от героя.
func count_side(target: Node3D, side: float, except: Node) -> int:
	var n := 0
	for e in enemies:
		if e == except or not is_instance_valid(e):
			continue
		if sign(e.global_position.x - target.global_position.x) == side and absf(e.global_position.x - target.global_position.x) < 5.0:
			n += 1
	return n


func enemies_in_radius(p: Vector3, r: float) -> Array:
	return enemies.filter(func(e): return is_instance_valid(e) and not e.is_dead() and Vector2(e.global_position.x - p.x, e.global_position.z - p.z).length() < r + 0.3 * e.size)


func heroes_in_radius(p: Vector3, r: float) -> Array:
	return _targets().filter(func(h): return Vector2(h.global_position.x - p.x, h.global_position.z - p.z).length() < r)


func hit_heroes(attacker: Fighter, reach: float, dmg: float, knock: Vector3, launch: bool) -> int:
	var n := 0
	for h in _targets():
		var d: Vector3 = h.global_position - attacker.global_position
		var hr: float = 0.0 if h != giant else 0.8
		if d.x * attacker.facing > -0.3 - hr and d.x * attacker.facing < reach + 0.3 + hr and absf(d.z) < 0.7 * maxf(1.0, attacker.size * 0.6) + hr and absf(d.y) < 1.5 * attacker.size + 1.0:
			if h.take_hit(attacker, dmg, knock, launch, 0.35):
				n += 1
				Fx.spark(self, h.chest(), Color("ff6a6a"), 0.8)
	return n


# ------------------------------------------------------------------ ОЧЕРЕДЬ АТАК
## Одновременно бьют не больше N обезьян — так честнее, особенно для ребёнка.

func take_token(m: Fighter, ranged: bool = false) -> bool:
	var list := ranged_tokens if ranged else tokens
	list = list.filter(func(t): return is_instance_valid(t) and not t.is_dead())
	if ranged:
		ranged_tokens = list
	else:
		tokens = list
	if list.has(m):
		return true
	var cap := int(Game.diff().max_attackers) + (Game.players.size() - 1)
	if ranged:
		cap = maxi(1, cap - 1)
	if list.size() < cap:
		list.append(m)
		return true
	return false


func release_token(m: Fighter) -> void:
	tokens.erase(m)
	ranged_tokens.erase(m)


# ------------------------------------------------------------------ СОБЫТИЯ

func on_land(f: Fighter) -> void:
	if f.size > 1.5:
		shake(0.25)
	Sfx.play("land", 0.1, -6.0)


func on_enemy_died(m: Monkey) -> void:
	enemies.erase(m)
	release_token(m)
	for h in heroes:
		h.score += m.points / maxi(1, heroes.size())
		h.add_super(8.0)
	combine_meter = minf(100.0, combine_meter + 4.0)
	if m.kind == "big" and randf() < 0.5:
		spawn_item("battery", m.global_position + Vector3(0, 0.3, 0))
	if m == boss:
		_boss_defeated()


## Насколько скользко под ногами (0 — не скользко). Ледяной уровень переопределяет.
func slip_at(_p: Vector3) -> float:
	return 0.0


func on_boss_hp(_b: Fighter) -> void:
	pass


func _boss_defeated() -> void:
	phase = "win"
	win_t = 0.0
	Engine.time_scale = 0.35
	get_tree().create_timer(1.2, true, false, true).timeout.connect(func(): Engine.time_scale = 1.0)
	for e in enemies.duplicate():
		if is_instance_valid(e) and not e.is_dead():
			e.take_hit(null, 999, Vector3(sign(e.global_position.x - cam_x + 0.01) * 10, 10, 0), true)
	hud.banner("ПОБЕДА!", 4.0)
	Sfx.stop_music()
	Sfx.play("win", 0.0)
	for h in heroes:
		if not h.out:
			h.score += 2000


func on_hero_out(_h: Hero) -> void:
	if _alive_heroes().is_empty():
		if giant:
			split_giant()
		phase = "over"
		over_t = 0.0
		hud.show_continue(continues_left)


func _exit_tree() -> void:
	# виртуальные «джойстики» братьев-напарников больше не нужны
	for d in Pads.virtual.keys():
		if int(d) >= 300:
			Pads.virtual.erase(d)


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
				if boss:
					phase = "boss"
				elif level_id == 2 and hover_t > 0.0:
					phase = "hover"
				elif level_id == 2 and wave < 0:
					phase = "elevator"
				else:
					phase = "fight" if cam_lock else "walk"
				hud.hide_continue()
				return
	if left <= 0.0 or continues_left == 0 and over_t > 3.0:
		_finish(false)


func _finish(won: bool) -> void:
	var total := 0
	var list := []
	for h in heroes:
		total += h.score
		list.append({"hero": h.hero_id, "score": h.score})
	Game.last_result = {"won": won, "score": total, "heroes": list, "level": level_id}
	if smoke:
		print("SMOKE_RESULT level=%d won=%s score=%d t=%.0f" % [level_id, won, total, Engine.get_physics_frames() / 30.0])
		get_tree().quit()
		return
	Game.goto("result")


# ------------------------------------------------------------------ ПАУЗА

func _build_pause() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	pause_ui = Control.new()
	pause_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_ui.visible = false
	layer.add_child(pause_ui)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0.1, 0.65)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_ui.add_child(bg)
	var t := UiKit.label("ПАУЗА", 72, Color("ffe14a"))
	t.set_anchors_preset(Control.PRESET_CENTER_TOP)
	t.position = Vector2(-300, 180)
	t.size = Vector2(600, 100)
	pause_ui.add_child(t)
	var list := UiKit.menu_list(["Продолжить", "В главное меню"])
	list.name = "list"
	list.set_anchors_preset(Control.PRESET_CENTER)
	list.position = Vector2(-200, -20)
	pause_ui.add_child(list)


func _pause_input() -> void:
	if phase in ["over", "win"]:
		return
	var dev := Pads.any_just("start")
	if not paused:
		if dev != Pads.NONE and not smoke:
			paused = true
			pause_idx = 0
			pause_ui.visible = true
			get_tree().paused = true
			Engine.time_scale = 1.0
			UiKit.highlight(pause_ui.get_node("list"), pause_idx)
		return
	for d in Pads.devices():
		if Pads.just(d, "up") or Pads.just(d, "down"):
			pause_idx = 1 - pause_idx
			Sfx.play("select", 0.0)
			UiKit.highlight(pause_ui.get_node("list"), pause_idx)
	if dev != Pads.NONE or Pads.any_just("back") != Pads.NONE:
		_unpause()
		return
	if Pads.any_just("confirm") != Pads.NONE:
		Sfx.play("confirm", 0.0)
		if pause_idx == 0:
			_unpause()
		else:
			get_tree().paused = false
			Game.goto("title")


func _unpause() -> void:
	paused = false
	pause_ui.visible = false
	get_tree().paused = false
