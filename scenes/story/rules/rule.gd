extends Node2D
## What only one chapter of the story does. The director adds it when the chapter begins and ends it with finish().
## Everything it changes outside of itself has to be undone there.

var director: Node
var is_over: bool = false
@onready var player: Player = get_tree().get_first_node_in_group("players") as Player
@onready var generator: Path2D = player.get_node("Path2D")
@onready var arena: Arena = get_tree().get_first_node_in_group("arena") as Arena


func _ready() -> void:
	# As bright as it is drawn, also in the dark.
	material = arena.unshaded_material
	generator.spawned.connect(_on_spawned)
	player.died.connect(finish)


func _on_spawned(_enemy: EnemyNote) -> void:
	pass


## The line under the task. It gets the one that would be there without the rule.
func get_hint(line: String) -> String:
	return line


## The chapter is won, or the ship is gone.
func finish() -> void:
	is_over = true
	set_process(false)
	hide()


func get_enemies() -> Array:
	return get_tree().get_nodes_in_group("enemies").filter(func(enemy: EnemyNote) -> bool: return not enemy.is_queued_for_deletion())


## How fast it is, compared to its own speed. That one is only known a moment after it has appeared.
func set_pace(enemy: EnemyNote, pace: float) -> void:
	if not enemy.has_meta("own_speed"):
		enemy.set_meta("own_speed", enemy.speed)
		# The quarters of a half note ask it for its speed.
		enemy.died.connect(func() -> void: enemy.speed = enemy.get_meta("own_speed"))
	enemy.speed = roundi(enemy.get_meta("own_speed") * pace)


## Without touching how it fades in.
func set_shade(enemy: EnemyNote, shade: float) -> void:
	# As in enemy_note.gd: with HDR a shade is darkened twice.
	if get_viewport().use_hdr_2d and shade < 1.0:
		shade = Color(shade, 0, 0).linear_to_srgb().r
	enemy.modulate = Color(shade, shade, shade, enemy.modulate.a)


func say(at: Vector2, text: String, color: Color) -> void:
	get_tree().call_group("arena", "popup", at, text, color)


## Draws in places of the arena instead of its own.
func draw_from_arena() -> void:
	draw_set_transform_matrix(get_global_transform().affine_inverse())
