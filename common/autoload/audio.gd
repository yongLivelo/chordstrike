extends Node
## Plays every sound by name, and the music, whose layers build up with the combo.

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
## Drums that only a boss brings along, in its own tempo. They come after the others.
const BOSS_LAYER: String = "music_boss"
## This near to a beat, before or after it, a note counts as played on it.
const BEAT_WINDOW: float = 0.085

var sounds: Dictionary = {}
var music: AudioStreamSynchronized = AudioStreamSynchronized.new()
var music_player: AudioStreamPlayer = AudioStreamPlayer.new()
var sound_player: AudioStreamPlayer = AudioStreamPlayer.new()
var intensity: int = 0
## How many of the layers may play at all. The story gives them back one by one.
var allowed_layers: int = LAYERS.size()
var song: int = USUAL_SONG
## The drums of a boss play instead of the layers.
var is_boss: bool = false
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
	names.append(BOSS_LAYER)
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

	sound_player.stream = AudioStreamPolyphonic.new()
	sound_player.bus = &"SFX"
	add_child(sound_player)
	sound_player.play()


func _process(delta: float) -> void:
	for i in music.stream_count:
		var volume: float = music.get_sync_stream_volume(i)
		music.set_sync_stream_volume(i, move_toward(volume, _get_layer_target(i), FADE_DB_PER_SECOND * delta))


func _get_layer_target(index: int) -> float:
	var is_drums: bool = index == SONGS.size() * LAYERS.size()
	if is_boss or is_drums:
		return 0.0 if is_boss and is_drums else SILENT_DB
	if index / LAYERS.size() != song:
		return SILENT_DB
	var layer: int = index % LAYERS.size()
	return 0.0 if layer < allowed_layers and intensity >= LAYERS.values()[layer] else SILENT_DB


## Names are paths inside assets/audio, like "sfx/damage" or "notes/cs".
func play(sound: String, pitch: float = 1.0, volume_db: float = 0.0) -> void:
	var playback: AudioStreamPlaybackPolyphonic = sound_player.get_stream_playback()
	playback.play_stream(sounds[sound], 0.0, volume_db, pitch)


## The drums of a boss, with so many seconds from beat to beat. Without them the usual music comes back.
func set_boss(beat_seconds: float = 0.0) -> void:
	is_boss = beat_seconds > 0.0
	music_player.pitch_scale = 60.0 / BPM / beat_seconds if is_boss else 1.0


func set_intensity(combo: int) -> void:
	intensity = combo


## Dulls the music while the action is held back: menus and choosing a chord.
func set_muffled(muffled: bool) -> void:
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index("Music"), 0, muffled)


## 1 on the beat, falling to 0 just before the next one.
func get_beat_pulse() -> float:
	var since_mix: float = AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
	return 1.0 - fposmod((music_player.get_playback_position() + since_mix * music_player.pitch_scale) * BPM / 60.0, 1.0)


func has_beat() -> bool:
	return counts_beats and (is_boss or allowed_layers > 0)


func get_seconds_to_beat() -> float:
	return get_beat_pulse() * 60.0 / BPM / music_player.pitch_scale


## Whether a note played right now is in time with the music.
func is_on_beat() -> bool:
	var to_next: float = get_seconds_to_beat()
	var since_last: float = 60.0 / BPM / music_player.pitch_scale - to_next
	return has_beat() and minf(to_next, since_last) < BEAT_WINDOW


func _exit_tree() -> void:
	music_player.stop()
	sound_player.stop()
	# The audio thread needs one more mix to let go of the sounds, or the engine reports them as leaked.
	OS.delay_msec(100)
