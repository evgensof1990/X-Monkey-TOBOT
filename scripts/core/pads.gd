extends Node
## Управление: джойстики Xbox и две раскладки клавиатуры.
## Устройство — это число: -1 клавиатура 1, -2 клавиатура 2, 0..N номер джойстика.
##
## Джойстик Xbox:  A — прыжок, X — удар, B — превращение в машину,
##                 Y (или RB) — суперудар, LB — соединиться в большого тобота, Start — пауза.
## Клавиатура 1:   WASD — ходьба, J — удар, K или Пробел — прыжок,
##                 L — машина, I — суперудар, O — соединение, Enter/Esc — пауза.
## Клавиатура 2:   Стрелки, Num1/, — удар, Num2/. — прыжок,
##                 Num3// — машина, Num5/; — суперудар, Num6/' — соединение, NumEnter — пауза.
##
## Раунды 6 и 7 (оружие): RT / U / Num4 — выстрел, RB / Q / Num7 — сменить оружие
## (суперудар там только на Y / I / Num5). Тобот Твинс: Back (View) / P / Num9 — сменить брата.

const KB1 := -1
const KB2 := -2
const NONE := -999
const DEADZONE := 0.3

## Виртуальные нажатия для автотеста/демо: device -> {action: bool, "move": Vector2}
var virtual := {}

var _prev := {}
var _cur := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = -100


func devices() -> Array:
	var d: Array = [KB1, KB2]
	for j in Input.get_connected_joypads():
		d.append(j)
	for v in virtual.keys():
		if not d.has(v):
			d.append(v)
	return d


static func device_name(dev: int) -> String:
	if dev == KB1:
		return "Клавиатура 1"
	if dev == KB2:
		return "Клавиатура 2"
	return "Джойстик %d" % (dev + 1)


func _physics_process(_dt: float) -> void:
	for dev in devices():
		_prev[dev] = _cur.get(dev, {})
		_cur[dev] = _read(dev)


func get_move(dev: int) -> Vector2:
	if virtual.has(dev):
		return virtual[dev].get("move", Vector2.ZERO)
	var v := Vector2.ZERO
	if dev == KB1:
		v.x = float(_k(KEY_D)) - float(_k(KEY_A))
		v.y = float(_k(KEY_S)) - float(_k(KEY_W))
	elif dev == KB2:
		v.x = float(_k(KEY_RIGHT)) - float(_k(KEY_LEFT))
		v.y = float(_k(KEY_DOWN)) - float(_k(KEY_UP))
	else:
		v = Vector2(Input.get_joy_axis(dev, JOY_AXIS_LEFT_X), Input.get_joy_axis(dev, JOY_AXIS_LEFT_Y))
		if v.length() < DEADZONE:
			v = Vector2.ZERO
		if Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_LEFT):
			v.x = -1.0
		if Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_RIGHT):
			v.x = 1.0
		if Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_UP):
			v.y = -1.0
		if Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_DOWN):
			v.y = 1.0
	return v.limit_length(1.0)


func held(dev: int, action: String) -> bool:
	return bool(_cur.get(dev, {}).get(action, false))


func just(dev: int, action: String) -> bool:
	return held(dev, action) and not bool(_prev.get(dev, {}).get(action, false))


## Первое устройство, на котором только что нажали действие, иначе NONE.
func any_just(action: String) -> int:
	for dev in devices():
		if just(dev, action):
			return dev
	return NONE


func _k(key: Key) -> bool:
	return Input.is_physical_key_pressed(key)


func _j(dev: int, b: JoyButton) -> bool:
	return Input.is_joy_button_pressed(dev, b)


func _read(dev: int) -> Dictionary:
	var s := {}
	var mv := get_move(dev)
	s["left"] = mv.x < -0.5
	s["right"] = mv.x > 0.5
	s["up"] = mv.y < -0.5
	s["down"] = mv.y > 0.5
	if virtual.has(dev):
		for a in ["attack", "jump", "dash", "super", "combine", "start", "back", "fire", "weapon", "swap"]:
			s[a] = bool(virtual[dev].get(a, false))
		s["super_y"] = s["super"]
	elif dev == KB1:
		s["attack"] = _k(KEY_J) or _k(KEY_F)
		s["jump"] = _k(KEY_K) or _k(KEY_SPACE)
		s["dash"] = _k(KEY_L) or _k(KEY_G)
		s["super"] = _k(KEY_I) or _k(KEY_H)
		s["super_y"] = s["super"]
		s["combine"] = _k(KEY_O)
		s["fire"] = _k(KEY_U)
		s["weapon"] = _k(KEY_Q)
		s["swap"] = _k(KEY_P)
		s["start"] = _k(KEY_ENTER) or _k(KEY_ESCAPE)
		s["back"] = _k(KEY_ESCAPE) or _k(KEY_BACKSPACE)
	elif dev == KB2:
		s["attack"] = _k(KEY_KP_1) or _k(KEY_COMMA)
		s["jump"] = _k(KEY_KP_2) or _k(KEY_PERIOD)
		s["dash"] = _k(KEY_KP_3) or _k(KEY_SLASH)
		s["super"] = _k(KEY_KP_5) or _k(KEY_SEMICOLON)
		s["super_y"] = s["super"]
		s["combine"] = _k(KEY_KP_6) or _k(KEY_APOSTROPHE)
		s["fire"] = _k(KEY_KP_4) or _k(KEY_BRACKETRIGHT)
		s["weapon"] = _k(KEY_KP_7) or _k(KEY_BRACKETLEFT)
		s["swap"] = _k(KEY_KP_9) or _k(KEY_BACKSLASH)
		s["start"] = _k(KEY_KP_ENTER)
		s["back"] = _k(KEY_KP_0)
	else:
		s["attack"] = _j(dev, JOY_BUTTON_X)
		s["jump"] = _j(dev, JOY_BUTTON_A)
		s["dash"] = _j(dev, JOY_BUTTON_B)
		s["combine"] = _j(dev, JOY_BUTTON_LEFT_SHOULDER) or Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_LEFT) > 0.6
		s["super"] = _j(dev, JOY_BUTTON_Y) or _j(dev, JOY_BUTTON_RIGHT_SHOULDER) \
			or Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_RIGHT) > 0.6
		s["super_y"] = _j(dev, JOY_BUTTON_Y)
		s["fire"] = Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_RIGHT) > 0.6
		s["weapon"] = _j(dev, JOY_BUTTON_RIGHT_SHOULDER)
		s["swap"] = _j(dev, JOY_BUTTON_BACK)
		s["start"] = _j(dev, JOY_BUTTON_START)
		s["back"] = _j(dev, JOY_BUTTON_B) or _j(dev, JOY_BUTTON_BACK)
	# «Подтвердить» в меню: A на джойстике, Enter/удар/прыжок на клавиатуре.
	if dev >= 0 and not virtual.has(dev):
		s["confirm"] = _j(dev, JOY_BUTTON_A) or s["start"]
	else:
		s["confirm"] = s["attack"] or s["jump"] or s["start"]
	return s
