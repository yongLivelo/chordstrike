extends EnemyNote
## One note that has to be repeated quickly. If the player pauses, the hits it took grow back.

const REPEATS: int = 3
const RECOVER_SECONDS: float = 1.4

var since_hit: float = 0.0


func _pick_notes() -> Array[Note]:
	var note: Note = Note.new(tones.pick_random())
	var repeats: Array[Note] = []
	for i in REPEATS:
		repeats.append(note)
	return repeats


func _remove_note(index: int) -> void:
	since_hit = 0.0
	super(index)


func _process(delta: float) -> void:
	super(delta)
	since_hit += delta
	if since_hit > RECOVER_SECONDS and notes.size() < REPEATS:
		since_hit = 0.0
		notes.append(notes[0])
		is_half_done = notes.size() < REPEATS


func _get_walk_velocity(direction: Vector2) -> Vector2:
	# Swerves from side to side on its way.
	return (direction + direction.orthogonal() * sin(age * 5.0) * 0.9) * speed


func _draw() -> void:
	if notes.is_empty():
		return
	_draw_rush()
	draw_set_transform(Vector2(randf_range(-3, 3), randf_range(-3, 3)))
	var color: Color = notes[0].get_color()
	_draw_stem(36.0, 0, color)
	# As in sheet music, slashes across the stem count the repeats.
	for i in notes.size():
		var center: Vector2 = Vector2(34, -76 + i * 15)
		draw_line(center + Vector2(-17, 7), center + Vector2(17, -7), color.lerp(Color.WHITE, flash), 7.0, true)
	_draw_head(Vector2.ZERO, 36.0, notes[0])
