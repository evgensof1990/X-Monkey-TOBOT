class_name Water
extends Node3D
## Вода. У каждого игрока своя копия поверхности (свой слой), потому что отражение
## в ней снимает вторая, зеркальная камера именно этого игрока.

static var t := 0.0
var surf: Array[MeshInstance3D] = []


## Высота волны — та же формула, что в water.gdshader.
static func level(x: float, z: float) -> float:
	var a := smoothstep(300.0, 420.0, z)
	if a <= 0.0:
		return Layout.WATER
	return Layout.WATER + a * (0.32 * sin(x * 0.055 + t * 1.1) * cos(z * 0.047 - t * 0.9) + 0.16 * sin(x * 0.13 - z * 0.11 + t * 1.7))


func build(players: int) -> void:
	# река и море: частая сетка у берега, дальше крупная
	var st := Kit.begin()
	_grid(st, Rect2(-800, 250, 1600, 400), 8.0)
	_grid(st, Rect2(-230, -800, 180, 1050), 60.0)
	_grid(st, Rect2(-3800, 650, 7600, 3200), 400.0)
	for s in [-1.0, 1.0]:
		_grid(st, Rect2(-3800 if s < 0 else 800, 250, 3000, 400), 400.0)
	var mesh := st.commit()
	for i in players:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/water.gdshader")
		m.set_shader_parameter("waves_n", Kit.tex("waves_n"))
		m.set_shader_parameter("noise_t", Kit.tex("noise"))
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = m
		mi.position.y = Layout.WATER
		mi.layers = 1 << (10 + i)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 2.0
		add_child(mi)
		surf.append(mi)


func _grid(st: SurfaceTool, r: Rect2, step: float) -> void:
	var nx := int(ceilf(r.size.x / step))
	var nz := int(ceilf(r.size.y / step))
	var sx := r.size.x / nx
	var sz := r.size.y / nz
	st.set_normal(Vector3.UP)
	for j in nz:
		for i in nx:
			var a := Vector3(r.position.x + i * sx, 0, r.position.y + j * sz)
			var b := a + Vector3(sx, 0, 0)
			var c := a + Vector3(sx, 0, sz)
			var d := a + Vector3(0, 0, sz)
			for v in [a, b, c, a, c, d]:
				st.add_vertex(v)


func _process(dt: float) -> void:
	t += dt
	for s in surf:
		(s.material_override as ShaderMaterial).set_shader_parameter("wave_t", t)
