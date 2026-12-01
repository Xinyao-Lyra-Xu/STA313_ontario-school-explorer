// Compare linked focus: identity stays fixed; emphasis is transient and local.
(function () {
  var hlId = null, focusId = null, clearTimer = null;
  function token(name) { return getComputedStyle(document.documentElement).getPropertyValue(name).trim(); }
  function metaOf(t) { var m = t && t.meta; return Array.isArray(m) ? m[0] : m; }
  window.oseMetaOf = metaOf;
  function traceKey(t) { return metaOf(t) === 'line' ? 'school:' + array(t.customdata,1)[0] : 'reference:' + t.name; }
  function array(v, n) { return Array.isArray(v) ? v.map(String) : Array(n).fill(String(v)); }
  function styleGraph(gd) {
    if (!gd || !gd.data || !window.Plotly) return;
    var activeId = hlId, on = hlId !== null, fade = Number(token('--fade-opacity')), jobs = [];
    var width = parseFloat(token('--id-outline-width'));
    gd.data.forEach(function (tr, i) {
      var meta = metaOf(tr), ids = array(tr.customdata, (tr.x || []).length);
      if (meta === 'sel') {
        jobs.push(Plotly.restyle(gd, {
          'marker.opacity': [ids.map(function (id) { return !on || id === hlId ? 1 : fade; })],
          'marker.line.width': [ids.map(function (id) { return on && id === hlId ? width + 1 : width; })]
        }, [i]));
      } else if (meta === 'line') {
        var me = on && ids[0] === hlId;
        jobs.push(Plotly.restyle(gd, {'opacity': !on || me ? 1 : fade,
          'line.width': me ? 3 : 2, 'marker.line.width': me ? width + 1 : width}, [i]));
      } else if (meta === 'ctx') {
        jobs.push(Plotly.restyle(gd, {'marker.opacity': [ids.map(function(id) { return !on || id === hlId ? 1 : fade; })],
          'marker.line.color': token('--viewing'),
          'marker.line.width': [ids.map(function(id) { return on && id === hlId ? 2 : 0; })]}, [i]));
      }
    });
    var upd = {};
    ((gd.layout && gd.layout.annotations) || []).forEach(function (a, j) {
      if (a.name) upd['annotations[' + j + '].opacity'] = !on || String(a.name) === hlId ? 1 : fade;
    });
    if (Object.keys(upd).length) jobs.push(Plotly.relayout(gd, upd));
    // Equal trend values keep their true coordinates. Bring the focused school
    // above other traces, then restore the original order when focus clears.
    Promise.all(jobs).then(function () {
      if (activeId !== hlId || !gd._oseLineOrder) return;
      var ids = gd.data.map(traceKey), activeKey = 'school:' + activeId;
      var order = gd._oseLineOrder.filter(function (id) { return id !== activeKey; });
      if (ids.indexOf(activeKey) >= 0) order.push(activeKey);
      var indices = order.map(function (id) { return ids.indexOf(id); });
      if (indices.some(function (v, i) { return v !== i; })) Plotly.moveTraces(gd, indices);
    });
  }
  function styleList() {
    var list = document.querySelector('#compare_selected .selected-list');
    if (!list) return;
    list.classList.toggle('has-hl', hlId !== null);
    list.querySelectorAll('.selected-item').forEach(function (el) {
      el.classList.toggle('is-hl', el.dataset.id === hlId);
    });
  }
  function highlight(id) {
    if (clearTimer) { clearTimeout(clearTimer); clearTimer = null; }
    id = id == null ? null : String(id);
    if (id === hlId) return;
    hlId = id;
    window.oseHighlight = hlId;
    styleList();
    document.querySelectorAll('.view-compare .js-plotly-plot').forEach(styleGraph);
  }
  function clearHover() {
    if (clearTimer) clearTimeout(clearTimer);
    clearTimer = setTimeout(function () { clearTimer = null; highlight(focusId); }, parseFloat(token('--motion-fast')));
  }
  window.oseBindPlot = function (gd) {
    gd._oseLineOrder = gd.data.every(function (t) { return ['line','reference'].indexOf(metaOf(t)) >= 0; }) ?
      gd.data.map(traceKey) : null;
    if (!gd._oseBound) {
      gd._oseBound = true;
      gd.on('plotly_hover', function (e) {
        var p = e && e.points && e.points[0], id = p && p.customdata;
        if (Array.isArray(id)) id = id[0];
        if (id != null && ['sel', 'line', 'ctx'].indexOf(metaOf(p.data)) >= 0) highlight(id);
      });
      gd.on('plotly_unhover', clearHover);
    }
    if (hlId !== null) styleGraph(gd);
  };
  var selector = '#compare_selected .selected-item, .view-compare .compare-linked';
  $(document).on('mouseenter', selector, function () { highlight(this.dataset.id); });
  $(document).on('mouseleave', selector, clearHover);
  $(document).on('focusin', selector, function () { focusId = this.dataset.id; highlight(focusId); });
  $(document).on('focusout', selector, function () { focusId = null; clearHover(); });
  $(document).on('change focus', '#context_school', function () { highlight(this.value || null); });
  $(document).on('blur', '#context_school', clearHover);
  $(document).on('click', '.js-similar-add', function () { Shiny.setInputValue('similar_add', this.dataset.id, {priority:'event'}); });
  $(document).on('click', '.js-compare-print', function () { window.print(); });
  var printScroll = null;
  window.addEventListener('beforeprint', function () {
    printScroll = {x:window.scrollX,y:window.scrollY}; window.scrollTo({left:0,top:0,behavior:'instant'});
  });
  window.addEventListener('afterprint', function () {
    if(printScroll) window.scrollTo({left:printScroll.x,top:printScroll.y,behavior:'instant'});
    printScroll = null;
  });
  var storyReturn = null;
  $(document).on('click', '#math_story', function () { storyReturn = {el:this,x:window.scrollX,y:window.scrollY}; });
  $(document).on('hidden.bs.modal', function () {
    if (!storyReturn) return;
    var back = storyReturn; storyReturn = null;
    requestAnimationFrame(function () { back.el.focus({preventScroll:true}); window.scrollTo(back.x,back.y); });
  });
  $(document).on('shown.bs.tab', function () { focusId = null; highlight(null); });
  // Charts first rendered in a closed disclosure need their visible width on open.
  // Use capture: the native details toggle event does not bubble.
  document.addEventListener('toggle', function (e) {
    if (!e.target.matches('.view-compare details') || !e.target.open) return;
    requestAnimationFrame(function () {
      if (!window.Plotly) return;
      e.target.querySelectorAll('.js-plotly-plot').forEach(function (gd) {
        if (gd.data && gd.getBoundingClientRect().width > 0) Plotly.Plots.resize(gd);
      });
    });
  }, true);
  // A replaced selection list invalidates any old school-id focus; do not retain it
  // through removal, renumbering, year changes or newly rendered chart traces.
  $(document).on('shiny:value', function (e) {
    if (e.name === 'compare_selected') { focusId = null; highlight(null); }
  });
})();
