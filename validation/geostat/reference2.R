# The reference values of lot 2 (permutations, point patterns, joins, Geary, Lee, interpolation, GWR), computed by R
# from the test data (polys.jsonl, pts.jsonl).
# usage: Rscript validation/geostat/reference2.R validation/geostat > validation/geostat/expected-r2.jsonl
# Optional: validate.sh compares the extension with the file this writes, which is in the repository.  Needs R with
# spdep (1.4-3), spatstat (3.6), gstat (2.1-7), GWmodel (2.4-1), sf (1.1, with PROJ) and jsonlite.
# Each line is a JSON record {t, ...}: t the test.  Numbers with 17 significant digits.
#
# Two kinds of checks for the permutation tests.  "exact": R applies spdep's statistic to the permutations drawn by
# the extension's generator (written again here another way), so every number must agree; "mc": spdep's own
# moran.mc and localmoran_perm with R's generator, whose p-values differ from ours by the Monte Carlo error only.
suppressMessages({ library(sf); library(spdep); library(jsonlite) })
args <- commandArgs(trailingOnly = TRUE)
d <- if (length(args) > 0) args[1] else "validation/geostat"
num <- function(x) if (is.null(x) || length(x) == 0 || is.na(x)) "null" else if (is.logical(x)) tolower(as.character(x)) else if (is.character(x)) toJSON(x, auto_unbox = TRUE) else if (!is.finite(x)) "null" else sprintf("%.17g", x)
out <- function(...) {
  l <- list(...)
  cat("{", paste(sprintf("\"%s\":%s", names(l), sapply(l, num)), collapse = ","), "}\n", sep = "")
}
rd <- function(f) stream_in(file(file.path(d, f)), verbose = FALSE, simplifyVector = FALSE)

# ---------------------------------------------------------------- the generator, one stream per seed
# x * y mod m for x, y < m < 2^31, exact in doubles (y in halves)
mm <- function(x, y, m) { yh <- y %/% 65536; yl <- y %% 65536; ((x * yh) %% m * 65536 %% m + x * yl %% m) %% m }
powm <- function(a, e, m) { r <- 1; while (e > 0) { if (e %% 2 == 1) r <- mm(r, a, m); a <- mm(a, a, m); e <- e %/% 2 }; r }
M1 <- 2147483563; M2 <- 2147483399
# the stream of a seed: 12345 a^(seed 2^40), the power 2^40 by 40 squarings
stream <- function(seed) {
  j1 <- 40014; j2 <- 40692
  for (t in 1:40) { j1 <- mm(j1, j1, M1); j2 <- mm(j2, j2, M2) }
  c(mm(powm(j1, seed, M1), 12345, M1), mm(powm(j2, seed, M2), 12345, M2))
}
# draws d0 .. d0 + len - 1 of a stream, step by step from draw d0
draws <- function(st, d0, len) {
  s1 <- mm(st[1], powm(40014, d0, M1), M1); s2 <- mm(st[2], powm(40692, d0, M2), M2)
  u <- numeric(len)
  for (t in 1:len) {
    s1 <- mm(40014, s1, M1); s2 <- mm(40692, s2, M2)
    z <- (s1 - s2) %% 2147483562; if (z == 0) z <- 2147483562
    u[t] <- z / 2147483563
  }
  u
}

# ties up to rounding (relative 1e-12), as the extension: a simulated value that close to the observed one is set to it
# before ranking (only for the ranks; spdep compares exactly)
snap <- function(s, o) ifelse(abs(s - o) <= 1e-12 * pmax(abs(s), abs(o)), o, s)

# ---------------------------------------------------------------- polygons
pl <- rd("polys.jsonl")
ids <- sapply(pl, function(r) r$id)
stopifnot(!is.unsorted(ids))
v <- sapply(pl, function(r) r$v)
geoms <- lapply(pl, function(r) st_polygon(lapply(r$geometry$coordinates, function(ring) do.call(rbind, lapply(ring, unlist)))))
sfp <- st_sf(id = ids, geometry = st_sfc(geoms, crs = 4326))
nbq <- poly2nb(sfp, queen = TRUE)
lwq <- nb2listw(nbq, style = "W", zero.policy = TRUE)
n <- length(v)

# ---------------------------------------------------------------- moran.mc
# exact: permutation p sorts the units by draw p n + k (then by k)
nsim <- 199; seed <- 7
st <- stream(seed)
crd <- card(nbq); nnb <- sum(crd > 0); S0 <- Szero(lwq)
u <- draws(st, 0, n * nsim)
sims <- sapply(0:(nsim - 1), function(p) {
  key <- u[p * n + 1:n]
  moran(v[order(key, seq_len(n))], lwq, nnb, S0, zero.policy = TRUE)$I
})
obs <- moran(v, lwq, nnb, S0, zero.policy = TRUE)$I
res <- c(snap(sims, obs), obs); xrank <- rank(res)[nsim + 1]; diff <- (nsim + 1) - xrank
out(t = "moran_mc", key = "exact", I = obs, rank = xrank, p_greater = punif((diff + 1) / (nsim + 1)),
    p_less = punif((diff + 1) / (nsim + 1), lower.tail = FALSE),
    p_two_sided = punif(abs(xrank - (nsim + 1) / 2) / (nsim + 1), 0, 0.5, lower.tail = FALSE),
    mean = mean(sims), var = var(sims))
# mc: spdep's moran.mc with R's generator, 9999 permutations
set.seed(20261222)
mc <- moran.mc(v, lwq, nsim = 9999, zero.policy = TRUE, alternative = "less")
out(t = "moran_mc_r", key = "9999", I = mc$statistic[[1]], p_less = mc$p.value, mean = mean(mc$res[1:9999]), var = var(mc$res[1:9999]))
ev <- sapply(pl, function(r) r$events) * 1
pop <- sapply(pl, function(r) r$pop)
rate <- ev / pop
# moran.mc on events and on rates (moderate autocorrelation: the p-values are away from 0 and 1)
for (f in c("events", "rate")) {
  x <- if (f == "events") ev else rate
  u <- draws(st, 0, n * nsim)
  sims <- sapply(0:(nsim - 1), function(p) moran(x[order(u[p * n + 1:n], seq_len(n))], lwq, nnb, S0, zero.policy = TRUE)$I)
  obs <- moran(x, lwq, nnb, S0, zero.policy = TRUE)$I
  res <- c(snap(sims, obs), obs); xrank <- rank(res)[nsim + 1]; diff <- (nsim + 1) - xrank
  out(t = "moran_mc", key = paste("exact", f), I = obs, rank = xrank, p_greater = punif((diff + 1) / (nsim + 1)),
      p_less = punif((diff + 1) / (nsim + 1), lower.tail = FALSE),
      p_two_sided = punif(abs(xrank - (nsim + 1) / 2) / (nsim + 1), 0, 0.5, lower.tail = FALSE),
      mean = mean(sims), var = var(sims))
  set.seed(20261222)
  mc <- moran.mc(x, lwq, nsim = 9999, zero.policy = TRUE, alternative = "greater")
  out(t = "moran_mc_r", key = f, I = mc$statistic[[1]], p_greater = mc$p.value)
}

# ---------------------------------------------------------------- localmoran_perm
# exact: simulation p of unit k draws its C_k values from the other units, slot s from draw (k nsim + p) Cmax + s
lisa_perm_exact <- function(x, lw, nsim, seed) {
  st <- stream(seed)
  z <- x - mean(x); s2 <- sum(z^2) / n
  crd <- card(lw$neighbours); cmax <- max(crd)
  lz <- lag.listw(lw, z, zero.policy = TRUE)
  Ii <- (z / s2) * lz
  r <- matrix(NA, n, 9)
  for (i in 1:n) {
    r[i, 1] <- Ii[i]
    if (crd[i] == 0) next
    z_i <- z[-i]; wi <- lw$weights[[i]]
    res_p <- sapply(0:(nsim - 1), function(p) {
      u <- draws(st, ((i - 1) * nsim + p) * cmax, crd[i])
      (z[i] / s2) * sum(wi * z_i[floor(u * (n - 1)) + 1])
    })
    sn <- snap(res_p, Ii[i])
    xrank <- rank(c(sn, Ii[i]))[nsim + 1]
    rnk0 <- sum(sn >= Ii[i]); rnk <- min(rnk0, nsim - rnk0)
    gr <- punif((1:(nsim + 1)) / (nsim + 1), 0, 1, lower.tail = FALSE); ts <- pmin(gr, rev(gr)) * 2
    r[i, 2:9] <- c(mean(res_p), var(res_p), (Ii[i] - mean(res_p)) / sqrt(var(res_p)),
                   2 * pnorm(abs((Ii[i] - mean(res_p)) / sqrt(var(res_p))), lower.tail = FALSE),
                   ts[as.integer(xrank)], (rnk + 1) / (nsim + 1), e1071::skewness(res_p), e1071::kurtosis(res_p))
  }
  r
}
for (f in c("v", "events")) {
  x <- if (f == "v") v else ev
  r <- lisa_perm_exact(x, lwq, nsim, seed)
  for (i in 1:n) out(t = "lisa_perm", key = paste(f, ids[i]), ii = r[i, 1], e_ii = r[i, 2], var_ii = r[i, 3], z = r[i, 4],
                     p = r[i, 5], p_sim = r[i, 6], p_folded = r[i, 7], skewness = r[i, 8], kurtosis = r[i, 9])
  # mc: spdep's localmoran_perm with R's generator, 9999 simulations
  set.seed(20261222)
  lp <- localmoran_perm(x, lwq, nsim = 9999, zero.policy = TRUE)
  for (i in 1:n) out(t = "lisa_perm_r", key = paste(f, ids[i]), e_ii = lp[i, 2], var_ii = lp[i, 3], p_sim = lp[i, 6],
                     p_folded = lp[i, 7])
}

# ---------------------------------------------------------------- Ripley's K and L
suppressMessages(library(spatstat))
pt <- rd("pts.jsonl")
lon <- sapply(pt, function(r) r$lon); lat <- sapply(pt, function(r) r$lat)
# planar, in Quebec Lambert (EPSG:32198) from NAD83 (EPSG:4269): the extension takes WGS 84 and NAD83 as one datum
xy <- st_coordinates(st_transform(st_as_sf(data.frame(lon, lat), coords = c("lon", "lat"), crs = 4269), 32198))
rmax <- 10000; nr <- 20; rr <- (0:nr) * rmax / nr
kest_out <- function(key, X) {
  K <- as.data.frame(Kest(X, r = rr, correction = c("none", "border", "translate", "isotropic")))
  L <- as.data.frame(Lest(X, r = rr, correction = c("none", "border", "translate", "isotropic")))
  # the border correction asked alone (or with "none"): spatstat's exact sum (Kborder.engine, in C).  Asked with
  # translate or isotropic on a polygonal window, Kest takes another way (Kount), which puts each distance to the
  # edge in a bin of r and gives other values (here up to 2 % apart)
  K$border <- Kest(X, r = rr, correction = c("none", "border"))$border
  L$border <- Lest(X, r = rr, correction = c("none", "border"))$border
  # the translation and isotropic corrections: the extension gives them for a rectangle only
  if (!is.rectangle(Window(X))) K$trans <- K$iso <- L$trans <- L$iso <- NA
  for (k in seq_along(rr)) {
    out(t = "kest", key = paste(key, k - 1), r = rr[k], n = npoints(X), area = area(Window(X)), theo = K$theo[k],
        un = K$un[k], border = K$border[k], trans = K$trans[k], iso = K$iso[k],
        l_un = L$un[k], l_border = L$border[k], l_trans = L$trans[k], l_iso = L$iso[k])
  }
}
# a rectangle: the box of the points grown by 1 km (whole metres, given to the extension as they are)
bx <- c(floor(min(xy[, 1])) - 1000, floor(min(xy[, 2])) - 1000, ceiling(max(xy[, 1])) + 1000, ceiling(max(xy[, 2])) + 1000)
out(t = "kest_win", key = "rect", xmin = bx[1], ymin = bx[2], xmax = bx[3], ymax = bx[4])
kest_out("rect", ppp(xy[, 1], xy[, 2], window = owin(bx[c(1, 3)], bx[c(2, 4)])))
# a polygon in lon/lat with a hole, projected vertex by vertex (the points in the hole are left out)
outer <- rbind(c(-71.85, 46.45), c(-70.75, 46.45), c(-70.7, 46.8), c(-70.9, 47.15), c(-71.6, 47.15), c(-71.85, 46.8), c(-71.85, 46.45))
hole <- rbind(c(-71.3, 46.7), c(-71.3, 46.85), c(-71.1, 46.85), c(-71.1, 46.7), c(-71.3, 46.7))
pj <- function(m) st_coordinates(st_transform(st_sfc(st_multipoint(m), crs = 4269), 32198))[, 1:2]
po <- pj(outer); ph <- pj(hole)
# (spatstat: the outer ring counterclockwise, the hole clockwise, as given; no closing vertex)
Wp <- owin(poly = list(list(x = po[-1, 1], y = po[-1, 2]), list(x = ph[-1, 1], y = ph[-1, 2])))
inW <- inside.owin(xy[, 1], xy[, 2], Wp)
out(t = "kest_win", key = "poly", n_in = sum(inW), area = area(Wp))
kest_out("poly", ppp(xy[inW, 1], xy[inW, 2], window = Wp))
# a small rectangle, 2 km × 1 km, so that r passes half its diagonal, 1,118.0 m (translation and isotropic: NA from
# there, as Kest gives them for a rectangle, through Krect.engine): 40 points in lon/lat (written here for the
# extension), r = 0, 100, .. 1,500
set.seed(20261222)
sl <- round(cbind(-71.2 + runif(60, -0.013, 0.013), 46.8 + runif(60, -0.0045, 0.0045)), 7)
sxy <- st_coordinates(st_transform(st_as_sf(data.frame(lon = sl[, 1], lat = sl[, 2]), coords = c("lon", "lat"), crs = 4269), 32198))
sw <- owin(c(-206749, -204749), c(314995, 315995))
ins <- inside.owin(sxy[, 1], sxy[, 2], sw)
sl <- sl[ins, ][1:40, ]; sxy <- sxy[ins, ][1:40, ]
for (i in 1:40) out(t = "kest_pts", key = "small", lon = sl[i, 1], lat = sl[i, 2])
rr <- (0:15) * 1500 / 15
kest_out("small", ppp(sxy[, 1], sxy[, 2], window = sw))

# ---------------------------------------------------------------- quadrat counts
# quadrat.test (Pearson's X2, the chi-squared p-values): the rectangle and the polygon with a hole of geo_kest
qt_out <- function(key, X, nx, ny) {
  a <- quadrat.test(X, nx, ny, alternative = "two.sided")
  b <- quadrat.test(X, nx, ny, alternative = "clustered")
  cc <- quadrat.test(X, nx, ny, alternative = "regular")
  out(t = "quadrat", key = key, n = npoints(X), tiles = length(a$observed), X2 = a$statistic[[1]],
      df = a$parameter[[1]], p = a$p.value, p_clustered = b$p.value, p_regular = cc$p.value,
      sum_expected = sum(a$expected), max_expected = max(a$expected), min_expected = min(a$expected))
}
Xr <- ppp(xy[, 1], xy[, 2], window = owin(bx[c(1, 3)], bx[c(2, 4)]))
Xp <- ppp(xy[inW, 1], xy[inW, 2], window = Wp)
# On a polygon, spatstat clips the quadrats with polyclip, on coordinates rounded to integers of its own scale: its
# areas are off by up to 5e-9 (relative), and so is X2.  The exact test, from the areas of GEOS (sf) and the
# counts of quadratcount, is compared closely ("quadrat"); spatstat's own numbers loosely ("quadrat_sp", 1e-6).
qt_exact <- function(key, X, poly, nx, ny) {
  fr <- Frame(Window(X)); xb <- seq(fr$xrange[1], fr$xrange[2], length.out = nx + 1); yb <- seq(fr$yrange[1], fr$yrange[2], length.out = ny + 1)
  a <- c(); for (j in ny:1) for (i in 1:nx) {
    r <- st_polygon(list(rbind(c(xb[i], yb[j]), c(xb[i + 1], yb[j]), c(xb[i + 1], yb[j + 1]), c(xb[i], yb[j + 1]), c(xb[i], yb[j]))))
    a <- c(a, sum(st_area(st_intersection(poly, r))))
  }
  O <- as.vector(t(as.table(quadratcount(X, nx, ny))))
  a <- a[a > 0]; stopifnot(length(a) == length(O))
  E <- npoints(X) * a / sum(a); X2 <- sum((O - E)^2 / E); df <- length(O) - 1
  up <- pchisq(X2, df, lower.tail = FALSE); lo <- pchisq(X2, df)
  out(t = "quadrat", key = key, n = npoints(X), tiles = length(O), X2 = X2, df = df, p = 2 * min(up, lo), p_clustered = up,
      p_regular = lo, sum_expected = sum(E), max_expected = max(E), min_expected = min(E))
}
Gp <- st_polygon(list(po, ph))
suppressWarnings({
  qt_out("rect 5x4", Xr, 5, 4); qt_out("rect 1x2", Xr, 1, 2)
  qt_exact("poly 4x3", Xp, Gp, 4, 3); qt_exact("poly 6x6", Xp, Gp, 6, 6)
  qt_out("poly 4x3 spatstat", Xp, 4, 3); qt_out("poly 6x6 spatstat", Xp, 6, 6)
})
# the chi-squared distribution over a grid of df and quantiles
for (d in c(1, 2, 3, 5, 10, 24, 99, 399, 1000, 9999)) for (q in c(1e-6, 0.01, 0.5, 0.99, 1 - 1e-9)) {
  x <- qchisq(q, d)
  out(t = "chisq", key = sprintf("%d %g", d, q), x = x, df = d, sf = pchisq(x, d, lower.tail = FALSE), cdf = pchisq(x, d))
}

# ---------------------------------------------------------------- Geary's C, join counts, Lee's L
lwqb <- nb2listw(nbq, style = "B", zero.policy = TRUE)
for (wn in c("queen_w", "queen")) {
  lw <- if (wn == "queen_w") lwq else lwqb
  for (f in c("v", "events")) {
    x <- if (f == "v") v else ev
    a <- geary.test(x, lw, randomisation = TRUE, zero.policy = TRUE, alternative = "two.sided")
    b <- geary.test(x, lw, randomisation = FALSE, zero.policy = TRUE, alternative = "two.sided")
    a1 <- geary.test(x, lw, randomisation = TRUE, zero.policy = TRUE)
    b1 <- geary.test(x, lw, randomisation = FALSE, zero.policy = TRUE)
    out(t = "geary", key = paste(wn, f), C = a$estimate[[1]], EC = a$estimate[[2]], VC_rand = a$estimate[[3]],
        VC_norm = b$estimate[[3]], z_rand = a$statistic[[1]], z_norm = b$statistic[[1]], p_rand = a$p.value,
        p_norm = b$p.value, p_rand_greater = a1$p.value, p_norm_greater = b1$p.value)
  }
  # three categories of v (h above 8, m above 5, l), and two of events (even, odd)
  cats <- list(c3 = factor(ifelse(v > 8, "h", ifelse(v > 5, "m", "l"))), c2 = factor(ifelse(ev %% 2 == 0, "even", "odd")))
  for (cn in names(cats)) {
    jg <- joincount.test(cats[[cn]], lw, zero.policy = TRUE)
    jt <- joincount.test(cats[[cn]], lw, zero.policy = TRUE, alternative = "two.sided")
    lev <- levels(cats[[cn]])
    for (k in seq_along(lev)) out(t = "joincount", key = paste(wn, cn, lev[k]), jc = jg[[k]]$estimate[[1]], E = jg[[k]]$estimate[[2]],
                                  V = jg[[k]]$estimate[[3]], z = jg[[k]]$statistic[[1]], p_greater = jg[[k]]$p.value, p = jt[[k]]$p.value)
  }
  for (f in c("events", "pop")) {
    y <- if (f == "events") ev else pop * 1
    a <- lee.test(v, y, lw, zero.policy = TRUE, alternative = "two.sided")
    a1 <- lee.test(v, y, lw, zero.policy = TRUE)
    out(t = "lee", key = paste(wn, f), L = a$estimate[[1]], EL = a$estimate[[2]], VL = a$estimate[[3]], z = a$statistic[[1]],
        p = a$p.value, p_greater = a1$p.value)
  }
}

# ---------------------------------------------------------------- IDW, the empirical variogram and its fit (gstat)
# A field over the 400 points, from their coordinates and weight; the targets, a grid of 6 x 5 nodes; planar
# distances in EPSG:32198 (gstat on projected coordinates).
suppressMessages(library(gstat))
fv <- 10 + 2 * sin(lon * 15) + 2 * cos(lat * 20) + sapply(pt, function(r) r$w) * 0.3
fs <- st_sf(v = fv, geometry = st_sfc(lapply(1:nrow(xy), function(i) st_point(xy[i, 1:2])), crs = 32198))
gl <- expand.grid(i = 0:5, j = 0:4); glon <- -71.8 + gl$i * 0.2; glat <- 46.5 + gl$j * 0.15
gxy <- st_coordinates(st_transform(st_as_sf(data.frame(lon = glon, lat = glat), coords = c("lon", "lat"), crs = 4269), 32198))
gs <- st_sf(geometry = st_sfc(lapply(1:nrow(gxy), function(i) st_point(gxy[i, 1:2])), crs = 32198))
for (cfg in list(list(k = "p2", idp = 2), list(k = "p2 n8", idp = 2, nmax = 8), list(k = "p1 d5000", idp = 1, maxdist = 5000),
                 list(k = "p3 n4 d8000", idp = 3, nmax = 4, maxdist = 8000), list(k = "p0", idp = 0))) {
  a <- c(list(v ~ 1, fs, gs, idp = cfg$idp, debug.level = 0), cfg[intersect(names(cfg), c("nmax", "maxdist"))])
  pr <- do.call(idw, a)$var1.pred
  for (c in seq_along(pr)) out(t = "idw", key = paste(cfg$k, c), pred = pr[c])
}
for (c in seq_along(glon)) out(t = "idw_target", key = as.character(c), lon = glon[c], lat = glat[c])
for (cfg in list(list(k = "30000/2000", cutoff = 30000, width = 2000), list(k = "8000/500", cutoff = 8000, width = 500))) {
  vg <- variogram(v ~ 1, fs, cutoff = cfg$cutoff, width = cfg$width)
  for (b in seq_len(nrow(vg))) out(t = "variogram", key = paste(cfg$k, round(vg$dist[b] / cfg$width - 0.5)), np = vg$np[b], dist = vg$dist[b], gamma = vg$gamma[b])
}
# the fit on the first 10 bins of 30000/2000: gstat's best of 8 starts, and its sse (fit.method 7, weights np / dist²);
# the extension's minimum is at most this
vg <- variogram(v ~ 1, fs, cutoff = 30000, width = 2000)[1:10, ]
for (m in c("Sph", "Exp", "Gau")) {
  best <- NULL
  for (a in c(3000, 8000, 15000, 30000)) for (ps in c(1, 4)) {
    f <- suppressWarnings(fit.variogram(vg, vgm(ps, m, a, 0.5), fit.method = 7))
    if (is.null(best) || attr(f, "SSErr") < attr(best, "SSErr")) best <- f
  }
  out(t = "variogram_fit", key = m, nugget = best$psill[1], psill = best$psill[2], range = best$range[2], sse = attr(best, "SSErr"))
}

# ---------------------------------------------------------------- GWR and local statistics (GWmodel)
# gw.jsonl: 60 points in a 10 km square (planar coordinates px, py), y = 3 + (1 + px / 5000) x1 - 0.02 x2 + noise,
# made once by R (set.seed(11)); fixed bandwidths, Euclidean distances.
suppressMessages({ library(sp); library(GWmodel) })
gw <- stream_in(file(file.path(if (length(args) > 0) args[1] else "validation/geostat", "gw.jsonl")), verbose = FALSE)
gsp <- SpatialPointsDataFrame(cbind(gw$px, gw$py), gw)
gdm <- gw.dist(cbind(gw$px, gw$py))
for (cfg in list(list(k = "bisquare 4000 x1 x2", f = y ~ x1 + x2, kernel = "bisquare", bw = 4000),
                 list(k = "gaussian 1500 x1", f = y ~ x1, kernel = "gaussian", bw = 1500),
                 list(k = "boxcar 5000 x1 x2", f = y ~ x1 + x2, kernel = "boxcar", bw = 5000))) {
  g <- gwr.basic(cfg$f, data = gsp, bw = cfg$bw, kernel = cfg$kernel, adaptive = FALSE)
  r <- as.data.frame(g$SDF); two <- "x2" %in% names(r)
  for (i in seq_len(nrow(r))) out(t = "gwr", key = paste(cfg$k, gw$tid[i]), b0 = r$Intercept[i], b1 = r$x1[i], b2 = if (two) r$x2[i] else NULL,
                                  se0 = r$Intercept_SE[i], se1 = r$x1_SE[i], se2 = if (two) r$x2_SE[i] else NULL,
                                  t0 = r$Intercept_TV[i], t1 = r$x1_TV[i], t2 = if (two) r$x2_TV[i] else NULL, yhat = r$yhat[i],
                                  residual = r$residual[i], stud_residual = r$Stud_residual[i], local_r2 = r$Local_R2[i])
  dg <- g$GW.diagnostic
  out(t = "gwr_diag", key = cfg$k, rss = dg$RSS.gw, aic = dg$AIC, aicc = dg$AICc, enp = dg$enp, edf = dg$edf, r2 = dg$gw.R2,
      r2_adj = dg$gwR2.adj, bic = dg$BIC)
}
X2 <- as.matrix(cbind(1, gw$x1, gw$x2))
for (b in c(3000, 3906.399, 4000, 8000)) {
  # (gwr.cv, gwr.aic and bw.gwr print their scores: kept out of the output)
  invisible(capture.output(cv <- gwr.cv(b, X2, gw$y, "bisquare", FALSE, cbind(gw$px, gw$py), dMat = gdm)))
  invisible(capture.output(ai <- gwr.aic(b, X2, gw$y, "bisquare", FALSE, cbind(gw$px, gw$py), dMat = gdm)))
  out(t = "gwr_bw", key = paste("bisquare", b), cv = cv, aicc = ai)
}
invisible(capture.output(bwb <- bw.gwr(y ~ x1 + x2, data = gsp, kernel = "bisquare", adaptive = FALSE)))
out(t = "gwr_bw_best", key = "bisquare", bw = bwb)
for (cfg in list(list(k = "bisquare 4000 x1 y", vars = c("x1", "y"), kernel = "bisquare", bw = 4000),
                 list(k = "gaussian 2000 x2", vars = c("x2"), kernel = "gaussian", bw = 2000))) {
  s <- as.data.frame(gwss(gsp, vars = cfg$vars, kernel = cfg$kernel, adaptive = FALSE, bw = cfg$bw)$SDF)
  for (i in seq_len(nrow(s))) {
    v1 <- cfg$vars[1]; two <- length(cfg$vars) == 2; v2 <- if (two) cfg$vars[2] else ""
    out(t = "gwss", key = paste(cfg$k, gw$tid[i]), mean_x = s[i, paste0(v1, "_LM")], sd_x = s[i, paste0(v1, "_LSD")], var_x = s[i, paste0(v1, "_LVar")],
        skew_x = s[i, paste0(v1, "_LSKe")], cv_x = s[i, paste0(v1, "_LCV")],
        mean_y = if (two) s[i, paste0(v2, "_LM")] else NULL, sd_y = if (two) s[i, paste0(v2, "_LSD")] else NULL,
        var_y = if (two) s[i, paste0(v2, "_LVar")] else NULL, skew_y = if (two) s[i, paste0(v2, "_LSKe")] else NULL,
        cv_y = if (two) s[i, paste0(v2, "_LCV")] else NULL, cov = if (two) s[i, paste0("Cov_", v1, ".", v2)] else NULL,
        corr = if (two) s[i, paste0("Corr_", v1, ".", v2)] else NULL, spearman = if (two) s[i, paste0("Spearman_rho_", v1, ".", v2)] else NULL)
  }
}

# ---------------------------------------------------------------- emerging hot spots (sfdep)
# The 51 polygons over 8 times: x = v + 0.4 t for ids up to 12, + 0.2 sin(7 id + 3 t); queen neighbours, k = 1.
# "ehs_gi": sfdep's own Gi* (exact); "ehs_mc": its p_sim with R's generator (Monte Carlo); "ehs_psim" and "ehs": the
# extension's draws written again here (as for lisa_perm), then sfdep's own classify_hotspot on them (exact).
suppressMessages({ library(sfdep); library(Kendall) })
Tn <- 8; K <- 1; nsim_e <- 99; seed_e <- 5
ed <- expand.grid(id = ids, t = 1:Tn)
ed$x <- v[match(ed$id, ids)] + ifelse(ed$id <= 12, 0.4 * ed$t, 0) + 0.2 * sin(ed$id * 7 + ed$t * 3)
stc <- spacetime(ed, sfp, .loc_col = "id", .time_col = "t")
set.seed(20261222)
eh <- suppressWarnings(emerging_hotspot_analysis(stc, "x", k = K, nsim = 999, include_gi = TRUE))
eg <- attr(eh, "gi_star")   # in the order of time, then place
for (o in seq_len(nrow(eg))) {
  out(t = "ehs_gi", key = paste(ids[(o - 1) %% n + 1], (o - 1) %/% n + 1), gi_star = eg$gi_star[o])
  out(t = "ehs_mc", key = paste(ids[(o - 1) %% n + 1], (o - 1) %/% n + 1), p_sim = eg$p_sim[o])
}
# the extension's permutations: observation o (0-based) = (t - 1) n + k, its L card slots drawn among the N - 1 others
nbs <- include.self(nbq); card <- lengths(nbs)
N <- n * Tn; xs <- ed$x; M <- (K + 1) * max(card); st_e <- stream(seed_e)
mt <- tapply(xs, rep(1:Tn, each = n), mean); s2t <- tapply(xs, rep(1:Tn, each = n), function(z) sum((z - mean(z))^2) / length(z))
psim <- numeric(N)
for (o in 0:(N - 1)) {
  k <- o %% n + 1; tt <- o %/% n + 1; L <- min(K, tt - 1) + 1; m <- L * card[k]
  sd_o <- sqrt(s2t[tt] * (n * L / card[k] - L^2) / (n - 1))
  gs <- numeric(nsim_e)
  for (p in 0:(nsim_e - 1)) {
    u <- draws(st_e, (o * nsim_e + p) * M, m)
    j <- floor(u * (N - 1)); j <- ifelse(j >= o, j + 1, j)
    gs[p + 1] <- (sum(xs[j + 1]) / card[k] - L * mt[tt]) / sd_o
  }
  g0 <- eg$gi_star[o + 1]; gs <- snap(gs, g0)
  psim[o + 1] <- min(sum(g0 >= gs) + 1, sum(g0 <= gs) + 1) / (nsim_e + 1)
  out(t = "ehs_psim", key = paste(ids[k], tt), p_sim = psim[o + 1])
}
for (k in seq_len(n)) {
  rows <- seq(k, N, by = n)
  ch <- sfdep:::classify_hotspot(data.frame(gi_star = eg$gi_star[rows], p_sim = psim[rows]), 0.05)
  out(t = "ehs", key = as.character(ids[k]), tau = as.numeric(ch$tau), p_value = as.numeric(ch$sl), classification = ch$classification)
}
