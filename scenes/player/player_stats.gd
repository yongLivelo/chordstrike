extends Resource
class_name PlayerStats

signal health_change(cur_health: int, base_health: int)
signal combo_change(cur_combo: int)
signal score_change(cur_score: int)

var combo: int:
	set(value):
		combo = value
		combo_change.emit(combo)

var score: int:
	set(value):
		score = value
		score_change.emit(score)

var health: int:
	set(value):
		health = clamp(value, 0, base_health)
		health_change.emit(health, base_health)

@export var base_health: int = 10
@export var base_speed: int = 1000


func reset() -> void:
	health = base_health
	combo = 0
	score = 0
