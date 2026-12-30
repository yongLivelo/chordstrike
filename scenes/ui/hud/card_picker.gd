extends Control
## Three cards between two stages of the endless mode. Each has a note, and playing it takes the card. A click
## works too.

const Upgrades = preload("res://scenes/player/upgrades.gd")
const FONT: Font = preload("res://assets/fonts/orbitron_bold.tres")
const CARD: Vector2 = Vector2(400, 430)
const GAP: float = 50.0
const TONES: Array = [Note.tone.C, Note.tone.D, Note.tone.E]
## Whoever is still shooting must not take one by accident.
const ARM_SECONDS: float = 0.65
const LEAVE_SECONDS: float = 0.45
const GOLD: Color = Color(1.0, 0.84, 0.3)

signal picked(id: String)

var ids: Array = []
var owned: Dictionary = {}
var age: float = 0.0
var taken: int = -1
var since_taken: float = 0.0


func _ready() -> void:
	hide()


## Waits for the choice.
func offer(new_ids: Array, new_owned: Dictionary) -> String:
	ids = new_ids
	owned = new_owned
	age = 0.0
	taken = -1
	show()
	Audio.play("sfx/chord_ready", 0.8)
	return await picked


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("chord"):
		# There is nothing to strike, and it would slow down the cards and empty the ring.
		get_viewport().set_input_as_handled()
	if taken >= 0:
		return
	for i in ids.size():
		var key: String = "shoot-" + Note.new(TONES[i]).get_note_tone()
		if event.is_action_pressed(key) or event.is_action_pressed("move") and _get_card(i).has_point(Pointer.get_screen_position()):
			get_viewport().set_input_as_handled()
			if age >= ARM_SECONDS:
				take(i)
			return


func take(index: int) -> void:
	taken = index
	since_taken = 0.0
	Audio.play("notes/" + Note.new(TONES[index]).get_note_tone())
	Audio.play("sfx/chord_strike" if Upgrades.is_duet(ids[index]) else "sfx/combo_milestone")


func _process(delta: float) -> void:
	if not visible:
		return
	age += delta
	queue_redraw()
	if taken >= 0:
		since_taken += delta
		if since_taken >= LEAVE_SECONDS:
			hide()
			picked.emit(ids[taken])


func _get_card(index: int) -> Rect2:
	var width: float = CARD.x * ids.size() + GAP * (ids.size() - 1)
	return Rect2(Vector2((size.x - width) / 2.0 + index * (CARD.x + GAP), (size.y - CARD.y) / 2.0), CARD)


func _draw() -> void:
	var leaving: float = clampf(since_taken / LEAVE_SECONDS, 0.0, 1.0) if taken >= 0 else 0.0
	var shown: float = minf(age / 0.3, 1.0) * (1.0 - leaving)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.005, 0.03, 0.6 * shown))
	_draw_centered(Vector2(size.x / 2.0, size.y / 2.0 - CARD.y / 2.0 - 78.0), "PLAY A NOTE TO TAKE IT WITH YOU", 34, Color(1, 1, 1, shown))
	var advice: String = _get_advice()
	_draw_centered(Vector2(size.x / 2.0, size.y / 2.0 + CARD.y / 2.0 + 74.0), advice, 24, Color(GOLD, 0.9 * shown))
	for i in ids.size():
		_draw_card(i, leaving)
	draw_set_transform(Vector2.ZERO)


## What there is to know about duets right now.
func _get_advice() -> String:
	var room: int = Upgrades.MOST_DUETS - Upgrades.count_duets(owned)
	if room == 0:
		return ""
	if ids.any(Upgrades.is_duet):
		return "A DUET!  TWO THAT YOU OWN, PLAYING TOGETHER.  " + ("THERE IS ROOM FOR %d." % room if room > 1 else "THIS IS YOUR LAST ONE.")
	return "SOME CARDS MAKE A DUET.  OWN BOTH, AND IT WILL BE OFFERED."


func _draw_card(index: int, leaving: float) -> void:
	var card: Dictionary = Upgrades.LIST[ids[index]]
	var note: Note = Note.new(TONES[index])
	var is_duet: bool = Upgrades.is_duet(ids[index])
	var color: Color = GOLD if is_duet else note.get_color()
	var rect: Rect2 = _get_card(index)
	# They are dealt one after the other. The one that is taken grows, the others fall.
	var coming: float = ease(clampf((age - index * 0.09) / 0.32, 0.0, 1.0), 0.25)
	var alpha: float = coming * (1.0 - leaving)
	var is_pointed_at: bool = taken < 0 and rect.has_point(Pointer.get_screen_position())
	var zoom: float = 1.0 + 0.25 * leaving if index == taken else 1.04 if is_pointed_at else 1.0
	var middle: Vector2 = rect.get_center() + Vector2(0, (1.0 - coming) * 240.0 + (leaving * 160.0 if index != taken else 0.0))
	draw_set_transform(middle, (1.0 - coming) * (index - 1) * 0.2, Vector2.ONE * zoom)

	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = Color(Color(0.04, 0.03, 0.1).lerp(color, 0.16 if is_pointed_at or index == taken else 0.05), 0.96 * alpha)
	box.border_color = Color(color, alpha)
	box.set_border_width_all(4 if is_pointed_at or index == taken else 2)
	box.set_corner_radius_all(18)
	box.shadow_color = Color(color, 0.22 * alpha)
	box.shadow_size = 26
	draw_style_box(box, Rect2(-CARD / 2.0, CARD))
	if is_duet:
		# A frame inside the frame, and a second note behind the first.
		box.draw_center = false
		box.shadow_size = 0
		box.set_border_width_all(2)
		draw_style_box(box, Rect2(-CARD / 2.0, CARD).grow(-10.0))

	var head: Vector2 = Vector2(0, -118.0)
	var beat: float = 4.0 * Audio.get_beat_pulse()
	if is_duet:
		for side in [-1, 1]:
			draw_circle(head + Vector2(side * 30.0, 0), 50.0 + beat, Color(color, 0.45 * alpha), false, 4.0, true)
	draw_circle(head, 50.0 + beat, Color(color, 0.18 * alpha), true, -1.0, true)
	draw_circle(head, 50.0 + beat, Color(color, alpha), false, 6.0, true)
	_draw_centered(head + Vector2(0, 17), note.get_display_name(), 48, Color(color.lerp(Color.WHITE, 0.55), alpha))
	_draw_centered(Vector2(0, -20), card.title, 36, Color(1, 1, 1, alpha))
	draw_multiline_string(FONT, Vector2(-CARD.x / 2.0 + 36.0, 24.0), card.text, HORIZONTAL_ALIGNMENT_CENTER, CARD.x - 72.0, 23, 4, Color(0.82, 0.81, 0.95, alpha))
	_draw_partner(ids[index], color, alpha)
	if card.max > 1 and card.max < 10:
		for i in card.max:
			var place: Vector2 = Vector2((i - (card.max - 1) / 2.0) * 30.0, 124.0)
			var has_it: bool = i < owned.get(ids[index], 0)
			draw_circle(place, 8.0, Color(color, alpha if has_it else 0.4 * alpha), has_it, -1.0 if has_it else 2.5, true)
	_draw_centered(Vector2(0, 190), "KEY  " + NoteKeys.get_note_key(note), 22, Color(color, 0.9 * alpha))


## What a duet is made of, or what a card is one half of. It shines when the other half is there already.
func _draw_partner(id: String, color: Color, alpha: float) -> void:
	if Upgrades.is_duet(id):
		var parts: Array = Upgrades.LIST[id].needs.map(func(part: String) -> String: return Upgrades.LIST[part].title)
		_draw_centered(Vector2(0, 154), " + ".join(parts), 19, Color(color, alpha))
		return
	var duet: String = Upgrades.get_duet(id)
	if not duet or duet in owned or Upgrades.count_duets(owned) == Upgrades.MOST_DUETS:
		return
	var partner: String = Upgrades.get_partner(id)
	var is_ready: bool = owned.get(partner, 0) > 0
	var text: String = ("+ YOUR %s = %s" if is_ready else "+ %s = %s") % [Upgrades.LIST[partner].title, Upgrades.LIST[duet].title]
	_draw_centered(Vector2(0, 157), text, 17, Color(GOLD, alpha) if is_ready else Color(1, 1, 1, 0.45 * alpha))


func _draw_centered(baseline: Vector2, text: String, font_size: int, color: Color) -> void:
	var width: float = FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(FONT, baseline - Vector2(width / 2.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
