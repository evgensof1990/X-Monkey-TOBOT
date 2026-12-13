class_name MagmaBoss
extends BossMonkey
## Лавовый Владыка — босс третьего уровня, огромная обезьяна из лавы и магмы.
## Умеет всё, что Король Мартышек (удар кулаками, прыжок с ударной волной, таран),
## и ещё два огненных приёма:
## * «Извержение» — ревёт, и из пола под героями бьют лавовые гейзеры;
## * «Метеоритный дождь» — поднимает руки, с неба падают раскалённые камни.
## На 66% и 33% здоровья зовёт угольных мартышек.

var _fired := 0
var _spots: Array = []


func setup(_k: String) -> void:
	super.setup(_k)
	kind = "magmaboss"
	size = 2.7
	max_hp = 820.0 * float(Game.diff().boss_hp)
	if Game.players.size() > 1:
		max_hp *= 1.0 + 0.4 * (Game.players.size() - 1)
	hp = max_hp
	dmg = 17.0
	points = 8000
	summon_kind = "ember"
	trail_color = Color("ff6a10")


func _pick_move() -> String:
	var dx := absf(target.global_position.x - global_position.x)
	if dx < reach + 0.3 and absf(target.global_position.z - global_position.z) < 1.2 and randf() < 0.6:
		return "slam"
	var r := randf()
	if r < 0.28:
		return "eruption"
	if r < 0.52:
		return "meteors"
	if r < 0.76:
		return "stomp"
	return "charge"


func _start(m: String) -> void:
	if m in ["eruption", "meteors"]:
		move = m
		_hit_done = false
		_fired = 0
		vel = Vector3.ZERO
		set_state(S.SPECIAL)
		_spots.clear()
		if m == "eruption":
			Sfx.play("roar", 0.0)
			Fx.text(level, global_position + Vector3(0, 5.2, 0), "ИЗВЕРЖЕНИЕ!", Color("ff7a1a"), 90, 1.2)
			# по гейзеру под каждым героем и ещё несколько рядом
			for h in level.heroes:
				if not h.out:
					_spots.append(h.global_position)
			for i in 4:
				_spots.append(Vector3(level.cam_x + randf_range(-7.0, 7.0), 0, randf_range(-Stage.PLAY_Z + 0.5, Stage.PLAY_Z - 0.5)))
		else:
			Sfx.play("roar", 0.1, -3.0)
			Fx.text(level, global_position + Vector3(0, 5.2, 0), "МЕТЕОРИТЫ!", Color("ffb020"), 90, 1.2)
			for h in level.heroes:
				if not h.out:
					_spots.append(h.global_position + h.vel * 0.8)
			for i in 6:
				_spots.append(Vector3(level.cam_x + randf_range(-7.5, 7.5), 0, randf_range(-Stage.PLAY_Z + 0.5, Stage.PLAY_Z - 0.5)))
			_spots.shuffle()
		return
	super._start(m)


func _special(dt: float) -> void:
	var t := state_t
	match move:
		"eruption":
			vel = Vector3.ZERO
			# гейзеры выстреливают один за другим
			while _fired < _spots.size() and t > 0.5 + _fired * 0.22:
				LavaHazard.spawn(level, "geyser", _spots[_fired], {"warn": 1.0, "radius": 1.3, "dmg": dmg * 0.8})
				_fired += 1
			if t > 0.6 and int(t * 10) % 3 == 0:
				Fx.particles(level, global_position + Vector3(0, 3.0, 0), Color("ff7a1a"), 3, 6.0, 0.6, 0.15)
			if t > 2.6:
				_end_move()
		"meteors":
			vel = Vector3.ZERO
			while _fired < _spots.size() and t > 0.6 + _fired * 0.3:
				var p: Vector3 = _spots[_fired]
				p.x = clampf(p.x, level.cam_x - 7.5, level.cam_x + 7.5)
				p.z = clampf(p.z, -Stage.PLAY_Z + 0.4, Stage.PLAY_Z - 0.4)
				LavaHazard.spawn(level, "meteor", p, {"from": p + Vector3(randf_range(-6.0, 6.0), 16.0, -6.0),
					"flight": 1.2, "radius": 1.6, "dmg": dmg * 0.9})
				_fired += 1
			if t > 0.6 + _spots.size() * 0.3 + 1.0:
				_end_move()
		_:
			super._special(dt)


func pose_name() -> String:
	if state == S.SPECIAL:
		match move:
			"eruption":
				return "windup" if state_t < 0.5 else "slam"
			"meteors":
				return "cheer"
	return super.pose_name()
