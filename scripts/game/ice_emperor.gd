class_name IceEmperor
extends BossMonkey
## Ледяной Император — главный босс игры (уровень 5, Антарктида).
## Огромная обезьяна изо льда с короной из сосулек. Бой идёт в три этапа:
##
## 1. «Повелитель стужи» (100–66%): удар кулаками, прыжок с ударной волной, таран по льду,
##    «Ледяное дыхание» (морозный луч вдоль арены, замораживает) и «Град сосулек».
## 2. «Вечная мерзлота» (66–33%): ревёт и зовёт йети; добавляются «Ледяные шипы»
##    (ряды шипов бегут по льду к героям) и «Ледяная темница» (круг под героем —
##    кто не убежал, вмерзает в глыбу).
## 3. «Сердце бури» (меньше 33%): покрывается ЛЕДЯНОЙ БРОНЕЙ (пока она цела, урон
##    почти не проходит — бейте сильнее и суперударами!), начинается вечная пурга,
##    добавляется «Ледниковый разлом» — по льду расходятся кольца, их надо перепрыгнуть.
##    Когда броня разбита, Император на пару секунд оглушён.

const ICE := Color("9ee8ff")

var stage := 1
var armor := 0.0
var armor_max := 0.0
var _armor_node: Node3D
var _beam: MeshInstance3D
var _beam_z := 0.0
var _beam_hit := {}
var _waves: Array = []
var _spots2: Array = []
var _fired2 := 0
var _stomp_fx := false
var _crown: Node3D


func setup(_k: String) -> void:
	super.setup(_k)
	kind = "iceboss"
	size = 3.0
	max_hp = 1300.0 * float(Game.diff().boss_hp)
	if Game.players.size() > 1:
		max_hp *= 1.0 + 0.45 * (Game.players.size() - 1)
	hp = max_hp
	dmg = 18.0
	reach = 3.4
	speed = 2.5
	points = 15000
	summon_kind = "snow"
	trail_color = ICE
	_summons = 2   # подмогу зовём сами, на смене этапов


func _ready() -> void:
	super._ready()
	_add_crown()


## Корона из сосулек на голове и ледяные наросты на плечах.
func _add_crown() -> void:
	var rig := parts.get("mech") as MechRig
	if rig == null or rig.sk == null:
		return
	var bone := rig.sk.find_bone("Head")
	if bone < 0:
		bone = rig.sk.find_bone("Neck")
	if bone < 0:
		return
	var att := BoneAttachment3D.new()
	rig.sk.add_child(att)
	att.bone_name = rig.sk.get_bone_name(bone)
	_crown = Node3D.new()
	att.add_child(_crown)
	# у скелета свой масштаб (модель уменьшена), поэтому размеры короны задаём в метрах мира
	var sk_scale := maxf(0.0001, rig.sk.global_basis.get_scale().x)
	_crown.scale = Vector3.ONE * 0.36 / sk_scale
	_crown.position = Vector3(0, 0.3 / sk_scale, 0)
	var ice := IceHazard.ice_mat()
	var gold := Models.mat(Color("cfe8ff"), 0.9, 0.2)
	Models.cyl(_crown, 1.0, 0.35, Vector3(0, 0, 0), gold, Vector3.ZERO, 1.05)
	for i in 7:
		var a := TAU * i / 7.0
		var h := 1.4 if i % 2 == 0 else 0.9
		Models.cyl(_crown, 0.24, h, Vector3(cos(a) * 0.95, h * 0.5 + 0.1, sin(a) * 0.95), ice, Vector3(sin(a) * 0.25, 0, -cos(a) * 0.25), 0.02)
	Models.sph(_crown, 0.22, Vector3(0, 0.25, 1.0), Models.glow(Color("4ad8ff"), 4.0))


func _tick(dt: float) -> void:
	_waves_tick(dt)
	if intro:
		return
	var frac := hp / max_hp
	if state in [S.IDLE, S.WALK] and ((stage == 1 and frac < 0.66) or (stage == 2 and frac < 0.33)):
		stage += 1
		if level.smoke:
			print("SMOKE_BOSS_STAGE %d t=%.1f" % [stage, Engine.get_physics_frames() / 30.0])
		_start("rage")
		return
	super._tick(dt)


func _pick_move() -> String:
	var dx := absf(target.global_position.x - global_position.x)
	var dz := absf(target.global_position.z - global_position.z)
	if dx < reach + 0.3 and dz < 1.4 and randf() < 0.5:
		return "slam"
	var pool := ["breath", "hail", "stomp", "charge"]
	if stage >= 2:
		pool += ["spikes", "prison", "spikes"]
	if stage >= 3:
		pool += ["glacier", "glacier", "breath"]
	return pool.pick_random()


func _start(m: String) -> void:
	if m in ["breath", "hail", "spikes", "prison", "glacier", "rage"]:
		move = m
		_hit_done = false
		_fired2 = 0
		_spots2.clear()
		_beam_hit.clear()
		vel = Vector3.ZERO
		set_state(S.SPECIAL)
		match m:
			"breath":
				if target:
					facing = 1 if target.global_position.x > global_position.x else -1
					_beam_z = global_position.z
				Fx.text(level, global_position + Vector3(0, 6.2, 0), "ЛЕДЯНОЕ ДЫХАНИЕ!", ICE, 84, 1.1)
				Sfx.play("roar", 0.1, -4.0)
			"hail":
				Fx.text(level, global_position + Vector3(0, 6.2, 0), "ГРАД СОСУЛЕК!", Color("cfefff"), 84, 1.1)
				Sfx.play("roar", 0.1, -3.0)
				for h in level.heroes:
					if not h.out:
						_spots2.append(h.global_position + h.vel * 0.8)
				for i in 7 + stage * 2:
					_spots2.append(Vector3(level.cam_x + randf_range(-7.5, 7.5), 0, randf_range(-Stage.PLAY_Z + 0.4, Stage.PLAY_Z - 0.4)))
				_spots2.shuffle()
			"spikes":
				Fx.text(level, global_position + Vector3(0, 6.2, 0), "ЛЕДЯНЫЕ ШИПЫ!", ICE, 84, 1.0)
				for h in level.heroes:
					if not h.out:
						_spots2.append(h.global_position)
				if _spots2.size() < 2:
					_spots2.append(Vector3(level.cam_x + randf_range(-6, 6), 0, randf_range(-3, 3)))
			"prison":
				Fx.text(level, global_position + Vector3(0, 6.2, 0), "ЛЕДЯНАЯ ТЕМНИЦА!", Color("7ac8ff"), 84, 1.1)
				Sfx.play("roar", 0.2, -6.0)
				for h in level.heroes:
					if not h.out and h.is_active():
						IceHazard.spawn(level, "prison", h.global_position, {"warn": 1.25, "radius": 1.3, "dmg": dmg * 0.5})
			"glacier":
				Fx.text(level, global_position + Vector3(0, 6.2, 0), "ЛЕДНИКОВЫЙ РАЗЛОМ! ПРЫГАЙ!", Color("ffffff"), 84, 1.4)
				Sfx.play("roar", 0.0)
			"rage":
				Sfx.play("roar", 0.0)
				invuln = 2.5
				if stage == 2:
					level.hud.banner("ЭТАП 2\nВЕЧНАЯ МЕРЗЛОТА", 2.0)
					Fx.text(level, global_position + Vector3(0, 6.2, 0), "ЙЕТИ, КО МНЕ!", Color("ff7a3a"), 84, 1.4)
				else:
					level.hud.banner("ЭТАП 3\nСЕРДЦЕ БУРИ", 2.0)
					Fx.text(level, global_position + Vector3(0, 6.2, 0), "ЛЕДЯНАЯ БРОНЯ!", ICE, 84, 1.4)
		return
	_stomp_fx = false
	super._start(m)


func _special(dt: float) -> void:
	var t := state_t
	var dm := dmg * float(Game.diff().enemy_dmg)
	match move:
		"breath":
			vel = Vector3.ZERO
			var mouth := global_position + Vector3(facing * 1.3, 3.9, 0.3)
			if t < 0.9:
				# набирает холод: к пасти слетаются снежинки, по полу — красная полоса-предупреждение
				if int(t * 20) % 2 == 0:
					Fx.particles(level, mouth + Vector3(randf_range(-1, 1), randf_range(-1, 1), 0), Color("cfefff"), 2, 1.0, 0.3, 0.1, 0.0)
				if t - dt < 0.05:
					var a := Vector3(global_position.x + facing * 1.0, 0.05, global_position.z)
					var b := Vector3(global_position.x + facing * 14.0, 0.05, global_position.z)
					var warn := Fx.laser(level, a, b, Color(1.0, 0.25, 0.25), 0.35, 0.9)
					warn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			elif t < 2.5:
				if _beam == null:
					_beam = Fx.beam(level, ICE)
					Sfx.play("energy", 0.0, -2.0)
					level.shake(0.25)
				# луч медленно ведёт по глубине за ближайшим героем
				if target and is_instance_valid(target):
					_beam_z = move_toward(_beam_z, target.global_position.z, dt * 1.3)
				var end := Vector3(global_position.x + facing * 14.0, 0.4, _beam_z)
				Fx.place_beam(_beam, mouth, end)
				var bb := _beam.global_basis
				bb.x *= 4.0
				bb.z *= 4.0
				_beam.global_basis = bb
				if int(t * 30) % 2 == 0:
					var p := mouth.lerp(end, randf())
					Fx.particles(level, p, Color("e8f8ff"), 3, 3.0, 0.4, 0.14, -2.0)
				for h in level.heroes:
					if h.out or _beam_hit.has(h) or not h.is_active():
						continue
					var dx: float = (h.global_position.x - global_position.x) * facing
					var k := clampf(dx / 14.0, 0.0, 1.0)
					var bz := lerpf(global_position.z, _beam_z, k)
					if dx > 0.5 and dx < 14.0 and absf(h.global_position.z - bz) < 0.85 and h.global_position.y < 2.4:
						_beam_hit[h] = true
						IceHazard.freeze(level, h, dm * 0.75, 1.5)
			else:
				if _beam:
					_beam.queue_free()
					_beam = null
				if t > 2.9:
					_end_move()
		"hail":
			vel = Vector3.ZERO
			while _fired2 < _spots2.size() and t > 0.6 + _fired2 * 0.2:
				var p: Vector3 = _spots2[_fired2]
				p.x = clampf(p.x, level.cam_x - 7.5, level.cam_x + 7.5)
				p.z = clampf(p.z, -Stage.PLAY_Z + 0.4, Stage.PLAY_Z - 0.4)
				IceHazard.spawn(level, "icicle", p, {"flight": 1.2, "radius": 1.3, "dmg": dm * 0.8})
				_fired2 += 1
			if t > 0.6 + _spots2.size() * 0.2 + 0.8:
				_end_move()
		"spikes":
			vel = Vector3.ZERO
			# от босса к каждому герою бежит дорожка ледяных шипов
			if t > 0.7:
				var step := int((t - 0.7) / 0.07)
				while _fired2 <= step and _fired2 < 13:
					for goal in _spots2:
						var dir: Vector3 = (goal as Vector3) - global_position
						dir.y = 0
						dir = dir.normalized()
						var p := global_position + dir * (1.8 + _fired2 * 1.0)
						if absf(p.z) <= Stage.PLAY_Z and absf(p.x - level.cam_x) < 9.0:
							IceHazard.spawn(level, "spike", p, {"warn": 0.35, "radius": 0.9, "dmg": dm * 0.7})
					_fired2 += 1
			if t > 2.2:
				_end_move()
		"prison":
			vel = Vector3.ZERO
			if t > 1.8:
				_end_move()
		"glacier":
			# подпрыгивает и бьёт по льду — расходятся кольца-разломы
			if t < 0.6:
				vel = Vector3.ZERO
			elif not _hit_done:
				if t - dt < 0.6:
					vel = Vector3(0, 13.0, 0)
					position.y = 0.05
				elif on_ground():
					_hit_done = true
					vel = Vector3.ZERO
					level.shake(0.8)
					Sfx.play("boom", 0.0)
					Fx.burst(level, global_position, ICE, 3.0, 0.5)
					IceHazard.spike_ring(level, global_position, 2.6, 8)
					_spawn_wave(0.0)
					_spawn_wave(-0.55)
			elif t > 3.0:
				_end_move()
		"rage":
			vel = Vector3.ZERO
			if int(t * 10) % 2 == 0:
				Fx.particles(level, global_position + Vector3(randf_range(-1.5, 1.5), randf_range(1, 5), 0), Color("cfefff"), 3, 4.0, 0.6, 0.15, 0.0)
			if t > 0.8 and not _hit_done:
				_hit_done = true
				level.shake(0.6)
				Fx.ring(level, global_position, ICE, 6.0, 0.6)
				if stage == 2:
					level.boss_summon(1, "yeti")
					level.boss_summon(Game.players.size(), "snow")
				else:
					_make_armor()
					level.boss_summon(Game.players.size(), "frost")
					if level.has_method("set_blizzard"):
						level.set_blizzard(true)
			if t > 2.0:
				_end_move()
				attack_cd = 0.6
		"stomp":
			super._special(dt)
			if _hit_done and not _stomp_fx:
				_stomp_fx = true
				IceHazard.spike_ring(level, global_position, 3.0, 8)
				Fx.particles(level, global_position + Vector3(0, 0.4, 0), Color("e8f8ff"), 24, 8.0, 0.6, 0.14)
		_:
			super._special(dt)


func _end_move() -> void:
	super._end_move()
	if stage == 3:
		attack_cd *= 0.7


## Кольцо-разлом: расширяется по льду, бьёт тех, кто стоит на земле, когда проходит под ними.
func _spawn_wave(delay: float) -> void:
	var r := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.92
	tm.outer_radius = 1.0
	tm.rings = 48
	r.mesh = tm
	r.material_override = Models.glow(Color(0.6, 0.9, 1.0), 3.5)
	r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level.add_child(r)
	r.global_position = global_position + Vector3(0, 0.08, 0)
	r.visible = delay >= 0.0
	r.scale = Vector3(0.5, 3.0, 0.5)
	_waves.append({"node": r, "r": 0.5 + delay * 9.0, "hit": {}})


func _waves_tick(dt: float) -> void:
	for w in _waves.duplicate():
		var node: MeshInstance3D = w.node
		w.r += dt * 9.0
		var rr: float = w.r
		node.visible = rr > 0.5
		node.scale = Vector3(maxf(0.5, rr), 3.0, maxf(0.5, rr))
		if rr > 0.5 and int(rr * 3.0) % 2 == 0:
			var a := randf() * TAU
			Fx.particles(level, node.global_position + Vector3(cos(a) * rr, 0.2, sin(a) * rr), Color("e8f8ff"), 2, 3.0, 0.4, 0.12)
		for h in level.heroes:
			if h.out or (w.hit as Dictionary).has(h) or not h.is_active():
				continue
			var d := Vector2(h.global_position.x - node.global_position.x, h.global_position.z - node.global_position.z).length()
			if absf(d - rr) < 0.5 and h.global_position.y < 0.35:
				w.hit[h] = true
				h.take_hit(self, dmg * float(Game.diff().enemy_dmg) * 0.8, Vector3(sign(h.global_position.x - node.global_position.x + 0.01) * 7.0, 9.0, 0), true)
		if rr > 18.0:
			node.queue_free()
			_waves.erase(w)


func _make_armor() -> void:
	armor_max = max_hp * 0.16
	armor = armor_max
	_armor_node = Node3D.new()
	add_child(_armor_node)
	var ice := IceHazard.block_mat()
	for i in 10:
		var a := TAU * i / 10.0
		var y := 1.3 + (i % 3) * 1.1
		var p := Models.box(_armor_node, Vector3(1.2, 1.4, 0.25), Vector3(sin(a) * 1.7, y, cos(a) * 1.3), ice, Vector3(0.2, a, 0.1 * (i % 2)), 0.06)
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Fx.burst(level, chest() + Vector3(0, 1.0, 0), ICE, 3.0, 0.5)
	Fx.particles(level, chest() + Vector3(0, 1.0, 0), Color("e8f8ff"), 30, 8.0, 0.7, 0.14)


func take_hit(attacker: Node, d: float, knock: Vector3, launch: bool, stun: float = 0.3) -> bool:
	if intro or (state == S.SPECIAL and move == "rage"):
		if not intro:
			Fx.text(level, chest() + Vector3(0, 2.5, 0), "НЕУЯЗВИМ", ICE, 54, 0.4)
		return false
	if armor > 0.0 and can_be_hit():
		# броня принимает удар на себя: к самому Императору проходит лишь четверть
		armor -= d
		flash_t = 0.06
		Fx.particles(level, chest() + Vector3(0, 0.6, 0), Color("dff6ff"), 6, 5.0, 0.3, 0.1)
		Sfx.play("hit", 0.2, -4.0)
		hp = maxf(1.0, hp - d * 0.25)
		level.on_boss_hp(self)
		if armor <= 0.0:
			_break_armor()
		return true
	return super.take_hit(attacker, d, knock, launch, stun)


func _break_armor() -> void:
	armor = 0.0
	if _armor_node:
		_armor_node.queue_free()
		_armor_node = null
	Fx.explosion(level, chest() + Vector3(0, 1.0, 0), 3.0)
	Fx.particles(level, chest() + Vector3(0, 1.0, 0), Color("ffffff"), 40, 10.0, 0.8, 0.16)
	Fx.text(level, chest() + Vector3(0, 3.0, 0), "БРОНЯ РАЗБИТА!", Color("ffe14a"), 96, 1.4)
	Sfx.play("boom", 0.0)
	level.shake(0.6)
	if _beam:
		_beam.queue_free()
		_beam = null
	move = ""
	# оглушён: пара секунд, чтобы ударить в полную силу
	vel = Vector3.ZERO
	hurt_time = 2.2
	set_state(S.HURT)


func _visuals(dt: float) -> void:
	super._visuals(dt)
	if _armor_node:
		_armor_node.rotation.y += dt * 0.8
		var k := armor / maxf(1.0, armor_max)
		_armor_node.scale = Vector3.ONE * (0.75 + 0.25 * k)
	if _crown and state == S.SPECIAL and move in ["rage", "breath"]:
		_crown.rotation.y += dt * 4.0


func pose_name() -> String:
	if state == S.SPECIAL:
		match move:
			"breath":
				return "windup" if state_t < 0.9 else "slam"
			"hail", "rage":
				return "cheer"
			"spikes":
				return "windup" if state_t < 0.7 else "slam"
			"prison":
				return "cheer"
			"glacier":
				return "crouch" if state_t < 0.6 else ("jump" if not _hit_done else "slam")
	return super.pose_name()


func _exit_tree() -> void:
	for w in _waves:
		if is_instance_valid(w.node):
			w.node.queue_free()
	_waves.clear()
	if _beam and is_instance_valid(_beam):
		_beam.queue_free()
