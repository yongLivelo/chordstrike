extends Node2D
class_name Arena
## The floor, the darkness over it, and the effects that play on it.

const BURST_SCENE: PackedScene = preload("res://scenes/world/burst/Burst.tscn")
const HALF_SIZE: Vector2 = Vector2(1600, 1000)
## The floor is cut into tiles because the engine draws at most 16 lights on a single item.
const TILE_SIZE: float = 640.0
const MARGIN: float = 640.0
## Same as in floor.gdshader.
const MAX_RIPPLES: int = 16
const RIPPLE_SECONDS: float = 1.4
## Every stage turns these colors of the floor that much further around the color wheel.
const STAGE_COLORS: Array[String] = ["ground_color", "line_color", "wall_color"]
const HUE_PER_STAGE: float = 0.14

@export var floor_material: ShaderMaterial
@export var popup_settings: LabelSettings
@export var unshaded_material: CanvasItemMaterial

## Per ripple: centre, seconds since it started, strength. The oldest is replaced first.
var ripples: PackedVector4Array = []
var ripple_colors: PackedColorArray = []
var next_ripple: int = 0
## As they are in the first stage.
var first_colors: Dictionary = {}
@onready var darkness_node: CanvasModulate = $Darkness
@onready var first_light: Color = darkness_node.color


func _ready() -> void:
	ripples.resize(MAX_RIPPLES)
	ripple_colors.resize(MAX_RIPPLES)
	# The next run gets the same material again, and has to find it in its first colors.
	floor_material = floor_material.duplicate()
	for color_name in STAGE_COLORS:
		first_colors[color_name] = floor_material.get_shader_parameter(color_name)
	floor_material.set_shader_parameter("half_size", HALF_SIZE)
	var corner: Vector2 = -HALF_SIZE - Vector2.ONE * MARGIN
	var tiles: Vector2i = Vector2i((-corner * 2.0 / TILE_SIZE).ceil())
	for x in tiles.x:
		for y in tiles.y:
			var tile: ColorRect = ColorRect.new()
			tile.position = corner + Vector2(x, y) * TILE_SIZE
			tile.size = Vector2.ONE * TILE_SIZE
			tile.material = floor_material
			tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tile.z_index = -100
			add_child(tile)
	apply_graphics()


static func get_stage_color(color: Color, stage: int) -> Color:
	return Color.from_hsv(fposmod(color.h + stage * HUE_PER_STAGE, 1.0), color.s, color.v)


## Stages count from 0.
func set_stage(stage: int) -> void:
	for color_name in STAGE_COLORS:
		floor_material.set_shader_parameter(color_name, get_stage_color(first_colors[color_name], stage))


## How much is left of the light outside of what the ship gives.
func set_light(share: float) -> void:
	create_tween().tween_property(darkness_node, "color", Color(first_light * share, 1.0), 1.0)


func apply_graphics() -> void:
	var is_low: bool = Settings.get_value("graphics") == Settings.graphics_level.LOW
	floor_material.set_shader_parameter("ripple_count", 0 if is_low else MAX_RIPPLES)


func _process(delta: float) -> void:
	for i in MAX_RIPPLES:
		ripples[i].z += delta
		if ripples[i].z > RIPPLE_SECONDS:
			ripples[i].w = 0.0
	floor_material.set_shader_parameter("ripples", ripples)
	floor_material.set_shader_parameter("ripple_colors", ripple_colors)
	floor_material.set_shader_parameter("beat", Audio.get_beat_pulse())


## Sends a ring through the lines on the floor.
func ripple(at: Vector2, color: Color, strength: float) -> void:
	ripples[next_ripple] = Vector4(at.x, at.y, 0.0, strength)
	ripple_colors[next_ripple] = color
	next_ripple = (next_ripple + 1) % MAX_RIPPLES


func burst(at: Vector2, color: Color, strength: float) -> void:
	var burst_instance: GPUParticles2D = BURST_SCENE.instantiate()
	burst_instance.position = at
	burst_instance.color = color
	burst_instance.strength = strength
	add_child(burst_instance)
	ripple(at, color, minf(strength * 0.7, 1.0))
	if strength >= 1.0:
		_shock(at, color, 50.0 + 65.0 * strength)


## A ring that is thrown off by something that breaks. Also on low graphics, which have no ripples.
func _shock(at: Vector2, color: Color, radius: float) -> void:
	const CORNERS: int = 40
	var ring: Line2D = Line2D.new()
	ring.closed = true
	ring.position = at
	ring.width = 9.0
	ring.default_color = color.lerp(Color.WHITE, 0.35)
	ring.material = unshaded_material
	add_child(ring)
	var tween: Tween = ring.create_tween()
	tween.tween_method(func(reach: float) -> void:
		var points: PackedVector2Array = []
		for i in CORNERS:
			points.append(Vector2.from_angle(TAU / CORNERS * i) * reach)
		ring.points = points, 30.0, radius, 0.32).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(ring, "width", 0.0, 0.32)
	tween.tween_callback(ring.queue_free)


## A light from one place to another that is gone at once.
func streak(from: Vector2, to: Vector2, color: Color, width: float = 70.0) -> void:
	var line: Line2D = Line2D.new()
	line.points = [from, to]
	line.width = width
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	line.gradient = Gradient.new()
	line.gradient.colors = [Color(color, 0.0), Color(color.lerp(Color.WHITE, 0.4), 0.9)]
	line.material = unshaded_material
	add_child(line)
	var tween: Tween = line.create_tween()
	tween.tween_property(line, "width", 0.0, 0.3).set_ease(Tween.EASE_IN)
	tween.tween_callback(line.queue_free)


## Text that floats up and fades, like the points for a kill.
func popup(at: Vector2, text: String, color: Color) -> void:
	var label: Label = Label.new()
	label.text = text
	label.label_settings = popup_settings
	label.material = unshaded_material
	label.modulate = color.lerp(Color.WHITE, 0.4)
	label.z_index = 10
	add_child(label)
	label.position = at - label.get_minimum_size() / 2.0 + Vector2(0, -50)
	var tween: Tween = label.create_tween()
	tween.tween_property(label, "position:y", label.position.y - 80.0, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.4).set_delay(0.5)
	tween.tween_callback(label.queue_free)
