extends Control
## How a run of the endless mode went, on the game over screen. The stages are notes on a staff: the higher, the
## longer the combo. They come one after the other and can be heard, so every run is a little tune of its own.
## Under it are its numbers, what was picked, and the goals.

const Upgrades = preload("res://scenes/player/upgrades.gd")
const Goals = preload("res://scenes/player/goals.gd")
const FONT: Font = preload("res://assets/fonts/orbitron_bold.tres")
const GOLD: Color = Color(1.0, 0.84, 0.3)
const SOFT: Color = Color(0.82, 0.81, 0.95)
const PINK: Color = Color(1.0, 0.36, 0.92)
const RED: Color = Color(1.0, 0.32, 0.32)
## Between two lines of the staff, and where the top one is.
const LINE_GAP: float = 18.0
const STAFF_TOP: float = 82.0
const LEFT: float = 40.0
const WIDEST_STEP: float = 110.0
## Seconds from one note to the next, and for all of them.
const NOTE_SECONDS: float = 0.17
const TUNE_SECONDS: float = 2.6
## Semitones over C, from the bottom line of the staff to the top one, and the colors that go with them.
const TUNE: Array[int] = [0, 2, 4, 7, 9, 12, 14, 16, 19]
const NUMBERS_TOP: float = 232.0
const LISTS_TOP: float = 322.0
const GOALS_SHOWN: int = 3

var stages: Array[Dictionary] = []
## Pairs of a name and a value.
var numbers: Array[Array] = []
## What would have helped against the one that ended it.
var hint: String = ""
var upgrades: Dictionary = {}
var goals: Goals
var age: float = 0.0
var heard: int = 0


func show_run(new_goals: Goals, stats: PlayerStats, new_upgrades: Dictionary, new_hint: String) -> void:
	hint = new_hint
	goals = new_goals
	stages = goals.stages
	upgrades = new_upgrades
	var seconds: int = int(stats.time_survived)
	numbers = [
		["STAGE", str(stages.size())],
		["TIME", "%d:%02d" % [seconds / 60, seconds % 60]],
		["BEST COMBO", str(stats.max_combo)],
		["ACCURACY", "%d%%" % roundi(stats.get_accuracy() * 100.0)],
		["ON THE BEAT", "%d IN A ROW" % stats.max_groove],
		["CHORDS", str(stats.chords_struck)],
	]
	age = 0.0
	heard = 0


## How high the note of a stage is, from 0 to 8. The longest combo of the run is at the top.
func get_height(index: int) -> int:
	var best: int = 1
	for stage in stages:
		best = maxi(best, stage.combo)
	# Of the root, or one long combo would leave all others on the lowest line.
	return roundi((TUNE.size() - 1) * sqrt(float(stages[index].combo) / best))


func _get_note_seconds() -> float:
	return minf(NOTE_SECONDS, TUNE_SECONDS / maxi(stages.size(), 1))


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	# The ship may have been lost in slow motion.
	age += delta / Engine.time_scale
	queue_redraw()
	if heard < stages.size() and age >= 0.5 + heard * _get_note_seconds():
		var semitones: int = TUNE[get_height(heard)]
		Audio.play("notes/c", 2.0 ** (semitones / 12.0), -5.0)
		if stages[heard].boss:
			Audio.play("notes/c", 2.0 ** (semitones / 12.0 - 1.0), -5.0)
		heard += 1


func _draw() -> void:
	_draw_centered(Vector2(size.x / 2.0, 12), hint, 20, SOFT)
	_draw_staff()
	for i in numbers.size():
		var middle: float = size.x / numbers.size() * (i + 0.5)
		_draw_centered(Vector2(middle, NUMBERS_TOP + 28.0), numbers[i][1], 30, Color.WHITE)
		_draw_centered(Vector2(middle, NUMBERS_TOP + 54.0), numbers[i][0], 18, SOFT)
	_draw_upgrades(Rect2(LEFT, LISTS_TOP, size.x * 0.44 - LEFT, size.y - LISTS_TOP))
	_draw_goals(Rect2(size.x * 0.5, LISTS_TOP, size.x * 0.5 - LEFT, size.y - LISTS_TOP))


func _draw_staff() -> void:
	var bottom: float = STAFF_TOP + 4.0 * LINE_GAP
	for i in 5:
		draw_line(Vector2(LEFT, STAFF_TOP + i * LINE_GAP), Vector2(size.x - LEFT, STAFF_TOP + i * LINE_GAP), Color(SOFT, 0.22), 2.0)
	var step: float = minf((size.x - 2.0 * LEFT - 60.0) / maxi(stages.size(), 1), WIDEST_STEP)
	for i in heard:
		var since: float = age - 0.5 - i * _get_note_seconds()
		var hit: float = exp(-maxf(since, 0.0) * 7.0)
		var level: int = get_height(i)
		var color: Color = Note.new(TUNE[level] % 12).get_color()
		var at: Vector2 = Vector2(LEFT + step * (i + 0.5), bottom - level * LINE_GAP / 2.0)
		# In the upper half the stem goes down, as it is written.
		var up: float = -1.0 if level < 4 else 1.0
		draw_line(at + Vector2(-9.0 * up, 0), at + Vector2(-9.0 * up, 46.0 * up), color, 3.0, true)
		draw_circle(at, 11.0 + 7.0 * hit, color.lerp(Color.WHITE, hit), true, -1.0, true)
		if stages[i].boss:
			draw_circle(at, 18.0 + 7.0 * hit, GOLD, false, 3.0, true)
		_draw_centered(Vector2(at.x, bottom + 39.0), str(i + 1), 18, GOLD if stages[i].boss else SOFT)
		if stages[i].lost:
			_draw_centered(Vector2(at.x, bottom + 59.0), "-%d" % stages[i].lost, 18, RED)
	if heard == stages.size():
		# The double bar at the end of every piece.
		var end: float = LEFT + step * stages.size() + 14.0
		draw_line(Vector2(end, STAFF_TOP), Vector2(end, bottom), RED, 3.0)
		draw_line(Vector2(end + 11.0, STAFF_TOP), Vector2(end + 11.0, bottom), RED, 8.0)
	draw_string(FONT, Vector2(LEFT, 54), "YOUR RUN, PLAYED BACK", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, PINK)
	draw_string(FONT, Vector2(LEFT, 54), "HIGHER: LONGER COMBO     RED: HEALTH LOST     RING: A BOSS", HORIZONTAL_ALIGNMENT_RIGHT, size.x - 2.0 * LEFT, 17, Color(SOFT, 0.75))


## One after the other, in as many lines as they need. A duet is golden, and what was used up is faint.
func _draw_upgrades(place: Rect2) -> void:
	draw_string(FONT, place.position + Vector2(0, 14), "YOU TOOK", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, PINK)
	var at: Vector2 = Vector2(0, 44)
	for id: String in upgrades:
		if id == "encore":
			continue
		var text: String = Upgrades.LIST[id].title + (" ×%d" % upgrades[id] if upgrades[id] > 1 else "")
		var width: float = FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		if at.x + width > place.size.x:
			at = Vector2(0, at.y + 30.0)
		draw_string(FONT, place.position + at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, GOLD if Upgrades.is_duet(id) else Color(1, 1, 1, 0.9 if upgrades[id] else 0.4))
		at.x += width + 26.0
	if at == Vector2(0, 44):
		draw_string(FONT, place.position + at, "Nothing. The first power-ups come after stage 1.", HORIZONTAL_ALIGNMENT_LEFT, place.size.x, 18, SOFT)


func _draw_goals(place: Rect2) -> void:
	if not goals:
		return
	draw_string(FONT, place.position + Vector2(0, 14), "GOALS" if goals.reached else "GOALS FOR THE NEXT ONE", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, PINK)
	var ids: Array[String] = goals.get_highlights(GOALS_SHOWN)
	if ids.is_empty():
		draw_string(FONT, place.position + Vector2(0, 44), "You have reached every single one. Bravo.", HORIZONTAL_ALIGNMENT_LEFT, place.size.x, 18, GOLD)
	for i in ids.size():
		var goal: Dictionary = Goals.LIST[ids[i]]
		var is_reached: bool = ids[i] in goals.reached
		var at: Vector2 = place.position + Vector2(0, 42.0 + i * 46.0)
		draw_string(FONT, at, goal.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, GOLD if is_reached else Color.WHITE)
		var state: String = "REACHED!" if is_reached else "%s%d OF %d" % ["SO CLOSE:  " if goals.get_share(ids[i]) >= Goals.CLOSE else "", goals.counts.get(ids[i], 0), goal.amount]
		draw_string(FONT, at, state, HORIZONTAL_ALIGNMENT_RIGHT, place.size.x, 16, GOLD if is_reached or goals.get_share(ids[i]) >= Goals.CLOSE else SOFT)
		draw_string(FONT, at + Vector2(0, 20), goal.text, HORIZONTAL_ALIGNMENT_LEFT, place.size.x, 17, SOFT)


func _draw_centered(baseline: Vector2, text: String, font_size: int, color: Color) -> void:
	var width: float = FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(FONT, baseline - Vector2(width / 2.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
