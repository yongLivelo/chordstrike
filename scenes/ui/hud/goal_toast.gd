extends Control
## Tells that a goal was reached, in the corner, over whatever goes on. Several wait for each other.

const FONT: Font = preload("res://assets/fonts/orbitron_bold.tres")
const GOLD: Color = Color(1.0, 0.84, 0.3)
const COMING_SECONDS: float = 0.35
const STAY_SECONDS: float = 4.0

## Title and text of each.
var waiting: Array[Array] = []
var age: float = 0.0


func _ready() -> void:
	hide()


func announce(title: String, text: String) -> void:
	waiting.append([title, text])
	if waiting.size() == 1:
		_begin()


func _begin() -> void:
	age = 0.0
	show()
	queue_redraw()
	Audio.play("sfx/chord_ready", 1.25)
	Audio.play("sfx/combo_milestone", 0.75, -3.0)


func _process(delta: float) -> void:
	if waiting.is_empty():
		return
	# Choosing a chord slows the game down, but nobody reads slower.
	age += delta / Engine.time_scale
	queue_redraw()
	if age >= STAY_SECONDS:
		waiting.pop_front()
		if waiting:
			_begin()
		else:
			hide()


func _draw() -> void:
	if waiting.is_empty():
		return
	var there: float = ease(clampf(minf(age, STAY_SECONDS - age) / COMING_SECONDS, 0.0, 1.0), 0.3)
	draw_set_transform(Vector2((1.0 - there) * (size.x + 60.0), 0))
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = Color(0.09, 0.07, 0.08, 0.94)
	box.border_color = GOLD
	box.set_border_width_all(2)
	box.set_corner_radius_all(14)
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	# A golden note, which rings for a moment.
	var head: Vector2 = Vector2(48, size.y / 2.0 + 14.0)
	draw_circle(head, 15.0, GOLD, true, -1.0, true)
	draw_polyline([head + Vector2(13, 0), head + Vector2(13, -44), head + Vector2(27, -28)], GOLD, 4.0, true)
	var ring: float = clampf((age - COMING_SECONDS) / 0.7, 0.0, 1.0)
	draw_circle(head, 15.0 + 26.0 * ring, Color(GOLD, 0.7 * (1.0 - ring)), false, 3.0, true)
	var width: float = size.x - 106.0
	draw_string(FONT, Vector2(94, 30), "GOAL REACHED", HORIZONTAL_ALIGNMENT_LEFT, width, 17, GOLD)
	draw_string(FONT, Vector2(94, 58), waiting[0][0], HORIZONTAL_ALIGNMENT_LEFT, width, 22, Color.WHITE)
	draw_string(FONT, Vector2(94, 82), waiting[0][1], HORIZONTAL_ALIGNMENT_LEFT, width, 16, Color(0.82, 0.81, 0.95))
