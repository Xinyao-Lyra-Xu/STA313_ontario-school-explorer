// www/explore.js: View 1 (Explore) client helpers: the school list (footer, inspected
// row, scroll position), the map fit, and the list/tray click events.
// Uses window.ose from shared.js.

(function () {
  var send = window.ose.send;
  var inspectedId = null;
  var lastListKey = null;

  function box() { return document.getElementById("school_list_scroll"); }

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

  $(document).on("shiny:connected", function () {
    Shiny.addCustomMessageHandler("fit-map", applyFit);
    Shiny.addCustomMessageHandler("inspect-row", function (m) {
      inspectedId = (m && m.id !== null && m.id !== undefined) ? String(m.id) : null;
      applyInspect(!!(m && m.scroll));
    });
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
    }, 0);
  });
})();
