extends Camera2D
## Stays on the player, or leans toward the mouse when that option is on. Also does the screen shake.

const LEAN: float = 0.5
const MAX_SHAKE: float = 34.0
const SHAKE_DECAY: float = 1.7

var shake_amount: float = 0.0


func _ready() -> void:
	# A little past the walls, so the edge of the arena is visible from inside it.
	limit_left = int(-Arena.HALF_SIZE.x) - 220
	limit_right = int(Arena.HALF_SIZE.x) + 220
	limit_top = int(-Arena.HALF_SIZE.y) - 220
	limit_bottom = int(Arena.HALF_SIZE.y) + 220


func _process(delta: float) -> void:
	var lean: Vector2 = Vector2.ZERO
	if Settings.get_value("mouse_camera"):
		# The mouse can also be outside the window.
		var screen: Vector2 = get_viewport_rect().size
		lean = (Pointer.get_screen_position().clamp(Vector2.ZERO, screen) - screen / 2.0) * LEAN
	position = position.lerp(lean, 1.0 - exp(-7.0 * delta))

	shake_amount = move_toward(shake_amount, 0.0, SHAKE_DECAY * delta)
	offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * MAX_SHAKE * shake_amount * shake_amount


func shake(amount: float) -> void:
	if Settings.get_value("screen_shake"):
		shake_amount = clampf(shake_amount + amount, 0.0, 1.0)
