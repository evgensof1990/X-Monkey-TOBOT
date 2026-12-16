class_name Monkey
extends Fighter
## Злые космические обезьяны и их умное поведение.
## kind: small (мелкая), big (крупная), bomber (подрывник), ninja (ниндзя), jet (ракетная),
## ember (угольная, прыгучая), lava (лавовая, кидает огненные шары), magma (магмовый громила,
## бьёт кулаками в землю так, что вокруг вспыхивает огненное кольцо).
##
## Как думает обезьяна:
## * выбирает сторону от героя, где меньше своих, и держится на дистанции, кружит и делает обманки;
## * атакует по очереди (жетон атаки), чтобы не нападать толпой;
## * отпрыгивает, когда герой замахивается рядом;
## * мелкие прыгают в атаку издалека, подрывники кидают бомбы, ниндзя — бананаранг;
## * сильно побитые иногда убегают и возвращаются.

const KINDS := {
	"small": {"hp": 32.0, "speed": 3.8, "dmg": 7.0, "reach": 1.3, "windup": 0.5, "size": 0.9, "points": 100, "dodge": 0.25, "leap": 0.35},
	"big": {"hp": 95.0, "speed": 2.7, "dmg": 13.0, "reach": 1.7, "windup": 0.7, "size": 1.4, "points": 300, "dodge": 0.0, "leap": 0.0},
	"bomber": {"hp": 40.0, "speed": 3.4, "dmg": 6.0, "reach": 1.2, "windup": 0.5, "size": 0.95, "points": 200, "dodge": 0.3, "leap": 0.0},
	"ninja": {"hp": 55.0, "speed": 5.0, "dmg": 9.0, "reach": 1.4, "windup": 0.32, "size": 0.95, "points": 250, "dodge": 0.65, "leap": 0.25},
	"jet": {"hp": 36.0, "speed": 4.5, "dmg": 8.0, "reach": 1.3, "windup": 0.4, "size": 0.9, "points": 200, "dodge": 0.0, "leap": 0.0},
	# Уровень 3, огненная планета: три обезьяны от слабой к сильной
	"ember": {"hp": 34.0, "speed": 4.4, "dmg": 7.0, "reach": 1.3, "windup": 0.42, "size": 0.9, "points": 150, "dodge": 0.3, "leap": 0.55},
	"lava": {"hp": 62.0, "speed": 3.3, "dmg": 9.0, "reach": 1.4, "windup": 0.55, "size": 1.05, "points": 300, "dodge": 0.15, "leap": 0.0},
	"magma": {"hp": 150.0, "speed": 2.5, "dmg": 15.0, "reach": 1.8, "windup": 0.75, "size": 1.55, "points": 500, "dodge": 0.0, "leap": 0.0},
	# Уровень 5, Антарктида: снежная (быстрая, скользит в подкате), ледяная (кидает
	# ледяные шары, они замораживают) и йети (громила, удар по льду — ледяные шипы вокруг)
	"snow": {"hp": 38.0, "speed": 4.6, "dmg": 8.0, "reach": 1.3, "windup": 0.4, "size": 0.92, "points": 150, "dodge": 0.35, "leap": 0.0},
	"frost": {"hp": 60.0, "speed": 3.4, "dmg": 9.0, "reach": 1.4, "windup": 0.5, "size": 1.0, "points": 300, "dodge": 0.2, "leap": 0.0},
	"yeti": {"hp": 175.0, "speed": 2.6, "dmg": 16.0, "reach": 1.9, "windup": 0.7, "size": 1.6, "points": 600, "dodge": 0.0, "leap": 0.0},
	# Раунд 6, город: робо-бандиты (бьют кулаками), бандиты-стрелки и грабители банка,
	# мини-монстры кайдзю. Побеждённые роботы рассыпаются на детальки.
	"bandit": {"hp": 46.0, "speed": 4.2, "dmg": 8.0, "reach": 1.35, "windup": 0.45, "size": 0.95, "points": 200, "dodge": 0.25, "leap": 0.2},
	"gunbot": {"hp": 52.0, "speed": 3.4, "dmg": 6.0, "reach": 1.3, "windup": 0.5, "size": 1.0, "points": 250, "dodge": 0.2, "leap": 0.0},
	"robber": {"hp": 70.0, "speed": 4.6, "dmg": 9.0, "reach": 1.4, "windup": 0.45, "size": 1.0, "points": 400, "dodge": 0.3, "leap": 0.2},
	"minimon": {"hp": 40.0, "speed": 4.6, "dmg": 8.0, "reach": 1.3, "windup": 0.4, "size": 0.85, "points": 150, "dodge": 0.2, "leap": 0.5},
}

## Злодеи-роботы: при победе рассыпаются на детальки.
const ROBOTS := ["bandit", "gunbot", "robber"]

var kind := "small"
var speed := 3.4
var dmg := 7.0
var reach := 1.3
var windup_time := 0.55
var attack_cd := 1.0
var points := 100
var dodge_chance := 0.2
var leap_chance := 0.0
var target: Fighter = null
var has_token := false
var token_t := 0.0
var laugh_t := 0.0
var laugh_label: Label3D
var entering := 0.0
var side := 1.0
var side_t := 0.0
var phase := 0.0
var dodge_cd := 0.0
var feint_t := 0.0
var retreat_t := 0.0
var retreated := false
var leaping := false
var move := ""       # особое действие: throw, boomerang, swoop, leap
var _hit_done := false


func setup(k: String) -> void:
	kind = k
	var c: Dictionary = KINDS.get(k, KINDS.small)
	var d := Game.diff()
	max_hp = float(c.hp) * float(d.enemy_hp)
	hp = max_hp
	speed = float(c.speed)
	dmg = float(c.dmg)
	reach = float(c.reach)
	windup_time = float(c.windup) / sqrt(float(d.aggr))
	size = float(c.size)
	points = int(c.points)
	dodge_chance = float(c.dodge) * float(d.aggr)
	leap_chance = float(c.leap)
	heavy = k in ["big", "magma", "yeti"]
	flying = k == "jet"
	hover_y = 2.3
	attack_cd = randf_range(0.6, 1.4) / float(d.aggr)
	phase = randf() * TAU
	side = 1.0 if randf() < 0.5 else -1.0


func is_boss() -> bool:
	return false


func _ready() -> void:
	super._ready()
	team = 1
	is_ape = true
	model = Node3D.new()
	add_child(model)
	var inner := Node3D.new()
	model.add_child(inner)
	parts = _build(inner)
	laugh_label = Label3D.new()
	laugh_label.text = "ХА-ХА-ХА!"
	laugh_label.font_size = 72
	laugh_label.pixel_size = 0.006
	laugh_label.modulate = Color("d8ff4a")
	laugh_label.outline_size = 14
	laugh_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	laugh_label.no_depth_test = true
	laugh_label.position = Vector3(0, 2.3 * size, 0)
	laugh_label.visible = false
	add_child(laugh_label)
	collect_meshes()


## Какая модель со скелетом у каждого вида злодея (остальные собираются из деталей).
const RIGS := {
	"small": {"rig": "m_chimp"},
	"bomber": {"rig": "m_simio", "scale": 0.95},
	"ninja": {"rig": "m_trooper"},
	"jet": {"rig": "m_macaque"},
	"big": {"rig": "m_orangutan", "scale": 1.05},
	"boss": {"rig": "m_muscular", "scale": 1.0},
	"ember": {"rig": "m_chimp", "tint": Color(1.3, 0.6, 0.42), "glow": Color(0.8, 0.2, 0.0)},
	"lava": {"rig": "m_macaque", "tint": Color(1.1, 0.55, 0.4), "glow": Color(0.9, 0.25, 0.0)},
	"magma": {"rig": "m_lava", "scale": 1.1},
	"magmaboss": {"rig": "m_lava", "scale": 1.15},
	"snow": {"rig": "m_chimp", "frost": 0.42, "frost_color": Color(0.75, 0.88, 1.0), "glow_energy": 0.55},
	"frost": {"rig": "m_macaque", "frost": 0.7, "frost_color": Color(0.62, 0.84, 1.0), "glow": Color(0.2, 0.55, 1.0), "glow_energy": 0.7},
	"yeti": {"rig": "m_orangutan", "scale": 1.05, "frost": 0.75, "frost_color": Color(0.92, 0.95, 1.0), "glow": Color(0.3, 0.55, 1.0), "glow_energy": 0.35},
	"iceboss": {"rig": "m_muscular", "scale": 1.0, "frost": 0.6, "frost_color": Color(0.5, 0.72, 1.0), "glow": Color(0.25, 0.6, 1.0), "glow_energy": 0.45},
	"bandit": {"rig": "patrol", "primary": Color("5a3a8a")},
	"gunbot": {"rig": "medic", "primary": Color("8a2a4a")},
	"robber": {"rig": "d_light", "primary": Color("3a3e48")},
	"minimon": {"rig": "m_lava", "scale": 0.75, "tint": Color(0.45, 1.25, 0.55), "glow": Color(0.2, 1.0, 0.3)},
}
## Высота моделей со скелетом подобрана под прежние обезьяны (около 1,4 м при size = 1).
const RIG_SCALE := 0.7


func _build(inner: Node3D) -> Dictionary:
	if RIGS.has(kind):
		var d: Dictionary = (RIGS[kind] as Dictionary).duplicate()
		d["id"] = kind
		d["scale"] = float(d.get("scale", 1.0)) * RIG_SCALE
		var r := MechRig.build(inner, d)
		inner.scale = Vector3.ONE * size
		if kind == "jet":
			# ракетный ранец за спиной
			var pack := Node3D.new()
			pack.position = Vector3(0, 0.95, -0.24)
			inner.add_child(pack)
			Models.box(pack, Vector3(0.42, 0.42, 0.2), Vector3.ZERO, Models.mat(Color("6b6f7c"), 0.7, 0.35))
			var fl := []
			for sd in [-1, 1]:
				Models.cyl(pack, 0.08, 0.32, Vector3(0.15 * sd, -0.08, -0.1), Models.mat(Color("4a4e58"), 0.8, 0.3))
				fl.append(Models.sph(pack, 0.07, Vector3(0.15 * sd, -0.3, -0.1), Models.glow(Color("ffa030"), 5.0), Vector3(1, 2.4, 1)))
			r["flames"] = fl
		return r
	var p := Models.build_monkey(inner, kind)
	inner.scale = Vector3.ONE * size
	return p


func laugh(t: float) -> void:
	if is_dead() or state in [S.AIR, S.DOWN, S.DEAD, S.GRABBED]:
		return
	_drop_token()
	laugh_t = t
	vel = Vector3.ZERO
	damage_mult = 1.5
	set_state(S.LAUGH)


func take_hit(attacker: Node, d: float, knock: Vector3, launch: bool, stun: float = 0.3) -> bool:
	if state == S.LAUGH and not launch and hp - d * damage_mult > 0.0:
		if not can_be_hit():
			return false
		hp -= d * damage_mult
		flash_t = 0.1
		position.x += sign(knock.x) * 0.1
		return true
	if state == S.GRABBED and has_meta("bubbled"):
		flash_t = 0.1
		return true
	var ok := super.take_hit(attacker, d, knock, launch, stun)
	if ok and level and attacker is Hero and (attacker as Hero).state == S.SUPER:
		# попадание суперудара: цветная вспышка искр и маленький огненный шар
		var col: Color = (attacker as Hero).data.primary.lerp(Color.WHITE, 0.35)
		Fx.hit_flash(level, chest(), col, 1.2 + size * 0.3)
		Fx.fireball(level, chest(), 0.9 * size, 0.45)
	if ok:
		_drop_token()
		move = ""
		if randf() < 0.4:
			Sfx.play("monkey", 0.2, -4.0)
		if not retreated and hp < max_hp * 0.3 and randf() < 0.35 and not is_dead():
			retreated = true
			retreat_t = 1.6
	return ok


func _drop_token() -> void:
	if has_token and level:
		level.release_token(self)
	has_token = false


func on_died() -> void:
	_drop_token()
	if level and kind in ROBOTS:
		Fx.debris(level, chest(), Color("8a8e98"))
		Fx.spark(level, chest(), Color("7af0ff"), 1.4)
		Sfx.play("boom", 0.1, -8.0)
		visible = false
	if level:
		level.on_enemy_died(self)


func _tick(dt: float) -> void:
	if state != S.LAUGH:
		laugh_label.visible = false
		damage_mult = 1.0
	attack_cd -= dt
	dodge_cd -= dt
	if has_token:
		token_t += dt
		if token_t > 3.0 and state in [S.IDLE, S.WALK]:
			_drop_token()
	match state:
		S.IDLE, S.WALK:
			_think(dt)
		S.JUMP:
			if leaping and not _hit_done and vel.y < 2.0:
				var n: int = level.hit_heroes(self, reach + 0.4, dmg * float(Game.diff().enemy_dmg), Vector3(facing * 6.0, 5.0, 0), true)
				if n > 0:
					_hit_done = true
			if on_ground() and state_t > 0.05:
				leaping = false
				squash = 0.25
				_drop_token()
				set_state(S.IDLE)
		S.WINDUP:
			vel = vel.move_toward(Vector3.ZERO, 20 * dt)
			if target and is_instance_valid(target):
				facing = 1 if target.global_position.x > global_position.x else -1
			if state_t >= windup_time:
				set_state(S.ATTACK)
				Sfx.play("punch2", 0.2, -3.0)
				vel = Vector3(facing * 2.5, 0, 0)
		S.ATTACK:
			vel.x = move_toward(vel.x, 0, 15 * dt)
			if state_t > 0.08 and state_t - dt <= 0.08:
				_do_attack()
			if state_t > 0.3:
				set_state(S.RECOVER)
		S.RECOVER:
			vel = Vector3.ZERO
			if state_t > 0.4:
				_drop_token()
				attack_cd = randf_range(0.8, 1.8) / float(Game.diff().aggr)
				set_state(S.IDLE)
		S.SPECIAL:
			_special(dt)
		S.LAUGH:
			laugh_label.visible = true
			laugh_label.position.y = 2.3 * size + sin(anim_t * 10.0) * 0.1
			laugh_t -= dt
			if laugh_t <= 0.0:
				set_state(S.IDLE)
		S.DEAD:
			if state_t > 0.9:
				queue_free()


func _do_attack() -> void:
	var dm := dmg * float(Game.diff().enemy_dmg)
	var launch := kind in ["big", "magma", "yeti"]
	Fx.swoosh(level, chest() + Vector3(facing * 0.5, -0.2, 0.2), facing, Color("ffd0a0"), 0.6 * size)
	level.hit_heroes(self, reach, dm, Vector3(facing * (8.0 if launch else 3.0), 6.0 if launch else 0.0, 0), launch)


# ------------------------------------------------------------------ МОЗГИ

func _think(dt: float) -> void:
	if entering > 0.0:
		entering -= dt
	target = level.nearest_hero(self)
	if target == null:
		vel = vel.move_toward(Vector3.ZERO, 10 * dt)
		if state != S.IDLE:
			set_state(S.IDLE)
		return
	var tp := target.global_position
	var d := tp - global_position
	var dist := Vector2(d.x, d.z).length()
	facing = 1 if d.x > 0 else -1

	# 1. Увернуться от замаха героя
	if dodge_cd <= 0.0 and dist < 2.4 and target.state in [S.ATTACK, S.CAR] and randf() < dodge_chance * dt * 8.0:
		dodge_cd = 1.4
		_drop_token()
		vel = Vector3(-sign(d.x) * 7.5, 7.0, randf_range(-3, 3))
		position.y = 0.01
		set_state(S.JUMP)
		return

	# 2. Отступление побитой обезьяны
	if retreat_t > 0.0:
		retreat_t -= dt
		var away := Vector3(-d.x, 0, -d.z).normalized()
		_walk_dir(away + Vector3(0, 0, sin(anim_t * 3.0) * 0.4), speed * 1.2)
		return

	# 3. Каждые пару секунд выбираем сторону, где меньше своих
	side_t -= dt
	if side_t <= 0.0:
		side_t = randf_range(1.6, 2.8)
		var l: int = level.count_side(target, -1.0, self)
		var r: int = level.count_side(target, 1.0, self)
		side = -1.0 if l < r else (1.0 if r < l else side)

	# 4. Особые атаки на дистанции
	if attack_cd <= 0.0 and move == "":
		match kind:
			"bomber":
				if dist > 3.0 and dist < 9.0 and level.take_token(self, true):
					has_token = true
					token_t = 0.0
					_start_special("throw")
					return
			"ninja":
				if dist > 3.0 and dist < 8.0 and randf() < 0.5 and level.take_token(self, true):
					has_token = true
					token_t = 0.0
					_start_special("boomerang")
					return
			"lava":
				if dist > 3.0 and dist < 10.0 and level.take_token(self, true):
					has_token = true
					token_t = 0.0
					_start_special("lavaball")
					return
			"frost":
				if dist > 3.0 and dist < 10.0 and level.take_token(self, true):
					has_token = true
					token_t = 0.0
					_start_special("iceball")
					return
			"gunbot":
				if dist > 2.5 and dist < 11.0 and level.take_token(self, true):
					has_token = true
					token_t = 0.0
					_start_special("shoot")
					return
			"snow":
				# подкат по льду: разгоняется и проезжает на животе под ноги герою
				if dist > 2.5 and dist < 6.5 and absf(d.z) < 1.2 and randf() < dt * 1.5 and level.take_token(self):
					has_token = true
					token_t = 0.0
					_start_special("slide")
					return
			"magma", "yeti":
				if dist < 3.2 and absf(d.z) < 2.0 and randf() < 0.45 and level.take_token(self):
					has_token = true
					token_t = 0.0
					_start_special("pound")
					return
			"jet":
				if dist < 9.0 and level.take_token(self):
					has_token = true
					token_t = 0.0
					_start_special("swoop")
					return
		if leap_chance > 0.0 and dist > 2.6 and dist < 4.8 and absf(d.z) < 1.5 and randf() < leap_chance * dt * 4.0 and level.take_token(self):
			has_token = true
			token_t = 0.0
			leaping = true
			_hit_done = false
			vel = Vector3(d.x * 1.6, 9.0, d.z * 1.6)
			position.y = 0.01
			Sfx.play("monkey", 0.2)
			set_state(S.JUMP)
			return

	# 5. Ближний бой
	var in_range := absf(d.x) < reach + 0.15 and absf(d.z) < 0.5
	if kind not in ["bomber", "jet", "lava", "frost", "gunbot"]:
		if in_range and attack_cd <= 0.0 and (has_token or level.take_token(self)):
			has_token = true
			token_t = 0.0
			set_state(S.WINDUP)
			return

	# 6. Куда идти: с жетоном — вплотную, без — кружим на дистанции и делаем обманки
	var want: Vector3
	if kind in ["bomber", "lava", "frost", "gunbot"]:
		var keep := 6.0
		want = tp + Vector3(side * keep, 0, sin(anim_t * 0.9 + phase) * 2.0)
		# метатели держат дистанцию, но не уходят за край экрана (иначе до них не дотянуться)
		var half: float = level.VIEW_HALF - 1.2
		want.x = clampf(want.x, level.cam_x - half, level.cam_x + half)
	elif kind == "jet":
		want = tp + Vector3(side * 3.5, 0, sin(anim_t * 1.2 + phase) * 2.0)
	elif has_token or attack_cd <= 0.0:
		want = tp + Vector3(side * reach * 0.85, 0, 0)
	else:
		feint_t -= dt
		var orbit := 2.8 + sin(anim_t * 0.7 + phase) * 0.6
		if feint_t <= 0.0 and randf() < dt * 0.5:
			feint_t = 0.6
		if feint_t > 0.3:
			orbit = 1.6
		want = tp + Vector3(side * orbit, 0, sin(anim_t * 0.8 + phase) * 1.6)
	var dir := want - global_position
	dir.y = 0
	# Не толпимся
	for o in level.enemies:
		if o == self or not is_instance_valid(o):
			continue
		var away: Vector3 = global_position - o.global_position
		away.y = 0
		var dd := away.length()
		if dd < 1.1 and dd > 0.001:
			dir += away.normalized() * (1.1 - dd) * 4.0
	var sp := speed * (1.4 if entering > 0.0 else 1.0)
	if dir.length() > 0.3:
		_walk_dir(dir.normalized(), sp * clampf(dir.length() / 1.5, 0.45, 1.0))
	else:
		vel = vel.move_toward(Vector3.ZERO, 15 * dt)
		if state != S.IDLE:
			set_state(S.IDLE)
	facing = 1 if d.x > 0 else -1


func _walk_dir(dir: Vector3, sp: float) -> void:
	vel.x = dir.x * sp
	vel.z = dir.z * sp * 0.85
	if state != S.WALK:
		set_state(S.WALK)


func _start_special(m: String) -> void:
	move = m
	_hit_done = false
	vel = Vector3.ZERO
	set_state(S.SPECIAL)


func _special(dt: float) -> void:
	var t := state_t
	match move:
		"throw":
			if t > 0.45 and not _hit_done:
				_hit_done = true
				if target and is_instance_valid(target):
					var tp := target.global_position + target.vel * 0.5
					var flight := 1.0
					var v := Vector3((tp.x - global_position.x) / flight, 13.0, (tp.z - global_position.z) / flight)
					var b: Item = level.spawn_item("bomb", global_position + Vector3(facing * 0.4, 1.6, 0))
					b.throw(self, v)
					b.fuse = 1.6
					Sfx.play("whoosh", 0.2, -4.0)
			if t > 0.8:
				_finish_special()
		"lavaball":
			# черпает лаву из котла и бросает огненный шар туда, где окажется герой
			if t > 0.5 and not _hit_done:
				_hit_done = true
				if target and is_instance_valid(target):
					var tp := target.global_position + target.vel * 0.6
					LavaHazard.spawn(level, "fireball", tp, {"from": global_position + Vector3(facing * 0.4, 1.8, 0),
						"flight": 1.0, "radius": 1.5, "dmg": dmg})
					Sfx.play("whoosh", 0.2, -4.0)
			if t > 0.9:
				_finish_special()
		"iceball":
			# лепит ледяной шар и бросает туда, где окажется герой; попадание замораживает
			if t > 0.5 and not _hit_done:
				_hit_done = true
				if target and is_instance_valid(target):
					var tp := target.global_position + target.vel * 0.6
					IceHazard.spawn(level, "iceball", tp, {"from": global_position + Vector3(facing * 0.4, 1.8, 0),
						"flight": 1.0, "radius": 1.3, "dmg": dmg})
					Sfx.play("whoosh", 0.2, -4.0)
			if t > 0.9:
				_finish_special()
		"shoot":
			# бандит-стрелок: прицелился (красная точка) — и три выстрела из бластера
			if t < 0.05:
				Fx.text(level, chest() + Vector3(0, 1.0, 0), "!", Color("ff4a4a"), 72, 0.4)
			for k in 3:
				var at := 0.55 + k * 0.18
				if t >= at and t - get_physics_process_delta_time() < at and target and is_instance_valid(target):
					var from := chest() + Vector3(facing * 0.5, 0.1, 0)
					var to: Vector3 = target.chest() + target.vel * 0.15
					Shot.fire(level, from, to - from, {"kind": "bolt", "team": 1, "dmg": dmg, "speed": 15.0, "col": Color("ff3a3a"), "owner": self, "life": 1.2})
					Sfx.play("blaster", 0.1, -8.0)
			if t > 1.2:
				_finish_special()
		"slide":
			if t < 0.35:
				vel = Vector3.ZERO
			elif t < 1.15:
				vel = Vector3(facing * 10.0, 0, 0)
				if int(t * 20) % 2 == 0:
					Fx.particles(level, global_position + Vector3(0, 0.2, 0), Color("e8f6ff"), 3, 3.0, 0.4, 0.1)
				if not _hit_done:
					for h in level.heroes_in_radius(global_position, 1.0):
						if h.on_ground():
							_hit_done = true
							h.take_hit(self, dmg * float(Game.diff().enemy_dmg), Vector3(facing * 5.0, 9.0, 0), true)
			else:
				_finish_special()
		"pound":
			# удар двумя кулаками в землю — огненное (у йети — ледяное) кольцо вокруг
			if t < 0.05:
				Fx.warn_circle(level, global_position, 2.5, 0.8)
			if t > 0.8 and not _hit_done and kind == "yeti":
				_hit_done = true
				Fx.ring(level, global_position + Vector3(0, 0.05, 0), Color("9ee8ff"), 2.8, 0.5)
				Fx.particles(level, global_position + Vector3(0, 0.3, 0), Color("e8f8ff"), 18, 7.0, 0.6, 0.12)
				IceHazard.spike_ring(level, global_position, 2.4, 6)
				Sfx.play("boom", 0.1, -3.0)
				level.shake(0.3)
				for h in level.heroes_in_radius(global_position, 2.5):
					if h.on_ground():
						h.take_hit(self, dmg * float(Game.diff().enemy_dmg), Vector3(sign(h.global_position.x - global_position.x + 0.01) * 8.0, 7.0, 0), true)
			if t > 0.8 and not _hit_done:
				_hit_done = true
				Fx.ring(level, global_position + Vector3(0, 0.05, 0), Color("ff7a1a"), 2.8, 0.5)
				Fx.burst(level, global_position + Vector3(0, 0.3, 0), Color("ffb020"), 2.0, 0.35)
				Fx.particles(level, global_position + Vector3(0, 0.3, 0), Color("ff8a20"), 18, 7.0, 0.6, 0.12)
				Sfx.play("boom", 0.1, -3.0)
				level.shake(0.3)
				for h in level.heroes_in_radius(global_position, 2.5):
					if h.on_ground():
						h.take_hit(self, dmg * float(Game.diff().enemy_dmg), Vector3(sign(h.global_position.x - global_position.x + 0.01) * 8.0, 7.0, 0), true)
			if t > 1.3:
				_finish_special()
		"boomerang":
			if t > 0.3 and not _hit_done:
				_hit_done = true
				if target and is_instance_valid(target):
					var b: Item = level.spawn_item("boomerang", global_position + Vector3(facing * 0.5, 1.2, 0))
					var dv := (target.global_position - global_position)
					dv.y = 0
					b.owner_f = self
					b.team = 1
					b.vel = dv.normalized() * 10.0
					b.state = "flying"
					Sfx.play("whoosh", 0.1)
			if t > 0.6:
				_finish_special()
		"swoop":
			# Ракетная мартышка пикирует на героя
			if not target or not is_instance_valid(target):
				_finish_special()
				return
			if t < 0.5:
				vel = Vector3(0, 2.0, 0)
				facing = 1 if target.global_position.x > global_position.x else -1
			elif t < 1.3:
				var to := target.chest() + Vector3(0, -0.6, 0) - global_position
				vel = to.normalized() * 11.0
				if not _hit_done and to.length() < 1.2:
					_hit_done = true
					target.take_hit(self, dmg * float(Game.diff().enemy_dmg), Vector3(facing * 6.0, 4.0, 0), false, 0.4)
			else:
				_finish_special()


func _finish_special() -> void:
	move = ""
	_drop_token()
	attack_cd = randf_range(1.4, 2.6) / float(Game.diff().aggr)
	set_state(S.IDLE)


func pose_name() -> String:
	match state:
		S.ATTACK:
			return "punch"
		S.RECOVER:
			return "idle"
		S.SPECIAL:
			match move:
				"throw", "boomerang", "lavaball", "iceball", "shoot":
					return "windup" if state_t < (0.3 if move == "boomerang" else 0.45) else "throw"
				"pound":
					return "windup" if state_t < 0.8 else "slam"
				"slide":
					return "crouch" if state_t < 0.35 else "air"
				"swoop":
					return "jump"
		S.JUMP:
			return "jump" if leaping else "fall"
		S.WALK:
			return "run" if vel.length() > speed * 0.9 else "walk"
	if flying and state in [S.IDLE, S.WALK]:
		return "fall"
	return super.pose_name()


func pose_progress() -> float:
	if state == S.ATTACK:
		return clampf(state_t / 0.3, 0, 1)
	if state == S.SPECIAL:
		return clampf((state_t - 0.3) / 0.4, 0, 1)
	return super.pose_progress()


func _visuals(dt: float) -> void:
	super._visuals(dt)
	# языки пламени на огненных обезьянах дрожат
	if parts.has("flames"):
		for i in parts.flames.size():
			var f: Node3D = parts.flames[i]
			var k := 1.0 + 0.25 * sin(anim_t * 14.0 + i * 1.9) + randf() * 0.15
			f.scale = Vector3(1.0, k, 1.0)
	if kind in ["ember", "lava", "magma"] and level and state not in [S.DEAD] and randf() < dt * 6.0:
		Fx.particles(level, global_position + Vector3(randf_range(-0.3, 0.3), 1.0 * size, 0), Color("ff8a20"), 1, 1.5, 0.6, 0.05, 3.0)
	# от ледяных злодеев идёт морозный пар
	if kind in ["frost", "yeti", "iceboss"] and level and state not in [S.DEAD] and randf() < dt * 4.0:
		Fx.particles(level, global_position + Vector3(randf_range(-0.3, 0.3), 1.1 * size, 0), Color(0.8, 0.95, 1.0, 0.7), 1, 0.8, 0.9, 0.08 * size, 0.5)
	if flying and state not in [S.AIR, S.DOWN, S.DEAD] and level and int(anim_t * 20) % 3 == 0:
		Fx.particles(level, global_position + Vector3(0, 0.6, 0), Color("ffa030"), 2, 2.0, 0.3, 0.07, -6.0)
