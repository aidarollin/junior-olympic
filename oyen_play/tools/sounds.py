"""Makes every sound of the field and the race from sums: no samples, nothing downloaded. Writes ../sounds/*.flac (needs ffmpeg).

    python3 tools/sounds.py
"""
from __future__ import annotations

import math
import random
import struct
import subprocess
import wave
from array import array
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

OUT = Path(__file__).resolve().parents[1] / "sounds"
RATE = 22050
NAMES = ["menu", "race", "click", "whoosh", "boing", "beep", "go", "cheer", "stepL", "stepR", "tired", "huff", "fresh", "bell", "win", "lose", "pop",
         "home", "won", "lost", "hop", "land", "skid", "spin", "dizzy", "giggle", "pat", "shutter"]  # same names as in oyen.luau
# beats a minute, and how many beats before a tune starts again; its length in seconds is repeated in oyen.luau
TEMPO = {"home": 116, "menu": 105, "race": 176, "won": 138, "lost": 92}
BEATS = {"home": 32, "menu": 32, "race": 64, "won": 32, "lost": 32}
NOTE = {n: i for i, n in enumerate(("C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"))}


def hz(name: str) -> float:
    return 440 * 2 ** ((NOTE[name[:-1]] + 12 * (int(name[-1]) + 1) - 69) / 12)


def blank(seconds: float) -> array:
    return array("d", bytes(8 * int(seconds * RATE)))


def add(out: array, at: float, sound: list[float] | array, volume: float = 1) -> None:
    i = int(at * RATE)
    for k, v in enumerate(sound):
        if i + k >= len(out):
            break
        out[i + k] += v * volume


def tone(f: float, seconds: float, parts: tuple[tuple[float, float, float], ...], attack: float = .004, slide: float = 0, wobble: float = 0) -> array:
    """parts: how many times the pitch, how loud, how fast it dies away. slide: octaves up or down over its length."""
    n, out = int(seconds * RATE), blank(seconds)
    end = max(1, int(.012 * RATE))
    for mult, loud, decay in parts:
        phase = 0.0
        for i in range(n):
            t = i / RATE
            phase += math.tau * f * mult * 2 ** (slide * t / seconds + wobble * math.sin(38 * t)) / RATE
            out[i] += loud * math.sin(phase) * math.exp(-decay * t) * min(t / attack, 1) * min((n - i) / end, 1)
    return out


def noise(seconds: float, low: float, high: float, shape, seed: int = 1) -> array:
    """Hiss between two pitches; shape(0 .. 1) is its loudness."""
    rnd, n, out = random.Random(seed), int(seconds * RATE), blank(seconds)
    a, b = 1 - math.exp(-math.tau * high / RATE), 1 - math.exp(-math.tau * low / RATE)
    x = y = z = 0.0
    for i in range(n):
        x += a * (rnd.uniform(-1, 1) - x)
        y += a * (x - y)
        z += b * (y - z)
        out[i] = (y - z) * shape(i / n)
    return out


MARIMBA = ((1, 1, 6), (3.93, .22, 22), (9.2, .06, 45))
PLUCK = ((1, .8, 5), (2, .4, 8), (3, .22, 12), (4, .1, 18))
BASS = ((1, 1, 4), (2, .35, 8))
BELL = ((1, .8, 2.2), (2.76, .35, 4), (5.4, .16, 8))
LEAD = ((1, .55, 2.6), (1.006, .4, 2.6), (2, .34, 3.4), (3, .24, 4.5), (4, .14, 6), (6, .07, 9))  # two voices a hair apart: bright and wide
STAB = ((1, .6, 9), (2, .4, 11), (3, .28, 13), (5, .12, 18))
WHISTLE = ((1, .9, 1.1), (2, .1, 3))
BRASS = ((1, .6, 1.6), (2, .45, 2), (3, .32, 2.6), (4, .18, 3.4), (5, .1, 5))


def drums() -> dict[str, array]:
    snare = noise(.16, 900, 7000, lambda u: math.exp(-6 * u), 3)
    add(snare, 0, tone(190, .1, ((1, .5, 30),)))
    clap = blank(.2)
    for at in (0, .011, .023):
        add(clap, at, noise(.12, 800, 3200, lambda u: math.exp(-7 * u), 5), .8)
    return {"kick": tone(125, .2, ((1, 1.1, 14),), slide=-1.7), "snare": snare, "clap": clap, "hat": noise(.05, 5000, 10500, lambda u: math.exp(-6 * u), 7), "open": noise(.17, 4500, 10500, lambda u: math.exp(-3.4 * u), 9), "crash": noise(1.5, 3000, 10500, lambda u: math.exp(-4.5 * u), 13),
            "tom": tone(170, .22, ((1, 1, 11),), slide=-.8), "shake": noise(.08, 4000, 9500, lambda u: math.sin(math.pi * u) ** 2, 8)}


SONGS = {  # the chord of each bar, then its tune in eighths
    "home": ("C F C G C F G C", ["G5 . E5 G5 A5 . G5 .", "F5 . A5 . C6 . A5 .", "G5 . E5 G5 C6 . G5 .", "D5 . G5 . B5 A5 G5 .",
                                 "G5 . E5 G5 A5 . G5 .", "F5 A5 C6 . D6 . C6 .", "B5 . G5 . A5 . B5 .", "C6 . G5 . C6 . . ."]),
    "menu": ("C Am F G C Am F G", ["E5 . G5 . . G5 A5 .", "G5 . E5 . C5 . . .", "F5 . A5 . . A5 C6 .", "B5 . G5 . D5 . . .",
                                   "E5 . G5 . . C6 B5 .", "A5 . E5 . C5 . E5 .", "F5 A5 . C6 . A5 . F5", "G5 . B5 . D6 . . ."]),
    "race": ("C G Am F C G F G Am F C G F G C G", ["G5 G5 . G5 . E5 G5 C6", "B5 . G5 . D6 . B5 G5", "C6 C6 . C6 . A5 C6 E6", "C6 . A5 . F6 E6 D6 C6",
                                                   "G5 G5 . G5 . E5 G5 C6", "D6 . B5 . G6 . D6 .", "F6 . E6 . D6 C6 A5 C6", "B5 C6 D6 E6 D6 B5 G5 B5",
                                                   "E6 . E6 D6 C6 . A5 .", "F6 . F6 E6 C6 . A5 .", "E6 . E6 D6 C6 . G5 .", "D6 . D6 C6 B5 . G5 .",
                                                   "A5 C6 F6 C6 A5 C6 F6 A6", "B5 D6 G6 D6 B5 D6 G6 B6", "C7 . G6 . E6 . G6 .", "G6 F6 E6 D6 B5 D6 G5 B5"]),
    "won": ("C F G C Am F G C", ["C6 . C6 C6 G5 . E5 .", "A5 . A5 C6 F6 . C6 .", "D6 . D6 B5 G5 . B5 D6", "E6 . C6 . G5 . . .",
                                 "C6 . C6 E6 A5 . C6 .", "F6 . E6 . D6 . C6 .", "B5 . D6 . G6 . D6 .", "C6 E6 G6 . C7 . . ."]),
    "lost": ("C Am F G C Am G C", ["E5 . . D5 C5 . . .", "C5 . . D5 E5 . . .", "F5 . . E5 D5 . A5 .", "G5 . . . D5 . . .",
                                   "E5 . . G5 C6 . . .", "A5 . . G5 E5 . . .", "D5 . G5 . A5 . B5 .", "C6 . . . G5 . . ."]),
}
CHORDS = {"C": ("C", "E", "G"), "F": ("F", "A", "C"), "G": ("G", "B", "D"), "Am": ("A", "C", "E")}


def tune(name: str) -> array:
    beat, kit = 60 / TEMPO[name], drums()
    out = blank(BEATS[name] * beat + 1.6)  # the last notes ring on over the start of the next round
    memo: dict[tuple, array] = {}

    def note(at: float, pitch: str, length: float, voice, volume: float) -> None:
        k = (pitch, length, voice)
        if k not in memo:
            memo[k] = tone(hz(pitch), length, voice)
        add(out, at * beat, memo[k], volume)

    def hit(at: float, what: str, volume: float) -> None:
        add(out, at * beat, kit[what], volume)

    bars, tunes = SONGS[name]
    for b, (chord, line) in enumerate(zip((CHORDS[c] for c in bars.split()), tunes, strict=True)):
        at = 4 * b
        notes = [(at + i / 2, n, line.split()[i + 1:i + 2] == ["."]) for i, n in enumerate(line.split()) if n != "."]
        if name == "race":  # drums on every beat, a bass that never rests, a bright lead, and a climb in the last bars
            for t, n, long in notes:
                note(t, n, .46 if long else .24, LEAD, .34)
                note(t, n[:-1] + str(int(n[-1]) - 1), .2, STAB, .14)
            for i in range(8):
                note(at + i / 2, chord[0] + ("2" if i % 2 == 0 else "3"), .15, BASS, .62 if i % 2 == 0 else .46)
                hit(at + i / 2, "hat" if i % 2 == 0 else "open", .13 if i % 2 == 0 else .17)
                hit(at + i / 2 + .25, "hat", .07)
            for t in (0, .75, 1.5, 2.5, 3.25):  # chords that push against the beat
                for c in chord:
                    note(at + t, c + "4", .16, STAB, .13)
            for q in range(4):
                hit(at + q, "kick", .74)
            for q in (1, 3):
                hit(at + q, "snare", .42)
                hit(at + q, "clap", .32)
            if b % 8 == 0:
                hit(at, "crash", .3)
            if b % 4 == 3:  # a fill into the next line
                for i in range(4):
                    hit(at + 3 + i / 4, "tom" if i % 2 else "snare", .3 + .07 * i)
        elif name == "won":  # a little parade
            for t, n, long in notes:
                note(t, n, .5 if long else .28, BRASS, .3)
                note(t, n, .4, MARIMBA, .2)
            for q in range(4):
                note(at + q, chord[0 if q % 2 == 0 else 2] + "2", .3, BASS, .6)
                for c in chord:
                    note(at + q + .5, c + "4", .2, STAB, .14)
                hit(at + q, "kick", .55)
                hit(at + q + .5, "open", .14)
            for t in (1, 3, 3.5, 3.75) if b % 2 else (1, 3):
                hit(at + t, "snare", .32)
                hit(at + t, "clap", .22)
            if b % 4 == 0:
                hit(at, "crash", .22)
        elif name == "lost":  # soft and slow, with a smile
            for t, n, _ in notes:
                note(t, n, 1.3, MARIMBA, .5)
                note(t, n, 1.2, BELL, .06)
            for i, k in enumerate((0, 1, 2, 1)):
                note(at + i, chord[k] + "4", .9, PLUCK, .2)
            note(at, chord[0] + "2", 1.1, BASS, .5)
            note(at + 2, chord[2] + "2", .9, BASS, .36)
            for q in (1, 3):
                hit(at + q, "shake", .1)
        elif name == "home":  # a walk in the sun: whistled, over a strummed ukulele
            for t, n, long in notes:
                note(t, n, .62 if long else .3, WHISTLE, .34)
                note(t, n, .3, MARIMBA, .16)
            for t, loud in ((0, .2), (1, .24), (1.5, .16), (2.5, .16), (3, .24), (3.5, .16)):
                for k, c in enumerate(chord):
                    note(at + t + .03 * k, c + "4", .32, PLUCK, loud)
            for q in (0, 2):
                note(at + q, chord[0 if q == 0 else 2] + "2", .42, BASS, .55)
                hit(at + q, "kick", .36)
                hit(at + q + 1, "clap", .18)
            for i in range(8):
                hit(at + i / 2, "shake", .11 if i % 2 else .06)
        else:  # easy-going: plucked chords, a bell tune with room to breathe
            for t, n, _ in notes:
                note(t, n, .8, MARIMBA, .48)
            for i, k in enumerate((0, 1, 2, 1, 0, 1, 2, 1)):
                note(at + i / 2, chord[k] + "4", .4, PLUCK, .17)
                hit(at + i / 2, "shake", .1 if i % 2 else .05)
            for q in (0, 2):
                note(at + q, chord[0 if q == 0 else 2] + "2", .6, BASS, .5)
                hit(at + q, "kick", .32)
                hit(at + q + 1, "clap", .16)
    return out


def giggle() -> array:
    out = blank(.95)
    for i, f in enumerate((620, 740, 660, 800, 700)):
        add(out, .15 * i, tone(f, .13, ((1, .7, 9), (2, .4, 11), (3, .16, 15)), .012, .28), .8)
    return out


def shutter() -> array:
    out = blank(.3)
    for at, seed in ((0, 31), (.1, 32)):
        add(out, at, noise(.06, 1200, 9000, lambda u: math.exp(-7 * u), seed))
        add(out, at, tone(1500 - 5000 * at, .04, ((1, .5, 60),), .001), .6)
    return out


def cheer() -> array:
    """A crowd of small voices: each one slides up on a "yay", over some hiss, with a few whistles."""
    rnd, out = random.Random(11), blank(2.6)
    for _ in range(34):
        f, long = rnd.uniform(330, 760), rnd.uniform(.5, 1.2)
        voice = tone(f, long, ((1, .5, 1.2), (2, .5, 1.4), (3, .3, 1.8), (4, .14, 2.4)), .09, rnd.uniform(.12, .4), .012)
        add(out, rnd.uniform(0, 1.1), voice, rnd.uniform(.05, .13))
    for at, f in ((.35, 1900), (.95, 2200)):
        add(out, at, tone(f, .4, ((1, .5, 1),), .05, .35), .11)
    rnd2 = random.Random(5)
    add(out, 0, noise(2.6, 500, 2600, lambda u: min(u / .08, 1) * (1 - u) ** 1.3, 12), .9)
    for _ in range(70):
        add(out, rnd2.uniform(.1, 2.2), noise(.03, 900, 3500, lambda u: math.exp(-6 * u), rnd2.randrange(999)), .22 * rnd2.random())
    return out


def phrase(notes: list[tuple[float, str, float]], voice, length: float, volume: float = .5) -> array:
    out = blank(length)
    for at, n, long in notes:
        add(out, at, tone(hz(n), long, voice, .008), volume)
    return out


def make(name: str) -> str:
    if name in TEMPO:
        out = tune(name)
    elif name == "cheer":
        out = cheer()
    elif name == "win":
        out = phrase([(0, "G4", .16), (.15, "C5", .16), (.3, "E5", .16), (.45, "G5", .34), (.8, "E5", .16), (.95, "G5", 1.2), (.95, "C6", 1.3), (.95, "E5", 1.2)], BRASS, 3.2, .3)
        for i, n in enumerate(("C6", "E6", "G6", "C7", "E7", "G7")):
            add(out, 1.0 + .07 * i, tone(hz(n), 1.1, BELL), .16)
    elif name == "lose":  # a shrug, then a hopeful little turn upwards: next time!
        out = phrase([(0, "G4", .3), (.28, "F#4", .3), (.56, "F4", .5), (1.25, "G4", .2), (1.45, "C5", .2), (1.65, "E5", .7)], MARIMBA, 2.6, .7)
        add(out, 1.65, tone(hz("C6"), .8, BELL), .16)
    else:
        out = {
            "click": lambda: tone(720, .07, ((1, .8, 45), (2, .3, 60)), .002, .3),
            "whoosh": lambda: noise(.95, 500, 3000, lambda u: math.sin(math.pi * u) ** 2.2, 21),
            "boing": lambda: tone(250, .42, ((1, .8, 5), (2, .3, 8)), .005, 1.1, .05),
            "beep": lambda: tone(hz("G4"), .3, ((1, .8, 7), (2, .3, 10), (3, .12, 14)), .004),
            "go": lambda: phrase([(0, "C5", .75), (0, "E5", .75), (0, "G5", .75), (0, "C6", .8)], BRASS, .9, .26),
            "stepL": lambda: tone(hz("C5"), .09, ((1, .8, 40), (2.7, .3, 70)), .002),
            "stepR": lambda: tone(hz("E5"), .09, ((1, .8, 40), (2.7, .3, 70)), .002),
            "tired": lambda: tone(520, .85, ((1, .7, 1.6), (2, .25, 2.4)), .02, -1.5, .05),
            "huff": lambda: noise(.34, 350, 1500, lambda u: math.sin(math.pi * u ** .6) ** 2, 23),
            "fresh": lambda: phrase([(0, "C5", .3), (.09, "E5", .3), (.18, "G5", .3), (.27, "C6", .6)], BELL, .95, .4),
            "bell": lambda: phrase([(0, "E6", .9), (.14, "E6", .9), (.28, "E6", 1.1)], BELL, 1.5, .4),
            "hop": lambda: tone(300, .3, ((1, .8, 6), (2, .25, 9)), .005, 1.2),
            "land": lambda: tone(170, .16, ((1, 1, 20), (2, .3, 30)), .003, -.9),
            "skid": lambda: noise(.55, 900, 5200, lambda u: min(u / .06, 1) * (1 - u) ** 1.6, 27),
            "spin": lambda: tone(420, .7, ((1, .6, 2), (2, .25, 3)), .03, 1.1, .035),
            "dizzy": lambda: phrase([(0, "E6", .3), (.16, "C6", .3), (.32, "D6", .3), (.48, "A5", .3), (.64, "B5", .3), (.8, "G5", .5)], BELL, 1.4, .4),
            "giggle": giggle,
            "pat": lambda: tone(210, .07, ((1, 1, 45), (2.4, .25, 70)), .002, -.6),
            "shutter": shutter,
            "pop": lambda: tone(330, .11, ((1, .9, 26),), .002, 1.3),
        }[name]()
    peak = max(abs(v) for v in out)
    goal = .8 if name in TEMPO or name in ("cheer", "win", "go") else .7
    raw = b"".join(struct.pack("<h", int(32767 * goal * v / peak)) for v in out)
    wav = OUT / f"{name}.wav"
    with wave.open(str(wav), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(raw)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(wav), str(OUT / f"{name}.flac")], check=True)
    wav.unlink()
    return f"{name} {len(out) / RATE:.2f} s"


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    with ProcessPoolExecutor(6) as pool:
        print(*pool.map(make, NAMES), sep="\n")
