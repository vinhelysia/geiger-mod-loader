# Geiger LAN Co-op (v2.1.0)

Cross-platform Wi-Fi, Mobile Hotspot, and Virtual LAN multiplayer mod for **Day R Survival 1.920.1.2+** on **Windows, Android, macOS, and Linux** (ModLoader v4.0+).

Built to look and play like official Day R Online while removing official server restrictions and keeping every player's save 100% offline-safe.

## Features

1. **Effortless Non-Technical Connection**:
   - Tap the bottom-left **3-Survivors Social button** on the Day R HUD, click **PLAY WITH FRIENDS** on the Main Menu, or press **F7** on PC.
   - **Host**: Click **START ROOM (HOST)**. Friends on the same Wi-Fi see your room automatically, or share the 9-character Room Code (for example `S4N2-5DS76`).
   - **Join**: Tap your friend's room in the auto-discovered Wi-Fi list or paste their Room Code. No IP configuration or manual account setup required.
2. **Authentic Day R Online Map Icons**:
   - Renders connected teammates directly on `main.map.layer.online` using Day R's built-in `playerOnline` character chip, showing their real equipped armor sprite, smooth movement interpolation, green party highlight within 7.7 km, off-screen party direction arrows, live chat speech bubbles, and Global Map pins when zoomed out.
3. **Separate World Loot & Unrestricted Ground-Drop Parcels**:
   - Every player keeps 100% independent city, building, and camp loot (`lootMiniloc` and `droplist` stay separate per survivor, just like Day R Online).
   - Drop any items onto the ground and tap Day R's native **Send Parcel** button in Ground Loot (or use **SEND ITEM** in the LAN popup) to send parcels into your friend's native **Parcels / Gifts** window.
   - **All official gift restrictions are removed**: Level 1 players can trade immediately, zero timers, zero stack limits, and zero `giftBanItems` blacklists (vehicles such as BelAZ, Caps, boss weapons, and modded items all transfer cleanly when both players have the same mods).
4. **Native Day R Chat With Zero Restrictions**:
   - Uses Day R's bottom-left **Chat** HUD button, collapsible overworld `chat_mini` feed, and full `chat` window (`Common`, `Trade`, `Personal`, `Premium`, `Clan` tabs).
   - Zero cooldowns, zero character minimums, up to 4,096 bytes per message, free nickname changes, and `/to Name, message` private whispers.
5. **Co-op Tactical Battle Allies**:
   - Tap the **`+` Ally** slot in Day R's pre-battle `battle_meet` window to call a connected LAN friend into combat. Their survivor spawns on your side on the tactical battle grid (`ally_online`) with their real HP, armor, and weapons.
6. **Automatic Low-Storage Host Save Vault**:
   - Each survivor's progress is backed up atomically on the Host in `Documents/geiger_lan/host/players/<playerId>/` (~20-60 KB per player) and never writes `online = true` into saved files.
7. **5-Layer Symmetric Mod Parity Guard**:
   - Verifies both Host and Client symmetrically before any session connects or any save syncs:
     1. Network protocol version (`proto`)
     2. Active world map mode (`vanilla` vs any Sandbox Map such as `escape_from_dayr`)
     3. Day R game build compatibility (`1.920.x`)
     4. Exact active gameplay mod list, mod versions, and deterministic `.lua`/`.json` script & payload checksums (CRLF/LF-normalized across Windows, Android, macOS, and Linux so even local edits without version bumps are caught immediately)
     5. Live in-game `main.itemlist` item registry count & fingerprint, plus atomic pre-flight item existence checks on received parcels
   - Discovered Wi-Fi rooms display `[MODS OK]` or `[DIFF MODS]` before joining, and any mismatch prints an exact English or Vietnamese list of which mod to install, update, reinstall, or disable.
   - Pure client-side UI localization (`vietnamese_translation`) is safely allowed to differ so English and Vietnamese players can play together seamlessly.
8. **Seamless Native Language Integration (`English` & `Tiếng Việt`)**:
   - Follows Day R's built-in Game Settings flag automatically (renders 100% in `Tiếng Việt` with `freemono_bold.ttf` diacritics when the Vietnam flag `vi` is selected via `vietnamese_translation` v2.1.0+, and switches live to English when `en` is selected).

## Installation

1. Install `geiger_lan_coop.zip` in **Geiger Launcher** (Windows, macOS, Linux) or **Geiger Mod Manager** (Android).
2. Make sure all players in the same room enable the exact same set of gameplay mods (the 5-layer Mod Parity Guard verifies every mod version, script checksum, and item registry automatically on connect).
