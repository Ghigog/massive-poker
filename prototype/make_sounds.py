"""Makes the placeholder sound effects: synthesised beeps, thumps and swishes.

Run from the prototype folder:  python make_sounds.py
It writes .wav files to assets/sounds/ at the project root, where the Godot project
can use them too. To use a real sound instead, replace the file and keep its name.
Files named like hit_2.wav are variants: the game picks one at random.

Plain Python only (math, random, wave). Each sound is a list of numbers from -1 to 1.
"""
import math
import random
import struct
import wave
from pathlib import Path

import rules

RATE = 22050  # samples per second: plenty for game blips, and small files
OUT = Path(__file__).resolve().parent.parent / "assets" / "sounds"


# ---------- Building blocks ----------

def note(semitones):
    """Frequency of a note, counted in semitones from A4 (440 Hz). C5 = 3."""
    return 440 * 2 ** (semitones / 12)


def envelope(i, attack, decay):
    """Fade in over `attack` seconds, then fade out (bigger decay = shorter sound)."""
    t = i / RATE
    fade_in = min(1.0, t / attack) if attack else 1.0
    return fade_in * math.exp(-decay * t)


def tone(freq, seconds, shape="sine", volume=0.5, freq_end=None, attack=0.005, decay=6,
         vibrato=0):
    """One note. freq_end slides the pitch, vibrato wobbles it (wobbles per second)."""
    freq_end = freq_end or freq
    count = int(RATE * seconds)
    out, phase = [], 0.0
    for i in range(count):
        f = freq + (freq_end - freq) * i / count
        if vibrato:
            f *= 1 + 0.025 * math.sin(2 * math.pi * vibrato * i / RATE)
        phase = (phase + f / RATE) % 1.0
        if shape == "sine":
            s = math.sin(2 * math.pi * phase)
        elif shape == "square":
            s = 1.0 if phase < 0.5 else -1.0
        elif shape == "triangle":
            s = 4 * abs(phase - 0.5) - 1
        else:  # saw
            s = 2 * phase - 1
        out.append(s * volume * envelope(i, attack, decay))
    return out


def noise(seconds, volume=0.5, smooth=0.5, smooth_end=None, attack=0.002, decay=20):
    """Hiss. smooth (0 to 0.99) muffles it: 0 is a sharp hiss, 0.95 a dull rumble."""
    smooth_end = smooth if smooth_end is None else smooth_end
    count = int(RATE * seconds)
    out, last = [], 0.0
    for i in range(count):
        k = smooth + (smooth_end - smooth) * i / count
        last = k * last + (1 - k) * random.uniform(-1, 1)
        out.append(last * volume * envelope(i, attack, decay))
    return out


def bell(freq, seconds, volume=0.5, decay=8):
    """A metallic ping: a few out-of-tune overtones that fade at different speeds."""
    out = [0.0] * int(RATE * seconds)
    for ratio, loudness, speed in ((1, 1.0, 1.0), (2.76, 0.5, 1.6), (5.4, 0.25, 2.5)):
        for i, s in enumerate(tone(freq * ratio, seconds, volume=volume * loudness,
                                   decay=decay * speed, attack=0.001)):
            out[i] += s
    return out


def lowpass(samples, smooth):
    """Muffles a sound (takes the buzz out of square and saw waves)."""
    out, last = [], 0.0
    for s in samples:
        last = smooth * last + (1 - smooth) * s
        out.append(last)
    return out


def wobble(samples, speed, depth=0.8):
    """Makes the volume pulse `speed` times per second (rolling, rumbling)."""
    return [s * (1 - depth * (0.5 + 0.5 * math.sin(2 * math.pi * speed * i / RATE)))
            for i, s in enumerate(samples)]


def mix(*parts):
    """Lays sounds on top of each other. Each part is (start in seconds, samples)."""
    length = max(int(start * RATE) + len(samples) for start, samples in parts)
    out = [0.0] * length
    for start, samples in parts:
        offset = int(start * RATE)
        for i, s in enumerate(samples):
            out[offset + i] += s
    return out


def arpeggio(semitones, step, length, shape="triangle", volume=0.5, decay=10):
    """Notes one after another, `step` seconds apart, each `length` seconds long."""
    return mix(*[(n * step, tone(note(s), length, shape, volume, decay=decay))
                 for n, s in enumerate(semitones)])


def save(name, samples, loudness=0.6):
    """Scales the sound so its loudest point is `loudness` (0 to 1) and writes it."""
    peak = max(abs(s) for s in samples) or 1.0
    fade = int(RATE * 0.005)  # a tiny fade at the end avoids a click
    frames = bytearray()
    for i, s in enumerate(samples):
        if i > len(samples) - fade:
            s *= (len(samples) - i) / fade
        frames += struct.pack("<h", int(max(-1.0, min(1.0, s * loudness / peak)) * 32767))
    with wave.open(str(OUT / f"{name}.wav"), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes(bytes(frames))


# ---------- The sounds ----------

def card_sounds():
    for n, suffix in enumerate(["", "_2", "_3"]):
        flick = mix((0, noise(0.06, smooth=0.3, smooth_end=0.7, decay=60)),
                    (0, tone(1800 + 300 * n, 0.012, volume=0.3, decay=200)))
        save("card_flip" + suffix, flick, 0.5)
    for suffix in ["", "_2"]:
        save("card_deal" + suffix, noise(0.13, smooth=0.6, smooth_end=0.88, attack=0.03,
                                         decay=25), 0.4)
    save("card_select", tone(1200, 0.04, "square", freq_end=1500, decay=70), 0.22)
    save("card_deselect", tone(900, 0.04, "square", freq_end=700, decay=70), 0.2)


def clinks(count, seconds):
    return [(random.uniform(0, seconds), bell(random.uniform(2500, 3800), 0.09, decay=45))
            for _ in range(count)]


def betting_sounds():
    for suffix in ["", "_2", "_3"]:
        save("chips" + suffix, mix(*clinks(random.randint(3, 5), 0.15)), 0.45)
    save("chips_big", mix(*clinks(14, 0.45), (0, tone(90, 0.2, decay=15))), 0.6)
    knock = mix((0, tone(180, 0.08, freq_end=120, decay=40)),
                (0, noise(0.02, smooth=0.8, decay=100)))
    save("check", mix((0, knock), (0.12, knock)), 0.5)
    save("fold", mix((0, noise(0.3, smooth=0.5, smooth_end=0.95, attack=0.05, decay=8)),
                     (0, tone(500, 0.3, "triangle", 0.2, freq_end=200, decay=8))), 0.4)
    save("pot_win", mix(*clinks(8, 0.35),
                        (0.1, arpeggio([3, 7, 10, 15], 0.07, 0.25, volume=0.6))), 0.6)
    save("pot_lose", mix((0, tone(note(-2), 0.18, "triangle", decay=8)),
                         (0.2, tone(note(-7), 0.4, "triangle", decay=5, vibrato=6))), 0.45)


def hand_sounds():
    """One per poker hand: better hands climb higher and longer, the best ones sparkle."""
    climb = [0, 4, 7, 12, 16, 19, 24, 28, 31]  # a major chord, going up the octaves
    for rank, name in enumerate(rules.HAND_ORDER):
        steps = climb[:rank + 1]
        parts = [(n * 0.075, tone(note(3 + s), 0.12, "triangle", decay=12))
                 for n, s in enumerate(steps[:-1])]
        last = 0.075 * (len(steps) - 1)
        parts.append((last, tone(note(3 + steps[-1]), 0.45, "triangle", decay=4)))
        parts.append((last, tone(note(3 + steps[-1]), 0.45, "square", 0.1, decay=5)))
        if rank >= rules.HAND_ORDER.index("full house"):
            parts += [(last + 0.05 * k, bell(random.uniform(2000, 4000), 0.3, 0.3))
                      for k in range(rank)]
        if name == "straight flush":
            parts.append((last, noise(0.8, 0.3, smooth=0.1, decay=4)))  # cymbal crash
        save("hand_" + name.replace(" ", "_"), mix(*parts), 0.6)


def army_sounds():
    save("recruit", mix((0, tone(note(10), 0.07, "square", decay=20)),
                        (0.08, tone(note(15), 0.2, "square", decay=10))), 0.4)
    growl = mix((0, tone(140, 0.35, "saw", freq_end=90, decay=4, vibrato=7)),
                (0, tone(147, 0.35, "saw", freq_end=95, decay=4, vibrato=5)))
    save("enemy_recruit", lowpass(growl, 0.7), 0.45)
    roll = [(k * 0.04, noise(0.04, 0.2 + k * 0.08, smooth=0.6, decay=60)) for k in range(9)]
    horn = [(0.36, lowpass(tone(note(s), 0.5, "saw", 0.4, attack=0.03, decay=3), 0.6))
            for s in (-9, -2, 3)]
    save("fight_start", mix(*roll, *horn), 0.65)


def thump(pitch=1.0):
    return mix((0, tone(160 * pitch, 0.15, freq_end=50 * pitch, decay=25)),
               (0, noise(0.03, smooth=0.5, decay=80)))


def combat_sounds():
    for n, suffix in enumerate(["", "_2", "_3"]):
        save("hit" + suffix, thump(0.9 + 0.1 * n), 0.6)
    save("hit_super", mix((0, thump()), (0.02, bell(1500, 0.3, decay=10)),
                          (0.05, bell(2250, 0.25, 0.4, decay=10))), 0.7)
    save("hero_hit", mix((0, tone(110, 0.3, freq_end=35, decay=10)),
                         (0, noise(0.08, smooth=0.7, decay=30)),
                         (0, tone(80, 0.1, "square", 0.3, decay=30))), 0.8)
    save("miss", mix((0, noise(0.2, smooth=0.6, smooth_end=0.9, attack=0.06, decay=10)),
                     (0.18, tone(350, 0.08, freq_end=900, decay=20))), 0.45)  # whoosh, hic!
    save("death", tone(600, 0.45, "square", freq_end=90, decay=4), 0.4)
    save("rebirth", mix((0, arpeggio([3, 7, 10, 15, 19, 22, 27, 31], 0.04, 0.15)),
                        (0, tone(400, 0.5, volume=0.3, freq_end=1600, decay=3)),
                        (0.32, bell(3000, 0.4, 0.3))), 0.6)
    rumble = mix((0, noise(0.6, smooth=0.92, decay=2)), (0, tone(60, 0.6, "saw", 0.2, decay=2)))
    save("wheel", wobble(rumble, 12), 0.6)
    long_rumble = mix((0, noise(0.9, smooth=0.92, decay=1)), (0, tone(60, 0.9, "saw", 0.2, decay=1)))
    save("wheel_combo", mix((0, wobble(long_rumble, 16)),
                            (0.85, noise(0.4, smooth=0.2, decay=8)), (0.85, thump(0.7))), 0.75)
    save("throw", mix((0, tone(1800, 0.45, volume=0.3, freq_end=500, decay=1)),
                      (0.45, noise(0.12, smooth=0.6, decay=30)), (0.45, thump(0.8))), 0.6)
    crunch = mix((0, noise(0.05, smooth=0.4, decay=40)),
                 (0, tone(200, 0.05, "square", 0.4, freq_end=120, decay=40)))
    save("bite", mix((0, crunch), (0.09, crunch)), 0.65)


def reward_sounds():
    save("essence", mix(*[(k * 0.06, bell(note(s), 0.5, decay=6))
                          for k, s in enumerate([19, 23, 26, 31])]), 0.5)
    save("shop_buy", mix((0, noise(0.02, smooth=0.3, decay=100)),
                         (0.05, bell(2093, 0.4, decay=8)), (0.1, bell(2637, 0.4, decay=8))), 0.55)
    save("artefact", mix((0, wobble(tone(300, 0.4, volume=0.4, freq_end=1200, decay=3), 20, 0.5)),
                         *[(0.08 * k, bell(note(15 + 4 * k), 0.3, 0.3)) for k in range(5)]), 0.5)
    gong = [0.0] * int(RATE * 1.5)
    for ratio in (1, 1.48, 2.1, 2.9, 4.1):
        for i, s in enumerate(tone(110 * ratio, 1.5, volume=0.4 / ratio, decay=2 * ratio,
                                   attack=0.01)):
            gong[i] += s
    save("boss_appear", gong, 0.6)
    fanfare = arpeggio([-2, 3, 7], 0.11, 0.12, "square", 0.3, decay=12)
    save("boss_defeated", mix((0, lowpass(fanfare, 0.5)),
                              (0.33, tone(note(10), 0.7, "triangle", decay=2.5, vibrato=6)),
                              (0.33, tone(note(3), 0.7, "triangle", 0.3, decay=2.5)),
                              (0.33, tone(note(10), 0.7, "square", 0.08, decay=3))), 0.7)
    sad = [(k * 0.3, lowpass(tone(note(s), 0.3 if k < 3 else 0.9, "saw", 0.5, attack=0.02,
                                  decay=3 if k < 3 else 1.5, vibrato=0 if k < 3 else 5), 0.8))
           for k, s in enumerate([-7, -8, -9, -10])]
    save("game_over", mix(*sad), 0.6)


if __name__ == "__main__":
    random.seed(1)  # the same sounds every run
    OUT.mkdir(parents=True, exist_ok=True)
    for make in (card_sounds, betting_sounds, hand_sounds, army_sounds, combat_sounds,
                 reward_sounds):
        make()
    print(f"Wrote {len(list(OUT.glob('*.wav')))} sounds to {OUT}")
