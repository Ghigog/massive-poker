# Massive Poker

A silly poker-powered auto-battler. Play heads-up Texas Hold'em against the Goblin King, score your hand Balatro-style, spend the points on ridiculous troops, and watch them brawl.

> **Status:** early prototype. All numbers are placeholders and the art is coloured shapes. A Python/Tkinter prototype is playable now; a Godot version comes later.

## How to play

1. **Bet.** Each round is one game of fixed-limit Hold'em (blinds 5/10, bets 10/10/20/20) against the Goblin King. You start with 800 chips. The best 7-card hand wins the pot.
2. **Score.** Click 1 to 5 cards (yours and the table's) to build a hand, then confirm. Only the scoring cards count: `(base + card values) x mult`. Your best pick glows gold. Winning the pot gives bonus points. If one player folds, nobody scores that game, and the player who stayed in gets a small consolation.
3. **Recruit.** Spend points on troops. Unspent points carry over. The Goblin King scores and recruits too.
4. **Fight.** Units take turns one at a time, alternating sides. Who strikes first alternates every fight. Floating red numbers show the damage. Fight speed can be set to x1, x2 or x5.

**Win:** bring the Goblin King to 0 HP or take all his chips. You then visit the shop and face a tougher boss.
**Lose:** your HP hits 0 or you run out of chips.

### Units

| Yours | | The Goblin King's | |
|---|---|---|---|
| **Gnome** | Cheap front line, x2 vs Goblins | **Inebriated Goblin** | Super cheap, sometimes too drunk to hit |
| **Elven Archer** | Back row, hard hitter, x2 vs Kondor | **Mr Skelly with the Wheel** | Rolls a wheel over your whole front row |
| **Phoenix** | Front or back, may rise from the ashes, x2 vs Skelly | **Bulbous Kondor** | Tank that throws Goblins at your face, powers up the wheel and bites your priciest unit |

Front-row units hit the enemy front row, then the back row, then the hero. Back-row units go for the back row first and never hit the hero. A unit always attacks its favourite target first, in any row, for double damage.

Killing enemy units can drop **essence**, and so can beating a boss. Essence buys upgrades in the shop between bosses.

## Running the prototype

You need Python 3 with Tkinter, which is included in the standard Windows and macOS installers. There are no other dependencies.

```bash
python prototype/gui.py
```

Balance simulation (no betting, best hands, a few buying strategies):

```bash
cd prototype
python sim.py        # boss 1
python sim.py 1 2 3  # several bosses
```

## Project layout

| File | What it does |
|---|---|
| `prototype/rules.py` | Cards, hand scoring, showdown ranking |
| `prototype/poker.py` | One Hold'em game: blinds, betting rounds, pot, enemy betting AI |
| `prototype/units.py` | Unit stats, turn-based fighting, the Goblin King's shopping AI |
| `prototype/shop.py` | Essence upgrades, boss HP and chips scaling |
| `prototype/sim.py` | Balance simulation |
| `prototype/gui.py` | The Tkinter window |
| `project.godot` | The future Godot version (work in progress) |

The rules modules contain no `print`/`input`. They write to a `log` list, which keeps them easy to port to Godot.

## Team

- **Kai:** rules, economy, Python prototype
- **Dylan:** Godot build
- **Paolo:** art
