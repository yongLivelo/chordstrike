extends Node2D
## Picks the enemy the player means, the one nearest to the cursor, and marks it. Shots go to it,
## and the camera leans a little its way.

## Further from the cursor than this, no enemy is meant.
const REACH: float = 400.0
## How much nearer another enemy has to be to take over, so two that are about equally near don't take turns.
const LEAD: float = 60.0
## Even a hand that rests moves the mouse this much.
const REST: float = 40.0
## A target that comes by itself has to be noticed first. Until the marker has closed around it, a wrong note
## doesn't count.
const CLOSE_SECONDS: float = 0.25
const LIGHT_SECONDS: float = 0.15
## The light goes much slower than it comes. With every step of the ship the mouse leaves the target for a
## moment, and it would blink in that rhythm.
const AFTERGLOW_SECONDS: float = 1.8

@onready var player: Player = get_parent()
@onready var light_node: PointLight2D = $PointLight2D

var enemy: EnemyNote:
	get:
		return enemy if is_instance_valid(enemy) and not enemy.is_queued_for_deletion() else null
## The last target, which the light stays with for a while.
var lit: EnemyNote
## From 0 for a target that has just come by itself, to 1.
var closed: float = 1.0
var had_target: bool = false
## Where on the screen the mouse was when the target was chosen or last shot at.
var aimed_from: Vector2


func _process(delta: float) -> void:
	var has_lost_one: bool = had_target and not enemy
	var picked: EnemyNote = pick()
	if picked != enemy:
		closed = 0.0 if has_lost_one or _is_resting() else 1.0
		enemy = picked
		aimed_from = Pointer.get_screen_position()
	had_target = enemy != null
	closed = move_toward(closed, 1.0, delta / CLOSE_SECONDS)
	if enemy:
		lit = enemy
	if is_instance_valid(lit):
		global_position = lit.global_position
	light_node.energy = move_toward(light_node.energy, float(had_target), delta / (LIGHT_SECONDS if had_target else AFTERGLOW_SECONDS))
	light_node.visible = light_node.energy > 0.0
	queue_redraw()


func pick() -> EnemyNote:
	if player.stats.health == 0:
		return null
	# What is half done is only given up for another enemy by moving the mouse there, not because it was
	# thrown back or something else came by.
	if player.chord_open or enemy and enemy.is_half_done and _is_resting() and _is_seen(enemy):
		return enemy
	var cursor: Vector2 = Pointer.get_world_position()
	var nearest: EnemyNote = null
	var least: float = REACH
	for other: EnemyNote in get_tree().get_nodes_in_group("enemies"):
		if other.notes.is_empty() or other.is_queued_for_deletion() or not _is_seen(other):
			continue
		var distance: float = cursor.distance_to(other.global_position)
		if other == enemy or other.is_half_done:
			distance -= LEAD
		if distance < least:
			least = distance
			nearest = other
	return nearest


func _is_resting() -> bool:
	return Pointer.get_screen_position().distance_to(aimed_from) < REST


func _is_seen(other: EnemyNote) -> bool:
	return get_viewport_rect().has_point(other.get_global_transform_with_canvas().origin)


func _draw() -> void:
	if not enemy:
		return
	var radius: float = (enemy.collision_shape_node.shape as CircleShape2D).radius + 24.0 + 30.0 * (1.0 - closed)
	for i in 4:
		var middle: float = TAU / 4.0 * i + TAU / 8.0
		draw_arc(Vector2.ZERO, radius, middle - 0.42, middle + 0.42, 16, Color.WHITE, 5.0, true)
