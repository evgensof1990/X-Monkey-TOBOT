extends "res://scripts/game/level.gd"
## Уровень 5 — «Ледяная Антарктида», последний и самый трудный.
##
## Сюжет: разбитый Король Мартышек бежал на южный полюс к своему повелителю —
## Ледяному Императору. Тот построил во льдах ледяные пушки и хочет заморозить
## всю Землю вечной зимой. Тоботы высаживаются на ледяной шельф.
##
## Задания по ходу уровня:
## 1. Отбить лагерь обезьян; по всему уровню во льду вморожены пингвины — их можно спасти (бонус).
## 2. Ледяной град — с неба падают сосульки, а ледяные обезьяны кидают замораживающие шары.
## 3. Сломать три ледяные пушки (они стреляют замораживающими шарами).
## 4. Лавина: с горы катятся огромные снежные комья — увернись или разбей тремя ударами
##    (комья сбивают и обезьян!).
## 5. Пурга: ветер сдувает героев, видимость хуже, приходят йети.
## Финал: Ледяной Император на замёрзшем озере, бой в три этапа.
## Везде, где лёд гладкий и голубой, роботы скользят.

const IceEmperorScript := preload("res://scripts/game/ice_emperor.gd")
const IceCannonScript := preload("res://scripts/game/ice_cannon.gd")

const MISSIONS := [
	["ЗАДАНИЕ 1\nОТБЕЙ ЛЕДОВЫЙ ЛАГЕРЬ!", "Прогони обезьян из лагеря"],
	["ЗАДАНИЕ 2\nЛЕДЯНОЙ ГРАД!", "Следи за кругами на снегу — сверху падают сосульки"],
	["ЗАДАНИЕ 3\nСЛОМАЙ ЛЕДЯНЫЕ ПУШКИ!", "Ледяные пушки: %d / 3"],
	["ЗАДАНИЕ 4\nЛАВИНА!", "Уворачивайся от снежных комьев или разбей их (3 удара): %d с"],
	["ЗАДАНИЕ 5\nПУРГА!", "Ветер сносит — держись и победи йети"],
]

## Рация штаба: короткие реплики по ходу уровня (сюжет).
const RADIO := {
	"start": "ШТАБ: Тоботы, Король Мартышек сбежал к Ледяному Императору! Он хочет заморозить Землю.",
	"penguins": "ШТАБ: Обезьяны вморозили пингвинов в лёд! Разбейте лёд — спасите их.",
	"cannons": "ШТАБ: Впереди ледяные пушки. Попадание замораживает — двигайтесь!",
	"avalanche": "ШТАБ: Обезьяны обрушили лавину! Комья можно разбить — и они сбивают обезьян.",
	"blizzard": "ШТАБ: Начинается пурга. Ветер будет сдувать вас!",
	"boss": "ШТАБ: Это он — Ледяной Император. Последний бой. Удачи, Тоботы!",
	"armor": "ШТАБ: На нём ледяная броня! Бейте суперударами, чтобы расколоть её.",
	"win": "ШТАБ: Император повержен! Вечная зима отменяется. Вы спасли Землю!",
}

var mission := -1
var counter := 0
var penguins_freed := 0
var penguins_total := 0
var objective: Label
var radio: Label
var _radio_t := 0.0
var snow: CPUParticles3D
var storm: CPUParticles3D
var blizzard := false
var wind := 0.0
var _wind_t := 0.0
var _gust := 0.0
var avalanche_t := 0.0
var _ball_t := 0.0
var hail_t := 3.0
var cannons: Array = []
var _armor_said := false


func _ready() -> void:
	super._ready()
	snow = Stage.snowfall(500, false)
	add_child(snow)
	storm = Stage.snowfall(900, true)
	storm.emitting = false
	add_child(storm)
	_build_ui()
	for p in cfg.get("penguins", []):
		spawn_item("penguin", Vector3(float(p[0]), 0, float(p[1])))
		penguins_total += 1
	Sfx.music("music_level5")
	get_tree().create_timer(2.6).timeout.connect(func():
		if _radio_t <= 0.0:
			say("start", 5.0))
	if start_at_boss:
		mission = -1


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	objective = UiKit.label("", 26, Color("aef0ff"), 8)
	objective.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	objective.size = Vector2(1200, 40)
	objective.position = Vector2(-600, -150)
	layer.add_child(objective)
	radio = UiKit.label("", 24, Color("ffe9a8"), 8)
	radio.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	radio.size = Vector2(1400, 40)
	radio.position = Vector2(-700, -192)
	radio.modulate.a = 0.0
	layer.add_child(radio)


## Реплика штаба внизу экрана.
func say(key: String, t: float = 4.0) -> void:
	if not radio:
		return
	radio.text = String(RADIO.get(key, key))
	_radio_t = t
	radio.modulate.a = 1.0


func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	if paused:
		return
	if snow:
		snow.position = Vector3(cam_x, 11.0, -1.0)
		storm.position = Vector3(cam_x + 6.0, 8.0, 0.0)
	_radio_t -= dt
	if radio and _radio_t < 0.5:
		radio.modulate.a = clampf(_radio_t * 2.0, 0.0, 1.0)
	_blizzard_tick(dt)
	if phase == "fight":
		_wave_extras(dt)
	if phase == "boss" and boss and is_instance_valid(boss):
		var b := boss as IceEmperor
		if b.armor > 0.0 and not _armor_said:
			_armor_said = true
			say("armor", 5.0)
	_update_objective()


func _update_objective() -> void:
	if not objective:
		return
	var txt := ""
	if phase == "boss" and boss and is_instance_valid(boss):
		var b := boss as IceEmperor
		if b.armor > 0.0:
			txt = "► Расколи ледяную броню: %d%%" % int(ceil(100.0 * b.armor / maxf(1.0, b.armor_max)))
		else:
			txt = "► Победи Ледяного Императора! Этап %d / 3" % b.stage
	elif mission >= 0 and phase == "fight":
		var f: String = MISSIONS[mission][1]
		txt = "► " + (f % counter if "%d" in f else f)
	if penguins_total > 0 and phase not in ["boss", "win"]:
		txt += ("      " if txt != "" else "") + "Пингвины: %d / %d" % [penguins_freed, penguins_total]
	objective.text = txt


func _start_wave(i: int) -> void:
	super._start_wave(i)
	mission = i
	var w: Dictionary = cfg.waves[i]
	hud.banner(String(MISSIONS[i][0]), 2.4)
	Sfx.play("confirm", 0.0)
	if i == 0:
		get_tree().create_timer(3.0).timeout.connect(func(): say("penguins", 4.5))
	if int(w.get("cannons", 0)) > 0:
		say("cannons", 4.5)
		cannons.clear()
		var n := int(w.cannons)
		for k in n:
			var c: IceCannon = IceCannonScript.new()
			c.setup("cannon")
			c.level = self
			c.process_mode = Node.PROCESS_MODE_PAUSABLE
			c.position = Vector3(float(w.x) + 3.0 + k * 2.2 - (n - 1) * 1.1 + (k % 2) * 1.0, 0, -2.4 + k * 2.4)
			c.facing = -1
			add_child(c)
			enemies.append(c)
			cannons.append(c)
		counter = 0
	if float(w.get("avalanche", 0.0)) > 0.0:
		avalanche_t = float(w.avalanche)
		_ball_t = 1.5
		counter = int(ceil(avalanche_t))
		say("avalanche", 5.0)
		shake(0.6)
		Sfx.play("roar", 0.0, -4.0)
	if w.get("blizzard", false):
		set_blizzard(true)
		say("blizzard", 4.5)


## Волна заканчивается, только когда кончилась и лавина.
func _fight_phase(dt: float) -> void:
	if avalanche_t > 0.0:
		var groups: Array = cfg.waves[wave].groups
		if group >= groups.size() and enemies.is_empty():
			group_t += dt
			return
	super._fight_phase(dt)
	if phase == "walk":
		# волна пройдена
		if blizzard and not cfg.waves[wave].get("keep_blizzard", false):
			set_blizzard(false)
		var bonus := 1000
		for h in heroes:
			if not h.out:
				h.score += bonus / maxi(1, heroes.size())
		Fx.text(self, Vector3(cam_x, 4.5, 0), "ЗАДАНИЕ ВЫПОЛНЕНО! +%d" % bonus, Color("7dffb0"), 80, 1.6)
		mission = -1


func _wave_extras(dt: float) -> void:
	var w: Dictionary = cfg.waves[wave]
	# ледяной град: сосульки падают рядом с героями
	if w.get("hail", false) or w.get("blizzard", false):
		hail_t -= dt
		if hail_t <= 0.0:
			hail_t = randf_range(2.2, 3.6) / maxf(0.6, float(Game.diff().enemy_dmg))
			var alive := _alive_heroes()
			var at := Vector3(cam_x + randf_range(-6.5, 6.5), 0, randf_range(-3.0, 3.0))
			if not alive.is_empty() and randf() < 0.6:
				var h: Node3D = alive.pick_random()
				at = Vector3(h.global_position.x + randf_range(-1.2, 1.2), 0, clampf(h.global_position.z + randf_range(-0.8, 0.8), -3.2, 3.2))
			IceHazard.spawn(self, "icicle", at, {"flight": 1.3, "radius": 1.2, "dmg": 10.0})
	if int(w.get("cannons", 0)) > 0:
		counter = 0
		for c in cannons:
			if not is_instance_valid(c) or c.is_dead():
				counter += 1
	if avalanche_t > 0.0:
		avalanche_t -= dt
		counter = int(ceil(maxf(0.0, avalanche_t)))
		_ball_t -= dt
		if int(avalanche_t * 4.0) % 6 == 0:
			shake(0.05)
		if _ball_t <= 0.0 and avalanche_t > 1.0:
			_ball_t = randf_range(1.1, 1.8)
			_roll_snowball()


## Снежный ком выкатывается справа (с горы) по одной из дорожек.
func _roll_snowball() -> void:
	var alive := _alive_heroes()
	var z := randf_range(-2.8, 2.8)
	if not alive.is_empty() and randf() < 0.65:
		z = clampf((alive.pick_random() as Node3D).global_position.z + randf_range(-0.5, 0.5), -2.8, 2.8)
	var x := cam_x + VIEW_HALF + 4.0
	# стрелка-предупреждение у края экрана
	var warn := Fx.laser(self, Vector3(x - 4.0, 0.06, z), Vector3(cam_x - VIEW_HALF, 0.06, z), Color(1.0, 0.3, 0.3), 0.6, 0.8)
	warn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().create_timer(0.7, false).timeout.connect(func():
		if phase in ["fight", "walk"]:
			var b := spawn_item("snowball", Vector3(x, 0, z))
			b.vel = Vector3(-randf_range(6.5, 8.5), 0, 0)
			Sfx.play("roar", 0.3, -10.0))


func set_blizzard(on: bool) -> void:
	blizzard = on
	if storm:
		storm.emitting = on
	for c in get_children():
		if c is WorldEnvironment:
			var env: Environment = (c as WorldEnvironment).environment
			var tw := create_tween()
			tw.tween_property(env, "fog_density", 0.022 if on else 0.0055, 1.5)
	if not on:
		wind = 0.0


## Пурга: порывы ветра то влево, то вправо сдвигают стоящих на земле героев.
func _blizzard_tick(dt: float) -> void:
	if not blizzard or phase in ["win", "over"]:
		wind = move_toward(wind, 0.0, dt * 4.0)
		return
	_wind_t -= dt
	if _wind_t <= 0.0:
		_wind_t = randf_range(3.0, 5.0)
		_gust = (-1.0 if randf() < 0.65 else 1.0) * randf_range(2.2, 3.2)
		Fx.text(self, Vector3(cam_x, 5.2, 0), "ПОРЫВ ВЕТРА %s" % ("←" if _gust < 0.0 else "→"), Color("dff6ff"), 64, 0.9)
	var target := _gust if _wind_t > 1.2 else 0.0
	wind = move_toward(wind, target, dt * 3.0)
	if storm:
		storm.gravity = Vector3(-10.0 if wind <= 0.0 else 10.0, -1.5, 0)
		storm.direction = Vector3(-1.0 if wind <= 0.0 else 1.0, -1, 0)
	for h in heroes:
		if h.out or not h.is_active() or h.state == Fighter.S.SUPER:
			continue
		h.position.x += wind * dt
		clamp_fighter(h)


## Насколько скользко под ногами: 0 — снег, ближе к 1 — гладкий лёд.
func slip_at(p: Vector3) -> float:
	for pt in cfg.get("ice_patches", []):
		if absf(p.x - float(pt[0])) < float(pt[1]) * 0.5 and absf(p.z) < Stage.PLATFORM_HALF_WIDTH - 0.5:
			return 0.88
	if phase == "boss" and absf(p.x - (float(cfg.end) - 22.0)) < 10.0:
		return 0.55
	return 0.0


func on_penguin_freed() -> void:
	penguins_freed += 1
	if penguins_freed == penguins_total:
		Fx.text(self, Vector3(cam_x, 4.8, 0), "ВСЕ ПИНГВИНЫ СПАСЕНЫ! +3000", Color("ffe14a"), 84, 2.0)
		for h in heroes:
			if not h.out:
				h.score += 3000 / maxi(1, heroes.size())


func _start_boss() -> void:
	phase = "boss"
	mission = -1
	cam_lock = true
	lock_x = cfg.boss_x
	set_blizzard(false)
	Sfx.music("music_boss5")
	var b: IceEmperor = IceEmperorScript.new()
	b.setup("iceboss")
	b.level = self
	b.process_mode = Node.PROCESS_MODE_PAUSABLE
	b.position = Vector3(float(cfg.boss_x) + 5.0, 16.0, 0)
	b.facing = -1
	add_child(b)
	enemies.append(b)
	boss = b
	b.set_state(Fighter.S.AIR)
	b.vel = Vector3(0, -6, 0)
	var bname := "ЛЕДЯНОЙ ИМПЕРАТОР"
	hud.banner("ФИНАЛЬНЫЙ БОСС\n" + bname, 2.8)
	hud.show_boss(b, bname)
	say("boss", 4.0)
	# для проверки этапов босса: --boss-hp=0.5 сразу ставит половину здоровья
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("--boss-hp="):
			b.hp = b.max_hp * float(String(a).substr(10))
	get_tree().create_timer(2.6).timeout.connect(func():
		if is_instance_valid(b):
			b.intro = false
			IceHazard.spike_ring(self, b.global_position, 3.0, 10)
			shake(0.6)
			Sfx.play("roar"))


func _boss_defeated() -> void:
	set_blizzard(false)
	super._boss_defeated()
	hud.banner("ПОБЕДА!\nАНТАРКТИДА СВОБОДНА!", 4.0)
	say("win", 4.5)
	for h in heroes:
		if not h.out:
			h.score += 3000


func on_enemy_died(m: Monkey) -> void:
	super.on_enemy_died(m)
	if m.kind == "yeti" and randf() < 0.5:
		spawn_item("battery", m.global_position + Vector3(0, 0.3, 0))
	if m.kind == "cannon":
		Fx.text(self, m.global_position + Vector3(0, 3.0, 0), "ПУШКА СЛОМАНА!", Color("7dffb0"), 72, 1.0)
