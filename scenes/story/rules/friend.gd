extends EnemyNote
## A NOTE that is on your side. It flies next to the ship, sings a few notes and waits for them to be played back.
## Nothing it does can hurt, and a wrong note only makes it sing again.

signal gone

const COLOR: Color = Color(1.0, 0.85, 0.35)
const PLACE: Vector2 = Vector2(400, -200)
const SING_SECONDS: float = 0.38
const PATIENCE: float = 13.0
const FLY_SPEED: float = 1300.0

var phrase: Array = []
## The next one it sings, counted from the first that is left, and when.
var singing: int = 0
var until_sung: float = 0.6
var patience: float = PATIENCE
var is_leaving: bool = false
## Which side of the ship it stays on.
var side: float = 1.0


func _ready() -> void:
	super()
	side = -1.0 if player.global_position.x > 0.0 else 1.0


func _pick_notes() -> Array[Note]:
	return Note.from_tones(phrase)


## In its order, as a tune.
func _find_note(shot: Note) -> int:
	return 0 if notes and notes[0].tone_played == shot.tone_played else -1


func note_shot_hit(note_shot: Node2D) -> void:
	patience = maxf(patience, PATIENCE / 2.0)
	if _find_note(note_shot.note) >= 0:
		singing = notes.size()
		super(note_shot)
		return
	flash = 1.0
	get_tree().call_group("arena", "popup", global_position, "ONCE MORE", COLOR)
	singing = 0
	until_sung = 0.35


func _die(_color: Color) -> void:
	get_tree().call_group("arena", "burst", global_position, COLOR, 2.0)
	died.emit()
	gone.emit()
	queue_free()


func _process(delta: float) -> void:
	super(delta)
	if is_leaving:
		return
	until_sung -= delta
	if singing < notes.size() and until_sung <= 0.0:
		until_sung = SING_SECONDS
		Audio.play("notes/" + notes[singing].get_note_tone(), 2.0, -3.0)
		get_tree().call_group("arena", "ripple", global_position, notes[singing].get_color(), 0.5)
		singing += 1
	patience -= delta
	if patience <= 0.0:
		_leave()


## Not a word of blame.
func _leave() -> void:
	is_leaving = true
	remove_from_group("enemies")
	gone.emit()
	var tween: Tween = create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.5)
	tween.tween_callback(queue_free)


func _physics_process(delta: float) -> void:
	var goal: Vector2 = (player.global_position + PLACE * Vector2(side, 1.0)).clamp(-Arena.HALF_SIZE * 0.92, Arena.HALF_SIZE * 0.92)
	velocity = ((goal - global_position) * 3.0).limit_length(FLY_SPEED)
	global_position += velocity * delta


func _on_attack_range_body_entered(_body: Node2D) -> void:
	pass


func _draw() -> void:
	if notes.is_empty():
		return
	var hop: Vector2 = Vector2(0, sin(age * 5.0) * 6.0)
	for i in 10:
		var way: Vector2 = Vector2.from_angle(TAU / 10.0 * i + age * 0.5)
		draw_line(way * 62.0, way * (72.0 + 5.0 * sin(age * 5.0 + i * 2.0)), Color(COLOR, 0.8), 4.0, true)
	draw_arc(Vector2.ZERO, 54.0, -PI / 2.0, -PI / 2.0 + TAU * clampf(patience / PATIENCE, 0.0, 1.0), 48, COLOR, 5.0, true)
	draw_set_transform(hop)
	_draw_stem(36.0, 1, COLOR)
	_draw_head(Vector2.ZERO, 36.0, notes[0])
	# The rest of the tune, going away from the ship. What it sings right now jumps.
	for i in range(1, notes.size()):
		var is_sung: bool = i == singing - 1 and until_sung > 0.0
		var at: Vector2 = Vector2((58.0 + 44.0 * i) * side, -12.0 if is_sung else 0.0)
		var color: Color = notes[i].get_color().lerp(Color.WHITE, 0.6 if is_sung else 0.0)
		draw_circle(at, 20.0, Color(0.02, 0.02, 0.05, 0.92), true, -1.0, true)
		draw_circle(at, 20.0, color, false, 4.0, true)
		_draw_text(at, notes[i].get_display_name(), 20, color.lerp(Color.WHITE, 0.55))
	draw_set_transform(Vector2.ZERO)
