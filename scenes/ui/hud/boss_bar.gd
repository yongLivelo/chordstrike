extends Control
## What is left of a boss, one block for each phrase and one for the chord, and what to do right now.

const FONT: Font = preload("res://assets/fonts/orbitron_bold.tres")
const Silence = preload("res://scenes/enemies/enemy_silence/enemy_silence.gd")
const Piece = preload("res://scenes/enemies/enemy_piece/enemy_piece.gd")
const GAP: float = 8.0
const SLANT: float = 7.0
const FONT_SIZE: int = 30
const DODGE_COLOR: Color = Color(1.0, 0.35, 0.28)
const PLAY_COLOR: Color = Color(0.4, 1.0, 0.75)

var boss: Silence
var shown: float = 0.0


func _process(delta: float) -> void:
	if not is_instance_valid(boss) or boss.is_queued_for_deletion():
		boss = null
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if enemy is Silence and not enemy.is_queued_for_deletion():
				boss = enemy
	shown = move_toward(shown, float(boss != null), 4.0 * delta)
	visible = boss != null
	queue_redraw()


func _draw() -> void:
	if not boss:
		return
	var count: int = boss.song.size() + 1
	var width: float = (size.x - SLANT - GAP * (count - 1)) / count
	var left_in_phrase: float = float(boss.notes.size()) / boss._get_phrase().size()
	var turn: int = boss.get_turn() if boss is Piece else -1
	for i in count:
		var left: float = i * (width + GAP)
		# The second half has another color from the start: something is going to happen there.
		var color: Color = boss.data.second.color if turn >= 0 and i >= turn else boss.base_color
		if i == turn and not boss.is_turned:
			_draw_turn(left + (SLANT - GAP) / 2.0)
		_draw_block(left, width, Color(1, 1, 1, 0.13 * shown))
		if i > boss.phrase:
			_draw_block(left, width, Color(color, shown))
		elif i == boss.phrase:
			_draw_block(left, width * left_in_phrase, Color(color.lerp(Color.WHITE, 0.4), shown))
	var cue: Array = _get_cue()
	var text_width: float = FONT.get_string_size(cue[0], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var baseline: Vector2 = Vector2((size.x - text_width) / 2.0, size.y + 37.0)
	draw_string_outline(FONT, baseline, cue[0], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, 8, Color(0.01, 0.005, 0.03, 0.85))
	draw_string(FONT, baseline, cue[0], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, cue[1])


func _draw_block(left: float, width: float, color: Color) -> void:
	draw_colored_polygon([Vector2(left + SLANT, 0), Vector2(left + SLANT + width, 0), Vector2(left + width, size.y), Vector2(left, size.y)], color)


## A little diamond between the halves, until it has turned.
func _draw_turn(at: float) -> void:
	var middle: Vector2 = Vector2(at, size.y / 2.0)
	for part: Array in [[13.0, Color(0.01, 0.005, 0.03)], [9.0, Color.WHITE]]:
		draw_colored_polygon([middle + Vector2(0, -part[0]), middle + Vector2(part[0], 0), middle + Vector2(0, part[0]), middle - Vector2(part[0], 0)], Color(part[1], shown))


func _get_cue() -> Array:
	if boss.is_final():
		return ["STRIKE THE CHORD", Color.GOLD]
	if boss is Piece:
		if boss.is_turning():
			# The big title says it all.
			return ["", Color.WHITE]
		if boss.is_resting():
			return ["WELL PLAYED" if boss.phrase else "HERE IT COMES", boss.base_color.lerp(Color.WHITE, 0.3)]
		if boss.current == boss.state.KNOCK or boss.current == boss.state.CALL and boss.clock < 0.0:
			return ["DODGE", DODGE_COLOR]
		if boss.current == boss.state.CALL:
			return ["LISTEN", boss.base_color.lerp(Color.WHITE, 0.3)]
	return ["PLAY IT BACK", PLAY_COLOR]
