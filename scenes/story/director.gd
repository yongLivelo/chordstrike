extends Node
## Runs what happens in the level: the endless mode, a chapter of the story, or the tutorial.
## The menu picks one, reloads the level and calls start().

enum mode {
	ENDLESS,
	STORY,
	TUTORIAL,
}
const GoalRing = preload("res://scenes/story/goal_ring.gd")
const EnemyGenerator = preload("res://scenes/player/enemy_generator.gd")
const Hud = preload("res://scenes/ui/hud/hud.gd")
## Speed of the enemies in the tutorial, before the difficulty.
const LESSON_SPEED: float = 0.7
const MELODY_SECONDS: float = 0.42

## Every frame of play. Waiting on this instead of the tree's own signals stops with the pause and with the level.
signal ticked(delta: float)

## Kept while the level is reloaded.
static var current_mode: mode = mode.ENDLESS
static var chapter: int = 0

@onready var player: Player = get_tree().get_first_node_in_group("players") as Player
@onready var generator: EnemyGenerator = player.get_node("Path2D")
@onready var hud: Hud = get_node("../Hud")
@onready var darkness_node: CanvasModulate = get_node("../Arena/Darkness")

## How far the goal of the chapter is.
var progress: float = 0.0


func _process(delta: float) -> void:
	ticked.emit(delta)


func start() -> void:
	Audio.allowed_layers = Audio.LAYERS.size()
	hud.show_scores(current_mode == mode.ENDLESS, current_mode != mode.STORY)
	match current_mode:
		mode.ENDLESS:
			generator.start_endless()
		mode.STORY:
			_play_chapter(Story.CHAPTERS[chapter])
		mode.TUTORIAL:
			_play_tutorial()


func _wait(seconds: float) -> void:
	while seconds > 0.0:
		seconds -= await ticked


func _say(lines: Array) -> void:
	if player.chord_open:
		player._close_chord()
	for line in lines:
		await hud.say(line.format({"shift": NoteKeys.get_key_name("shift").capitalize()}))


## Leaves the level: to the next chapter, or to the title.
func _leave(skip_title: bool) -> void:
	await hud.fade(1.0)
	preload("res://scenes/ui/menu/menu.gd").skip_title = skip_title
	get_tree().reload_current_scene()


func _play_chapter(data: Dictionary) -> void:
	Audio.allowed_layers = data.layers
	darkness_node.color = Color(darkness_node.color * data.darkness, 1.0)
	hud.fade(0.0)
	hud.show_banner("CHAPTER %d" % (chapter + 1), data.title)
	await _wait(2.5)
	await _say(data.intro)

	_follow_goal(data)
	generator.kinds = data.kinds.duplicate()
	generator.tones = data.tones
	generator.starting_timer = data.wait
	generator.max_enemies = data.crowd
	if data.has("new"):
		generator.waiting.append(data.new)
	generator.start()
	# The dead don't win.
	while progress < data.amount or player.stats.health == 0:
		hud.show_task("%s   %d / %d" % [data.task, progress, data.amount])
		await ticked

	generator.stop()
	hud.show_task("")
	_clear_enemies()
	Audio.play("sfx/combo_milestone")
	var is_last: bool = chapter == Story.CHAPTERS.size() - 1
	# Another window of the game may have come further since.
	Settings.config.load(Settings.path)
	Settings.set_value("story_chapter", maxi(Settings.get_value("story_chapter"), chapter + 1))
	await _wait(1.0)
	if is_last:
		Audio.allowed_layers = Audio.LAYERS.size()
		Audio.set_intensity(Audio.LAYERS.values().max())
		create_tween().tween_property(darkness_node, "color", Color(0.75, 0.7, 0.9), 6.0)
		for phrase in Story.SONG:
			await _play_melody(phrase)
	elif data.has("phrase"):
		await _play_melody(Story.SONG[data.phrase])
	await _say(data.outro)
	if not is_last:
		chapter += 1
	_leave(not is_last)


## Counts what the chapter asks for.
func _follow_goal(data: Dictionary) -> void:
	match data.goal:
		"kills":
			generator.spawned.connect(func(enemy: EnemyNote) -> void:
				if not data.has("target") or enemy.scene_file_path == generator.SCENES[data.target].resource_path:
					enemy.died.connect(_add_progress))
		"combo":
			player.stats.combo_change.connect(func(combo: int) -> void: progress = combo)
		"chords":
			player.chord_played.connect(func(chord_name: String) -> void: progress += 1.0 if chord_name else 0.0)
		"seconds":
			ticked.connect(func(delta: float) -> void: progress += delta)
		"phrases":
			var enemy: EnemyNote = generator.spawn("silence", [])
			enemy.phrase_played.connect(func(count: int) -> void: progress = count)
			enemy.died.connect(_add_progress)
			hud.show_banner(enemy.display_name, enemy.hint)


func _add_progress() -> void:
	progress += 1.0


func _clear_enemies() -> void:
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not enemy.is_queued_for_deletion():
			get_tree().call_group("arena", "burst", enemy.global_position, Color.WHITE, 0.6)
			enemy.queue_free()


func _play_melody(tones: Array) -> void:
	for note in Note.from_tones(tones):
		player._play_note(note)
		get_tree().call_group("arena", "ripple", player.global_position, note.get_color(), 0.8)
		await _wait(MELODY_SECONDS)
	await _wait(MELODY_SECONDS)


func _play_tutorial() -> void:
	player.unbreakable = true
	player.chord_introduced = true
	hud.fade(0.0)
	await _wait(0.6)
	await _say(["Everything that comes at you in this game is a musical note. This is how you play them. Nothing can hurt you here."])

	for offset in [Vector2(520, -220), Vector2(-560, 200)]:
		hud.show_task("MOVE", "Hold a mouse button to fly to the mouse. Reach the green ring.")
		var ring: GoalRing = GoalRing.new()
		ring.position = (player.position + offset).clamp(-Arena.HALF_SIZE * 0.8, Arena.HALF_SIZE * 0.8)
		player.get_parent().add_child(ring)
		while is_instance_valid(ring):
			await ticked

	var T: Dictionary = Note.tone
	var first: String = NoteKeys.get_note_key(Note.new(T.C))
	await _fight("SHOOT", "This is a C. Point the mouse at it and press %s, the key on its badge." % first, "note", [[T.C]])
	var keys: String = "  ".join(Note.all_natural_tones().map(NoteKeys.get_note_key))
	await _fight("THE SCALE", "Seven notes, seven keys: %s. They are also shown below." % keys, "note", [[T.D], [T.E], [T.F], [T.G], [T.A], [T.B]])

	player.stats.combo = 0
	while player.stats.combo < 5:
		await _fight("COMBO   %d / 5" % player.stats.combo, "Every right note raises your score and the music. A wrong one ends the combo. Get to 5.", "note", [Note.NOTE_NATURAL_TONES])
	var shift: String = NoteKeys.get_key_name("shift").capitalize()
	await _fight("SHARPS", "Notes with a # lie between the others. Hold %s and press the key." % shift, "note", [[T.CS], [T.FS], [T.GS]])
	await _fight("TREMOLO", "It shakes, so play its note three times, quickly. It recovers if you pause.", "tremolo", [Note.NOTE_NATURAL_TONES])
	await _fight("TRIAD", "Three notes in one. The name above says which chord it is. Play the notes in any order.", "triad", [Note.NOTE_NATURAL_TONES])
	await _teach_chord()
	await _fight("REST", "Notes can't touch it. Stay close and play nothing until it fades.", "rest", [[T.C]])
	await _fight("CRESCENDO", "It gets bigger, faster and tougher the longer it lives. Hit it early.", "crescendo", [Note.NOTE_NATURAL_TONES])

	hud.show_task("")
	Settings.set_value("tutorial_done", true)
	await _say(["That is everything. The story brings these in one at a time, and the endless mode sees how long you last.", "Too fast or too slow? You can change the difficulty in the settings."])
	_leave(false)


## One enemy after the other, from alternating sides, until all are beaten.
func _fight(title: String, hint: String, kind: String, tones_in_turn: Array) -> void:
	hud.show_task(title, hint)
	await _wait(0.5)
	for i in tones_in_turn.size():
		var enemy: EnemyNote = _spawn_lesson(kind, tones_in_turn[i], Vector2(480 if i % 2 == 0 else -480, -200))
		await enemy.died
		await _wait(0.4)


func _spawn_lesson(kind: String, tones: Array, offset: Vector2) -> EnemyNote:
	# Toward the middle of the arena if the player is near its edge.
	for i in 2:
		if absf(player.position[i] + offset[i]) > Arena.HALF_SIZE[i] - 100.0:
			offset[i] = -offset[i]
	var enemy: EnemyNote = generator.spawn(kind, tones, player.position + offset)
	enemy.speed = int(enemy.speed * LESSON_SPEED)
	return enemy


func _teach_chord() -> void:
	var T: Dictionary = Note.tone
	var keys: String = ", ".join(Note.from_tones([T.C, T.E, T.G]).map(NoteKeys.get_note_key))
	hud.show_task("CHORD", "Ten right notes fill the ring around you. It is full now: press %s, then %s for C, E and G." % [NoteKeys.get_key_name("chord").capitalize(), keys])
	# Near a wall the first two come from the same side. In one spot they would push each other out of the arena.
	for offset in [Vector2(480, -200), Vector2(-640, -200), Vector2(0, 330)]:
		_spawn_lesson("triad", [T.C, T.E, T.G], offset)
	# Picked apart by hand, or missed with another chord, they come with a new full ring.
	while get_tree().get_node_count_in_group("enemies"):
		if not player.chord_open and player.stats.chord_charge < 1.0:
			player.stats.chord_charge = 1.0
		await ticked
