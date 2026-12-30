extends "res://scenes/story/rules/rule.gd"
## FORTISSIMO: the Silence closes in from all sides. Every enemy that falls pushes it back, and out there in it the
## ship slowly fades.

const COLOR: Color = Color(0.7, 0.72, 0.95)
const DARK: Color = Color(0.03, 0.035, 0.09)
## The front of it, so that it can be told from a floor that is only dark.
const SMOKE: Color = Color(0.2, 0.22, 0.4)
const START: float = 1650.0
const MOST: float = 1500.0
## By difficulty: how near it comes, and how fast.
const LEAST: Array[float] = [820.0, 720.0, 640.0]
const SPEED: Array[float] = [26.0, 36.0, 48.0]
const PUSH: float = 75.0
const BIG_PUSH: float = 110.0
## Out there this long before it hurts, and then again and again.
const GRACE: float = 1.3
const REPEAT: float = 2.2
const CORNERS: int = 120
const OUTER: float = 3400.0

## The way it is meant to go, and the way it is drawn: pushes are quick, but not at once.
var goal: float = START
var radius: float = START
var outside: float = 0.0
var age: float = 0.0
@onready var level: int = clampi(Settings.get_value("difficulty"), 0, 2)


func _ready() -> void:
	super()
	# Over the floor and under everything that has to be read.
	z_index = -1


func _on_spawned(enemy: EnemyNote) -> void:
	enemy.died.connect(func() -> void:
		goal = minf(goal + (BIG_PUSH if enemy.base_points >= 200 else PUSH), MOST))


func contains(place: Vector2) -> bool:
	return place.length() > radius


func get_hint(line: String) -> String:
	return "Too quiet out here! Back to the middle." if outside > 0.0 else line


func _process(delta: float) -> void:
	age += delta
	if not generator.is_practising:
		goal = maxf(goal - SPEED[level] * delta, LEAST[level])
	radius = lerpf(radius, goal, 1.0 - exp(-5.0 * delta))
	if contains(player.global_position) and not generator.is_practising:
		outside += delta
		if outside >= GRACE:
			outside = GRACE - REPEAT
			player.take_damage()
			if player.stats.health == 0:
				get_tree().call_group("hud", "show_banner", "THE SILENCE GOT YOU", "Stay out of the dark. Every kill pushes it back")
	else:
		outside = 0.0
	# The way back, for the minimap.
	if outside == 0.0:
		remove_from_group("goals")
	elif not is_in_group("goals"):
		add_to_group("goals")
	queue_redraw()


## A ring of smoke with an edge that breathes, and Rests drifting in it.
func _draw() -> void:
	var points: PackedVector2Array = []
	var colors: PackedColorArray = []
	var edge: PackedVector2Array = []
	for i in CORNERS + 1:
		var angle: float = TAU / CORNERS * i
		var wave: float = 16.0 * sin(angle * 9.0 + age * 1.3) + 10.0 * sin(angle * 14.0 - age * 2.1)
		var way: Vector2 = Vector2.from_angle(angle)
		edge.append(way * (radius + wave))
		for step in [[radius + wave, Color(SMOKE, 0.75)], [radius + wave + 260.0, Color(DARK, 0.9)], [OUTER, Color(DARK, 0.95)]]:
			points.append(way * step[0])
			colors.append(step[1])
	var triangles: PackedInt32Array = []
	for i in CORNERS:
		for ring in 2:
			var from: int = i * 3 + ring
			triangles.append_array([from, from + 1, from + 3, from + 1, from + 4, from + 3])
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), triangles, points, colors)
	draw_polyline(edge, Color(COLOR, 0.75), 5.0, true)
	const GLYPH: PackedVector2Array = preload("res://scenes/enemies/enemy_rest/enemy_rest.gd").GLYPH
	for i in 26:
		var angle: float = TAU / 26.0 * i + age * (0.05 + 0.02 * (i % 3))
		var at: Vector2 = Vector2.from_angle(angle) * (radius + 110.0 + 150.0 * (i % 4))
		draw_set_transform(at, 0.3 * sin(age + i), Vector2.ONE * (1.0 + 0.4 * (i % 3)))
		draw_colored_polygon(GLYPH, Color(COLOR, 0.4))
	draw_set_transform(Vector2.ZERO)


## Out of breath: it flies apart.
func finish() -> void:
	is_over = true
	set_process(false)
	var tween: Tween = create_tween()
	tween.tween_method(func(reach: float) -> void:
		radius = reach
		queue_redraw(), radius, OUTER - 200.0, 1.2).set_ease(Tween.EASE_IN)
