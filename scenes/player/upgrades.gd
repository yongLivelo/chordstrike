extends RefCounted
## What can be picked between two stages of the endless mode. player.gd and enemy_note.gd do what they say.

const DA_CAPO_HEALTH: int = 4
## How many are offered at once: one for each note of the first stage.
const CHOICES: int = 3
## So many duets fit in one run. With all of them, every long run would end up the same.
const MOST_DUETS: int = 2

## max: how many times in one run. needs: a duet, which is only offered to whoever owns both. Every card but
## the two about health is a part of exactly one, and says so.
const LIST: Dictionary = {
	"allegro": {"title": "ALLEGRO", "text": "Your ship flies 12% faster", "max": 3},
	"staccato": {"title": "STACCATO", "text": "Shots are 15% quicker, and hold you for less time", "max": 3},
	"resonance": {"title": "RESONANCE", "text": "A right note jumps on to one more enemy that waits for it", "max": 3},
	"ostinato": {"title": "OSTINATO", "text": "Every 10 combo, the three nearest enemies lose a note", "max": 1},
	"glissando": {"title": "GLISSANDO", "text": "Every enemy you flash through loses a note", "max": 1},
	"fermata": {"title": "FERMATA", "text": "Flash is ready again 30% sooner", "max": 3},
	"sforzando": {"title": "SFORZANDO", "text": "A right note also throws back everyone around the enemy it hits", "max": 2},
	"sustain": {"title": "SUSTAIN", "text": "The chord ring needs two notes less", "max": 2},
	"metronome": {"title": "METRONOME", "text": "Notes on the beat fill the chord ring twice as fast", "max": 1},
	"pianissimo": {"title": "PIANISSIMO", "text": "A wrong note only halves your combo", "max": 1},
	"da_capo": {"title": "DA CAPO", "text": "Once, instead of dying, go on with 4 health", "max": 1},
	"encore": {"title": "ENCORE", "text": "Get back 4 health right now", "max": 99},
	"rubato": {"title": "RUBATO", "text": "Fly for a while: your next right note throws everyone back and hits the two nearest", "max": 1, "needs": ["allegro", "sforzando"]},
	"syncopation": {"title": "SYNCOPATION", "text": "A note on the beat hits twice: the same enemy, or the next one", "max": 1, "needs": ["staccato", "metronome"]},
	"portamento": {"title": "PORTAMENTO", "text": "Each enemy you flash through makes flash ready 3 seconds sooner", "max": 1, "needs": ["glissando", "fermata"]},
	"rondo": {"title": "RONDO", "text": "Notes that jump count for your combo too", "max": 1, "needs": ["resonance", "ostinato"]},
	"cadence": {"title": "CADENCE", "text": "A chord that takes 3 enemies at once fills half the ring again", "max": 1, "needs": ["sustain", "pianissimo"]},
}


static func is_duet(id: String) -> bool:
	return LIST[id].has("needs")


static func count_duets(owned: Dictionary) -> int:
	return owned.keys().filter(is_duet).size()


## Which duet a card is a part of, or nothing.
static func get_duet(id: String) -> String:
	for duet: String in LIST:
		if id in LIST[duet].get("needs", []):
			return duet
	return ""


## The other part of its duet.
static func get_partner(id: String) -> String:
	var parts: Array = LIST[get_duet(id)].needs
	return parts[1 - parts.find(id)]


static func _is_open(duet: String, owned: Dictionary) -> bool:
	return duet not in owned and LIST[duet].needs.all(func(part: String) -> bool: return owned.get(part, 0) > 0)


## Different ones that still can be taken: what is owned 0 times has been used up. Whoever is hurt always gets the chance to heal.
## A duet that is ready is in the middle every time, until it is taken or there is no more room for it.
static func pick(owned: Dictionary, health: int, base_health: int) -> Array:
	var left: Array = LIST.keys().filter(func(id: String) -> bool: return id != "encore" and not is_duet(id) and (id not in owned or owned[id] in range(1, LIST[id].max)))
	left.shuffle()
	var duets: Array = LIST.keys().filter(func(id: String) -> bool: return is_duet(id) and _is_open(id, owned))
	if duets and count_duets(owned) < MOST_DUETS:
		left.insert(mini(1, left.size()), duets.pick_random())
	var picked: Array = left.slice(0, CHOICES)
	if picked.size() < CHOICES or health <= base_health / 2:
		picked = picked.slice(0, CHOICES - 1) + ["encore"]
	return picked
