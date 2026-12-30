extends CanvasLayer

signal dialog_advanced

const LOW_HEALTH: int = 3
const COMBO_MILESTONE: int = 10
const MILESTONES: Array[String] = ["NICE", "SMOOTH", "GROOVY", "BRILLIANT", "VIRTUOSO", "MAESTRO", "LEGENDARY"]
const Upgrades = preload("res://scenes/player/upgrades.gd")
## Who can speak in the story, and in which color. Lines without a name are told by nobody.
const SPEAKERS: Dictionary = {"THE SILENCE": Color(0.7, 0.72, 0.95), "???": Color(0.7, 0.72, 0.95), "A NOTE": Color(1.0, 0.85, 0.35), "THE CONDUCTOR": Color(1.0, 0.5, 0.45)}
const DIALOG_COLOR: Color = Color(0.42, 0.36, 0.85, 0.7)
const LETTERS_PER_SECOND: float = 55.0

@onready var health_bar_node: Control = $Control/HealthBar
@onready var score_node: Label = $Control/Score
@onready var best_node: Label = $Control/Best
@onready var combo_node: Label = $Control/Combo
@onready var multiplier_node: Label = $Control/Multiplier
@onready var groove_node: Label = $Control/Groove
@onready var upgrades_node: Label = $Control/Upgrades
@onready var card_picker_node: Control = $CardPicker
@onready var dialog_name_node: Label = $Control/Dialog/List/Name
@onready var note_keys_node: Control = $Control/NoteKeys
@onready var banner_node: Control = $Control/Banner
@onready var banner_title_node: Label = $Control/Banner/Title
@onready var banner_hint_node: Label = $Control/Banner/Hint
@onready var damage_overlay_node: TextureRect = $Control/DamageOverlay
@onready var task_node: Label = $Control/Task
@onready var task_hint_node: Label = $Control/Task/Hint
@onready var dialog_node: Control = $Control/Dialog
@onready var dialog_text_node: Label = $Control/Dialog/List/Text
@onready var dialog_key_node: Label = $Control/Dialog/List/Key
@onready var boss_bar_node: Control = $Control/BossBar
@onready var fade_node: ColorRect = $Fade
@onready var transition_node: Control = $Transition

var stats: PlayerStats
var shows_multiplier: bool = true
var shown_score: int = 0
## The record this run has to beat, and whether it has.
var best: int = 0
var has_beaten_best: bool = false
const BEST_COLOR: Color = Color(1.0, 0.84, 0.3)
var health: int = 0
var last_combo: int = 0
var banner_tween: Tween
## Title and hint of the banner that stays, and of the one that waits for it to end.
var held_banner: Array[String] = []
var next_banner: Array[String] = []
var score_tween: Tween
var combo_tween: Tween
var overlay_tween: Tween
var dialog_tween: Tween


func _ready() -> void:
	banner_node.modulate.a = 0.0
	dialog_key_node.text = "SPACE OR CLICK  >"
	best = Settings.get_value(Settings.BEST_SCORES[clampi(Settings.get_value("difficulty"), 0, 2)])
	best_node.text = "BEST %d" % best
	var player = get_tree().get_first_node_in_group("players")
	if player:
		note_keys_node.player = player
		if not player.is_node_ready():
			await player.ready

		setup_stats(player.stats)
		player.note_played.connect(note_keys_node.light_up)
		player.chord_played.connect(_on_chord_played)


func setup_stats(player_stats: PlayerStats) -> void:
	if not player_stats:
		return
	stats = player_stats

	if not player_stats.health_change.is_connected(_on_health_change):
		player_stats.health_change.connect(_on_health_change)
	if not player_stats.combo_change.is_connected(_on_combo_change):
		player_stats.combo_change.connect(_on_combo_change)
	if not player_stats.score_change.is_connected(_on_score_change):
		player_stats.score_change.connect(_on_score_change)

	if not player_stats.groove_change.is_connected(_on_groove_change):
		player_stats.groove_change.connect(_on_groove_change)
	_on_groove_change(0)
	_on_health_change(player_stats.health, player_stats.base_health)
	_on_score_change(player_stats.score)
	_on_combo_change(player_stats.combo)


func _on_health_change(cur_health: int, base_health: int) -> void:
	health_bar_node.show_health(cur_health, base_health)
	var resting_alpha: float = 0.45 if cur_health <= LOW_HEALTH else 0.0
	if cur_health < health:
		damage_overlay_node.modulate.a = 1.0
	health = cur_health
	overlay_tween = _restart(overlay_tween)
	overlay_tween.tween_property(damage_overlay_node, "modulate:a", resting_alpha, 0.6)


func _on_combo_change(cur_combo: int) -> void:
	combo_node.visible = cur_combo > 1
	multiplier_node.visible = combo_node.visible and shows_multiplier
	combo_node.text = "%d COMBO" % cur_combo
	multiplier_node.text = "SCORE ×%.1f" % stats.get_multiplier()
	combo_node.modulate = Color.from_hsv(fposmod(0.5 + cur_combo * 0.015, 1.0), minf(cur_combo * 0.05, 0.6), 1.0)

	# On the beat a combo can jump over the ten, and one that was halved down to it is nothing to celebrate.
	var is_milestone: bool = cur_combo / COMBO_MILESTONE > last_combo / COMBO_MILESTONE
	last_combo = cur_combo
	if is_milestone:
		Audio.play("sfx/combo_milestone")
		combo_node.text = "%s  %d" % [MILESTONES[mini(cur_combo / COMBO_MILESTONE, MILESTONES.size()) - 1], cur_combo]
	combo_node.pivot_offset = Vector2(combo_node.size.x, combo_node.size.y / 2.0)
	combo_node.scale = Vector2.ONE * (1.6 if is_milestone else 1.2)
	combo_tween = _restart(combo_tween)
	combo_tween.tween_property(combo_node, "scale", Vector2.ONE, 0.5 if is_milestone else 0.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


func _on_groove_change(groove: int) -> void:
	groove_node.visible = groove > 1
	groove_node.text = "ON THE BEAT ×%d" % groove


## What was picked in this run.
func show_upgrades(owned: Dictionary) -> void:
	var lines: PackedStringArray = []
	for id: String in owned:
		if owned[id] and id != "encore":
			lines.append(Upgrades.LIST[id].title + (" ×%d" % owned[id] if owned[id] > 1 else ""))
	upgrades_node.text = "\n".join(lines)


## With little health left the edges of the screen beat like a heart, in time with the music.
func _process(_delta: float) -> void:
	# A big title and the cards have words of their own in that place.
	banner_node.visible = not card_picker_node.visible and transition_node.title.is_empty()
	# A boss is named above its bar, and what is said about it should cover as little of the fight as possible.
	banner_title_node.visible = not (boss_bar_node.visible and held_banner and banner_title_node.text == held_banner[0])
	if health > 0 and health <= LOW_HEALTH and (overlay_tween == null or not overlay_tween.is_running()):
		damage_overlay_node.modulate.a = 0.3 + 0.35 * Audio.get_beat_pulse()


func _on_score_change(cur_score: int) -> void:
	if best and cur_score > best and not has_beaten_best and score_node.visible:
		has_beaten_best = true
		score_node.modulate = BEST_COLOR
		best_node.text = "NEW BEST"
		show_banner("NEW BEST", "")
		Audio.play("sfx/combo_milestone", 1.2)
	score_tween = _restart(score_tween)
	score_tween.tween_method(_show_score, shown_score, cur_score, 0.35)


func _show_score(value: int) -> void:
	shown_score = value
	score_node.text = str(value)


func _on_chord_played(chord_name: String) -> void:
	if chord_name:
		_flash_banner(chord_name.to_upper(), "", 0.8)
	else:
		_flash_banner("DISSONANCE", "Those three notes are not a chord", 1.5 if held_banner else 3.2)


## A title and a line of text in the upper part of the screen, for a few seconds.
func show_banner(title: String, hint: String) -> void:
	if held_banner:
		next_banner = [title, hint]
	else:
		_flash_banner(title, hint, 3.2 if hint else 0.8)


## The same, but it stays until an empty title takes it away. Others wait for that.
func hold_banner(title: String, hint: String = "") -> void:
	if title:
		held_banner = [title, hint]
		_raise_banner(title, hint)
	elif held_banner:
		held_banner = []
		if next_banner:
			show_banner(next_banner[0], next_banner[1])
			next_banner = []
		else:
			banner_tween = _restart(banner_tween)
			banner_tween.tween_property(banner_node, "modulate:a", 0.0, 0.5)


## Nothing of what it says counts any more.
func clear_banner() -> void:
	held_banner = []
	next_banner = []
	banner_tween = _restart(banner_tween)
	banner_tween.tween_property(banner_node, "modulate:a", 0.0, 0.15)


## Only the big title, over everything that goes on.
func slam(title: String, subtitle: String) -> void:
	transition_node.slam(title, subtitle)


func _raise_banner(title: String, hint: String) -> void:
	banner_title_node.text = title
	banner_title_node.modulate = SPEAKERS.get(title, Color.WHITE)
	banner_hint_node.text = hint
	banner_tween = _restart(banner_tween)
	banner_tween.tween_property(banner_node, "modulate:a", 1.0, 0.2)


## Afterwards the one that stays comes back.
func _flash_banner(title: String, hint: String, seconds: float) -> void:
	_raise_banner(title, hint)
	banner_tween.tween_interval(seconds)
	banner_tween.tween_property(banner_node, "modulate:a", 0.0, 0.5)
	if held_banner:
		banner_tween.tween_callback(func() -> void: _raise_banner(held_banner[0], held_banner[1]))


## What to do right now. Stays until it is replaced, and an empty title takes it away.
func show_task(title: String, hint: String = "") -> void:
	task_node.text = title
	task_hint_node.text = hint


## Only the endless mode shows a score. The tutorial shows the multiplier alone, to teach what a combo does.
func show_scores(shown: bool, multiplier_shown: bool) -> void:
	score_node.visible = shown
	best_node.visible = shown
	shows_multiplier = multiplier_shown


## Tells a line of the story and waits until the player goes on.
func say(text: String) -> void:
	var speaker: String = text.get_slice(": ", 0)
	var box: StyleBoxFlat = dialog_node.get_theme_stylebox("panel")
	dialog_name_node.visible = speaker in SPEAKERS
	if dialog_name_node.visible:
		text = text.trim_prefix(speaker + ": ")
		dialog_name_node.text = speaker
		dialog_name_node.modulate = SPEAKERS[speaker]
	box.border_color = SPEAKERS.get(speaker, DIALOG_COLOR)
	dialog_text_node.text = text
	dialog_text_node.visible_ratio = 0.0
	dialog_node.show()
	dialog_tween = _restart(dialog_tween)
	dialog_tween.tween_property(dialog_text_node, "visible_ratio", 1.0, text.length() / LETTERS_PER_SECOND)
	await dialog_advanced
	dialog_node.hide()


## Before anything else gets the key.
func _input(event: InputEvent) -> void:
	if not dialog_node.visible:
		return
	# Next to the box a click still moves the ship.
	var is_clicked: bool = event.is_action_pressed("move") and dialog_node.get_global_rect().has_point(Pointer.get_screen_position())
	if not is_clicked and not event.is_action_pressed("ui_accept"):
		return
	get_viewport().set_input_as_handled()
	Audio.play("sfx/ui_move")
	if dialog_text_node.visible_ratio < 1.0:
		dialog_tween.kill()
		dialog_text_node.visible_ratio = 1.0
	else:
		dialog_advanced.emit()


## To the next stage of the endless mode. Stages count from 0.
func fly_to_stage(stage: int, title: String) -> void:
	transition_node.fly(stage, "STAGE %d" % (stage + 1), title)


## To black with 1, back from it with 0.
func fade(alpha: float) -> void:
	fade_node.color.a = 1.0 - alpha
	var tween: Tween = create_tween()
	tween.tween_property(fade_node, "color:a", alpha, 0.6)
	await tween.finished


func _restart(tween: Tween) -> Tween:
	if tween:
		tween.kill()
	return create_tween()
