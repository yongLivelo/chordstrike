extends Camera2D
## Stays on the player, or leans toward the mouse when that option is on, and always a little toward
## the target. A free camera stays where the edges of the screen or the middle mouse button
## have moved it. Also does the screen shake.

const Target = preload("res://scenes/player/target.gd")
const LEAN: float = 0.5
## Toward the target the picture only glides. Anything quicker would pull the enemy away from under the cursor.
const TARGET_LEAN: float = 0.15
const TARGET_LEAN_SPEED: float = 2.0
const MAX_SHAKE: float = 34.0
const SHAKE_DECAY: float = 1.7
## How far the edges move a free camera in a second.
const EDGE_SPEED: float = 1800.0

@onready var target_node: Target = $"../Target"
@onready var is_free: bool = Settings.get_value("camera") == Settings.camera_mode.FREE
## What a free camera looks at.
@onready var place: Vector2 = get_parent().global_position
var mouse_lean: Vector2 = Vector2.ZERO
var target_lean: Vector2 = Vector2.ZERO
var shake_amount: float = 0.0
## Where on the screen the mouse was in the last frame.
var last_mouse: Vector2


func _ready() -> void:
	# A little past the walls, so the edge of the arena is visible from inside it.
	limit_left = int(-Arena.HALF_SIZE.x) - 220
	limit_right = int(Arena.HALF_SIZE.x) + 220
	limit_top = int(-Arena.HALF_SIZE.y) - 220
	limit_bottom = int(Arena.HALF_SIZE.y) + 220


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("free_camera"):
		Settings.set_value("camera", Settings.camera_mode.LOCKED if is_free else Settings.camera_mode.FREE)


func _process(delta: float) -> void:
	if is_free != (Settings.get_value("camera") == Settings.camera_mode.FREE):
		_switch()
	if is_free:
		_move_by_mouse(delta)
	else:
		_follow_ship(delta)
	last_mouse = Pointer.get_screen_position()

	shake_amount = move_toward(shake_amount, 0.0, SHAKE_DECAY * delta)
	offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * MAX_SHAKE * shake_amount * shake_amount


func _switch() -> void:
	is_free = not is_free
	place = get_screen_center_position()
	Pointer.set_aiming(true)
	var hint: String = "Push the mouse against an edge of the screen, or drag with %s. %s brings it back to the ship" % ["grab_camera", "center_camera"].map(func(action: String) -> String: return NoteKeys.get_key_name(action).capitalize())
	get_tree().call_group("hud", "show_banner", "FREE CAMERA" if is_free else "LOCKED CAMERA", hint if is_free else "")


func _move_by_mouse(delta: float) -> void:
	var mouse: Vector2 = Pointer.get_screen_position()
	var edge: float = Settings.get_value("camera_edge")
	var far: Vector2 = get_viewport_rect().size - Vector2.ONE * edge
	var push: Vector2 = Vector2(float(mouse.x >= far.x) - float(mouse.x < edge), float(mouse.y >= far.y) - float(mouse.y < edge))
	if Input.is_action_pressed("grab_camera"):
		# Like a hand on the floor: what is under the mouse stays there.
		place += last_mouse - mouse
	else:
		# Choosing a chord slows down the game, but not the camera.
		place += push.limit_length() * EDGE_SPEED * Settings.get_value("camera_speed") * delta / Engine.time_scale
	if Input.is_action_pressed("center_camera"):
		place = target_node.player.global_position
	place = _keep_inside(place)
	position = place - target_node.player.global_position


## The nearest place to look at without showing more than the limits allow.
func _keep_inside(at: Vector2) -> Vector2:
	var half: Vector2 = get_viewport_rect().size / 2.0
	return at.clamp(Vector2(limit_left, limit_top) + half, Vector2(limit_right, limit_bottom) - half)


## The middle of what the camera shows. A free one may look away from the ship, then it is what a locked one would show.
func get_ship_view() -> Vector2:
	return _keep_inside(target_node.player.global_position) if is_free else get_screen_center_position()


func _follow_ship(delta: float) -> void:
	var lean: Vector2 = Vector2.ZERO
	if Settings.get_value("camera") == Settings.camera_mode.MOUSE:
		# The mouse can also be outside the window.
		var screen: Vector2 = get_viewport_rect().size
		lean = (Pointer.get_screen_position().clamp(Vector2.ZERO, screen) - screen / 2.0) * LEAN
	mouse_lean = mouse_lean.lerp(lean, 1.0 - exp(-7.0 * delta))
	# As long as the target is lit, also while the mouse is away for a moment.
	var way: Vector2 = (target_node.global_position - target_node.player.global_position) * target_node.light_node.energy
	target_lean = target_lean.lerp(way * TARGET_LEAN, 1.0 - exp(-TARGET_LEAN_SPEED * delta))
	position = mouse_lean + target_lean


## The ship has jumped that far. The picture glides after it instead of jumping too.
func glide(jump: Vector2) -> void:
	if not is_free:
		mouse_lean -= jump


func shake(amount: float) -> void:
	if Settings.get_value("screen_shake"):
		shake_amount = clampf(shake_amount + amount, 0.0, 1.0)
