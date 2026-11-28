# lab/R/lab_palette.R
# Colours for the lab's data marks. Ordered data use the app's one-hue slate ramp
# (THEME$ramp in R/theme.R). Change data (growth / decline) use one diverging pair with a
# grey midpoint, modelled on ColorBrewer PuOr: orange = decline, purple = growth.
# Never teal or the identity colours on lab data marks.

LAB_DIV <- c(neg2 = "#B35806", neg1 = "#E9A15A", mid = "#D5DADD", pos1 = "#A79BCB", pos2 = "#542788")
LAB_INK <- THEME$viewing        # pins, strip-plot dots
LAB_CONTEXT <- THEME$context    # other schools

# Plotly colourscales.
seq_colorscale <- function() {
  r <- THEME$ramp
  lapply(seq_along(r), function(i) list((i - 1) / (length(r) - 1), r[i]))
}
# Diverging scale; `grey_band` is the share of each half kept grey around 0 (0.125 of a
# +/-40% scale = +/-5%).
div_colorscale <- function(grey_band = 0.06) {
  list(list(0, LAB_DIV[["neg2"]]), list(0.25, LAB_DIV[["neg1"]]),
       list(0.5 - grey_band / 2, LAB_DIV[["mid"]]), list(0.5 + grey_band / 2, LAB_DIV[["mid"]]),
       list(0.75, LAB_DIV[["pos1"]]), list(1, LAB_DIV[["pos2"]]))
}

# Vector colour for a % change: grey within +/-grey, full colour at +/-full.
div_colour <- function(pct, grey = 5, full = 40) {
  out <- rep(LAB_DIV[["mid"]], length(pct))
  ok <- !is.na(pct) & abs(pct) > grey
  t <- pmin(1, (abs(pct[ok]) - grey) / (full - grey))
  neg <- pct[ok] < 0
  ramp_neg <- grDevices::colorRamp(c(LAB_DIV[["mid"]], LAB_DIV[["neg1"]], LAB_DIV[["neg2"]]))
  ramp_pos <- grDevices::colorRamp(c(LAB_DIV[["mid"]], LAB_DIV[["pos1"]], LAB_DIV[["pos2"]]))
  rgbv <- matrix(0, sum(ok), 3)
  if (any(neg))  rgbv[neg, ]  <- ramp_neg(t[neg])
  if (any(!neg)) rgbv[!neg, ] <- ramp_pos(t[!neg])
  out[ok] <- grDevices::rgb(rgbv[, 1], rgbv[, 2], rgbv[, 3], maxColorValue = 255)
  out[is.na(pct)] <- NA
  out
}

# CSS variables for the lab page (the app's tokens plus the diverging pair).
lab_css_vars <- function() {
  v <- c(theme_css_vars(), setNames(LAB_DIV, paste0("--div-", names(LAB_DIV))))
  paste0(":root{", paste0(names(v), ":", v, ";", collapse = ""), "}")
}
