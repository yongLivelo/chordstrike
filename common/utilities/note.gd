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


const TONE_COLORS: Dictionary = {
	tone.C: Color.RED,
	tone.CS: Color(1, 0.325, 0.286),
	tone.D: Color.ORANGE,
	tone.DS: Color(1, 0.682, 0.259),
	tone.E: Color.YELLOW,
	tone.F: Color.GREEN,
	tone.FS: Color(0, 1, 1),
	tone.G: Color.BLUE,
	tone.GS: Color(0.29, 0.25, 0.51),
	tone.A: Color.INDIGO,
	tone.AS: Color(0.394, 0.25, 0.755),
	tone.B: Color.VIOLET,
	tone.C2: Color.RED,
}


func get_color() -> Color:
	var base: Color = TONE_COLORS.get(tone_played, Color.WHITE)
	return base * 2.0
