extends "res://scenes/enemies/enemy_silence/enemy_silence.gd"
## Beethoven's Fifth, the first boss of the encore. For every phrase it knocks three times and sends out a wave,
## then it plays the phrase, and only then it can be answered. Whoever takes too long hears it knock again.

enum state {
	KNOCK,
	CALL,
	ANSWER,
}
const KNOCKS: int = 3
## Seconds before its first knock.
const GRACE: float = 1.0
## From one note of the motif to the next: short, short, short, long.
const SHORT: float = 0.2
const LONG: float = 0.7
const WAVE_SPEED: float = 1100.0
const WAVE_DAMAGE: int = 2
## How thick the wave is. More than ship and wave can move toward each other in one physics frame.
const WAVE_WIDTH: float = 60.0
## It gets angrier with every phrase. From the first to the last: how far the wave goes, the seconds between
## two knocks, and how long it waits for an answer, before the difficulty.
const REACH: Vector2 = Vector2(760, 1100)
const BEAT: Vector2 = Vector2(0.45, 0.32)
const PATIENCE: Vector2 = Vector2(7.5, 4.5)

var current: state = state.KNOCK
## Seconds in this state, and how many knocks or notes of it have sounded.
var clock: float = -GRACE
var sounded: int = 0
## Whether it has played the phrase that has to be answered.
var is_called: bool = false
## Where the wave started, and how far it is. Below 0 there is none.
var wave_center: Vector2
var wave_radius: float = -1.0
var wave_reach: float = 0.0


func _init() -> void:
	song = Story.FIFTH
	final_chord = [T.C, T.DS, T.G]
	base_color = Color(1.0, 0.62, 0.3)


func _by_anger(values: Vector2) -> float:
	return lerpf(values.x, values.y, float(phrase) / song.size())


func _process(delta: float) -> void:
	super(delta)
	if player.stats.health == 0:
		return
	clock += delta
	match current:
		state.KNOCK:
			var beat: float = _by_anger(BEAT)
			if sounded < KNOCKS and clock >= sounded * beat:
				_sound(T.G)
			elif sounded == KNOCKS and clock >= KNOCKS * beat:
				_sound(T.DS)
				_send_wave()
				_enter(state.ANSWER if is_called else state.CALL)
				# The last note of the knock rings before the phrase starts.
				clock = 0.0 if is_called else -LONG
		state.CALL:
			if sounded < notes.size() and clock >= sounded * SHORT:
				_sound(notes[sounded].tone_played)
			elif clock >= (notes.size() - 1) * SHORT + LONG:
				is_called = true
				_enter(state.ANSWER)
		state.ANSWER:
			if clock >= _by_anger(PATIENCE) * _get_patience():
				_enter(state.KNOCK)


## Longer on easy, shorter on hard, like the wait between groups of enemies.
func _get_patience() -> float:
	var generator: Path2D = player.get_node("Path2D")
	return generator.difficulty.wait / generator.DIFFICULTIES[Settings.difficulty_level.NORMAL].wait


func _enter(next: state) -> void:
	current = next
	clock = 0.0
	sounded = 0


## An octave below the player's own notes.
func _sound(tone: int) -> void:
	sounded += 1
	flash = 1.0
	Audio.play("notes/" + Note.new(tone).get_note_tone(), 0.5, 3.0)
	get_tree().call_group("arena", "ripple", global_position, base_color, 0.5)


func _send_wave() -> void:
	wave_center = global_position
	wave_radius = _get_radius()
	wave_reach = _by_anger(REACH)
	Audio.play("sfx/kill_crescendo", 0.7)
	player.camera_node.shake(0.5)
	get_tree().call_group("arena", "burst", global_position, base_color, 1.5)


func _physics_process(delta: float) -> void:
	super(delta)
	if wave_radius < 0.0:
		return
	wave_radius += WAVE_SPEED * delta
	var distance: float = wave_center.distance_to(player.global_position)
	if wave_radius > wave_reach:
		wave_radius = -1.0
	elif distance <= wave_radius and distance > wave_radius - WAVE_WIDTH:
		player.take_damage(WAVE_DAMAGE)


## It stands still to knock, so the circle stays where it is.
func _get_walk_velocity(direction: Vector2) -> Vector2:
	return Vector2.ZERO if current == state.KNOCK else super(direction)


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
		_enter(state.KNOCK)


func _draw() -> void:
	_draw_attack()
	super()


func _draw_attack() -> void:
	if wave_radius >= 0.0:
		var fading: float = 1.0 - wave_radius / wave_reach
		var center: Vector2 = to_local(wave_center)
		draw_circle(center, wave_radius, Color(base_color, 0.35 + 0.35 * fading), false, 34.0, true)
		draw_circle(center, wave_radius, Color(1.0, 0.95, 0.85, 0.6 + 0.4 * fading), false, 9.0, true)
	if current != state.KNOCK or clock < 0.0:
		return
	# The circle fills up until the wave comes.
	var reach: float = _by_anger(REACH)
	var filled: float = clampf(clock / (KNOCKS * _by_anger(BEAT)), 0.0, 1.0)
	draw_circle(Vector2.ZERO, reach, Color(1.0, 0.2, 0.15, 0.07), true, -1.0, true)
	draw_circle(Vector2.ZERO, reach * filled, Color(1.0, 0.2, 0.15, 0.08), true, -1.0, true)
	draw_circle(Vector2.ZERO, reach, Color(1.0, 0.3, 0.2, 0.55 + 0.45 * flash), false, 6.0, true)
	for i in KNOCKS:
		draw_circle(Vector2((i - 1) * 44.0, RADIUS + 62.0), 14.0, Color(1.0, 0.3, 0.2) if i < sounded else Color(1.0, 0.3, 0.2, 0.25), true, -1.0, true)


## One piece of its shell for every phrase that is left, and spikes that turn faster as it gets angrier.
func _draw_shell(color: Color) -> void:
	var left: int = song.size() + 1 - phrase
	var step: float = TAU / (song.size() + 1)
	for i in left:
		draw_arc(Vector2.ZERO, RADIUS + 6.0, -PI / 2.0 + step * (i + 0.06), -PI / 2.0 + step * (i + 0.94), 14, color, 10.0, true)
	var turn: float = age * (0.4 + 0.25 * phrase)
	for i in 12:
		var way: Vector2 = Vector2.from_angle(turn + TAU / 12.0 * i)
		var tip: float = RADIUS + 32.0 + 16.0 * flash
		draw_colored_polygon([way * (RADIUS + 15.0) + way.orthogonal() * 9.0, way * tip, way * (RADIUS + 15.0) - way.orthogonal() * 9.0], Color(color, 0.8))


func _draw_notes() -> void:
	if is_final() or is_called:
		super()
	elif current == state.CALL and sounded:
		# The phrase appears note by note, as it is played.
		_draw_head(Vector2.ZERO, 46.0 + 14.0 * flash, notes[sounded - 1])
		for i in sounded:
			_draw_small_note(i - (notes.size() - 1) / 2.0, notes[i])
