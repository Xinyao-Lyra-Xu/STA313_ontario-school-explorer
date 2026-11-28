// www/app.js: client-side helpers for the school list and tray.
// IDs are read with getAttribute (not jQuery .data) so leading zeros survive.

(function () {
  var inspectedId = null;
  var lastListKey = null;

  function box() { return document.getElementById("school_list_scroll"); }
  function send(name, value) { Shiny.setInputValue(name, value, { priority: "event" }); }

  // ---- 1c footer: "Showing X of N schools". A row counts as shown when at least
  // 60% of it is inside the scroll area, so a row clipped by a few pixels still counts.
  function updateFooter() {
    var b = box(), foot = document.getElementById("list_footer");
    if (!b || !foot || b.clientHeight === 0) return;   // hidden (other view): skip
    var rows = b.querySelectorAll(".school-row"), n = rows.length;
    if (!n) { foot.textContent = ""; return; }
    var br = b.getBoundingClientRect(), shown = 0;
    rows.forEach(function (r) {
      var rr = r.getBoundingClientRect();
      var visible = Math.min(rr.bottom, br.bottom) - Math.max(rr.top, br.top);
      if (visible >= 0.6 * rr.height) shown++;
    });
    foot.textContent = shown >= n
      ? "Showing all " + n + (n === 1 ? " school" : " schools")
      : "Showing " + shown + " of " + n + " schools. Scroll for more";
  }
  window.updateListFooter = function () { window.requestAnimationFrame(updateFooter); };

  // ---- Inspected row: toggle the class without re-rendering the list.
  function applyInspect(scroll) {
    var b = box();
    if (!b) return;
    var target = null;
    b.querySelectorAll(".school-row").forEach(function (r) {
      var on = inspectedId !== null && r.getAttribute("data-id") === inspectedId;
      r.classList.toggle("is-inspected", on);
      if (on) target = r;
    });
    if (scroll && target) {
      var br = b.getBoundingClientRect(), rr = target.getBoundingClientRect();
      var top = rr.top - br.top + b.scrollTop;
      if (top < b.scrollTop || top + rr.height > b.scrollTop + b.clientHeight) {
        b.scrollTo({ top: Math.max(0, top - (b.clientHeight - rr.height) / 2), behavior: "smooth" });
      }
    }
  }

  // ---- Map fit (sent by the server whenever the filtered set changes) ----------
  var pendingFit = null;
  function getMap() {
    var w = window.HTMLWidgets && HTMLWidgets.find("#map");
    return w && w.getMap ? w.getMap() : null;
  }
  function applyFit(f) {
    var m = getMap(), el = document.getElementById("map");
    if (!m || !el || el.clientWidth === 0 || el.clientHeight === 0) { pendingFit = f; return; }
    pendingFit = null;
    m.invalidateSize(false);                    // never fit against a stale cached size
    if (f.single) {
      m.setView([(f.lat1 + f.lat2) / 2, (f.lng1 + f.lng2) / 2], 14, { animate: false });
    } else {
      m.fitBounds([[f.lat1, f.lng1], [f.lat2, f.lng2]],
                  { padding: [24, 24], maxZoom: 14, animate: false });
    }
  }
  window.oseApplyPendingFit = function () { if (pendingFit) applyFit(pendingFit); };

  // ---- Step indicator pill and page scroll between views (A2) -------------------
  // The server says which step is current ("set-step"); every pill on the page shows it.
  function setStep(step) {
    document.querySelectorAll(".step-nav .step-btn").forEach(function (b) {
      var on = b.getAttribute("data-step") === step;
      b.classList.toggle("is-current", on);
      if (on) b.setAttribute("aria-current", "step"); else b.removeAttribute("aria-current");
    });
  }
  function compareVisible() {
    var v = document.querySelector(".view-compare");
    return !!(v && v.offsetParent !== null);
  }
  // Window scroll per view: entering the comparison view starts at its top; going back
  // restores where the user was on the map view, unless a step asked for a section.
  var exploreY = 0, scrollTarget = null;
  window.addEventListener("scroll", function () { if (!compareVisible()) exploreY = window.scrollY; });
  function scrollToTarget() {
    var el = scrollTarget && document.getElementById(scrollTarget);
    scrollTarget = null;
    if (el) el.scrollIntoView({ behavior: "smooth", block: "start" });
  }

  $(document).on("shiny:connected", function () {
    Shiny.addCustomMessageHandler("fit-map", applyFit);
    Shiny.addCustomMessageHandler("inspect-row", function (m) {
      inspectedId = (m && m.id !== null && m.id !== undefined) ? String(m.id) : null;
      applyInspect(!!(m && m.scroll));
    });
    Shiny.addCustomMessageHandler("set-step", function (m) { setStep(m.step); });
    // Explore / Select step: scroll to the filters or the school list. If the map view
    // is already visible, scroll now; otherwise after the view switch (shown.bs.tab).
    Shiny.addCustomMessageHandler("scroll-to", function (m) {
      scrollTarget = m.id;
      if (!compareVisible()) setTimeout(scrollToTarget, 30);
    });
  });
  $(document).on("click", ".step-nav .step-btn", function () {
    send("step_click", { step: this.getAttribute("data-step"), t: Date.now() });
  });
  // "About the data" links (footers and How-to strip) open the modal.
  $(document).on("click", ".js-about-data", function (e) {
    e.preventDefault();
    send("about_data", Date.now());
  });

  // Re-render of the list (selection or sort change): keep the scroll position; reset it
  // to the top only when the filters changed.
  $(document).on("shiny:value", function (e) {
    if (e.name !== "school_list") return;
    var b = box(), st = b ? b.scrollTop : 0;
    setTimeout(function () {
      var keyEl = b && b.querySelector(".list-key");
      var key = keyEl ? keyEl.getAttribute("data-key") : null;
      if (b) b.scrollTop = (key === lastListKey) ? st : 0;
      lastListKey = key;
      applyInspect(false);
      updateFooter();
    }, 0);
  });

  // ---- Events --------------------------------------------------------------------
  // Row click / Enter = inspect only (never adds to comparison).
  $(document).on("click", ".school-row", function (e) {
    if ($(e.target).closest("button").length) return;
    send("row_click", this.getAttribute("data-id"));
  });
  $(document).on("keydown", ".school-row", function (e) {
    if ((e.key === "Enter" || e.key === " ") && !$(e.target).closest("button").length) {
      e.preventDefault();
      send("row_click", this.getAttribute("data-id"));
    }
  });
  // "+ Compare" / "✓ Added": toggle selection; does not inspect.
  $(document).on("click", ".btn-compare", function (e) {
    e.stopPropagation();
    if (!this.disabled) send("compare_click", this.getAttribute("data-id"));
  });
  $(document).on("click", ".tray-chip-remove", function () {
    send("tray_remove", this.getAttribute("data-id"));
  });
  $(document).on("click", ".js-go-compare", function () {
    if (!this.disabled) send("go_compare", Date.now());
  });
  $(document).on("click", ".js-reset-filters", function () {
    send("reset_filters_empty", Date.now());
  });

  document.addEventListener("scroll", function (e) {
    if (e.target && e.target.id === "school_list_scroll") updateFooter();
  }, true);
  window.addEventListener("resize", updateFooter);
  // View switch: recompute the footer and let Leaflet re-measure its container
  // (the window may have been resized while the map was hidden). Map view, zoom,
  // list scroll, filters and selection are untouched because both views stay mounted.
  $(document).on("shown.bs.tab", function () {
    setTimeout(function () {
      updateFooter();
      var m = getMap();
      if (m) m.invalidateSize(false);
      window.oseApplyPendingFit();
      if (compareVisible()) window.scrollTo(0, 0);
      else if (scrollTarget) scrollToTarget();
      else window.scrollTo(0, exploreY);
    }, 0);
    setHighlight(null);
  });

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
})();
