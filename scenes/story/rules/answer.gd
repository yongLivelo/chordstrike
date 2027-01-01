extends "res://scenes/story/rules/rule.gd"
## TREMBLING: a friendly note sings a part of the song this chapter ends with. Whoever answers it makes all the
## others listen for a while: they stand still, and nobody shakes any more.

const FRIEND_SCENE: PackedScene = preload("res://scenes/story/rules/Friend.tscn")
const Friend = preload("res://scenes/story/rules/friend.gd")
const T: Dictionary = Note.tone
const CALLS: Array = [[T.F, T.E, T.D], [T.D, T.C, T.B], [T.F, T.E, T.D, T.C, T.B]]
const FIRST_WAIT: float = 3.0
const WAIT: float = 8.0
const CALM_SECONDS: float = 4.0
const COMBO: int = 5

var friend: Friend
var until_call: float = FIRST_WAIT
var calls: int = 0
var calm: float = 0.0


func get_hint(line: String) -> String:
	if is_instance_valid(friend) and not friend.is_leaving:
		return "A friend! Point at it and play back what it sings.\nThen all the others stop to listen."
	return "Listen... they have stopped shaking." if calm > 0.0 else line


func _process(delta: float) -> void:
	calm = maxf(calm - delta, 0.0)
	for enemy: EnemyNote in get_enemies():
		if enemy == friend:
			continue
		# Slowly back to walking at the end.
		set_pace(enemy, clampf(1.0 - calm, 0.0, 1.0))
		if calm > 0.0 and enemy.notes.size() > 1:
			enemy.notes.resize(1)
	if not is_instance_valid(friend) and not generator.is_practising and generator.waiting.is_empty():
		until_call -= delta
		if until_call <= 0.0:
			_call()
	queue_redraw()


func _call() -> void:
	until_call = WAIT
	friend = FRIEND_SCENE.instantiate()
	friend.phrase = CALLS[calls % CALLS.size()]
	calls += 1
	friend.position = generator._pick_position()
	director.get_parent().add_child(friend)
	friend.died.connect(_on_answered)


func _on_answered() -> void:
	# A shot can still be on its way when the ship is lost.
	if is_over:
		return
	calm = CALM_SECONDS
	Audio.play("sfx/chord_ready")
	player.stats.combo += COMBO
	say(friend.global_position, "THAT'S IT!  +%d COMBO" % COMBO, Friend.COLOR)


func _draw() -> void:
	if calm <= 0.0:
		return
	draw_from_arena()
	for enemy: EnemyNote in get_enemies():
		if enemy != friend:
			draw_circle(enemy.global_position, 56.0, Color(Friend.COLOR, minf(calm, 1.0) * 0.8), false, 4.0, true)


func finish() -> void:
	super()
	if is_instance_valid(friend) and not friend.is_leaving:
		friend._leave()
