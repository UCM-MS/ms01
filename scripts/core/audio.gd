extends Node
## Zvuky z jedného miesta: Audio.sfx("shot"), Audio.music("section_1").
## Chýbajúci súbor hru nezhodí, len sa neprehrá.

const SFX_PATH := "res://audio/sfx/%s.wav"
const MUSIC_PATH := "res://audio/music/%s.ogg"
const VOICES := 10
const MUSIC_FADE := 0.65
const STING_FADE := 0.25
const QUIET := 0.001

var _voices: Array[AudioStreamPlayer] = []
var _next := 0
var _music := AudioStreamPlayer.new()
var _outgoing := AudioStreamPlayer.new()
var _music_fade: Tween
var _track := ""
var _cache: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in VOICES:
		var voice := AudioStreamPlayer.new()
		voice.bus = &"Efekty"
		add_child(voice)
		_voices.append(voice)
	for player in [_music, _outgoing]:
		player.bus = &"Hudba"
		add_child(player)


func sfx(sound: String, pitch := 1.0) -> void:
	var stream := _load(SFX_PATH % sound)
	if stream == null:
		return
	var voice := _voices[_next]
	_next = (_next + 1) % VOICES
	voice.stream = stream
	voice.pitch_scale = pitch
	voice.play()


func music(track: String, looped := true) -> void:
	if track == _track and _music.playing:
		return
	var stream := _load(MUSIC_PATH % track) as AudioStreamOggVorbis
	if stream == null:
		return
	if _music_fade != null:
		_music_fade.kill()

	# Druhý prehrávač nechá odchádzajúcu skladbu dohrať počas prechodu.
	var previous := _music
	_music = _outgoing
	_outgoing = previous
	_music.stop()
	_track = track
	stream.loop = looped
	_music.stream = stream
	_music.volume_linear = QUIET if looped and _outgoing.playing else 1.0
	_music.play()

	if _outgoing.playing:
		_music_fade = create_tween().set_parallel().set_ignore_time_scale(true)
		_music_fade.tween_property(_outgoing, "volume_linear", QUIET, MUSIC_FADE if looped else STING_FADE)
		if looped:
			_music_fade.tween_property(_music, "volume_linear", 1.0, MUSIC_FADE)
		_music_fade.chain().tween_callback(_outgoing.stop)


func result_music(won: bool) -> void:
	music("victory" if won else "game_over", false)


func _load(path: String) -> AudioStream:
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _cache[path]
