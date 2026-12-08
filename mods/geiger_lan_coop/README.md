# Geiger Online & LAN Co-op (v2.3.2)

Cross-platform **4G/5G Online Relay**, **Tailscale / ZeroTier / Radmin Virtual P2P**, and **Wi-Fi / Mobile Hotspot LAN** multiplayer mod for **Day R Survival 1.920.1.2+** on **Windows, Android, macOS, and Linux** (ModLoader v4.0+).

Built to look and play like official Day R Online while removing official server restrictions, working cleanly across mobile CGNAT and residential ISP firewalls, and keeping every player's save 100% offline-safe.

## Features

1. **Dual-Engine Cross-Network Multiplayer (4G Online + Virtual P2P + Wi-Fi LAN)**:
   - Tap the bottom-left **3-Survivors Social button** on the Day R HUD, click **PLAY WITH FRIENDS** on the Main Menu, or press **F7** on PC.
   - **Engine 1 - Zero-App Online Room (4G / Internet)**: Click **ONLINE ROOM (4G / INTERNET)** to open an encrypted port-443 HTTPS Relay room with a **7-character Online Room Code** (for example `K7M-4P9Q`). Friends on 4G/5G mobile data or any different ISP join directly with zero VPN apps and zero port forwarding.
   - **Engine 2 - Automatic Tailscale / ZeroTier / Radmin Virtual P2P & Wi-Fi LAN**: Click **WI-FI / P2P ROOM** for zero-server local Wi-Fi or permanent P2P fallback. Automatically detects `Tailscale` (`100.64.0.0/10`), `Radmin VPN` (`26.0.0.0/8`), `Hamachi` (`25.0.0.0/8`), `ZeroTier`, and `Phone Hotspot` adapters, encodes them into **9-character Room Codes** (for example `S4N2-5DS76`) with a 1-tap **SWITCH IP** button, and includes an in-game **P2P INFO** setup guide.
   - **Single Unified Join Box + One-Paste Smart Invites**: Enter a 7-character Online Code, a 9-character Wi-Fi/P2P Code, or paste a self-hosted Smart Invite (`https://your-relay.workers.dev#K7M-4P9Q`) directly into the same box to auto-configure the private server and join in one tap.
   - **Room Controls & Bilingual Guide**: Optional **Room Password** in Settings, self-hosted custom Relay URL override (`tools/geiger-online-relay/` 1-click Windows & Cloudflare Free 24/7 kit), Host **KICK** button, and complete Vietnamese + English player & troubleshooting manual in `PLAYER_GUIDE_VI_EN.md`.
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
6. **Dedicated Online/Co-op Save Isolation & Host-Approved Offline Save Import**:
   - Online mode runs on a completely separate save slot from your Offline single-player save: entering a room safely parks your Offline save (including other mods' `moddata_*.json`) in `Documents/geiger_lan/offline_parked/` and restores it automatically when you leave (with automatic crash recovery on next boot).
   - **Host Save Choice**: When opening an Online or Wi-Fi/P2P room, the Host explicitly chooses between playing their dedicated Online save (or starting a fresh Lv.1 Online character) vs copying their current Offline save into Online mode.
   - **Client Offline Import Approval (`ACCEPT` / `REJECT`)**: Joined friends play on the room's Online save and can tap **REQUEST IMPORT** to ask the Host to bring in their Offline save; the Host receives an in-game banner with Level/gear summary and **ACCEPT** / **REJECT** controls. Unapproved import pushes are blocked on the Host.
   - Each survivor's Online progress is backed up atomically on the Host in `Documents/geiger_lan/host/players/<playerId>/` (~20-60 KB per player) and never writes `online = true` into saved files.
7. **5-Layer Symmetric Mod Parity Guard**:
   - Verifies both Host and Client symmetrically before any session connects or any save syncs:
     1. Network protocol version (`proto`)
     2. Active world map mode (`vanilla` vs any Sandbox Map such as `escape_from_dayr`)
     3. Day R game build compatibility (`1.920.x`)
     4. Exact active gameplay mod list, mod versions, and deterministic `.lua`/`.json` script & payload checksums (CRLF/LF-normalized across Windows, Android, macOS, and Linux so even local edits without version bumps are caught immediately)
     5. Live in-game `main.itemlist` item registry count & fingerprint, plus atomic pre-flight item existence checks on received parcels
   - Discovered Wi-Fi rooms display `[MODS OK]` or `[DIFF MODS]` before joining, and any mismatch prints an exact English or Vietnamese list of which mod to install, update, reinstall, or disable.
   - Pure client-side UI localization (`vietnamese_translation`) is safely allowed to differ so English and Vietnamese players can play together seamlessly.
8. **Automatic Two-Way Offline Character Name Merge (New in v2.3.1)**:
   - Automatically merges your built-in Offline Character Name (set in Day R's Main Menu -> Profile -> Change Name or the in-game Character / Equipment top header plate, even with 0 mods enabled) into Co-op on boot, save reload, and live rename.
   - Renaming your character inside Co-op also updates your Offline save slot name automatically, and starting a Separate Online Save preserves your character name.
9. **Seamless Native Language Integration (`English` & `Tiếng Việt`)**:
   - Follows Day R's built-in Game Settings flag automatically (renders 100% in `Tiếng Việt` with `freemono_bold.ttf` diacritics when the Vietnam flag `vi` is selected via `vietnamese_translation` v2.1.0+, and switches live to English when `en` is selected).

## Installation

1. Install `geiger_lan_coop.zip` in **Geiger Launcher** (Windows, macOS, Linux) or **Geiger Mod Manager** (Android).
2. Make sure all players in the same room enable the exact same set of gameplay mods (the 5-layer Mod Parity Guard verifies every mod version, script checksum, and item registry automatically on connect).

## Changelog

- **v2.3.2**: Cached mod manifest (`Core.getCachedModManifest` / `Core.invalidateModManifest`) invalidated on host/join session start, and moved `tickHostUdp` manifest lookup lazily inside `getBeacon()` plus UI renders to eliminate per-frame `main.itemlist` hashing while hosting.
