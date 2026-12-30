extends Control
## Notes that float through the dark behind the title. The ones near the mouse shy away from it.

const COUNT: int = 34

## x and y as shares of the screen, z: how near it is, w: its own phase.
var places: PackedVector4Array = []
var time: float = 0.0


func _ready() -> void:
	for i in COUNT:
		places.append(Vector4(randf(), randf(), randf_range(0.35, 1.0), randf() * TAU))


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	time += delta
	for i in COUNT:
		places[i].y = fposmod(places[i].y + 0.1 - delta * 0.035 * places[i].z, 1.2) - 0.1
	queue_redraw()


func _draw() -> void:
	var beat: float = Audio.get_beat_pulse()
	for i in COUNT:
		var place: Vector4 = places[i]
		var at: Vector2 = Vector2(place.x, place.y) * size + Vector2(sin(time * 0.6 + place.w) * 40.0, 0)
		var from_mouse: Vector2 = at - get_viewport().get_mouse_position()
		at += from_mouse.normalized() * 70.0 * exp(-from_mouse.length() / 160.0)
		var color: Color = Color(Note.new(i % 12).get_color(), (0.16 + 0.12 * beat) * place.z)
		var radius: float = 17.0 * place.z
		draw_set_transform(at, 0.2 * sin(time * 0.8 + place.w), Vector2.ONE)
		var top: Vector2 = Vector2(radius * 0.92, -radius * 4.0)
		draw_line(Vector2(radius * 0.92, 0), top, color, 3.0, true)
		if i % 3:
			draw_line(top, top + Vector2(radius * 1.1, radius * 1.3), color, 4.0, true)
		draw_set_transform(at, -0.35, Vector2(1.15, 0.8))
		draw_circle(Vector2.ZERO, radius, color, i % 4 > 0, -1.0 if i % 4 > 0 else 3.0, true)
