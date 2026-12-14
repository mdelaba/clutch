extends Node
## Autoload: fire-and-forget sound effects and the music loop.

var _pool: Array[AudioStreamPlayer] = []
var _streams := {}
var _music: AudioStreamPlayer
var muted := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_music = AudioStreamPlayer.new()
	_music.volume_db = -11.0
	add_child(_music)
	var m := "res://assets/audio/music.ogg"
	if ResourceLoader.exists(m):
		var st: AudioStream = load(m)
		if st is AudioStreamOggVorbis:
			(st as AudioStreamOggVorbis).loop = true
		_music.stream = st

func music(on: bool) -> void:
	if _music.stream == null:
		return
	if on and not _music.playing:
		_music.play()
	elif not on:
		_music.stop()

func play(n: String, vol: float = 0.0, pitch: float = 1.0) -> void:
	if muted:
		return
	if not _streams.has(n):
		var path := "res://assets/audio/%s.wav" % n
		_streams[n] = load(path) if ResourceLoader.exists(path) else null
	if _streams[n] == null:
		return
	for p in _pool:
		if not p.playing:
			p.stream = _streams[n]
			p.volume_db = vol - 4.0
			p.pitch_scale = pitch
			p.play()
			return

func set_muted(m: bool) -> void:
	muted = m
	AudioServer.set_bus_mute(0, m)
