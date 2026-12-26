# Sealed Bunker (`sealed_bunker` v0.4.0)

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
| B10-B12 | **Unknown Operatives**: heavy armor, night vision, suppressed Mk 16, HK 416A5, Type 20, AUG A3, M4A1, MCX, MP9-N, MP5, MPX, UMP 45, MP7A1 and P90 |
| B13+ | The same four again, stronger each time |

Some sectors are dark: start the generator to see. The operatives do not need the light.

The operatives talk: they call out contact, reloads, grenades, hits and fallen comrades, and the commander has his own voice. Each of their 12 guns has its own suppressed shot. The game's sound setting turns both off.

## Save safety
The mod adds no inventory items, so removing it leaves nothing broken in the save. Only the deepest cleared lift is stored. A run in progress is not saved: closing the game mid-run loses the crate and keeps the gear.

## Files
`sb_data.lua` tables and texts (English, Vietnamese), `sb_run.lua` run rules, `sb_battle.lua` battle hooks, `sb_board.lua` room picture and camera, `sb_ui.lua` windows and status strip, `sb_voice.lua` gunshots and radio calls.

## Credits
Operative voices and gunshots (`sounds/`): Escape from Tarkov, © Battlestate Games, used with permission.
