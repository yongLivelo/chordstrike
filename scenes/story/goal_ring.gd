extends Node2D
## A ring on the floor to fly into. Gone once the player is inside.

const RADIUS: float = 95.0
const COLOR: Color = Color(0.4, 1.0, 0.75)

@onready var player: Player = get_tree().get_first_node_in_group("players") as Player


func _ready() -> void:
	add_to_group("goals") # for the minimap


func _process(_delta: float) -> void:
	queue_redraw()
	if global_position.distance_to(player.global_position) < RADIUS:
		Audio.play("sfx/combo")
		get_tree().call_group("arena", "burst", global_position, COLOR, 0.8)
		queue_free()


func _draw() -> void:
	var beat: float = Audio.get_beat_pulse()
	draw_circle(Vector2.ZERO, RADIUS, Color(COLOR, 0.12), true, -1.0, true)
	draw_circle(Vector2.ZERO, RADIUS, COLOR, false, 6.0, true)
	draw_circle(Vector2.ZERO, RADIUS * (1.0 + 0.35 * (1.0 - beat)), Color(COLOR, 0.6 * beat), false, 3.0, true)
