# R/charts.R
# Plotly builders for View 2 (2b school size, 2c/2d dot plots, 2f trends).
# Identity is categorical: selection-order hue + shape + number, never quality.
# Quantitative values keep their position encoding. school_id links focus across
# views; focus changes emphasis, never identity (L3/L4/L5).

library(plotly)
library(htmlwidgets)

CH_INK    <- THEME$ink
CH_MUTED  <- THEME$muted
CH_GRID   <- THEME$card_border
CH_TRACK  <- THEME$ramp[1]
CH_OTHER_FILL <- THEME$context
CH_OTHER_LINE <- THEME$muted
CH_SHADE  <- THEME$panel
CH_FONT   <- paste(THEME$font_ui, "system-ui, sans-serif", sep = ", ")

# White on blue; dark ink on orange/purple. All use existing tokens.
identity_text <- function(num) ifelse(as.integer(num) == 1L, THEME$card, THEME$id_outline)

short_name <- function(x, n = 30) ifelse(nchar(x) > n, paste0(substr(x, 1, n - 1), "…"), x)
# Shorten in the middle, keeping the distinctive end of a name ("École secondaire
# catholique … Samuel-Genest"): many long names share the same first words.
short_middle <- function(x, n = 44) {
  k <- (n - 1) %/% 2
  ifelse(nchar(x) > n,
         paste0(trimws(substr(x, 1, k)), " … ", trimws(substr(x, nchar(x) - k + 1, nchar(x)))), x)
}

base_layout <- function(p, ..., showlegend = FALSE) {
  p |>
    layout(font = list(family = CH_FONT, color = CH_INK, size = 12),
           paper_bgcolor = "rgba(0,0,0,0)", plot_bgcolor = "rgba(0,0,0,0)",
           hoverlabel = list(bgcolor = THEME$card, bordercolor = THEME$card_border,
                             font = list(family = CH_FONT, color = CH_INK, size = 12)),
           showlegend = showlegend, ...) |>
    config(displayModeBar = FALSE, responsive = TRUE) |>
    # Linked hover (Stage 5): www/compare.js binds plotly_hover/unhover on every chart.
    # Traces are tagged with meta ("sel" numbered markers, "line" trend lines, "ctx"
    # context dots) and school-specific annotations carry name = school_id.
    onRender("function(el) { if (window.oseBindPlot) window.oseBindPlot(el); }")
}

numbered_marker <- function(num, size = 24) {
  n <- as.integer(num)
  list(size = size, color = id_colour(n), symbol = id_shape(n),
       line = list(color = THEME$id_outline, width = THEME$id_outline_width))
}

# Separate rows have independent quantitative axes. Context jitter is deterministic
# for arbitrary string IDs. Selected identities occupy separate non-value lanes,
# so exact and near ties never require changing their quantitative coordinates.
profile_strip <- function(row) {
  ctx <- row$context[is.finite(row$context$value), ]
  sel <- row$selected[is.finite(row$selected$value), ]
  ctx <- ctx[!ctx$school_id %in% sel$school_id, ]
  vals <- c(row$context$value, if (!is.null(row$references)) row$references$value)
  vals <- vals[is.finite(vals)]
  extent <- if (row$unit == "%") c(0, 100) else if (length(vals)) range(c(0, vals)) else c(0, 1)
  span <- max(diff(extent), 1); padded <- extent + c(-.045, .045) * span
  p <- if (nrow(ctx) + nrow(sel)) plot_ly(source = paste0("profile_", row$key)) else plot_ly(type = "scatter", mode = "markers")
  if (nrow(ctx)) {
    y <- vapply(ctx$school_id, function(id) (sum(utf8ToInt(id) * seq_along(utf8ToInt(id))) * .61803398875) %% 1, 0)
    p <- add_trace(p, type = "scatter", mode = "markers", x = ctx$value, y = .2 + y * .55,
      customdata = ctx$school_id, meta = "ctx", marker = list(size = 7, color = CH_OTHER_FILL),
      hovertext = paste0(ctx$school_name, "<br>", compare_value(ctx$value, ctx$status, row$unit)),
      hovertemplate = "%{hovertext}<extra></extra>")
  }
  if (nrow(sel)) p <- add_trace(p, type = "scatter", mode = "markers", x = sel$value,
    y = -.35 - (as.integer(sel$num) - 1) * .65, customdata = sel$school_id, meta = "sel",
    text = as.character(sel$num),
    marker = numbered_marker(sel$num, 12), hovertext = paste0(sel$school_name, "<br>", sel$display, " · ", sel$position),
    hovertemplate = "%{hovertext}<extra></extra>")
  shapes <- list()
  tick <- function(v, dash, y0, y1) list(type = "line", x0 = v, x1 = v, y0 = y0, y1 = y1,
    line = list(color = THEME$reference, width = 1.5, dash = dash), layer = "below")
  if (is.finite(row$median)) shapes <- c(shapes, list(tick(row$median, "dash", -1.95, .95)))
  if (!is.null(row$references)) for (i in seq_len(nrow(row$references))) {
    if (is.finite(row$references$value[i])) shapes <- c(shapes,
      list(tick(row$references$value[i], "solid", .9, 1.3)))
  }
  base_layout(p, margin = list(l = 18, r = 18, t = 5, b = 30), shapes = shapes,
    xaxis = list(title = "", range = padded, tickfont = list(size = 12), zeroline = FALSE,
      ticksuffix = if (row$unit == "students") "" else "%", gridcolor = CH_GRID),
    yaxis = list(title = "", range = c(-2.1, 1.4), visible = FALSE, fixedrange = TRUE))
}

compare_trend_plot <- function(series) {
  d <- series$data; years <- series$years; refs <- series$references
  p <- if (any(is.finite(d$value)) || (!is.null(refs) && any(is.finite(refs$value)))) plot_ly() else plot_ly(type="scatter",mode="markers")
  if (!is.null(refs)) for (language in unique(refs$school_language)) {
    r <- refs[refs$school_language == language, ]; values <- r$value[match(years,r$assessment_period)]
    p <- add_trace(p,type="scatter",mode="lines",x=seq_along(years),y=values,connectgaps=FALSE,
      meta="reference",name=paste("Ontario",language),line=list(color=THEME$reference,width=1.5,
        dash=if(language=="English") "solid" else "dash"),
      hovertext=paste("Ontario",language,year_label(years)),hovertemplate="%{hovertext}: %{y}%<extra></extra>")
  }
  for (id in unique(d$school_id)) {
    r <- d[d$school_id==id, ]; r <- r[order(r$x), ]
    if (!any(is.finite(r$value))) next
    n <- r$num[1]
    p <- add_trace(p,type="scatter",mode="lines+markers",x=r$x,y=r$value,
      customdata=rep(id,nrow(r)),meta="line",name=r$school_name[1],text=rep(as.character(n),nrow(r)),
      marker=numbered_marker(n,10),line=list(color=id_colour(n),width=2),connectgaps=FALSE,
      hovertext=paste0(r$school_name," · ",year_label(r$year)),
      hovertemplate=paste0("%{hovertext}<br>%{y}",if(series$measure=="enrolment") " students" else "%","<extra></extra>"))
  }
  shapes <- list()
  for (i in seq_along(years)) if (!any(is.finite(d$value[d$x==i]))) shapes <- c(shapes,list(list(
    type="rect",x0=i-.48,x1=i+.48,y0=0,y1=1,yref="paper",fillcolor=THEME$panel,line=list(width=0),layer="below")))
  values <- c(d$value,if(!is.null(refs))refs$value); values <- values[is.finite(values)]
  bounds <- if(series$measure=="enrolment") c(0,if(length(values))max(values) else 1) else c(0,100)
  pad <- max(diff(bounds),1)*.09
  base_layout(p,margin=list(l=60,r=24,t=20,b=45),shapes=shapes,
    xaxis=list(title="",tickvals=seq_along(years),ticktext=year_label(years),tickfont=list(size=12),
      range=c(.65,max(length(years),1)+.35),zeroline=FALSE),
    yaxis=list(title=if(series$measure=="enrolment") "Students" else "%",range=bounds+c(-pad,pad),
      tickvals=if(series$measure=="enrolment")pretty(bounds,n=4) else seq(0,100,25),tickfont=list(size=12),gridcolor=CH_GRID,zeroline=FALSE))
}

compare_story_plot <- function(step, data) {
  if(step==1) {
    ce <- data$external$course_enrolment
    if(is.null(ce)) return(base_layout(plot_ly(type="scatter",mode="markers")))
    years <- sort(unique(ce$year)); codes <- c("MPM1D","MFM1P","MTH1W")
    p <- plot_ly()
    for(i in seq_along(codes)) {
      r <- ce[ce$course_code==codes[i] & is.finite(ce$enrolment), ]
      p <- add_trace(p,type="bar",x=match(r$year,years),y=r$enrolment,name=c("Academic","Applied","Destreamed")[i],
        marker=list(color=THEME$ramp[c(4,2,5)[i]]),text=paste(year_label(r$year),r$course_code,r$enrolment,"registrations"),
        hovertemplate="%{text}<extra></extra>")
    }
    return(base_layout(p,showlegend=TRUE,barmode="stack",legend=list(orientation="h",y=1.15,font=list(size=12)),
      margin=list(l=65,r=18,t=40,b=75),xaxis=list(title="Record year",tickvals=seq_along(years),ticktext=year_label(years),tickangle=-45,tickfont=list(size=12)),
      yaxis=list(title="Published registrations",rangemode="tozero",gridcolor=CH_GRID)))
  }
  md <- compare_story_distribution(data)
  if(step==3) md <- md[md$measure=="math", ]
  labels <- paste(year_label(md$year),ifelse(md$measure=="math","Destreamed",ifelse(md$measure=="math_academic","Academic","Applied")))
  shapes <- list()
  for(i in seq_len(nrow(md))) {
    r <- md[i, ]; if(!is.finite(r$median)) next
    ln <- function(x0,x1,y0,y1,width=1.5) list(type="line",x0=x0,x1=x1,y0=y0,y1=y1,line=list(color=THEME$ink,width=width))
    shapes <- c(shapes,list(ln(r$p10,r$p90,i,i),
      list(type="rect",x0=r$q1,x1=r$q3,y0=i-.23,y1=i+.23,fillcolor=THEME$ramp[2],line=list(color=THEME$ink,width=1.5)),
      ln(r$median,r$median,i-.23,i+.23,2.5)))
  }
  p <- plot_ly(type="scatter",mode="markers",x=md$median,y=seq_len(nrow(md)),marker=list(size=8,color=THEME$ink),
    text=paste(labels,md$n,"of",md$total,"schools; median",md$median,"%"),hovertemplate="%{text}<extra></extra>")
  base_layout(p,shapes=shapes,margin=list(l=175,r=20,t=15,b=45),
    xaxis=list(title="School-level result (%)",range=c(-3,103),tickvals=seq(0,100,25),tickfont=list(size=12),gridcolor=CH_GRID),
    yaxis=list(title="",tickvals=seq_len(nrow(md)),ticktext=labels,range=c(nrow(md)+.6,.4),tickfont=list(size=12),zeroline=FALSE))
}

# ---- 2b label placement --------------------------------------------------------------
# Labels sit in a band above the dot strip, on levels SL_BASE + k * SL_STEP pixels above
# the selected markers. Each label is centred on its marker or extends to the left or
# right of it. With at most three selected schools, every combination of direction and
# level is tried and the cheapest valid one is used. A placement is valid when:
#   * labels on the same level do not overlap (with a small gap);
#   * no leader line passes through a label on a lower level (a line from marker j rises
#     through every level below its own label);
#   * labels stay inside the plot.
# Widths are estimated from the text length against a conservative plot width, so the
# real chart (wider at desktop sizes) has extra room.
SL_BASE <- 40; SL_STEP <- 22; SL_OFF <- 6
place_size_labels <- function(x, chars, xmax, plot_px = 1000) {
  n <- length(x)
  u <- xmax / plot_px                          # data units per pixel
  w <- (chars * 7 + 16) * u                    # label widths
  off <- SL_OFF * u; gap <- 10 * u; pad <- 3 * u
  # Horizontal span of a leader line: from the marker to the label's anchor point.
  line_span <- function(j, d) switch(d, center = c(x[j], x[j]), left = c(x[j] - off, x[j]),
                                     right = c(x[j], x[j] + off))
  extent <- function(i, d) switch(d,
    center = c(x[i] - w[i] / 2, x[i] + w[i] / 2),
    left   = c(x[i] - off - w[i], x[i] - off),
    right  = c(x[i] + off, x[i] + off + w[i]))
  dirs <- c("center", "left", "right")
  grid <- as.matrix(expand.grid(c(rep(list(seq_along(dirs)), n), rep(list(0:(n - 1)), n))))
  best <- NULL; best_cost <- Inf
  for (g in seq_len(nrow(grid))) {
    d <- dirs[grid[g, seq_len(n)]]; lv <- grid[g, n + seq_len(n)]
    e <- lapply(seq_len(n), function(i) extent(i, d[i]))
    ok <- all(vapply(e, function(r) r[1] >= -12 * u && r[2] <= xmax + 4 * u, TRUE))
    for (i in seq_len(n)) for (j in seq_len(n)) {
      if (!ok || i == j) next
      if (lv[i] == lv[j] && i < j && e[[i]][1] < e[[j]][2] + gap && e[[j]][1] < e[[i]][2] + gap) ok <- FALSE
      if (lv[j] > lv[i]) {
        s <- line_span(j, d[j])
        if (s[2] > e[[i]][1] - pad && s[1] < e[[i]][2] + pad) ok <- FALSE
      }
    }
    if (!ok) next
    cost <- 10 * sum(lv) + sum(d != "center")
    if (cost < best_cost) { best_cost <- cost; best <- list(dir = d, level = lv) }
  }
  # Fallback (only if nothing fits, e.g. very long names on a crowded axis): a staircase
  # that extends towards the side with more room.
  if (is.null(best)) {
    right <- mean(x) < xmax / 2
    best <- list(dir = rep(if (right) "right" else "left", n),
                 level = if (right) n - rank(x, ties.method = "first") else rank(x, ties.method = "first") - 1)
  }
  best
}

# ---- 2b School size ---------------------------------------------------------------
# others: data frame of other schools in the same municipality + record year
#         (school_id, school_name, enrolment_value), enrolment non-missing.
# sel:    selected schools with enrolment (school_id, school_name, enrolment_value, num).
size_plot <- function(others, sel) {
  xmax <- max(c(others$enrolment_value, sel$enrolment_value, 100), na.rm = TRUE) * 1.06
  # Small deterministic vertical jitter (from the school ID) only to reduce overlap.
  jit <- function(id) vapply(as.character(id), function(x) {
    z <- utf8ToInt(x)
    ((sum(z * seq_along(z)) * 0.6180339887) %% 1 - 0.5) * 0.7
  }, numeric(1))
  p <- plot_ly(source = "size")
  if (nrow(others)) {
    p <- p |> add_trace(
      data = others, x = ~enrolment_value, y = ~jit(school_id), type = "scatter",
      mode = "markers", name = "Other schools", showlegend = TRUE, meta = "ctx",
      marker = list(size = 11, color = CH_OTHER_FILL, line = list(color = CH_OTHER_LINE, width = 1)),
      text = ~paste0(school_name, "<br>", formatC(enrolment_value, format = "d", big.mark = ","),
                     " students"),
      hoverinfo = "text")
  }
  ann <- list()
  if (nrow(sel)) {
    # Equal enrolments share x; separate only in the non-quantitative direction.
    sel$strip_y <- 0
    for (v in unique(sel$enrolment_value)) {
      i <- which(sel$enrolment_value == v)
      if (length(i) > 1) sel$strip_y[i] <- seq(-0.45, 0.45, length.out = length(i))
    }
    p <- p |> add_trace(
      data = sel, x = ~enrolment_value, y = ~strip_y, type = "scatter", mode = "markers+text",
      name = "Selected", showlegend = FALSE, customdata = ~school_id, meta = "sel",
      marker = numbered_marker(sel$num, 26), text = ~num, textposition = "middle center",
      textfont = list(color = identity_text(sel$num), size = 13, family = CH_FONT),
      hovertext = ~paste0(num, " · ", school_name, "<br>",
                          formatC(enrolment_value, format = "d", big.mark = ","), " students"),
      hoverinfo = "text")
    # Direct labels with leader lines (B3): placed so that no two labels overlap and no
    # leader line runs through another school's label (see place_size_labels()).
    nm <- short_middle(sel$school_name, 44)
    txt <- paste0(nm, " · ", formatC(sel$enrolment_value, format = "d", big.mark = ","))
    pl <- place_size_labels(sel$enrolment_value, nchar(txt), xmax)
    tied <- duplicated(sel$enrolment_value) | duplicated(sel$enrolment_value, fromLast = TRUE)
    for (v in unique(sel$enrolment_value[tied])) {
      i <- which(sel$enrolment_value == v)
      # Keep leader order aligned with the vertical marker order. A lateral exit
      # keeps a leader from running through another equal-value numbered mark.
      pl$level[i] <- seq_along(i) - 1L
      pl$dir[i] <- if (v < xmax / 2) "right" else "left"
    }
    ann <- lapply(seq_len(nrow(sel)), function(i) list(
      name = sel$school_id[i], x = sel$enrolment_value[i], y = sel$strip_y[i], xref = "x", yref = "y",
      text = paste0("<b>", htmltools::htmlEscape(nm[i]), "</b> · ",
                    formatC(sel$enrolment_value[i], format = "d", big.mark = ",")),
      showarrow = TRUE, arrowhead = 0, arrowwidth = 1, arrowcolor = CH_INK,
      ax = if (tied[i]) { if (pl$dir[i] == "right") 100 else -100 }
           else c(left = -SL_OFF, right = SL_OFF, center = 0)[[pl$dir[i]]],
      # Label levels refer to the common strip baseline, not each dodged marker.
      ay = -(SL_BASE + SL_STEP * pl$level[i]) +
        (sel$strip_y[i] - max(sel$strip_y)) * (240 - 34 - 46) / 2.75,
      standoff = if (tied[i]) 10 else 13,
      xanchor = switch(pl$dir[i], left = "right", right = "left", center = "center"),
      yanchor = "bottom",
      font = list(size = 12, color = CH_INK), bgcolor = "rgba(255,255,255,0.9)"))
  }
  p |>
    base_layout(
      showlegend = TRUE,
      legend = list(orientation = "h", x = 1, xanchor = "right", y = 1, yanchor = "bottom",
                    font = list(color = CH_MUTED, size = 12), bgcolor = "rgba(0,0,0,0)"),
      xaxis = list(title = list(text = "Total school enrolment (students)",
                                font = list(size = 12, color = CH_MUTED)),
                   range = c(0, xmax), rangemode = "tozero", tickformat = ",d",
                   gridcolor = CH_GRID, zeroline = FALSE, showline = TRUE,
                   linecolor = THEME$card_border, tickfont = list(color = CH_MUTED), fixedrange = TRUE),
      yaxis = list(title = list(text = ""), visible = FALSE, range = c(-0.85, 1.9), fixedrange = TRUE),
      annotations = ann,
      margin = list(l = 10, r = 20, t = 34, b = 46))
}

# ---- 2c / 2d dot plots ------------------------------------------------------------
# Each row is the full school name (wrapped to two lines if long) above a 0-100% track
# with the numbered marker, so names are never cut off (B1). The y axis is in pixels
# from the top of the plot area: the server sizes the output to sum(dot_row_px) + 36px
# (top + bottom margins below), so one y unit = one pixel.
DOT_WRAP <- 52                     # characters per name line
dot_wrap <- function(labels) {
  vapply(htmltools::htmlEscape(labels), function(s) paste(strwrap(s, DOT_WRAP), collapse = "<br>"),
         "", USE.NAMES = FALSE)
}
dot_row_px <- function(labels) 17 * lengths(strsplit(dot_wrap(labels), "<br>", fixed = TRUE)) + 36

# rows: one row per plotted line, top to bottom (school_id, num, school_name, label,
#       value, status). Missing values get no dot and an "N/A - status" note.
dot_plot <- function(rows, source) {
  n <- nrow(rows)
  h <- dot_row_px(rows$label)
  top <- cumsum(c(0, head(h, -1)))     # top of each row
  rows$y <- top + h - 18               # track 18px above the row's bottom edge
  total <- sum(h)
  has <- !is.na(rows$value)
  shapes <- c(
    lapply(seq_len(n), function(i) list(type = "line", layer = "below", xref = "x", yref = "y", x0 = 0, x1 = 100,
                                        y0 = rows$y[i], y1 = rows$y[i],
                                        line = list(color = CH_TRACK, width = 2))),
    lapply(c(0, 50, 100), function(v) list(type = "line", layer = "below", xref = "x", yref = "paper", x0 = v, x1 = v,
                                           y0 = 0, y1 = 1, line = list(color = CH_GRID, width = 1))))
  # Row labels: "1 · Full school name" (plus "— Academic"/"— Applied" before 2021-22).
  ann <- lapply(seq_len(n), function(i) list(
    name = rows$school_id[i], x = 0, y = top[i] + 3, xref = "x", yref = "y",
    xanchor = "left", yanchor = "top", align = "left", showarrow = FALSE,
    text = dot_wrap(rows$label[i]), font = list(size = 13, color = CH_INK)))
  ann <- c(ann, lapply(which(!has), function(i) list(
    name = rows$school_id[i],
    x = 1, y = rows$y[i], xref = "x", yref = "y", xanchor = "left", showarrow = FALSE,
    text = paste0("N/A — ", rows$status[i]), bgcolor = THEME$card,
    font = list(size = 12, color = CH_MUTED))))
  # Printed values sit to the right of the numbered marker (annotation + pixel shift,
  # so they never overlap the marker).
  ann <- c(ann, lapply(which(has), function(i) list(
    name = rows$school_id[i],
    x = rows$value[i], y = rows$y[i], xref = "x", yref = "y", xanchor = "left", xshift = 15,
    showarrow = FALSE, text = paste0("<b>", rows$value[i], "%</b>"),
    font = list(size = 14, color = CH_INK))))
  # A fully missing comparison still has tracks and status text, but no dots.
  p <- if (any(has)) plot_ly(source = source) else
    plot_ly(source = source, type = "scatter", mode = "markers")
  if (any(has)) {
    d <- rows[has, ]
    p <- p |>
      add_trace(data = d, x = ~value, y = ~y, type = "scatter", mode = "markers+text",
                customdata = ~school_id, meta = "sel", marker = numbered_marker(d$num, 24), text = ~num,
                textposition = "middle center",
                textfont = list(color = identity_text(d$num), size = 12, family = CH_FONT),
                hovertext = ~paste0(num, " · ", school_name,
                                    ifelse(label_suffix != "", paste0(" (", label_suffix, ")"), ""),
                                    "<br>", value, "%"),
                hoverinfo = "text")
  }
  p |>
    base_layout(
      xaxis = list(title = list(text = ""), range = c(-3, 114), tickvals = c(0, 50, 100),
                   ticktext = c("0%", "50%", "100%"),
                   showgrid = FALSE, zeroline = FALSE, tickfont = list(color = CH_MUTED),
                   fixedrange = TRUE),
      yaxis = list(title = list(text = ""), range = c(total, 0), showticklabels = FALSE,
                   showgrid = FALSE, zeroline = FALSE, fixedrange = TRUE),
      shapes = shapes, annotations = ann,
      margin = list(l = 10, r = 10, t = 2, b = 34))
}

# Vertical label dodging: spread labels symmetrically around their true positions until
# neighbours are at least `gap` apart, then keep them inside [lo, hi].
dodge <- function(y, gap, lo, hi) {
  if (length(y) < 2) return(pmin(pmax(y, lo), hi))
  o <- order(y); v <- y[o]
  for (iter in 1:100) {
    moved <- FALSE
    for (k in seq_along(v)[-1]) {
      d <- v[k] - v[k - 1]
      if (d < gap - 1e-9) { s <- (gap - d) / 2; v[k - 1] <- v[k - 1] - s; v[k] <- v[k] + s; moved <- TRUE }
    }
    if (v[1] < lo) v <- v + (lo - v[1])
    if (v[length(v)] > hi) v <- v - (v[length(v)] - hi)
    if (!moved) break
  }
  y[o] <- v
  y
}

# ---- 2f trend small multiple -------------------------------------------------------
# tr:     long data (school_id, num, school_name, x = period index, value) with NA for
#         missing periods, so lines break instead of bridging gaps.
# labels: period labels in x order. bands: data frame (x0, x1, label) of shaded ranges.
trend_plot <- function(tr, labels, bands, y_range, source, height_px = 250) {
  K <- length(labels)
  # Pixels per y unit inside the plot area (height minus top/bottom margins below), so
  # label dodging can use a minimum gap in pixels.
  px_per_unit <- (height_px - 8 - 30) / diff(y_range)
  min_gap <- 14 / px_per_unit                 # >= 12px between label centres
  label_ann <- function(id, x, y_true, y_label, text, side, colour) {
    list(name = id, x = x, y = y_true, xref = "x", yref = "y", text = text,
         showarrow = TRUE, arrowhead = 0, arrowwidth = 1, arrowcolor = THEME$muted, standoff = 12,
         ax = if (side == "right") 16 else -14,
         ay = -(y_label - y_true) * px_per_unit,       # pixel offset from its own point
         xanchor = if (side == "right") "left" else "right", yanchor = "middle",
         font = list(size = if (side == "right") 12 else 11, color = colour))
  }
  shapes <- lapply(seq_len(nrow(bands)), function(i) list(
    type = "rect", xref = "x", yref = "y", x0 = bands$x0[i] - 0.5, x1 = bands$x1[i] + 0.5,
    y0 = y_range[1], y1 = y_range[2], fillcolor = CH_SHADE, line = list(width = 0), layer = "below"))
  ann <- lapply(seq_len(nrow(bands)), function(i) list(
    x = (bands$x0[i] + bands$x1[i]) / 2, y = mean(y_range), xref = "x", yref = "y",
    text = gsub(" ", "<br>", bands$label[i], fixed = TRUE), showarrow = FALSE,
    font = list(size = 11, color = CH_MUTED)))

  p <- if (any(!is.na(tr$value))) plot_ly(source = source) else
    plot_ly(source = source, type = "scatter", mode = "lines+markers+text")
  ends <- list()
  for (id in unique(tr$school_id)) {
    d <- tr[tr$school_id == id, ]
    d <- d[order(d$x), ]
    # Plotly strips identity metadata from an entirely empty trace. Do not create
    # that phantom series; the selected-school header and no_trend note retain it.
    if (all(is.na(d$value))) next
    p <- p |> add_trace(
      data = d, x = ~x, y = ~value, type = "scatter", mode = "lines+markers+text",
      connectgaps = FALSE, customdata = ~school_id, meta = "line",
      line = list(color = id_colour(as.integer(d$num[1])), width = 2),
      marker = numbered_marker(d$num, 22), text = ~ifelse(is.na(value), "", num),
      textposition = "middle center",
      textfont = list(color = identity_text(d$num), size = 12, family = CH_FONT),
      hovertext = ~paste0(num, " · ", school_name, "<br>", labels[x], ": ",
                          ifelse(is.na(value), "no data", paste0(value, "%"))),
      hoverinfo = "text")
    last <- d[!is.na(d$value), ]
    if (nrow(last)) ends[[length(ends) + 1]] <- last[nrow(last), ]
  }
  if (length(ends)) {
    e <- do.call(rbind, ends)
    # Endpoint labels "number · value", dodged vertically (>= 12px apart) and joined to
    # their own point by a short leader, so each label stays next to its own line.
    # Labels sharing an x position are dodged together.
    e$ly <- e$value
    for (xx in unique(e$x)) {
      i <- which(e$x == xx)
      e$ly[i] <- dodge(e$value[i], min_gap, y_range[1], y_range[2])
    }
    ann <- c(ann, lapply(seq_len(nrow(e)), function(i) label_ann(
      e$school_id[i], e$x[i], e$value[i], e$ly[i],
      paste0("<b>", e$num[i], "</b> · ", e$value[i], "%"), "right", CH_INK)))
  }
  # Number at the first point of every line segment, so segments separated by a gap
  # (a school with no result in a middle year; 18 schools have such a gap in the OSSLT
  # trend) can still be identified. Labels that share an x position are pushed apart
  # vertically, like the endpoint labels.
  st <- list()
  for (id in unique(tr$school_id)) {
    d <- tr[tr$school_id == id, ]; d <- d[order(d$x), ]
    starts <- which(!is.na(d$value) & c(TRUE, is.na(head(d$value, -1))))
    end_x <- if (length(ends)) e$x[e$school_id == id] else integer(0)
    for (s in starts) if (!d$x[s] %in% end_x)   # a lone final point already has the end label
      st[[length(st) + 1]] <- d[s, c("school_id", "x", "value", "num")]
  }
  if (length(st)) {
    st <- do.call(rbind, st)
    st$ly <- st$value
    for (xx in unique(st$x)) {
      i <- which(st$x == xx)
      st$ly[i] <- dodge(st$value[i], min_gap, y_range[1], y_range[2])
    }
    ann <- c(ann, lapply(seq_len(nrow(st)), function(i) label_ann(
      st$school_id[i], st$x[i], st$value[i], st$ly[i], st$num[i], "left", CH_MUTED)))
  }
  p |>
    base_layout(
      xaxis = list(title = list(text = ""), range = c(0.35, K + 0.95), tickvals = seq_len(K),
                   ticktext = labels, showgrid = FALSE, zeroline = FALSE,
                   tickfont = list(color = CH_MUTED, size = 11), fixedrange = TRUE),
      yaxis = list(title = list(text = ""), range = y_range, ticksuffix = "%",
                   gridcolor = CH_GRID, zeroline = FALSE,
                   tickfont = list(color = CH_MUTED, size = 11), fixedrange = TRUE,
                   dtick = if (diff(y_range) <= 50) 25 else 20),
      shapes = shapes, annotations = ann, hovermode = "closest",
      margin = list(l = 10, r = 10, t = 8, b = 30))
}

compare_placement_plot <- function(model) {
  is_size <- model$key == "size"
  s <- model$selected
  ctx <- model$context

  s$plot_x <- if (is_size) s$value else s$rank
  ctx$plot_x <- if (is_size) ctx$value else ctx$rank

  s$plot_y <- -seq_len(nrow(s))

  others <- ctx[
    is.finite(ctx$plot_x) &
      !ctx$school_id %in% s$school_id,
    ,
    drop = FALSE
  ]

  if (is_size) {
    values <- ctx$value[is.finite(ctx$value)]
    bounds <- c(0, max(c(values, 1)))
  } else {
    bounds <- c(1, max(model$n, 1))
  }

  span <- max(diff(bounds), 1)

  axis_range <- if (!is_size && model$n <= 1) {
    c(0.5, 1.5)
  } else {
    bounds + c(-0.05, 0.05) * span
  }

  ticks <- if (is_size) {
    pretty(bounds, n = 4)
  } else {
    sort(unique(c(
      1,
      round(pretty(bounds, n = 4)),
      model$n
    )))
  }

  ticks <- ticks[
    ticks >= bounds[1] &
      ticks <= bounds[2]
  ]

  p <- plot_ly(
    source = paste0("placement_", model$key)
  )

  if (nrow(others)) {
    jitter <- vapply(
      as.character(others$school_id),
      function(id) {
        z <- utf8ToInt(id)
        (sum(z * seq_along(z)) * 0.61803398875) %% 1
      },
      numeric(1)
    )

    context_hover <- if (is_size) {
      paste0(
        htmltools::htmlEscape(others$school_name),
        "<br>",
        compare_value(others$value, others$status, model$unit)
      )
    } else {
      paste0(
        htmltools::htmlEscape(others$school_name),
        "<br>",
        compare_value(others$value, others$status, model$unit),
        "<br>",
        ifelse(others$tied, "Tied rank ", "Rank "),
        others$rank,
        " of ",
        model$n
      )
    }

    p <- add_trace(
      p,
      type = "scatter",
      mode = "markers",
      x = others$plot_x,
      y = 0.25 + jitter * 0.4,
      customdata = as.character(others$school_id),
      meta = "ctx",
      marker = list(
        size = 6,
        color = CH_OTHER_FILL
      ),
      hovertext = context_hover,
      hovertemplate = "%{hovertext}<extra></extra>",
      inherit = FALSE
    )
  }

  shapes <- lapply(seq_len(nrow(s)), function(i) {
    list(
      type = "line",
      xref = "x",
      yref = "y",
      x0 = bounds[1],
      x1 = bounds[2],
      y0 = s$plot_y[i],
      y1 = s$plot_y[i],
      layer = "below",
      line = list(
        color = CH_TRACK,
        width = 3
      )
    )
  })

  annotations <- list(
    list(
      x = 0,
      y = 0.92,
      xref = "paper",
      yref = "y",
      text = "Other eligible schools",
      xanchor = "left",
      showarrow = FALSE,
      font = list(size = 11, color = CH_MUTED)
    )
  )

  if (is_size && is.finite(model$median)) {
    shapes <- c(shapes, list(
      list(
        type = "line",
        xref = "x",
        yref = "y",
        x0 = model$median,
        x1 = model$median,
        y0 = 0.1,
        y1 = 0.75,
        layer = "below",
        line = list(
          color = THEME$reference,
          width = 1.5,
          dash = "dash"
        )
      )
    ))
  }

  for (i in seq_len(nrow(s))) {
    has_value <- is.finite(s$plot_x[i])

    label <- if (has_value) {
      paste0(
        "<b>",
        s$num[i],
        " · ",
        trimws(s$display[i]),
        "</b>",
        if (!is_size) paste0(" · ", s$rank_label[i]) else ""
      )
    } else {
      paste0(
        "<b>",
        s$num[i],
        " · N/A</b> · ",
        if (s$status[i] %in% "Outside selected language group") {
          "Different language group"
        } else if (
          s$status[i] %in% "Outside selected comparison group"
        ) {
          "Outside comparison group"
        } else {
          "No eligible reported value"
        }
      )
    }

    annotations <- c(annotations, list(
      list(
        name = as.character(s$school_id[i]),
        x = 0,
        y = s$plot_y[i] + 0.3,
        xref = "paper",
        yref = "y",
        xanchor = "left",
        yanchor = "bottom",
        align = "left",
        showarrow = FALSE,
        text = label,
        font = list(size = 12, color = CH_INK)
      )
    ))
  }

  has <- is.finite(s$plot_x)

  if (any(has)) {
    d <- s[has, , drop = FALSE]

    p <- add_trace(
      p,
      type = "scatter",
      mode = "markers+text",
      x = d$plot_x,
      y = d$plot_y,
      customdata = as.character(d$school_id),
      meta = "sel",
      marker = numbered_marker(d$num, 24),
      text = as.character(d$num),
      textposition = "middle center",
      textfont = list(
        color = identity_text(d$num),
        size = 12,
        family = CH_FONT
      ),
      hovertext = paste0(
        htmltools::htmlEscape(d$school_name),
        "<br>",
        htmltools::htmlEscape(d$display),
        if (!is_size) paste0("<br>", d$rank_label) else ""
      ),
      hovertemplate = "%{hovertext}<extra></extra>",
      inherit = FALSE
    )
  }

  if (!nrow(others) && !any(has)) {
    p <- add_trace(
      p,
      type = "scatter",
      mode = "markers",
      x = NA_real_,
      y = NA_real_,
      hoverinfo = "skip",
      inherit = FALSE
    )
  }

  base_layout(
    p,
    shapes = shapes,
    annotations = annotations,
    hovermode = "closest",
    margin = list(l = 16, r = 16, t = 8, b = 52),
    xaxis = list(
      title = list(
        text = if (is_size) {
          "Total enrolment · students"
        } else {
          "Reported-result rank · 1 = highest"
        },
        font = list(size = 11, color = CH_MUTED)
      ),
      range = axis_range,
      tickvals = ticks,
      tickformat = ",d",
      tickfont = list(size = 11, color = CH_MUTED),
      showgrid = TRUE,
      gridcolor = CH_GRID,
      zeroline = FALSE,
      fixedrange = TRUE
    ),
    yaxis = list(
      title = "",
      range = c(-max(nrow(s), 1) - 0.45, 1.25),
      visible = FALSE,
      fixedrange = TRUE
    )
  )
}
