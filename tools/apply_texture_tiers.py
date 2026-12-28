#!/usr/bin/env python3
"""Applies Shadows of Novara v0.15.0 Smart Texture Quality Tiers to Godot .import files:
- Hero PBR surfaces (asphalt roads, sidewalks, granite curbs, building facades) -> 1024px VRAM ETC2/ASTC
- Secondary / prop / distant textures -> remain at 512px VRAM ETC2/ASTC (project.godot default)
Ensures crisp close-up road & building detail while keeping Android startup static RAM <= 350 MB.
"""
import glob
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
HERO_PATTERNS = [
    "src/assets/cc0/polyhaven_pbr/asphalt_02/*.import",
    "src/assets/cc0/polyhaven_pbr/hexagonal_concrete_paving/*.import",
    "src/assets/cc0/polyhaven_pbr/concrete_floor_02/*.import",
    "src/assets/cc0/polyhaven_pbr/concrete_floor_worn_001/*.import",
    "src/assets/cc0/polyhaven_pbr/brick_wall_001/*.import",
    "src/assets/cc0/polyhaven_pbr/plaster_grey_04/*.import",
    "src/assets/cc0/polyhaven_pbr/metal_plate/*.import",
]

updated = 0
for rel in HERO_PATTERNS:
    for imp_path in sorted(glob.glob(os.path.join(ROOT, rel))):
        txt = open(imp_path, "r", encoding="utf-8").read()
        orig = txt
        txt = txt.replace("process/size_limit=512", "process/size_limit=1024")
        txt = txt.replace("process/size_limit=0", "process/size_limit=1024")
        # Guarantee GPU VRAM compression stays active (never compress/mode=1!)
        txt = txt.replace("compress/mode=1", "compress/mode=2")
        txt = txt.replace("compress/mode=0", "compress/mode=2")
        if txt != orig:
            open(imp_path, "w", encoding="utf-8").write(txt)
            updated += 1

print(f"Smart Texture Tiers applied: {updated} hero PBR .import files set to 1024px VRAM ETC2/ASTC (secondary=512px).")
