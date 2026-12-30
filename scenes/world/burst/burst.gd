extends GPUParticles2D
## Sparks and a flash of light. Frees itself when the last spark is gone.

## All of them together are not brighter than this, or a chord that takes ten enemies would whiten the screen.
const MOST_LIGHT: float = 1.6

@onready var light_node: PointLight2D = $PointLight2D
var color: Color = Color.WHITE
var strength: float = 1.0


func _ready() -> void:
	var is_low: bool = Settings.get_value("graphics") == Settings.graphics_level.LOW
	modulate = color
	amount = maxi(4, int((14 if is_low else 34) * strength))
	light_node.visible = not is_low
	speed_scale = 1.0 / maxf(strength, 0.8)
	scale = Vector2.ONE * lerpf(0.75, 1.0, strength)
	light_node.color = color
	var room: float = MOST_LIGHT
	for other in get_tree().get_nodes_in_group("bursts"):
		room -= other.light_node.energy
	light_node.energy = clampf(room, 0.0, 1.2 * minf(strength, 1.0))
	add_to_group("bursts")
	create_tween().tween_property(light_node, "energy", 0.0, 0.45 * maxf(strength, 0.6))
	emitting = true
