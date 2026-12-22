"""The test data of validation/geostat (already in the repository: run again only to change them).
usage: python3 -I validation/geostat/make-data.py validation/geostat
polys.jsonl  {id, v, events, pop, geometry}: a 7 x 7 grid of squares of 0.01 degree near Quebec City (diagonal
             cells share one vertex: queen but not rook neighbours), a triangle that touches the grid at one corner,
             and a square far away (an island); v a trend plus noise, events and pop for the rates
pts.jsonl    {tid, lon, lat, w}: 400 points over about 1 x 0.6 degree, clusters around three places and a uniform
             part, w a weight from 1 to 10"""
import json, random, sys
r = random.Random(20261222)
d = sys.argv[1]
with open(d + "/polys.jsonl", "w") as f:
    k = 0
    for row in range(7):
        for col in range(7):
            k += 1
            x0 = round(-71.3 + col * 0.01, 7); y0 = round(46.8 + row * 0.01, 7)
            x1 = round(x0 + 0.01, 7); y1 = round(y0 + 0.01, 7)
            ring = [[x0, y0], [x1, y0], [x1, y1], [x0, y1], [x0, y0]]
            v = round(row * 1.5 + col * 0.7 + r.gauss(0, 1.2), 6)
            pop = r.randint(200, 5000)
            events = sum(1 for _ in range(pop) if r.random() < 0.004 + 0.0004 * row)
            f.write(json.dumps({"id": k, "v": v, "events": events, "pop": pop, "geometry": {"type": "Polygon", "coordinates": [ring]}}) + "\n")
    # a triangle touching the north-east corner of the grid (-71.23, 46.87) at one vertex
    tri = [[-71.23, 46.87], [-71.22, 46.87], [-71.22, 46.88], [-71.23, 46.87]]
    f.write(json.dumps({"id": 50, "v": 9.5, "events": 3, "pop": 150, "geometry": {"type": "Polygon", "coordinates": [tri]}}) + "\n")
    isl = [[-70.5, 47.5], [-70.49, 47.5], [-70.49, 47.51], [-70.5, 47.51], [-70.5, 47.5]]
    f.write(json.dumps({"id": 51, "v": 4.0, "events": 0, "pop": 90, "geometry": {"type": "Polygon", "coordinates": [isl]}}) + "\n")
with open(d + "/pts.jsonl", "w") as f:
    towns = [(-71.25, 46.82), (-71.05, 46.95), (-71.6, 46.7)]
    for t in range(1, 401):
        if t % 4 == 0:
            p = (r.uniform(-71.8, -70.8), r.uniform(46.5, 47.1))
        else:
            c = towns[t % 3]
            p = (c[0] + r.gauss(0, 0.03), c[1] + r.gauss(0, 0.02))
        f.write(json.dumps({"tid": t, "lon": round(p[0], 7), "lat": round(p[1], 7), "w": r.randint(1, 10)}) + "\n")
