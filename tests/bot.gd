extends Node
## Plays endless mode through the real mouse and keys, with the eyes and hands of a person, and tells how far it
## got. It stands still, only runs away, or kites: shoot, step back, shoot, step back. Kiting has to be the best
## by far on every difficulty, and easy has to stay easy for a beginner.
##     godot --headless --fixed-fps 30 res://tests/Bot.tscn -- [stand|run|kite] [easy|normal|hard] [beginner] [runs] [from=seed]
## With story=3, boss=5, concert or tutorial it plays that instead, and tells whether it got to the end.
## With with=rubato,cadence it owns these duets and what they need from the start, to see how strong they are.
## Without a style or a difficulty it plays all of them, one after the other. That takes a few minutes.

signal finished

const Director = preload("res://scenes/story/director.gd")
const EnemySilence = preload("res://scenes/enemies/enemy_silence/enemy_silence.gd")
const Menu = preload("res://scenes/ui/menu/menu.gd")
const Hazard = preload("res://scenes/enemies/enemy_piece/hazard.gd")
const Home = preload("res://scenes/story/rules/home.gd")
const Storm = preload("res://scenes/story/rules/storm.gd")
const LEVEL: String = "res://scenes/levels/level_test/LevelTest.tscn"
const STYLES: Array[String] = ["stand", "run", "kite"]
const DIFFICULTIES: Array[String] = ["easy", "normal", "hard"]
## Seconds it takes to read a new enemy, to go on to the next note of a chord and to press the same key again,
## and how many notes are wrong.
const PRACTISED: Dictionary = {"read": 0.45, "next": 0.3, "repeat": 0.17, "mistakes": 0.04}
const BEGINNER: Dictionary = {"read": 0.9, "next": 0.6, "repeat": 0.28, "mistakes": 0.08}
## A run that still goes on by then ends here.
const LONGEST: float = 1200.0
## The mouse gets most of the way to where the eyes are in a fifth of a second.
const HAND_SPEED: float = 16.0
## With an enemy closer than this it steps back between two shots, for so many seconds and so far.
const SAFE_DISTANCE: float = 520.0
const STEP_SECONDS: float = 0.34
const STEP: float = 330.0
## Closer than this, an enemy is shot at even if that wakes a Rest.
const BITING_DISTANCE: float = 330.0
## With so many notes behind it, it flies them home.
const TAIL: int = 4

var style: String
## What it plays, and which chapter or boss of it.
var mode: Director.mode = Director.mode.ENDLESS
var chapter: int = 0
var director: Director
var is_won: bool
var hands: Dictionary = PRACTISED
var player: Player
var generator: Path2D
var time: float
var kills: int
var mouse: Vector2 = Vector2(960, 540)
var button_down: bool = false
## The enemy it plays, and how long its hands are still busy with the last note.
var enemy: EnemyNote
var busy: float
var stepping: float
var way_out: Vector2
var heading: float = 0.0
var look_in: float
var gifts: PackedStringArray = []
var chord: Array[Note] = []


func _ready() -> void:
	var styles: Array[String] = STYLES
	var difficulties: Array[String] = DIFFICULTIES
	var runs: int = 1
	var first: int = 0
	for word in OS.get_cmdline_user_args():
		if word in STYLES:
			styles = [word]
		elif word in DIFFICULTIES:
			difficulties = [word]
		elif word.begins_with("story=") or word.begins_with("boss="):
			mode = Director.mode.STORY if word.begins_with("story=") else Director.mode.BOSS
			chapter = int(word.get_slice("=", 1)) - 1
		elif word == "tutorial":
			mode = Director.mode.TUTORIAL
		elif word == "concert":
			mode = Director.mode.CONCERT
		elif word.begins_with("with="):
			gifts = word.trim_prefix("with=").split(",")
		elif word.begins_with("from="):
			first = int(word.trim_prefix("from="))
		elif word == "beginner":
			hands = BEGINNER
		else:
			runs = maxi(int(word), 1)
	set_process(false)
	# Before everything else in the level, and through its pauses.
	process_priority = -100
	process_mode = Node.PROCESS_MODE_ALWAYS
	Settings.path = "%s/chordstrike_bot_%d.cfg" % [OS.get_temp_dir(), OS.get_process_id()]
	Settings.config = ConfigFile.new()
	# The desktop's cursor can't be moved from here, but the game's own can.
	Settings.config.set_value(Settings.SECTION, "raw_input", DisplayServer.get_name() != "headless")
	Settings.config.save(Settings.path)
	get_window().size = Vector2i(1920, 1080)
	# Otherwise the first change of the scene would free the bot.
	get_tree().current_scene = null
	await get_tree().process_frame
	for difficulty in difficulties:
		for new_style in styles:
			for run in range(first, first + runs):
				style = new_style
				seed(run)
				await _play(DIFFICULTIES.find(difficulty), run)
				if mode != Director.mode.ENDLESS:
					print("%s %d %-6s %s: %s after %d s   progress %d   pieces %d   damage %d points" % [
						Director.mode.keys()[mode], chapter + 1, style, difficulty, "WON" if is_won else "lost", time, director.progress, director.pieces_played, player.stats.damage_taken])
					continue
				print("%-6s %-7s %5d s %5d kills  stage %2d %8d points   best combo %3d   health left %2d" % [
					style, difficulty, time, kills, generator.stage, player.stats.score, player.stats.max_combo, player.stats.health])
	DirAccess.remove_absolute(Settings.path)
	get_tree().quit()


func _play(difficulty: int, run: int) -> void:
	Settings.set_value("difficulty", difficulty)
	if mode != Director.mode.ENDLESS:
		# What the run before has won would count for this one too.
		for key in ["story_chapter", "bosses_beaten", "tutorial_done"]:
			Settings.set_value(key, Settings.defaults[key])
		Director.current_mode = mode
		Director.chapter = chapter
		Menu.skip_title = true
	get_tree().change_scene_to_file(LEVEL)
	await get_tree().scene_changed
	if mode == Director.mode.ENDLESS:
		await get_tree().process_frame
		_click_on(get_tree().current_scene.get_node("Menu/Main/List/Buttons/Endless"))
		await get_tree().scene_changed
	await get_tree().process_frame
	player = get_tree().get_first_node_in_group("players")
	generator = player.get_node("Path2D")
	director = get_tree().current_scene.get_node("Director")
	for duet in gifts:
		for id: String in Player.Upgrades.LIST[duet].needs + [duet]:
			player.add_upgrade(id)
	is_won = false
	generator.random.seed = run
	generator.spawned.connect(func(new_enemy: EnemyNote) -> void: new_enemy.died.connect(func() -> void: kills += 1))
	if Pointer.visible:
		mouse = Pointer.get_screen_position()
	if DisplayServer.get_name() == "headless":
		# Nobody is watching, and what is hidden isn't drawn.
		get_tree().current_scene.hide()
		get_tree().current_scene.get_node("Hud").hide()
	time = 0.0
	kills = 0
	enemy = null
	busy = 0.0
	stepping = 0.0
	look_in = 0.0
	chord.clear()
	set_process(true)
	await finished
	set_process(false)
	if button_down:
		_press_mouse(false)


func _process(delta: float) -> void:
	time += delta
	# The music plays in real time and the bot doesn't: a boss would wait half a minute for its next beat.
	Audio.counts_beats = not Audio.is_boss
	if player.stats.health == 0 or time >= LONGEST:
		finished.emit()
		return
	if mode != Director.mode.ENDLESS and _has_won():
		is_won = true
		finished.emit()
		return
	if get_tree().current_scene.get_node("Hud").dialog_node.visible:
		if button_down:
			_press_mouse(false)
		_press_key(KEY_SPACE)
		return
	# Eyes and hands don't slow down with the game.
	var real: float = delta / Engine.time_scale
	busy -= real
	stepping -= real
	look_in -= real
	var picker: Control = get_tree().current_scene.get_node("Hud").card_picker_node
	if picker.visible:
		if picker.age > picker.ARM_SECONDS + hands.read and picker.taken < 0:
			_press_note(Note.new(picker.TONES.slice(0, picker.ids.size()).pick_random()))
		return
	if player.chord_open:
		_choose_chord()
		return
	if mode == Director.mode.TUTORIAL and _follow_lesson():
		_move_mouse(real)
		return
	# Whoever only runs from the horde still has to get to it.
	if _get_errand() != Vector2.INF and style != "stand":
		enemy = null
	elif style != "run" or generator.is_practising:
		_shoot()
	if style != "stand":
		_walk()
	_move_mouse(real)


## The lessons without enemies: into the ring, and the flash.
func _follow_lesson() -> bool:
	var ring: Node2D = get_tree().get_first_node_in_group("goals")
	enemy = null if ring else enemy
	if ring:
		way_out = ring.global_position
		_press_mouse(true)
		return true
	if button_down:
		_press_mouse(false)
	if get_tree().current_scene.get_node("Hud").task_node.text.ends_with("FLASH") and player.flash_cooldown_node.is_stopped():
		_press_key(KEY_F)
	return false


func _has_won() -> bool:
	match mode:
		Director.mode.STORY:
			return Settings.get_value("story_chapter") > chapter
		Director.mode.TUTORIAL:
			return Settings.get_value("tutorial_done")
		Director.mode.BOSS:
			return Settings.get_value("bosses_beaten").size() > 0
	return director.pieces_played == Director.Bosses.LIST.size()


## Where a chapter of the story wants the ship to be: home, at a note that got lost, or out of the storm.
func _get_errand() -> Vector2:
	var rule: Node2D = director.rule
	if not is_instance_valid(rule) or rule.is_over:
		return Vector2.INF
	if rule is Storm and player.global_position.length() > rule.radius - 150.0:
		return Vector2.ZERO
	if rule is Home:
		if rule.tail.size() >= TAIL or rule.tail.size() + director.progress >= Story.CHAPTERS[chapter].amount:
			return rule.global_position
		if rule.lost:
			return rule.lost[0].place
	return Vector2.INF


## What is about to hurt it there, within so many seconds.
func _is_dangerous(place: Vector2, seconds: float) -> bool:
	for hazard: Hazard in get_tree().get_nodes_in_group("hazards"):
		for step in 8:
			if hazard.touches(place, seconds * step / 7.0):
				return true
	return false


func _get_enemies() -> Array:
	var enemies: Array = get_tree().get_nodes_in_group("enemies").filter(func(other: EnemyNote) -> bool: return not other.is_queued_for_deletion())
	enemies.sort_custom(func(a: EnemyNote, b: EnemyNote) -> bool: return _get_distance(a) < _get_distance(b))
	return enemies


func _get_distance(other: EnemyNote) -> float:
	return other.global_position.distance_to(player.global_position)


## Reads the nearest enemy, points at it and presses its key once it is marked.
func _shoot() -> void:
	var enemies: Array = _get_enemies()
	var playable: Array = enemies.filter(func(other: EnemyNote) -> bool:
		return other.notes and get_viewport().get_visible_rect().has_point(_to_screen(other.global_position)))
	var is_haunted: bool = enemies.any(func(other: EnemyNote) -> bool: return other.notes.is_empty() and _get_distance(other) < SAFE_DISTANCE * 1.4)
	if playable.is_empty() or is_haunted and _get_distance(playable[0]) > BITING_DISTANCE:
		enemy = null
		return
	# It stays with one enemy, unless another is much closer.
	if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or _get_distance(playable[0]) < _get_distance(enemy) * 0.6:
		enemy = playable[0]
		busy = maxf(busy, hands.read)
	if enemy is EnemySilence:
		if enemy.is_final():
			if player.stats.chord_charge >= 1.0 and busy <= 0.0:
				chord = Note.from_tones(enemy.final_chord)
				_press_key(KEY_C)
				busy = hands.read + hands.next
			return
		if enemy is Director.EnemyPiece and not enemy.is_called:
			return
	elif player.stats.chord_charge >= 1.0 and (playable.size() >= 4 or mode in [Director.mode.STORY, Director.mode.TUTORIAL] and playable.size() >= 2):
		_open_chord(enemies)
		return
	if busy > 0.0 or stepping > 0.0 or player.target_node.enemy != enemy:
		return
	var is_repeat: bool = enemy.notes.size() > 1 and enemy.notes[1].tone_played == enemy.notes[0].tone_played
	busy = hands.repeat if is_repeat else hands.next if enemy.notes.size() > 1 else hands.read
	_press_note(Note.new(Note.NOTE_NATURAL_TONES.pick_random()) if randf() < hands.mistakes else enemy.notes[0])
	if style == "kite" and _get_distance(enemies[0]) < SAFE_DISTANCE:
		stepping = STEP_SECONDS


## The chord that takes the most notes from the field.
func _open_chord(enemies: Array) -> void:
	var most: int = 0
	for root in 12:
		for quality in Chord.TRIADS:
			var tones: Array = [root, (root + Chord.TRIADS[quality][0]) % 12, (root + Chord.TRIADS[quality][1]) % 12]
			var count: int = 0
			for other: EnemyNote in enemies:
				count += other.notes.filter(func(note: Note) -> bool: return note.get_pitch_class() in tones).size()
			if count > most:
				most = count
				chord = Note.from_tones(tones)
	_press_key(KEY_C)
	busy = hands.read + hands.next


func _choose_chord() -> void:
	if busy <= 0.0 and chord:
		_press_note(chord.pop_front())
		busy = hands.next if chord else hands.read


## Away from whatever is close, but not into a wall.
func _walk() -> void:
	var enemies: Array = _get_enemies()
	# In front of a Rest there is nothing to shoot, only to keep away.
	var is_waiting: bool = enemy == null
	var is_leaving: bool = enemies and (style == "run" and not generator.is_practising or stepping > 0.0 or is_waiting and _get_distance(enemies[0]) < SAFE_DISTANCE)
	is_leaving = is_leaving or _get_errand() != Vector2.INF
	if _is_dangerous(player.global_position, 0.9):
		is_leaving = true
		stepping = maxf(stepping, 0.3)
	if not is_leaving:
		if button_down:
			_press_mouse(false)
		return
	# Nobody looks around again sixty times a second.
	if look_in <= 0.0:
		look_in = 0.1
		_find_way_out(enemies)
	if not button_down and mouse.distance_to(_to_screen(way_out)) < 120.0:
		_press_mouse(true)
		if style == "kite" and not is_waiting:
			_press_mouse(false)


func _find_way_out(enemies: Array) -> void:
	var least: float = INF
	var errand: Vector2 = _get_errand()
	for i in 48:
		var direction: Vector2 = Vector2.from_angle(TAU / 24.0 * i)
		# Between two hazards there is often only room for a small step.
		var step: float = STEP if i < 24 else STEP * 0.45
		var danger: float = 0.25 * absf(angle_difference(heading, direction.angle()))
		for share in [0.5, 1.0]:
			var place: Vector2 = player.global_position + direction * step * share
			var into_wall: Vector2 = (place.abs() - Arena.HALF_SIZE + Vector2(170, 170)).max(Vector2.ZERO)
			danger += into_wall.length() / 60.0
			if errand != Vector2.INF:
				danger += place.distance_to(errand) / 120.0
			if director.rule is Storm and director.rule.contains(place):
				danger += 4.0
			if _is_dangerous(place, 1.0):
				danger += 6.0
			for other: EnemyNote in enemies:
				danger += (230.0 / maxf(place.distance_to(other.global_position), 60.0)) ** 2
		if danger < least:
			least = danger
			way_out = player.global_position + direction * step
			heading = direction.angle()


func _move_mouse(real: float) -> void:
	var goal: Vector2 = mouse
	if style != "stand" and (style == "run" and not generator.is_practising or stepping > 0.0 or enemy == null):
		goal = _to_screen(way_out)
	elif is_instance_valid(enemy):
		goal = _to_screen(enemy.global_position)
	var next: Vector2 = mouse.lerp(goal, 1.0 - exp(-HAND_SPEED * real)).clamp(Vector2.ZERO, get_viewport().get_visible_rect().size)
	if next.distance_to(mouse) > 0.5:
		_send_motion(next)


func _to_screen(place: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform() * place


func _send_motion(to: Vector2) -> void:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.position = to
	event.global_position = to
	event.relative = to - mouse
	mouse = to
	Input.parse_input_event(event)


func _press_mouse(pressed: bool) -> void:
	button_down = pressed
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = mouse
	event.global_position = mouse
	Input.parse_input_event(event)


func _click_on(control: Control) -> void:
	_send_motion(control.get_global_rect().get_center())
	for pressed in [true, false]:
		await get_tree().process_frame
		_press_mouse(pressed)


func _press_note(note: Note) -> void:
	var natural: Note = note if note.is_natural() else Note.new(note.tone_played - 1)
	if not note.is_natural():
		_send_key(KEY_SHIFT, true)
	_press_key((InputMap.action_get_events("shoot-" + natural.get_note_tone())[0] as InputEventKey).physical_keycode)
	if not note.is_natural():
		_send_key(KEY_SHIFT, false)


func _press_key(key: Key) -> void:
	_send_key(key, true)
	_send_key(key, false)


func _send_key(key: Key, pressed: bool) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)
