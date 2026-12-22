# The reference values of validation/geostat, computed by R from the test data (polys.jsonl, pts.jsonl).
# usage: Rscript validation/geostat/reference.R validation/geostat > validation/geostat/expected-r.jsonl
# Optional: validate.sh compares the extension with the file this writes, which is in the repository.  Needs R with
# spdep (1.4-3), spatstat (3.6), aspace (4.1-2), sf (1.1, with PROJ) and jsonlite.
# Each line is a JSON record {t, ...}: t the test.  Numbers with 17 significant digits.
suppressMessages({ library(sf); library(spdep); library(spatstat); library(aspace); library(jsonlite) })
args <- commandArgs(trailingOnly = TRUE)
d <- if (length(args) > 0) args[1] else "validation/geostat"
num <- function(x) if (is.null(x) || length(x) == 0 || is.na(x)) "null" else if (is.logical(x)) tolower(as.character(x)) else if (is.character(x)) toJSON(x, auto_unbox = TRUE) else if (!is.finite(x)) "null" else sprintf("%.17g", x)
out <- function(...) {
  l <- list(...)
  cat("{", paste(sprintf("\"%s\":%s", names(l), sapply(l, num)), collapse = ","), "}\n", sep = "")
}
rd <- function(f) stream_in(file(file.path(d, f)), verbose = FALSE, simplifyVector = FALSE)

# ---------------------------------------------------------------- polygons and their weights
pl <- rd("polys.jsonl")
ids <- sapply(pl, function(r) r$id)
v <- sapply(pl, function(r) r$v)
ev <- sapply(pl, function(r) r$events)
pop <- sapply(pl, function(r) r$pop)
geoms <- lapply(pl, function(r) st_polygon(lapply(r$geometry$coordinates, function(ring) do.call(rbind, lapply(ring, unlist)))))
sfp <- st_sf(id = ids, geometry = st_sfc(geoms, crs = 4326))
nbq <- poly2nb(sfp, queen = TRUE)
nbr <- poly2nb(sfp, queen = FALSE)
nb_out <- function(name, nb, lw = NULL) {
  for (i in seq_along(nb)) {
    js <- nb[[i]]
    if (length(js) == 1 && js[1] == 0) next
    for (k in seq_along(js)) out(t = "nb", wid = name, i = ids[i], j = ids[js[k]], w = if (is.null(lw)) 1 else lw$weights[[i]][k])
  }
}
lwq <- nb2listw(nbq, style = "W", zero.policy = TRUE)
lwqb <- nb2listw(nbq, style = "B", zero.policy = TRUE)
nb_out("queen", nbq)
nb_out("rook", nbr)
nb_out("queen_w", nbq, lwq)

moran_out <- function(name, x, lw) {
  a <- moran.test(x, lw, randomisation = FALSE, zero.policy = TRUE, alternative = "two.sided")
  b <- moran.test(x, lw, randomisation = TRUE, zero.policy = TRUE, alternative = "two.sided")
  out(t = "moran", wid = name, I = a$estimate[[1]], EI = a$estimate[[2]], VI_norm = a$estimate[[3]],
      VI_rand = b$estimate[[3]], z_norm = a$statistic[[1]], z_rand = b$statistic[[1]], p_norm = a$p.value,
      p_rand = b$p.value)
}
moran_out("queen_w", v, lwq)
moran_out("queen", v, lwqb)
lisa_out <- function(name, x, lw, idv) {
  lm <- localmoran(x, lw, zero.policy = TRUE)
  q <- as.character(attr(lm, "quadr")$mean)
  qq <- c("Low-Low" = "LL", "High-High" = "HH", "Low-High" = "LH", "High-Low" = "HL")[q]
  for (i in seq_along(x)) out(t = "lisa", wid = name, id = idv[i], ii = lm[i, 1], e_ii = lm[i, 2], var_ii = lm[i, 3],
                              z = lm[i, 4], p = lm[i, 5], quadrant = unname(qq[i]))
}
lisa_out("queen_w", v, lwq, ids)
gi_out <- function(t, name, x, lw, idv) {
  g <- localG(x, lw, zero.policy = TRUE, return_internals = TRUE)
  it <- attr(g, "internals")
  for (i in seq_along(x)) out(t = t, wid = name, id = idv[i], g = it[i, 1], e_g = it[i, 2], var_g = it[i, 3], z = it[i, 4], p = it[i, 5])
}
gi_out("gi", "queen_w", v, lwq, ids)
gi_out("gi_star", "queen", v, nb2listw(include.self(nbq), style = "B", zero.policy = TRUE), ids)
lag <- lag.listw(lwq, v, zero.policy = TRUE)
for (i in seq_along(v)) out(t = "lag", wid = "queen_w", id = ids[i], lag = lag[i])
eg <- EBest(ev, pop)
el <- EBlocal(ev, pop, nbq, zero.policy = TRUE)
for (i in seq_along(v)) out(t = "eb", wid = "queen", id = ids[i], raw = eg$raw[i], eb = eg$estmm[i], eb_local = el$est[i])

# ---------------------------------------------------------------- points
pt <- rd("pts.jsonl")
tid <- sapply(pt, function(r) r$tid)
lon <- sapply(pt, function(r) r$lon)
lat <- sapply(pt, function(r) r$lat)
w <- sapply(pt, function(r) r$w)
ll <- cbind(lon, lat)
# neighbours: 4 nearest, and within 0.5 to 1.5 km (great circle distances of spdep, in km)
k4 <- knn2nb(knearneigh(ll, k = 4, longlat = TRUE))
for (i in seq_along(k4)) for (j in k4[[i]]) out(t = "nb", wid = "knn4", i = tid[i], j = tid[j], w = 1)
dn <- dnearneigh(ll, 0.5, 1.5, longlat = TRUE)
for (i in seq_along(dn)) for (j in dn[[i]]) if (j != 0) out(t = "nb", wid = "dist", i = tid[i], j = tid[j], w = 1)
moran_out("knn4_w", w * 1.0, nb2listw(k4, style = "W"))

# planar statistics in Quebec Lambert (EPSG:32198), the projection by PROJ from NAD83 (EPSG:4269): the extension
# takes WGS 84 and NAD83 as one datum (see st_transform), PROJ would shift WGS 84 by about 25 cm here
xy <- st_coordinates(st_transform(st_as_sf(data.frame(lon, lat), coords = c("lon", "lat"), crs = 4269), 32198))
for (i in seq_along(tid)) out(t = "xy", tid = tid[i], x = xy[i, 1], y = xy[i, 2])
for (wt in c(FALSE, TRUE)) {
  ww <- if (wt) w * 1.0 else NULL
  m <- calc_mnc(weighted = wt, weights = ww, points = xy)$ATTRIBUTES
  s <- calc_sdd(weighted = wt, weights = ww, points = xy)$ATTRIBUTES
  e <- calc_sde(weighted = wt, weights = ww, points = xy)
  ea <- e$ATTRIBUTES
  out(t = "centre", weighted = wt, x = m$CENTRE.x, y = m$CENTRE.y, sdd = s$SDD.radius, sdd_area = s$SDD.area,
      sigma_x = ea$Sigma.x, sigma_y = ea$Sigma.y, theta = ea$Theta, area = ea$Area.sde, eccentricity = ea$Eccentricity)
  for (k in c(1, 90, 180, 360)) out(t = "sde_pos", weighted = wt, k = k - 1, x = e$LOCATIONS$x[k], y = e$LOCATIONS$y[k])
}
W <- owin(range(xy[, 1]) + c(-1000, 1000), range(xy[, 2]) + c(-1000, 1000))
X <- ppp(xy[, 1], xy[, 2], window = W)
nrd0 <- sqrt(bw.nrd0(xy[, 1]) * bw.nrd0(xy[, 2]))
out(t = "bw", scott = bw.scott.iso(X)[[1]], silverman = nrd0)
# Clark and Evans: the nearest-neighbour distances (input of the extension) and the tests
nn <- nndist(X)
for (i in seq_along(tid)) out(t = "ce_in", tid = tid[i], d = nn[i])
a <- clarkevans.test(X, correction = "none", alternative = "two.sided")
b <- clarkevans.test(X, correction = "Donnelly", alternative = "two.sided")
z_of <- function(h) { R <- h$statistic[[1]]; p <- h$p.value; c(R, p) }
out(t = "ce", area = area(W), perimeter = perimeter(W), r = a$statistic[[1]], p = a$p.value,
    r_donnelly = b$statistic[[1]], p_donnelly = b$p.value,
    se = attr(clarkevansCalc(X, "none", working = TRUE), "working")$SEnaive,
    se_donnelly = attr(clarkevansCalc(X, "Donnelly", working = TRUE), "working")$SEkevin)
# kernel density, quartic, h = 6 km: spatstat's kernel at the distances from 36 centres to the points
h <- 6000
sig <- h / (2 * sqrt(2))
cx <- seq(W$xrange[1], W$xrange[2], length.out = 6)
cy <- seq(W$yrange[1], W$yrange[2], length.out = 6)
cid <- 0
for (a1 in cx) for (b1 in cy) {
  cid <- cid + 1
  dx <- xy[, 1] - a1; dy <- xy[, 2] - b1
  dd <- sqrt(dx * dx + dy * dy)
  kk <- evaluate2Dkernel("quartic", dx, dy, sigma = sig)
  for (i in which(dd < h)) out(t = "kde_in", cid = cid, d = dd[i], w = w[i])
  out(t = "kde", cid = cid, density = sum(kk) * 1e6, density_w = sum(kk * w) * 1e6)
}
# density.ppp at the points (no edge correction, the point itself counted) equals the sum of the kernel
dp <- density(X, sigma = sig, kernel = "quartic", edge = FALSE, at = "points", leaveoneout = FALSE)
k1 <- sapply(1:3, function(i) sum(evaluate2Dkernel("quartic", xy[, 1] - xy[i, 1], xy[, 2] - xy[i, 2], sigma = sig)))
out(t = "kde_check", max_rel = max(abs(dp[1:3] - k1) / k1))

# ---------------------------------------------------------------- the normal distribution (pnorm)
for (x in c(-40, -38, -10, -6, -5.6568, -3, -1.96, -0.6744, -0.3, 0, 1e-17, 0.3, 0.6745, 1, 1.96, 3, 5.6569, 8, 20, 38.4)) {
  out(t = "pnorm", key = sprintf("%.17g", x), sf = pnorm(x, lower.tail = FALSE), cdf = pnorm(x), p2 = 2 * pnorm(abs(x), lower.tail = FALSE))
}

# ---------------------------------------------------------------- L'Ecuyer's generator (st_generatepoints), step by step, the
# first 16 draws skipped
# L'Ecuyer 1988 with one stream per seed: computed here another way than in geo-points.spq (Schrage's product,
# exact in doubles; the jump a^(2^40) by 40 squarings, then its power seed; then step by step)
mulmod <- function(a, s, m) { q <- m %/% a; r <- m %% a; k <- s %/% q; s <- a * (s - k * q) - k * r; if (s < 0) s + m else s }
mm <- function(x, y, m) {  # x * y mod m for x, y < m < 2^31, by halves of y
  yh <- y %/% 65536; yl <- y %% 65536
  ((x * yh) %% m * 65536 %% m + x * yl %% m) %% m
}
powm <- function(a, e, m) { r <- 1; while (e > 0) { if (e %% 2 == 1) r <- mm(r, a, m); a <- mm(a, a, m); e <- e %/% 2 }; r }
lec <- function(seed, n) {
  j1 <- 40014; j2 <- 40692
  for (t in 1:40) { j1 <- mm(j1, j1, 2147483563); j2 <- mm(j2, j2, 2147483399) }
  s1 <- mm(powm(j1, seed, 2147483563), 12345, 2147483563); s2 <- mm(powm(j2, seed, 2147483399), 12345, 2147483399)
  u <- numeric(n)
  for (k in 1:n) {
    s1 <- mulmod(40014, s1, 2147483563); s2 <- mulmod(40692, s2, 2147483399)
    z <- (s1 - s2) %% 2147483562; if (z == 0) z <- 2147483562
    u[k] <- z / 2147483563
  }
  u
}
for (seed in c(1, 42, 123456789)) { u <- lec(seed, 1001); for (k in c(0, 1, 2, 9, 500, 1000)) out(t = "lecuyer", key = sprintf("%d %d", seed, k), u = u[k + 1]) }

# ---------------------------------------------------------------- ST_GeometricMedian: PostGIS's lwmpoint_median transliterated
gmedian <- function(x, y, m = rep(1, length(x)), tol = NULL, max_iter = 10000) {
  keep <- m > .Machine$double.eps; x <- x[keep]; y <- y[keep]; m <- m[keep]
  if (is.null(tol)) tol <- max(1e-8, 1e-6 * min(diff(range(x)), diff(range(y))))
  cx <- sum(x * m) / sum(m); cy <- sum(y * m) / sum(m)
  wd <- function(cx, cy) { d <- sqrt((x - cx)^2 + (y - cy)^2); list(dist = d / m, sum = sum(d * m)) }
  cur <- wd(cx, cy); iter <- 0
  while (iter < max_iter) {
    ok <- cur$dist > .Machine$double.eps; hit <- any(!ok)
    den <- sum(1 / cur$dist[ok]); if (den < .Machine$double.eps) break
    nx <- sum(x[ok] / cur$dist[ok]) / den; ny <- sum(y[ok] / cur$dist[ok]) / den
    if (hit) {
      dx <- sum((x[ok] - cx) / cur$dist[ok]); dy <- sum((y[ok] - cy) / cur$dist[ok]); dsq <- sqrt(dx * dx + dy * dy)
      if (dsq > .Machine$double.eps) { r <- max(0, 1 / dsq); nx <- (1 - r) * nx + r * cx; ny <- (1 - r) * ny + r * cy }
    }
    nxt <- wd(nx, ny)
    if (cur$sum - nxt$sum < tol) break
    cx <- nx; cy <- ny; cur <- nxt; iter <- iter + 1
  }
  c(cx, cy, iter)
}
r <- gmedian(c(10, 10, 40, 190), c(10, 40, 10, 190))
out(t = "median", key = "postgis example", x = r[1], y = r[2])
r <- gmedian(xy[, 1], xy[, 2], tol = 1e-6, max_iter = 1000)
out(t = "median", key = "pts", x = r[1], y = r[2])
r <- gmedian(xy[, 1], xy[, 2], w * 1.0, tol = 1e-6, max_iter = 1000)
out(t = "median", key = "pts weighted", x = r[1], y = r[2])
r <- gmedian(c(0, 0, 0, 1, -1, 0), c(0, 0, 1, 0, 0, -1))
out(t = "median", key = "on a point", x = r[1], y = r[2])
r <- gmedian(c(0, 3, 0), c(0, 0, 4), c(1, 1, 5))
out(t = "median", key = "heavy point", x = r[1], y = r[2])
