#!/usr/bin/env python3
"""Measures the music of the bosses, for those who can't listen to it. Exits with 1 if anything is off.

    python3 tools/check_audio.py          # needs numpy and ffmpeg
"""
import subprocess
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np

from make_audio import ARRANGEMENTS, AUDIO, DRUMS_LUFS, FIRST_LUFS, LAST_LUFS, NAMES, SR, get_loudness, get_sets, read_bosses

def decode(name):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-nostdin", "-i", str(AUDIO / "bosses" / f"{name}.ogg"), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, "<f4").reshape(-1, 2).T.astype(float)


def get_seam(track):
    """How sharp the corner between the last sample and the first is. It may be as sharp as the attack of a drum inside of
    the loop, or as it is in the other songs, which is 0.046 at most."""
    corners = np.abs(np.diff(np.concatenate([track[:, -2:], track, track[:, :1]], axis=1), 2)).max(axis=0)
    return max(corners[0], corners[1], corners[-1]) / max(np.percentile(corners, 99.9), 0.046)


def get_onsets(track, beat):
    """Milliseconds from every beat to the steepest rise of the volume around it, without the rumble, whose second wave can be the higher one."""
    volume = np.sqrt(np.convolve(np.tile((np.diff(track, append=track[:, :1]) ** 2).mean(axis=0), 2), np.ones(220) / 220)[: 2 * track.shape[1]])
    rise = volume[220:] - volume[:-220]
    return [(np.argmax(rise[i * beat - 2205 : i * beat + 2205]) - 2205) / SR * 1000 for i in range(1, track.shape[1] // beat + 1)]


def get_tones(track):
    """How strong each of the twelve tones is in it, and how strong without the fifths and thirds among the overtones of louder notes."""
    power = (np.abs(np.fft.rfft(track)) ** 2).sum(axis=0)
    midi = 69 + 12 * np.log2(np.fft.rfftfreq(track.shape[1], 1 / SR) / 440 + 1e-9)
    near = np.abs(midi - np.round(midi)) < 0.35
    keys = np.bincount(np.round(np.maximum(midi[near], 0)).astype(int), power[near], 140)
    # A short note further down is too blurred to tell it from the one next to it. Its octave is not.
    heard = np.arange(55, 90)
    alone = [keys[key] * (keys[key] > 0.5 * max(keys[key - step] for step in (19, 28))) for key in heard]
    return np.bincount(heard % 12, keys[heard], 12), np.bincount(heard % 12, alone, 12)


def measure(job):
    """Everything that is wrong with one set of loops, and a line with its numbers."""
    file, seconds, arrangement, loops = job
    failures = []

    def check(condition, what):
        if not condition:
            failures.append(f"  failed: {file}{what}")

    beat = round(seconds * SR)
    drums = decode(f"{file}_drums")
    late = np.abs(get_onsets(drums, beat)).max()
    seams, peaks, loudness, wrong, missing = [get_seam(drums)], [], [], [], []
    check(drums.shape[1] == arrangement["beats"] * beat, f"_drums is not {arrangement['beats']} beats long")
    check(late < 12, f"_drums: a beat is {late:.0f} ms off")
    check(abs(get_loudness(drums) - DRUMS_LUFS) < 1, "_drums: its loudness")
    for i, phrase, chords, share in loops:
        track = decode(f"{file}_{i}")
        check(track.shape == drums.shape, f"_{i} is not as long as the drums")
        planned = sorted({tone for chord in chords for tone in chord})
        # A semitone next to a note of the phrase is what hurts. A planted one comes out at -9 dB or more, the drums, which
        # blur into some tones, at -14 at most.
        clashing = [tone for tone in range(12) if tone not in planned and tone not in phrase and any((tone - other) % 12 in (1, 11) for other in phrase)]
        tones, alone = 10 * np.log10(np.array(get_tones(track)) / max(get_tones(track)[0]) + 1e-6)
        wrong.append((max(alone[tone] for tone in clashing), i, NAMES[max(clashing, key=lambda tone: alone[tone])]))
        missing.append(min(tones[tone] for tone in planned))
        seams.append(get_seam(track))
        peaks.append(np.abs(track + drums).max())
        loudness.append(get_loudness(track + drums))
        check(abs(get_loudness(track) - FIRST_LUFS - (LAST_LUFS - FIRST_LUFS) * share) < 1, f"_{i}: its loudness")
    check(max(seams) < 1, ": a click where a loop starts again")
    check(max(wrong)[0] < -13, f": a tone that clashes with a phrase, {max(wrong)}")
    check(min(missing) > -18, ": a tone of the harmony can't be heard")
    check(max(peaks) < 0.95, f": clipping, {max(peaks):.2f}")
    check(len(loudness) < 2 or np.diff(loudness).min() > 0, ": a loop that is not louder than the one before")
    return failures, f"{file:13} beat {late:3.1f} ms   seam {max(seams):.2f}   clashing {max(wrong)[0]:4.0f} dB   quietest of the harmony {min(missing):4.0f} dB   peak {max(peaks):.2f}   {loudness[0]:.1f} to {loudness[-1]:.1f} LUFS"


if __name__ == "__main__":
    with ProcessPoolExecutor(4) as pool:
        pieces = read_bosses()
        jobs = [(f"{file}_{first}", *rest) for file, arrangement in ARRANGEMENTS.items() for first, *rest in get_sets(pieces[file], arrangement)]
        results = list(pool.map(measure, jobs))
    for failures, line in results:
        print(line, *failures, sep="\n")
    sys.exit(1 if any(failures for failures, _line in results) else 0)
