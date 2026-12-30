extends EnemyNote
## Two notes in one that take turns. Only the one it shows can be played.

const SECONDS_PER_TURN: float = 1.25
## A shot that was on its way when it turned still counts.
const GRACE: float = 0.4

var other: Note
var since_turn: float = 0.0


## Two neighbours, as in a real trill.
func _pick_notes() -> Array[Note]:
	var first: int = tones.pick_random()
	other = Note.new(_get_neighbour(first, 1))
	return [Note.new(first)]


func _process(delta: float) -> void:
	super(delta)
	since_turn += delta
	if since_turn >= SECONDS_PER_TURN and notes:
		since_turn = 0.0
		var shown: Note = notes[0]
		notes[0] = other
		other = shown


func _find_note(shot: Note) -> int:
	return 0 if super(shot) == 0 or notes and since_turn < GRACE and other.tone_played == shot.tone_played else -1


## Hops from one foot to the other.
func _get_walk_velocity(direction: Vector2) -> Vector2:
	return direction * speed * (1.0 + 0.5 * sin(TAU * since_turn / SECONDS_PER_TURN))


func _draw() -> void:
	if notes.is_empty():
		return
	_draw_rush()
	var color: Color = notes[0].get_color()
	# When it turns. Under the head, or it would cross out the key.
	draw_arc(Vector2.ZERO, 49.0, -PI / 2.0, -PI / 2.0 + TAU * (1.0 - since_turn / SECONDS_PER_TURN), 40, Color(other.get_color(), 0.9), 5.0, true)
	var turned: float = clampf(since_turn / 0.18, 0.0, 1.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(lerpf(0.15, 1.0, turned), 1.0))
	_draw_head(Vector2.ZERO, 38.0, notes[0])
	draw_set_transform(Vector2.ZERO)
	# What comes next.
	draw_circle(Vector2(0, -66), 13.0, Color(other.get_color(), 0.35), true, -1.0, true)
	_draw_text(Vector2(0, -66), other.get_display_name(), 15, other.get_color().lerp(Color.WHITE, 0.4))
	_draw_text(Vector2(0, -92), "tr~", 20, color)
