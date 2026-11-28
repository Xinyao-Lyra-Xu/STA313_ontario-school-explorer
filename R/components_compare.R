# R/components_compare.R
# UI pieces for View 2 (Compare). Shared helpers are in R/components_shared.R; chart
# builders are in R/charts.R.

# One school in the 2a "Selected schools" list: numbered badge, name and a meta line.
# Hovering or focusing it highlights the school in every chart (www/compare.js).
selected_item <- function(k, id, name, meta) {
  div(class = "selected-item", `data-id` = id, tabindex = "0",
      `aria-label` = paste("Highlight", name, "in all charts"),
      number_badge(k),
      div(div(class = "selected-name", name),
          div(class = "selected-meta", meta)))
}
