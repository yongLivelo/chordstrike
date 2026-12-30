extends EnemyNote
## Gets louder for as long as it lives: bigger, faster and with one more hit to take at every step.

const DYNAMICS: Array[String] = ["p", "mf", "f", "ff"]
const SECONDS_PER_STEP: float = 3.2
const LOUD_DAMAGE: int = 2

@onready var attack_shape_node: CollisionShape2D = $AttackRange/CollisionShape2D
var until_louder: float = SECONDS_PER_STEP
var radius: float = 30.0


func _process(delta: float) -> void:
	super(delta)
	until_louder -= delta
	# Without notes it has just been killed.
	if until_louder <= 0.0 and notes and notes.size() < DYNAMICS.size():
		until_louder = SECONDS_PER_STEP
		notes.append(notes[0])
		flash = 0.6
	radius = lerpf(radius, 20.0 + notes.size() * 11.0, 1.0 - exp(-9.0 * delta))
	(collision_shape_node.shape as CircleShape2D).radius = radius
	(attack_shape_node.shape as CircleShape2D).radius = radius + 6.0
	damage = LOUD_DAMAGE if notes.size() >= 3 else 1


func _get_walk_velocity(direction: Vector2) -> Vector2:
	return direction * speed * (0.75 + 0.25 * notes.size())


func _draw() -> void:
	if notes.is_empty():
		return
	_draw_rush()
	var color: Color = notes[0].get_color()
	# The hairpin that marks a crescendo, opening toward where it is going.
	var back: Vector2 = -velocity.normalized() if velocity else Vector2.LEFT
	var tip: Vector2 = back * (radius * 2.0 + 34.0)
	for side in [-1, 1]:
		draw_line(tip, back.orthogonal() * radius * side, Color(color, 0.8), LINE_WIDTH, true)
	for i in range(1, notes.size()):
		draw_circle(Vector2.ZERO, radius + 9.0 * i + 3.0 * sin(age * 9.0 - i), Color(color, 0.5 - 0.12 * i), false, 3.0, true)
	_draw_head(Vector2.ZERO, radius, notes[0])
	_draw_text(Vector2(0, radius + 30.0), DYNAMICS[notes.size() - 1], 22, color)
