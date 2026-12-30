extends EnemyNote
## Silence. No note can hurt it, only a player close by who plays nothing for a while.

const SILENCE_SECONDS: float = 1.5
const HEARING_DISTANCE: float = 700.0
const RADIUS: float = 40.0
const COLOR: Color = Color(0.82, 0.88, 1.0)
## Outline of a quarter rest.
const GLYPH: PackedVector2Array = [
	Vector2(-7, -27), Vector2(9, -8), Vector2(0, 3), Vector2(11, 17), Vector2(-3, 13), Vector2(-5, 20), Vector2(3, 28),
	Vector2(-12, 20), Vector2(-10, 9), Vector2(-1, 7), Vector2(-11, -6), Vector2(-1, -16),
]

var silence: float = 0.0


func _ready() -> void:
	super()
	player.note_played.connect(func(_note: Note) -> void: silence = 0.0)


func _pick_notes() -> Array[Note]:
	return []


func _process(delta: float) -> void:
	super(delta)
	if player.stats.health and global_position.distance_to(player.global_position) < HEARING_DISTANCE:
		silence += delta
		if silence >= SILENCE_SECONDS:
			player.stats.combo += 1
			_die(COLOR)


func _draw() -> void:
	_draw_rush()
	var color: Color = COLOR.lerp(Color(1, 0.25, 0.25), flash)
	draw_circle(Vector2.ZERO, RADIUS, Color(0.02, 0.02, 0.05, 0.92), true, -1.0, true)
	for i in 12:
		var angle: float = TAU / 12.0 * i + age * 0.4
		draw_arc(Vector2.ZERO, RADIUS, angle, angle + TAU / 22.0, 6, Color(color, 0.55), 3.0, true)
	draw_arc(Vector2.ZERO, RADIUS, -PI / 2.0, -PI / 2.0 + TAU * silence / SILENCE_SECONDS, 48, color, 7.0, true)
	draw_colored_polygon(GLYPH, color)
	draw_polyline(GLYPH + PackedVector2Array([GLYPH[0]]), color, 1.5, true)
