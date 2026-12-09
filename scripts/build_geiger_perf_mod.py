#!/usr/bin/env python3
"""Package the checked-in Geiger Performance Pack and refresh its catalog entry."""

from __future__ import annotations

import json
from pathlib import Path
from shutil import copytree
from tempfile import TemporaryDirectory

from generate_mod_catalog import build_catalog, write_if_changed

ROOT = Path(__file__).resolve().parents[1]
MOD_ID = "geiger_performance_pack"


def main() -> None:
    mods_dir = ROOT / "mods"
    catalog_path = mods_dir / "catalog.json"
    catalog = json.loads(catalog_path.read_text(encoding="utf-8"))
    index = next(i for i, entry in enumerate(catalog["mods"]) if entry["id"] == MOD_ID)

    # The full catalog builder prunes stale ZIPs. Give it an isolated single-mod catalog.
    with TemporaryDirectory(prefix="geiger-performance-pack-") as temporary:
        staging = Path(temporary)
        staged_mod = staging / "mods" / MOD_ID
        copytree(mods_dir / MOD_ID, staged_mod)
        for path in staged_mod.rglob("*"):
            if path.is_file() and path.suffix in {".lua", ".json", ".md"}:
                write_if_changed(path, path.read_bytes().replace(b"\r\n", b"\n"))
        generated = build_catalog(staging / "mods")
        if len(generated["mods"]) != 1 or generated["mods"][0]["id"] != MOD_ID:
            raise ValueError(f"Unexpected generated catalog for {MOD_ID}")
        entry = generated["mods"][0]
        archive = (staging / entry["zip_path"]).read_bytes()

    catalog["mods"][index] = entry
    catalog_bytes = (json.dumps(catalog, indent=2, ensure_ascii=False) + "\n").encode("utf-8")
    write_if_changed(ROOT / entry["zip_path"], archive)
    write_if_changed(catalog_path, catalog_bytes)
    print(f"Packaged {MOD_ID} v{entry['version']} ({len(archive):,} bytes)")


if __name__ == "__main__":
    main()
