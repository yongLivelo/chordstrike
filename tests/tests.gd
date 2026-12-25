extends Node
## Checks the rules of the game in the real level. Exits with 1 if anything fails.
##     godot --headless res://tests/Tests.tscn

const LEVEL: PackedScene = preload("res://scenes/levels/level_test/LevelTest.tscn")
const Menu = preload("res://scenes/ui/menu/menu.gd")
const Director = preload("res://scenes/story/director.gd")

var failures: int = 0
var level: Node
var player: Player


func _ready() -> void:
	for test in ["_test_notes", "_test_chords", "_test_note_enemy", "_test_triad", "_test_tremolo", "_test_crescendo", "_test_rest", "_test_chord_attack", "_test_shot_hits_once", "_test_damage_and_death", "_test_restart_while_choosing", "_test_spawner", "_test_menu_highlight", "_test_timeline", "_test_silence", "_test_story_data", "_test_story_goal", "_test_settings", "_test_raw_input", "_test_spawns_out_of_sight", "_test_best_score", "_test_chord_warning"]:
		await _load_level()
		await call(test)
		print(test.trim_prefix("_"))
	print("FAILED: %d" % failures if failures else "all tests passed")
	get_tree().quit(1 if failures else 0)


func _load_level() -> void:
	if level:
		level.free()
	Menu.skip_title = true
	level = LEVEL.instantiate()
	add_child(level)
	player = get_tree().get_first_node_in_group("players")
	player.get_node("Path2D").stop()
	await get_tree().physics_frame


func _check(condition: bool, what: String) -> void:
	if not condition:
		failures += 1
		printerr("  failed: ", what)


func _notes(tones: Array) -> Array[Note]:
	var notes: Array[Note] = []
	for t in tones:
		notes.append(Note.new(t))
	return notes


## Out of reach by default, so it can't touch the player during the test.
func _spawn(kind: String, notes: Array[Note] = [], at: Vector2 = Vector2(600, 0)) -> EnemyNote:
	var enemy: EnemyNote = load("res://scenes/enemies/enemy_%s/Enemy%s.tscn" % [kind, kind.capitalize()]).instantiate()
	enemy.position = at
	enemy.speed = 0
	level.add_child(enemy)
	if notes:
		enemy.notes = notes
	return enemy


func _shoot(enemy: EnemyNote, tone: Note.tone) -> void:
	var shot: Area2D = preload("res://scenes/skills/note_shot/NoteShot.tscn").instantiate()
	shot.note = Note.new(tone)
	enemy.note_shot_hit(shot)
	shot.free()


func _test_notes() -> void:
	_check(Note.new(Note.tone.CS).get_display_name() == "C#", "C sharp is written C#")
	_check(Note.new(Note.tone.C2).get_pitch_class() == Note.new(Note.tone.C).get_pitch_class(), "C2 is a C")
	var high_b: Note = Note.new(Note.tone.B)
	high_b.turn_accidental()
	_check(high_b.tone_played == Note.tone.C2, "B sharp is C2")
	for note in Note.tone.values():
		_check(Audio.sounds.has("notes/" + Note.new(note).get_note_tone()), "every note has a sound")


func _test_chords() -> void:
	var T: Dictionary = Note.tone
	_check(Chord.get_chord_name(_notes([T.C, T.E, T.G])) == "C major", "C major")
	_check(Chord.get_chord_name(_notes([T.G, T.C2, T.E])) == "C major", "any order and octave")
	_check(Chord.get_chord_name(_notes([T.A, T.C, T.E])) == "A minor", "A minor")
	_check(Chord.get_chord_name(_notes([T.D, T.FS, T.A])) == "D major", "D major needs F#")
	_check(Chord.get_chord_name(_notes([T.B, T.D, T.F])) == "B diminished", "B diminished")
	_check(Chord.get_chord_name(_notes([T.C, T.D, T.E])) == "", "C D E is no triad")
	_check(Chord.get_chord_name(_notes([T.C, T.E])) == "", "two notes are no triad")
	_check(Chord.can_continue(_notes([T.C, T.E]), Note.new(T.G)), "C E can go on to G")
	_check(not Chord.can_continue(_notes([T.C, T.E]), Note.new(T.D)), "C E can't go on to D")
	_check(not Chord.can_continue(_notes([T.C]), Note.new(T.CS)), "no triad has C and C#")
	_check(not Chord.can_continue(_notes([T.C, T.E, T.G]), Note.new(T.B)), "a full chord takes no more notes")
	for i in 50:
		var triad: Array[Note] = Chord.random_triad(Note.NOTE_NATURAL_TONES)
		_check(Chord.get_chord_name(triad) != "" and triad.all(func(n: Note) -> bool: return n.is_natural()), "random natural triad")


func _test_note_enemy() -> void:
	var enemy: EnemyNote = _spawn("note", _notes([Note.tone.C]))
	player.stats.combo = 4
	_shoot(enemy, Note.tone.D)
	_check(not enemy.is_queued_for_deletion() and player.stats.combo == 0, "a wrong note only breaks the combo")
	_shoot(enemy, Note.tone.C)
	_check(enemy.is_queued_for_deletion() and player.stats.combo == 1, "the right note kills")
	_check(player.stats.score == 110, "100 points, times 1.1 for a combo of 1")


func _test_triad() -> void:
	var T: Dictionary = Note.tone
	var enemy: EnemyNote = _spawn("triad", _notes([T.C, T.E, T.G]))
	_shoot(enemy, T.G)
	_shoot(enemy, T.C)
	_check(enemy.notes.size() == 1 and not enemy.is_queued_for_deletion(), "two of three notes don't kill a triad")
	_shoot(enemy, T.E)
	_check(enemy.is_queued_for_deletion(), "all three notes in any order do")


func _test_tremolo() -> void:
	var enemy: EnemyNote = _spawn("tremolo")
	var tone: Note.tone = enemy.notes[0].tone_played
	_shoot(enemy, tone)
	_shoot(enemy, tone)
	_check(enemy.notes.size() == 1, "a tremolo takes several hits")
	enemy._process(enemy.RECOVER_SECONDS + 0.1)
	_check(enemy.notes.size() == 2, "and recovers when left alone")
	_shoot(enemy, tone)
	_shoot(enemy, tone)
	_check(enemy.is_queued_for_deletion(), "but not when hit in a row")


func _test_crescendo() -> void:
	var enemy: EnemyNote = _spawn("crescendo")
	for i in 10:
		enemy._process(enemy.SECONDS_PER_STEP + 0.1)
	_check(enemy.notes.size() == enemy.DYNAMICS.size(), "a crescendo grows up to its limit")
	_check(enemy.damage == enemy.LOUD_DAMAGE, "and hits harder when loud")
	_shoot(enemy, enemy.notes[0].tone_played)
	_check(enemy.notes.size() == enemy.DYNAMICS.size() - 1, "a hit makes it quieter")


func _test_rest() -> void:
	var enemy: EnemyNote = _spawn("rest", [], Vector2(400, 0))
	_shoot(enemy, Note.tone.C)
	_check(not enemy.is_queued_for_deletion(), "notes don't hurt a rest")
	enemy._process(enemy.SILENCE_SECONDS * 0.9)
	player.note_played.emit(Note.new(Note.tone.C))
	enemy._process(enemy.SILENCE_SECONDS * 0.9)
	_check(not enemy.is_queued_for_deletion(), "playing starts the silence over")
	enemy._process(enemy.SILENCE_SECONDS * 0.2)
	_check(enemy.is_queued_for_deletion(), "enough silence kills it")
	var far: EnemyNote = _spawn("rest", [], Vector2(enemy.HEARING_DISTANCE + 100, 0))
	far._process(enemy.SILENCE_SECONDS * 2.0)
	_check(not far.is_queued_for_deletion(), "but only close to the player")


func _test_chord_attack() -> void:
	var T: Dictionary = Note.tone
	var triad: EnemyNote = _spawn("triad", _notes([T.C, T.E, T.G]))
	var octave: EnemyNote = _spawn("note", _notes([T.C2]), Vector2(0, 500))
	var other: EnemyNote = _spawn("note", _notes([T.D]), Vector2(-600, 0))
	player._open_chord()
	_check(not player.chord_open, "a chord needs a full meter")
	for i in PlayerStats.NOTES_PER_CHORD:
		player.stats.add_right_note()
	player._open_chord()
	_check(player.chord_open and Engine.time_scale < 1.0, "choosing a chord slows time")
	for t in [T.C, T.C2, T.E, T.G]:
		player._add_chord_note(Note.new(t))
	_check(not player.chord_open and Engine.time_scale == 1.0 and player.stats.chord_charge == 0.0, "three different notes play it")
	await get_tree().create_timer(1.2).timeout
	_check(not is_instance_valid(triad), "a triad falls to its chord")
	_check(not is_instance_valid(octave), "so does a matching note in another octave")
	_check(is_instance_valid(other) and other.position.x < -600.0, "other notes are only pushed away")


func _test_shot_hits_once() -> void:
	var first: EnemyNote = _spawn("note", _notes([Note.tone.C]), Vector2(300, -30))
	var second: EnemyNote = _spawn("note", _notes([Note.tone.C]), Vector2(300, 30))
	var shot: Area2D = Player.NOTE_SHOT_SCENE.instantiate()
	shot.note = Note.new(Note.tone.C)
	shot.direction = Vector2.RIGHT
	level.add_child(shot)
	await get_tree().create_timer(0.5).timeout
	_check(is_instance_valid(first) != is_instance_valid(second), "one shot kills only one enemy")


func _test_damage_and_death() -> void:
	player.take_damage()
	player.take_damage()
	_check(player.stats.health == player.stats.base_health - 1, "a hit gives a moment of safety")
	player.invincibility_node.stop()
	var deaths: Array[bool] = []
	player.died.connect(func() -> void: deaths.append(true))
	player.take_damage(999)
	player.invincibility_node.stop()
	player.take_damage()
	_check(player.stats.health == 0 and deaths.size() == 1, "the player dies exactly once")


func _test_restart_while_choosing() -> void:
	player.stats.chord_charge = 1.0
	player._open_chord()
	await _load_level()
	_check(Engine.time_scale == 1.0, "a new run never starts in slow motion")


func _test_spawner() -> void:
	var generator: Path2D = player.get_node("Path2D")
	var timer: Timer = generator.enemy_generator_timer_node
	timer.start(3.0)
	generator._physics_process(0.1)
	_check(timer.time_left <= generator.SHORTEST_WAIT, "the field never stays empty")
	_spawn("note")
	timer.start(3.0)
	generator._physics_process(0.1)
	_check(timer.time_left > generator.SHORTEST_WAIT, "at first a single enemy is enough")
	generator._physics_process(generator.SECONDS_PER_EXTRA_ENEMY)
	_check(timer.time_left <= generator.SHORTEST_WAIT, "but not later on")
	timer.stop()


func _test_menu_highlight() -> void:
	var menu: CanvasLayer = level.get_node("Menu")
	menu._open(Menu.screen.TITLE)
	var quit: Button = menu.get_node("Main/List/Buttons/Quit")
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	quit.gui_input.emit(motion)
	_check(not quit.has_focus(), "a mouse at rest leaves the highlight alone")
	motion.relative = Vector2.ONE
	quit.gui_input.emit(motion)
	_check(quit.has_focus(), "a moving one takes it along")


func _test_timeline() -> void:
	var generator: Path2D = player.get_node("Path2D")
	generator._physics_process(0.0)
	generator.elapsed = 0.0
	for i in 12:
		generator._generate_enemy()
	for enemy in get_tree().get_nodes_in_group("enemies"):
		_check(enemy.notes[0].tone_played in [Note.tone.C, Note.tone.D, Note.tone.E], "a run starts with C, D and E only")
	for i in generator.TIMELINE.size():
		generator._physics_process(1000.0)
	while generator.waiting or generator.next_triad:
		generator._generate_enemy()
	var all: Array = generator.tones.duplicate()
	all.sort()
	_check(all == Note.tone.values(), "and ends with every note")
	_check(generator.kinds.size() == 5, "and every kind of enemy")


func _test_silence() -> void:
	var enemy: EnemyNote = _spawn("silence")
	_shoot(enemy, enemy.notes[1].tone_played)
	_check(enemy.notes.size() == Story.SONG[0].size(), "the song has to be played in order")
	for tones in Story.SONG:
		for tone in tones:
			_shoot(enemy, tone)
	_check(enemy.is_final() and not enemy.is_queued_for_deletion(), "after the song only a chord is left")
	_shoot(enemy, Note.tone.A)
	enemy.chord_hit(_notes([Note.tone.C, Note.tone.E, Note.tone.G]))
	_check(not enemy.is_queued_for_deletion(), "and it has to be the right one")
	enemy.chord_hit(_notes([Note.tone.E, Note.tone.C2, Note.tone.A]))
	_check(enemy.is_queued_for_deletion(), "in any order")


func _test_story_data() -> void:
	var generator: Path2D = player.get_node("Path2D")
	for data in Story.CHAPTERS:
		var kinds: Array = data.kinds.keys() + [data.get("new", {}).get("kind", "note"), data.get("target", "note")]
		_check(kinds.all(func(kind: String) -> bool: return kind in generator.SCENES), data.title + " only uses known enemies")
	_check(Story.CHAPTERS[-1].amount == Story.SONG.size() + 1, "the last chapter asks for every phrase and the chord")


func _test_story_goal() -> void:
	var director: Node = level.get_node("Director")
	director._follow_goal(Story.CHAPTERS[4])
	var generator: Path2D = player.get_node("Path2D")
	generator.spawn("note", [Note.tone.C], Vector2(500, 0))._die(Color.WHITE)
	_check(director.progress == 0.0, "only the kind that is asked for counts")
	generator.spawn("rest", [], Vector2(500, 0))._die(Color.WHITE)
	_check(director.progress == 1.0, "and every one of those does")


func _test_settings() -> void:
	var kept: String = Settings.config.encode_to_text()
	Settings.config.set_value(Settings.SECTION, "difficulty", "hard")
	_check(Settings.get_value("difficulty") == Settings.defaults["difficulty"], "a setting of the wrong type falls back to its default")
	var glow: WorldEnvironment = level.get_node("WorldEnvironment")
	for graphics in Settings.graphics_level.values():
		Settings.config.set_value(Settings.SECTION, "graphics", graphics)
		get_tree().call_group("graphics", "apply_graphics")
		_check((glow.environment != null) == (graphics == Settings.graphics_level.HIGH), "only the highest level glows")
	Settings.config.clear()
	Settings.config.parse(kept)


func _test_raw_input() -> void:
	Settings.config.set_value(Settings.SECTION, "raw_input", true)
	Settings.config.set_value(Settings.SECTION, "sensitivity", 2.0)
	Pointer.set_aiming(true)
	Pointer.crosshair.position = Vector2(20, 20)
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.relative = Vector2(5, 3)
	Pointer._input(motion)
	_check(Pointer.get_screen_position() == Vector2(30, 26), "raw movement is multiplied by the sensitivity")
	motion.relative = Vector2(-100, 0)
	Pointer._input(motion)
	_check(Pointer.get_screen_position().x == 0.0, "and stops at the edge of the screen")
	Pointer.set_aiming(false)
	Settings.config.set_value(Settings.SECTION, "raw_input", false)
	Settings.config.set_value(Settings.SECTION, "sensitivity", 1.0)
	Pointer.set_aiming(true)
	_check(not Pointer.visible, "without raw input the desktop's cursor is used")


func _test_spawns_out_of_sight() -> void:
	var generator: Path2D = player.get_node("Path2D")
	var camera: Camera2D = player.camera_node
	for place in [Vector2.ZERO, Vector2(1500, 0), Vector2(1500, 900), Vector2(-1500, -900)]:
		player.global_position = place
		camera.reset_smoothing()
		camera.force_update_scroll()
		var view: Rect2 = Rect2(camera.get_screen_center_position() - camera.get_viewport_rect().size / 2.0, camera.get_viewport_rect().size)
		var seen: int = range(200).filter(func(_i: int) -> bool: return view.has_point(generator._pick_position())).size()
		_check(seen == 0, "enemies come from out of sight at %s, %d of 200 did not" % [place, seen])


func _test_best_score() -> void:
	var kept: String = Settings.config.encode_to_text()
	var menu: CanvasLayer = level.get_node("Menu")
	var key: String = menu._get_best_key()
	Settings.config.set_value(Settings.SECTION, key, 50)
	player.stats.score = 100
	_check(menu._save_best() and Settings.get_value(key) == 100, "a record is saved")
	player.stats.score = 70
	_check(not menu._save_best() and Settings.get_value(key) == 100, "a lower score doesn't replace it")
	Settings.config.clear()
	Settings.config.parse(kept)
	Settings.config.save(Settings.PATH)


func _test_chord_warning() -> void:
	var T: Dictionary = Note.tone
	var generator: Path2D = player.get_node("Path2D")
	generator.kinds = {"triad": 1.0}
	generator.tones = [T.C, T.E, T.G]
	generator._generate_enemy()
	_check(generator._count_enemies() == 0, "a new chord is named before its triad comes")
	generator._physics_process(0.0)
	_check(generator.enemy_generator_timer_node.time_left > generator.SHORTEST_WAIT, "an empty field doesn't cut the warning short")
	generator._generate_enemy()
	var enemy: EnemyNote = get_tree().get_first_node_in_group("enemies")
	_check(enemy.chord_name == "C MAJOR" and enemy.notes.size() == 3, "then exactly that chord comes")
	generator._generate_enemy()
	_check(generator._count_enemies() == 2, "a chord that is known comes at once")
	generator.stop()
