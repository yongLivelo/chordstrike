extends Control
## The whole arena in a corner of the screen: the ship and the way it was sent, every enemy, and the part that
## the screen shows. A click on it sends the ship there.

const MoveMarker = preload("res://scenes/player/move_marker.gd")
const FLOOR_COLOR: Color = Color(0.02, 0.02, 0.06, 0.8)
const FRAME_COLOR: Color = Color(0.5, 0.5, 0.8, 0.7)
const SHIP: PackedVector2Array = [Vector2(10, 0), Vector2(-6, 7), Vector2(-3, 0), Vector2(-6, -7)]

@onready var player: Player = get_tree().get_first_node_in_group("players") as Player


func _process(_delta: float) -> void:
	queue_redraw()


func has_pointer() -> bool:
	return get_global_rect().has_point(Pointer.get_screen_position())


## The place in the arena that the cursor is on. Next to the map it is the nearest one at the edge.
func get_pointed_position() -> Vector2:
	var place: Vector2 = get_global_transform().affine_inverse() * Pointer.get_screen_position()
	return (_get_scale().affine_inverse() * place).clamp(-Arena.HALF_SIZE, Arena.HALF_SIZE)


## From places in the arena to places on the map.
func _get_scale() -> Transform2D:
	return Transform2D(0.0, size / (Arena.HALF_SIZE * 2.0), 0.0, size / 2.0)


func _draw() -> void:
	var to_map: Transform2D = _get_scale()
	var frame: Rect2 = Rect2(Vector2.ZERO, size)
	draw_rect(frame, FLOOR_COLOR)
	var seen: Rect2 = get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()
	seen = (to_map * seen).intersection(frame)
	draw_rect(seen, Color(1, 1, 1, 0.06))
	draw_rect(seen, Color(1, 1, 1, 0.4), false, 1.5)

	for goal in get_tree().get_nodes_in_group("goals"):
		draw_circle(to_map * goal.global_position, 8.0, goal.COLOR, false, 3.0, true)
	for enemy: EnemyNote in get_tree().get_nodes_in_group("enemies"):
		# Only a boss can't be hurt by what jumps over from others.
		draw_circle(to_map * enemy.global_position, 4.5 if enemy.can_resonate else 9.0, enemy.notes[0].get_color() if enemy.notes else Color.GRAY, true, -1.0, true)
		if enemy == player.target_node.enemy:
			draw_circle(to_map * enemy.global_position, 8.5, Color.WHITE, false, 2.0, true)

	var way: PackedVector2Array = to_map * player.get_way()
	if way.size() > 1:
		draw_polyline(way, MoveMarker.COLOR, 2.0, true)
	var marker: MoveMarker = player.move_marker_node
	if marker.visible:
		draw_circle(to_map * marker.global_position, lerpf(20.0, 4.0, ease(marker.closed, 0.35)), MoveMarker.COLOR, false, 2.0, true)
	if player.ship_node.visible:
		draw_colored_polygon(Transform2D(player.ship_node.rotation, to_map * player.global_position) * SHIP, Color.WHITE)
	draw_rect(frame, FRAME_COLOR, false, 3.0)
