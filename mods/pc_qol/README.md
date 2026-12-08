# PC Quality-of-Life Pack (`pc_qol` v1.1.0)

Desktop-only Quality-of-Life mod for **Windows PC (`1.920.1.2+`)**. Zero save impact (adds no custom items or save mutations) and automatically skips itself on Android/iOS.

## Features

### 1. On-Button PC Keycap Badges (No F9 Popup Required)
Every major HUD button, character sub-panel button, hotbar slot, modal action button, dialog confirm/cancel button, and window close (`[X]`) button renders a crisp, non-shifting keycap badge (`I`, `Q`, `B`, `G`, `C`, `P`, `M`, `N`, `1..4`, `F`, `X`, `V`, `Z`, `A`, `D`, `SPACE`, `ENTER`, `ESC`) directly on the button itself so controls are immediately clear in-game.

### 2. Seamless `ESC` Menu Toggle & Back Navigation
- Press **`ESC`** on the map to open the Pause/Settings menu (`settings`).
- Press **`ESC`** a second time inside the Pause/Settings menu to close it cleanly and return straight back to gameplay (fixes the vanilla bug where pressing `ESC` in Pause kicked the player out to Main Menu or stalled during tutorial).
- Press **`ESC`** on Main Menu while a save session is already loaded in memory to resume back into your game immediately.
- Press **`ESC`** or **`Right-Click`** to close any open modal, panel, or battle popup (`confirm`, `message`, `battle_help`, `weapon_select`, etc.).

### 3. PC Controls & Hotkeys
| Input | Action |
| :--- | :--- |
| `I` or `Tab` | Toggle Inventory |
| `E` | Toggle Equipment |
| `C` | Toggle Camp |
| `Q` or `J` | Toggle Quests / Journal |
| `G` | Toggle Ground / Drop List |
| `B` | Toggle Caps Shop |
| `P` | Toggle Character Menu |
| `H` / `K` / `L` / `U` | Health / Perks / Pets / Mail sub-panels |
| `T` / `O` | Chat / Clan HUD buttons |
| `M` / `N` / `R` | Global Map / Map Markers / Rest & Sleep |
| `1` – `4` | Overworld Hotbar quick slots |
| `F` | Search location / Enter settlement / Start quest in Area panel |
| `X` / `V` / `Z` | Take All / Search All / Sort in Droplist & Inventory |
| `A` / `D` or `Left` / `Right` | Pan map (or flip pages inside Inventory / Droplist) |
| `W / A / S / D` or `Arrow Keys` | Pan overworld / global map |
| `Enter` | Confirm active dialog (`OK` / `Craft` / `Rest` / `Drop`) or skip cutscene |
| `Esc` / `Right-Click` | Close active modal/dialog; `Esc` toggles Pause menu back to gameplay |
| `F11` | Toggle Fullscreen / Windowed |

### 4. Mouse Wheel UI Scrolling
| Input | Action |
| :--- | :--- |
| `Mouse Wheel` over UI list | Smoothly scrolls Inventory, Crafting, Quests, Traders, Shop, Drop List, Perks, etc. |
| `Shift + Mouse Wheel` | Fast UI scroll (`2.2x` step) |

### 5. Wider & Smoother Map Zoom + Camera Recenter
| Input | Action |
| :--- | :--- |
| `Mouse Wheel` on map | Smoother zoom (`0.88x` / `1.14x` per notch instead of vanilla `0.8x` / `1.2x`, zero double-zoom) |
| `Ctrl + Mouse Wheel` on map | Fast zoom (`0.72x` / `1.38x`) |
| `=` / `+` / `Numpad +` | Keyboard zoom in (`1.18x`) |
| `-` / `Numpad -` | Keyboard zoom out (`0.84x`) |
| `Home` | Smoothly recenter camera on player |
| `Space` (when idle on map) | Smoothly recenter camera on player (while still stopping movement when traveling or skipping cutscenes) |

Zoom range is widened from `{0.0025 .. 0.24}` to `{0.0014 .. 0.48}` on the local map (and `{0.06 .. 1.15}` on the global map), preserving the vanilla 5-tier / 3-tier LOD structure.

## Install on Windows PC
1. Open **Geiger-Launcher.exe** -> **MODS** -> **Import Mod (.zip / .json)** -> select `pc_qol.zip` (or enable `pc_qol` if already listed).
2. Click **PLAY**.
