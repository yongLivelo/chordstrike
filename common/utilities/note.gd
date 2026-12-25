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

# Spread around the colour wheel at similar brightness, so no two notes look alike and none sinks into the dark.
const TONE_COLORS: Dictionary = {
	tone.C: Color(1.0, 0.13, 0.2),
	tone.CS: Color(1.0, 0.36, 0.22),
	tone.D: Color(1.0, 0.52, 0.05),
	tone.DS: Color(1.0, 0.74, 0.12),
	tone.E: Color(0.98, 0.98, 0.2),
	tone.F: Color(0.25, 1.0, 0.3),
	tone.FS: Color(0.1, 1.0, 0.85),
	tone.G: Color(0.12, 0.6, 1.0),
	tone.GS: Color(0.36, 0.42, 1.0),
	tone.A: Color(0.56, 0.28, 1.0),
	tone.AS: Color(0.78, 0.36, 1.0),
	tone.B: Color(1.0, 0.36, 0.92),
	tone.C2: Color(1.0, 0.66, 0.7),
}

var tone_played: tone
## Shift and E play an F, so the tone alone doesn't tell which key it was.
var with_shift: bool = false


func _init(tone_played_arg: tone) -> void:
	tone_played = tone_played_arg


func get_note_tone() -> String:
	return tone.find_key(tone_played).to_lower()


func get_display_name() -> String:
	return tone.find_key(tone_played).replace("S", "#")


func get_color() -> Color:
	return TONE_COLORS[tone_played]


func is_natural() -> bool:
	return tone_played in NOTE_NATURAL_TONES


## The same note in any octave has the same pitch class, so C and C2 are equal here.
func get_pitch_class() -> int:
	return tone_played % 12


func turn_accidental() -> void:
	tone_played = tone_played + 1 as tone
	with_shift = true


static func all_natural_tones() -> Array[Note]:
	return from_tones(NOTE_NATURAL_TONES)


static func from_tones(tones: Array) -> Array[Note]:
	var notes: Array[Note] = []
	for t in tones:
		notes.append(Note.new(t))
	return notes
