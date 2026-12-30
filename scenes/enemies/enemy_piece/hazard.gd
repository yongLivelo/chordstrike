extends Node2D
## Something a boss throws that is not an enemy: a ring that grows, an orb that flies, or a beam.
## First it only shows where it will be, and after `warning` seconds it hurts for as long as it lives.

enum shape {
	RING,
	ORB,
	BEAM,
}
## How near the middle of the ship counts as touched.
const SHIP_RADIUS: float = 36.0
## More than ship and ring can move toward each other in one physics frame.
const RING_WIDTH: float = 60.0
const WARNING_COLOR: Color = Color(1.0, 0.28, 0.2)
const SAFE_COLOR: Color = Color(0.4, 1.0, 0.75)

@onready var player: Player = get_tree().get_first_node_in_group("players") as Player
var kind: shape
var color: Color
var damage: int = 1
var warning: float = 0.0
## Seconds before its warning can be seen.
var shown_from: float = 0.0
var life: float = 1.0
## Who it comes from. It stays there while it warns, and a beam also afterwards.
var holder: Node2D
var velocity: Vector2 = Vector2.ZERO
## Radius of an orb, how far a ring goes, or how long a beam is.
var size: float = 20.0
## How fast a ring grows, and where it starts.
var speed: float = 0.0
var start: float = 100.0
## Middle and width of the opening in a ring, as angles.
var gap: float = 0.0
var gap_width: float = 0.0
var beam_width: float = 40.0
var spin: float = 0.0
var age: float = 0.0


func _ready() -> void:
	add_to_group("hazards")
	z_index = -1
	material = CanvasItemMaterial.new()
	(material as CanvasItemMaterial).light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED


func _physics_process(delta: float) -> void:
	age += delta
	if is_instance_valid(holder) and (age < warning or kind == shape.BEAM):
		global_position = holder.global_position
	elif age >= warning:
		global_position += velocity * delta
	if age >= warning:
		rotation += spin * delta
	if age > warning + life:
		queue_free()
	elif touches(player.global_position):
		player.take_damage(damage)
	queue_redraw()


## Whether it hurts there, now or in so many seconds.
func touches(place: Vector2, ahead: float = 0.0) -> bool:
	var active: float = age + ahead - warning
	if active < 0.0 or active > life:
		return false
	var moving: float = minf(ahead, active)
	var from_middle: Vector2 = place - global_position - velocity * moving
	match kind:
		shape.RING:
			var ring: float = start + speed * active
			var distance: float = from_middle.length()
			return distance <= ring and distance > ring - RING_WIDTH and not _is_in_gap(from_middle.angle())
		shape.ORB:
			return from_middle.length() < size + SHIP_RADIUS
	var along: Vector2 = from_middle.rotated(-rotation - spin * moving)
	return along.x > 0.0 and along.x < size and absf(along.y) < beam_width / 2.0 + SHIP_RADIUS


func _is_in_gap(angle: float) -> bool:
	return absf(angle_difference(gap, angle)) < gap_width / 2.0


func _draw() -> void:
	if age < shown_from:
		return
	var is_active: bool = age >= warning
	var coming: float = clampf((age - shown_from) / (warning - shown_from), 0.0, 1.0) if warning > shown_from else 1.0
	match kind:
		shape.RING:
			if is_active:
				_draw_ring(start + speed * (age - warning))
			else:
				_draw_ring_warning(coming)
		shape.ORB:
			var shown: float = size * (1.0 if is_active else coming * 0.6)
			# It fades before it goes.
			var alpha: float = clampf((warning + life - age) * 3.0, 0.0, 1.0)
			draw_circle(Vector2.ZERO, shown * 1.5, Color(color, 0.18 * alpha), true, -1.0, true)
			draw_circle(Vector2.ZERO, shown, Color(color, 0.85 * alpha), true, -1.0, true)
			draw_circle(Vector2.ZERO, shown * 0.55, Color(1, 1, 1, 0.85 * alpha), true, -1.0, true)
		shape.BEAM:
			if is_active and life > 0.0:
				var alpha: float = clampf((warning + life - age) * 6.0, 0.0, 1.0)
				draw_line(Vector2.ZERO, Vector2(size, 0), Color(color, 0.35 * alpha), beam_width * 1.5)
				draw_line(Vector2.ZERO, Vector2(size, 0), Color(color.lerp(Color.WHITE, 0.5), 0.9 * alpha), beam_width * 0.7)
			elif not is_active:
				draw_line(Vector2.ZERO, Vector2(size, 0), Color(WARNING_COLOR, 0.08 + 0.14 * coming), beam_width)
				for side in [-0.5, 0.5]:
					draw_line(Vector2(0, beam_width * side), Vector2(size, beam_width * side), Color(WARNING_COLOR, 0.3 + 0.5 * coming), 3.0)


func _draw_ring(radius: float) -> void:
	var fading: float = 1.0 - radius / size
	var from: float = gap + gap_width / 2.0
	var to: float = gap - gap_width / 2.0 + TAU
	draw_arc(Vector2.ZERO, radius, from, to, 96, Color(color, 0.35 + 0.35 * fading), 34.0, true)
	draw_arc(Vector2.ZERO, radius, from, to, 96, Color(1.0, 0.95, 0.85, 0.6 + 0.4 * fading), 9.0, true)


## The circle fills up until the ring comes. A ring with a gap goes everywhere, so only the gap is shown.
func _draw_ring_warning(coming: float) -> void:
	if gap_width:
		var way: PackedVector2Array = [Vector2.ZERO]
		for i in 9:
			way.append(Vector2.from_angle(gap + gap_width * (i / 8.0 - 0.5)) * size)
		draw_colored_polygon(way, Color(SAFE_COLOR, 0.12 * coming))
		return
	draw_circle(Vector2.ZERO, size, Color(WARNING_COLOR, 0.07), true, -1.0, true)
	draw_circle(Vector2.ZERO, size * coming, Color(WARNING_COLOR, 0.08), true, -1.0, true)
	draw_circle(Vector2.ZERO, size, Color(WARNING_COLOR, 0.55 + 0.4 * coming), false, 6.0, true)
