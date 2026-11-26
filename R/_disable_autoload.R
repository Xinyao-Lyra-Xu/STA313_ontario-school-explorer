# The presence of this file stops shiny::runApp() from auto-sourcing every file in R/.
# app.R sources the app files explicitly (in a fixed order), so auto-loading would only
# source them twice. Stand-alone helper scripts live in scripts/.
