#!/usr/bin/env python3
"""Synthesises every file in assets/audio/sfx and assets/audio/music.

    python3 tools/make_audio.py          # needs numpy and ffmpeg

The music is in A minor, so the seven natural notes the player shoots are always in key.
It loops seamlessly because every effect is applied circularly.
"""
import pathlib
import subprocess
import wave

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


def bell(midi, t, tau):
    f = hz(midi)
    wobble = np.sin(2 * np.pi * f * 3.5 * t) * np.exp(-t / (tau * 0.3))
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
    index = (start + np.arange(x.shape[-1])) % TOTAL
    track[..., index] += x


def reverb(track, tau, wet):
    tail = secs(tau * 5)
    ir = band(rng.normal(size=(2, len(tail))), 220, 6500) * np.exp(-tail / tau)
    ir /= np.sqrt((ir**2).sum(axis=1, keepdims=True))
    return track + wet * np.fft.irfft(np.fft.rfft(track) * np.fft.rfft(ir, TOTAL), TOTAL)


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


def write_ogg(name, pcm):
    subprocess.run(
        ["ffmpeg", "-v", "error", "-y", "-f", "s16le", "-ar", str(SR), "-ac", "2", "-i", "-", "-c:a", "libvorbis", "-q:a", "4", str(AUDIO / "music" / f"{name}.ogg")],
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


def make_boss_music():
    """Drums without a pitch, so that they fit every piece, and the game can play them faster or slower."""
    drums = np.zeros((2, TOTAL))
    t = secs(0.7)
    boom = sweep(t, 120, 38, 0.05) * decay(t, 0.24) + 0.15 * noise(t, 800, 4000) * decay(t, 0.006)
    t = secs(0.4)
    toms = [sweep(t, 210 * k, 95 * k, 0.05) * decay(t, 0.13) + 0.12 * noise(t, 900, 5000) * decay(t, 0.01) for k in (0.8, 1.0, 1.25)]
    t = secs(0.09)
    tick = noise(t, 5000, 14000) * decay(t, 0.014)
    for bar in range(TOTAL // BAR):
        start = bar * BAR
        for beat in range(4):
            put(drums, np.stack([boom, boom]) * (1.0 if beat % 2 == 0 else 0.6), start + beat * BEAT)
        for i in range(8):
            put(drums, np.stack([tick, tick * 0.7]) * (0.22 if i % 2 else 0.12), start + i * BEAT // 2)
        if bar % 4 == 1:
            for i, tom in ((14, 1), (15, 0)):
                put(drums, np.stack([toms[tom] * 0.6, toms[tom] * 0.4]), start + i * BEAT // 4)
        elif bar % 4 == 3:
            for i, tom in ((8, 2), (10, 2), (12, 1), (13, 1), (14, 0), (15, 0)):
                put(drums, np.stack([toms[tom] * 0.45, toms[tom] * 0.7]), start + i * BEAT // 4)
    drums = reverb(drums, 0.6, 0.35)
    pcm = (np.clip(drums * 0.6 / np.abs(drums).max(), -1, 1).T * 32767).astype("<i2").tobytes()
    write_ogg("music_boss", pcm)


if __name__ == "__main__":
    make_sfx()
    make_music()
    make_boss_music()
    make_music("lost", LOST_SONG, LOST_LINE, LOST_ARP, (1, 4, 7))
