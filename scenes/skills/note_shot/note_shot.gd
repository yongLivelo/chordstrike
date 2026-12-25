extends Area2D
@export var speed: int = 2000
@onready var light_node: PointLight2D = $PointLight2D
@onready var player: Player = get_tree().get_first_node_in_group("players") as Player
var direction: Vector2
var note: Note
## With a target a shot flies there and past everything else. Without one it hits what it meets first.
var target: EnemyNote
## Played before the marker had closed around the target: only a right note counts.
var is_early: bool = false
@onready var is_aimed: bool = target != null


func _ready() -> void:
	light_node.visible = Settings.get_value("graphics") > Settings.graphics_level.LOW
	light_node.color = note.get_color()
	rotation = direction.angle()


func _physics_process(delta: float) -> void:
	if is_aimed:
		_follow_target()
	position += direction * speed * delta


func _follow_target() -> void:
	if not is_instance_valid(target) or target.is_queued_for_deletion():
		# Played early for the next target, or once too often for the last one.
		target = player.target_node.pick()
		if not target or not target.wants(note):
			_fade()
			return
	if not overlaps_body(target):
		direction = global_position.direction_to(target.global_position)
		rotation = direction.angle()
	elif is_early and not target.wants(note):
		_fade()
	else:
		_hit(target)


## Goes out without having touched anything.
func _fade() -> void:
	is_aimed = false
	monitoring = false
	var tween: Tween = create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.15)
	tween.tween_callback(queue_free)


func _on_body_entered(body: Node2D) -> void:
	# Two enemies can be touched in the same frame, but a shot only counts once.
	if not is_aimed and not is_queued_for_deletion():
		_hit(body)


func _hit(body: Node2D) -> void:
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
