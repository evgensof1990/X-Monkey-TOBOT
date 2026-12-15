extends Node
## Звуки и музыка. Звуки: res://assets/sfx/ (tools/make_sounds.py), музыка: res://assets/music/ (tools/make_music.py).

const NAMES := ["punch", "punch2", "kick", "hit", "jump", "land", "transform", "engine",
	"super", "energy", "whoosh", "boom", "ko", "monkey", "roar", "select", "confirm",
	"hurt", "win", "tickle", "spawn", "skid",
	"blaster", "rocket", "laser", "plasma", "freeze", "bubble", "sonic", "zap", "powerup", "coin", "horn",
	"splash", "sonar", "alarm", "assemble"]

var _streams := {}
var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _music: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in NAMES:
		var path := "res://assets/sfx/%s.wav" % n
		if ResourceLoader.exists(path):
			_streams[n] = load(path)
	for i in 12:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_music = AudioStreamPlayer.new()
	_music.volume_db = -7.0
	add_child(_music)
	_music.finished.connect(func(): if Game.music_on: _music.play())


func play(sound: String, pitch_var: float = 0.08, volume_db: float = 0.0) -> void:
	if not Game.sound_on or not _streams.has(sound):
		return
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = _streams[sound]
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.volume_db = volume_db
	p.play()


func music(track: String) -> void:
	# Музыка лежит в res://assets/music/ (её создаёт tools/make_music.py).
	var path := "res://assets/music/%s.ogg" % track
	if not Game.music_on or not ResourceLoader.exists(path):
		_music.stop()
		return
	var s: AudioStream = load(path)
	if _music.stream == s and _music.playing:
		return
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true  # дорожки сделаны бесшовными
	_music.stream = s
	_music.play()


func stop_music() -> void:
	_music.stop()
