extends CharacterBody2D

@onready var nav_agent_node: NavigationAgent2D = $NavigationAgent2D
@onready var label_node: Label = $Label
@export var speed: int = 100
var player: CharacterBody2D
var note: Note


func _ready():
	player = get_tree().get_first_node_in_group("player") as CharacterBody2D
	note = Note.new(randi_range(0, Note.tone.keys().size() - 1))
	label_node.text = note.get_note_tone().to_upper()
	modulate = note.get_color()


func note_shot_hit(note_shot: Node2D) -> void:
	if note_shot.note.tone_played == note.tone_played:
		note_shot.queue_free()
		queue_free()


func _physics_process(delta: float) -> void:
	nav_agent_node.target_position = player.global_position
	var next_path_position: Vector2 = nav_agent_node.get_next_path_position()
	if nav_agent_node.is_navigation_finished():
		velocity = Vector2.ZERO
	elif global_position.distance_to(next_path_position) > 1.0:
		velocity = global_position.direction_to(next_path_position) * speed
	move_and_collide(velocity * delta)
