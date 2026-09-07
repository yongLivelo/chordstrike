extends Area2D
@export var speed: int = 1000
var direction: Vector2
var note: Note


func _ready() -> void:
	modulate = note.get_color()
	rotation = direction.angle()


func _physics_process(delta: float) -> void:
	position += direction * speed * delta


func _on_body_entered(body: Node2D) -> void:
	if body.has_method("note_shot_hit"):
		body.note_shot_hit(self)

	queue_free()


func _on_timer_timeout() -> void:
	queue_free()
