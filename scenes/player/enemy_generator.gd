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
	"half": preload("res://scenes/enemies/enemy_half/EnemyHalf.tscn"),
	"trill": preload("res://scenes/enemies/enemy_trill/EnemyTrill.tscn"),
	"conductor": preload("res://scenes/enemies/enemy_conductor/EnemyConductor.tscn"),
	"piece": preload("res://scenes/enemies/enemy_piece/EnemyPiece.tscn"),
}
const Upgrades = preload("res://scenes/player/upgrades.gd")
const Goals = preload("res://scenes/player/goals.gd")
const Bosses = preload("res://scenes/story/bosses.gd")
const EnemyPiece = preload("res://scenes/enemies/enemy_piece/enemy_piece.gd")
const Transition = preload("res://scenes/ui/hud/transition.gd")
const T: Dictionary = Note.tone
const SHARPS: Array = [T.CS, T.DS, T.FS, T.GS, T.AS, T.C2]
## What the endless mode adds, and when. Every step is a stage: a flight there, then a practice or a boss.
## After the last one it goes on with REMIXES, one after the other.
const TIMELINE: Array[Dictionary] = [
	{"from": 0.0, "title": "THREE NOTES. HOW HARD CAN IT BE?", "tones": [T.C, T.D, T.E]},
	{"from": 20.0, "title": "MORE NOTES, MORE PROBLEMS", "tones": [T.F, T.G]},
	{"from": 42.0, "title": "THE WHOLE SCALE WANTS YOU DEAD", "tones": [T.A, T.B]},
	{"from": 64.0, "title": "WHY IS IT SHAKING?", "kind": "tremolo", "weight": 4.0},
	{"from": 90.0, "title": "THEY BROUGHT FRIENDS", "kind": "triad", "weight": 4.0},
	{"from": 115.0, "title": "A GUEST FROM THE CONCERT HALL", "boss": true},
	{"from": 135.0, "title": "SHHH. IT HEARS YOU.", "kind": "rest", "weight": 1.5},
	{"from": 165.0, "title": "THE BLACK KEYS FOUND YOU", "tones": SHARPS},
	{"from": 200.0, "title": "EVERYTHING. LOUDER.", "kind": "crescendo", "weight": 3.0},
	{"from": 235.0, "title": "ANOTHER GUEST. NOT INVITED.", "boss": true},
	{"from": 260.0, "title": "TWO FOR THE PRICE OF ONE", "kind": "half", "weight": 3.0},
	{"from": 295.0, "title": "MAKE UP YOUR MIND", "kind": "trill", "weight": 3.0},
	{"from": 330.0, "title": "SOMEBODY IS GIVING ORDERS", "kind": "conductor", "weight": 1.0},
	{"from": 370.0, "title": "ENCORE! ENCORE! OH NO.", "boss": true},
]
## Stages without anything new, but with a rule of their own.
## haste: how much faster enemies are. extra: more of them in a group. dark: how much of the light is left.
## only: the kinds that come, with their weights.
const REMIXES: Array[Dictionary] = [
	{"title": "PRESTO. KEEP UP.", "haste": 1.25},
	{"title": "NOCTURNE. WHO TOOK THE LIGHT?", "dark": 0.3},
	{"title": "TREMBLING AND TRILLING", "only": {"tremolo": 1.0, "trill": 1.0, "note": 1.0}},
	{"title": "ONE MORE GUEST", "boss": true},
	{"title": "TUTTI. ALL OF THEM.", "extra": 3},
	{"title": "THREE IS A CROWD", "only": {"triad": 2.0, "note": 1.0}},
	{"title": "THE WHOLE ORCHESTRA", "only": {"conductor": 1.0, "half": 3.0, "note": 3.0}},
	{"title": "THE GUESTS KEEP COMING", "boss": true},
]
const SECONDS_PER_REMIX: float = 38.0
## A boss in the endless mode only plays the first phrases of its piece, and this many are there at once, with the boss.
const BOSS_PHRASES: int = 3
const BOSS_CROWD: int = 3
const BOSS_HEALTH: int = 2
## By difficulty: how fast the timeline goes, how fast enemies move, and how long the wait between groups is.
## Also what a hit by something a boss throws costs, and how many more enemies a chapter has at once.
## The speeds, the ship's own and the stop after a shot (its cooldown) belong together: whoever walks between two
## shots stays ahead of the horde, and whoever stands still doesn't. tests/bot.gd shows how that comes out.
const DIFFICULTIES: Array[Dictionary] = [
	{"pace": 0.5, "speed": 0.55, "wait": 2.2, "damage": 1, "crowd": 0},
	{"pace": 1.0, "speed": 0.8, "wait": 1.7, "damage": 2, "crowd": 0},
	{"pace": 1.5, "speed": 1.1, "wait": 1.0, "damage": 2, "crowd": 3},
]
## In endless mode enemies get faster over this many seconds, up to MAX_SPEED_UP times their own speed.
const SPEED_UP_SECONDS: float = 480.0
const MAX_SPEED_UP: float = 1.8
## The horde comes in groups. In endless mode they get one enemy bigger every so many seconds, and the next one
## comes as soon as there are only that many extra enemies left.
const GROUP_SIZE: int = 3
const SECONDS_PER_EXTRA_ENEMY: float = 70.0
const SHORTEST_WAIT: float = 0.8
## In endless mode never fewer than this, from the second stage on, and one in the first. Otherwise a quarter of the
## first minutes would be spent in front of an empty screen.
const LEFT_OVER: int = 2
## The last kill of a stage leads straight into the flight to the next one, with just enough time to enjoy it.
const STAGE_WAIT: float = 0.55
## How far the others in a group are from the first, as a share of the way around the screen.
const GROUP_SPREAD: float = 0.05
const PRACTICE_SPEED: int = 90
## At most this many of the notes in a step are practised.
const MOST_NOTES: int = 3
## Before a practice the horde holds back until the field is empty, but not longer than this. Otherwise it would
## never come back for a player who only runs away.
const LONGEST_HOLD: float = 12.0
## The end of a stage is counted down from here, over the ship.
const COUNTED_DOWN: int = 3
const ABOVE_SHIP: Vector2 = Vector2(0, -150)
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
## How many were left of this stage in the last frame, or -1 while it still goes on.
var last_ones: int = -1
var is_practising: bool = false
## What comes next in the practice: one enemy, and the notes to pick its own from, at a time.
var lesson_kind: String
var lessons: Array = []
var was_unbreakable: bool = false
## Where on the way around the screen the group comes from, or -1 for a new one. From all sides at once there
## would be no way out.
var side: float = -1.0
## The rule of this stage, if it has one, and the boss that is here.
var remix: Dictionary = {}
var boss: EnemyNote
## Those that have not been here yet.
var guests: Array = []
## How many have left without touching the ship once.
var clean_guests: int = 0
## What is remembered of this run.
var goals: Goals = Goals.new()
var random: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	set_physics_process(false)
	add_child(goals)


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
	if is_instance_valid(boss):
		return
	if waiting:
		held_back += delta
		if stage and _is_stage_next():
			_count_down(_count_enemies())
	else:
		_look_for_news(delta * difficulty.pace)
	# Whoever clears the field quickly is not left waiting in front of an empty screen.
	var shortest: float = STAGE_WAIT if _is_stage_next() else SHORTEST_WAIT
	if _count_enemies() <= (0 if waiting else _get_left_over()) and enemy_generator_timer_node.time_left > shortest:
		enemy_generator_timer_node.start(shortest)


func _look_for_news(delta: float) -> void:
	if is_endless:
		elapsed += delta
		var step: Dictionary = _get_step(next_step)
		if elapsed >= step.from:
			waiting.append(step)
			next_step += 1
	since_chord += delta
	if "triad" in kinds and (known_chords.is_empty() or since_chord >= SECONDS_PER_CHORD):
		since_chord = 0.0
		if _get_new_chords():
			waiting.append({"kind": "triad", "weight": kinds.triad})


## The timeline, and then the remixes for ever.
func _get_step(index: int) -> Dictionary:
	if index < TIMELINE.size():
		return TIMELINE[index]
	var beyond: int = index - TIMELINE.size()
	return REMIXES[beyond % REMIXES.size()].merged({"from": TIMELINE[-1].from + SECONDS_PER_REMIX * (beyond + 1)})


func _on_timer_timeout() -> void:
	enemy_generator_timer_node.start(starting_timer * difficulty.wait)
	if is_practising:
		return
	if waiting:
		if _count_enemies() == 0 and player.stats.health:
			if player.chord_open:
				# It would be wasted: the cards take the keys of its notes.
				enemy_generator_timer_node.start(SHORTEST_WAIT)
			elif _is_stage_next():
				if stage:
					_offer_upgrades()
				else:
					_fly_to_stage()
			else:
				_practise_step(waiting.pop_front())
			return
		if held_back < LONGEST_HOLD:
			enemy_generator_timer_node.start(SHORTEST_WAIT)
			return
	for i in GROUP_SIZE + _get_extra_enemies() + remix.get("extra", 0):
		if _count_enemies() < (BOSS_CROWD if is_instance_valid(boss) else max_enemies):
			var kind: String = _pick_kind()
			spawn(kind, known_chords.pick_random() if kind == "triad" else tones)
	# A boss that comes next has a side of its own.
	side = -1.0


func _is_stage_next() -> bool:
	return is_endless and stage < next_step


## Something to take along before the flight. Until it is chosen nothing else goes on.
func _offer_upgrades() -> void:
	set_physics_process(false)
	enemy_generator_timer_node.stop()
	var picker: Control = (get_tree().get_first_node_in_group("hud") as CanvasLayer).card_picker_node
	player.add_upgrade(await picker.offer(Upgrades.pick(player.upgrades, player.stats.health, player.stats.base_health), player.upgrades))
	get_tree().call_group("hud", "show_upgrades", player.upgrades)
	_fly_to_stage()


## The practice comes after the flight. Until then nothing else goes on.
func _fly_to_stage() -> void:
	get_tree().call_group("hud", "fly_to_stage", stage, waiting[0].title)
	Audio.song = stage % Audio.SONGS.size()
	stage = next_step
	last_ones = -1
	_set_remix({})
	set_physics_process(false)
	enemy_generator_timer_node.start(Transition.FLIGHT_SECONDS)


func _get_extra_enemies() -> int:
	return int(elapsed / SECONDS_PER_EXTRA_ENEMY)


## With so many still there, the next group comes.
func _get_left_over() -> int:
	return maxi(_get_extra_enemies(), mini(stage, LEFT_OVER)) if is_endless else _get_extra_enemies()


## Nobody could know otherwise that the stage is waiting for them to be gone. The last one leaves with a bang.
func _count_down(left: int) -> void:
	if left == last_ones or player.stats.health == 0:
		return
	var place: Vector2 = player.global_position + ABOVE_SHIP
	if last_ones < 0:
		if left == 0:
			return
		Audio.play("sfx/chord_ready", 0.7, -6.0)
		get_tree().call_group("arena", "popup", place, "LAST ONE" if left == 1 else "THE LAST %d" % left, Color.GOLD)
	elif left == 0:
		Audio.play("sfx/chord_strike", 1.5, -4.0)
		get_tree().call_group("arena", "popup", place, "STAGE CLEAR", Color.GOLD)
		get_tree().call_group("arena", "ripple", player.global_position, Color.GOLD, 1.0)
	elif left < last_ones and left <= COUNTED_DOWN:
		Audio.play("sfx/ui_click", 1.0 + 0.25 * (COUNTED_DOWN - left))
		get_tree().call_group("arena", "popup", place, "%d LEFT" % left, Color.GOLD)
	last_ones = left


func _count_enemies() -> int:
	return get_tree().get_node_count_in_group("enemies")


func _practise_step(step: Dictionary) -> void:
	held_back = 0.0
	# The flight here has stopped it.
	set_physics_process(true)
	if step.has("boss"):
		_bring_boss()
		return
	if not step.has("kind") and not step.has("tones"):
		_set_remix(step)
		return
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


func _set_remix(step: Dictionary) -> void:
	# A chapter of the story sets its own light.
	if is_endless:
		get_tree().call_group("arena", "set_light", step.get("dark", 1.0))
	remix = step


## One that has not been here in this run, with the first phrases of its piece.
func _bring_boss() -> void:
	if guests.is_empty():
		guests = Bosses.LIST.duplicate()
	var piece: Dictionary = guests.pop_at(random.randi() % guests.size())
	EnemyPiece.piece = piece.merged({"song": piece.song.slice(0, BOSS_PHRASES)}, true)
	Audio.set_boss(piece)
	boss = spawn("piece", [])
	var damage_before: int = player.stats.damage_taken
	boss.died.connect(func() -> void:
		boss = null
		Audio.set_boss()
		if player.stats.health and player.stats.damage_taken == damage_before:
			clean_guests += 1
		player.heal(BOSS_HEALTH)
		get_tree().call_group("hud", "slam", "%s RANK" % Bosses.get_rank(player.stats.damage_taken - damage_before), "%s HAS LEFT" % piece.title))
	get_tree().call_group("hud", "show_banner", piece.title, piece.hint)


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
	var keys: Array = triad.map(NoteKeys.get_note_keys)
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
	enemy.speed = int(enemy.speed * difficulty.speed * remix.get("haste", 1.0) * minf(1.0 + elapsed / SPEED_UP_SECONDS * (MAX_SPEED_UP - 1.0), MAX_SPEED_UP))
	enemy.position = _pick_position() if at == Vector2.INF else at
	get_parent().add_sibling(enemy)
	spawned.emit(enemy)
	return enemy


func _pick_kind() -> String:
	var weights: Dictionary = remix.get("only", kinds)
	return weights.keys()[random.rand_weighted(PackedFloat32Array(weights.values()))]


func _pick_position() -> Vector2:
	# Around what the camera shows, which near a wall is not centred on the player. The path fits a 1920x1080 view.
	global_position = player.camera_node.get_ship_view()
	scale = get_viewport_rect().size / Vector2(1920, 1080)
	# Near a wall, part of the path is outside the arena.
	for i in 300:
		if i == 150:
			# That side is behind a wall by now.
			side = -1.0
		var ratio: float = randf() if side < 0.0 else fposmod(side + randf_range(-GROUP_SPREAD, GROUP_SPREAD), 1.0)
		path_follow_node.progress_ratio = ratio
		if Rect2(-Arena.HALF_SIZE, Arena.HALF_SIZE * 2.0).has_point(marker_node.global_position):
			if side < 0.0:
				side = ratio
			return marker_node.global_position
	return Vector2.ZERO
