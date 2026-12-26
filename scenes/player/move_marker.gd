extends Node2D
## Shows where the ship was sent: four arrows close in on the place that was clicked, and a ring stays there
## until the ship has arrived or a shot made it forget the place.

const COLOR: Color = Color(0.35, 1.0, 0.5)
const CLOSE_SECONDS: float = 0.45

@onready var player: Player = get_parent()

## From 0 at the click to 1.
var closed: float = 1.0
var has_ring: bool = false


func close_in() -> void:
	closed = 0.0
	global_position = player.nav_agent_node.get_final_position()


func _process(delta: float) -> void:
	closed = move_toward(closed, 1.0, delta / CLOSE_SECONDS)
	var way: PackedVector2Array = player.get_way()
	# With the button held down on the floor the ship follows the cursor, and a ring would only be in its way.
	has_ring = not way.is_empty() and (not player.is_moving or player.pressed_minimap != null)
	if has_ring:
		global_position = way[-1]
	visible = has_ring or closed < 1.0
	queue_redraw()


func _draw() -> void:
	if has_ring:
		draw_circle(Vector2.ZERO, 12.0, Color(COLOR, 0.8), false, 4.0, true)
	if closed < 1.0:
		var color: Color = Color(COLOR, 1.0 - closed ** 3)
		for i in 4:
			var out: Vector2 = Vector2.from_angle(TAU / 4.0 * i + TAU / 8.0)
			var tip: Vector2 = out * lerpf(80.0, 20.0, ease(closed, 0.35))
			var side: Vector2 = out.orthogonal() * 17.0
			draw_polyline([tip + out * 17.0 + side, tip, tip + out * 17.0 - side], color, 7.0, true)
