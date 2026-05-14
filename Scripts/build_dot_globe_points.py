#!/usr/bin/env python3
"""Phase 6A.2 — Generate `DotGlobePoints.json` for the Season Globe.

Produces ~2500 (lat, lng) points distributed across continents using a
Fibonacci spiral on the unit sphere filtered against hand-crafted continent
polygons. No third-party Python dependencies. Pure stdlib.

The polygons are coarse coastlines of the major landmasses — accurate enough
for a stylised dot globe at 600x600 px, with no concern about minor islands.

Usage::

    python3 Scripts/build_dot_globe_points.py --target 2500 \\
        --output PITLINE/Resources/DotGlobePoints.json

Output JSON shape::

    {
      "schemaVersion": 1,
      "generated": "2026-05-14T...Z",
      "fibonacciSampleCount": 9000,
      "points": [[lat, lng], [lat, lng], ...]
    }
"""
from __future__ import annotations

import argparse
import datetime as dt
import json
import math
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent

# ----------------------------------------------------------------------------
# Continent polygons. Each entry is a list of (lat, lng) vertices. Coarse but
# recognisable at low render density. Holes (lakes, seas) are NOT modelled —
# they would just remove a handful of dots from the centre of e.g. Australia.
# ----------------------------------------------------------------------------

CONTINENTS: dict[str, list[tuple[float, float]]] = {
    # North America (mainland + Mexico)
    "north_america": [
        (71, -157), (70, -141), (69, -127), (60, -111), (49, -95),
        (49, -82), (45, -73), (43, -66), (40, -73), (35, -76),
        (31, -81), (25, -80), (22, -86), (18, -88), (14, -91),
        (15, -97), (20, -106), (23, -110), (32, -117), (40, -124),
        (48, -125), (55, -132), (60, -148), (65, -163), (71, -157),
    ],
    # Greenland
    "greenland": [
        (83, -32), (81, -16), (77, -17), (70, -22), (60, -43),
        (60, -48), (66, -54), (72, -56), (78, -68), (82, -55),
        (83, -32),
    ],
    # Central + South America (one polygon — Panama just included)
    "south_america": [
        (12, -72), (11, -65), (10, -60), (5, -52), (0, -49),
        (-5, -36), (-15, -39), (-24, -43), (-34, -51), (-40, -62),
        (-50, -68), (-55, -67), (-54, -71), (-46, -73), (-37, -73),
        (-28, -71), (-18, -71), (-10, -78), (-3, -80), (4, -77),
        (8, -77), (12, -72),
    ],
    # Europe (very rough — includes British isles separately)
    "europe": [
        (71, 28), (70, 23), (68, 15), (62, 5), (58, 8),
        (54, 9), (51, 3), (48, -2), (44, -2), (40, -9),
        (37, -7), (37, -2), (37, 4), (40, 15), (41, 19),
        (37, 21), (36, 28), (40, 28), (41, 41), (45, 41),
        (52, 41), (61, 35), (66, 30), (71, 28),
    ],
    # British Isles
    "british_isles": [
        (58, -5), (58, -1), (55, 1), (53, 1), (51, 2),
        (51, -1), (50, -5), (54, -5), (55, -8), (55, -5),
        (58, -5),
    ],
    # Africa
    "africa": [
        (37, -6), (37, 11), (33, 22), (32, 33), (22, 36),
        (16, 41), (11, 51), (1, 42), (-10, 41), (-19, 35),
        (-26, 32), (-34, 25), (-35, 19), (-30, 16), (-22, 14),
        (-15, 12), (-8, 13), (1, 9), (5, 6), (5, -1),
        (5, -8), (10, -15), (15, -17), (20, -17), (28, -13),
        (33, -8), (35, -6), (37, -6),
    ],
    # Madagascar
    "madagascar": [
        (-12, 49), (-15, 50), (-22, 48), (-25, 45), (-22, 43),
        (-15, 46), (-12, 49),
    ],
    # Asia (massive — careful to not overlap Europe)
    "asia": [
        (66, 30), (75, 60), (78, 105), (75, 145), (66, 170),
        (60, 180), (58, 162), (54, 142), (45, 137), (40, 140),
        (35, 130), (31, 122), (22, 115), (20, 110), (10, 105),
        (1, 103), (8, 98), (15, 95), (22, 90), (21, 87),
        (8, 78), (8, 73), (22, 70), (25, 60), (15, 50),
        (24, 38), (28, 35), (37, 28), (40, 28), (45, 35),
        (50, 45), (55, 50), (60, 60), (66, 30),
    ],
    # Indonesia / Borneo / Sumatra cluster (simplified)
    "indonesia": [
        (5, 95), (-2, 102), (-7, 105), (-9, 116), (-8, 124),
        (-10, 140), (-4, 141), (3, 128), (5, 119), (6, 117),
        (1, 110), (5, 100), (5, 95),
    ],
    # Australia
    "australia": [
        (-11, 142), (-13, 135), (-14, 130), (-15, 124), (-22, 114),
        (-26, 113), (-35, 115), (-38, 125), (-39, 141), (-39, 146),
        (-37, 150), (-32, 153), (-25, 153), (-19, 147), (-15, 144),
        (-11, 142),
    ],
    # New Zealand (two rough islands as one polygon)
    "new_zealand": [
        (-34, 173), (-37, 175), (-41, 175), (-46, 169), (-47, 167),
        (-45, 168), (-41, 172), (-37, 174), (-34, 173),
    ],
    # Japan
    "japan": [
        (45, 142), (41, 141), (38, 141), (35, 140), (33, 132),
        (34, 130), (38, 138), (43, 141), (45, 142),
    ],
    # Antarctica (a ring around the south pole, approximated as polygon points
    # at latitude -65 walking longitudes -180..180)
    "antarctica": [(-65, lon) for lon in range(-180, 181, 20)] + [
        (-70, 180), (-75, 150), (-78, 100), (-80, 50), (-78, 0),
        (-75, -50), (-72, -100), (-70, -150), (-65, -180),
    ],
}


def point_in_polygon(lat: float, lng: float, poly: list[tuple[float, float]]) -> bool:
    """Ray-casting point-in-polygon. Lat/lng polygon vertices in degrees."""
    inside = False
    n = len(poly)
    j = n - 1
    for i in range(n):
        lat_i, lng_i = poly[i]
        lat_j, lng_j = poly[j]
        if ((lng_i > lng) != (lng_j > lng)):
            t = (lng - lng_i) / (lng_j - lng_i)
            if lat < lat_i + t * (lat_j - lat_i):
                inside = not inside
        j = i
    return inside


def is_on_land(lat: float, lng: float) -> bool:
    for poly in CONTINENTS.values():
        if point_in_polygon(lat, lng, poly):
            return True
    return False


# ----------------------------------------------------------------------------
# Phase 6A.13 — Natural Earth GeoJSON ingestion.
# When the caller passes `--natural-earth path/to/ne_50m_land.geojson`, the
# script swaps the hand-drawn polygons above for the real coastline data.
# Pure stdlib (json + ray casting); no Pillow / shapely / gdal dependency.
# ----------------------------------------------------------------------------


def load_natural_earth_polygons(path: Path) -> list[tuple[tuple[float, float, float, float],
                                                           list[tuple[float, float]]]]:
    """Parse a Natural Earth GeoJSON FeatureCollection into a list of
    (bounding_box, ring) pairs. The bounding box is `(min_lat, min_lng,
    max_lat, max_lng)` and is used to short-circuit point-in-polygon tests.

    Rings come from outer rings of Polygon / MultiPolygon features only;
    inner rings (holes) are dropped — they would only remove a few dots from
    landlocked lakes, not worth the complexity for a stylised dot globe.

    Vertices are returned as (lat, lng) tuples to match the existing
    `point_in_polygon` signature.
    """
    raw = json.loads(path.read_text(encoding="utf-8"))
    rings: list[tuple[tuple[float, float, float, float], list[tuple[float, float]]]] = []

    def add_ring(coords: list[list[float]]) -> None:
        # GeoJSON coords are [lng, lat]; flip to (lat, lng).
        ring = [(p[1], p[0]) for p in coords if len(p) >= 2]
        if len(ring) < 3:
            return
        lats = [v[0] for v in ring]
        lngs = [v[1] for v in ring]
        bbox = (min(lats), min(lngs), max(lats), max(lngs))
        rings.append((bbox, ring))

    for feature in raw.get("features", []):
        geom = feature.get("geometry") or {}
        gtype = geom.get("type")
        coords = geom.get("coordinates")
        if gtype == "Polygon" and coords:
            add_ring(coords[0])
        elif gtype == "MultiPolygon" and coords:
            for polygon in coords:
                if polygon:
                    add_ring(polygon[0])
    return rings


def is_on_land_natural_earth(lat: float, lng: float,
                             rings: list[tuple[tuple[float, float, float, float],
                                                list[tuple[float, float]]]]) -> bool:
    for (min_lat, min_lng, max_lat, max_lng), ring in rings:
        if lat < min_lat or lat > max_lat or lng < min_lng or lng > max_lng:
            continue
        if point_in_polygon(lat, lng, ring):
            return True
    return False


def fibonacci_sphere(n: int) -> list[tuple[float, float]]:
    """Generate n points evenly distributed on a unit sphere, returned as
    (latitude, longitude) tuples in degrees."""
    points: list[tuple[float, float]] = []
    golden = math.pi * (3.0 - math.sqrt(5.0))  # ~2.39996
    for i in range(n):
        y = 1.0 - (i / float(n - 1)) * 2.0  # y in [-1, 1]
        radius = math.sqrt(1.0 - y * y)
        theta = golden * i
        x = math.cos(theta) * radius
        z = math.sin(theta) * radius
        lat = math.degrees(math.asin(y))
        lng = math.degrees(math.atan2(z, x))
        points.append((lat, lng))
    return points


def build(target: int, oversample: float,
          natural_earth: Path | None) -> tuple[list[tuple[float, float]], int, str]:
    sample_count = max(int(target * oversample), target * 3)
    samples = fibonacci_sphere(sample_count)
    if natural_earth is not None:
        rings = load_natural_earth_polygons(natural_earth)
        if not rings:
            raise RuntimeError(f"no polygons parsed from {natural_earth}")
        land = [(lat, lng) for lat, lng in samples
                if is_on_land_natural_earth(lat, lng, rings)]
        source = f"natural_earth:{natural_earth.name}:{len(rings)}rings"
    else:
        land = [(lat, lng) for lat, lng in samples if is_on_land(lat, lng)]
        source = "hand_drawn_polygons"
    return land, sample_count, source


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--target", type=int, default=2500,
                        help="Approximate number of land dots to produce.")
    parser.add_argument("--oversample", type=float, default=4.0,
                        help="Fibonacci samples per target dot.")
    parser.add_argument("--natural-earth", type=Path, default=None,
                        help="Optional path to Natural Earth ne_*_land.geojson. "
                             "If provided, replaces the hand-drawn continent "
                             "polygons with real coastlines. Download from: "
                             "https://raw.githubusercontent.com/nvkelso/"
                             "natural-earth-vector/master/geojson/"
                             "ne_50m_land.geojson")
    parser.add_argument("--output", type=Path,
                        default=REPO_ROOT / "PITLINE" / "Resources" / "DotGlobePoints.json")
    args = parser.parse_args()

    points, sampled, source = build(args.target, args.oversample, args.natural_earth)
    # Round to 4 decimals (~11m precision) to keep JSON compact
    rounded = [[round(lat, 4), round(lng, 4)] for lat, lng in points]
    payload = {
        "schemaVersion": 1,
        "generated": dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "fibonacciSampleCount": sampled,
        "landSource": source,
        "points": rounded,
    }
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(payload, ensure_ascii=False) + "\n",
                            encoding="utf-8")
    size_kb = args.output.stat().st_size / 1024
    print(f"wrote {args.output.relative_to(REPO_ROOT)}")
    print(f"  land source: {source}")
    print(f"  land points: {len(rounded)}  (target {args.target})")
    print(f"  sampled:     {sampled}")
    print(f"  size:        {size_kb:.1f} KB")
    return 0


if __name__ == "__main__":
    sys.exit(main())
