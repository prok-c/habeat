"""Makes every sound and song in Habeat.

All but the campfire is worked out here from plain waves and noise. The campfire
is a recording that is free for any use: see recordings/README.md.

Needs Python with numpy and scipy, and ffmpeg. From the top folder, run:

    python tool/sounds/make_sounds.py
"""

import subprocess
import tempfile
import wave
from pathlib import Path

import numpy as np
from scipy.signal import butter, sosfilt

ROOT = Path(__file__).resolve().parents[2]
EFFECTS = ROOT / "assets/sounds"
MUSIC = ROOT / "assets/music"
RECORDINGS = Path(__file__).resolve().parent / "recordings"
ALERTS = ROOT / "android/app/src/main/res/raw"
IPHONE_ALERTS = ROOT / "ios/Runner"
RATE = 44100

random = np.random.default_rng(7)


def hz(note):
    """The pitch of a name such as C4 or F#5."""
    names = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
    steps = names[note[0]] + ("#" in note) - ("b" in note)
    return 440 * 2 ** ((steps + 12 * (int(note[-1]) + 1) - 69) / 12)


def seconds(length):
    return np.arange(int(length * RATE)) / RATE


def low(sound, cut):
    return sosfilt(butter(2, cut, "low", fs=RATE, output="sos"), sound)


def band(sound, start, end):
    return sosfilt(butter(2, [start, end], "band", fs=RATE, output="sos"), sound)


def edges(sound, attack=0.004, release=0.02):
    """Fades the ends, so that nothing clicks."""
    out = sound.copy()
    a, r = max(1, int(attack * RATE)), max(1, int(release * RATE))
    out[:a] *= np.linspace(0, 1, a)
    out[-r:] *= np.linspace(1, 0, r)
    return out


def tone(pitch, length, shape):
    """Adds up the overtones in [shape]. [pitch] can change along the way."""
    pitch = np.broadcast_to(pitch, len(seconds(length)))
    turn = 2 * np.pi * np.cumsum(pitch) / RATE
    return sum(
        loud * np.sin(turn * step) * (pitch * step < 9000)
        for step, loud in shape.items()
    )


# Overtones, by how many times the pitch they are.
CHIP = {1: 1, 2: 0.7, 3: 0.33, 5: 0.2, 6: 0.23, 7: 0.14, 9: 0.11}
TRIANGLE = {1: 1, 3: 0.11, 5: 0.04, 7: 0.02}
BELL = {1: 1, 2: 0.35, 3.01: 0.2, 4.2: 0.12, 5.4: 0.07}
SOFT = {1: 1, 2: 0.18, 3: 0.05}


def pluck(note, length=0.5, shape=TRIANGLE, fade=6.0):
    t = seconds(length)
    return edges(tone(hz(note), length, shape) * np.exp(-fade * t))


def noise(length):
    return random.standard_normal(len(seconds(length)))


def line(*parts, length=None):
    """Places (start, loudness, sound) parts on one track."""
    end = length or max(start + len(sound) / RATE for start, _, sound in parts)
    out = np.zeros(len(seconds(end)))
    for start, loud, sound in parts:
        at = int(start * RATE)
        room = max(0, min(len(sound), len(out) - at))
        out[at : at + room] += loud * sound[:room]
    return out


def tune(notes, gap, length=0.5, shape=TRIANGLE, fade=6.0):
    return line(
        *((i * gap, 1, pluck(n, length, shape, fade)) for i, n in enumerate(notes))
    )


def echo(sound, delay=0.12, loud=0.3, times=3):
    return line(*((i * delay, loud**i, sound) for i in range(times + 1)))


def crackle(length, pops):
    parts = []
    for _ in range(pops):
        pop = noise(0.012) * np.exp(-seconds(0.012) * 500)
        at = random.uniform(0, length - 0.02)
        parts.append((at, random.uniform(0.2, 1), pop))
    return band(line(*parts, length=length), 900, 6000)


# --- Effects ---------------------------------------------------------------


def tap():
    t = seconds(0.06)
    return edges(tone(520 + 380 * np.exp(-t * 90), 0.06, SOFT) * np.exp(-t * 70), 0.001)


def tick():
    return line(
        (0, 0.8, pluck("G5", 0.09, CHIP, 9)), (0.075, 1, pluck("C6", 0.32, CHIP, 11))
    )


def untick():
    return line((0, 1, pluck("E5", 0.12, SOFT, 12)), (0.08, 1, pluck("G4", 0.22, SOFT, 14)))


def log():
    t = seconds(0.09)
    pop = edges(tone(300 + 5000 * t, 0.09, SOFT) * np.exp(-t * 25), 0.002)
    return line((0, 0.8, pop), (0.06, 0.8, pluck("E5", 0.35, BELL, 11)))


def save():
    return low(tune(["C5", "E5", "G5"], 0.085, 0.4, CHIP, 9), 3500)


def level_up():
    run = tune(["G4", "C5", "E5", "G5"], 0.09, 0.25, CHIP, 8)
    last = sum(pluck(n, 1.1, CHIP, 3.2) for n in ("C5", "E5", "G5", "C6"))
    shine = tune(["C6", "E6", "G6", "C7"], 0.07, 0.4, BELL, 8)
    return low(line((0, 1, run), (0.38, 0.5, last), (0.45, 0.25, shine)), 6000)


def visitor():
    call = tune(["G4", "C5", "D5", "G5", "E5"], 0.15, 0.8, BELL, 4.5)
    return echo(call, 0.225, 0.3)


def fire():
    t = seconds(1.1)
    swell = np.sin(np.pi * np.minimum(1, t / 1.1) ** 0.5) ** 2
    whoosh = band(noise(1.1), 250, 1400) * swell
    warm = sum(tone(hz(n), 1.1, SOFT) for n in ("C4", "G4", "E5")) * swell
    return edges(line((0, 0.8, whoosh), (0, 0.25, warm), (0.1, 1.2, crackle(1.0, 26))))


def yip(length, start, top, end):
    t = np.linspace(0, 1, len(seconds(length)))
    pitch = np.interp(t, [0, 0.35, 1], [start, top, end])
    body = tone(pitch, length, {1: 1, 2: 0.6, 3: 0.4, 4: 0.2})
    breath = 0.12 * band(noise(length), 1500, 5000)
    return edges((body + breath) * np.sin(np.pi * t) ** 0.6, 0.008, 0.03)


def fox():
    return line((0, 1, yip(0.11, 620, 1150, 760)), (0.17, 0.85, yip(0.13, 700, 1300, 700)))


def hoo(length, pitch):
    t = np.linspace(0, 1, len(seconds(length)))
    body = tone(pitch * (1 + 0.06 * np.sin(np.pi * t)), length, {1: 1, 2: 0.3, 3: 0.12})
    breath = 0.05 * band(noise(length), 300, 900)
    return edges((body + breath) * np.sin(np.pi * t) ** 0.7, 0.03, 0.05)


def owl():
    return echo(line((0, 0.9, hoo(0.22, 390)), (0.34, 1, hoo(0.5, 370))), 0.16, 0.18, 2)


def hoof():
    t = seconds(0.12)
    thud = tone(110 + 260 * np.exp(-t * 60), 0.12, {1: 1, 2: 0.5, 3: 0.25})
    return edges(thud * np.exp(-t * 32) + 0.25 * band(noise(0.12), 400, 2000) * np.exp(-t * 70), 0.002)


def stag():
    steps = [(0, 1), (0.1, 0.8), (0.32, 0.8), (0.42, 0.65), (0.64, 0.5), (0.74, 0.4)]
    return line(*((at, loud, hoof()) for at, loud in steps))


def rabbit():
    """Three soft hops."""
    t = seconds(0.1)
    thump = edges(tone(190 + 200 * np.exp(-t * 50), 0.1, SOFT) * np.exp(-t * 35), 0.002)
    boing = edges(tone(420 + 2600 * t, 0.1, SOFT) * np.exp(-t * 30), 0.004)
    hop = line((0, 0.4, boing), (0.09, 1, thump))
    return line((0, 1, hop), (0.22, 0.8, hop), (0.44, 0.6, hop))


def hedgehog():
    """Two sniffs, then it rolls up."""
    # Its own noise, so that the sounds made after it stay as they are.
    own = np.random.default_rng(14)

    def sniff(length, start, end):
        t = np.linspace(0, 1, len(seconds(length)))
        return edges(band(own.standard_normal(len(t)), start, end) * np.sin(np.pi * t) ** 2)

    t = seconds(0.22)
    roll = edges(tone(620 - 1500 * t, 0.22, SOFT) * np.exp(-t * 9), 0.01, 0.05)
    return line((0, 1, sniff(0.09, 900, 3000)), (0.13, 1, sniff(0.09, 1100, 3400)), (0.28, 0.35, roll))


def cat():
    """A short meow that rises and falls, then a purr."""
    length = 0.42
    t = np.linspace(0, 1, len(seconds(length)))
    pitch = np.interp(t, [0, 0.3, 0.6, 1], [520, 830, 780, 480])
    # Opens its mouth: the overtones come in and go again.
    closed, wide = tone(pitch, length, SOFT), tone(pitch, length, {1: 0.6, 2: 0.9, 3: 0.7, 4: 0.35})
    open_ = np.sin(np.pi * t) ** 1.5
    meow = edges((closed * (1 - open_) + wide * open_) * np.sin(np.pi * t) ** 0.5, 0.03, 0.08)
    p = seconds(1.2)
    purr = tone(92, 1.2, {1: 1, 2: 0.8, 3: 0.6, 4: 0.4, 5: 0.3}) * (0.5 + 0.5 * np.sin(2 * np.pi * 23 * p))
    return line((0, 1, meow), (0.6, 0.22, edges(purr * np.sin(np.pi * p / 1.2), 0.1, 0.2)))


def elephant():
    """A small trumpet call, and water falling."""
    # Its own noise, so that the sounds made after it stay as they are.
    own = np.random.default_rng(500)
    length = 0.6
    t = np.linspace(0, 1, len(seconds(length)))
    pitch = np.interp(t, [0, 0.2, 0.7, 1], [430, 690, 740, 560]) * (1 + 0.02 * np.sin(2 * np.pi * 28 * t * length))
    call = tone(pitch, length, {1: 0.7, 2: 1, 3: 0.8, 4: 0.6, 5: 0.4, 6: 0.25}) * np.sin(np.pi * t) ** 0.4
    s = seconds(1.3)
    spray = band(own.standard_normal(len(s)), 1800, 6500) * np.sin(np.pi * s / 1.3) ** 2
    return line((0, 0.35, edges(call, 0.03, 0.08)), (0.45, 0.4, edges(spray)))


def squirrel():
    """Chatters, and its acorn hits the ground."""
    chatter = [(i * 0.07, 0.5, chirp(0.05, 1900, 1300)) for i in range(4)]
    knock = pluck("A4", 0.12, SOFT, 32)
    return line(*chatter, (0.75, 1, knock), (0.93, 0.5, knock), (1.03, 0.25, knock))


def star():
    notes = ["E7", "C7", "A6", "G6", "E6", "D6", "C6"]
    return echo(tune(notes, 0.045, 0.4, SOFT, 9), 0.13, 0.35, 3)


def chirp(length, start, end):
    t = np.linspace(0, 1, len(seconds(length)))
    pitch = start + (end - start) * t + 180 * np.sin(2 * np.pi * 34 * t * length)
    return edges(tone(pitch, length, {1: 1, 2: 0.1}) * np.sin(np.pi * t), 0.005, 0.01)


def birds():
    calls = [
        (0, 0.8, 0.07, 2600, 3500), (0.11, 1, 0.07, 2700, 3700), (0.22, 0.8, 0.12, 3600, 2500),
        (0.45, 0.5, 0.06, 3200, 3900), (0.53, 0.5, 0.06, 3200, 3900), (0.61, 0.4, 0.06, 3200, 3900),
    ]
    return line(*((at, loud, chirp(*shape)) for at, loud, *shape in calls))


def focus_start():
    t = seconds(1.6)
    bowl = tone(hz("C4"), 1.6, {1: 1, 2.76: 0.45, 5.4: 0.18}) * np.exp(-t * 2.6)
    return edges(line((0, 1, bowl), (0, 0.5, pluck("G4", 1.4, BELL, 3.5))), 0.006, 0.2)


# --- Timer alerts, played by the phone -------------------------------------


def focus_done():
    """Rises: well done, time for a break."""
    call = tune(["G5", "C6", "E6", "G6"], 0.13, 0.9, BELL, 5)
    return echo(line((0, 0.9, call), (0.95, 1, call)), 0.2, 0.22, 2)


def break_over():
    """Two pairs of knocks and a low bell: back to it."""
    pair = line((0, 1, pluck("E5", 0.7, BELL, 6)), (0.17, 1, pluck("A5", 0.9, BELL, 5)))
    return echo(line((0, 0.9, pair), (0.7, 1, pair)), 0.2, 0.2, 2)


# --- Music -----------------------------------------------------------------


class Song:
    """Two sides of sound, with a clock that counts beats."""

    def __init__(self, tempo, beats, tail=4):
        self.beat = 60 / tempo
        self.sides = np.zeros((2, int((beats * self.beat + tail) * RATE)))
        self.wet = np.zeros_like(self.sides)

    def add(self, beat, sound, loud=1.0, side=0.0, wet=0.3):
        # Nobody plays exactly on the beat.
        at = max(0, int((beat * self.beat + random.uniform(-0.006, 0.006)) * RATE))
        room = max(0, min(len(sound), self.sides.shape[1] - at))
        for i, gain in enumerate((np.sqrt((1 - side) / 2), np.sqrt((1 + side) / 2))):
            self.sides[i, at : at + room] += gain * loud * sound[:room]
            self.wet[i, at : at + room] += gain * loud * wet * sound[:room]

    def melody(self, start, text, voice, loud, side=0.0, wet=0.4):
        """Plays bars such as "E5:1 G5:.5 -:2.5 |", with lengths in beats."""
        for bar in text.split("|"):
            at = start
            for word in bar.split():
                note, length = word.split(":")
                length = float(length)
                if note != "-":
                    self.add(at, voice(note, length * self.beat), loud, side, wet)
                at += length
            assert at == start + 4, bar
            start = at

    def mix(self):
        """Adds the room: a little cloud of noise that dies away."""
        t = seconds(2.2)
        size = self.sides.shape[1] + len(t)
        out = self.sides.copy()
        for i in range(2):
            room = low(random.standard_normal(len(t)) * np.exp(-t * 3.2), 3200)
            room /= np.sqrt(np.sum(room**2))
            spread = np.fft.irfft(np.fft.rfft(self.wet[i], size) * np.fft.rfft(room, size), size)
            out[i] += spread[: out.shape[1]]
        # Ends in silence, so starting over sounds like the next verse.
        fade = int(2.5 * RATE)
        out[:, -fade:] *= np.linspace(1, 0, fade) ** 1.5
        return np.stack([sosfilt(butter(2, 45, "high", fs=RATE, output="sos"), s) for s in out])


def flute(note, length):
    """The lead: a soft, slightly wavering chip voice."""
    length = length * 0.95 + 0.12
    t = seconds(length)
    pitch = hz(note) * (1 + 0.004 * np.sin(2 * np.pi * 5 * t) * np.clip(t * 3 - 0.6, 0, 1))
    body = tone(pitch, length, {1: 1, 2: 0.25, 3: 0.22, 5: 0.06})
    return edges(body * np.exp(-0.9 * t), 0.02, 0.1)


def kalimba(note, length):
    return pluck(note, max(0.9, length + 0.5), {1: 1, 2: 0.12, 3: 0.1, 5.4: 0.05}, 4.2)


def musicbox(note, length):
    return pluck(note, 2.4, BELL, 2.4)


def bass(note, length):
    t = seconds(length)
    # The overtones let small phone speakers suggest the low notes.
    return edges(tone(hz(note), length, {1: 1, 2: 0.45, 3: 0.2, 4: 0.08}) * np.exp(-1.6 * t), 0.01, 0.06)


def pad(notes, length):
    t = seconds(length)
    body = sum(
        tone(hz(n) * tuning, length, {1: 1, 2: 0.2, 3: 0.08}) for n in notes for tuning in (0.9985, 1.0015)
    )
    return edges(body, 0.7, 0.9) * (1 + 0.08 * np.sin(2 * np.pi * 0.4 * t))


def shaker(loud):
    return edges(band(noise(0.07), 4500, 9000) * np.exp(-seconds(0.07) * 60), 0.006) * loud


CHORDS = {
    "C": ["C3", "E4", "G4", "B4", "D5"],
    "Am": ["A2", "C4", "E4", "G4", "C5"],
    "F": ["F2", "A3", "C4", "E4", "G4"],
    "G": ["G2", "B3", "D4", "G4", "A4"],
    "Dm": ["D3", "F4", "A4", "C5", "E5"],
    "Em": ["E3", "G4", "B4", "D5", "E5"],
}


def morning():
    """For sunrise and day: an easy walk in C."""
    verse = "C Am F G C Am Dm G".split()
    bridge = "F Em Dm C F Em Dm G".split()
    bars = verse + verse + bridge + verse[:6] + ["F", "C"]
    song = Song(92, len(bars) * 4)
    for bar, name in enumerate(bars):
        root, *rest = CHORDS[name]
        at, last = bar * 4, bar == len(bars) - 1
        if last:
            for i, note in enumerate([root, *rest]):
                song.add(at + i * 0.25, kalimba(note, 3), 0.3, wet=0.6)
            continue
        for step, voice in enumerate([0, 2, 1, 3, 2, 1, 3, 1]):
            loud = 0.26 if step % 4 == 0 else 0.19
            song.add(at + step / 2, kalimba(rest[voice], 0.5), loud, -0.35, 0.35)
        song.add(at, bass(root, 1.4 * song.beat), 0.42, wet=0.05)
        song.add(at + 2.5, bass(root, 0.9 * song.beat), 0.3, wet=0.05)
        song.add(at, pad(rest[:3], 4.6 * song.beat), 0.035, 0.2, 0.5)
        if bar >= 4:
            for step in range(8):
                song.add(at + step / 2, shaker(0.5 if step % 2 else 0.25), 0.11, 0.4, 0.1)
    first = (
        "E5:1 G5:.5 A5:.5 G5:2 | E5:1 D5:.5 C5:.5 E5:2 | -:.5 A4:.5 C5:.5 D5:.5 E5:1 C5:1 | D5:3 -:1 |"
        "E5:1 G5:.5 A5:.5 C6:1.5 B5:.5 | A5:1 G5:.5 E5:.5 G5:2 | F5:1 E5:.5 D5:.5 A4:1 C5:1 | D5:2 B4:1 -:1"
    )
    again = (
        "E5:.5 E5:.5 G5:.5 A5:.5 G5:1.5 E5:.5 | C5:.5 D5:.5 E5:1 -:.5 G5:.5 E5:1 | A5:1.5 G5:.5 E5:1 C5:1 | D5:1 E5:1 D5:1 -:1 |"
        "E5:1 G5:.5 A5:.5 C6:1.5 D6:.5 | C6:1 A5:.5 G5:.5 A5:2 | F5:.5 A5:.5 G5:.5 F5:.5 E5:1 D5:1 | G5:3 -:1"
    )
    middle = (
        "A5:2 G5:1 E5:1 | G5:2.5 E5:.5 D5:1 | F5:2 E5:1 D5:1 | E5:3 -:1 |"
        "A5:1.5 B5:.5 C6:1 A5:1 | B5:1.5 A5:.5 G5:2 | F5:1 A5:1 G5:1 F5:1 | D5:3 -:1"
    )
    ending = (
        "E5:1 G5:.5 A5:.5 G5:2 | E5:1 D5:.5 C5:.5 E5:2 | -:.5 A4:.5 C5:.5 D5:.5 E5:1 C5:1 | D5:3 -:1 |"
        "E5:1 G5:.5 A5:.5 C6:1.5 B5:.5 | A5:1 G5:.5 E5:.5 G5:2 | A5:1 G5:1 E5:1 D5:1 | C5:4"
    )
    song.melody(0, first, kalimba, 0.44, 0.15)
    song.melody(32, again, flute, 0.2, 0.15)
    song.melody(64, middle, flute, 0.2, 0.15)
    song.melody(96, ending, kalimba, 0.44, 0.15)
    return song.mix()


def night():
    """For dusk and night: slow, with a fire crackling close by."""
    bars = "Am F C G Am F C Em F G Em Am Dm F G C Am F C G F Em F Am".split()
    song = Song(66, len(bars) * 4)
    for bar, name in enumerate(bars):
        root, *rest = CHORDS[name]
        at = bar * 4
        song.add(at, pad(rest[:3], 4.8 * song.beat), 0.085, -0.15, 0.6)
        song.add(at, bass(root, 3.4 * song.beat), 0.3, wet=0.1)
        if bar < len(bars) - 1:
            for step, voice in enumerate([0, 1, 2, 3, 2, 1]):
                song.add(at + step * 0.5 + 0.5, kalimba(rest[voice], 0.5), 0.1, 0.35, 0.6)
    tunes = (
        "E5:2 A5:1 G5:1 | E5:3 C5:1 | D5:1 E5:1 G5:2 | D5:3 -:1 |"
        "E5:2 A5:1 B5:1 | C6:2 A5:2 | G5:1 E5:1 D5:1 E5:1 | B4:3 -:1 |"
        "-:1 A5:1 G5:1 E5:1 | D5:2 G5:2 | B5:2 G5:1 E5:1 | A5:3 -:1 |"
        "F5:1 A5:1 C6:2 | A5:2 G5:1 E5:1 | D5:2 B4:1 D5:1 | C5:3 -:1 |"
        "E5:2 A5:1 G5:1 | E5:3 C5:1 | D5:1 E5:1 G5:2 | D5:3 -:1 |"
        "A5:1 G5:1 E5:2 | G5:1 E5:1 D5:2 | C5:1 D5:1 E5:1 G5:1 | A4:4"
    )
    song.melody(0, tunes, musicbox, 0.24, 0.1, 0.6)
    length = song.sides.shape[1] / RATE
    fire = crackle(length - 1, int(length * 5))
    fire = fire / np.max(np.abs(fire)) * 0.09
    embers = edges(band(noise(length - 1), 200, 900), 3, 3) * 0.006
    song.add(0, fire + embers, 1, -0.2, 0.1)
    return song.mix()


# --- Background sounds ------------------------------------------------------
#
# These play for hours, so the end has to run straight into the start. Noise made
# from its spectrum goes round without a seam, and what is placed near the end
# carries on at the beginning.


def whole(length):
    """The nearest length that fills whole AAC blocks, so none is added."""
    return (round(length * RATE / 1024) * 1024 + 0.5) / RATE


def turned(sides):
    """Moves the start to a calm spot, where the joint can't click."""
    height = np.sum(np.abs(sides), axis=0)
    around_it = np.fft.rfft(height) * np.conj(np.fft.rfft(np.ones(64), len(height)))
    calm = np.fft.irfft(around_it, len(height))
    return np.roll(sides, -int(np.argmin(calm)) - 32, axis=1)


def around(length, shape):
    """Noise that repeats without a seam. [shape] says how loud each pitch is."""
    size = len(seconds(length))
    spectrum = np.fft.rfft(random.standard_normal(size))
    out = np.fft.irfft(spectrum * shape(np.fft.rfftfreq(size, 1 / RATE)), size)
    return out / np.std(out)


def between(start, end, steep=2):
    """A spectrum that is loud from [start] to [end] hertz and fades outside."""
    return lambda f: 1 / np.sqrt(
        (1 + (start / np.maximum(f, 1e-3)) ** (2 * steep)) * (1 + (f / end) ** (2 * steep))
    )


def brown_noise(fall):
    """A steady rush. The smaller [fall] is, the brighter it sounds.

    With 1, each octave is 6 dB quieter than the one below: true brown noise,
    which is muffled on a phone's speaker.
    """

    def shape(f):
        # Below 40 Hz there is nothing to hear, only work for the speaker.
        return between(40, 12000, 1)(f) / np.maximum(f, 1) ** fall

    # Mostly the same on both sides, or it feels hollow in headphones.
    length = whole(60)
    middle = around(length, shape)
    return turned(np.stack([middle + 0.5 * around(length, shape) for _ in range(2)]))


def dark_brown():
    return brown_noise(0.8)


def brown():
    return brown_noise(0.65)


def light_brown():
    return brown_noise(0.5)


def campfire():
    """A real fire, recorded close up."""
    sides = recording("campfire.mp3")
    # The end fades into the start, which hides the joint.
    fade = RATE
    size = (sides.shape[1] - fade) // 1024 * 1024
    out = sides[:, :size].copy()
    rise = np.linspace(0, np.pi / 2, fade)
    out[:, :fade] = out[:, :fade] * np.sin(rise) + sides[:, size : size + fade] * np.cos(rise)
    # Rounds off the loudest snaps, so that nobody jumps and the rest is not faint.
    return turned(np.tanh(out * 6))


# --- Files -----------------------------------------------------------------


def ffmpeg(source, target, *options):
    subprocess.run(
        ["ffmpeg", "-y", "-loglevel", "error", "-i", source, "-map_metadata", "-1",
         "-fflags", "+bitexact", "-flags:a", "+bitexact", *options, target],
        check=True,
    )  # fmt: skip


def recording(name):
    """Both sides of a file in the recordings folder."""
    raw = subprocess.run(
        ["ffmpeg", "-loglevel", "error", "-i", RECORDINGS / name,
         "-ac", "2", "-ar", str(RATE), "-f", "f32le", "-"],
        check=True, capture_output=True,
    ).stdout  # fmt: skip
    return np.frombuffer(raw, "<f4").reshape(-1, 2).T.astype(float)


def write(sound, target, peak, *options):
    sides = np.atleast_2d(sound)
    sides = sides / np.max(np.abs(sides)) * peak
    target.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as folder:
        raw = f"{folder}/raw.wav"
        with wave.open(raw, "wb") as file:
            file.setnchannels(len(sides))
            file.setsampwidth(2)
            file.setframerate(RATE)
            file.writeframes((sides.T * 32767).astype("<i2").tobytes())
        ffmpeg(raw, str(target), *options)


# How loud each one is next to the others, at most 1.
EFFECT_PEAKS = {
    tap: 0.25, tick: 0.45, untick: 0.4, log: 0.45, save: 0.4, level_up: 0.7,
    visitor: 0.65, fire: 0.6, fox: 0.4, owl: 0.65, stag: 0.8, star: 0.4,
    birds: 0.35, focus_start: 0.65, rabbit: 0.5, hedgehog: 0.45, squirrel: 0.45,
    cat: 0.45, elephant: 0.5,
}  # fmt: skip

if __name__ == "__main__":
    for effect, peak in EFFECT_PEAKS.items():
        write(effect(), EFFECTS / f"{effect.__name__}.wav", peak, "-ar", "22050")
    for alert in (focus_done, break_over):
        sound = alert()
        write(sound, ALERTS / f"{alert.__name__}.ogg", 0.85, "-c:a", "libvorbis", "-q:a", "5")
        # iPhones take only a few formats for alerts, and this one is the safest.
        write(sound, IPHONE_ALERTS / f"{alert.__name__}.caf", 0.85, "-c:a", "pcm_s16le")
    # The three noises differ in peak, so that they are equally loud.
    for song, peak in (
        (morning, 0.8), (night, 0.6), (campfire, 0.7),
        (dark_brown, 0.48), (brown, 0.39), (light_brown, 0.34),
    ):  # fmt: skip
        write(song(), MUSIC / f"{song.__name__}.m4a", peak, "-c:a", "aac", "-b:a", "96k")
