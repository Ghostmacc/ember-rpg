extends Node
## Mission 004: game-feel SFX. Identity sounds live here; procedural fallbacks if files missing.

const PATHS := {
	"hit": "res://assets/audio/sfx_hit.wav",
	"kill": "res://assets/audio/sfx_kill.wav",
	"level_up": "res://assets/audio/sfx_level_up.wav",
	"quest_done": "res://assets/audio/sfx_quest_done.wav",
	"swing": "res://assets/audio/sfx_swing.wav",
	"bow": "res://assets/audio/sfx_bow.wav",
}

var _pool: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}


func _ready() -> void:
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_pool.append(p)
	for key in PATHS.keys():
		var path: String = PATHS[key]
		if ResourceLoader.exists(path):
			_streams[key] = load(path)


func play(kind: String, pitch_scale: float = 1.0, volume_db: float = 0.0) -> void:
	var stream: AudioStream = _streams.get(kind) as AudioStream
	if stream == null:
		return
	for p in _pool:
		if not p.playing:
			p.stream = stream
			p.pitch_scale = clampf(pitch_scale, 0.85, 1.15)
			p.volume_db = volume_db
			p.play()
			return
	# All busy — steal first.
	_pool[0].stream = stream
	_pool[0].pitch_scale = pitch_scale
	_pool[0].volume_db = volume_db
	_pool[0].play()


func has_stream(kind: String) -> bool:
	return _streams.has(kind) and _streams[kind] != null
