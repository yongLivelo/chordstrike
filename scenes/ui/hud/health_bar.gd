extends Control
## One slanted block per point of health.

const GAP: float = 6.0
const SLANT: float = 12.0

var health: int = 0
var base_health: int = 1
## 1 right after losing health, fading to 0.
var flash: float = 0.0
## Which health the last hit took: only these blocks light up red, or an empty bar would look like a full one.
var lost_from: int = 0


func show_health(cur_health: int, max_health: int) -> void:
	if cur_health < health:
		flash = 1.0
		lost_from = health
	health = cur_health
	base_health = max_health
	queue_redraw()


func _process(delta: float) -> void:
	if flash > 0.0:
		flash = move_toward(flash, 0.0, 2.0 * delta)
		queue_redraw()


func _draw() -> void:
	var width: float = (size.x - SLANT - GAP * (base_health - 1)) / base_health
	var color: Color = Color(0.95, 0.2, 0.3) if health <= base_health * 0.3 else Color(0.2, 0.68, 0.52)
	for i in base_health:
		var left: float = i * (width + GAP)
		var block: PackedVector2Array = [
			Vector2(left + SLANT, 0), Vector2(left + SLANT + width, 0), Vector2(left + width, size.y), Vector2(left, size.y),
		]
		var fill: Color = color.lerp(Color.WHITE, flash) if i < health else Color(0.5, 0.5, 0.8, 0.16).lerp(Color(1, 0.2, 0.2, 0.8), flash if i < lost_from else 0.0)
		draw_colored_polygon(block, fill)
		draw_polyline(block + PackedVector2Array([block[0]]), fill, 1.5, true)
