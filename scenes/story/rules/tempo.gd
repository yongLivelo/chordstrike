extends "res://scenes/story/rules/rule.gd"
## THE CONDUCTOR: there is one tempo for everybody, for the drums, the others and the ship. It rises for as long as
## somebody conducts, and falls whenever a baton is taken away.

const EnemyConductor = preload("res://scenes/enemies/enemy_conductor/enemy_conductor.gd")
const COLOR: Color = Color(1.0, 0.5, 0.45)
const RISE_PER_SECOND: float = 0.022
const FALL_PER_SECOND: float = 0.03
const FALL_PER_BATON: float = 0.22
const SLOWEST: float = 0.8
## By difficulty.
const FASTEST: Array[float] = [1.3, 1.4, 1.5]
## The drums change in steps that can be heard.
const STEP: float = 0.05
const NAMES: Dictionary = {1.38: "PRESTO", 1.24: "VIVACE", 1.1: "ALLEGRO", 0.95: "ANDANTE", 0.0: "ADAGIO"}

var tempo: float = 1.0
var word: String = "ANDANTE"
@onready var fastest: float = FASTEST[clampi(Settings.get_value("difficulty"), 0, 2)]
@onready var own_speed: int = player.stats.base_speed
@onready var own_cooldown: float = player.cooldown_node.wait_time


func _on_spawned(enemy: EnemyNote) -> void:
	if enemy is EnemyConductor:
		enemy.died.connect(_on_baton_taken.bind(enemy))


func get_hint(line: String) -> String:
	return line if line else "%s:  %d BEATS A MINUTE" % [word, roundi(tempo * Audio.BPM)]


func _on_baton_taken(enemy: EnemyNote) -> void:
	if is_over:
		return
	tempo = maxf(tempo - FALL_PER_BATON, SLOWEST)
	word = _get_word()
	say(enemy.global_position + Vector2(0, -50), "RITARDANDO", COLOR)
	Audio.play("sfx/kill_rest", 0.7)


func _process(delta: float) -> void:
	var enemies: Array = get_enemies()
	var is_conducted: bool = enemies.any(func(enemy: EnemyNote) -> bool: return enemy is EnemyConductor)
	if generator.is_practising:
		pass
	elif is_conducted:
		tempo = minf(tempo + RISE_PER_SECOND * delta, fastest)
	else:
		tempo = move_toward(tempo, 1.0, FALL_PER_SECOND * delta)
	var now: String = _get_word()
	if now != word:
		word = now
		say(player.global_position + Vector2(0, -90), word, COLOR)
	Audio.set_tempo(snappedf(tempo, STEP))
	for enemy: EnemyNote in enemies:
		if not enemy is EnemyConductor:
			set_pace(enemy, tempo)
	player.stats.base_speed = roundi(own_speed * tempo)
	player.cooldown_node.wait_time = own_cooldown / tempo


func _get_word() -> String:
	for from: float in NAMES:
		if tempo >= from:
			return NAMES[from]
	return ""


func finish() -> void:
	super()
	player.stats.base_speed = own_speed
	player.cooldown_node.wait_time = own_cooldown
	Audio.set_tempo()
