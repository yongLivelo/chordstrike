extends Node
## Plays every sound by name, and the music, whose layers build up with the combo. A boss has music of its own.

const BPM: float = 112.0
const SILENT_DB: float = -60.0
const FADE_DB_PER_SECOND: float = 50.0
## Each song has all the layers. The second one is the song that the story looks for.
const SONGS: Array[String] = ["music", "lost"]
const USUAL_SONG: int = 0
const LOST_SONG: int = 1
## Combo at which each music layer joins in. All layers have the same length and stay in sync.
const LAYERS: Dictionary = {
	"base": 0,
	"drums": 5,
	"lead": 15,
}
## A boss has drums that never stop, and a loop for every phrase and the last chord, each fuller than the one before.
## All of them are as long as the drums and fit to the notes of their phrase. tools/make_audio.py arranges them.
## With another tempo comes another set of them: the name of the piece, the first phrase of the set, and which one.
const BOSS_MUSIC: String = "res://assets/audio/bosses/%s_%d_%s.ogg"
## A loop comes in from here, so that it is there before the boss knocks again.
const BOSS_ENTRY_DB: float = -25.0
## This near to a beat, before or after it, a note counts as played on it.
const BEAT_WINDOW: float = 0.085

var sounds: Dictionary = {}
var music: AudioStreamSynchronized = AudioStreamSynchronized.new()
var music_player: AudioStreamPlayer = AudioStreamPlayer.new()
var boss_player: AudioStreamPlayer = AudioStreamPlayer.new()
var sound_player: AudioStreamPlayer = AudioStreamPlayer.new()
var intensity: int = 0
## How many of the layers may play at all. The story gives them back one by one.
var allowed_layers: int = LAYERS.size()
var song: int = USUAL_SONG
## The music of a boss plays instead of the layers, with so many seconds from beat to beat.
var is_boss: bool = false
var boss_beat: float = 1.0
## Which of its loops plays, and how much quieter it is right now. The drums always stay as they are.
var boss_phrase: int = 0
## The first phrase of the set that plays.
var boss_first: int = 0
var boss_hush_db: float = 0.0
## With one, only the drums of the song play, that much faster: the notes of the other layers would get out of tune.
var tempo: float = 0.0
## Off in the tests, where nobody hears a beat.
var counts_beats: bool = true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for folder in ["notes/", "sfx/"]:
		for file in ResourceLoader.list_directory("res://assets/audio/" + folder):
			sounds[folder + file.get_basename()] = load("res://assets/audio/" + folder + file)

	var names: Array = []
	for title in SONGS:
		names += LAYERS.keys().map(func(layer: String) -> String: return "%s_%s" % [title, layer])
	music.stream_count = names.size()
	for i in names.size():
		var layer: AudioStreamOggVorbis = load("res://assets/audio/music/%s.ogg" % names[i])
		layer.loop = true
		music.set_sync_stream(i, layer)
		music.set_sync_stream_volume(i, _get_layer_target(i))
	music_player.stream = music
	music_player.bus = &"Music"
	add_child(music_player)
	music_player.play()
	boss_player.bus = &"Music"
	add_child(boss_player)

	sound_player.stream = AudioStreamPolyphonic.new()
	sound_player.bus = &"SFX"
	add_child(sound_player)
	sound_player.play()


func _process(delta: float) -> void:
	_fade(music, _get_layer_target, delta)
	if boss_player.playing and _fade(boss_player.stream, _get_boss_target, delta) == SILENT_DB:
		boss_player.stop()


## Every stream of it a bit closer to where it should be. Returns how loud the loudest is.
func _fade(streams: AudioStreamSynchronized, get_target: Callable, delta: float) -> float:
	var loudest: float = SILENT_DB
	for i in streams.stream_count:
		var volume: float = move_toward(streams.get_sync_stream_volume(i), get_target.call(i), FADE_DB_PER_SECOND * delta)
		streams.set_sync_stream_volume(i, volume)
		loudest = maxf(loudest, volume)
	return loudest


func _get_layer_target(index: int) -> float:
	if is_boss or index / LAYERS.size() != song:
		return SILENT_DB
	var layer: int = index % LAYERS.size()
	if tempo:
		return 0.0 if LAYERS.keys()[layer] == "drums" else SILENT_DB
	return 0.0 if layer < allowed_layers and intensity >= LAYERS.values()[layer] else SILENT_DB


## The drums are the first stream, then come the loops.
func _get_boss_target(index: int) -> float:
	if not is_boss:
		return SILENT_DB
	return 0.0 if index == 0 else boss_hush_db if index == _get_boss_loop() else SILENT_DB


func _get_boss_loop() -> int:
	return boss_phrase - boss_first + 1 if boss_phrase >= 0 else boss_player.stream.stream_count - 1


## Names are paths inside assets/audio, like "sfx/damage" or "notes/cs".
func play(sound: String, pitch: float = 1.0, volume_db: float = 0.0) -> void:
	var playback: AudioStreamPlaybackPolyphonic = sound_player.get_stream_playback()
	playback.play_stream(sounds[sound], 0.0, volume_db, pitch)


## For everything from beat to beat, compared to the usual. Without one the other layers come back.
func set_tempo(new_tempo: float = 0.0) -> void:
	tempo = new_tempo
	music_player.pitch_scale = tempo if tempo else 1.0


## The music of a boss, see bosses.gd, from one of its phrases on. It begins with the drums. Without a piece the usual music comes back.
func set_boss(piece: Dictionary = {}, first: int = 0) -> void:
	set_tempo()
	is_boss = not piece.is_empty()
	if not is_boss:
		return
	boss_beat = piece.beat
	boss_first = first
	boss_phrase = first
	boss_hush_db = 0.0
	var names: Array = ["drums"]
	while ResourceLoader.exists(BOSS_MUSIC % [piece.music, first, first + names.size() - 1]):
		names.append(first + names.size() - 1)
	if ResourceLoader.exists(BOSS_MUSIC % [piece.music, first, "end"]):
		names.append("end")
	var streams: AudioStreamSynchronized = AudioStreamSynchronized.new()
	streams.stream_count = names.size()
	for i in names.size():
		var stream: AudioStreamOggVorbis = load(BOSS_MUSIC % [piece.music, first, names[i]])
		stream.loop = true
		streams.set_sync_stream(i, stream)
		streams.set_sync_stream_volume(i, SILENT_DB if i else 0.0)
	boss_player.stream = streams
	boss_player.play()


## Which phrase the boss is at, -1 for the last chord, and how much its own loop steps back behind what is played.
func set_boss_phrase(phrase: int, hush_db: float = 0.0) -> void:
	boss_hush_db = hush_db
	if phrase != boss_phrase:
		boss_phrase = phrase
		if is_boss:
			(boss_player.stream as AudioStreamSynchronized).set_sync_stream_volume(_get_boss_loop(), BOSS_ENTRY_DB)


func set_intensity(combo: int) -> void:
	intensity = combo


## Dulls the music while the action is held back: menus and choosing a chord.
func set_muffled(muffled: bool) -> void:
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index("Music"), 0, muffled)


func _get_beat_length() -> float:
	return boss_beat if is_boss else 60.0 / BPM / music_player.pitch_scale


## 1 on the beat, falling to 0 just before the next one.
func get_beat_pulse() -> float:
	var since_mix: float = AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
	var player: AudioStreamPlayer = boss_player if is_boss else music_player
	return 1.0 - fposmod((player.get_playback_position() / player.pitch_scale + since_mix) / _get_beat_length(), 1.0)


func has_beat() -> bool:
	return counts_beats and (is_boss or allowed_layers > 0)


func get_seconds_to_beat() -> float:
	return get_beat_pulse() * _get_beat_length()


## Whether a note played right now is in time with the music.
func is_on_beat() -> bool:
	var to_next: float = get_seconds_to_beat()
	var since_last: float = _get_beat_length() - to_next
	return has_beat() and minf(to_next, since_last) < BEAT_WINDOW


func _exit_tree() -> void:
	music_player.stop()
	boss_player.stop()
	sound_player.stop()
	# The audio thread needs one more mix to let go of the sounds, or the engine reports them as leaked.
	OS.delay_msec(100)
