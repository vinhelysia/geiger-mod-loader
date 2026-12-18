# World Terrain Blend (`world_terrain_blend`)

Smooths harsh square grid transitions between city interiors, streets, and outer wilderness terrain in Day R Survival (`1.920.1.2+`, ModLoader v4.0).

## Features
- **Continuous 4-Neighbor Simplex Splat Shader (`filter.custom.worldTerrainTile`)**: Replaces vanilla `filter.custom.mapTile` and `filter.custom.mapTileLight` across all `tile_biome` quads, blending ground terrains smoothly across `1/128` cell boundaries while preserving crisp forest canopies and quad-edge alignment.
- **Organic City Outskirts Shader (`filter.custom.worldTerrainCity`)**: Replaces vanilla `filter.custom.city` on visible `groundBg` town zones, removing the dark hard ring and feathering outskirts naturally with 2-octave value noise.
- **Isometric Building & Street Skirts**: Renders surface-matched feathered RGBA ground decals (`urban_lot.png`, `earth_lot.png`, `moss_lot.png`, `road_verge.png`) beneath `MINILOC` buildings and streets in `main.map.layer.ground`, cleaned up cleanly on `map_obj:remove` and `map:removeAll`.

## Installation & Build
Compatible with both vanilla Day R saves and custom sandbox total conversions (including `escape_from_dayr`), PC and Android. Zero vanilla binaries or copyrighted assets are bundled.
