extends EnemyNote
## It doesn't fight. It walks around the ship at a distance, and with every beat of its baton the others run.
## Without an orchestra it has to come itself.

const DISTANCE: float = 470.0
const SECONDS_PER_BEAT: float = 3.4
const RUSH_SECONDS: float = 1.1
## The baton goes up this long before it comes down.
const RAISE_SECONDS: float = 0.8

var until_beat: float = SECONDS_PER_BEAT


func _pick_notes() -> Array[Note]:
	return Note.from_tones([tones.pick_random(), tones.pick_random()])


func _get_orchestra() -> Array:
	return get_tree().get_nodes_in_group("enemies").filter(func(other: EnemyNote) -> bool:
		return other.can_resonate and other.scene_file_path != scene_file_path)


func _process(delta: float) -> void:
	super(delta)
	until_beat -= delta
	if until_beat > 0.0:
		return
	until_beat = SECONDS_PER_BEAT
	var orchestra: Array = _get_orchestra()
	if orchestra.is_empty() or player.stats.health == 0:
		return
	Audio.play("sfx/ui_click", 0.5, 4.0)
	get_tree().call_group("arena", "ripple", global_position, Color.WHITE, 0.6)
	for other: EnemyNote in orchestra:
		other.rush = RUSH_SECONDS


## Keeping away must not take it out of the arena, where nobody can see it.
func _physics_process(delta: float) -> void:
	super(delta)
	global_position = global_position.clamp(-Arena.HALF_SIZE, Arena.HALF_SIZE)


func _get_walk_velocity(direction: Vector2) -> Vector2:
	var distance: float = global_position.distance_to(player.global_position)
	if _get_orchestra().is_empty():
		return direction * speed
	return (direction * clampf((distance - DISTANCE) / 120.0, -1.0, 1.0) + direction.orthogonal() * 0.6).limit_length() * speed


func _draw() -> void:
	if notes.is_empty():
		return
	var color: Color = notes[0].get_color()
	# Tails, and a baton that goes up before it comes down.
	for side in [-1, 1]:
		draw_colored_polygon([Vector2(side * 8, 30), Vector2(side * 34, 26), Vector2(side * 30, 74)], Color(0.85, 0.85, 1.0, 0.8))
	var raised: float = clampf(1.0 - until_beat / RAISE_SECONDS, 0.0, 1.0)
	var fallen: float = clampf((SECONDS_PER_BEAT - until_beat) / 0.12, 0.0, 1.0)
	var angle: float = lerpf(-0.3, -1.9, raised) if raised else lerpf(-1.9, 0.4 - 0.7 * minf((SECONDS_PER_BEAT - until_beat), 1.0), fallen)
	var hand: Vector2 = Vector2(44, 4)
	draw_line(hand, hand + Vector2.from_angle(angle) * 62.0, Color.WHITE, 5.0, true)
	draw_circle(hand, 8.0, color, true, -1.0, true)
	if raised:
		draw_circle(Vector2.ZERO, 58.0 + 40.0 * (1.0 - raised), Color(1, 1, 1, 0.7 * raised), false, 4.0, true)
	_draw_head(Vector2.ZERO, 36.0, notes[0])
	if notes.size() > 1:
		_draw_head(Vector2(0, -56), 20.0, notes[1])
