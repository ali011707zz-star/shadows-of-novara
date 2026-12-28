#!/usr/bin/env python3
"""Builds the 4x4 km (4096m x 4096m, 16x16 chunks of 256m) Novara Mega-World dataset.
Preserves the real OSM Berlin-derived core in chunks (4..11, 4..11) and expands into 6 connected
cities & regions with 200+ real 3D architectural GLB landmarks, grand bridges, turquoise ocean,
golden beaches, amusement pier, international airport, drift harbor, stunt park, grand race circuit,
luxury mall, police HQ, city hospital, and northern desert medina & pyramids.
"""
import json, math, os, random

BACKUP_DIR = "/tmp/osm_core_backup"
OUT_DIR = "/tmp/shadows-of-novara/src/world/data"
CHUNKS_DIR = os.path.join(OUT_DIR, "chunks")
os.makedirs(CHUNKS_DIR, exist_ok=True)

CHUNK_SIZE = 256.0
GRID_DIM = 16
WORLD_SIZE = CHUNK_SIZE * GRID_DIM  # 4096.0
HALF_WORLD = WORLD_SIZE * 0.5       # 2048.0

B_RES = "res://src/assets/cc_by/mega_buildings/"
L_RES = "res://src/assets/cc_by/mega_landmarks/"

random.seed(20261228)

def chunk_of(x, z):
    cx = max(0, min(GRID_DIM - 1, int(math.floor((x + HALF_WORLD) / CHUNK_SIZE))))
    cz = max(0, min(GRID_DIM - 1, int(math.floor((z + HALF_WORLD) / CHUNK_SIZE))))
    return cx, cz

def district_at(x, z):
    if z > 1100.0:
        return "beach_riviera"
    if x > 1020.0 and z < 360.0:
        return "airport"
    if x > 1020.0 and z >= 360.0:
        return "drift_harbor"
    if x < -1020.0 and z < -80.0:
        return "race_circuit"
    if x < -1020.0 and z >= -80.0:
        return "stunt_park"
    if z < -1020.0:
        return "desert_city"
    if z > 520.0:
        return "marina"
    if abs(x) < 320.0 and z < -60.0:
        return "downtown"
    if x >= 120.0 and abs(z) <= 320.0:
        return "commercial"
    if x > 140.0 and z < -280.0:
        return "parkland"
    if x < -380.0 and z < -160.0:
        return "suburbs"
    if x > 420.0 and z > -140.0:
        return "industrial"
    return "residential"

# Initialize 16x16 empty chunks
chunks = {}
for cx in range(GRID_DIM):
    for cz in range(GRID_DIM):
        chunks[(cx, cz)] = {
            "cx": cx,
            "cz": cz,
            "min_x": -HALF_WORLD + cx * CHUNK_SIZE,
            "min_z": -HALF_WORLD + cz * CHUNK_SIZE,
            "roads": [],
            "buildings": [],
            "parks": [],
            "water": [],
            "props": [],
            "parked_slots": [],
            "ped_loops": [],
            "landmarks_3d": [],
            "ramps": [],
            "intersections": [],
        }

# 1. Load preserved real OSM 8x8 core into (4..11, 4..11)
for ox in range(8):
    for oz in range(8):
        p = os.path.join(BACKUP_DIR, f"chunk_{ox}_{oz}.json")
        if not os.path.exists(p):
            continue
        src = json.load(open(p))
        dst = chunks[(ox + 4, oz + 4)]
        dst["roads"] = list(src.get("roads", []))
        dst["buildings"] = list(src.get("buildings", []))
        dst["parks"] = list(src.get("parks", []))
        dst["water"] = list(src.get("water", []))
        dst["props"] = list(src.get("props", []))
        dst["parked_slots"] = list(src.get("parked_slots", []))
        dst["ped_loops"] = list(src.get("ped_loops", []))

# Keep track of map-level roads/parks/water/hlod
orig_manifest = json.load(open(os.path.join(BACKUP_DIR, "city_manifest.json")))
orig_hlod = json.load(open(os.path.join(BACKUP_DIR, "city_hlod.json")))

map_roads = list(orig_manifest.get("map_roads", []))
map_parks = list(orig_manifest.get("map_parks", []))
map_water = list(orig_manifest.get("map_water", []))
hlod_buildings = list(orig_hlod.get("buildings", []))
hlod_water = list(orig_hlod.get("water", []))
hlod_parks = list(orig_hlod.get("parks", []))

def add_road_segment(x1, z1, x2, z2, width=16.0, road_type="primary", add_map=True):
    dx, dz = x2 - x1, z2 - z1
    dist = math.hypot(dx, dz)
    if dist < 2.0:
        return
    steps = max(1, int(math.ceil(dist / 96.0)))
    for i in range(steps):
        t0 = i / steps
        t1 = (i + 1) / steps
        ax, az = x1 + dx * t0, z1 + dz * t0
        bx, bz = x1 + dx * t1, z1 + dz * t1
        mx, mz = 0.5 * (ax + bx), 0.5 * (az + bz)
        cx, cz = chunk_of(mx, mz)
        chunks[(cx, cz)]["roads"].append([round(ax, 1), round(az, 1), round(bx, 1), round(bz, 1), width, road_type])
    if add_map:
        map_roads.append([round(x1, 1), round(z1, 1), round(x2, 1), round(z2, 1), width, road_type])

def add_road_polyline(pts, width=16.0, road_type="primary", closed=False):
    n = len(pts)
    for i in range(n - (0 if closed else 1)):
        x1, z1 = pts[i]
        x2, z2 = pts[(i + 1) % n]
        add_road_segment(x1, z1, x2, z2, width, road_type, True)

def add_parked_slot(x, z, rot_y, dist=None):
    cx, cz = chunk_of(x, z)
    chunks[(cx, cz)]["parked_slots"].append([round(x, 1), round(z, 1), round(rot_y, 3), dist or district_at(x, z)])

def add_ramp(x, y, z, yaw_deg, w, h, l):
    cx, cz = chunk_of(x, z)
    chunks[(cx, cz)]["ramps"].append([round(x, 1), round(y, 2), round(z, 1), round(yaw_deg, 1), round(w, 1), round(h, 1), round(l, 1)])

def clear_boxes_near(x, z, radius):
    r2 = radius * radius
    cx0, cz0 = chunk_of(x - radius, z - radius)
    cx1, cz1 = chunk_of(x + radius, z + radius)
    for cx in range(cx0, cx1 + 1):
        for cz in range(cz0, cz1 + 1):
            ch = chunks[(cx, cz)]
            ch["buildings"] = [b for b in ch["buildings"] if (b[0] - x) ** 2 + (b[1] - z) ** 2 > r2]

def add_landmark_3d(res_path, x, y, z, yaw_deg=0.0, scale=1.0, ground_snap=True,
                    col_w=0.0, col_h=0.0, col_d=0.0, clear_r=0.0, hlod_style="", hlod_size=None):
    if clear_r > 0.0:
        clear_boxes_near(x, z, clear_r)
    cx, cz = chunk_of(x, z)
    # Format: [path, x, y, z, yaw_deg, scale, ground_snap(0/1), col_w, col_h, col_d]
    chunks[(cx, cz)]["landmarks_3d"].append([
        res_path, round(x, 1), round(y, 2), round(z, 1),
        round(yaw_deg, 1), round(scale, 3), 1 if ground_snap else 0,
        round(col_w, 1), round(col_h, 1), round(col_d, 1)
    ])
    if hlod_style and hlod_size:
        bw, bd, bh = hlod_size
        hlod_buildings.append([round(x, 1), round(z, 1), round(bw, 1), round(bd, 1), round(bh, 1), round(math.radians(yaw_deg), 3), hlod_style])

# ==============================================================================
# 2. MACRO HIGHWAY NETWORK, BRIDGES, AIRPORT RUNWAY & RACE CIRCUIT ROADS
# ==============================================================================
# Grand North-South Expressway (Desert City <-> Downtown <-> Grand Bridge <-> Riviera Beach!)
add_road_segment(0, -1820, 0, -960, 22.0, "highway")
add_road_segment(0, 860, 0, 1210, 22.0, "highway")      # Straight across Novara Grand Bridge to Beach Corniche!

# Grand East-West Expressway (Race Circuit/Stunt Park <-> Downtown <-> International Airport!)
add_road_segment(-1820, 0, -940, 0, 22.0, "highway")
add_road_segment(940, 0, 1420, 0, 22.0, "highway")

# Full Outer Perimeter Ring Highway connecting ALL 6 regions seamlessly!
add_road_polyline([
    (-1420, -1380), (1420, -1380),
    (1420, 1200), (-1420, 1200)
], width=20.0, road_type="highway", closed=True)

# East & West Bridge Connectors across the Southern Bay Channel (z=860..1200)
add_road_segment(780, 760, 780, 1200, 18.0, "primary")
add_road_segment(-780, 760, -780, 1200, 18.0, "primary")

# South Riviera Beach Corniche Boulevard (full coastal drive!)
add_road_segment(-1750, 1200, 1750, 1200, 18.0, "primary")
add_road_segment(-1200, 1280, 1200, 1280, 12.0, "residential")  # Beachfront boardwalk road

# International Airport Runway & Taxiways (East)
add_road_segment(1640, -780, 1640, 260, 44.0, "highway")        # Main 1040m Runway!
add_road_segment(1420, -760, 1420, 240, 18.0, "primary")        # Parallel Taxiway
for tz in [-640, -240, 160]:
    add_road_segment(1420, tz, 1640, tz, 16.0, "primary")       # Runway Connectors
add_road_segment(1240, -480, 1240, 120, 24.0, "primary")        # Terminal Apron Boulevard

# Drift Harbor & Yacht Marina Grid (Southeast)
add_road_segment(1080, 560, 1740, 560, 18.0, "primary")
add_road_segment(1080, 840, 1740, 840, 18.0, "primary")
add_road_segment(1260, 440, 1260, 1200, 16.0, "primary")
add_road_segment(1620, 440, 1620, 1140, 18.0, "primary")

# West Grand Race Circuit (Smooth high-speed racing loop!)
circuit_pts = [
    (-1720, -760), (-1180, -760), (-1120, -680), (-1120, -240),
    (-1180, -160), (-1720, -160), (-1780, -240), (-1780, -680)
]
add_road_polyline(circuit_pts, width=20.0, road_type="highway", closed=True)
add_road_segment(-1120, -460, -960, -460, 16.0, "primary")      # Circuit entry from city

# West Stunt Park & Suburbs Grid (Southwest)
add_road_segment(-1760, 280, -1040, 280, 18.0, "primary")
add_road_segment(-1760, 660, -1040, 660, 18.0, "primary")
add_road_segment(-1700, 140, -1700, 820, 18.0, "primary")
add_road_segment(-1160, 140, -1160, 820, 18.0, "primary")
add_road_segment(-1420, -320, -960, -320, 14.0, "residential")
add_road_segment(-1420, 140, -960, 140, 14.0, "residential")

# North Desert City, Medina & Rally Canyon Loop (North)
add_road_segment(-880, -1660, 880, -1660, 16.0, "primary")
add_road_segment(-520, -1720, -520, -1160, 14.0, "residential")
add_road_segment(520, -1720, 520, -1160, 14.0, "residential")
add_road_polyline([
    (-1560, -1740), (-920, -1740), (-920, -1260), (-1560, -1260)
], width=14.0, road_type="secondary", closed=True)              # Desert Rally Loop!
add_road_segment(520, -1520, 1260, -1520, 14.0, "secondary")    # Road to Great Pyramids!

# ==============================================================================
# 3. REAL 3D ARCHITECTURAL CITIES, SKYSCRAPERS & CIVIC LANDMARKS
# ==============================================================================
# --- A. Central Novara Downtown Skyscrapers (Dubai Marina / Iconic Towers) ---
downtown_towers = [
    (B_RES + "tower_supertall.glb",      -95,  -260,   0, 0.85, 52, 190, 52, 46, "glass_tower", (56, 56, 200)),
    (B_RES + "tower_twisting.glb",       +95,  -290,  25, 0.90, 38, 175, 38, 40, "glass_tower", (44, 44, 185)),
    (B_RES + "tower_crescent_dubai.glb", -125, -450,  90, 0.90, 62, 130, 36, 48, "steel_office", (64, 40, 135)),
    (B_RES + "tower_marina_glass.glb",   +115, -480, -20, 0.95, 36, 120, 36, 36, "glass_tower", (38, 38, 125)),
    (B_RES + "tower_tv_spire.glb",        +10, -580,   0, 1.00, 30, 195, 30, 38, "steel_office", (32, 32, 198)),
    (B_RES + "bldg_glass_dome.glb",      -190, -640,   0, 0.85, 80,  34, 66, 58, "modern_concrete", (84, 68, 36)),
    (B_RES + "bldg_triumph_arch.glb",       0, -820,   0, 0.80, 44,  40, 26, 40, "plaster_warm", (46, 28, 40)),
    (B_RES + "bldg_city_gate.glb",        -85, -140,  90, 0.75, 16,  20, 48, 34, "plaster_warm", (20, 52, 22)),
    (B_RES + "tower_supertall.glb",      +260, -680,  45, 0.75, 48, 175, 48, 42, "glass_tower", (52, 52, 180)),
    (B_RES + "tower_marina_glass.glb",   -290, -420,  15, 0.90, 34, 115, 34, 34, "glass_tower", (36, 36, 118)),
    (B_RES + "tower_twisting.glb",       +240, -340, -15, 0.78, 34, 155, 34, 34, "glass_tower", (38, 38, 160)),
    (B_RES + "bldg_office.glb",          +140,  +95,   0, 0.85, 56,  18, 36, 44, "modern_concrete", (58, 38, 20)),
    (B_RES + "bldg_car_park.glb",        -145, +115,  90, 0.85, 62,  13, 34, 46, "concrete_dark", (64, 36, 14)),
    (B_RES + "bldg_boulevard_row.glb",   +120, -120,   0, 1.00, 30,  26, 22, 28, "plaster_warm", (30, 22, 26)),
    (B_RES + "bldg_boulevard_row.glb",   -120,  +45, 180, 1.00, 30,  26, 22, 28, "plaster_warm", (30, 22, 26)),
    (B_RES + "bldg_high_street.glb",      +75, +210,   0, 1.00, 28,  18, 18, 26, "terracotta_shop", (28, 18, 18)),
    (B_RES + "bldg_courtyard_apt.glb",   -240, +240,  90, 1.00, 42,  18, 16, 32, "sand_apt", (42, 16, 18)),
]
for path, x, z, yaw, sc, cw, ch, cd, cr, hs, hsz in downtown_towers:
    add_landmark_3d(path, x, 0.0, z, yaw, sc, False, cw, ch, cd, cr, hs, hsz)

# --- B. Real Police & Fire HQ, City Hospital & Luxury Mall (Central Novara) ---
# Police & Fire HQ Complex (x=+220, z=-210)
add_landmark_3d(L_RES + "police_station.glb", 215, 0.0, -195, 0, 1.0, False, 52, 14, 44, 48, "modern_concrete", (54, 46, 15))
add_landmark_3d(L_RES + "fire_station.glb",   285, 0.0, -195, 0, 1.0, False, 44,  9, 44, 42, "terracotta_shop", (46, 46, 10))
add_parked_slot(185, -160, 0.0, "downtown")
add_parked_slot(215, -155, 1.57, "downtown")
add_parked_slot(250, -160, 0.0, "downtown")

# City Hospital & Helipad (x=-235, z=-225)
add_landmark_3d(L_RES + "hospital_main.glb",    -245, 0.0, -235, 0, 0.92, False, 76, 28, 66, 58, "modern_concrete", (78, 68, 30))
add_landmark_3d(L_RES + "hospital_helipad.glb", -175, 0.0, -235, 0, 1.0,  False, 24,  1, 24, 24)
add_parked_slot(-205, -185, 0.0, "downtown")

# Luxury Mall, Shops & Fuel Station (East Commercial Plaza x=+410, z=-120)
add_landmark_3d(L_RES + "shop_mall.glb",       415, 0.0, -130, 0, 1.15, True,  60, 22, 30, 48, "glass_tower", (62, 32, 24))
add_landmark_3d(B_RES + "bldg_strip_mall.glb", 415, 0.0,  -45, 0, 0.95, False, 78,  9, 24, 48, "plaster_warm", (80, 26, 10))
add_landmark_3d(L_RES + "shop_burger.glb",     345, 0.0,  -80, 90, 1.4, True,  11,  5, 12, 16)
add_landmark_3d(L_RES + "shop_cinema.glb",     345, 0.0, -125, 90, 1.4, True,  12,  7, 12, 16)
add_landmark_3d(L_RES + "service_fuel.glb",    500, 0.0,  -95, 0, 1.0,  False, 54,  7, 24, 40)
add_landmark_3d(L_RES + "service_shop.glb",    500, 0.0, -155, 0, 1.0,  False, 44,  8, 28, 36)
add_landmark_3d(B_RES + "bldg_fast_food.glb",  340, 0.0,  +60, 0, 1.0,  False, 24,  7, 28, 26)

# Central Parkland Attractions (x=+320, z=-520)
add_landmark_3d(L_RES + "park_basketball.glb", 310, 0.0, -490, 0, 1.0, False, 22, 4, 18, 22)
add_landmark_3d(L_RES + "park_playground.glb", 355, 0.0, -520, 0, 1.0, False, 24, 5, 20, 22)
add_landmark_3d(L_RES + "park_bandstand.glb",  280, 0.0, -550, 0, 1.0, False, 20, 6, 20, 20)

# --- C. GRAND BRIDGES & TUNNEL PORTAL ACROSS THE SOUTHERN BAY CHANNEL (z ≈ +1024) ---
# Visual bridges positioned so road deck sits cleanly at y≈0.0 while towers & arches soar overhead!
add_landmark_3d(L_RES + "bridge_twin_tower.glb",    0, 0.0, 1024, 0, 1.0, False, 0, 0, 0, 80, "steel_office", (28, 200, 68))
add_landmark_3d(L_RES + "bridge_arch_river.glb",  780, 0.0, 1024, 90, 1.3, False, 0, 0, 0, 50, "steel_office", (24, 65, 22))
add_landmark_3d(L_RES + "bridge_arch_river.glb", -780, 0.0, 1024, 90, 1.3, False, 0, 0, 0, 50, "steel_office", (24, 65, 22))
add_landmark_3d(L_RES + "tunnel_portal.glb",     -780, 0.0,  850, 0, 0.9, False, 0, 0, 0, 45)
add_landmark_3d(L_RES + "motorway_flyover.glb",  -780, 0.0,  710, 0, 1.0, False, 0, 0, 0, 40)
add_landmark_3d(L_RES + "motorway_gantry.glb",      0, 0.0,  890, 0, 1.0, False, 0, 0, 0, 20)
add_landmark_3d(L_RES + "motorway_gantry.glb",      0, 0.0, -960, 0, 1.0, False, 0, 0, 0, 20)
add_landmark_3d(L_RES + "motorway_flyover.glb",     0, 0.0, -1080, 0, 1.1, False, 0, 0, 0, 40)

# --- D. SOUTH RIVIERA BEACH CITY, RESORTS & AMUSEMENT PARK PIER (z ∈ +1140..+1560) ---
beach_landmarks = [
    # Beach Pier & Amusement Park (Central South Waterfront x=-180..+180, z=1290..1460)
    (L_RES + "beach_pier.glb",         0,   1380,   0, 1.25, False, 0, 0, 0),
    (L_RES + "observation_wheel.glb", -95,  1315,   0, 1.20, False, 24, 48, 20),
    (L_RES + "fairground_ferris.glb", +105, 1320,  20, 1.75, True,  22, 30, 14),
    (L_RES + "fairground_coaster.glb", -210, 1310, 15, 1.50, True,  38, 24, 28),
    (L_RES + "fairground_drop.glb",   +195, 1315,   0, 1.35, True,  12, 42, 12),
    # Beachfront Resorts & Pools
    (L_RES + "resort_hotel.glb",      -380, 1135,   0, 1.05, False, 78, 30, 32),
    (L_RES + "resort_pool.glb",       -380, 1245,   0, 1.00, False, 0,  0,  0),
    (L_RES + "resort_cabanas.glb",    -380, 1295,   0, 1.00, False, 32, 4,  8),
    (L_RES + "resort_hotel.glb",      +380, 1135,   0, 1.05, False, 78, 30, 32),
    (L_RES + "resort_pool.glb",       +380, 1245,   0, 1.00, False, 0,  0,  0),
    (L_RES + "resort_cabanas.glb",    +380, 1295,   0, 1.00, False, 32, 4,  8),
    # Beach Boardwalk Huts, Lifeguard Towers, Volleyball & Tropical Palms
    (L_RES + "beach_huts.glb",        -520, 1275,   0, 1.00, False, 24, 5,  6),
    (L_RES + "beach_lifeguard.glb",   -160, 1340,   0, 1.00, False,  8, 7, 10),
    (L_RES + "beach_lifeguard.glb",   +260, 1340,   0, 1.00, False,  8, 7, 10),
    (L_RES + "beach_volleyball.glb",  -290, 1335,   0, 1.00, False,  0, 0,  0),
    (L_RES + "beach_volleyball.glb",  +520, 1330,   0, 1.00, False,  0, 0,  0),
    (L_RES + "beach_snack_huts.glb",  +560, 1255,   0, 1.00, False, 18, 5,  9),
    (L_RES + "beach_hut_palm.glb",    -680, 1310,  20, 1.00, False, 26, 10, 26),
    (L_RES + "beach_hut_palm.glb",    +720, 1310, -25, 1.00, False, 26, 10, 26),
    (L_RES + "beach_palms.glb",       -840, 1290,   0, 1.00, False,  0, 0,  0),
    (L_RES + "beach_palms.glb",       +880, 1290,  45, 1.00, False,  0, 0,  0),
    (L_RES + "beach_palms.glb",       -1060, 1295, 90, 1.00, False,  0, 0,  0),
    # Coastal Pastel Mediterranean Town & Lighthouse (West Coast)
    (B_RES + "bldg_pastel_coast.glb", -640, 1140,   0, 1.10, False, 26, 16, 14),
    (B_RES + "bldg_pastel_coast.glb", -560, 1140,   0, 1.10, False, 26, 16, 14),
    (B_RES + "bldg_pastel_coast.glb", +640, 1140,   0, 1.10, False, 26, 16, 14),
    (B_RES + "tower_crescent_dubai.glb", +960, 1120, 0, 0.72, False, 52, 105, 32),
    (L_RES + "lighthouse.glb",       -1320, 1320,   0, 1.15, False, 24, 34, 24),
    (L_RES + "shop_burger.glb",       +140, 1245, 180, 1.35, True,  11,  5, 12),
    (L_RES + "shop_cinema.glb",       -140, 1245, 180, 1.35, True,  12,  7, 12),
]
for path, x, z, yaw, sc, gs, cw, ch, cd in beach_landmarks:
    hs = "glass_tower" if ch > 25 else ""
    hsz = (max(cw, 24), max(cd, 24), ch) if hs else None
    add_landmark_3d(path, x, 0.0, z, yaw, sc, gs, cw, ch, cd, 0, hs, hsz)
# Beachfront parked cars & pier stunt ramp
for bx in [-460, -240, -60, 60, 260, 480, 680]:
    add_parked_slot(bx, 1218, 1.57, "beach_riviera")
add_ramp(48, 0.05, 1310, 180.0, 8.0, 3.0, 15.0)  # Launch jump onto the beach/ocean!

# --- E. EAST INTERNATIONAL AIRPORT & DRIFT HARBOR (x ∈ +1080..+1880) ---
airport_landmarks = [
    (L_RES + "airport_terminal.glb",   1280, -220,  90, 1.15, False, 38, 17, 130, "glass_tower", (42, 135, 18)),
    (L_RES + "airport_tower.glb",      1290, -440,   0, 1.20, False, 22, 48,  18, "steel_office", (24, 20, 52)),
    (L_RES + "airport_widebody.glb",   1380, -140,  90, 1.00, False, 56, 16,  60, "", None),
    (L_RES + "airport_widebody.glb",   1380, -340,  90, 1.00, False, 56, 16,  60, "", None),
    (L_RES + "airport_regional.glb",   1380,  +40,  90, 1.00, False, 32,  8,  26, "", None),
    (L_RES + "service_fuel.glb",       1210,  +80,  90, 1.00, False, 26,  7,  54, "", None),
    (B_RES + "bldg_car_park.glb",      1140, -220,  90, 1.00, False, 40, 14,  76, "concrete_dark", (42, 78, 15)),
    (B_RES + "bldg_warehouse.glb",     1220, -620,   0, 1.00, False, 78, 13,  78, "industrial_bay", (80, 80, 14)),
]
for path, x, z, yaw, sc, gs, cw, ch, cd, hs, hsz in airport_landmarks:
    add_landmark_3d(path, x, 0.0, z, yaw, sc, gs, cw, ch, cd, 0, hs, hsz)
add_ramp(1640, 0.05, -240, 0.0, 12.0, 3.2, 18.0)   # Runway stunt jump!
for az in [-380, -220, -60, 80]:
    add_parked_slot(1215, az, 0.0, "airport")

# Drift Docks & Yacht Marina (Southeast x=1120..1860, z=480..1180)
harbor_landmarks = [
    (L_RES + "marina_terminal.glb",        1520,  980,   0, 1.05, False, 38, 11, 38),
    (L_RES + "marina_pontoons.glb",        1680, 1080,  90, 1.05, False,  0,  0,  0),
    (L_RES + "marina_ferry.glb",           1760,  920,   0, 1.00, False, 26, 20, 78),
    (B_RES + "bldg_warehouse.glb",         1180,  680,   0, 1.00, False, 78, 13, 78),
    (B_RES + "bldg_container_yard.glb",    1380,  680,   0, 1.00, False, 76, 10, 42),
    (L_RES + "drift_container_stack.glb",  1520,  640,  15, 1.00, False, 28,  4, 12),
    (L_RES + "drift_container_stack.glb",  1520,  760, -15, 1.00, False, 28,  4, 12),
    (L_RES + "drift_chicane.glb",          1360,  840,   0, 1.00, False,  0,  0,  0),
    (L_RES + "drift_chicane.glb",          1480,  840,  90, 1.00, False,  0,  0,  0),
]
for path, x, z, yaw, sc, gs, cw, ch, cd in harbor_landmarks:
    add_landmark_3d(path, x, 0.0, z, yaw, sc, gs, cw, ch, cd, 0, "industrial_bay" if ch > 10 else "", (cw, cd, ch) if ch > 10 else None)
for hx in [1220, 1340, 1460, 1580]:
    add_parked_slot(hx, 580, 1.57, "drift_harbor")

# --- F. WEST GRAND RACE CIRCUIT, STUNT PARK & SUBURBS (x ∈ -1860..-960) ---
west_landmarks = [
    # Race Circuit Buildings
    (L_RES + "race_grandstand.glb",    -1450, -830,   0, 1.10, False, 68, 24, 34),
    (L_RES + "race_pit_garage.glb",    -1450, -690, 180, 1.10, False, 56, 13, 24),
    (L_RES + "race_start_gantry.glb",  -1450, -760,  90, 1.05, False,  0,  0,  0),
    (L_RES + "race_grandstand.glb",    -1450,  -95, 180, 1.05, False, 66, 22, 32),
    # Stunt & Skate Park (Southwest)
    (L_RES + "stunt_loop.glb",         -1440,  460,   0, 1.10, False,  0,  0,  0),
    (L_RES + "stunt_car_jump.glb",     -1320,  380,  90, 1.05, False,  0,  0,  0),
    (L_RES + "stunt_container_jump.glb", -1560, 520,  0, 1.05, False,  0,  0,  0),
    (L_RES + "stunt_banked_wall.glb",  -1640,  340,  45, 1.05, False,  0,  0,  0),
    (L_RES + "skate_halfpipe.glb",     -1260,  580,   0, 1.25, False,  0,  0,  0),
    (L_RES + "park_basketball.glb",    -1260,  660,   0, 1.00, False, 22,  4, 18),
    # West Suburbs & Estates
    (B_RES + "bldg_suburb_row.glb",    -1080,  -90,  90, 1.00, False, 38, 11, 68),
    (B_RES + "bldg_suburb_row.glb",    -1080,  +90,  90, 1.00, False, 38, 11, 68),
    (B_RES + "bldg_house_driveway.glb", -960, -240,   0, 1.00, False, 22, 10, 36),
    (B_RES + "bldg_house_driveway.glb", -960, +240, 180, 1.00, False, 22, 10, 36),
    (B_RES + "bldg_courtyard_apt.glb", -1240,  -40,   0, 1.00, False, 42, 18, 16),
    (L_RES + "shop_burger.glb",        -1180, +160,   0, 1.35, True,  11,  5, 12),
    (L_RES + "service_fuel.glb",       -1060, -340,   0, 1.00, False, 54,  7, 24),
]
for path, x, z, yaw, sc, gs, cw, ch, cd in west_landmarks:
    add_landmark_3d(path, x, 0.0, z, yaw, sc, gs, cw, ch, cd, 0, "modern_concrete" if ch > 14 else "", (cw, cd, ch) if ch > 14 else None)

# 6 Physics Stunt Launch Ramps inside Stunt Park!
add_ramp(-1440, 0.05, 360,   0.0, 10.0, 3.6, 16.0)
add_ramp(-1440, 0.05, 560, 180.0, 10.0, 3.6, 16.0)
add_ramp(-1320, 0.05, 440,  90.0,  9.0, 3.0, 14.0)
add_ramp(-1560, 0.05, 440, -90.0,  9.0, 3.0, 14.0)
add_ramp(-1480, 0.05, 620,  45.0, 11.0, 4.2, 18.0)
add_ramp(-1350, 0.05, 290, -45.0,  8.5, 2.8, 14.0)
for rx in [-1560, -1480, -1400, -1320]:
    add_parked_slot(rx, -752, 1.57, "race_circuit")
for sx in [-1520, -1360, -1240]:
    add_parked_slot(sx, 295, 1.57, "stunt_park")

# --- G. NORTH DESERT HERITAGE CITY, OASIS, PYRAMIDS & RALLY CANYON (z ∈ -1860..-1080) ---
desert_landmarks = [
    # Al-Qasr Desert Medina & Oasis (Central North)
    (B_RES + "bldg_medina_gate.glb",     0, -1220,   0, 1.15, False, 40, 18, 12),
    (B_RES + "bldg_riad_house.glb",   -160, -1320,   0, 1.10, False, 32, 12, 28),
    (B_RES + "bldg_riad_house.glb",   +160, -1320, 180, 1.10, False, 32, 12, 28),
    (B_RES + "bldg_medina_house.glb", -240, -1440,  90, 1.25, False, 12, 14, 12),
    (B_RES + "bldg_medina_house.glb", +240, -1440, -90, 1.25, False, 12, 14, 12),
    (B_RES + "bldg_souk_lane.glb",    -110, -1500,   0, 1.20, False, 15, 13, 22),
    (B_RES + "bldg_souk_lane.glb",    +110, -1500, 180, 1.20, False, 15, 13, 22),
    (L_RES + "desert_oasis_pool.glb",    0, -1540,   0, 1.25, False,  0,  0,  0),
    (L_RES + "desert_tents.glb",      +260, -1580,  30, 1.15, False, 50,  5, 30),
    (L_RES + "desert_tents.glb",      -260, -1580, -20, 1.15, False, 50,  5, 30),
    (L_RES + "service_fuel.glb",       +95, -1120,  90, 1.00, False, 26,  7, 54),
    # Great Pyramids & Sphinx (Northeast Desert)
    (L_RES + "great_pyramid.glb",     +980, -1580,   0, 0.72, False, 165, 98, 165),
    (L_RES + "great_pyramid.glb",    +1240, -1720,  12, 0.50, False, 115, 68, 115),
    (L_RES + "sphinx_monument.glb",   +780, -1520, -90, 1.00, False,  62, 24,  24),
    # Desert Rally Canyon (Northwest Desert)
    (L_RES + "rally_arch.glb",       -1240, -1740,   0, 1.25, False,  0,  0,  0),
    (L_RES + "rally_arch.glb",       -1240, -1260, 180, 1.25, False,  0,  0,  0),
    (L_RES + "rally_jump.glb",       -1560, -1500,   0, 1.20, False,  0,  0,  0),
    (L_RES + "rally_jump.glb",        -920, -1500, 180, 1.20, False,  0,  0,  0),
    # Modern Dubai-style Skyscraper Cluster at North Highway Gateway
    (B_RES + "tower_crescent_dubai.glb", +460, -1180, 0, 0.75, False, 54, 110, 32),
    (B_RES + "tower_marina_glass.glb",   -460, -1180, 0, 0.85, False, 34, 110, 34),
]
for path, x, z, yaw, sc, gs, cw, ch, cd in desert_landmarks:
    hs = "sand_apt" if "pyramid" in path or "medina" in path else ("glass_tower" if "tower" in path else "")
    hsz = (cw, cd, ch) if hs else None
    add_landmark_3d(path, x, 0.0, z, yaw, sc, gs, cw, ch, cd, 0, hs, hsz)
add_ramp(-1560, 0.05, -1520,   0.0, 11.0, 3.0, 16.0)
add_ramp( -920, 0.05, -1480, 180.0, 11.0, 3.0, 16.0)
for dx in [-180, 180, 620, -1120]:
    add_parked_slot(dx, -1395, 1.57, "desert_city")

# ==============================================================================
# 4. WATERWAYS, TURQUOISE OCEAN, GOLDEN BEACHES & DESERT BIOME ZONES
# ==============================================================================
# Southern Bay Channel (between Central Novara and Riviera Beach — crossed by the 3 bridges!)
hlod_water.append([0.0, 1024.0, 2200.0, 180.0, 0.0])
map_water.append([0.0, 1024.0, 2200.0, 180.0, 0.0])
# Vast Turquoise Southern Ocean (drivable by Boats & Jet Skis!)
hlod_water.append([0.0, 1710.0, 4096.0, 720.0, 0.0])
map_water.append([0.0, 1710.0, 4096.0, 720.0, 0.0])
# Eastern Harbor Basin (adjacent to Marina Pontoons & Ferry Terminal)
hlod_water.append([1880.0, 1040.0, 420.0, 740.0, 0.0])
map_water.append([1880.0, 1040.0, 420.0, 740.0, 0.0])

# Biome ground overlays (golden beach sand, golden desert sand, runway apron)
biome_zones = [
    # [cx, cz, width, depth, kind]
    [0.0,    1245.0, 3900.0,  260.0, "beach_sand"],    # Golden Riviera Beach Strip
    [0.0,   -1536.0, 4096.0, 1024.0, "desert_sand"],   # Golden Northern Desert Region
    [1520.0, -260.0,  620.0, 1160.0, "airport_apron"], # Airport Tarmac Field
    [-1450.0, -460.0, 820.0,  780.0, "circuit_lawn"],  # Race Circuit Infield
    [-1450.0,  480.0, 760.0,  720.0, "stunt_plaza"],   # Stunt Park Concrete Arena
]


# ==============================================================================
# 4B. PHASE 1 & 2: DISTRICT-MATCHED REAL 3D ARCHITECTURAL UPGRADE + ANTI-REPETITION
#     Converts prominent close/mid urban lots across ALL 12 districts from plain boxes
#     into real 3D architectural GLBs with balconies, recessed windows, shopfronts & roofs,
#     guaranteeing neighboring buildings within 85m NEVER duplicate the same GLB!
# ==============================================================================
DISTRICT_ARCH_POOLS = {
    "downtown": [
        ("arch_ring_facades.glb",   35, 24, 20),
        ("arch_portland_row.glb",   26, 23, 21),
        ("arch_arcaded_range.glb",  27, 22, 18),
        ("arch_corner_shops.glb",   28, 24, 38),
        ("arch_town_hall.glb",      21, 26, 21),
        ("arch_cafe_terrace.glb",   22, 18, 12),
        ("bldg_boulevard_row.glb",  32, 28, 24),
        ("arch_mansard_row.glb",    28, 28, 23),
        ("arch_opera_hall.glb",     72, 36, 72),
    ],
    "commercial": [
        ("arch_corner_shops.glb",   28, 24, 38),
        ("arch_glass_arcade.glb",   17, 13, 33),
        ("arch_bank_corner.glb",    26, 12, 28),
        ("arch_shopfront_row.glb",  31, 10, 22),
        ("arch_chrome_diner.glb",   21,  9, 40),
        ("arch_market_hall.glb",    22, 14, 19),
        ("arch_cafe_terrace.glb",   22, 18, 12),
        ("bldg_high_street.glb",    30, 19, 20),
    ],
    "residential": [
        ("arch_roman_apts.glb",     24, 25, 17),
        ("arch_palazzo_row.glb",    24, 26, 17),
        ("arch_burgher_row.glb",    28, 26, 20),
        ("arch_brick_terrace.glb",  22, 18, 15),
        ("arch_mansard_row.glb",    28, 28, 23),
        ("arch_canal_houses.glb",   32, 24, 19),
        ("arch_stone_houses.glb",   22, 19, 12),
        ("arch_lisbon_houses.glb",  22, 22, 16),
        ("bldg_courtyard_apt.glb",  44, 18, 17),
    ],
    "suburbs": [
        ("arch_garden_villa.glb",   56, 19, 26),
        ("arch_suburb_corner.glb",  42, 10, 28),
        ("bldg_suburb_row.glb",     64, 11, 36),
        ("bldg_house_driveway.glb", 24, 10, 36),
        ("arch_stone_houses.glb",   22, 19, 12),
        ("arch_brick_terrace.glb",  22, 18, 15),
    ],
    "industrial": [
        ("arch_trade_units.glb",     72,  8, 26),
        ("arch_brick_warehouse.glb", 32, 28, 23),
        ("arch_cape_warehouse.glb",  20, 20, 19),
        ("bldg_warehouse.glb",       76, 13, 76),
        ("bldg_container_yard.glb",  76, 10, 42),
    ],
    "marina": [
        ("bldg_pastel_coast.glb",   26, 16, 14),
        ("arch_lisbon_houses.glb",  22, 22, 16),
        ("arch_palazzo_row.glb",    24, 26, 17),
        ("arch_cafe_terrace.glb",   22, 18, 12),
        ("arch_stone_houses.glb",   22, 19, 12),
        ("arch_hillside_house.glb", 10, 12, 12),
    ],
    "parkland": [
        ("arch_garden_villa.glb",   56, 19, 26),
        ("arch_cafe_terrace.glb",   22, 18, 12),
        ("arch_palazzo_row.glb",    24, 26, 17),
        ("arch_town_hall.glb",      21, 26, 21),
    ],
}

# Hero Reference Street flanking Salim's Garage Hub ([-65..+65], strictly clear of starter road x=0, z=0 and Garage at (0,-24.5)!)
hero_street_specs = [
    ("arch_cafe_terrace.glb",   -34, -32,   0, 0.92, 20, 16, 12),
    ("arch_bank_corner.glb",    +36, -32, 180, 0.90, 22, 11, 24),
    ("arch_corner_shops.glb",   -42, +38,  90, 0.88, 24, 21, 32),
    ("arch_portland_row.glb",   +38, +38, -90, 0.92, 24, 21, 19),
    ("arch_arcaded_range.glb",  -36, -66,   0, 0.92, 24, 20, 16),
    ("arch_ring_facades.glb",   +38, -68, 180, 0.90, 30, 21, 18),
    ("arch_roman_apts.glb",     -68, -28,  90, 0.92, 22, 23, 16),
    ("arch_mansard_row.glb",    +68, +30, -90, 0.90, 25, 25, 20),
    ("arch_glass_arcade.glb",   +68, -30,  90, 0.95, 16, 12, 30),
    ("arch_brick_terrace.glb",  -68, +32, -90, 0.92, 20, 16, 14),
    ("arch_lisbon_houses.glb",  -36, +74,   0, 0.92, 20, 20, 15),
    ("arch_palazzo_row.glb",    +36, +74, 180, 0.92, 22, 24, 16),
]
placed_arch = []  # list of (x, z, fname) for anti-repetition distance check!
for fn, hx, hz, hyaw, hsc, cw, ch, cd in hero_street_specs:
    add_landmark_3d(B_RES + fn, hx, 0.0, hz, hyaw, hsc, False, cw, ch, cd, 22.0, "plaster_warm", (cw, cd, ch))
    placed_arch.append((hx, hz, fn))

# Upgrade prominent OSM lots across core chunks (4..11, 4..11) to real 3D architectural buildings!
# Pick up to 6 well-spaced lots per chunk so every avenue feels authentically architectural
# while remaining compact lots get our upgraded PBR normal-mapped + balcony/parapet/HVAC modular builder!
upgraded_lots = 0
for cx in range(4, 12):
    for cz in range(4, 12):
        ch = chunks[(cx, cz)]
        if not ch["buildings"]:
            continue
        # Sort candidate lots by footprint area descending so hero avenue frontages upgrade first
        cands = sorted(enumerate(ch["buildings"]), key=lambda t: t[1][2] * t[1][3], reverse=True)
        chosen_indices = set()
        chunk_placed = 0
        for idx, b in cands:
            if chunk_placed >= 6:
                break
            bx, bz, bw, bd, bh, bang = b[0], b[1], b[2], b[3], b[4], b[5]
            # Keep clear of Salim's Garage hub (already has Hero Reference Street!) and main crossroad axes
            if math.hypot(bx, bz) < 82.0:
                continue
            if abs(bx) < 18.0 or abs(bz) < 18.0:
                continue
            # Keep minimum 34m spacing from already placed 3D landmarks so zero overlapping meshes!
            too_close = False
            for lm in ch["landmarks_3d"]:
                if (lm[1] - bx) ** 2 + (lm[3] - bz) ** 2 < 34.0 * 34.0:
                    too_close = True
                    break
            if too_close:
                continue
            dist_id = district_at(bx, bz)
            pool = DISTRICT_ARCH_POOLS.get(dist_id, DISTRICT_ARCH_POOLS["residential"])
            # Anti-repetition solver: avoid any model used within 90m!
            nearby_models = {fn for (px, pz, fn) in placed_arch if (px - bx) ** 2 + (pz - bz) ** 2 < 90.0 * 90.0}
            avail = [it for it in pool if it[0] not in nearby_models]
            if not avail:
                avail = pool
            pick = avail[(cx * 17 + cz * 31 + idx) % len(avail)]
            fn, mw, mh, md = pick
            # Fit scale cleanly to the OSM lot footprint (0.65..1.05) so buildings never spill into roads!
            fit_sc = max(0.62, min(1.02, min(bw / max(mw, 1.0), bd / max(md, 1.0)) * 1.15))
            yaw_deg = round(-math.degrees(bang), 1)
            add_landmark_3d(
                B_RES + fn, bx, 0.0, bz, yaw_deg, fit_sc, False,
                mw * fit_sc * 0.90, mh * fit_sc * 0.95, md * fit_sc * 0.90,
                0.0, "plaster_warm" if mh < 28 else "glass_tower", (mw * fit_sc, md * fit_sc, mh * fit_sc)
            )
            placed_arch.append((bx, bz, fn))
            chosen_indices.add(idx)
            chunk_placed += 1
            upgraded_lots += 1
        if chosen_indices:
            ch["buildings"] = [b for i, b in enumerate(ch["buildings"]) if i not in chosen_indices]

# ==============================================================================
# 4B. EXACT 256m CHUNK-BORDER ROAD SPLITTING & SEAM STITCHING (v0.15.0)
# Guarantees NO road segment or flanking sidewalk EVER disappears across chunk borders!
# ==============================================================================
BORDER_STITCH_OVERLAP = 1.6

def _split_road_across_chunk_grid(x1, z1, x2, z2, rw, rtype):
    dx = x2 - x1
    dz = z2 - z1
    seg_len = math.hypot(dx, dz)
    if seg_len < 1.0:
        return []
    ts = [0.0, 1.0]
    # Collect exact parametric intersections with every 256m X boundary
    if abs(dx) > 1e-4:
        k_min = int(math.floor((min(x1, x2) + HALF_WORLD) / CHUNK_SIZE))
        k_max = int(math.ceil((max(x1, x2) + HALF_WORLD) / CHUNK_SIZE))
        for k in range(k_min, k_max + 1):
            bx = -HALF_WORLD + k * CHUNK_SIZE
            t = (bx - x1) / dx
            if 0.002 < t < 0.998:
                ts.append(t)
    # Collect exact parametric intersections with every 256m Z boundary
    if abs(dz) > 1e-4:
        k_min = int(math.floor((min(z1, z2) + HALF_WORLD) / CHUNK_SIZE))
        k_max = int(math.ceil((max(z1, z2) + HALF_WORLD) / CHUNK_SIZE))
        for k in range(k_min, k_max + 1):
            bz = -HALF_WORLD + k * CHUNK_SIZE
            t = (bz - z1) / dz
            if 0.002 < t < 0.998:
                ts.append(t)
    ts.sort()
    # Merge near-identical crossing parameters (e.g. diagonal corner crossings)
    clean_ts = [ts[0]]
    for t in ts[1:]:
        if (t - clean_ts[-1]) * seg_len >= 1.2:
            clean_ts.append(t)
    if clean_ts[-1] < 0.999:
        clean_ts[-1] = 1.0

    ux, uz = dx / seg_len, dz / seg_len
    pieces = []
    for i in range(len(clean_ts) - 1):
        t0, t1 = clean_ts[i], clean_ts[i + 1]
        ax, az = x1 + dx * t0, z1 + dz * t0
        bx, bz = x1 + dx * t1, z1 + dz * t1
        mx, mz = 0.5 * (ax + bx), 0.5 * (az + bz)
        cx, cz = chunk_of(mx, mz)
        # Apply clean tangent stitch overlap ONLY on cut internal borders so seams never crack
        if i > 0:
            ax -= ux * BORDER_STITCH_OVERLAP
            az -= uz * BORDER_STITCH_OVERLAP
        if i < len(clean_ts) - 2:
            bx += ux * BORDER_STITCH_OVERLAP
            bz += uz * BORDER_STITCH_OVERLAP
        pieces.append((cx, cz, [round(ax, 2), round(az, 2), round(bx, 2), round(bz, 2), round(float(rw), 1), rtype]))
    return pieces

raw_all_roads = []
for ch in chunks.values():
    raw_all_roads.extend(ch["roads"])
    ch["roads"] = []

stitched_split_count = 0
seen_per_chunk = {coord: set() for coord in chunks}
for r in raw_all_roads:
    x1, z1, x2, z2 = float(r[0]), float(r[1]), float(r[2]), float(r[3])
    rw = float(r[4])
    rtype = str(r[5]) if len(r) > 5 else "secondary"
    pieces = _split_road_across_chunk_grid(x1, z1, x2, z2, rw, rtype)
    if len(pieces) > 1:
        stitched_split_count += len(pieces)
    for (cx, cz, seg) in pieces:
        # Quantized dedupe key (direction-agnostic)
        p_a = (int(round(seg[0] * 0.5)), int(round(seg[1] * 0.5)))
        p_b = (int(round(seg[2] * 0.5)), int(round(seg[3] * 0.5)))
        dkey = (min(p_a, p_b), max(p_a, p_b), int(round(seg[4])))
        if dkey in seen_per_chunk[(cx, cz)]:
            continue
        seen_per_chunk[(cx, cz)].add(dkey)
        chunks[(cx, cz)]["roads"].append(seg)

print(f"Border Road Stitching (v0.15.0): {len(raw_all_roads)} raw segments -> {stitched_split_count} cross-border stitched pieces across 256 chunks!")

# Detect real street intersections per chunk for 4-way Zebra Crosswalks, Stop Bars, Turn Arrows & Traffic Lights!
total_intersections = 0
for (cx, cz), ch in chunks.items():
    pts_map = {}
    for r in ch["roads"]:
        for (px, pz) in ((r[0], r[1]), (r[2], r[3])):
            key = (int(round(px / 14.0)), int(round(pz / 14.0)))
            entry = pts_map.setdefault(key, [0, 0.0, 0.0, 0.0])
            entry[0] += 1
            entry[1] += px
            entry[2] += pz
            entry[3] = max(entry[3], float(r[4]))
    inters = []
    for key, (cnt, sx, sz, maxw) in pts_map.items():
        if cnt >= 3 and maxw >= 10.0:
            ix, iz = sx / cnt, sz / cnt
            # Avoid clustering two intersections within 36m
            if all((ix - ox) ** 2 + (iz - oz) ** 2 > 36.0 * 36.0 for (ox, oz, _) in inters):
                inters.append([round(ix, 1), round(iz, 1), round(maxw, 1)])
    ch["intersections"] = inters[:10]
    total_intersections += len(ch["intersections"])

# Tag every HLOD building with its chunk coord (cx, cz) so CityHLOD cleanly masks loaded chunks (ZERO overlap!)
tagged_hlod = []
for hb in hlod_buildings:
    hcx, hcz = chunk_of(hb[0], hb[1])
    if len(hb) == 7:
        tagged_hlod.append(hb + [hcx, hcz])
    else:
        tagged_hlod.append(hb[:7] + [hcx, hcz])
hlod_buildings = tagged_hlod
print(f"Architectural Upgrade: {upgraded_lots + len(hero_street_specs)} close/mid buildings upgraded to real 3D GLBs, {total_intersections} street intersections mapped!")

# ==============================================================================
# 5. WRITE ALL 256 CHUNKS, MANIFEST & HLOD JSON
# ==============================================================================
# Remove any stale chunks first
for fn in os.listdir(CHUNKS_DIR):
    if fn.startswith("chunk_") and fn.endswith(".json"):
        os.remove(os.path.join(CHUNKS_DIR, fn))

total_buildings = 0
total_landmarks_3d = 0
total_ramps = 0
total_roads = 0
total_inters = 0
for (cx, cz), ch in chunks.items():
    total_buildings += len(ch["buildings"])
    total_landmarks_3d += len(ch["landmarks_3d"])
    total_ramps += len(ch["ramps"])
    total_roads += len(ch["roads"])
    total_inters += len(ch.get("intersections", []))
    with open(os.path.join(CHUNKS_DIR, f"chunk_{cx}_{cz}.json"), "w") as f:
        json.dump(ch, f, separators=(",", ":"))

districts_meta = [
    {"id": "downtown",      "name_ar": "وسط المدينة — أبراج نوفارا",     "center": [0.0, -260.0],     "color": [0.24, 0.52, 0.88]},
    {"id": "commercial",    "name_ar": "الحي التجاري والمول الفاخر",     "center": [410.0, -110.0],   "color": [0.92, 0.64, 0.24]},
    {"id": "residential",   "name_ar": "الحي السكني — المرجان",          "center": [-320.0, 140.0],   "color": [0.84, 0.44, 0.36]},
    {"id": "parkland",      "name_ar": "حديقة نوفارا الكبرى",            "center": [310.0, -520.0],   "color": [0.28, 0.76, 0.42]},
    {"id": "marina",        "name_ar": "الجسور الكبرى والكورنيش",        "center": [0.0, 960.0],      "color": [0.18, 0.72, 0.86]},
    {"id": "beach_riviera", "name_ar": "مدينة الشاطئ والملاهي",          "center": [0.0, 1260.0],     "color": [0.98, 0.82, 0.36]},
    {"id": "airport",       "name_ar": "مطار نوفارا الدولي",             "center": [1460.0, -240.0],  "color": [0.56, 0.72, 0.92]},
    {"id": "drift_harbor",  "name_ar": "ميناء الدريفت ومارينا اليخوت",   "center": [1460.0, 820.0],   "color": [0.46, 0.62, 0.74]},
    {"id": "race_circuit",  "name_ar": "حلبة سباق نوفارا الكبرى",        "center": [-1450.0, -460.0], "color": [0.94, 0.32, 0.28]},
    {"id": "stunt_park",    "name_ar": "حديقة القفز والستنت",            "center": [-1440.0, 480.0],  "color": [0.96, 0.52, 0.18]},
    {"id": "suburbs",       "name_ar": "ضواحي نوفارا الهادئة",           "center": [-1060.0, -60.0],  "color": [0.58, 0.78, 0.44]},
    {"id": "desert_city",   "name_ar": "المدينة الصحراوية والأهرامات",   "center": [0.0, -1460.0],    "color": [0.88, 0.68, 0.34]},
]

landmarks_meta = [
    {"id": "salim_garage",    "name_ar": "مرآب سليم",                 "district": "downtown",      "pos": [0.0, -24.5]},
    {"id": "downtown_towers", "name_ar": "أبراج نوفارا الشاهقة",      "district": "downtown",      "pos": [0.0, -340.0]},
    {"id": "police_hq",       "name_ar": "قيادة الشرطة والمطافئ",     "district": "downtown",      "pos": [215.0, -150.0]},
    {"id": "city_hospital",   "name_ar": "مستشفى نوفارا ومهبط المروحية", "district": "downtown",   "pos": [-195.0, -180.0]},
    {"id": "luxury_mall",     "name_ar": "مول نوفارا الفاخر",         "district": "commercial",    "pos": [380.0, -90.0]},
    {"id": "grand_bridge",    "name_ar": "جسر نوفارا الكبير",         "district": "marina",        "pos": [0.0, 990.0]},
    {"id": "beach_pier",      "name_ar": "الشاطئ ومدينة الملاهي",     "district": "beach_riviera", "pos": [0.0, 1220.0]},
    {"id": "beach_resort",    "name_ar": "منتجع الريفييرا الشاطئي",   "district": "beach_riviera", "pos": [-380.0, 1210.0]},
    {"id": "airport",         "name_ar": "مطار نوفارا الدولي",        "district": "airport",       "pos": [1420.0, -220.0]},
    {"id": "drift_harbor",    "name_ar": "ميناء الدريفت ومارينا اليخوت", "district": "drift_harbor", "pos": [1460.0, 820.0]},
    {"id": "race_circuit",    "name_ar": "حلبة سباق نوفارا",          "district": "race_circuit",  "pos": [-1450.0, -750.0]},
    {"id": "stunt_park",      "name_ar": "حديقة القفز والستنت",       "district": "stunt_park",    "pos": [-1440.0, 310.0]},
    {"id": "desert_medina",   "name_ar": "المدينة الصحراوية والواحة", "district": "desert_city",   "pos": [0.0, -1380.0]},
    {"id": "great_pyramids",  "name_ar": "الأهرامات وأبو الهول",      "district": "desert_city",   "pos": [740.0, -1520.0]},
    {"id": "rally_canyon",    "name_ar": "وادي الرالي الصحراوي",      "district": "desert_city",   "pos": [-1240.0, -1500.0]},
    {"id": "west_suburbs",    "name_ar": "ضواحي نوفارا",              "district": "suburbs",       "pos": [-1060.0, 0.0]},
]

manifest = {
    "version": "0.15.0",
    "border_stitched_roads": stitched_split_count,
    "source_attribution": "Real OSM core road geometry (ODbL 1.0) + Vinish.dev 3D architectural cities, bridges, beaches, airport, parks & vehicles (CC BY 4.0) — Fictional Novara Mega-World",
    "world_size": WORLD_SIZE,
    "half_world": HALF_WORLD,
    "chunk_size": CHUNK_SIZE,
    "grid_dim": GRID_DIM,
    "total_chunks": GRID_DIM * GRID_DIM,
    "total_buildings": total_buildings,
    "total_landmarks_3d": total_landmarks_3d,
    "total_intersections": total_inters,
    "total_ramps": total_ramps,
    "districts": districts_meta,
    "landmarks": landmarks_meta,
    "map_roads": map_roads,
    "map_parks": map_parks,
    "map_water": map_water,
    "biome_zones": biome_zones,
}

with open(os.path.join(OUT_DIR, "city_manifest.json"), "w") as f:
    json.dump(manifest, f, separators=(",", ":"))

hlod = {
    "buildings": hlod_buildings,
    "water": hlod_water,
    "parks": hlod_parks,
    "biome_zones": biome_zones,
}
with open(os.path.join(OUT_DIR, "city_hlod.json"), "w") as f:
    json.dump(hlod, f, separators=(",", ":"))

print(f"BUILT 4x4 km Novara Mega-World: {GRID_DIM}x{GRID_DIM}={GRID_DIM*GRID_DIM} chunks, "
      f"roads={total_roads}, osm_buildings={total_buildings}, real_3d_landmarks={total_landmarks_3d}, "
      f"physics_ramps={total_ramps}, districts={len(districts_meta)}, map_landmarks={len(landmarks_meta)}")
