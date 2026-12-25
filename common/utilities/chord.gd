extends RefCounted
class_name Chord

const SIZE: int = 3

## Semitones of the second and third note above the root.
const TRIADS: Dictionary = {
	"major": [4, 7],
	"minor": [3, 7],
	"diminished": [3, 6],
	"augmented": [4, 8],
}


## "C major", "A minor"... or "" if the notes are not a triad. Neither order nor octave matters.
static func get_chord_name(notes: Array[Note]) -> String:
	for root in notes:
		var intervals: Array = []
		for note in notes:
			intervals.append(posmod(note.get_pitch_class() - root.get_pitch_class(), 12))
		intervals.sort()
		for quality in TRIADS:
			if intervals == [0] + TRIADS[quality]:
				return "%s %s" % [Note.new(root.get_pitch_class()).get_display_name(), quality]
	return ""


## Whether playing this note next can still end in a triad.
static func can_continue(notes: Array[Note], next: Note) -> bool:
	var chord: Array[Note] = notes.duplicate()
	chord.append(next)
	if chord.size() >= SIZE:
		return get_chord_name(chord) != ""
	for pitch in 12:
		if can_continue(chord, Note.new(pitch)):
			return true
	return false


## Every major and minor triad made only of these tones.
static func get_triads(tones: Array) -> Array:
	var triads: Array = []
	for root in 12:
		for quality in ["major", "minor"]:
			var triad: Array = [root, (root + TRIADS[quality][0]) % 12, (root + TRIADS[quality][1]) % 12]
			if triad.all(func(tone: int) -> bool: return tone in tones):
				triads.append(triad)
	return triads


## The tones have to contain a triad.
static func random_triad(tones: Array) -> Array[Note]:
	return Note.from_tones(get_triads(tones).pick_random())
