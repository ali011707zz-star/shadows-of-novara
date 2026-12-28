#!/usr/bin/env python3
"""
Converts real OpenStreetMap Berlin Mitte 2km x 2km urban geometry (/tmp/berlin_mitte_osm.json, ODbL 1.0)
into a chunked 8x8 (256m) Novara city dataset under src/world/data/.
Zero real-world Berlin brand names or street names are retained; all districts & landmarks use fictional Novara identity.
"""
import json, math, os, random

OSM_PATH = "/tmp/berlin_mitte_osm.json"
OUT_DIR = "/tmp/shadows-of-novara/src/world/data"
CHUNKS_DIR = os.path.join(OUT_DIR, "chunks")
os.makedirs(CHUNKS_DIR, exist_ok=True)

CHUNK_SIZE = 256.0
GRID_DIM = 8
HALF_WORLD = (CHUNK_SIZE * GRID_DIM) * 0.5  # 1024.0 m -> 2048m x 2048m

REF_LAT = 52.5210
REF_LON = 13.4100
METERS_PER_LAT = 111320.0
METERS_PER_LON = 111320.0 * math.cos(math.radians(REF_LAT))

def latlon_to_xz(lat, lon):
    x = (lon - REF_LON) * METERS_PER_LON
    z = -(lat - REF_LAT) * METERS_PER_LAT
    return x, z

def clamp_chunk(val):
    idx = int(math.floor((val + HALF_WORLD) / CHUNK_SIZE))
    return max(0, min(GRID_DIM - 1, idx))

def get_district(x, z):
    if z > 420.0 or (abs(x + 0.72 * z - 80.0) < 125.0 and z > 100.0):
        return "marina"
    if abs(x) > 780.0 or abs(z) > 780.0:
        return "highway"
    if x < -420.0 and z < -180.0:
        return "suburbs"
    if x < -420.0 and z >= -180.0:
        return "residential"
    if x > 420.0 and z > -140.0:
        return "industrial"
    if x > 140.0 and z < -280.0:
        return "parkland"
    if abs(x) < 280.0 and z < -80.0:
        return "downtown"
    if x >= 80.0 and abs(z) <= 280.0:
        return "commercial"
    return "residential"

def compute_obb(pts):
    n = len(pts)
    if n < 3:
        return None
    if pts[0] == pts[-1] and n > 3:
        pts = pts[:-1]
        n = len(pts)
    edges = []
    for i in range(n):
        x1, z1 = pts[i]
        x2, z2 = pts[(i + 1) % n]
        dx, dz = x2 - x1, z2 - z1
        l2 = dx * dx + dz * dz
        if l2 > 0.25:
            edges.append((l2, math.atan2(dz, dx)))
    if not edges:
        return None
    edges.sort(reverse=True)
    best = None
    seen_angles = set()
    for _, ang in edges[:12]:
        key = round((ang % (math.pi * 0.5)), 2)
        if key in seen_angles:
            continue
        seen_angles.add(key)
        ca, sa = math.cos(-ang), math.sin(-ang)
        min_u = min_v = 1e18
        max_u = max_v = -1e18
        for px, pz in pts:
            u = px * ca - pz * sa
            v = px * sa + pz * ca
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
            ca2, sa2 = math.cos(ang), math.sin(ang)
            cx = cu * ca2 - cv * sa2
            cz = cu * sa2 + cv * ca2
            best = (area, cx, cz, w, d, ang)
    return best

def parse_height(tags, district, area):
    h_str = tags.get("height") or tags.get("building:height")
    if h_str:
        try:
            val = float("".join(c for c in h_str.split()[0] if c.isdigit() or c == "."))
            if 3.0 <= val <= 140.0:
                return min(val, 92.0)
        except Exception:
            pass
    lvl_str = tags.get("building:levels")
    if lvl_str:
        try:
            lvls = float(lvl_str.split(";")[0])
            if 1.0 <= lvls <= 35.0:
                return min(lvls * 3.6 + 1.5, 88.0)
        except Exception:
            pass
    h_hash = (int(abs(area * 13.7)) % 100) / 100.0
    if district == "downtown":
        return 24.0 + h_hash * 52.0
    elif district == "commercial":
        return 14.0 + h_hash * 22.0
    elif district == "industrial":
        return 9.0 + h_hash * 9.0
    elif district == "suburbs":
        return 7.5 + h_hash * 6.0
    elif district == "marina":
        return 11.0 + h_hash * 18.0
    elif district == "parkland":
        return 7.0 + h_hash * 7.0
    return 12.0 + h_hash * 16.0

def point_seg_dist2(px, pz, x1, z1, x2, z2):
    dx, dz = x2 - x1, z2 - z1
    l2 = dx * dx + dz * dz
    if l2 < 1e-6:
        return (px - x1) ** 2 + (pz - z1) ** 2
    t = max(0.0, min(1.0, ((px - x1) * dx + (pz - z1) * dz) / l2))
    qx, qz = x1 + t * dx, z1 + t * dz
    return (px - qx) ** 2 + (pz - qz) ** 2

print("Loading OSM JSON...")
with open(OSM_PATH, "r", encoding="utf-8") as f:
    osm = json.load(f)

nodes = {}
ways = []
for el in osm.get("elements", []):
    t = el.get("type")
    if t == "node":
        nodes[el["id"]] = latlon_to_xz(el["lat"], el["lon"])
    elif t == "way":
        ways.append(el)

print(f"Parsed {len(nodes)} nodes, {len(ways)} ways.")

chunks = {}
for cx in range(GRID_DIM):
    for cz in range(GRID_DIM):
        chunks[(cx, cz)] = {
            "cx": cx, "cz": cz,
            "min_x": -HALF_WORLD + cx * CHUNK_SIZE,
            "min_z": -HALF_WORLD + cz * CHUNK_SIZE,
            "roads": [],
            "buildings": [],
            "parks": [],
            "water": [],
            "props": [],
            "parked_slots": [],
            "ped_loops": []
        }

ROAD_WIDTHS = {
    "motorway": 18.0, "trunk": 17.0, "primary": 15.0, "secondary": 13.0,
    "tertiary": 11.0, "residential": 9.5, "unclassified": 9.0, "living_street": 8.0, "service": 7.0
}
map_roads = []
arterial_segs = []

def add_road_seg(x1, z1, x2, z2, width, kind):
    if max(abs(x1), abs(x2), abs(z1), abs(z2)) > HALF_WORLD - 12.0:
        return
    seg_len = math.hypot(x2 - x1, z2 - z1)
    if seg_len < 3.0:
        return
    steps = max(1, int(math.ceil(seg_len / 80.0)))
    for s in range(steps):
        t0 = s / steps
        t1 = (s + 1) / steps
        ax = x1 + (x2 - x1) * t0
        az = z1 + (z2 - z1) * t0
        bx = x1 + (x2 - x1) * t1
        bz = z1 + (z2 - z1) * t1
        seg_obj = [round(ax, 1), round(az, 1), round(bx, 1), round(bz, 1), round(width, 1), kind]
        cmin_x = clamp_chunk(min(ax, bx) - 2.0)
        cmax_x = clamp_chunk(max(ax, bx) + 2.0)
        cmin_z = clamp_chunk(min(az, bz) - 2.0)
        cmax_z = clamp_chunk(max(az, bz) + 2.0)
        for cx in range(cmin_x, cmax_x + 1):
            for cz in range(cmin_z, cmax_z + 1):
                chunks[(cx, cz)]["roads"].append(seg_obj)
    if width >= 10.5:
        map_roads.append([round(x1, 1), round(z1, 1), round(x2, 1), round(z2, 1), round(width, 1), kind])
    if width >= 11.0:
        arterial_segs.append((x1, z1, x2, z2, width * 0.5 + 3.2))

# Guaranteed Novara Grand Cross Boulevards + Outer Ring Highway + Midtown Ring
add_road_seg(0.0, -920.0, 0.0, 920.0, 16.0, "primary")
add_road_seg(-920.0, 0.0, 920.0, 0.0, 16.0, "primary")
add_road_seg(-840.0, -840.0, 840.0, -840.0, 18.0, "highway")
add_road_seg(840.0, -840.0, 840.0, 840.0, 18.0, "highway")
add_road_seg(840.0, 840.0, -840.0, 840.0, 18.0, "highway")
add_road_seg(-840.0, 840.0, -840.0, -840.0, 18.0, "highway")
add_road_seg(-360.0, -360.0, 360.0, -360.0, 14.0, "secondary")
add_road_seg(360.0, -360.0, 360.0, 360.0, 14.0, "secondary")
add_road_seg(360.0, 360.0, -360.0, 360.0, 14.0, "secondary")
add_road_seg(-360.0, 360.0, -360.0, -360.0, 14.0, "secondary")

osm_road_count = 0
for w in ways:
    tags = w.get("tags", {})
    hw = tags.get("highway")
    if hw not in ROAD_WIDTHS:
        continue
    nd_ids = w.get("nodes", [])
    pts = [nodes[nid] for nid in nd_ids if nid in nodes]
    if len(pts) < 2:
        continue
    width = ROAD_WIDTHS[hw]
    kind = "highway" if hw in ("motorway", "trunk") else ("primary" if hw == "primary" else ("secondary" if hw in ("secondary", "tertiary") else "local"))
    simp = [pts[0]]
    for p in pts[1:]:
        if math.hypot(p[0] - simp[-1][0], p[1] - simp[-1][1]) >= 14.0:
            simp.append(p)
    if simp[-1] != pts[-1]:
        simp.append(pts[-1])
    for i in range(len(simp) - 1):
        x1, z1 = simp[i]
        x2, z2 = simp[i + 1]
        mx, mz = 0.5 * (x1 + x2), 0.5 * (z1 + z2)
        if abs(mx) < 48.0 and abs(mz) < 48.0:
            continue
        add_road_seg(x1, z1, x2, z2, width, kind)
        osm_road_count += 1

print(f"Added {osm_road_count} Berlin-derived OSM road segments + Novara boulevards (map_roads={len(map_roads)}).")

hlod_parks = []
hlod_water = []
for w in ways:
    tags = w.get("tags", {})
    is_park = tags.get("leisure") in ("park", "garden") or tags.get("landuse") in ("grass", "meadow", "recreation_ground")
    is_water = tags.get("waterway") in ("river", "canal") or tags.get("natural") == "water"
    if not (is_park or is_water):
        continue
    pts = [nodes[nid] for nid in w.get("nodes", []) if nid in nodes]
    if len(pts) < 2:
        continue
    if is_water and len(pts) >= 2 and pts[0] != pts[-1]:
        for i in range(len(pts) - 1):
            x1, z1 = pts[i]
            x2, z2 = pts[i + 1]
            if max(abs(x1), abs(x2), abs(z1), abs(z2)) > HALF_WORLD - 20.0:
                continue
            mx, mz = 0.5 * (x1 + x2), 0.5 * (z1 + z2)
            if abs(mx) < 70.0 and abs(mz) < 70.0:
                continue
            wobj = [round(x1, 1), round(z1, 1), round(x2, 1), round(z2, 1), 36.0]
            chunks[(clamp_chunk(mx), clamp_chunk(mz))]["water"].append(wobj)
            hlod_water.append(wobj)
    elif len(pts) >= 3:
        obb = compute_obb(pts)
        if not obb:
            continue
        area, cx, cz, pw, pd, ang = obb
        if max(abs(cx), abs(cz)) > HALF_WORLD - 30.0 or pw < 10.0 or pd < 10.0:
            continue
        if abs(cx) < 62.0 and abs(cz) < 62.0:
            continue
        pw = min(pw, 160.0)
        pd = min(pd, 160.0)
        pobj = [round(cx, 1), round(cz, 1), round(pw, 1), round(pd, 1), round(ang, 3)]
        if is_water:
            chunks[(clamp_chunk(cx), clamp_chunk(cz))]["water"].append(pobj)
            hlod_water.append(pobj)
        else:
            chunks[(clamp_chunk(cx), clamp_chunk(cz))]["parks"].append(pobj)
            hlod_parks.append(pobj)

extra_parks = [
    [220.0, -440.0, 130.0, 95.0, 0.0],
    [380.0, -520.0, 120.0, 110.0, 0.12],
    [-260.0, 480.0, 110.0, 80.0, 0.0],
    [180.0, 620.0, 140.0, 72.0, 0.0],
]
for ep in extra_parks:
    chunks[(clamp_chunk(ep[0]), clamp_chunk(ep[1]))]["parks"].append(ep)
    hlod_parks.append(ep)

STYLES_BY_DISTRICT = {
    "downtown": ["glass_tower", "modern_concrete", "steel_office"],
    "commercial": ["terracotta_shop", "plaster_warm", "modern_concrete"],
    "residential": ["sand_apt", "plaster_warm", "terracotta_shop"],
    "industrial": ["industrial_bay", "concrete_dark", "steel_office"],
    "marina": ["plaster_warm", "glass_tower", "sand_apt"],
    "parkland": ["sand_apt", "plaster_warm"],
    "suburbs": ["sand_apt", "terracotta_shop"],
    "highway": ["industrial_bay", "modern_concrete"],
}

bldg_count = 0
hlod_buildings = []

for w in ways:
    tags = w.get("tags", {})
    if "building" not in tags:
        continue
    pts = [nodes[nid] for nid in w.get("nodes", []) if nid in nodes]
    if len(pts) < 3:
        continue
    obb = compute_obb(pts)
    if not obb:
        continue
    area, cx, cz, bw, bd, ang = obb
    if abs(cx) > HALF_WORLD - 42.0 or abs(cz) > HALF_WORLD - 42.0:
        continue
    if abs(cx) < 58.0 and abs(cz) < 58.0:
        continue
    if abs(cx) < 22.0 and abs(cz) < 950.0:
        continue
    if abs(cz) < 22.0 and abs(cx) < 950.0:
        continue
    if abs(abs(cx) - 840.0) < 24.0 or abs(abs(cz) - 840.0) < 24.0:
        continue
    if abs(abs(cx) - 360.0) < 18.0 or abs(abs(cz) - 360.0) < 18.0:
        continue

    bw = max(8.0, min(bw, 48.0))
    bd = max(8.0, min(bd, 48.0))
    rad = 0.5 * math.hypot(bw, bd)
    if rad > 36.0:
        scale = 36.0 / rad
        bw *= scale
        bd *= scale
        rad = 36.0

    blocked = False
    for rx1, rz1, rx2, rz2, clear_r in arterial_segs:
        if cx < min(rx1, rx2) - rad - clear_r or cx > max(rx1, rx2) + rad + clear_r:
            continue
        if cz < min(rz1, rz2) - rad - clear_r or cz > max(rz1, rz2) + rad + clear_r:
            continue
        if point_seg_dist2(cx, cz, rx1, rz1, rx2, rz2) < (clear_r + min(bw, bd) * 0.42) ** 2:
            blocked = True
            break
    if blocked:
        continue

    district = get_district(cx, cz)
    h = parse_height(tags, district, bw * bd)
    styles = STYLES_BY_DISTRICT[district]
    style = styles[(int(abs(cx * 7 + cz * 13)) % len(styles))]
    has_awning = 1 if (district in ("commercial", "downtown", "marina") and (int(abs(cx + cz)) % 3 == 0)) else 0
    roof_type = 2 if (h >= 38.0 and district == "downtown") else (1 if (int(abs(cx * 3 + cz)) % 4 == 0) else 0)

    bobj = [round(cx, 1), round(cz, 1), round(bw, 1), round(bd, 1), round(h, 1), round(ang, 3), style, district, has_awning, roof_type]
    cxi, czi = clamp_chunk(cx), clamp_chunk(cz)
    chunks[(cxi, czi)]["buildings"].append(bobj)
    bldg_count += 1

    if h >= 22.0 or (bldg_count % 5 == 0 and h >= 14.0):
        hlod_buildings.append([round(cx, 1), round(cz, 1), round(bw, 1), round(bd, 1), round(h, 1), round(ang, 3), style])

rng = random.Random(20260401)
for cxi in range(GRID_DIM):
    for czi in range(GRID_DIM):
        ch = chunks[(cxi, czi)]
        if len(ch["buildings"]) < 10:
            x0, z0 = ch["min_x"] + 28.0, ch["min_z"] + 28.0
            for gx in range(3):
                for gz in range(3):
                    bx = x0 + gx * 74.0 + rng.uniform(-8.0, 8.0)
                    bz = z0 + gz * 74.0 + rng.uniform(-8.0, 8.0)
                    if abs(bx) < 62.0 and abs(bz) < 62.0:
                        continue
                    if abs(bx) < 26.0 or abs(bz) < 26.0:
                        continue
                    if abs(abs(bx) - 840.0) < 28.0 or abs(abs(bz) - 840.0) < 28.0:
                        continue
                    if abs(abs(bx) - 360.0) < 22.0 or abs(abs(bz) - 360.0) < 22.0:
                        continue
                    dist = get_district(bx, bz)
                    bw = rng.uniform(16.0, 30.0)
                    bd = rng.uniform(16.0, 28.0)
                    bh = parse_height({}, dist, bw * bd)
                    styles = STYLES_BY_DISTRICT[dist]
                    st = rng.choice(styles)
                    bobj = [round(bx, 1), round(bz, 1), round(bw, 1), round(bd, 1), round(bh, 1), 0.0, st, dist, 1 if dist == "commercial" else 0, 2 if bh > 38.0 else 0]
                    ch["buildings"].append(bobj)
                    bldg_count += 1
                    if bh >= 22.0:
                        hlod_buildings.append([round(bx, 1), round(bz, 1), round(bw, 1), round(bd, 1), round(bh, 1), 0.0, st])

for (cxi, czi), ch in chunks.items():
    x0, z0 = ch["min_x"], ch["min_z"]
    cx_mid, cz_mid = x0 + CHUNK_SIZE * 0.5, z0 + CHUNK_SIZE * 0.5
    dist = get_district(cx_mid, cz_mid)
    road_sample = ch["roads"][:10]
    prop_count = 0
    for idx, r in enumerate(road_sample):
        x1, z1, x2, z2, rw, rkind = r
        dx, dz = x2 - x1, z2 - z1
        seg_l = math.hypot(dx, dz)
        if seg_l < 16.0:
            continue
        nx, nz = -dz / seg_l, dx / seg_l
        mx, mz = 0.5 * (x1 + x2), 0.5 * (z1 + z2)
        side_off = rw * 0.5 + 2.4
        px, pz = mx + nx * side_off, mz + nz * side_off
        if abs(px) < 42.0 and abs(pz) < 42.0:
            continue
        ang = math.atan2(dx, dz)
        if prop_count < 8:
            ch["props"].append(["lamp", round(px, 1), round(pz, 1), round(ang, 2)])
            prop_count += 1
        if prop_count < 14 and (idx % 2 == 0 or dist in ("parkland", "suburbs", "marina", "residential")):
            tx, tz = mx - nx * (side_off + 1.8), mz - nz * (side_off + 1.8)
            if not (abs(tx) < 42.0 and abs(tz) < 42.0):
                ch["props"].append(["tree", round(tx, 1), round(tz, 1), round(rng.uniform(0.85, 1.35), 2)])
                prop_count += 1
        if idx == 0 and rkind in ("primary", "secondary"):
            ch["props"].append(["bus_stop", round(x1 + nx * (side_off + 1.2), 1), round(z1 + nz * (side_off + 1.2), 1), round(ang, 2)])
            ch["props"].append(["traffic_light", round(x2 + nx * side_off, 1), round(z2 + nz * side_off, 1), round(ang, 2)])
        if len(ch["parked_slots"]) < 2 and seg_l >= 28.0 and rkind != "highway":
            sx, sz = mx + nx * (rw * 0.5 - 1.5), mz + nz * (rw * 0.5 - 1.5)
            if abs(sx) > 36.0 or abs(sz) > 36.0:
                ch["parked_slots"].append([round(sx, 1), round(sz, 1), round(ang, 3), dist])
        if len(ch["ped_loops"]) < 2 and seg_l >= 26.0 and rkind != "highway":
            off = rw * 0.5 + 2.1
            ch["ped_loops"].append([
                [round(x1 + nx * off, 1), round(z1 + nz * off, 1)],
                [round(x2 + nx * off, 1), round(z2 + nz * off, 1)],
            ])

total_chunk_bytes = 0
for (cxi, czi), ch in chunks.items():
    p = os.path.join(CHUNKS_DIR, f"chunk_{cxi}_{czi}.json")
    s = json.dumps(ch, separators=(",", ":"))
    with open(p, "w", encoding="utf-8") as f:
        f.write(s)
    total_chunk_bytes += len(s)

DISTRICTS = [
    {"id": "downtown", "name_ar": "وسط المدينة — أبراج نوفارا", "center": [0.0, -240.0], "color": [0.24, 0.52, 0.88]},
    {"id": "commercial", "name_ar": "الحي التجاري — ساحة النور", "center": [260.0, 40.0], "color": [0.92, 0.64, 0.24]},
    {"id": "residential", "name_ar": "الحي السكني — المرجان", "center": [-320.0, 140.0], "color": [0.84, 0.44, 0.36]},
    {"id": "industrial", "name_ar": "المنطقة الصناعية — الميناء", "center": [600.0, 260.0], "color": [0.56, 0.58, 0.62]},
    {"id": "marina", "name_ar": "الكورنيش والمارينا", "center": [60.0, 620.0], "color": [0.18, 0.72, 0.86]},
    {"id": "parkland", "name_ar": "حديقة نوفارا الكبرى", "center": [300.0, -480.0], "color": [0.28, 0.76, 0.42]},
    {"id": "suburbs", "name_ar": "ضواحي نوفارا الهادئة", "center": [-600.0, -420.0], "color": [0.58, 0.78, 0.44]},
    {"id": "highway", "name_ar": "الطريق السريع الدائري", "center": [0.0, -840.0], "color": [0.46, 0.50, 0.58]},
]

LANDMARKS = [
    {"id": "salim_garage", "name_ar": "مرآب سليم", "district": "downtown", "pos": [0.0, -24.5]},
    {"id": "novara_spire", "name_ar": "برج نوفارا المركزي", "district": "downtown", "pos": [0.0, -260.0]},
    {"id": "noor_plaza", "name_ar": "ساحة النور التجارية", "district": "commercial", "pos": [260.0, 0.0]},
    {"id": "grand_park", "name_ar": "الحديقة الكبرى", "district": "parkland", "pos": [260.0, -460.0]},
    {"id": "marina_pier", "name_ar": "مرسى الكورنيش", "district": "marina", "pos": [0.0, 640.0]},
    {"id": "marjan_quarter", "name_ar": "حي المرجان السكني", "district": "residential", "pos": [-360.0, 120.0]},
    {"id": "east_port", "name_ar": "الميناء الصناعي", "district": "industrial", "pos": [620.0, 240.0]},
    {"id": "north_highway", "name_ar": "محور الشمال السريع", "district": "highway", "pos": [0.0, -840.0]},
    {"id": "west_villas", "name_ar": "ضاحية التلال الغربية", "district": "suburbs", "pos": [-620.0, -360.0]},
    {"id": "south_bridge", "name_ar": "جسر الضفاف الجنوبي", "district": "marina", "pos": [360.0, 560.0]},
]

manifest = {
    "version": "0.12.0",
    "source_attribution": "Urban layout derived from OpenStreetMap Berlin Mitte (ODbL 1.0) — Fictional Novara Identity",
    "world_size": CHUNK_SIZE * GRID_DIM,
    "half_world": HALF_WORLD,
    "chunk_size": CHUNK_SIZE,
    "grid_dim": GRID_DIM,
    "total_chunks": GRID_DIM * GRID_DIM,
    "total_buildings": bldg_count,
    "districts": DISTRICTS,
    "landmarks": LANDMARKS,
    "map_roads": map_roads[:750],
    "map_parks": hlod_parks[:80],
    "map_water": hlod_water[:120],
}
with open(os.path.join(OUT_DIR, "city_manifest.json"), "w", encoding="utf-8") as f:
    json.dump(manifest, f, separators=(",", ":"))

hlod = {
    "buildings": hlod_buildings[:420],
    "parks": hlod_parks[:80],
    "water": hlod_water[:120],
}
with open(os.path.join(OUT_DIR, "city_hlod.json"), "w", encoding="utf-8") as f:
    json.dump(hlod, f, separators=(",", ":"))

print(f"DONE! 64 chunks written ({total_chunk_bytes/1024:.1f} KB total) | Buildings={bldg_count} | HLOD skyline={len(hlod['buildings'])} | Parks={len(hlod['parks'])} | Water={len(hlod['water'])}")
