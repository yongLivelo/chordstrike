extends "res://scenes/story/rules/rule.gd"
## BETWEEN THE KEYS: the sharps are hidden, and only a shimmer is left of them. Holding Shift, which plays them,
## also shows them, and hides the others.

const HIDDEN: float = 0.2
## Naturals are never as hard to see: they were not hidden by anybody.
const BESIDE: float = 0.4
## One that comes near can be seen by anybody.
const SEEN_FROM: float = 420.0
const SEEN_TO: float = 230.0
const TURN_SECONDS: float = 0.12

## From 0 for the naturals to 1 for the sharps.
var shift: float = 0.0
var age: float = 0.0


func _ready() -> void:
	super()
	z_index = -1


func _process(delta: float) -> void:
	age += delta
	shift = move_toward(shift, float(Input.is_action_pressed("shift")), delta / TURN_SECONDS)
	for enemy: EnemyNote in get_enemies():
		if enemy.notes:
			# It fades in by itself first.
			enemy.modulate.a = minf(get_clearness(enemy), enemy.age / 0.5)
	queue_redraw()


func get_clearness(enemy: EnemyNote) -> float:
	if enemy.notes[0].is_natural():
		return lerpf(1.0, BESIDE, shift)
	var near: float = smoothstep(SEEN_FROM, SEEN_TO, enemy.global_position.distance_to(player.global_position))
	return maxf(lerpf(HIDDEN, 1.0, shift), near)


## The gap in the air where a hidden one is, so that nobody is bitten by nothing at all.
func _draw() -> void:
	draw_from_arena()
	for enemy: EnemyNote in get_enemies():
		if enemy.notes and not enemy.notes[0].is_natural():
			var turn: float = age * 1.5
			for i in 3:
				draw_arc(enemy.global_position, 50.0 + 4.0 * sin(age * 4.0), turn + TAU / 3.0 * i, turn + TAU / 3.0 * i + 1.1, 12, Color(0.8, 0.85, 1.0, 0.8 * (1.0 - shift)), 3.5, true)


func finish() -> void:
	super()
	for enemy: EnemyNote in get_enemies():
		enemy.modulate.a = 1.0
