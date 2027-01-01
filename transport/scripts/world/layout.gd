class_name Layout
## План мира: где дороги, река, море, рельсы, аэродром и порт. Одни и те же числа
## использует и рельеф, и шейдер земли, и движение машин.
## x — на восток, z — на юг (к морю), y — вверх. 1 единица = 1 метр.

const WATER := -2.6
const X0 := -800.0
const X1 := 800.0
const Z0 := -800.0
const Z1 := 640.0
const CELL := 4.0

const XS := [-70.0, 10.0, 90.0, 170.0, 250.0]          # улицы с севера на юг
const ZS := [-190.0, -110.0, -30.0, 50.0, 130.0, 210.0] # улицы с запада на восток
const HW := 7.0            # половина ширины городской улицы
const LANE := 2.3          # середина полосы от оси
const PARK := 5.6          # середина парковочного ряда от оси
const WALK := 3.6          # тротуар

## Дороги: x0, z0, x1, z1 (вдоль оси) и половина ширины отдельно.
const COUNTRY := [
	[-290.0, -30.0, -70.0, -30.0, 5.5], [-290.0, 130.0, -70.0, 130.0, 5.5],
	[-290.0, -460.0, -290.0, 130.0, 5.5], [-290.0, -460.0, 90.0, -460.0, 5.5],
	[90.0, -460.0, 90.0, -190.0, 5.5],
	[10.0, 210.0, 10.0, 262.0, 5.5], [170.0, 210.0, 170.0, 262.0, 5.5],
	[-335.0, 50.0, -290.0, 50.0, 5.5],
	[250.0, -110.0, 430.0, -110.0, 5.5], [430.0, -110.0, 430.0, 130.0, 5.5], [250.0, 130.0, 430.0, 130.0, 5.5],
]

## Железная дорога: скруглённый прямоугольник.
const RAIL := Rect2(-215.0, -250.0, 525.0, 486.0)
const RAIL_R := 60.0

## Взлётная полоса и перрон.
const RUNWAY := Rect2(-490.0, -360.0, 40.0, 590.0)
const APRON := Rect2(-450.0, -70.0, 118.0, 190.0)
## Причал порта.
const QUAY := Rect2(-40.0, 244.0, 270.0, 56.0)

static var _roads: Array = []
static var _noise: FastNoiseLite
static var _noise2: FastNoiseLite


static func roads() -> Array:
	if _roads.is_empty():
		for x in XS:
			_roads.append([x, ZS[0], x, ZS[-1], HW])
		for z in ZS:
			_roads.append([XS[0], z, XS[-1], z, HW])
		_roads.append_array(COUNTRY)
	return _roads


static func river_x(z: float) -> float:
	return -140.0 + 12.0 * sin(z * 0.011) + 5.0 * sin(z * 0.031 + 1.0)


## Расстояние до прямоугольника (0 внутри).
static func rect_d(r: Rect2, x: float, z: float) -> float:
	var dx := maxf(maxf(r.position.x - x, x - r.end.x), 0.0)
	var dz := maxf(maxf(r.position.y - z, z - r.end.y), 0.0)
	return sqrt(dx * dx + dz * dz)


## Расстояние до линии рельсов.
static func rail_d(x: float, z: float) -> float:
	var c := RAIL.get_center()
	var hx := RAIL.size.x * 0.5 - RAIL_R
	var hz := RAIL.size.y * 0.5 - RAIL_R
	var qx := absf(x - c.x) - hx
	var qz := absf(z - c.y) - hz
	return absf(Vector2(maxf(qx, 0.0), maxf(qz, 0.0)).length() + minf(maxf(qx, qz), 0.0) - RAIL_R)


static func road_d(x: float, z: float) -> float:
	var best := 1e9
	for r in roads():
		var dx := maxf(maxf(r[0] - x, x - r[2]), 0.0)
		var dz := maxf(maxf(r[1] - z, z - r[3]), 0.0)
		best = minf(best, sqrt(dx * dx + dz * dz) - r[4])
	return best


static func in_city(x: float, z: float, pad: float = 0.0) -> bool:
	return x > XS[0] - pad and x < XS[-1] + pad and z > ZS[0] - pad and z < ZS[-1] + pad


## Расстояние до всего, что построено (там земля ровная).
static func built_d(x: float, z: float) -> float:
	var d := road_d(x, z)
	d = minf(d, rail_d(x, z) - 4.0)
	d = minf(d, rect_d(RUNWAY, x, z))
	d = minf(d, rect_d(APRON, x, z))
	d = minf(d, rect_d(QUAY, x, z))
	d = minf(d, rect_d(Rect2(XS[0] - 14, -258, XS[-1] - XS[0] + 28, 500), x, z))
	return maxf(d, 0.0)


static func coast_z(x: float) -> float:
	return 292.0 + 10.0 * sin(x * 0.013) + 6.0 * sin(x * 0.041)


static func height(x: float, z: float) -> float:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.seed = 5
		_noise.frequency = 0.0055
		_noise.fractal_octaves = 5
		_noise2 = FastNoiseLite.new()
		_noise2.seed = 11
		_noise2.frequency = 0.018
		_noise2.fractal_octaves = 3
	var b := built_d(x, z)
	var h := 0.0
	# холмы в стороне от дорог
	var roll := smoothstep(6.0, 90.0, b)
	h += roll * (3.2 * _noise2.get_noise_2d(x, z) + 1.0)
	# горы по краям карты
	var m := maxf(maxf(smoothstep(-500.0, -760.0, z), smoothstep(470.0, 720.0, x)), smoothstep(-560.0, -760.0, x) * 0.8)
	m *= smoothstep(330.0, 180.0, z)
	if m > 0.0:
		var n := 0.55 + 0.75 * _noise.get_noise_2d(x, z)
		h += m * (20.0 + 105.0 * n * n)
	# река
	if z < 320.0:
		var rd := absf(x - river_x(z))
		var w := 23.0 + 4.0 * sin(z * 0.02)
		var k := 1.0 - smoothstep(w - 12.0, w + 12.0, rd)
		if k > 0.0:
			h = lerpf(h, -9.5, k)
	# море: у причала стенка, в остальных местах пляж
	var sea := 0.0
	if x > QUAY.position.x - 1 and x < QUAY.end.x + 1:
		sea = 1.0 if z > QUAY.end.y + 0.5 else 0.0
		if sea > 0.0:
			h = -13.0 - 3.0 * smoothstep(300.0, 420.0, z)
	else:
		var c := coast_z(x)
		var side := minf(absf(x - QUAY.position.x), absf(x - QUAY.end.x))
		c = lerpf(302.0, c, smoothstep(0.0, 40.0, side))
		var t := smoothstep(c - 34.0, c + 46.0, z)
		if t > 0.0:
			h = lerpf(minf(h, 6.0), -15.0, t) + 0.0
	return h


static func rail_curve() -> Curve3D:
	var c := Curve3D.new()
	c.bake_interval = 1.0
	var r := RAIL
	var k := RAIL_R * 0.5523
	var R := RAIL_R
	var y := 0.0
	var a := r.position
	var b := r.end
	# по часовой стрелке, если смотреть сверху, начиная с северной стороны
	c.add_point(Vector3(a.x + R, y, a.y), Vector3(-k, 0, 0), Vector3.ZERO)
	c.add_point(Vector3(b.x - R, y, a.y), Vector3.ZERO, Vector3(k, 0, 0))
	c.add_point(Vector3(b.x, y, a.y + R), Vector3(0, 0, -k), Vector3.ZERO)
	c.add_point(Vector3(b.x, y, b.y - R), Vector3.ZERO, Vector3(0, 0, k))
	c.add_point(Vector3(b.x - R, y, b.y), Vector3(k, 0, 0), Vector3.ZERO)
	c.add_point(Vector3(a.x + R, y, b.y), Vector3.ZERO, Vector3(-k, 0, 0))
	c.add_point(Vector3(a.x, y, b.y - R), Vector3(0, 0, k), Vector3.ZERO)
	c.add_point(Vector3(a.x, y, a.y + R), Vector3.ZERO, Vector3(0, 0, -k))
	c.add_point(Vector3(a.x + R, y, a.y), Vector3(-k, 0, 0), Vector3.ZERO)
	return c


## Переезды: где дорога пересекает рельсы. [точка, дорога идёт вдоль z]
static func crossings() -> Array:
	return [[Vector3(-215, 0, -30), false], [Vector3(-215, 0, 130), false], [Vector3(90, 0, -250), true],
		[Vector3(310, 0, -110), false], [Vector3(310, 0, 130), false], [Vector3(10, 0, 236), true], [Vector3(170, 0, 236), true]]


## Мосты через реку: [z, половина ширины, рельсовый]
static func bridges() -> Array:
	return [[-460.0, 6.5, false], [-250.0, 3.2, true], [-30.0, 6.5, false], [130.0, 6.5, false], [236.0, 3.2, true]]
