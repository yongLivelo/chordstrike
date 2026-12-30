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

## The last enemy fights like the bosses, see bosses.gd, and with a different one of their attacks for every phrase.
const SILENCE: Dictionary = {
	"title": "THE SILENCE", "composer": "",
	"song": SONG, "chord": [T.A, T.C, T.E], "beat": 0.6, "unit": 0.3, "last": 2.0, "music": "silence",
	"attacks": ["wave", "petals", "rounds", "beams", "drift"], "color": Color(0.7, 0.72, 0.95), "speed": 120,
	"hint": "Dodge, listen, and play its song back, note by note",
}

## goal: what the progress counts, up to `amount`.
##     kills (only of the kind in `target`, if given), combo, chords, seconds, or phrases of the last enemy.
##     With "rule" the rule of the chapter counts by itself.
## rule: what no other chapter does, the name of a script in rules/.
## hint: that rule in one line, or what to press, for those who have skipped the tutorial. Shown at the start of the goal.
## phrase: the part of the song heard at the end.
## kinds: weight of each enemy. tones: the notes they carry. new: the steps that are practised first, see enemy_generator.gd.
## wait: seconds between groups of enemies, before the difficulty. crowd: how many at once.
## calls: what is said when that share of the goal is reached: who, and what.
## layers: how much of the music is back. darkness: brightness of what lies outside the ship's light.
const CHAPTERS: Array[Dictionary] = [
	{
		"title": "THE QUIET",
		"intro": [
			"The world used to hum. One night the hum stopped, and nobody could remember the song it came from.",
			"You are the last tuning fork. You can still ring.",
			"The notes of the song drift through the dark, wild and lonely. Play a note its own sound, and it comes home.",
		],
		"task": "BRING LOST NOTES HOME",
		"goal": "rule", "amount": 14, "rule": "home",
		"hint": "Put the mouse near a note and press the key on its badge.\nHold a mouse button to fly.",
		"kinds": {"note": 1.0}, "tones": [], "new": [{"tones": [T.C, T.D, T.E]}],
		"wait": 2.2, "crowd": 2, "layers": 0, "darkness": 1.0,
		"phrase": 0,
		"calls": {0.5: ["A NOTE", "Is somebody there? I thought I was the only one left."]},
		"outro": ["Did you hear that? Five notes, side by side. That was a piece of the song."],
	},
	{
		"title": "A HEARTBEAT",
		"intro": [
			"Something answers from far away: a slow, low pulse. The world is listening again.",
			"More notes have heard you. F and G are out there too, and neither of them has a sense of direction.",
			"They only dare to move when the heart beats. Play together with it, and everybody with the same note will answer.",
		],
		"task": "CALL LOST NOTES HOME",
		"goal": "kills", "amount": 24, "rule": "heart",
		"hint": "They step with the heart under your ship.\nPlay when it swells, and one note brings home all of its kind.",
		"kinds": {"note": 1.0}, "tones": [T.C, T.D, T.E], "new": [{"tones": [T.F, T.G]}],
		"wait": 2.0, "crowd": 3, "layers": 1, "darkness": 1.0,
		"phrase": 1,
		"calls": {0.6: ["???", "Quiet."]},
		"outro": ["Another phrase. Whatever took the song will have noticed by now.", "THE SILENCE: Quiet. It was quiet. Why are you doing this?"],
	},
	{
		"title": "TREMBLING",
		"intro": [
			"The last two, A and B, make the scale whole. But some notes have been alone for so long that they can't stop shaking.",
			"Repeat their note quickly, without a pause, until they are calm. And stay in tune: only a clean line will carry this far.",
		],
		"task": "REACH A COMBO",
		"goal": "combo", "amount": 35, "rule": "answer",
		"hint": "Right notes in a row are a combo. A wrong one ends it.\nRepeat a trembling note quickly until it is calm.",
		"kinds": {"note": 3.0, "tremolo": 1.0}, "tones": [T.C, T.D, T.E, T.F, T.G], "new": [{"tones": [T.A, T.B]}, {"kind": "tremolo", "weight": 1.0}],
		"wait": 2.0, "crowd": 3, "layers": 1, "darkness": 1.0,
		"phrase": 2,
		"calls": {0.5: ["THE SILENCE", "They were asleep. Now look at them shake."]},
		"outro": ["A NOTE: We weren't asleep. We were scared.", "Seven notes, one voice. Now you need more than one voice."],
	},
	{
		"title": "THREE VOICES",
		"intro": [
			"Some notes held on to each other when the dark came. They travel in threes, and three notes together are a chord.",
			"Every right note charges your ring. When it is full you can strike a chord yourself, and every note in it will answer at once.",
		],
		"task": "STRIKE CHORDS",
		"goal": "chords", "amount": 3,
		"hint": "Ring full? Press the key {chord}, then play three notes.\nThe lit ones fit together.",
		"kinds": {"note": 3.0, "triad": 1.0}, "tones": SEVEN, "new": [{"kind": "triad", "weight": 1.0}],
		"wait": 2.8, "crowd": 3, "layers": 2, "darkness": 1.0,
		"phrase": 3,
		"calls": {0.5: ["A NOTE", "Three of us at once! Again!"]},
		"outro": ["That was the last phrase. You know the whole song now. But something else has learned your sound."],
	},
	{
		"title": "HOLD YOUR BREATH",
		"intro": [
			"It is darker here. Pieces of the Silence itself are hunting you, and they feed on noise.",
			"You can't outplay them. When one is close, stop. Let the quiet be yours, not theirs.",
			"The only light left is the one your notes make. In the dark, the Rests glow and the others lose your track.",
		],
		"task": "OUTLAST THE RESTS",
		"goal": "kills", "target": "rest", "amount": 9, "rule": "breath",
		"hint": "Play to see the notes. Stop, and the dark shows you the Rests.",
		"kinds": {"note": 1.0, "rest": 1.0}, "tones": SEVEN, "new": [{"kind": "rest", "weight": 1.0}],
		"wait": 2.6, "crowd": 3, "layers": 1, "darkness": 0.35,
		"calls": {0.4: ["THE SILENCE", "You stopped. Why did you stop?"], 0.8: ["THE SILENCE", "Nobody ever stops for me."]},
		"outro": ["Silence is a part of music too. It only has to know its place.", "THE SILENCE: ...You listened."],
	},
	{
		"title": "BETWEEN THE KEYS",
		"intro": [
			"Between the notes you know there are others. Most people forgot that they were ever there.",
			"The Silence has hidden them well. Hold {shift} and look again. Some can't even decide which side they are on.",
		],
		"task": "CALL LOST NOTES HOME",
		"goal": "kills", "amount": 35, "rule": "between",
		"hint": "Hold {shift} to look for the hidden ones.",
		"kinds": {"note": 4.0, "tremolo": 1.0}, "tones": SEVEN, "new": [{"tones": [T.CS, T.DS, T.FS, T.GS, T.AS, T.C2]}, {"kind": "trill", "weight": 1.0}],
		"wait": 2.0, "crowd": 4, "layers": 2, "darkness": 1.0,
		"calls": {0.5: ["A NOTE", "I had no idea there was room between us."]},
		"outro": ["Twelve tones, and none of them missing.", "THE SILENCE: Twelve? I was sure I had hidden the small ones."],
	},
	{
		"title": "HALF OF EVERYTHING",
		"intro": [
			"The Silence has learned something from you. Whatever it can't keep quiet, it breaks.",
			"THE SILENCE: One voice is noise. Two half voices are only half as loud. It is simple.",
			"A NOTE: It is not simple! There are twice as many of us now!",
		],
		"task": "PUT THE HALVES TOGETHER",
		"goal": "rule", "amount": 9, "rule": "halves",
		"hint": "Break a half note, then play both of its pieces,\none right after the other.",
		"kinds": {"note": 2.0, "half": 3.0}, "tones": SEVEN, "new": [{"kind": "half", "weight": 3.0}],
		"wait": 2.6, "crowd": 6, "layers": 2, "darkness": 0.8,
		"calls": {0.5: ["THE SILENCE", "That should not have worked."]},
		"outro": ["Two quarters make a half, and two halves make a whole. Some things can't be broken, only counted differently."],
	},
	{
		"title": "THE CONDUCTOR",
		"intro": [
			"Somebody is beating time in the dark. Not the Silence: somebody who works for it.",
			"THE CONDUCTOR: From the top! Faster! And nobody, nobody, makes a mistake!",
			"It never comes close. It lets the others run. Get to it first.",
			"And while it conducts, the tempo rises. For everybody. Also for you.",
		],
		"task": "TAKE THE BATON AWAY",
		"goal": "kills", "target": "conductor", "amount": 9, "rule": "tempo",
		"hint": "While somebody conducts, everything gets faster, also your ship.\nTake a baton away to slow it down.",
		"kinds": {"note": 4.0, "half": 1.0, "tremolo": 1.0, "conductor": 1.6}, "tones": SEVEN, "new": [{"kind": "conductor", "weight": 1.6}],
		"wait": 2.4, "crowd": 6, "layers": 3, "darkness": 0.9,
		"calls": {0.4: ["THE CONDUCTOR", "Who let that fork into my orchestra?"], 0.8: ["THE CONDUCTOR", "...You are in tune. That is very annoying."]},
		"outro": ["THE CONDUCTOR: It promised me an orchestra that never plays a wrong note. An orchestra that never plays. I should have read the small print.", "It breaks the baton in two and walks home, humming. Now the Silence has nobody left to hide behind."],
	},
	{
		"title": "FORTISSIMO",
		"intro": [
			"The Silence is afraid. It sends everything it has left, and the louder the notes get, the less they listen.",
			"Stay alive until it runs out of breath. It has never had to hold a note before.",
			"It is closing in from all sides. Be loud! Every note you play home pushes it back.",
		],
		"task": "SURVIVE",
		"goal": "seconds", "amount": 75, "rule": "storm",
		"hint": "Stay out of the dark. Every kill pushes it back.",
		"calls": {0.35: ["THE SILENCE", "Stop. Stop. I can't hear myself."], 0.75: ["A NOTE", "Keep going! It is almost out of breath!"]},
		"kinds": {"note": 5.0, "tremolo": 1.5, "triad": 1.0, "crescendo": 1.2, "half": 1.0, "trill": 1.0}, "tones": SEVEN, "new": [{"kind": "crescendo", "weight": 1.2}],
		"wait": 2.6, "crowd": 5, "layers": 3, "darkness": 1.0,
		"outro": ["Then, all at once, everything stops.", "THE SILENCE: Come here, then. Show me what it was all for."],
	},
	{
		"title": "THE SILENCE",
		"intro": [
			"There it is. It was never a monster. It is only what is left of a place when nobody sings.",
			"THE SILENCE: Everybody left. The song was all I had, and it wouldn't say a word to me.",
			"It holds the song and doesn't know what it is for. Show it. Play every phrase, note by note, in order.",
		],
		"task": "PLAY THE SONG BACK",
		"goal": "phrases", "amount": 5,
		"kinds": {"note": 1.0}, "tones": SEVEN,
		"wait": 5.0, "crowd": 2, "layers": 0, "darkness": 0.7,
		"outro": [
			"The chord hangs in the air. And the Silence, for the first time, hums along.",
			"THE SILENCE: ...So that is how it goes.",
			"Windows open. Somewhere a kettle whistles in tune. The world remembers.",
			"You were the last tuning fork. Now you are only the first.",
		],
	},
]
