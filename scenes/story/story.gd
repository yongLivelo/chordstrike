class_name Story
## THE LOST SONG: what is told and what has to be done in each chapter. The director plays it.

const T: Dictionary = Note.tone
const SEVEN: Array = [T.C, T.D, T.E, T.F, T.G, T.A, T.B]

## One phrase returns with each of the first chapters, and the last enemy wants to hear them all.
const SONG: Array = [
	[T.A, T.C, T.E, T.D, T.C],
	[T.E, T.G, T.A, T.G, T.E],
	[T.F, T.E, T.D, T.C, T.B],
	[T.C, T.B, T.A, T.GS, T.A],
]

## The opening of Beethoven's Fifth, folded into the one octave there is.
const FIFTH: Array = [
	[T.G, T.G, T.G, T.DS],
	[T.F, T.F, T.F, T.D],
	[T.GS, T.GS, T.GS, T.G],
	[T.DS, T.DS, T.DS, T.C],
	[T.G, T.G, T.G, T.D],
	[T.F, T.F, T.F, T.D],
]

## goal: what the progress counts, up to `amount`.
##     kills (only of the kind in `target`, if given), combo, chords, seconds, or phrases of the last enemy.
## phrase: the part of the song heard at the end. ending: the whole song, and then back to the title.
## boss: who holds the phrases. piece: what it leaves behind, played in its own rhythm.
## kinds: weight of each enemy. tones: the notes they carry. new: the steps that are practised first, see enemy_generator.gd.
## wait: seconds between groups of enemies, before the difficulty. crowd: how many at once.
## layers: how much of the music is back. darkness: brightness of what lies outside the ship's light.
const CHAPTERS: Array[Dictionary] = [
	{
		"title": "THE QUIET",
		"intro": [
			"The world used to hum. One night the hum stopped, and nobody could remember the song it came from.",
			"You are the last tuning fork. You can still ring.",
			"The notes of the song drift through the dark, wild and lonely. Play a note its own sound, and it comes home.",
		],
		"task": "BRING HOME LOST NOTES",
		"goal": "kills", "amount": 8,
		"kinds": {"note": 1.0}, "tones": [], "new": [{"tones": [T.C, T.D, T.E]}],
		"wait": 2.2, "crowd": 2, "layers": 0, "darkness": 1.0,
		"phrase": 0,
		"outro": ["Did you hear that? Five notes, side by side. That was a piece of the song."],
	},
	{
		"title": "A HEARTBEAT",
		"intro": [
			"Something answers from far away: a slow, low pulse. The world is listening again.",
			"More notes have heard you. F and G are looking for their way back.",
		],
		"task": "BRING HOME LOST NOTES",
		"goal": "kills", "amount": 12,
		"kinds": {"note": 1.0}, "tones": [T.C, T.D, T.E], "new": [{"tones": [T.F, T.G]}],
		"wait": 2.0, "crowd": 3, "layers": 1, "darkness": 1.0,
		"phrase": 1,
		"outro": ["Another phrase. Whatever took the song will have noticed by now."],
	},
	{
		"title": "TREMBLING",
		"intro": [
			"The last two, A and B, make the scale whole. But some notes have been alone for so long that they can't stop shaking.",
			"Repeat their note quickly, without a pause, until they are calm. And stay in tune: only a clean line will carry this far.",
		],
		"task": "REACH A COMBO",
		"goal": "combo", "amount": 20,
		"kinds": {"note": 3.0, "tremolo": 1.0}, "tones": [T.C, T.D, T.E, T.F, T.G], "new": [{"tones": [T.A, T.B]}, {"kind": "tremolo", "weight": 1.0}],
		"wait": 2.0, "crowd": 3, "layers": 1, "darkness": 1.0,
		"phrase": 2,
		"outro": ["Seven notes, one voice. Now you need more than one voice."],
	},
	{
		"title": "THREE VOICES",
		"intro": [
			"Some notes held on to each other when the dark came. They travel in threes, and three notes together are a chord.",
			"Every right note charges your ring. When it is full you can strike a chord yourself, and every note in it will answer at once.",
		],
		"task": "STRIKE CHORDS",
		"goal": "chords", "amount": 2,
		"kinds": {"note": 3.0, "triad": 1.0}, "tones": SEVEN, "new": [{"kind": "triad", "weight": 1.0}],
		"wait": 2.8, "crowd": 3, "layers": 2, "darkness": 1.0,
		"phrase": 3,
		"outro": ["That was the last phrase. You know the whole song now. But something else has learned your sound."],
	},
	{
		"title": "HOLD YOUR BREATH",
		"intro": [
			"It is darker here. Pieces of the Silence itself are hunting you, and they feed on noise.",
			"You can't outplay them. When one is close, stop. Let the quiet be yours, not theirs.",
		],
		"task": "OUTLAST THE RESTS",
		"goal": "kills", "target": "rest", "amount": 5,
		"kinds": {"note": 1.0, "rest": 1.0}, "tones": SEVEN, "new": [{"kind": "rest", "weight": 1.0}],
		"wait": 2.6, "crowd": 3, "layers": 1, "darkness": 0.35,
		"outro": ["Silence is a part of music too. It only has to know its place."],
	},
	{
		"title": "BETWEEN THE KEYS",
		"intro": [
			"Between the notes you know there are others. Most people forgot that they were ever there.",
			"Hold {shift} and listen again.",
		],
		"task": "BRING HOME LOST NOTES",
		"goal": "kills", "amount": 15,
		"kinds": {"note": 4.0, "tremolo": 1.0}, "tones": SEVEN, "new": [{"tones": [T.CS, T.DS, T.FS, T.GS, T.AS, T.C2]}],
		"wait": 2.0, "crowd": 4, "layers": 2, "darkness": 1.0,
		"outro": ["Twelve tones, and none of them missing. It is waiting for you now."],
	},
	{
		"title": "FORTISSIMO",
		"intro": [
			"The Silence is afraid. It sends everything it has left, and the louder the notes get, the less they listen.",
			"Stay alive. Let the music carry you.",
		],
		"task": "SURVIVE",
		"goal": "seconds", "amount": 60,
		"kinds": {"note": 5.0, "tremolo": 1.5, "triad": 1.0, "crescendo": 1.2}, "tones": SEVEN, "new": [{"kind": "crescendo", "weight": 1.2}],
		"wait": 2.6, "crowd": 5, "layers": 3, "darkness": 1.0,
		"outro": ["Then, all at once, everything stops."],
	},
	{
		"title": "THE SILENCE",
		"intro": [
			"There it is. It was never a monster. It is only what is left of a place when nobody sings.",
			"It holds the song and doesn't know what it is for. Show it. Play every phrase, note by note, in order.",
		],
		"task": "PLAY THE SONG BACK",
		"goal": "phrases", "amount": 5, "boss": "silence", "ending": true,
		"kinds": {"note": 1.0}, "tones": SEVEN,
		"wait": 5.0, "crowd": 2, "layers": 0, "darkness": 0.6,
		"outro": [
			"The chord hangs in the air. And the Silence, for the first time, hums along.",
			"Windows open. Somewhere a kettle whistles in tune. The world remembers.",
			"You were the last tuning fork. Now you are only the first.",
			"THE END. Thank you for playing.",
		],
	},
	{
		"title": "BEETHOVEN'S FIFTH",
		"intro": [
			"An encore. The world has its song back, and the noise has woken something much older.",
			"Four notes, like a fist on a door. It knocks three times, and then the wave comes: leave the circle, or jump through the wave with {flash}.",
			"Then it plays, and you listen. Answer with the same notes, in the same order.",
		],
		"task": "ANSWER THE KNOCK",
		"goal": "phrases", "amount": 7, "boss": "fate", "piece": FIFTH,
		"kinds": {"note": 1.0}, "tones": SEVEN,
		"wait": 5.0, "crowd": 3, "layers": 0, "darkness": 0.8,
		"outro": ["Short, short, short, long. All it wanted was for somebody to open the door."],
	},
]
