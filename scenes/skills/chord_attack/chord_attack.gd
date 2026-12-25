extends Node2D
## A ring that sweeps outward from the player. Enemies it passes lose the notes that are in the chord,
## and the rest are thrown back.

const MAX_RADIUS: float = 1250.0
const SECONDS: float = 0.7

@onready var light_node: PointLight2D = $PointLight2D
var notes: Array[Note]
var radius: float = 0.0
var strength: float = 1.0
var enemies_hit: Array[Node] = []


func _ready() -> void:
	var tween: Tween = create_tween().set_parallel()
	tween.tween_property(self, "radius", MAX_RADIUS, SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "strength", 0.0, SECONDS).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(queue_free)
	Audio.play("sfx/chord_strike")
	for note in notes:
		Audio.play("notes/" + note.get_note_tone(), 2.0, -5.0)
		get_tree().call_group("arena", "ripple", global_position, note.get_color(), 0.45)


func _physics_process(_delta: float) -> void:
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy not in enemies_hit and global_position.distance_to(enemy.global_position) < radius:
			enemies_hit.append(enemy)
			enemy.chord_hit(notes)


func _process(_delta: float) -> void:
	light_node.energy = strength * 1.5
	queue_redraw()


func _draw() -> void:
	for i in notes.size():
		var color: Color = notes[i].get_color()
		draw_circle(Vector2.ZERO, maxf(radius - i * 34.0, 1.0), Color(color, strength), false, 16.0 * strength + 2.0, true)
