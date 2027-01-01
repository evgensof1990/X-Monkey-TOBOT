class_name CarOwner
extends Citizen
## Хозяин машины. Сидит дома, пока с его машиной всё в порядке. Если её угнали, разбили
## или подменили — выходит, идёт к месту и бурно удивляется.

var car: Vehicle
var spot: Transform3D
var door := Vector3.ZERO
var culprit: Player = null
var phase := "home"          # home, wait, come, react, back
var verdict := ""
var car_color := ""
var car_title := ""
const NAMES := {"#": "красная"}


func setup(c: Vehicle, d: Vector3) -> void:
	car = c
	spot = c.global_transform
	door = d
	c.owner_ped = self
	car_title = c.title
	state = "script"
	visible = false
	position = door


func _at_spot() -> Vehicle:
	var best: Vehicle = null
	var bd := 5.5
	for r in Game.world.rides:
		if r is Car and is_instance_valid(r) and r.carrier == null:
			var d: float = r.global_position.distance_to(spot.origin)
			if d < bd:
				bd = d
				best = r
	return best


func check() -> void:
	# раз в секунду спрашивает игра: не пора ли выйти?
	if phase != "home":
		return
	var gone := not is_instance_valid(car) or car.global_position.distance_to(spot.origin) > 6.0
	var bad := is_instance_valid(car) and not gone and car.damage > 12.0
	if not gone and not bad:
		return
	if is_instance_valid(car) and car.last_driver is Player:
		culprit = car.last_driver
	elif gone or bad:
		culprit = null
	phase = "wait"
	t = 0.0


func script_step(dt: float) -> void:
	match phase:
		"wait":
			# даём время спокойно совершить подмену
			var s := _at_spot()
			if s != null and s.driver != null:
				t = minf(t, 8.0)
			if t > (16.0 if s != null else 26.0):
				phase = "come"
				t = 0.0
				position = door
				visible = true
				Game.world.show_owner(self)
		"come":
			if _walk_to(spot.origin + Vector3(0, 0, signf(door.z - spot.origin.z) * 2.3), 2.0, dt) or t > 20.0:
				_judge()
		"react":
			if t > 7.5:
				phase = "back"
				t = 0.0
		"back":
			if _walk_to(door, 2.4, dt) or t > 20.0:
				visible = false
				phase = "gone"
				t = 0.0
		"gone":
			if t > 30.0 and Game.world.nobody_near(spot.origin, 75.0):
				_reset()


func _walk_to(p: Vector3, v: float, dt: float) -> bool:
	var d := p - position
	d.y = 0
	if d.length() < 0.3:
		return true
	d = d.normalized()
	position += d * v * dt
	rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), 1.0 - exp(-7.0 * dt))
	body.play("walk", v / 1.5)
	return false


func _face(p: Vector3) -> void:
	var d := p - position
	rotation.y = atan2(-d.x, -d.z)


func _judge() -> void:
	phase = "react"
	t = 0.0
	_face(spot.origin)
	body.cur = ""
	var s := _at_spot()
	if s == null:
		verdict = "stolen"
		say("Где моя машина?!\nОна же стояла прямо здесь!", 7.0)
		body.play("scratch", 1.0)
		if culprit:
			Game.world.prank(culprit, "steal")
	elif s != car:
		if s.damage > 30.0:
			verdict = "swap"
			say(["Это… моя машина?!\nПочему она развалилась?!", "Я отошёл на минуту!\nЧто с ней случилось?!", "Колесо… крыша…\nОна же была новая!"][randi() % 3], 7.0)
			body.play("hithead" if randf() < 0.5 else "hurt", 0.8)
			get_tree().create_timer(1.4).timeout.connect(func(): body.play("scratch"))
			var who: Player = s.last_driver if s.last_driver is Player else culprit
			if who:
				Game.world.prank(who, "swap")
				if who != culprit and culprit:
					Game.world.prank(culprit, "swap")
		else:
			verdict = "clean"
			say("Хм… Вроде утром\nона выглядела по-другому…", 7.0)
			body.play("scratch")
			var who2: Player = s.last_driver if s.last_driver is Player else culprit
			if who2:
				Game.world.prank(who2, "clean")
		s.owner_ped = null
	elif s.damage > 12.0:
		verdict = "broken"
		say("КТО РАЗБИЛ МОЮ МАШИНУ?!", 7.0)
		body.play("hurt", 0.8)
		get_tree().create_timer(1.4).timeout.connect(func(): body.play("scratch"))
	else:
		verdict = "fine"
		say("Фух, на месте.\nПоказалось.", 5.0)
		body.play("cheer")
	if verdict != "fine":
		Snd.at("monkey", global_position, 3.0)


func _reset() -> void:
	# пока никто не видит, на месте появляется новая машина
	for r in Game.world.rides.duplicate():
		if r is Car and is_instance_valid(r) and r.driver == null and r.carrier == null and not r.has_meta("ai") and r.global_position.distance_to(spot.origin) < 6.0:
			Game.world.remove_ride(r)
	car = Game.world.add_car(Game.world.random_kind(), spot)
	car.owner_ped = self
	car_title = car.title
	culprit = null
	phase = "home"
