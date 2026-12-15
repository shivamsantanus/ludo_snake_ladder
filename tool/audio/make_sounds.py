"""Synthesises the F3 sound effects and the background music loop.

Run from the repo root:

    python tool/audio/make_sounds.py

Writes `assets/audio/{roll,step,token_out,token_home,bonus,placed}.wav` and
`assets/audio/music.mp3` (via ffmpeg, which must be on PATH). Standard library
only (no numpy), so it runs on any Python 3. Everything is generated from
plain tones and noise, so the clips are original and free to ship.

The older clips (capture, snake, ladder, win) are not touched. To replace any
clip with a recorded one, drop a file of the same name into `assets/audio/`.
"""

import math
import os
import random
import struct
import subprocess
import sys
import tempfile
import wave

RATE = 22050
OUT = os.path.join("assets", "audio")


def silence(seconds):
    return [0.0] * int(RATE * seconds)


def mix(dst, src, at=0.0, gain=1.0):
    """Adds [src] into [dst] starting [at] seconds in, growing [dst] if needed."""
    start = int(at * RATE)
    end = start + len(src)
    if end > len(dst):
        dst.extend([0.0] * (end - len(dst)))
    for i, v in enumerate(src):
        dst[start + i] += v * gain
    return dst


def tone(freq, seconds, decay=8.0, attack=0.004, harmonics=((1, 1.0),),
         sweep_to=None):
    """A plucked tone: quick attack, exponential decay, optional pitch sweep."""
    n = int(RATE * seconds)
    out = []
    phase = [0.0] * len(harmonics)
    for i in range(n):
        t = i / RATE
        f = freq if sweep_to is None else freq + (sweep_to - freq) * (i / n)
        env = min(1.0, t / attack) * math.exp(-decay * t)
        v = 0.0
        for k, (mult, amp) in enumerate(harmonics):
            phase[k] += 2 * math.pi * f * mult / RATE
            v += amp * math.sin(phase[k])
        out.append(v * env)
    # A short fade at the very end so nothing clicks.
    fade = min(n, int(0.006 * RATE))
    for i in range(fade):
        out[n - 1 - i] *= i / fade
    return out


def noise_click(seconds, decay, tone_hz, rnd, brightness=0.6):
    """A short noisy knock (a die hitting the table), band-limited by a
    one-pole low-pass and coloured with a little resonant tone."""
    n = int(RATE * seconds)
    out = []
    lp = 0.0
    ph = 0.0
    for i in range(n):
        t = i / RATE
        lp += brightness * (rnd.uniform(-1, 1) - lp)
        ph += 2 * math.pi * tone_hz / RATE
        env = math.exp(-decay * t)
        out.append((0.7 * lp + 0.5 * math.sin(ph)) * env)
    return out


def normalise(samples, peak):
    top = max(1e-9, max(abs(s) for s in samples))
    return [s * peak / top for s in samples]


def write_wav(name, samples, peak=0.8, folder=OUT):
    samples = normalise(samples, peak)
    path = os.path.join(folder, name)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(
            struct.pack("<h", int(max(-1.0, min(1.0, s)) * 32767))
            for s in samples))
    print(f"{path}: {len(samples) / RATE:.2f}s")
    return path


BELL = ((1, 1.0), (2, 0.35), (3, 0.12), (4.2, 0.06))
PLUCK = ((1, 1.0), (2, 0.5), (3, 0.25), (4, 0.1))
SOFT = ((1, 1.0), (2, 0.2))


def note(name):
    """'C5' -> Hz (equal temperament, A4 = 440)."""
    steps = {"C": -9, "D": -7, "E": -5, "F": -4, "G": -2, "A": 0, "B": 2}
    letter, rest = name[0], name[1:]
    shift = 0
    if rest.startswith("#"):
        shift, rest = 1, rest[1:]
    elif rest.startswith("b"):
        shift, rest = -1, rest[1:]
    octave = int(rest)
    semis = steps[letter] + shift + (octave - 4) * 12
    return 440.0 * 2 ** (semis / 12)


def make_roll():
    """The die rattling in the hand and tumbling: knocks that slow and soften,
    spread over the ~0.8 s toss."""
    rnd = random.Random(7)
    out = silence(0.75)
    t = 0.0
    gap = 0.045
    level = 1.0
    while t < 0.62:
        mix(out, noise_click(0.05, 70, rnd.uniform(1400, 2300), rnd),
            at=t, gain=level)
        t += gap * rnd.uniform(0.8, 1.25)
        gap *= 1.16
        level *= 0.9
    return out


def make_step():
    """One hop onto a square: a soft wooden "tok"."""
    rnd = random.Random(3)
    out = tone(820, 0.07, decay=55, attack=0.001, harmonics=SOFT,
               sweep_to=560)
    mix(out, noise_click(0.03, 120, 1200, rnd, brightness=0.3), gain=0.35)
    return out


def make_token_out():
    """Leaving the yard / start house: an upward "pop"."""
    out = tone(320, 0.2, decay=14, attack=0.003, harmonics=PLUCK,
               sweep_to=880)
    return out


def make_token_home():
    """A token reaching home: a bright two-note chime."""
    out = silence(0.55)
    mix(out, tone(note("E6"), 0.35, decay=9, harmonics=BELL), at=0.0)
    mix(out, tone(note("B6"), 0.5, decay=7, harmonics=BELL), at=0.09)
    return out


def make_bonus():
    """The gold burst on a 6 (Ludo) or a 1 (S&L): a quick sparkly arpeggio."""
    out = silence(0.5)
    for i, n in enumerate(["G5", "C6", "E6", "G6"]):
        mix(out, tone(note(n), 0.3, decay=12, harmonics=BELL), at=i * 0.05,
            gain=0.7 + 0.1 * i)
    return out


def make_placed():
    """A place taken mid-match (the medal): a short rising fanfare, smaller
    than the win sound."""
    out = silence(1.0)
    seq = [("C5", 0.0, 0.18), ("E5", 0.12, 0.18), ("G5", 0.24, 0.18),
           ("C6", 0.38, 0.6)]
    for n, at, dur in seq:
        mix(out, tone(note(n), dur, decay=5 if dur > 0.3 else 10,
                      harmonics=PLUCK), at=at)
        mix(out, tone(note(n) * 2, dur, decay=8, harmonics=BELL), at=at,
            gain=0.25)
    return out


def make_music():
    """A gentle 16-bar loop at 96 bpm in C: I–vi–IV–V twice, then
    IV–V–iii–vi and IV–V–I–I. Plucked arpeggios over a soft bass. Every note
    ends inside the loop, so it repeats without a seam."""
    bpm = 96
    beat = 60 / bpm
    bar = 4 * beat
    chords = [
        ("C", ["C4", "E4", "G4", "C5"], "C3"),
        ("Am", ["A3", "C4", "E4", "A4"], "A2"),
        ("F", ["F3", "A3", "C4", "F4"], "F2"),
        ("G", ["G3", "B3", "D4", "G4"], "G2"),
    ] * 2 + [
        ("F", ["F3", "A3", "C4", "F4"], "F2"),
        ("G", ["G3", "B3", "D4", "G4"], "G2"),
        ("Em", ["E3", "G3", "B3", "E4"], "E2"),
        ("Am", ["A3", "C4", "E4", "A4"], "A2"),
        ("F", ["F3", "A3", "C4", "F4"], "F2"),
        ("G", ["G3", "B3", "D4", "G4"], "G2"),
        ("C", ["C4", "E4", "G4", "C5"], "C3"),
        ("C", ["C4", "E4", "G4", "C5"], "C3"),
    ]
    # 16 bars of 2.5 s: a 40 s loop.
    length = len(chords) * bar
    out = silence(length)
    pattern = [0, 1, 2, 3, 2, 1, 2, 3]  # eighth notes over the chord
    melody = {  # bar -> [(beat offset, note, beats)] a light top line
        0: [(0, "E5", 1.5), (2, "G5", 2)],
        1: [(0, "C5", 1.5), (2, "E5", 2)],
        2: [(0, "A4", 1.5), (2, "C5", 2)],
        3: [(0, "B4", 1.5), (2, "D5", 2)],
        4: [(0, "G5", 1), (1, "E5", 1), (2, "C5", 2)],
        5: [(0, "E5", 1), (1, "C5", 1), (2, "A4", 2)],
        6: [(0, "C5", 1), (1, "A4", 1), (2, "F4", 2)],
        7: [(0, "D5", 2), (2, "B4", 2)],
        8: [(0, "A4", 1.5), (2, "C5", 2)],
        9: [(0, "B4", 1.5), (2, "D5", 2)],
        10: [(0, "G4", 1.5), (2, "B4", 2)],
        11: [(0, "C5", 1.5), (2, "E5", 2)],
        12: [(0, "C5", 1), (1, "A4", 1), (2, "C5", 2)],
        13: [(0, "D5", 1), (1, "B4", 1), (2, "D5", 2)],
        14: [(0, "E5", 3)],
        15: [(0, "C5", 3)],
    }
    for b, (_, arp, bass) in enumerate(chords):
        t0 = b * bar
        mix(out, tone(note(bass), bar * 0.95, decay=1.6, harmonics=SOFT,
                      attack=0.01), at=t0, gain=0.55)
        mix(out, tone(note(bass), beat * 1.8, decay=2.5, harmonics=SOFT,
                      attack=0.01), at=t0 + 2 * beat, gain=0.3)
        for i, idx in enumerate(pattern):
            mix(out, tone(note(arp[idx]), beat * 0.9, decay=5,
                          harmonics=PLUCK), at=t0 + i * beat / 2, gain=0.22)
        for at, n, beats in melody.get(b, []):
            mix(out, tone(note(n), beat * beats, decay=2.2, attack=0.015,
                          harmonics=BELL), at=t0 + at * beat, gain=0.28)
    # Trim any tail past the loop point (the last notes end before it).
    out = out[:int(length * RATE)]
    return out


def main():
    if not os.path.isdir(OUT):
        sys.exit(f"Run from the repo root ({OUT} not found).")
    write_wav("roll.wav", make_roll(), peak=0.7)
    write_wav("step.wav", make_step(), peak=0.55)
    write_wav("token_out.wav", make_token_out(), peak=0.7)
    write_wav("token_home.wav", make_token_home(), peak=0.75)
    write_wav("bonus.wav", make_bonus(), peak=0.75)
    write_wav("placed.wav", make_placed(), peak=0.8)

    with tempfile.TemporaryDirectory() as tmp:
        src = write_wav("music.wav", make_music(), peak=0.6, folder=tmp)
        dst = os.path.join(OUT, "music.mp3")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", src,
                        "-codec:a", "libmp3lame", "-b:a", "64k", dst],
                       check=True)
        print(f"{dst}: {os.path.getsize(dst) // 1024} KB")


if __name__ == "__main__":
    main()
