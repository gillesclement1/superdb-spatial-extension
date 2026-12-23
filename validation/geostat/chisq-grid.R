# geo_chisq_sf and geo_chisq_cdf against pchisq: 29 df from 0.5 to 1e7, 13 tail probabilities from 1e-100 to
# 1 - 1e-10, x written to 17 digits (Rscript chisq-grid.R, in validation/geostat, writes chisq-grid.jsonl)
dfs <- c(0.5, 1, 2, 3, 5, 10, 30, 100, 300, 399, 401, 1000, 3000, 1e4, 3e4, 1e5, 3e5, 1e6, 3e6, 1e7,
         450, 500, 800, 2000, 5e4, 2e5, 5e5, 2e6, 5e6)
ps <- c(1e-100, 1e-30, 1e-10, 1e-5, 0.001, 0.05, 0.3, 0.5, 0.7, 0.95, 0.999, 1 - 1e-5, 1 - 1e-10)
con <- file("chisq-grid.jsonl", "w")
for (k in dfs) for (p in ps) { x <- qchisq(p, k, lower.tail = FALSE); if (!is.finite(x) || x <= 0) next
  x <- as.numeric(sprintf("%.17g", x))
  writeLines(sprintf('{"df":%.17g,"x":%.17g,"sf":%.17g,"cdf":%.17g}', k, x, pchisq(x, k, lower.tail = FALSE), pchisq(x, k)), con) }
close(con)
