extends Area2D
@export var speed: int = 2000
@onready var light_node: PointLight2D = $PointLight2D
var direction: Vector2
var note: Note


func _ready() -> void:
	light_node.visible = Settings.get_value("graphics") > Settings.graphics_level.LOW
	light_node.color = note.get_color()
	rotation = direction.angle()


func _physics_process(delta: float) -> void:
	position += direction * speed * delta


func _on_body_entered(body: Node2D) -> void:
	# Two enemies can be touched in the same frame, but a shot only counts once.
	if is_queued_for_deletion():
		return
	if body.has_method("note_shot_hit"):
		body.note_shot_hit(self)
	get_tree().call_group("arena", "burst", global_position, note.get_color(), 0.35)
	queue_free()


func _on_timer_timeout() -> void:
	queue_free()


func _draw() -> void:
	var color: Color = note.get_color()
	var clear: Color = Color(color, 0.0)
	draw_polygon([Vector2(10, -9), Vector2(10, 9), Vector2(-150, 0)], [color, color, clear])
	draw_circle(Vector2(6, 0), 11.0, color, true, -1.0, true)
	draw_circle(Vector2(8, 0), 6.0, color.lerp(Color.WHITE, 0.8), true, -1.0, true)
