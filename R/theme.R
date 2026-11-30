# R/theme.R
# Design tokens: the one place for colours, shapes, type, spacing and motion.
# www/base.css mirrors every token as a CSS variable (theme_css_vars() gives the names),
# and scripts/run_tests.R checks that the two files agree. Never hard-code a new colour
# in another file: add a token here and in www/base.css.
#
# Colour roles
#   id_1/2/3     Schools 1, 2 and 3 in the comparison (Okabe-Ito blue, orange, reddish
#                purple; checked for colour-vision deficiency). Each always comes with its
#                shape (id_shape) and the school's number, plus a 1.5px id_outline. Orange
#                and purple are below 3:1 contrast on white, so the number and the outline
#                are required, and a table view must exist.
#   context      Every other school: light grey, always behind the selected schools.
#   ramp         One sequential slate ramp for ordered data (e.g. colour markers by a
#                measure). Missing values are drawn hollow, never as the lightest step.
#   div_*        One diverging scale for change over time (orange = decline/down, grey =
#                about the same, purple = growth/up; PuOr-like, colour-blind safe). Never
#                red/green, teal or an identity colour.
#   teal         Legacy name for the ink-blue UI accent: links, navigation and focus.
#                Never use the interface accent as a data encoding.
#   btn          Button background: a darker teal so white text passes 4.5:1.
#   viewing      The "viewing details" ring and outline (replaces the old teal ring).
#   reference    Median (dashed) and provincial (solid) reference marks.
#   ink, muted, faint, panel, line  Text and neutral surfaces carried over unchanged.

THEME <- list(
  # Identity: schools 1 / 2 / 3.
  id_1 = "#0072B2",
  id_2 = "#E69F00",
  id_3 = "#CC79A7",
  id_shape = c("circle", "square", "diamond"),
  id_ink = c("#FFFFFF", "#1D2A30", "#1D2A30"),   # number on each identity mark (>= 4.5:1)
  id_outline = "#1D2A30",
  id_outline_width = 1.5,

  # Data context.
  context = "#C3CBD0",
  ramp = c("#E6EBEE", "#B3BABE", "#818A8F", "#4F5A5F", "#1D2A30"),   # light -> dark slate
  div_neg = "#B35806", div_neg_light = "#F1A340", div_mid = "#D5DBDE",
  div_pos_light = "#998EC3", div_pos = "#542788",                     # decline -> growth
  reference = "#66757D",
  viewing = "#1D2A30",

  # UI: ink-blue accent. Legacy teal names remain for compatibility.
  teal = "#315A75",
  teal_tint = "#E8EDF0",
  btn = "#263F50",
  btn_disabled = "#C7D0D7",

  # Surfaces and text.
  page = "#F7F5F0",
  card = "#FFFFFF",
  card_border = "#E6E8EA",
  panel = "#F0F2F2",
  ink = "#24313D",
  muted = "#596874",
  faint = "#637078",

  # Shape, type, spacing, motion.
  radius = 12,            # cards
  radius_sm = 8,          # controls (buttons, inputs, chips)
  font_heading = "Source Serif 4",
  font_ui = "Inter",
  type_scale = c(12, 14, 16, 20, 28, 40),   # px
  space = 8,              # spacing unit; use multiples of 8px
  max_width = 1440,       # page width, 12-column grid
  fade_opacity = 0.2,     # other elements while one school is highlighted
  motion_fast_ms = 150,   # hover highlight
  motion_panel_ms = 220   # panel / view transitions (ease-out); off with reduced motion
)

# Identity helpers for school number n (1-3).
id_colour <- function(n) unname(unlist(THEME[paste0("id_", n)]))
id_shape  <- function(n) THEME$id_shape[n]
id_ink    <- function(n) THEME$id_ink[n]
# n colours from the sequential slate ramp (light -> dark).
ramp_colours <- function(n) grDevices::colorRampPalette(THEME$ramp)(n)

# Token -> CSS variable, exactly as declared in :root in www/base.css.
theme_css_vars <- function() {
  px <- function(x) paste0(x, "px")
  c(
    "--id-1" = THEME$id_1, "--id-2" = THEME$id_2, "--id-3" = THEME$id_3,
    setNames(THEME$id_ink, paste0("--id-ink-", seq_along(THEME$id_ink))),
    "--id-outline" = THEME$id_outline, "--id-outline-width" = px(THEME$id_outline_width),
    "--context" = THEME$context,
    setNames(THEME$ramp, paste0("--ramp-", seq_along(THEME$ramp))),
    "--div-neg" = THEME$div_neg, "--div-neg-light" = THEME$div_neg_light, "--div-mid" = THEME$div_mid,
    "--div-pos-light" = THEME$div_pos_light, "--div-pos" = THEME$div_pos,
    "--reference" = THEME$reference, "--viewing" = THEME$viewing,
    "--teal" = THEME$teal, "--teal-tint" = THEME$teal_tint,
    "--btn" = THEME$btn, "--btn-disabled" = THEME$btn_disabled,
    "--page" = THEME$page, "--card" = THEME$card, "--card-border" = THEME$card_border,
    "--panel" = THEME$panel, "--ink" = THEME$ink, "--muted" = THEME$muted, "--faint" = THEME$faint,
    "--radius" = px(THEME$radius), "--radius-sm" = px(THEME$radius_sm),
    setNames(px(THEME$type_scale), paste0("--fs-", THEME$type_scale)),
    "--space" = px(THEME$space), "--max-width" = px(THEME$max_width),
    "--fade-opacity" = as.character(THEME$fade_opacity),
    "--motion-fast" = paste0(THEME$motion_fast_ms, "ms"),
    "--motion-panel" = paste0(THEME$motion_panel_ms, "ms")
  )
}

# Bootstrap theme: base colours, Inter for the interface and data, Source Serif 4 for
# headings, with system / Georgia fallbacks if Google Fonts cannot load.
app_theme <- function() {
  bslib::bs_theme(
    version = 5,
    bg = THEME$card, fg = THEME$ink,
    primary = THEME$teal,
    base_font = bslib::font_collection(
      bslib::font_google(THEME$font_ui, local = FALSE, wght = c(400, 500, 600, 700)),
      "system-ui", "-apple-system", "Segoe UI", "Roboto", "sans-serif"),
    heading_font = bslib::font_collection(
      bslib::font_google(THEME$font_heading, local = FALSE, wght = c(400, 600)),
      "Georgia", "Times New Roman", "serif"),
    "headings-font-weight" = 600,
    "border-radius" = paste0(THEME$radius_sm, "px")
  )
}
