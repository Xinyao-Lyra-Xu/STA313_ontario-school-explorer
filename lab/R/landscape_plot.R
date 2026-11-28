# lab/R/landscape_plot.R
# Plotly views of a landscape: a rotatable 3D surface with the schools as pins, or a top
# view (heatmap of the colour scheme with contour lines of the height scheme).
# `hr` is the height result and `cr` the colour result (NULL = colour shows the height),
# both from run_scheme(). The camera survives re-renders (layout uirevision + transition,
# which makes the htmlwidget call Plotly.react instead of a fresh plot).

colour_range <- function(z, diverging) {
  v <- z[!is.na(z)]
  if (!length(v)) return(list(cmin = 0, cmax = 1))
  if (diverging) {
    lim <- max(5, stats::quantile(abs(v), 0.98, names = FALSE))
    return(list(cmin = -lim, cmax = lim, cmid = 0))
  }
  rng <- range(v); if (diff(rng) == 0) rng <- rng + c(-0.5, 0.5)
  list(cmin = rng[1], cmax = rng[2])
}

colorbar_title <- function(r) paste0(r$label, "<br>(", r$unit, ")")

# The height values the 3D view draws: the height scheme, blank wherever the colour scheme
# is blank (a cell is drawn only if both are defined).
drawn_height <- function(hr, cr = NULL) {
  z <- hr$z
  if (!is.null(cr)) z[is.na(cr$z)] <- NA
  z
}

# Floor of the 3D z axis. 0 for counts, sizes and distances; the minimum for change
# (which runs below 0); for measures that sit far above 0 (results, student shares) a
# round number just below the lowest value, so the surface fills the panel. Whenever the
# floor is above 0, z_axis_note() puts that in the caption.
z_floor <- function(z) {
  zr <- range(z, na.rm = TRUE)
  if (!all(is.finite(zr))) return(0)
  if (zr[1] < 0) return(zr[1])
  if (zr[1] > 0.35 * zr[2]) return(floor(zr[1] - 0.08 * diff(zr)))
  0
}

# Caption line for a zoomed height axis (same rule as zoomed axes elsewhere), or NULL.
z_axis_note <- function(hr, cr = NULL) {
  z0 <- z_floor(drawn_height(hr, cr))
  if (z0 <= 0) return(NULL)
  start <- if (identical(hr$unit, "%")) paste0(z0, "%") else paste(lab_fmt_int(z0), hr$unit)
  sprintf("The height axis starts at %s, not 0, so the relief looks larger than the differences are.", start)
}

# The lab reads no plotly events back into Shiny, so only one (after-plot) is registered.
# plotly's binding adds its listeners again on every Plotly.react re-render (camera kept);
# lab/www/lab.js removes the old ones first, so they never pile up.
no_shiny_events <- function(p) { p$x$shinyEvents <- list("plotly_afterplot"); p }   # list: a JSON array

lab_landscape_plot <- function(fr, hr, cr = NULL, view = "3d", pins = TRUE, system = "all") {
  col <- if (is.null(cr)) hr else cr
  zh <- hr$z; zc <- col$z
  draw <- !is.na(zh) & !is.na(zc)          # a cell is drawn only if both are defined
  zh[!draw] <- NA; zc[!draw] <- NA
  txt <- if (is.null(cr)) hr$text else
    matrix(paste0("<b>Height</b>: ", hr$text, "<br><b>Colour</b>: ", cr$text), nrow = nrow(zh))
  txt[!draw] <- ""
  cs <- if (col$diverging) div_colorscale() else seq_colorscale()
  rg <- colour_range(zc, col$diverging)
  loc <- fr$loc
  in_sys <- if (identical(system, "all") || isTRUE(hr$ignores_system)) rep(TRUE, nrow(loc)) else loc$system == system
  pin_txt <- sprintf("<b>%s</b><br>%s · %s<br>%s<br>At this school: %s",
                     htmltools::htmlEscape(loc$school_name), loc$system, grades_text(loc$grade_range),
                     enrol_short(loc$enrolment_value, loc$enrolment_source_code), hr$pin_text)
  axis <- function(title, n = 6) list(title = list(text = title, font = list(size = 12)), showspikes = FALSE,
                                      gridcolor = THEME$card_border, zeroline = FALSE, color = THEME$muted,
                                      backgroundcolor = THEME$page, nticks = n, tickfont = list(size = 10))

  if (identical(view, "2d")) {
    p <- plotly::plot_ly() |>
      plotly::add_trace(type = "heatmap", x = fr$xs, y = fr$ys, z = zc, text = txt,
                        hovertemplate = "%{text}<extra></extra>", colorscale = cs,
                        zmin = rg$cmin, zmax = rg$cmax, zmid = rg$cmid,
                        colorbar = list(title = list(text = colorbar_title(col)), thickness = 14, len = 0.8)) |>
      plotly::add_trace(type = "contour", x = fr$xs, y = fr$ys, z = zh, showscale = FALSE, hoverinfo = "skip",
                        contours = list(coloring = "lines", showlabels = TRUE,
                                        labelfont = list(size = 10, color = THEME$ink)),
                        line = list(width = 0.8), colorscale = list(list(0, THEME$ink), list(1, THEME$ink)),
                        ncontours = 8)
    if (pins) {
      p <- p |>
        plotly::add_trace(type = "scatter", mode = "markers", x = loc$X[!in_sys], y = loc$Y[!in_sys],
                          marker = list(size = 6, color = THEME$card, line = list(color = THEME$muted, width = 1)),
                          text = pin_txt[!in_sys], hovertemplate = "%{text}<extra></extra>", showlegend = FALSE) |>
        plotly::add_trace(type = "scatter", mode = "markers", x = loc$X[in_sys], y = loc$Y[in_sys],
                          marker = list(size = 7, color = LAB_INK, line = list(color = THEME$card, width = 1)),
                          text = pin_txt[in_sys], hovertemplate = "%{text}<extra></extra>", showlegend = FALSE)
    }
    return(p |>
      plotly::layout(uirevision = "landscape-2d", transition = list(duration = 0),
                     xaxis = list(title = "km east of the city centre", zeroline = FALSE, gridcolor = THEME$card_border),
                     yaxis = list(title = "km north", scaleanchor = "x", zeroline = FALSE, gridcolor = THEME$card_border),
                     plot_bgcolor = THEME$page, paper_bgcolor = THEME$card,
                     margin = list(l = 50, r = 10, t = 10, b = 45), font = list(family = "Inter, sans-serif")) |>
      plotly::config(displaylogo = FALSE, modeBarButtonsToRemove = c("lasso2d", "select2d")))
  }

  # 3D ----------------------------------------------------------------------------------
  zr <- range(zh, na.rm = TRUE)
  z0 <- z_floor(zh)          # the caption says so whenever this is above 0 (z_axis_note)
  p <- plotly::plot_ly() |>
    plotly::add_trace(type = "surface", x = fr$xs, y = fr$ys, z = zh, surfacecolor = zc, text = txt,
                      hovertemplate = "%{text}<extra></extra>", colorscale = cs,
                      cmin = rg$cmin, cmax = rg$cmax, cmid = rg$cmid,
                      colorbar = list(title = list(text = colorbar_title(col)), thickness = 14, len = 0.7, y = 0.45),
                      lighting = list(ambient = 0.75, diffuse = 0.6, specular = 0.05, roughness = 0.9),
                      lightposition = list(x = -1e4, y = -1e4, z = 2e4),
                      contours = list(z = list(show = FALSE)))
  if (pins) {
    # A pin: a short stem standing on the surface at the school's own value (on the floor
    # where the scheme has no value there), with the head on top.
    top <- ifelse(is.na(hr$pin_value), z0, hr$pin_value)
    lift <- 0.07 * (max(zh, na.rm = TRUE) - z0 + 1e-9)
    stem_x <- as.vector(rbind(loc$X, loc$X, NA)); stem_y <- as.vector(rbind(loc$Y, loc$Y, NA))
    stem_z <- as.vector(rbind(top, top + lift, NA))
    # Schools where the scheme has no value (e.g. too few neighbours with a result) stand
    # hollow on the floor, so they are visible but never given a made-up height.
    has_v <- !is.na(hr$pin_value)
    keep <- rep(in_sys & has_v, each = 3)
    on <- in_sys & has_v; off <- in_sys & !has_v
    p <- p |>
      plotly::add_trace(type = "scatter3d", mode = "lines", x = stem_x[keep], y = stem_y[keep], z = stem_z[keep],
                        line = list(color = LAB_INK, width = 2.5), hoverinfo = "skip", showlegend = FALSE) |>
      plotly::add_trace(type = "scatter3d", mode = "markers", x = loc$X[on], y = loc$Y[on], z = top[on] + lift,
                        marker = list(size = 3.5, color = LAB_INK, line = list(color = THEME$card, width = 0.5)),
                        text = pin_txt[on], hovertemplate = "%{text}<extra></extra>", showlegend = FALSE)
    if (any(off))
      p <- p |>
        plotly::add_trace(type = "scatter3d", mode = "markers", x = loc$X[off], y = loc$Y[off], z = rep(z0, sum(off)),
                          marker = list(size = 3.5, color = THEME$card, line = list(color = LAB_INK, width = 1.5)),
                          text = pin_txt[off], hovertemplate = "%{text}<extra></extra>", showlegend = FALSE)
    if (any(!in_sys))
      p <- p |>
        plotly::add_trace(type = "scatter3d", mode = "markers", x = loc$X[!in_sys], y = loc$Y[!in_sys], z = rep(z0, sum(!in_sys)),
                          marker = list(size = 2.5, color = LAB_CONTEXT), text = pin_txt[!in_sys],
                          hovertemplate = "%{text}<extra></extra>", showlegend = FALSE)
  }
  wx <- diff(range(fr$xs)); wy <- diff(range(fr$ys)); w <- max(wx, wy)
  p |>
    plotly::layout(
      uirevision = "landscape-3d", transition = list(duration = 0),
      # Orthographic camera from the south-south-west; the scene is scaled up (aspectratio x3.3)
      # so the surface fills about 70% of the panel at 1440 x 900. Fewer z ticks keep the near
      # corner, where the z axis meets the y-axis labels, free of overlapping ticks.
      scene = list(xaxis = axis("km east"), yaxis = axis("km north", 5), zaxis = modifyList(axis(hr$unit, 4), list(range = c(z0, zr[2] + 0.1 * (zr[2] - z0)))),
                   aspectmode = "manual", aspectratio = list(x = 3.3 * wx / w, y = 3.3 * wy / w, z = 3.3 * 0.38),
                   camera = list(eye = list(x = -0.25, y = -0.85, z = 0.50), projection = list(type = "orthographic"),
                                 center = list(x = -0.18, y = 0.02, z = -0.06))),
      paper_bgcolor = THEME$card, margin = list(l = 0, r = 0, t = 0, b = 0),
      font = list(family = "Inter, sans-serif")) |>
    plotly::config(displaylogo = FALSE)
}

grades_text <- function(g) ifelse(is.na(g), "grades not reported", paste("Grades", g))
enrol_short <- function(v, code) {
  ifelse(!is.na(v), paste(lab_fmt_int(v), "students"),
         ifelse(code %in% "SP", "Enrolment not published (fewer than 50 students)", "Enrolment unavailable"))
}
