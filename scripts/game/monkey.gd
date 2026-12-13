class_name Monkey
extends Fighter
## Злые космические обезьяны. kind: "small" — мелкая, "big" — крупная.

var kind := "small"
var speed := 3.4
var dmg := 7.0
var reach := 1.3
var windup_time := 0.55
var attack_cd := 1.0
var points := 100
var target: Fighter = null
var has_token := false
var laugh_t := 0.0
var laugh_label: Label3D
var _wander := Vector2.ZERO
var _wander_t := 0.0
var entering := 0.0   # время «выхода на сцену»


func setup(k: String) -> void:
	kind = k
	var d := Game.diff()
	match k:
		"small":
			max_hp = 32.0
			speed = 3.4
			dmg = 7.0
			reach = 1.3
			windup_time = 0.55
			size = 0.9
			points = 100
		"big":
			max_hp = 95.0
			speed = 2.6
			dmg = 13.0
			reach = 1.7
			windup_time = 0.75
			size = 1.4
			points = 300
			heavy = true
	max_hp *= float(d.enemy_hp)
	hp = max_hp
	attack_cd = randf_range(0.8, 1.6) / float(d.aggr)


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
	parts = Models.build_monkey(inner, kind if kind != "boss" else "boss")
	inner.scale = Vector3.ONE * size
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


func laugh(t: float) -> void:
	if is_dead() or state in [S.AIR, S.DOWN, S.DEAD]:
		return
	_drop_token()
	laugh_t = t
	vel = Vector3.ZERO
	damage_mult = 1.5
	set_state(S.LAUGH)


func take_hit(attacker: Node, d: float, knock: Vector3, launch: bool, stun: float = 0.3) -> bool:
	if state == S.LAUGH and not launch and hp - d * damage_mult > 0.0:
		# Хохочущий злодей не может увернуться — получает урон, но продолжает смеяться.
		if not can_be_hit():
			return false
		hp -= d * damage_mult
		flash_t = 0.1
		position.x += sign(knock.x) * 0.1
		return true
	var ok := super.take_hit(attacker, d, knock, launch, stun)
	if ok:
		_drop_token()
		if randf() < 0.4:
			Sfx.play("monkey", 0.2, -4.0)
	return ok


func _drop_token() -> void:
	if has_token and level:
		level.release_token(self)
	has_token = false


func on_died() -> void:
	_drop_token()
	if level:
		level.on_enemy_died(self)


func _tick(dt: float) -> void:
	if state != S.LAUGH:
		laugh_label.visible = false
		damage_mult = 1.0
	attack_cd -= dt
	match state:
		S.IDLE, S.WALK:
			_think(dt)
		S.WINDUP:
			vel = Vector3.ZERO
			if state_t >= windup_time:
				set_state(S.ATTACK)
				Sfx.play("punch2", 0.2, -3.0)
		S.ATTACK:
			if state_t > 0.06 and state_t - dt <= 0.06:
				_do_attack()
			if state_t > 0.3:
				set_state(S.RECOVER)
		S.RECOVER:
			if state_t > 0.45:
				_drop_token()
				attack_cd = randf_range(1.0, 2.2) / float(Game.diff().aggr)
				set_state(S.IDLE)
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
	var launch := kind == "big"
	level.hit_heroes(self, reach, dm, Vector3(facing * (8.0 if launch else 3.0), 6.0 if launch else 0.0, 0), launch)


func _think(dt: float) -> void:
	if entering > 0.0:
		entering -= dt
	target = level.nearest_hero(self)
	if target == null:
		vel = Vector3.ZERO
		if state != S.IDLE:
			set_state(S.IDLE)
		return
	var tp := target.global_position
	var side := 1.0 if global_position.x >= tp.x else -1.0
	var want_x := tp.x + side * reach * 0.85
	var dx := want_x - global_position.x
	var dz := tp.z - global_position.z
	var in_range := absf(global_position.x - tp.x) < reach + 0.1 and absf(dz) < 0.45
	facing = 1 if tp.x > global_position.x else -1
	if in_range and attack_cd <= 0.0 and level.take_token(self):
		has_token = true
		set_state(S.WINDUP)
		return
	# Если в атаку пойти нельзя — держимся чуть в стороне и «кружим».
	_wander_t -= dt
	if _wander_t <= 0.0:
		_wander_t = randf_range(0.8, 1.6)
		_wander = Vector2(randf_range(-1, 1), randf_range(-1, 1))
	var dir := Vector3(dx, 0, dz)
	if not has_token and attack_cd > 0.0:
		dir = Vector3(dx + side * 1.2 + _wander.x, 0, dz + _wander.y * 1.5)
	# Не толпимся в одной точке
	for o in level.enemies:
		if o == self:
			continue
		var away: Vector3 = global_position - o.global_position
		away.y = 0
		var dist := away.length()
		if dist < 1.0 and dist > 0.001:
			dir += away.normalized() * (1.0 - dist) * 3.0
	var sp := speed * (1.4 if entering > 0.0 else 1.0)
	if dir.length() > 0.25:
		vel = dir.normalized() * sp
		vel.z *= 0.8
		if state != S.WALK:
			set_state(S.WALK)
	else:
		vel = Vector3.ZERO
		if state != S.IDLE:
			set_state(S.IDLE)


func pose_name() -> String:
	match state:
		S.ATTACK:
			return "punch"
		S.RECOVER:
			return "idle"
	return super.pose_name()


func pose_progress() -> float:
	if state == S.ATTACK:
		return clampf(state_t / 0.3, 0, 1)
	return super.pose_progress()
