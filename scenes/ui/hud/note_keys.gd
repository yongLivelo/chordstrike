extends Control
class_name NoteKeys
## The keys that play each note, lit as they are pressed. Holding shift shows the sharps.

const KEY_SIZE: Vector2 = Vector2(76, 84)
const WIDE_KEY_WIDTH: float = 168.0
const GAP: float = 10.0
const FADE_PER_SECOND: float = 3.5

var player: Player
## Brightness of each key, by position in the natural scale.
var glow: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
static var key_names: Dictionary = {}


func _ready() -> void:
	read_keys()


static func read_keys() -> void:
	for action in ["shift", "chord", "flash"] + get_shoot_actions():
		key_names[action] = get_key_name(action)


static func get_shoot_actions() -> Array:
	return Note.all_natural_tones().map(func(note: Note) -> String: return "shoot-" + note.get_note_tone())


## What is printed on that key of the player's own keyboard, whatever its layout.
static func get_key_name(action: String) -> String:
	var physical: int = Settings.get_key(action)
	if physical < 0:
		return "MIDDLE MOUSE" if -physical == MOUSE_BUTTON_MIDDLE else "MOUSE %d" % (-physical - 4)
	# There is no keyboard to ask when the tests run without a display.
	var label: int = physical if DisplayServer.get_name() == "headless" else DisplayServer.keyboard_get_label_from_physical(physical)
	# The sign itself, or a key would be called SEMICOLON. Only - and _ keep their names: capitalize() drops them.
	var has_sign: bool = label > KEY_SPACE and label < 127 and label not in [KEY_MINUS, KEY_UNDERSCORE]
	return char(label) if has_sign else OS.get_keycode_string(label).to_upper()


## The key for a note. A sharp is played by the natural below it, with Shift held.
static func get_note_key(note: Note) -> String:
	var natural: Note = note if note.is_natural() else Note.new(note.tone_played - 1)
	return key_names["shoot-" + natural.get_note_tone()]


## With Shift, if it takes that too.
static func get_note_keys(note: Note) -> String:
	return ("" if note.is_natural() else get_key_name("shift").capitalize() + "+") + get_note_key(note)


func _process(delta: float) -> void:
	for i in glow.size():
		glow[i] = move_toward(glow[i], 0.0, FADE_PER_SECOND * delta / Engine.time_scale)
	queue_redraw()


func light_up(note: Note) -> void:
	# A sharp is on the key below it, also when the story plays it without Shift.
	var on_key_below: bool = note.with_shift or not note.is_natural()
	glow[Note.NOTE_NATURAL_TONES.find(note.tone_played - int(on_key_below))] = 1.0


func _draw() -> void:
	var sharp: bool = Input.is_action_pressed("shift")
	var full_width: float = WIDE_KEY_WIDTH * 3.0 + KEY_SIZE.x * 7.0 + GAP * 9.0
	var left: Vector2 = Vector2((size.x - full_width) / 2.0, size.y - KEY_SIZE.y)

	_draw_key(left, WIDE_KEY_WIDTH, "SHARPS", key_names["shift"], Color(0.8, 0.8, 1.0), 0.5 if sharp else 0.0)
	left.x += WIDE_KEY_WIDTH + GAP
	var notes: Array[Note] = Note.all_natural_tones()
	for i in notes.size():
		var key: String = key_names["shoot-" + notes[i].get_note_tone()]
		if sharp:
			notes[i].turn_accidental()
		_draw_key(left, KEY_SIZE.x, notes[i].get_display_name(), key, notes[i].get_color(), glow[i])
		left.x += KEY_SIZE.x + GAP

	var charge: float = player.stats.chord_charge
	var ready_glow: float = 0.35 + 0.4 * Audio.get_beat_pulse() if charge >= 1.0 else 0.0
	_draw_key(left, WIDE_KEY_WIDTH, "CHORD", key_names["chord"], Color(1.0, 0.36, 0.92) if charge >= 1.0 else Color(0.6, 0.6, 0.85), ready_glow)
	_draw_meter(left, charge, Color(1.0, 0.36, 0.92))

	left.x += WIDE_KEY_WIDTH + GAP
	var wait: float = player.flash_cooldown_node.time_left
	var gold: Color = Color(1.0, 0.85, 0.35)
	_draw_key(left, WIDE_KEY_WIDTH, "%d" % ceilf(wait) if wait else "FLASH", key_names["flash"], Color(0.6, 0.6, 0.85) if wait else gold, 0.0)
	_draw_meter(left, 1.0 - wait / player.flash_cooldown_node.wait_time, gold)


func _draw_meter(at: Vector2, part: float, color: Color) -> void:
	draw_rect(Rect2(at + Vector2(14, KEY_SIZE.y - 9), Vector2((WIDE_KEY_WIDTH - 28) * part, 4)), color)


func _draw_key(at: Vector2, width: float, title: String, key: String, color: Color, brightness: float) -> void:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = Color(0.03, 0.03, 0.08, 0.8).lerp(color, brightness * 0.8)
	box.border_color = Color(color, 0.75)
	box.set_border_width_all(2)
	box.set_corner_radius_all(9)
	draw_style_box(box, Rect2(at, Vector2(width, KEY_SIZE.y)))
	_draw_centered(at + Vector2(width / 2.0, 38), title, width, 30 if width == KEY_SIZE.x else 24, color.lerp(Color.WHITE, maxf(brightness, 0.25)))
	_draw_centered(at + Vector2(width / 2.0, 67), key, width, 22, Color(1, 1, 1, 0.85))


## Smaller if it doesn't fit, like BACKSPACE on the key of a note.
func _draw_centered(baseline: Vector2, text: String, room: float, font_size: int, color: Color) -> void:
	var font: Font = get_theme_default_font()
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	if width > room - 8.0:
		font_size = int(font_size * (room - 8.0) / width)
		width = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, baseline - Vector2(width / 2.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

