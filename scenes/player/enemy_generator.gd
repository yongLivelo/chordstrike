extends Path2D
## Spawns enemies just out of sight. It does nothing until started: the endless mode follows the
## timeline below, faster and faster, and the story sets its own kinds and tones for each chapter.

signal spawned(enemy: EnemyNote)

const SCENES: Dictionary = {
	"note": preload("res://scenes/enemies/enemy_note/EnemyNote.tscn"),
	"tremolo": preload("res://scenes/enemies/enemy_tremolo/EnemyTremolo.tscn"),
	"triad": preload("res://scenes/enemies/enemy_triad/EnemyTriad.tscn"),
	"rest": preload("res://scenes/enemies/enemy_rest/EnemyRest.tscn"),
	"crescendo": preload("res://scenes/enemies/enemy_crescendo/EnemyCrescendo.tscn"),
	"silence": preload("res://scenes/enemies/enemy_silence/EnemySilence.tscn"),
}
const T: Dictionary = Note.tone
const SHARPS: Array = [T.CS, T.DS, T.FS, T.GS, T.AS, T.C2]
## What the endless mode adds, and when. Every step is introduced on screen by its first enemy.
const TIMELINE: Array[Dictionary] = [
	{"from": 0.0, "tones": [T.C, T.D, T.E]},
	{"from": 20.0, "tones": [T.F, T.G]},
	{"from": 42.0, "tones": [T.A, T.B]},
	{"from": 64.0, "kind": "tremolo", "weight": 4.0},
	{"from": 90.0, "kind": "triad", "weight": 4.0},
	{"from": 120.0, "kind": "rest", "weight": 1.5},
	{"from": 150.0, "tones": SHARPS},
	{"from": 185.0, "kind": "crescendo", "weight": 3.0},
]
## By difficulty: how fast the timeline goes, how fast enemies move, and how long the wait between them is.
const DIFFICULTIES: Array[Dictionary] = [
	{"pace": 0.7, "speed": 0.5, "wait": 2.2},
	{"pace": 1.0, "speed": 0.62, "wait": 1.7},
	{"pace": 2.0, "speed": 1.0, "wait": 1.0},
]
## In endless mode enemies get faster over this many seconds, up to MAX_SPEED_UP times their own speed.
const SPEED_UP_SECONDS: float = 480.0
const MAX_SPEED_UP: float = 1.8
## The field always holds at least one enemy, and in endless mode one more every so many seconds.
const SECONDS_PER_EXTRA_ENEMY: float = 80.0
const SHORTEST_WAIT: float = 0.5
## A chord that is new in this run is named this long before its triad comes.
const CHORD_WARNING: float = 2.5

@onready var path_follow_node: PathFollow2D = $PathFollow2D
@onready var marker_node: Marker2D = $PathFollow2D/Marker2D
@onready var enemy_generator_timer_node: Timer = $EnemyGeneratorTimer
@onready var difficulty: Dictionary = DIFFICULTIES[clampi(Settings.get_value("difficulty"), 0, 2)]

@export var starting_timer: float = 3.2
@export var min_enemy_generator_wait_time: float = 0.8
@export var max_enemies: int = 40

var is_endless: bool = false
## Position on the timeline, in seconds at normal difficulty.
var elapsed: float = 0.0
var next_step: int = 0
## Weight of each kind that can appear, and what notes are picked from.
var kinds: Dictionary = {}
var tones: Array = []
## Steps still waiting for the enemy that introduces them.
var waiting: Array[Dictionary] = []
var known_chords: Array[String] = []
## The triad that has been named and comes next.
var next_triad: Array[Note] = []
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


func _physics_process(delta: float) -> void:
	if is_endless:
		elapsed += delta * difficulty.pace
		if next_step < TIMELINE.size() and elapsed >= TIMELINE[next_step].from:
			waiting.append(TIMELINE[next_step])
			next_step += 1
	# Whoever clears the field quickly is not left waiting in front of an empty screen.
	if next_triad.is_empty() and _count_enemies() <= int(elapsed / SECONDS_PER_EXTRA_ENEMY) and enemy_generator_timer_node.time_left > SHORTEST_WAIT:
		enemy_generator_timer_node.start(SHORTEST_WAIT)


func _on_timer_timeout() -> void:
	enemy_generator_timer_node.start(starting_timer * difficulty.wait)
	if is_endless:
		starting_timer = max(starting_timer - 0.05, min_enemy_generator_wait_time)
	if _count_enemies() < max_enemies:
		_generate_enemy()


func _count_enemies() -> int:
	return get_tree().get_node_count_in_group("enemies")


func _generate_enemy() -> void:
	if next_triad:
		_spawn_triad(next_triad)
		next_triad = []
		return
	if waiting.is_empty():
		var picked: String = _pick_kind()
		if picked == "triad":
			_send_triad()
		else:
			spawn(picked, tones)
		return
	var step: Dictionary = waiting.pop_front()
	var kind: String = step.get("kind", "note")
	tones = tones + step.get("tones", [])
	if step.has("kind"):
		kinds[kind] = step.weight
	if kind == "triad":
		# Its chord is named first, so its own banner comes with the triad itself.
		spawned.connect(_introduce, CONNECT_ONE_SHOT)
		_send_triad()
		return
	# A step with new notes starts with one of those.
	var enemy: EnemyNote = spawn(kind, step.get("tones", tones))
	if step.has("kind"):
		_introduce(enemy)
	elif step.tones == SHARPS:
		get_tree().call_group("hud", "show_banner", "SHARPS", "Hold %s to see and play them" % NoteKeys.get_key_name("shift").capitalize())
	else:
		var new_notes: Array[Note] = Note.from_tones(step.tones)
		var names: Array = new_notes.map(func(note: Note) -> String: return note.get_display_name())
		get_tree().call_group("hud", "show_banner", "  ".join(names), "Play them with  " + "  ".join(new_notes.map(NoteKeys.get_note_key)))


func _introduce(enemy: EnemyNote) -> void:
	get_tree().call_group("hud", "show_banner", enemy.display_name, enemy.hint)


## A chord the player hasn't met yet is named and heard first.
func _send_triad() -> void:
	var triad: Array[Note] = Chord.random_triad(tones)
	var chord_name: String = Chord.get_chord_name(triad)
	if chord_name in known_chords:
		_spawn_triad(triad)
		return
	known_chords.append(chord_name)
	next_triad = triad
	enemy_generator_timer_node.start(CHORD_WARNING)
	for note in triad:
		Audio.play("notes/" + note.get_note_tone(), 1.0, -8.0)
	var names: Array = triad.map(func(note: Note) -> String: return note.get_display_name())
	var shift: String = NoteKeys.get_key_name("shift").capitalize() + "+"
	var keys: Array = triad.map(func(note: Note) -> String: return ("" if note.is_natural() else shift) + NoteKeys.get_note_key(note))
	get_tree().call_group("hud", "show_banner", chord_name.to_upper(), "Three notes in one:  %s   Keys:  %s" % ["  ".join(names), "  ".join(keys)])


func _spawn_triad(triad: Array[Note]) -> void:
	spawn("triad", triad.map(func(note: Note) -> int: return note.tone_played))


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
	global_position = get_viewport().get_camera_2d().get_screen_center_position()
	scale = get_viewport_rect().size / Vector2(1920, 1080)
	# Near a wall, part of the path is outside the arena.
	for i in 300:
		path_follow_node.progress_ratio = randf()
		if Rect2(-Arena.HALF_SIZE, Arena.HALF_SIZE * 2.0).has_point(marker_node.global_position):
			return marker_node.global_position
	return Vector2.ZERO
