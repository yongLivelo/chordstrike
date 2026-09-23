extends CanvasLayer

@onready var health_bar_node: ProgressBar = $Control/HealthBar
@onready var score_node: Label = $Control/Score
@onready var combo_node: Label = $Control/Combo


func _ready() -> void:
	var player = get_tree().get_first_node_in_group("players")
	if player:
		if not player.is_node_ready():
			await player.ready

		setup_stats(player.stats)


func setup_stats(player_stats: PlayerStats) -> void:
	if not player_stats:
		return

	if not player_stats.health_change.is_connected(_on_health_change):
		player_stats.health_change.connect(_on_health_change)
	if not player_stats.combo_change.is_connected(_on_combo_change):
		player_stats.combo_change.connect(_on_combo_change)
	if not player_stats.score_change.is_connected(_on_score_change):
		player_stats.score_change.connect(_on_score_change)

	_on_health_change(player_stats.health, player_stats.base_health)
	_on_score_change(player_stats.score)
	_on_combo_change(player_stats.combo)


func _on_health_change(cur_health: int, base_health: int) -> void:
	health_bar_node.max_value = base_health
	health_bar_node.value = cur_health


func _on_combo_change(cur_combo: int) -> void:
	combo_node.text = "combo: " + str(cur_combo)


func _on_score_change(cur_score: int) -> void:
	score_node.text = "score: " + str(cur_score)
