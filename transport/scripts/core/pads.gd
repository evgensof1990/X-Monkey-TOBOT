extends Node
## Управление. Устройство: 0..N — джойстик, -1 и -2 — две половины клавиатуры.
## Для проверок есть «виртуальные» устройства: virt[dev] = {...}.

const KB1 := -1
const KB2 := -2
var virt := {}
var _cur := {}
var _prev := {}
var _empty := {"move": Vector2.ZERO, "look": Vector2.ZERO, "rt": 0.0, "lt": 0.0, "a": false, "b": false, "x": false, "y": false, "lb": false, "rb": false, "start": false, "back": false, "kb": false}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = -100


func devices() -> Array:
	var d: Array = Input.get_connected_joypads().duplicate()
	d.append_array([KB1, KB2])
	for v in virt:
		if not d.has(v):
			d.append(v)
	return d


static func title(dev: int) -> String:
	return "Клавиатура (WASD)" if dev == KB1 else ("Клавиатура (стрелки)" if dev == KB2 else "Джойстик %d" % (dev + 1))


func state(dev: int) -> Dictionary:
	return _cur.get(dev, _empty)


func just(dev: int, k: String) -> bool:
	return bool(state(dev).get(k, false)) and not bool(_prev.get(dev, _empty).get(k, false))


func rumble(dev: int, k: float) -> void:
	if dev >= 0 and k > 0.12:
		Input.start_joy_vibration(dev, minf(k, 1.0) * 0.6, minf(k, 1.0), 0.12 + k * 0.25)


func _physics_process(_dt: float) -> void:
	for d in devices():
		_prev[d] = _cur.get(d, _empty)
		_cur[d] = _read(d)


func _k(k: Key) -> bool:
	return Input.is_physical_key_pressed(k)


func _kl(k: Key, right: bool) -> bool:
	# Shift и Ctrl различаем: левые — первому игроку, правые — второму
	return _sides.get([k, right], false)


var _sides := {}


func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.physical_keycode in [KEY_SHIFT, KEY_CTRL]:
		_sides[[e.physical_keycode, e.location == KEY_LOCATION_RIGHT]] = e.pressed


func _stick(dev: int, ax: JoyAxis, ay: JoyAxis) -> Vector2:
	var v := Vector2(Input.get_joy_axis(dev, ax), Input.get_joy_axis(dev, ay))
	var l := v.length()
	return Vector2.ZERO if l < 0.16 else v / l * clampf((l - 0.16) / 0.8, 0.0, 1.0)


func _read(d: int) -> Dictionary:
	var s := _empty.duplicate()
	if virt.has(d):
		s.merge(virt[d], true)
		return s
	if d == KB1:
		s.move = Vector2(float(_k(KEY_D)) - float(_k(KEY_A)), float(_k(KEY_S)) - float(_k(KEY_W))).limit_length(1.0)
		s.look = Vector2(float(_k(KEY_H)) - float(_k(KEY_F)), float(_k(KEY_T)) - float(_k(KEY_G)))
		s.rt = float(_kl(KEY_SHIFT, false))
		s.lt = float(_kl(KEY_CTRL, false) or _k(KEY_Z))
		s.a = _k(KEY_SPACE)
		s.y = _k(KEY_E)
		s.x = _k(KEY_Q)
		s.b = _k(KEY_X)
		s.lb = _k(KEY_C)
		s.rb = _k(KEY_V)
		s.start = _k(KEY_ESCAPE)
		s.back = _k(KEY_TAB)
		s.kb = true
	elif d == KB2:
		s.move = Vector2(float(_k(KEY_RIGHT)) - float(_k(KEY_LEFT)), float(_k(KEY_DOWN)) - float(_k(KEY_UP))).limit_length(1.0)
		s.rt = float(_kl(KEY_SHIFT, true))
		s.lt = float(_kl(KEY_CTRL, true) or _k(KEY_APOSTROPHE))
		s.a = _k(KEY_SLASH) or _k(KEY_KP_0)
		s.y = _k(KEY_ENTER) or _k(KEY_KP_ENTER)
		s.x = _k(KEY_PERIOD) or _k(KEY_KP_1)
		s.b = _k(KEY_COMMA) or _k(KEY_KP_2)
		s.lb = _k(KEY_BRACKETLEFT) or _k(KEY_KP_4)
		s.rb = _k(KEY_BRACKETRIGHT) or _k(KEY_KP_5)
		s.back = _k(KEY_BACKSLASH)
		s.kb = true
	else:
		s.move = _stick(d, JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)
		for q in [[JOY_BUTTON_DPAD_LEFT, Vector2(-1, 0)], [JOY_BUTTON_DPAD_RIGHT, Vector2(1, 0)], [JOY_BUTTON_DPAD_UP, Vector2(0, -1)], [JOY_BUTTON_DPAD_DOWN, Vector2(0, 1)]]:
			if Input.is_joy_button_pressed(d, q[0]):
				s.move = (s.move + q[1]).limit_length(1.0)
		s.look = _stick(d, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
		s.rt = maxf(0.0, Input.get_joy_axis(d, JOY_AXIS_TRIGGER_RIGHT))
		s.lt = maxf(0.0, Input.get_joy_axis(d, JOY_AXIS_TRIGGER_LEFT))
		for q in [["a", JOY_BUTTON_A], ["b", JOY_BUTTON_B], ["x", JOY_BUTTON_X], ["y", JOY_BUTTON_Y], ["lb", JOY_BUTTON_LEFT_SHOULDER], ["rb", JOY_BUTTON_RIGHT_SHOULDER], ["start", JOY_BUTTON_START], ["back", JOY_BUTTON_BACK]]:
			s[q[0]] = Input.is_joy_button_pressed(d, q[1])
	return s


## Подсказка: на джойстике — буква кнопки, на клавиатуре — клавиша.
func key(dev: int, b: String) -> String:
	if dev == KB1:
		return {"y": "E", "x": "Q", "a": "Пробел", "b": "X", "rb": "V", "lb": "C", "rt": "Shift", "lt": "Ctrl"}.get(b, b)
	if dev == KB2:
		return {"y": "Enter", "x": ".", "a": "/", "b": ",", "rb": "]", "lb": "[", "rt": "прав. Shift", "lt": "прав. Ctrl"}.get(b, b)
	return b.to_upper()
