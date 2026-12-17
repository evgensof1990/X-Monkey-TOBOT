class_name Hero
extends Fighter
## Герой-тобот: ходьба, бег, прыжок, серия ударов, превращение в машину, суперудар,
## подбор и бросок бомб, соединение в большого тобота, полёт на ховербайке.

const COMBO_DUR := [0.28, 0.28, 0.42]
const COMBO_HIT := [0.1, 0.1, 0.16]
const COMBO_DMG := [8.0, 8.0, 14.0]
const COMBO_POSE := ["punch", "punch2", "kick"]
const JUMP_SPEED := 11.5
const CAR_SPEED := 11.0
const CAR_TIME := 4.0
const SUPER_COST := 100.0

var hero_id := "T"
var data := {}
var device := -1
var player_index := 0
var bot := false
var lives := 3
var score := 0
var super_meter := 0.0
var out := false
var merged := false      # сейчас внутри большого тобота
var riding := false      # летит на ховербайке
var carrying: Node = null
var pilot: ShipPilot = null   # уровень 4: тобот летит на корабле

var combo := 0
var combo_queued := false
var hit_done := false
var air_attacked := false
var car_cd := 0.0
var car_rammed := {}
var robot: Node3D
var car_root: Node3D
var car_wheels: Array = []
var car_rotors: Array = []
var car_muzzles: Array = []   # откуда стреляет машина (башенка, ракетные блоки, пулемёты)
var _car_gun_cd := 0.0
var _car_gun_i := 0
var hand_gun: Node3D = null   # пушка в руке робота (видна, когда подобрано оружие)
var _hand_rig: MechRig = null
var _hand_idx := -1
var _hand_gun_id := ""
var back_rotor: Node3D      # винт на спине у вертолёта-робота
var bike: Node3D
var bike_flames: Array = []
var staff: Node3D
var beam: MeshInstance3D
var super_target: Fighter = null
var super_start := Vector3.ZERO
var super_dir := Vector3.ZERO
var super_hits := {}
var respawn_t := -1.0
var car_yaw := PI / 2
var car_drift := 0.0
var _skid_t := 0.0
var _squeal_t := 0.0
var _skid_last: Array = []
var pick_id := ""
var _pick_cd := 0.0
const PICK_TIME := 4.0
var _engine_t := 0.0
var _bot_t := 0.0
var _fx_t := 0.0
# Раунды 6 и 7: оружие, бонусы и направление прицела (куда смотрит или идёт тобот)
var weapons: WeaponKit = null
var aim := Vector3(1, 0, 0)
var shield_t := 0.0
var speed_t := 0.0
var magnet_t := 0.0
var _shield_fx: MeshInstance3D
# Тобот Твинс: брат-напарник (его ведёт компьютер) и брат, за которым он идёт
var twin: Hero = null
var twin_leader: Hero = null
var twin_away := 0.0      # напарник «на ремонте» после поражения, секунд


func setup(id: String, dev: int, index: int) -> void:
	hero_id = id
	device = dev
	player_index = index
	data = Heroes.data(id)
	max_hp = data.hp
	hp = max_hp
	size = data.size
	lives = int(Game.diff().lives)


func _ready() -> void:
	super._ready()
	team = 0
	_build_body()


func _build_body() -> void:
	model = Node3D.new()
	add_child(model)
	robot = Node3D.new()
	model.add_child(robot)
	parts = Models.build_robot(robot, data)
	robot.scale = Vector3.ONE * size
	car_root = Node3D.new()
	model.add_child(car_root)
	var c := Models.build_car(car_root, data)
	car_wheels = c.wheels
	car_rotors = c.rotors
	car_muzzles = c.get("muzzles", [])
	_build_hand_gun()
	back_rotor = (parts.chest as Node3D).get_node_or_null("rotor")
	car_root.visible = false
	bike = Node3D.new()
	add_child(bike)
	var b := Models.build_hoverbike(bike, data.primary)
	bike_flames = b.flames
	bike.visible = false
	if hero_id == "T":
		staff = Models.build_staff(parts.hand_r)
		staff.rotation = Vector3(PI / 2, 0, 0)
		staff.visible = false
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.55
	tm.outer_radius = 0.65
	ring.mesh = tm
	ring.material_override = Models.glow([Color("ff4a5a"), Color("4aa8ff"), Color("5aff7a")][mini(player_index, 2)], 2.0)
	ring.scale = Vector3(1, 0.2, 1)
	ring.position.y = 0.03
	ring.name = "ring"
	add_child(ring)
	collect_meshes()


func power() -> float:
	return float(data.power)


func is_active() -> bool:
	return not out and not merged and respawn_t < 0.0 and not is_dead()


func add_super(v: float) -> void:
	var was_ready := super_meter >= SUPER_COST
	super_meter = minf(SUPER_COST, super_meter + v)
	if not was_ready and super_meter >= SUPER_COST and level and not merged:
		Fx.text(level, global_position + Vector3(0, 2.8, 0), "СУПЕР!", Color("7dffea"), 72)


func _mv() -> Vector2:
	return Pads.get_move(device)


func _just(a: String) -> bool:
	return Pads.just(device, a)


# ------------------------------------------------------------------ ГЛАВНЫЙ ЦИКЛ

func _tick(dt: float) -> void:
	if out or merged:
		return
	_hand_gun_tick()
	_bonus_tick(dt)
	if twin_leader and twin_away > 0.0:
		twin_away -= dt
		if twin_away <= 0.0:
			_twin_return()
		return
	if bot:
		if twin_leader and not pilot:
			_twin_think(dt)
		else:
			_bot_think(dt)
	if twin_leader == null and twin and _just("swap"):
		level.swap_twins(self)
		return
	car_cd = maxf(0.0, car_cd - dt)
	if state != S.SUPER and state != S.DEAD:
		add_super(float(Game.diff().super_regen) * dt)
	if respawn_t >= 0.0:
		respawn_t -= dt
		_pick_tick(dt)
		if respawn_t < 0.0:
			_respawn()
		return
	if pilot:
		pilot.tick(dt)
		return
	if _just("combine") and level and level.has_method("try_combine"):
		level.try_combine(self)
	if riding:
		_ride_tick(dt)
		return
	match state:
		S.IDLE, S.WALK:
			_ground_move(dt, float(data.speed) * (0.75 if carrying else 1.0))
			if carrying:
				if _just("attack"):
					_throw_carried()
			elif _just("jump"):
				vel.y = JUMP_SPEED
				position.y = 0.01
				air_attacked = false
				squash = -0.2
				set_state(S.JUMP)
				Sfx.play("jump")
				Fx.dust(level, global_position, 5, 0.18)
			elif _just("attack"):
				if not _try_pickup():
					_start_attack(0)
			elif _just("dash") and car_cd <= 0.0:
				_to_car()
			elif _just(_super_btn()):
				_try_super()
		S.JUMP:
			var mv := _mv()
			vel.x = move_toward(vel.x, mv.x * float(data.speed), 30 * dt)
			vel.z = move_toward(vel.z, mv.y * float(data.speed) * 0.7, 30 * dt)
			if absf(mv.x) > 0.2 and not air_attacked:
				facing = 1 if mv.x > 0 else -1
			if _just("attack") and not air_attacked and not carrying:
				air_attacked = true
				hit_done = false
				Sfx.play("kick")
				Fx.swoosh(level, chest() + Vector3(facing * 0.6, -0.4, 0.2), facing, data.secondary, 0.9)
			if air_attacked and not hit_done:
				if _hit_front(1.6, 12.0, Vector3(facing * 9.0, 6.0, 0), true, 1.0) > 0:
					hit_done = true
			if _just(_super_btn()) and not carrying:
				_try_super()
			if on_ground() and state_t > 0.05:
				Sfx.play("land", 0.1, -8.0)
				squash = 0.25
				Fx.dust(level, global_position, 6, 0.2)
				set_state(S.IDLE)
		S.ATTACK:
			_attack_tick(dt)
		S.CAR:
			_car_tick(dt)
		S.SUPER:
			_super_tick(dt)
	var armed: bool = weapons != null and weapons.has_any()
	if weapons and state in [S.IDLE, S.WALK, S.JUMP, S.ATTACK, S.CAR] and not carrying and (armed or state != S.CAR):
		weapons.tick(dt)
	if state == S.CAR and not armed:
		_car_gun_tick(dt)
	if carrying and is_instance_valid(carrying):
		carrying.global_position = global_position + Vector3(0, 2.4 * size, 0)
	elif carrying:
		carrying = null


## Оружие машины во всех раундах: держи ВЫСТРЕЛ (RT / U). Танк — снаряды со взрывом,
## вертолёт — ракеты, самолёт — пулемёты, остальные — башенка на крыше.
const CAR_GUNS := {
	"tank": {"cd": 0.75, "kind": "rocket", "dmg": 30.0, "speed": 20.0, "blast": 2.2, "col": Color("ffb040"), "snd": "rocket", "life": 1.2},
	"heli": {"cd": 0.3, "kind": "rocket", "dmg": 16.0, "speed": 17.0, "blast": 1.5, "col": Color("ff8a2a"), "snd": "rocket", "life": 1.3, "homing": 3.0},
	"griffon": {"cd": 0.3, "kind": "rocket", "dmg": 16.0, "speed": 17.0, "blast": 1.5, "col": Color("ff8a2a"), "snd": "rocket", "life": 1.3, "homing": 3.0},
	"plane": {"cd": 0.1, "kind": "bolt", "dmg": 5.5, "speed": 36.0, "col": Color("ffe86a"), "snd": "blaster", "life": 0.6},
	"firetruck": {"cd": 0.07, "kind": "water", "dmg": 2.5, "speed": 15.0, "col": Color(0.6, 0.85, 1.0, 0.85), "snd": "", "life": 0.6, "radius": 0.6},
	"_": {"cd": 0.2, "kind": "bolt", "dmg": 8.0, "speed": 30.0, "col": Color("ffd23a"), "snd": "blaster", "life": 0.7},
}


func _car_gun_tick(dt: float) -> void:
	_car_gun_cd -= dt
	if _car_gun_cd > 0.0 or not Pads.held(device, "fire"):
		return
	if level.get("underwater"):
		return
	var g: Dictionary = CAR_GUNS.get(String(data.car), CAR_GUNS["_"])
	_car_gun_cd = float(g.cd)
	var heading := Vector3(sin(car_yaw), 0, cos(car_yaw))
	var dir := _car_aim(heading)
	var from := global_position + Vector3(0, 0.9, 0) + heading * 1.4
	if not car_muzzles.is_empty():
		_car_gun_i = (_car_gun_i + 1) % car_muzzles.size()
		var m := car_muzzles[_car_gun_i] as Node3D
		if is_instance_valid(m) and m.is_inside_tree():
			from = m.global_position
	var opts := {"kind": g.kind, "dmg": float(g.dmg) * power(), "speed": g.speed, "col": g.col, "owner": self, "life": g.life}
	for k in ["blast", "homing", "radius"]:
		if g.has(k):
			opts[k] = g[k]
	Shot.fire(level, from, dir, opts)
	if String(g.snd) != "":
		Sfx.play(String(g.snd), 0.08, -5.0)
	if String(g.kind) != "water":
		Fx.spark(level, from, g.col, 0.5)
	if String(data.car) == "tank":
		level.shake(0.12)
	if String(data.car) == "firetruck" and level.has_method("douse"):
		level.douse(global_position, heading, 9.0, float(g.cd))


## Прицел машины: вперёд по ходу, с доводкой на ближайшего врага в конусе.
func _car_aim(heading: Vector3) -> Vector3:
	var best: Fighter = null
	var bs := 999.0
	var from := global_position + Vector3(0, 0.9, 0)
	for e in level.enemies:
		if not is_instance_valid(e) or e.is_dead():
			continue
		var d: Vector3 = e.chest() - from
		var dist := d.length()
		if dist > 18.0 or dist < 0.5:
			continue
		var flat := Vector3(d.x, 0, d.z).normalized()
		var c := flat.dot(heading)
		if c < 0.75:
			continue
		var sc := dist * (2.0 - c)
		if sc < bs:
			bs = sc
			best = e
	if best:
		return (best.chest() - from).normalized()
	return heading


## Пушка в руке робота: появляется, когда подобрано оружие, цвет полоски — цвет оружия.
func _build_hand_gun() -> void:
	var mech = parts.get("mech")
	if not (mech is MechRig) or (mech as MechRig).sk == null:
		return
	var rig := mech as MechRig
	var idx := rig.sk.find_bone("RightHand")
	if idx < 0:
		return
	_hand_rig = rig
	_hand_idx = idx
	hand_gun = Node3D.new()
	hand_gun.top_level = true
	add_child(hand_gun)
	var dark := Models.mat(Color("2a2e36"), 0.75, 0.35)
	var steel := Models.mat(Color("aab2bc"), 0.9, 0.25)
	Models.box(hand_gun, Vector3(0.14, 0.18, 0.5), Vector3(0, 0, 0.05), dark, Vector3.ZERO, 0.03)
	Models.box(hand_gun, Vector3(0.1, 0.22, 0.1), Vector3(0, -0.15, -0.08), dark, Vector3(-0.3, 0, 0), 0.02)
	Models.cyl(hand_gun, 0.05, 0.4, Vector3(0, 0.03, 0.45), steel, Vector3(PI / 2, 0, 0))
	Models.cyl(hand_gun, 0.075, 0.08, Vector3(0, 0.03, 0.66), dark, Vector3(PI / 2, 0, 0))
	var stripe := Models.box(hand_gun, Vector3(0.152, 0.05, 0.36), Vector3(0, 0.05, 0.05), Models.glow(Color.WHITE, 2.0))
	stripe.name = "stripe"
	var core := Models.sph(hand_gun, 0.07, Vector3(0, 0.12, -0.05), Models.glow(Color.WHITE, 3.0))
	core.name = "core"
	hand_gun.scale = Vector3.ONE * size
	hand_gun.visible = false


func _hand_gun_tick() -> void:
	if hand_gun == null:
		return
	var show: bool = weapons != null and weapons.has_any() and weapons.cur != "hose" and state != S.CAR and robot.visible and not carrying and state != S.SUPER
	hand_gun.visible = show
	if not show or not is_instance_valid(_hand_rig):
		return
	if weapons.cur != _hand_gun_id:
		_hand_gun_id = weapons.cur
		var col: Color = WeaponKit.DEFS[_hand_gun_id].col
		for n in ["stripe", "core"]:
			var mi := hand_gun.get_node(n) as MeshInstance3D
			mi.material_override = Models.glow(col, 2.5)
	var dir: Vector3 = aim if aim.length() > 0.1 else Vector3(facing, 0, 0)
	dir = Vector3(dir.x, 0, dir.z).normalized() if not level.get("underwater") else dir.normalized()
	if dir.length() < 0.1:
		dir = Vector3(facing, 0, 0)
	var at: Vector3 = (_hand_rig.sk.global_transform * _hand_rig.sk.get_bone_global_pose(_hand_idx)).origin
	hand_gun.global_transform = Transform3D(Basis.looking_at(-dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.FORWARD), at)
	hand_gun.scale = Vector3.ONE * size


## Точка вылета снаряда из пушки в руке.
func gun_muzzle() -> Vector3:
	if hand_gun and hand_gun.visible:
		return hand_gun.global_transform * Vector3(0, 0.03, 0.72)
	return Vector3.INF


## В раундах с оружием суперудар только на Y (RB и RT заняты оружием).
func _super_btn() -> String:
	return "super_y" if weapons else "super"


## Бонусы: щит, ускорение, магнит — тикают даже во время ремонта.
func _bonus_tick(dt: float) -> void:
	speed_t = maxf(0.0, speed_t - dt)
	magnet_t = maxf(0.0, magnet_t - dt)
	if shield_t > 0.0:
		shield_t -= dt
		if _shield_fx == null:
			_shield_fx = MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 1.0
			sm.height = 2.0
			_shield_fx.mesh = sm
			_shield_fx.material_override = Models.glow(Color(0.4, 0.85, 1.0, 0.22), 1.6)
			_shield_fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(_shield_fx)
		_shield_fx.visible = shield_t > 2.0 or int(shield_t * 8.0) % 2 == 0
		_shield_fx.position = Vector3(0, 1.0 * size, 0)
		_shield_fx.scale = Vector3.ONE * (1.05 + sin(anim_t * 6.0) * 0.04) * size
	elif _shield_fx:
		_shield_fx.queue_free()
		_shield_fx = null
	if speed_t > 0.0 and state in [S.WALK, S.CAR] and int(anim_t * 20.0) % 3 == 0:
		Fx.afterimage(level, global_position, data.primary, 1.6 * size)


func _ground_move(dt: float, speed: float) -> void:
	var mv := _mv()
	var slip := 0.0
	if level and on_ground():
		slip = level.slip_at(global_position)
	if slip > 0.0:
		# гладкий лёд: робот разгоняется и тормозит медленно, скользит
		var acc := speed * (1.0 - slip) * 14.0 * dt
		vel.x = move_toward(vel.x, mv.x * speed * 1.1, acc)
		vel.z = move_toward(vel.z, mv.y * speed * 0.8, acc)
		if vel.length() > 2.5 and int(anim_t * 10.0) % 3 == 0 and int((anim_t - dt) * 10.0) % 3 != 0:
			Fx.dust(level, global_position, 2, 0.1)
	else:
		var zk := 1.0 if level and level.get("free_z") else 0.75
		var boost := 1.5 if speed_t > 0.0 else 1.0
		vel.x = mv.x * speed * boost
		vel.z = mv.y * speed * zk * boost
	if mv.length() > 0.3:
		aim = Vector3(mv.x, 0, mv.y).normalized() if level and level.get("free_z") else Vector3(signf(mv.x) if absf(mv.x) > 0.15 else facing, 0, 0)
	if absf(mv.x) > 0.15:
		facing = 1 if mv.x > 0 else -1
	var want: int = S.WALK if mv.length() > 0.15 else S.IDLE
	if state != want:
		set_state(want)


# ------------------------------------------------------------------ УДАРЫ

func _start_attack(step: int) -> void:
	combo = step
	combo_queued = false
	hit_done = false
	vel = Vector3(facing * 2.0, 0, 0)
	set_state(S.ATTACK)
	Sfx.play("whoosh", 0.2, -10.0)


func _attack_tick(dt: float) -> void:
	vel.x = move_toward(vel.x, 0, 14 * dt)
	vel.z = 0
	if _just("attack"):
		combo_queued = true
	if not hit_done and state_t >= COMBO_HIT[combo]:
		hit_done = true
		var last := combo == 2
		Fx.swoosh(level, chest() + Vector3(facing * 0.7, -0.1 if not last else -0.6, 0.3), facing, data.secondary.lerp(Color.WHITE, 0.4), 0.8 if not last else 1.1)
		var knock := Vector3(facing * (10.0 if last else 2.5), 7.0 if last else 0.0, 0)
		var n := _hit_front(1.6 if last else 1.4, COMBO_DMG[combo], knock, last, 0.38)
		Sfx.play(("punch" if combo == 0 else "punch2") if not last else "kick", 0.12, 0.0 if n > 0 else -10.0)
	if state_t >= COMBO_DUR[combo]:
		if combo_queued and combo < 2:
			_start_attack(combo + 1)
		else:
			set_state(S.IDLE)


## Бьёт всех врагов перед собой. Возвращает число попаданий.
func _hit_front(reach: float, dmg: float, knock: Vector3, launch: bool, stun: float = 0.3) -> int:
	if not level:
		return 0
	var n := 0
	for e in level.enemies.duplicate():
		if not is_instance_valid(e):
			continue
		var d: Vector3 = e.global_position - global_position
		var r: float = reach + 0.35 * (e.size - 1.0)
		var zr := 1.1 if level.get("free_z") else 0.8
		if d.x * facing > -0.3 and d.x * facing < r and absf(d.z) < zr * maxf(1.0, e.size * 0.7) and absf(d.y - 0.0) < 1.9 * e.size + 0.4:
			if e.take_hit(self, dmg * power(), knock, launch, stun):
				n += 1
				_on_landed_hit(e, dmg)
	# Отбиваем бомбы ударом
	if level.has_method("deflect_items"):
		n += level.deflect_items(self, reach)
	if n > 0:
		level.hitstop(0.05 if not launch else 0.09)
	return n


func _on_landed_hit(e: Fighter, dmg: float) -> void:
	var p := e.chest() + Vector3(-facing * 0.3, 0, 0.3)
	Fx.spark(level, p, Color("fff27a"), 0.8 + dmg * 0.03)
	Fx.hit_flash(level, p, data.primary.lerp(Color("fff27a"), 0.4), 0.7 + dmg * 0.04)
	Fx.particles(level, p, data.secondary.lerp(Color("fff27a"), 0.5), 8, 5.0, 0.35, 0.08)
	if dmg >= 12.0:
		# сильный удар: ударная волна и короткая встряска
		Fx.ring(level, p, data.primary.lerp(Color.WHITE, 0.4), 1.4, 0.25)
		level.shake(0.08)
	Sfx.play("hit", 0.15)
	add_super(5.0)
	score += 10


# ------------------------------------------------------------------ БОМБЫ

func _try_pickup() -> bool:
	if not level or not level.has_method("item_near"):
		return false
	var it: Node = level.item_near(global_position, 1.3)
	if it == null:
		return false
	carrying = it
	it.pick(self)
	Sfx.play("select", 0.0)
	return true


func _throw_carried() -> void:
	if carrying and is_instance_valid(carrying):
		carrying.throw(self, _throw_velocity(carrying.global_position))
		Sfx.play("whoosh", 0.1)
	carrying = null
	_start_attack(0)
	hit_done = true


## Бомба летит по дуге точно в ближайшего врага (впереди — в приоритете).
## Если врагов рядом нет — короткий бросок на несколько шагов вперёд.
func _throw_velocity(from: Vector3) -> Vector3:
	const G := 26.0   # такая же сила тяжести, как у предметов
	var best: Fighter = null
	var best_score := INF
	for e in level.enemies:
		if not is_instance_valid(e) or e.is_dead():
			continue
		var d: Vector3 = e.global_position - global_position
		var dist := Vector2(d.x, d.z).length()
		if dist > 14.0 or dist < 0.6:
			continue
		var score := dist + (0.0 if d.x * facing >= 0.0 else 4.0)
		if score < best_score:
			best_score = score
			best = e
	if best == null:
		return Vector3(facing * 5.5, 7.0, _mv().y * 2.0)
	var dist2 := Vector2(best.global_position.x - from.x, best.global_position.z - from.z).length()
	var t := clampf(dist2 / 10.0, 0.4, 0.95)
	var tp: Vector3 = best.global_position + Vector3(best.vel.x, 0, best.vel.z) * t * 0.5
	tp.y = 0.5
	if absf(tp.x - global_position.x) > 0.1:
		facing = 1 if tp.x > global_position.x else -1
	return Vector3((tp.x - from.x) / t, (tp.y - from.y + 0.5 * G * t * t) / t, (tp.z - from.z) / t)


# ------------------------------------------------------------------ МАШИНА

func _to_car() -> void:
	set_state(S.CAR)
	car_rammed.clear()
	var mv := _mv()
	car_yaw = atan2(mv.x, mv.y * 0.75) if mv.length() > 0.3 else PI / 2 * facing
	car_drift = 0.0
	_skid_last.clear()
	Sfx.play("transform")
	Fx.burst(level, global_position + Vector3(0, 1, 0), data.secondary, 1.4, 0.3)
	Fx.particles(level, global_position + Vector3(0, 1, 0), data.primary, 14, 6.0, 0.4, 0.1)
	robot.visible = false
	car_root.visible = true
	car_root.scale = Vector3.ONE * 0.3
	var tw := create_tween()
	tw.tween_property(car_root, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _to_robot() -> void:
	set_state(S.IDLE)
	car_cd = 0.6
	Sfx.play("transform", 0.05, -3.0)
	Fx.burst(level, global_position + Vector3(0, 1, 0), data.primary, 1.4, 0.3)
	car_root.visible = false
	robot.visible = true
	robot.scale = Vector3.ONE * size * 0.4
	var tw := create_tween()
	tw.tween_property(robot, "scale", Vector3.ONE * size, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _car_tick(dt: float) -> void:
	var mv := _mv()
	var dir := Vector3(mv.x, 0, mv.y * 0.75)
	if dir.length() < 0.2:
		dir = Vector3(sin(car_yaw), 0, cos(car_yaw) * 0.75)
	# Машина поворачивает с ограниченной скоростью, а шины держат не сразу —
	# при резком повороте зад уходит в занос.
	var target := atan2(dir.x, dir.z)
	car_yaw = rotate_toward(car_yaw, target, 6.5 * dt)
	var heading := Vector3(sin(car_yaw), 0, cos(car_yaw))
	var top: float = CAR_SPEED * (1.35 if speed_t > 0.0 else 1.0) * float(level.get("car_speed_k") if level.get("car_speed_k") != null else 1.0)
	var speed := move_toward(Vector2(vel.x, vel.z).length(), top, 22.0 * dt)
	var flat := Vector3(vel.x, 0, vel.z)
	var grip := 3.2 if state_t > 0.15 else 20.0
	flat = flat.lerp(heading * speed, 1.0 - exp(-grip * dt))
	if flat.length() > 0.1:
		flat = flat.normalized() * speed
	vel.x = flat.x
	vel.z = flat.z
	if absf(vel.x) > 0.5:
		facing = 1 if vel.x > 0 else -1
	var slip := 0.0
	if flat.length() > 4.0:
		slip = absf(heading.signed_angle_to(flat.normalized(), Vector3.UP))
	car_drift = move_toward(car_drift, signf(heading.signed_angle_to(flat.normalized() if flat.length() > 0.1 else heading, Vector3.UP)) * minf(slip, 0.6), dt * 4.0)
	_skid_t -= dt
	if slip > 0.2 and not String(data.car) in ["plane", "heli", "griffon"]:
		if _skid_t <= 0.0:
			_skid_t = 0.035
			_skid_mark(heading)
	else:
		_skid_last.clear()
	if not level.get("free_z"):
		position.z = clampf(position.z, -Stage.PLAY_Z + 0.4, Stage.PLAY_Z - 0.7)
	aim = heading
	_squeal_t -= dt
	if slip > 0.3 and _squeal_t <= 0.0:
		_squeal_t = 0.38
		Sfx.play("skid", 0.08, -8.0)
	for w in car_wheels:
		(w.get_node("spin") as Node3D).rotate_x(vel.length() * dt * 3.0)
	for i in car_rotors.size():
		var r: Node3D = car_rotors[i]
		if i == 0:
			r.rotate_y(dt * 30.0)
		else:
			r.rotate_x(dt * 40.0)
	_engine_t -= dt
	if _engine_t <= 0.0:
		_engine_t = 0.35
		Sfx.play("engine", 0.05, -10.0)
		Fx.dust(level, global_position - Vector3(facing * 1.0, 0, 0), 4, 0.2)
	for e in level.enemies.duplicate():
		if not is_instance_valid(e) or car_rammed.has(e):
			continue
		var d: Vector3 = e.global_position - global_position
		if absf(d.x) < 1.3 * e.size and absf(d.z) < 0.9 and absf(d.y) < 1.5:
			car_rammed[e] = true
			if e.take_hit(self, 10.0 * power(), Vector3(sign(vel.x + 0.001) * 11.0, 7.0, 0), true):
				_on_landed_hit(e, 12.0)
				Sfx.play("boom", 0.1, -4.0)
				level.shake(0.15)
	if _just("dash") or _just("attack") or (state_t > CAR_TIME and not level.get("free_z")):
		_to_robot()


static var _skid_mesh: QuadMesh
static var _skid_mat: StandardMaterial3D


## Чёрные следы шин и дымок под задними колёсами во время заноса.
func _skid_mark(heading: Vector3) -> void:
	if _skid_mesh == null:
		_skid_mesh = QuadMesh.new()
		_skid_mesh.size = Vector2(0.16, 1.0)
		_skid_mesh.orientation = PlaneMesh.FACE_Y
		_skid_mat = StandardMaterial3D.new()
		_skid_mat.albedo_color = Color(0.05, 0.05, 0.06, 0.55)
		_skid_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_skid_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var side := Vector3(heading.z, 0, -heading.x)
	var back := global_position - heading * 0.75
	var now: Array = [back + side * 0.42, back - side * 0.42]
	var prev: Array = _skid_last if _skid_last.size() == 2 else now
	_skid_last = now
	for k in 2:
		var a: Vector3 = prev[k]
		var b: Vector3 = now[k]
		var seg := b - a
		seg.y = 0.0
		var ln := seg.length()
		if ln > 1.2:
			continue
		var m := MeshInstance3D.new()
		m.mesh = _skid_mesh
		m.material_override = _skid_mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		level.add_child(m)
		m.global_position = (a + b) * 0.5 + Vector3(0, 0.025, 0)
		m.global_position.y = 0.025
		m.rotation.y = atan2(seg.x, seg.z) if ln > 0.01 else car_yaw
		m.scale = Vector3(1, 1, maxf(0.2, ln + 0.06))
		var tw := m.create_tween()
		tw.tween_interval(1.2)
		tw.tween_property(m, "scale", Vector3(0.01, 1, m.scale.z), 0.8)
		tw.tween_callback(m.queue_free)
	if randf() < 0.5:
		Fx.dust(level, back + Vector3(0, 0.15, 0), 3, 0.22)


## Сесть в космический корабль (уровень 4): робот прячется, видна тарелка.
func board_ship() -> void:
	if pilot:
		return
	pilot = ShipPilot.new()
	add_child(pilot)
	pilot.setup(self, level)
	model.visible = false
	shadow.visible = false
	var ring := get_node_or_null("ring")
	if ring:
		ring.visible = false
	flying = true


func _integrate(dt: float) -> void:
	if pilot:
		pilot.integrate(dt)
		return
	super._integrate(dt)


func _visuals(dt: float) -> void:
	if pilot:
		pilot.visuals(dt)
		return
	super._visuals(dt)
	if state == S.CAR and model:
		model.rotation.y = car_yaw
		var pitch := sin(anim_t * 30.0) * 0.012
		var roll := car_drift * 0.12
		car_root.rotation.x = pitch
		car_root.rotation.z = roll
		# поднимаем машину на столько, на сколько её наклон опускает край —
		# так колёса не уходят в пол
		car_root.position.y = absf(sin(roll)) * 0.6 + absf(sin(pitch)) * 1.1 + 0.02
	if riding:
		bike.rotation.y = PI / 2
		bike.rotation.z = -vel.z * 0.04
		bike.rotation.x = 0
		bike.position.y = 0.55 + sin(anim_t * 4.0) * 0.06
		model.position.y = bike.position.y + 0.15
		for f in bike_flames:
			(f as Node3D).scale = Vector3(1, 1, 2.0 + randf() * 1.2)


func pose_name() -> String:
	if riding and state in [S.IDLE, S.WALK, S.JUMP]:
		return "ride"
	match state:
		S.ATTACK:
			return COMBO_POSE[combo] if not carrying else "throw"
		S.WALK:
			if carrying:
				return "carry_walk"
			return "run" if float(data.speed) > 5.8 else "walk"
		S.IDLE:
			if carrying:
				return "carry"
		S.JUMP:
			if air_attacked and state_t < 0.6:
				return "airkick"
			return "jump" if vel.y > 0.0 else "fall"
		S.SUPER:
			match hero_id:
				"T":
					return "staff"
				"D":
					return "tickle" if state_t > 0.35 else "run"
				"X":
					return "jump" if state_t < 0.35 else "spin"
				"Z":
					return "tornado" if state_t > 0.3 else "crouch"
				"Pi":
					return "blow"
				"W":
					return "cheer" if state_t > 0.2 else "crouch"
				"A":
					return "crouch" if state_t < 0.3 else ("run" if state_t < 0.85 else "punch2")
				"H":
					return "jump" if state_t < 1.5 else "fall"
				"P", "L", "E", "S":
					return "idle"
				"B":
					return "crouch" if state_t < 0.3 else ("spin" if state_t < 1.5 else "punch2")
				_:
					if state_t < 0.3:
						return "crouch"
					return "kick"
	return super.pose_name()


func pose_progress() -> float:
	match state:
		S.ATTACK:
			return clampf(state_t / COMBO_DUR[combo], 0, 1)
		S.SUPER:
			if hero_id == "Y":
				return 0.5
			return clampf(state_t / 0.5, 0, 1)
		S.HURT:
			return clampf(state_t / maxf(0.1, hurt_time), 0, 1)
	return super.pose_progress()


# ------------------------------------------------------------------ СУПЕРУДАРЫ

func _try_super() -> void:
	if super_meter < SUPER_COST:
		Fx.text(level, global_position + Vector3(0, 2.6, 0), "ЕЩЁ НЕ ГОТОВ", Color("9aa6bd"), 48, 0.5)
		return
	if twin and is_instance_valid(twin) and twin.twin_away <= 0.0 and level.has_method("twins_merge") and level.giant == null:
		super_meter = 0.0
		level.twins_merge(self)
		return
	super_meter = 0.0
	super_hits.clear()
	super_target = level.nearest_enemy(self, 12.0)
	if super_target:
		facing = 1 if super_target.global_position.x >= global_position.x else -1
	super_start = global_position
	vel = Vector3.ZERO
	invuln = 99.0
	set_state(S.SUPER)
	Sfx.play("super", 0.0)
	level.super_flash(self, String(data.super_name))
	# По летающему боссу суперудар попадает всегда (иначе до тарелки не достать).
	var gs: Node = level.boss if is_instance_valid(level.boss) else null
	if gs and gs.has_method("hit_by_bomb"):
		var dmg := 35.0 * power()
		get_tree().create_timer(0.7).timeout.connect(func():
			if is_instance_valid(gs) and not gs.is_dead():
				Fx.explosion(level, gs.chest(), 2.2)
				Sfx.play("boom")
				gs.hit_by_bomb(dmg))
	Fx.particles(level, global_position + Vector3(0, 1.2, 0), data.primary.lerp(Color.WHITE, 0.3), 30, 7.0, 0.6, 0.1, 0.0)
	# вспышка силы: кольца энергии и искры цвета героя
	Fx.ring(level, global_position + Vector3(0, 0.1, 0), data.primary.lerp(Color.WHITE, 0.3), 3.2, 0.4)
	Fx.ring(level, global_position + Vector3(0, 1.0, 0), data.secondary.lerp(Color.WHITE, 0.3), 2.2, 0.3)
	Fx.hit_flash(level, chest(), data.primary.lerp(Color.WHITE, 0.5), 2.0)


func _end_super() -> void:
	invuln = 0.5
	for pair in _lasso:
		if is_instance_valid(pair[1]):
			(pair[1] as Node).queue_free()
		if is_instance_valid(pair[0]) and (pair[0] as Fighter).state == S.GRABBED:
			(pair[0] as Fighter).set_state(S.AIR)
	_lasso.clear()
	if staff:
		staff.visible = false
	if beam:
		beam.queue_free()
		beam = null
	if model:
		model.rotation.x = 0
	if super_target and is_instance_valid(super_target) and super_target.state == S.GRABBED:
		super_target.set_state(S.AIR)
	super_target = null
	set_state(S.JUMP if position.y > 0.05 else S.IDLE)


func _target_ok() -> bool:
	return super_target != null and is_instance_valid(super_target) and not super_target.is_dead()


func _super_tick(dt: float) -> void:
	match hero_id:
		"T":
			_super_t(dt)
		"D":
			_super_d(dt)
		"X":
			_super_x(dt)
		"Z":
			_super_z(dt)
		"Pi":
			_super_pi(dt)
		"W":
			_super_w(dt)
		"H":
			_super_h(dt)
		"P":
			_super_p(dt)
		"L":
			_super_l(dt)
		"B":
			_super_b(dt)
		"E":
			_super_e(dt)
		"S":
			_super_s(dt)
		"A":
			_super_a(dt)
		_:
			_super_y(dt)


## T: «Терра-зуб» — посох с когтями, зелёная энергия хватает злодея и уничтожает.
func _super_t(_dt: float) -> void:
	vel = Vector3.ZERO
	var t := state_t
	if t < 0.05:
		staff.visible = true
		staff.scale = Vector3.ONE * 0.1
		create_tween().tween_property(staff, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK)
	if not _target_ok():
		if t > 0.5 and not super_hits.has("slam"):
			super_hits["slam"] = true
			Fx.ring(level, global_position, Color("57ff6b"), 4.0)
			Fx.burst(level, global_position + Vector3(facing * 1.5, 0.3, 0), Color("57ff6b"), 2.5)
			Sfx.play("boom")
			level.shake(0.3)
			for e in level.enemies_in_radius(global_position, 4.0):
				e.take_hit(self, 35.0 * power(), Vector3(sign(e.global_position.x - global_position.x + 0.01) * 10, 8, 0), true)
		if t > 1.0:
			_end_super()
		return
	var tip: Node3D = staff.get_meta("tip")
	if t >= 0.4 and t < 1.5:
		if super_target.state != S.GRABBED:
			super_target.set_state(S.GRABBED)
			super_target.vel = Vector3.ZERO
			Sfx.play("energy")
			beam = Fx.beam(level, Color("57ff6b"))
		var hold := global_position + Vector3(facing * 2.4, 1.6, 0)
		var k := clampf((t - 0.4) / 0.6, 0, 1)
		super_target.global_position = super_target.global_position.lerp(hold, k * 0.15)
		super_target.model.rotation.z = sin(t * 20.0) * 0.4
		Fx.place_beam(beam, tip.global_position, super_target.chest())
		if int(t * 20) % 3 == 0:
			Fx.spark(level, super_target.chest(), Color("57ff6b"), 0.6)
			Fx.particles(level, super_target.chest(), Color("57ff6b"), 4, 3.0, 0.3, 0.06, 0.0)
	elif t >= 1.5 and not super_hits.has("boom"):
		super_hits["boom"] = true
		if beam:
			beam.queue_free()
			beam = null
		super_target.model.rotation.z = 0
		super_target.set_state(S.AIR)
		super_target.invuln = 0
		var dmg := 999.0 if not super_target.is_boss() else 110.0
		super_target.take_hit(self, dmg, Vector3(facing * 6, 9, 0), true)
		Fx.burst(level, super_target.chest(), Color("57ff6b"), 3.0, 0.6)
		Fx.particles(level, super_target.chest(), Color("57ff6b"), 30, 10.0, 0.7, 0.12)
		Fx.text(level, super_target.chest() + Vector3(0, 1, 0), "ТЕРРА-ЗУБ!", Color("57ff6b"), 96)
		Sfx.play("boom")
		level.shake(0.4)
		for e in level.enemies_in_radius(super_target.global_position, 3.0):
			if e != super_target:
				e.take_hit(self, 20.0 * power(), Vector3(sign(e.global_position.x - super_target.global_position.x + 0.01) * 9, 7, 0), true)
	if t > 1.9:
		_end_super()


## D: «Щекотка и скорость» — забегает за спину, щекочет, злодей хохочет и не дерётся.
func _super_d(_dt: float) -> void:
	var t := state_t
	if not _target_ok():
		if t > 0.6:
			_end_super()
		return
	var tp := super_target.global_position
	if t < 0.35:
		if not super_hits.has("side"):
			super_hits["side"] = -1.0 if global_position.x < tp.x else 1.0
			super_hits["side"] = -float(super_hits["side"])
		var goal := Vector3(tp.x + float(super_hits["side"]) * (0.9 + 0.4 * super_target.size), 0, tp.z + 0.01)
		global_position = global_position.lerp(goal, 0.35)
		Fx.afterimage(level, global_position, data.primary, 1.9 * size)
		facing = 1 if tp.x > global_position.x else -1
		if t < 0.03:
			Sfx.play("whoosh")
	elif t < 1.4:
		facing = 1 if tp.x > global_position.x else -1
		if not super_hits.has("tickle"):
			super_hits["tickle"] = true
			Sfx.play("tickle", 0.0)
			Fx.text(level, super_target.chest() + Vector3(0, 1.2, 0), "ЩЕКОТКА!", Color("d8ff4a"), 90)
			super_target.laugh(6.0 if not super_target.is_boss() else 3.0)
			for e in level.enemies_in_radius(tp, 3.5):
				if e != super_target:
					e.laugh(4.0 if not e.is_boss() else 2.0)
		if int(t * 15) % 2 == 0:
			Fx.particles(level, super_target.chest(), Color("d8ff4a"), 3, 3.0, 0.3, 0.05, 0.0)
	else:
		_end_super()


## X: «Энергетический удар» — прыжок, вращение и полёт головой в злодея.
func _super_x(_dt: float) -> void:
	var t := state_t
	if t < 0.35:
		vel = Vector3(0, 9.0, 0)
		return
	if not super_hits.has("dir"):
		super_hits["dir"] = true
		var goal := (super_target.chest() if _target_ok() else global_position + Vector3(facing * 9.0, -1.5, 0))
		super_dir = (goal - global_position).normalized()
		if absf(super_dir.x) < 0.3:
			super_dir.x = facing * 0.3
		super_dir = super_dir.normalized()
		Sfx.play("energy")
	vel = super_dir * 19.0
	model.rotation.x = 0
	Fx.afterimage(level, global_position + Vector3(0, -0.8, 0), Color("ff9a2a"), 1.0)
	Fx.particles(level, global_position + Vector3(0, 0.6, 0), Color("ffb03a"), 3, 2.0, 0.3, 0.1, 0.0)
	for e in level.enemies.duplicate():
		if not is_instance_valid(e) or super_hits.has(e):
			continue
		var d: Vector3 = e.chest() - (global_position + Vector3(0, 1.0, 0))
		if d.length() < 1.5 * maxf(1.0, e.size * 0.8):
			super_hits[e] = true
			var dmg := 60.0 * power() if not e.is_boss() else 90.0
			e.take_hit(self, dmg, Vector3(facing * 18.0, 9.0, 0), true)
			Fx.burst(level, e.chest(), Color("ffb03a"), 2.2)
			Fx.particles(level, e.chest(), Color("ffb03a"), 20, 9.0, 0.5, 0.1)
			Fx.text(level, e.chest() + Vector3(0, 1, 0), "БАБАХ!", Color("ffb03a"), 90)
			Sfx.play("boom")
			level.shake(0.35)
			level.hitstop(0.1)
	if (on_ground() and t > 0.5) or t > 1.4 or global_position.distance_to(super_start) > 16.0:
		vel = Vector3(facing * 3.0, 4.0, 0)
		position.y = maxf(position.y, 0.05)
		_end_super()


## Y: «Скоростной пинок» — молниеносный разбег и пинок, злодей улетает очень далеко.
func _super_y(_dt: float) -> void:
	var t := state_t
	if t < 0.3:
		vel = Vector3.ZERO
		if int(t * 30) % 2 == 0:
			Fx.spark(level, global_position + Vector3(randf_range(-0.5, 0.5), randf_range(0.3, 1.8), 0.3), Color("39d8ff"), 0.5)
		return
	if not super_hits.has("kicked"):
		var goal_z := super_target.global_position.z if _target_ok() else global_position.z
		vel = Vector3(facing * 26.0, 0, (goal_z - global_position.z) * 6.0)
		Fx.afterimage(level, global_position, data.primary, 1.9)
		var hit_any := false
		for e in level.enemies.duplicate():
			if not is_instance_valid(e):
				continue
			var d: Vector3 = e.global_position - global_position
			if d.x * facing > -0.2 and d.x * facing < 1.6 * maxf(1.0, e.size * 0.7) and absf(d.z) < 1.0:
				var dmg := 55.0 * power() if not e.is_boss() else 90.0
				if e.take_hit(self, dmg, Vector3(facing * 30.0, 7.0, 0), true):
					e.projectile = true
					e.projectile_dmg = 30.0
					e.projectile_owner = self
					hit_any = true
					Fx.burst(level, e.chest(), Color("39d8ff"), 2.4)
					Fx.particles(level, e.chest(), Color("39d8ff"), 20, 10.0, 0.5, 0.1)
		if hit_any or global_position.distance_to(super_start) > 10.0 or t > 0.9:
			super_hits["kicked"] = state_t
			vel = Vector3.ZERO
			Sfx.play("kick", 0.0)
			if hit_any:
				Fx.text(level, global_position + Vector3(facing * 1.5, 2.5, 0), "ПИНОК!", Color("39d8ff"), 96)
				Sfx.play("boom")
				level.shake(0.35)
				level.hitstop(0.12)
	elif state_t - float(super_hits["kicked"]) > 0.4:
		_end_super()


## Z: «Турбо-торнадо» — красный вихрь затягивает злодеев и подбрасывает их.
func _super_z(dt: float) -> void:
	var t := state_t
	vel = Vector3.ZERO
	if t < 0.3:
		return
	if not super_hits.has("go"):
		super_hits["go"] = true
		Sfx.play("whoosh", 0.0)
		Sfx.play("energy", 0.0, -4.0)
	# Вихрь: частицы по кругу и затягивание врагов
	if int(t * 20) % 2 == 0:
		var a := t * 12.0
		Fx.particles(level, global_position + Vector3(cos(a) * 1.4, 0.5 + fmod(t * 3.0, 2.0), sin(a) * 1.4), Color("ff4040"), 4, 3.0, 0.4, 0.1, 2.0)
		Fx.dust(level, global_position + Vector3(cos(-a) * 1.8, 0, sin(-a) * 1.8), 3, 0.25)
	for e in level.enemies_in_radius(global_position, 5.0):
		if e.is_boss() or e.state == S.AIR:
			continue
		var to_me: Vector3 = (global_position - e.global_position)
		to_me.y = 0
		if to_me.length() > 0.9:
			e.global_position += to_me.normalized() * dt * 5.0
		e.flash_t = 0.05
	if t > 1.6 and not super_hits.has("throw"):
		super_hits["throw"] = true
		Fx.ring(level, global_position, Color("ff4040"), 4.5, 0.5)
		Fx.particles(level, global_position + Vector3(0, 1, 0), Color("ff4040"), 30, 12.0, 0.7, 0.12)
		Fx.text(level, global_position + Vector3(0, 3.0, 0), "ТОРНАДО!", Color("ff6060"), 96)
		Sfx.play("boom")
		level.shake(0.4)
		for e in level.enemies_in_radius(global_position, 3.5):
			var dmg := 55.0 * power() if not e.is_boss() else 80.0
			e.take_hit(self, dmg, Vector3(sign(e.global_position.x - global_position.x + 0.01) * 6.0, 16.0, 0), true)
	if t > 1.9:
		_end_super()


## Pi: «Пузырь-ловушка» — розовые пузыри ловят злодеев и уносят вверх.
func _super_pi(_dt: float) -> void:
	var t := state_t
	vel = Vector3.ZERO
	if t > 0.25 and t < 1.2 and int(t * 10) != int((t - _dt) * 10):
		Sfx.play("select", 0.3, -2.0)
		if level.has_method("spawn_bubble"):
			level.spawn_bubble(self, chest() + Vector3(facing * 0.8, -0.2, randf_range(-0.6, 0.6)), Vector3(facing * randf_range(6.0, 9.0), randf_range(-0.5, 1.0), randf_range(-1.5, 1.5)))
	if t > 1.4:
		_end_super()


## W: «Молния-разряд» — с неба бьют молнии по злодеям рядом.
func _super_w(_dt: float) -> void:
	var t := state_t
	vel = Vector3.ZERO
	if t > 0.2 and int(t * 20) % 2 == 0:
		Fx.spark(level, chest() + Vector3(randf_range(-0.6, 0.6), randf_range(0.4, 1.2), 0.2), Color("7af0ff"), 0.5)
	for k in 3:
		var at := 0.45 + k * 0.3
		if t >= at and t - _dt < at:
			Sfx.play("energy", 0.2)
			Sfx.play("boom", 0.2, -6.0)
			level.shake(0.25)
			var n := 0
			for e in level.enemies_in_radius(global_position, 8.0):
				if n >= 6:
					break
				n += 1
				var b := Fx.beam(level, Color("7af0ff"))
				Fx.place_beam(b, e.chest() + Vector3(randf_range(-0.4, 0.4), 7.0, 0), e.chest())
				get_tree().create_timer(0.15).timeout.connect(b.queue_free)
				Fx.burst(level, e.chest(), Color("7af0ff"), 1.4, 0.25)
				var dmg := 22.0 * power() if not e.is_boss() else 28.0
				e.take_hit(self, dmg, Vector3(sign(e.global_position.x - global_position.x + 0.01) * 3.0, 6.0, 0), k == 2, 0.6)
			if k == 2 and n > 0:
				Fx.text(level, global_position + Vector3(0, 3.0, 0), "РАЗРЯД!", Color("7af0ff"), 96)
	if t > 1.5:
		_end_super()


## A: «Электро-рывок» — заряд, рывок синей молнией сквозь злодеев и электро-волна в конце.
func _super_a(dt: float) -> void:
	var t := state_t
	var blue := Color("39b8ff")
	if t < 0.3:
		vel = Vector3.ZERO
		if int(t * 30) % 2 == 0:
			Fx.spark(level, chest() + Vector3(randf_range(-0.5, 0.5), randf_range(-0.3, 0.6), 0.2), blue, 0.4)
		if t < dt * 1.5:
			Sfx.play("energy", 0.1)
	elif t < 0.85:
		if not super_hits.has("dash"):
			super_hits["dash"] = true
			Sfx.play("whoosh", 0.0)
			Sfx.play("zap", 0.1, -4.0)
		vel = Vector3(facing * 17.0, 0.0, 0.0)
		Fx.afterimage(level, global_position, blue, 1.9 * size)
		for e in level.enemies_in_radius(global_position, 1.8):
			_super_hit(e, "dash", 26.0 * power(), Vector3(facing * 6.0, 7.0, 0), true)
	elif t < 1.3:
		vel = Vector3.ZERO
		if not super_hits.has("wave"):
			super_hits["wave"] = true
			Sfx.play("boom", 0.1, -4.0)
			level.shake(0.3)
			for i in 3:
				Fx.ring(level, global_position + Vector3(0, 0.3, 0), blue, 1.5 + i * 1.5, 0.3 + i * 0.08)
			for e in level.enemies_in_radius(global_position, 4.5):
				_super_hit(e, "wave", 18.0 * power(), Vector3(sign(e.global_position.x - global_position.x + 0.01) * 8.0, 6.0, 0), true)
			Fx.text(level, global_position + Vector3(0, 3.0, 0), "ЭЛЕКТРО-РЫВОК!", blue, 90)
	else:
		_end_super()


## H: «Ракетный залп» — взлёт на винте и ракеты по всем злодеям на экране.
func _super_h(dt: float) -> void:
	var t := state_t
	vel = Vector3(0, (2.4 - position.y) * 4.0 if t < 1.5 else -6.0, 0)
	if back_rotor:
		back_rotor.rotate_y(dt * 40.0)
	if t > 0.5 and t < 1.4 and int(t * 10) != int((t - dt) * 10):
		var targets: Array = level.enemies_in_radius(global_position, 16.0)
		if not targets.is_empty():
			var e: Fighter = targets[randi() % targets.size()]
			_fire_rocket(e)
	if (t > 1.5 and on_ground()) or t > 2.4:
		_end_super()


func _fire_rocket(e: Fighter) -> void:
	var r := Node3D.new()
	level.add_child(r)
	r.global_position = chest() + Vector3(facing * 0.4, 0.4, 0)
	Models.cap(r, 0.07, 0.4, Vector3.ZERO, Models.paint(data.secondary), Vector3(0, 0, PI / 2))
	Models.sph(r, 0.08, Vector3(-0.22, 0, 0), Models.glow(Color("ffb03a"), 4.0), Vector3(1.6, 1, 1))
	Sfx.play("whoosh", 0.2, -4.0)
	var goal := e.chest()
	r.look_at_from_position(r.global_position, goal, Vector3.UP)
	r.rotate_object_local(Vector3.UP, PI / 2)
	var tw := r.create_tween()
	tw.tween_property(r, "global_position", goal, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		Fx.explosion(level, goal, 1.4)
		Sfx.play("boom", 0.2, -3.0)
		if is_instance_valid(e) and not e.is_dead():
			var dmg := 26.0 * power() if not e.is_boss() else 22.0
			e.take_hit(self, dmg, Vector3(sign(e.global_position.x - global_position.x + 0.01) * 6.0, 7.0, 0), true)
		r.queue_free())


## Урон суперудара одному злодею (один раз за удар key).
func _super_hit(e: Fighter, key: String, dmg: float, knock: Vector3, launch: bool = true) -> void:
	var k := "%s|%d" % [key, e.get_instance_id()]
	if super_hits.has(k) or not is_instance_valid(e) or e.is_dead():
		return
	super_hits[k] = true
	e.take_hit(self, dmg if not e.is_boss() else dmg * 0.8, knock, launch, 0.6)


## Показать машину вместо робота (для суперударов-превращений).
func _super_vehicle(on: bool) -> void:
	robot.visible = not on
	car_root.visible = on
	if on:
		car_yaw = PI / 2 * facing
		model.rotation.y = car_yaw


## P: «Сирена-таран» — мигалка, вой сирены и мопед насквозь через всех злодеев.
func _super_p(dt: float) -> void:
	var t := state_t
	if t < 0.25:
		vel = Vector3.ZERO
		if t - dt <= 0.0:
			_super_vehicle(true)
			Sfx.play("transform", 0.0)
		return
	vel = Vector3(facing * 17.0, 0, 0) if t < 1.35 else vel * 0.85
	car_root.rotation.x = -0.35 if t < 0.6 else lerpf(car_root.rotation.x, 0.0, dt * 8.0)   # на заднем колесе
	model.rotation.y = PI / 2 * facing
	var flash := Color("ff2a2a") if int(t * 12) % 2 == 0 else Color("2a7aff")
	Fx.spark(level, global_position + Vector3(0, 1.3, 0), flash, 0.6)
	if int(t * 8) != int((t - dt) * 8):
		Sfx.play("skid", 0.0, -6.0)
	for e in level.enemies_in_radius(global_position, 1.6):
		var p: Vector3 = e.chest()
		if not super_hits.has("p|%d" % e.get_instance_id()):
			Fx.hit_flash(level, p, flash, 1.4)
			Fx.text(level, p + Vector3(0, 1.0, 0), "СТОЯТЬ!", flash.lightened(0.4), 64, 0.6)
			Sfx.play("boom", 0.1, -5.0)
			level.shake(0.12)
		_super_hit(e, "p", 30.0 * power(), Vector3(facing * 9.0, 9.0, 0))
	if t > 1.7:
		car_root.rotation.x = 0.0
		_super_vehicle(false)
		_end_super()


## L: «Авиаудар» — взлетает самолётом и бомбит всех злодеев на экране.
func _super_l(dt: float) -> void:
	var t := state_t
	vel = Vector3.ZERO
	if t - dt <= 0.0:
		_super_vehicle(true)
		Sfx.play("transform", 0.0)
	# струя бьёт туда, куда смотрит игрок (в городе — во все стороны)
	var dir: Vector3 = aim if aim.length() > 0.1 else Vector3(facing, 0, 0)
	dir.y = 0.0
	dir = dir.normalized()
	if absf(dir.x) > 0.01 or absf(dir.z) > 0.01:
		car_yaw = atan2(dir.x, dir.z)
		model.rotation.y = car_yaw
	if t < 0.35:
		return
	if t < 2.6:
		var from := global_position + Vector3(0, 1.4, 0) + dir * 0.8
		if int(t * 30) != int((t - dt) * 30):
			for i in 2:
				var spread := Vector3(randf_range(-0.12, 0.12), randf_range(0.05, 0.2), randf_range(-0.12, 0.12))
				Shot.fire(level, from, (dir + spread).normalized(), {"kind": "water", "dmg": 0.0, "speed": 18.0, "col": Color(0.6, 0.85, 1.0, 0.85), "life": 0.55, "radius": 0.6})
		if int(t * 6) != int((t - dt) * 6):
			Sfx.play("whoosh", 0.1, -8.0)
			for e in level.enemies_in_radius(global_position + dir * 4.5, 4.8):
				var d: Vector3 = e.global_position - global_position
				d.y = 0.0
				if d.length() > 0.2 and d.normalized().dot(dir) < 0.5:
					continue
				e.take_hit(self, (9.0 if not e.is_boss() else 6.0) * power(), dir * 7.0 + Vector3(0, 4.0, 0), true, 0.3)
		if level.has_method("douse"):
			level.douse(global_position, dir, 10.0, dt)
	else:
		if not super_hits.has("done"):
			super_hits["done"] = true
			Fx.text(level, global_position + Vector3(0, 3.0, 0), "ВОДЯНАЯ ПУШКА!", Color("8fd6ff"), 90)
		if t > 2.9:
			_super_vehicle(false)
			_end_super()


## E: «Экспресс» — гудок, и поезд мчится через весь экран, сбивая всех на пути.
func _super_e(dt: float) -> void:
	var t := state_t
	if t - dt <= 0.0:
		_super_vehicle(true)
		Sfx.play("transform", 0.0)
	if t < 0.3:
		vel = Vector3.ZERO
		if int(t * 10) != int((t - dt) * 10):
			Fx.dust(level, global_position + Vector3(-facing * 1.6, 1.8, 0), 3, 0.3)
		return
	if t - dt < 0.3:
		Sfx.play("roar", 0.0)
		Fx.text(level, global_position + Vector3(0, 3.0, 0), "ТУ-ТУУУ!", Color("ffe14a"), 110)
	vel = Vector3(facing * 20.0, 0, -position.z * 1.5) if t < 1.6 else vel * 0.8
	model.rotation.y = PI / 2 * facing
	if int(t * 12) != int((t - dt) * 12):
		Fx.dust(level, global_position + Vector3(-facing * 1.8, 1.9, 0), 4, 0.35)
		Fx.particles(level, global_position + Vector3(facing * 1.6, 0.2, 0), Color("ffd060"), 4, 5.0, 0.3, 0.06)
	for e in level.enemies:
		if not is_instance_valid(e) or e.is_dead():
			continue
		var d: Vector3 = e.global_position - global_position
		if absf(d.x) < 2.0 and absf(d.z) < 2.4:
			if not super_hits.has("e|%d" % e.get_instance_id()):
				Fx.hit_flash(level, e.chest(), Color("ffb03a"), 1.6)
				Sfx.play("boom", 0.1, -4.0)
				level.shake(0.15)
			_super_hit(e, "e", 32.0 * power(), Vector3(facing * 10.0, 11.0, 0))
	if t > 2.0:
		_super_vehicle(false)
		_end_super()


## S: «Спасательное лассо» — взлетает вертолётом, светящееся лассо ловит злодеев рядом,
## поднимает их в небо и роняет так, что от удара о землю расходится волна.
var _lasso: Array = []   # [[злодей, луч]]

func _super_s(dt: float) -> void:
	var t := state_t
	var gold := Color("ffd23a")
	if t - dt <= 0.0:
		_super_vehicle(true)
		Sfx.play("transform", 0.0)
		_lasso.clear()
	for r in car_rotors:
		(r as Node3D).rotate_y(dt * 40.0)
	if t < 0.5:
		vel = Vector3(0, (3.2 - position.y) * 5.0, 0)
		return
	if t < 2.0:
		# летим к самой большой толпе злодеев рядом
		var goal := global_position
		var near: Array = level.enemies_in_radius(global_position, 9.0)
		if not near.is_empty():
			var c := Vector3.ZERO
			for e in near:
				c += e.global_position
			goal = c / near.size()
		vel = Vector3(clampf((goal.x - position.x) * 3.0, -9.0, 9.0), (3.2 - position.y) * 5.0, clampf((goal.z - position.z) * 3.0, -6.0, 6.0))
		if t - dt < 0.5:
			Sfx.play("energy")
			Fx.text(level, global_position + Vector3(0, 1.5, 0), "ЛАССО!", gold, 96)
		# ловим всех, кто оказался под вертолётом
		for e in level.enemies_in_radius(Vector3(position.x, 0, position.z), 3.2):
			if _lasso.size() >= 6 or e.is_boss() or e.state == S.GRABBED:
				continue
			if super_hits.has("s|%d" % e.get_instance_id()):
				continue
			super_hits["s|%d" % e.get_instance_id()] = true
			e.set_state(S.GRABBED)
			e.vel = Vector3.ZERO
			_lasso.append([e, Fx.beam(level, gold)])
			Fx.ring(level, e.global_position + Vector3(0, 0.2, 0), gold, 1.2, 0.3)
		var i := 0
		for pair in _lasso:
			var e: Fighter = pair[0]
			if not is_instance_valid(e) or e.is_dead():
				continue
			var ang := t * 6.0 + i * TAU / maxf(1.0, _lasso.size())
			var hold := global_position + Vector3(cos(ang) * 1.3, -1.6 + minf(1.0, (t - 0.5)) * 0.4, sin(ang) * 0.8)
			e.global_position = e.global_position.lerp(hold, minf(1.0, dt * 6.0))
			e.model.rotation.z = sin(t * 18.0 + i) * 0.5
			Fx.place_beam(pair[1], global_position + Vector3(0, 0.3, 0), e.chest())
			i += 1
		# по боссу — несколько ударов лассо-хлыстом
		var bs: Fighter = level.nearest_enemy(self, 7.0)
		if bs and bs.is_boss() and int(t * 3) != int((t - dt) * 3):
			Fx.laser(level, global_position, bs.chest(), gold, 1.2, 0.2)
			_super_hit(bs, "sb%d" % int(t * 3), 14.0 * power(), Vector3.ZERO, false)
		return
	if not super_hits.has("drop"):
		super_hits["drop"] = true
		Sfx.play("boom")
		level.shake(0.4)
		for pair in _lasso:
			var e: Fighter = pair[0]
			if is_instance_valid(pair[1]):
				(pair[1] as Node).queue_free()
			if not is_instance_valid(e) or e.is_dead():
				continue
			e.model.rotation.z = 0
			e.set_state(S.AIR)
			e.invuln = 0
			e.take_hit(self, 40.0 * power(), Vector3(sign(e.global_position.x - global_position.x + 0.01) * 5.0, -14.0, 0), true)
			Fx.ring(level, Vector3(e.global_position.x, 0.1, e.global_position.z), gold, 2.4, 0.4)
			Fx.dust(level, Vector3(e.global_position.x, 0.1, e.global_position.z), 6)
		_lasso.clear()
	vel = Vector3(0, -9.0, 0)
	if on_ground() or t > 3.2:
		_super_vehicle(false)
		_end_super()


static var _saber_scene: PackedScene


## B: «Лазерный меч» — меч в руке, вихрь из ударов и огненная волна вперёд.
func _super_b(dt: float) -> void:
	var t := state_t
	vel = Vector3.ZERO
	if t - dt <= 0.0:
		if _saber_scene == null:
			_saber_scene = load("res://assets/models/fx/saber.glb")
		var sab: Node3D = _saber_scene.instantiate()
		sab.name = "saber"
		model.add_child(sab)
		sab.position = Vector3(0.25, 1.35 * size, 0.9)
		sab.rotation = Vector3(0, -PI / 2, 0.25)
		sab.scale = Vector3.ONE * 1.4
		var li := OmniLight3D.new()
		li.light_color = Color("ff8a2a")
		li.light_energy = 3.0
		li.omni_range = 4.0
		sab.add_child(li)
		Sfx.play("energy", 0.0)
	var sab: Node3D = model.get_node_or_null("saber")
	if t > 0.3 and t < 1.5:
		model.rotation.y += dt * 14.0      # вихрь
		if sab and int(t * 30) % 2 == 0:
			Fx.afterimage(level, global_position, Color("ff8a2a"), 1.8 * size)
		if int(t * 4) != int((t - dt) * 4):
			Sfx.play("whoosh", 0.2)
			Fx.ring(level, global_position + Vector3(0, 1.2, 0), Color("ff9a3a"), 3.6, 0.25)
			for e in level.enemies_in_radius(global_position, 3.4):
				Fx.hit_flash(level, e.chest(), Color("ffa040"), 1.2)
				_super_hit(e, "b%d" % int(t * 4), 9.0 * power(), Vector3(sign(e.global_position.x - global_position.x + 0.01) * 2.0, 2.0, 0), false)
	elif t >= 1.5 and t - dt < 1.5:
		model.rotation.y = PI / 2 * facing
		# огненная волна вперёд по линии
		var a := chest()
		var b := a + Vector3(facing * 12.0, -0.3, 0)
		Fx.laser(level, a, b, Color("ff7a1a"), 2.5, 0.5)
		Fx.laser(level, a, b, Color("fff0a0"), 0.8, 0.35)
		Sfx.play("boom", 0.0)
		level.shake(0.3)
		for k in 4:
			Fx.fireball(level, a + Vector3(facing * (2.0 + k * 2.6), -0.2, 0), 1.2, 0.6)
		for e in level.enemies:
			if not is_instance_valid(e) or e.is_dead():
				continue
			var dx: float = (e.global_position.x - global_position.x) * facing
			if dx > -0.5 and dx < 12.5 and absf(e.global_position.z - global_position.z) < 1.6:
				_super_hit(e, "bwave", 30.0 * power(), Vector3(facing * 12.0, 8.0, 0))
	if t > 1.9:
		if sab:
			sab.queue_free()
		_end_super()


# ------------------------------------------------------------------ ХОВЕРБАЙК

func mount_bike() -> void:
	riding = true
	bike.visible = true
	if state == S.CAR:
		_to_robot()
	set_state(S.IDLE)
	Fx.burst(level, global_position + Vector3(0, 0.6, 0), Color("6af0ff"), 1.6, 0.3)


func dismount_bike() -> void:
	riding = false
	bike.visible = false
	model.position.y = 0


func _ride_tick(dt: float) -> void:
	var mv := _mv()
	var sp := 8.0
	# Камера летит сама: добавляем её скорость, чтобы стик двигал по всему экрану.
	var sc: float = level.scroll if level else 0.0
	vel.x = move_toward(vel.x, sc + mv.x * sp, 60 * dt)
	vel.z = move_toward(vel.z, mv.y * sp * 0.8, 40 * dt)
	if state in [S.IDLE, S.WALK]:
		if absf(mv.x) > 0.2:
			facing = 1 if mv.x > 0 else -1
		if _just("jump"):
			vel.y = 12.0
			position.y = 0.01
			set_state(S.JUMP)
			Sfx.play("jump")
		elif _just("attack"):
			_start_attack(0)
		elif _just("super"):
			_try_super()
		elif state != S.WALK and mv.length() > 0.2:
			set_state(S.WALK)
	elif state == S.JUMP:
		if absf(mv.x) > 0.2 and not air_attacked:
			facing = 1 if mv.x > 0 else -1
		if _just("attack") and not air_attacked:
			air_attacked = true
			hit_done = false
			Sfx.play("kick")
			Fx.swoosh(level, chest() + Vector3(facing * 0.6, -0.2, 0.2), facing, data.secondary, 1.0)
		if air_attacked and not hit_done:
			if _hit_front(2.0, 12.0, Vector3(facing * 9.0, 6.0, 0), true) > 0:
				hit_done = true
		if _just("super"):
			_try_super()
			return
		if on_ground() and state_t > 0.05:
			air_attacked = false
			set_state(S.IDLE)
	elif state == S.ATTACK:
		_attack_tick(dt)
	elif state == S.SUPER:
		_super_tick(dt)


# ------------------------------------------------------------------ ЖИЗНИ

func take_hit(attacker: Node, dmg: float, knock: Vector3, launch: bool, stun: float = 0.3) -> bool:
	if pilot:
		return pilot.hit(dmg)
	if state == S.SUPER or out or merged or respawn_t >= 0.0 or twin_away > 0.0:
		return false
	if shield_t > 0.0 and dmg > 0.0:
		if invuln <= 0.0:
			invuln = 0.35
			Fx.ring(level, chest(), Color("6ad8ff"), 1.4, 0.25, true)
			Sfx.play("hit", 0.2, -8.0)
		return false
	if state == S.CAR:
		_to_robot()
	if carrying and is_instance_valid(carrying):
		carrying.drop()
		carrying = null
	if riding:
		launch = false
	var ok := super.take_hit(attacker, dmg, knock, launch, stun)
	if ok:
		Sfx.play("hurt", 0.1)
		Fx.particles(level, chest(), Color("ff6a6a"), 8, 4.0, 0.35, 0.08)
		if level:
			level.shake(0.12)
	return ok


func on_died() -> void:
	if twin_leader:
		# брат-напарник не тратит жизни: уходит на ремонт и через 6 секунд возвращается
		twin_away = 6.0
		visible = false
		Fx.text(level, global_position + Vector3(0, 2.4, 0), "НА РЕМОНТ!", Color("9fe0ff"), 56, 1.0)
		return
	lives -= 1
	Sfx.play("ko", 0.0)
	if lives > 0:
		respawn_t = PICK_TIME
		pick_id = hero_id
		_pick_cd = 0.0
	else:
		out = true
		visible = false
		if level:
			level.on_hero_out(self)


## Пока герой ждёт возвращения, игрок может выбрать другого тобота (влево/вправо),
## «удар» — вернуться сразу.
func _pick_tick(dt: float) -> void:
	_pick_cd -= dt
	var mx := _mv().x
	if bot:
		mx = 1.0 if respawn_t > PICK_TIME - 0.3 else 0.0
	if absf(mx) > 0.5 and _pick_cd <= 0.0:
		_pick_cd = 0.22
		var taken := []
		if level:
			for o in level.heroes:
				if o != self and not o.out:
					taken.append(o.hero_id)
		var i := Heroes.ORDER.find(pick_id)
		for _n in Heroes.ORDER.size():
			i = posmod(i + (1 if mx > 0 else -1), Heroes.ORDER.size())
			if not taken.has(Heroes.ORDER[i]):
				break
		pick_id = Heroes.ORDER[i]
		Sfx.play("select", 0.0)
	elif absf(mx) < 0.3:
		_pick_cd = 0.0
	if respawn_t < PICK_TIME - 0.5 and (_just("attack") or _just("confirm")):
		respawn_t = -0.01


func change_hero(id: String) -> void:
	if id == "TW":
		if hero_id in ["TB", "TR"]:
			return
		id = "TB"
	if id == hero_id:
		return
	if level and level.get("smoke"):
		print("SMOKE_SWAP %s -> %s" % [hero_id, id])
	hero_id = id
	data = Heroes.data(id)
	max_hp = data.hp
	hp = max_hp
	size = data.size
	for n in [model, bike, get_node_or_null("ring")]:
		if n:
			remove_child(n)
			n.queue_free()
	staff = null
	back_rotor = null
	_build_body()
	if pilot:
		model.visible = false
		shadow.visible = false
		(get_node("ring") as Node3D).visible = false
		pilot.rebuild()
	if player_index < Game.players.size():
		Game.players[player_index]["hero"] = "TW" if id in ["TB", "TR"] else id
	if level and level.has_method("twin_changed"):
		level.twin_changed(self)


func _respawn() -> void:
	respawn_t = -1.0
	if pick_id != "":
		change_hero(pick_id)
	hp = max_hp
	visible = true
	if pilot:
		pilot.on_respawn()
		return
	if level:
		global_position = level.respawn_pos(self) if level.has_method("respawn_pos") else Vector3(level.cam_x - 3.0 + player_index * 2.0, 7.0, 0.0)
	vel = Vector3.ZERO
	invuln = 2.5
	set_state(S.JUMP)
	air_attacked = true
	hit_done = true


func revive() -> void:
	out = false
	lives = int(Game.diff().lives)
	hp = max_hp
	respawn_t = PICK_TIME
	pick_id = hero_id


# ------------------------------------------------------------------ БОТ (для автотеста)

func _bot_think(dt: float) -> void:
	if pilot:
		pilot.bot_think(dt)
		return
	var v: Dictionary = Pads.virtual[device]
	for a in ["attack", "jump", "dash", "super", "combine"]:
		v[a] = false
	_bot_t -= dt
	# в городе и под водой у бота есть цель задания: туда он идёт, если рядом нет врагов
	var goal: Vector3 = level.bot_goal(self) if level.has_method("bot_goal") else Vector3.INF
	# уровень может попросить стрелять в цель задания (например, водой в огонь)
	var shoot_at: Vector3 = level.bot_target(self) if level.has_method("bot_target") else Vector3.INF
	if shoot_at != Vector3.INF and weapons:
		var d0 := shoot_at - global_position
		d0.y = 0.0
		aim = d0.normalized()
		facing = 1 if d0.x > 0.0 else -1
		v["fire"] = true
		v["move"] = Vector2(d0.x, d0.z).normalized() * 0.4 if d0.length() > 4.0 else Vector2.ZERO
		return
	var e: Fighter = level.nearest_enemy(self, 40.0 if goal == Vector3.INF else 11.0)
	if e == null:
		if goal != Vector3.INF:
			var g := goal - global_position
			v["move"] = Vector2(g.x, g.z).normalized() if Vector2(g.x, g.z).length() > 0.8 else Vector2.ZERO
			if weapons:
				v["fire"] = false
			return
		v["move"] = Vector2(1, 0)
		if riding and randf() < 0.05:
			v["jump"] = true
		return
	var d := e.global_position - global_position
	if weapons:
		v["fire"] = weapons.has_any() and d.length() < 10.0 and randf() < 0.5
	var want := Vector2(d.x - sign(d.x) * 1.1, d.z * 2.0)
	v["move"] = want.normalized() if want.length() > 0.3 else Vector2(sign(d.x) * 0.2, 0)
	if absf(d.x) < 1.7 and absf(d.z) < 0.6 and _bot_t <= 0.0:
		v["attack"] = true
		_bot_t = 0.12
	if d.y > 1.0 and absf(d.x) < 2.0 and randf() < 0.1:
		v["jump"] = true
	if super_meter >= SUPER_COST and randf() < 0.02:
		v["super"] = true
	if randf() < 0.003:
		v["dash"] = true
	if randf() < 0.002 or (level.combine_meter >= 100.0 and not level._combine_req.is_empty() and randf() < 0.3):
		v["combine"] = true


# ------------------------------------------------------------------ ТОБОТ ТВИНС

## Брат-напарник вернулся с ремонта: появляется рядом с братом.
func _twin_return() -> void:
	twin_away = 0.0
	hp = max_hp
	visible = true
	invuln = 2.0
	if twin_leader and is_instance_valid(twin_leader):
		global_position = twin_leader.global_position + Vector3(-1.4 * twin_leader.facing, 0, 0.6)
	Fx.burst(level, chest(), data.primary, 1.4, 0.3)
	set_state(S.IDLE)


## Ум брата-напарника: держится рядом и помогает бить ближайших врагов.
func _twin_think(dt: float) -> void:
	var v: Dictionary = Pads.virtual[device]
	for a in ["attack", "jump", "dash", "super", "combine", "fire", "weapon", "swap"]:
		v[a] = false
	var L := twin_leader
	if L == null or not is_instance_valid(L):
		return
	_bot_t -= dt
	# брат поехал — и я превращаюсь; брат встал — и я встаю
	var lead_car: bool = L.state == S.CAR
	if lead_car != (state == S.CAR) and car_cd <= 0.0 and state in [S.IDLE, S.WALK, S.CAR] and randf() < dt * 6.0:
		v["dash"] = true
	if state == S.CAR:
		var to: Vector3 = L.global_position - global_position
		v["move"] = Vector2(to.x, to.z).normalized() if to.length() > 2.0 else Vector2(L.vel.x, L.vel.z).normalized()
		return
	var e: Fighter = null
	var bd := 7.5
	for o in level.enemies:
		if not is_instance_valid(o) or o.is_dead():
			continue
		var dl: float = (o.global_position - L.global_position).length()
		var ds: float = (o.global_position - global_position).length()
		if dl < 9.0 and ds < bd:
			bd = ds
			e = o
	if e:
		var d := e.global_position - global_position
		var want := Vector2(d.x - sign(d.x) * 1.1, d.z * 2.0)
		v["move"] = want.normalized() if want.length() > 0.3 else Vector2(sign(d.x) * 0.2, 0)
		if absf(d.x) < 1.7 and absf(d.z) < 0.7 and _bot_t <= 0.0:
			v["attack"] = true
			_bot_t = 0.16
		elif weapons and weapons.has_any() and d.length() < 9.0 and _bot_t <= 0.0 and randf() < dt * 2.0:
			aim = Vector3(d.x, 0, d.z).normalized()
			v["fire"] = true
			_bot_t = 0.3
		return
	# врагов нет — идём следом, чуть позади и сбоку
	var spot: Vector3 = L.global_position + Vector3(-1.6 * L.facing, 0, 0.9)
	var dd := spot - global_position
	v["move"] = Vector2(dd.x, dd.z).normalized() if Vector2(dd.x, dd.z).length() > 0.8 else Vector2.ZERO
	if Vector2(dd.x, dd.z).length() > 14.0:
		global_position = spot


## Братья меняются оружием: игрок сохраняет своё оружие, когда переключается на другого брата.
func weapons_swap(other: Hero) -> void:
	var a := weapons
	var b := other.weapons
	if a == null or b == null:
		return
	var ammo_a := a.ammo.duplicate()
	var order_a := a.order.duplicate()
	var cur_a := a.cur
	a.ammo = b.ammo.duplicate()
	a.order = b.order.duplicate()
	a.cur = b.cur
	b.ammo = ammo_a
	b.order = order_a
	b.cur = cur_a
