# The reference values of the thin plate spline (lot 3), computed by R from the test data (pts.jsonl, meuse.jsonl).
# usage: Rscript validation/geostat/reference3-tps.R validation/geostat > validation/geostat/expected-r3-tps.jsonl
# Optional: validate3.sh compares the extension with the file this writes, which is in the repository.  Needs R with
# fields (18.0), sf (1.1, with PROJ) and jsonlite.
# Each line is a JSON record {t, key, ...}, as reference3.R's.  LAMBDA > 0: fields::Tps(x, v, lambda, scale.type =
# "unscaled") and its predict.  LAMBDA 0 (Tps refuses it: its Cholesky needs K + lambda I definite): the same
# equations, K c + T d = v and Tᵀ c = 0, with fields' kernel Rad.cov(m = 2), solved in the null space of Tᵀ (R's
# QR; the whole system, solved at once, is refused by R's solve as badly scaled: K is about 1e6, T about 1).
suppressMessages({ library(sf); library(fields); library(jsonlite) })
args <- commandArgs(trailingOnly = TRUE)
d <- if (length(args) > 0) args[1] else "validation/geostat"
num <- function(x) if (is.null(x) || length(x) == 0 || is.na(x)) "null" else if (!is.finite(x)) "null" else sprintf("%.17g", x)
out <- function(...) {
  l <- list(...)
  cat("{", paste(sprintf("\"%s\":%s", names(l), sapply(l, function(v) if (is.character(v)) toJSON(v, auto_unbox = TRUE) else num(v))), collapse = ","), "}\n", sep = "")
}
rd <- function(f) stream_in(file(file.path(d, f)), verbose = FALSE, simplifyVector = FALSE)
proj <- function(lon, lat, from, to) st_coordinates(st_transform(st_as_sf(data.frame(lon, lat), coords = c("lon", "lat"), crs = from), to))[, 1:2]

# the field of reference2.R over the 400 points (EPSG:32198 from NAD83) and the targets of reference3.R's kriging
pt <- rd("pts.jsonl")
lon <- sapply(pt, function(r) r$lon); lat <- sapply(pt, function(r) r$lat)
pv <- 10 + 2 * sin(lon * 15) + 2 * cos(lat * 20) + sapply(pt, function(r) r$w) * 0.3
pxy <- proj(lon, lat, 4269, 32198)
gl <- expand.grid(i = 0:5, j = 0:4); pg <- proj(-71.8 + gl$i * 0.2, 46.5 + gl$j * 0.15, 4269, 32198)
# meuse: log(zinc), in UTM 31N (EPSG:32631) from WGS 84; the targets, every 40th node of meuse.grid
me <- rd("meuse.jsonl")
ms <- Filter(function(r) !is.null(r$mid), me); mg <- Filter(function(r) !is.null(r$gid), me)
mxy <- proj(sapply(ms, function(r) r$lon), sapply(ms, function(r) r$lat), 4326, 32631)
mv <- log(sapply(ms, function(r) r$zinc))
mgxy <- proj(sapply(mg, function(r) r$lon), sapply(mg, function(r) r$lat), 4326, 32631)

tps <- function(x, v, g, lambda) {
  if (lambda > 0) return(as.numeric(predict(Tps(x, v, lambda = lambda, scale.type = "unscaled"), g)))
  # the null space of Tᵀ by R's QR (Q2: c = Q2 w, Q2ᵀ K Q2 w = Q2ᵀ v, of condition 5e4 on meuse), then the plane
  # by least squares on T d = v - K c (exact); the plane in coordinates centred on the points (the same spline)
  m0 <- colMeans(x); T <- cbind(1, sweep(x, 2, m0)); K <- Rad.cov(x, x, m = 2)
  Q2 <- qr.Q(qr(T), complete = TRUE)[, -(1:3)]
  c <- Q2 %*% solve(t(Q2) %*% K %*% Q2, t(Q2) %*% v)
  dd <- qr.solve(T, v - K %*% c)
  as.numeric(Rad.cov(g, x, m = 2) %*% c + cbind(1, sweep(g, 2, m0)) %*% dd)
}
# at the targets, then at the points themselves (the fitted values)
for (cfg in list(list(k = "meuse", x = mxy, v = mv, g = mgxy, l = c(0, 10, 1000, 1e5)),
                 list(k = "pts", x = pxy, v = pv, g = pg, l = c(0, 1e4, 1e7)))) {
  for (l in cfg$l) {
    p <- tps(cfg$x, cfg$v, rbind(cfg$g, cfg$x), l)
    ng <- nrow(cfg$g)
    for (i in seq_along(p)) out(t = "tps", key = paste(cfg$k, l, if (i <= ng) "t" else "p", if (i <= ng) i else i - ng), pred = p[i])
  }
}
