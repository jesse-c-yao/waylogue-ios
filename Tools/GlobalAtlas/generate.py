"""Build offline city points and country/region outlines from GeoNames and Natural Earth."""
import argparse
import collections
import json
import pathlib
import zipfile

try:
    from tag_provinces import load_regions, tag
except ImportError:
    load_regions = None
    tag = None

parser = argparse.ArgumentParser()
parser.add_argument("--cities", required=True, help="GeoNames cities5000.zip")
parser.add_argument("--countries", required=True, help="Natural Earth admin 0 countries GeoJSON")
parser.add_argument("--regions", required=True, help="Natural Earth admin 1 states/provinces GeoJSON")
args = parser.parse_args()
root = pathlib.Path(__file__).resolve().parents[2]
out = root / "AtlasData" / "AtlasCountries"
out.mkdir(parents=True, exist_ok=True)

def write(path, value):
    path.write_text(json.dumps(value, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")

with zipfile.ZipFile(args.cities) as archive:
    rows = archive.read("cities5000.txt").decode("utf-8").splitlines()
cities = []
for row in rows:
    fields = row.split("\t")
    code, country, population = fields[7], fields[8], int(fields[14] or 0)
    if fields[1].lower().endswith((" township", " village")) or (
            country == "CN" and fields[1].lower().endswith(" town")):
        continue
    # Prefer city-scale administrative seats. Exclude neighborhoods and small settlements.
    if country == "CN":
        include = code in ("PPLC", "PPLA", "PPLA2")
    else:
        include = code == "PPLC" or (code in ("PPLA", "PPLA2") and population >= 25000) or (
            code in ("PPL", "PPLA3", "PPLA4") and population >= 100000)
    if not include:
        continue
    names = {"en": fields[1]}
    if fields[2] and fields[2] != fields[1]:
        names["ascii"] = fields[2]
    aliases = fields[3].split(",")
    city_names = [a[:-1] for a in aliases if 3 <= len(a) <= 9 and a.endswith("市") and
                  all("\u4e00" <= c <= "\u9fff" for c in a)]
    chinese = city_names or [a for a in aliases if 2 <= len(a) <= 8 and
               all("\u4e00" <= c <= "\u9fff" for c in a) and
               not a.endswith(("市", "省", "县", "縣", "区", "區"))]
    if chinese:
        names["zh"] = chinese[0]
    cities.append(dict(id="gn:" + fields[0], country=country, name=fields[1], names=names,
                       rank=population, lon=float(fields[5]), lat=float(fields[4])))
cities.sort(key=lambda x: (x["country"], -x["rank"], x["id"]))
if load_regions is not None and tag is not None:
    tagged = tag(cities, load_regions(args.regions))
    print(f"tagged {tagged} city provinces")
write(root / "Waylogue" / "Resources" / "global-cities.json", cities)

def coordinates(value):
    if isinstance(value, list) and len(value) >= 2 and isinstance(value[0], (int, float)):
        yield value[:2]
    elif isinstance(value, list):
        for child in value:
            yield from coordinates(child)

def polygon_parts(geometry):
    if geometry["type"] == "Polygon":
        return [geometry["coordinates"]]
    if geometry["type"] == "MultiPolygon":
        return geometry["coordinates"]
    return []

def polygon_area(polygon):
    ring = polygon[0]
    return abs(sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(ring, ring[1:]))) / 2

by_country = collections.defaultdict(list)
for kind, path in (("country", args.countries), ("region", args.regions)):
    features = json.loads(pathlib.Path(path).read_text())["features"]
    for feature in features:
        props = feature["properties"]
        code = (props.get("ISO_A2_EH") if kind == "country" else props.get("iso_a2"))
        if not code or len(code) != 2 or not code.isalpha():
            continue
        by_country[code].append(dict(type="Feature", properties={"kind": kind}, geometry=feature["geometry"]))
for code, features in by_country.items():
    polygons = [p for f in features if f["properties"]["kind"] == "country"
                for p in polygon_parts(f["geometry"])]
    if not polygons:
        continue
    # Frame the main landmass and nearby islands, avoiding distant overseas territories.
    main = max(polygons, key=polygon_area)
    xs, ys = zip(*coordinates(main))
    left, bottom, right, top = min(xs), min(ys), max(xs), max(ys)
    margin = max(3, (right - left) * 0.15, (top - bottom) * 0.15)
    nearby = []
    for polygon in polygons:
        px, py = zip(*coordinates(polygon))
        center_x, center_y = (min(px) + max(px)) / 2, (min(py) + max(py)) / 2
        if (left - margin <= center_x <= right + margin and
                bottom - margin <= center_y <= top + margin):
            nearby.extend(zip(px, py))
    xs, ys = zip(*nearby)
    write(out / (code + ".geojson"), dict(type="FeatureCollection",
          bbox=[min(xs), min(ys), max(xs), max(ys)], features=features))
print(f"{len(cities)} city points, {sum(1 for _ in out.glob('*.geojson'))} country files")
