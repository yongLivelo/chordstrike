extends CharacterBody2D

@onready var nav_agent_node: NavigationAgent2D = $NavigationAgent2D
@onready var label_node: Label = $Label
@onready var attack_range_node: Area2D = $AttackRange
@onready var player: CharacterBody2D = get_tree().get_first_node_in_group("players") as CharacterBody2D
@export var speed: int = 100
@export var base_points: int = 100

var is_attacking: bool = false
var attacking: CharacterBody2D
var note: Note


func _ready():
	note = Note.new(randi_range(0, Note.tone.keys().size() - 1))
	label_node.text = note.get_note_tone().to_upper()
	modulate = note.get_color()


func note_shot_hit(note_shot: Node2D) -> void:
	var multiplier: float = 1.0 + (player.stats.combo * 0.1)

	if note_shot.note.tone_played != note.tone_played:
		player.stats.combo = 0
	else:
		player.stats.combo += 1
		player.stats.score += int(base_points * multiplier)
		queue_free()


func _physics_process(_delta: float) -> void:
	nav_agent_node.target_position = player.global_position
	var next_path_position: Vector2 = nav_agent_node.get_next_path_position()
	if nav_agent_node.is_navigation_finished() or attacking:
		velocity = Vector2.ZERO
	else:
		velocity = global_position.direction_to(next_path_position) * speed
	move_and_slide()
	if attacking and attacking.has_method("take_damage"):
		attacking.take_damage()


func _on_attack_range_body_entered(body: Node2D) -> void:
	if body.is_in_group("players"):
		attacking = body


func _on_attack_range_body_exited(body: Node2D) -> void:
	if body.is_in_group("players"):
		attacking = null
