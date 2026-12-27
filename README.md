# ChordStrike

An arena shooter where the enemies are musical notes. Play an enemy's note to destroy it, build a
combo, then play three notes together to strike a chord.

## Play

Open the project in Godot (tested with 4.8) and press F5, or run `godot --path .`

| Action | Control |
| --- | --- |
| Move | Hold a mouse button, or click where you want to go, on the floor or on the minimap |
| Aim | Mouse: the enemy nearest to the cursor is marked, and your shots go to it |
| Shoot C D E F G A B | Q W E R A S D |
| Shoot a sharp | Hold Shift |
| Chord | C, then three notes |
| Flash | F jumps toward the mouse, again after 10 seconds |
| Camera | Y switches between locked and free. Drag a free one with the middle mouse button, Space brings it back to the ship |
| Pause | Esc |

The keys keep their place on every keyboard layout, and the game shows the letters printed on yours.
**Keys** in the menu puts any of them on another key or mouse button. If that one is taken, the two change places.

**Modes.** The tutorial teaches everything in a few minutes and can't be lost. The story, *The Lost Song*,
has eight chapters that are saved as you go. Endless mode adds notes and enemies over time and keeps a
best score for each difficulty.

**Bosses.** Nine famous pieces of music, open from the start: Ode to Joy, Beethoven's Fifth, Für Elise, In the Hall of
the Mountain King, Canon in D, Toccata and Fugue, the Moonlight Sonata, Gymnopédie No. 1 and Flight of the Bumblebee.
Each knocks three times and attacks in its own way, then plays a phrase. Play it back, note by note. The first phrase
can't hurt you, and a chord ends the fight.

**Stages.** Endless mode has eight, one for everything that is new. Between two of them, and between the chapters of the
story, the ship flies through a tunnel of sheet music and comes out in an arena of another color.
The mouse steers it there, and the notes you play light up the walls.

**Practice.** Whatever is new comes alone first: two or three slow enemies, one after the other, that can't hurt you,
with the name and the keys on the screen until you are done. Then the horde brings it too. It holds back until you have
cleared the field, but only for a few seconds. In endless mode a new chord is practised about every minute, and triads
only bring chords you have practised in this run.

**Target.** You don't have to hit anything exactly. The marked enemy is lit so you can read its note, shots curve
into it past everything else while a ring closes around it, and the camera leans a little that way. A Tremolo or Triad you have begun stays marked until
you move the mouse to another enemy. With no enemy near the cursor, a shot flies straight to the cursor
and hits what it meets first.

**Minimap.** It shows the whole arena, every enemy in the color of its next note, and the way the ship was sent. Arrows
close in on the place you clicked, and a ring stays there until you arrive or shoot.

**Kiting.** The horde comes in groups from one side, and every shot stops the ship for a moment. Step back between
two shots to stay ahead of it: click, shoot, click, shoot. A place you only clicked is forgotten with the next shot,
but while you hold the button the ship moves on by itself. A right note throws the enemy back, and a kill also shoves
the ones around it.

**Combo.** Every right note adds 10% to the score of the next kills and brings in more of the music.
A wrong note for the marked enemy ends the combo.

**Chord.** Ten right notes fill the ring around the ship. The key C then slows time and shows the twelve
notes, with the ones that still lead to a chord lit up. A major, minor, diminished or augmented chord
takes those three notes away from every enemy around you.

| Enemy | How to beat it |
| --- | --- |
| Note | Play the letter it carries |
| Tremolo | Play its note three times, quickly: it recovers when you pause |
| Triad | Play its three notes in any order, or strike its chord |
| Rest | Stop playing until it fades |
| Crescendo | Kill it early: it grows bigger, faster and tougher |

## Settings

- **Graphics.** High has the glow, which takes about 60% of the graphics card's time. Medium goes without it
  and is the default on graphics built into the processor. Low also drops the waves on the floor and the light of shots.
- **Difficulty.** Easy, normal or hard, for the story and endless mode. It counts from the next run on.
- **Camera.** Locked on the ship, leaning toward the mouse, or free: then you move it by pushing the mouse against an
  edge of the screen, or by dragging the floor with the middle mouse button. Its speed and how wide that edge is have their own sliders.
- **Show keys on enemies.** The key for a note is on a badge under it. Turn it off once you know them.
- **Raw mouse input.** Reads the mouse directly, without the desktop's pointer speed and acceleration, and
  makes the sensitivity slider count. When Godot runs natively on Wayland, the desktop's acceleration stays in.

## Develop

On a fresh clone, run `godot --headless --import` once.

- **Tests:** `godot --headless --fixed-fps 60 res://tests/Tests.tscn`
- **Balance:** `godot --headless --fixed-fps 30 res://tests/Bot.tscn` lets a bot play endless mode on every difficulty,
  in about two minutes. It stands still, only runs away, or kites, and kiting has to last the longest by far
- **Sound effects and music:** `python3 tools/make_audio.py` rebuilds them all (needs numpy and ffmpeg)
- **A new enemy:** extend `EnemyNote`, choose its notes in `_pick_notes()`, and add its scene to
  `SCENES` and a step with the title of its stage to `TIMELINE` in `scenes/player/enemy_generator.gd`, which also gives it its practice
- **A new boss:** add its phrases, chord, rhythm and attack to `scenes/story/bosses.gd`, and a button for it to the
  Bosses panel in `Menu.tscn`. Attacks are in `enemy_piece.gd`. Only use music that is in the public domain
- **The story:** text, goals and enemies of every chapter are in `scenes/story/story.gd`
