extends CharacterBody2D
class_name EnemyNote

signal died

## Base of every enemy: it holds the notes that still have to be played to kill it.
## The other enemies only differ in which notes those are and how they change over time.

const FONT: Font = preload("res://assets/fonts/orbitron_bold.tres")
const LINE_WIDTH: float = 5.0
const PUSH_FADE: float = 3600.0
const WRONG_PUSH: float = 420.0
## A kill also shoves back the others around it.
const SHOVE: float = 600.0
const SHOVE_RADIUS: float = 260.0
## Room it keeps to the others, from edge to edge, and how hard it moves away when there is none, in walking speeds.
const SPACING: float = 80.0
const SPREAD: float = 1.5
const RUSH_SPEED: float = 2.0
## Drawn without the lights of the floor: where a few of them met, they burned its letter out. It is as bright as the
## ship's light would make it from one of these distances to the other, and only the target gets all of it.
const UNSHADED: Material = preload("res://scenes/enemies/unshaded.tres")
const LIT_FROM: float = 380.0
const LIT_TO: float = 760.0
const LIT: float = 0.9
## Out in the dark it stays this much brighter than the floor, so that it can be seen coming.
const DARK: float = 1.8
## What a chord would not touch, and everybody but the last one after the ship is gone.
const DIMMED: float = 0.3

@onready var nav_agent_node: NavigationAgent2D = $NavigationAgent2D
@onready var collision_shape_node: CollisionShape2D = $CollisionShape2D
@onready var player: Player = get_tree().get_first_node_in_group("players") as Player
@onready var arena: Arena = get_tree().get_first_node_in_group("arena")
@export var speed: int = 100
@export var base_points: int = 100
@export var damage: int = 1
## How hard a right note throws it back. That makes the room to walk away before the next one.
@export var hit_push: float = 900.0
@export var kill_sound: String = "kill_note"
## Shown the first time this enemy appears.
@export var display_name: String
@export var hint: String

var attacking: Player
var notes: Array[Note] = []
## What its notes are picked from.
var tones: Array = Note.tone.values()
## Some of its notes have been played, but not all.
var is_half_done: bool = false
var push_velocity: Vector2 = Vector2.ZERO
## Seconds since it appeared.
var age: float = 0.0
## 1 right after being hit, fading to 0.
var flash: float = 0.0
## A boss can't be hurt by what jumps over from others.
var can_resonate: bool = true
## Seconds it still runs, sent by a Conductor.
var rush: float = 0.0


func _ready() -> void:
	notes = _pick_notes()
	# A boss brings its own, and is always as bright as it can be.
	if can_resonate:
		material = UNSHADED
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.5)


func _pick_notes() -> Array[Note]:
	return [Note.new(tones.pick_random())]


## The next of its tones in the scale, up with 1 and down with -1. C2 and C are the same place in it.
func _get_neighbour(tone: int, way: int) -> int:
	var scale_tones: Array = tones.duplicate()
	scale_tones.sort()
	var place: int = scale_tones.find(tone) + way
	if scale_tones[posmod(place, scale_tones.size())] % 12 == tone % 12:
		place += way
	return scale_tones[posmod(place, scale_tones.size())]


func note_shot_hit(note_shot: Node2D) -> void:
	flash = 1.0
	var index: int = _find_note(note_shot.note)
	var throw: float = hit_push * (1.0 + 0.35 * player.get_upgrade("sforzando")) if index >= 0 else WRONG_PUSH
	push(player.global_position.direction_to(global_position) * throw)
	if index >= 0:
		var on_beat: bool = note_shot.is_on_beat
		player.stats.add_right_note(on_beat, 4 if player.has_upgrade("metronome") else 2)
		if on_beat:
			get_tree().call_group("arena", "ripple", global_position, Color.GOLD, 0.7)
		_play_combo_sound()
		_remove_note(index)
		player.resonate(self, note_shot.note, on_beat)
		return
	if not can_resonate:
		player.stats.boss_mistakes += 1
	player.stats.groove = 0
	if player.stats.combo > 1 and player.has_upgrade("pianissimo"):
		Audio.play("sfx/combo_break", 1.4, -6.0)
		get_tree().call_group("arena", "popup", global_position, "COMBO HALVED", Color(1, 0.7, 0.3))
		player.stats.combo /= 2
		return
	if player.stats.combo > 0:
		Audio.play("sfx/combo_break")
		get_tree().call_group("arena", "popup", global_position, "COMBO LOST", Color(1, 0.3, 0.3))
	else:
		Audio.play("sfx/ui_move", 0.5)
		if notes:
			get_tree().call_group("arena", "popup", global_position, "THAT WAS " + note_shot.note.get_display_name(), Color.WHITE)
	player.stats.combo = 0


## Which of its notes a shot takes away, or -1.
func _find_note(shot: Note) -> int:
	return notes.find_custom(func(note: Note) -> bool: return note.tone_played == shot.tone_played)


func wants(note: Note) -> bool:
	return _find_note(note) >= 0


## A chord plays its notes in every octave and takes all matching ones at once.
func chord_hit(chord: Array[Note]) -> void:
	flash = 1.0
	push(player.global_position.direction_to(global_position) * 1300.0)
	var hit: bool = false
	for i in range(notes.size() - 1, -1, -1):
		var pitch: int = notes[i].get_pitch_class()
		if chord.any(func(note: Note) -> bool: return note.get_pitch_class() == pitch):
			hit = true
			_remove_note(i)
	if hit:
		player.stats.combo += 1


## Loses a note without a shot.
func take_note(index: int) -> void:
	if can_resonate and index < notes.size():
		flash = 1.0
		push(player.global_position.direction_to(global_position) * hit_push * 0.6)
		_remove_note(index)


func push(impulse: Vector2) -> void:
	if impulse.length() > push_velocity.length():
		push_velocity = impulse


func _remove_note(index: int) -> void:
	var color: Color = notes[index].get_color()
	notes.remove_at(index)
	is_half_done = true
	if notes.is_empty():
		_die(color)


## Where it comes from, seen behind it while it runs.
func _draw_rush() -> void:
	if rush and velocity:
		for i in [-1, 0, 1]:
			var start: Vector2 = velocity.normalized().rotated(PI + i * 0.5) * (_get_radius() + 12.0)
			draw_line(start, start - velocity.normalized() * (46.0 if i else 70.0), Color(1, 1, 1, 0.7), 4.0, true)


func _die(color: Color) -> void:
	# Rounding matters: 100 times 2.3 comes out just under 230.
	var points: int = roundi(base_points * player.stats.get_multiplier())
	player.stats.score += points
	Audio.play("sfx/" + kill_sound)
	get_tree().call_group("arena", "burst", global_position, color, 1.0)
	get_tree().call_group("arena", "popup", global_position, "+%d" % points, color)
	for other: EnemyNote in get_tree().get_nodes_in_group("enemies"):
		if global_position.distance_to(other.global_position) < SHOVE_RADIUS:
			other.push(player.global_position.direction_to(other.global_position) * SHOVE)
	died.emit()
	queue_free()


func _play_combo_sound() -> void:
	Audio.play("sfx/combo", _get_combo_pitch(player.stats.combo), -4.0)


## Climbs the minor pentatonic scale, which fits the music, up to every tenth of a combo. Then it starts again below.
static func _get_combo_pitch(combo: int) -> float:
	const SCALE: Array[int] = [0, 3, 5, 7, 10, 12, 15, 17, 19, 22]
	return 2.0 ** (SCALE[posmod(combo - 1, SCALE.size())] / 12.0)


func _process(delta: float) -> void:
	age += delta
	rush = maxf(rush - delta, 0.0)
	flash = move_toward(flash, 0.0, 5.0 * delta)
	if can_resonate:
		var brightness: float = _get_brightness()
		# With HDR a shade is darkened twice, and on Medium and High nobody could be seen in the dark.
		if brightness < 1.0 and get_viewport().use_hdr_2d:
			brightness = Color(brightness, 0, 0).linear_to_srgb().r
		self_modulate = Color(brightness, brightness, brightness)
	# Nothing may cover the one that has to be read.
	z_index = int(player.target_node.enemy == self)
	queue_redraw()


func _get_brightness() -> float:
	if player.stats.health == 0:
		return 1.0 if player.killer == self else DIMMED
	if player.chord_open and player.chord_notes:
		var is_struck: bool = notes.any(func(note: Note) -> bool:
			return player.chord_notes.any(func(other: Note) -> bool: return other.get_pitch_class() == note.get_pitch_class()))
		return 1.0 if is_struck else DIMMED
	var near: float = smoothstep(LIT_TO, LIT_FROM, global_position.distance_to(player.global_position))
	var brightness: float = minf(arena.darkness_node.color.get_luminance() * DARK + near, LIT)
	return maxf(brightness, player.target_node.light_node.energy) if player.target_node.lit == self else brightness


func _physics_process(delta: float) -> void:
	velocity = push_velocity
	push_velocity = push_velocity.move_toward(Vector2.ZERO, PUSH_FADE * delta)
	if not attacking:
		nav_agent_node.target_position = player.global_position
		var direction: Vector2 = global_position.direction_to(nav_agent_node.get_next_path_position())
		var walk: Vector2 = _get_walk_velocity(direction) * (RUSH_SPEED if rush else 1.0)
		velocity += walk + _get_spread(direction) * walk.length() * SPREAD
	move_and_slide()
	if attacking:
		attacking.take_damage(damage, self)


## Away from the others that are too close, but never toward the ship: that would make the front ones faster.
func _get_spread(direction: Vector2) -> Vector2:
	var away: Vector2 = Vector2.ZERO
	for other: EnemyNote in get_tree().get_nodes_in_group("enemies"):
		if other != self:
			var gap: float = global_position.distance_to(other.global_position) - _get_radius() - other._get_radius()
			if gap < SPACING:
				away += other.global_position.direction_to(global_position) * minf(1.0 - gap / SPACING, 1.0)
	away -= direction * maxf(away.dot(direction), 0.0)
	return away.limit_length()


func _get_radius() -> float:
	return (collision_shape_node.shape as CircleShape2D).radius * global_scale.x


func _get_walk_velocity(direction: Vector2) -> Vector2:
	return direction * speed


func _on_attack_range_body_entered(body: Node2D) -> void:
	if body.is_in_group("players"):
		attacking = body


func _on_attack_range_body_exited(body: Node2D) -> void:
	if body.is_in_group("players"):
		attacking = null


func _draw() -> void:
	if notes.is_empty():
		return
	_draw_rush()
	_draw_stem(36.0, 1 if notes[0].is_natural() else 2, notes[0].get_color())
	_draw_head(Vector2.ZERO, 36.0, notes[0])


## A note head with its letter.
func _draw_head(center: Vector2, radius: float, note: Note) -> void:
	var color: Color = note.get_color().lerp(Color.WHITE, flash)
	draw_circle(center, radius, Color(0.02, 0.02, 0.05, 0.92), true, -1.0, true)
	draw_circle(center, radius, Color(color, 0.16), true, -1.0, true)
	draw_circle(center, radius, color, false, LINE_WIDTH, true)
	_draw_text(center, note.get_display_name(), int(radius * 0.95), color.lerp(Color.WHITE, 0.55))
	if Settings.get_value("key_hints"):
		_draw_key_hint(center + Vector2(0, radius), note)


## A little key cap with the key to press, and an arrow like the one on Shift for sharps.
func _draw_key_hint(center: Vector2, note: Note) -> void:
	const INK: Color = Color(0.05, 0.04, 0.12)
	var sharp: bool = not note.is_natural()
	var key: String = NoteKeys.get_note_key(note)
	var key_width: float = FONT.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	var width: float = maxf(key_width + 12.0, 25.0) + (17.0 if sharp else 0.0)
	draw_rect(Rect2(center - Vector2(width / 2.0 + 2.0, 14.0), Vector2(width + 4.0, 28.0)), INK)
	draw_rect(Rect2(center - Vector2(width / 2.0, 12.0), Vector2(width, 24.0)), Color(0.86, 0.86, 0.95))
	if sharp:
		var at: Vector2 = center + Vector2(-width / 2.0 + 13.0, 0)
		var arrow: PackedVector2Array = [Vector2(0, -8), Vector2(8, 0), Vector2(3, 0), Vector2(3, 7), Vector2(-3, 7), Vector2(-3, 0), Vector2(-8, 0)]
		draw_colored_polygon(Transform2D(0.0, at) * arrow, INK)
	_draw_text(center + Vector2(9.0 if sharp else 0.0, 0), key, 17, INK)


func _draw_text(center: Vector2, text: String, font_size: int, color: Color) -> void:
	var width: float = FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var baseline: float = (FONT.get_ascent(font_size) - FONT.get_descent(font_size)) / 2.0
	draw_string(FONT, center + Vector2(-width / 2.0, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


## The stem of a note head, with one flag for naturals and two for sharps. It leans back as the note moves.
func _draw_stem(radius: float, flags: int, color: Color) -> void:
	var top: Vector2 = Vector2(radius - clampf(velocity.x * 0.05, -16.0, 16.0), -radius * 2.3)
	draw_line(Vector2(radius - LINE_WIDTH / 2.0, 0), top, color, LINE_WIDTH, true)
	for i in flags:
		var start: Vector2 = top + Vector2(0, i * 17.0)
		var flag: PackedVector2Array = []
		for step in 9:
			flag.append(start.bezier_interpolate(start + Vector2(4, 20), start + Vector2(30, 18), start + Vector2(20, 46), step / 8.0))
		draw_polyline(flag, color, LINE_WIDTH, true)
