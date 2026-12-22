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
