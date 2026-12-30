extends "res://scenes/enemies/enemy_silence/enemy_silence.gd"
## A boss: a piece of music, see bosses.gd. For every phrase it knocks three times and attacks, then it plays the
## phrase, and only then it can be answered. Whoever takes too long is attacked again.

enum state {
	KNOCK,
	CALL,
	ANSWER,
}
const Bosses = preload("res://scenes/story/bosses.gd")
const Hazard = preload("res://scenes/enemies/enemy_piece/hazard.gd")
const KNOCKS: int = 3
## Seconds before its first knock.
const GRACE: float = 1.0
## It gets angrier with every phrase. From the first to the last: seconds between two knocks, and how long it
## waits for an answer, before the difficulty and the length of the phrase.
const BEAT: Vector2 = Vector2(0.45, 0.32)
const PATIENCE: Vector2 = Vector2(6.0, 3.5)
const PATIENCE_PER_NOTE: float = 0.4
## How long the notes of a piece that hides them can be read.
const READING_SECONDS: float = 1.6
const DASH_SPEED: float = 2500.0
const MAX_SINGERS: int = 5
## What it throws costs that much, and half of it on easy.
const DAMAGE: int = 2

## Set before it is spawned.
static var piece: Dictionary = Bosses.LIST[0]

var current: state = state.KNOCK
## Seconds in this state, and how many knocks or notes of it have sounded.
var clock: float = -GRACE
var sounded: int = 0
## When the next note of the phrase sounds.
var next_note: float = 0.0
## Whether it has played the phrase that has to be answered.
var is_called: bool = false
## Dashes still to come, when the next one is, and where it goes.
var dashes: int = 0
var dash_in: float = 0.0
var dash_way: Vector2
var is_first_knock: bool = true


func _init() -> void:
	super()
	song = piece.song
	final_chord = piece.chord
	base_color = piece.color
	display_name = piece.title
	hint = piece.hint


func _ready() -> void:
	super()
	speed = int(speed * piece.get("speed", 170) / 170.0)


func _by_anger(values: Vector2) -> float:
	return lerpf(values.x, values.y, float(phrase) / song.size())


## Some have another one for every phrase.
func _get_attack() -> String:
	return piece.attacks[phrase % piece.attacks.size()] if piece.has("attacks") else piece.attack


func _get_warning() -> float:
	return KNOCKS * _by_anger(BEAT)


func _process(delta: float) -> void:
	super(delta)
	if player.stats.health == 0:
		return
	clock += delta
	_process_dashes(delta)
	match current:
		state.KNOCK:
			if clock < 0.0:
				return
			if is_first_knock:
				is_first_knock = false
				_warn()
			if sounded < KNOCKS and clock >= sounded * _by_anger(BEAT):
				_sound(_get_phrase()[0])
			elif sounded == KNOCKS and clock >= _get_warning():
				_sound(_get_phrase()[-1])
				_strike()
				# One that hides its notes plays them again, for whoever has forgotten them.
				is_called = is_called and not piece.has("hides")
				_enter(state.ANSWER if is_called else state.CALL)
				# The attack comes first, and then the phrase.
				clock = 0.0 if is_called else -_get_rest_to_beat()
		state.CALL:
			if clock < next_note:
				return
			if sounded < notes.size():
				# Some of them may have been answered already, then it plays the rest.
				var index: int = _get_phrase().size() - notes.size() + sounded
				_sound(notes[sounded].tone_played)
				next_note += 0.4 if is_final() else Bosses.get_seconds(piece, phrase, index)
			else:
				is_called = true
				_enter(state.ANSWER)
		state.ANSWER:
			if clock >= (_by_anger(PATIENCE) + PATIENCE_PER_NOTE * _get_phrase().size()) * _get_patience():
				_enter(state.KNOCK)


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
			_add_ring(_by_anger(Vector2(700, 950)))
		"wave":
			_add_ring(_by_anger(Vector2(760, 1100)))
		"rounds":
			var gap: float = global_position.angle_to_point(player.global_position)
			for i in 2 + phrase / 3:
				gap += [-1, 1].pick_random() * randf_range(0.5, 0.9)
				var ring: Hazard = _add_ring(1500.0, 750.0)
				ring.warning += i * 0.75
				ring.gap = gap
				ring.gap_width = _by_anger(Vector2(1.3, 1.0))
		"pipes":
			_add_pipes()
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


func _strike() -> void:
	Audio.play("sfx/kill_crescendo", 0.7)
	player.camera_node.shake(0.5)
	get_tree().call_group("arena", "burst", global_position, base_color, 1.5)
	match _get_attack():
		"choir":
			var generator: Path2D = player.get_node("Path2D")
			for i in mini(2 + phrase / 2, MAX_SINGERS + 1 - get_tree().get_node_count_in_group("enemies")):
				generator.spawn("note", _get_phrase(), (global_position + Vector2.from_angle(randf() * TAU) * 230.0).clamp(-Arena.HALF_SIZE, Arena.HALF_SIZE))
		"petals":
			var count: int = 9 + phrase
			for volley in 2:
				for i in count:
					_add_orb(TAU / count * (i + volley * 0.5), 340.0, 20.0, 3.4, volley * 0.6)
		"drift":
			var count: int = 16 + phrase * 3
			# One of them goes straight for the ship.
			var first: float = global_position.angle_to_point(player.global_position)
			for i in count:
				_add_orb(first + TAU / count * (i + (randf_range(-0.2, 0.2) if i else 0.0)), randf_range(170.0, 280.0), 44.0, 5.5)


## Seconds the attack takes before it plays.
func _get_rest() -> float:
	return {"rounds": 1.6, "pipes": 2.0, "beams": 2.4, "dash": 0.8 + 0.6 * (phrase / 2), "swarm": 1.2 + 0.5 * (phrase / 2)}.get(_get_attack(), 0.7)


## The phrase begins on a beat of its drums.
func _get_rest_to_beat() -> float:
	var rest: float = _get_rest()
	return rest + fposmod(Audio.get_seconds_to_beat() - rest, piece.beat) if Audio.is_boss and Audio.has_beat() else rest


func _add(kind: Hazard.shape, warning: float, life: float) -> Hazard:
	var hazard: Hazard = Hazard.new()
	hazard.kind = kind
	hazard.color = base_color
	hazard.warning = warning
	hazard.life = life
	hazard.holder = self
	hazard.damage = 1 if Settings.get_value("difficulty") == Settings.difficulty_level.EASY else DAMAGE
	hazard.position = position
	add_sibling(hazard)
	return hazard


func _add_ring(reach: float, growth: float = 1100.0) -> Hazard:
	var ring: Hazard = _add(Hazard.shape.RING, _get_warning(), (reach - RADIUS) / growth)
	ring.start = RADIUS
	ring.size = reach
	ring.speed = growth
	return ring


func _add_orb(angle: float, orb_speed: float, radius: float, life: float, warning: float = 0.0) -> void:
	var orb: Hazard = _add(Hazard.shape.ORB, warning, life)
	orb.position += Vector2.from_angle(angle) * RADIUS
	orb.velocity = Vector2.from_angle(angle) * orb_speed
	orb.size = radius


## Rows across the whole arena. The next one goes off where the first left room.
func _add_pipes() -> void:
	const SPACE: float = 360.0
	const SECONDS_PER_ROW: float = 0.95
	var first: float = fposmod(player.global_position.x + Arena.HALF_SIZE.x, SPACE)
	for row in 2 + phrase / 3:
		var x: float = first - Arena.HALF_SIZE.x + SPACE * 0.5 * (row % 2)
		while x < Arena.HALF_SIZE.x:
			var pipe: Hazard = _add(Hazard.shape.BEAM, _get_warning() + row * SECONDS_PER_ROW, 0.3)
			pipe.holder = null
			pipe.position = Vector2(x, Arena.HALF_SIZE.y)
			pipe.rotation = -PI / 2.0
			pipe.size = Arena.HALF_SIZE.y * 2.0
			pipe.beam_width = 90.0
			# The next row only shows when the one before it is about to go off.
			pipe.shown_from = row * SECONDS_PER_ROW
			x += SPACE


func _aim_dash(count: int, warning: float) -> void:
	dashes = count
	dash_in = warning
	dash_way = global_position.direction_to(player.global_position)
	# Only the warning. What hurts is the boss itself.
	var line: Hazard = _add(Hazard.shape.BEAM, warning, 0.0)
	line.rotation = dash_way.angle()
	line.size = DASH_SPEED * DASH_SPEED / PUSH_FADE / 2.0
	line.beam_width = RADIUS * 2.0


func _process_dashes(delta: float) -> void:
	if not dashes:
		return
	dash_in -= delta
	if dash_in > 0.0:
		return
	push(dash_way * DASH_SPEED)
	Audio.play("sfx/chord_open", 0.6)
	if _get_attack() == "swarm":
		for i in 6:
			_add_orb(TAU / 6.0 * i + dash_way.angle(), 230.0, 18.0, 1.8)
	if dashes > 1:
		_aim_dash(dashes - 1, 0.55)
	else:
		dashes = 0


func _physics_process(delta: float) -> void:
	super(delta)
	global_position = global_position.clamp(-Arena.HALF_SIZE, Arena.HALF_SIZE)


## It stands still while it attacks, so what it warns of stays true.
func _get_walk_velocity(direction: Vector2) -> Vector2:
	return Vector2.ZERO if current == state.KNOCK or current == state.CALL and clock < 0.0 else super(direction)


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
		_enter(state.KNOCK)


func _die(color: Color) -> void:
	get_tree().call_group("hazards", "queue_free")
	super(color)


func _draw() -> void:
	super()
	if current == state.KNOCK and clock >= 0.0:
		for i in KNOCKS:
			draw_circle(Vector2((i - 1) * 44.0, RADIUS + 62.0), 14.0, Color(Hazard.WARNING_COLOR, 1.0 if i < sounded else 0.25), true, -1.0, true)


## One piece of its shell for every phrase that is left, and spikes that turn faster as it gets angrier.
func _draw_shell(color: Color) -> void:
	var left: int = song.size() + 1 - phrase
	var step: float = TAU / (song.size() + 1)
	for i in left:
		draw_arc(Vector2.ZERO, RADIUS + 6.0, -PI / 2.0 + step * (i + 0.06), -PI / 2.0 + step * (i + 0.94), 14, color, 10.0, true)
	var turn: float = age * (0.4 + 0.25 * phrase)
	# Every piece has its own number of them.
	var spikes: int = 5 + Bosses.LIST.find_custom(func(other: Dictionary) -> bool: return other.title == piece.title)
	for i in spikes:
		var way: Vector2 = Vector2.from_angle(turn + TAU / spikes * i)
		var tip: float = RADIUS + 34.0 + 16.0 * flash
		draw_colored_polygon([way * (RADIUS + 15.0) + way.orthogonal() * 11.0, way * tip, way * (RADIUS + 15.0) - way.orthogonal() * 11.0], Color(color, 0.8))


func _is_hidden() -> bool:
	return piece.has("hides") and is_called and not is_final() and (current != state.ANSWER or clock > READING_SECONDS)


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
	var is_angry: bool = current == state.KNOCK
	var color: Color = (Hazard.WARNING_COLOR if is_angry else base_color).lerp(Color.WHITE, flash * 0.6)
	var open: float = (0.42 if is_angry else 0.62) + 0.25 * flash
	# Now and then it blinks.
	open *= clampf(absf(fposmod(age, 3.7) - 0.12) / 0.12, 0.08, 1.0)
	var lids: PackedVector2Array = []
	for i in 33:
		var angle: float = TAU / 32.0 * i
		lids.append(Vector2(cos(angle) * 62.0, sin(angle) * absf(sin(angle)) * 62.0 * open))
	draw_colored_polygon(lids.slice(0, 32), Color(color, 0.16))
	draw_polyline(lids, color, 5.0, true)
	var look: Vector2 = global_position.direction_to(player.global_position) * Vector2(26.0, 14.0 * open)
	var pupil: float = minf(20.0, 54.0 * open)
	draw_circle(look, pupil, color, true, -1.0, true)
	draw_circle(look, pupil * 0.5, Color(0.01, 0.01, 0.03), true, -1.0, true)
	draw_circle(look + Vector2(-0.3, -0.3) * pupil, pupil * 0.2, Color.WHITE, true, -1.0, true)
