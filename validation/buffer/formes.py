"""Random test shapes for geo-buffer: star polygons (some with a small hole that a buffer fills), squares with a
narrow appendix (that a negative buffer removes), random walks, small closed lines, clustered points, and dense
wavy polygons and lines (many small turns).  usage: python3 formes.py SEED > shapes.jsonl"""
import json, math, random, sys
random.seed(int(sys.argv[1])); out = []
m = 1 / 111000.0  # degrees per metre (about)
def pt(cx, cy, dx, dy): return [round(cx + dx * m / math.cos(math.radians(cy)), 7), round(cy + dy * m, 7)]
fid = 0
for i in range(40):
    cx, cy = -71.5 + (i % 8) * 0.05, 46.5 + (i // 8) * 0.05
    kind = i % 5
    fid += 1
    if kind == 0:  # star polygon, sometimes a small hole
        n = random.randint(5, 14); R = random.uniform(80, 400)
        ring = [pt(cx, cy, R * random.uniform(0.3, 1) * math.cos(2 * math.pi * k / n), R * random.uniform(0.3, 1) * math.sin(2 * math.pi * k / n)) for k in range(n)]
        rings = [ring + [ring[0]]]
        if random.random() < 0.7:
            h = random.uniform(5, 25)
            hole = [pt(cx, cy, -h, -h / 2), pt(cx, cy, -h, h / 2), pt(cx, cy, h, h / 2), pt(cx, cy, h, -h / 2)]
            rings.append(hole + [hole[0]])
        g = {"type": "Polygon", "coordinates": rings}
    elif kind == 1:  # polygon with a narrow appendix
        a, w = random.uniform(150, 300), random.uniform(10, 60)
        ring = [pt(cx, cy, 0, 0), pt(cx, cy, a, 0), pt(cx, cy, a, a / 2 - w / 2), pt(cx, cy, a + 60, a / 2 - w / 2), pt(cx, cy, a + 60, a / 2 + w / 2), pt(cx, cy, a, a / 2 + w / 2), pt(cx, cy, a, a), pt(cx, cy, 0, a)]
        g = {"type": "Polygon", "coordinates": [ring + [ring[0]]]}
    elif kind == 2:  # random walk line
        x = y = 0; c = [pt(cx, cy, 0, 0)]
        for k in range(random.randint(2, 12)):
            x += random.uniform(-150, 150); y += random.uniform(-150, 150); c.append(pt(cx, cy, x, y))
        g = {"type": "LineString", "coordinates": c}
    elif kind == 3:  # small closed line loop
        r = random.uniform(20, 150); n = random.randint(3, 9)
        c = [pt(cx, cy, r * math.cos(2 * math.pi * k / n), r * math.sin(2 * math.pi * k / n)) for k in range(n)]
        g = {"type": "LineString", "coordinates": c + [c[0]]}
    else:  # multipoint, clustered
        g = {"type": "MultiPoint", "coordinates": [pt(cx, cy, random.uniform(-200, 200), random.uniform(-200, 200)) for k in range(random.randint(2, 6))]}
    out.append({"fid": fid, "geometry": g})
for i in range(10):
    cx, cy = -71.5 + i * 0.05, 46.0
    n = random.choice([60, 200, 500]); R = random.uniform(100, 600); ring = []
    for k in range(n):
        r = R * (1 + 0.25 * math.sin(7 * 2 * math.pi * k / n) + random.uniform(-0.05, 0.05)); a = 2 * math.pi * k / n
        ring.append(pt(cx, cy, r * math.cos(a), r * math.sin(a)))
    fid += 1
    out.append({"fid": fid, "geometry": {"type": "Polygon", "coordinates": [ring + [ring[0]]]} if i % 2 == 0 else {"type": "LineString", "coordinates": ring[: n // 2]}})
for o in out: print(json.dumps(o))
