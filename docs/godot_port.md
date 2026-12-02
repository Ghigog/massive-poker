# Massive Poker - Godot port

Godot 4 port of `prototype/` (Python/Tkinter). Same rules, numbers and flow.

Lives in the root Godot project: `scenes/main.tscn` (main scene) and `scripts/`. Run with F5.

| Godot script | Python source | What |
|---|---|---|
| scripts/rules.gd | rules.py | cards, hand scoring, showdown |
| scripts/unit.gd + units.gd | units.py | unit stats, fighting, Goblin King shopping |
| scripts/shop.gd | shop.py | essence upgrades, boss scaling |
| scripts/poker_game.gd | poker.py | one Hold'em game, betting, enemy betting AI |
| scripts/main.gd | gui.py | the window, game flow, log |
| scripts/battle_field.gd, hp_bar.gd | gui.py | field drawing, damage numbers, HP bars |

Notes:
- The UI is built in code (scenes/main.tscn is a single empty Control), so no scene editing is needed.
  Swap in real scenes/art later.
- Cards are `Vector2i(rank, suit_index)`. Python tuple comparisons are done by `Rules.compare()`.
- sim.py was not ported.
- Smoke test (plays 4 full runs with a bot, headless):
  `Godot_v4.2.2-stable_win64_console.exe --headless --path . --script res://scripts/tests/autoplay_test.gd`
