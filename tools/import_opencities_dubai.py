#!/usr/bin/env python3
"""Offline converter: OpenCities places/ae/dubai (ODbL 1.0) -> Shadows of Novara 4x4km chunk data.

Reads raw OpenCities JSON/BIN outside res:// and generates:
  - tools/out/dubai_extract_summary.json (intermediate audit report, excluded from APK)
  - src/world/data/city_manifest.json
  - src/world/data/city_hlod.json
  - src/world/data/chunks/chunk_{cx}_{cz}.json (16x16 grid, 256m chunks, -2048..+2048m)

Pure Python 3 stdlib only. Preserves outer gameplay landmarks from --legacy-ref (git).
Mandatory attribution: Map: OpenCities (opencities.dev), (c) OpenStreetMap contributors, ODbL 1.0.
"""
import argparse
import collections
import json
import math
import os
import struct
import subprocess
import sys

WORLD_SIZE = 4096.0
HALF_WORLD = 2048.0
CHUNK_SIZE = 256.0
GRID_DIM = 16
UNIT_TO_M = 0.5  # Verified against Burj Al Arab (642->321m) & Burj Khalifa coordinates.

# Origin chosen around Downtown Dubai / Business Bay so:
# - Burj Khalifa (u=6895, 7132) maps to Novara Spire at (+297.5, -341.0)
# - Burj Lake & Business Bay Canal frame Downtown to the east & south
# - Al Wasl / Jumeirah residential villas lie west/southwest
DEFAULT_OX = 6300.0
DEFAULT_OZ = 6450.0
DUBAI_CENTER_LAT = 25.165
DUBAI_CENTER_LON = 55.240

DISTRICTS = [
    {"id": "downtown",       "name_ar": "وسط المدينة — أبراج نوفارا",     "center": [0.0, -260.0],     "color": [0.24, 0.56, 0.90]},
    {"id": "commercial",     "name_ar": "خليج الأعمال — الحي التجاري",    "center": [410.0, -110.0],   "color": [0.90, 0.66, 0.28]},
    {"id": "residential",    "name_ar": "المرجان والوصل — حي سكني",       "center": [-320.0, 140.0],   "color": [0.84, 0.62, 0.44]},
    {"id": "parkland",       "name_ar": "حديقة نوفارا الكبرى",            "center": [310.0, -520.0],   "color": [0.28, 0.74, 0.44]},
    {"id": "marina",         "name_ar": "قناة نوفارا والكورنيش",          "center": [0.0, 960.0],      "color": [0.18, 0.70, 0.86]},
    {"id": "beach_riviera",  "name_ar": "مدينة الشاطئ والملاهي",          "center": [0.0, 1260.0],     "color": [0.96, 0.82, 0.36]},
    {"id": "airport",        "name_ar": "مطار نوفارا الدولي",             "center": [1460.0, -240.0],  "color": [0.56, 0.72, 0.92]},
    {"id": "drift_harbor",   "name_ar": "ميناء الدريفت ومارينا اليخوت",   "center": [1460.0, 820.0],   "color": [0.46, 0.62, 0.74]},
    {"id": "race_circuit",   "name_ar": "حلبة سباق نوفارا الكبرى",        "center": [-1450.0, -460.0], "color": [0.92, 0.34, 0.30]},
    {"id": "stunt_park",     "name_ar": "حديقة القفز والستنت",            "center": [-1440.0, 480.0],  "color": [0.95, 0.54, 0.20]},
    {"id": "suburbs",        "name_ar": "ضواحي جميرا الهادئة",            "center": [-1060.0, -60.0],  "color": [0.58, 0.76, 0.46]},
    {"id": "desert_city",    "name_ar": "المدينة الصحراوية والأهرامات",   "center": [0.0, -1460.0],    "color": [0.88, 0.70, 0.38]},
]

HERO_LANDMARKS = [
    {"id": "salim_garage",    "name_ar": "مرآب سليم",                      "district": "downtown",      "pos": [0.0, -24.5]},
    {"id": "novara_spire",    "name_ar": "برج نوفارا الأيقوني",            "district": "downtown",      "pos": [298.0, -341.0]},
    {"id": "downtown_towers", "name_ar": "أبراج نوفارا الشاهقة",           "district": "downtown",      "pos": [0.0, -340.0]},
    {"id": "police_hq",       "name_ar": "قيادة الشرطة والمطافئ",          "district": "downtown",      "pos": [215.0, -150.0]},
    {"id": "city_hospital",   "name_ar": "مستشفى نوفارا ومهبط المروحية",   "district": "downtown",      "pos": [-195.0, -180.0]},
    {"id": "luxury_mall",     "name_ar": "مول نوفارا الفاخر",              "district": "commercial",    "pos": [380.0, -90.0]},
    {"id": "grand_bridge",    "name_ar": "جسر نوفارا الكبير",              "district": "marina",        "pos": [0.0, 990.0]},
    {"id": "beach_pier",      "name_ar": "شاطئ الريفييرا والملاهي",        "district": "beach_riviera", "pos": [0.0, 1260.0]},
    {"id": "airport_main",    "name_ar": "مطار نوفارا الدولي",             "district": "airport",       "pos": [1415.0, -220.0]},
    {"id": "drift_port",      "name_ar": "ميناء الدريفت والمارينا",        "district": "drift_harbor",  "pos": [1460.0, 820.0]},
    {"id": "race_track",      "name_ar": "حلبة السباق الكبرى",             "district": "race_circuit",  "pos": [-1450.0, -750.0]},
    {"id": "stunt_arena",     "name_ar": "حديقة القفز والستنت",            "district": "stunt_park",    "pos": [-1440.0, 300.0]},
    {"id": "desert_oasis",    "name_ar": "المدينة الصحراوية والواحة",      "district": "desert_city",   "pos": [0.0, -1380.0]},
    {"id": "pyramids",        "name_ar": "الأهرامات وأبو الهول",           "district": "desert_city",   "pos": [740.0, -1520.0]},
]

CORE_GLB_POOL = {
    "downtown": [
        "res://src/assets/cc_by/mega_buildings/tower_supertall.glb",
        "res://src/assets/cc_by/mega_buildings/tower_twisting.glb",
        "res://src/assets/cc_by/mega_buildings/tower_crescent_dubai.glb",
        "res://src/assets/cc_by/mega_buildings/tower_marina_glass.glb",
        "res://src/assets/cc_by/mega_buildings/bldg_glass_dome.glb",
    ],
    "commercial": [
        "res://src/assets/cc_by/mega_buildings/tower_marina_glass.glb",
        "res://src/assets/cc_by/mega_buildings/tower_crescent_dubai.glb",
        "res://src/assets/cc_by/mega_buildings/arch_glass_arcade.glb",
        "res://src/assets/cc_by/mega_buildings/bldg_boulevard_row.glb",
        "res://src/assets/cc_by/mega_buildings/bldg_office.glb",
    ],
    "residential": [
        "res://src/assets/cc_by/mega_buildings/bldg_medina_house.glb",
        "res://src/assets/cc_by/mega_buildings/bldg_riad_house.glb",
        "res://src/assets/cc_by/mega_buildings/arch_garden_villa.glb",
        "res://src/assets/cc_by/mega_buildings/bldg_souk_lane.glb",
    ],
    "parkland": [
        "res://src/assets/cc_by/mega_landmarks/park_bandstand.glb",
        "res://src/assets/cc_by/mega_landmarks/park_basketball.glb",
        "res://src/assets/cc_by/mega_landmarks/park_playground.glb",
        "res://src/assets/cc_by/mega_buildings/bldg_medina_gate.glb",
    ],
}

CORE_BOUNDS = (-1040.0, 1040.0, -960.0, 820.0)


def to_godot(ux: float, uz: float, ox: float, oz: float):
    return (ux - ox) * UNIT_TO_M, -(uz - oz) * UNIT_TO_M


def latlon_to_godot(lat: float, lon: float, ox: float, oz: float):
    east_m = (lon - DUBAI_CENTER_LON) * 111320.0 * math.cos(math.radians(DUBAI_CENTER_LAT))
    north_m = (lat - DUBAI_CENTER_LAT) * 111320.0
    return east_m - ox * UNIT_TO_M, -(north_m - oz * UNIT_TO_M)


def godot_to_latlon(gx: float, gz: float, ox: float, oz: float):
    east_m = gx + ox * UNIT_TO_M
    north_m = -gz + oz * UNIT_TO_M
    lat = DUBAI_CENTER_LAT + north_m / 111320.0
    lon = DUBAI_CENTER_LON + east_m / (111320.0 * math.cos(math.radians(DUBAI_CENTER_LAT)))
    return round(lat, 6), round(lon, 6)


def classify_district(gx: float, gz: float) -> tuple[str, str]:
    # Preserve outer specialty regions while replacing central urban districts with Dubai layout.
    if gz >= 1120.0:
        return "beach_riviera", "مدينة الشاطئ والملاهي"
    if gz >= 780.0 and -1100.0 <= gx <= 1120.0:
        return "marina", "قناة نوفارا والكورنيش"
    if gx >= 1140.0 and gz >= 260.0:
        return "drift_harbor", "ميناء الدريفت ومارينا اليخوت"
    if gx >= 1140.0 and gz < 260.0 and gz > -1040.0:
        return "airport", "مطار نوفارا الدولي"
    if gx <= -1040.0 and gz < 0.0 and gz > -1040.0:
        return "race_circuit", "حلبة سباق نوفارا الكبرى"
    if gx <= -1040.0 and gz >= 0.0 and gz < 1120.0:
        return "stunt_park", "حديقة القفز والستنت"
    if gz <= -1040.0:
        return "desert_city", "المدينة الصحراوية والأهرامات"
    if gx <= -640.0 and -560.0 <= gz <= 420.0:
        return "suburbs", "ضواحي جميرا الهادئة"
    if 0.0 <= gx <= 800.0 and -1024.0 <= gz <= -500.0:
        return "parkland", "حديقة نوفارا الكبرى"
    if math.hypot(gx - 298.0, gz + 341.0) <= 360.0 or (-280.0 <= gx <= 340.0 and -560.0 <= gz <= 140.0):
        return "downtown", "وسط المدينة — أبراج نوفارا"
    if gx > 160.0 and -440.0 <= gz <= 720.0:
        return "commercial", "خليج الأعمال — الحي التجاري"
    return "residential", "المرجان والوصل — حي سكني"


def compute_obb(pts):
    """Compute oriented bounding box (cx, cz, w, d, angle_rad) aligned to dominant polygon edge."""
    if len(pts) < 3:
        return None
    best = None
    step = max(1, len(pts) // 16)
    angles = set()
    for i in range(0, len(pts), step):
        p0 = pts[i]
        p1 = pts[(i + 1) % len(pts)]
        dx = p1[0] - p0[0]
        dy = p1[1] - p0[1]
        if dx * dx + dy * dy >= 9.0:
            ang = math.atan2(dy, dx) % (math.pi * 0.5)
            angles.add(round(ang, 3))
    if not angles:
        angles.add(0.0)
    for ang in angles:
        ca, sa = math.cos(-ang), math.sin(-ang)
        min_u = min_v = 1e9
        max_u = max_v = -1e9
        for px, py in pts:
            u = px * ca - py * sa
            v = px * sa + py * ca
            if u < min_u: min_u = u
            if u > max_u: max_u = u
            if v < min_v: min_v = v
            if v > max_v: max_v = v
        w = max_u - min_u
        d = max_v - min_v
        area = w * d
        if best is None or area < best[0]:
            cu = 0.5 * (min_u + max_u)
            cv = 0.5 * (min_v + max_v)
            cx = cu * math.cos(ang) - cv * math.sin(ang)
            cz = cu * math.sin(ang) + cv * math.cos(ang)
            best = (area, cx, cz, w, d, ang)
    if best is None:
        return None
    _, cx, cz, w, d, ang = best
    return cx, cz, w, d, ang


def clip_segment_rect(x0, z0, x1, z1, min_x, max_x, min_z, max_z):
    """Liang-Barsky line segment clipper against chunk rectangle."""
    dx = x1 - x0
    dz = z1 - z0
    t0, t1 = 0.0, 1.0
    for p, q in ((-dx, x0 - min_x), (dx, max_x - x0), (-dz, z0 - min_z), (dz, max_z - z0)):
        if abs(p) < 1e-9:
            if q < 0.0:
                return None
        else:
            r = q / p
            if p < 0.0:
                if r > t1:
                    return None
                if r > t0:
                    t0 = r
            else:
                if r < t0:
                    return None
                if r < t1:
                    t1 = r
    cx0, cz0 = x0 + t0 * dx, z0 + t0 * dz
    cx1, cz1 = x0 + t1 * dx, z0 + t1 * dz
    if math.hypot(cx1 - cx0, cz1 - cz0) < 1.2:
        return None
    return cx0, cz0, cx1, cz1


def poly_area(pts):
    n = len(pts)
    if n < 3:
        return 0.0
    s = 0.0
    for i in range(n):
        x0, y0 = pts[i]
        x1, y1 = pts[(i + 1) % n]
        s += x0 * y1 - x1 * y0
    return abs(s) * 0.5


def _perp_dist(p, a, b):
    dx, dy = b[0] - a[0], b[1] - a[1]
    l2 = dx * dx + dy * dy
    if l2 < 1e-8:
        return math.hypot(p[0] - a[0], p[1] - a[1])
    t = max(0.0, min(1.0, ((p[0] - a[0]) * dx + (p[1] - a[1]) * dy) / l2))
    return math.hypot(p[0] - (a[0] + t * dx), p[1] - (a[1] + t * dy))


def simplify_closed_poly(pts, max_verts=12):
    """Iterative angle/distance simplification keeping real concave corners up to max_verts."""
    out = list(pts)
    if len(out) >= 2 and math.hypot(out[0][0] - out[-1][0], out[0][1] - out[-1][1]) < 0.4:
        out.pop()
    eps = 0.45
    while len(out) > max_verts and eps < 12.0:
        nxt = []
        n = len(out)
        for i in range(n):
            prev_p = out[(i - 1) % n]
            cur_p = out[i]
            next_p = out[(i + 1) % n]
            if _perp_dist(cur_p, prev_p, next_p) >= eps:
                nxt.append(cur_p)
        if len(nxt) >= 4:
            out = nxt
        eps *= 1.45
    if len(out) > max_verts:
        step = len(out) / float(max_verts)
        out = [out[int(i * step)] for i in range(max_verts)]
    return out


def dedup_segments(segments):
    """Drops near-duplicate parallel overlapping road segments (keeps widest)."""
    ordered = sorted(segments, key=lambda s: float(s[4]), reverse=True)
    grid = collections.defaultdict(list)
    kept = []
    for seg in ordered:
        x0, z0, x1, z1, rw, rt = seg
        mx, mz = 0.5 * (x0 + x1), 0.5 * (z0 + z1)
        dx, dz = x1 - x0, z1 - z0
        ln = math.hypot(dx, dz)
        if ln < 2.2:
            continue
        ux, uz = dx / ln, dz / ln
        cell = (int(math.floor(mx / 16.0)), int(math.floor(mz / 16.0)))
        dup = False
        for ox in (-1, 0, 1):
            for oz in (-1, 0, 1):
                for kx0, kz0, kx1, kz1, kux, kuz, kln in grid.get((cell[0] + ox, cell[1] + oz), ()):
                    if abs(ux * kux + uz * kuz) > 0.965:  # < ~15 deg parallel
                        if point_to_seg_dist(mx, mz, kx0, kz0, kx1, kz1) < 2.8 and ln <= kln + 4.0:
                            # Ensure significant along-segment overlap
                            if point_to_seg_dist(x0, z0, kx0, kz0, kx1, kz1) < 3.4 and point_to_seg_dist(x1, z1, kx0, kz0, kx1, kz1) < 3.4:
                                dup = True
                                break
                if dup:
                    break
            if dup:
                break
        if not dup:
            kept.append(seg)
            grid[cell].append((x0, z0, x1, z1, ux, uz, ln))
    return kept


def point_to_seg_dist(px, pz, x0, z0, x1, z1):
    vx, vz = x1 - x0, z1 - z0
    l2 = vx * vx + vz * vz
    if l2 < 1e-6:
        return math.hypot(px - x0, pz - z0)
    t = max(0.0, min(1.0, ((px - x0) * vx + (pz - z0) * vz) / l2))
    return math.hypot(px - (x0 + t * vx), pz - (z0 + t * vz))


def road_type_from_width(w: float) -> str:
    if w >= 18.0: return "highway"
    if w >= 13.0: return "primary"
    if w >= 9.8: return "secondary"
    return "local"


def load_git_json(repo_dir: str, ref: str, rel_path: str):
    try:
        out = subprocess.check_output(["git", "-C", repo_dir, "show", f"{ref}:{rel_path}"], stderr=subprocess.DEVNULL)
        return json.loads(out.decode("utf-8"))
    except Exception:
        return None


def pick_building_style(dist_id: str, h_m: float, near_shop: bool, seed_val: int):
    has_awning = 0
    roof_type = 0
    if h_m >= 95.0:
        roof_type = 2 if (seed_val % 3 == 0) else 3
        style = "glass_tower" if (seed_val % 2 == 0) else "steel_office"
    elif h_m >= 48.0:
        roof_type = 1 if (seed_val % 2 == 0) else 3
        style = ("glass_tower", "steel_office", "modern_concrete")[seed_val % 3]
    elif dist_id in ("downtown", "commercial"):
        style = ("modern_concrete", "glass_tower", "steel_office", "sand_apt")[seed_val % 4]
        has_awning = 1 if (near_shop and h_m <= 36.0) else 0
        roof_type = 1 if (h_m >= 26.0 and seed_val % 3 == 0) else 0
    elif dist_id in ("residential", "suburbs", "parkland"):
        style = ("sand_apt", "plaster_warm", "terracotta_shop")[seed_val % 3]
        has_awning = 1 if (near_shop and seed_val % 2 == 0) else 0
    elif dist_id in ("drift_harbor", "airport"):
        style = ("industrial_bay", "concrete_dark", "modern_concrete")[seed_val % 3]
    else:
        style = ("sand_apt", "plaster_warm", "modern_concrete")[seed_val % 3]
    return style, has_awning, roof_type


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--raw-dir", required=True)
    ap.add_argument("--repo-dir", default=".")
    ap.add_argument("--legacy-ref", default="03d9c8f")
    ap.add_argument("--ox", type=float, default=DEFAULT_OX)
    ap.add_argument("--oz", type=float, default=DEFAULT_OZ)
    ap.add_argument("--showcase-only", action="store_true")
    args = ap.parse_args()

    raw_dir = args.raw_dir
    repo_dir = args.repo_dir
    ox, oz = args.ox, args.oz

    scene_path = os.path.join(raw_dir, "scene.json")
    street_path = os.path.join(raw_dir, "street.json")
    trees_path = os.path.join(raw_dir, "trees.bin")
    place_path = os.path.join(raw_dir, "place.json")

    if not os.path.exists(scene_path):
        print(f"ERROR: Missing {scene_path}", file=sys.stderr)
        sys.exit(1)

    scene = json.load(open(scene_path, "r", encoding="utf-8"))
    street = json.load(open(street_path, "r", encoding="utf-8")) if os.path.exists(street_path) else {}
    place = json.load(open(place_path, "r", encoding="utf-8")) if os.path.exists(place_path) else {}

    # 1. Extract real shops from street.json to drive retail awnings & storefronts
    shop_grid = set()
    for sh in street.get("shops", []):
        at = sh.get("at")
        if isinstance(at, list) and len(at) >= 2:
            sx, sz = latlon_to_godot(float(at[0]), float(at[1]), ox, oz)
            if -HALF_WORLD <= sx <= HALF_WORLD and -HALF_WORLD <= sz <= HALF_WORLD:
                shop_grid.add((int(sx // 64), int(sz // 64)))

    # 2. Extract Dubai road segments + synthesize seamless core Salim boulevard spine
    raw_segments = []
    for r in scene.get("roads", []):
        if not isinstance(r, list) or len(r) < 5:
            continue
        rw = max(6.5, min(float(r[0]) * 1.15, 22.0))
        pts = [to_godot(float(r[i]), float(r[i + 1]), ox, oz) for i in range(1, len(r) - 1, 2)]
        for i in range(len(pts) - 1):
            x0, z0 = pts[i]
            x1, z1 = pts[i + 1]
            if max(abs(x0), abs(z0)) > HALF_WORLD + 300 and max(abs(x1), abs(z1)) > HALF_WORLD + 300:
                continue
            if math.hypot(x1 - x0, z1 - z0) < 3.0:
                continue
            raw_segments.append((x0, z0, x1, z1, round(rw, 1), road_type_from_width(rw)))

    # Add central Salim's Garage boulevard spine — breaks around Garage (0, -24.5) while keeping 4-chunk N-S continuity!
    for x0, z0, x1, z1, rw, rt in [
        (0.0, -920.0, 0.0, -44.0, 16.0, "primary"),
        (0.0, 0.0, 0.0, 920.0, 16.0, "primary"),
        (-920.0, 0.0, 920.0, 0.0, 16.0, "primary"),
        (-1024.0, -512.0, 1024.0, -512.0, 15.0, "primary"),
        (-1024.0, 512.0, 1024.0, 512.0, 15.0, "primary"),
    ]:
        raw_segments.append((x0, z0, x1, z1, rw, rt))

    # Load legacy manifest & chunks for outer specialty ring preservation
    legacy_manifest = load_git_json(repo_dir, args.legacy_ref, "src/world/data/city_manifest.json") or {}
    legacy_hlod = load_git_json(repo_dir, args.legacy_ref, "src/world/data/city_hlod.json") or {}

    # Preserve outer roads connecting specialty districts (airport, circuit, stunt park, beach, desert)
    for mr in legacy_manifest.get("map_roads", []):
        if len(mr) >= 6:
            mx0, mz0, mx1, mz1 = float(mr[0]), float(mr[1]), float(mr[2]), float(mr[3])
            if max(abs(mx0), abs(mz0), abs(mx1), abs(mz1)) >= 920.0:
                raw_segments.append((mx0, mz0, mx1, mz1, float(mr[4]), str(mr[5])))

    # Remove overlapping duplicate parallel OSM lines & drop any raw segment crossing Salim's Garage footprint
    filtered_raw = []
    for seg in raw_segments:
        x0, z0, x1, z1, rw, rt = seg
        # Clear exact Salim's Garage box & forecourt apron (-16..+16, -34..-6)
        if point_to_seg_dist(0.0, -24.5, x0, z0, x1, z1) < 16.0:
            continue
        filtered_raw.append(seg)
    raw_segments = dedup_segments(filtered_raw)

    # Build quick spatial bucket for road-clearance checks (64m cells)
    road_buckets = collections.defaultdict(list)
    for seg in raw_segments:
        x0, z0, x1, z1, rw, _ = seg
        gx0 = int(math.floor((min(x0, x1) - rw) / 64.0))
        gx1 = int(math.floor((max(x0, x1) + rw) / 64.0))
        gz0 = int(math.floor((min(z0, z1) - rw) / 64.0))
        gz1 = int(math.floor((max(z0, z1) + rw) / 64.0))
        for bx in range(gx0, gx1 + 1):
            for bz in range(gz0, gz1 + 1):
                road_buckets[(bx, bz)].append(seg)

    def hits_road(px, pz, margin):
        b = (int(math.floor(px / 64.0)), int(math.floor(pz / 64.0)))
        for x0, z0, x1, z1, rw, _ in road_buckets.get(b, ()):
            if point_to_seg_dist(px, pz, x0, z0, x1, z1) < rw * 0.5 + margin:
                return True
        return False

    # 3. Extract water polygons (Burj Lake + Dubai Water Canal) into HLOD water boxes
    # Skip tiny stray puddles inside residential/downtown streets so water never hugs sidewalks weirdly!
    dubai_waters = []
    water_boxes_for_guard = []
    for w in scene.get("water", []):
        if not isinstance(w, list) or len(w) < 6:
            continue
        pts = [to_godot(float(w[i]), float(w[i + 1]), ox, oz) for i in range(0, len(w) - 1, 2)]
        if not any(-HALF_WORLD <= x <= HALF_WORLD and -HALF_WORLD <= z <= HALF_WORLD for x, z in pts):
            continue
        obb = compute_obb(pts)
        if not obb:
            continue
        cx, cz, bw, bd, ang = obb
        if max(bw, bd) < 28.0 or min(bw, bd) < 12.0:
            continue
        if hits_road(cx, cz, 2.0):
            continue
        bw = min(bw, 155.0)
        bd = min(bd, 155.0)
        dubai_waters.append([round(cx, 1), round(cz, 1), round(bw, 1), round(bd, 1), round(ang, 3)])
        water_boxes_for_guard.append((cx, cz, bw * 0.54 + 3.5, bd * 0.54 + 3.5, ang))

    def in_water(px, pz):
        for wx, wz, hw, hd, ang in water_boxes_for_guard:
            dx, dz = px - wx, pz - wz
            ca, sa = math.cos(-ang), math.sin(-ang)
            u = dx * ca - dz * sa
            v = dx * sa + dz * ca
            if abs(u) < hw and abs(v) < hd:
                return True
        return False

    # 4. Extract green parks
    dubai_parks = []
    for g in scene.get("green", []):
        if not isinstance(g, list) or len(g) < 6:
            continue
        pts = [to_godot(float(g[i]), float(g[i + 1]), ox, oz) for i in range(0, len(g) - 1, 2)]
        if not any(-1400 <= x <= 1400 and -1200 <= z <= 1000 for x, z in pts):
            continue
        obb = compute_obb(pts)
        if not obb:
            continue
        cx, cz, bw, bd, ang = obb
        if bw < 14.0 or bd < 14.0:
            continue
        dubai_parks.append([round(cx, 1), round(cz, 1), round(min(bw, 190.0), 1), round(min(bd, 190.0), 1), round(ang, 3)])

    # 5. Extract buildings + merge scene['parts'] multi-tier heights
    part_groups = collections.defaultdict(list)
    for pt in scene.get("parts", []):
        if isinstance(pt, list) and len(pt) >= 16:
            pid = str(pt[9])
            part_groups[pid].append(pt)

    candidates_by_chunk = collections.defaultdict(list)
    skipped_road = 0
    skipped_hub = 0
    total_raw_bldg = 0

    def push_bldg(bid, h_m, pts):
        nonlocal skipped_road, skipped_hub, total_raw_bldg
        total_raw_bldg += 1
        obb = compute_obb(pts)
        if not obb:
            return
        cx, cz, bw, bd, ang = obb
        if not (-HALF_WORLD + 24.0 <= cx <= HALF_WORLD - 24.0 and -HALF_WORLD + 24.0 <= cz <= HALF_WORLD - 24.0):
            return
        bw = max(6.0, min(bw, 76.0))
        bd = max(6.0, min(bd, 76.0))
        h_m = max(6.5, min(h_m, 235.0))
        if math.hypot(cx - 0.0, cz + 24.5) < 36.0 or math.hypot(cx, cz) < 30.0:
            skipped_hub += 1
            return
        # Clear hero Novara Spire plaza (built in DubaiArchitecture)
        if math.hypot(cx - 298.0, cz + 341.0) < 44.0:
            return
        # Use tighter road-clearance margin so blocks frame streets naturally instead of leaving dead voids!
        if hits_road(cx, cz, max(2.2, min(bw, bd) * 0.14)) or in_water(cx, cz):
            skipped_road += 1
            return
        # Preserve real concave/irregular polygon footprints when OBB inflates footprint by >12%!
        rel_poly = None
        if len(pts) >= 5:
            obb_a = max(bw * bd, 1.0)
            p_area = poly_area(pts)
            if p_area > 20.0 and (p_area / obb_a) < 0.88:
                simp = simplify_closed_poly(pts, 12)
                if len(simp) >= 5:
                    flat = []
                    for px, pz in simp:
                        lx = max(-42.0, min(42.0, px - cx))
                        lz = max(-42.0, min(42.0, pz - cz))
                        flat.extend([round(lx, 1), round(lz, 1)])
                    rel_poly = flat
        dist_id, _ = classify_district(cx, cz)
        ccx = max(0, min(GRID_DIM - 1, int(math.floor((cx + HALF_WORLD) / CHUNK_SIZE))))
        ccz = max(0, min(GRID_DIM - 1, int(math.floor((cz + HALF_WORLD) / CHUNK_SIZE))))
        near_shop = (int(cx // 64), int(cz // 64)) in shop_grid or (int(cx // 64) + 1, int(cz // 64)) in shop_grid
        seed_val = abs(hash(bid)) % 10000
        style, has_awning, roof_type = pick_building_style(dist_id, h_m, near_shop, seed_val)
        score = h_m * math.sqrt(bw * bd)
        candidates_by_chunk[(ccx, ccz)].append((score, [
            round(cx, 1), round(cz, 1), round(bw, 1), round(bd, 1),
            round(h_m, 1), round(ang, 3), style, dist_id, has_awning, roof_type
        ], rel_poly))

    seen_ids = set()
    for b in scene.get("buildings", []):
        if not isinstance(b, list) or len(b) < 8:
            continue
        bid = str(b[0])
        if bid == "w446646206":  # Built specially as Novara Spire hero monument
            continue
        h_m = float(b[1]) * UNIT_TO_M
        pts = [to_godot(float(b[i]), float(b[i + 1]), ox, oz) for i in range(2, len(b) - 1, 2)]
        seen_ids.add(bid)
        push_bldg(bid, h_m, pts)

    # Also add prominent multi-part towers not already in buildings[]
    for bid, pts_list in part_groups.items():
        if bid in seen_ids or bid == "w446646206":
            continue
        top_pt = max(pts_list, key=lambda pt: float(pt[0]))
        h_m = float(top_pt[0]) * UNIT_TO_M
        pts = [to_godot(float(top_pt[i]), float(top_pt[i + 1]), ox, oz) for i in range(10, len(top_pt) - 1, 2)]
        push_bldg(bid, h_m, pts)

    # 6. Extract real Dubai trees from trees.bin (int16 triples: x_unit, z_unit, h_dm)
    trees_by_chunk = collections.defaultdict(list)
    if os.path.exists(trees_path):
        tb = open(trees_path, "rb").read()
        for off in range(0, len(tb) - 5, 6):
            tx_u, tz_u, th = struct.unpack_from("<hhh", tb, off)
            tx, tz = to_godot(float(tx_u), float(tz_u), ox, oz)
            if -1200 <= tx <= 1200 and -1000 <= tz <= 900:
                if hits_road(tx, tz, 2.0):
                    continue
                ccx = max(0, min(GRID_DIM - 1, int(math.floor((tx + HALF_WORLD) / CHUNK_SIZE))))
                ccz = max(0, min(GRID_DIM - 1, int(math.floor((tz + HALF_WORLD) / CHUNK_SIZE))))
                if len(trees_by_chunk[(ccx, ccz)]) < 10:
                    sc = max(0.82, min(1.12, (th / 100.0) if th > 20 else 0.96))
                    trees_by_chunk[(ccx, ccz)].append(["tree", round(tx, 1), round(tz, 1), round(sc, 2)])

    # 7. Clip all roads strictly into 16x16 chunk grid (Liang-Barsky) & build intersections/ped/slots
    chunk_roads = collections.defaultdict(list)
    border_stitched = 0
    for seg in raw_segments:
        x0, z0, x1, z1, rw, rt = seg
        min_cx = max(0, min(GRID_DIM - 1, int(math.floor((min(x0, x1) + HALF_WORLD) / CHUNK_SIZE))))
        max_cx = max(0, min(GRID_DIM - 1, int(math.floor((max(x0, x1) + HALF_WORLD) / CHUNK_SIZE))))
        min_cz = max(0, min(GRID_DIM - 1, int(math.floor((min(z0, z1) + HALF_WORLD) / CHUNK_SIZE))))
        max_cz = max(0, min(GRID_DIM - 1, int(math.floor((max(z0, z1) + HALF_WORLD) / CHUNK_SIZE))))
        touches = 0
        for cx in range(min_cx, max_cx + 1):
            for cz in range(min_cz, max_cz + 1):
                cmin_x = -HALF_WORLD + cx * CHUNK_SIZE
                cmax_x = cmin_x + CHUNK_SIZE
                cmin_z = -HALF_WORLD + cz * CHUNK_SIZE
                cmax_z = cmin_z + CHUNK_SIZE
                clipped = clip_segment_rect(x0, z0, x1, z1, cmin_x, cmax_x, cmin_z, cmax_z)
                if clipped:
                    cx0, cz0, cx1, cz1 = clipped
                    chunk_roads[(cx, cz)].append([round(cx0, 2), round(cz0, 2), round(cx1, 2), round(cz1, 2), rw, rt])
                    touches += 1
        if touches > 1:
            border_stitched += touches

    # Showcase-only summary mode
    if args.showcase_only:
        sb = sum(len(v) for (cx, cz), v in candidates_by_chunk.items() if 6 <= cx <= 9 and 6 <= cz <= 9)
        sr = sum(len(v) for (cx, cz), v in chunk_roads.items() if 6 <= cx <= 9 and 6 <= cz <= 9)
        print(f"SHOWCASE 1x1km (chunks 6..9): bldgs={sb}, road_segs={sr}, waters={len(dubai_waters)}, parks={len(dubai_parks)}")
        print(f"Spire pos: {to_godot(6895.0, 7132.0, ox, oz)}, origin lat/lon: {godot_to_latlon(0, 0, ox, oz)}")
        return

    # 8. Assemble all 256 chunks
    chunks_dir = os.path.join(repo_dir, "src/world/data/chunks")
    os.makedirs(chunks_dir, exist_ok=True)
    os.makedirs(os.path.join(repo_dir, "tools/out"), exist_ok=True)

    hlod_buildings = []
    total_buildings = 0
    total_landmarks_3d = 0
    total_intersections = 0
    total_ramps = 0
    roundabouts_total = 0
    curves_total = 0
    district_bldg_counts = collections.Counter()

    # Keep 4 clean urban roundabouts & 6 smooth curved Bezier connectors
    fixed_roundabouts = {
        (7, 7): [{"x": -128.0, "z": -128.0, "radius": 18.0, "width": 11.0}],
        (9, 7): [{"x": 384.0, "z": -128.0, "radius": 19.0, "width": 12.0}],
        (7, 9): [{"x": -128.0, "z": 384.0, "radius": 18.0, "width": 11.0}],
        (9, 9): [{"x": 384.0, "z": 384.0, "radius": 18.0, "width": 11.0}],
    }
    fixed_curves = {
        (10, 11): [{"p0": [360.0, 840.0], "ctrl": [520.0, 930.0], "p2": [680.0, 840.0], "width": 13.0, "road_type": "primary", "segments": 14}],
        (6, 11):  [{"p0": [-680.0, 840.0], "ctrl": [-520.0, 930.0], "p2": [-360.0, 840.0], "width": 13.0, "road_type": "primary", "segments": 14}],
        (8, 5):   [{"p0": [0.0, -760.0], "ctrl": [120.0, -640.0], "p2": [240.0, -520.0], "width": 14.0, "road_type": "primary", "segments": 14}],
        (9, 5):   [{"p0": [240.0, -520.0], "ctrl": [380.0, -490.0], "p2": [480.0, -390.0], "width": 13.0, "road_type": "primary", "segments": 14}],
        (6, 6):   [{"p0": [-480.0, -390.0], "ctrl": [-360.0, -460.0], "p2": [-240.0, -360.0], "width": 12.0, "road_type": "secondary", "segments": 12}],
    }

    for cx in range(GRID_DIM):
        for cz in range(GRID_DIM):
            cmin_x = -HALF_WORLD + cx * CHUNK_SIZE
            cmin_z = -HALF_WORLD + cz * CHUNK_SIZE
            cmax_x = cmin_x + CHUNK_SIZE
            cmax_z = cmin_z + CHUNK_SIZE
            mid_x = 0.5 * (cmin_x + cmax_x)
            mid_z = 0.5 * (cmin_z + cmax_z)
            dist_id, dist_ar = classify_district(mid_x, mid_z)
            in_core = (CORE_BOUNDS[0] <= mid_x <= CORE_BOUNDS[1] and CORE_BOUNDS[2] <= mid_z <= CORE_BOUNDS[3])

            legacy_c = load_git_json(repo_dir, args.legacy_ref, f"src/world/data/chunks/chunk_{cx}_{cz}.json") or {}

            # Roads: Dubai clipped roads (core) + merged outer roads
            roads = list(chunk_roads.get((cx, cz), []))
            if not in_core and not roads:
                roads = list(legacy_c.get("roads", []))
            if len(roads) > 64:
                # Keep widest arterial roads first for mobile vertex/collider budgets
                roads.sort(key=lambda r: float(r[4]), reverse=True)
                roads = roads[:64]

            # Intersections (snapped vertices with degree >= 3)
            vdeg = collections.defaultdict(lambda: [0, 0.0])
            for r in roads:
                for px, pz in ((r[0], r[1]), (r[2], r[3])):
                    k = (round(px / 4.0), round(pz / 4.0))
                    vdeg[k][0] += 1
                    vdeg[k][1] = max(vdeg[k][1], float(r[4]))
            inters = []
            for (kx, kz), (cnt, maxw) in vdeg.items():
                if cnt >= 3:
                    ix, iz = kx * 4.0, kz * 4.0
                    if cmin_x + 8 <= ix <= cmax_x - 8 and cmin_z + 8 <= iz <= cmax_z - 8:
                        inters.append([round(ix, 1), round(iz, 1), round(maxw, 1)])
            inters = inters[:8]

            # Buildings: cohesive Dubai blocks (OBB + real concave building_polys map for non-rectangular footprints)
            b_cap = 48 if dist_id in ("downtown", "commercial") else (38 if dist_id in ("residential", "parkland", "suburbs") else 8)
            picked = sorted(candidates_by_chunk.get((cx, cz), []), key=lambda t: t[0], reverse=True)[:b_cap]
            b_list = [t[1] for t in picked]
            b_polys_raw = [t[2] for t in picked]
            if dist_id in ("parkland", "downtown", "commercial", "residential", "suburbs") and len(b_list) < 22:
                for lb in legacy_c.get("buildings", [])[:24]:
                    if len(b_list) >= 24:
                        break
                    if not hits_road(float(lb[0]), float(lb[1]), 3.5) and not in_water(float(lb[0]), float(lb[1])) and math.hypot(float(lb[0]), float(lb[1]) + 24.5) >= 36.0 and math.hypot(float(lb[0]) - 298.0, float(lb[1]) + 341.0) >= 44.0:
                        b_list.append(lb)
                        b_polys_raw.append(None)
            elif not in_core and len(b_list) < 4:
                for lb in legacy_c.get("buildings", [])[:8]:
                    b_list.append(lb)
                    b_polys_raw.append(None)
            # Landmarks 3D GLBs: preserve outer specialty landmarks + lean Gulf towers/medina buildings in core
            landmarks_3d = []
            placed_coords = set()
            if in_core:
                pool = CORE_GLB_POOL.get(dist_id, CORE_GLB_POOL["commercial"])
                max_lm = 10 if dist_id in ("downtown", "commercial") else 6
                placed = 0
                for b in b_list:
                    if placed >= max_lm:
                        break
                    if math.hypot(b[0], b[1] + 24.5) < 46.0 or math.hypot(b[0] - 298.0, b[1] + 341.0) < 52.0:
                        continue
                    glb = pool[(cx * 7 + cz * 13 + placed) % len(pool)]
                    sc = 0.88 if "tower_" in glb else 0.82
                    ch = min(b[4], 165.0) if "tower_" in glb else min(b[4], 38.0)
                    cw = max(10.0, min(b[2] * 0.72, 34.0))
                    cd = max(10.0, min(b[3] * 0.72, 34.0))
                    landmarks_3d.append([glb, b[0], 0.0, b[1], round(math.degrees(b[5]), 1), sc, 1, round(cw, 1), round(ch, 1), round(cd, 1)])
                    placed_coords.add((b[0], b[1]))
                    placed += 1
                # Prevent procedural box from z-fighting or swallowing its replacement 3D GLB landmark
                kept_b = []
                kept_p = []
                for bi, b in enumerate(b_list):
                    if (b[0], b[1]) not in placed_coords:
                        kept_b.append(b)
                        kept_p.append(b_polys_raw[bi])
                b_list = kept_b
                b_polys_raw = kept_p
                # Inject iconic hero civic landmarks cleanly
                if cx == 8 and cz == 7:
                    landmarks_3d.append(["res://src/assets/cc_by/mega_landmarks/police_station.glb", 215.0, 0.0, -150.0, 0.0, 1.0, 1, 24.0, 14.0, 18.0])
                if cx == 7 and cz == 7:
                    landmarks_3d.append(["res://src/assets/cc_by/mega_landmarks/hospital_main.glb", -195.0, 0.0, -180.0, 90.0, 0.95, 1, 28.0, 22.0, 24.0])
                if cx == 9 and cz == 7:
                    landmarks_3d.append(["res://src/assets/cc_by/mega_landmarks/shop_mall.glb", 380.0, 0.0, -90.0, 0.0, 0.95, 1, 46.0, 18.0, 32.0])
            else:
                landmarks_3d = list(legacy_c.get("landmarks_3d", []))
            building_polys = {}
            for bi, pflat in enumerate(b_polys_raw):
                if pflat:
                    building_polys[str(bi)] = pflat
            for b in b_list:
                hlod_buildings.append([b[0], b[1], b[2], b[3], b[4], b[5], b[6], cx, cz])
            total_buildings += len(b_list)
            district_bldg_counts[dist_id] += len(b_list)
            total_landmarks_3d += len(landmarks_3d)

            # Props: denser street lamps along real boulevards (feeds StreetLightPool!) + Dubai trees.bin entries
            props = list(trees_by_chunk.get((cx, cz), []))[:8]
            for ri, r in enumerate(roads[:12]):
                x0, z0, x1, z1, rw, _ = r
                dx, dz = x1 - x0, z1 - z0
                ln = math.hypot(dx, dz)
                if ln < 18.0:
                    continue
                nx, nz = -dz / ln, dx / ln
                off = rw * 0.5 + 1.45
                ang = round(math.atan2(dx, dz), 3)
                steps = max(1, min(3, int(ln // 42.0)))
                for si in range(steps):
                    t = (si + 0.5) / float(steps)
                    lx, lz = x0 + dx * t, z0 + dz * t
                    side = 1.0 if ((ri + si) % 2 == 0) else -1.0
                    props.append(["lamp", round(lx + nx * off * side, 1), round(lz + nz * off * side, 1), ang])
                if ri % 4 == 0 and len(props) < 20:
                    mx, mz = 0.5 * (x0 + x1), 0.5 * (z0 + z1)
                    props.append(["bus_stop", round(mx - nx * (off + 0.6), 1), round(mz - nz * (off + 0.6), 1), ang])
            props = props[:20]

            # Synchronized sidewalk ped_loops & parked vehicle slots along real roads
            ped_loops = []
            parked_slots = []
            for ri, r in enumerate(roads[:4]):
                x0, z0, x1, z1, rw, _ = r
                dx, dz = x1 - x0, z1 - z0
                ln = math.hypot(dx, dz)
                if ln < 16.0:
                    continue
                nx, nz = -dz / ln, dx / ln
                sw_off = rw * 0.5 + 2.1
                if ri < 2:
                    ped_loops.append([
                        [round(x0 + nx * sw_off, 1), round(z0 + nz * sw_off, 1)],
                        [round(x1 + nx * sw_off, 1), round(z1 + nz * sw_off, 1)],
                    ])
                if ri < 2 and ln >= 28.0:
                    mx, mz = 0.5 * (x0 + x1), 0.5 * (z0 + z1)
                    pk_off = max(2.2, rw * 0.5 - 1.6)
                    parked_slots.append([round(mx + nx * pk_off, 1), round(mz + nz * pk_off, 1), round(math.atan2(dx, dz), 3), dist_id])

            c_parks = [p for p in dubai_parks if cmin_x <= p[0] < cmax_x and cmin_z <= p[1] < cmax_z][:4]
            c_water = [w for w in dubai_waters if cmin_x <= w[0] < cmax_x and cmin_z <= w[1] < cmax_z][:3]
            if not in_core and not c_parks:
                c_parks = list(legacy_c.get("parks", []))
            if not in_core and not c_water:
                c_water = list(legacy_c.get("water", []))

            ramps = list(legacy_c.get("ramps", []))
            total_ramps += len(ramps)
            total_intersections += len(inters)

            chunk_obj = {
                "cx": cx,
                "cz": cz,
                "min_x": cmin_x,
                "min_z": cmin_z,
                "max_x": cmax_x,
                "max_z": cmax_z,
                "district": dist_id,
                "district_ar": dist_ar,
                "roads": roads,
                "buildings": b_list,
                "parks": c_parks,
                "water": c_water,
                "props": props,
                "parked_slots": parked_slots,
                "ped_loops": ped_loops,
                "landmarks_3d": landmarks_3d,
                "ramps": ramps,
                "intersections": inters,
            }
            if building_polys:
                chunk_obj["building_polys"] = building_polys
            if (cx, cz) in fixed_roundabouts:
                chunk_obj["roundabouts"] = fixed_roundabouts[(cx, cz)]
                roundabouts_total += len(fixed_roundabouts[(cx, cz)])
            if (cx, cz) in fixed_curves:
                chunk_obj["curved_roads"] = fixed_curves[(cx, cz)]
                curves_total += len(fixed_curves[(cx, cz)])

            out_path = os.path.join(chunks_dir, f"chunk_{cx}_{cz}.json")
            with open(out_path, "w", encoding="utf-8") as f:
                json.dump(chunk_obj, f, separators=(",", ":"), ensure_ascii=False)

    # 9. Build merged HLOD (Dubai Canal + Burj Lake + legacy coastal beach/ocean/biomes)
    merged_waters = list(dubai_waters) + [w for w in legacy_hlod.get("water", []) if abs(float(w[1])) >= 900.0 or float(w[2]) >= 260.0]
    merged_parks = list(dubai_parks) + [p for p in legacy_hlod.get("parks", []) if max(abs(float(p[0])), abs(float(p[1]))) >= 1020.0]
    biome_zones = legacy_hlod.get("biome_zones", [])

    hlod_obj = {
        "buildings": hlod_buildings,
        "water": merged_waters[:80],
        "parks": merged_parks[:90],
        "biome_zones": biome_zones,
    }
    with open(os.path.join(repo_dir, "src/world/data/city_hlod.json"), "w", encoding="utf-8") as f:
        json.dump(hlod_obj, f, separators=(",", ":"), ensure_ascii=False)

    # Build map_roads summary (keep arteries >= 10m for crisp minimap/world map)
    map_roads = []
    for seg in raw_segments:
        x0, z0, x1, z1, rw, rt = seg
        if rw >= 10.0 and -HALF_WORLD <= x0 <= HALF_WORLD and -HALF_WORLD <= z0 <= HALF_WORLD and -HALF_WORLD <= x1 <= HALF_WORLD and -HALF_WORLD <= z1 <= HALF_WORLD:
            map_roads.append([round(x0, 1), round(z0, 1), round(x1, 1), round(z1, 1), rw, rt])
    map_roads = map_roads[:950]

    origin_lat, origin_lon = godot_to_latlon(0.0, 0.0, ox, oz)
    manifest_obj = {
        "version": "0.17.1",
        "border_stitched_roads": border_stitched,
        "source_attribution": "Map: OpenCities (opencities.dev), (c) OpenStreetMap contributors, data under ODbL 1.0 + Vinish.dev 3D assets (CC BY 4.0) + Poly Haven (CC0 1.0) — Fictional Dubai-inspired Novara",
        "source_origin_latlon": [origin_lat, origin_lon],
        "world_size": WORLD_SIZE,
        "half_world": HALF_WORLD,
        "chunk_size": CHUNK_SIZE,
        "grid_dim": GRID_DIM,
        "total_chunks": GRID_DIM * GRID_DIM,
        "total_buildings": total_buildings,
        "total_landmarks_3d": total_landmarks_3d,
        "total_intersections": total_intersections,
        "total_ramps": total_ramps,
        "roundabouts_count": roundabouts_total,
        "curved_roads_count": curves_total,
        "districts": DISTRICTS,
        "landmarks": HERO_LANDMARKS,
        "map_roads": map_roads,
        "map_parks": merged_parks[:60],
        "map_water": merged_waters[:60],
        "biome_zones": biome_zones,
    }
    with open(os.path.join(repo_dir, "src/world/data/city_manifest.json"), "w", encoding="utf-8") as f:
        json.dump(manifest_obj, f, separators=(",", ":"), ensure_ascii=False)

    summary = {
        "origin_units": [ox, oz],
        "origin_latlon": [origin_lat, origin_lon],
        "novara_spire_godot": list(to_godot(6895.0, 7132.0, ox, oz)),
        "raw_buildings_scanned": total_raw_bldg,
        "skipped_road_or_water": skipped_road,
        "skipped_hub_clearance": skipped_hub,
        "final_buildings": total_buildings,
        "final_landmarks_3d": total_landmarks_3d,
        "border_stitched_roads": border_stitched,
        "dubai_water_polygons": len(dubai_waters),
        "dubai_parks": len(dubai_parks),
        "district_building_counts": dict(district_bldg_counts),
        "source_license": place.get("sources", []),
    }
    with open(os.path.join(repo_dir, "tools/out/dubai_extract_summary.json"), "w", encoding="utf-8") as f:
        json.dump(summary, f, indent=2, ensure_ascii=False)

    print(json.dumps({k: v for k, v in summary.items() if k != "source_license"}, indent=2))


if __name__ == "__main__":
    main()
