extends EnemyNote
## Three notes of a chord. They fall in any order, or all at once to the right chord attack.

const HEAD_RADIUS: float = 29.0
const DISTANCE: float = 47.0
const NAME_HEIGHT: float = 108.0

## Direction of each remaining note from the centre, in the same order as `notes`.
var corners: Array[float] = [0.0, TAU / 3.0, TAU * 2.0 / 3.0]
var chord_name: String


func _pick_notes() -> Array[Note]:
	var triad: Array[Note] = Chord.random_triad(tones)
	chord_name = Chord.get_chord_name(triad).to_upper()
	return triad


func _remove_note(index: int) -> void:
	get_tree().call_group("arena", "burst", global_position + _get_corner(index), notes[index].get_color(), 0.5)
	corners.remove_at(index)
	super(index)


func _get_corner(index: int) -> Vector2:
	return Vector2.from_angle(corners[index] + age * 0.7) * DISTANCE


func _draw() -> void:
	_draw_rush()
	for i in notes.size():
		for j in range(i + 1, notes.size()):
			var points: PackedVector2Array = [_get_corner(i), _get_corner(j)]
			var colors: PackedColorArray = [notes[i].get_color(), notes[j].get_color()]
			draw_polyline_colors(points, colors, LINE_WIDTH, true)
	for i in notes.size():
		_draw_head(_get_corner(i), HEAD_RADIUS, notes[i])
	_draw_text(Vector2(0, -NAME_HEIGHT), chord_name, 22, Color.WHITE)
