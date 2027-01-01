extends Node
## Checks the rules of the game in the real level. Exits with 1 if anything fails.
##     godot --headless --fixed-fps 60 res://tests/Tests.tscn -- [part/parts]
## With "2/4" it runs the second quarter of them, so that four processes can share the work.

const LEVEL: PackedScene = preload("res://scenes/levels/level_test/LevelTest.tscn")
const Menu = preload("res://scenes/ui/menu/menu.gd")
const Director = preload("res://scenes/story/director.gd")
const Bosses = preload("res://scenes/story/bosses.gd")
const EnemyPiece = preload("res://scenes/enemies/enemy_piece/enemy_piece.gd")
const Hazard = preload("res://scenes/enemies/enemy_piece/hazard.gd")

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
	Settings.path = "user://test_settings_%d.cfg" % OS.get_process_id()
	Audio.counts_beats = false
	# Without a display the window is a tiny square.
	get_window().size = Vector2i(1920, 1080)
	var tests: Array = ["_test_notes", "_test_chords", "_test_note_enemy", "_test_triad", "_test_tremolo", "_test_crescendo", "_test_rest", "_test_chord_attack", "_test_shot_hits_once", "_test_damage_and_death", "_test_restart_while_choosing", "_test_spawner", "_test_menu_highlight", "_test_timeline", "_test_silence", "_test_story_data", "_test_story_goal", "_test_story_progress", "_test_chord_lesson", "_test_settings", "_test_raw_input", "_test_spawns_out_of_sight", "_test_best_score", "_test_practice", "_test_practice_chords", "_test_held_banner", "_test_practice_in_story", "_test_practice_in_tutorial", "_test_kiting_lesson", "_test_key_lights", "_test_multiplier", "_test_target", "_test_target_stays", "_test_target_light", "_test_target_shot", "_test_target_gone", "_test_camera_lean", "_test_shot_stops_ship", "_test_waiting_note", "_test_push", "_test_kiting", "_test_horde", "_test_minimap", "_test_move_marker", "_test_shot_curves", "_test_free_camera", "_test_keys", "_test_flash", "_test_spread", "_test_stages", "_test_chapter_transition", "_test_boss_data", "_test_boss_fights", "_test_boss_struck_early", "_test_boss_dashes", "_test_boss_ring", "_test_hazards", "_test_boss_mode", "_test_endless_boss", "_test_upgrades", "_test_card_picker", "_test_half", "_test_trill", "_test_conductor", "_test_on_beat", "_test_ranks", "_test_concert", "_test_remixes", "_test_songs", "_test_new_best", "_test_damaged_ranks", "_test_menu_panels", "_test_pause_text", "_test_combo_words", "_test_difficulty_is_kept", "_test_retry_skips_intro", "_test_lessons", "_test_title_lines", "_test_rank_title", "_test_brightness", "_test_chain", "_test_burst_light", "_test_killer", "_test_combo_pitch", "_test_boss_comes_into_view", "_test_boss_breath", "_test_boss_orb_warning", "_test_boss_kills", "_test_boss_beside_wall", "_test_boss_lets_go", "_test_crescendo_killed_growing", "_test_nothing_counts_after_death", "_test_nothing_overlaps", "_test_seen_in_the_dark", "_test_no_click_on_pause", "_test_rule_home", "_test_rule_home_scatters", "_test_rule_heart", "_test_rule_answer", "_test_rule_breath", "_test_rule_between", "_test_rule_halves", "_test_rule_tempo", "_test_rule_storm", "_test_rules_end", "_test_duets", "_test_rubato", "_test_other_duets", "_test_goals", "_test_run_story", "_test_boss_music", "_test_boss_music_follows", "_test_boss_waits_for_beat", "_test_boss_turns", "_test_second_attacks", "_test_curved_ways", "_test_second_voice", "_test_dialog_click", "_test_first_menu", "_test_game_over_help", "_test_boss_named_once", "_test_lost_health", "_test_sforzando", "_test_rubato_hits", "_test_last_ones", "_test_breath_after_death", "_test_friend_after_end", "_test_strike_counts_once", "_test_halves_gone"]
	var part: PackedStringArray = (OS.get_cmdline_user_args() + PackedStringArray(["1/1"]))[0].split("/")
	for i in range(int(part[0]) - 1, tests.size(), int(part[1])):
		var test: String = tests[i]
		await _load_level()
		await call(test)
		_check(reports.count == 0, "%d errors or warnings from the engine" % reports.count)
		reports.count = 0
		print(test.trim_prefix("_"))
	_check(FileAccess.get_file_as_string(own_path) == own_settings, "the player's own settings are left alone")
	DirAccess.remove_absolute(Settings.path)
	print("FAILED: %d" % failures if failures else "all tests passed")
	get_tree().quit(1 if failures else 0)


## Like the menu does it for a new run.
func _load_level() -> void:
	Director.EnemyGenerator.known_chords.clear()
	await _load_level_again()


## Like the story does it for the next chapter.
func _load_level_again() -> void:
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


## Moves the mouse there, like the player's hand would, and lets the game see it.
func _point_at(place: Vector2) -> void:
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = get_viewport().get_canvas_transform() * place
	motion.global_position = motion.position
	Input.parse_input_event(motion)
	Input.flush_buffered_events()
	await get_tree().process_frame
	await get_tree().process_frame


## Presses and lets go of the key for a natural note.
func _press(tone: Note.tone) -> void:
	for pressed in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = InputMap.action_get_events("shoot-" + Note.new(tone).get_note_tone())[0].physical_keycode
		event.pressed = pressed
		Input.parse_input_event(event)
	Input.flush_buffered_events()


func _hold_mouse(pressed: bool, button: MouseButton = MOUSE_BUTTON_RIGHT) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = button
	event.pressed = pressed
	event.position = get_viewport().get_mouse_position()
	event.global_position = event.position
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _seconds(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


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
	generator.next_step = generator.TIMELINE.size()
	generator.waiting.clear()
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
	generator.start_endless()
	var hints: Array[String] = []
	while generator.next_step < generator.TIMELINE.size() or generator.waiting or generator.is_practising:
		if not generator.is_practising and generator.waiting.is_empty():
			generator.elapsed = generator.TIMELINE[generator.next_step].from
		for enemy in _next_in(generator):
			if generator.boss:
				_check(enemy == generator.boss and enemy.song.size() == generator.BOSS_PHRASES, "a boss comes alone, with the start of its piece")
				generator.boss = null
				enemy.free()
				continue
			hints.append(level.get_node("Hud").banner_hint_node.text)
			_check(enemy.display_name in ["NOTE", "TRIAD"] or enemy.hint in hints, "the first %s comes with its hint" % enemy.display_name)
			enemy.free()
		generator._physics_process(0.0)
	var all: Array = generator.tones.duplicate()
	all.sort()
	_check(all == Note.tone.values(), "a run ends with every note")
	_check(generator.kinds.size() == 8, "and every kind of enemy")
	generator.stop()


func _test_silence() -> void:
	EnemyPiece.piece = Story.SILENCE
	var enemy: EnemyNote = _spawn("piece")
	enemy.set_process(false)
	enemy.is_called = true
	_shoot(enemy, enemy.notes[1].tone_played)
	_check(enemy.notes.size() == Story.SONG[0].size(), "the song has to be played in order")
	for tones in Story.SONG:
		# The throw after a phrase is over long before the next one is played.
		enemy.push_velocity = Vector2.ZERO
		enemy.is_called = true
		for tone in tones:
			_shoot(enemy, tone)
	_check(enemy.is_final() and not enemy.is_queued_for_deletion(), "after the song only a chord is left")
	_check(enemy.push_velocity.length() <= enemy.hit_push, "and it is not thrown out of the reach of that chord")
	_shoot(enemy, Note.tone.A)
	enemy.chord_hit(_notes([Note.tone.C, Note.tone.E, Note.tone.G]))
	_check(not enemy.is_queued_for_deletion(), "and it has to be the right one")
	enemy.chord_hit(_notes([Note.tone.E, Note.tone.C2, Note.tone.A]))
	_check(enemy.is_queued_for_deletion(), "in any order")
	EnemyPiece.piece = Bosses.LIST[0]


func _test_story_data() -> void:
	var generator: Path2D = player.get_node("Path2D")
	for data in Story.CHAPTERS:
		var kinds: Array = data.kinds.keys() + [data.get("target", "note")] + data.get("new", []).map(func(step: Dictionary) -> String: return step.get("kind", "note"))
		_check(kinds.all(func(kind: String) -> bool: return kind in generator.SCENES), data.title + " only uses known enemies")
	_check(Story.CHAPTERS[-1].amount == Story.SONG.size() + 1, "the last chapter asks for every phrase and the chord")
	_check(level.get_node("Menu").chapter_list_node.get_child_count() == Story.CHAPTERS.size(), "every chapter has its button")


func _test_story_goal() -> void:
	var director: Node = level.get_node("Director")
	director._follow_goal(Story.CHAPTERS[4])
	var generator: Path2D = player.get_node("Path2D")
	generator.spawn("note", [Note.tone.C], Vector2(500, 0))._die(Color.WHITE)
	_check(director.progress == 0.0, "only the kind that is asked for counts")
	generator.spawn("rest", [], Vector2(500, 0))._die(Color.WHITE)
	_check(director.progress == 1.0, "and every one of those does")
	director.progress = 0.0
	director._follow_goal(Story.CHAPTERS[8])
	director.ticked.emit(1.0)
	player.stats.health = 0
	director.ticked.emit(1.0)
	_check(director.progress == 1.0, "and the dead don't survive any longer")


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
	_check(Settings.get_value("story_ranks") == {Story.CHAPTERS[0].title: "S"}, "with its rank")
	director._save_rank("story_ranks", Story.CHAPTERS[0].title, 9)
	_check(Settings.get_value("story_ranks") == {Story.CHAPTERS[0].title: "S"}, "which a worse one doesn't replace")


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
		var seen: int = range(200).filter(func(_i: int) -> bool:
			generator.side = -1.0
			return view.has_point(generator._pick_position())).size()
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


## Lets the generator go on until the next thing comes.
func _next_in(generator: Path2D) -> Array:
	generator._physics_process(0.0)
	if not generator.is_practising:
		var stage: int = generator.stage
		generator._on_timer_timeout()
		var picker: Control = level.get_node("Hud").card_picker_node
		if picker.visible:
			picker.hide()
			picker.picked.emit("encore")
		if generator.stage != stage:
			# The flight to a new stage comes first.
			generator.set_physics_process(true)
			generator._on_timer_timeout()
	return get_tree().get_nodes_in_group("enemies")


func _test_practice() -> void:
	var T: Dictionary = Note.tone
	var generator: Path2D = player.get_node("Path2D")
	var hud: CanvasLayer = level.get_node("Hud")
	generator.start_endless()
	for tone in [T.C, T.D, T.E]:
		var enemies: Array = _next_in(generator)
		_check(enemies.size() == 1 and enemies[0].notes[0].tone_played == tone, "a run starts with its first notes, one at a time")
		_check(enemies[0].speed == generator.PRACTICE_SPEED, "slowly")
		_check("Q  W  E" in hud.banner_hint_node.text, "and the banner tells their keys")
		generator._on_timer_timeout()
		generator._physics_process(30.0)
		_check(generator._count_enemies() == 1 and generator.elapsed == 0.0, "nothing else comes meanwhile")
		player.invincibility_node.stop()
		player.take_damage()
		_check(player.stats.health == player.stats.base_health, "and nothing can be lost")
		await _seconds(0.3)
		_check(hud.banner_node.modulate.a > 0.9, "the name stays readable")
		enemies[0].free()
	generator._physics_process(0.0)
	_check(not generator.is_practising and not player.unbreakable, "after the last one it counts again")
	_check(_next_in(generator).size() == generator.GROUP_SIZE, "and the horde comes")
	_check(generator.enemy_generator_timer_node.time_left > 0.0, "and goes on coming")

	generator.elapsed = 19.9
	generator._physics_process(1.0)
	generator._on_timer_timeout()
	_check(generator._count_enemies() == generator.GROUP_SIZE and not generator.is_practising, "for something new the horde holds back until the field is empty")
	generator._physics_process(generator.LONGEST_HOLD)
	generator._on_timer_timeout()
	_check(generator._count_enemies() > generator.GROUP_SIZE, "but not for ever: running away from the last ones doesn't stop it")
	get_tree().call_group("enemies", "free")
	_check(_next_in(generator)[0].notes[0].tone_played == T.F, "the practice comes as soon as they are gone")
	generator.stop()
	_check(not generator.is_practising and not player.unbreakable, "a chapter that ends in the middle of it ends it too")


func _test_practice_chords() -> void:
	var T: Dictionary = Note.tone
	var generator: Path2D = player.get_node("Path2D")
	generator.is_endless = false
	generator.kinds = {"triad": 1.0}
	generator.tones = [T.C, T.E, T.G, T.B]
	generator.start()
	var names: Array[String] = []
	for i in 3:
		var enemies: Array = _next_in(generator)
		_check(enemies.size() == 1, "chords are practised one at a time")
		names.append(enemies[0].chord_name)
		_check(level.get_node("Hud").banner_title_node.text == names[0], "with the name on the screen")
		enemies[0].free()
	_check(names[0] == names[1] and names[1] == names[2], "three times the same for the first one")
	for i in 5:
		for enemy in _next_in(generator):
			_check(not generator.is_practising and enemy.chord_name == names[0], "the horde only brings chords that were practised")
			enemy.free()
	generator._physics_process(generator.SECONDS_PER_CHORD)
	var second: Array[String] = []
	for i in 2:
		var enemy: EnemyNote = _next_in(generator)[0]
		_check(generator.is_practising, "later another chord is practised")
		second.append(enemy.chord_name)
		enemy.free()
	_check(second[0] == second[1] and second[0] != names[0], "twice, and never one that is known")
	generator._physics_process(0.0)
	generator._physics_process(generator.SECONDS_PER_CHORD)
	_check(generator.waiting.is_empty(), "with every chord known there is nothing left to practise")
	generator.stop()
	await _load_level_again()
	_check(player.get_node("Path2D").known_chords.size() == 2, "the next chapter still knows them")
	# There is no scene to reload, which the engine reports.
	var scene: Node = get_tree().current_scene
	get_tree().current_scene = null
	level.get_node("Menu")._on_restart_pressed()
	get_tree().current_scene = scene
	reports.count = 0
	_check(player.get_node("Path2D").known_chords.is_empty(), "a new run doesn't")


func _test_held_banner() -> void:
	var hud: CanvasLayer = level.get_node("Hud")
	hud.hold_banner("C MAJOR", "keys")
	player.stats.chord_charge = 1.0
	_check(hud.banner_title_node.text == "C MAJOR", "what is announced meanwhile doesn't cover a held banner")
	await _seconds(5.0)
	_check(hud.banner_title_node.text == "C MAJOR" and hud.banner_node.modulate.a == 1.0, "which stays")
	hud._on_chord_played("")
	_check(hud.banner_title_node.text == "DISSONANCE", "a chord that was struck is answered at once")
	await _seconds(2.6)
	_check(hud.banner_title_node.text == "C MAJOR" and hud.banner_node.modulate.a > 0.9, "and gives the place back")
	hud.hold_banner("")
	_check(hud.banner_title_node.text == "CHORD READY", "then the one that waited is shown")
	await _seconds(4.5)
	_check(hud.banner_node.modulate.a == 0.0, "and goes")


func _test_practice_in_story() -> void:
	var director: Node = level.get_node("Director")
	var generator: Path2D = player.get_node("Path2D")
	for i in Story.CHAPTERS.size():
		await _load_level()
		director = level.get_node("Director")
		generator = player.get_node("Path2D")
		generator.is_endless = false
		director.chapter = i
		director._play_chapter(Story.CHAPTERS[i].merged({"intro": []}, true))
		director.ticked.emit(3.0)
		var practised: int = 0
		while practised < 20 and Story.CHAPTERS[i].goal != "phrases":
			var enemies: Array = _next_in(generator)
			if not generator.is_practising:
				break
			practised += 1
			_check(enemies.size() == 1 and player.unbreakable, "chapter %d practises one at a time" % (i + 1))
			if Story.CHAPTERS[i].goal == "seconds":
				director.ticked.emit(5.0)
				_check(director.progress == 0.0, "and its clock waits")
			enemies[0].free()
		_check(practised == [3, 2, 4, 3, 2, 5, 2, 2, 5, 0][i], "chapter %d has %d to practise" % [i + 1, practised])
	_check(player.unbreakable and generator._count_enemies() == 1, "a boss plays its first phrase alone, and can't win yet")
	var silence: EnemyNote = get_tree().get_first_node_in_group("enemies")
	silence.phrase_played.emit(1)
	_check(not player.unbreakable and not generator.enemy_generator_timer_node.is_stopped(), "after it the others come")
	director.chapter = 0


func _test_practice_in_tutorial() -> void:
	var director: Node = level.get_node("Director")
	var generator: Path2D = player.get_node("Path2D")
	player.unbreakable = true
	var done: Array[bool] = []
	var fight: Callable = func() -> void:
		await director._fight("TRIAD", "", "triad", [[0, 4, 7], [0, 4, 7]])
		done.append(true)
	fight.call()
	director.ticked.emit(1.0)
	for i in 2:
		generator._physics_process(0.0)
		var enemy: EnemyNote = get_tree().get_first_node_in_group("enemies")
		_check(generator._count_enemies() == 1 and enemy.chord_name == "C MAJOR", "the tutorial gives the same chord again")
		enemy.free()
	generator._physics_process(0.0)
	director.ticked.emit(0.1)
	_check(done.size() == 1 and player.unbreakable, "then it goes on, and still nothing can be lost")
	generator._physics_process(5.0)
	_check(generator._count_enemies() == 0 and generator.enemy_generator_timer_node.is_stopped(), "no horde comes there")


func _test_kiting_lesson() -> void:
	var director: Node = level.get_node("Director")
	for place in [Vector2.ZERO, Arena.HALF_SIZE, -Arena.HALF_SIZE]:
		player.position = place
		director._teach_kiting()
		director.ticked.emit(1.0)
		var enemies: Array = get_tree().get_nodes_in_group("enemies")
		_check(enemies.size() == 3, "the last lesson has three at once")
		for enemy in enemies:
			_check(Rect2(-Arena.HALF_SIZE, Arena.HALF_SIZE * 2.0).has_point(enemy.position), "inside the walls with the ship at %s, or it could never end" % place)
		get_tree().call_group("enemies", "free")
		director.ticked.emit(1.0)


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
		_check(hud.multiplier_node.visible == (which in [Director.mode.ENDLESS, Director.mode.TUTORIAL]), "but the story and the bosses have no score for it to multiply")
	Director.current_mode = Director.mode.ENDLESS


func _test_target() -> void:
	var target: Node2D = player.target_node
	var near: EnemyNote = _spawn("note", _notes([Note.tone.C]), Vector2(500, 0))
	var far: EnemyNote = _spawn("note", _notes([Note.tone.D]), Vector2(500, 330))
	await _point_at(Vector2(420, 90))
	_check(target.enemy == near, "the enemy nearest to the cursor is the target")
	await _point_at(Vector2(480, 300))
	_check(target.enemy == far, "moving the mouse to another one switches at once")
	await _point_at(Vector2(-600, 0))
	_check(target.enemy == null, "far from every enemy there is no target")
	var rest: EnemyNote = _spawn("rest", [], Vector2(-600, 0))
	await _point_at(rest.position)
	_check(target.enemy == null, "a rest takes no notes, so it is never one")
	var hidden: EnemyNote = _spawn("note", _notes([Note.tone.E]), Vector2(1040, -400))
	await _point_at(Vector2(950, -400))
	_check(target.enemy == null, "neither is an enemy outside the screen")
	hidden.position.x = 900.0
	await _point_at(Vector2(950, -400))
	_check(target.enemy == hidden, "until it comes into view")


func _test_target_stays() -> void:
	var T: Dictionary = Note.tone
	var target: Node2D = player.target_node
	var left: EnemyNote = _spawn("note", _notes([T.C]), Vector2(300, -200))
	var right: EnemyNote = _spawn("note", _notes([T.D]), Vector2(500, -200))
	await _point_at(Vector2(385, -200))
	_check(target.enemy == left, "the left one is a little nearer")
	var switches: int = 0
	for i in 20:
		await _point_at(Vector2(395 + 10 * (i % 2), -200))
		switches += int(target.enemy != left)
	_check(switches == 0, "between two that are about equally near it doesn't flicker")
	left.free()
	right.free()

	for kind in ["tremolo", "triad"]:
		var enemy: EnemyNote = _spawn(kind, _notes([T.C, T.E, T.G] if kind == "triad" else [T.C, T.C, T.C]), Vector2(400, 200))
		await _point_at(Vector2(400, 200))
		_shoot(enemy, T.C)
		var other: EnemyNote = _spawn("note", _notes([T.D]), Vector2(400, 200))
		enemy.position = Vector2(650, 200)
		await _point_at(Vector2(405, 205))
		_check(target.enemy == enemy, "a %s that is half done stays the target when another enemy gets under a resting mouse" % kind)
		await _point_at(Vector2(300, 100))
		await _point_at(Vector2(400, 200))
		_check(target.enemy == other, "but the player can still turn to that one")
		enemy.free()
		other.free()

	var recovered: EnemyNote = _spawn("tremolo", _notes([T.C, T.C, T.C]), Vector2(400, 200))
	_shoot(recovered, T.C)
	recovered._process(recovered.RECOVER_SECONDS + 0.1)
	_check(not recovered.is_half_done, "a tremolo that has recovered is not half done any more")


func _test_target_light() -> void:
	var target: Node2D = player.target_node
	_check(not target.light_node.visible, "without a target nothing is lit")
	var enemy: EnemyNote = _spawn("note", _notes([Note.tone.C]), Vector2(700, 0))
	await _point_at(enemy.position)
	await _seconds(0.3)
	_check(target.light_node.energy == 1.0 and target.global_position == enemy.position, "the target is lit, so its note can be read far from the ship")
	await _point_at(Vector2(-300, 0))
	enemy.position.y = 80.0
	await _seconds(0.35)
	_check(target.enemy == null, "(the mouse has left it for a step of the ship)")
	_check(target.light_node.energy > 0.7 and target.global_position == enemy.position, "the light stays with it that long, so it doesn't blink with every step")
	enemy.free()
	await _seconds(2.0)
	_check(not target.light_node.visible, "but not for good")


func _test_target_shot() -> void:
	var T: Dictionary = Note.tone
	var enemy: EnemyNote = _spawn("note", _notes([T.C]), Vector2(600, 0))
	var in_the_way: EnemyNote = _spawn("note", _notes([T.D]), Vector2(350, 10))
	await _point_at(Vector2(700, 200))
	player.stats.combo = 3
	_press(T.C)
	await _seconds(0.5)
	_check(not is_instance_valid(enemy), "the shot goes to the target, also with the cursor only near it")
	_check(is_instance_valid(in_the_way) and player.stats.combo == 4, "past everything on its way")

	enemy = _spawn("tremolo", _notes([T.C, T.C, T.C]), Vector2(700, 0))
	await _point_at(Vector2(720, 0))
	_press(T.C)
	for i in 12:
		enemy.position.y -= 20.0
		await get_tree().physics_frame
	await _seconds(0.3)
	_check(enemy.notes.size() == 2, "and it follows a target that swerves")
	await _point_at(enemy.position)
	_press(T.D)
	await _seconds(0.5)
	_check(player.stats.combo == 0 and enemy.notes.size() == 2 and is_instance_valid(in_the_way), "a wrong note counts for the target that is marked")
	enemy.free()

	in_the_way.position = Vector2(0, 300)
	await _point_at(Vector2(-700, 0))
	_press(T.D)
	await _seconds(0.3)
	_check(is_instance_valid(in_the_way), "without a target a shot goes to the cursor")
	in_the_way.position = Vector2(0, -300)
	await _point_at(Vector2(0, -900))
	_check(player.target_node.enemy == null, "(this far from the cursor there is none)")
	_press(T.D)
	await _seconds(0.4)
	_check(not is_instance_valid(in_the_way), "and hits what it meets there")


func _test_target_gone() -> void:
	var T: Dictionary = Note.tone
	var first: EnemyNote = _spawn("note", _notes([T.C]), Vector2(700, 0))
	var second: EnemyNote = _spawn("note", _notes([T.D]), Vector2(700, 160))
	await _point_at(Vector2(700, 20))
	_press(T.C)
	# Played while the first shot is still on its way.
	_press(T.D)
	await _seconds(0.9)
	_check(not is_instance_valid(first) and not is_instance_valid(second) and player.stats.combo == 2, "a note played early goes to the next target")

	first = _spawn("note", _notes([T.C]), Vector2(700, 0))
	second = _spawn("note", _notes([T.D]), Vector2(700, 160))
	await _point_at(Vector2(700, 20))
	await _seconds(0.3)
	_press(T.C)
	_press(T.C)
	await _seconds(0.9)
	_check(not is_instance_valid(first) and is_instance_valid(second), "one too many")
	_check(player.stats.combo == 3, "doesn't count as a wrong note for the next target, which was not marked yet")
	_press(T.C)
	await _seconds(0.5)
	_check(player.stats.combo == 0, "but it does once the marker has closed around that one")
	player.stats.combo = 3
	await _point_at(Vector2(-700, 0))
	await _point_at(Vector2(700, 160))
	_press(T.C)
	await _seconds(0.5)
	_check(player.stats.combo == 0, "and at once for an enemy the mouse was moved to")


func _test_camera_lean() -> void:
	var camera: Camera2D = player.camera_node
	await _seconds(0.3)
	_check(camera.position.length() < 1.0, "without a target the camera stays on the ship")
	var enemy: EnemyNote = _spawn("note", _notes([Note.tone.C]), Vector2(700, 0))
	await _point_at(Vector2(700, 0))
	await _seconds(0.1)
	_check(camera.position.length() < 30.0, "it only glides towards a target")
	await _seconds(2.0)
	_check(camera.position.x > 40.0 and camera.position.x < 130.0 and absf(camera.position.y) < 1.0, "and only a little of the way")
	_check(player.target_node.enemy == enemy, "so that the target stays the target")
	var lean: float = camera.position.x
	await _point_at(Vector2(-300, 0))
	await _seconds(0.35)
	_check(player.target_node.enemy == null and camera.position.x > lean * 0.85, "it doesn't sway back while the mouse is away for a step of the ship")
	await _point_at(Vector2(700, 0))
	await _seconds(1.0)
	Settings.config.set_value(Settings.SECTION, "camera", Settings.camera_mode.MOUSE)
	await _seconds(1.0)
	_check(camera.position.x > 300.0, "a camera that follows the mouse still does")
	enemy.free()
	Settings.config.set_value(Settings.SECTION, "camera", Settings.camera_mode.LOCKED)
	await _seconds(5.0)
	_check(camera.position.length() < 1.0, "and without a target it comes back to the ship")


func _test_shot_stops_ship() -> void:
	var stop: float = player.cooldown_node.wait_time
	await _point_at(Vector2(900, 0))
	_hold_mouse(true)
	await _seconds(0.4)
	_check(player.velocity.x > 0.9 * player.stats.base_speed, "holding the button moves the ship at full speed")
	_press(Note.tone.C)
	_check(player.velocity == Vector2.ZERO, "a shot stops it at once")
	var place: Vector2 = player.position
	await _seconds(stop * 0.8)
	_check(player.position == place, "for a short moment")
	await _seconds(stop * 0.2 + 0.2)
	_check(player.velocity.x > 0.9 * player.stats.base_speed, "with the button still held it moves on by itself")
	_hold_mouse(false)
	await _seconds(1.5)

	await _point_at(player.position + Vector2(-700, 0))
	_hold_mouse(true)
	_hold_mouse(false)
	await _seconds(0.3)
	_check(player.velocity.x < -0.9 * player.stats.base_speed, "a click is enough to go somewhere")
	_press(Note.tone.C)
	place = player.position
	await _seconds(stop + 0.5)
	_check(player.position.distance_to(place) < 1.0, "but after a shot that place is forgotten")

	_press(Note.tone.C)
	_hold_mouse(true)
	_hold_mouse(false)
	await _seconds(stop * 0.8)
	_check(player.position.distance_to(place) < 1.0, "a click right after a shot waits for the ship")
	await _seconds(stop * 0.2 + 0.4)
	_check(player.position.x < place.x - 100.0, "and counts then")


func _test_waiting_note() -> void:
	var T: Dictionary = Note.tone
	var stop: float = player.cooldown_node.wait_time
	var meant: EnemyNote = _spawn("tremolo", _notes([T.C, T.C, T.C]), Vector2(600, 0))
	var other: EnemyNote = _spawn("note", _notes([T.D]), Vector2(-600, 0))
	await _point_at(meant.position)
	_press(T.C)
	# This one has to wait for the stop to end, and by then the mouse is somewhere else.
	_press(T.C)
	await _point_at(other.position)
	_check(player.target_node.enemy == other, "the mouse is on another enemy before the second note is out")
	await _seconds(stop + 0.4)
	_check(meant.notes.size() == 1 and player.stats.combo == 2, "a note that waits is for the enemy that was marked when it was pressed")
	_check(is_instance_valid(other), "not for the one the mouse has moved to since")

	await _point_at(meant.position)
	_press(T.C)
	_press(T.C)
	await _point_at(Vector2(0, 450))
	_hold_mouse(true)
	_hold_mouse(false)
	await _seconds(stop * 2.0 + 0.3)
	_check(player.position.y > 100.0, "a click after it is not forgotten: first both notes, then the ship moves")


func _test_push() -> void:
	var T: Dictionary = Note.tone
	var enemy: EnemyNote = _spawn("tremolo", _notes([T.C, T.C, T.C]), Vector2(400, 0))
	await _point_at(enemy.position)
	_press(T.D)
	await _seconds(0.7)
	var after_wrong: float = enemy.position.x
	_check(after_wrong - 400.0 < 40.0, "a wrong note hardly moves an enemy")
	_press(T.C)
	await _seconds(0.7)
	_check(enemy.position.x - after_wrong > 80.0 and absf(enemy.position.y) < 1.0, "a right one throws it back, away from the ship")
	enemy.free()
	# Touching the ship, an enemy is closer than the muzzle.
	enemy = _spawn("tremolo", _notes([T.C, T.C, T.C]), Vector2(-95, 0))
	await _point_at(enemy.position)
	_press(T.C)
	await _seconds(0.5)
	_check(enemy.position.x < -150.0, "also from right in front of it")
	enemy.free()

	enemy = _spawn("note", _notes([T.C]), Vector2(400, 0))
	var near: EnemyNote = _spawn("note", _notes([T.D]), Vector2(400, 120))
	var far: EnemyNote = _spawn("note", _notes([T.D]), Vector2(400, 500))
	await _point_at(enemy.position)
	_press(T.C)
	await _seconds(0.7)
	_check(near.position.length() > Vector2(400, 120).length() + 20.0, "a kill shoves back the ones next to it")
	_check(far.position == Vector2(400, 500), "but not the whole field")
	near.push(Vector2(1300, 0))
	near.push(Vector2(0, 400))
	_check(near.push_velocity == Vector2(1300, 0), "and a weak push doesn't stop a strong one")


## tests/bot.gd plays whole runs. This is only the race that decides them, where the enemies are the fastest.
func _test_kiting() -> void:
	var generator: Path2D = player.get_node("Path2D")
	generator.difficulty = generator.DIFFICULTIES[-1]
	for walks in [true, false]:
		player.position = Vector2(700, 0)
		player.camera_node.force_update_scroll()
		for y in [-80, 0, 80]:
			generator.spawn("note", [Note.tone.C], Vector2(1300, y))
		var hits: Array[bool] = []
		player.stats.health_change.connect(func(_health: int, _base: int) -> void: hits.append(true))
		# Shoot, click, shoot, click. The shots go nowhere, so that only the walking counts.
		for i in 8:
			await _point_at(player.position + Vector2(-600, 0))
			_press(Note.tone.D)
			if walks:
				_hold_mouse(true)
				_hold_mouse(false)
			await _seconds(0.5)
		var nearest: float = INF
		for enemy in get_tree().get_nodes_in_group("enemies"):
			nearest = minf(nearest, player.position.distance_to(enemy.position))
		if walks:
			_check(hits.is_empty() and nearest > 550.0, "who walks between two shots keeps the horde at a distance, now it is %d" % nearest)
		else:
			_check(not hits.is_empty(), "who stands still is caught")
		get_tree().call_group("enemies", "free")


func _test_horde() -> void:
	var generator: Path2D = player.get_node("Path2D")
	generator.kinds = {"note": 1.0}
	generator.tones = [Note.tone.C]
	var sizes: Array[int] = []
	for place in [Vector2.ZERO, Vector2(1500, 0), Vector2(1500, 900)]:
		player.global_position = place
		player.camera_node.force_update_scroll()
		for i in 10:
			generator.elapsed = 0.0 if i < 5 else 200.0
			generator._on_timer_timeout()
			var group: Array = get_tree().get_nodes_in_group("enemies")
			sizes.append(group.size())
			var widest: float = 0.0
			for enemy in group:
				widest = maxf(widest, group[0].position.distance_to(enemy.position))
			_check(widest < 1000.0, "a group comes from one side, with the ship at %s it is %d wide" % [place, widest])
			get_tree().call_group("enemies", "free")
	_check(sizes[0] >= 3 and sizes[9] > sizes[0], "the horde comes in groups that get bigger")
	generator.max_enemies = 4
	generator._on_timer_timeout()
	generator._on_timer_timeout()
	_check(generator._count_enemies() == 4, "but never more than the field may hold")
	generator.stop()


## The place in the world that is behind this place on the screen.
func _behind(screen: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform().affine_inverse() * screen


func _click() -> void:
	_hold_mouse(true)
	_hold_mouse(false)


func _test_minimap() -> void:
	var minimap: Control = get_tree().get_first_node_in_group("minimap")
	var map: Rect2 = minimap.get_global_rect()
	_check(get_viewport().get_visible_rect().encloses(map), "the map is on the screen")
	await _point_at(_behind(map.get_center() - Vector2(map.size.x / 4.0, 0)))
	_click()
	await _seconds(0.3)
	_check(player.get_way()[-1].distance_to(Vector2(-800, 0)) < 10.0, "a click on the map means that place in the arena")
	await _seconds(1.5)
	_check(player.position.distance_to(Vector2(-800, 0)) < 20.0 and player.get_way().is_empty(), "and the ship goes there")

	await _point_at(player.position + Vector2(200, 0))
	_hold_mouse(true)
	await _point_at(_behind(map.get_center()))
	await get_tree().physics_frame
	var target: Vector2 = player.nav_agent_node.target_position
	_check(target.distance_to(_behind(map.get_center())) < 30.0, "a button held since the floor still means the floor when the mouse gets onto the map")
	_hold_mouse(false)
	_hold_mouse(true)
	await _point_at(_behind(map.position - Vector2(300, 300)))
	await get_tree().physics_frame
	_check(player.nav_agent_node.target_position == -Arena.HALF_SIZE, "one held since the map means its nearest edge when the mouse leaves it")
	_hold_mouse(false)


func _test_move_marker() -> void:
	var marker: Node2D = player.move_marker_node
	_check(not marker.visible, "no marker before a click")
	await _point_at(Vector2(500, 200))
	_click()
	await _seconds(0.1)
	_check(marker.visible and marker.closed < 1.0 and marker.global_position.distance_to(Vector2(500, 200)) < 5.0, "arrows close in on the place that was clicked")
	await _seconds(0.5)
	_check(marker.visible and marker.has_ring and marker.closed == 1.0, "a ring stays while the ship is on its way")
	await _seconds(1.0)
	_check(not marker.visible, "until it is there")

	await _point_at(Vector2(-500, 200))
	_click()
	await _seconds(0.6)
	_press(Note.tone.C)
	await _seconds(0.1)
	_check(not marker.visible, "or until a shot makes it forget the place")
	await _point_at(Vector2(400, 200))
	_hold_mouse(true)
	await _seconds(0.8)
	_check(not marker.visible, "no ring under the cursor while the button is held")
	_hold_mouse(false)


func _test_shot_curves() -> void:
	var enemy: EnemyNote = _spawn("tremolo", _notes([Note.tone.C, Note.tone.C, Note.tone.C]), Vector2(800, 0))
	await _point_at(enemy.position)
	var sides: Array[float] = []
	for i in 2:
		_press(Note.tone.C)
		await get_tree().process_frame
		var shot: Area2D = get_tree().current_scene.get_children().filter(func(node: Node) -> bool: return "swing" in node).back()
		var widest: float = 0.0
		var last: float = 0.0
		var progress: float = 0.0
		while is_instance_valid(shot) and not shot.is_queued_for_deletion():
			last = shot.head.y
			progress = shot.progress
			widest = last if absf(last) > absf(widest) else widest
			await get_tree().physics_frame
		_check(absf(widest) > 80.0, "a shot at an enemy swings out")
		_check(progress == 1.0 and absf(last) < 0.1, "and is back on its line when it touches it")
		sides.append(signf(widest))
		await _seconds(0.4)
	_check(sides[0] == -sides[1], "the next one swings out to the other side")
	_check(enemy.notes.size() == 1, "both have hit")
	enemy.free()
	_press(Note.tone.C)
	await get_tree().physics_frame
	var straight: Area2D = get_tree().current_scene.get_children().filter(func(node: Node) -> bool: return "swing" in node).back()
	_check(straight.swing == 0.0, "without an enemy it flies straight on")
	# Not into the next test.
	straight.free()


func _hold_key(action: String, pressed: bool) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = InputMap.action_get_events(action)[0].physical_keycode
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _test_free_camera() -> void:
	var camera: Camera2D = player.camera_node
	var screen: Vector2 = get_viewport().get_visible_rect().size
	await _point_at(_behind(Vector2(screen.x - 2.0, screen.y / 2.0)))
	await _seconds(0.3)
	_check(camera.position.length() < 1.0, "a locked camera ignores the edges of the screen")
	_hold_key("free_camera", true)
	_hold_key("free_camera", false)
	await _seconds(0.2)
	var slow: float = camera.get_screen_center_position().x
	_check(slow > 200.0 and slow < 450.0, "the right edge moves a free one to the right")
	player.position = Vector2(-1500, 0)
	Settings.set_value("camera_speed", 3.0)
	await _seconds(0.5)
	var wall: float = camera.limit_right - screen.x / 2.0
	_check(is_equal_approx(camera.get_screen_center_position().x, wall) and camera.place.x == wall, "up to the wall, faster with a higher speed, and not after the ship")
	_check(camera.get_ship_view() == Vector2(camera.limit_left + screen.x / 2.0, 0), "enemies still come from around the ship")
	await _point_at(_behind(screen / 2.0))
	await _seconds(0.2)
	_check(is_equal_approx(camera.get_screen_center_position().x, wall), "away from the edges it stays")
	_hold_key("center_camera", true)
	await _seconds(0.1)
	_hold_key("center_camera", false)
	_check(camera.place == camera.get_ship_view(), "a key brings it back to the ship")
	player.position = Vector2.ZERO
	_hold_key("center_camera", true)
	await _seconds(0.1)
	_hold_key("center_camera", false)
	await _point_at(_behind(screen / 2.0))
	_hold_mouse(true, MOUSE_BUTTON_MIDDLE)
	await _seconds(0.1)
	var grabbed: Vector2 = Pointer.get_world_position()
	await _point_at(_behind(screen / 2.0 - Vector2(300, 200)))
	_check(camera.place.distance_to(Vector2(300, 200)) < 2.0 and Pointer.get_world_position().distance_to(grabbed) < 2.0, "the middle button drags the floor along with the mouse")
	await _point_at(_behind(Vector2(1.0, screen.y / 2.0)))
	var held: Vector2 = camera.place
	await _seconds(0.3)
	_check(camera.place == held, "and the edges don't pull meanwhile")
	_hold_mouse(false, MOUSE_BUTTON_MIDDLE)
	await _seconds(0.2)
	_check(camera.place.x < held.x, "until it is let go")
	_check(player.position == Vector2.ZERO, "the ship stays where it is")
	_hold_key("free_camera", true)
	_hold_key("free_camera", false)
	await _seconds(0.1)
	_check(not camera.is_free and Settings.get_value("camera") == Settings.camera_mode.LOCKED, "and the other one locks it again")


func _test_keys() -> void:
	var menu: Node = level.find_child("Menu", true, false)
	var list: Node = menu.key_list_node
	_check(Settings.get_key("chord") == KEY_C and Settings.get_key("flash") == KEY_F and Settings.get_key("center_camera") == KEY_SPACE, "the keys to start with")
	menu._open(Menu.screen.PAUSE)
	menu._on_keys_pressed()
	list.get_node("chord").pressed.emit()
	_check("PRESS A KEY" in list.get_node("chord").text, "a button waits for the new key")
	var event: InputEventKey = InputEventKey.new()
	event.pressed = true
	event.physical_keycode = KEY_Q
	menu._input(event)
	_check(Settings.get_key("chord") == KEY_Q and Settings.get_key("shoot-c") == KEY_C, "a key that is taken changes places")
	_check(list.get_node("chord").text.ends_with("Q") and NoteKeys.get_note_key(Note.new(Note.tone.C)) == "C", "and the menu and the game show it")
	list.get_node("grab_camera").pressed.emit()
	var button: InputEventMouseButton = InputEventMouseButton.new()
	button.pressed = true
	button.button_index = MOUSE_BUTTON_XBUTTON1
	menu._input(button)
	_check(InputMap.event_is_action(button, "grab_camera") and NoteKeys.get_key_name("grab_camera") == "MOUSE 4", "a mouse button works too")
	Settings.set_key("flash", KEY_SEMICOLON)
	_check(NoteKeys.get_key_name("flash") == ";" and NoteKeys.get_key_name("center_camera") == "SPACE", "a key with a sign on it is called by that")
	Settings.set_key("flash", KEY_MINUS)
	_check(NoteKeys.get_key_name("flash").capitalize() == "Minus", "but every key still has a name in a sentence")
	Settings.set_key("flash", KEY_F)
	list.get_node("shift").pressed.emit()
	event.physical_keycode = KEY_ESCAPE
	menu._input(event)
	_check(Settings.get_key("shift") == KEY_SHIFT and not menu.waiting_action, "Esc leaves it as it was")
	InputMap.load_from_project_settings()
	Settings._ready()
	_check(Settings.get_key("chord") == KEY_Q, "the next start still knows them")
	menu._close()
	player.stats.chord_charge = 1.0
	_hold_key("chord", true)
	_hold_key("chord", false)
	_check(player.chord_open, "and the chord opens with it")
	player._close_chord()
	menu._on_reset_keys_pressed()
	_check(Settings.get_key("chord") == KEY_C and Settings.get_key("shoot-c") == KEY_Q and Settings.get_key("grab_camera") == -MOUSE_BUTTON_MIDDLE, "reset brings the first ones back")


func _flash() -> void:
	_hold_key("flash", true)
	_hold_key("flash", false)


func _test_flash() -> void:
	await _point_at(Vector2(900, 0))
	_click()
	_flash()
	_check(player.position.distance_to(Vector2(600, 0)) < 5.0, "the ship jumps toward the mouse, as far as it can")
	await get_tree().process_frame
	_check(player.camera_node.get_screen_center_position().x < 350.0, "the picture glides after it")
	await _seconds(1.0)
	_check(player.camera_node.get_screen_center_position().distance_to(player.position) < 5.0, "and is there soon")
	_check(player.position.distance_to(Vector2(600, 0)) < 5.0, "the place it was flying to is forgotten")
	await _point_at(Vector2(300, 120))
	_flash()
	_check(player.position.distance_to(Vector2(600, 0)) < 5.0, "no second jump right after the first")
	player.flash_cooldown_node.stop()
	_flash()
	_check(player.position.distance_to(Vector2(300, 120)) < 5.0, "a mouse that is nearer is where it lands")

	player.position = Vector2(1500, 0)
	player.nav_agent_node.target_position = player.position
	await _seconds(1.0)
	player.flash_cooldown_node.stop()
	await _point_at(Vector2(1800, 0))
	_flash()
	_check(is_equal_approx(player.position.x, Arena.HALF_SIZE.x), "never out of the arena")

	var director: Node = level.get_node("Director")
	var lesson: Dictionary = {"done": false}
	var teach: Callable = func() -> void:
		await director._teach_flash()
		lesson.done = true
	teach.call()
	director.ticked.emit(1.0)
	_check(not lesson.done and player.flash_cooldown_node.is_stopped(), "the lesson waits for a flash, which is ready")
	_flash()
	for i in 3:
		director.ticked.emit(1.0)
	_check(lesson.done, "and goes on after it")


func _test_spread() -> void:
	var enemies: Array[EnemyNote] = []
	for i in 9:
		var enemy: EnemyNote = _spawn("note", [], Vector2(1000 + i % 3 * 75, (i / 3 - 1) * 75))
		enemy.speed = 200
		enemies.append(enemy)
	await _seconds(2.0)
	var closest: float = INF
	for enemy in enemies:
		_check(enemy.position.length() > 1000.0 - 200.0 * 2.0 - 40.0, "nobody gets to the ship sooner than by walking")
		for other in enemies:
			if other != enemy:
				closest = minf(closest, enemy.position.distance_to(other.position))
	_check(closest > 105.0, "a cluttered group spreads out, the closest two are %d apart" % closest)


func _test_stages() -> void:
	var generator: Path2D = player.get_node("Path2D")
	var transition: Control = level.get_node("Hud").transition_node
	var arena: Arena = level.get_node("Arena")
	var first_color: Color = arena.floor_material.get_shader_parameter("line_color")
	generator.start_endless()
	generator._physics_process(0.0)
	generator._on_timer_timeout()
	await _seconds(0.2)
	_check(generator._count_enemies() == 0 and transition.tunnel_node.visible, "a stage begins with the flight there")
	_check(not player.ship_node.visible, "with one ship, not two")
	await _seconds(transition.CLOSE_SECONDS + 0.1)
	_check(transition.title == "STAGE 1" and generator._count_enemies() == 0, "with its number, and nothing comes meanwhile")
	await _seconds(transition.FLIGHT_SECONDS - transition.CLOSE_SECONDS)
	_check(not transition.tunnel_node.visible and generator.is_practising, "after it the practice starts by itself")
	_check(arena.floor_material.get_shader_parameter("line_color").is_equal_approx(first_color), "the first stage keeps the color")
	get_tree().call_group("enemies", "free")
	generator.stop()
	generator.next_step = 2
	generator.waiting.assign([generator.TIMELINE[1]])
	player.chord_open = true
	generator._on_timer_timeout()
	_check(not level.get_node("Hud").card_picker_node.visible, "the cards wait for a chord that is being chosen")
	player.chord_open = false
	generator._on_timer_timeout()
	var picker: Control = level.get_node("Hud").card_picker_node
	_check(picker.visible and generator.stage == 1, "from the second on there is something to pick before")
	picker.take(0)
	await _seconds(picker.LEAVE_SECONDS + 0.1)
	_check(not picker.visible and player.upgrades.size() == 1, "which is taken along")
	await _seconds(transition.CLOSE_SECONDS + 0.3)
	_check(transition.title == "STAGE 2" and not arena.floor_material.get_shader_parameter("line_color").is_equal_approx(first_color), "and the second brings another one")
	generator.stop()
	await _seconds(2.5)
	_check(not transition.title and not transition.tunnel_node.visible, "and leaves nothing on the screen")
	_check(player.ship_node.visible, "but the ship")
	await _load_level()
	_check(level.get_node("Arena").floor_material.get_shader_parameter("line_color").is_equal_approx(first_color), "a new run starts in the first color again")


func _test_chapter_transition() -> void:
	var transition: Control = level.get_node("Hud").transition_node
	level.get_node("Director")._play_chapter(Story.CHAPTERS[0])
	_check(transition.tunnel_node.visible and transition.hole == 0.0, "a chapter begins inside the tunnel")
	await _seconds(transition.RUSH_SECONDS + 0.1)
	_check(transition.title == "CHAPTER 1", "and its title comes at once")
	await _seconds(2.1)
	_check(not transition.tunnel_node.visible and not transition.title, "which is gone before the story is told")


func _test_boss_data() -> void:
	_check(level.get_node("Menu").boss_list_node.get_child_count() == Bosses.LIST.size(), "every boss has its button")
	for piece in Bosses.LIST:
		_check(Chord.get_chord_name(_notes(piece.chord)) != "", piece.title + " ends with a real chord")
		for phrase: int in piece.get("beats", {}):
			_check(piece.beats[phrase].size() == piece.song[phrase].size(), piece.title + " has a beat for every note")


## Through every phrase of every boss.
func _test_boss_fights() -> void:
	for piece in Bosses.LIST:
		EnemyPiece.piece = piece
		var boss: EnemyNote = _spawn("piece")
		player.unbreakable = true
		player.stats.combo = 3
		_shoot(boss, piece.song[0][0])
		_check(boss.notes.size() == piece.song[0].size() and player.stats.combo == 3, "before it has played, nothing counts and nothing is lost")
		for i in piece.song.size():
			for step in 400:
				boss._process(0.05)
				if boss.is_called:
					break
			_check(boss.is_called and boss.phrase == i, "%s plays phrase %d" % [piece.title, i + 1])
			for tone in piece.song[i]:
				_shoot(boss, tone)
			_check(boss.phrase == i + 1 and not boss.is_called, "and takes the answer")
		_check(boss.is_final() and player.stats.chord_charge == 1.0, "in the end a chord is left, and the ring is full")
		boss.chord_hit(_notes([Note.tone.DS, Note.tone.FS, Note.tone.AS]))
		_check(not boss.is_queued_for_deletion(), "another chord is not it")
		boss.chord_hit(_notes(boss.final_chord))
		_check(boss.is_queued_for_deletion(), "but its own is")
		_check(get_tree().get_nodes_in_group("hazards").all(func(hazard: Node) -> bool: return hazard.is_queued_for_deletion()), "and nothing it threw is left")
		get_tree().call_group("enemies", "queue_free")
		await get_tree().process_frame
	# The one that hides its notes plays them again.
	EnemyPiece.piece = Bosses.LIST[2]
	var elise: EnemyNote = _spawn("piece")
	elise.is_called = true
	elise._enter(elise.state.ANSWER)
	_check(not elise._is_hidden(), "its notes can be read at first")
	elise._process(2.0)
	_check(elise._is_hidden(), "and then not any more")
	elise._enter(elise.state.KNOCK)
	for step in 100:
		elise._process(0.05)
		if elise.current == elise.state.CALL:
			break
	_check(not elise.is_called and elise.current == elise.state.CALL, "but it repeats them")
	EnemyPiece.piece = Bosses.LIST[0]


func _test_difficulty_is_kept() -> void:
	EnemyPiece.piece = Bosses.LIST[0]
	var boss: EnemyNote = _spawn("piece")
	Settings.set_value("difficulty", Settings.difficulty_level.EASY)
	_check(boss._add(Hazard.shape.ORB, 1.0, 1.0).damage == 2, "another difficulty only counts from the next run on")


## A chord can take notes away while the boss still plays them.
func _test_boss_struck_early() -> void:
	EnemyPiece.piece = Story.SILENCE
	var boss: EnemyNote = _spawn("piece")
	while boss.current != boss.state.CALL or boss.sounded < 4:
		boss._process(0.05)
	boss.chord_hit(_notes([Note.tone.A, Note.tone.C, Note.tone.E]))
	_check(boss.notes.size() == 2 and boss.sounded == 1, "what is gone doesn't count as played")
	boss.queue_redraw()
	await get_tree().process_frame
	while not boss.is_called:
		boss._process(0.05)
	_check(boss.notes.size() == 2 and boss.phrase == 0, "and it plays the rest")
	# Beaten in the frame in which it would strike.
	boss.phrase = 1
	boss._enter(boss.state.KNOCK)
	while boss.sounded < boss.KNOCKS:
		boss._process(0.05)
	boss.clock = 10.0
	boss._die(Color.WHITE)
	boss._process(0.05)
	_check(get_tree().get_nodes_in_group("hazards").all(func(hazard: Node) -> bool: return hazard.is_queued_for_deletion()), "a beaten boss throws nothing more")
	EnemyPiece.piece = Bosses.LIST[0]


## A dash ends far behind the ship. The next one has to come back.
func _test_boss_dashes() -> void:
	EnemyPiece.piece = Bosses.LIST[8]
	var boss: EnemyNote = _spawn("piece", [], player.position + Vector2(600, 0))
	boss.collision_mask = 0
	# Landed already, and standing still.
	boss.current = boss.state.CALL
	boss.clock = -9.0
	player.position.y += 60.0
	player.collision_layer = 0
	boss._aim_dash(2, 0.1)
	while boss.dashes == 2:
		await get_tree().physics_frame
	var line: Hazard = get_tree().get_nodes_in_group("hazards").filter(func(hazard: Hazard) -> bool: return hazard.kind == Hazard.shape.BEAM)[-1]
	var landing: Vector2 = line.global_position
	while boss.dashes:
		await get_tree().physics_frame
	_check(boss.position.x < player.position.x - 200.0 and boss.dash_way.dot(boss.position.direction_to(player.position)) > 0.95, "the second dash goes for the ship again")
	_check(landing.distance_to(boss.position) < 60.0, "from where its line said")
	EnemyPiece.piece = Bosses.LIST[0]


func _test_boss_ring() -> void:
	EnemyPiece.piece = Bosses.LIST[1]
	var boss: EnemyNote = _spawn("piece", [], player.position + Vector2(500, 0))
	boss.set_process(false)
	var strike: Callable = func() -> Hazard:
		var ring: Hazard = boss._add_ring(760.0)
		ring.warning = 0.0
		return ring
	strike.call()
	await _seconds(0.3)
	_check(player.stats.health == player.stats.base_health, "the wave takes its time")
	await _seconds(0.3)
	_check(player.stats.health == player.stats.base_health - 2, "and hurts whoever it passes, once")
	await _seconds(1.0)
	_check(get_tree().get_node_count_in_group("hazards") == 0, "then it is over")
	player.invincibility_node.stop()
	player.position = boss.position - Vector2(800, 0)
	var health: int = player.stats.health
	strike.call()
	await _seconds(1.0)
	_check(player.stats.health == health, "outside of the circle it can't hurt")
	player.position = boss.position - Vector2(560, 0)
	var ring: Hazard = strike.call()
	while ring.start + ring.speed * ring.age < 460.0:
		await get_tree().physics_frame
	player.position = boss.position + Vector2(250, 0)
	await _seconds(0.7)
	_check(player.stats.health == health, "and a jump through it is safe")
	player.position = boss.position - Vector2(700, 0)
	strike.call()
	while get_tree().get_node_count_in_group("hazards"):
		player.position.x += 17.0
		await get_tree().physics_frame
	_check(player.stats.health == health - 2, "but walking into it is not")
	EnemyPiece.piece = Bosses.LIST[0]


func _test_hazards() -> void:
	var hazard: Hazard = Hazard.new()
	hazard.kind = Hazard.shape.RING
	hazard.speed = 1000.0
	hazard.size = 1000.0
	hazard.gap_width = 1.0
	level.add_child(hazard)
	hazard.set_physics_process(false)
	_check(hazard.touches(Vector2(0, 580), 0.5) and not hazard.touches(Vector2(580, 0), 0.5), "a ring is open where its gap is")
	hazard.kind = Hazard.shape.BEAM
	hazard.warning = 0.5
	_check(not hazard.touches(Vector2(300, 0)) and hazard.touches(Vector2(300, 0), 0.6), "a beam warns first")
	_check(not hazard.touches(Vector2(300, 90), 0.6) and not hazard.touches(Vector2(-90, 0), 0.6), "and only hurts on its line")
	hazard.life = 0.0
	hazard.age = 0.5
	_check(not hazard.touches(Vector2(300, 0)), "one without a life only warns")
	hazard.age = 0.0
	hazard.life = 1.0
	hazard.kind = Hazard.shape.ORB
	hazard.size = 20.0
	hazard.velocity = Vector2(100, 0)
	_check(not hazard.touches(Vector2(100, 0), 0.6) and hazard.touches(Vector2(100, 0), 1.4), "an orb gets there when it gets there")


func _test_boss_mode() -> void:
	var director: Node = level.get_node("Director")
	director._play_boss(Bosses.LIST[3].merged({"intro": ""}, true))
	director.ticked.emit(3.0)
	level.get_node("Hud").dialog_advanced.emit()
	var boss: EnemyNote = get_tree().get_first_node_in_group("enemies")
	_check(boss.song == Bosses.LIST[3].song and player.unbreakable, "it comes with its own piece, and the first phrase can't hurt")
	boss.phrase_played.emit(1)
	_check(not player.unbreakable, "but the next ones can")
	boss.phrase_played.emit(boss.song.size())
	boss._die(Color.WHITE)
	director.ticked.emit(0.1)
	_check(Settings.get_value("bosses_beaten") == [Bosses.LIST[3].title], "whoever beats it has it marked")
	_check(Settings.defaults.bosses_beaten.is_empty(), "in the save, not in the defaults")
	EnemyPiece.piece = Bosses.LIST[0]


func _test_endless_boss() -> void:
	var generator: Path2D = player.get_node("Path2D")
	generator.is_endless = true
	generator.kinds = {"note": 1.0}
	generator.tones = [Note.tone.C]
	generator.elapsed = 60.0
	player.stats.health = 5
	generator.set_physics_process(false)
	generator._practise_step({"boss": true})
	_check(generator.is_physics_processing(), "the run goes on after the flight to a boss")
	_check(Audio.is_boss, "a boss brings its drums")
	generator._physics_process(100.0)
	_check(generator.elapsed == 60.0 and generator.waiting.is_empty(), "and the stages wait for it")
	for i in 3:
		generator._on_timer_timeout()
	_check(generator._count_enemies() == generator.BOSS_CROWD, "it is not alone, but there is room to dodge")
	_check(generator.side == -1.0, "and the next boss doesn't have to come from where the last group did")
	var home: Vector2 = player.position
	player.position = Arena.HALF_SIZE - Vector2(60, 60)
	player.camera_node.reset_smoothing()
	for i in 20:
		generator.side = i / 20.0
		_check(generator._pick_position() != Vector2.ZERO, "a side behind a wall is changed for another")
	generator.side = -1.0
	player.position = home
	generator.boss._die(Color.WHITE)
	_check(player.stats.health == 5 + generator.BOSS_HEALTH and not Audio.is_boss, "beating it heals, and the music comes back")
	generator.stop()


func _test_upgrades() -> void:
	var Upgrades: GDScript = preload("res://scenes/player/upgrades.gd")
	for i in 20:
		var picked: Array = Upgrades.pick({"allegro": 3}, 3, 10)
		_check(picked.size() == 3 and "encore" in picked and "allegro" not in picked, "whoever is hurt can heal, and nothing is offered too often")
	var everything: Dictionary = {}
	for id: String in Upgrades.LIST:
		everything[id] = Upgrades.LIST[id].max
	_check(Upgrades.pick(everything, 10, 10) == ["encore"], "in the end only health is left")

	player.add_upgrade("resonance")
	var first: EnemyNote = _spawn("note", _notes([Note.tone.C]))
	var same: EnemyNote = _spawn("note", _notes([Note.tone.C]), Vector2(700, 200))
	var different: EnemyNote = _spawn("note", _notes([Note.tone.D]), Vector2(700, -200))
	_shoot(first, Note.tone.C)
	_check(same.is_queued_for_deletion() and not different.is_queued_for_deletion(), "a note jumps on to whoever waits for the same")
	player.add_upgrade("ostinato")
	player.stats.combo = 9
	player.stats.combo = 10
	await get_tree().process_frame
	_check(not is_instance_valid(different) or different.is_queued_for_deletion(), "ten in a row take a note from the nearest")
	player.add_upgrade("pianissimo")
	var last: EnemyNote = _spawn("note", _notes([Note.tone.E]))
	_shoot(last, Note.tone.F)
	_check(player.stats.combo == 5, "a wrong note can cost only half")
	player.add_upgrade("sustain")
	player.stats.chord_charge = 0.0
	for i in 8:
		player.stats.add_right_note()
	_check(player.stats.chord_charge == 1.0, "the ring can need less")
	player.add_upgrade("sustain")
	player.stats.chord_charge = 0.0
	for i in 3:
		player.stats.add_right_note(true)
	_check(player.stats.chord_charge == 1.0, "and three thirds of it are all of it")
	player.add_upgrade("da_capo")
	player.stats.health = 1
	player.take_damage()
	_check(player.stats.health == Upgrades.DA_CAPO_HEALTH, "there can be a second chance")
	_check(level.get_node("Hud").upgrades_node.text.find("DA CAPO") < 0, "which is gone from the list")
	everything.da_capo = 0
	_check(Upgrades.pick(everything, 10, 10) == ["encore"], "and is not offered again")
	player.invincibility_node.stop()
	player.take_damage(99)
	player.heal(2)
	_check(player.stats.health == 0, "but no third, also not from a boss that falls too late")


func _test_card_picker() -> void:
	var picker: Control = level.get_node("Hud").card_picker_node
	var got: Array = []
	var ask: Callable = func() -> void: got.append(await picker.offer(["allegro", "encore", "fermata"], {}))
	ask.call()
	player.stats.chord_charge = 1.0
	var chord_key: InputEventAction = InputEventAction.new()
	chord_key.action = "chord"
	chord_key.pressed = true
	Input.parse_input_event(chord_key)
	await _press(Note.tone.D)
	_check(not player.chord_open and player.stats.chord_charge == 1.0, "a full ring is not wasted on the cards")
	_check(picker.taken == -1 and player.stats.notes_played == 0, "a note that was meant for the last enemy takes nothing")
	await _seconds(picker.ARM_SECONDS + 0.1)
	await _press(Note.tone.D)
	await _seconds(picker.LEAVE_SECONDS + 0.1)
	_check(got == ["encore"] and not picker.visible, "after a moment it takes its card")


func _test_half() -> void:
	var half: EnemyNote = _spawn("half", _notes([Note.tone.E]))
	half.tones = Note.NOTE_NATURAL_TONES
	_shoot(half, Note.tone.E)
	var quarters: Array = get_tree().get_nodes_in_group("enemies").filter(func(enemy: Node) -> bool: return not enemy.is_queued_for_deletion())
	var tones: Array = quarters.map(func(enemy: EnemyNote) -> int: return enemy.notes[0].tone_played)
	tones.sort()
	_check(tones == [Note.tone.D, Note.tone.F], "a half note breaks into its two neighbours")
	# In the order a run brings them.
	half.tones = Note.NOTE_NATURAL_TONES + player.get_node("Path2D").SHARPS
	var T: Dictionary = Note.tone
	var pairs: Array = [T.C, T.E, T.B, T.C2].map(func(tone: int) -> Array: return [half._get_neighbour(tone, -1), half._get_neighbour(tone, 1)])
	_check(pairs == [[T.B, T.CS], [T.DS, T.F], [T.AS, T.C2], [T.B, T.CS]], "also with sharps, and C2 is no neighbour of C")
	get_tree().call_group("enemies", "free")
	_spawn("half", _notes([T.E]), Vector2(300, 0))
	var shot: Area2D = Player.NOTE_SHOT_SCENE.instantiate()
	shot.note = Note.new(T.E)
	shot.direction = Vector2.RIGHT
	level.add_child(shot)
	await _seconds(0.4)
	_check(get_tree().get_node_count_in_group("enemies") == 2, "and also when a shot that was not aimed hits it")


func _test_trill() -> void:
	var trill: EnemyNote = _spawn("trill", _notes([Note.tone.C]))
	trill.other = Note.new(Note.tone.D)
	trill._process(trill.GRACE + 0.1)
	_check(trill.wants(Note.new(Note.tone.C)) and not trill.wants(Note.new(Note.tone.D)), "only what it shows counts")
	trill._process(trill.SECONDS_PER_TURN)
	_check(trill.notes[0].tone_played == Note.tone.D, "then it turns")
	_check(trill.wants(Note.new(Note.tone.C)), "a shot on its way still counts")
	trill._process(trill.GRACE + 0.1)
	_check(not trill.wants(Note.new(Note.tone.C)), "but not for long")


func _test_conductor() -> void:
	var conductor: EnemyNote = _spawn("conductor", _notes([Note.tone.C, Note.tone.D]), Vector2(300, 0))
	conductor.speed = 100
	_check(conductor._get_walk_velocity(Vector2.LEFT).x < 0.0, "alone it has to come")
	var other: EnemyNote = _spawn("note", [], Vector2(700, 0))
	_check(conductor._get_walk_velocity(Vector2.LEFT).x > 0.0, "with others it keeps away")
	conductor._process(conductor.SECONDS_PER_BEAT)
	_check(other.rush > 0.0 and conductor.rush == 0.0, "and makes them run")
	conductor.position = Arena.HALF_SIZE + Vector2(300, 300)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(conductor.position.x <= Arena.HALF_SIZE.x and conductor.position.y <= Arena.HALF_SIZE.y, "but never from outside of the arena")


func _test_on_beat() -> void:
	player.stats.add_right_note(true)
	player.stats.add_right_note(true)
	_check(player.stats.combo == 4 and player.stats.groove == 2 and player.stats.chord_charge == 0.4, "on the beat a note counts twice")
	player.stats.add_right_note()
	_check(player.stats.combo == 5 and player.stats.groove == 0, "next to it once")
	var combo_label: Label = level.get_node("Hud").combo_node
	player.stats.combo = 9
	player.stats.add_right_note(true)
	_check(combo_label.text == "NICE  11", "a milestone can't be jumped over")
	player.stats.combo = 20
	player.stats.combo = 10
	_check(combo_label.text == "10 COMBO", "and falling back to one is none")


func _test_ranks() -> void:
	_check([0, 1, 4, 9].map(Bosses.get_rank) == ["S", "A", "B", "C"], "ranks go by what was lost")
	for piece in Bosses.LIST:
		var beats: float = piece.beat / piece.unit
		_check(is_equal_approx(beats, roundf(beats)), piece.title + " keeps time with its drums")


func _test_concert() -> void:
	var director: Node = level.get_node("Director")
	director._play_concert()
	director.ticked.emit(3.0)
	var boss: EnemyNote = get_tree().get_first_node_in_group("enemies")
	_check(boss.song == Bosses.LIST[0].song, "the concert begins with the first piece")
	for i in range(1, boss.song.size() + 1):
		boss.phrase_played.emit(i)
	boss._die(Color.WHITE)
	director.ticked.emit(0.1)
	_check(director.pieces_played == 1 and Settings.get_value("concert_best") == 1, "every piece counts at once")
	_check(Settings.get_value("boss_ranks") == {Bosses.LIST[0].title: "S"}, "with its rank")
	director.ticked.emit(3.0)
	# The fall first, then the rank.
	director.ticked.emit(3.0)
	await _seconds(1.0)
	director.ticked.emit(3.0)
	boss = get_tree().get_nodes_in_group("enemies").filter(func(enemy: Node) -> bool: return not enemy.is_queued_for_deletion())[0]
	_check(boss.song == Bosses.LIST[1].song and director.progress == 0.0, "then the next one comes by itself")
	EnemyPiece.piece = Bosses.LIST[0]


func _test_remixes() -> void:
	var generator: Path2D = player.get_node("Path2D")
	generator.is_endless = true
	var last: float = 0.0
	for i in 40:
		var step: Dictionary = generator._get_step(i)
		_check(step.from > last or i == 0, "stage %d comes after the one before" % (i + 1))
		last = step.from
	generator.tones = Note.tone.values()
	generator.kinds = {"note": 1.0}
	generator.held_back = 5.0
	generator._practise_step(generator.REMIXES[2])
	_check(not generator.is_practising and generator._pick_kind() in generator.REMIXES[2].only, "a remix has its own rule at once")
	generator._set_remix({})
	_check(generator._pick_kind() == "note", "which ends with it")
	generator.stop()


func _test_songs() -> void:
	var audible: Callable = func() -> Array:
		return range(Audio.music.stream_count).filter(func(i: int) -> bool: return Audio._get_layer_target(i) == 0.0)
	Audio.set_intensity(0)
	Audio.song = Audio.USUAL_SONG
	_check(audible.call() == [0], "without a combo only the first layer plays")
	Audio.set_intensity(15)
	_check(audible.call() == [0, 1, 2], "and with a big one all of them")
	Audio.song = Audio.LOST_SONG
	_check(audible.call() == [3, 4, 5], "the other song has its own")
	Audio.set_boss(Bosses.LIST[0])
	_check(audible.call() == [], "a boss brings music of its own")
	Audio.set_boss()
	_check(audible.call() == [3, 4, 5], "and the usual comes back after it")
	Audio.song = Audio.USUAL_SONG
	Audio.set_intensity(0)


func _test_new_best() -> void:
	Settings.set_value("best_score_normal", 500)
	level.free()
	Menu.skip_title = true
	Director.current_mode = Director.mode.ENDLESS
	level = LEVEL.instantiate()
	add_child(level)
	player = get_tree().get_first_node_in_group("players")
	player.get_node("Path2D").stop()
	var hud: CanvasLayer = level.get_node("Hud")
	player.stats.score = 500
	_check(not hud.has_beaten_best, "the same score again is no record")
	player.stats.score = 501
	_check(hud.has_beaten_best and hud.best_node.text == "NEW BEST", "one more is, and it is told at once")


func _test_damaged_ranks() -> void:
	Settings.set_value("story_ranks", {Story.CHAPTERS[0].title: 3})
	Settings.set_value("boss_ranks", {Bosses.LIST[0].title: 7})
	Settings.set_value("bosses_beaten", [Bosses.LIST[0].title])
	level.free()
	Menu.skip_title = true
	Menu.opens_bosses = true
	level = LEVEL.instantiate()
	add_child(level)
	player = get_tree().get_first_node_in_group("players")
	player.get_node("Path2D").stop()
	var menu: CanvasLayer = level.get_node("Menu")
	_check(menu.chapter_list_node.get_child(-1).text and menu.boss_list_node.get_child(-1).text, "a rank that makes no sense doesn't take the other buttons along")
	_check(not Menu.opens_bosses, "a restart forgets that the bosses were to be opened")


func _test_menu_panels() -> void:
	var menu: CanvasLayer = level.get_node("Menu")
	player.stats.chord_charge = 1.0
	player._open_chord()
	menu._open(Menu.screen.PAUSE)
	await get_tree().create_timer(0.3, true, false, true).timeout
	_check(menu.main_node.modulate.a == 1.0 and menu.title_node.age > 0.25, "the menu is not slowed down with the game")
	var keys: Button = menu.get_node("Main/List/Buttons/Keys")
	keys.grab_focus()
	menu._on_keys_pressed()
	menu._on_back_pressed()
	_check(keys.has_focus(), "going back leads to the button of that panel")
	menu._close()
	menu._open(Menu.screen.PAUSE)
	_check(menu.resume_node.has_focus(), "a new pause begins with its first button")
	menu._close()
	player._close_chord()


func _test_pause_text() -> void:
	var menu: CanvasLayer = level.get_node("Menu")
	var hud: CanvasLayer = level.get_node("Hud")
	menu.director.generator.is_endless = true
	menu.director.generator.stage = 0
	menu._open(Menu.screen.PAUSE)
	_check(menu.results_node.text == "STAGE  1", "the first stage counts from its first second, without an empty line")
	menu._close()
	player.add_upgrade("da_capo")
	hud.show_upgrades(player.upgrades)
	_check(hud.upgrades_node.text == "DA CAPO", "what was picked is shown")
	player.stats.health = 1
	player.take_damage()
	_check(hud.upgrades_node.text == "", "until it is used up")


func _test_combo_words() -> void:
	var hud: CanvasLayer = level.get_node("Hud")
	player.stats.combo = 9
	player.stats.add_right_note(true)
	_check(hud.combo_node.text == "NICE  11", "a note on the beat doesn't wipe the word away")
	await get_tree().process_frame
	player.stats.combo = 12
	_check(hud.combo_node.text == "12 COMBO", "the next note does")
	player.stats.combo = 20
	await get_tree().process_frame
	player.stats.combo = 10
	_check(hud.combo_node.text == "10 COMBO", "losing half of a combo is not praised")


func _test_retry_skips_intro() -> void:
	var data: Dictionary = Story.CHAPTERS[0].merged({"intro": ["Once."]}, true)
	Director.told = ""
	for is_retry in [false, true]:
		await _load_level()
		var hud: CanvasLayer = level.get_node("Hud")
		var director: Node = level.get_node("Director")
		director._play_chapter(data)
		director.ticked.emit(3.0)
		_check(hud.dialog_node.visible != is_retry, "a chapter tells its beginning once, and not again after a defeat")
		if not is_retry:
			hud.dialog_advanced.emit()
		_check(hud.task_node.text.ends_with("0 / 14") and hud.task_hint_node.text, "then it says what to do and what to press")
		director.progress = 3
		director.ticked.emit(0.1)
		_check(not hud.task_hint_node.text, "until that is understood")
	Director.told = ""


func _test_lessons() -> void:
	var director: Node = level.get_node("Director")
	var hud: CanvasLayer = level.get_node("Hud")
	director._show_lesson("MOVE", "")
	_check(hud.task_node.text == "1 OF 12:  MOVE" and not hud.banner_title_node.text, "the first lesson has nothing to praise yet")
	director._show_lesson("SHOOT", "")
	_check(hud.banner_title_node.text == "NICE", "a finished one is praised")
	hud.clear_banner()
	director._show_lesson("COMBO   0 / 5", "")
	var praise: String = hud.banner_title_node.text
	director._show_lesson("COMBO   1 / 5", "")
	_check(hud.task_node.text == "4 OF 12:  COMBO   1 / 5" and hud.banner_title_node.text == praise, "but not every step of one")


func _test_title_lines() -> void:
	var menu: CanvasLayer = level.get_node("Menu")
	menu._open(Menu.screen.TITLE)
	for reached in Story.CHAPTERS.size() + 1:
		Settings.set_value("story_chapter", reached)
		menu._describe(menu.story_node)
		_check(menu.subtitle_node.text.contains("CHAPTER %d" % (reached + 1)) == (reached in range(1, Story.CHAPTERS.size())), "the title tells the next chapter, if one has been played and there is one")
	Settings.set_value("best_score_normal", 4200)
	for button: Button in menu.buttons_node.get_children().filter(func(other: Button) -> bool: return other.visible):
		menu.subtitle_node.text = ""
		button.release_focus()
		button.grab_focus()
		_check(menu.subtitle_node.text != "", "%s says what it is" % button.name)
	menu.endless_node.grab_focus()
	_check(menu.subtitle_node.text.ends_with("BEST ON NORMAL: 4200"), "endless mode with its record")
	menu._close()


func _test_rank_title() -> void:
	var transition: Control = level.get_node("Hud").transition_node
	transition.slam("S RANK", "")
	_check(transition.rank_color == Bosses.RANK_COLORS.S, "a rank has its own color")
	transition.slam("CHAPTER 2", "")
	_check(transition.rank_color.a == 0.0, "other titles have all of them")


func _test_brightness() -> void:
	var marked: EnemyNote = _spawn("note", _notes([Note.tone.C]), Vector2(500, 0))
	var other: EnemyNote = _spawn("note", _notes([Note.tone.D]), Vector2(250, 0))
	var far: EnemyNote = _spawn("note", _notes([Note.tone.E]), Vector2(-1200, 0))
	await _point_at(marked.position)
	await _seconds(0.3)
	_check(marked.self_modulate.r == 1.0 and other.self_modulate.r < 1.0, "the marked enemy is the brightest")
	_check(marked.z_index > other.z_index, "and nothing covers it")
	_check(far.self_modulate.r > 0.4, "far away it can still be seen")
	player.stats.chord_charge = 1.0
	player._open_chord()
	player._add_chord_note(Note.new(Note.tone.D))
	await get_tree().process_frame
	await get_tree().process_frame
	_check(other.self_modulate.r == 1.0 and marked._get_brightness() < 0.5, "while a chord is chosen, those it takes a note from are lit")
	player._close_chord()
	var ship: Node2D = player.ship_node
	other.global_position = player.global_position + Vector2(ship.RADIUS + other._get_radius(), 0)
	_check(ship.get_danger(other) > 0.99 and ship.get_danger(marked) == 0.0, "only what is close is a danger")


func _test_chain() -> void:
	for i in 3:
		player.add_upgrade("resonance")
	var chain: Array = [0, 1, 2, 3].map(func(i: int) -> EnemyNote: return _spawn("note", _notes([Note.tone.C]), Vector2(500 + 100 * i, 0)))
	_shoot(chain[0], Note.tone.C)
	_check(chain[1].is_queued_for_deletion() and not chain[2].is_queued_for_deletion(), "a chain begins at once, and goes from one to the next")
	# One that dies meanwhile is left out.
	chain[2].free()
	await _seconds(player.JUMP_SECONDS * 3.0 + 0.05)
	_check(not is_instance_valid(chain[3]), "and gets to the last one")


func _test_burst_light() -> void:
	for i in 10:
		get_tree().call_group("arena", "burst", Vector2(i * 50, 0), Color.WHITE, 1.0)
	var light: float = 0.0
	for burst in get_tree().get_nodes_in_group("bursts"):
		light += burst.light_node.energy
	_check(light > 1.0 and light < 1.7, "ten at once don't whiten the screen")


func _test_killer() -> void:
	var hud: CanvasLayer = level.get_node("Hud")
	var enemy: EnemyNote = _spawn("tremolo", _notes([Note.tone.C, Note.tone.C, Note.tone.C]), Vector2(500, 0))
	var other: EnemyNote = _spawn("note", _notes([Note.tone.D]), Vector2(300, 0))
	player.take_damage(1, enemy)
	_check(player.killer == null, "a hit that is survived has no killer")
	player.invincibility_node.stop()
	player.take_damage(999, enemy)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(hud.banner_title_node.text == "A TREMOLO GOT YOU" and hud.banner_hint_node.text == enemy.hint, "it is told who it was, and what would have helped")
	_check(enemy.self_modulate.r == 1.0 and other._get_brightness() < 0.5, "and shown")


func _test_combo_pitch() -> void:
	var pitches: Array = range(1, 12).map(EnemyNote._get_combo_pitch)
	for i in 9:
		_check(pitches[i + 1] > pitches[i], "every note of a combo sounds higher than the last")
	_check(pitches[10] == pitches[0], "after ten it starts again")


func _test_boss_comes_into_view() -> void:
	EnemyPiece.piece = Bosses.LIST[1]
	var boss: EnemyNote = _spawn("piece", [], player.position + Vector2(200, -640))
	for step in 55:
		await get_tree().physics_frame
	var from_ship: Vector2 = boss.position - player.position
	_check(boss.is_resting() and absf(from_ship.x) > 440.0 and from_ship.y > -230.0, "a boss comes in before it knocks, next to the ship and below the bar")
	boss.set_physics_process(false)
	var edge: Vector2 = Arena.HALF_SIZE - Vector2(110, 110)
	for ship: Vector2 in [Vector2.ZERO, edge, -edge, Vector2(edge.x - 300.0, 0), Vector2(300.0 - edge.x, 0)]:
		player.position = ship
		for i in 16:
			boss.position = (ship + Vector2.from_angle(TAU / 16.0 * i) * 900.0).clamp(-edge, edge)
			var place: Vector2 = boss._get_stage_place()
			_check(place.distance_to(ship) > 250.0 and Rect2(-Arena.HALF_SIZE, Arena.HALF_SIZE * 2.0).has_point(place), "also near a wall, where it doesn't land on the ship: %s from %s" % [ship, boss.position])
	EnemyPiece.piece = Bosses.LIST[0]


func _test_boss_breath() -> void:
	EnemyPiece.piece = Bosses.LIST[1]
	var boss: EnemyNote = _spawn("piece")
	boss.set_process(false)
	boss.is_called = true
	boss._enter(boss.state.ANSWER)
	for tone in EnemyPiece.piece.song[0]:
		_shoot(boss, tone)
	_check(boss.is_resting(), "after a phrase there is a moment without an attack")
	boss._process(boss.BREATH * 0.9)
	_check(get_tree().get_node_count_in_group("hazards") == 0, "nothing is thrown in it")
	boss._process(boss.BREATH * 0.2)
	_check(not boss.is_resting() and get_tree().get_node_count_in_group("hazards") == 1, "and then it knocks again")
	EnemyPiece.piece = Bosses.LIST[0]


## They can be seen while it knocks, and start at its edge.
func _test_boss_orb_warning() -> void:
	for i in [2, 7]:
		EnemyPiece.piece = Bosses.LIST[i]
		var boss: EnemyNote = _spawn("piece")
		boss.set_process(false)
		boss._process(boss.GRACE + 0.01)
		var orbs: Array = get_tree().get_nodes_in_group("hazards")
		_check(orbs.size() > 8 and orbs.all(func(orb: Hazard) -> bool: return orb.warning >= boss._get_warning()), "%s shows where its orbs will go" % boss.display_name)
		await get_tree().physics_frame
		await get_tree().physics_frame
		_check(orbs.all(func(orb: Hazard) -> bool: return is_equal_approx(orb.position.distance_to(boss.position), boss.RADIUS)), "and they wait at its edge")
		boss.free()
		get_tree().call_group("hazards", "free")
	EnemyPiece.piece = Bosses.LIST[0]


func _test_boss_kills() -> void:
	EnemyPiece.piece = Bosses.LIST[1]
	var boss: EnemyNote = _spawn("piece")
	boss.set_process(false)
	var hazard: Hazard = boss._add(Hazard.shape.ORB, 0.0, 1.0)
	hazard.damage = 999
	hazard.position = player.position
	hazard.holder = null
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(player.stats.health == 0 and player.killer == boss, "what a boss throws is its doing")
	EnemyPiece.piece = Bosses.LIST[0]


func _test_boss_beside_wall() -> void:
	EnemyPiece.piece = Bosses.LIST[1]
	player.position = Vector2(1400, 0)
	player.nav_agent_node.target_position = player.position
	var boss: EnemyNote = _spawn("piece", [], player.position + Vector2(170, 0))
	boss.is_called = true
	boss._enter(boss.state.ANSWER)
	for tone in EnemyPiece.piece.song[0]:
		_shoot(boss, tone)
	while boss.is_resting():
		await get_tree().physics_frame
	_check(player.stats.damage_taken == 0, "a boss between the ship and a wall doesn't breathe on top of the ship")
	EnemyPiece.piece = Bosses.LIST[0]


## It moves away to breathe. A beam or a warning that came along would hit whoever was safe from it.
func _test_boss_lets_go() -> void:
	EnemyPiece.piece = Bosses.LIST[1]
	var boss: EnemyNote = _spawn("piece")
	boss.set_process(false)
	var warned: Hazard = boss._add(Hazard.shape.RING, 9.0, 1.0)
	var beam: Hazard = boss._add(Hazard.shape.BEAM, 0.0, 9.0)
	var orb: Hazard = boss._add(Hazard.shape.ORB, 0.0, 9.0)
	var next_dash: Hazard = boss._add(Hazard.shape.BEAM, 9.0, 0.0)
	next_dash.holder = null
	await get_tree().physics_frame
	boss.is_called = true
	for tone in EnemyPiece.piece.song[0]:
		_shoot(boss, tone)
	_check(warned.is_queued_for_deletion() and beam.is_queued_for_deletion(), "a boss that is out of breath lets go of what is tied to it")
	_check(next_dash.is_queued_for_deletion(), "and warns of no dash that won't come")
	_check(not orb.is_queued_for_deletion(), "but what already flies goes on")
	EnemyPiece.piece = Bosses.LIST[0]


func _test_crescendo_killed_growing() -> void:
	var enemy: EnemyNote = _spawn("crescendo", _notes([Note.tone.C]))
	enemy.until_louder = 0.0
	_shoot(enemy, Note.tone.C)
	enemy._process(0.01)
	_check(enemy.notes.is_empty(), "a crescendo that was just killed doesn't grow any more")


func _test_nothing_counts_after_death() -> void:
	var director: Node = level.get_node("Director")
	Settings.set_value("boss_ranks", {"ODE TO JOY": 7})
	_check(director._save_rank("boss_ranks", "ODE TO JOY", 0) == "S" and Settings.get_value("boss_ranks") == {"ODE TO JOY": "S"}, "a damaged rank is replaced without an error")
	for i in 2:
		player.add_upgrade("resonance")
	var chain: Array = [0, 1, 2].map(func(i: int) -> EnemyNote: return _spawn("note", _notes([Note.tone.C]), Vector2(500 + 100 * i, 0)))
	_shoot(chain[0], Note.tone.C)
	director._add_progress()
	player.take_damage(999, chain[2])
	await get_tree().create_timer(1.0, true, false, true).timeout
	_check(is_instance_valid(chain[2]), "a chain ends with the ship, and the killer stays to be seen")
	director._add_progress()
	_check(director.progress == 1.0, "and a boss that falls too late is not counted as a phrase more than it has")


## Texts that come at the same time have a place each.
func _test_nothing_overlaps() -> void:
	var hud: CanvasLayer = level.get_node("Hud")
	hud.show_banner("3 AT ONCE", "")
	hud.card_picker_node.offer(["allegro", "staccato", "encore"], {})
	await _seconds(0.05)
	_check(not hud.banner_node.visible, "no banner behind the title of the cards")
	hud.card_picker_node.hide()
	await _seconds(0.05)
	_check(hud.banner_node.visible, "it comes back after them")
	hud.slam("S RANK", "")
	await _seconds(0.05)
	_check(not hud.banner_node.visible, "nor behind a big title")

	for piece in Bosses.LIST:
		hud.hold_banner(piece.title, piece.hint)
		await get_tree().process_frame
		hud.hold_banner(piece.second.act, piece.second.hint)
		await get_tree().process_frame
		_check(hud.banner_hint_node.size.x <= 920.0, "the hint of %s leaves the notes of the boss free" % piece.title)

	EnemyPiece.piece = Bosses.LIST[1]
	var boss: EnemyNote = _spawn("piece", [], Vector2(700, 600))
	boss.set_process(false)
	var knocks: float = get_viewport().get_visible_rect().size.y / 2.0 + boss._get_stage_place().y - player.position.y + boss.RADIUS + 62.0 + 14.0
	_check(knocks < (get_tree().get_first_node_in_group("minimap") as Control).global_position.y, "its knocks are above the minimap")
	EnemyPiece.piece = Bosses.LIST[0]

	var menu: CanvasLayer = level.get_node("Menu")
	menu.director.generator.is_endless = true
	for id: String in Player.Upgrades.LIST:
		if Player.Upgrades.is_duet(id) and Player.Upgrades.count_duets(player.upgrades) == Player.Upgrades.MOST_DUETS:
			continue
		for i in mini(Player.Upgrades.LIST[id].max, 3):
			player.add_upgrade(id)
	hud.show_upgrades(player.upgrades)
	menu._open(Menu.screen.PAUSE)
	await _seconds(0.3)
	_check((menu.buttons_node.get_node("Quit") as Control).get_global_rect().end.y + 20.0 < menu.controls_node.get_node("Move").global_position.y, "with all power-ups the buttons end above the controls")
	_check((menu.results_node as Control).size.x < get_viewport().get_visible_rect().size.x, "and their names fit on the screen")
	menu._close()


## HDR darkens a shade once more, which has to be made up for.
func _test_seen_in_the_dark() -> void:
	var far: EnemyNote = _spawn("note", [], Vector2(-1200, 0))
	var shades: Array[float] = []
	for hdr in [false, true]:
		get_viewport().use_hdr_2d = hdr
		await get_tree().process_frame
		await get_tree().process_frame
		shades.append(far.self_modulate.r)
	_check(shades[1] > shades[0] + 0.1, "far away an enemy is not darker on Medium and High")
	level.get_node("WorldEnvironment").apply_graphics()


func _test_no_click_on_pause() -> void:
	var menu: CanvasLayer = level.get_node("Menu")
	menu._open(Menu.screen.PAUSE)
	for is_late in [false, true]:
		if is_late:
			await get_tree().create_timer(menu.CLICK_GUARD + 0.1, true, false, true).timeout
		else:
			await get_tree().process_frame
		for pressed in [true, false]:
			var click: InputEventMouseButton = InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = pressed
			click.position = menu.resume_node.get_global_rect().get_center()
			click.global_position = click.position
			Input.parse_input_event(click)
			await get_tree().process_frame
		_check(menu.visible != is_late, "a click right after the pause was meant for the ship, a later one for the menu")


## The chapter as the director begins it, but without its practice and its horde.
func _start_rule(chapter: int) -> Node2D:
	var director: Node = level.get_node("Director")
	director.chapter = chapter - 1
	director._play_chapter(Story.CHAPTERS[chapter - 1].merged({"intro": [], "new": []}, true))
	director.ticked.emit(3.0)
	director.chapter = 0
	player.get_node("Path2D").stop()
	return director.rule


func _spawn_in_rule(kind: String, tones: Array, at: Vector2) -> EnemyNote:
	return player.get_node("Path2D").spawn(kind, tones, player.global_position + at)


func _test_rule_home() -> void:
	var rule: Node2D = _start_rule(1)
	var director: Node = level.get_node("Director")
	for i in 4:
		_spawn_in_rule("note", [i * 2 % 7], Vector2(500, i * 90)).take_note(0)
	_check(rule.tail.size() == 4 and director.progress == 0.0, "a note that was played follows, and doesn't count yet")
	await _seconds(0.7)
	_check(rule.tail[3].place.distance_to(player.global_position) < 400.0, "it keeps up with the ship")
	var home: Vector2 = rule.global_position
	_check(home.distance_to(player.global_position) > 700.0 and Rect2(-Arena.HALF_SIZE, Arena.HALF_SIZE * 2.0).has_point(home), "home is a way to fly, inside the arena")
	player.global_position = home
	await _seconds(1.8)
	_check(director.progress == 4.0 and rule.tail.is_empty(), "at home every one of them counts")
	_check(rule.global_position != home and rule.is_in_group("goals"), "and the next home is somewhere else")


func _test_rule_home_scatters() -> void:
	var rule: Node2D = _start_rule(1)
	_spawn_in_rule("note", [Note.tone.C], Vector2(200, 0)).take_note(0)
	player.unbreakable = false
	player.take_damage()
	_check(rule.tail.is_empty() and rule.lost.size() == 1, "a hit scatters the notes behind the ship")
	await _seconds(1.2)
	player.global_position = rule.lost[0].place if rule.lost else player.global_position
	await _seconds(0.1)
	_check(rule.tail.size() == 1 and rule.lost.is_empty(), "and none is gone for good")


func _test_rule_heart() -> void:
	var rule: Node2D = _start_rule(2)
	var twins: Array = []
	for i in 3:
		twins.append(_spawn_in_rule("note", [Note.tone.C], Vector2(700, i * 150 - 150)))
		twins[i].notes = _notes([Note.tone.G if i == 2 else Note.tone.C])
	rule.called.clear()
	rule._on_died(twins[2], Note.tone.C)
	_check(twins.all(func(enemy: EnemyNote) -> bool: return enemy.notes.size() == 1), "next to the beat a note only counts for one")
	rule.until_beat = 0.05
	player._play_note(Note.new(Note.tone.C))
	rule._on_died(twins[0], Note.tone.C)
	_check(twins[1].is_queued_for_deletion() and not twins[2].is_queued_for_deletion(), "on it everybody with the same note answers")
	var fastest: int = 0
	var slowest: int = 9999
	for i in 80:
		await get_tree().process_frame
		fastest = maxi(fastest, twins[2].speed)
		slowest = mini(slowest, twins[2].speed)
	_check(slowest == 0 and fastest > twins[2].get_meta("own_speed") * 2, "enemies step with the heart and stand still in between")


func _test_rule_answer() -> void:
	var rule: Node2D = _start_rule(3)
	var tremolo: EnemyNote = _spawn_in_rule("tremolo", [Note.tone.C], Vector2(700, 0))
	rule._call()
	var friend: EnemyNote = rule.friend
	await get_tree().process_frame
	player.stats.combo = 7
	_shoot(friend, Note.tone.G)
	_check(player.stats.combo == 7 and friend.notes.size() == 3, "a friend forgives a wrong note")
	friend._on_attack_range_body_entered(player)
	_check(friend.attacking == null, "and never bites")
	for tone in rule.CALLS[0]:
		_shoot(friend, tone)
	_check(player.stats.combo == 7 + 3 + rule.COMBO, "the right answer is worth more than its notes")
	await get_tree().process_frame
	await get_tree().process_frame
	_check(tremolo.notes.size() == 1 and tremolo.speed == 0, "and the others stop to listen")
	await _seconds(rule.CALM_SECONDS + 0.2)
	_check(tremolo.speed == tremolo.get_meta("own_speed"), "but not for ever")
	rule._call()
	rule.friend.patience = 0.0
	await _seconds(0.8)
	_check(not is_instance_valid(rule.friend), "a friend without an answer flies on")


func _test_rule_breath() -> void:
	var rule: Node2D = _start_rule(5)
	var note: EnemyNote = _spawn_in_rule("note", [Note.tone.C], Vector2(650, 0))
	var rest: EnemyNote = _spawn_in_rule("rest", [], Vector2(-900, 0))
	player._play_note(Note.new(Note.tone.C))
	await get_tree().process_frame
	await get_tree().process_frame
	_check(note.modulate.r > rest.modulate.r and player.light_node.energy > 0.9 * rule.full_energy, "a note lights up the others")
	await _seconds(rule.FADE_SECONDS + 0.1)
	_check(note.modulate.r < rest.modulate.r and note.modulate.r > 0.2, "in the quiet the Rests are brighter, and nobody is invisible")
	_check(note.speed < note.get_meta("own_speed") and rest.speed > 0, "and the notes slow down")


func _test_rule_between() -> void:
	_start_rule(6)
	var sharp: EnemyNote = _spawn_in_rule("note", [Note.tone.CS], Vector2(750, 0))
	var natural: EnemyNote = _spawn_in_rule("note", [Note.tone.C], Vector2(-750, 0))
	await _seconds(0.6)
	_check(sharp.modulate.a < 0.3 and natural.modulate.a > 0.9, "a sharp is hidden")
	Input.action_press("shift")
	await _seconds(0.3)
	_check(sharp.modulate.a > 0.9 and natural.modulate.a < 0.5, "until Shift is held")
	Input.action_release("shift")
	sharp.speed = 0
	sharp.global_position = player.global_position + Vector2(200, 0)
	await _seconds(0.3)
	_check(sharp.modulate.a > 0.9, "or until it is near")


func _test_rule_halves() -> void:
	var rule: Node2D = _start_rule(7)
	var director: Node = level.get_node("Director")
	for is_late in [false, true]:
		_spawn_in_rule("half", [Note.tone.C, Note.tone.E, Note.tone.G], Vector2(500, 0)).take_note(0)
		_check(rule.pairs.size() == 1 and rule.pairs[0].parts.size() == 2, "the quarters of a half stay together")
		var parts: Array = rule.pairs[0].parts.duplicate()
		parts[0].take_note(0)
		_check(director.progress == float(is_late), "one of them alone doesn't count")
		if is_late:
			rule.pairs[0].left = 0.01
			await _seconds(0.1)
		parts[1].take_note(0)
		_check(director.progress == 1.0 and rule.pairs.is_empty(), "too late they are only two notes" if is_late else "both do")


func _test_rule_tempo() -> void:
	var rule: Node2D = _start_rule(8)
	var speed: int = player.stats.base_speed
	var conductor: EnemyNote = _spawn_in_rule("conductor", Note.NOTE_NATURAL_TONES, Vector2(700, 0))
	var note: EnemyNote = _spawn_in_rule("note", Note.NOTE_NATURAL_TONES, Vector2(-800, 0))
	rule.tempo = 1.25
	await _seconds(0.5)
	_check(rule.tempo > 1.25 and note.speed > note.get_meta("own_speed") and player.stats.base_speed > speed and player.cooldown_node.wait_time < rule.own_cooldown, "a conductor makes everybody faster, also the ship")
	_check(Audio.tempo > 1.2 and Audio.music_player.pitch_scale > 1.2, "and the drums too")
	conductor.take_note(0)
	conductor.take_note(0)
	_check(rule.tempo < 1.1, "without the baton it slows down")
	rule.finish()
	_check(player.stats.base_speed == speed and player.cooldown_node.wait_time == rule.own_cooldown and not Audio.is_boss, "and afterwards nothing is left of it")


func _test_rule_storm() -> void:
	var rule: Node2D = _start_rule(9)
	rule.radius = 900.0
	rule.goal = 900.0
	var enemy: EnemyNote = _spawn_in_rule("note", [Note.tone.C], Vector2(700, 0))
	await _seconds(0.5)
	_check(rule.goal < 900.0, "the storm closes in")
	var before: float = rule.goal
	enemy.take_note(0)
	_check(rule.goal > before, "and a kill pushes it back")
	rule.goal = 0.0
	await _seconds(0.1)
	_check(rule.goal >= 600.0, "it always leaves room to fly")
	player.unbreakable = false
	player.global_position = Vector2(1500, 0)
	await _seconds(1.0)
	_check(player.stats.damage_taken == 0 and rule.is_in_group("goals"), "there is time to get out of it")
	await _seconds(0.7)
	_check(player.stats.damage_taken == 1, "but not for ever")


## With the last goal, and with the ship.
func _test_rules_end() -> void:
	for i in Story.CHAPTERS.size():
		if not Story.CHAPTERS[i].has("rule"):
			continue
		await _load_level()
		var rule: Node2D = _start_rule(i + 1)
		_check(rule != null and rule.get_hint("x") != "", "chapter %d has its rule" % (i + 1))
		_spawn_in_rule("note", [Note.tone.C], Vector2(400, 0))
		await get_tree().process_frame
		player.unbreakable = false
		player.take_damage(99)
		_check(rule.is_over and not Audio.is_boss, "which ends with the ship")
		await get_tree().process_frame


## Two cards that are owned open a third, but only two of those fit in a run.
func _test_duets() -> void:
	var Upgrades: GDScript = Player.Upgrades
	var parts: Array = []
	for id: String in Upgrades.LIST:
		if Upgrades.is_duet(id):
			parts.append_array(Upgrades.LIST[id].needs)
		elif id not in ["da_capo", "encore"]:
			_check(Upgrades.get_duet(Upgrades.get_partner(id)) == Upgrades.get_duet(id), "%s has a partner" % id)
	parts.sort()
	_check(parts.size() == 10 and range(9).all(func(i: int) -> bool: return parts[i] != parts[i + 1]), "every part belongs to one duet only")
	var owned: Dictionary = {"allegro": 1, "sforzando": 1, "resonance": 1, "ostinato": 1, "glissando": 1}
	for i in 20:
		_check(Upgrades.pick(owned, 10, 10)[1] in ["rubato", "rondo"], "a duet is offered as long as it is ready")
		_check(Upgrades.pick({"allegro": 1}, 10, 10).filter(Upgrades.is_duet).is_empty(), "and none that misses a part")
		_check("encore" in Upgrades.pick(owned, 2, 10), "whoever is hurt can still heal")
	owned.merge({"rubato": 1, "cadence": 1})
	_check(Upgrades.pick(owned, 10, 10).filter(Upgrades.is_duet).is_empty(), "two are enough")


func _test_rubato() -> void:
	player.add_upgrade("rubato")
	var near: EnemyNote = _spawn("note", _notes([Note.tone.D]), Vector2(-300, 0))
	_shoot(_spawn("note", _notes([Note.tone.C])), Note.tone.C)
	_check(near.push_velocity == Vector2.ZERO, "whoever stands still has nothing to throw with")
	player.nav_agent_node.target_position = Vector2(0, 700)
	player.velocity = Vector2.ZERO
	await _seconds(0.9)
	_check(player.rubato > 0.3 and player.rubato < 1.0, "flying fills the wings")
	player.rubato = 1.0
	near.global_position = player.global_position + Vector2(-300, 0)
	_shoot(_spawn("note", _notes([Note.tone.C]), player.global_position + Vector2(900, 0)), Note.tone.C)
	_check(near.push_velocity.x < -1000.0 and player.rubato == 0.0, "and the next right note throws everyone back, once")


func _test_other_duets() -> void:
	var T: Dictionary = Note.tone
	player.add_upgrade("syncopation")
	var shot: Area2D = Player.NOTE_SHOT_SCENE.instantiate()
	shot.note = Note.new(T.C)
	shot.is_on_beat = true
	var tremolo: EnemyNote = _spawn("tremolo", _notes([T.C, T.C, T.C]))
	tremolo.note_shot_hit(shot)
	_check(tremolo.notes.size() == 1, "on the beat a note hits twice")
	tremolo.note_shot_hit(shot)
	_check(tremolo.is_queued_for_deletion(), "without a second note to take, the first is enough")
	var next: EnemyNote = _spawn("note", _notes([T.G]), Vector2(700, 100))
	_spawn("note", _notes([T.C])).note_shot_hit(shot)
	_check(next.is_queued_for_deletion(), "or the next one loses it")
	EnemyPiece.piece = Bosses.LIST[0]
	var boss: EnemyNote = _spawn("piece", [], Vector2(600, 0))
	boss.is_called = true
	shot.note = Note.new(boss.notes[0].tone_played)
	var left: int = boss.notes.size()
	boss.note_shot_hit(shot)
	_check(boss.notes.size() == left - 1, "but a boss wants every note played")
	shot.free()
	get_tree().call_group("enemies", "free")
	player.upgrades.clear()

	player.add_upgrade("fermata")
	player.add_upgrade("portamento")
	for i in 2:
		_spawn("rest", [], player.global_position + Vector2(200 + i * 100, 0))
	await _point_at(player.global_position + Vector2(500, 0))
	player._flash()
	_check(absf(player.flash_cooldown_node.time_left - player.SHORTEST_FLASH_WAIT) < 0.1, "two on the way make the flash ready 6 seconds sooner, but never at once")
	_check(is_equal_approx(player.flash_cooldown_node.wait_time, 7.0) and player.stats.best_flash == 2, "but only this time")
	get_tree().call_group("enemies", "free")
	player.upgrades.clear()

	player.stats.combo = 0
	for id in ["ostinato", "resonance", "rondo"]:
		player.add_upgrade(id)
	for i in 3:
		_spawn("note", _notes([T.C]), player.global_position + Vector2(300 + 100 * i, 0))
	_shoot(_spawn("note", _notes([T.C]), player.global_position + Vector2(250, 0)), T.C)
	_check(player.stats.combo == 2, "a jump counts for the combo")
	get_tree().call_group("enemies", "free")
	player.upgrades.clear()

	player.add_upgrade("cadence")
	for i in 3:
		_spawn("note", _notes([T.C]), player.global_position + Vector2(200, 100 * i))
	player.stats.chord_charge = 1.0
	player._open_chord()
	for tone in [T.C, T.E, T.G]:
		player._add_chord_note(Note.new(tone))
	await get_tree().create_timer(0.8, true, false, true).timeout
	_check(player.stats.chord_charge == 0.5 and player.stats.best_strike == 3, "a great chord brings half of the next one")


func _test_goals() -> void:
	var generator: Path2D = player.get_node("Path2D")
	var goals: Node = generator.goals
	var toast: Control = level.get_node("Hud/GoalToast")
	generator.is_endless = true
	generator.stage = 4
	player.stats.boss_mistakes = 1
	await _seconds(0.05)
	_check(goals.counts.stage_5 == 4 and goals.reached.is_empty() and goals.counts.phrases == 0, "a run is followed, and a mistake is not forgotten")
	player.stats.damage_taken = 1
	generator.stage = 5
	await _seconds(0.05)
	_check(goals.reached == ["stage_5"] and toast.visible and toast.waiting[0][0] == "WARMING UP", "a goal is announced the moment it is reached")
	_check(goals.counts.untouched == 4, "what was spoiled keeps how far it came")
	_check(Settings.get_value("goals").stage_5 == 5, "and saved at once")
	player.stats.combo = 120
	await _seconds(0.05)
	_check(goals.get_highlights(3)[0] == "stage_5" and "combo" in goals.get_highlights(4), "what was close is worth a word")
	_check(goals.stages.size() == 5 and goals.stages[-1].combo == 120, "a stage remembers its best combo")
	player.stats.health = 0
	generator.stage = 10
	await _seconds(0.05)
	_check("stage_10" not in goals.reached, "the dead reach nothing")
	goals.save()
	_check(Settings.get_value("goals").combo == 120, "the best of all runs is kept")
	await _seconds(toast.STAY_SECONDS + 0.1)
	_check(not toast.visible, "the announcement goes away")
	# As a next run would find it.
	var next: Node = generator.Goals.new()
	_check(next.before.stage_5 == 5, "what is reached stays reached")
	next.free()
	for damaged in [3, {"stage_5": "x", "combo": -4, "hard": 900, "nonsense": 1, 7: 7}, [1]]:
		Settings.config.set_value(Settings.SECTION, "goals", damaged)
		var saved: Dictionary = generator.Goals.get_saved()
		_check(saved.stage_5 == 0 and saved.combo == 0 and saved.hard in [0, 12] and saved.size() == generator.Goals.LIST.size(), "a damaged file is no trouble")


func _test_run_story() -> void:
	var menu: CanvasLayer = level.get_node("Menu")
	var generator: Path2D = player.get_node("Path2D")
	generator.is_endless = true
	Director.current_mode = Director.mode.ENDLESS
	generator.stage = 1
	player.stats.combo = 9
	await _seconds(0.05)
	player.stats.combo = 0
	generator.stage = 2
	for id: String in Player.Upgrades.LIST:
		for i in mini(Player.Upgrades.LIST[id].max, 3):
			player.add_upgrade(id)
	player.upgrades.da_capo = 0
	await _seconds(0.05)
	player.take_damage(10, _spawn("tremolo"))
	await get_tree().create_timer(menu.GAME_OVER_DELAY + 1.2, true, false, true).timeout
	_check(menu.run_node.visible and "A TREMOLO GOT YOU ON STAGE 2" in menu.results_node.text, "it is told who ended the run, and where")
	_check(menu.run_node.get_height(0) == 8 and menu.run_node.get_height(1) == 0, "the longest combo is the highest note")
	_check(menu.run_node.stages[1].lost == 10 and menu.run_node.heard == 2, "all stages are played back, also the last hit")
	_check((menu.buttons_node.get_node("Quit") as Control).get_global_rect().end.y < 1070.0 and menu.main_node.get_node("List").position.y > 0.0, "everything is on the screen")
	_check(menu.restart_node.has_focus(), "and one key starts the next run")
	menu.goals_button_node.grab_focus()
	menu._on_goals_pressed()
	_check(menu.goals_node.visible and not menu.main_node.visible, "the goals open from here too")
	menu._on_back_pressed()
	_check(menu.goals_button_node.has_focus() and not menu.goals_node.visible, "and close again")


func _test_boss_music() -> void:
	for piece: Dictionary in Bosses.LIST + [Story.SILENCE]:
		var turn: int = piece.song.size() / 2 if piece.has("second") else piece.song.size()
		Audio.set_boss(piece)
		var streams: AudioStreamSynchronized = Audio.boss_player.stream
		_check(streams.stream_count == maxi(turn, 3) + 2, "%s has drums, and a loop for every phrase up to the turn and for a chord" % piece.title)
		var length: float = streams.get_sync_stream(0).get_length()
		_check(absf(length / piece.beat - roundf(length / piece.beat)) < 0.001, "that are a whole number of beats long")
		for i in streams.stream_count:
			_check(is_equal_approx(streams.get_sync_stream(i).get_length(), length) and streams.get_sync_stream(i).loop, "all of them the same, and without an end")
		var to_beat: float = Audio.get_seconds_to_beat()
		_check(to_beat >= 0.0 and to_beat <= piece.beat, "the ring around the ship closes at its tempo")
		if not piece.has("second"):
			continue
		# After the turn, and with some after every phrase from then on, there is a set in another tempo.
		var second: Dictionary = piece.merged(piece.second, true)
		for first in range(turn, piece.song.size() if second.has("hurry") else turn + 1):
			second.beat = piece.second.get("beat", piece.beat) * second.get("hurry", 1.0) ** (first - turn)
			Audio.set_boss(second, first)
			length = Audio.boss_player.stream.get_sync_stream(0).get_length()
			_check(Audio.boss_player.stream.stream_count > 1 and absf(length / second.beat - 16.0 * roundf(length / second.beat / 16.0)) < 0.01 or piece.music == "gymnopedie", "%s has music for its second half" % piece.title)
	Audio.set_boss()


func _test_boss_music_follows() -> void:
	# The endless mode only plays the first phrases, but the chord comes with the last loop all the same.
	EnemyPiece.piece = Bosses.LIST[0].merged({"song": Bosses.LIST[0].song.slice(0, 2)}, true)
	Audio.set_boss(EnemyPiece.piece)
	var boss: EnemyNote = _spawn("piece")
	var playing: Callable = func() -> Array:
		return range(Audio.boss_player.stream.stream_count).filter(func(i: int) -> bool: return Audio._get_boss_target(i) > Audio.SILENT_DB)
	boss._process(0.0)
	_check(playing.call() == [0, 1] and Audio.boss_hush_db == 0.0, "the drums and the loop of the first phrase play while it attacks")
	boss._enter(boss.state.CALL)
	boss._process(0.0)
	_check(Audio.boss_hush_db == boss.HUSH_DB, "which steps back for the phrase")
	boss.is_called = true
	boss._enter(boss.state.ANSWER)
	boss._process(0.0)
	_check(Audio.boss_hush_db == boss.ANSWER_HUSH_DB, "and a little for the answer")
	for expected: Array in [[0, 2], [0, Audio.boss_player.stream.stream_count - 1]]:
		while boss.notes.size() > 1:
			boss._remove_note(0)
		boss._remove_note(0)
		boss._process(0.0)
		_check(playing.call() == expected and Audio.boss_hush_db == 0.0, "every phrase played back brings in the next loop")
	boss._die(Color.WHITE)
	Audio.set_boss()
	_check(playing.call() == [] and Audio.boss_player.playing, "in the end it fades")
	Audio._process(2.0)
	_check(not Audio.boss_player.playing, "and then costs nothing")
	EnemyPiece.piece = Bosses.LIST[0]


func _test_boss_waits_for_beat() -> void:
	EnemyPiece.piece = Bosses.LIST[7]
	Audio.set_boss(EnemyPiece.piece)
	Audio.counts_beats = true
	var boss: EnemyNote = _spawn("piece")
	boss.set_process(false)
	boss._enter(boss.state.CALL)
	while Audio.is_on_beat():
		await get_tree().process_frame
	boss.to_beat = Audio.get_seconds_to_beat()
	boss._process(0.001)
	_check(boss.sounded == 0, "a phrase doesn't begin between two beats")
	var given_up: int = Time.get_ticks_msec() + 3000
	while boss.sounded == 0 and Time.get_ticks_msec() < given_up:
		await get_tree().process_frame
		boss._process(0.001)
	_check(boss.sounded == 1 and Audio.is_on_beat(), "but on the next one")
	Audio.counts_beats = false
	Audio.set_boss()
	EnemyPiece.piece = Bosses.LIST[0]


## Plays phrases back until so many are done.
func _play_phrases(boss: EnemyNote, count: int) -> void:
	while boss.phrase < count:
		boss.is_called = true
		boss._remove_note(0)


## Halfway through everything stops, and then a boss is another one.
func _test_boss_turns() -> void:
	var hud: CanvasLayer = level.get_node("Hud")
	for piece in Bosses.LIST:
		var second: Dictionary = piece.second
		var title: float = hud.transition_node.FONT.get_string_size(second.act, HORIZONTAL_ALIGNMENT_LEFT, -1, hud.transition_node.FONT_SIZE).x
		_check(title < 1750.0, "%s fits on the screen" % second.act)
		var beats: float = second.get("beat", piece.beat) / second.get("unit", piece.unit)
		_check(is_equal_approx(beats, roundf(beats)), "%s keeps time with its drums" % second.act)
		_check(Chord.get_chord_name(_notes(second.get("chord", piece.chord))) != "", "%s ends with a real chord" % second.act)
	EnemyPiece.piece = Bosses.LIST[1]
	Audio.set_boss(EnemyPiece.piece)
	var boss: EnemyNote = _spawn("piece")
	boss.set_process(false)
	var singer: EnemyNote = _spawn("note")
	var orb: Hazard = boss._add(Hazard.shape.ORB, 0.0, 9.0)
	_play_phrases(boss, boss.get_turn() - 1)
	_check(not boss.is_turned and not singer.is_queued_for_deletion(), "the first half is as it was")
	_play_phrases(boss, boss.get_turn())
	_check(boss.is_turning() and orb.is_queued_for_deletion() and singer.is_queued_for_deletion(), "when a boss turns, everything else stops")
	_check(hud.transition_node.title == "C MAJOR", "and nobody can miss it")
	boss._process(boss.TURN_SECONDS - 0.1)
	_check(Audio.boss_first == boss.phrase and Audio.boss_player.stream.stream_count == 5, "and to other music")
	_check(boss.has_woken and boss.base_color == EnemyPiece.piece.second.color, "it wakes up in another color")
	_check(get_tree().get_nodes_in_group("hazards").all(func(hazard: Node) -> bool: return hazard.is_queued_for_deletion()), "but attacks only after that")
	boss._process(0.2)
	_check(not boss.is_turning() and get_tree().get_nodes_in_group("hazards").any(func(hazard: Hazard) -> bool: return hazard.holder == null), "with something new")
	boss._enter(boss.state.KNOCK)
	_check(not boss.is_turning(), "and it only turns once")
	_play_phrases(boss, boss.song.size())
	_check(Chord.get_chord_name(boss.notes) == "C major", "the Fifth ends in major")
	_check(EnemyPiece.piece.chord == [Note.tone.C, Note.tone.DS, Note.tone.G], "and begins in minor the next time")

	EnemyPiece.piece = Bosses.LIST[3]
	Audio.set_boss(EnemyPiece.piece)
	var king: EnemyNote = _spawn("piece")
	king.set_process(false)
	_play_phrases(king, king.get_turn())
	king._process(king.TURN_SECONDS - 0.1)
	var beat: float = king.data.beat
	_play_phrases(king, king.get_turn() + 1)
	_check(king.data.beat < beat and king.data.beat < Bosses.LIST[3].beat, "the Mountain King plays faster and faster")

	EnemyPiece.piece = Bosses.LIST[6].merged({"song": Bosses.LIST[6].song.slice(0, 3)}, true)
	var guest: EnemyNote = _spawn("piece")
	guest.set_process(false)
	_play_phrases(guest, 3)
	_check(guest.get_turn() == -1 and not guest.is_turned, "a guest in the endless mode only plays the beginning")
	EnemyPiece.piece = Story.SILENCE
	_check(_spawn("piece").get_turn() == -1, "and the Silence has enough attacks as it is")
	Audio.set_boss()
	EnemyPiece.piece = Bosses.LIST[0]


## Whatever they throw is announced, nothing hurts at once, and all of it is over before long.
func _test_second_attacks() -> void:
	for difficulty in 3:
		player.get_node("Path2D").difficulty = Director.EnemyGenerator.DIFFICULTIES[difficulty]
		for piece in Bosses.LIST:
			EnemyPiece.piece = piece
			var boss: EnemyNote = _spawn("piece")
			boss.set_process(false)
			_play_phrases(boss, boss.get_turn())
			get_tree().call_group("hazards", "free")
			for i in range(boss.phrase, boss.song.size()):
				boss.phrase = i
				boss._warn()
				var hazards: Array = get_tree().get_nodes_in_group("hazards")
				_check(hazards.size() > 0 and hazards.all(func(hazard: Hazard) -> bool: return hazard.warning - hazard.shown_from >= 0.6), "%s warns long enough" % piece.second.act)
				_check(boss._get_rest() < 5.0, "%s doesn't take forever" % piece.second.act)
				get_tree().call_group("hazards", "free")
			boss.free()
	EnemyPiece.piece = Bosses.LIST[0]


func _test_curved_ways() -> void:
	var petal: Hazard = Hazard.new()
	petal.kind = Hazard.shape.ORB
	petal.velocity = Vector2(400, 0)
	petal.position = Vector2(-1000, -500)
	petal.life = 2.0
	petal.pull = 400.0
	petal.swirl = 0.5
	level.add_child(petal)
	petal.set_physics_process(false)
	var ways: Array = [0.5, 1.0, 1.5].map(func(at: float) -> Vector2: return petal.position + petal._get_path(at) - petal._get_path(0.0))
	_check(petal.touches(ways[1], 1.0) and not petal.touches(ways[1], 0.0), "it can be seen where a petal is going to be")
	for i in 60:
		petal._physics_process(1.0 / 60.0)
	_check(petal.position.distance_to(ways[1]) < 2.0, "and it gets there")
	_check(petal.touches(ways[2], 0.5), "also from the middle of its way")
	for i in 57:
		petal._physics_process(1.0 / 60.0)
	_check(petal.position.distance_to(Vector2(-1000, -500)) < 120.0, "and then it comes home")

	var beam: Hazard = Hazard.new()
	beam.kind = Hazard.shape.BEAM
	beam.position = Vector2(-1000, -500)
	beam.life = 2.0
	beam.size = 500.0
	beam.spin = 1.0
	beam.is_tide = true
	level.add_child(beam)
	beam.set_physics_process(false)
	for i in 60:
		beam._physics_process(1.0 / 60.0)
	_check(absf(beam.rotation - 2.0 / PI) < 0.02, "the light goes out")
	_check(beam.touches(beam.position + Vector2(300, 0), 0.99), "and will come back")
	for i in 58:
		beam._physics_process(1.0 / 60.0)
	_check(absf(beam.rotation) < 0.06, "to where it was")

	beam.is_tide = false
	beam.spin = 0.0
	beam.rotation = 0.0
	beam.age = 0.0
	beam.warning = 0.5
	beam.life = 0.0
	_check(beam.touches(beam.position + Vector2(300, 0), 0.6) and not beam.touches(beam.position + Vector2(300, 0)), "a line hurts nobody, but says that somebody comes")


## It never sounds from on top of the ship.
func _test_second_voice() -> void:
	EnemyPiece.piece = Bosses.LIST[4]
	var boss: EnemyNote = _spawn("piece")
	boss.set_process(false)
	boss.set_physics_process(false)
	var edge: Vector2 = Arena.HALF_SIZE - Vector2(60, 60)
	for ship: Vector2 in [Vector2.ZERO, edge, -edge, Vector2(edge.x, 0), Vector2(0, -edge.y)]:
		player.position = ship
		boss.position = ship + Vector2(-700.0 if ship.x > 0.0 else 700.0, 0)
		var place: Vector2 = boss._get_other_place()
		_check(place.distance_to(ship) > 600.0 and Rect2(-Arena.HALF_SIZE, Arena.HALF_SIZE * 2.0).has_point(place), "the other voice has a place of its own with the ship at %s" % ship)
		_check(place != boss.position, "and it is another one")
	EnemyPiece.piece = Bosses.LIST[0]


func _test_dialog_click() -> void:
	var hud: CanvasLayer = level.get_node("Hud")
	var told: Array[bool] = [false]
	hud.dialog_advanced.connect(func() -> void: told[0] = true)
	hud.say("Click me.")
	await get_tree().process_frame
	var box: Rect2 = hud.dialog_node.get_global_rect()
	for at: Vector2 in [box.position - Vector2(50, 50), box.get_center(), box.get_center()]:
		var motion: InputEventMouseMotion = InputEventMouseMotion.new()
		motion.position = at
		motion.global_position = at
		Input.parse_input_event(motion)
		Input.flush_buffered_events()
		await get_tree().process_frame
		_check(hud.dialog_node.visible and not told[0], "a line stays until it is read")
		for pressed in [true, false]:
			_hold_mouse(pressed, MOUSE_BUTTON_LEFT)
		await get_tree().process_frame
	_check(told[0] and not hud.dialog_node.visible, "two clicks on it: the whole text, and on")


func _test_first_menu() -> void:
	var menu: CanvasLayer = level.get_node("Menu")
	menu._open(Menu.screen.TITLE)
	var shown: Array = menu.buttons_node.get_children().filter(func(button: Button) -> bool: return button.visible)
	_check(shown[0] == menu.tutorial_node and menu.tutorial_node.has_focus(), "a new player finds the tutorial first")
	for i in shown.size():
		_check(shown[i].get_node(shown[i].focus_neighbor_right) == shown[(i + 1) % shown.size()], "right leads through all buttons")
	Settings.set_value("story_chapter", 1)
	menu._show_main()
	_check(menu.story_node.has_focus(), "who has played a chapter goes on with the story")
	menu._on_settings_pressed()
	_check(menu.settings_list_node.find_child("MasterVolume").has_focus(), "the settings begin at the top")


func _test_game_over_help() -> void:
	var menu: CanvasLayer = level.get_node("Menu")
	var enemy: EnemyNote = _spawn("tremolo", _notes([Note.tone.C]), Vector2(500, 0))
	Director.current_mode = Director.mode.STORY
	Director.chapter = 0
	menu.director.generator.is_endless = false
	menu.director.hud.show_task("GO HOME", "It is late")
	menu._open(Menu.screen.PAUSE)
	_check(menu.results_node.visible and menu.results_node.text == "GO HOME\nIt is late", "a pause tells what there is to do")
	menu._close()
	player.killer = enemy
	await menu._on_player_died()
	_check(menu.results_node.text.contains("TREMOLO GOT YOU\n" + enemy.hint), "a lost chapter tells what would have helped")
	_check(menu.results_node.text.contains("easy") and not menu.goals_button_node.visible, "and that there is an easy one, but nothing of the endless mode")
	Director.current_mode = Director.mode.ENDLESS


func _test_boss_named_once() -> void:
	var hud: CanvasLayer = level.get_node("Hud")
	EnemyPiece.piece = Bosses.LIST[0]
	_spawn("piece")
	# The level began with one.
	hud.transition_node.title = ""
	hud.hold_banner("ODE TO JOY", "Dodge")
	await _seconds(0.1)
	_check(not hud.banner_title_node.visible and hud.banner_hint_node.is_visible_in_tree(), "the banner doesn't repeat the name over the bar of a boss")
	hud._flash_banner("E MAJOR", "", 1.0)
	await _seconds(0.05)
	_check(hud.banner_title_node.visible, "but other titles still come")
	hud.clear_banner()


func _test_lost_health() -> void:
	var bar: Control = level.get_node("Hud").health_bar_node
	bar.show_health(10, 10)
	bar.show_health(2, 10)
	bar.show_health(0, 10)
	_check(bar.flash == 1.0 and bar.lost_from == 2, "only the health of the last hit lights up")


func _test_sforzando() -> void:
	var near: EnemyNote = _spawn("note", _notes([Note.tone.D]), Vector2(600, 300))
	var far: EnemyNote = _spawn("note", _notes([Note.tone.D]), Vector2(600, 480))
	for count in 3:
		near.push_velocity = Vector2.ZERO
		far.push_velocity = Vector2.ZERO
		player.resonate(_spawn("note", _notes([Note.tone.C])), Note.new(Note.tone.C))
		_check((near.push_velocity.length() > 0.0) == (count > 0), "with %d a right note throws back those around it" % count)
		_check((far.push_velocity.length() > 0.0) == (count > 1), "and with %d those further away" % count)
		player.add_upgrade("sforzando")


func _test_rubato_hits() -> void:
	player.add_upgrade("rubato")
	player.rubato = 1.0
	var others: Array = []
	for i in 3:
		others.append(_spawn("note", _notes([Note.tone.D]), Vector2(-300 - 60 * i, 0)))
	_shoot(_spawn("note", _notes([Note.tone.C])), Note.tone.C)
	await _seconds(0.3)
	_check(not is_instance_valid(others[0]) and not is_instance_valid(others[1]) and is_instance_valid(others[2]), "the throw hits the two nearest")


func _test_last_ones() -> void:
	var generator: Path2D = player.get_node("Path2D")
	var arena: Arena = level.get_node("Arena")
	var get_words: Callable = func() -> Array:
		return arena.get_children().filter(func(child: Node) -> bool: return child is Label and not child.is_queued_for_deletion()).map(func(label: Label) -> String: return label.text)
	_check(generator._get_left_over() == 0, "the story waits for an empty field")
	generator.is_endless = true
	generator.stage = 1
	_check(generator._get_left_over() == 1, "the first stage keeps one enemy on the field")
	generator.stage = 4
	_check(generator._get_left_over() == generator.LEFT_OVER, "and later ones a few")
	generator.next_step = 4
	generator.waiting.assign([{"kind": "triad", "weight": 1.0}])
	_spawn("note")
	generator._physics_process(0.0)
	_check(get_words.call().is_empty(), "a new chord is not the end of a stage")
	generator.next_step = 5
	generator.waiting.assign([generator.TIMELINE[4]])
	generator._physics_process(0.0)
	_check(get_words.call() == ["LAST ONE"], "the end of a stage is announced")
	generator._physics_process(0.0)
	_check(get_words.call().size() == 1, "once")
	get_tree().call_group("enemies", "free")
	generator._physics_process(0.0)
	_check(get_words.call() == ["LAST ONE", "STAGE CLEAR"], "and so is the last kill")
	generator._count_down(5)
	generator._count_down(4)
	_check(get_words.call().size() == 2, "more of them, or many, are not counted")
	generator._count_down(3)
	_check(get_words.call()[-1] == "3 LEFT", "but the last three are")
	player.stats.health = 0
	generator._count_down(0)
	_check(get_words.call()[-1] == "3 LEFT", "the dead have cleared nothing")
	generator.stop()


## The flash of the ship that breaks would be a white disc with its light still on.
func _test_breath_after_death() -> void:
	_start_rule(5)
	player.unbreakable = false
	player.take_damage(99)
	_check(player.light_node.energy < 0.5, "the light of the ship stays low when it is gone")


## A shot can still be on its way to a friend when the ship is lost.
func _test_friend_after_end() -> void:
	var rule: Node2D = _start_rule(3)
	rule._call()
	var friend: EnemyNote = rule.friend
	player.unbreakable = false
	player.take_damage(99)
	var combo: int = player.stats.combo
	for tone in rule.CALLS[0]:
		_shoot(friend, tone)
	_check(player.stats.combo <= combo + 3, "a friend gives nothing more when the chapter is over")


## What is gone already, like the choir when a boss turns, was not taken by the chord.
func _test_strike_counts_once() -> void:
	for i in 3:
		_spawn("note", _notes([Note.tone.B]), Vector2(300, i * 100)).queue_free()
	var strike: Node2D = Player.CHORD_ATTACK_SCENE.instantiate()
	strike.notes = _notes([Note.tone.C, Note.tone.E, Note.tone.G])
	strike.radius = 900.0
	level.add_child(strike)
	strike.radius = 900.0
	strike._physics_process(0.0)
	_check(strike.kills == 0 and player.stats.best_strike == 0, "a chord only counts what it took")


## A quarter that is gone without having been played takes its pair along.
func _test_halves_gone() -> void:
	var rule: Node2D = _start_rule(7)
	_spawn_in_rule("half", [Note.tone.C, Note.tone.E, Note.tone.G], Vector2(500, 0)).take_note(0)
	rule.pairs[0].parts[0].free()
	await get_tree().process_frame
	await get_tree().process_frame
	_check(rule.pairs.is_empty(), "half of a pair that is gone is forgotten")
