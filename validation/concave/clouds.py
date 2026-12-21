"""Random point sets for scripts/geo-concavehull.sh: uniform, clustered, an L, rings, C shapes, a grid and a frame.
usage: python3 clouds.py SEED > clouds.jsonl     (30 sets of 20 to 600 points, around 71 W, 46 N)"""
import json, math, random, sys

rnd = random.Random(int(sys.argv[1]) if len(sys.argv) > 1 else 7)
fid = 0


def emit(pts):
    global fid
    fid += 1
    print(json.dumps({"fid": fid, "geometry": {"type": "MultiPoint",
                      "coordinates": [[round(-71 + x, 7), round(46 + y, 7)] for x, y in pts]}}))


for n in (20, 50, 100, 300, 600):
    for _ in range(3):
        emit([(rnd.random() * .05, rnd.random() * .03) for _ in range(n)])
for n in (100, 400):
    for _ in range(2):
        cs = [(rnd.random() * .05, rnd.random() * .05) for _ in range(4)]
        emit([(c[0] + rnd.gauss(0, .003), c[1] + rnd.gauss(0, .003)) for c in (rnd.choice(cs) for _ in range(n))])
for _ in range(3):
    emit([(x, y) for x, y in ((rnd.random() * .04, rnd.random() * .04) for _ in range(400)) if x < .012 or y < .012])
    emit([(.02 + r * math.cos(a), .02 + r * math.sin(a))
          for r, a in ((.015 + rnd.random() * .005, rnd.random() * 6.283) for _ in range(400))])
    emit([(.02 + r * math.cos(a), .02 + r * math.sin(a))
          for r, a in ((.01 + rnd.random() * .01, .6 + rnd.random() * 5.1) for _ in range(300))])
emit([(i * .001, j * .001) for i in range(15) for j in range(15)])
emit([(i * .001, j * .001) for i in range(20) for j in range(20) if not (5 <= i < 15 and 5 <= j < 15)])
