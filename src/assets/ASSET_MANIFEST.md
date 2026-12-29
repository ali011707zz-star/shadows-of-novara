# Shadows of Novara — Asset & License Manifest (`v0.14.0`)

This manifest documents **every external 3D model, texture, audio, font, and geospatial dataset** bundled or derived in `Shadows of Novara`, along with its exact source URL, verified license, size, and integration status.

## License Audit Summary
- **Unlicensed / unverified assets excluded from export**: `src/assets/private_proto/novara_hatch/novara_hatch.glb` has been **replaced** as the starter vehicle in `base_vehicle.tscn` by `vinish_vehicles/electric-luxury-fastback.glb` (`CC BY 4.0`) and explicitly excluded from `export_presets.cfg`.
- **Quaternius Downtown City MegaKit / UAL2 / Kenney City Kit Roads**: Direct non-interactive itch.io downloads require browser session tokens, so they were **not** bundled directly; instead, real **Berlin Mitte OpenStreetMap (`ODbL 1.0`)** building footprints, LoD2 heights, roads, parks, and Spree waterfront geometry are combined with our already-bundled **Poly Haven PBR textures (`CC0`)**, **Gridfall Urban Props (`MIT`)**, **Microsoft Rocketbox (`MIT`)**, and **53 Vinish.dev (`CC BY 4.0`)** vehicles & rigged people.
- **Real-world branding removal**: Zero Berlin commercial trademarks, street names, or real-world logos are used inside the game; the Berlin Mitte urban structure is transformed into the fictional 8-district city of **Novara**.

## 1. Geospatial Urban Layout Dataset
| Asset | Source | License | Size | Usage |
|---|---|---|---|---|
| `src/world/data/chunk_*.json`, `city_manifest.json`, `city_hlod.json` | Derived from OpenStreetMap Overpass API (`Berlin Mitte / Alexanderplatz / Spree`, 2km × 2km bbox `52.512..52.530, 13.395..13.425`) | **ODbL 1.0** (© OpenStreetMap contributors) | ~1.2 MB JSON chunks | 8×8 (256m) streamed Novara road network, building footprints & LoD2 heights, parks, and Spree-inspired Marina waterfront |

## 2. Vinish.dev Vehicles & Rigged Characters (53 GLBs — `CC BY 4.0`)
All `premium-*` vehicles underwent lossless mobile LOD2 extraction (`*_LOD2` ~8k–20k triangles with hinged doors, steering wheel, and separate wheels preserved) to guarantee smooth Android mobile performance and compact APK size.

| Local Path | Pack | Tris | Disk Size | License | Source URL |
|---|---|---:|---:|---|---|
| `src/assets/cc_by/vinish_lowpoly/box-truck-01.glb` | `low-poly-cars` | 1,630 | 102 KB | **CC BY 4.0** | https://models.vinish.dev/low-poly-cars/box-truck-01.glb |
| `src/assets/cc_by/vinish_lowpoly/city-bus-01.glb` | `low-poly-cars` | 2,073 | 122 KB | **CC BY 4.0** | https://models.vinish.dev/low-poly-cars/city-bus-01.glb |
| `src/assets/cc_by/vinish_lowpoly/delivery-van-01.glb` | `low-poly-cars` | 1,540 | 98 KB | **CC BY 4.0** | https://models.vinish.dev/low-poly-cars/delivery-van-01.glb |
| `src/assets/cc_by/vinish_lowpoly/hatchback-01.glb` | `low-poly-cars` | 1,519 | 94 KB | **CC BY 4.0** | https://models.vinish.dev/low-poly-cars/hatchback-01.glb |
| `src/assets/cc_by/vinish_lowpoly/pickup-truck-01.glb` | `low-poly-cars` | 1,650 | 95 KB | **CC BY 4.0** | https://models.vinish.dev/low-poly-cars/pickup-truck-01.glb |
| `src/assets/cc_by/vinish_lowpoly/police-car-01.glb` | `low-poly-cars` | 1,685 | 107 KB | **CC BY 4.0** | https://models.vinish.dev/low-poly-cars/police-car-01.glb |
| `src/assets/cc_by/vinish_lowpoly/race-car-01.glb` | `low-poly-cars` | 1,741 | 104 KB | **CC BY 4.0** | https://models.vinish.dev/low-poly-cars/race-car-01.glb |
| `src/assets/cc_by/vinish_lowpoly/rally-car-01.glb` | `low-poly-cars` | 1,814 | 115 KB | **CC BY 4.0** | https://models.vinish.dev/low-poly-cars/rally-car-01.glb |
| `src/assets/cc_by/vinish_lowpoly/sedan-01.glb` | `low-poly-cars` | 1,587 | 99 KB | **CC BY 4.0** | https://models.vinish.dev/low-poly-cars/sedan-01.glb |
| `src/assets/cc_by/vinish_lowpoly/sports-car-01.glb` | `low-poly-cars` | 1,514 | 97 KB | **CC BY 4.0** | https://models.vinish.dev/low-poly-cars/sports-car-01.glb |
| `src/assets/cc_by/vinish_lowpoly/suv-01.glb` | `low-poly-cars` | 1,734 | 106 KB | **CC BY 4.0** | https://models.vinish.dev/low-poly-cars/suv-01.glb |
| `src/assets/cc_by/vinish_lowpoly/taxi-01.glb` | `low-poly-cars` | 1,749 | 106 KB | **CC BY 4.0** | https://models.vinish.dev/low-poly-cars/taxi-01.glb |
| `src/assets/cc_by/vinish_people/business-man.glb` | `people` | 13,648 | 764 KB | **CC BY 4.0** | https://models.vinish.dev/people/business-man.glb |
| `src/assets/cc_by/vinish_people/business-woman.glb` | `people` | 14,880 | 757 KB | **CC BY 4.0** | https://models.vinish.dev/people/business-woman.glb |
| `src/assets/cc_by/vinish_people/casual-man.glb` | `people` | 13,816 | 869 KB | **CC BY 4.0** | https://models.vinish.dev/people/casual-man.glb |
| `src/assets/cc_by/vinish_people/casual-woman.glb` | `people` | 13,372 | 817 KB | **CC BY 4.0** | https://models.vinish.dev/people/casual-woman.glb |
| `src/assets/cc_by/vinish_people/construction-worker.glb` | `people` | 15,020 | 985 KB | **CC BY 4.0** | https://models.vinish.dev/people/construction-worker.glb |
| `src/assets/cc_by/vinish_people/doctor.glb` | `people` | 15,004 | 852 KB | **CC BY 4.0** | https://models.vinish.dev/people/doctor.glb |
| `src/assets/cc_by/vinish_people/runner-woman.glb` | `people` | 13,944 | 808 KB | **CC BY 4.0** | https://models.vinish.dev/people/runner-woman.glb |
| `src/assets/cc_by/vinish_people/soldier.glb` | `people` | 15,884 | 1.23 MB | **CC BY 4.0** | https://models.vinish.dev/people/soldier.glb |
| `src/assets/cc_by/vinish_vehicles/beach-speedster.glb` | `premium-open-cars` | 7,949 | 1.32 MB | **CC BY 4.0** | https://vinish-characters.pages.dev/premium-open-cars/beach-speedster.glb |
| `src/assets/cc_by/vinish_vehicles/electric-grand-roadster.glb` | `premium-open-cars` | 7,979 | 1.46 MB | **CC BY 4.0** | https://vinish-characters.pages.dev/premium-open-cars/electric-grand-roadster.glb |
| `src/assets/cc_by/vinish_vehicles/fifties-sports-roadster.glb` | `premium-open-cars` | 8,457 | 1.36 MB | **CC BY 4.0** | https://vinish-characters.pages.dev/premium-open-cars/fifties-sports-roadster.glb |
| `src/assets/cc_by/vinish_vehicles/grand-fin-convertible.glb` | `premium-open-cars` | 10,237 | 1.58 MB | **CC BY 4.0** | https://vinish-characters.pages.dev/premium-open-cars/grand-fin-convertible.glb |
| `src/assets/cc_by/vinish_vehicles/modern-luxury-convertible.glb` | `premium-open-cars` | 10,635 | 1.86 MB | **CC BY 4.0** | https://vinish-characters.pages.dev/premium-open-cars/modern-luxury-convertible.glb |
| `src/assets/cc_by/vinish_vehicles/modern-sports-roadster.glb` | `premium-open-cars` | 9,138 | 1.66 MB | **CC BY 4.0** | https://vinish-characters.pages.dev/premium-open-cars/modern-sports-roadster.glb |
| `src/assets/cc_by/vinish_vehicles/riviera-boat-tail-speedster.glb` | `premium-open-cars` | 11,004 | 1.70 MB | **CC BY 4.0** | https://vinish-characters.pages.dev/premium-open-cars/riviera-boat-tail-speedster.glb |
| `src/assets/cc_by/vinish_vehicles/seventies-luxury-convertible.glb` | `premium-open-cars` | 10,776 | 1.79 MB | **CC BY 4.0** | https://vinish-characters.pages.dev/premium-open-cars/seventies-luxury-convertible.glb |
| `src/assets/cc_by/vinish_vehicles/sixties-gt-convertible.glb` | `premium-open-cars` | 9,488 | 1.52 MB | **CC BY 4.0** | https://vinish-characters.pages.dev/premium-open-cars/sixties-gt-convertible.glb |
| `src/assets/cc_by/vinish_vehicles/track-barchetta.glb` | `premium-open-cars` | 8,925 | 1.67 MB | **CC BY 4.0** | https://vinish-characters.pages.dev/premium-open-cars/track-barchetta.glb |
| `src/assets/cc_by/vinish_vehicles/chrome-show-semi.glb` | `premium-vehicles` | 20,738 | 2.92 MB | **CC BY 4.0** | https://vinish-characters.pages.dev/premium-vehicles/chrome-show-semi.glb |
| `src/assets/cc_by/vinish_vehicles/desert-performance-pickup.glb` | `premium-vehicles` | 17,495 | 2.78 MB | **CC BY 4.0** | https://vinish-characters.pages.dev/premium-vehicles/desert-performance-pickup.glb |
| `src/assets/cc_by/vinish_vehicles/electric-luxury-fastback.glb` | `premium-vehicles` | 14,804 | 2.33 MB | **CC BY 4.0** | https://vinish-characters.pages.dev/premium-vehicles/electric-luxury-fastback.glb |
| `src/assets/cc_by/vinish_vehicles/flagship-luxury-saloon.glb` | `premium-vehicles` | 17,370 | 2.75 MB | **CC BY 4.0** | https://vinish-characters.pages.dev/premium-vehicles/flagship-luxury-saloon.glb |
| `src/assets/cc_by/vinish_vehicles/luxury-crew-cab-pickup.glb` | `premium-vehicles` | 16,461 | 2.67 MB | **CC BY 4.0** | https://vinish-characters.pages.dev/premium-vehicles/luxury-crew-cab-pickup.glb |
| `src/assets/cc_by/vinish_vehicles/luxury-suv.glb` | `premium-vehicles` | 17,182 | 2.80 MB | **CC BY 4.0** | https://vinish-characters.pages.dev/premium-vehicles/luxury-suv.glb |
| `src/assets/cc_by/vinish_vehicles/mid-engine-supercar.glb` | `premium-vehicles` | 14,788 | 2.35 MB | **CC BY 4.0** | https://vinish-characters.pages.dev/premium-vehicles/mid-engine-supercar.glb |
| `src/assets/cc_by/vinish_vehicles/v12-grand-tourer.glb` | `premium-vehicles` | 14,580 | 2.36 MB | **CC BY 4.0** | https://vinish-characters.pages.dev/premium-vehicles/v12-grand-tourer.glb |
| `src/assets/cc_by/vinish_vehicles/vip-luxury-van.glb` | `premium-vehicles` | 15,064 | 2.08 MB | **CC BY 4.0** | https://vinish-characters.pages.dev/premium-vehicles/vip-luxury-van.glb |
| `src/assets/cc_by/vinish_vehicles/ambulance-van.glb` | `premium-work-vehicles` | 15,632 | 1.98 MB | **CC BY 4.0** | https://vinish-characters.pages.dev/premium-work-vehicles/ambulance-van.glb |
| `src/assets/cc_by/vinish_vehicles/box-delivery-truck.glb` | `premium-work-vehicles` | 12,043 | 2.03 MB | **CC BY 4.0** | https://vinish-characters.pages.dev/premium-work-vehicles/box-delivery-truck.glb |
| `src/assets/cc_by/vinish_vehicles/camper-van.glb` | `premium-work-vehicles` | 16,691 | 2.13 MB | **CC BY 4.0** | https://vinish-characters.pages.dev/premium-work-vehicles/camper-van.glb |
| `src/assets/cc_by/vinish_vehicles/city-taxi.glb` | `premium-work-vehicles` | 16,766 | 2.45 MB | **CC BY 4.0** | https://vinish-characters.pages.dev/premium-work-vehicles/city-taxi.glb |
| `src/assets/cc_by/vinish_vehicles/fire-engine.glb` | `premium-work-vehicles` | 19,322 | 2.98 MB | **CC BY 4.0** | https://vinish-characters.pages.dev/premium-work-vehicles/fire-engine.glb |
| `src/assets/cc_by/vinish_vehicles/flatbed-tow-truck.glb` | `premium-work-vehicles` | 12,823 | 1.97 MB | **CC BY 4.0** | https://vinish-characters.pages.dev/premium-work-vehicles/flatbed-tow-truck.glb |
| `src/assets/cc_by/vinish_vehicles/food-truck.glb` | `premium-work-vehicles` | 12,654 | 1.73 MB | **CC BY 4.0** | https://vinish-characters.pages.dev/premium-work-vehicles/food-truck.glb |
| `src/assets/cc_by/vinish_vehicles/police-pursuit-saloon.glb` | `premium-work-vehicles` | 16,068 | 2.54 MB | **CC BY 4.0** | https://vinish-characters.pages.dev/premium-work-vehicles/police-pursuit-saloon.glb |
| `src/assets/cc_by/vinish_vehicles/school-bus.glb` | `premium-work-vehicles` | 13,168 | 1.89 MB | **CC BY 4.0** | https://vinish-characters.pages.dev/premium-work-vehicles/school-bus.glb |
| `src/assets/cc_by/vinish_vehicles/tipper-dump-truck.glb` | `premium-work-vehicles` | 18,786 | 2.85 MB | **CC BY 4.0** | https://vinish-characters.pages.dev/premium-work-vehicles/tipper-dump-truck.glb |
| `src/assets/cc_by/vinish_vehicles/boxy-off-roader.glb` | `realistic-cars` | 136,908 | 4.78 MB | **CC BY 4.0** | https://models.vinish.dev/realistic-cars/boxy-off-roader.glb |
| `src/assets/cc_by/vinish_vehicles/hot-hatchback.glb` | `realistic-cars` | 112,208 | 3.81 MB | **CC BY 4.0** | https://models.vinish.dev/realistic-cars/hot-hatchback.glb |
| `src/assets/cc_by/vinish_vehicles/muscle-coupe.glb` | `realistic-cars` | 121,422 | 3.90 MB | **CC BY 4.0** | https://models.vinish.dev/realistic-cars/muscle-coupe.glb |
| `src/assets/cc_by/vinish_vehicles/retro-city-car.glb` | `realistic-cars` | 87,745 | 3.05 MB | **CC BY 4.0** | https://models.vinish.dev/realistic-cars/retro-city-car.glb |

## 3. Previously Bundled Verified Assets (Preserved)
| Asset Directory | Source | License | Usage |
|---|---|---|---|
| `src/assets/mit/rocketbox/` | Microsoft Rocketbox Avatar Library (`Male_Adult_01`) | **MIT** | Playable protagonist & classic citizen archetype |
| `src/assets/cc0/quaternius_ual1/` | Quaternius Universal Animation Library (UAL1) | **CC0 1.0** | Player locomotion animations (retargeted to Rocketbox) |
| `src/assets/cc0/polyhaven_pbr/` & `polyhaven_hdri/` | Poly Haven (`asphalt_02`, `concrete_pavement`, `plaster`, `brown_mud_leaves`, `kloofendal_48d_partly_cloudy_puresky`) | **CC0 1.0** | World PBR materials & HDRI sky |
| `src/assets/mit/gridfall_props/` | Gridfall Urban Props (`streetlamp`, `trafficlight`, `hydrant`, `trashcan`, `pallet`) | **MIT** | Street furniture streamed in chunks |
| `src/assets/cc_by/ovcs_sedan/` | OpenVehicleControlSystem (`sedan.glb`) | **CC BY 4.0** | Classic Novara Sedan variant |
| `src/assets/cc_by/parked_cars/` | Low-poly civic vehicles (`police`, `muscle`, `taxi`) | **CC BY 4.0** | Legacy civic variants |
| `src/assets/oga_audio/` | OpenGameArt SFX (`engine`, `footsteps`, `city_ambience`) | **CC0 / CC BY 3.0** | Vehicle & ambient soundscape |
| `src/assets/fonts/IBMPlexSansArabic-SemiBold.ttf` | IBM Plex Sans Arabic | **SIL OFL 1.1** | Full Arabic RTL UI typography |

## 6. v0.14.0 AAA Mobile Visual Overhaul — 26 Architectural GLBs & Mobile Optimization
- **Added 26 real 3D architectural buildings** (`CC BY 4.0`, `locations.vinish.dev`, ~22.3 MB total) in `src/assets/cc_by/mega_buildings/arch_*.glb`, raising total real 3D architectural placements across the 4x4 km map from **122 -> 510** with a 90m anti-repetition spacing solver and a 12-building Hero Reference Street around Salim's Garage.
- **Full 1K Poly Haven PBR (`CC0`) binding**: Albedo + Normal + Roughness bound across road asphalt (`asphalt_02`), sidewalks (`hexagonal_concrete_paving`), curbs (`concrete_floor_02`), modular walls (`red_brick_03`, `beige_wall_001`, `painted_plaster_wall`, `concrete_floor_worn_001`, `metal_plate`), parks (`leafy_grass`), and biome zones.
- **Mobile APK Optimization**: Removed unused legacy `parked_cars/police.*` and `parked_cars/taxi.*` and optimized 36 high-poly GLBs (>35K tris) via `gltfpack -noq -kn -km -ke`, reducing those 36 files from **202.8 MB -> 45.0 MB (`-157.8 MB` saved)** while keeping mobile triangle budgets lean (~18K–26K tris/vehicle).
- **Texture Import Compression (`project.godot [importer_defaults]`)**: Switched all 2,357 textures from uncompressed lossless (`compress/mode=0`, 367.88 MB `.ctex`) to Lossy WebP (`compress/mode=1`, `lossy_quality=0.78`, `mipmaps/generate=true`, `size_limit=1024`), reducing `.godot/imported/` from **440 MB -> 129 MB (`-311 MB`)**.


---

## v0.15.0 Texture Quality Tiers & Asset Cleanup
- **Smart VRAM Texture Quality Tiers** (`tools/apply_texture_tiers.py` + `project.godot [importer_defaults]`):
  - **Tier 1 — Hero PBR (`1024px`, VRAM ETC2/ASTC `compress/mode=2`, 4x Anisotropic Filtering)**: `asphalt_02`, `hexagonal_concrete_paving`, `concrete_floor_02`, `concrete_floor_worn_001`, `brick_wall_001`, `plaster_grey_04`, `metal_plate` (15 maps).
  - **Tier 2 — Secondary / Props / Distant (`512px`, VRAM ETC2/ASTC `compress/mode=2`)**: all secondary buildings, props, trees, and background vehicle textures, keeping Android startup static RAM `~284 MB` (well below `360 MB` OOM guardrail).
- **Asset Repair**: Cleaned 18 broken `Lights_*` animation channels from `src/assets/cc_by/mega_landmarks/fairground_ferris.glb` eliminating Godot `--import` `Node not found` errors.

## v0.16.0 Asset Hygiene & Project Assets
- `icon.svg` — Original vector application icon created for Shadows of Novara (`Project Original`).
- `src/assets/cc_by/mega_landmarks/fairground_ferris.glb` — Sanitized broken animation node paths (`Ferris_Wheel/Body/Wheel`, `Cabin_1..12`) while preserving full 3D Ferris Wheel geometry/PBR materials.
- 118 CC-BY/MIT `.glb` files — Added standard glTF 2.0 `"scene": 0` header field to eliminate Godot 4.7 load-time scene warnings (zero geometry/license changes).
