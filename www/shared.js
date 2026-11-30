// www/shared.js: helpers used by both views. Loaded before explore.js and compare.js.
//   window.ose.send(name, value)   send an event-priority input to the server
//   window.ose.compareVisible()    true while View 2 (Compare) is on screen
// Also: the step indicator pill, page scroll between views, and the About link.
// IDs are read with getAttribute (not jQuery .data) so leading zeros survive.

(function () {
  var ose = window.ose = window.ose || {};

  ose.send = function (name, value) { Shiny.setInputValue(name, value, { priority: "event" }); };

  ose.compareVisible = function () {
    var v = document.querySelector(".view-compare");
    return !!(v && v.offsetParent !== null);
  };

  // ---- Step indicator pill and page scroll between views (A2) -------------------
  // The server says which step is current ("set-step"); every pill on the page shows it.
  function setStep(step) {
    document.querySelectorAll(".step-nav .step-btn").forEach(function (b) {
      var on = b.getAttribute("data-step") === step;
      b.classList.toggle("is-current", on);
      if (on) b.setAttribute("aria-current", "step"); else b.removeAttribute("aria-current");
    });
  }
  // Window scroll per view: entering the comparison view starts at its top; going back
  // restores where the user was on the map view, unless a step asked for a section.
  var exploreY = 0, scrollTarget = null;
  window.addEventListener("scroll", function () { if (!ose.compareVisible()) exploreY = window.scrollY; });
  function scrollToTarget() {
    var el = scrollTarget && document.getElementById(scrollTarget);
    scrollTarget = null;
    // A hidden mobile panel cannot be scrolled into view. Reveal it first.
    if (el && ose.showExplorePanel) {
      ose.showExplorePanel(el.id === "explore-list" ? "list" : "map");
    }
    if (el) el.scrollIntoView({ behavior: "smooth", block: "start" });
  }

  $(document).on("shiny:connected", function () {
    Shiny.addCustomMessageHandler("set-step", function (m) { setStep(m.step); });
    // Explore / Select step: scroll to the filters or the school list. If the map view
    // is already visible, scroll now; otherwise after the view switch (shown.bs.tab).
    Shiny.addCustomMessageHandler("scroll-to", function (m) {
      scrollTarget = m.id;
      if (!ose.compareVisible()) setTimeout(scrollToTarget, 30);
    });
  });
  $(document).on("click", ".step-nav .step-btn", function () {
    ose.send("step_click", { step: this.getAttribute("data-step"), t: Date.now() });
  });
  // "About the data" links (footers and How-to strip) open the modal.
  $(document).on("click", ".js-about-data", function (e) {
    e.preventDefault();
    ose.send("about_data", Date.now());
  });

  // View switch: set the page scroll for the view now on screen. explore.js and
  // compare.js add their own shown.bs.tab handlers for the map, list and charts.
  $(document).on("shown.bs.tab", function () {
    setTimeout(function () {
      if (ose.compareVisible()) window.scrollTo(0, 0);
      else if (scrollTarget) scrollToTarget();
      else window.scrollTo(0, exploreY);
    }, 0);
  });
})();
