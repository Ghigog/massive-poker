"""Sound effects for the window.

The .wav files live in assets/sounds/ (shared with the Godot project) and are made by
make_sounds.py. Swap any file for a real sound, keeping its name.

Most sounds come from the log: every new line is checked against LOG_SOUNDS, and the
sounds of one batch of lines play one after another (call, flop flip-flip-flip, check).
In Godot the same sound names can hang off signals instead of log text.

Playback: winsound on Windows (one sound at a time: a new one cuts the old one),
afplay on macOS, aplay on Linux. If none of them works the game is simply silent.
"""
import random
import re
import shutil
import subprocess
import sys
import wave
from pathlib import Path

SOUND_DIR = Path(__file__).resolve().parent.parent / "assets" / "sounds"

# Which sounds a log line makes: (pattern, sound name or list of names).
# The first pattern that matches a line wins.
LOG_SOUNDS = [
    (r"^--- Poker game", ["card_deal"] * 4),       # 2 cards each
    (r"^--- Deployment", "boss_appear"),
    (r"^--- Fight! ---", "fight_start"),
    (r"^Flop:", ["card_flip"] * 3),
    (r"^(Turn|River):", "card_flip"),
    (r"^Showdown!", ["card_flip"] * 2),            # the enemy's cards turn over
    (r"all-in!", "chips_big"),
    (r"^(You|Enemy) checks?\.", "check"),
    (r"^(You|Enemy) folds?\.", "fold"),
    (r"^Blinds:|^(You|Enemy) (calls?|bets?|raises?) |^Split pot", "chips"),
    (r"^You win the pot", "pot_win"),
    (r"^Enemy wins the pot", "pot_lose"),
    (r"^You recruits?", "recruit"),
    (r"^The Goblin King recruits", "enemy_recruit"),
    (r"lunges across|Chomp!", "bite"),
    (r"throws an", "throw"),
    (r"rolls the wheel down", "wheel_combo"),
    (r"launches the wheel", "wheel"),
    (r"hits (you|the Goblin King) for", "hero_hit"),
    (r"Super effective!", "hit_super"),
    (r" hits .* for \d+ damage|fights back", "hit"),
    (r"hiccups", "miss"),
    (r"rises from the ashes", "rebirth"),
    (r"has fallen!", "death"),
    (r"drops 1 essence|loot \d+ essence", "essence"),
    (r"^Boss \d+ defeated!", "boss_defeated"),
    (r"Game over!", "game_over"),
    (r"^Bought ", "shop_buy"),
    (r"^Forward March! The", "artefact"),
]
# Sounds that may repeat in one batch. Others play once (a wheel hitting 4 Gnomes
# makes one hit sound, not 4).
REPEATABLE = {"card_deal", "card_flip"}
MAX_SEQUENCE = 8  # longer batches get cut short so sounds don't lag behind the game


def sounds_for(lines):
    """The sound names a batch of log lines makes, in order."""
    names = []
    for line in lines:
        for pattern, sound in LOG_SOUNDS:
            if re.search(pattern, line):
                for name in [sound] if isinstance(sound, str) else sound:
                    if name in REPEATABLE or name not in names:
                        names.append(name)
                break
    return names[:MAX_SEQUENCE]


def find_player():
    """A function that plays a .wav file without waiting, or None if there isn't one."""
    if sys.platform == "win32":
        import winsound
        flags = winsound.SND_FILENAME | winsound.SND_ASYNC | winsound.SND_NODEFAULT
        return lambda path: winsound.PlaySound(str(path), flags)
    for command in (["afplay"], ["aplay", "-q"]):
        if shutil.which(command[0]):
            return lambda path, c=command: subprocess.Popen(
                c + [str(path)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    return None


class Sounds:
    def __init__(self, root):
        self.root = root          # the Tk window, for timing the sounds in a sequence
        self.enabled = True
        self.player = find_player()
        self.files = {}           # sound name -> its .wav files (variants: hit, hit_2...)
        self.lengths = {}         # .wav file -> seconds
        for path in sorted(SOUND_DIR.glob("*.wav")):
            name = re.sub(r"_\d+$", "", path.stem)
            self.files.setdefault(name, []).append(path)
            with wave.open(str(path)) as file:
                self.lengths[path] = file.getnframes() / file.getframerate()
        self.pending = None       # the timer for the next sound in a sequence

    def play(self, name):
        """Play one sound now (stops a sequence that was still going)."""
        self.play_sequence([name])

    def play_log(self, lines):
        names = sounds_for(lines)
        if names:  # lines without sounds don't interrupt the ones playing
            self.play_sequence(names)

    def play_sequence(self, names):
        """Plays sounds one after another. A new sequence replaces an unfinished one."""
        if self.pending is not None:
            self.root.after_cancel(self.pending)
            self.pending = None
        if not names or not self.enabled or self.player is None:
            return
        name, rest = names[0], names[1:]
        files = self.files.get(name)
        if not files:  # missing file: skip it rather than crash
            self.play_sequence(rest)
            return
        path = random.choice(files)
        try:
            self.player(path)
        except Exception:  # a broken sound device shouldn't stop the game
            self.player = None
            return
        if rest:
            delay = max(30, int(self.lengths[path] * 1000))
            self.pending = self.root.after(delay, lambda: self.play_sequence(rest))

    def toggle(self):
        self.enabled = not self.enabled
        if not self.enabled:
            self.play_sequence([])  # cancel what's queued
        return self.enabled
