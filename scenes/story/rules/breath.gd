extends "res://scenes/story/rules/rule.gd"
## HOLD YOUR BREATH: the only light comes from the notes that are played. Without them it goes out: then the Rests
## glow, and the others lose the ship and slow down. Playing shows the notes, and quiet shows the Silence.

const FADE_SECONDS: float = 1.6
## What is left of the light of the ship, of a note and of a Rest when it is dark or bright.
const LEAST_LIGHT: float = 0.22
const LEAST_NOTE: float = 0.38
const LEAST_REST: float = 0.62
const REST_GLOW: float = 1.25
const LOST_PACE: float = 0.55

var light: float = 1.0
@onready var full_energy: float = player.light_node.energy
@onready var full_scale: float = player.light_node.texture_scale


func _ready() -> void:
	super()
	z_index = -1
	player.note_played.connect(func(_note: Note) -> void: light = 1.0)


func _process(delta: float) -> void:
	light = move_toward(light, 0.0, delta / FADE_SECONDS)
	# It stays bright for a moment and then goes out quickly.
	var shown: float = smoothstep(0.0, 0.75, light)
	player.light_node.energy = lerpf(LEAST_LIGHT, full_energy, shown)
	player.light_node.texture_scale = lerpf(full_scale * 0.6, full_scale, shown)
	for enemy: EnemyNote in get_enemies():
		if enemy.notes.is_empty():
			set_shade(enemy, lerpf(REST_GLOW, LEAST_REST, shown))
		else:
			# What comes in a practice has to be seen well.
			set_shade(enemy, 1.0 if generator.is_practising else lerpf(LEAST_NOTE, 1.0, shown))
			set_pace(enemy, lerpf(LOST_PACE, 1.0, shown))
	queue_redraw()


## A halo around each Rest, to find them by in the dark.
func _draw() -> void:
	draw_from_arena()
	var dark: float = 1.0 - smoothstep(0.0, 0.75, light)
	for enemy: EnemyNote in get_enemies():
		if enemy.notes.is_empty():
			for i in 3:
				draw_circle(enemy.global_position, 60.0 + 22.0 * i, Color(0.6, 0.7, 1.0, 0.12 * dark), true, -1.0, true)


func finish() -> void:
	super()
	# The light of a ship that is gone stays low.
	if player.stats.health:
		player.light_node.energy = full_energy
	player.light_node.texture_scale = full_scale
	for enemy: EnemyNote in get_enemies():
		set_shade(enemy, 1.0)
