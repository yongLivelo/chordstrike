extends Node
## Runs what happens in the level: the endless mode, a chapter of the story, a boss, or the tutorial.
## The menu picks one, reloads the level and calls start().

enum mode {
	ENDLESS,
	STORY,
	TUTORIAL,
	BOSS,
	CONCERT,
}
const GoalRing = preload("res://scenes/story/goal_ring.gd")
const EnemyGenerator = preload("res://scenes/player/enemy_generator.gd")
const Hud = preload("res://scenes/ui/hud/hud.gd")
const Bosses = preload("res://scenes/story/bosses.gd")
const EnemyPiece = preload("res://scenes/enemies/enemy_piece/enemy_piece.gd")
const MELODY_SECONDS: float = 0.42
## A boss falls apart at most this far from the ship, so it can be seen.
const FALL_DISTANCE: float = 400.0

## Every frame of play. Waiting on this instead of the tree's own signals stops with the pause and with the level.
signal ticked(delta: float)

## Kept while the level is reloaded.
static var current_mode: mode = mode.ENDLESS
## Which chapter, or which boss.
static var chapter: int = 0

@onready var player: Player = get_tree().get_first_node_in_group("players") as Player
@onready var generator: EnemyGenerator = player.get_node("Path2D")
@onready var hud: Hud = get_node("../Hud")
@onready var darkness_node: CanvasModulate = get_node("../Arena/Darkness")

## How far the goal of the chapter is.
var progress: float = 0.0
var fell_at: Vector2
## In the whole concert, and how much health comes back after each.
var pieces_played: int = 0
const CONCERT_HEALTH: int = 3
## So many more enemies at once at the end of a chapter than at its start.
const LAST_CROWD: int = 4
const HARD_CROWD: int = 3


func _process(delta: float) -> void:
	ticked.emit(delta)


func start() -> void:
	Audio.allowed_layers = Audio.LAYERS.size()
	Audio.set_boss()
	Audio.song = Audio.LOST_SONG if current_mode == mode.STORY and chapter >= Story.SONG.size() else Audio.USUAL_SONG
	hud.show_scores(current_mode == mode.ENDLESS, current_mode in [mode.ENDLESS, mode.TUTORIAL])
	match current_mode:
		mode.ENDLESS:
			generator.start_endless()
		mode.STORY:
			_play_chapter(Story.CHAPTERS[chapter])
		mode.TUTORIAL:
			_play_tutorial()
		mode.BOSS:
			_play_boss(Bosses.LIST[chapter])
		mode.CONCERT:
			_play_concert()


func _wait(seconds: float) -> void:
	while seconds > 0.0:
		seconds -= await ticked


func _say(lines: Array) -> void:
	if player.chord_open:
		player._close_chord()
	for line in lines:
		await hud.say(line.format({"shift": NoteKeys.get_key_name("shift").capitalize(), "flash": NoteKeys.get_key_name("flash").capitalize()}))


## Leaves the level: to the next chapter, or to the title.
func _leave(skip_title: bool) -> void:
	if skip_title:
		await hud.transition_node.close()
	else:
		await hud.fade(1.0)
	preload("res://scenes/ui/menu/menu.gd").skip_title = skip_title
	get_tree().reload_current_scene()


func _play_chapter(data: Dictionary) -> void:
	Audio.allowed_layers = data.layers
	darkness_node.color = Color(darkness_node.color * data.darkness, 1.0)
	hud.transition_node.arrive(chapter, "CHAPTER %d" % (chapter + 1), data.title)
	await _wait(2.5)
	await _say(data.intro)

	_follow_goal(data)
	generator.kinds = data.kinds.duplicate()
	generator.tones = data.tones
	generator.starting_timer = data.wait
	generator.max_enemies = data.crowd
	generator.waiting.append_array(data.get("new", []))
	if data.goal != "phrases":
		generator.start()
	# The dead don't win.
	var calls: Dictionary = data.get("calls", {}).duplicate()
	while progress < data.amount or player.stats.health == 0:
		hud.show_task("%s   %d / %d" % [data.task, progress, data.amount])
		# The closer the end, the more of them.
		if data.goal != "phrases":
			generator.max_enemies = data.crowd + int(LAST_CROWD * progress / data.amount) + (HARD_CROWD if Settings.get_value("difficulty") == Settings.difficulty_level.HARD else 0)
		# Somebody has something to say in the middle of it.
		for share: float in calls.keys():
			if progress >= share * data.amount and player.stats.health:
				hud.show_banner(calls[share][0], calls[share][1])
				calls.erase(share)
		await ticked

	generator.stop()
	Audio.set_boss()
	hud.show_task("")
	_clear_enemies()
	Audio.play("sfx/combo_milestone")
	var is_last: bool = chapter == Story.CHAPTERS.size() - 1
	if not is_last:
		hud.transition_node.slam("%s RANK" % Bosses.get_rank(player.stats.damage_taken), "CHAPTER CLEAR")
	# Another window of the game may have come further since.
	Settings.config.load(Settings.path)
	Settings.set_value("story_chapter", maxi(Settings.get_value("story_chapter"), chapter + 1))
	_save_rank("story_ranks", data.title, player.stats.damage_taken)
	await _wait(1.0)
	if is_last:
		Audio.allowed_layers = Audio.LAYERS.size()
		Audio.set_intensity(Audio.LAYERS.values().max())
		create_tween().tween_property(darkness_node, "color", Color(0.75, 0.7, 0.9), 6.0)
		for i in Story.SONG.size():
			var phrase: Array = Story.SONG[i]
			# Every phrase brings back the color of the chapter it was found in.
			get_tree().call_group("arena", "set_stage", i)
			for note in Note.from_tones(phrase):
				var place: Vector2 = player.global_position + Vector2.from_angle(randf() * TAU) * randf_range(200.0, 700.0)
				get_tree().call_group("arena", "burst", place, note.get_color(), 1.6)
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
			ticked.connect(func(delta: float) -> void: progress += 0.0 if generator.is_practising else delta)
		"phrases":
			EnemyPiece.piece = Story.SILENCE
			Audio.set_boss(Story.SILENCE.beat)
			_follow_phrases(generator.spawn("piece", []))


func _follow_phrases(enemy: EnemyNote) -> void:
	enemy.died.connect(_add_progress)
	hud.hold_banner(enemy.display_name, enemy.hint)
	# The first phrase is the practice: nothing else comes, and nothing can be lost.
	player.unbreakable = true
	enemy.phrase_played.connect(func(count: int) -> void:
		progress = count
		if count == 1:
			hud.hold_banner("")
			player.unbreakable = false
			generator.start())


func _play_boss(piece: Dictionary) -> void:
	# The only music is its own.
	Audio.allowed_layers = 0
	darkness_node.color = Color(darkness_node.color * piece.get("darkness", 0.8), 1.0)
	hud.transition_node.arrive(chapter, "BOSS %d" % (chapter + 1), "%s  -  %s" % [piece.title, piece.composer])
	await _wait(2.5)
	await _say([piece.intro])
	var rank: String = await _fight_boss(piece)
	hud.transition_node.slam("%s RANK" % rank, "%s DEFEATED" % piece.title)
	await _wait(1.0)
	await _play_piece(piece)
	await _say([piece.outro])
	preload("res://scenes/ui/menu/menu.gd").opens_bosses = true
	_leave(false)


## All of them, one after the other, with one ship.
func _play_concert() -> void:
	Audio.allowed_layers = 0
	var light: Color = darkness_node.color
	for i in Bosses.LIST.size():
		var piece: Dictionary = Bosses.LIST[i]
		var subtitle: String = "%s  -  %s" % [piece.title, piece.composer]
		if i:
			await hud.transition_node.close()
		darkness_node.color = Color(light * piece.get("darkness", 0.8), 1.0)
		hud.transition_node.arrive(i, "PIECE %d" % (i + 1), subtitle)
		await _wait(2.5)
		var rank: String = await _fight_boss(piece)
		pieces_played = i + 1
		if pieces_played > Settings.get_value("concert_best"):
			Settings.set_value("concert_best", pieces_played)
		hud.transition_node.slam("%s RANK" % rank, "%d OF %d" % [pieces_played, Bosses.LIST.size()])
		player.heal(CONCERT_HEALTH)
		await _wait(2.0)
	await _play_piece(Bosses.LIST[0])
	await _say(["Nine pieces, one ship, and nobody left the hall. Take a bow."])
	preload("res://scenes/ui/menu/menu.gd").opens_bosses = true
	_leave(false)


## Until it falls. Saves and returns the rank.
func _fight_boss(piece: Dictionary) -> String:
	progress = 0.0
	Audio.set_boss(piece.beat)
	var damage_before: int = player.stats.damage_taken
	generator.kinds = {"note": 1.0}
	generator.tones = Note.NOTE_NATURAL_TONES
	generator.max_enemies = piece.get("crowd", 1)
	EnemyPiece.piece = piece
	var boss: EnemyNote = generator.spawn("piece", [])
	boss.died.connect(func() -> void: fell_at = player.global_position + (boss.global_position - player.global_position).limit_length(FALL_DISTANCE))
	_follow_phrases(boss)
	var amount: int = piece.song.size() + 1
	# The dead don't win.
	while progress < amount or player.stats.health == 0:
		hud.show_task("%s   %d / %d" % [piece.title, progress, amount])
		await ticked

	generator.stop()
	hud.show_task("")
	_clear_enemies()
	Audio.play("sfx/combo_milestone")
	Audio.set_boss()
	player.unbreakable = false
	# Another window of the game may have beaten others since.
	Settings.config.load(Settings.path)
	var beaten: Array = Settings.get_value("bosses_beaten").duplicate()
	if piece.title not in beaten:
		beaten.append(piece.title)
		Settings.set_value("bosses_beaten", beaten)
	return _save_rank("boss_ranks", piece.title, player.stats.damage_taken - damage_before)


## Only a better one than before is kept.
func _save_rank(key: String, title: String, damage_taken: int) -> String:
	var rank: String = Bosses.get_rank(damage_taken)
	var ranks: Dictionary = Settings.get_value(key).duplicate()
	if Bosses.RANKS.find(rank) > Bosses.RANKS.find(ranks.get(title, "")):
		ranks[title] = rank
		Settings.set_value(key, ranks)
	return rank


## The boss falls apart to its own music.
func _play_piece(piece: Dictionary) -> void:
	for phrase in piece.song.size():
		var notes: Array[Note] = Note.from_tones(piece.song[phrase])
		for i in notes.size():
			var is_last: bool = i == notes.size() - 1
			player._play_note(notes[i])
			Audio.play("notes/" + notes[i].get_note_tone(), 0.5)
			var place: Vector2 = fell_at + Vector2.from_angle(randf() * TAU) * randf_range(40.0, 260.0)
			get_tree().call_group("arena", "burst", fell_at if is_last else place, notes[i].get_color(), 2.5 if is_last else 0.8)
			if is_last:
				player.camera_node.shake(0.4)
			await _wait(Bosses.get_seconds(piece, phrase, i))
	await _wait(MELODY_SECONDS)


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
		hud.show_task("MOVE", "Hold a mouse button to fly to the mouse, or click where you want to go. Reach the green ring.")
		var ring: GoalRing = GoalRing.new()
		ring.position = (player.position + offset).clamp(-Arena.HALF_SIZE * 0.8, Arena.HALF_SIZE * 0.8)
		player.get_parent().add_child(ring)
		while is_instance_valid(ring):
			await ticked

	var T: Dictionary = Note.tone
	var first: String = NoteKeys.get_note_key(Note.new(T.C))
	await _fight("SHOOT", "This is a C. Move the mouse near it until it is marked, then press %s, the key on its badge." % first, "note", [[T.C]])
	var keys: String = "  ".join(Note.all_natural_tones().map(NoteKeys.get_note_key))
	await _fight("THE SCALE", "Seven notes, seven keys: %s. They are also shown below." % keys, "note", [[T.D], [T.E], [T.F], [T.G], [T.A], [T.B]])

	player.stats.combo = 0
	while player.stats.combo < 5:
		await _fight("COMBO   %d / 5" % player.stats.combo, "Every right note raises your score and the music, and counts twice when the white ring closes around your ship: that is the beat. A wrong note ends the combo.", "note", [Note.NOTE_NATURAL_TONES])
	var shift: String = NoteKeys.get_key_name("shift").capitalize()
	await _fight("SHARPS", "Notes with a # lie between the others. Hold %s and press the key." % shift, "note", [[T.CS], [T.FS], [T.GS]])
	await _fight("TREMOLO", "It shakes, so play its note three times, quickly. It recovers if you pause.", "tremolo", [Note.NOTE_NATURAL_TONES, Note.NOTE_NATURAL_TONES])
	var chord: Array = [T.C, T.E, T.G]
	await _fight("TRIAD", "Three notes in one, here C major. Play C, E and G in any order.", "triad", [chord, chord, chord])
	await _teach_chord()
	await _fight("REST", "Notes can't touch it. Stay close and play nothing until it fades.", "rest", [[T.C], [T.C]])
	await _fight("CRESCENDO", "It gets bigger, faster and tougher the longer it lives. Hit it early.", "crescendo", [Note.NOTE_NATURAL_TONES, Note.NOTE_NATURAL_TONES])
	await _teach_kiting()
	await _teach_flash()

	hud.show_task("")
	Settings.set_value("tutorial_done", true)
	await _say(["That is everything. In the story and the endless mode you practise whatever is new on a few single enemies, and then the horde comes.",
		"Want to look around? The key %s frees the camera, and %s brings it back to your ship. KEYS in the menu lets you change every key." % ["free_camera", "center_camera"].map(func(action: String) -> String: return NoteKeys.get_key_name(action).capitalize()),
		"Too fast or too slow? You can change the difficulty in the settings."])
	_leave(false)


## Three that are too many to stand still for. Nothing is lost if they do get close.
func _teach_kiting() -> void:
	hud.show_task("STEP BACK", "Every shot stops the ship for a moment. Click away from them, shoot, click, shoot.")
	await _wait(0.5)
	# Toward the middle of the arena, and none of them behind a wall.
	var middle: Vector2 = Vector2(clampf(player.position.x, -1400.0, 1400.0), player.position.y + (560.0 if player.position.y < 0.0 else -560.0))
	for x in [-90, 0, 90]:
		generator.spawn("note", Note.NOTE_NATURAL_TONES, middle + Vector2(x, 0))
	while get_tree().get_node_count_in_group("enemies"):
		await ticked


func _teach_flash() -> void:
	var cooldown: Timer = player.flash_cooldown_node
	hud.show_task("FLASH", "For when they are too close: the key %s makes the ship jump toward the mouse. It works again after %d seconds." % [NoteKeys.get_key_name("flash").capitalize(), cooldown.wait_time])
	# Also for those who have found it on their own.
	cooldown.stop()
	while cooldown.is_stopped():
		await ticked
	await _wait(0.5)


## One enemy after the other, until all are beaten.
func _fight(title: String, hint: String, kind: String, tones_in_turn: Array) -> void:
	hud.show_task(title, hint)
	await _wait(0.5)
	generator.practise(kind, tones_in_turn)
	while generator.is_practising:
		await ticked


func _teach_chord() -> void:
	var T: Dictionary = Note.tone
	var keys: String = ", ".join(Note.from_tones([T.C, T.E, T.G]).map(NoteKeys.get_note_key))
	hud.show_task("CHORD", "Ten right notes fill the ring around you. It is full now: press the key %s, then %s for C, E and G." % [NoteKeys.get_key_name("chord").capitalize(), keys])
	# Near a wall the first two come from the same side. In one spot they would push each other out of the arena.
	for offset in [Vector2(480, -200), Vector2(-640, -200), Vector2(0, 330)]:
		generator.spawn_lesson("triad", [T.C, T.E, T.G], offset)
	# Picked apart by hand, or missed with another chord, they come with a new full ring.
	while get_tree().get_node_count_in_group("enemies"):
		if not player.chord_open and player.stats.chord_charge < 1.0:
			player.stats.chord_charge = 1.0
		await ticked
