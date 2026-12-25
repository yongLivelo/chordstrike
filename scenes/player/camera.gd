extends Camera2D
## Stays on the player, or leans toward the mouse when that option is on, and always a little toward
## the target. Also does the screen shake.

const Target = preload("res://scenes/player/target.gd")
const LEAN: float = 0.5
## Toward the target the picture only glides. Anything quicker would pull the enemy away from under the cursor.
const TARGET_LEAN: float = 0.15
const TARGET_LEAN_SPEED: float = 2.0
const MAX_SHAKE: float = 34.0
const SHAKE_DECAY: float = 1.7

@onready var target_node: Target = $"../Target"
var mouse_lean: Vector2 = Vector2.ZERO
var target_lean: Vector2 = Vector2.ZERO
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
	mouse_lean = mouse_lean.lerp(lean, 1.0 - exp(-7.0 * delta))
	# As long as the target is lit, also while the mouse is away for a moment.
	var way: Vector2 = (target_node.global_position - target_node.player.global_position) * target_node.light_node.energy
	target_lean = target_lean.lerp(way * TARGET_LEAN, 1.0 - exp(-TARGET_LEAN_SPEED * delta))
	position = mouse_lean + target_lean

	shake_amount = move_toward(shake_amount, 0.0, SHAKE_DECAY * delta)
	offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * MAX_SHAKE * shake_amount * shake_amount


func shake(amount: float) -> void:
	if Settings.get_value("screen_shake"):
		shake_amount = clampf(shake_amount + amount, 0.0, 1.0)
