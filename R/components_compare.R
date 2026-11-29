# C-owned identity badge; shared/B badges remain integration's responsibility.
compare_badge <- function(k) {
  shape <- switch(id_shape(k),
    circle = tags$circle(cx = 18, cy = 18, r = 15),
    square = tags$rect(x = 3, y = 3, width = 30, height = 30),
    diamond = tags$polygon(points = "18,1 35,18 18,35 1,18"))
  tags$svg(class = "compare-badge", viewBox = "0 0 36 36", `aria-hidden` = "true",
           style = paste0("--school-colour:var(--id-", k, ");--number-colour:",
                          if (k == 1) "var(--card)" else "var(--id-outline)", ";"),
           shape, tags$text(x = 18, y = 18, dy = ".35em", `text-anchor` = "middle", k))
}

selected_item <- function(k, id, name, meta) {
  div(class = "selected-item", `data-id` = id, `data-num` = k, tabindex = "0",
      `aria-label` = paste("School", k, name, "— focus to highlight in all charts"),
      compare_badge(k),
      div(div(class = "selected-name", name),
          div(class = "selected-meta", meta)))
}
