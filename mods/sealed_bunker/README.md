# Sealed Bunker (`sealed_bunker` v0.7.0)

An endgame dive into sealed Soviet bunkers in the far east of the map, for Day R Survival `1.920.1.2+` with ModLoader v4.0 (PC and Android). Needs **Geiger UI Framework 2.2.0** or newer.

## How a run works
- Enter from any of the nine entrances below: tap one on the map and walk in. Your worn armor, up to **3 weapons**, a fixed ammunition pack and **one companion** go down. Medicine stays up.
- Every sector is a fight in a room of 15 x 12 cells with inner walls. Drag to look around, use the mouse wheel to zoom, and tap **View** for the whole room.
- When the last enemy falls, walking and searching cost no AP and there is no turn to end. Tap any spot, container or door and the hero goes there.
- Every search makes noise. A full alarm bar sends reinforcements through the doors.
- Pick the next sector by its door: barracks, armory, medical, workshop, storage or an unknown one.
- Every third floor ends at a **freight lift** with a boss. Take the lift up with the crate, or go deeper for a bigger bonus.
- A cleared lift opens the floor below it as an entry. Starting deeper means starting without the bonus.
- Die or abandon the run and the crate stays below. Your own gear always comes home.

## Entrances
All nine stand between the endgame cities, where the game's own danger level is 80 to 100. Each has a name label on the map and a badge on the world map. They lead into the same bunker: the deepest cleared lift counts at every entrance.

| Entrance | Where |
|---|---|
| Object Granite | between Tyumen and Omsk |
| Object Basalt | between Tyumen and Surgut |
| Object Quartz | between Omsk and Novosibirsk |
| Object Malachite | between Novosibirsk and Krasnoyarsk |
| Object Cobalt | between Norilsk and Igarka |
| Object Nephrite | between Krasnoyarsk and Irkutsk |
| Object Obsidian | between Irkutsk and Khabarovsk |
| Object Diamond | between Yakutsk and Khandyga |
| Object Amber | between Khabarovsk and Vladivostok |

## Depths
| Floors | Who is there |
|---|---|
| B1-B3 | Raiders in the looted stores |
| B4-B6 | Raider veterans, better armed and armored |
| B7-B9 | The sealed ward and its infected |
| B10-B12 | **Unknown Operatives**: heavy armor, night vision, Mk 16, HK 416A5, Type 20, AUG A3, M4A1, MP9-N, MP5, MPX, UMP 45 and MP7A1; marksmen with an MCX, SR-25, RSASS or M1A; breachers with a P90 or M60E6 |
| B13+ | The same four again, stronger each time |

Some sectors are dark: start the generator to see. The operatives do not need the light.

The operatives talk: they call out contact, reloads, grenades, hits and fallen comrades, and the commander has his own voice. Each of their 16 guns has its own sound. All are suppressed except the RSASS and the M60E6: those two are loud, so they leave you a counterattack if your character has one. The game's sound setting turns both off.

## Grenades
From B10 down, the operatives throw grenades instead of shooting. A room's team carries one or two of each, throws from up to 5 cells away, never on your first turn, and waits at least two turns between throws. Marksmen carry only the M67; medics do not throw.

**M67 frag grenade.** Thrown when you stay in one spot, use cover, or stand next to your companion. On your cell it does a quarter more than a plain rifle shot of that floor; one cell away it does half of that. It hits everyone in 3 x 3 cells, never misses, ignores cover and breaks low cover. Containers, doors and walls survive it. They never throw one at a stunned target, into gas, or next to their own men.

**M7290 flashbang.** Within 1 cell you are stunned and lose your next turn, and your aim suffers (+35% miss chance) for the turn after it. At 2 cells only your aim suffers, for two turns. A wall in between takes the flash; a mask does not help. After a stun they hold their flashbangs for three turns.

**Model 8230 CS gas.** Thrown at you when you stay in one spot or behind cover. The cloud covers up to 3 x 3 cells, does not pass through walls and stays for three turns. It counts at the start of your turn, so walk out of it:

| What you wear on your face | Tear gas does |
|---|---|
| Gas mask with eyepieces (GP-4, GP-5, GP-7, PMG, MM-1, GP-2000, Ionica and so on) | nothing |
| Respirator, dust mask or charged scarf: lungs covered, eyes open | -1 AP, -1 AP limit, -1 range, +15% miss chance, no damage |
| Nothing, or a mask without a filter (carnival masks, a beard, a spent gas mask) | 8% of your maximum health per turn, -2 AP, -2 AP limit, -2 range, +30% miss chance, and one more turn of coughing after you leave |

Gas alone never kills you and always leaves 1 AP for a step. The range penalty is for firearms. A companion in the cloud aims worse but is not hurt. The entry window shows what your mask is good for before you go down.

## Gear of the fallen
When a room on B10-B12 is clear, every operative who fell there leaves his gear on the floor where he dropped. Tap it to pick it up. It makes little noise (5% of the alarm bar).

- **Rounds:** always, enough for three to five attacks with his gun, and never fewer than four. If one of the guns you brought fires them, they go straight into your ammo pack. If not, they go into the crate.
- **Guns:** 15 of 100 still work, and the commander's Mk 16 always does. They go into the crate, already 30 to 65% worn, and are yours once you ride up. The extraction bonus does not multiply guns.

| Rounds | Guns |
|---|---|
| 5.56x45mm NATO | Mk 16, HK 416A5, Type 20, AUG A3, M4A1, MCX |
| 7.62x51mm NATO | SR-25, RSASS, M1A, M60E6 |
| 9x19mm NATO | MP9-N, MP5, MPX |
| .45 ACP | UMP 45 |
| 5.7x28mm | P90 |
| 4.6x30mm | MP7A1 |

All 16 are ordinary weapons that work anywhere on the map, need 76 to 96 weapon skill and can be repaired or sold. They cannot be crafted or bought. The suppressed ones give the target no counterattack.

The rounds are the same items as in the NATO & US Arsenal and the caliber mods. With one of those installed you can also craft and buy them, and the guns drop spent cases. Without them, the bunker is the only source, and 4.6x30mm comes only from here in any case.

## Save safety
Looted guns and rounds are inventory items of this mod: sell or drop them before you remove it. Only the deepest cleared lift is stored. A run in progress is not saved: closing the game mid-run loses the crate and keeps the gear.

## Files
`sb_data.lua` tables and texts (English, Vietnamese), `sb_run.lua` run rules, `sb_battle.lua` battle hooks, `sb_board.lua` room picture and camera, `sb_ui.lua` windows and status strip, `sb_voice.lua` gunshots and radio calls, `sb_loot.lua` guns and rounds of the fallen, `sb_gas.lua` frag grenades, flashbangs and tear gas.

## Credits
Operative voices, gunshots, coughs and grenade sounds (`sounds/`; the gas hiss and the ringing are made for this mod): Escape from Tarkov, © Battlestate Games, used with permission.
