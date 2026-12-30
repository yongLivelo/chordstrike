extends Label
## The title of a menu, letter by letter: they drop in one after the other, and then a wave of the colors of the
## notes goes through them on every beat. The label itself is invisible and only keeps the room.

const DROP_SECONDS: float = 0.45
const DELAY: float = 0.045

var age: float = 0.0


func _ready() -> void:
	for color_name in ["font_color", "font_outline_color"]:
		add_theme_color_override(color_name, Color.TRANSPARENT)


## Again from the start.
func drop() -> void:
	age = 0.0


func _process(delta: float) -> void:
	# The game may have been paused in slow motion.
	age += delta / Engine.time_scale
	queue_redraw()


func _draw() -> void:
	var font: Font = get_theme_font("font")
	var font_size: int = get_theme_font_size("font_size")
	var x: float = (size.x - font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x) / 2.0
	var baseline: float = (size.y + font.get_ascent(font_size) - font.get_descent(font_size)) / 2.0
	var wave: float = (1.0 - Audio.get_beat_pulse()) * (text.length() + 4.0) - 2.0
	for i in text.length():
		var coming: float = clampf((age - i * DELAY) / DROP_SECONDS, 0.0, 1.0)
		var lit: float = exp(-(i - wave) ** 2 * 0.5)
		var color: Color = Note.new(i % 12).get_color().lerp(Color(0.72, 0.62, 1.0), 0.62).lerp(Color.WHITE, 0.55 * lit)
		var up: float = 9.0 * lit + 120.0 * (1.0 - ease(coming, 0.2)) - 5.0 * sin(age * 1.7 + i * 0.6)
		var at: Vector2 = Vector2(x, baseline - up)
		draw_string(font, at + Vector2(0, 7), text[i], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(color.darkened(0.65), coming))
		draw_string(font, at, text[i], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(color, coming))
		x += font.get_string_size(text[i], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
