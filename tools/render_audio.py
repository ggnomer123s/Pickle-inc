"""Generate the original Pickle Inc. soundscape. Requires Python 3 and ffmpeg."""
import math
import random
import subprocess
from array import array
from pathlib import Path

RATE = 22050
TAU = math.tau
OUT = Path(__file__).resolve().parents[1] / "assets/audio"

# duration, resonant tones, noise mix, frequency bend, decay
EFFECTS = {
    "click": (.095, [650, 980], .08, 90, 7),
    "tab": (.14, [410, 610], .10, 45, 6),
    "plant": (.19, [270, 410], .36, -100, 8),
    "water": (.48, [300, 510], .62, 220, 4),
    "leaf": (.65, [288, 466], .85, -160, 5),
    "harvest": (.25, [370, 560], .43, 115, 5),
    "purchase": (.30, [392, 523, 659], .04, 0, 4),
    "salt": (.27, [275, 595], .82, 115, 6),
    "spice": (.21, [480, 710], .72, -160, 6),
    "pour": (.62, [210, 370], .72, -130, 3),
    "brine": (.68, [340, 485, 620], .40, 85, 4),
    "glass": (.31, [818, 1320, 1696], .03, 0, 6),
    "lid": (.17, [180, 350, 710], .33, -95, 8),
    "bubble": (.20, [330, 425], .20, 310, 5),
    "ready": (.50, [440, 587, 740], .02, 0, 3),
    "coin": (.24, [735, 980], .08, 5, 7),
    "gem": (.46, [587, 880, 1175], .01, 0, 4),
    "sale": (.48, [392, 493, 659], .03, 0, 3),
    "recipe": (.60, [440, 554, 659, 880], .01, 0, 3),
    "secret": (.63, [330, 440, 698, 880], .02, 0, 3),
    "mutation": (.53, [294, 440, 587], .12, 220, 3),
    "visitor": (.42, [330, 493, 590], .03, 0, 4),
    "land": (.31, [185, 290, 390], .67, -115, 6),
    "chest": (.72, [140, 262, 440, 660], .29, -65, 4),
    "win": (.54, [329.6, 392, 493.9, 659.3], .07, 0, 4),
    "level": (.61, [293.7, 392, 523.3, 587.3], .04, 0, 3),
    "page": (.24, [188, 313], .72, -70, 7),
    "purple": (1.05, [293.66, 440, 587.33, 698.46, 880], .02, 0, 3),
}


def write(name, samples):
    pcm = array("h", (round(max(-.95, min(.95, v)) * 32767) for v in samples))
    subprocess.run(
        ["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-f", "s16le",
         "-ar", str(RATE), "-ac", "1", "-i", "pipe:0", "-c:a", "libvorbis",
         "-q:a", "4", str(OUT / (name + ".ogg"))],
        input=pcm.tobytes(), check=True,
    )


def effect(name, spec, variant):
    seconds, frequencies, noise_mix, bend, decay = spec
    rng = random.Random(f"{name}{variant}")
    scale = (1.0, .94, 1.06)[variant]
    smooth = 0.0
    for i in range(int(seconds * RATE)):
        t = i / RATE
        smooth = .54 * smooth + rng.uniform(-1, 1) * .46
        decay_envelope = min(1, t / .024) * max(0, 1 - t / seconds)
        tone = 0.0
        for k, frequency in enumerate(frequencies):
            time = t - k * min(.07, seconds / 8)
            if time >= 0:
                tone += math.sin(TAU * (frequency * scale * time + bend * time * time)) * math.exp(-decay * time)
        yield .36 * decay_envelope * (
            tone * (1 - noise_mix) / len(frequencies)
            + noise_mix * smooth * math.exp(-decay * t)
        )


def music(key="music",transpose=0,measure=4.0):
    chords = [
        (48, 55, 60, 64, 67, 72), (45, 52, 57, 60, 64, 69),
        (41, 48, 53, 57, 60, 65), (43, 50, 55, 57, 62, 67),
        (40, 55, 60, 64, 67, 76), (45, 52, 57, 60, 64, 72),
        (41, 48, 53, 57, 60, 69), (43, 50, 55, 62, 67, 71),
    ]
    samples = [0.0] * round(RATE * len(chords) * measure)
    for m, chord in enumerate(chords):
        for k, step in enumerate((0, .46, .92, 1.38, 2.30, 3.22, 2.74)):
            note = chord[k % len(chord)]
            hz = 440 * 2 ** ((note + transpose - 69) / 12)
            duration = 2.7 if k < 2 else 1.58
            offset = round((m * measure + step * measure / 4.0) * RATE)
            for i in range(round(duration * RATE)):
                t = i / RATE
                envelope = min(1, t / .05) * math.exp(-2 * t) * (1 - t / duration)
                wave = math.sin(TAU * hz * t) + .22 * math.sin(TAU * hz * 2 * t + .3)
                if key != "music": wave += .13 * math.sin(TAU * hz * 3 * t) * math.exp(-t * 4)
                samples[(offset + i) % len(samples)] += .10 * envelope * wave
    write(key, samples)


def ambience(rain, setting="farm"):
    rng = random.Random(96 if rain else setting)
    smooth = 0.0
    length = 18
    for i in range(length * RATE):
        t = i / RATE
        noise = rng.uniform(-1, 1)
        smooth = smooth * .974 + noise * .026
        wind = smooth * (.14 + .035 * math.sin(TAU * t / 9))
        sound = wind + (.05 * noise if rain else .007 * noise)
        if setting == "town":
            sound += .018 * math.sin(TAU * 196 * t) * max(0, math.sin(TAU * t / 3))**7
        elif setting == "market_air":
            conversation = math.sin(TAU * (187 + 12 * math.sin(TAU * t / 4.5)) * t)
            sound += .018 * conversation * max(0, math.sin(TAU * t / 5.5))**4
        elif setting == "kitchen_air":
            drip = t % 2.9
            if drip < .27:
                sound += .035 * math.exp(-drip * 14) * math.sin(TAU * (420 * drip + 140 * drip**2))
        elif setting == "tomato":
            sound += .009 * math.sin(TAU * 1820 * t) * max(0, math.sin(TAU * t * 5))**4
        if not rain:
            for start, frequency in [(2.6, 1320), (2.96, 1080), (9.7, 1460), (14.5, 1250)]:
                chirp = t - start
                if 0 < chirp < .20:
                    sound += .058 * math.sin(math.pi * chirp / .2) * math.sin(TAU * (frequency * chirp + 1200 * chirp**2))
        yield sound * min(1, t / .25, (length - t) / .25)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for label, parameters in EFFECTS.items():
        for variation in range(3 if label in ("click", "plant", "water", "harvest", "spice", "leaf") else 1):
            write(f"{label}{variation}", effect(label, parameters, variation))
    music()
    music("tomato_score",3,4.6)
    music("town_score",5,3.8)
    write("market_air", ambience(False, "market_air"))
    write("kitchen_air", ambience(False, "kitchen_air"))
    write("farm", ambience(False))
    write("rain", ambience(True))
    write("town", ambience(False, "town"))
    write("tomato", ambience(False, "tomato"))
