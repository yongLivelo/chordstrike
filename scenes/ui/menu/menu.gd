extends CanvasLayer
## Title, pause and game over share this layout. The game is paused for as long as it is open.

enum screen {
	TITLE,
	PAUSE,
	GAME_OVER,
}
const Director = preload("res://scenes/story/director.gd")
const Bosses = preload("res://scenes/story/bosses.gd")
const Goals = preload("res://scenes/player/goals.gd")
const BEATEN_COLOR: Color = Color(0.4, 1.0, 0.75)
const GAME_OVER_DELAY: float = 1.3
## A click this soon was still meant for the ship, and must not hit QUIT.
const CLICK_GUARD: float = 0.35
## On the title the gap leaves room for the ship, which is in the middle of the screen.
const TITLE_GAP: float = 220.0
const GAP: float = 24.0
## Wide enough for three buttons next to each other, or only for one.
const TITLE_WIDTH: float = 1140.0
const BUTTON_WIDTH: float = 360.0
const LEVEL_NAMES: Dictionary = {
	"graphics": ["LOW", "MEDIUM", "HIGH"],
	"difficulty": ["EASY", "NORMAL", "HARD"],
	"camera": ["LOCKED", "MOUSE", "FREE"],
}

## Set by a restart, so the next run starts at once instead of at the title.
static var skip_title: bool = false
## Set after a boss, so the next one can be chosen at once.
static var opens_bosses: bool = false

@onready var player: Player = get_tree().get_first_node_in_group("players") as Player
@onready var main_node: Control = $Main
@onready var title_node: Label = $Main/List/Title
@onready var drifting_notes_node: Control = $DriftingNotes
@onready var subtitle_node: Label = $Main/List/Subtitle
@onready var results_node: Label = $Main/List/Results
@onready var gap_node: Control = $Main/List/Gap
@onready var dim_node: ColorRect = $Dim
@onready var buttons_node: Control = $Main/List/Buttons
@onready var resume_node: Button = $Main/List/Buttons/Resume
@onready var restart_node: Button = $Main/List/Buttons/Restart
@onready var story_node: Button = $Main/List/Buttons/Story
@onready var bosses_button_node: Button = $Main/List/Buttons/Bosses
@onready var endless_node: Button = $Main/List/Buttons/Endless
@onready var tutorial_node: Button = $Main/List/Buttons/Tutorial
@onready var main_menu_node: Button = $Main/List/Buttons/MainMenu
@onready var director: Director = $"../Director"
@onready var controls_node: Control = $Controls
@onready var note_keys_label_node: Label = $Controls/Notes/Key
@onready var settings_node: Control = $Settings
@onready var settings_list_node: Control = $Settings/Panel/List
@onready var back_node: Button = $Settings/Panel/List/Back
@onready var camera_node: Slider = settings_list_node.find_child("Camera")
@onready var chapters_node: Control = $Chapters
@onready var chapter_list_node: Control = $Chapters/Panel/List/Buttons
@onready var bosses_node: Control = $Bosses
@onready var boss_list_node: Control = $Bosses/Panel/List/Buttons
@onready var keys_node: Control = $Keys
@onready var key_list_node: Control = $Keys/Panel/List/Buttons
@onready var goals_node: Control = $Goals
@onready var goals_button_node: Button = $Main/List/Buttons/Goals
@onready var run_node: Control = $Main/List/Run

var current: screen
var is_best: bool = false
var panel_tween: Tween
## What opened the panel, and is highlighted again after it.
var opener: Control
## The action that gets the next key that is pressed.
var waiting_action: String = ""


func _ready() -> void:
	player.died.connect(_on_player_died)
	_setup_chapters()
	_setup_bosses()
	for button in find_children("*", "BaseButton"):
		button.gui_input.connect(_on_button_gui_input.bind(button))
		button.focus_entered.connect(Audio.play.bind("sfx/ui_move"))
		button.pressed.connect(Audio.play.bind("sfx/ui_click"))
	for action: String in Settings.KEY_ACTIONS:
		(key_list_node.get_node(action) as Button).pressed.connect(func() -> void:
			waiting_action = action
			_show_keys())
	_show_keys()
	_setup_settings()
	if _is_new():
		# Whoever is new starts at the top left.
		buttons_node.move_child(tutorial_node, story_node.get_index())
	for button: Button in buttons_node.get_children():
		button.focus_entered.connect(_describe.bind(button))
	var shows_bosses: bool = opens_bosses
	# Also when a restart came before the title did.
	opens_bosses = false
	if skip_title:
		skip_title = false
		_close()
		director.start()
	else:
		_open(screen.TITLE)
		if shows_bosses:
			bosses_button_node.grab_focus()
			_on_bosses_pressed()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and not visible and player.stats.health:
		_open(screen.PAUSE)
	elif what == NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready():
		_save_best()


## While a button in the list of keys waits for its new one.
func _input(event: InputEvent) -> void:
	if visible and current != screen.TITLE and title_node.age < CLICK_GUARD and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		return
	if not waiting_action or not event.is_pressed() or not (event is InputEventKey or event is InputEventMouseButton):
		return
	var key: int = event.physical_keycode if event is InputEventKey else -event.button_index
	if -key in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		# These two move the ship. Here such a click only means something else in the menu.
		waiting_action = ""
		_show_keys()
		return
	get_viewport().set_input_as_handled()
	if -key in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT] or key == 0:
		return
	if key != KEY_ESCAPE:
		Settings.set_key(waiting_action, key)
	waiting_action = ""
	_show_keys()


## Everywhere in the menu, and for the rest of the game.
func _show_keys() -> void:
	NoteKeys.read_keys()
	for action: String in Settings.KEY_ACTIONS:
		var key_name: String = "PRESS A KEY" if action == waiting_action else NoteKeys.get_key_name(action)
		(key_list_node.get_node(action) as Button).text = "%s :  %s" % [Settings.KEY_ACTIONS[action], key_name]
	note_keys_label_node.text = " ".join(NoteKeys.get_shoot_actions().map(NoteKeys.get_key_name))
	($Controls/Sharps/Key as Label).text = "HOLD %s" % NoteKeys.get_key_name("shift")
	($Controls/Chord/Key as Label).text = "KEY %s, THEN 3 NOTES" % NoteKeys.get_key_name("chord")
	($Controls/Flash/Key as Label).text = "KEY %s" % NoteKeys.get_key_name("flash")


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("pause"):
		return
	if settings_node.visible or chapters_node.visible or bosses_node.visible or keys_node.visible or goals_node.visible:
		_show_main()
	elif visible and current == screen.GAME_OVER and title_node.age > CLICK_GUARD:
		_on_main_menu_pressed()
	elif visible and current == screen.PAUSE:
		_close()
	elif not visible and player.stats.health:
		_open(screen.PAUSE)


func _open(which: screen) -> void:
	# Ctrl+C in a terminal ends the game without a word, but going there pauses it first.
	_save_best()
	current = which
	title_node.text = ["CHORDSTRIKE", "PAUSED", "GAME OVER"][which]
	title_node.drop()
	drifting_notes_node.visible = which == screen.TITLE
	subtitle_node.visible = which != screen.PAUSE
	results_node.add_theme_font_size_override("font_size", 24 if which == screen.PAUSE else 30)
	if which == screen.PAUSE:
		# What there is to do, for whoever comes back after a while. Empty in endless mode.
		results_node.text = "\n".join([director.hud.task_node.text, director.hud.task_hint_node.text]).strip_edges()
	results_node.visible = which == screen.GAME_OVER or which == screen.PAUSE and (director.generator.is_endless or results_node.text != "")
	if which == screen.PAUSE and director.generator.is_endless:
		var taken: PackedStringArray = director.hud.upgrades_node.text.split("\n", false)
		# In the first second the flight to stage 1 has not begun.
		results_node.text = "STAGE  %d" % maxi(director.generator.stage, 1)
		# Many of them would push the buttons off the screen in a list.
		for i in range(0, taken.size(), 7):
			results_node.text += "\n" + "     ".join(taken.slice(i, i + 7))
	run_node.visible = which == screen.GAME_OVER and director.generator.is_endless
	gap_node.custom_minimum_size.y = TITLE_GAP if which == screen.TITLE else GAP
	dim_node.color.a = [0.25, 0.72, 0.86][which]
	buttons_node.custom_minimum_size.x = BUTTON_WIDTH if which == screen.PAUSE else TITLE_WIDTH
	resume_node.visible = which == screen.PAUSE
	for button in [story_node, bosses_button_node, endless_node, tutorial_node]:
		button.visible = which == screen.TITLE
	goals_button_node.visible = which == screen.TITLE or which == screen.GAME_OVER and director.generator.is_endless
	restart_node.visible = which != screen.TITLE
	restart_node.text = "PLAY AGAIN" if which == screen.GAME_OVER else "RESTART"
	main_menu_node.visible = which != screen.TITLE
	_link_buttons()
	get_tree().call_group("hud", "hide")
	Pointer.set_aiming(false)
	if which == screen.TITLE:
		Audio.allowed_layers = Audio.LAYERS.size()
		Audio.set_boss()
		# Whoever has brought the song back hears it from then on.
		Audio.song = Audio.LOST_SONG if Settings.get_value("story_chapter") >= Story.CHAPTERS.size() else Audio.USUAL_SONG
	Audio.set_muffled(which != screen.TITLE)
	get_tree().paused = true
	show()
	_show_main()


## Left and right go through all buttons in the order they are read, over the end of a row and back to the start.
func _link_buttons() -> void:
	var shown: Array = buttons_node.get_children().filter(func(button: Button) -> bool: return button.visible)
	for i in shown.size():
		shown[i].focus_neighbor_left = shown[i].get_path_to(shown[i - 1])
		shown[i].focus_neighbor_right = shown[i].get_path_to(shown[(i + 1) % shown.size()])


## On the title, the line under the name of the game says what is behind the highlighted button.
func _describe(button: Button) -> void:
	if current != screen.TITLE:
		return
	match button:
		story_node:
			var reached: int = Settings.get_value("story_chapter")
			subtitle_node.text = "THE WORLD LOST ITS SONG. GO AND GET IT BACK."
			if reached >= Story.CHAPTERS.size():
				subtitle_node.text = "THE WORLD HUMS AGAIN. PLAY IT ONCE MORE?"
			elif reached > 0:
				subtitle_node.text = "NEXT: CHAPTER %d, %s" % [reached + 1, Story.CHAPTERS[reached].title]
		bosses_button_node:
			subtitle_node.text = "NINE FAMOUS PIECES OF MUSIC. THEY HIT BACK."
		endless_node:
			var difficulty: int = clampi(Settings.get_value("difficulty"), 0, 2)
			var best: int = Settings.get_value(Settings.BEST_SCORES[difficulty])
			subtitle_node.text = "HOW LONG CAN YOU LAST?" + ("  BEST ON %s: %d" % [LEVEL_NAMES.difficulty[difficulty], best] if best else "")
		tutorial_node:
			subtitle_node.text = "PLAY THE NOTE. STRIKE THE CHORD." if Settings.get_value("tutorial_done") else "NEW HERE? START WITH THIS. NO MUSIC LESSONS NEEDED."
		goals_button_node:
			subtitle_node.text = "%d OF %d REACHED. GOOD REASONS FOR ONE MORE RUN." % [Goals.count_reached(), Goals.LIST.size()]
		_:
			subtitle_node.text = {"Settings": "TOO FAST? TOO LOUD? TOO SHINY?", "Keys": "PUT EVERY NOTE WHERE YOUR FINGERS ARE.", "Quit": "ONE MORE SONG FIRST?"}.get(String(button.name), "")


func _close() -> void:
	hide()
	get_tree().call_group("hud", "show")
	Pointer.set_aiming(true)
	Audio.set_muffled(player.chord_open)
	get_tree().paused = false


## Whoever has got through a chapter doesn't need to be told where to begin.
func _is_new() -> bool:
	return not Settings.get_value("tutorial_done") and Settings.get_value("story_chapter") == 0


func _show_main() -> void:
	settings_node.hide()
	chapters_node.hide()
	bosses_node.hide()
	keys_node.hide()
	goals_node.hide()
	main_node.show()
	_fade_in(main_node)
	controls_node.visible = current != screen.GAME_OVER
	match current:
		screen.TITLE:
			(tutorial_node if _is_new() else story_node).grab_focus()
		screen.PAUSE:
			resume_node.grab_focus()
		screen.GAME_OVER:
			restart_node.grab_focus()
	if opener:
		opener.grab_focus()
		opener = null


func _show_panel(panel: Control) -> void:
	opener = get_viewport().gui_get_focus_owner()
	main_node.hide()
	controls_node.hide()
	panel.show()
	_fade_in(panel)


func _fade_in(panel: Control) -> void:
	if panel_tween:
		panel_tween.custom_step(1.0)
	# The game may have been paused in slow motion.
	panel_tween = create_tween().set_parallel().set_ignore_time_scale()
	panel_tween.tween_property(panel, "modulate:a", 1.0, 0.16).from(0.0)
	panel_tween.tween_property(panel, "position:y", 0.0, 0.2).from(26.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## One button per chapter. Those after the first unfinished one are locked.
func _setup_chapters() -> void:
	var reached: int = clampi(Settings.get_value("story_chapter"), 0, Story.CHAPTERS.size())
	for i in Story.CHAPTERS.size():
		var button: Button = chapter_list_node.get_child(i)
		button.disabled = i > reached
		button.focus_mode = Control.FOCUS_NONE if button.disabled else Control.FOCUS_ALL
		button.text = "%d   %s" % [i + 1, "?" if button.disabled else Story.CHAPTERS[i].title]
		var rank: String = str(Settings.get_value("story_ranks").get(Story.CHAPTERS[i].title, ""))
		if rank in Bosses.RANKS and not button.disabled:
			button.text += "   " + rank
			button.add_theme_color_override("font_color", Bosses.RANK_COLORS[rank])
		button.pressed.connect(_start.bind(Director.mode.STORY, i))


## All of them are open from the start, and those that are beaten are marked.
func _setup_bosses() -> void:
	var beaten: Array = Settings.get_value("bosses_beaten")
	var ranks: Dictionary = Settings.get_value("boss_ranks")
	var count: int = 0
	for i in Bosses.LIST.size():
		var button: Button = boss_list_node.get_child(i)
		var title: String = Bosses.LIST[i].title
		button.text = "%d   %s" % [i + 1, title]
		if title in beaten:
			count += 1
			# Those that were beaten before there were ranks have none.
			var rank: String = str(ranks.get(title, ""))
			button.text += "   " + (rank if rank in Bosses.RANKS else "*")
			button.add_theme_color_override("font_color", Bosses.RANK_COLORS.get(rank, BEATEN_COLOR))
		button.pressed.connect(_start.bind(Director.mode.BOSS, i))
	($Bosses/Panel/List/Beaten as Label).text = "%d OF %d BEATEN     S: WITHOUT A SCRATCH" % [count, Bosses.LIST.size()]
	var concert: Button = $Bosses/Panel/List/Concert
	concert.text = "THE WHOLE CONCERT: ALL %d IN A ROW     BEST %d" % [Bosses.LIST.size(), Settings.get_value("concert_best")]
	concert.pressed.connect(_start.bind(Director.mode.CONCERT))


func _start(which: Director.mode, chapter: int = 0) -> void:
	Director.current_mode = which
	Director.chapter = chapter
	Director.told = ""
	_on_restart_pressed()


## Every slider and switch is named after the setting it changes.
func _setup_settings() -> void:
	for control in settings_list_node.find_children("*", "Range") + settings_list_node.find_children("*", "CheckButton"):
		var key: String = String(control.name).to_snake_case()
		if control is Range:
			control.value = Settings.get_value(key)
			_show_value(control, key)
			control.value_changed.connect(func(value: float) -> void:
				Settings.set_value(key, value)
				_show_value(control, key)
				_update_sliders()
				Audio.play("sfx/ui_move"))
			_show_focus(control)
		else:
			control.button_pressed = Settings.get_value(key)
			control.toggled.connect(func(pressed: bool) -> void:
				Settings.set_value(key, pressed)
				_update_sliders())
	_update_sliders()


## A slider has no frame of its own, and at zero nothing of it would light up. So its row gets the frame of a switch.
func _show_focus(slider: Range) -> void:
	var row: Control = slider.get_parent()
	slider.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseMotion and event.relative and slider.editable:
			slider.grab_focus())
	slider.focus_entered.connect(row.queue_redraw)
	slider.focus_exited.connect(row.queue_redraw)
	row.draw.connect(func() -> void:
		if slider.has_focus():
			row.draw_style_box(row.get_theme_stylebox("focus", "CheckButton"), Rect2(Vector2.ZERO, row.size)))


## Every slider has a label next to it.
func _show_value(slider: Range, key: String) -> void:
	var text: String = "%d%%" % roundi(slider.value * 100.0)
	if key in LEVEL_NAMES:
		text = LEVEL_NAMES[key][int(slider.value)]
	elif key == "sensitivity":
		text = "%.2f" % slider.value
	elif key == "camera_edge":
		text = "%d PX" % slider.value
	(slider.get_parent().get_node("Value") as Label).text = text


## The desktop's own cursor has its own speed, so the slider only counts for raw input.
## The other two only count for a camera that is moved with the edges.
func _update_sliders() -> void:
	var is_free: bool = Settings.get_value("camera") == Settings.camera_mode.FREE
	var counts: Dictionary = {"Sensitivity": Settings.get_value("raw_input"), "CameraSpeed": is_free, "CameraEdge": is_free}
	for slider_name: String in counts:
		var slider: Slider = settings_list_node.find_child(slider_name)
		slider.editable = counts[slider_name]
		slider.focus_mode = Control.FOCUS_ALL if slider.editable else Control.FOCUS_NONE
		(slider.get_parent() as Control).modulate.a = 1.0 if slider.editable else 0.35


## The mouse moves the same highlight as the keyboard, but only by really moving: a menu that opens
## under a resting mouse keeps its own choice. Locked chapters can't be highlighted.
func _on_button_gui_input(event: InputEvent, button: BaseButton) -> void:
	if event is InputEventMouseMotion and event.relative and not button.disabled:
		button.grab_focus()


func _get_best_key() -> String:
	return Settings.BEST_SCORES[director.generator.DIFFICULTIES.find(director.generator.difficulty)]


## Whether this run is a new record, which is saved whenever play stops.
func _save_best() -> bool:
	director.generator.goals.save()
	# Another window of the game may have set a better one since.
	Settings.config.load(Settings.path)
	var best: int = Settings.get_value(_get_best_key())
	# Once it is saved, this run only equals the record.
	is_best = director.generator.is_endless and (player.stats.score > best or is_best and player.stats.score == best)
	if is_best:
		Settings.set_value(_get_best_key(), player.stats.score)
	return is_best


func _on_player_died() -> void:
	_save_best()
	await get_tree().create_timer(GAME_OVER_DELAY, true, false, true).timeout
	var stats: PlayerStats = player.stats
	var lines: PackedStringArray = []
	if Director.current_mode == Director.mode.STORY:
		subtitle_node.text = Story.CHAPTERS[Director.chapter].title
		# How close it was.
		lines.append(director.hud.task_node.text)
	elif Director.current_mode == Director.mode.CONCERT:
		subtitle_node.text = "%d OF %d PIECES" % [director.pieces_played, Bosses.LIST.size()]
	elif Director.current_mode == Director.mode.BOSS:
		subtitle_node.text = Bosses.LIST[Director.chapter].title
		lines.append("%d OF %d PHRASES" % [director.progress, Bosses.LIST[Director.chapter].song.size()])
	else:
		subtitle_node.text = "SCORE  %d" % stats.score
		lines.append("NEW BEST!" if _save_best() else "BEST  %d" % Settings.get_value(_get_best_key()))
		if player.get_verdict():
			lines.append(player.get_verdict() + " ON STAGE %d" % maxi(director.generator.stage, 1))
		run_node.show_run(director.generator.goals, stats, player.upgrades, player.killer.hint if player.get_verdict() else "")
	if not director.generator.is_endless:
		var seconds: int = int(stats.time_survived)
		lines.append("TIME  %d:%02d" % [seconds / 60, seconds % 60])
		lines.append("MAX COMBO  %d" % stats.max_combo)
		if stats.max_groove:
			lines.append("LONGEST ON THE BEAT  %d" % stats.max_groove)
		lines.append("ACCURACY  %d%%" % roundi(stats.get_accuracy() * 100.0))
		# What would have helped.
		if player.get_verdict():
			lines.append("\n%s\n%s" % [player.get_verdict(), player.killer.hint])
		if Director.current_mode == Director.mode.STORY and Settings.get_value("difficulty") != Settings.difficulty_level.EASY:
			lines.append("Too fast? There is an easy one in the settings.")
	results_node.text = "\n".join(lines)
	_open(screen.GAME_OVER)


func _on_resume_pressed() -> void:
	_close()


func _on_story_pressed() -> void:
	_show_panel(chapters_node)
	var reached: int = clampi(Settings.get_value("story_chapter"), 0, Story.CHAPTERS.size() - 1)
	(chapter_list_node.get_child(reached) as Button).grab_focus()


## The first that is not beaten yet is highlighted.
func _on_bosses_pressed() -> void:
	_show_panel(bosses_node)
	var beaten: Array = Settings.get_value("bosses_beaten")
	var next: int = Bosses.LIST.find_custom(func(piece: Dictionary) -> bool: return piece.title not in beaten)
	(boss_list_node.get_child(maxi(next, 0)) as Button).grab_focus()


func _on_endless_pressed() -> void:
	_start(Director.mode.ENDLESS)


func _on_tutorial_pressed() -> void:
	_start(Director.mode.TUTORIAL)


func _on_restart_pressed() -> void:
	skip_title = true
	_on_main_menu_pressed()


func _on_main_menu_pressed() -> void:
	director.generator.known_chords.clear()
	get_tree().paused = false
	get_tree().reload_current_scene()


func _on_settings_pressed() -> void:
	# A key changes this one during play.
	camera_node.set_value_no_signal(Settings.get_value("camera"))
	_show_value(camera_node, "camera")
	_update_sliders()
	_show_panel(settings_node)
	(settings_list_node.find_child("MasterVolume") as Slider).grab_focus()


func _on_keys_pressed() -> void:
	_show_panel(keys_node)
	(key_list_node.get_child(0) as Button).grab_focus()


func _on_goals_pressed() -> void:
	$Goals/Panel/List/All.refresh()
	($Goals/Panel/List/Reached as Label).text = "%d OF %d REACHED     THEY COUNT IN ENDLESS MODE" % [Goals.count_reached(), Goals.LIST.size()]
	_show_panel(goals_node)
	($Goals/Panel/List/Back as Button).grab_focus()


func _on_reset_keys_pressed() -> void:
	Settings.set_value("keys", {})
	Settings.apply_keys()
	_show_keys()


func _on_back_pressed() -> void:
	_show_main()


func _on_quit_pressed() -> void:
	get_tree().quit()
