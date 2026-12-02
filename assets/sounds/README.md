# Sound effects

Placeholder sounds, synthesised by `prototype/make_sounds.py` (rerun it to rebuild them).
To use a real sound, replace the file and keep its name. `name_2.wav`, `name_3.wav` are
variants of `name`: the game picks one at random.

The Python prototype triggers these from log lines (`prototype/sounds.py`). In Godot,
play the same names from signals.

| Sound | When |
|---|---|
| card_deal | each hole card dealt (4 at the start of a poker game) |
| card_flip | each table card revealed (3 on the flop), enemy cards at showdown |
| card_select / card_deselect | clicking a card while building your hand |
| chips | blinds, call, bet, raise, split pot |
| chips_big | any all-in |
| check | a check |
| fold | a fold |
| pot_win / pot_lose | you win / the enemy wins the pot |
| hand_high_card ... hand_straight_flush | you confirm a scoring hand (better hands climb higher) |
| recruit / enemy_recruit | you / the Goblin King recruit a troop |
| fight_start | a fight begins |
| hit / hit_super | a unit hits a unit / a favourite target (x2) |
| hero_hit | a unit hits a hero |
| miss | a drunk Goblin misses |
| death | a unit falls |
| rebirth | a Phoenix rises again |
| wheel / wheel_combo | Mr Skelly's wheel / the wheel rolled down a Kondor's back |
| throw | the Kondor throws a Goblin at you |
| bite | the Kondor's bite |
| essence | essence dropped or looted |
| boss_appear | deployment, when a boss turns up |
| boss_defeated | a boss is beaten |
| game_over | you lose |
| shop_buy | buying a shop upgrade |
| artefact | an artefact is played |
