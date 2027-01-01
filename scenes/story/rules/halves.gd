extends "res://scenes/story/rules/rule.gd"
## HALF OF EVERYTHING: the two quarters of a half note stay tied together. Once one of them is played the other has
## to follow while the first still sounds. Then they are whole again, and only that counts.

const EnemyHalf = preload("res://scenes/enemies/enemy_half/enemy_half.gd")
const COLOR: Color = Color(1.0, 0.86, 0.45)
const SOUND_SECONDS: float = 4.0
## Where the beam sits on the stem of a quarter.
const STEM: Vector2 = Vector2(33, -80)
const SHOVE_RADIUS: float = 520.0

## The two parts, and the one that was played first: where, and how long it still sounds.
class Pair:
	var parts: Array[EnemyNote] = []
	var place: Vector2
	var color: Color
	var left: float = 0.0

var pairs: Array[Pair] = []
## Quarters that still have to jump out of the last one that broke.
var expected: int = 0


func _ready() -> void:
	super()
	z_index = -1


func _on_spawned(enemy: EnemyNote) -> void:
	if enemy is EnemyHalf:
		enemy.died.connect(func() -> void: expected = 2)
	elif expected:
		if expected == 2:
			pairs.append(Pair.new())
		expected -= 1
		var pair: Pair = pairs[-1]
		pair.parts.append(enemy)
		enemy.died.connect(_on_played.bind(pair, enemy, enemy.notes[0].get_color()))


func get_hint(line: String) -> String:
	if pairs.any(func(pair: Pair) -> bool: return pair.left > 0.0):
		return "Quick, the other one! It is at the end of the line."
	return line


func _on_played(pair: Pair, enemy: EnemyNote, color: Color) -> void:
	if is_over or pair not in pairs:
		return
	pair.parts.erase(enemy)
	if pair.parts:
		pair.place = enemy.global_position
		pair.color = color
		pair.left = SOUND_SECONDS
		return
	pairs.erase(pair)
	_mend((pair.place + enemy.global_position) / 2.0)


func _mend(at: Vector2) -> void:
	director._add_progress()
	Audio.play("sfx/chord_strike", 1.2, -6.0)
	get_tree().call_group("arena", "burst", at, COLOR, 2.2)
	say(at, "WHOLE AGAIN", COLOR)
	for enemy: EnemyNote in get_enemies():
		if enemy.global_position.distance_to(at) < SHOVE_RADIUS:
			enemy.push(at.direction_to(enemy.global_position) * 1000.0)


func _process(delta: float) -> void:
	for pair in pairs.duplicate():
		# Whoever is gone without having been played, like at the end of a practice. What is freed has no type any more.
		if pair.parts.any(func(part: Variant) -> bool: return not is_instance_valid(part)):
			pairs.erase(pair)
		elif pair.left > 0.0:
			pair.left -= delta
			if pair.left <= 0.0:
				pairs.erase(pair)
				say(pair.place, "TOO LATE", Color(0.7, 0.72, 0.95))
				Audio.play("sfx/ui_move", 0.5)
	queue_redraw()


func _draw() -> void:
	draw_from_arena()
	for pair in pairs:
		if pair.parts.is_empty() or not pair.parts.all(func(part: Variant) -> bool: return is_instance_valid(part)):
			continue
		var from: Vector2 = pair.parts[0].global_position + STEM
		if pair.left <= 0.0:
			if pair.parts.size() == 2:
				draw_line(from, pair.parts[1].global_position + STEM, Color(COLOR, 0.55), 9.0, true)
			continue
		# The first one sounds on, and the line burns down toward the one that is missing.
		var share: float = pair.left / SOUND_SECONDS
		var other: Vector2 = pair.parts[0].global_position
		var beat: float = 0.5 + 0.5 * sin(pair.left * 14.0)
		draw_line(pair.place, other, Color(COLOR, 0.25), 5.0, true)
		draw_line(other.lerp(pair.place, share), other, COLOR, 9.0, true)
		draw_circle(pair.place, 24.0 + 5.0 * beat, Color(pair.color, 0.35), true, -1.0, true)
		draw_circle(pair.place, 24.0 + 5.0 * beat, pair.color, false, 5.0, true)
		draw_arc(other, 60.0, -PI / 2.0, -PI / 2.0 + TAU * share, 40, COLOR, 7.0, true)
