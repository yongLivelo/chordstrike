extends RefCounted
class_name Note

enum tone {
	C,
	CS,
	D,
	DS,
	E,
	F,
	FS,
	G,
	GS,
	A,
	AS,
	B,
	C2,
}
const NOTE_NATURAL_TONES: Array[tone] = [tone.C, tone.D, tone.E, tone.F, tone.G, tone.A, tone.B]

var tone_played: tone


func _init(tone_played_arg: tone) -> void:
	tone_played = tone_played_arg


func get_note_tone() -> String:
	return tone.find_key(tone_played).to_lower()


func turn_accidental() -> void:
	tone_played = tone_played + 1 as tone


static func all_natural_tones() -> Array[Note]:
	var notes: Array[Note] = []
	for t in NOTE_NATURAL_TONES:
		notes.append(Note.new(t))
	return notes


func get_color() -> Color:
	var base: Color
	match tone_played:
		tone.C:
			base = Color.RED
		tone.CS:
			base = Color(0.75, 0.125, 0)
		tone.D:
			base = Color.ORANGE
		tone.DS:
			base = Color(0.9, 0.6, 0)
		tone.E:
			base = Color.YELLOW
		tone.F:
			base = Color.GREEN
		tone.FS:
			base = Color(0.3, 0.6, 0.6)
		tone.G:
			base = Color.BLUE
		tone.GS:
			base = Color(0.25, 0.25, 0.75)
		tone.A:
			base = Color.INDIGO
		tone.AS:
			base = Color(0.4, 0.25, 0.7)
		tone.B:
			base = Color(0.93, 0.55, 0.93)
		tone.C2:
			base = Color.RED
		_:
			base = Color.WHITE
	return base * 2.0
