extends Node
## What a run of the endless mode is remembered for: how every stage of it went, for the game over screen, and
## how far it came with the goals. Those last: the best of all runs is saved, and what is reached stays reached.

const SAVED: String = "goals"
## Closer than this, a goal is worth to be mentioned when the run is over.
const CLOSE: float = 0.6
## Of all notes, for SHARP EARS.
const SHARP_ACCURACY: float = 0.95

## amount: how much there is to do. What is counted is in _count(). Easy ones first.
const LIST: Dictionary = {
	"stage_5": {"title": "WARMING UP", "text": "Reach stage 5", "amount": 5},
	"flash": {"title": "EXCUSE ME", "text": "Flash through 4 enemies at once", "amount": 4},
	"beat": {"title": "IN THE POCKET", "text": "Play 10 notes in a row on the beat", "amount": 10},
	"no_chords": {"title": "UNPLUGGED", "text": "Reach stage 6 without a single chord", "amount": 6},
	"strike": {"title": "SEVEN AT ONE BLOW", "text": "Take 7 enemies with one chord", "amount": 7},
	"stage_10": {"title": "STANDING OVATION", "text": "Reach stage 10", "amount": 10},
	"untouched": {"title": "NOT A SCRATCH", "text": "Reach stage 8 without losing health", "amount": 8},
	"duets": {"title": "BETTER TOGETHER", "text": "Own two duets in one run", "amount": 2},
	"combo": {"title": "SOMEBODY STOP ME", "text": "Get a combo of 200", "amount": 200},
	"comeback": {"title": "NOT DEAD YET", "text": "Be down to 2 health, then get all of it back", "amount": 10},
	"guest": {"title": "PERFECT HOST", "text": "Send a guest home without being touched", "amount": 1},
	"accuracy": {"title": "SHARP EARS", "text": "Reach stage 8 with 95% of your notes right", "amount": 8},
	"phrases": {"title": "WORD PERFECT", "text": "Reach stage 10 with perfect boss phrases", "amount": 10},
	"hard": {"title": "HARD OF HEARING", "text": "Reach stage 12 on hard", "amount": 12},
	"stage_20": {"title": "THEY WON'T LET YOU GO", "text": "Reach stage 20", "amount": 20},
}
const Upgrades = preload("res://scenes/player/upgrades.gd")

@onready var generator: Path2D = get_parent()
@onready var player: Player = generator.get_parent()

## One for each stage so far: its best combo, the health it cost, and whether it had a boss.
var stages: Array[Dictionary] = []
## The most this run has done for each goal, and those it was the first to reach.
var counts: Dictionary = {}
var reached: Array[String] = []
var was_down: bool = false
var damage_before: int = 0
## Read once, or every frame would go through the settings.
var before: Dictionary = get_saved()


## The best of all runs. The file can be edited by hand, so whatever makes no sense counts as nothing.
static func get_saved() -> Dictionary:
	var saved: Dictionary = Settings.get_value(SAVED)
	var counted: Dictionary = {}
	for id: String in LIST:
		var count: Variant = saved.get(id, 0)
		counted[id] = clampi(int(count), 0, LIST[id].amount) if count is int or count is float else 0
	return counted


static func count_reached() -> int:
	var saved: Dictionary = get_saved()
	return LIST.keys().filter(func(id: String) -> bool: return saved[id] == LIST[id].amount).size()


func _process(_delta: float) -> void:
	if not generator.is_endless:
		return
	_remember_stage()
	# The dead don't win.
	if player.stats.health == 0:
		return
	was_down = was_down or player.stats.health <= 2
	for id: String in LIST:
		if before[id] == LIST[id].amount or id in reached:
			continue
		counts[id] = clampi(maxi(counts.get(id, 0), _count(id)), 0, LIST[id].amount)
		if counts[id] == LIST[id].amount:
			reached.append(id)
			get_tree().call_group("goal_toasts", "announce", LIST[id].title, LIST[id].text)
			save()


func _remember_stage() -> void:
	if generator.stage > stages.size():
		stages.append({"boss": generator._get_step(generator.stage - 1).has("boss"), "combo": 0, "lost": 0})
		damage_before = player.stats.damage_taken
	if stages:
		stages[-1].combo = maxi(stages[-1].combo, player.stats.combo)
		stages[-1].lost = player.stats.damage_taken - damage_before


## How far this run is. What has gone wrong for good counts nothing more, and what it had by then is kept.
func _count(id: String) -> int:
	var stats: PlayerStats = player.stats
	var stage: int = generator.stage
	match id:
		"stage_5", "stage_10", "stage_20":
			return stage
		"flash":
			return stats.best_flash
		"beat":
			return stats.max_groove
		"no_chords":
			return 0 if stats.chords_struck else stage
		"strike":
			return stats.best_strike
		"untouched":
			return 0 if stats.damage_taken else stage
		"duets":
			return Upgrades.count_duets(player.upgrades)
		"combo":
			return stats.max_combo
		"comeback":
			return stats.health if was_down else 0
		"guest":
			return generator.clean_guests
		"accuracy":
			return stage if stats.get_accuracy() >= SHARP_ACCURACY else 0
		"phrases":
			return 0 if stats.boss_mistakes else stage
		"hard":
			return stage if generator.difficulty == generator.DIFFICULTIES[-1] else 0
	return 0


func save() -> void:
	# Another window of the game may have come further since.
	Settings.config.load(Settings.path)
	var saved: Dictionary = get_saved()
	var best: Dictionary = saved.duplicate()
	for id: String in counts:
		best[id] = maxi(best[id], counts[id])
	if best != saved:
		Settings.set_value(SAVED, best)


## What to talk about when the run is over: what it has reached, then what came close, then what could be next.
func get_highlights(most: int) -> Array[String]:
	var open: Array = LIST.keys().filter(func(id: String) -> bool: return before[id] < LIST[id].amount and id not in reached)
	var close: Array = open.filter(func(id: String) -> bool: return get_share(id) >= CLOSE)
	close.sort_custom(func(a: String, b: String) -> bool: return get_share(a) > get_share(b))
	var ids: Array[String] = reached.duplicate()
	for id: String in close + open:
		if id not in ids:
			ids.append(id)
	return ids.slice(0, most)


func get_share(id: String) -> float:
	return float(counts.get(id, 0)) / LIST[id].amount
