extends Node3D
## Уровень 1: «Космическая платформа».
## Герои идут вправо, на каждой «арене» камера останавливается и нападают обезьяны.
## В конце — босс Король Мартышек.

const HeroScript := preload("res://scripts/game/hero.gd")
const MonkeyScript := preload("res://scripts/game/monkey.gd")
const BossScript := preload("res://scripts/game/boss.gd")
const HudScript := preload("res://scripts/game/hud.gd")

const LEVEL_END := 118.0
const VIEW_HALF := 8.0
const BOSS_X := 104.0

## Волны врагов: где останавливается камера и кто выбегает.
## Каждая группа: [задержка в секундах, [типы обезьян]].
const WAVES := [
	{"x": 12.0, "groups": [[0.0, ["small", "small"]], [3.0, ["small"]]]},
	{"x": 32.0, "groups": [[0.0, ["small", "small", "small"]], [4.0, ["big"]]]},
	{"x": 54.0, "groups": [[0.0, ["big", "small"]], [3.5, ["small", "small"]], [7.0, ["small"]]]},
	{"x": 78.0, "groups": [[0.0, ["big", "big"]], [4.0, ["small", "small", "small"]]]},
]

var heroes: Array = []
var enemies: Array = []
var cam: Camera3D
var cam_x := 0.0
var cam_min := 0.0
var cam_lock := false
var lock_x := 0.0
var wave := -1
var group := 0
var group_t := 0.0
var phase := "walk"    # walk, fight, boss, win, over
var tokens: Array = []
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


func setup(d: Dictionary) -> void:
	smoke = bool(d.get("smoke", false))
	start_at_boss = bool(d.get("boss", false))


func _ready() -> void:
	# Уровень слушает кнопку паузы всегда, а герои и обезьяны во время паузы замирают.
	process_mode = Node.PROCESS_MODE_ALWAYS
	continues_left = int(Game.diff().continues)
	Stage.build_space(self)
	Stage.build_platform(self, -12.0, LEVEL_END + 14.0)
	_build_end_gate()
	cam = Camera3D.new()
	cam.fov = 48.0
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
		h.position = Vector3(-4.0 + i * 1.6, 0, -0.8 + i * 1.6)
		add_child(h)
		heroes.append(h)

	if start_at_boss:
		wave = WAVES.size() - 1
		cam_x = BOSS_X - 0.5
		for h in heroes:
			h.position.x += cam_x
		_update_camera(1.0)

	hud = HudScript.new()
	hud.level = self
	add_child(hud)
	_build_pause()
	hud.banner("УРОВЕНЬ 1\nКОСМИЧЕСКАЯ ПЛАТФОРМА", 2.5)
	Sfx.music("music_level")


func _build_end_gate() -> void:
	var trim := Models.mat(Color("4b5368"), 0.7, 0.35)
	var glow := Models.glow(Color("ff4fb0"), 2.5)
	var x := LEVEL_END + 2.0
	Models.box(self, Vector3(1.0, 7.0, 1.0), Vector3(x, 3.5, -4.0), trim)
	Models.box(self, Vector3(1.0, 7.0, 1.0), Vector3(x, 3.5, 4.0), trim)
	Models.box(self, Vector3(1.2, 1.0, 9.0), Vector3(x, 7.0, 0), trim)
	Models.box(self, Vector3(0.2, 0.3, 8.0), Vector3(x - 0.6, 6.5, 0), glow)


# ------------------------------------------------------------------ ЦИКЛ

func _physics_process(dt: float) -> void:
	_pause_input()
	if paused:
		return
	match phase:
		"walk":
			_walk_phase()
		"fight":
			_fight_phase(dt)
		"win":
			win_t += dt
			for h in heroes:
				if not h.out:
					h.vel = Vector3.ZERO
			if win_t > 4.5:
				_finish(true)
		"over":
			_over_phase(dt)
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
	var next_x: float = WAVES[wave + 1].x if wave + 1 < WAVES.size() else BOSS_X
	cam_x = maxf(cam_x, minf(lead - 2.0, next_x))
	if cam_x >= next_x - 0.01:
		cam_x = next_x
		if wave + 1 < WAVES.size():
			_start_wave(wave + 1)
		else:
			_start_boss()


func _start_wave(i: int) -> void:
	wave = i
	group = 0
	group_t = 0.0
	phase = "fight"
	cam_lock = true
	lock_x = WAVES[i].x
	hud.hide_go()


func _fight_phase(dt: float) -> void:
	group_t += dt
	var groups: Array = WAVES[wave].groups
	if group < groups.size():
		var g: Array = groups[group]
		if group_t >= float(g[0]) or (enemies.is_empty() and group > 0):
			var kinds: Array = g[1].duplicate()
			if Game.players.size() > 1 and group == 0:
				kinds.append("small")
			for k in kinds:
				spawn_monkey(String(k))
			group += 1
			group_t = maxf(group_t, float(g[0]))
	elif enemies.is_empty():
		phase = "walk"
		cam_lock = false
		hud.show_go()
		Sfx.play("win", 0.0, -6.0)


func _start_boss() -> void:
	phase = "boss"
	cam_lock = true
	lock_x = BOSS_X
	Sfx.music("music_boss")
	var b: BossMonkey = BossScript.new()
	b.setup("boss")
	b.level = self
	b.process_mode = Node.PROCESS_MODE_PAUSABLE
	b.position = Vector3(BOSS_X + 5.0, 14.0, 0)
	b.facing = -1
	add_child(b)
	enemies.append(b)
	boss = b
	b.set_state(Fighter.S.AIR)
	b.vel = Vector3(0, -5, 0)
	hud.banner("БОСС\nКОРОЛЬ МАРТЫШЕК", 2.5)
	hud.show_boss(b)
	get_tree().create_timer(2.2).timeout.connect(func():
		if is_instance_valid(b):
			b.intro = false
			Sfx.play("roar"))


func spawn_monkey(kind: String, at: Vector3 = Vector3.INF) -> Monkey:
	var m: Monkey = MonkeyScript.new()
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
				# Выпрыгивает снизу из-за края платформы
				at = Vector3(cam_x + randf_range(-5, 5), -3.0, -Stage.PLAY_Z)
	m.position = at
	add_child(m)
	enemies.append(m)
	m.entering = 2.0
	if at.y < 0.0:
		m.vel = Vector3(0, 13.0, 1.5)
		m.set_state(Fighter.S.JUMP)
		Sfx.play("monkey", 0.2)
	return m


func boss_summon(n: int) -> void:
	for i in n:
		var m := spawn_monkey("small", Vector3(cam_x + (VIEW_HALF + 2.0) * (1 if i % 2 == 0 else -1), 0, randf_range(-3, 3)))
		m.entering = 2.5


# ------------------------------------------------------------------ КАМЕРА

func _update_camera(dt: float) -> void:
	if cam_lock:
		cam_x = move_toward(cam_x, lock_x, 12.0 * dt)
	var target := Vector3(cam_x, 5.6, 10.8)
	if boss and is_instance_valid(boss) and phase == "boss":
		target = Vector3(cam_x, 6.6, 12.6)
	cam.position = cam.position.lerp(target, minf(1.0, dt * 6.0)) if dt < 1.0 else target
	var off := Vector3.ZERO
	if shake_t > 0.0:
		shake_t -= dt
		off = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake_amp * (shake_t / 0.3)
	cam.look_at(Vector3(cam.position.x, 1.1, -0.8) + off * 0.4, Vector3.UP)
	cam.position += off * 0.25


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


## Держит героев в кадре, а босса и обезьян — на платформе.
func clamp_fighter(f: Fighter) -> void:
	if f.team == 0:
		var lo := cam_x - VIEW_HALF + 0.6
		var hi := cam_x + VIEW_HALF - 0.6
		if not cam_lock:
			hi = minf(hi + 4.0, LEVEL_END)
		f.position.x = clampf(f.position.x, lo, hi)
	else:
		f.position.x = clampf(f.position.x, -10.0, LEVEL_END + 10.0)
		if f.state in [Fighter.S.IDLE, Fighter.S.WALK] and f.position.y <= 0.0 and phase != "walk":
			f.position.x = clampf(f.position.x, cam_x - VIEW_HALF - 4.0, cam_x + VIEW_HALF + 4.0)
		if f is BossMonkey:
			f.position.x = clampf(f.position.x, cam_x - VIEW_HALF + 1.5, cam_x + VIEW_HALF - 1.5)


func at_arena_edge(f: Fighter, dir: int) -> bool:
	if dir > 0:
		return f.position.x >= cam_x + VIEW_HALF - 1.6
	return f.position.x <= cam_x - VIEW_HALF + 1.6


# ------------------------------------------------------------------ ПОИСК ЦЕЛЕЙ

func nearest_enemy(from: Fighter, max_d: float) -> Fighter:
	var best: Fighter = null
	var best_d := max_d
	for e in enemies:
		if e.is_dead() or e.state == Fighter.S.DEAD:
			continue
		var d: Vector3 = e.global_position - from.global_position
		var dist := Vector2(d.x, d.z * 1.5).length()
		# Предпочитаем тех, кто впереди
		if sign(d.x) != from.facing:
			dist += 2.0
		if dist < best_d:
			best_d = dist
			best = e
	return best


func nearest_hero(from: Fighter) -> Fighter:
	var best: Fighter = null
	var best_d := INF
	for h in heroes:
		if h.out or h.respawn_t >= 0.0 or h.is_dead():
			continue
		var dist: float = h.global_position.distance_to(from.global_position)
		if dist < best_d:
			best_d = dist
			best = h
	return best


func enemies_in_radius(p: Vector3, r: float) -> Array:
	return enemies.filter(func(e): return not e.is_dead() and Vector2(e.global_position.x - p.x, e.global_position.z - p.z).length() < r + 0.3 * e.size)


func heroes_in_radius(p: Vector3, r: float) -> Array:
	return heroes.filter(func(h): return not h.out and Vector2(h.global_position.x - p.x, h.global_position.z - p.z).length() < r)


func hit_heroes(attacker: Fighter, reach: float, dmg: float, knock: Vector3, launch: bool) -> void:
	for h in heroes:
		if h.out:
			continue
		var d: Vector3 = h.global_position - attacker.global_position
		if d.x * attacker.facing > -0.3 and d.x * attacker.facing < reach + 0.3 and absf(d.z) < 0.7 * maxf(1.0, attacker.size * 0.6) and absf(d.y) < 1.5 * attacker.size:
			if h.take_hit(attacker, dmg, knock, launch, 0.35):
				Fx.spark(self, h.chest(), Color("ff6a6a"), 0.8)


# ------------------------------------------------------------------ ОЧЕРЕДЬ АТАК
## Одновременно бьют не больше N обезьян — так честнее, особенно для ребёнка.

func take_token(m: Fighter) -> bool:
	tokens = tokens.filter(func(t): return is_instance_valid(t) and not t.is_dead())
	if tokens.has(m):
		return true
	if tokens.size() < int(Game.diff().max_attackers) + (1 if Game.players.size() > 1 else 0):
		tokens.append(m)
		return true
	return false


func release_token(m: Fighter) -> void:
	tokens.erase(m)


# ------------------------------------------------------------------ СОБЫТИЯ

func on_land(f: Fighter) -> void:
	if f.size > 1.5:
		shake(0.25)
	Sfx.play("land", 0.1, -6.0)


func on_enemy_died(m: Monkey) -> void:
	enemies.erase(m)
	tokens.erase(m)
	for h in heroes:
		h.score += m.points / maxi(1, heroes.size())
		h.add_super(8.0)
	if m == boss:
		_boss_defeated()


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
				phase = "boss" if boss else ("fight" if cam_lock else "walk")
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
	Game.last_result = {"won": won, "score": total, "heroes": list}
	if smoke:
		print("SMOKE_RESULT won=%s score=%d" % [won, total])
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
