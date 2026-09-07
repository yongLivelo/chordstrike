extends CharacterBody2D

signal health_changed(new_health_percentage: float)

@onready var note_shot_scene: PackedScene = load("res://scenes/skills/note_shot/NoteShot.tscn")
@onready var nav_agent_node: NavigationAgent2D = $NavigationAgent2D
@onready var cooldown_node: Timer = $Cooldown
@onready var invincibility_node: Timer = $Invincibility
@onready var animation_player_node: AnimationPlayer = $AnimationPlayer
@onready var marker_node: Marker2D = $Marker2D
@onready var audio_stream_player_node: AudioStreamPlayer2D = $AudioStreamPlayer2D
@export var health: int = 10
@export var speed: int = 500
var max_health: int = health
var cooldown: bool = false
var invincibility: bool = false
var target: Vector2 = global_position


func _ready():
	health_changed.emit(health)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		nav_agent_node.target_position = get_global_mouse_position()
		_lerp_look_at()

	for note in Note.all_natural_tones():
		if event.is_action_pressed("shoot-" + note.get_note_tone()) and not cooldown:
			if Input.is_action_pressed("shift"):
				note.turn_accidental()
			modulate = note.get_color()
			var tween = _lerp_look_at()
			await tween.finished

			_shoot_note_shot(note)


func _lerp_look_at() -> Tween:
	var desired_angle = global_position.direction_to(get_global_mouse_position()).angle()
	var tween: Tween = create_tween()
	tween.tween_method(
		func(t: float) -> void:
			rotation = lerp_angle(rotation, desired_angle, t),
		0.0,
		1.0,
		0.15,
	)
	return tween


func _shoot_note_shot(note: Note) -> void:
	play_dynamic_audio("res://assets/audio/notes/" + note.get_note_tone() + ".wav")
	cooldown = true
	cooldown_node.start()
	var note_shot_instance: Node = note_shot_scene.instantiate()
	note_shot_instance.global_position = marker_node.global_position
	note_shot_instance.direction = global_position.direction_to(marker_node.global_position)
	note_shot_instance.note = note
	get_tree().current_scene.add_child(note_shot_instance)


func play_dynamic_audio(file_path: String) -> void:
	var audio_stream: AudioStream = load(file_path) as AudioStream
	if audio_stream:
		audio_stream_player_node.stream = audio_stream
		audio_stream_player_node.play()
	else:
		print("Failed to load audio file at: ", file_path)


func _physics_process(_delta: float) -> void:
	var next_path_position: Vector2 = nav_agent_node.get_next_path_position()
	if nav_agent_node.is_navigation_finished():
		velocity = Vector2.ZERO
	else:
		velocity = global_position.direction_to(next_path_position) * speed

	move_and_slide()


func _on_invincibility_timeout() -> void:
	invincibility = false
	animation_player_node.stop()


func _on_cooldown_timeout() -> void:
	cooldown = false


func take_damage() -> void:
	if invincibility:
		return
	health -= 1
	health_changed.emit(health as float / max_health)
	invincibility_node.start()
	animation_player_node.play("player_damage")
	invincibility = true
