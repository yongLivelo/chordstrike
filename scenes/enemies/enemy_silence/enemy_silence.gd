extends EnemyNote
## The end of the story. It holds the stolen song: phrases that have to be played in order,
## one note after the other, and at last a chord.

signal phrase_played(count: int)

const T: Dictionary = Note.tone
const RADIUS: float = 95.0
## What it holds. Other bosses hold other pieces.
var song: Array = Story.SONG
var final_chord: Array = [T.A, T.C, T.E]
var base_color: Color = Color(0.7, 0.72, 0.95)
var phrase: int = 0


func _init() -> void:
	can_resonate = false


func _pick_notes() -> Array[Note]:
	return Note.from_tones(song[0])


func _get_phrase() -> Array:
	return final_chord if is_final() else song[phrase]


func is_final() -> bool:
	return phrase == song.size()


func _process(delta: float) -> void:
	super(delta)
	# There is always another chance to strike the last chord.
	if is_final() and not player.chord_open and player.stats.health and player.stats.chord_charge < 1.0:
		player.stats.chord_charge = 1.0


func note_shot_hit(note_shot: Node2D) -> void:
	if is_final():
		flash = 1.0
		Audio.play("sfx/ui_move", 0.5)
		get_tree().call_group("arena", "popup", global_position, "ONLY A CHORD", base_color)
		return
	super(note_shot)


## A song has an order: only its next note counts.
func _find_note(shot: Note) -> int:
	return 0 if notes[0].tone_played == shot.tone_played else -1


func chord_hit(chord: Array[Note]) -> void:
	flash = 1.0
	var tones_struck: Array = chord.map(func(note: Note) -> int: return note.get_pitch_class())
	if is_final():
		if final_chord.all(func(tone: int) -> bool: return tone in tones_struck):
			_die(base_color)
		else:
			get_tree().call_group("arena", "popup", global_position, "A DIFFERENT CHORD", base_color)
		return
	var struck: int = phrase
	while phrase == struck and notes[0].get_pitch_class() in tones_struck:
		_remove_note(0)


func _remove_note(index: int) -> void:
	var color: Color = notes[index].get_color()
	notes.remove_at(index)
	is_half_done = not notes.is_empty()
	get_tree().call_group("arena", "burst", global_position, color, 0.5)
	if notes.is_empty():
		phrase += 1
		notes = Note.from_tones(final_chord if is_final() else song[phrase])
		# The last chord has to reach it, and its notes have to stay in sight.
		if not is_final():
			push(player.global_position.direction_to(global_position) * 1900.0)
		get_tree().call_group("arena", "burst", global_position, base_color, 2.0)
		Audio.play("sfx/combo_milestone", 0.8)
		phrase_played.emit(phrase)
		if is_final():
			player.stats.chord_charge = 1.0
			var keys: String = "  ".join(notes.map(NoteKeys.get_note_keys))
			get_tree().call_group("hud", "show_banner", "ONE LAST CHORD", "Press the key %s, then  %s" % [NoteKeys.get_key_name("chord").capitalize(), keys])


func _die(color: Color) -> void:
	get_tree().call_group("hud", "clear_banner")
	player._slow_down(0.2, 0.35)
	for i in 3:
		get_tree().call_group("arena", "burst", global_position + Vector2.from_angle(TAU / 3.0 * i) * 60.0, Note.new(final_chord[i]).get_color(), 2.0)
	super(color)


func _draw() -> void:
	if notes.is_empty():
		return
	draw_circle(Vector2.ZERO, RADIUS, Color(0.01, 0.01, 0.03, 0.96), true, -1.0, true)
	_draw_shell(base_color.lerp(Color.WHITE, flash))
	_draw_notes()


func _draw_shell(color: Color) -> void:
	for ring in 3:
		var radius: float = RADIUS + ring * 13.0 + 3.0 * sin(age * 2.0 + ring)
		var turn: float = age * [0.5, -0.8, 1.1][ring]
		for i in 5:
			draw_arc(Vector2.ZERO, radius, turn + TAU / 5.0 * i, turn + TAU / 5.0 * (i + 0.7), 14, Color(color, 0.8 - ring * 0.25), 5.0 - ring, true)


func _draw_notes() -> void:
	if is_final():
		for i in notes.size():
			_draw_head(Vector2.from_angle(TAU / 3.0 * i - PI / 2.0) * 47.0, 32.0, notes[i])
		return
	_draw_head(Vector2.ZERO, 46.0, notes[0])
	# The rest of the phrase floats above, in the order it has to be played.
	for i in range(1, notes.size()):
		_draw_small_note(i - notes.size() / 2.0, notes[i])


## Above it, that many places from the middle.
func _draw_small_note(place: float, note: Note) -> void:
	var center: Vector2 = Vector2(place * 50.0, -RADIUS - 74.0)
	draw_circle(center, 20.0, Color(0.02, 0.02, 0.05, 0.92), true, -1.0, true)
	draw_circle(center, 20.0, note.get_color(), false, 3.0, true)
	_draw_text(center, note.get_display_name(), 19, note.get_color().lerp(Color.WHITE, 0.55))
