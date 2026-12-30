extends RefCounted
## THE BOSSES: famous pieces of music, each with its own way to fight. enemy_piece.gd plays them.
## Every one of them is old enough to belong to everybody. Keep it that way when adding more.

const T: Dictionary = Note.tone

## song: its phrases, folded into the one octave there is. chord: what ends it.
## unit: seconds of one beat. beats: how long the notes of a phrase are, where it isn't one each and `last` at the end.
## beat: seconds between two beats of the music under it, a whole number of units.
## attack: see enemy_piece.gd. crowd: how many enemies at once, with the boss. speed: how fast it walks.
## look: what it wears around its shell, see _draw_look() in enemy_piece.gd.
## music: what its files in assets/audio/bosses begin with. tools/make_audio.py arranges them.
## hides: its notes can only be read for a moment.
## second: what changes halfway through. act: its big title, and words: what is under it. Everything else is as above.
## hurry: the tempo after every phrase from then on.
const LIST: Array[Dictionary] = [
	{
		"title": "ODE TO JOY", "composer": "BEETHOVEN",
		"song": [[T.E, T.E, T.F, T.G], [T.G, T.F, T.E, T.D], [T.C, T.C, T.D, T.E], [T.E, T.D, T.D], [T.C, T.C, T.D, T.E], [T.D, T.C, T.C]],
		"chord": [T.C, T.E, T.G], "beat": 0.6, "unit": 0.3, "last": 1.5, "beats": {3: [1.5, 0.5, 2.0], 5: [1.5, 0.5, 2.0]},
		"music": "ode", "attack": "choir", "look": "rays", "color": Color(1.0, 0.85, 0.3), "speed": 130,
		"hint": "It calls a choir. Leave the circle, silence the singers, then play the phrase back",
		"second": {
			"act": "TUTTI", "words": "EVERYBODY SINGS, EVERYBODY HUGS", "attack": "embrace", "color": Color(1.0, 0.66, 0.42), "beat": 0.5, "unit": 0.25,
			"hint": "The choir takes hands around you. Slip out through the opening before it closes",
		},
		"intro": "Everybody knows this one. That is what makes it dangerous: everybody sings along.",
		"outro": "And the whole choir goes home humming.",
	},
	{
		"title": "THE FIFTH", "composer": "BEETHOVEN",
		"song": [[T.G, T.G, T.G, T.DS], [T.F, T.F, T.F, T.D], [T.GS, T.GS, T.GS, T.G], [T.C, T.E, T.G], [T.F, T.E, T.D, T.C, T.D, T.C], [T.C, T.E, T.G, T.F, T.E, T.D, T.C]],
		"chord": [T.C, T.DS, T.G], "beat": 0.4, "unit": 0.2, "last": 3.5, "beats": {3: [3, 3, 5], 4: [1, 1, 2, 2, 2, 4], 5: [2, 2, 3, 1, 1, 2, 4]},
		"music": "fifth", "attack": "wave", "look": "knocks", "color": Color(1.0, 0.62, 0.3), "crowd": 3,
		"hint": "Three knocks: get out of the circle. Then listen, and play it back",
		"second": {
			"act": "C MAJOR", "words": "SO THIS IS WHAT IT WAS KNOCKING FOR", "attack": "fate", "color": Color(1.0, 0.92, 0.6), "chord": [T.C, T.E, T.G],
			"hint": "Now it knocks where you stand. Short, short, short: keep moving. Long: get out of the big circle",
		},
		"intro": "Four notes, like a fist on a door. It knocks three times, and then the wave comes: leave the circle, or jump through the wave with {flash}.",
		"outro": "Short, short, short, long. All it wanted was for somebody to open the door.",
	},
	{
		"title": "FÜR ELISE", "composer": "BEETHOVEN",
		"song": [[T.E, T.DS, T.E, T.DS, T.E], [T.B, T.D, T.C, T.A], [T.C, T.E, T.A, T.B], [T.E, T.GS, T.B, T.C], [T.C, T.E, T.A, T.B], [T.E, T.C, T.B, T.A]],
		"chord": [T.A, T.C, T.E], "beat": 0.6, "unit": 0.2, "last": 3.0,
		"music": "elise", "attack": "petals", "look": "petals", "color": Color(1.0, 0.5, 0.75), "hides": true,
		"hint": "Its notes fade, so remember them. If you forget, wait: it plays them again",
		"second": {
			"act": "RONDO", "words": "IT ALWAYS COMES BACK TO THE BEGINNING", "attack": "rondo", "color": Color(0.85, 0.5, 1.0), "beat": 0.48, "unit": 0.16,
			"hint": "The petals turn around and fly home. Mind your back",
		},
		"intro": "A letter to somebody called Elise. Nobody remembers who she was, and now it wants to know what you remember.",
		"outro": "Dear Elise: somebody finally got to the end of it.",
	},
	{
		"title": "THE MOUNTAIN KING", "composer": "GRIEG",
		"song": [[T.A, T.B, T.C, T.D, T.E, T.C, T.E], [T.DS, T.B, T.DS], [T.D, T.AS, T.D], [T.A, T.B, T.C, T.D, T.E, T.C, T.E, T.A], [T.G, T.E, T.C, T.E, T.G]],
		"chord": [T.A, T.C, T.E], "beat": 0.4, "unit": 0.2, "last": 2.0,
		"music": "king", "attack": "dash", "look": "crown", "color": Color(0.45, 1.0, 0.45), "speed": 150,
		"hint": "It charges along the red line. Get out of its way, then play the phrase back",
		"second": {
			"act": "ACCELERANDO", "words": "THAT WAS THE TIPTOE PART", "attack": "run", "color": Color(0.8, 1.0, 0.3), "beat": 0.34, "unit": 0.17, "hurry": 0.88,
			"hint": "Charge after charge, each sooner than the last, and stones fly. Step aside, not back",
		},
		"intro": "You are in his hall, and he has noticed. It starts on tiptoe. It does not end on tiptoe.",
		"outro": "The mountain is quiet. You should leave before he finds his other shoe.",
	},
	{
		"title": "CANON IN D", "composer": "PACHELBEL",
		"song": [[T.FS, T.E, T.D, T.CS], [T.B, T.A, T.B, T.CS], [T.D, T.CS, T.B, T.A], [T.G, T.FS, T.G, T.E], [T.D, T.FS, T.A, T.G], [T.FS, T.D, T.FS, T.E]],
		"chord": [T.D, T.FS, T.A], "beat": 0.64, "unit": 0.32, "last": 1.5,
		"music": "canon", "attack": "rounds", "look": "voices", "color": Color(0.5, 0.85, 1.0),
		"hint": "One wave follows the other. Each has a gap: stand in it",
		"second": {
			"act": "SECOND VOICE", "words": "THE SAME THING AGAIN, FROM BEHIND", "attack": "voices", "color": Color(0.62, 0.72, 1.0), "beat": 0.56, "unit": 0.28,
			"hint": "Waves from both sides, in turns. The brightest gap is the next one",
		},
		"intro": "One voice begins, and the next one follows, and the next. It has never once been in a hurry.",
		"outro": "Every wedding guest in the world breathes out.",
	},
	{
		"title": "TOCCATA AND FUGUE", "composer": "BACH",
		"song": [[T.A, T.G, T.A], [T.G, T.F, T.E, T.D, T.CS, T.D], [T.A, T.G, T.A], [T.E, T.F, T.CS, T.D], [T.A, T.G, T.A], [T.G, T.F, T.E, T.D, T.CS, T.D]],
		"chord": [T.D, T.F, T.A], "beat": 0.64, "unit": 0.16, "last": 5.0,
		"music": "toccata", "attack": "pipes", "look": "organ", "color": Color(0.72, 0.42, 1.0), "speed": 120,
		"hint": "The pipes of its organ go off in rows. Stand between them",
		"second": {
			"act": "FUGUE", "words": "ONE HAND STARTS, THE OTHER ANSWERS", "attack": "fugue", "color": Color(0.95, 0.4, 0.95), "beat": 0.56, "unit": 0.14,
			"hint": "Pipes from below, then from the side, then both. Stand where no line is",
		},
		"intro": "An organ, a storm, and a castle where nobody has paid for the light in years.",
		"outro": "The last pipe falls silent. Somewhere a vampire is very disappointed.",
	},
	{
		"title": "MOONLIGHT SONATA", "composer": "BEETHOVEN",
		"song": [[T.GS, T.CS, T.E, T.GS, T.CS, T.E], [T.A, T.CS, T.E, T.A, T.D, T.FS], [T.GS, T.CS, T.E, T.GS, T.CS, T.E, T.GS, T.GS], [T.GS, T.C, T.DS, T.GS, T.C, T.DS, T.GS, T.GS]],
		"chord": [T.CS, T.E, T.GS], "beat": 0.78, "unit": 0.26, "last": 2.0,
		"music": "moonlight", "attack": "beams", "look": "moon", "color": Color(0.7, 0.75, 1.0), "speed": 110, "darkness": 0.45,
		"hint": "Its light turns around it. Walk with it, and don't let it touch you",
		"second": {
			"act": "PRESTO", "words": "NOBODY EVER GETS TO THE THIRD MOVEMENT", "attack": "tide", "color": Color(0.6, 0.9, 1.0), "beat": 0.6, "unit": 0.15,
			"hint": "Its light goes out like the tide, and comes back like the tide",
		},
		"intro": "It is late. The moon is out, and it is looking for you.",
		"outro": "The moon goes down. Good night.",
	},
	{
		"title": "GYMNOPÉDIE NO. 1", "composer": "SATIE",
		"song": [[T.FS, T.A, T.G, T.FS], [T.CS, T.B, T.CS, T.D, T.A], [T.FS, T.A, T.G, T.FS], [T.CS, T.B, T.CS, T.D, T.A]],
		"chord": [T.D, T.FS, T.A], "beat": 0.84, "unit": 0.42, "last": 2.0,
		"music": "gymnopedie", "attack": "drift", "look": "drops", "color": Color(0.6, 1.0, 0.85), "speed": 90,
		"hint": "Slow and painful, says the score. Find a way through what drifts by",
		"second": {
			"act": "ONE TWO THREE", "words": "MAY IT HAVE THIS DANCE?", "attack": "waltz", "color": Color(0.5, 0.62, 1.0),
			"hint": "It turns, and everything turns with it. Dance along, between the arms",
		},
		"intro": "Nothing here is fast. Nothing here is loud. That doesn't mean it is safe.",
		"outro": "You both sit down for a while and say nothing.",
	},
	{
		"title": "THE BUMBLEBEE", "composer": "RIMSKY-KORSAKOV",
		"song": [[T.A, T.GS, T.G, T.FS], [T.F, T.AS, T.A, T.GS], [T.A, T.GS, T.G, T.FS], [T.F, T.FS, T.G, T.GS], [T.A, T.GS, T.G, T.FS, T.F, T.AS, T.A, T.GS], [T.A, T.GS, T.G, T.FS, T.F, T.FS, T.G, T.GS]],
		"chord": [T.A, T.C, T.E], "beat": 0.52, "unit": 0.13, "last": 3.0,
		"music": "bumblebee", "attack": "swarm", "look": "wings", "color": Color(1.0, 0.9, 0.15), "speed": 220,
		"hint": "It darts at you again and again, and leaves a sting behind every time",
		"second": {
			"act": "THE SWARM", "words": "IT BROUGHT THE FAMILY", "attack": "family", "color": Color(1.0, 0.72, 0.1),
			"hint": "Every red line is a bee. Find the place between them",
		},
		"intro": "The last one on the program. It is small, it is furious, and it plays more notes than anybody asked for.",
		"outro": "It lands on a flower. For the first time today, it holds still.",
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
