# The reference values of lot 3 (kriging, cross-validation, relative risk), computed by R from the test data
# (pts.jsonl, meuse.jsonl, relrisk.jsonl).
# usage: Rscript validation/geostat/reference3.R validation/geostat > validation/geostat/expected-r3.jsonl
# Optional: validate3.sh compares the extension with the file this writes, which is in the repository.  Needs R with
# gstat (2.1-7), spatstat (3.6), sf (1.1, with PROJ) and jsonlite.
# Each line is a JSON record {t, key, ...}: t the test.  Numbers with 17 significant digits; NA as null.
suppressMessages({ library(sf); library(gstat); library(spatstat); library(jsonlite) })
args <- commandArgs(trailingOnly = TRUE)
d <- if (length(args) > 0) args[1] else "validation/geostat"
num <- function(x) if (is.null(x) || length(x) == 0 || is.na(x)) "null" else if (is.logical(x)) tolower(as.character(x)) else if (is.character(x)) toJSON(x, auto_unbox = TRUE) else if (!is.finite(x)) "null" else sprintf("%.17g", x)
out <- function(...) {
  l <- list(...)
  cat("{", paste(sprintf("\"%s\":%s", names(l), sapply(l, num)), collapse = ","), "}\n", sep = "")
}
rd <- function(f) stream_in(file(file.path(d, f)), verbose = FALSE, simplifyVector = FALSE)
proj <- function(lon, lat, from, to) st_coordinates(st_transform(st_as_sf(data.frame(lon, lat), coords = c("lon", "lat"), crs = from), to))
pts_sf <- function(xy, v, crs) st_sf(v = v, geometry = st_sfc(lapply(seq_len(nrow(xy)), function(i) st_point(xy[i, 1:2])), crs = crs))

# ---------------------------------------------------------------- the data
# the field of reference2.R over the 400 points, planar in EPSG:32198 from NAD83 (as lot 2); the targets of its IDW
pt <- rd("pts.jsonl")
lon <- sapply(pt, function(r) r$lon); lat <- sapply(pt, function(r) r$lat)
fv <- 10 + 2 * sin(lon * 15) + 2 * cos(lat * 20) + sapply(pt, function(r) r$w) * 0.3
fs <- pts_sf(proj(lon, lat, 4269, 32198), fv, 32198)
gl <- expand.grid(i = 0:5, j = 0:4); glon <- -71.8 + gl$i * 0.2; glat <- 46.5 + gl$j * 0.15
gs <- pts_sf(proj(glon, glat, 4269, 32198), 0, 32198)
for (c in seq_along(glon)) out(t = "krige_target", key = as.character(c), lon = glon[c], lat = glat[c])
# meuse: log(zinc), in UTM 31N (EPSG:32631) from WGS 84; the targets, every 40th node of meuse.grid
me <- rd("meuse.jsonl")
ms <- Filter(function(r) !is.null(r$mid), me); mg <- Filter(function(r) !is.null(r$gid), me)
mxy <- proj(sapply(ms, function(r) r$lon), sapply(ms, function(r) r$lat), 4326, 32631)
mfs <- pts_sf(mxy, log(sapply(ms, function(r) r$zinc)), 32631)
mgs <- pts_sf(proj(sapply(mg, function(r) r$lon), sapply(mg, function(r) r$lat), 4326, 32631), 0, 32631)

# ---------------------------------------------------------------- ordinary kriging (gstat::krige)
m_sph <- vgm(5.04, "Sph", 37900, 0.52); m_exp <- vgm(3, "Exp", 15000, 0.3); m_gau <- vgm(3.51, "Gau", 10940, 0.77)
mm_sph <- vgm(0.59, "Sph", 897, 0.05); mm_exp <- vgm(0.6, "Exp", 350, 0.05)
kcfg <- list(
  list(k = "pts sph n20", data = fs, new = gs, m = m_sph, nmax = 20),
  list(k = "pts sph n50 d20000", data = fs, new = gs, m = m_sph, nmax = 50, maxdist = 20000),
  list(k = "pts exp n10 d8000", data = fs, new = gs, m = m_exp, nmax = 10, maxdist = 8000),
  list(k = "pts gau n30", data = fs, new = gs, m = m_gau, nmax = 30),
  list(k = "pts exp d3000", data = fs, new = gs, m = m_exp, maxdist = 3000),
  list(k = "meuse sph", data = mfs, new = mgs, m = mm_sph),
  list(k = "meuse sph n40", data = mfs, new = mgs, m = mm_sph, nmax = 40),
  list(k = "meuse sph n20 d1000", data = mfs, new = mgs, m = mm_sph, nmax = 20, maxdist = 1000),
  list(k = "meuse exp n30", data = mfs, new = mgs, m = mm_exp, nmax = 30))
for (cfg in kcfg) {
  a <- c(list(v ~ 1, cfg$data, cfg$new, model = cfg[["m"]], debug.level = 0), cfg[intersect(names(cfg), c("nmax", "maxdist"))])
  k <- do.call(krige, a)
  for (c in seq_len(nrow(k))) out(t = "krige", key = paste(cfg$k, c), pred = k$var1.pred[c], var = k$var1.var[c])
}
for (cfg in list(list(k = "pts sph", m = m_sph), list(k = "pts exp", m = m_exp), list(k = "pts gau", m = m_gau),
                 list(k = "meuse sph", m = mm_sph), list(k = "meuse exp", m = mm_exp)))
  out(t = "krige_model", key = cfg$k, model = as.character(cfg[["m"]]$model[2]),
      nugget = cfg[["m"]]$psill[1], psill = cfg[["m"]]$psill[2], range = cfg[["m"]]$range[2])

# ---------------------------------------------------------------- leave-one-out cross-validation (gstat::krige.cv)
ccfg <- list(
  list(k = "pts sph n20", data = fs, m = m_sph, nmax = 20),
  list(k = "pts exp n10 d8000", data = fs, m = m_exp, nmax = 10, maxdist = 8000),
  list(k = "meuse sph n40", data = mfs, m = mm_sph, nmax = 40),
  list(k = "meuse exp n30", data = mfs, m = mm_exp, nmax = 30),
  list(k = "idw pts p2 n8", data = fs, idp = 2, nmax = 8),
  list(k = "idw pts p1 d5000", data = fs, idp = 1, maxdist = 5000),
  list(k = "idw meuse p2", data = mfs, idp = 2))
for (cfg in ccfg) {
  a <- c(list(v ~ 1, cfg$data, verbose = FALSE, debug.level = 0), cfg[intersect(names(cfg), c("nmax", "maxdist"))])
  # (cfg[["m"]]: cfg$m would match maxdist, partially)
  if (!is.null(cfg[["m"]])) a$model <- cfg[["m"]] else a$set <- list(idp = cfg$idp)
  cv <- suppressWarnings(do.call(krige.cv, a))
  for (i in seq_len(nrow(cv))) out(t = "cv", key = paste(cfg$k, i), observed = cv$observed[i], pred = cv$var1.pred[i],
                                   var = if (is.null(cfg[["m"]])) NULL else cv$var1.var[i], residual = cv$residual[i],
                                   zscore = if (is.null(cfg[["m"]])) NULL else cv$zscore[i])
}

# ---------------------------------------------------------------- relative risk (spatstat relrisk, bw.relrisk)
rr <- rd("relrisk.jsonl")
for (set in c("amacrine", "lansing", "ants")) {
  r <- Filter(function(z) z$set == set, rr)
  win <- Filter(function(z) !is.null(z$window), r)[[1]]$window
  p <- Filter(function(z) !is.null(z$pid), r); tg <- Filter(function(z) !is.null(z$cid), r)
  xy <- proj(sapply(p, function(z) z$lon), sapply(p, function(z) z$lat), 4269, 32198)
  W <- if (!is.null(win$xmin)) owin(c(win$xmin, win$xmax), c(win$ymin, win$ymax)) else {
    v <- do.call(rbind, lapply(win$coordinates[[1]], unlist))
    pv <- st_coordinates(st_transform(st_sfc(st_multipoint(v), crs = 4269), 32198))[, 1:2]
    owin(poly = list(x = pv[-1, 1], y = pv[-1, 2]))
  }
  mk <- factor(ifelse(sapply(p, function(z) z$case), "case", "control"), levels = c("control", "case"))
  X <- ppp(xy[, 1], xy[, 2], window = W, marks = mk)
  stopifnot(npoints(X) == length(p))
  nc <- sum(mk == "case"); nk <- sum(mk == "control")
  out(t = "rr_set", key = set, n = npoints(X), n_case = nc, area = area(W))
  txy <- proj(sapply(tg, function(z) z$lon), sapply(tg, function(z) z$lat), 4269, 32198)
  for (s in switch(set, amacrine = c(500, 1000, 2500), lansing = c(800, 2000), ants = c(1000, 2500))) {
    pr <- relrisk(X, sigma = s, at = "points")
    stopifnot(is.null(attr(pr, "warnings")))
    rk <- relrisk(X, sigma = s, at = "points", relative = TRUE)
    pn <- relrisk(X, sigma = s, at = "points", normalise = TRUE)
    rn <- relrisk(X, sigma = s, at = "points", relative = TRUE, normalise = TRUE)
    for (i in seq_len(npoints(X))) out(t = "relrisk", key = paste(set, s, p[[i]]$pid), p = pr[i], rr = rk[i], p_norm = pn[i], rr_norm = rn[i])
    # at the targets: the densities of the cases and of the controls (densityfun: exact sums within 8 sigma; the
    # edge correction, the same for both, cancels in the ratio)
    Y <- split(X)
    dc <- densityfun(Y$case, sigma = s, edge = FALSE)(txy[, 1], txy[, 2])
    dk <- densityfun(Y$control, sigma = s, edge = FALSE)(txy[, 1], txy[, 2])
    for (i in seq_along(tg)) out(t = "relrisk_at", key = paste(set, s, tg[[i]]$cid), p = dc[i] / (dc[i] + dk[i]), rr = dc[i] / dk[i],
                                  p_norm = dc[i] / (dc[i] + dk[i]) * (nc + nk) / nc, rr_norm = dc[i] / dk[i] * nk / nc)
  }
  for (m in c("likelihood", "leastsquares")) {
    b <- suppressWarnings(bw.relrisk(X, method = m))
    out(t = "relrisk_bw", key = paste(set, m), sigma = as.numeric(b), iopt = attr(b, "iopt"), hmin = min(attr(b, "h")), hmax = max(attr(b, "h")))
    h <- attr(b, "h"); cv <- attr(b, "cv")
    for (k in seq_along(h)) out(t = "relrisk_cv", key = paste(set, m, k), h = h[k], cv = cv[k])
  }
}
