extends Node2D
## Draws the player: a hexagon with a tuning fork for a gun and the chord meter around it.

const RADIUS: float = 60.0
const METER_RADIUS: float = 82.0
## An enemy that is this close, from edge to edge, shows as a red arc on its side.
const DANGER_GAP: float = 200.0
const DANGER_RADIUS: float = 120.0
const WING_RADIUS: float = 100.0

## Nobody for the one that flies through the tunnel.
@onready var player: Player = get_parent() as Player
var color: Color = Color.WHITE
var charge: float = 0.0
var recoil: float = 0.0
## One note circles the ship for every tenth of the combo.
var combo: int = 0
var age: float = 0.0
const MOST_SATELLITES: int = 8


func _process(delta: float) -> void:
	age += delta
	recoil = move_toward(recoil, 0.0, 6.0 * delta)
	queue_redraw()


func _draw() -> void:
	var beat: float = Audio.get_beat_pulse()
	var hull: PackedVector2Array = _get_hexagon(RADIUS)
	draw_colored_polygon(hull, Color(0.02, 0.02, 0.06, 0.9))
	draw_colored_polygon(hull, Color(color, 0.1))

	# Tuning fork, pushed back by each shot.
	var fork: Vector2 = Vector2(-14.0 * recoil, 0.0)
	draw_line(fork + Vector2(RADIUS * 0.866, 0), fork + Vector2(66, 0), color, 6.0, true)
	draw_polyline([fork + Vector2(94, -11), fork + Vector2(66, -11), fork + Vector2(66, 11), fork + Vector2(94, 11)], color, 6.0, true)

	_draw_closed(hull, color, 6.0)
	_draw_closed(_get_hexagon(RADIUS - 14.0), Color(color, 0.35), 2.0)
	draw_circle(Vector2.ZERO, 11.0 + 5.0 * beat, color, true, -1.0, true)
	draw_circle(Vector2.ZERO, 26.0 + 4.0 * beat, Color(color, 0.5), false, 2.0, true)

	# It closes in on every beat, which is the moment to play.
	if Audio.has_beat():
		var closing: float = 1.0 - beat
		draw_circle(Vector2.ZERO, METER_RADIUS + 12.0 + 62.0 * beat, Color(1, 1, 1, 0.34 * closing * closing), false, 3.0, true)
	var satellites: int = mini(combo / 10, MOST_SATELLITES)
	for i in satellites:
		var place: Vector2 = Vector2.from_angle(age * 1.8 + TAU / satellites * i) * (METER_RADIUS + 22.0)
		draw_circle(place, 7.0 + 3.0 * beat, Note.new([0, 2, 4, 5, 7, 9, 11, 12][i]).get_color(), true, -1.0, true)

	if charge > 0.0:
		var full: bool = charge >= 1.0
		var meter_color: Color = Color(1, 1, 1, 0.6 + 0.4 * beat) if full else Color(0.6, 0.65, 1.0, 0.45)
		draw_arc(Vector2.ZERO, METER_RADIUS, 0.0, TAU * charge, 64, meter_color, 5.0 if full else 3.0, true)
	if player and player.has_upgrade("rubato"):
		_draw_rubato(beat)
	_draw_danger()


## Two wings behind it fill up on the way, and glow until the throw.
func _draw_rubato(beat: float) -> void:
	var full: bool = player.rubato == 1.0
	var wing_color: Color = Color(1.0, 0.84, 0.3, 0.65 + 0.35 * beat if full else 0.5)
	for side in [-1.0, 1.0]:
		var start: float = PI + side * 0.2
		draw_arc(Vector2.ZERO, WING_RADIUS, start, start + side * 0.9, 16, Color(wing_color, 0.12), 6.0, true)
		if player.rubato > 0.0:
			draw_arc(Vector2.ZERO, WING_RADIUS, start, start + side * 0.9 * player.rubato, 16, wing_color, 9.0 if full else 6.0, true)


## The eyes are on the target. What comes close meanwhile has to be seen from the corner of the eye.
func _draw_danger() -> void:
	if not player or player.unbreakable:
		return
	for enemy: EnemyNote in get_tree().get_nodes_in_group("enemies"):
		var danger: float = get_danger(enemy)
		if danger > 0.0:
			var side: float = global_position.angle_to_point(enemy.global_position) - rotation
			draw_arc(Vector2.ZERO, DANGER_RADIUS, side - 0.34, side + 0.34, 14, Color(1.0, 0.25, 0.2, danger), 4.0 + 6.0 * danger, true)


## From 0 for one that is far enough away to 1 for one that touches the ship.
func get_danger(enemy: EnemyNote) -> float:
	var gap: float = global_position.distance_to(enemy.global_position) - enemy._get_radius() - RADIUS
	return clampf(1.0 - gap / DANGER_GAP, 0.0, 1.0)


func _get_hexagon(radius: float) -> PackedVector2Array:
	var points: PackedVector2Array = []
	for i in 6:
		points.append(Vector2.from_angle(TAU / 6.0 * i + TAU / 12.0) * radius)
	return points


func _draw_closed(points: PackedVector2Array, line_color: Color, width: float) -> void:
	# Starting halfway along an edge keeps the seam out of the corners.
	var middle: Vector2 = (points[0] + points[-1]) / 2.0
	draw_polyline(PackedVector2Array([middle]) + points + PackedVector2Array([middle]), line_color, width, true)
