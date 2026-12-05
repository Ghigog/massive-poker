# Massive Poker - Godot port

Godot 4 port of `prototype/`. Same rules and numbers. The game flow and UI only exist here
(the old Tkinter `gui.py` was removed).

Lives in the root Godot project: `scenes/main.tscn` (main scene) and `scripts/`. Run with F5.

| Godot script | Python source | What |
|---|---|---|
| scripts/rules.gd | rules.py | cards, hand scoring, showdown |
| scripts/unit.gd + units.gd | units.py | unit stats, fighting, heroes, AI buying |
| scripts/troop_deck.gd | deck.py | decks: the 30-card collection, the default deck, drawing, the boss's deck, display order |
| scripts/trouble.gd | trouble.py | Look for Trouble (the gamble pile) |
| scripts/profile.gd | (new) | profiles saved in user://profiles (heroes, stats; no card unlocks) |
| scripts/menu_background.gd | (new) | crude backdrop for the main menu and hero choice |
| scripts/shop_background.gd | (new) | crude shop interior behind the shops |
| scripts/shop.gd | shop.py | hero shop and Dwarf Shop upgrades (chips), boss scaling |
| scripts/poker_game.gd | poker.py | one Hold'em game, betting, enemy betting AI |
| scripts/main.gd | (was gui.py) | the window, game flow, log |
| scripts/battle_field.gd, hp_bar.gd | (was gui.py) | field drawing (formation bands, ATK / HP under each unit, unit tooltips), damage numbers, HP bars |
| scripts/artefact.gd | artefacts.py | one-use artefact cards |
| scripts/card_view.gd | (new) | one card: drawing, deal/flip/select/clear animations |
| scripts/hand_card.gd | (new) | a card in your hand: name, picture (placeholder for Paolo's art), ATK / HP / mana, short ability text, border colour by type |
| scripts/sfx.gd | (new) | sound effects via AudioStreamPlayers (files in assets/sounds) |
| scripts/compendium.gd | (new) | the unit book (top-left button): drawings, stats, abilities |
| scripts/unit_art.gd | (new) | crude unit drawings used on the field, buy buttons and compendium |
| scripts/stat_badge.gd | (new) | coloured chips / mana / pot counters |
| scripts/chip_pile.gd | (new) | the boss's bet this round as a small / medium / large pile of chips |
| scripts/world_map.gd | (new) | top-down map per biome: three roads after each boss (straight on, shop, oasis), meeting at the next boss (Godot only) |
| scripts/tools/make_unit_sounds.gd | (new) | makes recruit_<unit key>.wav for all 14 units (run headless with --script) |

Notes:
- The UI is built in code (scenes/main.tscn is a single empty Control), so no scene editing is needed.
  Swap in real scenes/art later.
- Cards are `Vector2i(rank, suit_index)`. Python tuple comparisons are done by `Rules.compare()`.
- sim.py was not ported.
- Smoke test (4 runs up to boss 3 with a bot, alternating heroes, throwaway profile, headless; `sh scripts/tests/smoke.sh` wraps it):
  `Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://scripts/tests/autoplay_test.gd`
- Card animations: main.gd changes the game state first, then `present()` writes the log
  and animates the cards to match (deal from the deck, flip, showdown reveal) before the game
  goes on. Timings are the constants at the top of main.gd (slow on purpose).
- Sounds are played by main.gd at the moment things happen (card lands, flips, bets, hits),
  not from log text. Volumes per sound are in sfx.gd. A unit's turn makes at most 2 sounds.
- Godot-only (no Python version): card animations, sounds, grass, the world map, the compendium,
  unit drawings, the hero choice popup, badges and button colours. The speed buttons (x1/x2/x5) also speed up the cards. The map's
  forks are only scenery: every road leads to the next boss level. If choices ever change
  the rules, write that in Python first, then port it.
