extends RefCounted
## THE BOSSES: famous pieces of music, each with its own way to fight. enemy_piece.gd plays them.
## Every one of them is old enough to belong to everybody. Keep it that way when adding more.

const T: Dictionary = Note.tone

## song: its phrases, folded into the one octave there is. chord: what ends it.
## unit: seconds of one beat. beats: how long the notes of a phrase are, where it isn't one each and `last` at the end.
## beat: seconds between two beats of the drums under it, a whole number of its own.
## attack: see enemy_piece.gd. crowd: how many enemies at once, with the boss. speed: how fast it walks.
## hides: its notes can only be read for a moment.
const LIST: Array[Dictionary] = [
	{
		"title": "ODE TO JOY", "composer": "BEETHOVEN",
		"song": [[T.E, T.E, T.F, T.G], [T.G, T.F, T.E, T.D], [T.C, T.C, T.D, T.E], [T.E, T.D, T.D], [T.C, T.C, T.D, T.E], [T.D, T.C, T.C]],
		"chord": [T.C, T.E, T.G], "beat": 0.6, "unit": 0.3, "last": 1.5, "beats": {3: [1.5, 0.5, 2.0], 5: [1.5, 0.5, 2.0]},
		"attack": "choir", "color": Color(1.0, 0.85, 0.3), "speed": 130,
		"hint": "It calls a choir. Leave the circle, silence the singers, then play the phrase back",
		"intro": "Everybody knows this one. That is what makes it dangerous: everybody sings along.",
		"outro": "And the whole choir goes home humming.",
	},
	{
		"title": "THE FIFTH", "composer": "BEETHOVEN",
		"song": [[T.G, T.G, T.G, T.DS], [T.F, T.F, T.F, T.D], [T.GS, T.GS, T.GS, T.G], [T.DS, T.DS, T.DS, T.C], [T.G, T.G, T.G, T.D], [T.F, T.F, T.F, T.D]],
		"chord": [T.C, T.DS, T.G], "beat": 0.4, "unit": 0.2, "last": 3.5,
		"attack": "wave", "color": Color(1.0, 0.62, 0.3), "crowd": 3,
		"hint": "Three knocks: get out of the circle. Then listen, and play it back",
		"intro": "Four notes, like a fist on a door. It knocks three times, and then the wave comes: leave the circle, or jump through the wave with {flash}.",
		"outro": "Short, short, short, long. All it wanted was for somebody to open the door.",
	},
	{
		"title": "FÜR ELISE", "composer": "BEETHOVEN",
		"song": [[T.E, T.DS, T.E, T.DS, T.E], [T.B, T.D, T.C, T.A], [T.C, T.E, T.A, T.B], [T.E, T.GS, T.B, T.C], [T.C, T.E, T.A, T.B], [T.E, T.C, T.B, T.A]],
		"chord": [T.A, T.C, T.E], "beat": 0.6, "unit": 0.2, "last": 3.0,
		"attack": "petals", "color": Color(1.0, 0.5, 0.75), "hides": true,
		"hint": "Its notes fade, so remember them. If you forget, wait: it plays them again",
		"intro": "A letter to somebody called Elise. Nobody remembers who she was, and now it wants to know what you remember.",
		"outro": "Dear Elise: somebody finally got to the end of it.",
	},
	{
		"title": "THE MOUNTAIN KING", "composer": "GRIEG",
		"song": [[T.A, T.B, T.C, T.D, T.E, T.C, T.E], [T.DS, T.B, T.DS], [T.D, T.AS, T.D], [T.A, T.B, T.C, T.D, T.E, T.C, T.E, T.A], [T.G, T.E, T.C, T.E, T.G]],
		"chord": [T.A, T.C, T.E], "beat": 0.4, "unit": 0.2, "last": 2.0,
		"attack": "dash", "color": Color(0.45, 1.0, 0.45), "speed": 150,
		"hint": "It charges along the red line. Get out of its way, then play the phrase back",
		"intro": "You are in his hall, and he has noticed. It starts on tiptoe. It does not end on tiptoe.",
		"outro": "The mountain is quiet. You should leave before he finds his other shoe.",
	},
	{
		"title": "CANON IN D", "composer": "PACHELBEL",
		"song": [[T.FS, T.E, T.D, T.CS], [T.B, T.A, T.B, T.CS], [T.D, T.CS, T.B, T.A], [T.G, T.FS, T.G, T.E], [T.D, T.FS, T.A, T.G], [T.FS, T.D, T.FS, T.E]],
		"chord": [T.D, T.FS, T.A], "beat": 0.64, "unit": 0.32, "last": 1.5,
		"attack": "rounds", "color": Color(0.5, 0.85, 1.0),
		"hint": "One wave follows the other. Each has a gap: stand in it",
		"intro": "One voice begins, and the next one follows, and the next. It has never once been in a hurry.",
		"outro": "Every wedding guest in the world breathes out.",
	},
	{
		"title": "TOCCATA AND FUGUE", "composer": "BACH",
		"song": [[T.A, T.G, T.A], [T.G, T.F, T.E, T.D, T.CS, T.D], [T.A, T.G, T.A], [T.E, T.F, T.CS, T.D], [T.A, T.G, T.A], [T.G, T.F, T.E, T.D, T.CS, T.D]],
		"chord": [T.D, T.F, T.A], "beat": 0.64, "unit": 0.16, "last": 5.0,
		"attack": "pipes", "color": Color(0.85, 0.35, 0.3), "speed": 120,
		"hint": "The pipes of its organ go off in rows. Stand between them",
		"intro": "An organ, a storm, and a castle where nobody has paid for the light in years.",
		"outro": "The last pipe falls silent. Somewhere a vampire is very disappointed.",
	},
	{
		"title": "MOONLIGHT SONATA", "composer": "BEETHOVEN",
		"song": [[T.GS, T.CS, T.E, T.GS, T.CS, T.E], [T.A, T.CS, T.E, T.A, T.D, T.FS], [T.GS, T.C, T.FS, T.GS, T.CS, T.E], [T.GS, T.CS, T.DS, T.FS, T.C, T.DS]],
		"chord": [T.CS, T.E, T.GS], "beat": 0.78, "unit": 0.26, "last": 2.0,
		"attack": "beams", "color": Color(0.7, 0.75, 1.0), "speed": 110, "darkness": 0.45,
		"hint": "Its light turns around it. Walk with it, and don't let it touch you",
		"intro": "It is late. The moon is out, and it is looking for you.",
		"outro": "The moon goes down. Good night.",
	},
	{
		"title": "GYMNOPÉDIE NO. 1", "composer": "SATIE",
		"song": [[T.FS, T.A, T.G, T.FS], [T.CS, T.B, T.CS, T.D, T.A], [T.FS, T.A, T.G, T.FS], [T.CS, T.B, T.CS, T.D, T.A]],
		"chord": [T.D, T.FS, T.A], "beat": 0.84, "unit": 0.42, "last": 2.0,
		"attack": "drift", "color": Color(0.6, 1.0, 0.85), "speed": 90,
		"hint": "Slow and painful, says the score. Find a way through what drifts by",
		"intro": "Nothing here is fast. Nothing here is loud. That doesn't mean it is safe.",
		"outro": "You both sit down for a while and say nothing.",
	},
	{
		"title": "THE BUMBLEBEE", "composer": "RIMSKY-KORSAKOV",
		"song": [[T.A, T.GS, T.G, T.FS], [T.F, T.AS, T.A, T.GS], [T.A, T.GS, T.G, T.FS], [T.F, T.FS, T.G, T.GS], [T.A, T.GS, T.G, T.FS, T.F, T.AS, T.A, T.GS], [T.A, T.GS, T.G, T.FS, T.F, T.FS, T.G, T.GS]],
		"chord": [T.A, T.C, T.E], "beat": 0.52, "unit": 0.13, "last": 3.0,
		"attack": "swarm", "color": Color(1.0, 0.9, 0.15), "speed": 220,
		"hint": "It darts at you again and again, and leaves a sting behind every time",
		"intro": "The last one. It is small, it is furious, and it plays more notes than anybody asked for.",
		"outro": "It lands on a flower. You have beaten the whole concert.",
	},
]


const RANKS: Array[String] = ["C", "B", "A", "S"]
const RANK_COLORS: Dictionary = {"S": Color(1.0, 0.84, 0.3), "A": Color(0.4, 1.0, 0.75), "B": Color(0.5, 0.8, 1.0), "C": Color(0.8, 0.75, 0.95)}


## What a fight was worth. S is only for those who were never touched.
static func get_rank(damage_taken: int) -> String:
	return "S" if damage_taken == 0 else "A" if damage_taken <= 2 else "B" if damage_taken <= 5 else "C"


## Seconds from one note of a phrase to the next.
static func get_seconds(piece: Dictionary, phrase: int, index: int) -> float:
	if phrase in piece.get("beats", {}):
		return piece.beats[phrase][index] * piece.unit
	return piece.unit * (piece.last if index == piece.song[phrase].size() - 1 else 1.0)
