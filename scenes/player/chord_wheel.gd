extends Node2D
## Shown around the ship while choosing a chord: the twelve notes in a circle, with the ones that can
## still lead to a triad lit up. The chosen notes are joined, so a finished chord is a triangle.
## The dots outside each note count the enemies' notes it would take.

const FONT: Font = preload("res://assets/fonts/orbitron_bold.tres")
const WHEEL_RADIUS: float = 215.0
const NOTE_RADIUS: float = 34.0

var chosen: Array[Note] = []
## Pitch classes that can be played next.
var playable: Array[int] = []


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _on_player_chord_change(notes: Array[Note], is_open: bool) -> void:
	visible = is_open
	chosen = notes
	playable.clear()
	for pitch in 12:
		if notes.is_empty() or Chord.can_continue(notes, Note.new(pitch)):
			playable.append(pitch)


func _draw() -> void:
	draw_circle(Vector2.ZERO, WHEEL_RADIUS, Color(1, 1, 1, 0.12), false, 3.0, true)
	for i in chosen.size():
		for j in range(i + 1, chosen.size()):
			draw_polyline_colors(
				[_get_place(chosen[i].get_pitch_class()), _get_place(chosen[j].get_pitch_class())],
				[chosen[i].get_color(), chosen[j].get_color()],
				7.0,
				true,
			)
	for pitch in 12:
		_draw_note(Note.new(pitch))
	_draw_enemy_notes()


func _draw_enemy_notes() -> void:
	var counts: PackedInt32Array = []
	counts.resize(12)
	for enemy in get_tree().get_nodes_in_group("enemies"):
		for note in enemy.notes:
			var pitch: int = note.get_pitch_class()
			var outward: Vector2 = _get_place(pitch).normalized()
			draw_circle(_get_place(pitch) + outward * (NOTE_RADIUS + 14.0 + counts[pitch] * 15.0), 5.0, note.get_color(), true, -1.0, true)
			counts[pitch] += 1


func _get_place(pitch: int) -> Vector2:
	return Vector2.from_angle(TAU / 12.0 * pitch - PI / 2.0) * WHEEL_RADIUS


func _draw_note(note: Note) -> void:
	var pitch: int = note.get_pitch_class()
	var place: Vector2 = _get_place(pitch)
	var is_chosen: bool = chosen.any(func(other: Note) -> bool: return other.get_pitch_class() == pitch)
	var color: Color = note.get_color()
	if not is_chosen and pitch not in playable:
		color.a = 0.18
	var radius: float = NOTE_RADIUS * 1.25 if is_chosen else NOTE_RADIUS
	draw_circle(place, radius, Color(0.02, 0.02, 0.05, 0.95), true, -1.0, true)
	draw_circle(place, radius, color, false, 6.0 if is_chosen else 4.0, true)
	var text: String = note.get_display_name()
	var width: float = FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	draw_string(FONT, place + Vector2(-width / 2.0, 9.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color.WHITE if is_chosen else color)
