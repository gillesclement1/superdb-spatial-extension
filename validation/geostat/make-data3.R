# The test data of lot 3 (already in the repository: run again only to change them), from public data sets of R
# packages, moved to longitude/latitude so that the extension reads them as any layer.
# usage: Rscript validation/geostat/make-data3.R validation/geostat
# Needs: R with sp (2.2), spatstat (3.6), sf (1.1, with PROJ) and jsonlite.
# meuse.jsonl     {mid, lon, lat, zinc}: sp's meuse data (155 soil samples of the Meuse flood plain, zinc in ppm),
#                 from the Dutch grid (EPSG:28992) to WGS 84; {gid, lon, lat}: every 40th node of meuse.grid
# relrisk.jsonl   {set, pid, lon, lat, case}: two marked point patterns of spatstat, scaled to metres and placed in
#                 Quebec Lambert (EPSG:32198), then given in NAD83 longitude/latitude:
#                   "amacrine": amacrine cells, 294 points, "on" the case, "off" the control; the window 1.6 x 1
#                   units becomes 16 km x 10 km, its corner at (-230000, 280000);
#                   "lansing": the black oaks (control) and red oaks (case) of Lansing Woods, 481 points, the unit
#                   square becomes 20 km x 20 km (the window 10 m wider), its corner at (-250000, 250000) (bw.relrisk's minimum is inside
#                   its range of bandwidths here, at its end for the two others);
#                   "ants": ants' nests, 97 points, Messor the case, Cataglyphis the control; the window, a polygon,
#                   times 20 (about 16 x 15 km), its box's corner at (-215000, 300000)
#                 {set, window}: the window (amacrine: a rectangle in EPSG:32198; ants: a GeoJSON Polygon in lon/lat)
#                 {set, cid, lon, lat}: targets inside the windows (a grid of 6 x 4 nodes)
suppressMessages({ library(sf); library(sp); library(spatstat); library(jsonlite) })
args <- commandArgs(trailingOnly = TRUE)
d <- if (length(args) > 0) args[1] else "validation/geostat"
f7 <- function(x) sprintf("%.7f", x)
ll <- function(x, y, crs) st_coordinates(st_transform(st_as_sf(data.frame(x = x, y = y), coords = c("x", "y"), crs = crs), 4326))
data(meuse); data(meuse.grid)
p <- ll(meuse$x, meuse$y, 28992)
g <- meuse.grid[seq(1, nrow(meuse.grid), by = 40), ]
q <- ll(g$x, g$y, 28992)
con <- file(file.path(d, "meuse.jsonl"), "w")
for (i in seq_len(nrow(meuse))) writeLines(sprintf('{"mid": %d, "lon": %s, "lat": %s, "zinc": %d}', i, f7(p[i, 1]), f7(p[i, 2]), meuse$zinc[i]), con)
for (i in seq_len(nrow(g))) writeLines(sprintf('{"gid": %d, "lon": %s, "lat": %s}', i, f7(q[i, 1]), f7(q[i, 2])), con)
close(con)
tolon <- function(x, y) st_coordinates(st_transform(st_as_sf(data.frame(x = x, y = y), coords = c("x", "y"), crs = 32198), 4269))
con <- file(file.path(d, "relrisk.jsonl"), "w")
# amacrine
X <- amacrine
s <- 10000; x0 <- -230000; y0 <- 280000
a <- tolon(x0 + X$x * s, y0 + X$y * s)
cs <- marks(X) == "on"
writeLines(sprintf('{"set": "amacrine", "window": {"xmin": %d, "ymin": %d, "xmax": %d, "ymax": %d}}', x0, y0, x0 + 16000, y0 + 10000), con)
for (i in seq_len(npoints(X))) writeLines(sprintf('{"set": "amacrine", "pid": %d, "lon": %s, "lat": %s, "case": %s}', i, f7(a[i, 1]), f7(a[i, 2]), tolower(cs[i])), con)
gx <- x0 + (1:6) * 16000 / 7; gy <- y0 + (1:4) * 10000 / 5
gg <- expand.grid(x = gx, y = gy); t1 <- tolon(gg$x, gg$y)
for (i in seq_len(nrow(gg))) writeLines(sprintf('{"set": "amacrine", "cid": %d, "lon": %s, "lat": %s}', i, f7(t1[i, 1]), f7(t1[i, 2])), con)
# lansing
X <- lansing[marks(lansing) %in% c("blackoak", "redoak")]
s <- 20000; x0 <- -250000; y0 <- 250000
a <- tolon(x0 + X$x * s, y0 + X$y * s)
cs <- marks(X) == "redoak"
# (the window 10 m wider on each side: trees on the edge of the square would fall out of it by rounding)
writeLines(sprintf('{"set": "lansing", "window": {"xmin": %d, "ymin": %d, "xmax": %d, "ymax": %d}}', x0 - 10, y0 - 10, x0 + s + 10, y0 + s + 10), con)
for (i in seq_len(npoints(X))) writeLines(sprintf('{"set": "lansing", "pid": %d, "lon": %s, "lat": %s, "case": %s}', i, f7(a[i, 1]), f7(a[i, 2]), tolower(cs[i])), con)
gx <- x0 + (1:6) * s / 7; gy <- y0 + (1:4) * s / 5
gg <- expand.grid(x = gx, y = gy); t1 <- tolon(gg$x, gg$y)
for (i in seq_len(nrow(gg))) writeLines(sprintf('{"set": "lansing", "cid": %d, "lon": %s, "lat": %s}', i, f7(t1[i, 1]), f7(t1[i, 2])), con)
# ants: the polygon, its vertices in lon/lat
X <- ants
s <- 20; fr <- Frame(Window(X)); x0 <- -215000 - fr$xrange[1] * s; y0 <- 300000 - fr$yrange[1] * s
bd <- Window(X)$bdry[[1]]
v <- tolon(x0 + bd$x * s, y0 + bd$y * s)
ring <- rbind(v, v[1, ])
writeLines(sprintf('{"set": "ants", "window": {"type": "Polygon", "coordinates": [[%s]]}}', paste(sprintf("[%s,%s]", f7(ring[, 1]), f7(ring[, 2])), collapse = ",")), con)
a <- tolon(x0 + X$x * s, y0 + X$y * s)
cs <- marks(X) == "Messor"
for (i in seq_len(npoints(X))) writeLines(sprintf('{"set": "ants", "pid": %d, "lon": %s, "lat": %s, "case": %s}', i, f7(a[i, 1]), f7(a[i, 2]), tolower(cs[i])), con)
gx <- x0 + (fr$xrange[1] + (1:6) * diff(fr$xrange) / 7) * s; gy <- y0 + (fr$yrange[1] + (1:4) * diff(fr$yrange) / 5) * s
gg <- expand.grid(x = gx, y = gy)
ok <- inside.owin((gg$x - x0) / s, (gg$y - y0) / s, Window(X))
gg <- gg[ok, ]; t1 <- tolon(gg$x, gg$y)
for (i in seq_len(nrow(gg))) writeLines(sprintf('{"set": "ants", "cid": %d, "lon": %s, "lat": %s}', i, f7(t1[i, 1]), f7(t1[i, 2])), con)
close(con)
