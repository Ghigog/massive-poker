# Massive Poker

A silly poker-powered auto-battler. Play as Pietr or the Goblin King, play heads-up Texas Hold'em against the other one, score your hand Balatro-style, spend the mana on ridiculous troops from your troop deck, and watch them brawl.

> **Status:** early prototype. All numbers are placeholders and the art is coloured shapes. The rules are prototyped in Python (`prototype/`) and the game is played in Godot.

## How to play

0. **Choose your hero.** Pietr or the Goblin King. The other one is the boss. Every card in your deck can be played from the first boss on.
1. **Bet.** Each round is one game of heads-up No-Limit Texas Hold'em against the boss, with the standard rules: blinds 5/10, four betting rounds (pre-flop, flop, turn, river), bet or raise any amount (min raise = the last bet or raise; buttons for min, half pot, pot, all-in, or the slider). You start with 800 chips. The best 7-card hand wins the pot. A banner says who won and with what; the cards that make the winning hand are outlined (a pair: just the two). The boss's bets show as a small, medium or large pile of chips next to its cards.
2. **Score.** Click 1 to 5 cards (yours and the table's) to build a hand, then confirm. Only the scoring cards count: `(base + card values) x mult`. Your best pick glows gold; **Auto-confirm best hand** picks and confirms it in one click. Winning the pot gives bonus mana (a tenth of the pot, at most 50; the boss gets half). If one player folds (a big red FOLD shows next to their cards, which turn grey), nobody scores that game, and the player who stayed in gets a small consolation; the folder's troops each take 10 damage. The boss scores its best hand too, but only gets half the mana: that's your edge.
3. **Play cards.** At each new boss you get a pool of mana (bigger every boss) and a first hand to deploy with, then press Deal hand. You hold a hand of up to 6 cards from your deck, refilled at the start of every poker game. Click a card to play it with mana: a troop card summons one troop. At most **6 troops** per side on the field (the count shows in each side's top corner of the field); once yours is full, a troop card heals one of your troops to full, or fortifies it (+25% max HP) if it's unhurt (click the card, then the troop). A played card is gone until the next boss. A troop that dies sends its card to your **graveyard** (losing any boosts); when your deck runs out, the graveyard is shuffled back in. Once per buy phase you can buy one troop back from the graveyard into your hand (if it has room) for 2 chips per mana of its cost: the button is in your troop deck panel, bottom right. Changed your mind? Until you press Fight! (or Deal hand), click a troop you just played (dashed outline) to take it back, mana and card included, or to move a Phoenix to its other row. Unspent mana carries over. Each card shows its name, picture, ATK / HP / mana cost and what it does; its border colour is its type (red melee, green ranged, blue tank, purple support, gold effect). Every unit on the field shows its ATK and HP under it. Cards you can afford glow, and Fight! asks first if you could still summon some. The boss plays from its own hand of 6. Both troop decks sit on the board with the cards left to draw, and the boss's troop cards in hand show face down, so you can see how many troops it could still play.
4. **Fight.** Each troop shows READY (attacks next fight) or "in N" (still charging); the line above the buttons sums up both sides. The sides take turns. On yours, click one of your troops: every ready unit of that type attacks together, in one combined smash. Then click its target (outlined in red). Units that weren't needed to finish it off can attack again on a later turn. Skelly, the Kondor and the Harpy go as soon as you click them. Any troop can hit any enemy troop or the enemy hero, unless the enemy has a **Taunt** troop (shield badge): then that must be hit first. **Auto** lets your troops pick for the rest of the fight. The betting buttons sit left of your cards (Fold on its own, so you don't hit it by mistake); Confirm hand, Auto-confirm, Fight! and Auto sit right of them. The boss panel (top right) shows the boss's stats. Before you press Fight!, a preview plays the fight out the Auto way: every troop shows the order it would attack in, and the line above the buttons estimates the damage each side would deal (hover it: it's only an estimate). Troops that have acted are greyed out. Hover a unit (or a buy button) to see what it does. The compendium and the deck screen (hover a card) show each unit's ability in a box marked ABILITY, with its numbers, and its flavour text in grey italics. Floating red numbers show the damage. Fight speed can be set to x1, x2 or x5. The slider next to the Sound button sets the volume (remembered between sessions).

**Win:** bring the boss to 0 HP or take all its chips: a victory screen shows your loot. You then may unlock a locked variant (the boss reward), and later on the map visit a shop (run by a grumpy dwarf shopkeeper): one-time upgrades (Combat Training, Healthy Breakfast, Thick Hides, Sharp Steel, the Magic Mushroom that blocks one attack on your hero per boss, and Bigger Camp for +1 troop, twice), and you can change your deck there. Then you face a tougher boss (who brings you a fresh stake of 500 chips). Everything is paid with **chips**, the same chips you bet with, so it pays to save some.
**Lose:** your HP hits 0 or you run out of chips. Lost almost every chip on one hand? With 10 chips or fewer you can sell 10 HP for 100 chips (the button turns up next to Fight!); if you don't, it happens by itself when the fight starts, as long as you have more than 10 HP.

**The map.** Drag to look around, mouse wheel to zoom, and the Compendium button works there too. After each boss three roads lead on: straight to the next boss, via a **shop** (one-time upgrades, change your deck) or via an **oasis** (take a free troop upgrade or an artefact, change your deck). From boss 3 a branch can pass both. **Artefacts** are oasis gifts: the Lens of Truth shows the table cards still to come, once per poker game. The **Pouch** panel at the bottom left lists your artefacts; click one there to use it.

A run is 6 bosses (the 6th is the final boss), then a new, harder biome. Your profile keeps your heroes and stats. The Menu button (or Esc) pauses the game: resume, go back to the main menu or save and quit. Your profile is saved all the time; a run in progress isn't saved yet.

**Look for Trouble** (hidden for now, `main.TROUBLE_ENABLED`): once every 4 poker games, pick 1 of 3 face-down cards. Highest card: mana, chips and full HP. Anything else: your whole army runs away.

**Hero passives** (the boss has its hero's too). **Goblin King:** any scoring hand with a pair in it (pair, two pair, three or four of a kind, full house) scores double mana. **Pietr:** win the pot at the showdown with an Ace among your 5 winning cards and one of your troops gets a shimmering **barrier** for the next fight: no damage at all. Click the troop you want to shield (otherwise your priciest gets it).

### Units

**Your deck.** Each hero has 37 cards: 28 troops (below, plus three variants of each) and 9 effect cards (Hail, Storm, Gale, Earthquake, Firestorm, Health Potion, Jungle Juice, Protective Wall, Chips to Mana). Variants 3 and 4 of each troop start **locked** (their names shine blue): after each boss you're offered two of them and may unlock one for chips (100 + 2 × its mana cost). After choosing your hero you pick at least 20 unlocked cards on the deck screen (no maximum; the ready-made deck leaves out the locked variants and three effect cards); the boss has its own deck of 20. Both decks are complete from boss 1.

**Effect cards** (played from your hand before a fight, like troops; the boss plays them too):

| Card | Mana | Effect |
|---|---|---|
| Hail | 30 | 8 damage to every enemy troop |
| Storm | 40 | Enemy ranged troops sit out the next fight |
| Gale | 35 | Every enemy troop loses 1 charge |
| Earthquake | 30 | 4 damage to every troop, both sides |
| Firestorm | 20 | 6 damage to the enemy hero |
| Health Potion | 25 | One of your troops back to full HP (click it) |
| Jungle Juice | 40 | Your melee troops deal +50% damage next fight |
| Protective Wall | 40 | A 20 HP wall with Taunt for the next fight (not one of your 6 troops) |
| Chips to Mana | 0 | 10 chips become 5 mana |

| Pietr's | | The Goblin King's | |
|---|---|---|---|
| **Gnome** | Cheap front line | **Inebriated Goblin** | Super cheap, sometimes too drunk to hit. Press **Drink!** before a fight: +50% damage, but they miss far more often |
| **Elven Archer** | Back row, hard hitter, x2 vs Kondor | **Mr Skelly with the Wheel** | Rolls a wheel over up to 3 of your front-row troops |
| **Phoenix** | Front row: attacks every fight; back row: breathes fire on every enemy troop every 3 fights. May rise from the ashes, x2 vs Skelly | **Bulbous Kondor** | Tank that throws Goblins at your face, powers up the wheel and bites your priciest unit |
| **Turtle** | Monocled tank, shell blocks one wheel hit | **Harpy** | Insults every Gnome and Archer (double damage taken for a while), then pecks one |
| *Mini Battle Frog* | Cheap front-liner, cures poison every 3 turns | *Swarm of Bees* | Cheap front-liner, poison stings that stack (heroes too) and wear off after 3 ticks |
| *Piranha Plant* | Sturdy front-liner | *Helicopter* | Back row |
| *Giant Mechanical Bear* | Heavy front-liner | *Headless Horseman* | Heavy front-liner |

**Variants.** Every troop also has two variant cards: the same troop in other colours, with slightly different stats (Gnome Brawler, Elven Longbow, Frost Phoenix, Snapping Turtle, Mini Battle Toad, Venus Flytrap, Giant Mechanical Panda; Hungover Goblin, Mrs Skelly, Bald Kondor, Shrieking Harpy, Swarm of Wasps, Gyrocopter, Headless Horsewoman) and two slightly stronger, locked ones: a third, mostly sturdier one (Gnome Shieldbearer, Elven Scout, Ember Phoenix, Giant Tortoise, Tree Frog, Strangler Vine, Clockwork Polar Bear; Rowdy Goblin, Skelly Jr, Plump Kondor, Old Harpy, Swarm of Hornets, War Blimp, Headless Knight) and a fourth (Gnome Veteran, Elven Ranger, Golden Phoenix, Iron Turtle, Royal Battle Frog, King Piranha, Steam Bear; Sozzled Goblin, Sir Skelly, Royal Kondor, Harpy Queen, Killer Bees, Battle Copter, Headless Duke). 28 troop cards per hero.

Every unit can attack any enemy unit, in either row, or the enemy hero. Tanks (Turtle, Giant Mechanical Bear, Bulbous Kondor and their variants) and the Protective Wall have **Taunt**: while one is alive, the enemy must attack it first. A unit deals double damage to its favourite target. Your hero has 240 HP. The boss grows with you: each boss of a biome has more HP (180 at boss 1, 690 for the final boss), stronger units, more troops and rarer cards; the boss panel lists its bonuses. Boss 1 takes about 6 poker games, later bosses longer, the final boss about 15.

Killing enemy units can drop a few **chips**, and beating a boss drops more.

## Running it

Open the project in Godot 4.7 and press F5.

Balance simulation (Python 3, no other dependencies; no betting, best hands, both heroes, troop decks):

```bash
cd prototype
python sim.py        # boss 1
python sim.py 1 2 3  # several bosses
python bet_sim.py    # with real betting: is folding while ahead too strong?
```

## Project layout

| File | What it does |
|---|---|
| `prototype/rules.py` | Cards, hand scoring, showdown ranking |
| `prototype/poker.py` | One Hold'em game: blinds, betting rounds, pot, enemy betting AI |
| `prototype/units.py` | Unit stats, turn-based fighting, the heroes and the AI's buying |
| `prototype/deck.py` | Decks: the 30-card collection, the default deck, drawing |
| `prototype/effects.py` | The 9 effect cards |
| `prototype/trouble.py` | Look for Trouble, the gamble pile |
| `prototype/shop.py` | Shop upgrades (paid in chips), boss HP and chips scaling |
| `prototype/sim.py` | Balance simulation |
| `prototype/bet_sim.py` | Betting simulation (fold strategies) |
| `project.godot`, `scenes/`, `scripts/` | The Godot game (see `docs/godot_port.md`) |

The rules modules contain no `print`/`input`. They write to a `log` list, which keeps them easy to port to Godot.

## Team

- **Kai:** rules, economy, Python prototype
- **Dylan:** Godot build
- **Paolo:** art
