// www/compare.js: View 2 (Compare) client helpers: linked highlighting across the
// selected-schools list (2a) and every chart. Self-contained (no dependency on explore.js).

(function () {
  // ---- View 2: linked highlighting ---------------------------------------------
  // Hovering a school (its name in 2a, or any of its marks in a chart) highlights it in
  // every chart: its numbered markers fill teal, its trend line turns teal, everything
  // belonging to other schools fades. Leaving restores the default. Purely client-side,
  // so it responds instantly; charts identify schools via customdata / annotation name.
  var TEAL = "#0F8A7E", INK = "#23313A", WHITE = "#FFFFFF", FADE = 0.28;
  var hlId = null, clearTimer = null;

  // R's plotly serialises length-1 attributes as arrays (meta = ["sel"]).
  function metaOf(t) { var m = t && t.meta; return Array.isArray(m) ? m[0] : m; }
  window.oseMetaOf = metaOf;

  function asArray(v, n) {
    if (Array.isArray(v)) return v.map(String);
    var out = []; for (var i = 0; i < n; i++) out.push(String(v)); return out;
  }

  function styleGraph(gd) {
    if (!gd || !gd.data || !window.Plotly) return;
    var on = hlId !== null;
    gd.data.forEach(function (tr, i) {
      var n = (tr.x || []).length, meta = metaOf(tr);
      if (meta === "sel") {
        var ids = asArray(tr.customdata, n), fill = [], line = [], txt = [], op = [];
        ids.forEach(function (id) {
          var me = on && id === hlId;
          fill.push(me ? TEAL : WHITE); line.push(me ? TEAL : INK);
          txt.push(me ? WHITE : INK); op.push(!on || me ? 1 : FADE);
        });
        Plotly.restyle(gd, { "marker.color": [fill], "marker.line.color": [line],
                             "textfont.color": [txt], "marker.opacity": [op] }, [i]);
      } else if (meta === "line") {
        var id = asArray(tr.customdata, 1)[0], me = on && id === hlId;
        Plotly.restyle(gd, { "line.color": me ? TEAL : INK, "marker.color": me ? TEAL : INK,
                             "line.width": me ? 3 : 2, "opacity": !on || me ? 1 : FADE }, [i]);
      } else if (meta === "ctx") {
        Plotly.restyle(gd, { "opacity": on ? 0.45 : 1 }, [i]);
      }
    });
    var anns = (gd.layout && gd.layout.annotations) || [], upd = {};
    if (!gd._oseAnnColors) {
      gd._oseAnnColors = anns.map(function (a) { return a.font && a.font.color; });
      gd._oseArrowColors = anns.map(function (a) { return a.arrowcolor; });
    }
    anns.forEach(function (a, j) {
      if (!a.name) return;                       // band labels etc. stay as they are
      var me = on && String(a.name) === hlId;
      upd["annotations[" + j + "].opacity"] = !on || me ? 1 : FADE;
      upd["annotations[" + j + "].font.color"] = me ? TEAL : (gd._oseAnnColors[j] || INK);
      if (a.showarrow) upd["annotations[" + j + "].arrowcolor"] = me ? TEAL : (gd._oseArrowColors[j] || INK);
    });
    if (Object.keys(upd).length) Plotly.relayout(gd, upd);
  }

  function styleSelectedList() {
    var list = document.querySelector("#compare_selected .selected-list");
    if (!list) return;
    list.classList.toggle("has-hl", hlId !== null);
    list.querySelectorAll(".selected-item").forEach(function (el) {
      el.classList.toggle("is-hl", hlId !== null && el.getAttribute("data-id") === hlId);
    });
  }

  function setHighlight(id) {
    id = (id === null || id === undefined) ? null : String(id);
    if (clearTimer) { clearTimeout(clearTimer); clearTimer = null; }
    if (id === hlId) return;
    hlId = id;
    window.oseHighlight = hlId;                 // exposed for testing
    styleSelectedList();
    document.querySelectorAll(".view-compare .js-plotly-plot").forEach(styleGraph);
  }
  // Unhover is delayed slightly: a restyle redraw can briefly drop the hover, and
  // moving between two marks of the same school should not flicker.
  function scheduleClear() {
    if (clearTimer) clearTimeout(clearTimer);
    clearTimer = setTimeout(function () { clearTimer = null; setHighlight(null); }, 150);
  }

  // Called from each chart's onRender (R/charts.R).
  window.oseBindPlot = function (gd) {
    gd._oseAnnColors = null;
    if (!gd._oseBound) {
      gd._oseBound = true;
      gd.on("plotly_hover", function (e) {
        var p = e && e.points && e.points[0];
        var id = p && p.customdata;
        if (Array.isArray(id)) id = id[0];
        var m = p && metaOf(p.data);
        if (id !== undefined && id !== null && (m === "sel" || m === "line")) {
          setHighlight(id);
        }
      });
      gd.on("plotly_unhover", scheduleClear);
    }
    if (hlId !== null) styleGraph(gd);          // re-rendered while a school is highlighted
  };

  $(document).on("mouseenter focus", "#compare_selected .selected-item", function () {
    setHighlight(this.getAttribute("data-id"));
  });
  $(document).on("mouseleave blur", "#compare_selected .selected-item", scheduleClear);

  // Leaving the comparison view clears any highlight.
  $(document).on("shown.bs.tab", function () { setHighlight(null); });
})();
