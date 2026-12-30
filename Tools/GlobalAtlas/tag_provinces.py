#!/usr/bin/env python3
"""Tag bundled city points with their Natural Earth admin-1 province.

The province name and code come from Natural Earth's
`ne_50m_admin_1_states_provinces.geojson`. A city is matched to a province by
point-in-polygon within its own country, so no foreign identifier schemes are
required. Cities that fall outside every region polygon keep no province and
the app falls back to a country-to-city picker for that country.
"""

import argparse
import json
import pathlib


def polygon_rings(geometry):
    if geometry["type"] == "Polygon":
        return [geometry["coordinates"]]
    if geometry["type"] == "MultiPolygon":
        return geometry["coordinates"]
    return []


def point_in_ring(lon, lat, ring):
    inside = False
    j = len(ring) - 1
    for i in range(len(ring)):
        xi, yi = ring[i][0], ring[i][1]
        xj, yj = ring[j][0], ring[j][1]
        if (yi > lat) != (yj > lat) and lon < (xj - xi) * (lat - yi) / (yj - yi) + xi:
            inside = not inside
        j = i
    return inside


def point_in_polygon(lon, lat, polygons):
    for polygon in polygons:
        if len(polygon) == 0:
            continue
        if not point_in_ring(lon, lat, polygon[0]):
            continue
        if any(point_in_ring(lon, lat, hole) for hole in polygon[1:]):
            continue
        return True
    return False


def load_regions(path):
    collection = json.loads(pathlib.Path(path).read_text(encoding="utf-8"))
    regions = []
    for feature in collection["features"]:
        props = feature["properties"]
        country = props.get("iso_a2")
        if not country or len(country) != 2 or not country.isalpha():
            continue
        code = props.get("iso_3166_2") or props.get("adm1_code") or props.get("gns_adm1")
        en = props.get("name_en") or props.get("name") or ""
        zh = props.get("name_zh") or ""
        polygons = [ring for ring in polygon_rings(feature["geometry"]) if ring]
        if not code or not polygons:
            continue
        regions.append({
            "country": country.upper(),
            "code": code,
            "en": en,
            "zh": zh,
            "polygons": polygons,
        })
    return regions


def tag(cities, regions):
    by_country = {}
    for region in regions:
        by_country.setdefault(region["country"], []).append(region)
    tagged = 0
    for city in cities:
        city.pop("province", None)
        for region in by_country.get(city["country"], []):
            if point_in_polygon(city["lon"], city["lat"], region["polygons"]):
                city["province"] = {
                    "code": region["code"],
                    "en": region["en"],
                    "zh": region["zh"],
                }
                tagged += 1
                break
    return tagged


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--cities", required=True, help="Waylogue global-cities.json")
    parser.add_argument("--regions", required=True, help="Natural Earth admin-1 GeoJSON")
    parser.add_argument("--output", help="Write to this path instead of updating --cities")
    args = parser.parse_args()

    cities_path = pathlib.Path(args.cities)
    cities = json.loads(cities_path.read_text(encoding="utf-8"))
    tagged = tag(cities, load_regions(args.regions))

    output = pathlib.Path(args.output) if args.output else cities_path
    output.write_text(
        json.dumps(cities, ensure_ascii=False, separators=(",", ":")),
        encoding="utf-8",
    )
    print(f"tagged {tagged}/{len(cities)} cities -> {output}")


if __name__ == "__main__":
    main()
