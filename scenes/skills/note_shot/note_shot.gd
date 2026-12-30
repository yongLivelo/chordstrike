extends Area2D
## A note on its way. At a marked enemy it can't miss, and it looks like that: it swings out to one side and
## curves into the enemy, and a ring closes around that until the note is there. Only the picture takes the
## curve, the shot itself takes the straight way, so the curve costs no time.

## How far it swings out, as a part of the way, and at most.
const SWING: float = 0.28
const MAX_SWING: float = 150.0
const RIBBON_POINTS: int = 14
const RIBBON_SECONDS: float = 0.25
const OWN_RADIUS: float = 20.0

## Each shot swings out to the other side than the last one.
static var side: float = 1.0

@export var speed: int = 2000
@onready var light_node: PointLight2D = $PointLight2D
@onready var player: Player = get_tree().get_first_node_in_group("players") as Player
var direction: Vector2
var note: Note
## With a target a shot flies there and past everything else. Without one it hits what it meets first.
var target: EnemyNote
## Played before the marker had closed around the target: only a right note counts.
var is_early: bool = false
## Played in time with the music.
var is_on_beat: bool = false
@onready var is_aimed: bool = target != null
@onready var ribbon_node: Line2D = $Ribbon
var swing: float = 0.0
var flown: float = 0.0
## From 0 at the ship to 1 at the edge of the target.
var progress: float = 0.0
## Where the note is drawn, seen from the shot.
var head: Vector2 = Vector2.ZERO


func _ready() -> void:
	light_node.visible = Settings.get_value("graphics") > Settings.graphics_level.LOW
	light_node.color = note.get_color()
	rotation = direction.angle()
	ribbon_node.modulate = note.get_color()
	if is_aimed:
		side = -side
		swing = side * minf(global_position.distance_to(target.global_position) * SWING, MAX_SWING)


func _physics_process(delta: float) -> void:
	if is_aimed:
		_follow_target()
	if is_queued_for_deletion():
		return
	position += direction * speed * delta
	if is_aimed:
		flown += speed * delta
		progress = flown / (flown + maxf(global_position.distance_to(target.global_position) - _get_reach(), 0.0))
		head = Vector2(0, swing * sin(PI * progress))
		light_node.position = head
		ribbon_node.add_point(to_global(head))
		if ribbon_node.get_point_count() > RIBBON_POINTS:
			ribbon_node.remove_point(0)
		queue_redraw()


## How near the target it touches it.
func _get_reach() -> float:
	return (target.collision_shape_node.shape as CircleShape2D).radius + OWN_RADIUS


func _follow_target() -> void:
	if not is_instance_valid(target) or target.is_queued_for_deletion():
		# Played early for the next target, or once too often for the last one.
		target = player.target_node.pick()
		if not target or not target.wants(note):
			_fade()
			return
	if not overlaps_body(target):
		direction = global_position.direction_to(target.global_position)
		rotation = direction.angle()
	elif is_early and not target.wants(note):
		_fade()
	else:
		_hit(target)


## Goes out without having touched anything.
func _fade() -> void:
	is_aimed = false
	monitoring = false
	_leave_ribbon()
	var tween: Tween = create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.15)
	tween.tween_callback(queue_free)


func _on_body_entered(body: Node2D) -> void:
	if not is_aimed:
		# After the physics step: a half note that breaks can't bring in its quarters during it.
		_hit_first.call_deferred(body)


## Two enemies can be touched in the same frame, but a shot only counts once.
func _hit_first(body: Node2D) -> void:
	if not is_queued_for_deletion() and not body.is_queued_for_deletion():
		_hit(body)


func _hit(body: Node2D) -> void:
	if body.has_method("note_shot_hit"):
		body.note_shot_hit(self)
	get_tree().call_group("arena", "burst", global_position, note.get_color(), 0.35)
	_leave_ribbon()
	queue_free()


## The curve can still be seen for a moment after the note is gone.
func _leave_ribbon() -> void:
	ribbon_node.reparent(get_parent())
	var tween: Tween = ribbon_node.create_tween()
	tween.tween_property(ribbon_node, "modulate:a", 0.0, RIBBON_SECONDS)
	tween.tween_callback(ribbon_node.queue_free)


func _on_timer_timeout() -> void:
	queue_free()


func _draw() -> void:
	var color: Color = note.get_color()
	var clear: Color = Color(color, 0.0)
	if not swing: # not aimed at an enemy: a bullet that flies straight on
		draw_polygon([Vector2(10, -9), Vector2(10, 9), Vector2(-150, 0)], [color, color, clear])
		draw_circle(Vector2(6, 0), 11.0, color, true, -1.0, true)
		draw_circle(Vector2(8, 0), 6.0, color.lerp(Color.WHITE, 0.8), true, -1.0, true)
		return
	draw_circle(head, 26.0, Color(color, 0.25), true, -1.0, true)
	if is_on_beat:
		draw_circle(head, 25.0, Color.GOLD, false, 4.0, true)
	draw_circle(head, 15.0, color, true, -1.0, true)
	draw_circle(head, 8.0, color.lerp(Color.WHITE, 0.8), true, -1.0, true)
	if is_aimed and is_instance_valid(target):
		draw_circle(to_local(target.global_position), _get_reach() + 110.0 * (1.0 - progress), Color(color, progress), false, 5.0, true)
