extends RefCounted
## What can be picked between two stages of the endless mode. player.gd and enemy_note.gd do what they say.

const DA_CAPO_HEALTH: int = 4
## How many are offered at once: one for each note of the first stage.
const CHOICES: int = 3

## max: how many times in one run.
const LIST: Dictionary = {
	"allegro": {"title": "ALLEGRO", "text": "Your ship flies 12% faster", "max": 3},
	"staccato": {"title": "STACCATO", "text": "Shots are 15% quicker, and hold you for less time", "max": 3},
	"resonance": {"title": "RESONANCE", "text": "A right note jumps on to one more enemy that waits for it", "max": 3},
	"ostinato": {"title": "OSTINATO", "text": "Every 10 combo, the three nearest enemies lose a note", "max": 1},
	"glissando": {"title": "GLISSANDO", "text": "Every enemy you flash through loses a note", "max": 1},
	"fermata": {"title": "FERMATA", "text": "Flash is ready again 30% sooner", "max": 3},
	"sforzando": {"title": "SFORZANDO", "text": "Right notes throw enemies back 35% harder", "max": 2},
	"sustain": {"title": "SUSTAIN", "text": "The chord ring needs two notes less", "max": 2},
	"metronome": {"title": "METRONOME", "text": "Notes on the beat fill the chord ring twice as fast", "max": 1},
	"pianissimo": {"title": "PIANISSIMO", "text": "A wrong note only halves your combo", "max": 1},
	"da_capo": {"title": "DA CAPO", "text": "Once, instead of dying, go on with 4 health", "max": 1},
	"encore": {"title": "ENCORE", "text": "Get back 4 health right now", "max": 99},
}


## Different ones that still can be taken. Whoever is hurt always gets the chance to heal.
static func pick(owned: Dictionary, health: int, base_health: int) -> Array:
	var left: Array = LIST.keys().filter(func(id: String) -> bool: return id != "encore" and owned.get(id, 0) < LIST[id].max)
	left.shuffle()
	var picked: Array = left.slice(0, CHOICES)
	if picked.size() < CHOICES or health <= base_health / 2:
		picked = picked.slice(0, CHOICES - 1) + ["encore"]
	return picked
