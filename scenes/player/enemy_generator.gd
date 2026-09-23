extends Path2D

var enemy_note_scene: PackedScene = load("res://scenes/enemies/enemy_note/EnemyNote.tscn")

@onready var path_follow_node: PathFollow2D = $PathFollow2D
@onready var marker_node: Marker2D = $PathFollow2D/Marker2D
@onready var enemy_generator_timer_node = $EnemyGeneratorTimer

@export var starting_timer: float = 5.0
@export var min_enemy_generator_wait_time: float = 1.0


func _physics_process(_delta: float) -> void:
	global_position = (get_parent()).global_position
	rotation = 0


func _on_timer_timeout() -> void:
	enemy_generator_timer_node.wait_time = starting_timer
	starting_timer = max(starting_timer - 0.1, min_enemy_generator_wait_time)
	_generate_enemy()


func _generate_enemy() -> void:
	var enemy_node = enemy_note_scene.instantiate()
	var random_ratio = randf_range(0, 1)
	path_follow_node.progress_ratio = random_ratio
	enemy_node.global_position = marker_node.global_position
	get_tree().current_scene.add_child(enemy_node)
