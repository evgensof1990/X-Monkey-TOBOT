class_name Citizen
extends Node3D
## Житель: гуляет по тротуару, отпрыгивает от машин, а если сбили — кувыркается и встаёт.

var look := "chimp"
var body: Person
var path: Array[Vector3] = []
var pi := 0
var spd := 1.5
var state := "walk"        # walk, dodge, fly, up, script
var t := 0.0
var vel := Vector3.ZERO
var bubble: Label3D
var _b_t := 0.0
var _skip := 0
const YELLS := ["Эй, смотри куда едешь!", "Ой-ой-ой!", "Ну и водитель!", "Караул!", "Полегче!"]


func _ready() -> void:
	body = Person.make(look)
	add_child(body)
	bubble = Kit.label(self, "", Vector3(0, 2.5, 0), 0.34, Color.WHITE, true)
	bubble.visible = false
	bubble.visibility_range_end = 90.0
	_skip = randi() % 4


func say(s: String, time: float = 3.5) -> void:
	bubble.text = s
	bubble.visible = true
	_b_t = time


func _physics_process(dt: float) -> void:
	_b_t -= dt
	if _b_t < 0.0:
		bubble.visible = false
	t += dt
	match state:
		"walk":
			_go(dt)
			_watch()
		"dodge":
			position += vel * dt
			vel = vel.move_toward(Vector3.ZERO, dt * 12.0)
			if t > 1.1:
				state = "walk"
		"fly":
			vel.y -= 16.0 * dt
			position += vel * dt
			if position.y < 0.0:
				position.y = 0.0
				vel = vel * 0.4
				vel.y = absf(vel.y) * 0.5 if vel.y < -3.0 else 0.0
			if t > 2.2:
				state = "up"
				t = 0.0
				body.play("getup", 1.5)
		"up":
			if t > 1.3:
				state = "walk"
				say(YELLS[randi() % YELLS.size()])
		"script":
			script_step(dt)
			_watch()


func script_step(_dt: float) -> void:
	pass


func _go(dt: float) -> void:
	if path.is_empty():
		return
	var d := path[pi] - position
	d.y = 0
	if d.length() < 0.5:
		pi = (pi + 1) % path.size()
		return
	d = d.normalized()
	position += d * spd * dt
	rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), 1.0 - exp(-7.0 * dt))
	body.play("walk", spd / 1.5)


func _watch() -> void:
	_skip += 1
	if _skip % 4 != 0:
		return
	for r in Game.world.rides:
		if not is_instance_valid(r) or not r is Vehicle:
			continue
		var v: Vector3 = r.linear_velocity
		var s := v.length()
		if s < 2.5:
			continue
		var l: Vector3 = r.to_local(global_position)
		if absf(l.y) > 4.0:
			continue
		if absf(l.x) < r.size.x * 0.5 + 0.35 and absf(l.z) < r.size.z * 0.5 + 0.4:
			vel = v * 0.75 + Vector3.UP * clampf(s * 0.4, 3.0, 9.0)
			state = "fly"
			t = 0.0
			body.cur = ""
			body.play("knockback", 1.0)
			Snd.at("hurt", global_position, -2.0, 1.2)
			return
		var to: Vector3 = global_position - r.global_position
		to.y = 0
		var along := to.dot(v / s)
		if along > 0.0 and along < 3.0 + s * 0.75:
			var side := to - v / s * along
			if side.length() < r.size.x * 0.5 + 1.1:
				var a := side.normalized() if side.length() > 0.1 else v.cross(Vector3.UP).normalized()
				vel = a * 7.0
				rotation.y = atan2(-a.x, -a.z)
				if state != "script":
					state = "dodge"
				else:
					position += a * 2.0
				t = 0.0
				body.cur = ""
				body.play("roll" if body.ap.has_animation("roll") else "run", 1.3)
				if randf() < 0.5:
					say(YELLS[randi() % YELLS.size()], 2.0)
				return
