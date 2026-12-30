extends "res://scenes/story/rules/rule.gd"
## A HEARTBEAT: nothing out there moves by itself. Every enemy takes one step with each beat of the heart, and a
## note played together with it is answered by everybody who has the same one.

const COLOR: Color = Color(1.0, 0.4, 0.5)
## Two beats of the music.
const PERIOD: float = 120.0 / Audio.BPM
## A step, how fast it is at most, compared to walking, and how much they creep in between.
## All together they come about as far as they would by walking.
const STEP_SECONDS: float = 0.55
const STEP_PACE: float = 3.2
## So near to the beat, before or after it, a note still counts as played with it.
const WINDOW: float = 0.15
const SHOT_SECONDS: float = 0.6
const REACH: float = 1100.0
const RING_SECONDS: float = 0.7
## How often an enemy comes with the note of the one before.
const TWINS: float = 0.45
## The heart, seen from the ship.
const PLACE: Vector2 = Vector2(0, 142)

var until_beat: float = PERIOD
var since_beat: float = PERIOD
## The tones that were played with a beat, and the seconds left for their shots to arrive.
var called: Dictionary = {}
var last_tone: int = -1


func _ready() -> void:
	super()
	z_index = -1
	player.note_played.connect(func(note: Note) -> void:
		if is_on_beat():
			called[note.tone_played] = SHOT_SECONDS)


func _on_spawned(enemy: EnemyNote) -> void:
	if last_tone >= 0 and not generator.is_practising and randf() < TWINS:
		enemy.notes = Note.from_tones([last_tone])
	last_tone = enemy.notes[0].tone_played
	enemy.died.connect(_on_died.bind(enemy, last_tone))


func is_on_beat() -> bool:
	return minf(until_beat, since_beat) < WINDOW


func _on_died(enemy: EnemyNote, tone: int) -> void:
	# Those who answer die too, but by then it is erased, so they don't call any others.
	if is_over or not called.erase(tone):
		return
	var others: Array = get_enemies().filter(func(other: EnemyNote) -> bool:
		return other != enemy and other.notes and other.notes[0].tone_played == tone and other.global_position.distance_to(enemy.global_position) < REACH)
	for other: EnemyNote in others:
		get_tree().call_group("arena", "streak", enemy.global_position, other.global_position, COLOR, 30.0)
		other.take_note(0)
	if others:
		say(player.global_position + Vector2(0, -90), "%d WITH ONE BEAT" % (others.size() + 1), COLOR)
		Audio.play("sfx/chord_ready", 1.0, -4.0)


func _process(delta: float) -> void:
	until_beat -= delta
	since_beat += delta
	for tone: int in called.keys():
		called[tone] -= delta
		if called[tone] <= 0.0:
			called.erase(tone)
	if until_beat <= 0.0:
		since_beat = 0.0
		until_beat = PERIOD + _get_drift()
		# A low knock: lub-dub.
		Audio.play("sfx/kill_note", 0.35, -2.0)
	var pace: float = STEP_PACE * sin(PI * since_beat / STEP_SECONDS) if since_beat < STEP_SECONDS else 0.0
	for enemy: EnemyNote in get_enemies():
		set_pace(enemy, pace)
	queue_redraw()


## How far the heart is from the nearest beat of the music, or it would slowly fall out of step with it.
func _get_drift() -> float:
	if not Audio.has_beat():
		return 0.0
	var to_next: float = Audio.get_seconds_to_beat()
	return to_next if to_next < PERIOD / 4.0 else to_next - PERIOD / 2.0


func _draw() -> void:
	draw_from_arena()
	var ship: Vector2 = player.global_position
	if since_beat < RING_SECONDS:
		var share: float = since_beat / RING_SECONDS
		draw_circle(ship, 130.0 + 1000.0 * ease(share, 0.6), Color(COLOR, 0.4 * (1.0 - share)), false, 8.0 * (1.0 - share) + 2.0, true)
	# It swells just before the beat, which is when to press the key.
	var swell: float = maxf(1.0 - until_beat / 0.25, 1.0 - since_beat / 0.25)
	var size: float = 1.0 + 0.55 * maxf(swell, 0.0)
	var heart: PackedVector2Array = []
	for i in 28:
		var angle: float = TAU / 28.0 * i
		heart.append(ship + PLACE + Vector2(16.0 * sin(angle) ** 3, -13.0 * cos(angle) + 5.0 * cos(2.0 * angle) + 2.0 * cos(3.0 * angle) + cos(4.0 * angle)) * 1.25 * size)
	draw_colored_polygon(heart, Color(COLOR, 0.95 if is_on_beat() else 0.3))
	draw_polyline(heart + PackedVector2Array([heart[0]]), COLOR, 3.0, true)
