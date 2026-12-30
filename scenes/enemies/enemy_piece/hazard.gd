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
## A line without a life can't hurt, but somebody comes along it, for about so long.
const CHARGE_SECONDS: float = 0.5
## So much of a curved way is shown before an orb takes it.
const CURVE_SECONDS: float = 1.5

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
## Whose fault it is.
var thrower: EnemyNote
var velocity: Vector2 = Vector2.ZERO
## Radius of an orb, how far a ring goes, or how long a beam is.
var size: float = 20.0
## How fast an orb is pulled back to the middle, and how fast its way turns around it.
var pull: float = 0.0
var swirl: float = 0.0
## A small copy of the Bumblebee, with wings.
var is_bee: bool = false
## How fast a ring grows, and how far from the middle a ring or an orb starts.
var speed: float = 0.0
var start: float = 100.0
## Middle and width of the opening in a ring, as angles.
var gap: float = 0.0
var gap_width: float = 0.0
var beam_width: float = 40.0
var spin: float = 0.0
## A beam that goes out like the tide, slower and slower, and then comes back.
var is_tide: bool = false
var age: float = 0.0


func _ready() -> void:
	add_to_group("hazards")
	z_index = -1
	material = CanvasItemMaterial.new()
	(material as CanvasItemMaterial).light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED


func _physics_process(delta: float) -> void:
	age += delta
	if is_held():
		global_position = holder.global_position + velocity.normalized() * start
	elif age >= warning:
		global_position += _get_path(age - warning) - _get_path(maxf(age - warning - delta, 0.0))
	if age >= warning:
		rotation += _get_turn(age - warning) - _get_turn(maxf(age - warning - delta, 0.0))
	if age > warning + life:
		queue_free()
	elif touches(player.global_position):
		player.take_damage(damage, thrower)
	queue_redraw()


## Still where its holder is, and not on its own way.
func is_held() -> bool:
	return is_instance_valid(holder) and (age < warning or kind == shape.BEAM)


## Where an orb is after so many seconds, from the middle of what it flies away from.
func _get_path(seconds: float) -> Vector2:
	return velocity.normalized().rotated(swirl * seconds) * (start + (velocity.length() - pull * seconds / 2.0) * seconds)


## How far a beam has turned after so many seconds.
func _get_turn(seconds: float) -> float:
	return spin * life / PI * sin(PI * seconds / life) if is_tide else spin * seconds


## Whether it hurts there, now or in so many seconds.
func touches(place: Vector2, ahead: float = 0.0) -> bool:
	var active: float = age + ahead - warning
	# Without a life it is only a warning, but one that can be seen coming.
	if active < 0.0 or active > (life if life > 0.0 else CHARGE_SECONDS) or life == 0.0 and ahead == 0.0:
		return false
	var before: float = maxf(age - warning, 0.0)
	var from_middle: Vector2 = place - global_position - _get_path(active) + _get_path(before)
	match kind:
		shape.RING:
			var ring: float = start + speed * active
			var distance: float = from_middle.length()
			return distance <= ring and distance > ring - RING_WIDTH and not _is_in_gap(from_middle.angle())
		shape.ORB:
			return from_middle.length() < size + SHIP_RADIUS
	var along: Vector2 = from_middle.rotated(-rotation - _get_turn(active) + _get_turn(before))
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
			if not is_active:
				_draw_orb_warning(coming)
				return
			var shown: float = size
			# It fades before it goes.
			var alpha: float = clampf((warning + life - age) * 3.0, 0.0, 1.0)
			if is_bee:
				_draw_wings(alpha)
			draw_circle(Vector2.ZERO, shown * 1.5, Color(color, 0.18 * alpha), true, -1.0, true)
			draw_circle(Vector2.ZERO, shown, Color(color, 0.85 * alpha), true, -1.0, true)
			draw_circle(Vector2.ZERO, shown * 0.55, Color(1, 1, 1, 0.85 * alpha), true, -1.0, true)
		shape.BEAM:
			if is_active and life > 0.0:
				var alpha: float = clampf((warning + life - age) * 6.0, 0.0, 1.0)
				# Many pipes at once would be a flash.
				draw_line(Vector2.ZERO, Vector2(size, 0), Color(color, 0.35 * alpha), beam_width * 1.5)
				draw_line(Vector2.ZERO, Vector2(size, 0), Color(color.lerp(Color.WHITE, 0.5 if holder else 0.25), (0.9 if holder else 0.6) * alpha), beam_width * 0.7)
			elif not is_active:
				draw_line(Vector2.ZERO, Vector2(size, 0), Color(WARNING_COLOR, 0.08 + 0.14 * coming), beam_width)
				for side in [-0.5, 0.5]:
					draw_line(Vector2(0, beam_width * side), Vector2(size, beam_width * side), Color(WARNING_COLOR, 0.3 + 0.5 * coming), 3.0)
				if spin:
					_draw_spin(coming)


## Arrows beside a beam, on the side it is going to turn to.
func _draw_spin(coming: float) -> void:
	var way: Vector2 = Vector2(0, signf(spin))
	for i in 3:
		var tip: Vector2 = Vector2(260.0 + 220.0 * i, 0) + way * (beam_width / 2.0 + 26.0 + 14.0 * coming)
		draw_polyline([tip + Vector2(-26, -22.0 * way.y), tip, tip + Vector2(26, -22.0 * way.y)], Color(WARNING_COLOR, 0.35 + 0.5 * coming), 6.0, true)


func _draw_wings(alpha: float) -> void:
	var way: Vector2 = velocity.normalized()
	for side: float in [-1.0, 1.0]:
		var tip: Vector2 = way.rotated(side * (2.0 + 0.25 * sin(age * 40.0))) * size * 2.6
		draw_colored_polygon([Vector2.ZERO, tip * 0.6 + tip.orthogonal() * 0.3, tip, tip * 0.6 - tip.orthogonal() * 0.3], Color(1, 1, 1, 0.4 * alpha))


func _draw_ring(radius: float) -> void:
	var fading: float = 1.0 - radius / size
	var from: float = gap + gap_width / 2.0
	var to: float = gap - gap_width / 2.0 + TAU
	draw_arc(Vector2.ZERO, radius, from, to, 96, Color(color, 0.35 + 0.35 * fading), 34.0, true)
	draw_arc(Vector2.ZERO, radius, from, to, 96, Color(1.0, 0.95, 0.85, 0.6 + 0.4 * fading), 9.0, true)


## A bud on the edge of whoever throws it, and which way it will go.
func _draw_orb_warning(coming: float) -> void:
	var way: Vector2 = velocity.normalized()
	if pull or swirl:
		var curve: PackedVector2Array = []
		for i in 13:
			curve.append(_get_path(CURVE_SECONDS * coming * i / 12.0) - _get_path(0.0))
		if coming > 0.02:
			draw_polyline(curve, Color(WARNING_COLOR, 0.2 + 0.3 * coming), 4.0, true)
		draw_circle(Vector2.ZERO, minf(size, 24.0) * (0.3 + 0.7 * coming), Color(WARNING_COLOR.lerp(color, coming), 0.9), true, -1.0, true)
		return
	draw_line(way * 60.0, way * (60.0 + 110.0 * coming), Color(WARNING_COLOR, 0.25 + 0.45 * coming), 4.0, true)
	draw_circle(way * 60.0, minf(size, 24.0) * (0.3 + 0.5 * coming), Color(WARNING_COLOR.lerp(color, coming), 0.9), true, -1.0, true)


## The circle fills up until the ring comes. A ring with a gap goes everywhere, so only the gap is shown.
func _draw_ring_warning(coming: float) -> void:
	if gap_width:
		if not is_instance_valid(holder):
			# Nobody stands there, so it shows where the ring will come from.
			for i in 3:
				draw_arc(Vector2.ZERO, start - i * 24.0, age * 1.4 - 0.9 * i, age * 1.4 - 0.9 * i + 4.4, 32, Color(color, (0.8 - 0.2 * i) * minf(coming * 4.0, 1.0)), 6.0, true)
		var way: PackedVector2Array = [Vector2.ZERO]
		for i in 9:
			way.append(Vector2.from_angle(gap + gap_width * (i / 8.0 - 0.5)) * size)
		# The next one stands out from those that come after it.
		draw_colored_polygon(way, Color(SAFE_COLOR, 0.03 + 0.14 * coming * coming))
		way.append(Vector2.ZERO)
		draw_polyline(way, Color(SAFE_COLOR, 0.7 * coming * coming), 4.0, true)
		return
	draw_circle(Vector2.ZERO, size, Color(WARNING_COLOR, 0.07), true, -1.0, true)
	draw_circle(Vector2.ZERO, size * coming, Color(WARNING_COLOR, 0.08), true, -1.0, true)
	draw_circle(Vector2.ZERO, size, Color(WARNING_COLOR, 0.55 + 0.4 * coming), false, 6.0, true)
