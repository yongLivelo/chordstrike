extends Path2D
var enemy_scene: PackedScene = load("res://scenes/enemies/enemy_note/EnemyNote.tscn")
@onready var path: PathFollow2D = $PathFollow2D
@onready var marker: Marker2D = $PathFollow2D/Marker2D


func _physics_process(_delta: float) -> void:
	global_position = (get_parent()).global_position
	rotation = 0


func _on_timer_timeout() -> void:
	_generate_enemy()


func _generate_enemy() -> void:
	var enemy_node = enemy_scene.instantiate()
	var random_ratio = randf_range(0, 1)
	path.progress_ratio = random_ratio
	enemy_node.global_position = marker.global_position
	get_tree().current_scene.add_child(enemy_node)
