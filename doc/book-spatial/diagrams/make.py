"""Writes the book's diagrams as SVG, from code only (no network, no dependency).
usage: python3 -I doc/book-spatial/diagrams/make.py [OUTDIR]     (default doc/book-spatial/src/images)
Each SVG draws its own background: readable in the light and dark themes (prefers-color-scheme switches it)."""
import os, sys

STYLE = '''<style>
.bg{fill:#f6f8fa;stroke:#d0d7de}
text{fill:#1f2328;font-family:-apple-system,"Segoe UI",Helvetica,Arial,sans-serif;font-size:13px}
.t{font-size:15px;font-weight:600} .s{font-size:11.5px;fill:#57606a} .m{font-family:ui-monospace,Menlo,Consolas,monospace}
.poly{fill:#2f81f7;fill-opacity:.16;stroke:#0969da;stroke-width:2}
.polyb{fill:#bf8700;fill-opacity:.16;stroke:#9a6700;stroke-width:2}
.hole{fill:#f6f8fa;stroke:#0969da;stroke-width:2}
.edge{stroke:#0969da;stroke-width:2.5} .hi{stroke:#cf222e;stroke-width:3.5}
.box{fill:none;stroke:#8250df;stroke-width:2;stroke-dasharray:6 4}
.grid{fill:none;stroke:#afb8c1;stroke-width:1}
.cell{fill:#8250df;fill-opacity:.14;stroke:#8250df;stroke-width:1}
.band{fill:#1a7f37;fill-opacity:.10;stroke:#1a7f37;stroke-width:1}
.bandhi{fill:#1a7f37;fill-opacity:.28;stroke:#1a7f37;stroke-width:1.5}
.ray{stroke:#cf222e;stroke-width:2;stroke-dasharray:5 4;fill:none}
.pt{fill:#cf222e} .v{fill:#0969da} .x{fill:#cf222e;stroke:#cf222e}
.cellm{fill:#ffffff;stroke:#8c959f} .cellt{fill:#ddf4ff;stroke:#0969da}
@media (prefers-color-scheme: dark){
.bg{fill:#161b22;stroke:#30363d} text{fill:#e6edf3} .s{fill:#9198a1}
.poly{fill:#4493f8;stroke:#4493f8} .polyb{fill:#d29922;stroke:#d29922} .hole{fill:#161b22;stroke:#4493f8}
.edge{stroke:#4493f8} .hi{stroke:#ff7b72} .box{stroke:#ab7df8} .grid{stroke:#484f58}
.cell{fill:#ab7df8;stroke:#ab7df8} .band{fill:#3fb950;stroke:#3fb950} .bandhi{fill:#3fb950;stroke:#3fb950}
.ray{stroke:#ff7b72} .pt{fill:#ff7b72} .v{fill:#4493f8} .x{fill:#ff7b72;stroke:#ff7b72}
.cellm{fill:#0d1117;stroke:#484f58} .cellt{fill:#0c2d6b;stroke:#4493f8}
}
</style>'''

def svg(w, h, body, title):
    return ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %d %d" width="%d" height="%d" role="img" '
            'aria-label="%s">\n<title>%s</title>\n%s\n<rect class="bg" x="0.5" y="0.5" width="%d" height="%d" rx="8"/>\n%s\n</svg>\n'
            % (w, h, w, h, title, title, STYLE, w - 1, h - 1, body))

def t(x, y, s, cls='', anchor='start'):
    c = ' class="%s"' % cls if cls else ''
    return '<text x="%g" y="%g"%s text-anchor="%s">%s</text>' % (x, y, c, anchor, s)

def path(pts, cls, close=True):
    d = 'M' + ' L'.join('%g %g' % p for p in pts) + (' Z' if close else '')
    return '<path class="%s" d="%s"/>' % (cls, d)

# one polygon with a hole, drawn in each panel at an offset
SHELL = [(30, 60), (150, 40), (190, 120), (120, 190), (40, 160)]
HOLE = [(90, 100), (130, 95), (125, 135), (92, 138)]

def shape(ox, oy):
    sh = [(x + ox, y + oy) for x, y in SHELL]
    ho = [(x + ox, y + oy) for x, y in HOLE]
    return sh, ho

def prepare_tables():
    W, H = 860, 400
    b = [t(20, 30, 'geo_prepare: one polygon becomes rows of ordinary tables', 't')]
    # panel 1: edges and rings
    ox, oy = 20, 70
    sh, ho = shape(ox, oy)
    b.append(path(sh, 'poly')); b.append(path(ho, 'hole'))
    for ring in (sh, ho):
        for i in range(len(ring)):
            p, q = ring[i], ring[(i + 1) % len(ring)]
            b.append('<line class="edge" x1="%g" y1="%g" x2="%g" y2="%g"/>' % (p + q))
        b.append('<circle class="v" cx="%g" cy="%g" r="5"/>' % ring[0])
    b.append(t(20, 60, 'geo_rings, geo_edges', 'm'))
    b.append(t(20, 305, 'one row per edge (x1, y1, x2, y2),', 's'))
    b.append(t(20, 321, 'one row per ring (its first vertex: the dot);', 's'))
    b.append(t(20, 337, 'coordinates as int64 in units of 1e-7 degree', 's'))
    # panel 2: boxes and the point grid
    ox, oy = 300, 70
    sh, ho = shape(ox, oy)
    for gx in range(0, 4):
        for gy in range(0, 4):
            b.append('<rect class="grid" x="%g" y="%g" width="50" height="50"/>' % (ox + gx * 50, oy + 10 + gy * 50))
    b.append(path(sh, 'poly')); b.append(path(ho, 'hole'))
    xs = [p[0] for p in sh]; ys = [p[1] for p in sh]
    b.append('<rect class="box" x="%g" y="%g" width="%g" height="%g"/>' % (min(xs), min(ys), max(xs) - min(xs), max(ys) - min(ys)))
    px, py = ox + 160, oy + 100
    b.append('<rect class="cell" x="%g" y="%g" width="50" height="50"/>' % (ox + 3 * 50, oy + 10 + 1 * 50))
    b.append('<circle class="pt" cx="%g" cy="%g" r="5"/>' % (px, py)); b.append(t(px + 8, py - 6, 'P'))
    b.append(t(300, 60, 'geo_boxes', 'm'))
    b.append(t(300, 305, 'the box of each polygon (dashed); a point and', 's'))
    b.append(t(300, 321, 'a box meet through a grid cell key (a join', 's'))
    b.append(t(300, 337, 'on equal keys), then the box test, exact', 's'))
    # panel 3: bands and the crossing count
    ox, oy = 580, 70
    sh, ho = shape(ox, oy)
    for k in range(6):
        cls = 'bandhi' if k == 2 else 'band'
        b.append('<rect class="%s" x="%g" y="%g" width="250" height="30"/>' % (cls, ox, oy + 25 + k * 30))
    b.append(path(sh, 'poly')); b.append(path(ho, 'hole'))
    px, py = ox + 70, oy + 110
    b.append('<line class="ray" x1="%g" y1="%g" x2="%g" y2="%g"/>' % (px, py, ox + 250, py))
    b.append('<circle class="pt" cx="%g" cy="%g" r="5"/>' % (px, py)); b.append(t(px - 4, py - 8, 'P', anchor='end'))
    # mark the crossings of the ray with the polygon's edges
    def cross(ring):
        out = []
        for i in range(len(ring)):
            (x1, y1), (x2, y2) = ring[i], ring[(i + 1) % len(ring)]
            if (y1 > py) != (y2 > py):
                x = x1 + (py - y1) * (x2 - x1) / (y2 - y1)
                if x > px: out.append(x)
        return out
    cs = cross(sh) + cross(ho)
    for x in cs:
        b.append('<circle class="x" cx="%g" cy="%g" r="4"/>' % (x, py))
    b.append(t(580, 60, 'geo_bands', 'm'))
    b.append(t(580, 305, 'the edges of each polygon, by horizontal band;', 's'))
    b.append(t(580, 321, 'the band of P (darker) holds the edges at its', 's'))
    b.append(t(580, 337, 'latitude: %d crossings to the east, odd: inside' % len(cs), 's'))
    b.append(t(20, 378, 'geo_locate joins points to geo_boxes, then to geo_bands: it never reads a geometry. '
               'geo_cells (edges by square cell) serves the joins between edges of two layers.', 's'))
    return svg(W, H, '\n'.join(b), 'The tables of geo_prepare: edges and rings, boxes and the grid, bands')

def de9im():
    W, H = 760, 330
    b = [t(20, 30, 'DE-9IM: how the interior, boundary and exterior of a and b meet', 't')]
    a = [(60, 80), (200, 80), (200, 220), (60, 220)]
    bb = [(130, 150), (270, 150), (270, 290), (130, 290)]
    b.append(path(a, 'poly')); b.append(path(bb, 'polyb'))
    b.append(t(70, 100, 'a')); b.append(t(255, 280, 'b'))
    b.append(t(60, 315, 'two squares that overlap', 's'))
    # matrix
    x0, y0, c = 380, 90, 62
    rows = ['Interior a', 'Boundary a', 'Exterior a']; cols = ['Interior b', 'Boundary b', 'Exterior b']
    m = '212101212'
    for j, s in enumerate(cols):
        b.append(t(x0 + j * c + c / 2, y0 - 12, s.replace(' ', '\u00a0'), 's', 'middle'))
    for i, s in enumerate(rows):
        b.append(t(x0 - 10, y0 + i * c + c / 2 + 4, s, 's', 'end'))
        for j in range(3):
            v = m[i * 3 + j]
            b.append('<rect class="%s" x="%g" y="%g" width="%g" height="%g"/>' % ('cellt' if v != 'F' else 'cellm', x0 + j * c, y0 + i * c, c, c))
            b.append(t(x0 + j * c + c / 2, y0 + i * c + c / 2 + 6, v, 't m', 'middle'))
    b.append(t(380, 300, 'read row by row: "212101212"', 'm'))
    b.append(t(380, 318, '2 an area, 1 a line, 0 a point, F nothing in common', 's'))
    return svg(W, H, '\n'.join(b), 'The DE-9IM matrix of two overlapping squares')

out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), '..', 'src', 'images')
os.makedirs(out, exist_ok=True)
for name, f in [('geo-prepare-tables.svg', prepare_tables), ('de9im.svg', de9im)]:
    with open(os.path.join(out, name), 'w') as fh:
        fh.write(f())
