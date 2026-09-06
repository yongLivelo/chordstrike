extends CanvasLayer

@onready var health_bar_node: ProgressBar = $Control/HealthBar


func _on_player_health_changed(new_health: Variant) -> void:
	health_bar_node.value = new_health
