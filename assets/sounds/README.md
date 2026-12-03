# Sound effects

Placeholder sounds, synthesised by a script (since removed; the recruit sounds come from
`scripts/tools/make_unit_sounds.gd`).
To use a real sound, replace the file and keep its name. `name_2.wav`, `name_3.wav` are
variants of `name`: the game picks one at random.

`scripts/main.gd` plays them (through `scripts/sfx.gd`) the moment things happen on screen.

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
| recruit_&lt;unit key&gt; (gnome, archer, phoenix, turtle, frog, piranha, bear, goblin, skelly, kondor, harpy, bees, helicopter, horseman) | you recruit that unit (made by `scripts/tools/make_unit_sounds.gd`) |
| recruit / enemy_recruit | fallback for a unit without its own sound / the boss recruits a troop |
| fight_start | a fight begins |
| hit / hit_super | a unit hits a unit / a favourite target (x2) |
| hero_hit | a unit hits a hero |
| miss | a drunk Goblin misses |
| death | a unit falls |
| rebirth | a Phoenix rises again |
| wheel / wheel_combo | Mr Skelly's wheel / the wheel rolled down a Kondor's back |
| throw | the Kondor throws a Goblin at you |
| bite | the Kondor's bite |
| essence | chips dropped by a unit or looted from a boss |
| boss_appear | deployment, when a boss turns up |
| boss_defeated | a boss is beaten |
| game_over | you lose |
| shop_buy | buying a shop upgrade |
| artefact | an artefact is played |
