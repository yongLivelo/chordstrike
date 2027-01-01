extends CharacterBody2D
class_name Player

signal died
signal note_played(note: Note)
signal chord_change(notes: Array[Note], is_open: bool)
signal chord_played(chord_name: String)

const Target = preload("res://scenes/player/target.gd")
const MoveMarker = preload("res://scenes/player/move_marker.gd")
const Upgrades = preload("res://scenes/player/upgrades.gd")
const Minimap = preload("res://scenes/ui/hud/minimap.gd")
const NOTE_SHOT_SCENE: PackedScene = preload("res://scenes/skills/note_shot/NoteShot.tscn")
const CHORD_ATTACK_SCENE: PackedScene = preload("res://scenes/skills/chord_attack/ChordAttack.tscn")
const ACCELERATION: float = 7000.0
const TURN_SPEED: float = 22.0
const MUZZLE_DISTANCE: float = 90.0
const CHORD_TIME_SCALE: float = 0.22
## Real seconds a full meter lasts while choosing a chord.
const CHORD_SECONDS: float = 6.0
const DAMAGE_PUSH_RADIUS: float = 420.0
const FLASH_DISTANCE: float = 600.0
## How far from the way of a flash an enemy loses a note, and from the ship or a hit enemy a note can jump.
const GLISSANDO_REACH: float = 150.0
const OSTINATO_REACH: float = 900.0
const RESONANCE_REACH: float = 520.0
## From one enemy to the next, so that a chain can be seen and heard running along.
const JUMP_SECONDS: float = 0.07
## With SFORZANDO: how far around the enemy that was hit, for the first card and for each more, and how hard.
const SFORZANDO_REACH: float = 380.0
const SFORZANDO_MORE_REACH: float = 170.0
const SFORZANDO_PUSH: float = 850.0
## With RUBATO: how far to fly for one throw, how far that reaches and how hard it is. About four steps back between
## two shots, so it is for those who kite, and whoever stands still never gets it.
const RUBATO_WAY: float = 1300.0
const RUBATO_REACH: float = 620.0
const RUBATO_PUSH: float = 1500.0
const RUBATO_HITS: int = 2
## With PORTAMENTO: seconds for each enemy on the way, and what is always left to wait.
const PORTAMENTO_SECONDS: float = 3.0
const SHORTEST_FLASH_WAIT: float = 2.0
const CADENCE_CHARGE: float = 0.5

@onready var nav_agent_node: NavigationAgent2D = $NavigationAgent2D
@onready var cooldown_node: Timer = $Cooldown
@onready var flash_cooldown_node: Timer = $FlashCooldown
@onready var invincibility_node: Timer = $Invincibility
@onready var animation_player_node: AnimationPlayer = $AnimationPlayer
@onready var ship_node: Node2D = $Ship
@onready var light_node: PointLight2D = $PointLight2D
@onready var trail_node: GPUParticles2D = $Trail
@onready var camera_node: Camera2D = $Camera2D
@onready var target_node: Target = $Target
@onready var move_marker_node: MoveMarker = $MoveMarker
@export var stats: PlayerStats

var is_moving: bool = false
## The minimap, if the button went down on it. Then the cursor means places on that and not on the floor, also
## when it leaves the map while the button is held.
var pressed_minimap: Minimap
var queued_note: Note
## What was marked when its key was pressed, and whether that was too early for a wrong note to count.
var queued_target: EnemyNote
var queued_early: bool = false
var queued_on_beat: bool = false
var chord_open: bool = false
var chord_introduced: bool = false
## In the tutorial hits throw enemies back but cost nothing.
var unbreakable: bool = false
var chord_notes: Array[Note] = []
## What was picked in this run, and how many times. See upgrades.gd.
var upgrades: Dictionary = {}
var last_combo: int = 0
## How much of the way for the next throw of RUBATO is behind it, from 0 to 1.
var rubato: float = 0.0
## The enemy that took the last health.
var killer: EnemyNote


func _ready() -> void:
	if stats:
		stats = stats.duplicate()
		stats.reset()
	stats.combo_change.connect(Audio.set_intensity)
	stats.combo_change.connect(_on_combo_change)
	stats.chord_charge_change.connect(_on_chord_charge_change)
	Audio.set_intensity(0)
	# Nobody looks down at the keys to see whether they can get away.
	flash_cooldown_node.timeout.connect(Audio.play.bind("sfx/ui_click", 2.0, -8.0))
	# The last run may have ended in slow motion.
	Engine.time_scale = 1.0


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action("move"):
		# Asking for the action covers both mouse buttons: letting go of one doesn't stop the other.
		is_moving = Input.is_action_pressed("move")
		if event.is_pressed():
			# Set here too, so that even a click shorter than one physics frame counts.
			var minimap: Minimap = get_tree().get_first_node_in_group("minimap")
			pressed_minimap = minimap if minimap and minimap.has_pointer() else null
			nav_agent_node.target_position = _get_pointed_position()
			move_marker_node.close_in()
			get_tree().call_group("arena", "ripple", _get_pointed_position(), Color.WHITE, 0.3)

	if event.is_action_pressed("chord"):
		if chord_open:
			_close_chord()
		else:
			_open_chord()

	if event.is_action_pressed("flash"):
		_flash()

	for note in Note.all_natural_tones():
		if event.is_action_pressed("shoot-" + note.get_note_tone()):
			if Input.is_action_pressed("shift"):
				note.turn_accidental()
			if chord_open:
				_add_chord_note(note)
			else:
				# Pressed during the cooldown, a note waits for it to end instead of getting lost.
				queued_note = note
				queued_target = target_node.enemy
				queued_early = target_node.closed < 1.0
				queued_on_beat = Audio.is_on_beat()
				target_node.aimed_from = Pointer.get_screen_position()
				# A place that was only clicked is forgotten. A held button moves the ship on after the stop.
				nav_agent_node.target_position = global_position
				_shoot_queued_note()


func _process(delta: float) -> void:
	ship_node.rotation = lerp_angle(ship_node.rotation, _get_aim(target_node.enemy), 1.0 - exp(-TURN_SPEED * delta))
	stats.time_survived += delta
	if chord_open:
		var real_delta: float = delta / Engine.time_scale
		stats.chord_charge -= real_delta / CHORD_SECONDS
		if stats.chord_charge == 0.0:
			_close_chord()


func _physics_process(delta: float) -> void:
	# The button may have been released while the game was paused.
	is_moving = is_moving and Input.is_action_pressed("move")
	if is_moving:
		nav_agent_node.target_position = _get_pointed_position()

	var desired: Vector2 = Vector2.ZERO
	# A shot holds the ship in place until the next one is possible.
	if cooldown_node.is_stopped() and not nav_agent_node.is_navigation_finished():
		# Easing into the destination stops the ship from overshooting and jittering on the spot.
		var speed: float = minf(stats.base_speed, nav_agent_node.distance_to_target() * 10.0)
		desired = global_position.direction_to(nav_agent_node.get_next_path_position()) * speed
	velocity = velocity.move_toward(desired, ACCELERATION * delta)
	move_and_slide()
	global_position = global_position.clamp(-Arena.HALF_SIZE, Arena.HALF_SIZE)
	if has_upgrade("rubato") and rubato < 1.0:
		rubato = minf(rubato + velocity.length() * delta / RUBATO_WAY, 1.0)
		if rubato == 1.0:
			Audio.play("sfx/ui_click", 1.6, -8.0)
	trail_node.amount_ratio = clampf(velocity.length() / stats.base_speed, 0.0, 1.0)


## Where the cursor sends the ship.
func _get_pointed_position() -> Vector2:
	return pressed_minimap.get_pointed_position() if pressed_minimap else Pointer.get_world_position()


## From the ship to where it was sent. Empty when it is there.
func get_way() -> PackedVector2Array:
	if nav_agent_node.is_navigation_finished():
		return []
	var way: PackedVector2Array = [global_position]
	way.append_array(nav_agent_node.get_current_navigation_path().slice(nav_agent_node.get_current_navigation_path_index()))
	return way


## A jump toward the cursor, through everything on the way. A cursor that is near enough is where it ends.
func _flash() -> void:
	if not flash_cooldown_node.is_stopped():
		Audio.play("sfx/ui_move", 0.6)
		return
	flash_cooldown_node.start()
	var start: Vector2 = global_position
	var jump: Vector2 = (Pointer.get_world_position() - start).limit_length(FLASH_DISTANCE)
	global_position = (start + jump).clamp(-Arena.HALF_SIZE, Arena.HALF_SIZE)
	# As after a shot, a place that was only clicked is forgotten, and a held button moves the ship on.
	nav_agent_node.target_position = global_position
	camera_node.glide(global_position - start)
	var passed: int = 0
	for enemy: EnemyNote in get_tree().get_nodes_in_group("enemies"):
		var nearest: Vector2 = Geometry2D.get_closest_point_to_segment(enemy.global_position, start, global_position)
		if nearest.distance_to(enemy.global_position) < GLISSANDO_REACH and not enemy.is_queued_for_deletion():
			passed += 1
			if has_upgrade("glissando"):
				enemy.take_note(0)
	stats.best_flash = maxi(stats.best_flash, passed)
	if passed and has_upgrade("portamento"):
		# Starting it with other seconds also changes how long it takes the next time.
		var usual: float = flash_cooldown_node.wait_time
		flash_cooldown_node.start(maxf(usual - PORTAMENTO_SECONDS * passed, SHORTEST_FLASH_WAIT))
		flash_cooldown_node.wait_time = usual
		Audio.play("sfx/combo", 1.0 + 0.2 * mini(passed, 5))
		get_tree().call_group("arena", "popup", global_position + Vector2(0, -150), "FLASH IN %d" % ceili(flash_cooldown_node.time_left), Color.GOLD)
	Audio.play("sfx/chord_open", 1.8)
	get_tree().call_group("arena", "burst", start, ship_node.color, 0.6)
	get_tree().call_group("arena", "streak", start, global_position, ship_node.color)
	get_tree().call_group("arena", "ripple", global_position, Color.WHITE, 0.8)


func _shoot_queued_note() -> void:
	if not queued_note or not cooldown_node.is_stopped():
		return
	var note: Note = queued_note
	queued_note = null
	cooldown_node.start()
	_play_note(note)

	# If the enemy it was meant for has died since, it goes to the one marked now, as a note that was played early.
	var is_gone: bool = not is_instance_valid(queued_target)
	var enemy: EnemyNote = target_node.enemy if is_gone else queued_target
	# Going through the angle gives a usable direction even with the mouse exactly on the ship.
	var direction: Vector2 = Vector2.from_angle(_get_aim(enemy))
	var note_shot_instance: Area2D = NOTE_SHOT_SCENE.instantiate()
	note_shot_instance.position = global_position + direction * MUZZLE_DISTANCE
	note_shot_instance.direction = direction
	note_shot_instance.note = note
	note_shot_instance.target = enemy
	note_shot_instance.is_early = is_gone or queued_early
	note_shot_instance.is_on_beat = queued_on_beat
	get_tree().current_scene.add_child(note_shot_instance)
	stats.notes_played += 1

	velocity = Vector2.ZERO
	ship_node.rotation = direction.angle()
	ship_node.recoil = 1.0
	camera_node.shake(0.08)


## To the enemy, or to the cursor when there is none.
func _get_aim(enemy: EnemyNote) -> float:
	return global_position.angle_to_point(enemy.global_position if enemy else Pointer.get_world_position())


func _play_note(note: Note) -> void:
	Audio.play("notes/" + note.get_note_tone())
	_set_color(note.get_color())
	note_played.emit(note)


func _set_color(color: Color) -> void:
	ship_node.color = color
	light_node.color = Color.WHITE.lerp(color, 0.35)
	trail_node.modulate = color


func _open_chord() -> void:
	if stats.chord_charge < 1.0:
		Audio.play("sfx/ui_move", 0.6)
		return
	chord_open = true
	queued_note = null
	Engine.time_scale = CHORD_TIME_SCALE
	Audio.set_muffled(true)
	Audio.play("sfx/chord_open")
	chord_change.emit(chord_notes, true)


## Whatever is left in the meter is kept, but it has to be full again to open the next chord.
func _close_chord() -> void:
	chord_open = false
	chord_notes = []
	Engine.time_scale = 1.0
	Audio.set_muffled(false)
	chord_change.emit(chord_notes, false)


func _add_chord_note(note: Note) -> void:
	for other in chord_notes:
		if other.get_pitch_class() == note.get_pitch_class():
			return
	chord_notes.append(note)
	_play_note(note)
	chord_change.emit(chord_notes, true)
	if chord_notes.size() == Chord.SIZE:
		_strike_chord()


func _strike_chord() -> void:
	var chord_name: String = Chord.get_chord_name(chord_notes)
	if chord_name:
		stats.chords_struck += 1
		var chord_attack_instance: Node2D = CHORD_ATTACK_SCENE.instantiate()
		chord_attack_instance.position = global_position
		chord_attack_instance.notes = chord_notes
		get_tree().current_scene.add_child(chord_attack_instance)
		camera_node.shake(0.7)
	else:
		Audio.play("sfx/chord_fail")
	chord_played.emit(chord_name)
	stats.chord_charge = 0.0
	_close_chord()


func take_damage(amount: int = 1, from: EnemyNote = null) -> void:
	if not invincibility_node.is_stopped() or stats.health == 0:
		return
	if not unbreakable:
		stats.health -= amount
		stats.damage_taken += amount
		if stats.health == 0 and has_upgrade("da_capo"):
			upgrades.da_capo = 0
			get_tree().call_group("hud", "show_upgrades", upgrades)
			stats.health = Upgrades.DA_CAPO_HEALTH
			Audio.play("sfx/chord_strike")
			get_tree().call_group("arena", "burst", global_position, Color.GOLD, 3.0)
			get_tree().call_group("hud", "show_banner", "DA CAPO", "From the beginning. Once.")
	invincibility_node.start()
	animation_player_node.play("player_damage")
	camera_node.shake(0.65)
	# Room to breathe: everything close is thrown back.
	for enemy in get_tree().get_nodes_in_group("enemies"):
		var distance: float = global_position.distance_to(enemy.global_position)
		if distance < DAMAGE_PUSH_RADIUS:
			enemy.push(global_position.direction_to(enemy.global_position) * 1500.0)
	if stats.health == 0:
		killer = from
		_die()
	else:
		Audio.play("sfx/damage")
		get_tree().call_group("arena", "burst", global_position, Color(1.0, 0.2, 0.2), 1.2)
		_slow_down(0.05, 0.08)


## A short freeze that gives an impact its weight. Lasts for real seconds.
func _slow_down(time_scale: float, seconds: float) -> void:
	Engine.time_scale = time_scale
	await get_tree().create_timer(seconds, true, false, true).timeout
	Engine.time_scale = CHORD_TIME_SCALE if chord_open else 1.0


func _die() -> void:
	if chord_open:
		_close_chord()
	queued_note = null
	Audio.play("sfx/player_death")
	Audio.set_intensity(0)
	get_tree().call_group("arena", "burst", global_position, ship_node.color, 3.0)
	camera_node.shake(1.0)
	# With the light of the ship on top, the flash would be a white disc.
	light_node.energy = 0.3
	velocity = Vector2.ZERO
	nav_agent_node.target_position = global_position
	ship_node.hide()
	trail_node.emitting = false
	set_process(false)
	set_physics_process(false)
	set_process_unhandled_input(false)
	_slow_down(0.25, 0.7)
	# Who it was, and what would have helped.
	if get_verdict():
		get_tree().call_group("hud", "show_banner", get_verdict(), killer.hint)
	died.emit()


## Who it was, or nothing. A boss has a name of its own.
func get_verdict() -> String:
	if not killer or not killer.display_name:
		return ""
	return ("A %s GOT YOU" if killer.can_resonate else "%s GOT YOU") % killer.display_name


func has_upgrade(id: String) -> bool:
	return get_upgrade(id) > 0


func get_upgrade(id: String) -> int:
	return upgrades.get(id, 0)


## Those that change a number do it here, the others are asked for where they matter.
func add_upgrade(id: String) -> void:
	upgrades[id] = get_upgrade(id) + 1
	match id:
		"allegro":
			stats.base_speed = roundi(stats.base_speed * 1.12)
		"staccato":
			cooldown_node.wait_time *= 0.85
		"fermata":
			flash_cooldown_node.wait_time *= 0.7
			flash_cooldown_node.stop()
		"sustain":
			stats.notes_per_chord -= 2
		"encore":
			heal(4)


## Also a boss that falls right after the ship doesn't bring it back to life.
func heal(amount: int) -> void:
	amount = mini(amount, stats.base_health - stats.health)
	if stats.health == 0 or amount == 0:
		return
	stats.health += amount
	Audio.play("sfx/chord_ready")
	get_tree().call_group("arena", "ripple", global_position, Color(0.3, 1.0, 0.6), 1.0)
	get_tree().call_group("arena", "popup", global_position, "+%d HEALTH" % amount, Color(0.3, 1.0, 0.6))


## With RESONANCE a right note jumps on to others that wait for the same one. SYNCOPATION and RUBATO wait for one too.
func resonate(from: EnemyNote, note: Note, on_beat: bool = false) -> void:
	if has_upgrade("sforzando"):
		_shove_around(from)
	var left: int = get_upgrade("resonance")
	if left:
		_jump(from.global_position, RESONANCE_REACH, left, note, from)
	if on_beat and has_upgrade("syncopation"):
		if from.can_resonate and from.notes:
			_jump_to([from], 0, null, [global_position])
		else:
			_jump(from.global_position, RESONANCE_REACH, 1, null, from)
	if rubato == 1.0:
		_throw_back()


## Most enemies die of one note, so what a hit does to the others is what makes room.
func _shove_around(from: EnemyNote) -> void:
	var reach: float = SFORZANDO_REACH + SFORZANDO_MORE_REACH * (get_upgrade("sforzando") - 1)
	for enemy: EnemyNote in get_tree().get_nodes_in_group("enemies"):
		if enemy != from and enemy.can_resonate and from.global_position.distance_to(enemy.global_position) < reach:
			enemy.push(global_position.direction_to(enemy.global_position) * SFORZANDO_PUSH)
	get_tree().call_group("arena", "ripple", from.global_position, Color.WHITE, 0.6)


## Everyone around, away from the ship.
func _throw_back() -> void:
	rubato = 0.0
	for enemy: EnemyNote in get_tree().get_nodes_in_group("enemies"):
		if global_position.distance_to(enemy.global_position) < RUBATO_REACH:
			enemy.push(global_position.direction_to(enemy.global_position) * RUBATO_PUSH)
	# Not in the middle of the hit that set it off.
	_jump.call_deferred(global_position, RUBATO_REACH, RUBATO_HITS)
	Audio.play("sfx/chord_open", 1.5, -4.0)
	get_tree().call_group("arena", "ripple", global_position, Color.GOLD, 1.0)
	get_tree().call_group("arena", "burst", global_position, Color.GOLD, 0.8)


## With OSTINATO every tenth of a combo takes a note from the nearest three.
func _on_combo_change(combo: int) -> void:
	if has_upgrade("ostinato") and combo / 10 > last_combo / 10:
		# Not in the middle of the hit that made the combo.
		_jump.call_deferred(global_position, OSTINATO_REACH, 3)
	last_combo = combo
	ship_node.combo = combo


func _jump(from: Vector2, reach: float, count: int, note: Note = null, except: EnemyNote = null) -> void:
	var others: Array = get_tree().get_nodes_in_group("enemies").filter(func(enemy: EnemyNote) -> bool:
		return enemy != except and enemy.can_resonate and enemy.notes and not enemy.is_queued_for_deletion() \
				and enemy.global_position.distance_to(from) < reach and (note == null or enemy.wants(note)))
	others.sort_custom(func(a: EnemyNote, b: EnemyNote) -> bool:
		return a.global_position.distance_squared_to(from) < b.global_position.distance_squared_to(from))
	var way: Array[Vector2] = [from]
	for i in mini(count, others.size()):
		if i:
			create_tween().tween_callback(_jump_to.bind(others, i, note, way)).set_delay(i * JUMP_SECONDS)
		else:
			_jump_to(others, i, note, way)


## One enemy of a chain, which may be gone by now. The note sounds in its overtones, one higher every time.
func _jump_to(others: Array, i: int, note: Note, way: Array[Vector2]) -> void:
	# After the end it would take away the one that is shown as the killer.
	if stats.health == 0 or not is_instance_valid(others[i]) or others[i].is_queued_for_deletion():
		return
	var enemy: EnemyNote = others[i]
	var index: int = enemy._find_note(note) if note else 0
	if index < 0 or enemy.notes.is_empty():
		return
	var taken: Note = enemy.notes[index]
	get_tree().call_group("arena", "streak", way[-1], enemy.global_position, taken.get_color(), 30.0)
	Audio.play("notes/" + taken.get_note_tone(), i + 2.0, -10.0)
	way.append(enemy.global_position)
	enemy.take_note(index)
	if has_upgrade("rondo"):
		stats.combo += 1


func _on_cooldown_timeout() -> void:
	_shoot_queued_note()


func _on_invincibility_timeout() -> void:
	animation_player_node.play("RESET")


func _on_chord_charge_change(charge: float) -> void:
	if charge == 1.0 and ship_node.charge < 1.0:
		Audio.play("sfx/chord_ready")
		if not chord_introduced:
			chord_introduced = true
			get_tree().call_group("hud", "show_banner", "CHORD READY", "Press the key %s, then play three notes" % NoteKeys.get_key_name("chord").capitalize())
	ship_node.charge = charge
