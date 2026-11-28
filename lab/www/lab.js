// lab/www/lab.js: small client-side helpers for the concept lab.
(function () {
  // plotly's htmlwidget binding attaches its Shiny event listeners on every render. With
  // Plotly.react (used so the 3D camera survives re-renders) the old listeners stay, and
  // they pile up. Remove them just before each plotly output re-renders.
  var EVENTS = ["plotly_deselect", "plotly_unhover", "plotly_doubleclick", "plotly_hover",
    "plotly_click", "plotly_selected", "plotly_selecting", "plotly_relayout",
    "plotly_clickannotation", "plotly_afterplot", "plotly_sunburstclick",
    "plotly_legendclick", "plotly_legenddoubleclick"];
  $(document).on("shiny:value", function (e) {
    var gd = document.getElementById(e.name);
    if (!gd || !gd.classList.contains("plotly") || typeof gd.removeAllListeners !== "function") return;
    EVENTS.forEach(function (ev) { gd.removeAllListeners(ev); });
  });
})();
