extends Node
## Sound effects and music (autoload "Sfx").

const VOL := {"ui": -10.0, "step_soft": -14.0, "step_stone": -14.0, "swing": -6.0, "coin": -8.0}
var _clips := {}
var _pool: Array = []
var _next := 0
var _music: AudioStreamPlayer
var _track := ""
var mute := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_music = AudioStreamPlayer.new()
	_music.volume_db = -14.0
	add_child(_music)

func _variants(nm: String) -> Array:
	if not _clips.has(nm):
		var list := []
		for i in range(1, 8):
			var path := "res://assets/audio/sfx/%s_%d.wav" % [nm, i]
			if not ResourceLoader.exists(path):
				break
			list.append(load(path))
		_clips[nm] = list
	return _clips[nm]

func play(nm: String, pitch := 1.0, db := 0.0) -> void:
	if mute or not Save.opts.get("sound", true):
		return
	var list := _variants(nm)
	if list.is_empty():
		return
	var p: AudioStreamPlayer = _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = list[randi() % list.size()]
	p.pitch_scale = pitch * randf_range(0.96, 1.04)
	p.volume_db = float(VOL.get(nm, -4.0)) + db
	p.play()

func music(nm: String) -> void:
	if nm == _track:
		return
	_track = nm
	_music.stop()
	if mute or nm == "" or not Save.opts.get("music", true):
		return
	for ext in ["ogg", "mp3"]:
		var path := "res://assets/audio/music/%s.%s" % [nm, ext]
		if ResourceLoader.exists(path):
			var s: AudioStream = load(path)
			if s is AudioStreamOggVorbis:
				(s as AudioStreamOggVorbis).loop = true
			elif s is AudioStreamMP3:
				(s as AudioStreamMP3).loop = true
			_music.stream = s
			_music.play()
			return
