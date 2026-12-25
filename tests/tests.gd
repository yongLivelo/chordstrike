extends Node
## Checks the rules of the game in the real level. Exits with 1 if anything fails.
##     godot --headless res://tests/Tests.tscn

const LEVEL: PackedScene = preload("res://scenes/levels/level_test/LevelTest.tscn")
const Menu = preload("res://scenes/ui/menu/menu.gd")
const Director = preload("res://scenes/story/director.gd")

var failures: int = 0
var level: Node
var player: Player
var reports: Reports = Reports.new()


## Without this, a script error would only end its test early, and the test would still pass.
class Reports extends Logger:
	var count: int = 0

	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String, _editor_notify: bool, _error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		count += 1


func _ready() -> void:
	OS.add_logger(reports)
	var own_path: String = Settings.path
	var own_settings: String = FileAccess.get_file_as_string(own_path)
	Settings.path = "user://test_settings.cfg"
	for test in ["_test_notes", "_test_chords", "_test_note_enemy", "_test_triad", "_test_tremolo", "_test_crescendo", "_test_rest", "_test_chord_attack", "_test_shot_hits_once", "_test_damage_and_death", "_test_restart_while_choosing", "_test_spawner", "_test_menu_highlight", "_test_timeline", "_test_silence", "_test_story_data", "_test_story_goal", "_test_story_progress", "_test_chord_lesson", "_test_settings", "_test_raw_input", "_test_spawns_out_of_sight", "_test_best_score", "_test_chord_warning", "_test_key_lights", "_test_multiplier"]:
		await _load_level()
		await call(test)
		_check(reports.count == 0, "%d errors or warnings from the engine" % reports.count)
		reports.count = 0
		print(test.trim_prefix("_"))
	_check(FileAccess.get_file_as_string(own_path) == own_settings, "the player's own settings are left alone")
	DirAccess.remove_absolute(Settings.path)
	print("FAILED: %d" % failures if failures else "all tests passed")
	get_tree().quit(1 if failures else 0)


func _load_level() -> void:
	if level:
		level.free()
	Settings.config = ConfigFile.new()
	Settings.config.save(Settings.path)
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
	player.stats.score = 0
	player.stats.combo = 12
	_shoot(_spawn("note", _notes([Note.tone.C])), Note.tone.C)
	_check(player.stats.score == 230, "and times 2.3 for 13, without losing a point to rounding")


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
	player.queued_note = Note.new(Note.tone.C)
	player.take_damage(999)
	player._on_cooldown_timeout()
	_check(player.stats.notes_played == 0, "a note that was waiting is not played after death")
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
	menu.chapter_list_node.get_child(-1).gui_input.emit(motion)
	_check(quit.has_focus(), "but not onto a locked chapter")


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
	var hints: Array[String] = []
	while generator.waiting or generator.next_triad:
		generator._generate_enemy()
		hints.append(level.get_node("Hud").banner_hint_node.text)
	var all: Array = generator.tones.duplicate()
	all.sort()
	_check(all == Note.tone.values(), "and ends with every note")
	_check(generator.kinds.size() == 5, "and every kind of enemy")
	for enemy in get_tree().get_nodes_in_group("enemies"):
		_check(enemy.display_name == "NOTE" or enemy.hint in hints, "the first %s comes with its hint" % enemy.display_name)


func _test_silence() -> void:
	var enemy: EnemyNote = _spawn("silence")
	_shoot(enemy, enemy.notes[1].tone_played)
	_check(enemy.notes.size() == Story.SONG[0].size(), "the song has to be played in order")
	for tones in Story.SONG:
		for tone in tones:
			_shoot(enemy, tone)
	_check(enemy.is_final() and not enemy.is_queued_for_deletion(), "after the song only a chord is left")
	_check(enemy.push_velocity == Vector2.ZERO, "and it is not thrown out of the reach of that chord")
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


func _test_story_progress() -> void:
	var director: Node = level.get_node("Director")
	var finished_at_once: Dictionary = Story.CHAPTERS[0].merged({"intro": [], "amount": 0}, true)
	director._play_chapter(finished_at_once)
	var other_window: ConfigFile = ConfigFile.new()
	other_window.set_value(Settings.SECTION, "story_chapter", 4)
	other_window.save(Settings.path)
	director.ticked.emit(3.0)
	_check(Settings.get_value("story_chapter") == 4, "finishing an early chapter keeps the progress of another window")
	Settings.config.set_value(Settings.SECTION, "story_chapter", 0)
	Settings.config.save(Settings.path)
	director._play_chapter(finished_at_once)
	director.ticked.emit(3.0)
	_check(Settings.get_value("story_chapter") == 1, "and is saved when it is the furthest")


func _test_chord_lesson() -> void:
	var director: Node = level.get_node("Director")
	for place in [Vector2.ZERO, Vector2(1100, 0), Vector2(-1300, -400), Arena.HALF_SIZE, -Arena.HALF_SIZE]:
		player.position = place
		director._teach_chord()
		director.ticked.emit(1.0)
		var triads: Array = get_tree().get_nodes_in_group("enemies")
		_check(triads.size() == 3, "the chord lesson has three triads")
		for i in triads.size():
			for j in i:
				_check(triads[i].position.distance_to(triads[j].position) > 130.0, "with the ship at %s they don't start inside each other" % place)
		get_tree().call_group("enemies", "free")
		director.ticked.emit(1.0)


func _test_settings() -> void:
	Settings.config.set_value(Settings.SECTION, "difficulty", "hard")
	_check(Settings.get_value("difficulty") == Settings.defaults["difficulty"], "a setting of the wrong type falls back to its default")
	var glow: WorldEnvironment = level.get_node("WorldEnvironment")
	for graphics in Settings.graphics_level.values():
		Settings.config.set_value(Settings.SECTION, "graphics", graphics)
		get_tree().call_group("graphics", "apply_graphics")
		_check((glow.environment != null) == (graphics == Settings.graphics_level.HIGH), "only the highest level glows")
	var damaged: FileAccess = FileAccess.open(Settings.path, FileAccess.WRITE)
	damaged.store_string("[settings]\nmusic_volume=loud\nstory_chapter=8\n")
	damaged.close()
	Settings._ready()
	Settings.set_value("key_hints", false)
	_check("story_chapter=8" in FileAccess.get_file_as_string(Settings.path + ".broken"), "a damaged file is kept before a save replaces it")
	DirAccess.remove_absolute(Settings.path + ".broken")
	# The engine reports the damage, as it should.
	reports.count = 0
	var saved: String = FileAccess.get_file_as_string(Settings.path)
	# With a folder in its place, the new file can't be written, as on a full disk.
	DirAccess.make_dir_absolute(Settings.path + ".new")
	Settings.set_value("story_chapter", 1)
	_check(FileAccess.get_file_as_string(Settings.path) == saved and reports.count == 1, "a save that fails leaves the old file whole and says so")
	DirAccess.remove_absolute(Settings.path + ".new")
	reports.count = 0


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
	var menu: CanvasLayer = level.get_node("Menu")
	var key: String = menu._get_best_key()
	Settings.config.set_value(Settings.SECTION, key, 50)
	player.stats.score = 100
	_check(menu._save_best() and Settings.get_value(key) == 100, "a record is saved")
	player.stats.score = 70
	_check(not menu._save_best() and Settings.get_value(key) == 100, "a lower score doesn't replace it")
	player.stats.score = 150
	menu.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	_check(Settings.get_value(key) == 150, "closing the window saves a record too")
	player.stats.score = 160
	menu.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(Settings.get_value(key) == 160, "so does going to another window, where Ctrl+C can end the game at once")
	menu._close()
	player.take_damage(999)
	await get_tree().create_timer(menu.GAME_OVER_DELAY + 0.1, true, false, true).timeout
	_check("NEW BEST!" in menu.results_node.text, "a record that was saved on the way is still announced")
	player.stats.score = 170
	menu._on_player_died()
	_check(Settings.get_value(key) == 170, "and dying saves it before the game over screen comes")
	var other_window: ConfigFile = ConfigFile.new()
	other_window.load(Settings.path)
	other_window.set_value(Settings.SECTION, key, 500)
	other_window.save(Settings.path)
	player.stats.score = 200
	_check(not menu._save_best() and Settings.get_value(key) == 500, "a better one from another window stays")
	other_window.set_value(Settings.SECTION, "story_chapter", 3)
	other_window.save(Settings.path)
	Settings.set_value("music_volume", 0.5)
	_check(Settings.get_value("story_chapter") == 3, "and so does everything else it saved")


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


func _test_key_lights() -> void:
	var keys: NoteKeys = level.get_node("Hud").note_keys_node
	var lit: Callable = func(note: Note) -> Array:
		keys.glow.fill(0.0)
		keys.light_up(note)
		return range(keys.glow.size()).filter(func(i: int) -> bool: return keys.glow[i] > 0.0)
	_check(lit.call(Note.new(Note.tone.GS)) == [4], "a sharp lights the key below it, also when the story plays it")
	var shift_and_e: Note = Note.new(Note.tone.E)
	shift_and_e.turn_accidental()
	_check(lit.call(shift_and_e) == [2], "Shift and E play an F too, and light only E")
	Input.action_press("shift")
	_check(lit.call(Note.new(Note.tone.F)) == [3], "an F that was waiting lights its own key even if Shift is already down")
	Input.action_release("shift")


func _test_multiplier() -> void:
	for which in Director.mode.values():
		Director.current_mode = which
		await _load_level()
		player.stats.combo = 5
		var hud: CanvasLayer = level.get_node("Hud")
		_check(hud.combo_node.visible, "every mode shows the combo")
		_check(hud.multiplier_node.visible == (which != Director.mode.STORY), "but the story has no score for it to multiply")
	Director.current_mode = Director.mode.ENDLESS
