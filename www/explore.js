// www/explore.js: View 1 (Explore) client helpers: the school list (footer, inspected
// row, scroll position), the map fit, and the list/tray click events.
// Uses window.ose from shared.js.

(function () {
  var send = window.ose.send;
  var inspectedId = null;
  var pendingDetailsFocus = null, returnListId = null, detailsFocusTimer = null;
  function focusInspectedDetails(id, tries) {
    if (detailsFocusTimer) clearTimeout(detailsFocusTimer);
    detailsFocusTimer = null;
    if (pendingDetailsFocus !== id || inspectedId !== id) return;
    var details = document.getElementById('details');
    if (details && details.firstElementChild && details.getBoundingClientRect().height > 0) {
      details.focus({preventScroll:true}); pendingDetailsFocus = null; return;
    }
    if (tries < 40) detailsFocusTimer = setTimeout(function(){focusInspectedDetails(id,tries+1);},50);
  }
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

  // ---- Keep the inspected school visible (task: never lose the school being read).
  // If its marker sits under the docked details card, pan the map just enough to move
  // the marker clear of the card (to the right of it, or above it, whichever is the
  // smaller move). Runs when a school is inspected and when the card re-renders; the
  // filter refit rules are unchanged.
  function keepInspectedClear() {
    var m = getMap(), card = document.getElementById("details"), el = document.getElementById("map");
    if (!m || !card || !el || inspectedId === null || !card.firstElementChild || card.offsetParent === null) return;
    var l = m.layerManager && m.layerManager.getLayer("marker", inspectedId);
    if (!l || !l.getLatLng) return;
    var mr = el.getBoundingClientRect(), cr = card.getBoundingClientRect(), pad = 24;
    var p = m.latLngToContainerPoint(l.getLatLng());
    var box = { l: cr.left - mr.left - pad, r: cr.right - mr.left + pad,
                t: cr.top - mr.top - pad, b: cr.bottom - mr.top + pad };
    if (p.x < box.l || p.x > box.r || p.y < box.t || p.y > box.b) return;   // already clear
    var right = box.r - p.x, up = p.y - box.t;
    var fitsRight = box.r < el.clientWidth - pad;
    if (fitsRight && right <= up) m.panBy([-right, 0], { animate: false });
    else m.panBy([0, up], { animate: false });
  }
  window.oseKeepInspectedClear = keepInspectedClear;
  $(document).on("shiny:value", function (e) {
    if (e.name === "details") setTimeout(keepInspectedClear, 80);
  });

  // ---- Linked hover between map and list (task: see where a listed school is, and
  // which row a marker belongs to). Hover only highlights; clicking still inspects.
  function rowOf(id) { return document.querySelector('.school-row[data-id="' + id + '"]'); }
  function markerIds(l) {
    var id = l && l.options && l.options.layerId;
    if (id === undefined || id === null) return null;
    id = String(id);
    if (id === "ring" || id === "home") return null;
    return id.replace(/^sel_/, "");
  }
  function bindLayer(l) {
    var id = markerIds(l);
    if (id === null || l._oseHover) return;
    l._oseHover = true;
    // While a hover card is open, the docked cards fade so they never cover it.
    l.on("mouseover", function () {
      var r = rowOf(id); if (r) r.classList.add("is-hover");
      var w = document.querySelector(".view-explore .map-wrap"); if (w) w.classList.add("is-hovering");
    });
    l.on("mouseout", function () {
      var r = rowOf(id); if (r) r.classList.remove("is-hover");
      var w = document.querySelector(".view-explore .map-wrap"); if (w) w.classList.remove("is-hovering");
    });
  }
  function bindMap(m) {
    if (m._oseBound) return;
    m._oseBound = true;
    m.eachLayer(bindLayer);
    m.on("layeradd", function (e) { bindLayer(e.layer); });
  }
  function highlightMarker(id, on) {
    var m = getMap();
    if (!m || !m.layerManager) return;
    var base = m.layerManager.getLayer("marker", id);
    if (base && base.setStyle) {
      if (on) {
        if (!base._oseStyle) base._oseStyle = { weight: base.options.weight, color: base.options.color, radius: base.getRadius() };
        base.setStyle({ weight: 3, color: getComputedStyle(document.documentElement).getPropertyValue("--viewing").trim() });
        base.setRadius(9);
        base.bringToFront();
      } else if (base._oseStyle) {
        base.setStyle({ weight: base._oseStyle.weight, color: base._oseStyle.color });
        base.setRadius(base._oseStyle.radius);
        base._oseStyle = null;
      }
    }
    var sel = m.layerManager.getLayer("marker", "sel_" + id);
    if (sel && sel._icon) sel._icon.classList.toggle("is-hover", on);
  }
  $(document).on("mouseenter", ".school-row", function () { highlightMarker(this.getAttribute("data-id"), true); });
  $(document).on("mouseleave", ".school-row", function () { highlightMarker(this.getAttribute("data-id"), false); });
  var probeHover = null, probeFocus = null, probeActive = null;
  function previewProbe() {
    var next = probeFocus || probeHover;
    if(probeActive && probeActive.dataset.id) highlightMarker(probeActive.dataset.id,false);
    $('.probe-row').removeClass('is-hover');
    probeActive = next;
    $('.probe-hover-value').text(next ? next.dataset.label : 'Hover or Tab to a dot for its school, value and year.');
    if(next && next.dataset.id) {
      highlightMarker(next.dataset.id,true);
      $('.probe-row').each((i,e)=>e.classList.toggle('is-hover',e.dataset.id===next.dataset.id));
    }
  }
  $(document).on('mouseenter','.probe-data-point',function(){probeHover=this;previewProbe();});
  $(document).on('mouseleave','.probe-data-point',function(){if(probeHover===this)probeHover=null;previewProbe();});
  $(document).on('focusin','.probe-data-point',function(){probeFocus=this;previewProbe();});
  $(document).on('focusout','.probe-data-point',function(){if(probeFocus===this)probeFocus=null;previewProbe();});
  $(document).on('keydown','.probe-data-point',function(e){if(e.key==='Escape'){probeHover=null;probeFocus=null;this.blur();previewProbe();}});
  $(document).on('shiny:value',function(e){if(e.name==='probe_panel'){probeHover=null;probeFocus=null;previewProbe();}});
  var locationRequest = 0, locationAbort = null, locationDebounce = null;
  function cancelLocation() {
    locationRequest++;
    clearTimeout(locationDebounce);
    if(locationAbort) locationAbort.abort();
    $('#home_search_results').empty();$('#home_search_status').text('');
  }
  function addressWords(text) {
    var aliases={st:'street',rd:'road',ave:'avenue',blvd:'boulevard',dr:'drive',w:'west',e:'east',n:'north',s:'south'};
    return text.toLowerCase().replace(/[^a-z0-9 ]/g,' ').split(/\s+/).filter(Boolean).map(function(w){return aliases[w]||w;});
  }
  async function findHome() {
    clearTimeout(locationDebounce);
    var input = document.getElementById('home_address'), status = document.getElementById('home_search_status');
    var results = document.getElementById('home_search_results'), query = input.value.trim();
    var ticket = ++locationRequest;
    if(locationAbort) locationAbort.abort();
    results.replaceChildren();
    if(query.length < 3 || query.length > 200) { status.textContent='Type at least 3 characters of a street or a Canadian postal code.'; return; }
    var compact = query.replace(/\s/g,'').toUpperCase();
    var postal = /^[ABCEGHJ-NPRSTVXY]\d[ABCEGHJ-NPRSTV-Z](?:\d[ABCEGHJ-NPRSTV-Z]\d)?$/.test(compact);
    var lookup = postal ? compact.slice(0,3) : query;
    var city=$('#f_muni').val()||'', cities=$('#f_muni option').map(function(){return this.value;}).get();
    var cityWords=addressWords(city).concat(['ontario','on','canada']);
    var streetWords=addressWords(query).filter(function(w){return !/^\d+$/.test(w) && cityWords.indexOf(w)<0;});
    var explicitCity=cities.some(function(c){return c && query.toLowerCase().indexOf(c.toLowerCase())>=0;});
    var suffix=!postal && !explicitCity && city ? ', '+city+', Ontario' : '';
    var queries=[lookup+suffix], withoutNumber=query.replace(/^\s*\d+[a-z]?\s+/i,'');
    if(!postal && withoutNumber!==query) queries.push(withoutNumber+suffix);
    status.textContent='Finding locations…';
    locationAbort = new AbortController();
    var controller=locationAbort;
    var timer = setTimeout(function(){ controller.abort(); },12000);
    try {
      var hits=[];
      for(var qi=0;qi<queries.length && !hits.length;qi++) {
      var url = new URL('https://geolocator.api.geo.ca/');
      url.searchParams.set('q',queries[qi]);url.searchParams.set('lang','en');url.searchParams.set('keys',postal?'fsa':'locate');
      var response = await fetch(url,{signal:controller.signal,credentials:'omit',referrerPolicy:'no-referrer'});
      if(!response.ok) throw new Error('unavailable');
      var raw = await response.json();
      if(ticket!==locationRequest) return;
      var seen=new Set();
      hits = (Array.isArray(raw)?raw:[]).filter(function(r){
        if(!r || !Number.isFinite(r.lat) || !Number.isFinite(r.lng) || r.province!=='Ontario') return false;
        if(postal) return r.key==='fsa' && r.name===lookup;
        if(r.key!=='locate' || !['Street','Intersection'].includes(r.category)) return false;
        var words=addressWords(r.name);
        if(!streetWords.length || !streetWords.every(function(w){return words.some(function(v){return v.indexOf(w)===0;});})) return false;
        var key=r.name.toLowerCase()+'|'+r.lat+'|'+r.lng;
        if(seen.has(key)) return false;
        seen.add(key);return true;
      });
      hits.sort(function(a,b){
        function score(r){return (r.name.toLowerCase().indexOf(city.toLowerCase())>=0?2:0)+(addressWords(r.name)[0]===addressWords(query)[0]?4:0);}
        return score(b)-score(a)||a.name.localeCompare(b.name);
      });
      }
      if(!hits.length) {status.textContent='No matching Ontario street found. Try a longer street name and city, a postal code, or place the home pin on the map.';return;}
      status.textContent=postal?'Postal area '+lookup+' — approximate centre, not your house. Select it, then refine the pin.':'Suggestions — choose a location, then check the pin. A street result may not locate your house number.';
      hits.slice(0,5).forEach(function(r){
        var button=document.createElement('button');button.type='button';button.className='btn-small home-location-result';
        button.textContent=r.name+(postal?' · approximate postal area':'');
        button.addEventListener('click',function(){
          if(ticket!==locationRequest)return;
          send('home_lookup_result',{lat:r.lat,lng:r.lng,name:r.name,approximate:true});
          status.textContent='Approximate location selected. Check and refine the home pin; this does not confirm admission eligibility.';
          results.replaceChildren();
          input.focus();
        });results.appendChild(button);
      });
    } catch(e) { if(ticket===locationRequest) status.textContent='Location search is unavailable or timed out. Try again, or set home by clicking the map.'; }
    finally {clearTimeout(timer);}
  }
  $(document).on('click','#home_find',findHome);
  $(document).on('keydown','#home_address, .home-location-result',function(e){
    var buttons=Array.from(document.querySelectorAll('.home-location-result')),i=buttons.indexOf(this);
    if(e.key==='Escape'){cancelLocation();document.getElementById('home_address').focus();}
    else if(e.key==='ArrowDown' && buttons.length){e.preventDefault();buttons[(i+1)%buttons.length].focus();}
    else if(e.key==='ArrowUp' && buttons.length){e.preventDefault();if(i<=0)document.getElementById('home_address').focus();else buttons[i-1].focus();}
    else if(e.key==='Enter' && this.id==='home_address'){e.preventDefault();findHome();}
  });
  $(document).on('input','#home_address',function(){cancelLocation();if(this.value.trim().length>=3 && this.value.trim().length<=200) locationDebounce=setTimeout(findHome,700);});
  $(document).on('change','#f_muni',cancelLocation);
  function syncListType() { $('#list_type').val($('#f_type').val()); }
  $(document).on('change','#f_type',syncListType);
  $(document).on('change','#list_type',function(){ $('#f_type').val(this.value).trigger('change'); });
  $(document).on('shiny:connected shiny:value',function(){setTimeout(syncListType,0);});

  // ---- Map/List toggle below 900px (task: switch between where and what on a phone).
  function showPanel(which) {
    var grid = document.querySelector(".view-explore .main-grid");
    if (!grid) return;
    grid.classList.toggle("show-list", which === "list");
    document.querySelectorAll(".view-toggle .toggle-btn").forEach(function (b) {
      var on = b.getAttribute("data-show") === which;
      b.classList.toggle("is-on", on);
      b.setAttribute("aria-pressed", on ? "true" : "false");
    });
    setTimeout(function () {
      if (which === "map") { var m = getMap(); if (m) m.invalidateSize(false); window.oseApplyPendingFit(); }
      else updateFooter();
    }, 0);
  }
  window.ose.showExplorePanel = showPanel;
  $(document).on("click", ".view-toggle .toggle-btn", function () { showPanel(this.getAttribute("data-show")); });

  // ---- Docked details card: close it (task: see the whole map again), and add or remove
  // the school (task: build the shortlist without going back to the list).
  $(document).on("click", ".details-close", function () {
    pendingDetailsFocus = null;
    if(detailsFocusTimer) clearTimeout(detailsFocusTimer);
    detailsFocusTimer = null;
    send("details_close", Date.now());
    if(returnListId && window.matchMedia('(max-width: 899.98px)').matches) {
      var id = returnListId; returnListId = null; showPanel('list');
      requestAnimationFrame(function(){
        var row = Array.from(document.querySelectorAll('.school-row')).find(function(r){return r.dataset.id===id;});
        if(row){row.focus({preventScroll:true});row.scrollIntoView({block:'nearest',behavior:'instant'});}
      });
    }
  });
  $(document).on("click", ".btn-dock-compare", function () {
    if (!this.disabled) send("compare_click", this.getAttribute("data-id"));
  });

  // ---- Play years (task: change over time = change mapping + navigation in time).
  // The server steps the map's colouring year; this keeps the Play/Pause button's label,
  // aria-pressed and visibility in step, and wires the badge's "Back to" button.
  function setMapTime(m) {
    var box = document.querySelector(".view-explore .map-time"), btn = document.getElementById("map_play");
    if (!box || !btn) return;
    box.hidden = !m.enabled;
    btn.disabled = !m.enabled;
    btn.setAttribute("aria-pressed", m.playing ? "true" : "false");
    btn.textContent = m.playing ? "❚❚ Pause" : "▶ Play years";
    btn.setAttribute("aria-label", m.playing ? "Pause the map's years"
      : "Play the map's colours through the years " + m.from + " to " + m.to);
    var slider=document.getElementById('map_timeline'), ticks=document.getElementById('map_timeline_ticks');
    var years=Array.isArray(m.years)?m.years:[], labels=Array.isArray(m.labels)?m.labels:[];
    if(slider){
      slider._years=years;slider.disabled=!m.enabled;slider.max=Math.max(0,years.length-1);
      slider.value=Math.max(0,years.indexOf(m.current));
      slider.setAttribute('aria-valuetext',labels[Number(slider.value)]||'No map timeline available');
    }
    if(ticks){
      ticks.replaceChildren();ticks.style.setProperty('--year-count',Math.max(1,years.length));
      years.forEach(function(y,i){var el=document.createElement('span');el.textContent=labels[i].replace(/^20/,'');el.title=labels[i];el.style.left=(years.length>1?100*i/(years.length-1):0)+'%';el.className=y===m.current?'is-current':'';ticks.appendChild(el);});
    }
  }
  $(document).on('input','#map_timeline',function(){
    var year=(this._years||[])[Number(this.value)];if(year)send('map_seek',year);
  });
  $(document).on("click", ".js-map-back", function () { send("map_back", Date.now()); });
  $(document).on("click", ".js-probe-compare", function () {
    if (!this.disabled) send("probe_compare", this.getAttribute("data-id"));
  });

  $(document).on("shiny:connected", function () {
    Shiny.addCustomMessageHandler("explore-sector", function (msg) {
      var el = document.getElementById("f_sector");
      if (!el) return;
      if (el.selectize) { if (msg.enabled) el.selectize.enable(); else el.selectize.disable(); }
      else el.disabled = !msg.enabled;
    });
    Shiny.addCustomMessageHandler("explore-boundaries", function (msg) {
      var m = getMap();
      if (!m) return;
      if (m._oseBoundaries) { m.removeLayer(m._oseBoundaries); m._oseBoundaries = null; }
      if (!msg.geojson) return;
      m._oseBoundaries = L.geoJSON(msg.geojson, {
        pane: "boundaries",
        style: {color: msg.colour, weight: 1.2, opacity: 0.55, fill: false},
        onEachFeature: function (feature, layer) {
          var label = document.createElement("span");
          label.textContent = feature.properties.board_name + " · boundaries from 2015–16";
          layer.bindTooltip(label);
        }
      }).addTo(m);
    });
    Shiny.addCustomMessageHandler("map-time", setMapTime);
    // Bind the hover link as soon as the Leaflet map exists (markers arrive later).
    var tries = 0, t = setInterval(function () {
      var m = getMap();
      if (m) { clearInterval(t); bindMap(m); } else if (++tries > 150) clearInterval(t);
    }, 200);
    Shiny.addCustomMessageHandler("fit-map", applyFit);
    Shiny.addCustomMessageHandler("inspect-row", function (m) {
      inspectedId = (m && m.id !== null && m.id !== undefined) ? String(m.id) : null;
      if(inspectedId === null || (m && m.scroll)) {
        pendingDetailsFocus = null; returnListId = null;
        if(detailsFocusTimer) clearTimeout(detailsFocusTimer);
        detailsFocusTimer = null;
      }
      // List inspection opens details in the map panel. On narrow screens that
      // panel is otherwise display:none, so reveal it for mouse and keyboard users.
      // Map-originated inspection (scroll:true) must not switch to the list.
      if (inspectedId !== null && m && !m.scroll &&
          window.matchMedia("(max-width: 899.98px)").matches) {
        showPanel("map");
        var panel = document.querySelector(".view-explore .panel-map");
        if (panel) panel.scrollIntoView({behavior: "smooth", block: "start"});
      }
      applyInspect(!!(m && m.scroll));
      if(pendingDetailsFocus === inspectedId && inspectedId !== null) focusInspectedDetails(inspectedId,0);
      // The same school clicked again does not re-render the card, so check here too.
      if (inspectedId !== null) setTimeout(keepInspectedClear, 150);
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
    pendingDetailsFocus = null; returnListId = null;
    send("row_click", this.getAttribute("data-id"));
  });
  $(document).on("keydown", ".school-row", function (e) {
    if ((e.key === "Enter" || e.key === " ") && !$(e.target).closest("button").length) {
      e.preventDefault();
      if(window.matchMedia('(max-width: 899.98px)').matches) {
        pendingDetailsFocus = this.getAttribute('data-id'); returnListId = pendingDetailsFocus;
      }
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
  $(document).on("click", ".js-clear-school-query", function () {
    $("#school_query").val("").trigger("input").trigger("change").focus();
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
