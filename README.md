# Massive Poker

A silly poker-powered auto-battler. Play as Pietr or the Goblin King, play heads-up Texas Hold'em against the other one, score your hand Balatro-style, spend the mana on ridiculous troops from your troop deck, and watch them brawl.

> **Status:** early prototype. All numbers are placeholders and the art is coloured shapes. The rules are prototyped in Python (`prototype/`) and the game is played in Godot.

## How to play

0. **Choose your hero.** Pietr or the Goblin King. The other one is the boss. It starts as Gnomes vs Goblins; more units join at later bosses.
1. **Bet.** Each round is one game of heads-up No-Limit Texas Hold'em against the boss, with the standard rules: blinds 5/10, four betting rounds (pre-flop, flop, turn, river), bet or raise any amount (min raise = the last bet or raise; buttons for min, half pot, pot, all-in, or the slider). You start with 800 chips. The best 7-card hand wins the pot. A banner says who won and with what; the winning cards are outlined. The boss's bets show as a small, medium or large pile of chips next to its cards.
2. **Score.** Click 1 to 5 cards (yours and the table's) to build a hand, then confirm. Only the scoring cards count: `(base + card values) x mult`. Your best pick glows gold. Winning the pot gives bonus mana. If one player folds (a big red FOLD shows next to their cards, which turn grey), nobody scores that game, and the player who stayed in gets a small consolation. The boss scores its best hand too, but only gets half the mana: that's your edge.
3. **Recruit.** At most **4 troops** per side on the field. Once yours is full, clicking a troop card and then one of your troops heals it to full, or fortifies it (+25% max HP) if it's unhurt; dead troops are gone. You start with only Gnomes (or Goblins): buy as many as you like. Shift+click a troop to buy as many as your mana allow. Once you've unlocked more troops, pick up to 3 troop types from your troop deck and buy as many of them as your mana allow. Unspent mana carry over. Troops you can still afford glow, and Fight! asks first if you could still summon some. Each picked type uses one card (to the discard pile, shuffled back in when the deck runs out), so your deck decides which troops you can get. At each new boss you get a pool of mana (bigger every boss) to deploy any troops from your deck, then press Deal hand. The boss picks from its own deck and recruits too. Its new troops glow with a NEW tag until the fight.
4. **Fight.** Each troop shows READY (attacks next fight) or "in N" (still charging); the line above the buttons sums up both sides. Before it you can raise a **Protective Wall** (40 mana): a 20 HP wall with Taunt that soaks up the enemy's attacks for one fight. The sides take turns. On yours, click one of your troops: every ready unit of that type attacks together, in one combined smash. Then click its target (outlined in red). Units that weren't needed to finish it off can attack again on a later turn. Skelly, the Kondor and the Harpy go as soon as you click them. Any troop can hit any enemy troop or the enemy hero, unless the enemy has a **Taunt** troop (shield badge): then that must be hit first. **Auto** lets your troops pick for the rest of the fight. Troops that have acted are greyed out. Hover a unit (or a buy button) to see what it does. Floating red numbers show the damage. Fight speed can be set to x1, x2 or x5. The slider next to the Sound button sets the volume (remembered between sessions).

**Win:** bring the boss to 0 HP or take all its chips. You then visit the hero shop (run by a grumpy dwarf shopkeeper), can **unlock new troop cards** (the shop shows 3: cheap tier-1 and tier-2 cards first, tier 3 from boss 3; 150 / 300 / 450 chips; they last the run), and face a tougher boss (who brings you a fresh stake of 500 chips). Everything is paid with **chips**, the same chips you bet with, so it pays to save some.
**Lose:** your HP hits 0 or you run out of chips.

A run is 6 bosses (the 6th is the final boss), then a new, harder biome. Card unlocks last one run; your profile keeps your heroes and stats. The Menu button (or Esc) pauses the game: resume, go back to the main menu or save and quit. Your profile is saved all the time; a run in progress isn't saved yet.

**Look for Trouble** (hidden for now, `main.TROUBLE_ENABLED`): once every 4 poker games, pick 1 of 3 face-down cards. Highest card: mana, chips and full HP. Anything else: your whole army runs away.

### Units

Everything except Gnomes and Goblins is unlocked during a run. The boss gets them on a schedule: Archer/Skelly at boss 2, Phoenix/Kondor at 3, Turtle/Harpy at 4, plus one extra (Frog, Piranha, Bear or Bees, Helicopter, Horseman) per boss.

| Pietr's | | The Goblin King's | |
|---|---|---|---|
| **Gnome** | Cheap front line | **Inebriated Goblin** | Super cheap, sometimes too drunk to hit |
| **Elven Archer** | Back row, hard hitter, x2 vs Kondor | **Mr Skelly with the Wheel** | Rolls a wheel over your whole front row |
| **Phoenix** | Front or back, may rise from the ashes, x2 vs Skelly | **Bulbous Kondor** | Tank that throws Goblins at your face, powers up the wheel and bites your priciest unit |
| **Turtle** | Monocled tank, shell blocks one wheel hit | **Harpy** | Insults every Gnome and Archer (double damage taken for a while), then pecks one |
| *Mini Battle Frog* | Unlockable, cheap front-liner, cures poison every 3 turns | *Swarm of Bees* | Unlockable, cheap front-liner, poison stings that stack (heroes too) and wear off after 3 ticks |
| *Piranha Plant* | Unlockable, sturdy front-liner | *Helicopter* | Unlockable, back row |
| *Giant Mechanical Bear* | Unlockable, heavy front-liner | *Headless Horseman* | Unlockable, heavy front-liner |

**Variants.** Every troop also has a variant card: the same troop in other colours, with slightly different stats (Gnome Brawler, Elven Longbow, Frost Phoenix, Snapping Turtle, Mini Battle Toad, Venus Flytrap, Giant Mechanical Panda; Hungover Goblin, Mrs Skelly, Bald Kondor, Shrieking Harpy, Swarm of Wasps, Gyrocopter, Headless Horsewoman). 14 troop cards per hero. Variants are unlocked like the others; the boss gets each one a boss after its base troop. The compendium shows them on a second spread.

Every unit can attack any enemy unit, in either row, or the enemy hero. Tanks (Turtle, Giant Mechanical Bear, Bulbous Kondor and their variants) and the Protective Wall have **Taunt**: while one is alive, the enemy must attack it first. A unit deals double damage to its favourite target. Your hero has 200 HP, each boss of the first biome 150; a boss fight takes about 10 poker games at most.

Killing enemy units can drop a few **chips**, and beating a boss drops more.

## Running it

Open the project in Godot 4.7 and press F5.

Balance simulation (Python 3, no other dependencies; no betting, best hands, both heroes, troop decks):

```bash
cd prototype
python sim.py        # boss 1
python sim.py 1 2 3  # several bosses
python sim.py cards  # how much each unlockable card helps
```

## Project layout

| File | What it does |
|---|---|
| `prototype/rules.py` | Cards, hand scoring, showdown ranking |
| `prototype/poker.py` | One Hold'em game: blinds, betting rounds, pot, enemy betting AI |
| `prototype/units.py` | Unit stats, turn-based fighting, the heroes and the AI's buying |
| `prototype/deck.py` | Troop decks: starting cards, drawing, unlocking cards |
| `prototype/trouble.py` | Look for Trouble, the gamble pile |
| `prototype/shop.py` | Shop upgrades (paid in chips), boss HP and chips scaling |
| `prototype/sim.py` | Balance simulation |
| `project.godot`, `scenes/`, `scripts/` | The Godot game (see `docs/godot_port.md`) |

The rules modules contain no `print`/`input`. They write to a `log` list, which keeps them easy to port to Godot.

## Team

- **Kai:** rules, economy, Python prototype
- **Dylan:** Godot build
- **Paolo:** art
