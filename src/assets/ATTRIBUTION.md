# Shadows of Novara — Third-Party Asset Attribution (Free / Non-Commercial Release)

- **IBM Plex Sans Arabic (SemiBold)** — `src/assets/fonts/IBMPlexSansArabic-SemiBold.ttf` (`OFL 1.1`).
- **OVCS Generic Sedan** — `src/assets/cc_by/ovcs_sedan/sedan.glb` (`CC-BY 4.0`, Open Vehicle Control System / `open-vehicle-control-system/godot_simulator`).
- **Microsoft Rocketbox Avatar & MoCap Animations** — `src/assets/mit/rocketbox/` (`MIT License`, Copyright (c) 2020 Microsoft; see `LICENSE-ROCKETBOX.md` and `CREDITS.md`).
- **Quaternius Universal Animation Library 1 (UAL1)** — `src/assets/cc0/quaternius_ual/ual1.glb` (`CC0 1.0`, Quaternius; see `ATTRIBUTION.md`). Retargeted to Rocketbox `Skeleton3D` via `src/player/ual_retargeter.gd` for `sprint`, `jog`, `jump_start`, `jump_air`, `jump_land`, `car_enter`, `car_exit`.
- **Poly Haven 1K PBR Textures & HDRI Sky** — `src/assets/cc0/polyhaven_pbr/` and `src/assets/cc0/polyhaven_hdri/sky_1k.hdr` (`CC0 1.0`, Poly Haven: `asphalt_02`, `beige_wall_001`, `concrete_floor_02`, `concrete_floor_worn_001`, `hexagonal_concrete_paving`, `painted_plaster_wall`, `red_brick_03`, `leafy_grass`, `grey_roof_tiles_02`, `metal_plate`, `kloofendal_48d_partly_cloudy_puresky`).
- **Gridfall Real PBR Street Props** — `src/assets/mit/gridfall_props/` (`MIT License`, Copyright (c) 2026 Kunal Siyag, textured with Poly Haven CC0 PBR).
- **Google Poly Trees** — `src/assets/cc_by/trees/` (`CC-BY`, sourced via `harpreetsahota/grand-theft-gpu-assets`; see `ATTRIBUTION.md`).
- **Objaverse Drivable Vehicles (Police, Muscle V8, Taxi)** — `src/assets/cc_by/parked_cars/` (`CC-BY`, sourced via `harpreetsahota/grand-theft-gpu-assets`; see `ATTRIBUTION.md`).
- **OpenGameArt Real Audio** — `src/assets/oga_audio/`:
  - Footsteps (`boot_0..5.ogg`): congusbongus (`CC-BY 3.0`).
  - Car engine loops (`loop_0..5.wav`): domasx2 (`CC0-1.0`).
  - Car engine start (`engine_start.wav`): looneybits (`CC0-1.0`).
  - Tire squeal loop (`tire_squeal.wav`): qubodup (`CC-BY 3.0`).
- **Novara Hatch Vehicle (Prototype Test Asset with Hinged Doors & Audio)** — `src/assets/private_proto/novara_hatch/` (sourced from `ketanp1204/Godot_RaycastVehicle` with no explicit license file; renamed & intended strictly for private prototyping until replaced with a licensed CC-BY/CC0 door-rigged model for public release).
- **Vehicle Physics Tuning Reference** — `DAShoe1/Godot-Easy-Vehicle-Physics` (`MIT License`, anti-roll ratio, nonlinear steering, fast countersteer, upright stability).
- **Legacy Unused Prototype Assets (excluded from APK export)** — `src/assets/cc0/kenney_*`, `src/assets/cc0/quaternius_characters/` (`CC0 1.0`).

## v0.12.0 Additions (Realistic 2×2 km City Streaming, Vehicles & Citizens)

- **3D Vehicles & Rigged Human Citizens (53 GLB Models)** — [Vinish.dev Free 3D Models](https://vinish.dev/free-3d-models)
  - Packs: `premium-vehicles` (9), `premium-open-cars` (10), `premium-work-vehicles` (10), `realistic-cars` (4), `low-poly-cars` (12), and `people` (8).
  - License: **Creative Commons Attribution 4.0 International (CC BY 4.0)**.
  - Modification: Mobile LOD2 extraction (`*_LOD2` nodes preserved, high-poly desktop LOD0/LOD1 stripped for Android performance).
- **Real-World Urban Layout Data (Berlin Mitte Derived)** — [OpenStreetMap](https://www.openstreetmap.org/copyright)
  - License: **Open Database License (ODbL 1.0)** — © OpenStreetMap contributors.
  - Usage: Real 2 km × 2 km road topology, building footprints, LoD2 height estimates, parks, and river geometry transformed into the fictional city of Novara (no real-world brand names or logos retained).

## Novara Mega-World Real 3D Cities, Landmarks & Expanded Vehicles (v0.13.0)
- **Source**: [vinish.dev/free-3d-models](https://vinish.dev/free-3d-models) (Vinish.dev 3D Models — `locations.vinish.dev`, `vinish-characters.pages.dev`, `vinish-models.pages.dev`)
- **License**: **CC BY 4.0** (Creative Commons Attribution 4.0 International)
- **Packs Used**:
  - `mega_buildings/`: Real 3D skyscrapers & urban blocks from `dubai-marina`, `berlin-gate-boulevard`, `paris-boulevard-arch`, `american-suburb-street`, `apartment-courtyard`, `high-street-shops`, `strip-mall`, `office-park`, `industrial-estate`, `marrakech-medina`, `amalfi-cliff-town`, `multi-storey-car-park`
  - `mega_landmarks/`: Real 3D bridges, tunnels, airport, marina, beaches, fairground rides, luxury mall, shops, police/fire HQ, city hospital, resort hotel, stunt park, race circuit, drift docks, desert rally canyon & monuments from `transport-scenes`, `coast-and-water-scenes`, `town-and-suburb-scenes`, `public-place-scenes`, `racing-game-worlds`, `premium-fairground-rides`, `premium-luxury-mall`, `premium-city-shops`, `london-tower-bridge`, `cape-town-waterfront`, `cairo-giza-pyramids`
  - `mega_vehicles/`: Motorcycles, SWAT tactical/heavy trucks, modern supercars, street racers, boats/jet skis, helicopters & jets from `premium-motorcycles`, `military-trucks-and-4x4s`, `premium-modern-supercars`, `premium-street-racing`, `premium-boats`, `premium-water-racers`, `premium-aircraft`

### Vinish.dev Architectural Building Collection (v0.14.0 — 26 Real 3D Buildings)
- **Source**: https://locations.vinish.dev/ (`CC BY 4.0`)
- **License**: **CC BY 4.0** (Creative Commons Attribution 4.0 International)
- **Assets (`src/assets/cc_by/mega_buildings/arch_*.glb`)**:
  - Commercial / Downtown: `arch_corner_shops.glb`, `arch_ring_facades.glb`, `arch_opera_hall.glb`, `arch_portland_row.glb`, `arch_arcaded_range.glb`, `arch_glass_arcade.glb`, `arch_bank_corner.glb`, `arch_shopfront_row.glb`, `arch_chrome_diner.glb`, `arch_town_hall.glb`, `arch_market_hall.glb`, `arch_cafe_terrace.glb`
  - Residential / Mid-rise: `arch_roman_apts.glb`, `arch_palazzo_row.glb`, `arch_burgher_row.glb`, `arch_brick_terrace.glb`, `arch_mansard_row.glb`, `arch_canal_houses.glb`, `arch_stone_houses.glb`, `arch_lisbon_houses.glb`, `arch_hillside_house.glb`
  - Suburban / Industrial: `arch_garden_villa.glb`, `arch_suburb_corner.glb`, `arch_trade_units.glb`, `arch_brick_warehouse.glb`, `arch_cape_warehouse.glb`
- **Mobile Optimization**: High-poly source meshes (>35K tris) were decimated with `meshoptimizer/gltfpack` (`-noq -kn -km -ke`) preserving original node hierarchy, PBR materials, and CC BY 4.0 attribution.


---

## v0.15.0 Audited Ready-Made Systems & Code References (MIT License)

| Repository | Commit / Version | License | Usage in Shadows of Novara v0.15.0 |
| :--- | :--- | :--- | :--- |
| [TheDuckCow/godot-road-generator](https://github.com/TheDuckCow/godot-road-generator) | `7cbefde04e` (Godot 4.4) | MIT | **Architectural Reference** — cross-section ribbon & mitered curb/sidewalk extrusion pattern adapted into `src/world/road_ribbon_builder.gd` (editor plugin rejected for 256-chunk Android runtime). |
| [godotengine/godot-demo-projects (`3d/navigation_mesh_chunks`)](https://github.com/godotengine/godot-demo-projects) | `cae8dc567a` (Godot 4.7) | MIT | **Benchmarked Reference** — compared in Integration Lab against `src/world/sidewalk_nav_graph.gd`; adopted deterministic chunk-border portal stitching pattern. |
| [phalladar/crowd-simulator](https://github.com/phalladar/crowd-simulator) | `ada5d3e2b1` (Godot 4.6 + Jolt) | MIT | **Selectively Integrated** — RVO avoidance & personality compliance weights (`rushed=0.35`, `normal=1.0`, `cautious=1.35`) adapted into `src/world/crowd_rvo_solver.gd`. |
| [ItsAshn/godot-motion-matching](https://github.com/ItsAshn/godot-motion-matching) | `4caa8cd5a7` (Godot 4.7) | MIT | **Selectively Integrated** — `MMIK.two_bone` & `MMFootIK` (`SkeletonModifier3D` ground alignment, pelvis drop, spring-decayed Foot Locking) adapted into `src/player/foot_ik_controller.gd` (`NovaraFootIK`); full motion-matching database rejected to preserve Rocketbox + Vinish rigs. |
| [godotengine/godot-demo-projects (`3d/visibility_ranges`)](https://github.com/godotengine/godot-demo-projects) | `cae8dc567a` (Godot 4.7) | MIT | **Integrated Pattern** — synchronized visibility-range hierarchy & hysteresis margins implemented in `src/world/road_visibility_profile.gd`. |

## v0.16.0 Notes
- No new third-party unlicensed assets added. Created original project `icon.svg` and applied glTF 2.0 header hygiene to existing attributed CC-BY/MIT assets.
