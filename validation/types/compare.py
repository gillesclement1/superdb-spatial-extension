"""Results of the functions that existed before the named types, against those of the base (ffb1b89).

usage: python3 -I compare.py base.json new.json label
Floats are equal to 1e-9 relative (float64 coordinates change the last digits, about 2e-12, see docs/plan-types.md).
CHANGES lists the differences wanted, each with its reason and the test that recognises it.  Exit 1 on any other.
The form of a result is not compared: since 2.0 the constructors and readers (st_point, st_geomfromtext, st_geomfromwkb,
...) return the typed form where the base returned GeoJSON, a change wanted for all of them; compat.spq writes every
geometry it gets back through geo_untyped (_cu, lossless: validate.sh, round trip), so what is compared here is the
kind and the coordinates, as GeoJSON.  validate.sh checks the form itself (part 7: typed, and the GeoJSON of 1.x).
"""
import json
import math
import sys

def err(v):
    return isinstance(v, dict) and set(v) == {"error"}


def broken(v):
    """a value with an error or a null inside: what the old functions built from what they could not read"""
    t = json.dumps(v)
    return '"error"' in t or "null" in t


def nobbox(v):
    """v without its null bbox members"""
    if isinstance(v, list):
        return [nobbox(x) for x in v]
    if isinstance(v, dict):
        return {k: nobbox(x) for k, x in v.items() if not (k == "bbox" and x is None)}
    return v


def nonull(v):
    """v without its null members coordinates and geometries"""
    if isinstance(v, list):
        return [nonull(x) for x in v]
    if isinstance(v, dict):
        return {k: nonull(x) for k, x in v.items() if not (k in ("coordinates", "geometries") and x is None)}
    return v


def position(p):
    return isinstance(p, list) and len(p) >= 2 and all(isinstance(x, (int, float)) and not isinstance(x, bool) for x in p)


# (reason, test(function, before, now, input is not a valid geometry, input is null, input is made of lines only))
CHANGES = [
    ("st_linefromencodedpolyline of an error (the encoding refused) gives that error, where split made an empty line",
     lambda f, a, b, bad, nul, lin: f == "encpoly_back" and a == {"type": "LineString", "coordinates": []} and err(b)),
    ("st_asencodedpolyline of null: \"st: null geometry\" (join failed)",
     lambda f, a, b, bad, nul, lin: nul and f == "encpoly" and b == {"error": "st: null geometry"}),
    ("st_asmvtgeom: a collection is refused by st_transform (\"st: unsupported geometry type\"), an empty geometry "
     "leaves nothing in the tile (null, as PostGIS); before, the operator == failed on them",
     lambda f, a, b, bad, nul, lin: f in ("mvt_qc", "mvt_0") and broken(a)
                               and (b is None or b == {"error": "st: unsupported geometry type"})),
    ("st_node and st_split on a geometry that is not linear (a polygon, points, a collection holding them) give the "
     "error their code meant, \"geo-lines: a linear geometry expected\": the old functions lost it inside an unnest and "
     "gave an empty collection, or dropped the members that were not lines",
     lambda f, a, b, bad, nul, lin: f in ("node", "split_pt", "split_ln", "split_pg") and not lin and isinstance(a, dict)
                               and a.get("type") in ("MultiLineString", "GeometryCollection")
                               and b == {"error": "geo-lines: a linear geometry expected"}),
    ("geo-lines: a null geometry gives \"st: null geometry\", as the st.spq functions (st_linemerge gave an empty "
     "MultiLineString, st_segmentize \"unsupported geometry type\", st_node and st_split an empty collection)",
     lambda f, a, b, bad, nul, lin: nul and f in ("node", "split_pt", "split_ln", "split_pg", "linemerge", "segmentize")
                               and b == {"error": "st: null geometry"}),
    ("hulls and circles: a coordinate the 1e-7 degree grid cannot hold (1e300) is an error, where the old functions "
     "built a geometry of errors",
     lambda f, a, b, bad, nul, lin: f in ("convexhull", "mbr", "mbc", "oenv") and broken(a)
                               and b == {"error": "st: coordinates beyond the 1e-7 degree grid"}),
    ("st-extra: a null geometry gives the error \"st: null geometry\", as st_astext and the st.spq functions; "
     "st_asewkt wrote \"SRID=4326; EMPTY\", the others an error of the wrong kind",
     lambda f, a, b, bad, nul, lin: nul and err(b) and f in ("ewkt", "svg", "svgrel", "kml", "kml3", "gml", "gml3",
                                                         "geohash", "geohash6")),
    ("st_asewkt of a nested GeometryCollection is written (EWKT allows it); join refused it",
     lambda f, a, b, bad, nul, lin: f == "ewkt" and err(a) and isinstance(b, str) and b.count("GEOMETRYCOLLECTION(") >= 2),
    ("an empty geometry: st_transform gives it back empty, st_pointfromgeohash of its (error) geohash says "
     "\"st: empty geometry\"; before, an error of an operator inside the coordinates or the result",
     lambda f, a, b, bad, nul, lin: f in ("transform", "gh_back", "gh_back5") and broken(a) and (not err(b) or "empty" in b["error"])),
    ("a value made from a refused nested GeometryCollection (st_astext refuses it) carries the refusal, where the "
     "operator == failed",
     lambda f, a, b, bad, nul, lin: f in ("wkt_back", "ewkt_back", "gh_back", "gh_back5") and broken(a) and err(b)),
    ("an invalid geometry gives the error of geo_typed, {message, on}, where the old functions gave 0, a value built "
     "from what they could not read, or the error of an operator",
     lambda f, a, b, bad, nul, lin: bad and err(b)),
    ("null gives null, as PostGIS (st_asbinary and the other writers raised an error)",
     lambda f, a, b, bad, nul, lin: nul and b is None),
    ("st_makeline takes two points: an error for anything else (before: a LineString of whatever it was given)",
     lambda f, a, b, bad, nul, lin: f == "makeline" and (err(b) or b is None) and (err(a) or broken(a) or not position(a["coordinates"][0]))),
    ("st_makepolygon takes a LineString: an error, or null for null, for anything else (before: a Polygon with an "
     "error or a null for its ring)",
     lambda f, a, b, bad, nul, lin: f == "makepolygon" and (err(b) or b is None) and broken(a)),
    ("st_geometryn out of range gives null, as PostGIS (before: a geometry holding an index error)",
     lambda f, a, b, bad, nul, lin: f == "geomn" and b is None and broken(a)),
    ("st_azimuth and st_project on an empty point: an explicit error (before: the error of an operator, or a point "
     "holding one)",
     lambda f, a, b, bad, nul, lin: f in ("azimuth", "project") and err(b) and (err(a) or broken(a))),
    ("the error of a WKB writer is no longer wrapped by hex() or upper()",
     lambda f, a, b, bad, nul, lin: f in ("wkb", "ewkb", "hexewkb") and err(a) and err(b)
                               and a["error"] in ("hex: error value encountered", "upper: error value encountered")),
    ("empty geometries have their WKB, as PostGIS (before: the error of join on an empty array)",
     lambda f, a, b, bad, nul, lin: f in ("wkb", "ewkb", "hexewkb", "wkb_back") and err(a) and not err(b)),
    ("an empty polygon contains, intersects and is within nothing: false, as PostGIS (before: null)",
     lambda f, a, b, bad, nul, lin: f in ("contains", "intersects", "within") and a is None and b is False),
    ("an empty Polygon as a MultiPolygon is the empty MultiPolygon (before: one polygon without rings)",
     lambda f, a, b, bad, nul, lin: f == "multi" and a == {"type": "MultiPolygon", "coordinates": [[]]}
                               and b == {"type": "MultiPolygon", "coordinates": []}),
    ("a null bbox is read as none: the geometries built from one no longer carry \"bbox\": null",
     lambda f, a, b, bad, nul, lin: '"bbox": null' in json.dumps(a) and same(nobbox(a), b)),
    ("a null member coordinates or geometries is read as none (Parquet writes the members a row lacks as null): the"
     " geometries built from one no longer carry it",
     lambda f, a, b, bad, nul, lin: ('"coordinates": null' in json.dumps(a) or '"geometries": null' in json.dumps(a))
     and same(nonull(a), b)),
    ("a point with a coordinate beyond 360 (1e300, 2^53 + 1) is in projected coordinates: st_distance and "
     "st_distancesphere are planar, in its units (the distance from (-71.2, 46.8): about the coordinate, +Inf for "
     "1e300 squared); before, geodesic on a longitude taken modulo 360",
     lambda f, a, b, bad, nul, lin: f in ("distance", "dsphere", "dsphere2") and isinstance(a, (int, float))
                               and (b == "+Inf" or (isinstance(b, (int, float)) and b >= 9e15))),
    ("the same point beyond 360 (1e300, 2^53 + 1): st_azimuth and st_project are planar too, in its units "
     "(the azimuth towards (-71, 47) is 3 pi / 2, due west; the projected point moves by 1000 sin(1), 1000 cos(1)); "
     "before, geodesic on a longitude taken modulo 360",
     lambda f, a, b, bad, nul, lin: (f == "azimuth" and isinstance(b, (int, float)) and abs(b - 3 * math.pi / 2) < 1e-9)
                               or (f == "project" and isinstance(b, dict) and isinstance(b.get("coordinates"), list)
                                   and len(b["coordinates"]) == 2 and isinstance(b["coordinates"][0], (int, float))
                                   and abs(b["coordinates"][0]) >= 9e15
                                   and abs(b["coordinates"][1] - (2.0 + 1000.0 * math.cos(1.0))) < 1e-6)),
    ("an integer beyond 2^53 is a float64 now: its WKT is written as a float",
     lambda f, a, b, bad, nul, lin: f == "astext" and isinstance(a, str) and "9007199254740993" in a),
]


def same(a, b):
    if isinstance(a, bool) or isinstance(b, bool):
        return a == b
    if isinstance(a, (int, float)) and isinstance(b, (int, float)):
        return a == b or (math.isfinite(a) and math.isfinite(b) and abs(a - b) <= 1e-9 * max(abs(a), abs(b)))
    if isinstance(a, list) and isinstance(b, list):
        return len(a) == len(b) and all(same(x, y) for x, y in zip(a, b))
    if isinstance(a, dict) and isinstance(b, dict):
        return a.keys() == b.keys() and all(same(a[k], b[k]) for k in a)
    return a == b


def wanted(f, a, b, n):
    return any(t(f, a, b, n["bad"], n["isnull"], n["linear"]) for _, t in CHANGES)


old = [json.loads(x) for x in open(sys.argv[1])]
new = [json.loads(x) for x in open(sys.argv[2])]
if len(old) != len(new):
    sys.exit(f"before ({sys.argv[3]}): {len(new)} results, {len(old)} expected")
bad = []
for o, n in zip(old, new):
    for f in o["r"]:
        if not same(o["r"][f], n["r"].get(f)) and not wanted(f, o["r"][f], n["r"].get(f), n):
            bad.append((f, o["i"], o["r"][f], n["r"].get(f)))
if bad:
    print(f"before ({sys.argv[3]}): {len(bad)} differences with the base (ffb1b89)")
    for f, i, a, b in bad:
        print(f"  {f} #{i}\n    before: {json.dumps(a)[:150]}\n    now:    {json.dumps(b)[:150]}")
    sys.exit(1)
