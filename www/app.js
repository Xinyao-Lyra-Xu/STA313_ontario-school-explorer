// www/app.js — small client-side helpers.

// 1c footer: "Showing X of N schools. Scroll for more" based on rows fully visible
// in the scroll container.
(function () {
  function update() {
    var box = document.getElementById("school_list_scroll");
    var foot = document.getElementById("list_footer");
    if (!box || !foot) return;
    var rows = box.querySelectorAll(".school-row");
    var n = rows.length;
    if (!n) { foot.textContent = ""; return; }
    var bottom = box.getBoundingClientRect().bottom + 1;
    var seen = 0;
    rows.forEach(function (r) { if (r.getBoundingClientRect().bottom <= bottom) seen++; });
    if (seen >= n) {
      foot.textContent = "Showing all " + n + (n === 1 ? " school" : " schools");
    } else {
      foot.textContent = "Showing " + seen + " of " + n + " schools. Scroll for more";
    }
  }
  window.updateListFooter = function () { window.requestAnimationFrame(update); };
  document.addEventListener("scroll", function (e) {
    if (e.target && e.target.id === "school_list_scroll") update();
  }, true);
  window.addEventListener("resize", update);
  $(document).on("shiny:value", function (e) {
    if (e.name === "school_list") setTimeout(update, 0);
  });
})();
