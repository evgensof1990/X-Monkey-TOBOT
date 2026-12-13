class_name Fighter
extends Node3D
## Общая основа для героев и обезьян: здоровье, получение ударов, полёт после удара,
## падение и подъём. Физика «ручная»: пол на высоте y = 0, глубина — ось Z.

enum S { IDLE, WALK, JUMP, ATTACK, CAR, SUPER, HURT, AIR, DOWN, GETUP, DEAD, LAUGH, GRABBED, WINDUP, RECOVER, SPECIAL }

const GRAVITY := 30.0

var level: Node = null
var team := 0          # 0 — герои, 1 — обезьяны
var hp := 100.0
var max_hp := 100.0
var facing := 1        # 1 — смотрит вправо, -1 — влево
var vel := Vector3.ZERO
var state := S.IDLE
var state_t := 0.0
var invuln := 0.0
var anim_t := 0.0
var flash_t := 0.0
var hurt_time := 0.3
var size := 1.0
var heavy := false     # тяжёлые не отлетают от обычных ударов
var damage_mult := 1.0
var is_ape := false
var flying := false     # летающие (ракетные мартышки) не падают
var hover_y := 0.0

## Если true — летящий после удара враг сбивает других врагов (пинок Y).
var projectile := false
var projectile_dmg := 0.0
var projectile_owner: Node = null
var _projectile_hit := {}

var model: Node3D        # поворачивается в сторону взгляда
var parts := {}
var _meshes: Array[MeshInstance3D] = []
var _flash_mat: StandardMaterial3D
var shadow: MeshInstance3D
var squash := 0.0
var blend_speed := 16.0
var _step_t := 0.0
var _walk_ph := 0.0
var _lean := 0.0
var _last_vx := 0.0     # фаза шага: идёт от реальной скорости, чтобы ноги не скользили


func _ready() -> void:
	_flash_mat = Models.glow(Color(1, 1, 1), 2.0)
	shadow = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.5
	cm.bottom_radius = 0.5
	cm.height = 0.01
	shadow.mesh = cm
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0, 0, 0, 0.35)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow.material_override = sm
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)


func collect_meshes() -> void:
	_meshes.clear()
	_collect(model)


func _collect(n: Node) -> void:
	if n is MeshInstance3D:
		_meshes.append(n)
	for c in n.get_children():
		_collect(c)


func set_state(s: int) -> void:
	state = s
	state_t = 0.0


func is_dead() -> bool:
	return hp <= 0.0


func is_down() -> bool:
	return state in [S.AIR, S.DOWN, S.GETUP, S.DEAD, S.GRABBED]


func can_be_hit() -> bool:
	return invuln <= 0.0 and state != S.DEAD and state != S.DOWN and state != S.GETUP


func on_ground() -> bool:
	return position.y <= 0.001


func chest() -> Vector3:
	return global_position + Vector3(0, 1.1 * size, 0)


## Получить удар. knock — скорость отлёта (x, y, z). launch — сбить с ног.
func take_hit(attacker: Node, dmg: float, knock: Vector3, launch: bool, stun: float = 0.3) -> bool:
	if not can_be_hit():
		return false
	dmg *= damage_mult
	hp -= dmg
	flash_t = 0.1
	if absf(knock.x) > 0.01:
		facing = -1 if knock.x > 0 else 1
	if hp <= 0.0:
		hp = 0.0
		launch = true
		if knock.y < 5.0:
			knock.y = 6.0
		if absf(knock.x) < 5.0:
			knock.x = sign(knock.x + 0.001) * 6.0
	if heavy and not hp <= 0.0 and knock.length() < 14.0:
		launch = false
	if launch:
		vel = knock
		if vel.y < 3.0:
			vel.y = 3.0
		position.y = maxf(position.y, 0.05)
		set_state(S.AIR)
	else:
		vel = Vector3(knock.x * 0.35, 0, knock.z * 0.35)
		hurt_time = stun
		set_state(S.HURT)
	on_hit_taken(attacker, dmg)
	return true


func on_hit_taken(_attacker: Node, _dmg: float) -> void:
	pass


func _physics_process(dt: float) -> void:
	state_t += dt
	anim_t += dt
	invuln = maxf(0.0, invuln - dt)
	_tick(dt)
	_common(dt)
	_integrate(dt)
	_visuals(dt)


## Переопределяется в героях и обезьянах.
func _tick(_dt: float) -> void:
	pass


func _common(dt: float) -> void:
	match state:
		S.HURT:
			vel.x = move_toward(vel.x, 0, 20 * dt)
			vel.z = move_toward(vel.z, 0, 20 * dt)
			if state_t > hurt_time:
				set_state(S.IDLE)
		S.AIR:
			if projectile:
				_projectile_check()
			if on_ground() and state_t > 0.1 and vel.y <= 0.0:
				squash = 0.35
				if level:
					Fx.dust(level, global_position, 10, 0.25 * size)
				projectile = false
				_projectile_hit.clear()
				set_state(S.DOWN)
				if level:
					level.on_land(self)
		S.DOWN:
			vel = Vector3.ZERO
			if state_t > 0.7:
				if is_dead():
					set_state(S.DEAD)
					on_died()
				else:
					invuln = 0.6
					set_state(S.GETUP)
		S.GETUP:
			if state_t > 0.35:
				set_state(S.IDLE)


func _projectile_check() -> void:
	if not level:
		return
	for e in level.enemies:
		if e == self or _projectile_hit.has(e) or not e.can_be_hit():
			continue
		var d: Vector3 = e.global_position - global_position
		if absf(d.x) < 1.2 * e.size and absf(d.z) < 1.0 and absf(d.y) < 2.0:
			_projectile_hit[e] = true
			e.take_hit(projectile_owner, projectile_dmg, Vector3(sign(vel.x) * 12.0, 8.0, 0), true)
			Fx.spark(level, e.chest(), Color("ffb03a"), 1.4)
			Sfx.play("hit")
			if projectile_owner and projectile_owner.has_method("add_super"):
				projectile_owner.add_super(6.0)


func on_died() -> void:
	pass


func _integrate(dt: float) -> void:
	if state == S.GRABBED:
		return
	if flying and state not in [S.AIR, S.DOWN, S.DEAD, S.GETUP]:
		vel.y = (hover_y - position.y) * 4.0 if state != S.SPECIAL else vel.y
	elif not on_ground() or vel.y > 0.0:
		vel.y -= GRAVITY * dt
	position += vel * dt
	if position.y < 0.0:
		position.y = 0.0
		if vel.y < 0.0:
			vel.y = 0.0
	position.z = clampf(position.z, -Stage.PLAY_Z, Stage.PLAY_Z)
	if level:
		level.clamp_fighter(self)


func pose_name() -> String:
	match state:
		S.WALK:
			return "walk"
		S.JUMP:
			return "jump" if vel.y > 0.0 else "fall"
		S.HURT:
			return "hurt"
		S.AIR:
			return "air"
		S.DOWN, S.DEAD:
			return "down"
		S.GETUP:
			return "crouch"
		S.LAUGH:
			return "laugh"
		S.GRABBED:
			return "grabbed"
		S.WINDUP:
			return "windup"
	return "idle"


func pose_progress() -> float:
	return clampf(state_t / 0.6, 0, 1)


func _visuals(dt: float) -> void:
	if not model:
		return
	var target_yaw := deg_to_rad(65.0) * facing
	if state in [S.AIR, S.DOWN, S.DEAD]:
		target_yaw = deg_to_rad(90.0) * facing
	model.rotation.y = lerp_angle(model.rotation.y, target_yaw, minf(1.0, dt * 18.0))
	var pn := pose_name()
	var fast := pn in ["punch", "punch2", "kick", "uppercut", "slam", "throw", "airkick"]
	var pt := anim_t
	if pn in ["walk", "run"] and not is_ape:
		var hs := Vector2(vel.x, vel.z).length()
		_walk_ph += dt * hs * (2.17 if pn == "run" else 2.7) / maxf(size, 0.5)
		pt = _walk_ph
	Models.pose(parts, pn, pt, pose_progress(), is_ape, minf(1.0, dt * (34.0 if fast else blend_speed)))

	# Сжатие при приземлении и растяжение в прыжке
	squash = move_toward(squash, 0.0, dt * 2.5)
	var sq := squash * sin(minf(1.0, squash * 3.0) * PI * 0.5)
	model.scale = Vector3(1.0 + sq * 0.5, 1.0 - sq * 0.6, 1.0 + sq * 0.5)
	# Пыль от шагов
	if pn in ["walk", "run"] and on_ground() and level:
		_step_t -= dt
		if _step_t <= 0.0:
			_step_t = 0.28 if pn == "walk" else 0.2
			Fx.dust(level, global_position, 3, 0.12 * size)
	# Вспышка при ударе и мигание при неуязвимости
	if flash_t > 0.0:
		flash_t -= dt
		for m in _meshes:
			m.material_overlay = _flash_mat
	elif _meshes.size() > 0 and _meshes[0].material_overlay != null:
		for m in _meshes:
			m.material_overlay = null
	var blink := invuln > 0.0 and state != S.SUPER and int(invuln * 14.0) % 2 == 0
	if state == S.DEAD:
		blink = int(state_t * 12.0) % 2 == 0
	model.visible = not blink
	# Тень на полу
	if shadow:
		shadow.position = Vector3(0, -position.y + 0.02, 0)
		var s := clampf(1.0 - position.y * 0.12, 0.4, 1.0) * size
		shadow.scale = Vector3(s, 1, s)
