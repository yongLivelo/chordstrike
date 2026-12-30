extends Control
## The way from one stage to the next. The arena is sucked into the ship, the ship rushes through a tunnel of
## sheet music, everything slows down when the title hits, and then it blasts through it into the next stage.
## The mouse steers and the notes light up the walls, so it is still the player who flies.

const Ship = preload("res://scenes/player/ship.gd")
const Bosses = preload("res://scenes/story/bosses.gd")
const FONT: Font = preload("res://assets/fonts/orbitron_bold.tres")
const CLOSE_SECONDS: float = 0.35
const RUSH_SECONDS: float = 0.2
const BRAKE_SECONDS: float = 0.15
const HOLD_SECONDS: float = 0.95
const BLAST_SECONDS: float = 0.4
const OPEN_SECONDS: float = 0.45
const FLIGHT_SECONDS: float = CLOSE_SECONDS + RUSH_SECONDS + BRAKE_SECONDS + HOLD_SECONDS + BLAST_SECONDS + OPEN_SECONDS
## Bars per second: on the way in, while the title is there, and on the way out.
const RUSH_SPEED: float = 9.0
const HOLD_SPEED: float = 0.9
const BLAST_SPEED: float = 16.0
const FONT_SIZE: int = 170
const SUBTITLE_SIZE: int = 44
## The title comes from far away in this time.
const HIT_SECONDS: float = 0.22
## How far down the title is. In the arena it has to leave room for the ship.
const TUNNEL_HEIGHT: float = 0.4
const ARENA_HEIGHT: float = 0.24
const STEER_SPEED: float = 9.0
const PULSE_SPEED: float = 2.6
const RAYS: int = 12

@onready var tunnel_node: ColorRect = $Tunnel
@onready var tunnel: ShaderMaterial = tunnel_node.material
@onready var ship_node: Ship = $Ship
@onready var player: Player = get_tree().get_first_node_in_group("players") as Player

var tween: Tween
var hole: float = 1.0
var speed: float = 0.0
var travel: float = 0.0
## 0: the ship is where it is in the arena. 1: it flies in the tunnel.
var flying: float = 0.0
## Where the mouse has steered it, from the middle of the screen.
var steered: Vector2 = Vector2.ZERO
var pulse_radius: float = 9.0
var title: String = ""
var subtitle: String = ""
var title_hold: float = HOLD_SECONDS
## A rank has its own color, all other titles have all of them.
var rank_color: Color = Color.TRANSPARENT
## Seconds since the title came.
var age: float = 0.0


func _ready() -> void:
	player.note_played.connect(func(note: Note) -> void: _pulse(note.get_color()))
	_update()


## All of it, for a stage that begins in the same level.
func fly(stage: int, new_title: String, new_subtitle: String) -> void:
	close()
	tween.tween_callback(arrive.bind(stage, new_title, new_subtitle))


## Into the tunnel, until nothing else is left to see.
func close() -> void:
	Audio.play("sfx/chord_open", 0.7)
	_restart_tween()
	flying = 0.0
	steered = Vector2.ZERO
	tween.tween_property(self, "hole", 0.0, CLOSE_SECONDS).from(1.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(self, "speed", RUSH_SPEED, CLOSE_SECONDS).from(2.0)
	await tween.finished


## The rest of the way, from inside the tunnel. Stages count from 0.
func arrive(stage: int, new_title: String, new_subtitle: String) -> void:
	get_tree().call_group("arena", "set_stage", stage)
	_restart_tween()
	hole = 0.0
	speed = RUSH_SPEED
	tween.tween_property(self, "flying", 1.0, RUSH_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void:
		var color: Color = Arena.get_stage_color(tunnel_node.color, stage)
		tunnel.set_shader_parameter("tint", color)
		_pulse(color.lerp(Color.WHITE, 0.5))
		Audio.play("sfx/chord_strike", 1.2)
		slam(new_title, new_subtitle))
	tween.tween_property(self, "speed", HOLD_SPEED, BRAKE_SECONDS)
	tween.tween_interval(HOLD_SECONDS)
	tween.tween_callback(Audio.play.bind("sfx/chord_open", 1.4))
	tween.tween_property(self, "speed", BLAST_SPEED, BLAST_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(_burst_out)
	tween.tween_property(self, "hole", 1.0, OPEN_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(self, "flying", 0.0, OPEN_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_update()


## Only the title.
func slam(new_title: String, new_subtitle: String = "", hold: float = HOLD_SECONDS) -> void:
	title = new_title
	subtitle = new_subtitle
	title_hold = hold
	rank_color = Bosses.RANK_COLORS.get(title.trim_suffix(" RANK"), Color.TRANSPARENT)
	age = 0.0


func _restart_tween() -> void:
	if tween:
		tween.kill()
	tween = create_tween()


func _pulse(color: Color) -> void:
	tunnel.set_shader_parameter("pulse_color", color)
	pulse_radius = 0.0


## The ship comes out with a bang: a ray for each note.
func _burst_out() -> void:
	Audio.play("sfx/kill_crescendo")
	player.camera_node.shake(0.7)
	get_tree().call_group("arena", "burst", player.global_position, Color.WHITE, 2.0)
	for i in RAYS:
		var way: Vector2 = Vector2.from_angle(TAU / RAYS * i)
		get_tree().call_group("arena", "streak", player.global_position + way * 120.0, player.global_position + way * 1100.0, Note.new(i).get_color())


func _process(delta: float) -> void:
	travel += delta * speed
	pulse_radius += delta * PULSE_SPEED * (0.3 + pulse_radius)
	var aim: Vector2 = (Pointer.get_screen_position() / size).clamp(Vector2.ZERO, Vector2.ONE) - Vector2.ONE / 2.0
	steered = steered.lerp(aim * size * Vector2(0.7, 0.25), 1.0 - exp(-STEER_SPEED * delta))
	if title:
		age += delta
		if age > BRAKE_SECONDS + title_hold + BLAST_SECONDS:
			title = ""
	_update()


func _update() -> void:
	if tunnel_node.visible != (hole < 1.0):
		tunnel_node.visible = hole < 1.0
		ship_node.visible = tunnel_node.visible
		# Or there would be two of them.
		player.ship_node.visible = not ship_node.visible
	queue_redraw()
	if not tunnel_node.visible:
		return
	# A free camera may have left the ship outside of the screen.
	var home: Vector2 = player.get_global_transform_with_canvas().origin.clamp(Vector2.ZERO, size)
	var place: Vector2 = Vector2(size.x / 2.0, size.y * 0.8) + steered
	ship_node.position = home.lerp(place, flying)
	# Its nose points down the tunnel, and it leans into the curves.
	var ahead: float = ship_node.position.angle_to_point(size / 2.0 + _get_bend() * size.y)
	ship_node.rotation = lerp_angle(player.ship_node.rotation, ahead, clampf(flying, 0.0, 1.0))
	ship_node.scale = Vector2.ONE * (1.0 + 0.5 * flying)
	ship_node.color = player.ship_node.color
	ship_node.charge = player.ship_node.charge
	ship_node.recoil = player.ship_node.recoil

	var reach: float = 0.0
	for corner in [Vector2.ZERO, Vector2(size.x, 0), Vector2(0, size.y), size]:
		reach = maxf(reach, home.distance_to(corner) / size.y)
	tunnel.set_shader_parameter("resolution", size)
	tunnel.set_shader_parameter("center", home)
	tunnel.set_shader_parameter("hole", hole)
	tunnel.set_shader_parameter("edge", hole * (reach + 0.1))
	tunnel.set_shader_parameter("bend", _get_bend())
	tunnel.set_shader_parameter("travel", travel)
	tunnel.set_shader_parameter("speed", speed)
	tunnel.set_shader_parameter("pulse_radius", pulse_radius)


## The tunnel winds by itself, and turns to where the ship steers.
func _get_bend() -> Vector2:
	return Vector2(sin(travel * 0.45), cos(travel * 0.3) * 0.6) * 0.12 + steered / size * 0.4


func _draw() -> void:
	if ship_node.visible and flying > 0.0:
		_draw_exhaust()
	if title:
		_draw_title()


func _draw_exhaust() -> void:
	var back: Vector2 = -Vector2.from_angle(ship_node.rotation)
	for i in [-1, 0, 1]:
		var start: Vector2 = ship_node.position + back * 70.0 + back.orthogonal() * i * 34.0
		var length: float = speed * randf_range(16.0, 26.0) * flying * (1.0 if i else 1.5)
		draw_line(start, start + back * length, Color(ship_node.color, 0.35 * flying), 26.0)
		draw_line(start, start + back * length * 0.7, Color(1, 1, 1, 0.8 * flying), 9.0)


## It rushes in from the far end of the tunnel, floats, and is torn apart when the ship breaks through.
func _draw_title() -> void:
	var coming: float = ease(clampf(age / HIT_SECONDS, 0.0, 1.0), 2.5)
	var leaving: float = clampf((age - BRAKE_SECONDS - title_hold) / BLAST_SECONDS, 0.0, 1.0)
	# A dent where it stops, then slowly closer.
	var hit: float = maxf(age - HIT_SECONDS, 0.0)
	var zoom: float = lerpf(0.03, 1.0, coming) + 0.22 * exp(-hit * 9.0) * sin(hit * 22.0) + hit * 0.06 + pow(leaving, 3.0) * 5.0
	var alpha: float = coming * (1.0 - leaving * leaving)
	var far_end: Vector2 = size / 2.0 + (_get_bend() * size.y if tunnel_node.visible else Vector2.ZERO)
	var middle: Vector2 = far_end.lerp(size * Vector2(0.5, TUNNEL_HEIGHT if tunnel_node.visible else ARENA_HEIGHT), coming)
	var ink: Color = Color(0.03, 0.02, 0.08, alpha)

	var baseline: float = (FONT.get_ascent(FONT_SIZE) - FONT.get_descent(FONT_SIZE)) / 2.0
	var x: float = -FONT.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x / 2.0
	for i in title.length():
		var width: float = FONT.get_string_size(title[i], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
		# Every letter flies off its own way.
		var tilt: float = leaving * leaving * (1.8 if i % 2 else -1.8)
		var center: Vector2 = Vector2(x + width / 2.0, leaving * leaving * (-90.0 if i % 2 else 90.0))
		var at: Vector2 = Vector2(-width / 2.0, baseline)
		x += width
		var color: Color = Color(rank_color, alpha) if rank_color.a else Color.from_hsv(fposmod(i * 0.08 - age * 0.5, 1.0), 0.5, 1.0, alpha)
		draw_set_transform(middle + center * zoom, tilt, Vector2.ONE * zoom)
		for depth in [3, 2, 1]:
			draw_string(FONT, at + Vector2(0, 7.0 * depth), title[i], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color(color.darkened(0.2 + 0.18 * depth), alpha))
		draw_string_outline(FONT, at, title[i], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, 16, ink)
		draw_string(FONT, at, title[i], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, color.lerp(Color(1, 1, 1, alpha), exp(-hit * 6.0)))

	var subtitle_width: float = FONT.get_string_size(subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, SUBTITLE_SIZE).x
	var below: Vector2 = Vector2(-subtitle_width / 2.0, 150.0)
	draw_set_transform(middle, 0.0, Vector2.ONE * zoom)
	draw_string_outline(FONT, below, subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, SUBTITLE_SIZE, 14, ink)
	draw_string(FONT, below, subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, SUBTITLE_SIZE, Color(1, 1, 1, alpha))
