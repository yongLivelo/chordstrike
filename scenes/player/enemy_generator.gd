extends Path2D
## Spawns enemies just out of sight. It does nothing until started: the endless mode follows the
## timeline below, faster and faster, and the story sets its own kinds and tones for each chapter.
## Whatever is new is practised before the horde brings it: a few single enemies, slow and harmless.

signal spawned(enemy: EnemyNote)

const SCENES: Dictionary = {
	"note": preload("res://scenes/enemies/enemy_note/EnemyNote.tscn"),
	"tremolo": preload("res://scenes/enemies/enemy_tremolo/EnemyTremolo.tscn"),
	"triad": preload("res://scenes/enemies/enemy_triad/EnemyTriad.tscn"),
	"rest": preload("res://scenes/enemies/enemy_rest/EnemyRest.tscn"),
	"crescendo": preload("res://scenes/enemies/enemy_crescendo/EnemyCrescendo.tscn"),
	"silence": preload("res://scenes/enemies/enemy_silence/EnemySilence.tscn"),
}
const Transition = preload("res://scenes/ui/hud/transition.gd")
const T: Dictionary = Note.tone
const SHARPS: Array = [T.CS, T.DS, T.FS, T.GS, T.AS, T.C2]
## What the endless mode adds, and when. Every step is a stage: a flight there, then a practice.
const TIMELINE: Array[Dictionary] = [
	{"from": 0.0, "title": "THREE NOTES. HOW HARD CAN IT BE?", "tones": [T.C, T.D, T.E]},
	{"from": 20.0, "title": "MORE NOTES, MORE PROBLEMS", "tones": [T.F, T.G]},
	{"from": 42.0, "title": "THE WHOLE SCALE WANTS YOU DEAD", "tones": [T.A, T.B]},
	{"from": 64.0, "title": "WHY IS IT SHAKING?", "kind": "tremolo", "weight": 4.0},
	{"from": 90.0, "title": "THEY BROUGHT FRIENDS", "kind": "triad", "weight": 4.0},
	{"from": 120.0, "title": "SHHH. IT HEARS YOU.", "kind": "rest", "weight": 1.5},
	{"from": 150.0, "title": "THE BLACK KEYS FOUND YOU", "tones": SHARPS},
	{"from": 185.0, "title": "EVERYTHING. LOUDER.", "kind": "crescendo", "weight": 3.0},
]
## By difficulty: how fast the timeline goes, how fast enemies move, and how long the wait between groups is.
## The speeds, the ship's own and the stop after a shot (its cooldown) belong together: whoever walks between two
## shots stays ahead of the horde, and whoever stands still doesn't. tests/bot.gd shows how that comes out.
const DIFFICULTIES: Array[Dictionary] = [
	{"pace": 0.5, "speed": 0.55, "wait": 2.2},
	{"pace": 1.0, "speed": 0.8, "wait": 1.7},
	{"pace": 1.5, "speed": 1.1, "wait": 1.0},
]
## In endless mode enemies get faster over this many seconds, up to MAX_SPEED_UP times their own speed.
const SPEED_UP_SECONDS: float = 480.0
const MAX_SPEED_UP: float = 1.8
## The horde comes in groups. In endless mode they get one enemy bigger every so many seconds, and the next one
## comes as soon as there are only that many extra enemies left.
const GROUP_SIZE: int = 3
const SECONDS_PER_EXTRA_ENEMY: float = 70.0
const SHORTEST_WAIT: float = 0.8
## The last kill of a stage leads straight into the flight to the next one.
const STAGE_WAIT: float = 0.25
## How far the others in a group are from the first, as a share of the way around the screen.
const GROUP_SPREAD: float = 0.05
const PRACTICE_SPEED: int = 90
## At most this many of the notes in a step are practised.
const MOST_NOTES: int = 3
## Before a practice the horde holds back until the field is empty, but not longer than this. Otherwise it would
## never come back for a player who only runs away.
const LONGEST_HOLD: float = 12.0
## Seconds between two new chords, at normal difficulty. Meanwhile triads only bring chords that are known.
const SECONDS_PER_CHORD: float = 60.0

## The chords practised in this run. Kept from one chapter of the story to the next, and cleared by the menu.
static var known_chords: Array = []

@onready var player: Player = get_parent()
@onready var path_follow_node: PathFollow2D = $PathFollow2D
@onready var marker_node: Marker2D = $PathFollow2D/Marker2D
@onready var enemy_generator_timer_node: Timer = $EnemyGeneratorTimer
@onready var difficulty: Dictionary = DIFFICULTIES[clampi(Settings.get_value("difficulty"), 0, 2)]

## Seconds between two groups, before the difficulty.
@export var starting_timer: float = 5.5
@export var max_enemies: int = 40

var is_endless: bool = false
## Position on the timeline, in seconds at normal difficulty.
var elapsed: float = 0.0
var next_step: int = 0
## How many stages have been flown to.
var stage: int = 0
## Weight of each kind that can appear, and what notes are picked from.
var kinds: Dictionary = {}
var tones: Array = []
## Steps still waiting for their practice, and for how long the first one has been.
var waiting: Array[Dictionary] = []
var held_back: float = 0.0
var since_chord: float = 0.0
var is_practising: bool = false
## What comes next in the practice: one enemy, and the notes to pick its own from, at a time.
var lesson_kind: String
var lessons: Array = []
var was_unbreakable: bool = false
## Where on the way around the screen the group comes from, or -1 for a new one. From all sides at once there
## would be no way out.
var side: float = -1.0
var random: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	set_physics_process(false)


func start_endless() -> void:
	is_endless = true
	kinds = {"note": 10.0}
	start()


func start() -> void:
	set_physics_process(true)
	enemy_generator_timer_node.start(1.0)


func stop() -> void:
	set_physics_process(false)
	enemy_generator_timer_node.stop()
	if is_practising:
		_end_practice()


func _physics_process(delta: float) -> void:
	if is_practising:
		if _count_enemies() == 0:
			if lessons:
				_spawn_next_lesson()
			else:
				_end_practice()
	# Not an "else": what is new after a practice has to be known before the horde can come.
	if is_practising:
		return
	if waiting:
		held_back += delta
	else:
		_look_for_news(delta * difficulty.pace)
	# Whoever clears the field quickly is not left waiting in front of an empty screen.
	var shortest: float = STAGE_WAIT if _is_stage_next() else SHORTEST_WAIT
	if _count_enemies() <= (0 if waiting else _get_extra_enemies()) and enemy_generator_timer_node.time_left > shortest:
		enemy_generator_timer_node.start(shortest)


func _look_for_news(delta: float) -> void:
	if is_endless:
		elapsed += delta
		if next_step < TIMELINE.size() and elapsed >= TIMELINE[next_step].from:
			waiting.append(TIMELINE[next_step])
			next_step += 1
	since_chord += delta
	if "triad" in kinds and (known_chords.is_empty() or since_chord >= SECONDS_PER_CHORD):
		since_chord = 0.0
		if _get_new_chords():
			waiting.append({"kind": "triad", "weight": kinds.triad})


func _on_timer_timeout() -> void:
	enemy_generator_timer_node.start(starting_timer * difficulty.wait)
	if is_practising:
		return
	if waiting:
		if _count_enemies() == 0 and player.stats.health:
			if _is_stage_next():
				_fly_to_stage()
			else:
				_practise_step(waiting.pop_front())
			return
		if held_back < LONGEST_HOLD:
			enemy_generator_timer_node.start(SHORTEST_WAIT)
			return
	side = -1.0
	for i in GROUP_SIZE + _get_extra_enemies():
		if _count_enemies() < max_enemies:
			var kind: String = _pick_kind()
			spawn(kind, known_chords.pick_random() if kind == "triad" else tones)


func _is_stage_next() -> bool:
	return is_endless and stage < next_step


## The practice comes after the flight. Until then nothing else goes on.
func _fly_to_stage() -> void:
	get_tree().call_group("hud", "fly_to_stage", stage, waiting[0].title)
	stage = next_step
	set_physics_process(false)
	enemy_generator_timer_node.start(Transition.FLIGHT_SECONDS)


func _get_extra_enemies() -> int:
	return int(elapsed / SECONDS_PER_EXTRA_ENEMY)


func _count_enemies() -> int:
	return get_tree().get_node_count_in_group("enemies")


func _practise_step(step: Dictionary) -> void:
	held_back = 0.0
	var kind: String = step.get("kind", "note")
	tones = tones + step.get("tones", [])
	if step.has("kind"):
		kinds[kind] = step.weight
	if kind == "triad":
		_practise_chord()
	elif step.has("kind"):
		practise(kind, [tones, tones])
		var enemy: EnemyNote = get_tree().get_first_node_in_group("enemies")
		get_tree().call_group("hud", "hold_banner", enemy.display_name, enemy.hint)
	else:
		practise(kind, step.tones.slice(0, MOST_NOTES).map(func(tone: int) -> Array: return [tone]))
		if step.tones == SHARPS:
			get_tree().call_group("hud", "hold_banner", "SHARPS", "Hold %s to see and play them" % NoteKeys.get_key_name("shift").capitalize())
		else:
			var notes: Array[Note] = Note.from_tones(step.tones)
			var names: Array = notes.map(func(note: Note) -> String: return note.get_display_name())
			get_tree().call_group("hud", "hold_banner", "  ".join(names), "Play them with  " + "  ".join(notes.map(NoteKeys.get_note_key)))


func _get_new_chords() -> Array:
	return Chord.get_triads(tones).filter(func(chord: Array) -> bool: return chord not in known_chords)


## Three times for the first chord of a run, which is also the first triad, and twice for the others.
func _practise_chord() -> void:
	var chord: Array = _get_new_chords().pick_random()
	practise("triad", [chord, chord, chord] if known_chords.is_empty() else [chord, chord])
	known_chords.append(chord)
	since_chord = 0.0
	var triad: Array[Note] = Note.from_tones(chord)
	for note in triad:
		Audio.play("notes/" + note.get_note_tone(), 1.0, -8.0)
	var names: Array = triad.map(func(note: Note) -> String: return note.get_display_name())
	var shift: String = NoteKeys.get_key_name("shift").capitalize() + "+"
	var keys: Array = triad.map(func(note: Note) -> String: return ("" if note.is_natural() else shift) + NoteKeys.get_note_key(note))
	get_tree().call_group("hud", "hold_banner", Chord.get_chord_name(triad).to_upper(), "Three notes in one:  %s   Keys:  %s" % ["  ".join(names), "  ".join(keys)])


## Single enemies, one for each entry. The next one comes when the last one is gone, and none can hurt the player.
func practise(kind: String, tones_in_turn: Array) -> void:
	is_practising = true
	was_unbreakable = player.unbreakable
	player.unbreakable = true
	lesson_kind = kind
	lessons = tones_in_turn.duplicate()
	_spawn_next_lesson()
	set_physics_process(true)


func _spawn_next_lesson() -> void:
	# From alternating sides.
	spawn_lesson(lesson_kind, lessons.pop_front(), Vector2(480 if lessons.size() % 2 == 0 else -480, -200))


func _end_practice() -> void:
	is_practising = false
	lessons = []
	player.unbreakable = was_unbreakable
	get_tree().call_group("hud", "hold_banner", "")


## A slow one in sight, so far from the player.
func spawn_lesson(kind: String, enemy_tones: Array, offset: Vector2) -> EnemyNote:
	# Toward the middle of the arena if the player is near its edge.
	for i in 2:
		if absf(player.position[i] + offset[i]) > Arena.HALF_SIZE[i] - 100.0:
			offset[i] = -offset[i]
	var enemy: EnemyNote = spawn(kind, enemy_tones, player.position + offset)
	enemy.speed = PRACTICE_SPEED
	return enemy


## Without a place, it comes from just outside the screen.
func spawn(kind: String, enemy_tones: Array, at: Vector2 = Vector2.INF) -> EnemyNote:
	var enemy: EnemyNote = SCENES[kind].instantiate()
	enemy.tones = enemy_tones
	enemy.speed = int(enemy.speed * difficulty.speed * minf(1.0 + elapsed / SPEED_UP_SECONDS * (MAX_SPEED_UP - 1.0), MAX_SPEED_UP))
	enemy.position = _pick_position() if at == Vector2.INF else at
	get_parent().add_sibling(enemy)
	spawned.emit(enemy)
	return enemy


func _pick_kind() -> String:
	return kinds.keys()[random.rand_weighted(PackedFloat32Array(kinds.values()))]


func _pick_position() -> Vector2:
	# Around what the camera shows, which near a wall is not centred on the player. The path fits a 1920x1080 view.
	global_position = player.camera_node.get_ship_view()
	scale = get_viewport_rect().size / Vector2(1920, 1080)
	# Near a wall, part of the path is outside the arena.
	for i in 300:
		var ratio: float = randf() if side < 0.0 else fposmod(side + randf_range(-GROUP_SPREAD, GROUP_SPREAD), 1.0)
		path_follow_node.progress_ratio = ratio
		if Rect2(-Arena.HALF_SIZE, Arena.HALF_SIZE * 2.0).has_point(marker_node.global_position):
			if side < 0.0:
				side = ratio
			return marker_node.global_position
	return Vector2.ZERO
