extends Node
## Plays every sound by name, and the music, whose layers build up with the combo.

const BPM: float = 112.0
const SILENT_DB: float = -60.0
const FADE_DB_PER_SECOND: float = 50.0
## Combo at which each music layer joins in. All layers have the same length and stay in sync.
const LAYERS: Dictionary = {
	"music_base": 0,
	"music_drums": 5,
	"music_lead": 15,
}

var sounds: Dictionary = {}
var music: AudioStreamSynchronized = AudioStreamSynchronized.new()
var music_player: AudioStreamPlayer = AudioStreamPlayer.new()
var sound_player: AudioStreamPlayer = AudioStreamPlayer.new()
var intensity: int = 0
## How many of the layers may play at all. The story gives them back one by one.
var allowed_layers: int = LAYERS.size()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for folder in ["notes/", "sfx/"]:
		for file in ResourceLoader.list_directory("res://assets/audio/" + folder):
			sounds[folder + file.get_basename()] = load("res://assets/audio/" + folder + file)

	music.stream_count = LAYERS.size()
	for i in LAYERS.size():
		var layer: AudioStreamOggVorbis = load("res://assets/audio/music/%s.ogg" % LAYERS.keys()[i])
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
	for i in LAYERS.size():
		var volume: float = music.get_sync_stream_volume(i)
		music.set_sync_stream_volume(i, move_toward(volume, _get_layer_target(i), FADE_DB_PER_SECOND * delta))


func _get_layer_target(layer: int) -> float:
	return 0.0 if layer < allowed_layers and intensity >= LAYERS.values()[layer] else SILENT_DB


## Names are paths inside assets/audio, like "sfx/damage" or "notes/cs".
func play(sound: String, pitch: float = 1.0, volume_db: float = 0.0) -> void:
	var playback: AudioStreamPlaybackPolyphonic = sound_player.get_stream_playback()
	playback.play_stream(sounds[sound], 0.0, volume_db, pitch)


func set_intensity(combo: int) -> void:
	intensity = combo


## Dulls the music while the action is held back: menus and choosing a chord.
func set_muffled(muffled: bool) -> void:
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index("Music"), 0, muffled)


## 1 on the beat, falling to 0 just before the next one.
func get_beat_pulse() -> float:
	var time: float = music_player.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
	return 1.0 - fposmod(time * BPM / 60.0, 1.0)


func _exit_tree() -> void:
	music_player.stop()
	sound_player.stop()
	# The audio thread needs one more mix to let go of the sounds, or the engine reports them as leaked.
	OS.delay_msec(100)
