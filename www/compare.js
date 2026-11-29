// Compare linked focus: identity stays fixed; emphasis is transient and local.
(function () {
  var hlId = null, focusId = null, clearTimer = null;
  function token(name) { return getComputedStyle(document.documentElement).getPropertyValue(name).trim(); }
  function metaOf(t) { var m = t && t.meta; return Array.isArray(m) ? m[0] : m; }
  window.oseMetaOf = metaOf;
  function array(v, n) { return Array.isArray(v) ? v.map(String) : Array(n).fill(String(v)); }
  function fadedText(colour, opacity) {
    var rgb = colour.replace('#', '').match(/.{2}/g).map(function (x) { return parseInt(x, 16); });
    return 'rgba(' + rgb.join(',') + ',' + opacity + ')';
  }
  function styleGraph(gd) {
    if (!gd || !gd.data || !window.Plotly) return;
    var activeId = hlId, on = hlId !== null, fade = Number(token('--fade-opacity')), jobs = [];
    var width = parseFloat(token('--id-outline-width'));
    gd.data.forEach(function (tr, i) {
      var meta = metaOf(tr), ids = array(tr.customdata, (tr.x || []).length);
      if (meta === 'sel') {
        var nums = array(tr.text, ids.length);
        jobs.push(Plotly.restyle(gd, {
          'marker.opacity': [ids.map(function (id) { return !on || id === hlId ? 1 : fade; })],
          'textfont.color': [ids.map(function (id, k) {
            return fadedText(token(nums[k] === '1' ? '--card' : '--id-outline'), !on || id === hlId ? 1 : fade);
          })],
          'marker.line.width': [ids.map(function (id) { return on && id === hlId ? width + 1 : width; })]
        }, [i]));
      } else if (meta === 'line') {
        var me = on && ids[0] === hlId;
        jobs.push(Plotly.restyle(gd, {'opacity': !on || me ? 1 : fade,
          'line.width': me ? 3 : 2, 'marker.line.width': me ? width + 1 : width}, [i]));
      } else if (meta === 'ctx') {
        jobs.push(Plotly.restyle(gd, {'opacity': on ? fade : 1}, [i]));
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
      var ids = gd.data.map(function (t) { return array(t.customdata, 1)[0]; });
      var order = gd._oseLineOrder.filter(function (id) { return id !== activeId; });
      if (ids.indexOf(activeId) >= 0) order.push(activeId);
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
    gd._oseLineOrder = gd.data.every(function (t) { return metaOf(t) === 'line'; }) ?
      gd.data.map(function (t) { return array(t.customdata, 1)[0]; }) : null;
    if (!gd._oseBound) {
      gd._oseBound = true;
      gd.on('plotly_hover', function (e) {
        var p = e && e.points && e.points[0], id = p && p.customdata;
        if (Array.isArray(id)) id = id[0];
        if (id != null && ['sel', 'line'].indexOf(metaOf(p.data)) >= 0) highlight(id);
      });
      gd.on('plotly_unhover', clearHover);
    }
    if (hlId !== null) styleGraph(gd);
  };
  var selector = '#compare_selected .selected-item';
  $(document).on('mouseenter', selector, function () { highlight(this.dataset.id); });
  $(document).on('mouseleave', selector, clearHover);
  $(document).on('focusin', selector, function () { focusId = this.dataset.id; highlight(focusId); });
  $(document).on('focusout', selector, function () { focusId = null; clearHover(); });
  $(document).on('shown.bs.tab', function () { focusId = null; highlight(null); });
  // A replaced selection list invalidates any old school-id focus; do not retain it
  // through removal, renumbering, year changes or newly rendered chart traces.
  $(document).on('shiny:value', function (e) {
    if (e.name === 'compare_selected') { focusId = null; highlight(null); }
  });
})();
