extends Resource
class_name PlayerStats

signal health_change(cur_health: int, base_health: int)
signal combo_change(cur_combo: int)
signal score_change(cur_score: int)
signal chord_charge_change(cur_charge: float)
signal groove_change(cur_groove: int)

## Right notes needed to fill the chord meter.
const NOTES_PER_CHORD: int = 10

var combo: int:
	set(value):
		combo = value
		max_combo = maxi(max_combo, combo)
		combo_change.emit(combo)

var score: int:
	set(value):
		score = value
		score_change.emit(score)

var health: int:
	set(value):
		health = clamp(value, 0, base_health)
		health_change.emit(health, base_health)

## 0 is empty, 1 is a chord ready to play.
var chord_charge: float:
	set(value):
		chord_charge = clampf(value, 0.0, 1.0)
		chord_charge_change.emit(chord_charge)

## How many right notes in a row were played on the beat.
var groove: int:
	set(value):
		groove = value
		max_groove = maxi(max_groove, groove)
		groove_change.emit(groove)

var max_groove: int
var damage_taken: int
var notes_per_chord: int = NOTES_PER_CHORD
var max_combo: int
var notes_played: int
var notes_hit: int
## Wrong notes in the phrases of a boss, chords that were struck, and the most enemies one chord took and one flash went through.
var boss_mistakes: int
var chords_struck: int
var best_strike: int
var best_flash: int
var time_survived: float

@export var base_health: int = 10
@export var base_speed: int = 1000


func reset() -> void:
	health = base_health
	combo = 0
	max_combo = 0
	groove = 0
	max_groove = 0
	damage_taken = 0
	notes_per_chord = NOTES_PER_CHORD
	score = 0
	chord_charge = 0.0
	notes_played = 0
	notes_hit = 0
	boss_mistakes = 0
	chords_struck = 0
	best_strike = 0
	best_flash = 0
	time_survived = 0.0


func get_multiplier() -> float:
	return 1.0 + combo * 0.1


## On the beat it counts twice, for the combo and for the chord.
func add_right_note(on_beat: bool = false, beat_worth: int = 2) -> void:
	notes_hit += 1
	groove = groove + 1 if on_beat else 0
	# In one step, or whoever shows the first would be overtaken by the second.
	combo += 2 if on_beat else 1
	# Rounding matters: ten steps of 0.1 add up to just under 1, and so do three thirds.
	var charge: float = chord_charge + float(beat_worth if on_beat else 1) / notes_per_chord
	chord_charge = charge if charge < 0.999 else 1.0


func get_accuracy() -> float:
	return float(notes_hit) / notes_played if notes_played else 0.0
