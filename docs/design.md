# Massive Poker: design

The single source of truth for how the game is meant to work. Where the game and this file disagree, one of them is wrong: fix it or add it to [Open questions](#10-open-questions).

Exact balance numbers live in the tables only, so they are easy to update.

## 1. Pitch

Massive Poker is a silly, Munchkin-style card battler. You play Pietr (gnomes, elves and a monocled turtle) or the Goblin King (drunk goblins, a skeleton with a wheel, a bulbous condor), and the other one is the boss. Every round you play a hand of heads-up No-Limit Texas Hold'em against the boss. Then you score your cards Balatro-style for mana, spend the mana on troop and effect cards from your deck, and watch the two armies brawl. Beat a biome's bosses to clear it, then move on to a harder one. A run takes about an hour.

## 2. Core loop

### A run

1. **Pick a hero.** The other hero becomes the boss for the whole run.
2. **Build your deck** once, from your hero's collection (see [Troop deck](#the-troop-deck)).
3. **World map.** Walk to the next boss: straight on, or by way of a shop or an oasis. Bosses come in biomes; the last boss of a biome is the final boss.
4. **Fight the boss** (below) until one side loses.
5. **After a boss falls:** a victory screen away from the battlefield (its loot, poker games played, your HP, troops still standing), the boss reward (unlock a variant), then back to the map.
6. The run ends when you lose. The biomes don't end: after the final boss comes a new, harder biome.

### A boss

1. **Deployment.** Both sides get a starting pool of mana, both decks are reshuffled to full, and each side draws a hand. The boss plays its cards first. You play cards from your hand, then press **Deal hand**.
2. **Poker games**, repeated until the boss is beaten or you are:
   1. Both hands refill.
   2. One hand of Hold'em with four betting rounds (see [Poker](#3-poker)).
   3. **Scoring.** If nobody folded, you pick 1 to 5 cards (yours and the table's) and score them for mana. The boss scores its best hand automatically.
   4. **Buy.** Both sides play cards from their hands with mana: troops, reinforcements and effects. The boss plays right after scoring.
   5. **Fight.** The armies take turns attacking (see [Fights](#fights)).
   6. **End of fight.** Heroes take their poison, insults wear off a little, and Storm, Jungle Juice and the Protective Wall end.
3. **Win:** the boss reaches 0 HP or runs out of chips.
4. **Lose:** you reach 0 HP or run out of chips. Running out of chips loses even if the boss fell in the same fight.
5. **Last resort.** When your chips are almost gone, you can sell some of your hero's HP for chips. If you haven't done it when the fight starts, the game does it for you. It never kills you: with too little HP it isn't offered, and running out of chips ends the run as before. Only the player has it.

### What resets at each new boss

| Thing | At a new boss |
|---|---|
| Your HP | back to full |
| Your army and the boss's army | cleared |
| Your mana and the boss's mana | back to 0, then the starting pool |
| Both decks | full again and shuffled |
| Hero poison | cured |
| Your chips | kept, plus a fresh stake from the second boss on |

## 3. Poker

### Rules

- Heads-up No-Limit Texas Hold'em with the standard rules and a fresh 52-card deck every game. These are plain playing cards, separate from the troop deck.
- The dealer alternates every game. The dealer posts the small blind and acts first before the flop. The big blind acts first after the flop.
- Four betting rounds: pre-flop, flop, turn and river.
- On your turn you can fold, check, call, bet or raise.
  - A bet must be at least the big blind.
  - A raise must add at least as much as the last bet or raise in that round.
  - There is no cap on the number of raises, and going all-in is always allowed.
  - If a bet can't be fully called, the uncalled part goes back.
- The best 5 out of 7 cards wins the pot; a tie splits it. If one side folds, the other side takes the pot.
- Bet buttons: min, half pot, pot, all-in, or any amount with the slider.

### The boss's betting

- It bets according to its hand strength, and is more careful when the table looks scary.
- It calls according to pot odds. It is tuned slightly optimistic, so big raises don't scare it off too easily.
- It bluffs now and then, and sometimes calls anyway when the price looks too high.
- When it is hurt, it folds less if it holds most of the chips and more if it is short.
- It re-raises only a limited number of times per round. This is an AI choice, not a rule.

| Setting | Value |
|---|---|
| Your starting chips (run start) | 800 |
| Blinds | 5 / 10 |
| Boss re-raises per betting round | 2 |
| Boss bluff chance | 8% |
| Boss "call anyway" chance | 20% |

### Scoring (mana)

After the betting, if nobody folded, you click 1 to 5 cards from your hole cards and the table. Only the cards that make the hand count: a pair scores 2 cards, high card scores 1.

**Mana = (base + value of the scoring cards) × mult.** High card's value is halved, so it buys almost nothing. Your best possible pick glows gold, and one button picks and confirms it for you.

| Hand | Base | Mult |
|---|---|---|
| High card | 0 | 1 |
| Pair | 5 | 2 |
| Two pair | 10 | 2 |
| Three of a kind | 10 | 3 |
| Straight | 15 | 4 |
| Flush | 15 | 4 |
| Full house | 20 | 5 |
| Four of a kind | 30 | 6 |
| Straight flush | 50 | 8 |

| Card | Value |
|---|---|
| 2 to 10 | face value |
| J, Q, K | 10 |
| A | 11 |

### Other mana sources

- **Pot bonus.** The winner of the pot gets bonus mana for winning it, up to a cap. The boss gets half, like its hand score.
- **Mana upgrade.** Your hand score, plus the pot bonus, is raised by the shop's mana upgrade.
- **Boss handicap.** The boss scores its own best hand, but gets only part of the mana. This is the player's main edge.
- **Forage.** You get a guaranteed amount of mana every poker game, even after a fold.
- **Folding.**
  - Nobody scores a hand.
  - The side that stayed in gets a small consolation.
  - Every troop of the side that folded takes fold damage. This stops "fold whenever you're ahead" from being the best strategy.

| Setting | Value |
|---|---|
| Pot bonus | pot ÷ 10, at most 50 (the boss: half) |
| Boss share of its hand score | 50% |
| Forage (you only) | 10 per poker game |
| Fold consolation | 10 |
| Fold damage to each of the folder's troops | 10 |

### Screen layout

| Where | What |
|---|---|
| Top left | The boss's troop deck panel |
| Top middle | The boss: name, HP, chips, mana, its 2 cards (above yours) and its bet pile |
| Top right | The boss panel: boss number, biome, max HP, its share of hand mana, troops on the field, bonuses (none yet) |
| Middle | The table, then the battlefield |
| Your row, left | Betting: Check/Call, Min, Half pot, Pot, All in, the slider; Fold apart at the far left, so it isn't clicked by mistake |
| Your row, middle | You: name, HP, chips, mana, your 2 cards |
| Your row, right | Confirm hand, Auto-confirm best hand, Fight!, Auto, Deal hand, Sell HP |
| Bottom | The Pouch panel (artefacts), your hand, your troop deck panel |

### Unit texts

Every unit has two texts, kept apart: its **ability** (what it does, with that card's numbers) in a box labelled ABILITY, and its **flavour** (a joke) in grey italics. The compendium shows both for every unit; on the deck screen, hover a card to see them in the strip under the cards.

### Feedback

- **Folds:** a big red FOLD stamp appears, and the folded cards turn grey.
- **Showdown:** a banner names the winner and their hand. Only the cards that make the winning hand (a pair: just the pair) are outlined green (you) or red (boss).
- **Boss bets:** each bet shows as a small, medium or large pile of chips.

## 4. Heroes

| | Pietr | The Goblin King |
|---|---|---|
| Army style | Sturdy all-rounders, two favourite-target counters, a shell tank | Cheap drunk swarm, area wheel, a condor that combos with both |
| Home (map start) | Gnome village | Goblin camp |
| Passive (poker) | Aces that win the pot shield a troop | Pairs score double mana |

- **Passives** are tied to poker. The boss has its hero's passive too.
  - **The Goblin King:** every scoring hand that contains a pair (pair, two pair, three of a kind, full house, four of a kind) scores double mana. For the boss, this comes before its handicap.
  - **Pietr:** winning the pot at the showdown with an Ace among the 5 winning cards gives one of his troops a **barrier** for the next fight: it takes no damage at all (hits, area attacks, effects, poison). One barrier at a time, however many Aces. As the player you click the troop (if you don't by the fight, your priciest troop gets it); Pietr as the boss shields its priciest. The AI doesn't waste attacks on a shielded troop when it has other targets.
- **Your HP** is the same whichever hero you play. Every boss in a biome has the same HP, except the final boss.
- **Hero retaliation.** Both heroes fight back: a unit that hits a hero takes a little damage in return.

### Boss scaling

The boss grows with you. Each boss of a biome has bonuses on top of the last: more hero HP, stronger units, a bigger troop cap, the Magic Mushroom, and rarer cards (locked variants) in its deck. The boss panel (top right) lists them. Target fight lengths: boss 1 about 6 poker games, then 7–8, 8–9, 9–10, 10–12, and the final boss about 15 (never more than 20).

| Boss | Hero HP | Unit HP / ATK | Troop cap | Other |
|---|---|---|---|---|
| 1 | 180 | — | 6 | — |
| 2 | 220 | +10% / — | 6 | — |
| 3 | 230 | +10% / +10% | 8 | Magic Mushroom |
| 4 | 275 | +20% / +20% | 8 | 4 locked variants in its deck |
| 5 | 380 | +25% / +25% | 9 | 6 locked variants |
| Final | 690 | +30% / +30% | 9 | all 14 locked variants, Magic Mushroom |

The boss is weaker than you by design:
- It gets only part of its hand score (see [Scoring](#scoring-mana)).
- At the first boss it deploys with a slightly smaller pool. The gap closes a little at every boss.

| Setting | Value |
|---|---|
| Your HP | 240 |
| Boss HP (boss 1 of a biome) | 180, more later (see Boss scaling) |
| Hero retaliation | 2 damage |
| Goblin King pair bonus | ×2 mana |
| Pietr's barrier | 1 troop, the next fight |
| Boss deployment pool vs yours | −50 at boss 1, +25 per boss after |

## 5. Troops

### Rules for all troops

- **Role** decides where a troop stands: melee, ranged, tank or support.
- **Rows.** Most troops have a fixed row; the Phoenix can stand in either, and fights differently in each (attack in front, fire breath in the back). Rows matter for the wheel, the Phoenix and the formation, not for targeting.
- **Cooldown.** How often a troop attacks:
  - Cooldown 1: every fight. Cooldown 3: every third fight.
  - A new troop is ready at once.
  - Each troop shows READY or "in N".
- **Taunt.** Tanks and the Protective Wall have Taunt. While an enemy unit with Taunt is alive, only Taunt units can be attacked.
- **Favourite target.** A troop deals double damage to its favourite target.
- **Variants.** Every troop has two variants: the same troop in another colour, with other attack and HP.
  - A variant keeps its troop's cost, row, cooldown, ability and favourite target.
  - It counts as its troop for favourite targets, Harpy insults, shop upgrades and the AI's wishes.
  - Variants 3 and 4 are slightly stronger than the troop and its first variant, and **locked**: every run starts without them (see [Unlocking variants](#unlocking-variants)). Their names have a blue shine.

### Pietr

| Troop | Variant | Role | Cost | ATK | HP | Cooldown | Ability |
|---|---|---|---|---|---|---|---|
| Gnome | — | melee | 25 | 9 | 17 | 1 | Cheap front line |
| Gnome | Gnome Brawler | melee | 25 | 12 | 13 | 1 | |
| Gnome | Gnome Shieldbearer | melee | 25 | 7 | 25 | 1 | Locked (unlock: 150 chips) |
| Gnome | Gnome Veteran | melee | 25 | 10 | 19 | 1 | Locked (unlock: 150 chips) |
| Elven Archer | — | ranged | 70 | 27 | 22 | 2 | Back row. Favourite: Bulbous Kondor |
| Elven Archer | Elven Longbow | ranged | 70 | 33 | 18 | 2 | |
| Elven Archer | Elven Scout | ranged | 70 | 25 | 29 | 2 | Locked (unlock: 240 chips) |
| Elven Archer | Elven Ranger | ranged | 70 | 30 | 24 | 2 | Locked (unlock: 240 chips) |
| Phoenix | — | melee | 100 | 22 (fire 16) | 42 | 1 (fire: 3) | Front row: attacks every fight. Back row: breathes fire every 3 fights instead, over every enemy troop (ignores Taunt). 30% chance to rise again at half HP when it falls. Favourite: Mr Skelly (fire too) |
| Phoenix | Frost Phoenix | melee | 100 | 18 (fire 14) | 50 | 1 (fire: 3) | |
| Phoenix | Ember Phoenix | melee | 100 | 28 (fire 22) | 40 | 1 (fire: 3) | Locked (unlock: 300 chips) |
| Phoenix | Golden Phoenix | melee | 100 | 24 (fire 18) | 47 | 1 (fire: 3) | Locked (unlock: 300 chips) |
| Turtle | — | tank | 50 | 9 | 48 | 1 | Taunt. Its shell blocks the first wheel hit |
| Turtle | Snapping Turtle | tank | 50 | 15 | 41 | 1 | |
| Turtle | Giant Tortoise | tank | 50 | 8 | 68 | 1 | Locked (unlock: 200 chips) |
| Turtle | Iron Turtle | tank | 50 | 10 | 54 | 1 | Locked (unlock: 200 chips) |
| Mini Battle Frog | — | melee | 30 | 12 | 14 | 1 | Every 3rd turn of its own, cures its side's poison (hero too) and still attacks |
| Mini Battle Frog | Mini Battle Toad | melee | 30 | 9 | 18 | 1 | |
| Mini Battle Frog | Tree Frog | melee | 30 | 16 | 13 | 1 | Locked (unlock: 160 chips) |
| Mini Battle Frog | Royal Battle Frog | melee | 30 | 14 | 16 | 1 | Locked (unlock: 160 chips) |
| Piranha Plant | — | melee | 60 | 24 | 36 | 2 | |
| Piranha Plant | Venus Flytrap | melee | 60 | 30 | 30 | 2 | |
| Piranha Plant | Strangler Vine | melee | 60 | 22 | 48 | 2 | Locked (unlock: 220 chips) |
| Piranha Plant | King Piranha | melee | 60 | 27 | 41 | 2 | Locked (unlock: 220 chips) |
| Giant Mechanical Bear | — | tank | 130 | 51 | 84 | 2 | Taunt |
| Giant Mechanical Bear | Giant Mechanical Panda | tank | 130 | 42 | 96 | 2 | |
| Giant Mechanical Bear | Clockwork Polar Bear | tank | 130 | 66 | 79 | 2 | Locked (unlock: 360 chips) |
| Giant Mechanical Bear | Steam Bear | tank | 130 | 57 | 94 | 2 | Locked (unlock: 360 chips) |

### The Goblin King

| Troop | Variant | Role | Cost | ATK | HP | Cooldown | Ability |
|---|---|---|---|---|---|---|---|
| Inebriated Goblin | — | melee | 20 | 13 | 12 | 1 | 10% chance to miss (drunk). Can be made to drink for a fight (see Drinking) |
| Inebriated Goblin | Hungover Goblin | melee | 20 | 10 | 16 | 1 | |
| Inebriated Goblin | Rowdy Goblin | melee | 20 | 18 | 11 | 1 | Locked (unlock: 140 chips) |
| Inebriated Goblin | Sozzled Goblin | melee | 20 | 15 | 13 | 1 | Locked (unlock: 140 chips) |
| Mr Skelly | — | ranged | 60 | 8 | 22 | 3 | Back row. The wheel hits up to 3 troops of the enemy front row, from the middle out (or the back row if the front is empty) |
| Mr Skelly | Mrs Skelly | ranged | 60 | 10 | 19 | 3 | |
| Mr Skelly | Skelly Jr | ranged | 60 | 7 | 31 | 3 | Locked (unlock: 220 chips) |
| Mr Skelly | Sir Skelly | ranged | 60 | 8 | 24 | 3 | Locked (unlock: 220 chips) |
| Bulbous Kondor | — | tank | 100 | 0 (bite 60) | 78 | 2 | Taunt. Throws a Goblin at the enemy hero for 3× the Goblin's ATK (the Goblin dies). While it lives, the wheel rolls into the enemy back row at 1.5× damage. Every 4th turn it bites the priciest enemy unit (or the hero if there are none) |
| Bulbous Kondor | Bald Kondor | tank | 100 | 0 (bite 73) | 66 | 2 | |
| Bulbous Kondor | Plump Kondor | tank | 100 | 0 (bite 54) | 103 | 2 | Locked (unlock: 300 chips) |
| Bulbous Kondor | Royal Kondor | tank | 100 | 0 (bite 67) | 88 | 2 | Locked (unlock: 300 chips) |
| Harpy | — | support | 40 | 10 | 16 | 2 | Insults every enemy Gnome and Elven Archer (variants too): they take 2× damage for this fight and the next 2. Then it pecks one |
| Harpy | Shrieking Harpy | support | 40 | 7 | 20 | 2 | |
| Harpy | Old Harpy | support | 40 | 14 | 13 | 2 | Locked (unlock: 180 chips) |
| Harpy | Harpy Queen | support | 40 | 11 | 18 | 2 | Locked (unlock: 180 chips) |
| Swarm of Bees | — | melee | 25 | 13 | 14 | 1 | Every hit adds 1 poison to a unit or hero (see below) |
| Swarm of Bees | Swarm of Wasps | melee | 25 | 17 | 11 | 1 | |
| Swarm of Bees | Swarm of Hornets | melee | 25 | 12 | 19 | 1 | Locked (unlock: 150 chips) |
| Swarm of Bees | Killer Bees | melee | 25 | 15 | 16 | 1 | Locked (unlock: 150 chips) |
| Helicopter | — | ranged | 70 | 33 | 31 | 2 | Back row |
| Helicopter | Gyrocopter | ranged | 70 | 26 | 38 | 2 | |
| Helicopter | War Blimp | ranged | 70 | 24 | 50 | 2 | Locked (unlock: 240 chips) |
| Helicopter | Battle Copter | ranged | 70 | 37 | 35 | 2 | Locked (unlock: 240 chips) |
| Headless Horseman | — | melee | 130 | 60 | 88 | 2 | |
| Headless Horseman | Headless Horsewoman | melee | 130 | 70 | 74 | 2 | |
| Headless Horseman | Headless Knight | melee | 130 | 56 | 113 | 2 | Locked (unlock: 360 chips) |
| Headless Horseman | Headless Duke | melee | 130 | 67 | 98 | 2 | Locked (unlock: 360 chips) |

Variants leave the Ability cell blank: they have the same ability as their troop. Locked ones show their unlock price.

### Unlocking variants

- After each boss, the reward offers two random locked variants of your hero. You may unlock one, for chips, or skip.
- An unlocked card joins your collection for the rest of the run. It goes into your deck when you edit your deck (at a shop or an oasis).
- The boss's deck has no locked variants (for now).

| Setting | Value |
|---|---|
| Variants offered per boss | 2 (unlock at most 1) |
| Unlock price | 100 + 2 × mana cost chips |

### Drinking

- Before a fight, a side can make its Goblins drink (the player with the **Drink!** button; it applies when the fight starts). For that fight every Goblin deals more damage but misses more often.
- A Goblin the Kondor throws gets the bonus and never misses.
- The boss makes its Goblins drink when its share of HP is below yours.

| Setting | Value |
|---|---|
| Miss chance (sober / drinking) | 10% / 30% |
| Drinking damage bonus | +50% |

### Poison

- Each sting adds 1 to the poison.
- A poisoned unit takes its poison as damage at the start of each of its turns. A poisoned hero takes it at the end of each fight.
- Poison wears off a set number of ticks after the last sting. A new sting resets the count.
- The Frog cures its whole side, hero included.
- Hero poison is cured at each new boss.

| Setting | Value |
|---|---|
| Poison lasts after the last sting | 3 ticks |

### Fights

- **Turns.** The sides take turns, and who strikes first alternates every fight.
- **Your turn.**
  1. Pick a troop type: every ready unit of that type attacks together.
  2. Pick a target: any enemy unit in either row, or the enemy hero (Taunt permitting).
  - Wheel, Kondor and Harpy groups need no target.
  - Units that weren't needed to finish off the target stay ready for a later turn.
- The fight ends when every unit has acted.
- **Battle preview** (buy phase). The next fight is played out on copies of both armies with the Auto picks, several times. Every troop shows a number: the order it would attack in (blank: it would charge, or die first). A line says roughly how much damage each side would deal. It is an estimate, and the tooltip says so: your own picks and luck change it.
- **Auto** lets the AI pick your attacks for the rest of the fight.
- **The AI's choice** (the boss, Auto and the sim):
  - Group: the wheel first, then support, then the hardest-hitting group.
  - Target: its favourite, else the priciest unit it can kill, else the enemy hero, else the weakest unit.
  - Bees sting the toughest unit that isn't poisoned yet.
- **Formation** is cosmetic. Each row fills from the middle outward: cheap melee, then melee, then tanks.

### The troop deck

- **Collection.** Each hero owns its troop cards (each troop and its three variants, two of them locked at first) and all the effect cards, one of each.
- **Deck building.** Once per run, after picking your hero, you choose your deck from the collection.
  - There is a minimum size and no maximum, and every card is unique.
  - The ready-made deck leaves out the locked variants and three effect cards (Chips to Mana, Earthquake, Gale).
  - The boss always uses the ready-made deck of its hero.
- **Hand.** At each new boss the deck is shuffled and you draw a hand for deployment. Before every poker game the hand refills.
- **On the board.** Each side's troop deck has its own panel: the boss's at the top left, yours at the bottom right, with the cards left to draw (and, for yours, played and in hand). The boss's troop cards in hand show face down, so you can see how many troops it could still play (its effect cards stay hidden).
- **Playing a card** costs its mana. A played card is gone until the next boss. Unplayed cards stay in your hand.
- **Take back or move.** Until the fight starts (or, in deployment, until the first hand is dealt), a troop you just played can be taken back: full mana refund, card back in your hand. A troop that can stand in either row (the Phoenix) can be moved to the other row instead. Once the fight starts, troops stay.
- **Field cap.** Each side can have only so many troops on the field. The Protective Wall doesn't count toward the cap. Each side's count and cap ("Troops 4 / 6") are always shown in its top corner of the field.
- **Boosting (reinforce).** Playing a troop card when your field is full doesn't add a troop. Instead you pick one of your troops:
  - If it's hurt, it heals to full.
  - If it's unhurt, it is fortified: its max HP grows.
  - Either way it costs the card's mana.
  - While you choose, each of your troops shows what it would get ("Heal +8" or "+4 max HP"); hovering gives the whole line ("Gnome: heal 6 → 14/14"). After it's applied, the gain floats up from the troop.
  - The boss heals its hurt troops, and fortifies at most once per poker game.
- **How the boss plays cards.** It plays the troop it wants most, else the priciest it can afford, and saves up when a wanted troop is nearly affordable.
  - Pietr wants Archers against a Kondor, a Phoenix against Skellies, then Gnomes. From the second boss on, also a Turtle for every few other troops.
  - The Goblin King wants a Kondor once it has an army, Skellies to match your army's size, then Goblins. From the second boss on, also a Harpy for every few Gnomes and Archers you have.
- **Troops between fights.** Within a boss, troops stay on the field from fight to fight and keep their damage. A new boss starts with an empty field and a full deck.
- **Graveyard.** When a troop dies, its card goes to the graveyard. Whatever boosted that troop (fortify and so on) is lost: if the card comes back, it summons a fresh troop. A dead Phoenix may rise again instead. Effect cards never go to the graveyard.
- **Reshuffle.** When the draw pile is empty, the graveyard is shuffled in as the new draw pile.
- **Buy back.** Once per buy phase you can buy one troop card back from the graveyard into your hand, if your hand has room. It's meant to be expensive. The boss doesn't buy back.
- Units your troops kill can drop chips (see [Economy](#7-economy)).

| Setting | Value |
|---|---|
| Collection size | 37 (28 troops + 9 effects); 14 of the troops start locked |
| Deck minimum | 20 |
| Ready-made deck | 20 (base troops, first variants, 6 effects) |
| Hand size | 6 |
| Field cap (per side) | 6 troops |
| Fortify | +25% max HP |
| Buy back from the graveyard | 2 chips per mana of the card's cost |

## 6. Effect cards

- Effect cards are played from your hand before a fight, like troops, and are gone once played.
- The boss plays its effect cards after its troops.

| Card | Mana | Effect | The boss plays it when |
|---|---|---|---|
| Hail | 30 | 8 damage to every enemy troop | you have 2+ troops |
| Storm | 40 | Enemy ranged troops sit out the next fight ("GROUNDED") | you have a ranged troop |
| Gale | 35 | Every enemy troop loses 1 charge (attacks a fight later) | you have 3+ troops |
| Earthquake | 30 | 4 damage to every troop, both sides | you have 2+ more troops than it |
| Firestorm | 20 | 6 damage to the enemy hero | always |
| Health Potion | 25 | One of your troops back to full HP (click the card, then the troop) | one of its troops is at half HP or less |
| Jungle Juice | 40 | Your melee troops deal +50% damage next fight | it has 2+ melee troops |
| Protective Wall | 40 | A 20 HP wall with Taunt for the next fight; doesn't attack, not counted in the cap, one at a time | you have 2+ troops |
| Chips to Mana | 0 | 10 chips become 5 mana | it has more than 400 chips |

## 7. Economy

There are two currencies. **Chips** are for betting and for shops. **Mana** is for cards. Neither converts into the other, except through the Chips to Mana card.

| | Chips | Mana |
|---|---|---|
| Earned from | winning pots; enemy units your troops kill (a chance per unit); beating a boss; a fresh stake when each new boss appears | scoring hands; the pot bonus; forage; fold consolation; the starting pool at each boss; Chips to Mana |
| Spent on | bets and blinds; the shop; unlocking variants; buying troops back from the graveyard; Chips to Mana | troop cards, reinforcing, effect cards |
| Lasts | the whole run | one boss (unspent mana carries between poker games, not between bosses) |
| Running out | you lose, unless you can sell HP (the last resort); the boss loses if it runs out | nothing happens |

- **Shops.** You must keep at least 1 chip after a purchase, so every upgrade shrinks your betting stack.
- **No chip drops** from fold damage or hero retaliation.

| Setting | Value |
|---|---|
| Starting pool (you, boss 1) | 200 mana |
| Starting pool growth | +100 per boss |
| Chips dropped by a killed unit | 25 |
| Drop chance per unit | 5% (cheap), 10% (mid), 15% (expensive) |
| Boss loot (bosses 1 to 6 of a biome) | 250, 500, 1,000, 1,000, 1,500, 2,000 chips |
| Fresh stake at each new boss (from boss 2) | 500 chips |
| Last resort: offered at | 10 chips or fewer, more than 10 HP |
| Last resort: trade | 10 HP → 100 chips |
| Boss chips | 800 at boss 1, +100 per boss |

## 8. Map, shops and artefacts

### Map

- One map per biome: places joined by roads. You start at home; the first road leads to boss 1. Drag to look around, mouse wheel to zoom; the Compendium button works on the map too.
- **After each boss, three roads** lead on: straight to the next boss, via a **shop**, or via an **oasis**. From boss 3 on, a branch can pass both (a shop, then an oasis, or the other way round). All branches meet again at the next boss; every path ends at the final boss.
- **Oasis**: a peaceful place. Take one gift: a free troop upgrade (two offered) or the artefact (if you don't have it yet). You can change your deck there too.
- **Biomes.** Each biome is a run of bosses with its own land, colours and place names. The last boss of a biome is the final boss: more HP, bigger loot. Each new biome raises boss HP.
- The map flips when you play the Goblin King: you start at the goblin camp and end at Pietr's village.

| Setting | Value |
|---|---|
| Bosses per biome | 6 |
| Final boss HP | ×1.5 |
| HP per later biome | ×1.25 per biome |

### Shops

- The shop costs chips, and a dwarf shopkeeper greets you with a random line.
- **Shop**, a stop on the map: an inventory of tiles, each with an icon, the item's name, what it does and its price in chips. It sells general upgrades. Each can be bought once (Bigger Camp twice, dearer the second time), and you can buy as many as you can afford. You can also **change your deck** here: add unlocked cards, take others out (at least the deck minimum).
- **Magic Mushroom**: it blocks the next attack by a unit on your hero (a hit, a thrown Goblin, a Kondor bite), once per boss fight; it grows back at the next boss. It shows as a red mushroom next to the hero.

| Shop item | Cost | Effect |
|---|---|---|
| Combat Training | 300 | +10% mana from scoring hands |
| Healthy Breakfast | 300 | +40 max HP |
| Thick Hides | 600 | +10% HP for all your units |
| Sharp Steel | 600 | +10% ATK for all your units (bites too) |
| Magic Mushroom | 500 | Blocks the next attack on your hero, once per boss fight |
| Bigger Camp | 800, then 1,500 | +1 troop cap (at most twice) |

### Troop upgrades

Found at oases, free: an oasis offers two random ones of your hero (or the artefact). They cover all 7 troops, apply to the troop's variants too, and can be taken again.

| Pietr | Effect | Goblin King | Effect |
|---|---|---|---|
| Pointier Hats | +3 Gnome attack | Stronger Grog | +3 Inebriated Goblin attack |
| Gnome Beards | +4 Gnome HP (the beard absorbs it) | Iron Helmets | +4 Inebriated Goblin HP (dented, but helmets) |
| Leaf Armour | +5 Elven Archer HP | Spare Bones | +5 Mr Skelly HP |
| Fancier Arrows | +6 Elven Archer attack | Heavier Wheel | +2 Mr Skelly wheel damage |
| Phoenix Flames | +2 Phoenix attack | Kondor Snacks | +12 Bulbous Kondor HP (more bulbous) |
| Hotter Breath | +2 Phoenix fire breath | Sharper Beak | +10 Bulbous Kondor bite damage |
| Phoenix Ashes | +10% rebirth chance | Ruder Words | +6 Harpy HP (thicker skin from all that shouting) |
| Polished Shell | +12 Turtle HP (and a fine monocle shine) | Angrier Bees | +1 Swarm of Bees attack |
| Battle Croak | +2 Mini Battle Frog attack | Bigger Hive | +2 Swarm of Bees HP |
| Lily Pad Armour | +2 Mini Battle Frog HP | Rotor Blades | +3 Helicopter attack |
| Sharper Thorns | +2 Piranha Plant attack | Reinforced Hull | +4 Helicopter HP |
| Thicker Stems | +4 Piranha Plant HP | Sharper Lance | +6 Headless Horseman attack |
| Oiled Gears | +5 Giant Mechanical Bear attack | Phantom Steed | +8 Headless Horseman HP |
| Armour Plating | +8 Giant Mechanical Bear HP |  |  |

### Artefacts

- You start a run with none, find them on the map, and keep them for the run.
- Each artefact can be used once per poker game.
- The **Pouch** panel (bottom left) always lists your artefacts; you click one there to use it.

| Artefact | Effect | Where |
|---|---|---|
| Lens of Truth | During the betting, shows the table cards still to come | An oasis gift, until you have it: one per run |

### Look for Trouble (hidden)

A gamble pile, turned off for now.
- Pick 1 of 3 face-down cards.
- If it's the highest card, you win mana and chips and get full HP.
- Otherwise your whole army runs away.
- It can be used once every few poker games, during the buy phase.

| Setting | Value |
|---|---|
| Win | +150 mana, +200 chips, full HP |
| Cooldown | 4 poker games |

## 9. Progression

| Lasts for | What |
|---|---|
| One boss | HP (refilled each boss), mana, both armies, both decks' played and drawn cards, hero poison |
| One run | your hero, your deck, chips, shop upgrades, artefacts, the boss count |
| Permanent (profile) | heroes you can play (both from the start), runs started, furthest boss reached, final bosses beaten; settings such as volume |

- A run in progress is not saved; only the profile is.
- There are no card unlocks for now. Permanent profile unlocks are planned but not designed.

## 10. Open questions

**For part B** (the next playtest change list):


**Parked:**

5. **Artefacts in fights.** Artefacts work only where they work now (the Lens during the betting); in a fight the Pouch just lists them. Using artefacts mid-fight is parked.
6. **Look for Trouble.** It stays hidden. The meeting's version (a risky move with big payoffs: swap troops, wipe out the enemy, end the game) is parked. What should it be?

**Still undecided:**

7. Unique tricks for the newer troops (Frog, Piranha Plant, Bear, Bees, Helicopter, Horseman).
8. More artefacts.
9. Permanent profile unlocks.
10. Shopkeeper details.
11. Who Pietr is (lore).

## 11. Decision log

| Date | Decision | Why |
|---|---|---|
| 2026-12-04 | Poker is heads-up No-Limit Texas Hold'em with all 4 betting rounds, using a separate standard deck | Meeting: real Hold'em; poker cards aren't part of deck building |
| 2026-12-04 | "Points" are renamed "mana" | Meeting (D3) |
| 2026-12-04 | Every unit, archers included, can hit any row or the enemy hero; Taunt units must be hit first | Meeting (C2); Taunt keeps tanks meaningful |
| 2026-12-04 | Shield wall stance and Protective Wall merge into one Taunt wall card | Plan (C2): they overlapped |
| 2026-12-04 | Troop cap per side; a troop card on a full field heals or fortifies instead | Meeting (C1): cluttered battlefield, fights too long |
| 2026-12-04 | Poison lasts a few ticks after the last sting, then wears off | Meeting (C3): poison lasted forever |
| 2026-12-04 | No merged troop pool: each hero keeps its own 7 troops plus colour/stat variants | Plan (D4): keeps each army's synergies |
| 2026-12-04 | A deck screen once per run; no unlock system for now | Plan (D1) |
| 2026-12-04 | A hand refilled every poker game; played cards are gone for that boss; the deck resets each boss. This replaces the buy row | Plan (D2) |
| 2026-12-04 | 9 effect cards; the 10th slot is dropped for now | Plan (D5/D6) |
| 2026-12-04 | Artefacts are found on the map and used once per poker game; the free troop swap (Forward March) is gone | Meeting (A1/A2) |
| 2026-12-04 | Look for Trouble is hidden behind a flag, not deleted | Meeting (C5): not designed yet |
| 2026-12-04 | Deployment stays; a Deal hand button shows only during it | Playtest after F9 |
| 2026-12-04 | Target: a boss takes about 5 minutes / 6 poker games | Plan (B1) |
| 2026-12-04 | Attacks ×6, player HP 200, boss HP 150 | B1/B2 (interim): fights were too long with the cap |
| 2026-12-04 | Goblin King troops get ×1.3 ATK and HP; Healthy Breakfast +40 HP | B1/B2: the heroes were uneven in the sim |
| 2026-12-04 | Forage kept, lowered from 15 to 10 | B3 |
| 2026-12-04 | Fold damage raised from 2 to 10 | B4: in the betting sim, folding while ahead was the best strategy |
| 2026-12-04 | Boss chips grow +100 per boss (was +200); +500 chips when each boss after the first appears | Too many boss chips; you need a stake to keep betting |
| 2026-12-04 | A dwarf shopkeeper behind the shop counter | Meeting (S1) |
| 2026-12-05 | A third variant per troop: 30-card collection, deck of 20 or more, no maximum | Playtest feedback #3 |
| 2026-12-05 | Field cap 4 → 6, hand 5 → 6 (no retune) | Playtest feedback #4 |
| 2026-12-05 | Ready-made and boss decks: base troops, first variants and 6 effects (20 cards) | Playtest feedback #3 |
| 2026-12-05 | Cards grouped by type (melee, ranged, tank, support, effect) with a border colour per type | Playtest feedback #2 |
| 2026-12-05 | docs/design.md is the source of truth for the design; meeting notes and plans are history | One place to look |
| 2026-12-05 | Every troop and effect card is in the collection from boss 1; no card unlocks | Resolving doc conflicts: the code was right |
| 2026-12-05 | No 10th effect card for now | Resolving doc conflicts |
| 2026-12-05 | Target fight length: about 6 poker games (~5 minutes) per boss | Resolving doc conflicts (the README said up to 10) |
| 2026-12-05 | Keep the current attack and HP numbers; retune with the sim after part B | One retune once part B lands |
| 2026-12-05 | Artefacts are used only where they work now; the Pouch just lists them; mid-fight use is parked | Resolving doc conflicts |
| 2026-12-05 | Look for Trouble stays hidden; the meeting's version is parked | Not designed yet |
| 2026-12-05 | The boss AI only wants Turtles (Pietr) or Harpies (Goblin King) from boss 2 | As the AI was meant to work: easier first boss |
| 2026-12-05 | One Lens of Truth per run | Resolving doc conflicts |
| 2026-12-05 | Troops played since the last fight can be taken back (full refund, card back) or moved to their other row, until the fight starts | Playtest round 2 (#3): players thought they could, and wanted to |
| 2026-12-05 | Boosting shows its result on every troop before you pick one, and floats the gain after | Playtest round 2 (#2): boosting was unclear |
| 2026-12-05 | Both troop decks are shown on the board with a cards-left counter; the boss's troop cards in hand show face down | Playtest round 2 (#5, #6): the boss's options were invisible |
| 2026-12-05 | Battle preview in the buy phase: turn order on every troop and an estimated damage line, from the Auto picks | Playtest round 2 (#4): fights were hard to predict |
| 2026-12-05 | Last resort: almost out of chips, sell 10 HP for 100 chips (automatic before the fight; never kills you; player only) | Part B #1: losing the run on one unlucky all-in felt bad |
| 2026-12-05 | One-click "Auto-confirm best hand" button for scoring | Part B #5: clicking the cards every time was tedious |
| 2026-12-05 | New screen layout: betting left of your row (Fold set apart), hand and fight buttons right of your cards; Pouch and troop deck panels at the bottom; boss troop deck panel top left and a boss stats panel top right; the Pouch button is gone | Part B #2-4: the bottom half was cluttered, Fold was easy to misclick, the corners were empty |
| 2026-12-05 | Skelly nerf: wheel ATK −22% (23 → 18), hits at most 3 troops of a row, Kondor combo 2× → 1.5× | Part B #8: the wheel was too strong (12-18% of the King's damage from one troop type, hitting up to 6 troops) |
| 2026-12-05 | Graveyard: dead troops' cards go to the graveyard (boosts lost), which is reshuffled into an empty draw pile; buy one back per buy phase for 2× its mana cost in chips | Part B #1: a dead troop was simply gone; buying back should be expensive and painful |
| 2026-12-05 | A 4th variant per troop; variants 3 and 4 slightly stronger, locked at the start of a run; after each boss unlock 1 of 2 offered for 100 + 2× mana cost chips; blue shine on their names | Part B #2: something to chase within a run |
| 2026-12-05 | Shop rework: six one-time upgrades (Combat Training +10% mana 300, Healthy Breakfast +40 HP 300, Thick Hides +10% unit HP 600, Sharp Steel +10% unit ATK 600, Magic Mushroom 500, Bigger Camp +1 cap 800 then 1,500); buy as many as you can afford; change your deck at the shop | Part B #3 |
| 2026-12-05 | Map rework: after each boss three roads (straight on, via a shop, via an oasis; from boss 3 a branch may pass both), meeting at the next boss. The shop is a map stop; the Dwarf Shop is gone; troop upgrades (all 7 troops) are free oasis gifts, as is the artefact; deck changes at shops and oases | Part B #4 |
| 2026-12-05 | Boss loot grows: 250, 500, 1,000, 1,000, 1,500, 2,000 chips (bosses 1 to 6); the 500-chip stake stays | Part B #4: shop prices and unlocks grew |
| 2026-12-05 | Hero passives tied to poker (the boss has them too): Goblin King, scoring hands with a pair score ×2 mana; Pietr, an Ace among the cards that win the pot gives one troop (the player picks) a barrier against all damage for the next fight, no stacking | Part B #5. First sim: the Goblin King's pairs are much stronger (boss 6: King 93% vs Pietr 67%); tune in #10/#11 |
| 2026-12-05 | Phoenix: in the front row it attacks every fight (ATK 132 every 3 fights → 44 every fight); in the back row it breathes fire every 3 fights instead, 25% of the old attack (33) on every enemy troop; new oasis upgrade Hotter Breath, Phoenix Flames +12 → +4 | Part B #6 |
| 2026-12-05 | Goblins drink by choice: before a fight, +50% damage and 30% misses (instead of 10%) for that fight; the boss drinks when it's behind on HP | Part B #7: drinking becomes a decision |
| 2026-12-05 | Unit texts split in two: the ability (what it does, with that card's numbers) in a labelled ABILITY box, the flavour (a joke) in grey italics; on the compendium and in the deck screen's info strip (hover a card) | Part B #9: abilities were lost among the jokes |
| 2026-12-05 | Retune: every troop's ATK (bite, fire) ×0.5 and HP ×1.2; the Goblin King's troops ATK ×0.85 more; troop upgrades scaled alike. An average troop now survives 2.2–3.0 fights (was 1.1–1.6); Skelly's share of the King's damage 9/11/11% at boss 1/3/6 (12/18/17% before part B) | Part B #10: troops should last 2-3 fights; the King's pairs passive made him the stronger hero |
| 2026-12-05 | Boss scaling: each boss of a biome gets bonuses (hero HP, unit HP/ATK %, troop cap, Mushroom, locked variants in its deck); boss HP 180/220/230/275/380/690; your HP 200 → 240; Pietr's troops ATK ×1.1. Run sim (a player buying normally): poker games per boss Pietr 5/6/7/7/9/11, King 6/8/9/9/11/14; final boss reached 63/56%, won 49/58% | Part B #11: the boss should keep pace with the player, fights growing longer through the biome but the final boss under 20 poker games |
| 2026-12-05 | Pot bonus capped at 50 mana, and halved for the boss like its hand score | Playtest: losing a big all-in gave the boss ~160 mana at once |
| 2026-12-05 | Boss 2 no longer gets +1 troop cap | Playtest: boss 2 was much stronger than boss 1 |
| 2026-12-05 | Hail 3 → 8 damage | Playtest: too weak against troops with 12-90 HP |
| 2026-12-05 | At the showdown only the cards that make the winning hand are outlined (a pair: the two cards) | Playtest: the 3 kickers were outlined too |
| 2026-12-05 | The troop count and cap of each side are always shown on the field | Playtest: the limit wasn't visible |
| 2026-12-05 | Boost tags read "Heal +8" / "+4 max HP" and are drawn on top of every troop | Playtest: "+4 max" was cut off and unclear |
| 2026-12-05 | A victory screen after each boss, off the battlefield | Playtest: the win just went on to the next screen |
| 2026-12-05 | The map can be scrolled (drag) and zoomed (mouse wheel); the compendium opens from the map | Playtest |
| 2026-12-05 | The shop is an inventory grid: an icon, the name, what it does and the price (with a chip icon) per item | Playtest: the list of buttons looked messy |
