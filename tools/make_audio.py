#!/usr/bin/env python3
"""Synthesises every file in assets/audio/sfx and assets/audio/music.

    python3 tools/make_audio.py          # needs numpy and ffmpeg

The music is in A minor, so the seven natural notes the player shoots are always in key.
It loops seamlessly because every effect is applied circularly.
"""
import pathlib
import re
import subprocess
import wave
from concurrent.futures import ProcessPoolExecutor

import numpy as np

SR = 44100
AUDIO = pathlib.Path(__file__).resolve().parent.parent / "assets" / "audio"
rng = np.random.default_rng(7)


# --- building blocks ---------------------------------------------------------


def secs(seconds):
    return np.arange(int(seconds * SR)) / SR


def hz(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


def decay(t, tau, attack=0.002):
    return np.minimum(1.0, t / attack) * np.exp(-t / tau)


def sweep(t, start, end, tau):
    """Sine gliding from one frequency to another."""
    return np.sin(2 * np.pi * np.cumsum(end + (start - end) * np.exp(-t / tau)) / SR)


def band(x, low, high):
    """Zero-phase band-pass along the last axis (circular, so loops stay loops)."""
    f = np.fft.rfftfreq(x.shape[-1], 1 / SR) + 1e-9
    gain = 1 / np.sqrt(1 + (low / f) ** 6) / np.sqrt(1 + (f / high) ** 6)
    return np.fft.irfft(np.fft.rfft(x) * gain, x.shape[-1])


def noise(t, low, high):
    x = band(rng.normal(size=len(t)), low, high)
    return x / np.abs(x).max()


def pluck(midi, t, tau, brightness=6.0, harmonics=24):
    """Saw-like tone whose upper harmonics die first, like a plucked string."""
    f = hz(midi)
    out = np.zeros(len(t))
    for k in range(1, harmonics + 1):
        if f * k > 16000:
            break
        out += np.sin(2 * np.pi * f * k * t + k) / k * np.exp(-t / tau * (1 + (k - 1) / brightness))
    return out * np.minimum(1.0, t / 0.002)


def bell(midi, t, tau, ratio=3.5):
    f = hz(midi)
    wobble = np.sin(2 * np.pi * f * ratio * t) * np.exp(-t / (tau * 0.3))
    return np.sin(2 * np.pi * f * t + 1.6 * wobble) * decay(t, tau)


def at(offset, x, length):
    """x moved to start `offset` seconds into a clip of `length` samples."""
    out = np.zeros(length)
    start = int(offset * SR)
    part = x[: length - start]
    out[start : start + len(part)] = part
    return out


def room(x, tau=0.35, wet=0.25):
    """Adds a short reverb tail to a one-shot."""
    x = x * np.clip(np.arange(len(x), 0, -1) / (0.3 * len(x)), 0, 1)  # no click where the dry sound stops
    tail = secs(tau * 4)
    ir = band(rng.normal(size=len(tail)), 250, 7000) * np.exp(-tail / tau)
    n = len(x) + len(tail)
    rev = np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(ir / np.sqrt((ir**2).sum()), n), n)
    return np.pad(x, (0, len(tail))) + wet * rev


# --- sound effects -----------------------------------------------------------


def write_wav(name, x, peak_db):
    x = x / np.abs(x).max() * 10 ** (peak_db / 20)
    fade = len(x) // 5
    x[-fade:] *= np.linspace(1, 0, fade)
    path = AUDIO / "sfx" / f"{name}.wav"
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(SR)
        f.writeframes((x * 32767).astype("<i2").tobytes())


def make_sfx():
    # Every right note. The game raises its pitch as the combo grows.
    t = secs(0.35)
    write_wav("combo", bell(81, t, 0.09) + 0.4 * bell(88, t, 0.05), -9)

    t = secs(0.9)
    run = sum(at(i * 0.06, bell(m, t, 0.18), len(t)) for i, m in enumerate((69, 72, 76, 81, 84)))
    write_wav("combo_milestone", room(run, 0.3, 0.3), -7)

    t = secs(0.45)
    fall = sweep(t, 330, 140, 0.12) + sweep(t, 349, 147, 0.12)
    write_wav("combo_break", np.tanh(1.5 * fall * decay(t, 0.13)) + 0.3 * noise(t, 200, 1800) * decay(t, 0.05), -9)

    t = secs(0.55)
    thud = sweep(t, 210, 44, 0.05) * decay(t, 0.16)
    crunch = noise(t, 300, 5000) * decay(t, 0.05)
    clash = (pluck(52, t, 0.12) + pluck(53, t, 0.12)) * 0.25
    write_wav("damage", np.tanh(2.2 * (thud + 0.7 * crunch + clash)), -3)

    t = secs(2.2)
    boom = sweep(t, 260, 27, 0.16) * decay(t, 0.55)
    wash = noise(t, 80, 900) * decay(t, 0.6) + noise(t, 900, 9000) * decay(t, 0.16)
    sink = np.exp(-t / 1.1)
    wail = sum(np.sin(2 * np.pi * np.cumsum(hz(m) * sink) / SR) for m in (69, 70, 75, 76)) * decay(t, 0.7, 0.01)
    write_wav("player_death", room(np.tanh(1.8 * (boom + 0.6 * wash + 0.16 * wail)), 0.6, 0.35), -2)

    # One kill sound per enemy type, each echoing what the enemy is.
    t = secs(0.3)
    pop = sweep(t, 420, 1250, 0.05) * decay(t, 0.045) + 0.7 * noise(t, 1800, 9000) * decay(t, 0.035)
    write_wav("kill_note", pop + 0.7 * sweep(t, 180, 60, 0.03) * decay(t, 0.06), -8)

    t = secs(0.8)
    stack = sum(at(i * 0.045, pluck(m, t, 0.16), len(t)) for i, m in enumerate((69, 73, 76, 81)))
    write_wav("kill_triad", room(stack * 0.5 + noise(t, 1500, 9000) * decay(t, 0.05) + sweep(t, 160, 50, 0.04) * decay(t, 0.1), 0.35, 0.3), -5)

    t = secs(0.55)
    flutter = 0.5 + 0.5 * np.sign(np.sin(2 * np.pi * np.cumsum(34 - 26 * t / t[-1]) / SR))
    flutter = band(flutter, 0.001, 400)
    write_wav("kill_tremolo", (pluck(76, t, 0.3) * 0.6 + noise(t, 1200, 7000) * 0.6) * flutter * decay(t, 0.2), -7)

    t = secs(1.0)
    swell = np.clip(t / 0.2, 0, 1) ** 3 * (t < 0.2)
    late = np.maximum(t - 0.2, 0)
    boom = sweep(late, 240, 38, 0.06) * decay(late, 0.22) * (t >= 0.2)
    write_wav("kill_crescendo", room(np.tanh(1.6 * (noise(t, 300, 6000) * swell * 0.7 + boom + 0.5 * noise(t, 400, 7000) * decay(late, 0.07) * (t >= 0.2))), 0.4, 0.3), -4)

    t = secs(1.1)
    breath = noise(t, 500, 2600) * np.sin(np.pi * np.clip(t / 0.9, 0, 1)) ** 2
    write_wav("kill_rest", room(0.5 * breath + 0.35 * bell(76, t, 0.4) + 0.2 * bell(83, t, 0.5), 0.6, 0.5), -9)

    t = secs(0.8)
    write_wav("chord_ready", room(bell(76, t, 0.25) + at(0.09, bell(81, t, 0.3), len(t)) + at(0.18, bell(88, t, 0.35), len(t)), 0.5, 0.4), -9)

    t = secs(0.7)
    write_wav("chord_open", (sweep(t, 900, 90, 0.16) * 0.5 + noise(t, 200, 2400)) * decay(t, 0.2, 0.03), -10)

    t = secs(1.3)
    boom = sweep(t, 330, 41, 0.07) * decay(t, 0.38)
    air = noise(t, 700, 11000) * decay(t, 0.22, 0.004)
    write_wav("chord_strike", room(np.tanh(2.0 * (boom + 0.55 * air)), 0.5, 0.35), -3)

    t = secs(0.5)
    buzz = pluck(45, t, 0.2, 14) + pluck(46, t, 0.2, 14) + pluck(51, t, 0.2, 14)
    write_wav("chord_fail", np.tanh(buzz * 0.8) * decay(t, 0.2), -8)

    t = secs(0.08)
    write_wav("ui_move", bell(84, t, 0.018), -16)
    t = secs(0.2)
    write_wav("ui_click", bell(76, t, 0.05) + at(0.04, bell(88, t, 0.05), len(t)), -11)


# --- music -------------------------------------------------------------------

BEAT = 23625  # samples: exactly 112 BPM at 44.1 kHz
BAR = 4 * BEAT
CHORDS = {
    # pad voicing, bass root
    "Am": ((57, 60, 64, 71), 33),
    "F": ((53, 57, 60, 64), 29),
    "C": ((55, 60, 64, 67), 36),
    "G": ((55, 59, 62, 69), 31),
    "Dm": ((57, 62, 65, 72), 38),
    "Em": ((55, 59, 64, 71), 28),
    "E": ((56, 59, 64, 71), 28),
}
SONG = (
    "Am Am F F C C G G "
    "Am Am F F C C Em G "
    "Dm Dm Am Am F F C G "
    "Dm Dm Am Am F G Em Em"
).split()
TOTAL = len(SONG) * BAR

# Sparse top line of eight bars, four times: (beat, midi, beats held)
TOP_LINE = 4 * [((0, 76, 3), (3, 79, 1), (4, 81, 4), (10, 84, 2), (12, 83, 2), (14, 79, 2), (16, 76, 6), (24, 74, 3), (27, 76, 1), (28, 74, 4))]
ARP = (0, 2, 4, 6, 3, 5, 7, 5, 0, 2, 4, 6, 7, 6, 5, 3)

# The song the story looks for: its four phrases from scenes/story/story.gd, twice each, with chords of their own.
LOST_SONG = " ".join(2 * f"{four} " for four in ("Am Am G F", "C F C Am", "F Dm F G", "Am F E Am")).split()
LOST_PHRASES = ((69, 72, 76, 74, 72), (76, 79, 81, 79, 76), (77, 76, 74, 72, 71), (72, 71, 69, 68, 69))
LOST_LINE = [
    [(beat + again, midi, held) for again in (0, 16) for midi, (beat, held) in zip(phrase, ((0, 2), (2, 2), (4, 4), (8, 4), (12, 4)))]
    for phrase in LOST_PHRASES
]
LOST_ARP = (0, 4, 2, 5, 4, 6, 5, 7, 6, 4, 5, 2, 4, 1, 2, 0)


def put(track, x, start):
    """Mixes x into a looping track; whatever runs past the end wraps to the start."""
    index = (start + np.arange(x.shape[-1])) % track.shape[-1]
    track[..., index] += x


def reverb(track, tau, wet):
    tail = secs(tau * 5)
    ir = band(rng.normal(size=(2, len(tail))), 220, 6500) * np.exp(-tail / tau)
    ir /= np.sqrt((ir**2).sum(axis=1, keepdims=True))
    return track + wet * np.fft.irfft(np.fft.rfft(track) * np.fft.rfft(ir, track.shape[-1]), track.shape[-1])


def ping_pong(track, step, feedback, repeats=5):
    out = track.copy()
    for i in range(1, repeats + 1):
        echo = np.roll(track, step * i, axis=1)
        out += feedback**i * (echo[::-1] if i % 2 else echo)
    return out


def pad_chord(notes, length):
    t = np.arange(length + SR) / SR
    env = np.clip(t / 0.35, 0, 1) * np.clip((len(t) / SR - t) / 0.95, 0, 1)
    cutoff = 1500 + 700 * np.sin(np.pi * t / t[-1])
    out = np.zeros((2, len(t)))
    for midi in notes:
        for channel in range(2):
            for detune in (-9, -4, 0, 5, 10):
                f = hz(midi + detune / 100 + (channel - 0.5) * 0.03)
                phase = 2 * np.pi * (f * t + rng.random())
                for k in range(1, 13):
                    out[channel] += np.sin(k * phase) / k * np.exp(-((k * f / cutoff) ** 2))
    return out * env


def write_ogg(name, pcm, folder="music", quality=4):
    subprocess.run(
        ["ffmpeg", "-v", "error", "-y", "-f", "s16le", "-ar", str(SR), "-ac", "2", "-i", "-", "-c:a", "libvorbis", "-q:a", str(quality), str(AUDIO / folder / f"{name}.ogg")],
        input=pcm,
        check=True,
    )


def make_music(name="music", song=SONG, top_line=TOP_LINE, arp_steps=ARP, high_bass=(3, 6)):
    pads, bass, kick, hats, clap, arp, lead = (np.zeros((2, TOTAL)) for _ in range(7))
    t = secs(0.45)
    kick_hit = sweep(t, 170, 45, 0.03) * decay(t, 0.15) + 0.2 * noise(t, 1500, 6000) * decay(t, 0.004)
    t = secs(0.3)
    bursts = sum(at(d, noise(t, 900, 6500) * decay(t, tau), len(t)) for d, tau in ((0, 0.008), (0.011, 0.008), (0.022, 0.09)))
    clap_hit = bursts + 0.5 * sweep(t, 240, 180, 0.02) * decay(t, 0.06)
    closed = noise(secs(0.12), 7500, 15000) * decay(secs(0.12), 0.022)
    opened = noise(secs(0.3), 6500, 15000) * decay(secs(0.3), 0.085)

    cache = {}
    bar = 0
    while bar < len(song):
        chord = song[bar]
        length = 1
        while bar + length < len(song) and song[bar + length] == chord:
            length += 1
        if (chord, length) not in cache:
            cache[chord, length] = pad_chord(CHORDS[chord][0], length * BAR)
        put(pads, cache[chord, length], bar * BAR)
        bar += length

    t8 = secs(BEAT / 2 / SR * 1.05)
    t16 = secs(0.5)
    for bar, chord in enumerate(song):
        voicing, root = CHORDS[chord]
        start = bar * BAR
        for i in range(8):
            midi = root + (12 if i in high_bass else 0)
            tone = pluck(midi, t8, 0.17, 5, 18) + 0.8 * np.sin(2 * np.pi * hz(midi) * t8) * decay(t8, 0.2)
            put(bass, np.stack([tone, tone]) * np.clip((t8[-1] - t8) / 0.02, 0, 1), start + i * BEAT // 2)
        for beat in range(4):
            put(kick, np.stack([kick_hit, kick_hit]), start + beat * BEAT)
            put(hats, np.stack([opened * 0.7, opened * 0.9]) * 0.8, start + beat * BEAT + BEAT // 2)
            if beat % 2:
                put(clap, np.stack([clap_hit, clap_hit]), start + beat * BEAT)
        for i in range(16):
            put(hats, np.stack([closed * 0.9, closed * 0.6]) * (0.9 if i % 4 == 2 else 0.45), start + i * BEAT // 4)
        if bar % 8 == 7:  # a fill leads into the next phrase
            for i, level in ((13, 0.5), (14, 0.7), (15, 1.0)):
                put(clap, np.stack([clap_hit, clap_hit]) * level * 0.7, start + i * BEAT // 4)
        ladder = [n + 12 for n in voicing] + [n + 24 for n in voicing]
        for i, step in enumerate(arp_steps):
            tone = pluck(ladder[step], t16, 0.09, 4, 14) * (1.0 if i % 4 == 0 else 0.7)
            pan = 0.5 + 0.35 * np.sin(i * 0.8 + bar)
            put(arp, np.stack([tone * (1 - pan), tone * pan]), start + i * BEAT // 4)

    for section, phrase in enumerate(top_line):
        for beat, midi, held in phrase:
            t = secs(held * BEAT / SR + 0.4)
            vibrato = 1 + 0.004 * np.sin(2 * np.pi * 5.2 * t) * np.clip(t - 0.25, 0, 1)
            phase = 2 * np.pi * np.cumsum(hz(midi) * vibrato) / SR
            tone = np.sin(phase) + 0.35 * np.sin(2 * phase) + 0.22 * np.sin(3 * phase)
            tone *= np.clip(t / 0.03, 0, 1) * np.clip((t[-1] - t) / 0.4, 0, 1)
            put(lead, np.stack([tone, tone]), (section * 32 + beat) * BEAT)

    since_kick = (np.arange(TOTAL) % BEAT) / SR
    duck = 1 - 0.65 * np.exp(-since_kick / 0.12)

    def level(track, rms_db):
        return track / np.sqrt((track**2).mean()) * 10 ** (rms_db / 20)

    layers = {
        # Always playing, then two layers the combo brings in.
        "base": level(reverb(pads, 0.9, 0.5) * duck, -23) + level(bass * duck, -20) + level(kick, -20.5) + level(hats, -36),
        "drums": level(reverb(clap, 0.35, 0.3), -25) + level(hats, -30),
        "lead": level(reverb(ping_pong(arp, BEAT * 3 // 4, 0.42), 0.7, 0.35) * (0.4 + 0.6 * duck), -26) + level(reverb(ping_pong(lead, BEAT * 3 // 4, 0.35), 0.9, 0.5), -28),
    }
    gain = 0.89 / np.abs(sum(layers.values())).max()
    (AUDIO / "music").mkdir(parents=True, exist_ok=True)
    for layer, track in layers.items():
        pcm = (np.clip(track * gain, -1, 1).T * 32767).astype("<i2").tobytes()
        write_ogg(f"{name}_{layer}", pcm)


# --- music of the bosses -----------------------------------------------------
#
# Every phrase of a boss has a loop of its own, in a harmony that fits all of its notes: none of what plays under it is
# a semitone away from any of them. So the phrase can begin on any beat. The loop of the next phrase is always fuller.
# The game plays one of them at a time, together with the drums, which never stop.
# Wherever the tempo changes a new set begins, with drums of its own: see get_sets().

NAMES = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]

# beats: how long its loops are. drums: (sound, steps per beat, pattern, volume in dB).
# parts: (from which share of the fight, instrument, lowest note, steps per beat, pattern, volume in dB, pan).
# Patterns repeat until the loop is full. "." is a rest and "-" holds the note before it. A digit is how loud a drum is,
# or which note of the harmony, counted up from the lowest. "c" is three of them at once, "d" the three above the lowest.
# harmony: for every phrase, and at last for the chord. Its first note is the bass.
# first_end: the harmony of a chord that is another one before the turn. second: what is played instead after it.
ARRANGEMENTS = {
    # A hymn that turns into a march, with everybody singing.
    "ode": {
        "beats": 16,
        "drums": [("boom", 1, "9596", -20), ("tick", 2, "14", -36), ("tom", 4, "............................3.57", -31)],
        "parts": [
            (0.0, "bass", 36, 2, "0.0.0.1.", -20, 0.5), (0.0, "strings", 55, 1, "c---", -23, 0.5),
            (0.15, "pizz", 60, 2, ".c", -26, 0.7), (0.3, "choir", 60, 1, "d---", -24, 0.4),
            (0.45, "brass", 48, 2, "c..cc.c.", -25, 0.35), (0.6, "harpsichord", 72, 4, "0123432101234543", -28, 0.65),
            (0.8, "snare", 4, 4, "9...9.33", -30, 0.5), (1.0, "brass", 60, 1, "d-d-", -25, 0.6),
        ],
        "harmony": ["C G, G B D, A C, G B D", "C G, A C, G B D, C G", "C E G, A C E, C E G, G D", "C E G, G B D, A C E, G B D", "C E G, A C E, D A, C E G", "C E G, F A C, D F A, C E G", "C E G, A C E, C E G, G C D"],
    },
    # Short, short, short, long: from the basses, then from everywhere.
    "fifth": {
        "beats": 16,
        "drums": [("boom", 1, "9576", -20), ("tom", 2, ".5678...", -26), ("tick", 2, "13", -37)],
        "parts": [
            (0.0, "bass", 36, 2, ".0000---", -20, 0.5), (0.0, "strings", 55, 2, "c-------", -24, 0.5),
            (0.15, "bow", 60, 2, "........ .ccc c---", -23, 0.35), (0.3, "bow", 48, 4, "0", -27, 0.7),
            (0.45, "brass", 48, 2, ".ccc c---", -23, 0.6), (0.6, "bow", 72, 4, "3210", -27, 0.3),
            (0.8, "snare", 4, 4, "..9.9.9.9..33333", -29, 0.5), (1.0, "choir", 60, 1, "d---", -23, 0.5),
        ],
        "harmony": ["C D# G, C D# G, G A# D#, C D# G", "G B D F, G B D, G B D F, G D F", "C D#, F C, C D#, C D#", "C E G, G D, A C E, C E G", "C G, G D, A C, C G", "C G, A C, G D, C G", "C E G, G D, A C E, C E G"],
        "first_end": "C D# G, A# D# G, C D# G, C D# G",
    },
    # The left hand of the piano, broken chords of three, and later the other one answers.
    "elise": {
        "beats": 16,
        "drums": [("boom", 1, "7453", -21), ("tick", 3, "412312", -34)],
        "parts": [
            (0.0, "piano", 45, 3, "012...", -20, 0.4), (0.0, "strings", 57, 1, "c---", -26, 0.5),
            (0.15, "piano", 69, 3, "...012", -23, 0.65), (0.3, "bass", 33, 1, "0-1-", -21, 0.5),
            (0.45, "pizz", 60, 3, ".cc", -26, 0.3), (0.6, "strings", 72, 1, "2-1-0-1-", -26, 0.6),
            (0.8, "bell", 81, 3, "210", -30, 0.7), (0.8, "brush", 3, 3, "..5..7", -32, 0.5), (1.0, "choir", 57, 1, "d---", -24, 0.5),
        ],
        "harmony": ["A C, A C, A C, G# B", "A E, D F A, A E, E G D", "A E, A E, D A, A E", "E G# D, E G# D, E G#, E G# D", "A E, E G D, D A, A E", "D A, A E, D F# A, A E", "A C E, C E G, D A, A C E"],
    },
    # On tiptoe at first. Not at the end.
    "king": {
        "beats": 16,
        "drums": [("boom", 1, "8464", -21), ("tick", 2, "15", -34)],
        "parts": [
            (0.0, "pizz", 40, 2, "0.1.", -19, 0.45), (0.0, "reed", 52, 2, ".c", -25, 0.6),
            (0.2, "pizz", 64, 2, ".d", -24, 0.7), (0.2, "bass", 33, 2, "0...", -22, 0.5), (0.4, "reed", 57, 2, "01233.3.", -23, 0.35),
            (0.6, "brass", 48, 2, "c...c.cc", -23, 0.6), (0.6, "snare", 4, 4, "9.3.", -30, 0.5),
            (0.8, "bow", 69, 4, "0121", -25, 0.3), (0.8, "tom", 4, 4, "............7.89", -26, 0.5), (1.0, "choir", 60, 1, "d-d-", -22, 0.5),
        ],
        "harmony": ["A E, A E, A E, G D", "B D# F#, B D# F#, B D# F# A, B F#", "A# D F, A# D F, G A# D, A# D F", "A E, G D, A E, A E", "C E G, C E G, A C E, C E G", "A C E, A C E, D A, A C E"],
    },
    # One voice begins, and the others follow it two beats later.
    "canon": {
        "beats": 16,
        "drums": [("boom", 1, "7354", -22), ("tick", 2, "24", -36)],
        "parts": [
            (0.0, "pizz", 38, 1, "0121", -19, 0.5), (0.0, "strings", 62, 1, "2-1-0-1-", -23, 0.3),
            (0.15, "strings", 62, 1, "1-2-1-0-", -23, 0.7), (0.3, "harpsichord", 57, 2, "01232101", -25, 0.5),
            (0.45, "strings", 74, 1, "0-1-2-1-", -26, 0.5), (0.6, "bass", 38, 1, "0-", -22, 0.5),
            (0.8, "harpsichord", 69, 4, "0123212101234321", -27, 0.6), (0.8, "brush", 2, 2, "..5.", -32, 0.5), (1.0, "choir", 57, 1, "c---", -23, 0.5),
        ],
        "harmony": ["A E, B F#, A F#, A E", "A C# E, F# A C#, E G B, A C# E", "G B, F# A, E G B, A E", "E B, D A, B D, A C# E", "D A, B D, A E, D A", "D F# A, B D F#, A E, D F# A", "D F# A, B D F#, D A E, D F# A"],
    },
    # A pedal that shakes the floor, and more and more pipes over it.
    "toccata": {
        "beats": 16,
        "drums": [("boom", 1, "9465", -21), ("tick", 2, "13", -37)],
        "parts": [
            (0.0, "organ", 38, 1, "0---", -21, 0.5), (0.0, "organ", 57, 2, "c-..c.c-", -24, 0.4),
            (0.15, "organ", 69, 4, "0121", -27, 0.65), (0.3, "organ", 45, 2, "01210121", -25, 0.5), (0.45, "choir", 57, 1, "c---", -25, 0.5),
            (0.6, "organ", 81, 4, "32102123", -30, 0.3), (0.8, "tom", 4, 4, "............5678", -26, 0.5), (1.0, "brass", 50, 1, "c-d-", -24, 0.6),
        ],
        "harmony": ["D F A, D F A, A C# E, D F A", "A, A G, A, A G", "D F A, C E G, F A C, A C# E", "A G, G A#, A G, A", "D F A, F A C, G B D, A C# E", "A G, G B, A, A G", "D F A, D F A, F A C, D F A"],
    },
    # The triplets never stop. The bass goes down one step, as it does in the piece.
    "moonlight": {
        "beats": 16,
        "drums": [("boom", 1, "6354", -22), ("tick", 3, "312211", -37)],
        "parts": [
            (0.0, "piano", 56, 3, "012", -21, 0.55), (0.0, "piano", 32, 1, "0---", -21, 0.4),
            (0.25, "strings", 49, 1, "c---", -23, 0.4), (0.5, "piano", 68, 3, "2-22--......", -24, 0.65), (0.5, "bass", 32, 1, "0-", -22, 0.5),
            (0.75, "choir", 56, 1, "c---", -23, 0.5), (0.75, "bell", 80, 3, "210", -30, 0.3), (1.0, "strings", 68, 1, "2---", -24, 0.6), (1.0, "tom", 3, 3, "7.....7.5678", -28, 0.5),
        ],
        "harmony": ["C# E G#, B E G#, C# E G#, C# G#", "A E, F# A, B E, A E", "C# E G#, B E G#, C# E G#, C# G#", "G# C D#, G# D# F#, G# C D#, G# D# F#", "C# E G#, B E G#, F# C# E, C# E G#"],
        "first_end": "C# E G#, C# G#, F# C# E, C# E G#",
        # The third movement: it runs up the keys, and slams two chords at the top.
        "second": {
            "drums": [("boom", 1, "9486", -21), ("tick", 4, "3121", -34)],
            "parts": [
                (0.0, "piano", 44, 4, "0123123423453456", -20, 0.45), (0.0, "bass", 32, 2, "0.0.0.0.", -21, 0.5), (0.0, "strings", 56, 1, "c---", -24, 0.4),
                (0.0, "piano", 68, 4, "..............cc", -22, 0.65), (0.75, "bow", 68, 4, "2101", -26, 0.3),
                (0.75, "snare", 4, 4, "9.33", -31, 0.5), (1.0, "choir", 56, 1, "d---", -23, 0.5),
            ],
        },
    },
    # One low note and one soft chord, very slowly. The boss plays its tune twice as fast.
    "gymnopedie": {
        "beats": 12,
        "drums": [("boom", 1, "733", -23), ("brush", 1, ".45", -31), ("tick", 2, "1.1213", -39)],
        "parts": [
            (0.0, "piano", 31, 1, "0--", -20, 0.45), (0.0, "piano", 54, 1, ".c-", -21, 0.55),
            (0.25, "strings", 54, 1, "c--", -24, 0.4), (0.5, "reed", 69, 1, "2-10--", -25, 0.6), (0.5, "bass", 31, 1, "0--", -23, 0.5),
            (0.75, "bell", 74, 2, "..0.1.", -28, 0.3), (1.0, "choir", 57, 1, "c--", -23, 0.5),
        ],
        "harmony": ["D A C#, B D, D A C#, B D A", "G B F#, F# A E, G B F#, E G B", "D A C#, B D A, D A C#, D A E", "G B F#, E G B, G B F#, F# A E", "D F# A, B D F#, D F# A, D F# A E"],
    },
    # Everything around it hurries as well.
    "bumblebee": {
        "beats": 16,
        "drums": [("boom", 1, "8475", -21), ("tick", 4, "3142", -33)],
        "parts": [
            (0.0, "pizz", 40, 2, "0.1.", -19, 0.45), (0.0, "bow", 55, 2, ".c", -23, 0.55),
            (0.15, "bow", 67, 4, "0101", -27, 0.3), (0.3, "reed", 57, 1, "c---", -25, 0.6), (0.45, "bass", 33, 2, "0.0.", -21, 0.5),
            (0.6, "pizz", 72, 4, "01232101", -24, 0.7), (0.8, "brass", 50, 2, "c..c..c.", -24, 0.4), (0.8, "snare", 4, 4, "3393", -31, 0.5), (1.0, "choir", 60, 1, "d---", -23, 0.5),
        ],
        "harmony": ["C E, C E, C E, E B", "D C, D, D C, D", "C E, E B, C E, C E", "B D, B D, C D, B D", "D C, D, C, D C", "B D, C, B D, B D", "A C E, D A, C E G, A C E"],
    },
    # A heartbeat and one bell. Then the lost song finds its way back into it.
    "silence": {
        "beats": 16,
        "drums": [("boom", 4, "94..73..", -21), ("tick", 2, "12", -39)],
        "parts": [
            (0.0, "strings", 45, 1, "c---", -21, 0.5), (0.0, "bell", 69, 1, "2-0-1-..", -26, 0.6),
            (0.25, "bass", 33, 2, "0.0.0.01", -21, 0.5), (0.25, "pizz", 60, 4, "0213214332132120", -24, 0.35),
            (0.5, "choir", 57, 1, "d---", -22, 0.5), (0.5, "tom", 4, 4, "............5.79", -28, 0.5),
            (0.75, "reed", 69, 1, "0-1-2-1-", -24, 0.6), (0.75, "snare", 4, 4, "....9...", -29, 0.5), (1.0, "brass", 48, 2, "c---c.c-", -22, 0.4),
        ],
        "harmony": ["A C E, A C E, G D, C E G", "C E G, A C E, G B D, C E G", "D A, G D, D A, G D", "E D, F D, E D, E", "A C E, C E G, D A, A C E"],
    },
}


def read_bosses():
    """The pieces as the game has them, by the name of their music: phrases, chord, seconds per beat."""
    story = AUDIO.parent.parent / "scenes" / "story"

    def read(file, name, names):
        # What is written there is almost Python: only the colors, the types and the names of the notes are not.
        source = re.search(rf"^const {name}\b[^=\n]*= (.*?^[\]}}])", (story / file).read_text(), re.M | re.S)[1]
        source = re.sub(r"T\.(\w+)", lambda m: str(NAMES.index(m[1].replace("S", "#"))), re.sub(r"Color\([^)]*\)", "0", source))
        return eval(source, {"true": True, "false": False, **names})

    phrases = read("story.gd", "SONG", {})
    return {piece["music"]: piece for piece in [*read("bosses.gd", "LIST", {}), read("story.gd", "SILENCE", {"SONG": phrases})]}


def get_harmony(piece, arrangement):
    """The harmonies under every phrase, under the chord, and under the one before the turn, as numbers from 0 to 11."""
    sections = [[[NAMES.index(name) for name in chord.split()] for chord in line.split(",")] for line in [*arrangement["harmony"], arrangement.get("first_end", arrangement["harmony"][-1])]]
    phrases = [*piece["song"], {**piece, **piece.get("second", {})}["chord"], piece["chord"]]
    assert len(sections) == len(phrases), f"{piece['title']} needs a harmony for every phrase"
    for phrase, chords in zip(phrases, sections):
        for tone in sum(chords, []):
            assert all((tone - other) % 12 not in (1, 11) for other in phrase), f"{piece['title']}: {NAMES[tone]} clashes with {phrase}"
    return sections


def get_sets(piece, arrangement):
    """What is played at one tempo each: its first phrase, seconds per beat, arrangement, and its loops. Those are a name,
    the phrase, the harmonies, and how far the fight is, from 0 to 1. A guest in the endless mode never gets to the turn:
    it plays its first three phrases and the chord."""
    *harmony, last, first_end = get_harmony(piece, arrangement)
    count = len(harmony)
    loops = [(str(i), piece["song"][i], chords, i / count) for i, chords in enumerate(harmony)]
    second = piece.get("second")
    turn = count // 2 if second else count
    sets = [(0, piece["beat"], arrangement, [*loops[: max(turn, 3)], ("end", piece["chord"], first_end, 1.0)])]
    if second:
        ending = ("end", second.get("chord", piece["chord"]), last, 1.0)
        beat, hurry = second.get("beat", piece["beat"]), second.get("hurry")
        starts = range(turn, count) if hurry else [turn]
        for start in starts:
            stop = start + 1 if hurry else count
            sets.append((start, beat * (hurry or 1) ** (start - turn), {**arrangement, **arrangement.get("second", {})}, loops[start:stop] + ([ending] if stop == count else [])))
    return sets


def make_drums():
    t = secs(0.7)
    boom = sweep(t, 120, 38, 0.05) * decay(t, 0.24) + 0.15 * noise(t, 800, 4000) * decay(t, 0.006)
    t = secs(0.4)
    tom = sweep(t, 190, 85, 0.05) * decay(t, 0.13) + 0.12 * noise(t, 900, 5000) * decay(t, 0.01)
    t = secs(0.09)
    tick = noise(t, 5000, 14000) * decay(t, 0.014)
    t = secs(0.25)
    snare = noise(t, 1200, 9000) * decay(t, 0.05) + 0.6 * sweep(t, 260, 180, 0.02) * decay(t, 0.05)
    t = secs(0.5)
    brush = noise(t, 2500, 9000) * decay(t, 0.11, 0.012)
    return {"boom": boom, "tom": tom, "tick": tick, "snare": snare, "brush": brush}


def make_tone(instrument, midi, seconds):
    """One note, mono. The held ones get a tail that overlaps the next."""
    f = hz(midi)
    if instrument in ("bass", "pizz", "piano", "harpsichord"):
        tau, brightness, harmonics, long = {"bass": (0.25, 5, 14, 1.0), "pizz": (0.13, 3, 12, 0.6), "piano": (0.75, 2.5, 14, 2.4), "harpsichord": (0.3, 12, 24, 1.0)}[instrument]
        t = secs(max(seconds, long))
        tone = pluck(midi, t, tau, brightness, harmonics)
        if instrument == "bass":
            tone += 0.8 * np.sin(2 * np.pi * f * t) * decay(t, 0.3)
        return tone * np.clip((t[-1] - t) / 0.08, 0, 1)
    if instrument == "bell":
        # A usual one also has a major third in it, which half of the pieces don't.
        return bell(midi, secs(2.5), 0.6, 3) * np.clip((2.5 - secs(2.5)) / 0.2, 0, 1)
    attack, release = {"strings": (0.12, 0.6), "choir": (0.16, 0.6), "organ": (0.012, 0.12), "brass": (0.03, 0.15), "reed": (0.02, 0.12), "bow": (0.012, 0.08)}[instrument]
    t = secs(seconds + release)
    if instrument == "organ":
        waves = [(k, 0, weight) for k, weight in ((0.5, 0.35), (1, 1.0), (2, 0.7), (3, 0.3), (4, 0.4), (6, 0.12), (8, 0.15))]
    elif instrument == "reed":
        waves = [(k, 0, (1.0 if k % 2 else 0.35) / k * np.exp(-k * f / 2600)) for k in range(1, 12)]
    elif instrument == "choir":
        # Louder where a mouth that says "ah" is.
        waves = [(k, cents, (0.5 + np.exp(-(((k * f - 650) / 220) ** 2)) + 0.6 * np.exp(-(((k * f - 1080) / 200) ** 2))) / k) for k in range(1, 12) for cents in (-8, 0, 7)]
    else:
        soft = {"strings": 1500, "brass": 2200, "bow": 2400}[instrument]
        waves = [(k, cents, np.exp(-((k * f / soft) ** 2)) / k) for k in range(1, 14) for cents in ((0, 4) if instrument == "brass" else (-7, 0, 6))]
    vibrato = 0.004 / 5.2 * np.sin(2 * np.pi * 5.2 * t) * np.clip(t - 0.3, 0, 0.5) if instrument in ("choir", "reed") else 0.0
    tone = sum(weight * np.sin(2 * np.pi * k * f * 2 ** (cents / 1200) * (t + vibrato) + rng.random() * 6.28) for k, cents, weight in waves)
    return tone * np.clip(t / attack, 0, 1) * np.clip((t[-1] - t) / release, 0, 1)


def play_part(total, beat, steps, pattern, get_tones):
    """A pattern, repeated until the loop is full. get_tones(sign, beat, seconds) gives the sounds of one step."""
    track = np.zeros(total)
    pattern = pattern.replace(" ", "")
    count = round(total / beat * steps)
    assert count % len(pattern) == 0, f"{pattern} doesn't fit into the loop"
    for i in range(count):
        sign = pattern[i % len(pattern)]
        if sign in ".-":
            continue
        rest = pattern[i % len(pattern) + 1 :]
        held = 1 + len(rest) - len(rest.lstrip("-"))
        for tone in get_tones(sign, i / steps, held * beat / steps / SR):
            put(track, tone * (1.0 if i % steps == 0 else 0.8), round(i * beat / steps))
    return track


def get_loudness(track):
    """In LUFS, the way ears weigh it. Played twice, because a loop can be short."""
    pcm = np.tile(track, 2).T.astype("<f4").tobytes()
    report = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-", "-af", "ebur128", "-f", "null", "-"], input=pcm, capture_output=True, check=True).stderr.decode()
    return float(re.findall(r"I:\s+(-?[\d.]+) LUFS", report)[-1])


def limit(track, under, ceiling=0.75):
    """Turns the track down for a moment wherever it would get too loud together with what plays under it."""
    gain = np.clip((ceiling - np.abs(under)) / (np.abs(track) + 1e-9), 0, 1).min(axis=0)
    reach = SR // 200
    gain = np.min([np.roll(gain, shift) for shift in range(-reach, reach + 1, 10)], axis=0)
    window = np.zeros(len(gain))
    window[: reach + 1] = window[-reach:] = 1 / (2 * reach + 1)
    return track * np.fft.irfft(np.fft.rfft(gain) * np.fft.rfft(window), len(gain))


def make_boss_music(file, seconds_per_beat, arrangement, loops):
    global rng
    rng = np.random.default_rng(7)  # each set comes out the same, whatever was made before it
    beat = round(seconds_per_beat * SR)
    total = arrangement["beats"] * beat
    drums = make_drums()
    tones = {}

    def level(track, rms_db, pan=0.5):
        return np.stack([track * np.sqrt(2 - 2 * pan), track * np.sqrt(2 * pan)]) / np.sqrt((track**2).mean()) * 10 ** (rms_db / 20)

    def drum(name):
        return lambda sign, _beat, _seconds: [drums[name] * int(sign) / 9]

    def melodic(instrument, lowest, chords):
        def get_tones(sign, at_beat, seconds):
            chord = chords[int(at_beat * len(chords) / arrangement["beats"])]
            # The bass starts from the root, everything else from the nearest note.
            start = next(m for m in range(lowest, lowest + 12) if m % 12 == chord[0]) if lowest < 50 else lowest
            ladder = [m for m in range(start, start + 128) if m % 12 in chord]
            for step in {"c": (0, 1, 2), "d": (1, 2, 3)}.get(sign) or (int(sign),):
                key = instrument, ladder[step], seconds
                if key not in tones:
                    tones[key] = make_tone(*key)
                yield tones[key]

        return get_tones

    def write(name, track, loudness, under=0.0):
        track = limit(track * 10 ** ((loudness - get_loudness(track)) / 20), under)
        # The ogg doesn't know that its end meets its start. Both are silent for a moment, hidden by the drum on the beat.
        from_edge = np.minimum(np.arange(total) / 88, np.arange(total, 0, -1) / 440)
        track = track * (0.5 - 0.5 * np.cos(np.pi * np.clip(from_edge, 0, 1)))
        write_ogg(f"{file}_{name}", (np.clip(track, -1, 1).T * 32767).astype("<i2").tobytes(), "bosses", 0)
        return track

    beaten = reverb(sum(level(play_part(total, beat, steps, pattern, drum(name)), db) for name, steps, pattern, db in arrangement["drums"]), 0.5, 0.25)
    beaten = write("drums", beaten, DRUMS_LUFS)
    since_beat = (np.arange(total) % beat) / SR
    duck = 1 - 0.4 * np.maximum(np.exp(-since_beat / 0.1), np.clip(1 - (beat / SR - since_beat) / 0.008, 0, 1))
    for name, _phrase, chords, share in loops:
        track = np.zeros((2, total))
        for since, instrument, lowest, steps, pattern, db, pan in arrangement["parts"]:
            if share < since:
                continue
            get_tones = drum(instrument) if instrument in drums else melodic(instrument, lowest, chords)
            part = level(play_part(total, beat, steps, pattern, get_tones), db, pan)
            track += part if instrument in drums else part * duck
        write(name, reverb(track, 0.8, 0.35), FIRST_LUFS + (LAST_LUFS - FIRST_LUFS) * share, beaten)


# The drums alone, and the loops from the first phrase to the last. Together as loud as one layer of the other songs at
# first, and as all three of them in the end.
DRUMS_LUFS = -21.0
FIRST_LUFS = -20.5
LAST_LUFS = -16.5


if __name__ == "__main__":
    make_sfx()
    make_music()
    make_music("lost", LOST_SONG, LOST_LINE, LOST_ARP, (1, 4, 7))
    (AUDIO / "bosses").mkdir(exist_ok=True)
    pieces = read_bosses()
    with ProcessPoolExecutor(4) as pool:
        jobs = [pool.submit(make_boss_music, f"{file}_{first}", *rest) for file, arrangement in ARRANGEMENTS.items() for first, *rest in get_sets(pieces[file], arrangement)]
    for job in jobs:
        job.result()
