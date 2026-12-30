extends EnemyNote
## Half a bar in one note. Kill it, and the two quarters it is made of jump out: its neighbours in the scale.

const NOTE_SCENE: String = "note"
const RADIUS: float = 44.0
## The quarters fly apart, so there is room to walk between them.
const THROW: float = 1100.0


func _die(color: Color) -> void:
	super(color)
	var scale_tones: Array = tones.duplicate()
	scale_tones.sort()
	var middle: int = scale_tones.find(notes_before)
	var side: Vector2 = player.global_position.direction_to(global_position).orthogonal()
	for way in [-1, 1]:
		var tone: int = scale_tones[posmod(middle + way, scale_tones.size())]
		var quarter: EnemyNote = player.get_node("Path2D").spawn(NOTE_SCENE, [tone], global_position + side * way * 40.0)
		quarter.speed = int(speed * 1.15)
		quarter.push((side * way + player.global_position.direction_to(global_position)).normalized() * THROW)


## The tone it had, for its neighbours.
var notes_before: int = 0


func _remove_note(index: int) -> void:
	notes_before = notes[index].tone_played
	super(index)


## As it is written: hollow, with a stem and no flag, and the seam where it breaks.
func _draw() -> void:
	if notes.is_empty():
		return
	_draw_rush()
	var color: Color = notes[0].get_color()
	_draw_stem(RADIUS, 0, color)
	_draw_head(Vector2.ZERO, RADIUS, notes[0])
	for way in [-1, 1]:
		var middle: float = PI / 2.0 + way * PI / 2.0
		draw_arc(Vector2.ZERO, RADIUS + 11.0 + 3.0 * sin(age * 6.0), middle - 1.1, middle + 1.1, 20, Color(color, 0.75), 4.0, true)
