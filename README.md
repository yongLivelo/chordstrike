# ChordStrike

An arena shooter where the enemies are musical notes. Play an enemy's note to destroy it, build a
combo, then play three notes together to strike a chord.

## Play

Open the project in Godot (tested with 4.8) and press F5, or run `godot --path .`

| Action | Control |
| --- | --- |
| Move | Hold or click a mouse button |
| Aim | Mouse |
| Shoot C D E F G A B | Q W E R A S D |
| Shoot a sharp | Hold Shift |
| Chord | Space, then three notes |
| Pause | Esc |

The keys keep their place on every keyboard layout, and the game shows the letters printed on yours.

**Modes.** The tutorial teaches everything in a few minutes and can't be lost. The story, *The Lost Song*,
has eight chapters that are saved as you go. Endless mode adds notes and enemies over time and keeps a
best score for each difficulty.

**Combo.** Every right note adds 10% to the score of the next kills and brings in more of the music.
A wrong note ends the combo.

**Chord.** Ten right notes fill the ring around the ship. Space then slows time and shows the twelve
notes, with the ones that still lead to a chord lit up. A major, minor, diminished or augmented chord
takes those three notes away from every enemy around you.

| Enemy | How to beat it |
| --- | --- |
| Note | Play the letter it carries |
| Tremolo | Play its note three times, quickly: it recovers when you pause |
| Triad | Play its three notes in any order, or strike its chord. New chords are named before they come |
| Rest | Stop playing until it fades |
| Crescendo | Kill it early: it grows bigger, faster and tougher |

## Settings

- **Graphics.** High has the glow, which takes about 60% of the graphics card's time. Medium goes without it
  and is the default on graphics built into the processor. Low also drops the waves on the floor and the light of shots.
- **Difficulty.** Easy, normal or hard, for the story and endless mode. It counts from the next run on.
- **Show keys on enemies.** The key for a note is on a badge under it. Turn it off once you know them.
- **Raw mouse input.** Reads the mouse directly, without the desktop's pointer speed and acceleration, and
  makes the sensitivity slider count. When Godot runs natively on Wayland, the desktop's acceleration stays in.

## Develop

On a fresh clone, run `godot --headless --import` once.

- **Tests:** `godot --headless res://tests/Tests.tscn`
- **Sound effects and music:** `python3 tools/make_audio.py` rebuilds them all (needs numpy and ffmpeg)
- **A new enemy:** extend `EnemyNote`, choose its notes in `_pick_notes()`, and add its scene to
  `SCENES` and a step to `TIMELINE` in `scenes/player/enemy_generator.gd`
- **The story:** text, goals and enemies of every chapter are in `scenes/story/story.gd`
