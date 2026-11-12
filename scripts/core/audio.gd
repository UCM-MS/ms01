extends Node
## Zvuky z jedného miesta: Audio.sfx("shot"), Audio.music("level").
## Chýbajúci súbor hru nezhodí, len sa neprehrá.

const SFX_PATH := "res://audio/sfx/%s.wav"
const MUSIC_PATH := "res://audio/music/%s.wav"
const VOICES := 10

var _voices: Array[AudioStreamPlayer] = []
var _next := 0
var _music: AudioStreamPlayer
var _track := ""
var _cache: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in VOICES:
		var voice := AudioStreamPlayer.new()
		voice.bus = &"Efekty"
		add_child(voice)
		_voices.append(voice)
	_music = AudioStreamPlayer.new()
	_music.bus = &"Hudba"
	_music.finished.connect(_music.play)
	add_child(_music)


func sfx(sound: String, pitch := 1.0) -> void:
	var stream := _load(SFX_PATH % sound)
	if stream == null:
		return
	var voice := _voices[_next]
	_next = (_next + 1) % VOICES
	voice.stream = stream
	voice.pitch_scale = pitch
	voice.play()


func music(track: String) -> void:
	if track == _track and _music.playing:
		return
	var stream := _load(MUSIC_PATH % track)
	if stream == null:
		return
	_track = track
	_music.stream = stream
	_music.play()


func stop_music() -> void:
	_track = ""
	_music.stop()


func _load(path: String) -> AudioStream:
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _cache[path]
