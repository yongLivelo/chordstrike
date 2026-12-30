extends "res://scenes/story/rules/rule.gd"
## THE QUIET: a note that was played follows the ship, and only counts once it has been brought home.
## The more come at once, the longer the tune they sing. A hit scatters them, and they wait to be picked up.

const COLOR: Color = Color(1.0, 0.82, 0.4)
const RADIUS: float = 125.0
const GAP: float = 54.0
## The first one keeps out of the ring of the ship.
const FIRST_GAP: float = 125.0
const PICK_UP: float = 150.0
const SCATTER: float = 260.0
## A scattered one can't be picked up again before it has flown away.
const DAZED_SECONDS: float = 0.7
const SING_SECONDS: float = 0.17
## The next home is so far from the ship, and never next to a wall.
const NEAREST: float = 750.0
const FURTHEST: float = 1300.0
const EDGE: Vector2 = Vector2(300, 280)
const ARROW_DISTANCE: float = 170.0
const CHOIR: int = 4

## {note, place, goal, dazed}: those behind the ship in their order, those that wait somewhere, and those that go in.
var tail: Array[Dictionary] = []
var lost: Array[Dictionary] = []
var arriving: Array[Dictionary] = []
var until_next: float = 0.0
var singing: int = 0
var age: float = 0.0
var health: int = 0
## Grows with everybody who comes in.
var glow: float = 0.0


func _ready() -> void:
	super()
	z_index = -1
	health = player.stats.health
	player.stats.health_change.connect(_on_health_change)
	_move()


func _on_spawned(enemy: EnemyNote) -> void:
	var note: Note = enemy.notes[0]
	enemy.died.connect(func() -> void:
		if not is_over:
			tail.append({"note": note, "place": enemy.global_position, "goal": enemy.global_position, "dazed": 0.0}))


func get_hint(line: String) -> String:
	if lost and tail.is_empty():
		return "They only got a fright. Fly over them to pick them up."
	# Until the first ones are home.
	if tail and director.progress < CHOIR:
		return "It follows you now. Fly it into the golden ring."
	return line


## Somebody else has left the door open.
func _move() -> void:
	var inside: Vector2 = Arena.HALF_SIZE - EDGE
	var place: Vector2 = Vector2.ZERO
	for i in 60:
		place = Vector2(randf_range(-inside.x, inside.x), randf_range(-inside.y, inside.y))
		var distance: float = place.distance_to(player.global_position)
		if distance > NEAREST and distance < FURTHEST:
			break
	global_position = place
	reset_physics_interpolation()
	add_to_group("goals") # for the minimap
	scale = Vector2.ONE * 0.01
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_health_change(now: int, _most: int) -> void:
	if now < health and tail and not is_over:
		say(player.global_position + Vector2(0, -60), "WAIT FOR ME!", COLOR)
		for one in tail:
			one.goal = (one.place + Vector2.from_angle(randf() * TAU) * SCATTER).clamp(-Arena.HALF_SIZE * 0.9, Arena.HALF_SIZE * 0.9)
			one.dazed = DAZED_SECONDS
		lost.append_array(tail)
		tail.clear()
	health = now


func _process(delta: float) -> void:
	age += delta
	glow = move_toward(glow, 0.0, delta * 1.5)
	var leader: Vector2 = player.global_position
	for i in tail.size():
		var place: Vector2 = tail[i].place
		var gap: float = GAP if i else FIRST_GAP
		if place.distance_to(leader) > gap:
			tail[i].place = place.lerp(leader + leader.direction_to(place) * gap, 1.0 - exp(-14.0 * delta))
		leader = tail[i].place
	for one in lost.duplicate():
		one.dazed -= delta
		one.place = one.place.lerp(one.goal, 1.0 - exp(-6.0 * delta))
		if one.dazed <= 0.0 and one.place.distance_to(player.global_position) < PICK_UP:
			lost.erase(one)
			tail.append(one)
			Audio.play("notes/" + one.note.get_note_tone(), 2.0, -8.0)
	if arriving:
		_sing(delta)
	elif tail and scale.x > 0.9 and player.global_position.distance_to(global_position) < RADIUS:
		arriving = tail.duplicate()
		singing = arriving.size()
		tail.clear()
		until_next = 0.0
	queue_redraw()


## One after the other, each with its own sound.
func _sing(delta: float) -> void:
	for one in arriving:
		one.place = one.place.lerp(global_position, 1.0 - exp(-9.0 * delta))
	until_next -= delta
	if until_next > 0.0:
		return
	until_next = SING_SECONDS
	var one: Dictionary = arriving.pop_front()
	glow = 1.0
	Audio.play("notes/" + one.note.get_note_tone())
	get_tree().call_group("arena", "burst", global_position, one.note.get_color(), 0.9)
	director._add_progress()
	if arriving:
		return
	if singing >= CHOIR:
		say(global_position, "A CHOIR OF %d" % singing, COLOR)
		Audio.play("sfx/combo_milestone")
	else:
		say(global_position, "HOME", COLOR)
	remove_from_group("goals")
	scale = Vector2.ONE * 0.01
	var tween: Tween = create_tween()
	tween.tween_interval(0.35)
	tween.tween_callback(_move)


func _draw() -> void:
	var beat: float = 0.5 + 0.5 * sin(age * 4.0)
	draw_circle(Vector2.ZERO, RADIUS, Color(COLOR, 0.1 + 0.14 * glow), true, -1.0, true)
	draw_circle(Vector2.ZERO, RADIUS, COLOR, false, 6.0, true)
	draw_circle(Vector2.ZERO, RADIUS + 14.0 + 10.0 * beat, Color(COLOR, 0.35), false, 3.0, true)
	# A little house with a light on.
	var house: PackedVector2Array = [Vector2(-34, 38), Vector2(-34, -4), Vector2(-46, -4), Vector2(0, -46), Vector2(46, -4), Vector2(34, -4), Vector2(34, 38), Vector2(-34, 38)]
	draw_colored_polygon(house, Color(COLOR, 0.14 + 0.25 * glow))
	draw_polyline(house, COLOR, 5.0, true)
	draw_rect(Rect2(-11, 2, 22, 36), Color(COLOR, 0.65 + 0.35 * beat))

	draw_from_arena()
	for i in tail.size():
		_draw_one(tail[i], sin(age * 9.0 - i * 0.7) * 5.0)
	for one in arriving:
		_draw_one(one, 0.0)
	for one in lost:
		_draw_one(one, sin(age * 3.0) * 4.0)
		draw_circle(one.place, 30.0 + 6.0 * beat, Color(COLOR, 0.7), false, 3.0, true)
	var way: Vector2 = global_position - player.global_position
	if tail and way.length() > 420.0:
		draw_set_transform_matrix(get_global_transform().affine_inverse() * Transform2D(way.angle(), player.global_position + way.normalized() * (ARROW_DISTANCE + 8.0 * beat)))
		draw_colored_polygon([Vector2(26, 0), Vector2(-14, -22), Vector2(-4, 0), Vector2(-14, 22)], COLOR)


## Filled and without a key, so nobody takes it for one that still has to be played. It looks where it goes.
func _draw_one(one: Dictionary, hop: float) -> void:
	var at: Vector2 = one.place + Vector2(0, hop)
	var color: Color = one.note.get_color()
	draw_line(at + Vector2(14, 0), at + Vector2(14, -42), color, 4.0, true)
	draw_line(at + Vector2(14, -41), at + Vector2(26, -27), color, 4.0, true)
	draw_circle(at, 16.0, color, true, -1.0, true)
	var look: Vector2 = at.direction_to(player.global_position) * 3.0
	for side in [-6, 6]:
		draw_circle(at + Vector2(side, -2), 5.0, Color.WHITE, true, -1.0, true)
		draw_circle(at + Vector2(side, -2) + look * 0.7, 2.6, Color(0.05, 0.04, 0.12), true, -1.0, true)
