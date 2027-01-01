extends Node
## Звуки. ui() — в интерфейсе, at() — в точке мира, loop() — постоянный звук мотора.

var _s := {}
var _music: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music = AudioStreamPlayer.new()
	_music.volume_db = -14.0
	add_child(_music)


func stream(n: String) -> AudioStream:
	if not _s.has(n):
		var p := "res://assets/sfx/%s.wav" % n
		_s[n] = load(p) if ResourceLoader.exists(p) else null
	return _s[n]


func ui(n: String, db: float = 0.0, pitch: float = 1.0) -> void:
	var st := stream(n)
	if st == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = st
	p.volume_db = db
	p.pitch_scale = pitch
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func at(n: String, pos: Vector3, db: float = 0.0, pitch: float = 1.0) -> void:
	var st := stream(n)
	if st == null or Game.world == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = st
	p.volume_db = db
	p.pitch_scale = pitch * randf_range(0.93, 1.07)
	p.unit_size = 14.0
	p.max_distance = 260.0
	Game.world.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()


func loop(parent: Node3D, n: String, unit: float = 9.0) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	var st := stream(n)
	if st is AudioStreamWAV:
		var w := st as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(w.get_length() * w.mix_rate)
	p.stream = st
	p.unit_size = unit
	p.max_distance = 420.0
	p.volume_db = -80.0
	parent.add_child(p)
	return p


func music(n: String) -> void:
	var p := "res://assets/music/%s.ogg" % n
	if not Game.music_on or not ResourceLoader.exists(p):
		_music.stop()
		return
	var s: AudioStreamOggVorbis = load(p)
	s.loop = true
	if _music.stream != s or not _music.playing:
		_music.stream = s
		_music.play()
