extends "res://scenes/enemies/enemy_silence/enemy_silence.gd"
## A boss: a piece of music, see bosses.gd. For every phrase it knocks three times and attacks, then it plays the
## phrase, and only then it can be answered. Whoever takes too long is attacked again.
## Halfway through its piece it turns: everything stops for a moment, and then it has another attack.

enum state {
	KNOCK,
	CALL,
	ANSWER,
}
const Bosses = preload("res://scenes/story/bosses.gd")
const Hazard = preload("res://scenes/enemies/enemy_piece/hazard.gd")
const KNOCKS: int = 3
## Seconds before its first knock, while it comes in, and after every phrase that was played back.
const GRACE: float = 1.0
const BREATH: float = 0.8
## It knocks and plays on the left or right of the ship, so far away, and not too high or low: there it would be
## behind the bar, or its knocks behind the minimap. And how fast it goes there.
const NEAREST: float = 580.0
const FARTHEST: float = 800.0
const HIGHEST: float = -200.0
const LOWEST: float = 135.0
const COMING_SPEED: float = 6.0
const PRAISE: Array[String] = ["BRAVO", "BELLISSIMO", "IN TUNE", "MAGNIFICO", "ENCORE"]
## It gets angrier with every phrase. From the first to the last: seconds between two knocks, and how long it
## waits for an answer, before the difficulty and the length of the phrase.
const BEAT: Vector2 = Vector2(0.45, 0.32)
const PATIENCE: Vector2 = Vector2(6.0, 3.5)
const PATIENCE_PER_NOTE: float = 0.4
const HEAT: float = 0.6
## How long the notes of a piece that hides them can be read.
const READING_SECONDS: float = 1.6
const DASH_SPEED: float = 2500.0
## From one dash to the next.
const DASH_SECONDS: float = 0.55
## The same for the Mountain King in a hurry: the last of many dashes comes sooner after the one before. And for the
## bees, which are more than one to look out for.
const RUN_SECONDS: Vector2 = Vector2(0.42, 0.68)
const FAMILY_SECONDS: float = 0.69
## From one ring, row of pipes or step of a dance to the next, and how long petals and light are on their way.
const ROUND_SECONDS: float = 0.75
const PIPE_SECONDS: float = 0.95
const WALTZ_SECONDS: float = 0.42
const WALTZ_BEATS: int = 12
const RONDO_SECONDS: float = 3.6
const THROW_SECONDS: float = 0.8
const TIDE_SECONDS: float = 3.6
const EMBRACE_SECONDS: float = 1.4
## How many circles, petals thrown, rings, rows or dashes the attacks of the second half have, by anger.
const COUNTS: Dictionary = {
	"embrace": Vector2(-1.5, 3.4), "rondo": Vector2(2.0, 4.2), "waltz": Vector2(-0.5, 2.4), "run": Vector2(1.0, 6.5), "voices": Vector2(1.2, 5.4), "fugue": Vector2(0.2, 5.4), "family": Vector2(-1.0, 5.0),
}
## The same from one row of the fugue to the next, by anger.
const FUGUE_SECONDS: Vector2 = Vector2(1.1, 0.86)
## The knocks of the Fifth that land on the ship.
const KNOCK_WARNING: float = 0.8
const KNOCK_REACH: float = 230.0
const MAX_SINGERS: int = 5
## How much its music steps back while it plays a phrase, from shortly before, and while it waits for the answer.
const HUSH_DB: float = -10.0
const HUSH_SECONDS: float = 0.2
const ANSWER_HUSH_DB: float = -4.0
## How long everything stops when it turns, and when it opens its eye again, before the end of that.
const TURN_SECONDS: float = 2.8
const WAKE_SECONDS: float = 1.5
## A piece with fewer phrases is only the start of one, played by a guest in the endless mode. It never turns.
const SHORTEST_TO_TURN: int = 4
## How far around the ship the choir takes hands, and how wide the way out is.
const EMBRACE: float = 470.0
const EMBRACE_GAP: float = 1.0

## Set before it is spawned.
static var piece: Dictionary = Bosses.LIST[0]

## What it plays, and since it turned with the second half of that on top.
var data: Dictionary = piece

var current: state = state.KNOCK
## Seconds in this state, and how many knocks or notes of it have sounded.
var clock: float = -GRACE
var sounded: int = 0
## When the next note of the phrase sounds.
var next_note: float = 0.0
## Seconds to the next beat, as of the last frame.
var to_beat: float = 0.0
## Whether it has played the phrase that has to be answered.
var is_called: bool = false
## Dashes still to come, when the next one is, and where it goes.
var dashes: int = 0
var dash_in: float = 0.0
var dash_way: Vector2
## The second half has begun.
var is_turned: bool = false
var has_woken: bool = false
var is_first_knock: bool = true
var has_landed: bool = false


func _init() -> void:
	super()
	song = data.song
	final_chord = data.chord
	base_color = data.color
	display_name = data.title
	hint = data.hint


func _ready() -> void:
	super()
	speed = int(speed * data.get("speed", 170) / 170.0)


## On hard it is angrier from the start, on easy it takes longer to get there.
func _by_anger(values: Vector2) -> float:
	return lerpf(values.x, values.y, minf(float(phrase) / song.size() + (1.0 - _get_patience()) * HEAT, 1.0))


## Some have another one for every phrase.
func _get_attack() -> String:
	return data.attacks[phrase % data.attacks.size()] if data.has("attacks") else data.attack


## Seconds from one knock to the next: a little longer on easy, shorter on hard.
func _get_knock_seconds() -> float:
	return _by_anger(BEAT) * pow(_get_patience(), 0.3)


func _get_count() -> int:
	return maxi(roundi(_by_anger(COUNTS[_get_attack()])), 1)


func _get_warning() -> float:
	return KNOCKS * _get_knock_seconds()


## The phrase it turns before, or -1.
func get_turn() -> int:
	return song.size() / 2 if data.has("second") and song.size() >= SHORTEST_TO_TURN else -1


## While everything stops.
func is_turning() -> bool:
	return is_turned and phrase == get_turn() and is_resting()


func _process(delta: float) -> void:
	# Beaten in this very frame: whatever it threw now would stay behind.
	if is_queued_for_deletion():
		return
	super(delta)
	if player.stats.health == 0:
		return
	clock += delta
	# While it turns only the drums are left of what was before. The rest wakes up with it.
	if is_turning() and not has_woken:
		Audio.set_boss_phrase(phrase - 1, Audio.SILENT_DB)
	else:
		Audio.set_boss_phrase(-1 if is_final() else phrase, _get_hush())
	_process_dashes(delta)
	match current:
		state.KNOCK:
			if is_turning() and not has_woken and clock > -WAKE_SECONDS:
				_wake()
			if clock < 0.0:
				return
			if is_first_knock:
				is_first_knock = false
				if not has_landed:
					has_landed = true
					player.camera_node.shake(0.4)
					get_tree().call_group("arena", "burst", global_position, base_color, 1.5)
				_warn()
			if sounded < KNOCKS and clock >= sounded * _get_knock_seconds():
				_sound(_get_phrase()[0])
				if _get_attack() == "fate":
					_add_knock()
			elif sounded == KNOCKS and clock >= _get_warning():
				_sound(_get_phrase()[-1])
				_strike()
				# One that hides its notes plays them again, for whoever has forgotten them.
				is_called = is_called and not data.has("hides")
				_enter(state.ANSWER if is_called else state.CALL)
				# The attack comes first, and then the phrase.
				clock = 0.0 if is_called else -_get_rest()
		state.CALL:
			var was_to_beat: float = to_beat
			to_beat = Audio.get_seconds_to_beat()
			if clock < next_note:
				return
			# The phrase begins on a beat: in the last frame before it, or in the first one after it,
			# when the time to the next one jumps up. It also trembles a little, which doesn't count.
			if next_note == 0.0 and Audio.is_boss and Audio.has_beat() and to_beat > delta and to_beat < was_to_beat + data.beat / 2.0:
				clock = -0.001
				return
			if sounded < notes.size():
				# Some of them may have been answered already, then it plays the rest.
				var index: int = _get_phrase().size() - notes.size() + sounded
				_sound(notes[sounded].tone_played)
				next_note += 0.4 if is_final() else Bosses.get_seconds(data, phrase, index)
			else:
				is_called = true
				_enter(state.ANSWER)
		state.ANSWER:
			if clock >= (_by_anger(PATIENCE) + PATIENCE_PER_NOTE * _get_phrase().size()) * _get_patience():
				_enter(state.KNOCK)


func _get_hush() -> float:
	if current == state.CALL and clock > -HUSH_SECONDS:
		return HUSH_DB
	return ANSWER_HUSH_DB if current == state.ANSWER else 0.0


## Longer on easy, shorter on hard, like the wait between groups of enemies.
func _get_patience() -> float:
	var generator: Path2D = player.get_node("Path2D")
	return generator.difficulty.wait / generator.DIFFICULTIES[Settings.difficulty_level.NORMAL].wait


func _enter(next: state) -> void:
	current = next
	clock = 0.0
	sounded = 0
	next_note = 0.0
	is_first_knock = next == state.KNOCK


## An octave below the player's own notes.
func _sound(tone: int) -> void:
	sounded += 1
	flash = 1.0
	Audio.play("notes/" + Note.new(tone).get_note_tone(), 0.5, 3.0)
	get_tree().call_group("arena", "ripple", global_position, base_color, 0.5)


## What can be seen of the attack while it knocks.
func _warn() -> void:
	match _get_attack():
		"choir":
			_add_ring(_by_anger(Vector2(660, 850)))
		"wave":
			_add_ring(_by_anger(Vector2(700, 900)))
		"rounds":
			_add_rounds(2 + phrase / 3, [global_position])
		"voices":
			_add_rounds(_get_count(), [global_position, _get_other_place()])
		"pipes":
			_add_pipes()
		"fugue":
			_add_fugue()
		"tide":
			var arms: int = 4
			var first: float = global_position.angle_to_point(player.global_position) + PI / arms
			var spin: float = [-1, 1].pick_random() * _by_anger(Vector2(0.95, 1.25))
			for i in arms:
				var beam: Hazard = _add(Hazard.shape.BEAM, _get_warning(), TIDE_SECONDS)
				beam.size = 1100.0
				beam.rotation = first + TAU / arms * i
				beam.spin = spin
				beam.is_tide = true
		"beams":
			var arms: int = 2 + phrase / 2
			# None of them starts on the ship.
			var first: float = global_position.angle_to_point(player.global_position) + PI / arms
			var spin: float = [-1, 1].pick_random() * _by_anger(Vector2(0.45, 0.65))
			for i in arms:
				var beam: Hazard = _add(Hazard.shape.BEAM, _get_warning(), 3.2)
				beam.size = 1100.0
				beam.rotation = first + TAU / arms * i
				beam.spin = spin
		"dash":
			_aim_dash(1 + phrase / 2, _get_warning())
		"swarm":
			_aim_dash(2 + phrase / 2, _get_warning())
		"run", "family":
			_aim_dash(_get_count(), _get_warning())
		"fate":
			_add_ring(_by_anger(Vector2(700, 900)))
		"embrace":
			for i in _get_count():
				_add_embrace(i * EMBRACE_SECONDS)
		"rondo":
			var count: int = 10 + phrase
			for volley in _get_count():
				for i in count:
					var petal: Hazard = _add_orb(TAU / count * (i + volley * 0.5), 860.0 if volley % 2 else 1180.0, 30.0, RONDO_SECONDS, _get_warning() + volley * THROW_SECONDS)
					petal.shown_from = volley * THROW_SECONDS
					# Back in the middle when its time is over.
					petal.pull = petal.velocity.length() * 2.0 / RONDO_SECONDS
					petal.swirl = 0.3 if volley % 2 else -0.3
		"waltz":
			var turn: float = [-1, 1].pick_random()
			_add_waltz(turn)
			if _get_count() > 1:
				# It takes two to dance.
				_add_waltz(-turn)
		"petals":
			var count: int = 9 + phrase
			for volley in 2:
				for i in count:
					_add_orb(TAU / count * (i + volley * 0.5), 340.0, 20.0, 3.4, _get_warning() + volley * 0.9)
		"drift":
			var count: int = 16 + phrase * 3
			# One of them goes straight for the ship.
			var first: float = global_position.angle_to_point(player.global_position)
			for i in count:
				_add_orb(first + TAU / count * (i + (randf_range(-0.2, 0.2) if i else 0.0)), randf_range(170.0, 280.0), 44.0, 5.5, _get_warning())


func _strike() -> void:
	Audio.play("sfx/kill_crescendo", 0.7)
	player.camera_node.shake(0.5)
	get_tree().call_group("arena", "burst", global_position, base_color, 1.5)
	if _get_attack() in ["choir", "embrace"]:
		var generator: Path2D = player.get_node("Path2D")
		for i in mini(2 + phrase / 2, MAX_SINGERS + 1 - get_tree().get_node_count_in_group("enemies")):
			generator.spawn("note", _get_phrase(), (global_position + Vector2.from_angle(randf() * TAU) * 230.0).clamp(-Arena.HALF_SIZE, Arena.HALF_SIZE))


## Seconds the attack takes before it plays.
func _get_rest() -> float:
	var more: int = _get_count() - 1 if _get_attack() in COUNTS else 0
	return {
		"rounds": 1.6, "pipes": 2.0, "beams": 2.4, "dash": 0.8 + 0.6 * (phrase / 2), "swarm": 1.2 + 0.5 * (phrase / 2),
		"embrace": 1.4 + EMBRACE_SECONDS * more, "rondo": 1.4 + THROW_SECONDS * more, "run": 0.8 + 0.55 * more, "voices": 1.4 + ROUND_SECONDS * more,
		"fugue": 0.7 + _by_anger(FUGUE_SECONDS) * more, "tide": TIDE_SECONDS - 0.4, "waltz": WALTZ_SECONDS * 9, "family": 1.0 + FAMILY_SECONDS * more,
	}.get(_get_attack(), 0.7)


func _add(kind: Hazard.shape, warning: float, life: float) -> Hazard:
	var hazard: Hazard = Hazard.new()
	hazard.kind = kind
	hazard.color = base_color
	hazard.warning = warning
	hazard.life = life
	hazard.holder = self
	hazard.thrower = self
	hazard.damage = player.get_node("Path2D").difficulty.damage
	hazard.position = position
	add_sibling(hazard)
	return hazard


func _add_ring(reach: float, growth: float = 1100.0) -> Hazard:
	var ring: Hazard = _add(Hazard.shape.RING, _get_warning(), (reach - RADIUS) / growth)
	ring.start = RADIUS
	ring.size = reach
	ring.speed = growth
	return ring


func _add_orb(angle: float, orb_speed: float, radius: float, life: float, warning: float = 0.0) -> Hazard:
	var orb: Hazard = _add(Hazard.shape.ORB, warning, life)
	orb.position += Vector2.from_angle(angle) * RADIUS
	orb.velocity = Vector2.from_angle(angle) * orb_speed
	orb.start = RADIUS
	orb.size = radius
	return orb


## A knock on the floor, right where the ship is. It follows nobody.
func _add_knock() -> void:
	var knock: Hazard = _add(Hazard.shape.RING, KNOCK_WARNING * pow(_get_patience(), 0.3), KNOCK_REACH / 1400.0)
	knock.holder = null
	knock.position = player.position
	knock.start = 0.0
	knock.size = KNOCK_REACH
	knock.speed = 1400.0


## On the other side of the ship, as far away as this one. Beside a wall it is a little further around.
func _get_other_place() -> Vector2:
	var ship: Vector2 = player.global_position
	for turn: float in [0.0, 0.8, -0.8, 1.6, -1.6]:
		var place: Vector2 = ship + (ship - global_position).rotated(turn)
		if place.clamp(-Arena.HALF_SIZE, Arena.HALF_SIZE) == place:
			return place
	return global_position


## Rings with a gap, from one voice after the other. Each gap is a few steps away from the one before.
func _add_rounds(count: int, voices: Array) -> void:
	var safe: Vector2 = player.global_position
	for i in count:
		var from: Vector2 = voices[i % voices.size()]
		var step: float = [-1, 1].pick_random() * randf_range(0.4, 0.65)
		var next: Vector2 = from + (safe - from).rotated(step)
		if next.clamp(-Arena.HALF_SIZE, Arena.HALF_SIZE) != next:
			# There is a wall in the way.
			next = from + (safe - from).rotated(-step)
		safe = next
		var ring: Hazard = _add_ring(1050.0, 750.0)
		if from != global_position:
			ring.holder = null
			ring.position = from
		ring.warning += i * ROUND_SECONDS
		if voices.size() > 1:
			# Two gaps at once are enough to look at: where to be now, and where next.
			ring.shown_from = maxf((i - 1) * ROUND_SECONDS, 0.0)
		ring.gap = from.angle_to_point(safe)
		ring.gap_width = _by_anger(Vector2(1.5, 1.2))


## All around the ship, wherever it goes, until they close in. There is a way out, never toward a wall.
func _add_embrace(later: float) -> void:
	const HANDS: int = 23
	var is_central: bool = (player.global_position.abs() + Vector2.ONE * EMBRACE).max(Arena.HALF_SIZE) == Arena.HALF_SIZE
	var out: float = randf() * TAU if is_central else player.global_position.angle_to_point(Vector2.ZERO) + randf_range(-0.7, 0.7)
	var turn: float = [-1, 1].pick_random() * 0.5
	for i in HANDS:
		var angle: float = out + EMBRACE_GAP / 2.0 + (TAU - EMBRACE_GAP) / (HANDS - 1) * i
		var hand: Hazard = _add_orb(angle + PI, _by_anger(Vector2(300, 380)), 24.0, 0.0, _get_warning() + later)
		hand.shown_from = later
		hand.holder = player
		# On the far side of the middle: it comes in, and lets go again after that.
		hand.start = -EMBRACE
		hand.position = player.position + Vector2.from_angle(angle) * EMBRACE
		hand.life = EMBRACE * 1.6 / hand.velocity.length()
		hand.swirl = turn


## Three arms that turn. The first beat of three is the heavy one.
func _add_waltz(turn: float) -> void:
	var first: float = global_position.angle_to_point(player.global_position)
	for beat in WALTZ_BEATS:
		for arm in 3:
			var is_heavy: bool = beat % 3 == 0
			var orb: Hazard = _add_orb(first + TAU / 3.0 * arm - turn * 0.25 * (beat + 1), 270.0, 50.0 if is_heavy else 32.0, 4.2, _get_warning() + beat * WALTZ_SECONDS)
			orb.shown_from = orb.warning - 0.9
			orb.swirl = turn * 0.35


## Rows across the whole arena. The next one goes off where the first left room.
func _add_pipes() -> void:
	for row in 2 + phrase / 2:
		_add_row(false, row, PIPE_SECONDS, row % 2)


## The pipes from below begin, and those from the side answer. In the end both play at once.
func _add_fugue() -> void:
	var rows: int = _get_count()
	var seconds: float = _by_anger(FUGUE_SECONDS)
	for row in rows:
		var is_both: bool = row >= 7 - rows
		if is_both or row % 2 == 0:
			_add_row(false, row, seconds, row / 2 % 2)
		if is_both or row % 2 == 1:
			_add_row(true, row, seconds, row / 2 % 2)


## Pipes from below or from the side, side by side, with so many seconds from one row to the next. One of them is
## under the ship, or if shifted, right beside it.
func _add_row(is_sideways: bool, row: int, seconds: float, is_shifted: int) -> void:
	const SPACE: float = 360.0
	var axis: int = Vector2.AXIS_Y if is_sideways else Vector2.AXIS_X
	var edge: float = Arena.HALF_SIZE[axis]
	var at: float = fposmod(player.global_position[axis] + edge + SPACE * 0.5 * is_shifted, SPACE) - edge
	while at < edge:
		var pipe: Hazard = _add(Hazard.shape.BEAM, _get_warning() + row * seconds, 0.3)
		pipe.holder = null
		pipe.position = Vector2(-Arena.HALF_SIZE.x, at) if is_sideways else Vector2(at, Arena.HALF_SIZE.y)
		pipe.rotation = 0.0 if is_sideways else -PI / 2.0
		pipe.size = Arena.HALF_SIZE.x * 2.0 if is_sideways else Arena.HALF_SIZE.y * 2.0
		pipe.beam_width = 90.0
		# Only when the one before it goes off. With both on the floor there would be no place without a line.
		pipe.shown_from = pipe.warning - seconds if row else 0.0
		at += SPACE


func _aim_dash(count: int, warning: float, from: Vector2 = global_position) -> void:
	dashes = count
	dash_in = warning
	dash_way = from.direction_to(player.global_position)
	# Only the warning. What hurts is the boss itself.
	var line: Hazard = _add(Hazard.shape.BEAM, warning, 0.0)
	line.rotation = dash_way.angle()
	if from != global_position:
		# Still on its way there, but the line already lies where it will be.
		line.holder = null
		line.position = from
	line.size = DASH_SPEED * DASH_SPEED / PUSH_FADE / 2.0
	line.beam_width = RADIUS * 2.0
	if _get_attack() == "family":
		for side in [-1, 1] if phrase > get_turn() else [[-1, 1].pick_random()]:
			_add_bee(dash_way.angle() + side * randf_range(1.0, 1.4), warning)


## One of the family, straight through where the ship is.
func _add_bee(angle: float, warning: float) -> void:
	const FROM: float = 640.0
	const BEE_SPEED: float = 1500.0
	var bee: Hazard = _add_orb(angle, BEE_SPEED, 34.0, FROM * 2.0 / BEE_SPEED, warning)
	bee.holder = null
	bee.position = player.position - Vector2.from_angle(angle) * FROM
	bee.is_bee = true
	var line: Hazard = _add(Hazard.shape.BEAM, warning, 0.0)
	line.holder = null
	line.position = bee.position
	line.rotation = angle
	line.size = FROM * 2.0
	line.beam_width = 68.0


## From this dash to the next, with so many left.
func _get_dash_seconds() -> float:
	match _get_attack():
		"run":
			return lerpf(RUN_SECONDS.x, RUN_SECONDS.y, minf(float(dashes - 2) / maxi(_get_count() - 2, 1), 1.0))
		"family":
			return FAMILY_SECONDS
	return DASH_SECONDS


func _process_dashes(delta: float) -> void:
	if not dashes:
		return
	dash_in -= delta
	if dash_in > 0.0:
		return
	push(dash_way * DASH_SPEED)
	Audio.play("sfx/chord_open", 0.6)
	if _get_attack() in ["swarm", "family", "run"]:
		for i in 6:
			_add_orb(TAU / 6.0 * i + dash_way.angle(), 230.0, 18.0, 1.8)
	if dashes > 1:
		# From where this one ends. Aimed from here, the next would only take it further away from the ship.
		var seconds: float = _get_dash_seconds()
		var way: Vector2 = dash_way * (DASH_SPEED - PUSH_FADE * seconds / 2.0) * seconds
		_aim_dash(dashes - 1, seconds, (global_position + way).clamp(-Arena.HALF_SIZE, Arena.HALF_SIZE))
	else:
		dashes = 0


func _physics_process(delta: float) -> void:
	super(delta)
	global_position = global_position.clamp(-Arena.HALF_SIZE, Arena.HALF_SIZE)


## It stands still while it attacks, so what it warns of stays true.
func _get_walk_velocity(direction: Vector2) -> Vector2:
	if is_resting():
		return (_get_stage_place() - global_position) * COMING_SPEED
	return Vector2.ZERO if current == state.KNOCK or current == state.CALL and clock < 0.0 else super(direction)


## Before it knocks: on its way in, or out of breath after a phrase that was played back.
func is_resting() -> bool:
	return current == state.KNOCK and clock < 0.0


## What knocks and plays out of sight can't be dodged or listened to.
func _get_stage_place() -> Vector2:
	var ship: Vector2 = player.global_position
	var from_ship: Vector2 = global_position - ship
	var side: float = 1.0 if from_ship.x > 0.0 else -1.0
	var room: float = Arena.HALF_SIZE.x - RADIUS - ship.x * side
	var x: float = clampf(absf(from_ship.x), NEAREST, minf(FARTHEST, room)) * side
	if room < NEAREST:
		# There is a wall. It takes the other side, unless the ship is in its way: then it stays where it is.
		x = -NEAREST * side if absf(from_ship.y) >= absf(from_ship.x) else from_ship.x
	# While it turns, a big title is above it.
	return ship + Vector2(x, clampf(from_ship.y, 60.0 if is_turning() else HIGHEST, LOWEST))


func note_shot_hit(note_shot: Node2D) -> void:
	if is_called or is_final():
		super(note_shot)
		return
	# Nothing to answer yet, so nothing is wrong either.
	Audio.play("sfx/ui_move", 0.5)
	get_tree().call_group("arena", "popup", global_position, "LISTEN", base_color)


func _remove_note(index: int) -> void:
	var played: int = phrase
	super(index)
	if phrase != played:
		is_called = false
		dashes = 0
		# It goes somewhere else to breathe, and what is still tied to it would come along, away from where it warned.
		for hazard: Hazard in get_tree().get_nodes_in_group("hazards"):
			if hazard.is_held() or hazard.life == 0.0:
				hazard.queue_free()
		_enter(state.KNOCK)
		clock = -BREATH
		has_landed = true
		_throw_shard(song.size() + 1 - phrase, 260.0, 0.7)
		player._slow_down(0.15, 0.08)
		if phrase == get_turn():
			_turn()
		elif not is_final():
			if is_turned and data.has("hurry"):
				_set_beat(data.beat * data.hurry, data.unit * data.hurry)
			get_tree().call_group("arena", "popup", global_position, PRAISE[played % PRAISE.size()], Color.GOLD)
	elif current == state.CALL:
		# Struck by a chord while it plays: the notes that are gone don't count as sounded.
		sounded = maxi(sounded - 1, 0)


## The second half begins, and everything else stops to listen: it closes its eye, and the hall is empty.
func _turn() -> void:
	is_turned = true
	data = data.merged(data.second, true)
	final_chord = data.chord
	hint = data.hint
	clock = -TURN_SECONDS
	get_tree().call_group("hazards", "queue_free")
	for other: EnemyNote in get_tree().get_nodes_in_group("enemies"):
		if other != self and not other.is_queued_for_deletion():
			get_tree().call_group("arena", "burst", other.global_position, Color.WHITE, 0.6)
			other.queue_free()
	Audio.play("sfx/chord_open", 0.5)
	get_tree().call_group("hud", "slam", data.act, data.words)
	# Below the big title it says what to do, and stays after that is gone.
	get_tree().call_group("hud", "show_banner", data.act, data.hint)


## With a bang, a color and a tempo of its own.
func _wake() -> void:
	has_woken = true
	flash = 1.0
	base_color = data.color
	_set_beat(data.beat, data.unit)
	Audio.play("sfx/chord_strike", 0.7)
	player.camera_node.shake(0.8)
	for i in song.size() + 1 - phrase:
		_throw_shard(i, 380.0, 0.9)
	get_tree().call_group("arena", "burst", global_position, base_color, 3.0)


func _set_beat(beat: float, unit: float) -> void:
	data = data.merged({"beat": beat, "unit": unit}, true)
	if Audio.is_boss:
		Audio.set_boss(data, phrase)


func _die(color: Color) -> void:
	get_tree().call_group("hazards", "queue_free")
	# Its whole shell comes off, also what was already lost.
	for i in song.size() + 1:
		_throw_shard(i, 460.0, 1.3)
	super(color)


## A piece of its shell flies off, turning.
func _throw_shard(index: int, reach: float, seconds: float) -> void:
	var step: float = TAU / (song.size() + 1)
	var way: Vector2 = Vector2.from_angle(-PI / 2.0 + step * (index + 0.5))
	var middle: Vector2 = way * (RADIUS + 6.0)
	var shard: Line2D = Line2D.new()
	for i in 9:
		shard.add_point(Vector2.from_angle(-PI / 2.0 + step * (index + 0.06 + 0.11 * i)) * (RADIUS + 6.0) - middle)
	shard.width = 12.0
	shard.default_color = base_color.lerp(Color.WHITE, 0.3)
	shard.material = material
	shard.position = position + middle
	add_sibling(shard)
	var tween: Tween = shard.create_tween().set_parallel()
	tween.tween_property(shard, "position", shard.position + way * reach, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(shard, "rotation", 5.0 if index % 2 else -5.0, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(shard, "modulate:a", 0.0, seconds).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	tween.chain().tween_callback(shard.queue_free)


func _draw() -> void:
	super()
	if has_woken:
		# From now on its heart can be seen beating.
		draw_circle(Vector2.ZERO, RADIUS, Color(base_color, 0.05 + 0.1 * Audio.get_beat_pulse()), true, -1.0, true)
	if current == state.KNOCK and not is_resting():
		for i in KNOCKS:
			draw_circle(Vector2((i - 1) * 44.0, RADIUS + 62.0), 14.0, Color(Hazard.WARNING_COLOR, 1.0 if i < sounded else 0.25), true, -1.0, true)


## One piece of its shell for every phrase that is left, and around it what tells one boss from the others.
func _draw_shell(color: Color) -> void:
	var left: int = song.size() + 1 - phrase
	var step: float = TAU / (song.size() + 1)
	for i in left:
		draw_arc(Vector2.ZERO, RADIUS + 6.0, -PI / 2.0 + step * (i + 0.06), -PI / 2.0 + step * (i + 0.94), 14, color, 10.0, true)
	_draw_look(Color(color, 0.8))


## Nothing here is further out than the notes above it and the knocks below it.
func _draw_look(color: Color) -> void:
	# It turns faster as it gets angrier.
	var turn: float = age * (0.4 + 0.25 * phrase)
	var edge: float = RADIUS + 15.0
	var tip: float = RADIUS + 34.0 + 14.0 * flash
	match data.get("look", ""):
		"rays":
			for i in 16:
				var way: Vector2 = Vector2.from_angle(turn * 0.5 + TAU / 16.0 * i)
				var end: float = tip + (12.0 if i % 2 else -6.0)
				draw_colored_polygon([way * edge + way.orthogonal() * 9.0, way * end, way * edge - way.orthogonal() * 9.0], color)
		"knocks":
			# Short, short, short, long.
			for half in 2:
				for i in 4:
					var from: float = turn * 0.6 + PI * half + 0.42 * i
					draw_arc(Vector2.ZERO, tip - 8.0, from, from + (1.55 if i == 3 else 0.24), 16, color, 15.0, true)
		"petals":
			for i in 9:
				var petal: PackedVector2Array = []
				for corner in 16:
					var angle: float = TAU / 16.0 * corner
					petal.append(Vector2(RADIUS + 12.0 + (tip - RADIUS) * 0.55 * (1.0 + cos(angle)), sin(angle) * 30.0).rotated(turn * 0.5 + TAU / 9.0 * i))
				draw_colored_polygon(petal, Color(color, 0.3))
				petal.append(petal[0])
				draw_polyline(petal, color, 4.0, true)
		"crown":
			var crown: PackedVector2Array = []
			for i in 9:
				var x: float = (i - 4) * 20.0
				crown.append(Vector2(x * 1.1, -tip - 8.0 + absf(x) * 0.12) if i % 2 == 0 else Vector2(x, -edge - 2.0 + absf(x) * 0.25))
			for i in 9:
				var x: float = (4 - i) * 18.0
				crown.append(Vector2(x, -sqrt((RADIUS + 13.0) ** 2 - x * x) + 4.0))
			draw_colored_polygon(crown, color)
		"voices":
			# One begins, and the others follow it.
			for i in 3:
				var from: float = turn * 1.4 - 0.9 * i
				draw_arc(Vector2.ZERO, RADIUS + 20.0 + i * 11.0, from, from + 2.4, 32, Color(color, color.a - 0.22 * i), 6.0, true)
		"organ":
			for i in 9:
				var x: float = (i - 4) * 19.0
				var top: float = -tip - 14.0 + absf(x) * 0.42
				var foot: float = -sqrt((RADIUS + 13.0) ** 2 - x * x)
				draw_line(Vector2(x, foot), Vector2(x, top), color, 13.0, true)
				draw_line(Vector2(x - 4.0, foot - 9.0), Vector2(x + 4.0, foot - 9.0), Color(0.01, 0.01, 0.03), 4.0)
		"moon":
			var moon: PackedVector2Array = []
			for i in 25:
				moon.append(Vector2.from_angle(lerpf(-1.7, 1.7, i / 24.0)) * (edge + (tip - RADIUS) * cos(lerpf(-PI / 2.0, PI / 2.0, i / 24.0))))
			for i in 25:
				moon.append(Vector2.from_angle(lerpf(1.7, -1.7, i / 24.0)) * (edge - 1.0))
			draw_colored_polygon(Transform2D(turn * 0.5 + 2.6, Vector2.ZERO) * moon, color)
		"drops":
			# A slow waltz: one, two, three.
			for i in 3:
				var way: Vector2 = Vector2.from_angle(turn * 0.5 + TAU / 3.0 * i)
				draw_circle(way * (tip - 2.0), 9.0 if i else 17.0, color, true, -1.0, true)
				draw_arc(Vector2.ZERO, tip - 2.0, way.angle() + 0.3, way.angle() + TAU / 3.0 - 0.3, 20, Color(color, 0.3), 3.0, true)
		"wings":
			for side: float in [-1.0, 1.0]:
				for pair in 2:
					var wing: PackedVector2Array = []
					for corner in 20:
						var angle: float = TAU / 20.0 * corner
						wing.append(Vector2(50.0 * (1.0 + cos(angle)), sin(angle) * 24.0))
					var lift: float = -0.75 + 0.6 * pair + 0.16 * sin(age * 34.0 + pair)
					wing = Transform2D(0.0, Vector2(side, 1.0), 0.0, Vector2.ZERO) * (Transform2D(lift, Vector2.from_angle(lift) * edge) * wing)
					draw_colored_polygon(wing, Color(color, 0.22))
					wing.append(wing[0])
					draw_polyline(wing, color, 4.0, true)
			# The sting is where the ship is not, unless it is on its way.
			var back: Vector2 = player.global_position.direction_to(global_position)
			draw_colored_polygon([back * edge + back.orthogonal() * 16.0, back * (tip + 8.0), back * edge - back.orthogonal() * 16.0], color)
		_:
			# The Silence: only broken circles.
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * 1.22)
			super._draw_shell(color)
			draw_set_transform(Vector2.ZERO)


func _is_hidden() -> bool:
	return data.has("hides") and is_called and not is_final() and (current != state.ANSWER or clock > READING_SECONDS)


func _draw_notes() -> void:
	if _is_hidden():
		_draw_text(Vector2.ZERO, "?", 60, base_color)
		for i in range(1, notes.size()):
			draw_circle(Vector2((i - notes.size() / 2.0) * 50.0, -RADIUS - 74.0), 20.0, Color(base_color, 0.5), false, 3.0, true)
	elif is_final() or is_called:
		super()
	elif current == state.CALL and sounded:
		# The phrase appears note by note, as it is played.
		_draw_head(Vector2.ZERO, 46.0 + 14.0 * flash, notes[sounded - 1])
		for i in sounded:
			_draw_small_note(i - (notes.size() - 1) / 2.0, notes[i])
	else:
		_draw_eye()


## While there is nothing to read on it, it watches the ship: wide awake when it listens, narrow when it attacks.
func _draw_eye() -> void:
	var is_angry: bool = current == state.KNOCK and not is_resting()
	var color: Color = (Hazard.WARNING_COLOR if is_angry else base_color).lerp(Color.WHITE, flash * 0.6)
	var open: float = (0.42 if is_angry else 0.62) + 0.25 * flash
	# Now and then it blinks, and right after a phrase it can't bear to look.
	if is_turning():
		# Fast asleep, and then wider awake than ever.
		open = 0.08 if not has_woken else 0.95
	open *= 1.0 if is_turning() else 0.08 if is_resting() and phrase else clampf(absf(fposmod(age, 3.7) - 0.12) / 0.12, 0.08, 1.0)
	var lids: PackedVector2Array = []
	for i in 33:
		var angle: float = TAU / 32.0 * i
		lids.append(Vector2(cos(angle) * 62.0, sin(angle) * absf(sin(angle)) * 62.0 * open))
	draw_colored_polygon(lids.slice(0, 32), Color(color, 0.16))
	draw_polyline(lids, color, 5.0, true)
	var look: Vector2 = global_position.direction_to(player.global_position) * Vector2(26.0, 14.0 * open)
	var pupil: float = minf(20.0, 54.0 * open)
	draw_circle(look, pupil, color, true, -1.0, true)
	if has_woken:
		# A slit, like that of a cat.
		var slit: Vector2 = Vector2(pupil * 0.28, pupil * 0.85)
		draw_colored_polygon([look - Vector2(slit.x, 0), look - Vector2(0, slit.y), look + Vector2(slit.x, 0), look + Vector2(0, slit.y)], Color(0.01, 0.01, 0.03))
	else:
		draw_circle(look, pupil * 0.5, Color(0.01, 0.01, 0.03), true, -1.0, true)
	draw_circle(look + Vector2(-0.3, -0.3) * pupil, pupil * 0.2, Color.WHITE, true, -1.0, true)
