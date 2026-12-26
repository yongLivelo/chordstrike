extends CanvasLayer
## Where the player aims. Normally that is the desktop's own cursor. With raw input the mouse is captured
## instead, and its bare movement times the sensitivity moves a crosshair drawn by the game.

const CROSSHAIR: Texture2D = preload("res://assets/crosshair.svg")

var crosshair: Sprite2D = Sprite2D.new()


func _ready() -> void:
	layer = 3
	hide()
	crosshair.texture = CROSSHAIR
	add_child(crosshair)


func _input(event: InputEvent) -> void:
	if visible and event is InputEventMouseMotion:
		var target: Vector2 = crosshair.position + event.relative * clampf(Settings.get_value("sensitivity"), 0.1, 4.0)
		crosshair.position = target.clamp(Vector2.ZERO, get_viewport().get_visible_rect().size)


## Called when play starts or goes on, and with false when a menu needs the normal cursor.
func set_aiming(aiming: bool) -> void:
	var was_raw: bool = visible
	visible = aiming and Settings.get_value("raw_input")
	if visible:
		if not was_raw:
			crosshair.position = get_viewport().get_mouse_position()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	# With a free camera the mouse has to stop at the edges, also in a window or next to a second screen.
	var is_free: bool = Settings.get_value("camera") == Settings.camera_mode.FREE
	Input.mouse_mode = Input.MOUSE_MODE_CONFINED if aiming and is_free else Input.MOUSE_MODE_VISIBLE
	if was_raw:
		get_viewport().warp_mouse(crosshair.position)
	Input.set_custom_mouse_cursor(CROSSHAIR if aiming else null, Input.CURSOR_ARROW, CROSSHAIR.get_size() / 2.0 if aiming else Vector2.ZERO)


func get_screen_position() -> Vector2:
	return crosshair.position if visible else get_viewport().get_mouse_position()


func get_world_position() -> Vector2:
	return get_viewport().get_canvas_transform().affine_inverse() * get_screen_position()
