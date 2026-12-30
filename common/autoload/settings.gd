extends Node
## Saved options, best scores and story progress. Read with get_value(), write with set_value().

## Everything that draws effects is in the "graphics" group and adapts in apply_graphics().
enum graphics_level {
	LOW,
	MEDIUM,
	HIGH,
}

enum difficulty_level {
	EASY,
	NORMAL,
	HARD,
}

## Locked on the ship, on the ship but leaning toward the mouse, or moved with the edges of the screen.
enum camera_mode {
	LOCKED,
	MOUSE,
	FREE,
}

const SECTION: String = "settings"
## What the player can put on another key, and what the menu calls it.
const KEY_ACTIONS: Dictionary = {
	"shoot-c": "NOTE C", "shift": "SHARPS (HOLD)", "shoot-d": "NOTE D", "chord": "CHORD",
	"shoot-e": "NOTE E", "flash": "FLASH", "shoot-f": "NOTE F", "free_camera": "FREE / LOCKED CAMERA",
	"shoot-g": "NOTE G", "center_camera": "CAMERA TO SHIP", "shoot-a": "NOTE A", "grab_camera": "DRAG CAMERA (HOLD)",
	"shoot-b": "NOTE B",
}
const BEST_SCORES: Array[String] = ["best_score_easy", "best_score_normal", "best_score"]

## The tests switch to a file of their own.
var path: String = "user://settings.cfg"
var defaults: Dictionary = {
	"master_volume": 0.8,
	"music_volume": 0.6,
	"sfx_volume": 0.9,
	"graphics": graphics_level.HIGH,
	"difficulty": difficulty_level.NORMAL,
	"key_hints": true,
	# Only what the player has changed, as in get_key().
	"keys": {},
	"raw_input": false,
	"sensitivity": 1.0,
	"camera": camera_mode.LOCKED,
	"camera_speed": 1.0,
	"camera_edge": 20,
	"screen_shake": true,
	"fullscreen": false,
	"best_score_easy": 0,
	"best_score_normal": 0,
	"best_score": 0,
	"tutorial_done": false,
	"story_chapter": 0,
	# Their titles.
	"bosses_beaten": [],
	# The best rank for each title, and how many pieces in a row were beaten in the whole concert.
	"boss_ranks": {},
	"story_ranks": {},
	"concert_best": 0,
	# How far the best run has come with each goal. See goals.gd.
	"goals": {},
}

var config: ConfigFile = ConfigFile.new()


func _ready() -> void:
	# Glow is what costs the most, and a graphics chip built into the processor feels it.
	if RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU:
		defaults["graphics"] = graphics_level.MEDIUM
	# The next save drops whatever can't be read, so a damaged file is kept to be repaired by hand.
	if config.load(path) not in [OK, ERR_FILE_NOT_FOUND]:
		DirAccess.copy_absolute(path, path + ".broken")
	# The camera used to have only this switch.
	if config.get_value(SECTION, "mouse_camera", false):
		defaults["camera"] = camera_mode.MOUSE
	apply_keys()
	_apply_volumes()
	if get_value("fullscreen"):
		_apply_fullscreen()


func get_value(key: String) -> Variant:
	var value: Variant = config.get_value(SECTION, key, defaults[key])
	# The file can be edited by hand, so anything of the wrong type falls back to the default.
	return value if typeof(value) == typeof(defaults[key]) else defaults[key]


func set_value(key: String, value: Variant) -> void:
	# Another window of the game may have saved since, and the whole file is written.
	config.load(path)
	# Sliders give decimals even for whole steps.
	config.set_value(SECTION, key, type_convert(value, typeof(defaults[key])))
	# Saving over the old file empties it first. On a full disk it would stay empty, and without an error.
	var new_path: String = path + ".new"
	var error: Error = config.save(new_path)
	if not error and FileAccess.get_file_as_bytes(new_path).is_empty():
		error = ERR_FILE_CANT_WRITE
	if not error:
		error = DirAccess.rename_absolute(new_path, path)
	if error:
		push_warning("Could not save settings: " + error_string(error))
	# The window is only touched on request: the desktop may have made it fullscreen by itself.
	if key == "fullscreen":
		_apply_fullscreen()
	elif key == "graphics":
		get_tree().call_group("graphics", "apply_graphics")
	else:
		_apply_volumes()


## The place of the action's key on the keyboard, or a mouse button as a negative number.
func get_key(action: String) -> int:
	var event: InputEvent = InputMap.action_get_events(action)[0]
	return -event.button_index if event is InputEventMouseButton else event.physical_keycode


## If the key belongs to another action, the two change places.
func set_key(action: String, key: int) -> void:
	var keys: Dictionary = get_value("keys").duplicate()
	for other: String in KEY_ACTIONS:
		if other != action and get_key(other) == key:
			keys[other] = get_key(action)
	keys[action] = key
	set_value("keys", keys)
	apply_keys()


func apply_keys() -> void:
	InputMap.load_from_project_settings()
	var keys: Dictionary = get_value("keys")
	for action in keys:
		if action not in KEY_ACTIONS or keys[action] is not int:
			continue
		var event: InputEvent
		if keys[action] < 0:
			event = InputEventMouseButton.new()
			event.button_index = -keys[action]
		else:
			event = InputEventKey.new()
			event.physical_keycode = keys[action]
		InputMap.action_erase_events(action)
		InputMap.action_add_event(action, event)


func _apply_volumes() -> void:
	for bus in ["Master", "Music", "SFX"]:
		var volume: float = get_value(bus.to_lower() + "_volume")
		AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(bus), clampf(volume, 0.0, 1.0))


func _apply_fullscreen() -> void:
	get_window().mode = Window.MODE_FULLSCREEN if get_value("fullscreen") else Window.MODE_WINDOWED
