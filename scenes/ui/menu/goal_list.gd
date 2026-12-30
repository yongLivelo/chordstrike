extends Control
## All goals of the endless mode. A golden note is one that was reached, and the others show how far the best run came.

const Goals = preload("res://scenes/player/goals.gd")
const FONT: Font = preload("res://assets/fonts/orbitron_bold.tres")
const GOLD: Color = Color(1.0, 0.84, 0.3)
const COLUMNS: int = 3
const ROW: float = 112.0
const GAP: float = 18.0

var saved: Dictionary = {}


## Read again whenever it is opened.
func refresh() -> void:
	saved = Goals.get_saved()
	custom_minimum_size.y = ceilf(float(Goals.LIST.size()) / COLUMNS) * ROW - GAP
	queue_redraw()


func _draw() -> void:
	var width: float = (size.x - GAP * (COLUMNS - 1)) / COLUMNS
	var ids: Array = Goals.LIST.keys()
	for i in ids.size():
		_draw_goal(Rect2(i % COLUMNS * (width + GAP), i / COLUMNS * ROW, width, ROW - GAP), Goals.LIST[ids[i]], saved.get(ids[i], 0))


func _draw_goal(place: Rect2, goal: Dictionary, count: int) -> void:
	var is_reached: bool = count == goal.amount
	var color: Color = GOLD if is_reached else Color(0.42, 0.36, 0.85)
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = Color(color, 0.1)
	box.border_color = Color(color, 0.9 if is_reached else 0.5)
	box.set_border_width_all(2)
	box.set_corner_radius_all(12)
	draw_style_box(box, place)

	var head: Vector2 = place.position + Vector2(34, 60)
	var ink: Color = color.lerp(Color.WHITE, 0.0 if is_reached else 0.3)
	draw_circle(head, 11.0, ink, is_reached, -1.0 if is_reached else 3.0, true)
	draw_line(head + Vector2(10, 0), head + Vector2(10, -34), ink, 3.0, true)
	if is_reached:
		draw_line(head + Vector2(10, -34), head + Vector2(21, -21), ink, 4.0, true)

	var left: Vector2 = place.position + Vector2(64, 0)
	var room: float = place.size.x - 64.0 - 14.0
	draw_string(FONT, left + Vector2(0, 32), goal.title, HORIZONTAL_ALIGNMENT_LEFT, room, 21, GOLD if is_reached else Color.WHITE)
	draw_string(FONT, left + Vector2(0, 57), goal.text, HORIZONTAL_ALIGNMENT_LEFT, room, 18, Color(0.82, 0.81, 0.95))
	if count and not is_reached:
		var bar: Rect2 = Rect2(left + Vector2(0, 72), Vector2(room - 110.0, 5))
		draw_rect(bar, Color(1, 1, 1, 0.12))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * count / goal.amount, bar.size.y)), GOLD)
		draw_string(FONT, left + Vector2(0, 79), "%d / %d" % [count, goal.amount], HORIZONTAL_ALIGNMENT_RIGHT, room, 17, GOLD)
