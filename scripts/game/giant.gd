class_name GiantTobot
extends Fighter
## Большой соединённый тобот.
## Двое: первый игрок ходит и прыгает, второй бьёт и делает Мега-удар.
## Трое: первый ходит, второй бьёт, третий прыгает и делает Мега-удар.

const DURATION := 25.0

var driver: Hero
var puncher: Hero
var jumper: Hero       # кто прыгает и делает Мега-удар (при троих — третий игрок)
var members: Array = []
var time_left := DURATION
var combo := 0
var combo_queued := false
var hit_done := false
var mega := 100.0
var _hits := {}
var board: Node3D       # большая летающая платформа (на уровне полёта)
var build_t := 0.0      # идёт сборка: гигант появляется из света, управлять ещё нельзя
var twins := false      # Тобот Твинс: братья соединились в один робот
var _aura: Node3D
var _aura_light: OmniLight3D
var _inner: Node3D
const BUILD_TIME := 1.4


func setup(crew: Array) -> void:
	members = crew.duplicate()
	driver = crew[0]
	puncher = crew[1]
	jumper = crew[2] if crew.size() > 2 else driver
	max_hp = 220.0 if crew.size() < 3 else 300.0
	hp = max_hp
	size = 1.8 if crew.size() < 3 else 2.05
	team = 0
	heavy = true


func _ready() -> void:
	super._ready()
	model = Node3D.new()
	add_child(model)
	var inner := Node3D.new()
	model.add_child(inner)
	parts = _build_mech(inner)
	inner.scale = Vector3.ONE * size
	_build_aura()
	_assemble()
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.0
	tm.outer_radius = 1.15
	ring.mesh = tm
	ring.material_override = Models.glow(Color("ffe14a"), 2.0)
	ring.scale = Vector3(1, 0.2, 1)
	ring.position.y = 0.03
	add_child(ring)
	board = Node3D.new()
	add_child(board)
	Models.build_hoverbike(board, Color("ffe14a"))
	board.scale = Vector3(2.4, 1.6, 2.0)
	board.rotation.y = PI / 2
	board.visible = false
	collect_meshes()
	shadow.scale = Vector3.ONE * 2.0


func chest() -> Vector3:
	return global_position + Vector3(0, 2.4, 0)


func take_hit(_attacker: Node, dmg: float, knock: Vector3, _launch: bool, _stun: float = 0.3) -> bool:
	if invuln > 0.0:
		return false
	hp -= dmg * 0.6
	flash_t = 0.1
	position.x += sign(knock.x) * 0.15
	Sfx.play("hurt", 0.1, -4.0)
	if hp <= 0.0:
		level.split_giant()
	return true


## Детальный 3D-робот со скелетом и анимациями (вместо прежнего робота из блоков).
## Цвета: корпус — первого героя, броня — второго, акценты — третьего.
func _build_mech(inner: Node3D) -> Dictionary:
	_inner = inner
	var key := "twins_combo" if twins else "giant"
	if not ResourceLoader.exists(String(MechRig.SCENES[key])):
		key = "x12"
	var a: Dictionary = driver.data
	var b: Dictionary = puncher.data
	var c: Dictionary = members[2].data if members.size() > 2 else {"primary": Color("ffe14a")}
	var d := {"id": "giant", "rig": key, "primary": a.primary, "secondary": b.primary, "accent": c.primary,
		"eye": Color("7dfff0"), "scale": 1.0}
	var p := MechRig.build(inner, d)
	_armor(p.mech as MechRig, a.primary, b.primary, c.primary)
	return p


## Дополнительная броня на костях скелета: она двигается вместе с руками и головой.
func _armor(rig: MechRig, ca: Color, cb: Color, cc: Color) -> void:
	if rig.sk == null:
		return
	var gold := Models.mat(Color("ffd23a"), 0.85, 0.25, 0.2)
	var steel := Models.mat(Color("5a606a"), 0.85, 0.3)
	var glow := Models.glow(Color("7dfff0"), 3.0)
	var pb := Models.paint(cb)
	var pc := Models.paint(cc)
	for side in ["Left", "Right"]:
		var sh := _attach(rig, side + "Arm")
		if sh:
			# наплечник второго героя с золотой каймой
			Models.sph(sh, 0.16, Vector3(0, 0.05, 0), pb, Vector3(1.3, 0.8, 1.3))
			Models.torus(sh, 0.16, 0.2, Vector3(0, 0.02, 0), gold)
		var fa := _attach(rig, side + "ForeArm")
		if fa:
			Models.box(fa, Vector3(0.1, 0.18, 0.1), Vector3(0, 0.1, 0), pc)
			Models.sph(fa, 0.035, Vector3(0, 0.12, 0.055), glow)
		var leg := _attach(rig, side + "Leg")
		if leg:
			Models.box(leg, Vector3(0.12, 0.2, 0.13), Vector3(0, 0.12, 0.02), pb)
	var chest := _attach(rig, "Spine2")
	if chest:
		# сияющее «сердце» интеграции и ракетные ранцы на спине
		var star := Models.sph(chest, 0.07, Vector3(0, 0.08, 0.14), glow)
		star.name = "core"
		Models.torus(chest, 0.07, 0.095, Vector3(0, 0.08, 0.13), gold, Vector3(PI / 2, 0, 0))
		for s in [-1.0, 1.0]:
			Models.cyl(chest, 0.05, 0.22, Vector3(0.08 * s, 0.05, -0.15), steel)
			Models.cyl(chest, 0.04, 0.03, Vector3(0.08 * s, -0.07, -0.15), Models.glow(Color("ffb020"), 4.0))
			# крылья-антенны цвета первого героя
			Models.box(chest, Vector3(0.28, 0.04, 0.08), Vector3(0.2 * s, 0.16, -0.15), Models.paint(ca), Vector3(0, 0, 0.5 * s))
	var head := _attach(rig, "Head")
	if head:
		Models.box(head, Vector3(0.03, 0.12, 0.1), Vector3(0, 0.17, 0), gold, Vector3(0.3, 0, 0))
		for s in [-1.0, 1.0]:
			Models.cyl(head, 0.01, 0.12, Vector3(0.06 * s, 0.17, -0.03), steel, Vector3(0, 0, -0.4 * s))


func _attach(rig: MechRig, bone: String) -> Node3D:
	var idx := rig.sk.find_bone(bone)
	if idx < 0:
		return null
	var ba := BoneAttachment3D.new()
	rig.sk.add_child(ba)
	ba.bone_name = bone
	return ba


## Энергетическая аура: светящиеся кольца, свет и искры вокруг гиганта.
func _build_aura() -> void:
	_aura = Node3D.new()
	add_child(_aura)
	for i in 3:
		var t := Models.torus(_aura, 1.3 + i * 0.25, 1.38 + i * 0.25, Vector3(0, 0.6 + i * 1.3, 0), Models.glow(Color("ffe14a") if i != 1 else Color("7dfff0"), 2.2))
		t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		t.name = "r%d" % i
	_aura_light = OmniLight3D.new()
	_aura_light.light_color = Color("ffe8a0")
	_aura_light.omni_range = 6.0
	_aura_light.light_energy = 1.2
	_aura_light.position = Vector3(0, 2.0, 0.6)
	add_child(_aura_light)


## Сборка: тоботы влетают лучами в столб света, вспышка, гигант вырастает, тряска.
func _assemble() -> void:
	build_t = BUILD_TIME
	invuln = BUILD_TIME + 0.6
	_inner.scale = Vector3.ONE * size * 0.15
	var mid := global_position
	for h in members:
		Fx.laser(level, (h as Node3D).global_position + Vector3(0, 1.0, 0), mid + Vector3(0, 2.0, 0), (h as Hero).data.primary, 3.0, 0.5)
	var pillar := Models.cyl(self, 1.0, 14.0, Vector3(0, 7.0, 0), Models.glow(Color("fff2c0"), 4.0))
	pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tw := create_tween()
	tw.tween_property(pillar, "scale", Vector3(2.0, 1.0, 2.0), 0.35)
	tw.tween_property(pillar, "scale", Vector3(0.01, 1.0, 0.01), 0.5).set_delay(0.6)
	tw.tween_callback(pillar.queue_free)
	var tw2 := create_tween()
	tw2.tween_property(_inner, "scale", Vector3.ONE * size * 1.15, BUILD_TIME * 0.75).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.25)
	tw2.tween_property(_inner, "scale", Vector3.ONE * size, 0.2)
	Sfx.play("assemble", 0.0)
	level.shake(0.6)
	get_tree().create_timer(BUILD_TIME * 0.7, false).timeout.connect(func():
		if not is_instance_valid(self):
			return
		Fx.burst(level, chest(), Color.WHITE, 6.0, 0.5)
		Fx.ring(level, global_position + Vector3(0, 0.2, 0), Color("ffe14a"), 6.0, 0.6)
		Fx.particles(level, chest(), Color("fff2c0"), 40, 12.0, 0.8, 0.14, 0.0)
		level.shake(1.0)
		Sfx.play("boom", 0.0, -4.0))


func _aura_tick(dt: float) -> void:
	if _aura == null:
		return
	for i in 3:
		var r := _aura.get_node("r%d" % i) as Node3D
		r.rotation = Vector3(sin(anim_t * 1.5 + i) * 0.25, anim_t * (1.5 + i * 0.7) * (1 if i % 2 == 0 else -1), cos(anim_t * 1.2 + i) * 0.25)
		r.scale = Vector3.ONE * (1.0 + sin(anim_t * 4.0 + i * 2.0) * 0.05)
	_aura_light.light_energy = 1.2 + sin(anim_t * 6.0) * 0.3 + (2.0 if state == S.SUPER else 0.0)
	if randf() < dt * 10.0:
		var a := randf() * TAU
		Fx.particles(level, global_position + Vector3(cos(a) * 1.2, randf_range(0.3, 3.5), sin(a) * 1.2), Color("ffe14a") if randf() < 0.6 else Color("7dfff0"), 1, 1.5, 0.5, 0.07, -1.0)


func _tick(dt: float) -> void:
	_aura_tick(dt)
	if build_t > 0.0:
		build_t -= dt
		vel = Vector3.ZERO
		model.rotation.y += dt * 14.0 * (build_t / BUILD_TIME)
		return
	time_left -= dt
	if time_left <= 0.0:
		level.split_giant()
		return
	mega = minf(100.0, mega + dt * 4.0)
	var mv := Pads.get_move(driver.device)
	var sc: float = level.scroll
	board.visible = sc > 0.0 or level.phase in ["hover", "boss"] and level.level_id == 2
	if board.visible:
		board.position.y = 0.35 + sin(anim_t * 4.0) * 0.06
		model.position.y = board.position.y + 0.25
	match state:
		S.IDLE, S.WALK, S.JUMP:
			vel.x = sc + mv.x * (5.0 if sc == 0.0 else 8.0)
			vel.z = mv.y * 3.8
			if absf(mv.x) > 0.15:
				facing = 1 if mv.x > 0 else -1
			if state != S.JUMP:
				var want: int = S.WALK if mv.length() > 0.15 else S.IDLE
				if state != want:
					set_state(want)
				if Pads.just(jumper.device, "jump"):
					vel.y = 11.0
					position.y = 0.01
					set_state(S.JUMP)
					Sfx.play("jump", 0.0, -2.0)
			elif on_ground() and state_t > 0.05:
				_land_quake()
				set_state(S.IDLE)
			if Pads.just(puncher.device, "attack"):
				_start_attack(0)
			elif Pads.just(jumper.device if members.size() > 2 else puncher.device, "super") and mega >= 100.0:
				mega = 0.0
				set_state(S.SUPER)
				Sfx.play("super", 0.0)
				level.super_flash_text("ТВИНС: СУПЕР-УДАР ПО КРУГУ!" if twins else "БОЛЬШОЙ ТОБОТ: МЕГА-УДАР!", Color("ffe14a"))
		S.ATTACK:
			vel.x = move_toward(vel.x, sc, 20 * dt)
			vel.z = mv.y * 2.0
			if Pads.just(puncher.device, "attack"):
				combo_queued = true
			var hit_at := 0.12 if combo < 2 else 0.18
			if not hit_done and state_t >= hit_at:
				hit_done = true
				var last := combo == 2
				Fx.swoosh(level, chest() + Vector3(facing * 1.2, -0.3, 0.4), facing, Color("ffe14a"), 1.6)
				var n := _hit(2.8, 18.0 if not last else 30.0, Vector3(facing * (6.0 if not last else 15.0), 5.0 if not last else 9.0, 0), last)
				Sfx.play("punch" if not last else "kick", 0.1, 0.0 if n > 0 else -8.0)
				if last:
					Fx.ring(level, global_position + Vector3(facing * 2.0, 0, 0), Color("ffe14a"), 2.5, 0.4)
					level.shake(0.25)
			if state_t > (0.32 if combo < 2 else 0.5):
				if combo_queued and combo < 2:
					_start_attack(combo + 1)
				else:
					set_state(S.IDLE)
		S.SUPER:
			vel = Vector3(sc, 0, 0)
			if state_t < 0.7:
				if int(state_t * 30) % 2 == 0:
					Fx.particles(level, chest() + Vector3(facing * 1.0, 0, 0), Color("ffe14a"), 3, 3.0, 0.3, 0.1, 0.0)
			elif not hit_done:
				hit_done = true
				Sfx.play("boom", 0.0)
				level.shake(0.7)
				level.hitstop(0.15)
				for i in 6:
					var p := global_position + Vector3(facing * (2.0 + i * 2.0), 0, 0)
					Fx.ring(level, p, Color("ffe14a"), 2.5, 0.3 + i * 0.06)
					Fx.particles(level, p + Vector3(0, 0.6, 0), Color("ffe14a"), 10, 8.0, 0.5, 0.12)
				if twins:
					# суперудар братьев — по кругу: волна во все стороны
					for i in 4:
						Fx.ring(level, global_position + Vector3(0, 0.3, 0), Color("ff5af0") if i % 2 == 0 else Color("4ab0ff"), 3.0 + i * 2.2, 0.35 + i * 0.08)
				for e in level.enemies.duplicate():
					if not is_instance_valid(e):
						continue
					var d: Vector3 = e.global_position - global_position
					var in_area := twins and Vector2(d.x, d.z).length() < 9.0
					if in_area or d.x * facing > -0.5 and d.x * facing < 14.0 and absf(d.z) < 2.6:
						e.take_hit(self, 80.0 if not e.is_boss() else 120.0, Vector3(facing * 18.0, 10.0, 0), true)
			if state_t > 1.2:
				hit_done = false
				set_state(S.IDLE)


func _start_attack(step: int) -> void:
	combo = step
	combo_queued = false
	hit_done = false
	vel = Vector3(level.scroll + facing * 2.0, 0, 0)
	set_state(S.ATTACK)


func _hit(reach: float, dmg: float, knock: Vector3, launch: bool) -> int:
	var n := 0
	for e in level.enemies.duplicate():
		if not is_instance_valid(e):
			continue
		var d: Vector3 = e.global_position - global_position
		if d.x * facing > -0.5 and d.x * facing < reach + 0.3 * e.size and absf(d.z) < 1.6 and absf(d.y) < 5.5:
			if e.take_hit(self, dmg, knock, launch, 0.45):
				n += 1
				Fx.spark(level, e.chest(), Color("ffe14a"), 1.4)
				Fx.particles(level, e.chest(), Color("ffe14a"), 10, 6.0, 0.4, 0.1)
				mega = minf(100.0, mega + 6.0)
				for m in members:
					m.score += 10
	n += level.deflect_items(self, reach)
	if n > 0:
		level.hitstop(0.07)
	return n


func _land_quake() -> void:
	squash = 0.3
	Fx.dust(level, global_position, 14, 0.4)
	Fx.ring(level, global_position, Color("ffe14a"), 3.0, 0.4)
	level.shake(0.4)
	Sfx.play("boom", 0.2, -4.0)
	for e in level.enemies_in_radius(global_position, 3.0):
		e.take_hit(self, 20.0, Vector3(sign(e.global_position.x - global_position.x + 0.01) * 8.0, 8.0, 0), true)


func pose_name() -> String:
	match state:
		S.ATTACK:
			return ["punch", "punch2", "uppercut"][combo]
		S.SUPER:
			return "windup" if state_t < 0.7 else "punch"
		S.JUMP:
			return "jump" if vel.y > 0 else "fall"
	return super.pose_name()


func pose_progress() -> float:
	if state == S.ATTACK:
		return clampf(state_t / (0.32 if combo < 2 else 0.5), 0, 1)
	if state == S.SUPER:
		return clampf((state_t - 0.7) / 0.4, 0, 1) * 0.5 + 0.25
	return super.pose_progress()
