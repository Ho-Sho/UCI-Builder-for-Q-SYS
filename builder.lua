--[=[
/* Q-SYS Web Control Builder
   Modules and media elements are positioned directly on the free canvas. */
(function () {
  "use strict";

  // ---------- constants ----------
  var H = ["left", "center", "right"], V = ["top", "center", "bottom"];
  var PAGE_W = { "": 1200, wide: 1600, full: 1920 };   // default canvas width
  var DEF_W = 320, MIN_W = 120, MIN_H = 60, MIN_COL = 160;
  var PAGE_LABEL_PX = 14;   // on-screen size (px) of the "PAGE AREA" label, constant at any zoom
  var COL = { on: "#2866a7", off: "#b94b38", swOn: "#1f9d55", swOff: "#8a97a0", pulse: "#5f6e78",
    ok: "#1f9d55", warn: "#d99a00", hot: "#c93a2b", led: "#1f9d55", ledOff: "#8a97a0" };
  var STATUS_NAMES = ["OK", "Compromised", "Fault", "Not Present", "Missing", "Initializing"];
  var BTN = ["toggle", "momentary", "trigger", "statetrigger"];
  var BTN_DEF = {
    toggle:       { on: "ON",      off: "OFF",     onColor: COL.on,   offColor: COL.off },
    statetrigger: { on: "ON",      off: "OFF",     onColor: COL.on,   offColor: COL.off },
    momentary:    { on: "Press",   off: "Press",   onColor: COL.on,   offColor: COL.pulse },
    trigger:      { on: "Trigger", off: "Trigger", onColor: COL.on,   offColor: COL.pulse }
  };
  var KIND_TXT = { toggle: "Toggle", momentary: "Momentary", trigger: "Trigger", statetrigger: "State trigger", "switch": "Slide switch",
    led: "Indicator (LED)", textbox: "Text box", readonly: "Read only", combobox: "Selector (combo)", listbox: "List box",
    slider: "Fader (horizontal)", "slider:v": "Fader (vertical)", "slider:knob": "Rotary knob", number: "Number box", meter: "Meter (horizontal)",
    "meter:v": "Meter (vertical)", status: "Status pill", readout: "Text readout" };
  var BY_FAMILY = {
    bool: ["toggle", "momentary", "trigger", "statetrigger", "switch", "led", "readout"],
    text: ["textbox", "readonly", "combobox", "listbox", "readout"],
    numeric: ["slider", "slider:v", "slider:knob", "meter", "meter:v", "number", "combobox", "listbox", "readonly", "readout"],
    status: ["status", "readout"]
  };
  var ALL_KINDS = ["slider", "slider:v", "slider:knob", "meter", "meter:v", "number", "toggle", "momentary", "trigger", "statetrigger", "switch",
    "led", "textbox", "readonly", "combobox", "listbox", "status", "readout"];
  // Widget library: [id, name, icon]. "view:x" = graph view, "auto" = reset the widget type
  var PALETTE = [
    ["Audio", [["slider", "Fader", "F"], ["slider:v", "Fader (vertical)", "F"], ["meter", "Level meter", "M"], ["meter:v", "Meter (vertical)", "M"],
      ["number", "Number box", "#"], ["combobox", "Selector (combo)", "S"], ["listbox", "List box", "L"]]],
    ["Buttons", [["toggle", "Toggle", "T"], ["momentary", "Momentary", "P"], ["trigger", "Trigger", "!"], ["statetrigger", "State trigger", "ST"],
      ["switch", "Slide switch", "SW"], ["led", "Indicator (LED)", "\u25CF"]]],
    ["Text", [["textbox", "Text box", "Aa"], ["readonly", "Read only", "RO"], ["readout", "Text readout", "T"], ["status", "Status pill", "OK"]]],
    ["Graphs", [["view:peq", "PEQ graph", "EQ"], ["view:geq", "GEQ graph", "GEQ"], ["view:rta", "RTA graph", "RTA"], ["view:off", "No graph", "\u2013"], ["view:", "Auto detect", "A"]]],
    ["Reset", [["auto", "Auto widget type", "A"]]]
  ];
  // Alignment: the last selected item is the reference, as in the color editor.
  var ALIGN_BTNS = [
    ["Left", "l", "Align left edges to the reference"], ["Center", "c", "Align horizontal centers to the reference"],
    ["Right", "r", "Align right edges to the reference"], ["Top", "t", "Align top edges to the reference"],
    ["Middle", "m", "Align vertical centers to the reference"], ["Bottom", "b", "Align bottom edges to the reference"],
    ["Space H", "dh", "Distribute horizontally (3 or more)"], ["Space V", "dv", "Distribute vertically (3 or more)"],
    ["Same W", "sw", "Match the width of the reference"], ["Same H", "sh", "Match the height of the reference"]
  ];
  var PACK_BTNS = [
    ["Pack Left", "pl", "Stack items vertically, aligned to the left edge"],
    ["Pack Center", "pc", "Arrange items in a compact horizontal row, centered as a group"],
    ["Pack Right", "pr", "Stack items vertically, aligned to the right edge"],
    ["Pack Top", "pt", "Arrange items horizontally, aligned to the top edge"],
    ["Pack Bottom", "pb", "Arrange items horizontally, aligned to the bottom edge"]
  ];

  // Builder-only picture for an image frame that has no file yet (the operating page ignores such frames)
  var IMAGE_PLACEHOLDER = "data:image/svg+xml;utf8," + encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" width="240" height="160"><rect x="1" y="1" width="238" height="158" rx="6" fill="#8896a5" fill-opacity=".2" stroke="#8896a5" stroke-width="2" stroke-dasharray="8 5"/><text x="120" y="84" text-anchor="middle" font-family="sans-serif" font-size="14" fill="#6f8399">Double-click to choose an image</text></svg>');
  var SHADOW = (window.QSysShared && window.QSysShared.SHADOW) || "0 1px 2px rgba(0,0,0,.95), 0 0 3px rgba(0,0,0,.9), 0 0 7px rgba(0,0,0,.7)";

  // Sections that start open in the right pane
  var DEF_OPEN = ["align", "c-bulk", "c-widgets"];

  // ---------- state ----------
  var root = null, real = [], choices = {}, V_ = [], L = null, baseText = "", sel = null;
  var histByMode = { desktop: [], mobile: [] }, redoByMode = { desktop: [], mobile: [] }, dragging = null, toastTimer = null, zoom = 1, snapStep = 10;
  var savedOnce = false, leftQ = "", leftOpen = {}, openSec = {}, selectedWidgets = [];
  var lastImgTap = null, imgActivatedAt = 0;   // double-click detection of image / video frames
  var activePageId = "", activeViewId = "", activeOverlayId = "";
  // Desktop / Mobile: L always holds the geometry of the active view; the other view waits in stash (Mobile) or L.mobile (Desktop)
  var G = window.QSysShared || {}, viewMode = "desktop", stash = null, MOBILE_W = 430;
  var selExtra = [];   // image / video frames and graphs that are selected together with modules: { c, t: "img", id } | { c, t: "graph" }
  var selectedModules = [], selectedImage = null, propsClipboard = null, imageInput = null, suppressNextClick = false, tileMoved = false;
  var imageTarget = null;   // image frame whose file is being chosen or replaced
  var paneL = 288, paneR = 340, propQ = "";   // pane widths (px, saved in this browser)
  var controlImageInput = null, controlImageTarget = null;
  var PANE_KEY = "qsys_editor_panes";
  try {
    var pp = JSON.parse(localStorage.getItem(PANE_KEY) || "{}");
    if (pp.l >= 160 && pp.l <= 700) paneL = pp.l;
    if (pp.r >= 220 && pp.r <= 800) paneR = pp.r;
  } catch (ignore) {}

  // ---------- small helpers ----------
  function el(tag, cls, text) {
    var e = document.createElement(tag);
    if (cls) e.className = cls;
    if (text !== undefined) e.textContent = text;
    return e;
  }
  function getJson(url) {
    return fetch(url, { cache: "no-store", credentials: "same-origin" }).then(function (r) {
      if (!r.ok) throw new Error(url + ": HTTP " + r.status);
      return r.json();
    });
  }
  function keys(o) { return Object.keys(o || {}); }
  function has(a, x) { return a.indexOf(x) >= 0; }
  function snapV(v) { return snapStep > 1 ? Math.round(v / snapStep) * snapStep : v; }
  function clone(o) { return JSON.parse(JSON.stringify(o)); }
  // Parse a CSS pixel value; keeps 0 (unlike "|| default")
  function fnum(v, d) { var n = parseFloat(v); return isFinite(n) ? n : d; }
  // Anchor (top-left) of a canvas widget; module / text / image positions are relative to it
  function anchorX(n) { return Number((L.comp[n] || {}).x) || 0; }
  function anchorY(n) { return Number((L.comp[n] || {}).y) || 0; }
  // Snap on the absolute canvas coordinate, return the relative one
  function snapAbs(rel, anchor) { return snapStep > 1 ? Math.round((rel + anchor) / snapStep) * snapStep - anchor : rel; }
  function textOn(hex) {
    var n = parseInt(String(hex).slice(1), 16) || 0;
    return (((n >> 16) * 299 + ((n >> 8) & 255) * 587 + (n & 255) * 114) / 1000) > 150 ? "#111111" : "#ffffff";
  }
  function toast(msg) {
    var t = root && root.querySelector(".qb-toast");
    if (!t) return;
    t.textContent = msg;
    clearTimeout(toastTimer);
    toastTimer = setTimeout(function () { t.textContent = ""; }, 4500);
  }

  // ---------- live theme preview (the Theme pulldown applies immediately, Save is not needed) ----------
  var origTheme = null;
  function previewTheme() {
    var r = document.documentElement, t = L && L.page && L.page.theme;
    if (t) r.dataset.theme = t; else delete r.dataset.theme;
  }
  function restoreTheme() {
    var r = document.documentElement;
    if (origTheme) r.dataset.theme = origTheme; else delete r.dataset.theme;
  }

  // ---------- page / view / overlay structure ----------
  function makeStructure() {
    return { pages: [{ id: "page-1", name: "Page 1", views: [{ id: "view-1", name: "Layer 1", overlays: [] }] }], assignments: {} };
  }
  function normalizeStructure(src) {
    var d = makeStructure(), out = { pages: [], assignments: {} };
    if (!src || typeof src !== "object") return d;
    var used = {};
    (Array.isArray(src.pages) ? src.pages : []).slice(0, 100).forEach(function (pg, pi) {
      if (!pg || typeof pg !== "object") return;
      var pid = String(pg.id || ("page-" + (pi + 1))).slice(0, 100);
      if (!pid || used[pid]) return; used[pid] = true;
      var page = { id: pid, name: String(pg.name || ("Page " + (pi + 1))).slice(0, 100), hidden: pg.hidden === true,
        background: (typeof pg.background === "string" && /^(#[0-9a-f]{6}([0-9a-f]{2})?|rgba?\([^)]*\))$/i.test(pg.background)) ? pg.background : "", views: [] };
      if (typeof pg.icon === "string" && pg.icon.trim()) page.icon = pg.icon.trim().slice(0, 40);
      if (typeof pg.iconFont === "string" && pg.iconFont.trim()) page.iconFont = pg.iconFont.trim().slice(0, 80);
      var vu = {};
      (Array.isArray(pg.views) ? pg.views : []).slice(0, 100).forEach(function (vw, vi) {
        if (!vw || typeof vw !== "object") return;
        var vid = String(vw.id || (pid + "-view-" + (vi + 1))).slice(0, 100);
        if (!vid || vu[vid]) return; vu[vid] = true;
        var view = { id: vid, name: String(vw.name || ("View " + (vi + 1))).slice(0, 100), hidden: vw.hidden === true, overlays: [] }, ou = {};
        if (typeof vw.icon === "string" && vw.icon.trim()) view.icon = vw.icon.trim().slice(0, 40);
        if (typeof vw.iconFont === "string" && vw.iconFont.trim()) view.iconFont = vw.iconFont.trim().slice(0, 80);
        (Array.isArray(vw.overlays) ? vw.overlays : []).slice(0, 100).forEach(function (ov, oi) {
          if (!ov || typeof ov !== "object") return;
          var oid = String(ov.id || (vid + "-overlay-" + (oi + 1))).slice(0, 100);
          if (!oid || ou[oid]) return; ou[oid] = true;
          var ovn = { id: oid, name: String(ov.name || ("Overlay " + (oi + 1))).slice(0, 100), hidden: ov.hidden === true };
          if (ov.base === true) ovn.base = true;   // base = shown together with the view, always
          view.overlays.push(ovn);
        });
        if (!view.overlays.length) view.overlays = [];
        page.views.push(view);
      });
      if (!page.views.length) page.views.push({ id: pid + "-view-1", name: "Layer 1", overlays: [] });
      out.pages.push(page);
    });
    if (!out.pages.length) out = d;
    var valid = {};
    out.pages.forEach(function (pg) { valid[pg.id] = {}; pg.views.forEach(function (vw) { valid[pg.id][vw.id] = {}; vw.overlays.forEach(function (ov) { valid[pg.id][vw.id][ov.id] = true; }); }); });
    Object.keys(src.assignments || {}).forEach(function (name) {
      var a = src.assignments[name]; if (!a || typeof a !== "object") return;
      var pg = out.pages.filter(function (x) { return x.id === a.pageId; })[0] || out.pages[0];
      var vw = pg.views.filter(function (x) { return x.id === a.viewId; })[0] || pg.views[0];
      var ov = (vw.overlays || []).filter(function (x) { return x.id === a.overlayId; })[0];
      var asg = { pageId: pg.id, viewId: vw.id, overlayId: ov ? ov.id : "" }; if (a.all === true) asg.all = true;   // all = shown on every page / view / overlay
      out.assignments[String(name).slice(0, 200)] = asg;
    });
    return out;
  }
  function structurePage() { return L.structure.pages.filter(function (p) { return p.id === activePageId; })[0] || L.structure.pages[0]; }
  function structureView() { var p = structurePage(); return p && p.views.filter(function (v) { return v.id === activeViewId; })[0] || (p && p.views[0]); }
  function assignmentOf(n) {
    var a = L.structure.assignments[n], p = L.structure.pages[0], v = p && p.views[0];
    return a || { pageId: p && p.id, viewId: v && v.id, overlayId: "" };
  }
  function inActiveScope(n) {
    var pg = structurePage(), vw = structureView();
    if (pg && pg.hidden || vw && vw.hidden) return false;
    if (activeOverlayId && vw) {
      var ov = (vw.overlays || []).filter(function (x) { return x.id === activeOverlayId; })[0];
      if (ov && ov.hidden) return false;
    }
    var a = assignmentOf(n);
    if (a.all) return true;
    if (a.pageId !== activePageId || a.viewId !== activeViewId) return false;
    var pinned = a.overlayId && vw && vw.overlays.filter(function (x) { return x.id === a.overlayId; })[0];
    if (pinned && pinned.base) return !pinned.hidden;   // "Show with the view" overlay: visible with its view
    if (activeOverlayId) {
      if (a.overlayId) {
        var assignedOverlay = vw && vw.overlays.filter(function (x) { return x.id === a.overlayId; })[0];
        if (assignedOverlay && assignedOverlay.hidden) return false;
      }
      return !a.overlayId || a.overlayId === activeOverlayId;
    }
    return !a.overlayId;
  }
  function selectedCanvasNames() {
    var a = selectedWidgets.slice();
    if (sel && sel.c && !sel.ks.length && a.indexOf(sel.c) < 0) a.push(sel.c);
    selectedModules.forEach(function (m) { if (a.indexOf(m.c) < 0) a.push(m.c); });
    return a.filter(function (n) { return !!findComp(n); });
  }
  function fix(raw) {
    var o = raw && typeof raw === "object" ? raw : {};
    o.page = o.page || {};
    o.structure = normalizeStructure(o.structure);
    o.page.freeLayout = true;                       // this editor always works on the free canvas
    o.hide = o.hide || {}; o.hide.components = o.hide.components || {}; o.hide.controls = o.hide.controls || {};
    o.comp = o.comp || {}; o.ctl = o.ctl || {}; o.groups = o.groups || {}; o.widgets = o.widgets && typeof o.widgets === "object" ? o.widgets : (o.cards && typeof o.cards === "object" ? o.cards : {}); delete o.cards;
    o.templates = o.templates && typeof o.templates === "object" ? o.templates : {};
    if (!o.mobile || typeof o.mobile !== "object") delete o.mobile;
    keys(o.widgets).forEach(function (id) {
      var card = o.widgets[id] || {};
      card.modules = Array.isArray(card.modules) ? card.modules : [];
      card.texts = Array.isArray(card.texts) ? card.texts : [];
      card.images = Array.isArray(card.images) ? card.images : [];
      card.positions = card.positions && typeof card.positions === "object" ? card.positions : {};
      o.widgets[id] = card;
    });
    o.order = o.order || {}; o.order.components = o.order.components || []; o.order.controls = o.order.controls || {};
    return o;
  }
  // Source Code Names are Library entries, not canvas objects. Hide the raw
  // component rows; a Code Name becomes visible only after the user places it.
  function hideLibrarySources() {
    real.forEach(function (c) { L.hide.components[c.Name] = true; });
  }
  // Older layouts stored UCI layers as overlays. Convert those overlays into
  // first-class Layers and move their widgets with them (no Overlay concept).
  function flattenLegacyOverlays() {
    (L.structure.pages || []).forEach(function (pg) {
      var next = [];
      (pg.views || []).forEach(function (vw) {
        var ovs = Array.isArray(vw.overlays) ? vw.overlays.slice() : [];
        if (!ovs.length) { vw.overlays = []; next.push(vw); return; }
        var direct = keys(L.widgets).some(function (id) { var a = L.structure.assignments[id]; return a && a.pageId === pg.id && a.viewId === vw.id && !a.overlayId; });
        if (direct) { vw.overlays = []; next.push(vw); }
        ovs.forEach(function (ov) {
          var layer = { id: ov.id, name: ov.name || "Layer", hidden: !!ov.hidden, overlays: [] };
          next.push(layer);
          keys(L.structure.assignments).forEach(function (id) {
            var a = L.structure.assignments[id];
            if (a && a.pageId === pg.id && a.viewId === vw.id && a.overlayId === ov.id) {
              a.viewId = layer.id; a.overlayId = "";
            }
          });
        });
      });
      pg.views = next.length ? next : [{ id: pg.id + "-layer-1", name: "Layer 1", overlays: [] }];
    });
    L.structure.pages.forEach(function(pg){ pg.views.forEach(function(vw){ vw.overlays=[]; }); });
  }
  function historyState() { return JSON.stringify(compose()); }
  function restoreHistoryState(raw) {
    var saved = fix(JSON.parse(raw));
    if (viewMode === "mobile") {
      stash = G.getGeo(saved);
      var mobileGeo = saved.mobile;
      delete saved.mobile;
      L = saved;
      if (mobileGeo) G.applyGeo(L, mobileGeo);
      else G.applyGeo(L, stash);
    } else {
      L = saved;
      stash = null;
    }
    V_ = buildView();
    autoPlace();
  }
  function snapshot() {
    var h = histByMode[viewMode], r = redoByMode[viewMode];
    h.push(historyState());
    if (h.length > 80) h.shift();
    r.length = 0;
  }
  function undo() {
    var h = histByMode[viewMode], r = redoByMode[viewMode];
    if (!h.length) return;
    r.push(historyState());
    restoreHistoryState(h.pop());
    draw();
  }
  function redoStep() {
    var h = histByMode[viewMode], r = redoByMode[viewMode];
    if (!r.length) return;
    h.push(historyState());
    restoreHistoryState(r.pop());
    draw();
  }
  // The layout as it is stored: in Mobile view the desktop geometry is merged back and the mobile one goes to L.mobile
  // sync = true (save / export): fill in the missing positions of the other view first
  function compose(sync) {
    if (viewMode !== "mobile" || !stash) {
      if (sync && G.getGeo && viewMode === "desktop" && L.mobile) syncGeometry(L.mobile, G.getGeo(L), true);
      return L;
    }
    if (sync && G.getGeo) syncGeometry(stash, G.getGeo(L), false);
    var out = clone(L);
    out.mobile = G.getGeo(L);
    G.applyGeo(out, stash);
    return out;
  }
  function fullText() { return JSON.stringify(compose()); }
  function dirty() { return !!L && fullText() !== baseText; }
  function canvasW() { return Math.max(320, Math.min(10000, Number(L.page.canvasWidth) || (viewMode === "mobile" ? MOBILE_W : 1920))); }

  // Widgets = real CodeNames plus user-defined canvas widgets
  function inGroup(base, k) {
    if (keys(L.groups).some(function (g) { return L.groups[g].base === base && has(L.groups[g].controls, k); })) return true;
    return keys(L.widgets).some(function (id) { return (L.widgets[id].modules || []).some(function (m) { return m.base === base && has(m.controls, k); }); });
  }
  function realOf(n) { return real.filter(function (c) { return c.Name === n; })[0]; }
  function buildView() {
    var out = real.map(function (c) {
      return { Name: c.Name, base: c.Name, controls: (c.controls || []).filter(function (k) { return !inGroup(c.Name, k.Name); }) };
    });
    keys(L.groups).forEach(function (gid) {
      var g = L.groups[gid], b = realOf(g.base);
      if (!b) return;
      var ctls = g.controls.map(function (k) { return (b.controls || []).filter(function (x) { return x.Name === k; })[0]; }).filter(Boolean);
      if (ctls.length) out.push({ Name: gid, base: g.base, group: true, controls: ctls });
    });
    keys(L.widgets).forEach(function (id) {
      var card = L.widgets[id], ctls = [];
      (card.modules || []).forEach(function (m) {
        var b = realOf(m.base); if (!b) return;
        m.controls.forEach(function (k) {
          var source = (b.controls || []).filter(function (x) { return x.Name === k; })[0];
          if (source) { var copy = Object.assign({}, source); copy._source = m.base; copy._labelName = k; copy.Name = m.base + "::" + k; ctls.push(copy); }
        });
      });
      out.push({ Name: id, base: "", group: true, custom: true, controls: ctls });
    });
    return out;
  }
  function findComp(n) { return V_.filter(function (c) { return c.Name === n; })[0]; }
  function compNames() {
    var names = V_.map(function (c) { return c.Name; });
    var ord = L.order.components.filter(function (n) { return has(names, n); });
    names.forEach(function (n) { if (!has(ord, n)) ord.push(n); });
    return ord;
  }
  function visible(n) { return !L.hide.components[n]; }
  function ctlNames(c) {
    var all = c.controls.map(function (k) { return k.Name; });
    if (!c.group) all.sort();
    var ord = (L.order.controls[c.Name] || []).filter(function (n) { return has(all, n); });
    all.forEach(function (n) { if (!has(ord, n)) ord.push(n); });
    return ord;
  }
  function ctlHidden(c, k) { return !!(L.hide.controls[c] && L.hide.controls[c][k]); }
  function setCtlHidden(c, k, on) {
    var h = L.hide.controls[c] = L.hide.controls[c] || {};
    if (on) h[k] = true; else delete h[k];
    if (!keys(h).length) delete L.hide.controls[c];
  }
  function compOpt(n, k, v) {
    var o = L.comp[n] = L.comp[n] || {};
    if (v === "" || v === undefined || v === false) delete o[k]; else o[k] = v;
    if (!keys(o).length) delete L.comp[n];
  }
  function pageOpt(k, v) { if (v === "" || v === undefined || v === false) delete L.page[k]; else L.page[k] = v; }
  function activePageObject() { return (L.structure && L.structure.pages || []).filter(function (p) { return p.id === activePageId; })[0] || (L.structure.pages || [])[0]; }
  function setPageBackground(v) {
    var pg = activePageObject(); if (!pg) return;
    pg.background = v || "";
    if (L.uciPageBackgrounds) { if (v) L.uciPageBackgrounds[pg.id] = v; else delete L.uciPageBackgrounds[pg.id]; }
    draw();
  }
  function ctlOpt(c, k, key, v) {
    var all = L.ctl[c] = L.ctl[c] || {}, o = all[k] = all[k] || {};
    if (v === "" || v === undefined || v === false) delete o[key]; else o[key] = v;
    if (!keys(o).length) delete all[k];
    if (!keys(all).length) delete L.ctl[c];
  }
  function ctlOptsOf(c, k) { return (L.ctl[c] && L.ctl[c][k]) || {}; }
  // Preserve each module's widget settings when its key changes while moving between widgets.
  function moveOptsKey(fc, fk, tc, tk) {
    if (fc === tc && fk === tk) return;
    var o = L.ctl[fc] && L.ctl[fc][fk];
    if (!o) return;
    (L.ctl[tc] = L.ctl[tc] || {})[tk] = o;
    delete L.ctl[fc][fk];
    if (!keys(L.ctl[fc]).length) delete L.ctl[fc];
  }
  function ctlData(c, k) { var cc = findComp(c); return (cc && cc.controls.filter(function (x) { return x.Name === k; })[0]) || { Name: k }; }
  // Layer name of a canvas widget: the control name shown after "Control:" in the right pane
  function layerName(n) {
    var card = L.widgets[n], o = L.comp[n] || {};
    if (!card) return o.title || n;
    if (o.uciLayer) return o.uciLayerName || o.title || n;
    if (o.view && o.view !== "off") return o.title || (o.view.toUpperCase() + " graph");
    var ks = [];
    card.modules.forEach(function (m) { m.controls.forEach(function (k) { ks.push(m.base + "::" + k); }); });
    if (ks.length) return ks[0] + (ks.length > 1 ? " +" + (ks.length - 1) : "");
    if (card.texts.length) return "Text: " + String(card.texts[0].text || "").slice(0, 18);
    if (card.images.length) return { video: "Video", line: "Line", nav: "Switcher" }[card.images[0].type] || "Image";
    return o.title || n;
  }
  function ttl(n) {
    var t = L.comp[n] && L.comp[n].title;
    if (L.widgets[n] && (!t || t === n)) return layerName(n);
    return t || n;
  }

  // Default module frame size by widget kind (shared with the operating page)
  function sizeFor(c, kd, ko) {
    var kind = c ? effKind(c, kd, ko || {}) : "readout";
    var lbl = kd ? (kd._labelName || kd.Name) : "";
    return G.defaultModSize ? G.defaultModSize(kind, ko || {}, lbl) : { w: 240, h: 72 };
  }
  function defSize(n, k) { return sizeFor(findComp(n), ctlData(n, k), ctlOptsOf(n, k)); }

  // Kinds whose frame width never grows with their text (long strings must not stretch the module)
  var TEXTISH = ["textbox", "readonly", "readout", "combobox", "listbox", "status", "led"];
  // Frame size that holds the module: the width stays at the default (text kinds never grow);
  // other kinds widen only when the widget overflows; the height is measured at that width
  function fitSize(n, k, row, curW) {
    var kind = effKind(findComp(n), ctlData(n, k), ctlOptsOf(n, k));
    var w = curW || defSize(n, k).w, nat = naturalSize(row, w);
    if (has(TEXTISH, kind) || nat.w <= w) return { w: w, h: nat.h };
    return { w: nat.w, h: naturalSize(row, nat.w).h };
  }
  // Reset every unlocked module frame to its default size, then fit it to the content
  function fitAllModules() {
    snapshot();
    var cnt = 0;
    compNames().filter(visible).forEach(function (n) {
      var card = L.widgets[n], c = findComp(n);
      if (!card || !c) return;
      ctlNames(c).filter(function (k) { return !ctlHidden(n, k); }).forEach(function (k) {
        if (isLockedMod(n, k)) return;
        var p = card.positions[k];
        if (p) { delete p.width; delete p.height; }
        queueGrow(n, k);
        cnt++;
      });
    });
    draw();
    toast("Fitted " + cnt + " module(s) to their default size.");
  }

  // Keep every free widget anchored at the top-left of its content, so modules can reach canvas 0,0.
  // Absolute positions never change; only the anchor and the relative offsets are rebased.
  function normalizeAnchors() {
    keys(L.widgets).forEach(function (id) {
      var o = L.comp[id] || {}, card = L.widgets[id], c = findComp(id);
      if (!c || (o.view && o.view !== "off")) return;
      var items = [];
      ctlNames(c).filter(function (k) { return !ctlHidden(id, k); }).forEach(function (k, i) {
        var p = card.positions[k] = card.positions[k] || {};
        if (p.x == null) p.x = 8;
        if (p.y == null) p.y = i * 68;
        items.push(p);
      });
      card.texts.forEach(function (t) { items.push(t); });
      card.images.forEach(function (im) { items.push(im); });
      if (!items.length) return;
      var mx = Infinity, my = Infinity;
      items.forEach(function (p) { mx = Math.min(mx, Number(p.x) || 0); my = Math.min(my, Number(p.y) || 0); });
      var ax = Number(o.x) || 0, ay = Number(o.y) || 0;
      var nax = Math.max(0, ax + mx), nay = Math.max(0, ay + my);
      if (!mx && !my) return;
      items.forEach(function (p) { p.x = (Number(p.x) || 0) - mx; p.y = (Number(p.y) || 0) - my; });
      compOpt(id, "x", nax);
      compOpt(id, "y", nay);
    });
  }

  // ---------- groups (widgets made of some controls of one Code Name) ----------
  function moveOpts(from, to, k) {   // per-control settings follow the control
    var o = L.ctl[from] && L.ctl[from][k];
    if (!o) return;
    (L.ctl[to] = L.ctl[to] || {})[k] = o;
    delete L.ctl[from][k];
    if (!keys(L.ctl[from]).length) delete L.ctl[from];
  }
  function newGid(base) { var i = 1; while (L.groups[base + "~g" + i]) i++; return base + "~g" + i; }
  // Forget the stored geometry of a removed widget in the other view, so a reused id never inherits it
  function purgeOther(id) {
    var other = viewMode === "mobile" ? stash : L.mobile;
    if (!other) return;
    ["comp", "pos", "texts", "images", "ctl"].forEach(function (k) { if (other[k]) delete other[k][id]; });
  }
  function dropGroup(gid) {   // remove the widget; its controls go back to their CodeName
    var g = L.groups[gid];
    if (!g) return;
    purgeOther(gid);
    g.controls.forEach(function (k) { moveOpts(gid, g.base, k); });
    delete L.groups[gid]; delete L.comp[gid]; delete L.ctl[gid];
    delete L.hide.components[gid]; delete L.hide.controls[gid]; delete L.order.controls[gid];
    L.order.components = L.order.components.filter(function (x) { return x !== gid; });
    if (sel && sel.c === gid) sel = null;
  }
  function leaveSource(src, ks) {   // controls leave a group card
    var g = L.groups[src.Name];
    if (!g) return;
    g.controls = g.controls.filter(function (k) { return !has(ks, k); });
    if (L.order.controls[src.Name]) L.order.controls[src.Name] = L.order.controls[src.Name].filter(function (k) { return !has(ks, k); });
    if (!g.controls.length) dropGroup(src.Name);
  }
  // Move controls into a new card; returns its id
  function toNewCard(srcName, ks) {
    var src = findComp(srcName);
    if (!src) return null;
    var gid = newGid(src.base), n = Number(gid.split("~g")[1]), order = compNames();
    L.groups[gid] = { base: src.base, controls: ks.slice() };
    ks.forEach(function (k) { moveOpts(srcName, gid, k); setCtlHidden(src.Name, k, false); });
    var so = L.comp[srcName] || {};
    L.comp[gid] = { title: src.base + " (" + n + ")", x: (Number(so.x) || 0) + 30, y: (Number(so.y) || 0) + 40 };   // next to the source module
    L.order.controls[gid] = ks.slice();
    order.splice(order.indexOf(srcName) + 1, 0, gid);
    L.order.components = order;
    leaveSource(src, ks);
    sel = { c: gid, ks: [] };
    return gid;
  }
  // Move controls to another card of the same CodeName (a group, or back to the original card)
  function toCard(srcName, ks, dstName) {
    var src = findComp(srcName), dst = findComp(dstName);
    if (!src || !dst || srcName === dstName || src.base !== dst.base) { toast("Controls can only move between widgets of the same Code Name."); return false; }
    ks.forEach(function (k) {
      moveOpts(srcName, dstName, k); setCtlHidden(srcName, k, false); setCtlHidden(dstName, k, false);
      if (dst.group) {
        var g = L.groups[dstName];
        if (!has(g.controls, k)) g.controls.push(k);
        var o = L.order.controls[dstName] = L.order.controls[dstName] || [];
        if (!has(o, k)) o.push(k);
      }
    });
    leaveSource(src, ks);
    return true;
  }
  function inOrder(c, ks) { var all = ctlNames(c); return ks.slice().sort(function (a, b) { return all.indexOf(a) - all.indexOf(b); }); }
  // Widget that currently shows a control of a real CodeName
  function holderOf(base, k) {
    var g = keys(L.groups).filter(function (id) { return L.groups[id].base === base && has(L.groups[id].controls, k); })[0];
    return g || base;
  }

  // ---------- widget kinds (same rules as app.js) ----------
  function ro(k) { return /^read(\s*only)?$/i.test(String((k && k.Direction) || "")); }
  function famOf(k) {
    var t = String((k && k.Type) || "");
    if (/status/i.test(t)) return "status";
    if (/status/i.test(k.Name || "") && ro(k) && typeof k.Value === "number" && k.Value >= 0 && k.Value <= 5 && k.Value === Math.floor(k.Value)) return "status";
    if (/bool|trigger/i.test(t)) return "bool";
    if (/text|string/i.test(t)) return "text";
    return "numeric";
  }
  // Auto detect: names that look like hold-to-act buttons (inc / dec / pan / tilt) become Momentary.
  // camelCase is split first ("ZoomInc" -> "zoom inc"), then the word start is matched in lower case.
  function isHoldName(name) {
    var n = String(name || "").replace(/([a-z0-9])([A-Z])/g, "$1 $2").toLowerCase();
    return /(^|[^a-z])(inc(?!lud|om)|dec(?!od|lar|ay)|pan(?!el)|tilt)/.test(n);
  }
  function baseKinds(fam) {
    var out = [];
    BY_FAMILY[fam].forEach(function (v) { var b = v.split(":")[0]; if (!has(out, b)) out.push(b); });
    return out;
  }
  function choicesOf(c, name, src) {
    var m = choices[src || c.base] && choices[src || c.base][name];
    return Array.isArray(m) ? m : [];
  }
  function autoKind(c, k) {
    var f = famOf(k);
    if (f === "status") return "status";
    if (f === "bool") { if (ro(k)) return "led"; if (isHoldName(k._labelName || k.Name)) return "momentary"; return /trigger/i.test(String(k.Type || "")) ? "trigger" : "toggle"; }
    var ch = choicesOf(c, k._labelName || k.Name, k._source);
    if (f === "text") return ch.length ? "combobox" : "textbox";
    if (ch.length > 1) return "combobox";
    if (typeof k.Position === "number") return ro(k) ? "meter" : "slider";
    return "number";
  }
  function effKind(c, k, o) {
    return (o.kind && has(baseKinds(famOf(k)), o.kind)) ? o.kind : autoKind(c, k);
  }
  function kindValue(o) { return o.kind ? (o.orient === "knob" && o.kind === "slider" ? "slider:knob" : o.orient === "vertical" && (o.kind === "slider" || o.kind === "meter") ? o.kind + ":v" : o.kind) : ""; }
  function applyKind(c, k, val) {
    queueGrow(c, k);
    var p = val.split(":");
    ctlOpt(c, k, "kind", p[0]);
    ctlOpt(c, k, "orient", p[1] === "v" ? "vertical" : p[1] === "knob" ? "knob" : "");
  }
  function widgetName(id) {
    if (id === "auto") return "Auto";
    return KIND_TXT[id] || id;
  }

  // Source Code Name for a graph of a widget without modules: first real Code Name that fits the view, else one named like it
  function defaultGraphSrc(n, view) {
    if (!L.widgets[n] || !view || view === "off" || (L.comp[n] || {}).graphSrc || (L.widgets[n].modules || []).length) return;
    var hit = real.filter(function (c) { return autoGraphView(c) === view; })[0] ||
      real.filter(function (c) { return c.Name.toLowerCase().indexOf(view) >= 0; })[0];
    if (hit) compOpt(n, "graphSrc", hit.Name);
  }
  // Apply a library widget to a widget (graph views) or to controls. ks empty = all visible controls of the widget.
  function applyWidget(id, n, ks) {
    var c = findComp(n);
    if (!c) return false;
    snapshot();
    if (id.indexOf("view:") === 0) {
      compOpt(n, "view", id.slice(5));
      defaultGraphSrc(n, id.slice(5));
      if (L.widgets[n] && id.slice(5) && id.slice(5) !== "off" && !(L.comp[n] || {}).graphSrc && L.widgets[n].modules[0]) compOpt(n, "graphSrc", L.widgets[n].modules[0].base);
      toast(id.slice(5) ? "Graph view set on " + ttl(n) : "Graph view cleared on " + ttl(n));
      draw();
      return true;
    }
    var list = ks && ks.length ? ks : ctlNames(c).filter(function (k) { return !ctlHidden(n, k); });
    var ok = 0, skip = 0;
    list.forEach(function (k) {
      if (id === "auto") { ctlOpt(n, k, "kind", ""); ctlOpt(n, k, "orient", ""); ok++; }
      else if (has(BY_FAMILY[famOf(ctlData(n, k))], id)) { applyKind(n, k, id); ok++; }
      else skip++;
    });
    if (!ok) { histByMode[viewMode].pop(); toast(widgetName(id) + " does not fit these controls."); return false; }
    toast(widgetName(id) + ": " + ok + " control(s) changed" + (skip ? ", " + skip + " skipped (type does not fit)." : "."));
    draw();
    return true;
  }
  function applyToSelection(id) {
    if (!sel) { toast("Select a widget or controls first, or drag the widget onto one."); return; }
    applyWidget(id, sel.c, sel.ks);
  }

  // ---------- estimated module height and first placement ----------
  function estH(c) {
    var o = L.comp[c.Name] || {}, w = Number(o.width) || DEF_W;
    var cols = Math.max(1, Math.min(Number(o.columns) || 20, Math.floor((w - 20) / (MIN_COL + 20))));
    var n = c.controls.filter(function (k) { return !ctlHidden(c.Name, k.Name); }).length;
    var rowH = cols > 1 ? 74 : 52;   // stacked rows are taller
    return 76 + (o.view ? (Number(o.viewH) || 240) + 14 : 0) + Math.ceil(n / cols) * rowH;
  }
  var pendingPack = [];   // auto-placed widgets to repack with measured heights
  // Repack auto-placed widgets using the real heights on screen
  function repackPending() {
    var names = pendingPack.filter(function (n) { return !!findComp(n) && !!tileOf(n); });
    pendingPack = [];
    if (!names.length) return false;
    var cw = canvasW(), colW = DEF_W + 20, nc = Math.max(1, Math.floor((cw - 20) / colW)), base = 20, ys = [], i;
    compNames().filter(visible).forEach(function (n) {
      var o = L.comp[n] || {}, t = tileOf(n);
      if (has(names, n) || !t || o.x === undefined || o.y === undefined) return;
      base = Math.max(base, (Number(o.y) || 0) + t.offsetHeight + 20);
    });
    for (i = 0; i < nc; i++) ys.push(base);
    names.forEach(function (n) {
      var col = ys.indexOf(Math.min.apply(null, ys));
      compOpt(n, "x", 20 + col * colW);
      compOpt(n, "y", ys[col]);
      ys[col] += tileOf(n).offsetHeight + 20;
    });
    return true;
  }
  // Footprint (width and height) of what a Code Name occupies on the canvas.
  // A plain Code Name becomes a graph plus a flow of modules, so this mirrors placeModuleOnCanvas().
  function footprint(n) {
    var c = findComp(n), o = L.comp[n] || {};
    if (!c) return { w: DEF_W, h: 120 };
    // Existing canvas widgets and custom widgets keep their saved size
    if (c.custom || L.widgets[n]) {
      var gw = Number(o.width) || (o.view && o.view !== "off" ? 480 : DEF_W);
      return { w: gw, h: Number(o.height) || estH(c) };
    }
    var ks = ctlNames(c).filter(function (k) { return !ctlHidden(n, k); });
    var view = o.view === "off" ? "" : (o.view || autoGraphView(c));
    var nw = Number(o.width) || 480, graphH = view ? (Number(o.viewH) || 240) : 0;
    var totalW = nw, totalH = graphH;
    if (ks.length && !(view && o.hideCtls)) {
      var fx = 0, fy = 0, fh = 0;
      ks.forEach(function (k) {
        var kd = c.controls.filter(function (z) { return z.Name === k; })[0] || { Name: k };
        var ko = L.ctl[n] && L.ctl[n][k];
        var sz = sizeFor(c, kd, ko || {});
        if (fx > 0 && fx + sz.w > nw) { fx = 0; fy += fh + 8; fh = 0; }   // wrap like the module flow
        fx += sz.w + 8; fh = Math.max(fh, sz.h); totalW = Math.max(totalW, fx - 8);
      });
      totalH += (view ? 16 : 0) + fy + fh;
    }
    return { w: totalW, h: Math.max(totalH, 60) };
  }
  // Widgets without a saved position are packed in rows below the positioned ones.
  // Each block uses its real width and height, so a wide graph never overlaps its neighbours.
  function autoPlace() {
    var cw = canvasW(), GAP = 20, base = GAP, todo = [];
    compNames().filter(visible).forEach(function (n) {
      var o = L.comp[n] || {};
      if (o.x === undefined || o.y === undefined) todo.push(n);
      else base = Math.max(base, (Number(o.y) || 0) + footprint(n).h + GAP);
    });
    var x = GAP, y = base, rowH = 0;
    todo.forEach(function (n) {
      pendingPack.push(n);
      var fp = footprint(n);
      if (x > GAP && x + fp.w > cw - GAP) { x = GAP; y += rowH + GAP; rowH = 0; }   // start a new row
      compOpt(n, "x", x);
      compOpt(n, "y", y);
      x += fp.w + GAP;
      rowH = Math.max(rowH, fp.h);
    });
  }

  // ---------- form fields ----------
  function textarea(value, onChange) {
    var a = el("textarea"); a.value = value || ""; a.rows = 3; var started = false;
    a.setAttribute("autocomplete", "off");
    a.setAttribute("spellcheck", "false");
    a.onfocus = function () { if (!started) { snapshot(); started = true; } };
    a.onpointerdown = function (e) { e.stopPropagation(); };
    a.onkeydown = function (e) { e.stopPropagation(); };
    a.oninput = function (e) {
      e.stopPropagation();
      if (!started) { snapshot(); started = true; }
      onChange(a.value);
      updateBar();
    };
    a.onchange = function () { onChange(a.value); updateBar(); };
    a.onblur = function () { started = false; };
    return a;
  }
  function fld(label, input) { var w = el("label", "qb-f"); w.appendChild(el("span", null, label)); w.appendChild(input); return w; }
  function selectOf(pairs, cur, fn) {
    var s = el("select");
    pairs.forEach(function (p) { var o = el("option", null, p[1]); o.value = p[0]; s.appendChild(o); });
    s.value = cur || "";
    s.onchange = function () { snapshot(); fn(s.value); draw(); };
    return s;
  }
  function pairsOf(vals, blank) {
    return vals.map(function (v) { return [v, v === "" ? (blank || "(default)") : v.charAt(0).toUpperCase() + v.slice(1)]; });
  }
  function text(cur, fn, ph) {
    var i = el("input"); i.type = "text"; i.value = cur || ""; if (ph) i.placeholder = ph;
    i.onchange = function () { snapshot(); fn(i.value); draw(); };
    return i;
  }
  function num(cur, min, max, fn, ph, isFloat) {
    var i = el("input"); i.type = "number"; i.min = min; i.max = max; i.step = isFloat ? "any" : "1";
    i.value = cur !== undefined && cur !== null ? cur : "";
    if (ph) i.placeholder = ph;
    i.onchange = function () {
      snapshot();
      var v = i.value === "" ? "" : Math.max(min, Math.min(max, isFloat ? +i.value : Math.round(+i.value)));
      fn(v);
      draw();
    };
    return i;
  }
  function color(cur, fn, dflt) {
    var w = el("div", "qb-color"), sw = el("input", "qb-csw"), hx = el("input", "qb-hex"), al = el("input", "qb-alpha");
    var pc = el("span", "qb-apct"), b = el("button", null, "Default");
    function parse(v) {
      var m = /^#([0-9a-f]{6})([0-9a-f]{2})?$/i.exec(v || "");
      return m ? { rgb: "#" + m[1].toLowerCase(), a: m[2] ? Math.round(parseInt(m[2], 16) / 255 * 100) : 100 } : null;
    }
    function compose(rgb, a) {
      if (a >= 100) return rgb;
      var h = Math.round(a / 100 * 255).toString(16);
      return rgb + (h.length < 2 ? "0" + h : h);
    }
    function norm(t) {   // accepts rgb, rgba, rrggbb, rrggbbaa with or without "#"
      t = String(t).trim().replace(/^#/, "");
      if (/^[0-9a-f]{3,4}$/i.test(t)) t = t.split("").map(function (c) { return c + c; }).join("");
      return /^[0-9a-f]{6}([0-9a-f]{2})?$/i.test(t) ? "#" + t.toLowerCase() : null;
    }
    var p = parse(cur) || parse(dflt) || { rgb: "#2d6cdf", a: 100 };
    if (!cur) p.a = 100;
    sw.type = "color"; hx.type = "text"; hx.spellcheck = false; hx.maxLength = 9; hx.placeholder = "#rrggbbaa";
    al.type = "range"; al.min = 0; al.max = 100; al.step = 1; al.title = "Alpha (opacity)";
    b.type = "button";
    function paint() {
      var full = compose(p.rgb, p.a);
      w.style.setProperty("--c", p.rgb);
      w.style.setProperty("--cur", full);
      sw.value = p.rgb; hx.value = cur || p.a < 100 ? full : (parse(dflt) ? parse(dflt).rgb : full);
      al.value = p.a; pc.textContent = p.a + "%";
    }
    function commit() { snapshot(); fn(compose(p.rgb, p.a)); draw(); }
    if (!cur) w.classList.add("isdef");
    sw.oninput = function () { p.rgb = sw.value; paint(); };       // live: only this field
    sw.onchange = commit;
    al.oninput = function () { p.a = +al.value; paint(); };
    al.onchange = commit;
    hx.onchange = function () {
      var n = norm(hx.value), q = n && parse(n);
      if (!q) { paint(); return; }
      p = q; paint(); commit();
    };
    b.onclick = function () { snapshot(); fn(""); draw(); };
    paint();
    w.appendChild(sw); w.appendChild(hx); w.appendChild(al); w.appendChild(pc); w.appendChild(b);
    return w;
  }
  function chk(label, cur, fn) {
    var w = el("label", "qb-ck"), i = el("input");
    i.type = "checkbox"; i.checked = !!cur;
    i.onchange = function () { snapshot(); fn(i.checked); draw(); };
    w.appendChild(i); w.appendChild(el("span", null, label));
    return w;
  }
  function btnRow(items) {
    var r = el("div", "qb-brow");
    items.forEach(function (it) {
      var b = el("button", it.on ? "on" : "", it.t);
      b.type = "button"; b.title = it.title || it.t; b.disabled = !!it.off;
      b.onclick = function () { snapshot(); it.fn(); draw(); };
      r.appendChild(b);
    });
    return r;
  }
  function section(pane, id, title) {
    var d = el("details", "qb-sec"), body = el("div");
    d.dataset.id = id;
    d.open = (id in openSec) ? openSec[id] : has(DEF_OPEN, id);
    d.ontoggle = function () { if (!propQ) openSec[id] = d.open; };   // a filter opens sections temporarily
    d.appendChild(el("summary", null, title));
    d.appendChild(body);
    pane.appendChild(d);
    return body;
  }
  var LP = [["", "(default)"], ["left", "Left"], ["top", "Above"], ["right", "Right"], ["bottom", "Below"]];
  var HP = [["", "(inherit)"], ["left", "Left"], ["center", "Center"], ["right", "Right"]];
  var VP = [["", "(inherit)"], ["top", "Top"], ["center", "Center"], ["bottom", "Bottom"]];
  var FONT_CH = [["", "(default)"], ["sans", "Sans-serif"], ["gothic", "Japanese Gothic"], ["mincho", "Japanese Mincho"], ["rounded", "Rounded"], ["serif", "Serif"], ["mono", "Monospace"]];
  // Font field: free text + datalist; installed fonts can be loaded with the Local Font Access API (Chrome / Edge, HTTPS or localhost)
  var localFonts = [], BASE_FONTS = ["Yu Gothic", "Meiryo", "Yu Mincho", "MS Gothic", "Hiragino Sans", "Noto Sans JP", "Arial", "Segoe UI", "Consolas", "Times New Roman"];
  function fontInput(cur, fn) {
    var w = el("div"), i = el("input"), dl = el("datalist"), id = "qb-fl-" + Math.random().toString(36).slice(2);
    function fill() { dl.replaceChildren(); BASE_FONTS.concat(localFonts).forEach(function (f) { var o = el("option"); o.value = f; dl.appendChild(o); }); }
    i.type = "text"; i.value = cur || ""; i.placeholder = "(default)"; i.setAttribute("list", id); dl.id = id; fill();
    i.onchange = function () { snapshot(); fn(i.value.trim()); draw(); };
    w.appendChild(i); w.appendChild(dl);
    if (window.queryLocalFonts && !localFonts.length) {
      var btn = el("button", null, "Load installed fonts"); btn.type = "button";
      btn.onclick = async function (e) {
        e.preventDefault();
        try {
          var l = await window.queryLocalFonts(), seen = {};
          l.forEach(function (f) { if (!seen[f.family]) { seen[f.family] = 1; localFonts.push(f.family); } });
          localFonts.sort(); fill(); btn.remove(); toast(localFonts.length + " fonts loaded.");
        } catch (err) { toast("Font access failed: " + err.message); }
      };
      w.appendChild(btn);
    } else if (!window.queryLocalFonts) w.appendChild(el("p", "qb-hint", "Type an installed font name (the font list needs Chrome/Edge on HTTPS or localhost). Viewers need the font installed."));
    return w;
  }
  function setOrDel(o, k, v) { if (v === "" || v === false || v === undefined) delete o[k]; else o[k] = v; }

  // Same rules as detectGraphView in app.js, including the CodeName fallback
  function autoGraphView(c) {
    if (!c) return "";
    var names = Array.isArray(c.controls) ? c.controls.map(function (x) { return String(x.Name || x.name || ""); }) : [];
    function count(rx) { return names.filter(function (n) { return rx.test(n); }).length; }
    var fq = count(/^freq(uency)?[._ -]?\d+$/i), gn = count(/^gain[._ -]?\d+$/i);
    var cn = String(c.Name || c.name || "");
    if (count(/rta|spectrum|fft|magnitude/i) && count(/freq/i)) return "rta";
    if (count(/^\d+(\.\d+)?\s*k?hz[._ -]?gain$/i) >= 8 || (gn >= 8 && !fq)) return "geq";
    if (fq >= 2 && gn >= 2) return "peq";
    if (/(^|[^a-z])(rta|spectrum|analy[sz]er)/i.test(cn) || /^rta/i.test(cn)) return "rta";
    if (/geq/i.test(cn) && count(/gain/i) >= 3) return "geq";
    if (/peq/i.test(cn) && count(/gain/i) >= 1 && count(/freq/i) >= 1) return "peq";
    return "";
  }

  // ---------- selection ----------
  function isSel(n, k) {
    return selectedModules.some(function (m) { return m.c === n && m.k === k; }) || (!!sel && sel.c === n && has(sel.ks, k));
  }
  // Widgets that act as the current card selection (multi-selection, or the single selected card)
  function baseWidgets() {
    if (selectedWidgets.length) return selectedWidgets.slice();
    return sel && !sel.ks.length && findComp(sel.c) ? [sel.c] : [];
  }
  // True while several widgets are selected as a group
  function multiWidgets() {
    return selectedWidgets.length > 1 && !!sel && has(selectedWidgets, sel.c) && !sel.ks.length && !selectedImage;
  }
  function markSel() {
    if (!root) return;
    root.querySelectorAll(".qb-tile").forEach(function (t) { t.classList.toggle("sel", selectedWidgets.indexOf(t.dataset.n) >= 0 || (!!sel && sel.c === t.dataset.n && !sel.ks.length) || isExtraSel("graph", t.dataset.n)); });
    root.querySelectorAll(".qb-m[data-n][data-k]").forEach(function (r) { r.classList.toggle("sel", isSel(r.dataset.n, r.dataset.k)); });
    root.querySelectorAll(".qb-image").forEach(function (im) {
      im.classList.toggle("sel", (!!selectedImage && im.dataset.card === selectedImage.c && im.dataset.imageId === selectedImage.id) || isExtraSel("img", im.dataset.card, im.dataset.imageId));
    });
    root.querySelectorAll(".qb-free-text").forEach(function (tx) {
      var active = isExtraSel("text", tx.dataset.card, tx.dataset.textId);
      tx.classList.toggle("sel", active);
      var handle = tx.querySelector(".qb-uci-resize");
      if (handle) handle.style.display = active ? "block" : "none";
    });
    syncTreeHighlight();
  }
  function syncTreeHighlight() {
    if (!root) return;
    var widgetId = selectedWidgets[0] || (sel && sel.c) || (selectedModules[0] && selectedModules[0].c) || (selExtra[0] && selExtra[0].c) || (selectedImage && selectedImage.c);
    var left = root.querySelector(".qb-left"), expanded = false;
    if (widgetId && L.widgets[widgetId]) {
      var asg = assignmentOf(widgetId), pg = L.structure.pages.filter(function(p){return p.id===asg.pageId;})[0], vw = pg && pg.views.filter(function(v){return v.id===asg.viewId;})[0];
      if (pg && structOpen[pg.id] === false) { structOpen[pg.id] = true; expanded = true; }
      if (vw && structOpen[vw.id] === false) { structOpen[vw.id] = true; expanded = true; }
      if (structOpen[widgetId] === false) { structOpen[widgetId] = true; expanded = true; }
      if (expanded && left) { var y = left.scrollTop; left.replaceChildren(); drawLeft(left); left.scrollTop = y; }
    }
    if (!left) return;
    left.querySelectorAll(".qb-tree-object-row[data-widget]").forEach(function (row) {
      var w = row.dataset.widget, type = row.dataset.objectType, key = row.dataset.objectKey, active = false;
      if (type === "control") active = isSel(w, key);
      else if (type === "text") active = isExtraSel("text", w, key);
      else if (type === "image") active = (!!selectedImage && selectedImage.c === w && selectedImage.id === key) || isExtraSel("img", w, key);
      row.classList.toggle("selected", active);
      if (active && row.scrollIntoView) row.scrollIntoView({ block:"nearest" });
    });
    left.querySelectorAll(".qb-tree-object[data-widget][data-object-type=parent]").forEach(function(row){
      var w=row.dataset.widget, active=(!!sel&&sel.c===w)||selectedModules.some(function(x){return x.c===w;})||selExtra.some(function(x){return x.c===w;})||(!!selectedImage&&selectedImage.c===w)||selectedWidgets.indexOf(w)>=0;
      row.classList.toggle("selected",active);
    });
  }
  function setSel(s) {
    sel = s;
    selectedImage = null;
    selectedWidgets = []; selExtra = [];
    selectedModules = s && Array.isArray(s.ks) ? s.ks.map(function (k) { return { c: s.c, k: k }; }) : [];
    markSel();
    var r = root && root.querySelector(".qb-right");
    if (r) { var y = r.scrollTop; drawRight(r); r.scrollTop = y; }
  }

  // ---------- drop marks ----------
  function clearMarks() {
    if (!root) return;
    root.querySelectorAll("[data-drop]").forEach(function (e) { delete e.dataset.drop; delete e.dataset.axis; });
  }
  function markDrop(e, before, axis) { clearMarks(); e.dataset.drop = before ? "before" : "after"; e.dataset.axis = axis; }
  function firstHalf(ev, node, axis) {
    var r = node.getBoundingClientRect();
    return axis === "x" ? ev.clientX < r.left + r.width / 2 : ev.clientY < r.top + r.height / 2;
  }

  // ---------- left pane: library ----------
  function drawLeft(pane) {
    pane.appendChild(el("div", "qb-ph", "Library"));
    var s1 = el("div", "qb-sc");
    s1.appendChild(el("h3", null, "Modules"));
    s1.appendChild(el("p", "qb-hint", "Drag Code Name modules or individual controls directly onto the canvas. Position each module freely."));
    var search = el("input", "qb-search");
    search.type = "search"; search.placeholder = "Search Code Names and controls..."; search.value = leftQ;
    s1.appendChild(search);
    var list = el("div");
    real.forEach(function (c) {
      var vc = findComp(c.Name), on = visible(c.Name);
      var all = (c.controls || []).map(function (k) { return k.Name; }).sort();
      var hid = all.filter(function (k) { return ctlHidden(holderOf(c.Name, k), k); }).length;
      var item = el("div", "qb-lib" + (on ? "" : " off"));
      item.dataset.search = (c.Name + " " + all.join(" ")).toLowerCase();
      item.draggable = true;
      var tg = el("span", "qb-li", leftOpen[c.Name] ? "\u25BE" : "\u25B8");
      tg.title = "Show the controls of this Code Name";
      tg.onclick = function (e) { e.stopPropagation(); leftOpen[c.Name] = !leftOpen[c.Name]; draw(); };
      var nm = el("div"); nm.appendChild(el("b", null, c.Name));
      nm.appendChild(el("div", "small", all.length + " controls" + (on ? "" : " \u00B7 not on canvas") + (hid ? " \u00B7 " + hid + " hidden" : "")));
      item.appendChild(tg); item.appendChild(nm);
      item.ondragstart = function (e) { dragging = { t: "comp", n: c.Name }; e.dataTransfer.setData("text/plain", c.Name); };
      item.onclick = function () { if (on && vc) setSel({ c: c.Name, ks: [] }); };
      list.appendChild(item);
      if (leftOpen[c.Name]) {
        var sub = el("div", "qb-sub");
        sub.dataset.search = item.dataset.search;
        all.forEach(function (k) {
          var h = holderOf(c.Name, k), isH = ctlHidden(h, k);
          var ch = el("span", "qb-chip" + (isH ? " off" : "") + (h !== c.Name ? " grp" : ""), (ctlOptsOf(h, k).label || k));
          ch.draggable = true;
          ch.title = isH ? "Hidden control: drag to the canvas" : (h !== c.Name ? "In module " + ttl(h) : "Drag to the canvas as an independent module");
          ch.ondragstart = function (e) { e.stopPropagation(); dragging = { t: "ctl", n: h, ks: [k] }; e.dataTransfer.setData("text/plain", k); };
          sub.appendChild(ch);
        });
        list.appendChild(sub);
      }
    });
    if (!real.length) list.appendChild(el("p", "qb-hint", "No Code Names available. Set the Code Name control of the Text Controller."));
    s1.appendChild(list);
    search.oninput = function () {
      leftQ = search.value.trim().toLowerCase();
      list.querySelectorAll("[data-search]").forEach(function (n) { n.hidden = !!leftQ && n.dataset.search.indexOf(leftQ) < 0; });
    };
    if (leftQ) search.oninput();
    pane.appendChild(s1);

    var s2 = el("div", "qb-sc");
    s2.appendChild(el("h3", null, "Canvas elements"));
    var textItem = el("div", "qb-lib", "＋  Text Box"); textItem.draggable = true;
    textItem.ondragstart = function (e) { dragging = { t: "text" }; e.dataTransfer.setData("text/plain", "text"); };
    textItem.onclick = function () {
      var id;
      if (!sel || !L.widgets[sel.c]) {
        snapshot(); id = newWidget(30, 30);
        L.comp[id].width = 240; L.comp[id].height = 64;
      } else { snapshot(); id = sel.c; }
      addTextBox(id); sel = { c: id, ks: [] }; draw();
      setTimeout(function () { var a = root && root.querySelector(".qb-right textarea"); if (a) { a.focus(); a.select(); } }, 0);
    };
    s2.appendChild(textItem);
    var imageItem = el("div", "qb-lib", "＋  Image");
    imageItem.title = "Click to choose an image (including SVG), or drag onto the canvas";
    imageItem.draggable = true;
    imageItem.ondragstart = function (e) { dragging = { t: "image" }; e.dataTransfer.setData("text/plain", "image"); };
    // Clicking the Image library item must open the file picker directly.
    // SVG is accepted by imageInput and uploaded as a normal vector asset.
    imageItem.onclick = function () {
      // Open the native picker in the same user gesture, before rebuilding the DOM.
      dropNewItem({ t: "image" }, 30, 30, true);
      if (selectedImage) chooseImageFor(selectedImage.c, selectedImage.id);
      draw();
    };
    s2.appendChild(imageItem);
    var videoItem = el("div", "qb-lib", "＋  Video Box");
    videoItem.title = "Drag onto the canvas, like an image. Then double-click the frame to enter the camera / stream URL";
    videoItem.onclick = function () { dropNewItem({ t: "video" }, 30, 30); };
    videoItem.draggable = true;
    videoItem.ondragstart = function (e) { dragging = { t: "video" }; e.dataTransfer.setData("text/plain", "video"); };
    s2.appendChild(videoItem);
    var lineItem = el("div", "qb-lib", "\uFF0B  Line");
    lineItem.title = "Drag onto the canvas. Solid, dashed, dotted or wave; color and thickness in Properties";
    lineItem.draggable = true;
    lineItem.ondragstart = function (e) { dragging = { t: "line" }; e.dataTransfer.setData("text/plain", "line"); };
    lineItem.onclick = function () { dropNewItem({ t: "line" }, 30, 30); };
    s2.appendChild(lineItem);
    [["page", "\uFF0B  Page switcher"], ["view", "\uFF0B  Layer switcher"]].forEach(function (k) {
      var it = el("div", "qb-lib", k[1]);
      it.title = "A button list that switches the " + k[0] + " in the running page. Horizontal or vertical in Properties";
      it.draggable = true;
      it.ondragstart = function (e) { dragging = { t: "nav", kind: k[0] }; e.dataTransfer.setData("text/plain", "nav"); };
      it.onclick = function () { dropNewItem({ t: "nav", kind: k[0] }, 30, 30); };
      s2.appendChild(it);
    });
    function camLib(label, cam, tip) {   // a Q-SYS camera frame: cam = Code Name ("" = choose afterwards)
      var it = el("div", "qb-lib", label);
      it.title = tip; it.draggable = true;
      it.onclick = function () { dropNewItem({ t: "video", cam: cam }, 30, 30); };
      it.ondragstart = function (e) { dragging = { t: "video", cam: cam }; e.dataTransfer.setData("text/plain", "video"); };
      s2.appendChild(it);
    }
    camLib("\uFF0B  Q-SYS camera", "", "Camera or USB Video Bridge component (jpeg.data, about 1 frame per second). Double-click the frame to enter its Code Name");
    real.filter(function (c) { return (c.controls || []).some(function (x) { return (x.Name || x.name) === "jpeg.data"; }); }).forEach(function (c) {
      camLib("\uFF0B  Camera: " + c.Name, c.Name, "Show the picture of " + c.Name);
    });
    s2.appendChild(el("p", "qb-hint", "Video is placed like an image. The type (WebRTC WHEP, HLS, MJPEG, MP4 / WebM) is detected from the URL. Q-SYS cameras (Camera / USB Video Bridge) show a 1 frame per second preview straight from QRWC. RTSP cameras need a relay such as go2rtc or MediaMTX."));
    var graphHead = el("h3", null, "Graphs");
    s2.appendChild(graphHead);
    s2.appendChild(el("p", "qb-hint", "Drag a graph onto the canvas. Select it to change its type and source in Properties."));
    [["peq", "＋  PEQ graph"], ["geq", "＋  GEQ graph"], ["rta", "＋  RTA graph"]].forEach(function (g) {
      var item = el("div", "qb-lib", g[1]);
      item.draggable = true;
      item.ondragstart = function (e) { dragging = { t: "graph", view: g[0] }; e.dataTransfer.setData("text/plain", "graph"); };
      item.onclick = function () { toast("Drag the graph onto the canvas."); };
      s2.appendChild(item);
    });
    pane.appendChild(s2);
    drawStructure(pane);
    drawTemplates(pane);

    // Dropping controls on the library hides them (or returns them to their CodeName)
    pane.ondragover = function (e) { if (dragging && dragging.t === "ctl") e.preventDefault(); };
    pane.ondrop = function (e) {
      if (!dragging || dragging.t !== "ctl") return;
      e.preventDefault();
      var d = dragging, src = findComp(d.n);
      dragging = null; clearMarks();
      if (!src) return;
      snapshot();
      if (src.group) toCard(src.Name, d.ks, src.base);
      else d.ks.forEach(function (k) { setCtlHidden(src.Name, k, true); });
      sel = null;
      draw();
    };
  }
  // ---------- custom widgets ----------
  function newWidget(x, y) {
    var i = 1, id;
    do { id = "Widget " + i++; } while (L.widgets[id] || realOf(id) || L.groups[id]);
    L.widgets[id] = { modules: [], texts: [], images: [], positions: {} };
    L.comp[id] = { title: id, hideTitle: true, noFrame: true, noCollapse: true, x: x == null ? 30 : x, y: y == null ? 30 : y, width: 360, height: 260 };
    L.structure.assignments[id] = { pageId: activePageId || L.structure.pages[0].id, viewId: activeViewId || L.structure.pages[0].views[0].id, overlayId: activeOverlayId || "" };
    L.order.components.push(id); selectedWidgets = []; sel = { c: id, ks: [] };
    return id;
  }
  function addModuleToWidget(id, base, names) {
    var card = L.widgets[id], source = realOf(base); if (!card || !source) return;
    var mod = card.modules.filter(function (m) { return m.base === base; })[0];
    if (!mod) { mod = { base: base, controls: [] }; card.modules.push(mod); }
    var list = names || source.controls.filter(function (c) { return !inGroup(base, c.Name); }).map(function (c) { return c.Name; });
    list.forEach(function (k) { if (!has(mod.controls, k)) mod.controls.push(k); });
    if (source.controls.every(function (c) { return inGroup(base, c.Name); })) L.hide.components[base] = true;
  }
  function deleteCanvasWidget(id) {
    var card = L.widgets[id]; if (!card) return;
    purgeOther(id);
    // The source CodeName widgets keep their hidden state (they do not come back by themselves)
    delete L.widgets[id]; delete L.comp[id]; delete L.ctl[id];
    if (L.structure && L.structure.assignments) delete L.structure.assignments[id];
    delete L.hide.components[id]; delete L.hide.controls[id]; delete L.order.controls[id];
    L.order.components = L.order.components.filter(function (v) { return v !== id; });
  }
  function removeModuleControls(id, base, names) {
    var card = L.widgets[id]; if (!card) return;
    card.modules.forEach(function (m) { if (m.base === base) m.controls = m.controls.filter(function (k) { return !has(names, k); }); });
    card.modules = card.modules.filter(function (m) { return m.controls.length; });
    names.forEach(function (k) { delete card.positions[base + "::" + k]; });
  }
  // Delete modules from free widgets (the controls go back to their CodeName)
  function deleteModules(entries) {
    var done = 0, last = null;
    entries.forEach(function (m) {
      var card = L.widgets[m.c], at = String(m.k).indexOf("::");
      if (!card || at < 0 || isLockedMod(m.c, m.k)) return;
      removeModuleControls(m.c, m.k.slice(0, at), [m.k.slice(at + 2)]);
      delete card.positions[m.k];
      if (L.ctl[m.c]) { delete L.ctl[m.c][m.k]; if (!keys(L.ctl[m.c]).length) delete L.ctl[m.c]; }
      if (L.order.controls[m.c]) L.order.controls[m.c] = L.order.controls[m.c].filter(function (x) { return x !== m.k; });
      last = m.c; done++;
    });
    selectedModules = []; selExtra = []; selectedImage = null;
    if (last) sel = { c: last, ks: [] };
    return done;
  }
  function moveControlsToNewWidget(srcName, ks) {
    var src = findComp(srcName), id = newWidget((Number((L.comp[srcName] || {}).x) || 0) + 30, (Number((L.comp[srcName] || {}).y) || 0) + 40);
    var byBase = {};
    ks.forEach(function (key) {
      var item = ctlData(srcName, key), base = item._source || (src && src.base) || srcName;
      var name = item._labelName || key;
      (byBase[base] = byBase[base] || []).push(name);
    });
    ks.forEach(function (key) {
      var item = ctlData(srcName, key), base = item._source || (src && src.base) || srcName, name = item._labelName || key;
      var oldPos = L.widgets[srcName] && L.widgets[srcName].positions[key] ? clone(L.widgets[srcName].positions[key]) : null; if (oldPos) delete oldPos.grp;
      moveOptsKey(srcName, key, id, base + "::" + name);
      if (oldPos) L.widgets[id].positions[base + "::" + name] = oldPos;
    });
    keys(byBase).forEach(function (base) {
      addModuleToWidget(id, base, byBase[base]);
      if (L.widgets[srcName]) {
        removeModuleControls(srcName, base, byBase[base]);
      } else if (src && src.group) {
        leaveSource(src, byBase[base]);
        byBase[base].forEach(function (name) { setCtlHidden(base, name, true); });
      } else {
        byBase[base].forEach(function (name) { setCtlHidden(base, name, true); });
      }
    });
    sel = { c: id, ks: [] };
  }
  function addTextBox(id) {
    var card = L.widgets[id]; if (!card) return;
    var n = card.texts.length + 1;
    card.texts.push({ id: id + "-text-" + n, text: "Text", x: 0, y: 0, width: 220, height: 48 });
    sel = { c: id, ks: [] }; selectedModules = []; selExtra = []; selectedImage = null;
  }
  function addImageToCard(id, src, width, height) {
    var card = L.widgets[id]; if (!card) return;
    var im = { id: id + "-image-" + (Date.now()), src: src, x: 16, y: 16, width: width || 240, height: height || 160, fit: "contain" };
    card.images.push(im);
    sel = { c: id, ks: [] }; selectedModules = []; selExtra = []; selectedImage = { c: id, id: im.id };
  }
  // A new graph or image dropped from the library: it is created at the drop position
  function dropNewItem(d, px, py, deferDraw) {
    snapshot();
    var id = null;
    if (d.t === "graph") id = addGraphWidget(d.view, px, py);
    else if (d.t === "video") {
      id = newWidget(px, py);
      L.comp[id].width = 480; L.comp[id].height = 270;
      var vim = addVideoToCard(id, "", 0, 0);   // empty frame: the URL is entered afterwards
      if (vim && d.cam != null) { vim.streamType = "qsys"; vim.src = d.cam; vim.width = 480; vim.height = 270; }
    }
    else if (d.t === "image") {
      id = newWidget(px, py);
      L.comp[id].width = 240; L.comp[id].height = 160;
      addImageToCard(id, "", 240, 160);   // empty frame: the file is chosen afterwards
      var im0 = L.widgets[id].images[L.widgets[id].images.length - 1];
      im0.x = 0; im0.y = 0;
    }
    else if (d.t === "line") {
      id = newWidget(px, py);
      L.comp[id].width = 240; L.comp[id].height = 32;
      addFxToCard(id, { type: "line", lineStyle: "solid", lineDir: "h", lineWidth: 4, lineColor: "#4fb3e8" }, 240, 32);
    }
    else if (d.t === "nav") {
      id = newWidget(px, py);
      L.comp[id].width = 360; L.comp[id].height = 44;
      var navIm = addFxToCard(id, { type: "nav", navKind: d.kind || "page", navOrient: "h", navSize: 16 }, 360, 44);
      assignGlobal(id);   // a switcher is useful on every page: show it everywhere by default
    }
    if (!id) { histByMode[viewMode].pop(); return; }
    if (!deferDraw) draw();
    if (!deferDraw) toast(d.t === "line" ? "Line added. Change style, color and thickness in Properties." : d.t === "nav" ? "Switcher added (shown on every page). Resize it or change its direction in Properties." : d.t === "graph" ? d.view.toUpperCase() + " graph added." : d.t === "video" ? "Video frame added. Double-click it (or use Properties) to enter the camera / stream URL." : "Image frame added. Double-click it (or use Properties) to choose the file.");
  }
  // A drawn element (line / switcher) lives in the images list of a widget, without a file
  function addFxToCard(id, props, width, height) {
    var card = L.widgets[id]; if (!card) return null;
    var im = Object.assign({ id: id + "-" + props.type + "-" + Date.now(), src: "", x: 0, y: 0, width: width, height: height, fit: "contain" }, props);
    card.images.push(im);
    sel = { c: id, ks: [] }; selectedModules = []; selExtra = []; selectedImage = { c: id, id: im.id };
    return im;
  }
  function assignGlobal(id) {
    var a = assignmentOf(id);
    L.structure.assignments[id] = { pageId: a.pageId, viewId: a.viewId, overlayId: a.overlayId || "", all: true };
  }
  function fxCtx() { return { structure: L.structure, pageId: activePageId, viewId: activeViewId, overlayId: activeOverlayId, interactive: false }; }
  function targetImage(t) {
    return t && L.widgets[t.c] ? (L.widgets[t.c].images || []).filter(function (im) { return im.id === t.id; })[0] : null;
  }
  function chooseImageFor(c, id) {
    imageTarget = { c: c, id: id };
    if (imageInput) imageInput.click();
  }
  // A graph is a first-class canvas item. Its source Code Name is a data
  // source only: never add the source controls to this widget (doing so turns
  // an automatically detected PEQ/GEQ/RTA into an accidental module group).
  function addGraphWidget(view, x, y) {
    if (!view || view === "off") return;
    var source = real.filter(function (c) { return autoGraphView(c) === view; })[0] ||
      real.filter(function (c) { return String(c.Name).toLowerCase().indexOf(view) >= 0; })[0];
    if (!source) {
      toast("No " + view.toUpperCase() + " source Code Name was found.");
      return;
    }
    var id = newWidget(x == null ? 30 : x, y == null ? 30 : y);
    L.comp[id] = Object.assign({}, L.comp[id], {
      title: "", hideTitle: true, noFrame: true, noCollapse: true,
      width: 560, height: 320, view: view, graphSrc: source.Name,
      hideCtls: true, viewH: 280
    });
    // Keep modules empty: drawTile resolves graphSrc directly from the real Code Name.
    L.widgets[id].modules = [];
    L.widgets[id].positions = {};
    sel = { c: id, ks: [] }; selectedWidgets = []; selectedModules = []; selExtra = []; selectedImage = null;
    return id;
  }
  var MEDIA_LABEL = { whep: "WebRTC (WHEP)", hls: "HLS", mjpeg: "MJPEG", video: "Video file", rtsp: "RTSP (not playable in a browser)", qsys: "Q-SYS camera (jpeg.data, ~1 fps)" };
  function mediaKind(im) { return G.detectMedia ? G.detectMedia(im.src, im.streamType) : "video"; }
  function mediaLabel(im) {
    var k = mediaKind(im), auto = !im.streamType || im.streamType === "auto";
    return (MEDIA_LABEL[k] || k) + (auto && im.src ? " \u00B7 auto" : "");
  }
  function shortUrl(u) { u = String(u).replace(/^https?:\/\//i, ""); return u.length > 48 ? u.slice(0, 45) + "..." : u; }
  // An empty video frame: the URL is entered afterwards (double-click or Properties), like the file of an image frame
  function addVideoToCard(id, src, x, y) {
    var card = L.widgets[id]; if (!card) return null;
    var im = { id: id + "-video-" + Date.now(), type: "video", src: src || "", streamType: "auto", autoplay: true, controls: true,
      x: x == null ? 16 : x, y: y == null ? 16 : y, width: 480, height: 270, fit: "contain" };
    card.images.push(im);
    sel = { c: id, ks: [] }; selectedModules = []; selExtra = []; selectedWidgets = []; selectedImage = { c: id, id: im.id };
    return im;
  }
  function promptVideoSource(n, id) {
    var im = targetImage({ c: n, id: id });
    if (!im) return;
    var isCam = im.streamType === "qsys";
    var v = window.prompt(isCam ? "Q-SYS camera Code Name\n(Camera or USB Video Bridge component; shows its jpeg.data, about 1 frame per second)"
      : "Video / camera URL (WebRTC WHEP, HLS .m3u8, MJPEG, MP4 / WebM)\nor the Code Name of a Q-SYS camera", im.src || (isCam ? "" : "https://"));
    if (v === null) return;
    v = v.trim();
    if (/^rtsps?:\/\//i.test(v)) { toast("Browsers cannot play RTSP. Relay it with go2rtc or MediaMTX and enter the WHEP / HLS / MJPEG URL."); return; }
    var cam = isCam || (v && !/^[a-z][a-z0-9+.-]*:\/\//i.test(v));   // no "://" = a Code Name
    if (cam && v && !/^[^\s<>"'\\]{1,200}$/.test(v)) { toast("Enter a Code Name without spaces."); return; }
    if (!cam && v && !/^https?:\/\//i.test(v)) { toast("Enter an http(s) URL."); return; }
    snapshot();
    im.src = v;
    if (cam && v) im.streamType = "qsys"; else if (!im.streamType) im.streamType = "auto";
    selectedImage = { c: n, id: id };
    draw();
    if (v) toast("Detected: " + mediaLabel(im));
  }
  // Double-click on an image frame: choose the file; on a video frame: enter the URL
  function imageActivate(n, im) {
    if (im.lock || (L.comp[n] || {}).lock) { toast("This frame is locked."); return; }
    imgActivatedAt = Date.now();
    if (im.type === "line" || im.type === "nav") return;   // nothing to choose
    if (im.type === "video") promptVideoSource(n, im.id); else chooseImageFor(n, im.id);
  }
  // Upload a Blob to the Core assets and return its URL
// ASCII-safe file name that keeps the original name readable
function assetName(file, ext) {
  var base = String((file && file.name) || "image").replace(/\.[^.]*$/, "").replace(/[^A-Za-z0-9_-]+/g, "-").replace(/^-+|-+$/g, "").slice(0, 40);
  return (base || "image") + "-" + Date.now().toString(36) + Math.random().toString(36).slice(2, 5) + "." + ext;
}
async function uploadAsset(blob, type, ext) {
  var name = assetName(blob, ext);
  var r = await fetch("api/assets/" + name, {
    method: "POST", credentials: "same-origin",
    headers: { "Content-Type": type }, body: blob
  });
  if (!r.ok) throw new Error((await r.text()) || ("HTTP " + r.status));
  var j = await r.json();
  return j.url || ("/assets/" + name);
}
function rgbToHex(c) {
  var m = /rgba?\((\d+),\s*(\d+),\s*(\d+)/.exec(c || "");
  if (!m) return null;
  return "#" + [m[1], m[2], m[3]].map(function (n) { return ("0" + (+n).toString(16)).slice(-2); }).join("");
}
  // SVG import: preserve the complete SVG (including text, defs, gradients,
  // masks, clipping paths, filters and CSS). The previous importer removed all
  // <text> nodes from the background and rebuilt only a subset of their styles,
  // which made many Figma exports visibly incomplete.
  function sanitizeSvgDocument(svgText) {
    var parsed = new DOMParser().parseFromString(svgText, "image/svg+xml");
    var svg = parsed.documentElement;
    if (parsed.querySelector("parsererror") || !svg || String(svg.localName).toLowerCase() !== "svg")
      throw new Error("The file is not a valid SVG.");
    parsed.querySelectorAll("script,foreignObject").forEach(function (n) { n.remove(); });
    // Keep internal fragment references (url(#id), href="#id") but remove
    // executable event attributes and remote resource references.
    parsed.querySelectorAll("*").forEach(function (node) {
      Array.prototype.slice.call(node.attributes || []).forEach(function (a) {
        var name = a.name.toLowerCase(), value = String(a.value || "").trim();
        if (name.slice(0, 2) === "on") node.removeAttribute(a.name);
        else if ((name === "href" || name === "xlink:href") &&
          value && value.charAt(0) !== "#" && !/^data:image\/(?:png|jpeg|gif|webp);base64,/i.test(value)) {
          node.removeAttribute(a.name);
        } else if (/url\(\s*['"]?(?:https?:|\/\/|javascript:)/i.test(value)) {
          node.removeAttribute(a.name);
        }
      });
    });
    if (!svg.getAttribute("xmlns")) svg.setAttribute("xmlns", "http://www.w3.org/2000/svg");
    var vb = (svg.getAttribute("viewBox") || "").trim().split(/[\s,]+/).map(Number);
    var width = vb.length === 4 && vb[2] > 0 ? vb[2] : parseFloat(svg.getAttribute("width"));
    var height = vb.length === 4 && vb[3] > 0 ? vb[3] : parseFloat(svg.getAttribute("height"));
    function dimension(v, fallback) {
      if (!isFinite(v) || v <= 0) return fallback;
      return Math.max(1, Math.min(10000, Math.round(v)));
    }
    width = dimension(width, 1280); height = dimension(height, 800);
    // Explicit dimensions make the asset render consistently in <img> and
    // preserve the source viewBox, including non-zero viewBox origins.
    svg.setAttribute("width", width);
    svg.setAttribute("height", height);
    if (!svg.getAttribute("viewBox")) svg.setAttribute("viewBox", "0 0 " + width + " " + height);
    return { text: new XMLSerializer().serializeToString(svg), width: width, height: height };
  }
  async function importSvgDesign(fileOrText, label) {
    var raw = typeof fileOrText === "string" ? fileOrText : await fileOrText.text();
    var clean = sanitizeSvgDocument(raw);
    var blob = new Blob([clean.text], { type: "image/svg+xml;charset=utf-8" });
    var url = await uploadAsset(blob, "image/svg+xml", "svg");
    snapshot();
    var id = newWidget(30, 30);
    L.comp[id].width = clean.width;
    L.comp[id].height = clean.height;
    addImageToCard(id, url, clean.width, clean.height);
    var im = L.widgets[id].images[L.widgets[id].images.length - 1];
    im.x = 0; im.y = 0; im.fit = "contain";
    draw();
    toast((label || "SVG") + " imported as an editable canvas image (" + clean.width + " × " + clean.height + ").");
  }

  // Figma REST importer. A Figma frame is exported by Figma itself as SVG,
  // then stored as a normal Core asset. This preserves vector artwork and
  // avoids attempting a lossy hand-written conversion of Figma effects.
  function figmaFileKey(input) {
    var s = String(input || "").trim();
    var m = s.match(/(?:figma\.com\/(?:design|file)\/)([A-Za-z0-9]+)(?:\/|$)/i);
    return m ? m[1] : (/^[A-Za-z0-9]{8,}$/.test(s) ? s : "");
  }
  function collectFigmaFrames(node, out, pageName) {
    if (!node) return;
    if (node.type === "FRAME" || node.type === "COMPONENT" || node.type === "COMPONENT_SET") {
      out.push({ id: node.id, name: (pageName ? pageName + " / " : "") + (node.name || node.id),
        width: node.absoluteBoundingBox && node.absoluteBoundingBox.width,
        height: node.absoluteBoundingBox && node.absoluteBoundingBox.height });
    }
    (node.children || []).forEach(function (child) { collectFigmaFrames(child, out, pageName); });
  }
  async function importFigmaDesign() {
    var link = window.prompt("Figma file URL (or file key):", "");
    if (link === null || !link.trim()) return;
    var key = figmaFileKey(link);
    if (!key) { toast("Could not read a Figma file key from that URL."); return; }
    var token = window.prompt("Figma Personal Access Token\nIt is used only for this import and is not saved.", "");
    if (token === null || !token.trim()) return;
    try {
      toast("Reading Figma file…");
      var headers = { "X-Figma-Token": token.trim() };
      var response = await fetch("https://api.figma.com/v1/files/" + encodeURIComponent(key), {
        headers: headers, cache: "no-store"
      });
      if (!response.ok) throw new Error("Figma file API: HTTP " + response.status);
      var data = await response.json();
      var frames = [];
      (data.document && data.document.children || []).forEach(function (page) {
        (page.children || []).forEach(function (node) { collectFigmaFrames(node, frames, page.name); });
      });
      if (!frames.length) throw new Error("No Frame or Component was found in this Figma file.");
      var chosen = frames[0];
      if (frames.length > 1) {
        var menu = frames.slice(0, 40).map(function (f, i) {
          return (i + 1) + ". " + f.name + " (" + Math.round(f.width || 0) + " × " + Math.round(f.height || 0) + ")";
        }).join("\n");
        var answer = window.prompt("Choose the frame to import (enter its number):\n\n" + menu, "1");
        if (answer === null) return;
        var index = parseInt(answer, 10) - 1;
        if (!isFinite(index) || index < 0 || index >= frames.length || index >= 40)
          throw new Error("Invalid frame number.");
        chosen = frames[index];
      }
      toast("Exporting Figma frame: " + chosen.name);
      var imageApi = "https://api.figma.com/v1/images/" + encodeURIComponent(key) +
        "?ids=" + encodeURIComponent(chosen.id) + "&format=svg&svg_include_id=true";
      var imageResponse = await fetch(imageApi, { headers: headers, cache: "no-store" });
      if (!imageResponse.ok) throw new Error("Figma SVG export: HTTP " + imageResponse.status);
      var imageData = await imageResponse.json();
      var svgUrl = imageData.images && imageData.images[chosen.id];
      if (!svgUrl) throw new Error("Figma did not return an SVG for the selected frame.");
      var svgResponse = await fetch(svgUrl, { cache: "no-store" });
      if (!svgResponse.ok) throw new Error("Could not download the exported SVG: HTTP " + svgResponse.status);
      var svgText = await svgResponse.text();
      await importSvgDesign(svgText, "Figma frame \"" + chosen.name + "\"");
    } catch (err) {
      toast("Figma import failed: " + (err && err.message ? err.message : String(err)) +
        ". Check the file URL, token permissions and browser access to api.figma.com.");
    }
  }
  async function uploadImageFile(file) {
    var target = imageTarget; imageTarget = null;
    if (!file) return;
    // Some browsers report an empty type for .svg, so fall back to the extension
    var type = file.type || (/\.svg$/i.test(file.name) ? "image/svg+xml" : "");
    if (!/^image\/(png|jpeg|gif|webp|svg\+xml)$/.test(type) || file.size > 1048576) {
      toast("Use PNG, JPG, GIF, WebP or SVG up to 1 MB."); return;
    }
    var ext = type === "image/jpeg" ? "jpg" : type === "image/svg+xml" ? "svg" : type.split("/")[1];
    var name = assetName(file, ext);
    try {
      var response = await fetch("api/assets/" + name, {
        method: "POST", credentials: "same-origin",
        headers: { "Content-Type": type }, body: file   // was file.type
      });
      if (!response.ok) throw new Error((await response.text()) || ("HTTP " + response.status));
      var result = await response.json();
      var tempUrl = URL.createObjectURL(file), probe = new Image();
      function targetCard() {
        if (sel && L.widgets[sel.c]) return sel.c;
        return newWidget(30, 30);
      }
      probe.onload = function () {
        var ratio = probe.naturalWidth / Math.max(1, probe.naturalHeight);
        var w = Math.min(420, probe.naturalWidth || 240), h = Math.max(24, Math.round(w / (ratio || 1.5)));
        if (h > 320) { h = 320; w = Math.round(h * (ratio || 1.5)); }
        var url = result.url || ("/assets/" + name), tim = targetImage(target);
        snapshot();
        if (tim) {   // replace the file of an existing frame: the width stays, the height follows the picture
          tim.src = url; tim.height = Math.max(24, Math.round((Number(tim.width) || w) / (ratio || 1.5)));
          selectedImage = { c: target.c, id: tim.id }; sel = { c: target.c, ks: [] };
        } else addImageToCard(targetCard(), url, w, h);
        URL.revokeObjectURL(tempUrl); draw();
        toast("Image uploaded to the Core.");
      };
      probe.onerror = function () {
        var url = result.url || ("/assets/" + name), tim = targetImage(target);
        URL.revokeObjectURL(tempUrl); snapshot();
        if (tim) { tim.src = url; selectedImage = { c: target.c, id: tim.id }; sel = { c: target.c, ks: [] }; }
        else addImageToCard(targetCard(), url, 240, 160);
        draw();
      };
      probe.src = tempUrl;
    } catch (err) { toast("Image upload failed: " + err.message); }
  }

  function selectedModuleEntries() {
    if (selectedModules.length) return selectedModules.slice();
    if (sel && sel.ks && sel.ks.length) return sel.ks.map(function (k) { return { c: sel.c, k: k }; });
    return [];
  }
  // ---------- snap guides (hold Alt to disable) ----------
  // Guide attraction follows the grid snap scale: half a grid step, clamped
  // to a comfortable 4–10 canvas px. With grid snap disabled, keep 6 px.
  function guideThreshold() {
    return snapStep > 1 ? Math.max(4, Math.min(10, snapStep * 0.5)) : 6;
  }
  // Keep the guide centerline just outside the common 2px selection outline
  // (2 screen px from the item edge), independent of canvas zoom.
  var GUIDE_OUT = 2;
  function clearGuides() {
    if (root) root.querySelectorAll(".qb-guide").forEach(function (g) { g.remove(); });
  }
  // rect / others: { x, y, w, h } in the coordinates of host. Returns the offset to add and draws red guide lines.
  // frame (optional): element the lines are drawn in, so they span the whole card instead of only its inner layer
  function guides(host, rect, others, off, frame) {
    clearGuides();
    var res = { ax: 0, ay: 0, hx: false, hy: false };
    if (off || !host) return res;
    var xs = [rect.x, rect.x + rect.w / 2, rect.x + rect.w], ys = [rect.y, rect.y + rect.h / 2, rect.y + rect.h], bx = null, by = null;
    others.forEach(function (o) {
      var ox = [o.x, o.x + o.w / 2, o.x + o.w], oy = [o.y, o.y + o.h / 2, o.y + o.h];
      xs.forEach(function (v, vi) { ox.forEach(function (t) { var d = t - v; if (Math.abs(d) <= guideThreshold() && (!bx || Math.abs(d) < Math.abs(bx.d))) bx = { d: d, at: t, i: vi }; }); });
      ys.forEach(function (v, vi) { oy.forEach(function (t) { var d = t - v; if (Math.abs(d) <= guideThreshold() && (!by || Math.abs(d) < Math.abs(by.d))) by = { d: d, at: t, i: vi }; }); });
    });
    // Draw on the edge itself: 1 screen px thick at any zoom, centered on the coordinate
    var z = zoom || 1, th = 1 / z, ox0 = 0, oy0 = 0, into = host;
    if (frame) {
      var fr = frame.getBoundingClientRect(), hr = host.getBoundingClientRect();
      ox0 = (hr.left - fr.left) / z - frame.clientLeft;   // position of the host inside the frame
      oy0 = (hr.top - fr.top) / z - frame.clientTop;
      into = frame;
    }
    function line(css) { var g = el("div", "qb-guide"); g.style.cssText = css; into.appendChild(g); }
    // The selected-item outline is 2px wide with a 1px outside offset.
    // Draw the guide on its centerline for every item type and at every zoom.
    var out = GUIDE_OUT / z;
    if (bx) { res.hx = true; res.ax = bx.d; bx.at += (bx.i === 0 ? -out : bx.i === 2 ? out : 0); line("left:" + (bx.at + ox0 - th / 2) + "px;top:0;width:" + th + "px;height:100%"); }
    if (by) { res.hy = true; res.ay = by.d; by.at += (by.i === 0 ? -out : by.i === 2 ? out : 0); line("top:" + (by.at + oy0 - th / 2) + "px;left:0;height:" + th + "px;width:100%"); }
    return res;
  }
  function canvasItemRects(canvas, skipNodes) {
    if (!canvas) return [];
    var z = zoom || 1, cr = canvas.getBoundingClientRect(), out = [];
    function pushNode(nd) {
      if (!nd || (skipNodes && skipNodes.indexOf(nd) >= 0)) return;
      var r = nd.getBoundingClientRect();
      if (r.width <= 0 && r.height <= 0) return;
      out.push({ x: (r.left - cr.left) / z, y: (r.top - cr.top) / z, w: r.width / z, h: r.height / z });
    }
    Array.prototype.forEach.call(canvas.querySelectorAll(".qb-tile.graph-object, .qb-tile:not(.custom-card)"), pushNode);
    Array.prototype.forEach.call(canvas.querySelectorAll(".qb-tile.custom-card .qb-m[data-n][data-k], .qb-tile.custom-card .qb-free-text, .qb-tile.custom-card .qb-image-frame"), pushNode);
    return out;
  }
  // Bounding box of the moved modules vs. the other canvas items
  function moduleGuide(starts, dx, dy, alt) {
    var canvas = starts[0].nd.closest(".qb-canvas");
    if (!canvas) return { ax: 0, ay: 0, hx: false, hy: false };
    var x1 = 1e9, y1 = 1e9, x2 = -1e9, y2 = -1e9, skipNodes = [];
    starts.forEach(function (s) {
      var ax = anchorX(s.c), ay = anchorY(s.c);
      var x = Math.max(-ax, snapAbs(s.x + dx, ax)) + ax, y = Math.max(-ay, snapAbs(s.y + dy, ay)) + ay;
      skipNodes.push(s.nd);
      x1 = Math.min(x1, x); y1 = Math.min(y1, y); x2 = Math.max(x2, x + s.nd.offsetWidth); y2 = Math.max(y2, y + s.nd.offsetHeight);
    });
    return guides(canvas, { x: x1, y: y1, w: x2 - x1, h: y2 - y1 }, canvasItemRects(canvas, skipNodes), alt, canvas);
  }

  // ---------- editor lock (editor-only flags: card.lock in L.comp, positions[k].lock, text.lock, image.lock) ----------
  function isLockedMod(n, k) {
    var p = L.widgets[n] && L.widgets[n].positions[k];
    return !!((L.comp[n] || {}).lock || (p && p.lock));
  }

  // ---------- groups (positions[k].grp, text.grp, image.grp, and comp.grp of a graph; editor-only) ----------
  // "G1", "G2" ... belong to one widget only (older layouts). Every other id ("X1", ...) is global: its members can sit in
  // different widgets and can include graphs, images and video frames, and they all move together.
  function grpGlobal(gid) { return !/^G\d+$/.test(String(gid)); }
  function grpScope(n, gid) { return grpGlobal(gid) ? keys(L.widgets) : [n]; }
  // Every object of widget cn that can carry a group id
  function eachGroupable(cn, fn) {
    var card = L.widgets[cn];
    if (card) {
      keys(card.positions).forEach(function (k) { if (card.positions[k]) fn(card.positions[k]); });
      card.texts.forEach(fn); card.images.forEach(fn);
    }
    if (L.comp[cn]) fn(L.comp[cn]);   // the frame of a graph
  }
  // Ids a widget can choose from: its own local ids and every global id
  function groupIds(card) {
    var seen = {};
    keys(L.widgets).forEach(function (cn) {
      eachGroupable(cn, function (o) { if (o.grp && (grpGlobal(o.grp) || L.widgets[cn] === card)) seen[o.grp] = 1; });
    });
    return keys(seen).sort();
  }
  function newGroupId() {
    var used = {}, i = 1;
    keys(L.widgets).forEach(function (cn) { eachGroupable(cn, function (o) { if (o.grp) used[o.grp] = 1; }); });
    while (used["X" + i]) i++;
    return "X" + i;
  }
  function ungroup(card, gid) {
    keys(L.widgets).forEach(function (cn) {
      if (!grpGlobal(gid) && L.widgets[cn] !== card) return;
      eachGroupable(cn, function (o) { if (o.grp === gid) delete o.grp; });
    });
  }
  // Pure edit (no snapshot / draw): put the modules ks of card n into one new group, or ungroup them
  function groupModules(n, ks, un) {
    var card = L.widgets[n];
    if (!card) return;
    if (un) { ks.forEach(function (k) { var p = card.positions[k]; if (p && p.grp) ungroup(card, p.grp); }); return; }
    var gid = newGroupId();
    ks.forEach(function (k) { var p = card.positions[k] = card.positions[k] || {}; p.grp = gid; });
  }
  // Pure edit: put everything of the given widgets (modules, texts, images / video, graph frame) into one new group, or ungroup it
  function groupWidgets(names, un) {
    var gid = un ? "" : newGroupId();
    names.forEach(function (n) {
      var card = L.widgets[n];
      if (!card) return;
      eachGroupable(n, function (o) {
        if (un) { if (o.grp) ungroup(card, o.grp); }
        else if (o !== L.comp[n] || o.view) o.grp = gid;   // the comp entry only carries a group for a graph
      });
    });
  }
  function groupField(card, obj) {
    var pairs = [["", "(none)"]];
    groupIds(card).forEach(function (g) { pairs.push([g, g]); });
    pairs.push(["__new", "\uFF0B New group"]);
    return selectOf(pairs, obj.grp || "", function (v) { if (v === "__new") v = newGroupId(); setOrDel(obj, "grp", v); });
  }
  // ---------- one selection for modules, image / video frames and graphs ----------
  // selectedModules (module rows) and selExtra (frames and graphs) form ONE selection: marquee, Ctrl / Shift click, move,
  // arrow keys, align, group, lock and delete treat all of them the same way.
  function isGraphComp(n) { var o = L.comp[n]; return !!(L.widgets[n] && o && o.view && o.view !== "off"); }
  function imageOf(cn, id) { return L.widgets[cn] ? (L.widgets[cn].images || []).filter(function (x) { return x.id === id; })[0] : null; }
  function textOf(cn, id) { return L.widgets[cn] ? (L.widgets[cn].texts || []).filter(function (x) { return x.id === id; })[0] : null; }
  // The data object behind an extra: image / video frame, text box, or the comp entry of a graph
  function extraObj(e) { return e.t === "img" ? imageOf(e.c, e.id) : e.t === "text" ? textOf(e.c, e.id) : L.comp[e.c]; }
  function extraValid(e) { return e.t === "graph" ? isGraphComp(e.c) : !!extraObj(e); }
  function indexOfExtra(list, e) {
    for (var i = 0; i < list.length; i++) if (list[i].t === e.t && list[i].c === e.c && (e.t === "graph" || list[i].id === e.id)) return i;
    return -1;
  }
  function hasExtra(list, e) { return indexOfExtra(list, e) >= 0; }
  function isExtraSel(t, c, id) { return hasExtra(selExtra, { t: t, c: c, id: id }); }
  function isMixed() { return selExtra.length > 0 && selectedModules.length + selExtra.length > 1; }
  // Frames and graphs of the current selection, including a single one that is only recorded in selectedImage / the widget selection
  function currentExtras() {
    var out = selExtra.slice();
    baseWidgets().forEach(function (w) { if (isGraphComp(w) && !hasExtra(out, { c: w, t: "graph" })) out.push({ c: w, t: "graph" }); });
    if (selectedImage && imageOf(selectedImage.c, selectedImage.id) && !hasExtra(out, { c: selectedImage.c, t: "img", id: selectedImage.id })) out.push({ c: selectedImage.c, t: "img", id: selectedImage.id });
    return out;
  }
  // Modules of the current selection, including the ones that are only recorded in sel
  function currentModules() {
    var out = selectedModules.slice();
    if (sel && sel.ks && L.widgets[sel.c]) sel.ks.forEach(function (k) { if (!out.some(function (m) { return m.c === sel.c && m.k === k; })) out.push({ c: sel.c, k: k }); });
    return out;
  }
  // Select exactly one text box (single selection uses the same selExtra list as every other item)
  function selectTextOnly(cn, t) {
    setMixed([], [{ c: cn, t: "text", id: t.id }]);
    sel = { c: cn, ks: [] };
    markSel();
    var rp = root && root.querySelector(".qb-right");
    if (rp) { var y = rp.scrollTop; drawRight(rp); rp.scrollTop = y; }
  }
  function setMixed(mods, extras) {
    selectedModules = mods; selExtra = extras; selectedWidgets = [];
    selectedImage = (!mods.length && extras.length === 1 && extras[0].t === "img") ? { c: extras[0].c, id: extras[0].id } : null;
    var f = mods[0] || extras[0];
    sel = f ? { c: f.c, ks: mods.filter(function (m) { return m.c === f.c; }).map(function (m) { return m.k; }) } : null;
  }
  // Members of group gid (the group of an item in widget n): module rows and frames / graphs
  function grpMembers(n, gid) {
    var mods = [], ex = [];
    grpScope(n, gid).forEach(function (cn) {
      var card = L.widgets[cn];
      if (!card) return;
      keys(card.positions).forEach(function (k) { if (card.positions[k] && card.positions[k].grp === gid && rowNodeOf(cn, k)) mods.push({ c: cn, k: k }); });
      card.images.forEach(function (im) { if (im.grp === gid) ex.push({ c: cn, t: "img", id: im.id }); });
      card.texts.forEach(function (t) { if (t.grp === gid) ex.push({ c: cn, t: "text", id: t.id }); });
      if (grpGlobal(gid) && L.comp[cn] && L.comp[cn].grp === gid && isGraphComp(cn)) ex.push({ c: cn, t: "graph" });
    });
    return { mods: mods, ex: ex };
  }
  // Select a whole group; img = the clicked frame (keeps its Properties when it is the only member)
  function grpSelect(n, gid, img) {
    var m = grpMembers(n, gid);
    setMixed(m.mods, m.ex);
    sel = { c: n, ks: m.mods.filter(function (x) { return x.c === n; }).map(function (x) { return x.k; }) };
    if (img) selectedImage = img;
    markSel();
    var rp = root && root.querySelector(".qb-right");
    if (rp) { var y = rp.scrollTop; drawRight(rp); rp.scrollTop = y; }
  }
  // Ctrl / Shift click on an item: add it (with its group) to the selection; remove = Ctrl click on a selected item
  function modifySel(memb, remove) {
    var ex = currentExtras(), md = currentModules();
    memb.ex.forEach(function (y) {
      var i = indexOfExtra(ex, y);
      if (remove && i >= 0) ex.splice(i, 1); else if (!remove && i < 0) ex.push(y);
    });
    memb.mods.forEach(function (m) {
      var i = -1;
      md.forEach(function (z, zi) { if (z.c === m.c && z.k === m.k) i = zi; });
      if (remove && i >= 0) md.splice(i, 1); else if (!remove && i < 0) md.push(m);
    });
    setMixed(md, ex);
    draw();
  }

  // Movable items in one shape: { nd, ax, ay, x, y, lock, set(x, y), resize(w, h) }. x / y are relative to the anchor ax / ay.
  function moduleItem(cn, k) {
    var card = L.widgets[cn], nd = card ? rowNodeOf(cn, k) : null;
    if (!nd) return null;
    return { nd: nd, ax: anchorX(cn), ay: anchorY(cn), x: fnum(nd.style.left, 8), y: fnum(nd.style.top, 0), lock: isLockedMod(cn, k),
      set: function (x, y) { card.positions[k] = Object.assign({}, card.positions[k] || {}, { x: x, y: y }); },
      resize: function (w, h) {
        var p = card.positions[k] = Object.assign({}, card.positions[k] || {});
        p.width = Math.max(40, w); p.height = Math.max(24, h); fitWidget(cn, k, p.width, p.height);
      } };
  }
  function imageItem(cn, im) {
    var img = im ? Array.prototype.filter.call(root.querySelectorAll(".qb-image"), function (x) { return x.dataset.card === cn && x.dataset.imageId === im.id; })[0] : null;
    if (!img) return null;
    return { nd: img.parentNode, ax: anchorX(cn), ay: anchorY(cn), x: Number(im.x) || 0, y: Number(im.y) || 0, lock: !!im.lock || !!(L.comp[cn] || {}).lock,
      set: function (x, y) { im.x = x; im.y = y; },
      resize: function (w, h) { im.width = Math.max(24, Math.min(4000, Math.round(w))); im.height = Math.max(24, Math.min(4000, Math.round(h))); } };
  }
  function textItem(cn, t) {
    var nd = t ? Array.prototype.filter.call(root.querySelectorAll(".qb-free-text"), function (x) { return x.dataset.card === cn && x.dataset.textId === t.id; })[0] : null;
    if (!nd) return null;
    return { nd: nd, ax: anchorX(cn), ay: anchorY(cn), x: Number(t.x) || 0, y: Number(t.y) || 0, lock: !!t.lock || !!(L.comp[cn] || {}).lock,
      set: function (x, y) { t.x = x; t.y = y; },
      resize: function (w, h) { t.width = Math.max(40, Math.min(2000, Math.round(w))); t.height = Math.max(24, Math.min(1000, Math.round(h))); } };
  }
  function extraItem(e) { return e.t === "img" ? imageItem(e.c, imageOf(e.c, e.id)) : e.t === "text" ? textItem(e.c, textOf(e.c, e.id)) : graphItem(e.c); }
  function graphItem(cn) {
    var o = L.comp[cn], nd = o ? tileOf(cn) : null;
    if (!nd) return null;
    return { nd: nd, ax: 0, ay: 0, x: Number(o.x) || 0, y: Number(o.y) || 0, lock: !!o.lock,
      set: function (x, y) { o.x = x; o.y = y; },
      resize: function (w, h) { compOpt(cn, "width", Math.max(120, Math.min(2000, Math.round(w)))); compOpt(cn, "viewH", Math.max(80, Math.min(1200, Math.round(h)))); } };
  }
  // Everything that belongs to group gid
  function groupItems(n, gid) {
    var out = [];
    function add(it) { if (it) out.push(it); }
    grpScope(n, gid).forEach(function (cn) {
      var card = L.widgets[cn];
      if (!card) return;
      keys(card.positions).forEach(function (k) { if (card.positions[k] && card.positions[k].grp === gid) add(moduleItem(cn, k)); });
      card.texts.forEach(function (t) { if (t.grp === gid) add(textItem(cn, t)); });
      card.images.forEach(function (im) { if (im.grp === gid) add(imageItem(cn, im)); });
      if (grpGlobal(gid) && L.comp[cn] && L.comp[cn].grp === gid && isGraphComp(cn)) add(graphItem(cn));
    });
    return out;
  }
  // The items of the current selection (modules, frames, graphs)
  function selectionItems() {
    var out = [];
    selectedModules.forEach(function (m) { var it = L.widgets[m.c] ? moduleItem(m.c, m.k) : null; if (it) out.push(it); });
    selExtra.forEach(function (e) { var it = extraItem(e); if (it) out.push(it); });
    return out;
  }
  // Move items together (the offsets between them are kept)
  function dragItems(ev, items) {
    var sx = ev.clientX, sy = ev.clientY, moved = false;
    if (!items.length) return;
    if (items.some(function (it) { return it.lock; })) { toast("The selection contains locked items."); return; }
    var canvas = items[0].nd.closest(".qb-canvas"), skipNodes = items.map(function (it) { return it.nd; });
    var minX = Math.min.apply(null, items.map(function (i) { return i.x + i.ax; })), minY = Math.min.apply(null, items.map(function (i) { return i.y + i.ay; }));
    function mv(m) {
      var dx = (m.clientX - sx) / zoom, dy = (m.clientY - sy) / zoom;
      if (!moved) { if (Math.abs(dx) + Math.abs(dy) < 4) return; snapshot(); moved = true; }
      var ddx = Math.max(-minX, snapV(dx)), ddy = Math.max(-minY, snapV(dy));
      if (canvas) {
        var x1 = 1e9, y1 = 1e9, x2 = -1e9, y2 = -1e9;
        items.forEach(function (it) {
          var x = it.x + it.ax + ddx, y = it.y + it.ay + ddy;
          x1 = Math.min(x1, x); y1 = Math.min(y1, y); x2 = Math.max(x2, x + it.nd.offsetWidth); y2 = Math.max(y2, y + it.nd.offsetHeight);
        });
        var gd = guides(canvas, { x: x1, y: y1, w: x2 - x1, h: y2 - y1 }, canvasItemRects(canvas, skipNodes), m.altKey, canvas);
        if (gd.hx) ddx = Math.max(-minX, Math.round(ddx + gd.ax));
        if (gd.hy) ddy = Math.max(-minY, Math.round(ddy + gd.ay));
      }
      items.forEach(function (it) { it.nx = it.x + ddx; it.ny = it.y + ddy; it.nd.style.left = it.nx + "px"; it.nd.style.top = it.ny + "px"; });
    }
    function up() {
      window.removeEventListener("pointermove", mv); window.removeEventListener("pointerup", up);
      clearGuides();
      if (moved) { items.forEach(function (it) { it.set(it.nx, it.ny); }); draw(); }
    }
    window.addEventListener("pointermove", mv); window.addEventListener("pointerup", up);
  }
  function dragGroup(ev, n, gid) { dragItems(ev, groupItems(n, gid)); }

  // Group / lock / delete / align for a selection that contains frames or graphs
  function groupSelection(un) {
    var gid = un ? "" : newGroupId();
    function put(card, o) { if (!o) return; if (un) { if (o.grp) ungroup(card, o.grp); } else o.grp = gid; }
    selectedModules.forEach(function (m) {
      var card = L.widgets[m.c]; if (!card) return;
      var p = card.positions[m.k];
      if (!p && !un) p = card.positions[m.k] = {};
      put(card, p);
    });
    selExtra.forEach(function (e) { var card = L.widgets[e.c]; if (card) put(card, extraObj(e)); });
  }
  function lockSelection(on) {
    selectedModules.forEach(function (m) { var card = L.widgets[m.c]; if (!card) return; var p = card.positions[m.k] = card.positions[m.k] || {}; setOrDel(p, "lock", on); });
    selExtra.forEach(function (e) {
      if (e.t === "graph") { compOpt(e.c, "lock", on); return; }
      var o = extraObj(e); if (o) setOrDel(o, "lock", on);   // image / video frame or text box
    });
  }
  function deleteMixed() {
    var mods = selectedModules.filter(function (m) { return L.widgets[m.c] && !isLockedMod(m.c, m.k); });
    if (mods.length) deleteModules(mods);
    selExtra.forEach(function (e) {
      var cardLock = !!(L.comp[e.c] || {}).lock;
      if (e.t === "img") {
        var card = L.widgets[e.c], im = imageOf(e.c, e.id);
        if (card && im && !im.lock && !cardLock) card.images = card.images.filter(function (x) { return x !== im; });
      } else if (e.t === "text") {
        var tcard = L.widgets[e.c], tx = textOf(e.c, e.id);
        if (tcard && tx && !tx.lock && !tx.protected && !cardLock) {
          tcard.texts = tcard.texts.filter(function (x) { return x !== tx; });
          if (tx.uci && Array.isArray(tcard.uci)) tcard.uci = tcard.uci.filter(function(x){return x.id !== tx.uciId;});
        }
      } else if (!cardLock) removeCanvasWidget(e.c);
    });
    selectedModules = []; selExtra = []; selectedImage = null; selectedWidgets = []; sel = null;
  }
  function mixedAlignItems() {
    return selectionItems().map(function (it) {
      var w = it.nd.offsetWidth, h = it.nd.offsetHeight;
      return { x: it.x + it.ax, y: it.y + it.ay, w: w, h: h,
        set: function (x, y, nw, nh) {
          if (it.lock) return;
          it.set(x - it.ax, y - it.ay);
          if ((nw !== w || nh !== h) && it.resize) it.resize(nw, nh);
        } };
    });
  }
  function drawBulkMixed(pane) {
    var items = selectionItems(), b = section(pane, "c-widgets", (selectedModules.length + selExtra.length) + " items selected");
    var allLocked = items.length > 0 && items.every(function (i) { return i.lock; });
    b.appendChild(btnRow([
      { t: "Group", title: "Move the selected items together (Ctrl+G)", fn: function () { groupSelection(false); } },
      { t: "Ungroup", title: "Dissolve the groups of the selected items (Ctrl+Shift+G)", fn: function () { groupSelection(true); } }
    ]));
    b.appendChild(btnRow([
      { t: allLocked ? "Unlock all" : "Lock all", fn: function () { lockSelection(!allLocked); } },
      { t: "Delete", off: allLocked, title: "Locked items are skipped", fn: function () { deleteMixed(); } },
      { t: "Clear selection", fn: function () { selectedModules = []; selExtra = []; selectedImage = null; selectedWidgets = []; sel = null; } }
    ]));
  }

  // ---------- structure panel: Page > View > Overlay tree ----------
  var structOpen = {};      // collapsed nodes: id -> false
  var lastStructTap = null; // double-press detection (the tree is redrawn on every click)
  // Sequential default name: "Page 3", never asks for a name
  function nextName(prefix, names) {
    var max = 0, re = new RegExp("^" + prefix + " (\\d+)$");
    names.forEach(function (n) { var m = re.exec(n); if (m) max = Math.max(max, +m[1]); });
    return prefix + " " + Math.max(max + 1, names.length + 1);
  }
  function addPage(after) {
    snapshot();
    var id = "page-" + Date.now().toString(36), list = L.structure.pages;
    var pg = { id: id, name: nextName("Page", list.map(function (p) { return p.name; })), views: [{ id: id + "-view-1", name: "Layer 1", overlays: [] }] };
    var i = after ? list.indexOf(after) : -1;
    list.splice(i >= 0 ? i + 1 : list.length, 0, pg);
    activePageId = id; activeViewId = pg.views[0].id; activeOverlayId = ""; draw();
  }
  function addView(pg, after) {
    if (!pg) return; snapshot();
    var id = pg.id + "-view-" + Date.now().toString(36);
    var vw = { id: id, name: nextName("Layer", pg.views.map(function (v) { return v.name; })), overlays: [] };
    var i = after ? pg.views.indexOf(after) : -1;
    pg.views.splice(i >= 0 ? i + 1 : pg.views.length, 0, vw);
    activePageId = pg.id; activeViewId = id; activeOverlayId = ""; draw();
  }
  function addOverlay(pg, vw, after) {
    if (!pg || !vw) return; snapshot();
    var id = vw.id + "-overlay-" + Date.now().toString(36);
    var ov = { id: id, name: nextName("Overlay", vw.overlays.map(function (o) { return o.name; })) };
    var i = after ? vw.overlays.indexOf(after) : -1;
    vw.overlays.splice(i >= 0 ? i + 1 : vw.overlays.length, 0, ov);
    activePageId = pg.id; activeViewId = vw.id; activeOverlayId = id; draw();
  }
  // Reassign only the scope fields; stale pageId/viewId values must never
  // overwrite the destination. Kept for view / overlay deletion.
  function reassign(match, target) {
    var as = L.structure.assignments;
    Object.keys(as).forEach(function (n) {
      var a = as[n];
      if (!a || !match(a)) return;
      as[n] = Object.assign({}, a, target);
      if (a.all === true) as[n].all = true;
    });
  }
  function deletePage(pg) {
    if (L.structure.pages.length <= 1) return;
    if (!confirm('Delete "' + pg.name + '" and all widgets assigned to it? This cannot be undone.')) return;
    snapshot();

    // Delete page-owned widgets (including imported UCI layer widgets) instead
    // of leaving invalid assignments that normalizeStructure() moves to Page 1.
    Object.keys(L.structure.assignments || {}).forEach(function (id) {
      var a = L.structure.assignments[id];
      if (a && a.pageId === pg.id && !a.all && L.widgets && L.widgets[id]) deleteCanvasWidget(id);
    });
    // Remove any remaining page-scoped assignments so they cannot be rebound
    // to the first page when the layout is normalized or saved.
    Object.keys(L.structure.assignments || {}).forEach(function (id) {
      var a = L.structure.assignments[id];
      if (a && a.pageId === pg.id && !a.all) delete L.structure.assignments[id];
    });
    L.structure.pages = L.structure.pages.filter(function (p) { return p.id !== pg.id; });
    if (L.uciPageBackgrounds) delete L.uciPageBackgrounds[pg.id];

    var fb = L.structure.pages[0];
    if (activePageId === pg.id) {
      activePageId = fb.id;
      activeViewId = fb.views[0] ? fb.views[0].id : "";
      activeOverlayId = "";
    }
    draw();
  }
  function deleteView(pg, vw) {
    if (pg.views.length <= 1) return;
    if (!confirm("Delete \"" + vw.name + "\"? Its widgets will move to the first view of this page.")) return;
    snapshot();
    var fb = pg.views.filter(function (v) { return v !== vw; })[0];
    pg.views = pg.views.filter(function (v) { return v !== vw; });
    reassign(function (a) { return a.pageId === pg.id && a.viewId === vw.id; }, { pageId: pg.id, viewId: fb.id, overlayId: "" });
    if (activeViewId === vw.id) { activeViewId = fb.id; activeOverlayId = ""; }
    draw();
  }
  function deleteOverlay(pg, vw, ov) {
    if (!confirm("Delete \"" + ov.name + "\"? Its widgets will move to the base view.")) return;
    snapshot();
    vw.overlays = vw.overlays.filter(function (o) { return o !== ov; });
    reassign(function (a) { return a.overlayId === ov.id; }, { pageId: pg.id, viewId: vw.id, overlayId: "" });
    if (activeOverlayId === ov.id) activeOverlayId = "";
    draw();
  }
  function moveNode(list, node, dir) {
    var i = list.indexOf(node), j = i + dir;
    if (i < 0 || j < 0 || j >= list.length) return;
    snapshot(); list[i] = list[j]; list[j] = node; draw();
  }
  // Right-click menu (one at a time, closed by Esc / outside click)
  function closeCtx() {
    var m = document.getElementById("qb-ctx"); if (m) m.remove();
    document.removeEventListener("pointerdown", ctxAway, true); document.removeEventListener("keydown", ctxKey, true);
  }
  function ctxAway(e) { var m = document.getElementById("qb-ctx"); if (m && !m.contains(e.target)) closeCtx(); }
  function ctxKey(e) { if (e.key === "Escape") closeCtx(); }
  function showCtx(x, y, items) {
    closeCtx();
    var m = el("div", "qb-ctx"); m.id = "qb-ctx"; m.setAttribute("role", "menu");
    items.forEach(function (it) {
      if (it === "-") { m.appendChild(el("div", "qb-ctx-sep")); return; }
      var b = el("button", null, it.t); b.type = "button"; b.disabled = !!it.off;
      b.onclick = function () { closeCtx(); it.fn(); };
      m.appendChild(b);
    });
    (root || document.body).appendChild(m);
    var r = m.getBoundingClientRect();
    m.style.left = Math.max(4, Math.min(x, window.innerWidth - r.width - 4)) + "px";
    m.style.top = Math.max(4, Math.min(y, window.innerHeight - r.height - 4)) + "px";
    document.addEventListener("pointerdown", ctxAway, true); document.addEventListener("keydown", ctxKey, true);
  }
  // Inline rename: replaces the name by a text field
  function renameInline(nameEl, node, field) {
    field = field || "name";
    if (!node || typeof node !== "object") return;
    var oldValue = String(node[field] == null ? "" : node[field]);
    var inp = el("input", "qb-tree-edit"); inp.type = "text"; inp.value = oldValue; inp.maxLength = 100;
    nameEl.replaceWith(inp); inp.focus(); inp.select();
    var done = false;
    function finish(ok) {
      if (done) return; done = true;
      var v = inp.value.trim();
      if (ok && v && v !== oldValue) { snapshot(); node[field] = v.slice(0, 100); }
      draw();
    }
    inp.onkeydown = function (e) { e.stopPropagation(); if (e.key === "Enter") finish(true); else if (e.key === "Escape") finish(false); };
    inp.onblur = function () { finish(true); };
    inp.onclick = function (e) { e.stopPropagation(); };
  }
  function drawStructure(pane) {
    var s = el("div", "qb-sc qb-structure");
    s.appendChild(el("h3", null, "Page / Layer"));
    s.appendChild(el("p", "qb-hint", "Drag Code Names or controls from the Library onto a Layer. Placed controls and canvas objects appear here. Expand or collapse each Page and Layer."));
    var tree = el("div", "qb-tree");
    var widgetIds = keys(L.widgets).filter(function (id) {
      var a = assignmentOf(id);
      return !!L.widgets[id] && (a.all || (a.pageId && a.viewId));
    }).sort(function(a,b){return zOf(b)-zOf(a);});
    function widgetIn(pg, vw, id) {
      var a = assignmentOf(id);
      return a.all || (a.pageId === pg.id && a.viewId === vw.id);
    }
    var treeItemDrag = null;
    function scrollToTreeObject(widgetId, key, type, itemId) {
      if (!root) return;
      var center = root.querySelector(".qb-center");
      var target = null;
      if (type === "control") {
        Array.prototype.some.call(root.querySelectorAll(".qb-m[data-n][data-k]"), function (n) {
          if (n.dataset.n === widgetId && n.dataset.k === key) { target = n; return true; }
          return false;
        });
      } else if (type === "text") {
        Array.prototype.some.call(root.querySelectorAll(".qb-free-text[data-card][data-text-id]"), function (n) {
          if (n.dataset.card === widgetId && n.dataset.textId === itemId) { target = n; return true; }
          return false;
        });
      } else if (type === "image") {
        Array.prototype.some.call(root.querySelectorAll(".qb-image[data-card][data-image-id]"), function (n) {
          if (n.dataset.card === widgetId && n.dataset.imageId === itemId) { target = n; return true; }
          return false;
        });
      }
      if (target && center) {
        var cr = center.getBoundingClientRect(), tr = target.getBoundingClientRect();
        center.scrollTop += tr.top - cr.top - (cr.height - tr.height) / 2;
        center.scrollLeft += tr.left - cr.left - (cr.width - tr.width) / 2;
      }
    }
    function itemRow(level, label, kind, hidden, onToggle, onDelete, canDelete, onSelect, protectedItem, dragList, dragItem, widgetId, objectType, objectKey, itemId, selected) {
      var r = el("div", "qb-lay qb-tree-object qb-tree-object-row" + (protectedItem ? " protected" : "") + (selected ? " selected" : ""));
      r.style.paddingLeft = (8 + level * 14) + "px";
      r.dataset.widget = widgetId || ""; r.dataset.objectType = objectType || ""; r.dataset.objectKey = objectKey || itemId || "";
      var dot = el("span", "qb-lt", "·");
      var meta = el("span", "qb-tree-object-meta");
      var nm = el("span", "nm", label); nm.title = label;
      if (dragItem && typeof dragItem === "object" && (Object.prototype.hasOwnProperty.call(dragItem, "text") || Object.prototype.hasOwnProperty.call(dragItem, "name"))) {
        nm.title = "Double-click to rename";
        nm.ondblclick = function (e) { e.stopPropagation(); renameInline(nm, dragItem, Object.prototype.hasOwnProperty.call(dragItem, "text") ? "text" : "name"); };
      }
      var tk = el("span", "qb-tree-object-type", String(kind || "OBJECT").toUpperCase());
      meta.appendChild(nm); meta.appendChild(tk);
      r.appendChild(dot); r.appendChild(meta);
      var vis = el("button", "qb-visibility", hidden ? "○" : "◉");
      vis.type = "button"; vis.title = hidden ? "Show" : "Hide";
      vis.onclick = function (e) { e.stopPropagation(); snapshot(); onToggle(); draw(); };
      r.appendChild(vis);
      if (onDelete) {
        var del = el("button", "qb-tree-delete", "×"); del.type = "button"; del.title = canDelete ? "Delete" : "Imported UCI objects are protected"; del.disabled = !canDelete;
        del.onclick = function (e) { e.stopPropagation(); if (!canDelete) return; snapshot(); onDelete(); draw(); };
        r.appendChild(del);
      }
      r.onclick = function (e) { if (e.target === vis || e.target.classList.contains("qb-tree-delete")) return; if (onSelect) onSelect(); if (objectType) scrollToTreeObject(widgetId, objectKey, objectType, itemId); };
      if (Array.isArray(dragList) && dragItem) {
        r.draggable = true;
        r.ondragstart = function (e) { e.stopPropagation(); treeItemDrag = { list:dragList, item:dragItem }; e.dataTransfer.effectAllowed = "move"; e.dataTransfer.setData("text/plain", "qb-tree-object"); r.classList.add("dragging"); };
        r.ondragend = function () { treeItemDrag = null; r.classList.remove("dragging"); clearMarks(); };
        r.ondragover = function (e) { if (!treeItemDrag || treeItemDrag.list !== dragList || treeItemDrag.item === dragItem) return; e.preventDefault(); e.stopPropagation(); markDrop(r, firstHalf(e, r, "y"), "y"); };
        r.ondragleave = function (e) { if (!r.contains(e.relatedTarget)) { delete r.dataset.drop; delete r.dataset.axis; } };
        r.ondrop = function (e) {
          if (!treeItemDrag || treeItemDrag.list !== dragList || treeItemDrag.item === dragItem) return;
          e.preventDefault(); e.stopPropagation(); var moving = treeItemDrag.item, before = firstHalf(e, r, "y"); treeItemDrag = null; clearMarks();
          snapshot(); var from = dragList.indexOf(moving), to = dragList.indexOf(dragItem); if (from < 0 || to < 0) return;
          dragList.splice(from, 1); to = dragList.indexOf(dragItem); dragList.splice(before ? to : to + 1, 0, moving); draw();
        };
      }
      tree.appendChild(r);
      return r;
    }
    function placeOnLayer(d, pg, vw) {
      if (!d || !pg || !vw) return;
      snapshot();
      activePageId = pg.id; activeViewId = vw.id; activeOverlayId = "";
      if (d.t === "comp") {
        delete L.hide.components[d.n];
        V_ = buildView();
        var placed = placeModuleOnCanvas(d.n);
        if (!placed) { toast("This Code Name has no placeable controls."); histByMode[viewMode].pop(); return; }
      } else if (d.t === "ctl") {
        var src = findComp(d.n);
        if (src) {
          moveControlsToNewWidget(d.n, inOrder(src, d.ks));
          var wid = sel && sel.c;
          if (wid && L.widgets[wid]) { compOpt(wid, "x", 30); compOpt(wid, "y", 30); }
        }
      } else if (d.t === "text" || d.t === "image" || d.t === "video" || d.t === "line" || d.t === "nav" || d.t === "graph") {
        dropNewItem(d, 30, 30, true);
      }
      draw();
    }
    function addDropTarget(r, pg, vw) {
      r.addEventListener("dragover", function (e) { if (dragging) { e.preventDefault(); r.dataset.drop = "on"; } });
      r.addEventListener("dragleave", function () { delete r.dataset.drop; });
      r.addEventListener("drop", function (e) { if (!dragging) return; e.preventDefault(); e.stopPropagation(); delete r.dataset.drop; var d = dragging; dragging = null; placeOnLayer(d, pg, vw); });
    }
    var treeWidgetDrag = null;
    function reorderTreeWidget(pg, vw, from, to, before) {
      if (from === to) return false;
      var ids = keys(L.widgets).filter(function(id){return widgetIn(pg,vw,id);}).sort(function(a,b){return zOf(b)-zOf(a);});
      var fi=ids.indexOf(from), ti=ids.indexOf(to); if(fi<0||ti<0)return false;
      ids.splice(fi,1); ti=ids.indexOf(to); ids.splice(before?ti:ti+1,0,from);
      ids.forEach(function(id,i){compOpt(id,"z",10+ids.length-i);}); return true;
    }
    function addWidgetChildren(pg, vw, id, level) {
      var card = L.widgets[id], co = L.comp[id] || {}, hidden = !visible(id);
      if (!card || !widgetIn(pg, vw, id)) return;
      if (co.uciLayer) {
        (card.texts || []).forEach(function(t){
          var st=t.uciStyle || {}, isHidden=!!st.hidden;
          var bound=(card.uci || []).filter(function(e){return e.id===t.uciId;})[0];
          var alias=bound && bound.on ? bound.base+"::"+bound.ctl : "";
          itemRow(level, t.text || t.uciId || "UCI object", t.uciKind || "object", isHidden,
            function(){st.hidden=!isHidden;t.uciStyle=st;}, null, false,
            function(){if(alias){setSel({c:id,ks:[alias]});}else{selectTextOnly(id,t);}}, true,
            card.texts,t,id,"text",t.id,t.id,isExtraSel("text",id,t.id) || (!!alias && isSel(id,alias)));
        });
        return;
      }
      var modules = card.modules || [];
      var hasChildren = modules.length || (card.texts || []).length || (card.images || []).length;
      var label = co.uciLayer ? (co.uciLayerName || co.title || "Imported Layer") : (modules.length === 1 ? modules[0].base : (co.title || id));
      var parentSelected = (!!sel && sel.c === id) || selectedModules.some(function(x){return x.c===id;}) || selExtra.some(function(x){return x.c===id;}) || (!!selectedImage && selectedImage.c===id);
      var parent = el("div", "qb-lay qb-tree-object" + (hidden ? " qb-layer-hidden" : "") + (parentSelected ? " selected" : ""));
      parent.dataset.widget = id; parent.dataset.objectType = "parent";
      parent.style.paddingLeft = (8 + level * 14) + "px";
      var toggle = el("span", "qb-lt", hasChildren ? (structOpen[id] === false ? "▸" : "▾") : "·");
      if (hasChildren) toggle.onclick = function (e) { e.stopPropagation(); structOpen[id] = structOpen[id] === false; draw(); };
      parent.appendChild(toggle);
      var parentMeta = el("span", "qb-tree-object-meta"), nm = el("span", "nm", label); nm.title = label;
      parentMeta.appendChild(nm); parentMeta.appendChild(el("span", "qb-tree-object-type", "OBJECT")); parent.appendChild(parentMeta);
      var eye = el("button", "qb-visibility", hidden ? "○" : "◉"); eye.type="button"; eye.title=hidden ? "Show" : "Hide";
      eye.onclick=function(e){e.stopPropagation();snapshot();if(hidden)delete L.hide.components[id];else L.hide.components[id]=true;draw();}; parent.appendChild(eye);
      var del = el("button", "qb-tree-delete", "×"); del.type="button"; del.title=co.uciLayer ? "Imported UCI layer is protected" : "Delete object"; del.disabled=!!co.uciLayer;
      del.onclick=function(e){e.stopPropagation();if(co.uciLayer)return;snapshot();deleteCanvasWidget(id);draw();}; parent.appendChild(del);
      parent.onclick = function (e) { if (e.target === eye || e.target === del || e.target === toggle) return; setSel({c:id,ks:[]}); };
      parent.draggable = true;
      parent.ondragstart = function(e){ e.stopPropagation(); treeWidgetDrag={pg:pg,vw:vw,id:id}; e.dataTransfer.effectAllowed="move"; e.dataTransfer.setData("text/plain","qb-tree-widget"); parent.classList.add("dragging"); };
      parent.ondragend = function(){treeWidgetDrag=null;parent.classList.remove("dragging");clearMarks();};
      parent.ondragover = function(e){if(!treeWidgetDrag||treeWidgetDrag.pg!==pg||treeWidgetDrag.vw!==vw||treeWidgetDrag.id===id)return;e.preventDefault();e.stopPropagation();markDrop(parent,firstHalf(e,parent,"y"),"y");};
      parent.ondragleave = function(e){if(!parent.contains(e.relatedTarget)){delete parent.dataset.drop;delete parent.dataset.axis;}};
      parent.ondrop = function(e){if(!treeWidgetDrag||treeWidgetDrag.pg!==pg||treeWidgetDrag.vw!==vw||treeWidgetDrag.id===id)return;e.preventDefault();e.stopPropagation();var d=treeWidgetDrag,before=firstHalf(e,parent,"y");treeWidgetDrag=null;clearMarks();snapshot();if(reorderTreeWidget(pg,vw,d.id,id,before))draw();};
      tree.appendChild(parent);
      if (structOpen[id] === false) return;
      modules.forEach(function(m){
        var base = m.base, single = modules.length === 1, modOpen = structOpen[id+"::"+base] !== false;
        if (!single) {
          var mr = el("div", "qb-lay qb-tree-object qb-tree-module"); mr.style.paddingLeft=(8+(level+1)*14)+"px";
          var mt=el("span","qb-lt",modOpen?"▾":"▸"); mt.onclick=function(e){e.stopPropagation();structOpen[id+"::"+base]=!modOpen;draw();};
          mr.appendChild(mt); var mm=el("span","qb-tree-object-meta"), mn=el("span","nm",base);mn.title=base;mm.appendChild(mn);mm.appendChild(el("span","qb-tree-object-type","CODE NAME"));mr.appendChild(mm);tree.appendChild(mr);
        }
        if(modOpen) (m.controls||[]).forEach(function(k){
          var key=base+"::"+k, h=ctlHidden(id,key);
          itemRow(single?level+1:level+2,k,"CONTROL",h,function(){setCtlHidden(id,key,!h);},function(){deleteModules([{c:id,k:key}]);},true,function(){setSel({c:id,ks:[key]});},false,
            m.controls, k, id, "control", key, "", selectedModules.some(function(x){return x.c===id&&x.k===key;}) || (!!sel&&sel.c===id&&has(sel.ks,key)));
        });
      });
      (card.texts || []).forEach(function(t){
        var be=t.uci && (card.uci||[]).filter(function(e){return e.id===t.uciId;})[0], alias=be&&be.on?be.base+"::"+be.ctl:"";
        itemRow(level+1,t.text || t.uciId || "Text",t.uciKind || "TEXT",!!(t.hidden || (t.uciStyle && t.uciStyle.hidden)),
          function(){if(t.uciStyle){t.uciStyle.hidden=!t.uciStyle.hidden;}else{t.hidden=!t.hidden;}},
          function(){card.texts=card.texts.filter(function(x){return x!==t;});},!t.protected,
          function(){if(alias){setSel({c:id,ks:[alias]});}else{selectTextOnly(id,t);}},!!t.protected,
          card.texts,t,id,alias?"control":"text",alias||t.id,t.id,
          (alias && isSel(id,alias)) || (!alias && isExtraSel("text",id,t.id)));
      });
      (card.images || []).forEach(function(im){ var kind=im.type|| (im.streamType?"VIDEO":im.navKind?"SWITCHER":im.src?"IMAGE":"GRAPHIC"); itemRow(level+1,im.name||im.alt||im.src||kind,kind,!!im.hidden,function(){im.hidden=!im.hidden;},function(){card.images=card.images.filter(function(x){return x!==im;});},!im.protected,function(){setSel({c:id,ks:[]});selectedImage={c:id,id:im.id};markSel();},!!im.protected,
        card.images,im,id,"image",im.id,im.id,!!selectedImage&&selectedImage.c===id&&selectedImage.id===im.id); });
    }
    L.structure.pages.forEach(function(pg){
      var pageRow=el("div","qb-lay qb-tree-page"+(pg.id===activePageId?" cur":""));
      pageRow.style.paddingLeft="6px";
      var pageKids=pg.views.length>0, pToggle=el("span","qb-lt",pageKids?(structOpen[pg.id]===false?"▸":"▾"):"·");
      if(pageKids)pToggle.onclick=function(e){e.stopPropagation();structOpen[pg.id]=structOpen[pg.id]===false;draw();};
      pageRow.appendChild(pToggle);pageRow.appendChild(el("span","qb-tk","P"));var pn=el("span","nm",pg.name);pn.title="Double-click to rename";pn.ondblclick=function(e){e.stopPropagation();renameInline(pn,pg,"name");};pageRow.appendChild(pn);
      pageRow.draggable = true;
      pageRow.ondragstart = function(e){e.stopPropagation();treeItemDrag={list:L.structure.pages,item:pg};e.dataTransfer.effectAllowed="move";e.dataTransfer.setData("text/plain","qb-tree-page");pageRow.classList.add("dragging");};
      pageRow.ondragend = function(){treeItemDrag=null;pageRow.classList.remove("dragging");clearMarks();};
      pageRow.ondragover = function(e){if(!treeItemDrag||treeItemDrag.list!==L.structure.pages||treeItemDrag.item===pg)return;e.preventDefault();e.stopPropagation();markDrop(pageRow,firstHalf(e,pageRow,"y"),"y");};
      pageRow.ondragleave = function(e){if(!pageRow.contains(e.relatedTarget)){delete pageRow.dataset.drop;delete pageRow.dataset.axis;}};
      pageRow.ondrop = function(e){if(!treeItemDrag||treeItemDrag.list!==L.structure.pages||treeItemDrag.item===pg)return;e.preventDefault();e.stopPropagation();var moving=treeItemDrag.item,before=firstHalf(e,pageRow,"y");treeItemDrag=null;clearMarks();snapshot();var a=L.structure.pages,from=a.indexOf(moving),to=a.indexOf(pg);if(from>=0&&to>=0){a.splice(from,1);to=a.indexOf(pg);a.splice(before?to:to+1,0,moving);draw();}};
      var pv=el("button","qb-visibility",pg.hidden?"○":"◉");pv.type="button";pv.title=pg.hidden?"Show Page":"Hide Page";pv.onclick=function(e){e.stopPropagation();snapshot();pg.hidden=!pg.hidden;draw();};pageRow.appendChild(pv);
      var pd=el("button","qb-tree-delete","×");pd.type="button";pd.title="Delete Page";pd.disabled=L.structure.pages.length<=1;pd.onclick=function(e){e.stopPropagation();deletePage(pg);};pageRow.appendChild(pd);
      pageRow.onclick=function(e){if(e.target===pv||e.target===pd||e.target===pToggle)return;var changed=activePageId!==pg.id||activeViewId!==pg.views[0].id;activePageId=pg.id;activeViewId=pg.views[0].id;activeOverlayId="";selectedWidgets=[];if(changed)draw();};
      addDropTarget(pageRow, pg, pg.views[0]);
      tree.appendChild(pageRow);
      if(structOpen[pg.id]===false)return;
      pg.views.forEach(function(vw){
        var ids=widgetIds.filter(function(id){return widgetIn(pg,vw,id);});
        var layerRow=el("div","qb-lay qb-tree-layer"+(vw.id===activeViewId&&pg.id===activePageId?" cur":""));layerRow.style.paddingLeft="22px";
        var lt=el("span","qb-lt",(ids.length?(structOpen[vw.id]===false?"▸":"▾"):"·"));if(ids.length)lt.onclick=function(e){e.stopPropagation();structOpen[vw.id]=structOpen[vw.id]===false;draw();};
        layerRow.appendChild(lt);layerRow.appendChild(el("span","qb-tk","L"));var ln=el("span","nm",vw.name);ln.title="Double-click to rename";ln.ondblclick=function(e){e.stopPropagation();renameInline(ln,vw,"name");};layerRow.appendChild(ln);
        layerRow.draggable = true;
        layerRow.ondragstart = function(e){e.stopPropagation();treeItemDrag={list:pg.views,item:vw};e.dataTransfer.effectAllowed="move";e.dataTransfer.setData("text/plain","qb-tree-view");layerRow.classList.add("dragging");};
        layerRow.ondragend = function(){treeItemDrag=null;layerRow.classList.remove("dragging");clearMarks();};
        layerRow.ondragover = function(e){if(!treeItemDrag||treeItemDrag.list!==pg.views||treeItemDrag.item===vw)return;e.preventDefault();e.stopPropagation();markDrop(layerRow,firstHalf(e,layerRow,"y"),"y");};
        layerRow.ondragleave = function(e){if(!layerRow.contains(e.relatedTarget)){delete layerRow.dataset.drop;delete layerRow.dataset.axis;}};
        layerRow.ondrop = function(e){if(!treeItemDrag||treeItemDrag.list!==pg.views||treeItemDrag.item===vw)return;e.preventDefault();e.stopPropagation();var moving=treeItemDrag.item,before=firstHalf(e,layerRow,"y");treeItemDrag=null;clearMarks();snapshot();var a=pg.views,from=a.indexOf(moving),to=a.indexOf(vw);if(from>=0&&to>=0){a.splice(from,1);to=a.indexOf(vw);a.splice(before?to:to+1,0,moving);draw();}};
        var lv=el("button","qb-visibility",vw.hidden?"○":"◉");lv.type="button";lv.title=vw.hidden?"Show Layer":"Hide Layer";lv.onclick=function(e){e.stopPropagation();snapshot();vw.hidden=!vw.hidden;draw();};layerRow.appendChild(lv);
        var ld=el("button","qb-tree-delete","×");ld.type="button";ld.title="Delete Layer";ld.disabled=pg.views.length<=1;ld.onclick=function(e){e.stopPropagation();deleteView(pg,vw);};layerRow.appendChild(ld);
        layerRow.onclick=function(e){if(e.target===lv||e.target===ld||e.target===lt)return;var changed=activePageId!==pg.id||activeViewId!==vw.id;activePageId=pg.id;activeViewId=vw.id;activeOverlayId="";selectedWidgets=[];if(changed)draw();};
        addDropTarget(layerRow,pg,vw);tree.appendChild(layerRow);
        if(structOpen[vw.id]===false)return;
        ids.forEach(function(id){addWidgetChildren(pg,vw,id,2);});
      });
    });
    s.appendChild(tree);
    var pgNow=structurePage(),vwNow=structureView();
    function iconEditor(label, node) {
      if (!node) return;
      var row = el("div", "qb-switcher-icon-row");
      row.appendChild(el("span", "qb-hint", label));
      row.appendChild(el("span", "qb-switcher-icon-current", node.icon ? ((node.iconFont || "") + " · " + node.icon) : "No icon"));
      var pick = el("button", null, "Choose icon");
      pick.type = "button";
      pick.onclick = function () { openIconPicker(node.iconFont || "", function (family, code) {
        snapshot(); node.icon = code; node.iconFont = family; draw();
      }); };
      var clear = el("button", null, "Clear");
      clear.type = "button"; clear.disabled = !node.icon;
      clear.onclick = function () { snapshot(); delete node.icon; delete node.iconFont; draw(); };
      row.append(pick, clear); s.appendChild(row);
    }
    s.appendChild(el("div", "qb-switcher-icon-head", "Switcher button icons"));
    iconEditor("Current Page", pgNow);
    iconEditor("Current Layer", vwNow);
    s.appendChild(btnRow([
      {t:"+ Page",title:"Add Page",fn:function(){addPage(null);}},
      {t:"+ Layer",title:"Add Layer to current Page",fn:function(){addView(pgNow,null);}}
    ]));
    pane.appendChild(s);
  }

  // ---------- layers panel (front-to-back order, lock, quick select) ----------
  var layerOpen = {};
  function zOf(n) { var z = Number((L.comp[n] || {}).z); return z > 0 ? z : 10; }
  function moveLayer(n, dir) {   // dir +1 = one step to the front
    var asc = compNames().filter(function (x) { return inActiveScope(x); }).sort(function (a, b) { return zOf(a) - zOf(b); }), i = asc.indexOf(n), j = i + dir;
    if (i < 0 || j < 0 || j >= asc.length) return;
    asc[i] = asc[j]; asc[j] = n;
    asc.forEach(function (m, idx) { compOpt(m, "z", 10 + idx); });
  }
  var LOCK_SVG = {
    closed: '<svg viewBox="0 0 16 16" width="14" height="14" aria-hidden="true"><rect x="3" y="7" width="10" height="7" rx="1.5" fill="currentColor"/><path d="M5 7V5a3 3 0 0 1 6 0v2" fill="none" stroke="currentColor" stroke-width="1.6"/></svg>',
    open: '<svg viewBox="0 0 16 16" width="14" height="14" aria-hidden="true"><rect x="3" y="7" width="10" height="7" rx="1.5" fill="currentColor"/><path d="M5 7V5a3 3 0 0 1 5.8-1" fill="none" stroke="currentColor" stroke-width="1.6"/></svg>'
  };
  function lockBtn(on, fn) {
    var b = el("button", "qb-lockbtn " + (on ? "locked" : "open"));
    b.innerHTML = on ? LOCK_SVG.closed : LOCK_SVG.open;
    b.type = "button"; b.title = on ? "Locked: click to unlock" : "Unlocked: click to lock";
    b.onclick = function (e) { e.stopPropagation(); snapshot(); fn(!on); draw(); };
    return b;
  }
  // Layers list: drop a row before / after another row (top = front)
  var layerDrag = null;
  function reorderLayer(from, to, before) {
    var desc = compNames().filter(function (x) { return inActiveScope(x); }).sort(function (x, y) { return zOf(y) - zOf(x); });
    if (from === to || desc.indexOf(from) < 0 || desc.indexOf(to) < 0) return false;
    desc.splice(desc.indexOf(from), 1);
    var j = desc.indexOf(to);
    desc.splice(before ? j : j + 1, 0, from);
    desc.forEach(function (m, idx) { compOpt(m, "z", 10 + desc.length - 1 - idx); });
    return true;
  }
  function drawLayers(pane) {
    var s = el("div", "qb-sc");
    s.appendChild(el("h3", null, "Objects"));
    s.appendChild(el("p", "qb-hint", "Canvas stacking order (z-index). Drag objects on the canvas to arrange them."));
    var names = compNames().filter(function (n) { return inActiveScope(n); }).sort(function (a, b) { return zOf(b) - zOf(a); });
    if (!names.length) s.appendChild(el("p", "qb-hint", "No widgets on the canvas."));
    names.forEach(function (n) {
      var o = L.comp[n] || {}, free = !!L.widgets[n], hidden = !visible(n);
      var r = el("div", "qb-lay" + (sel && sel.c === n && !sel.ks.length ? " sel" : "") + (hidden ? " qb-layer-hidden" : ""));
      var tg = el("span", "qb-lt", free ? (layerOpen[n] ? "\u25BE" : "\u25B8") : "\u25AA");
      if (free) tg.onclick = function () { layerOpen[n] = !layerOpen[n]; draw(); };
      var nm = el("span", "nm", ttl(n) + (assignmentOf(n).all ? "  [All]" : (assignmentOf(n).overlayId ? "  [Overlay]" : ""))); nm.title = n;
      nm.onclick = function () { setSel({ c: n, ks: [] }); };
      var up = el("button", null, "\u25B2"), dn = el("button", null, "\u25BC");
      up.type = dn.type = "button"; up.title = "Bring forward"; dn.title = "Send backward";
      up.onclick = function () { snapshot(); moveLayer(n, 1); draw(); };
      dn.onclick = function () { snapshot(); moveLayer(n, -1); draw(); };
      r.appendChild(tg); r.appendChild(nm);
      var eye = el("button", "qb-layer-eye", hidden ? "○" : "◉"); eye.type="button"; eye.title=hidden ? "Show layer" : "Hide layer";
      eye.onclick=function(ev){ev.stopPropagation();snapshot();if(hidden)delete L.hide.components[n];else L.hide.components[n]=true;draw();}; r.appendChild(eye);
      r.appendChild(up); r.appendChild(dn);
      r.appendChild(lockBtn(!!o.lock, function (v) { compOpt(n, "lock", v); }));
      r.draggable = true;
      r.ondragstart = function (e) {
        e.stopPropagation();
        layerDrag = n;
        e.dataTransfer.effectAllowed = "move";
        e.dataTransfer.setData("application/x-qb-layer", n);
        r.classList.add("dragging");
      };
      r.ondragend = function () { layerDrag = null; r.classList.remove("dragging"); clearMarks(); };
      r.ondragover = function (e) {
        if (!layerDrag || layerDrag === n) return;
        e.preventDefault(); e.stopPropagation();
        e.dataTransfer.dropEffect = "move";
        markDrop(r, firstHalf(e, r, "y"), "y");
      };
      r.ondragleave = function (e) { if (!r.contains(e.relatedTarget)) { delete r.dataset.drop; delete r.dataset.axis; } };
      r.ondrop = function (e) {
        if (!layerDrag || layerDrag === n) return;
        e.preventDefault(); e.stopPropagation();
        var from = layerDrag, before = firstHalf(e, r, "y");
        layerDrag = null; clearMarks();
        snapshot();
        if (reorderLayer(from, n, before)) draw();
      };
      s.appendChild(r);
      if (!free || !layerOpen[n]) return;
      var card = L.widgets[n], c = findComp(n);
      function sub(label, on, pick, setLock) {
        var q = el("div", "qb-lay sub"), t = el("span", "nm", label);
        t.onclick = pick; q.appendChild(t); q.appendChild(lockBtn(on, setLock)); s.appendChild(q);
      }
      if (c) ctlNames(c).filter(function (k) { return !ctlHidden(n, k); }).forEach(function (k) {
        var p = card.positions[k] || {};
        sub((ctlOptsOf(n, k).label || ctlData(n, k)._labelName || k) + (p.grp ? "  [" + p.grp + "]" : ""), !!p.lock,
          function () { setSel({ c: n, ks: [k] }); },
          function (v) { var q = card.positions[k] = card.positions[k] || {}; setOrDel(q, "lock", v); });
      });
      card.texts.forEach(function (t) {
        var be = t.uci && (card.uci || []).filter(function(e){return e.id === t.uciId;})[0];
        var alias = be && be.on ? be.base + "::" + be.ctl : "";
        var locked = alias ? !!ctlOptsOf(n,alias).locked : !!t.lock;
        sub((t.uci ? "UCI: " + (t.uciId || t.text) + (alias ? "  [bound]" : "") : "T: " + String(t.text || "").slice(0, 18)) + (t.grp ? "  [" + t.grp + "]" : ""), locked,
          function () { if (alias) setSel({ c:n, ks:[alias] }); else { setSel({ c: n, ks: [] }); if (t.uci) selectTextOnly(n,t); } },
          function (v) { setOrDel(t, "lock", v); if (alias) ctlOpt(n,alias,"locked",v); });
      });
      card.images.forEach(function (im, i) {
        sub("Image " + (i + 1) + (im.grp ? "  [" + im.grp + "]" : ""), !!im.lock,
          function () { setSel({ c: n, ks: [] }); selectedImage = { c: n, id: im.id }; markSel(); var rp = root && root.querySelector(".qb-right"); if (rp) drawRight(rp); },
          function (v) { setOrDel(im, "lock", v); });
      });
    });
    pane.appendChild(s);
  }

  // ---------- templates (stored in layout.templates, so they are saved and exported with the layout) ----------
  var tplTarget = {};
  function saveTemplate(n, name) {
    var o = clone(L.comp[n] || {});
    ["x", "y", "z", "lock"].forEach(function (k) { delete o[k]; });
    var card = L.widgets[n], tid = "T" + Date.now().toString(36);
    L.templates[tid] = { name: name, src: card.modules[0] ? card.modules[0].base : "", comp: o, widget: clone(card), ctl: clone(L.ctl[n] || {}) };
  }
  // target = Code Name that replaces the template's main Code Name ("" = as saved)
  function placeTemplate(tid, target) {
    var t = L.templates[tid];
    if (!t) return null;
    var px = 40, py = 40, guard = 0;
    while (guard++ < 60 && compNames().filter(visible).some(function (m) { var o = L.comp[m] || {}; return Number(o.x) === px && Number(o.y) === py; })) { px += 30; py += 30; }
    var id = newWidget(px, py), card = L.widgets[id], tc = t.widget || t.card || {}, placed = 0, skipped = 0;
    var comp = clone(t.comp || {});
    comp.x = px; comp.y = py; comp.title = target || comp.title || t.name;
    if (target && comp.graphSrc === t.src) comp.graphSrc = target;
    L.comp[id] = comp;
    (tc.modules || []).forEach(function (m) {
      var nb = target && m.base === t.src ? target : m.base, src = realOf(nb);
      if (!src) { skipped += m.controls.length; return; }
      var have = src.controls.map(function (c) { return c.Name; });
      var names = m.controls.filter(function (k) { return has(have, k); });
      skipped += m.controls.length - names.length;
      if (!names.length) return;
      addModuleToWidget(id, nb, names);
      names.forEach(function (k) {
        var ok = m.base + "::" + k, nk = nb + "::" + k;
        if (tc.positions && tc.positions[ok]) card.positions[nk] = clone(tc.positions[ok]);
        if (t.ctl && t.ctl[ok]) (L.ctl[id] = L.ctl[id] || {})[nk] = clone(t.ctl[ok]);
        placed++;
      });
    });
    card.texts = clone(tc.texts || []).map(function (x, i) { x.id = id + "-text-" + (i + 1); return x; });
    card.images = clone(tc.images || []).map(function (x, i) { x.id = id + "-image-" + Date.now() + "-" + i; return x; });
    var gmap = {};   // global group ids of the template get new ids
    function regroup(o) { if (o && o.grp && grpGlobal(o.grp)) { gmap[o.grp] = gmap[o.grp] || newGroupId(); o.grp = gmap[o.grp]; } }
    regroup(comp); keys(card.positions).forEach(function (k) { regroup(card.positions[k]); }); card.texts.forEach(regroup); card.images.forEach(regroup);
    sel = { c: id, ks: [] };
    return { placed: placed, skipped: skipped };
  }
  function drawTemplates(pane) {
    var s = el("div", "qb-sc");
    s.appendChild(el("h3", null, "Templates"));
    s.appendChild(el("p", "qb-hint", "Save the selected widget (modules, settings, text, images and video) and place it again, optionally for another Code Name."));
    var save = el("button", null, "Save selected widget as template");
    save.type = "button";
    save.onclick = function () {
      if (!sel || !L.widgets[sel.c]) { toast("Select a canvas widget first."); return; }
      var nm = window.prompt("Template name", ttl(sel.c));
      if (!nm || !nm.trim()) return;
      snapshot(); saveTemplate(sel.c, nm.trim().slice(0, 60)); draw();
      toast("Template saved. Press Save to store it on the Core.");
    };
    s.appendChild(save);
    var ids = keys(L.templates);
    if (!ids.length) s.appendChild(el("p", "qb-hint", "No templates yet."));
    ids.forEach(function (tid) {
      var t = L.templates[tid], box = el("div", "qb-tpl"), hd = el("div", "qb-tpl-h");
      hd.appendChild(el("b", null, t.name || tid));
      hd.appendChild(el("span", "small", ((t.widget || t.card) && (t.widget || t.card).modules || []).reduce(function (a, m) { return a + m.controls.length; }, 0) + " modules"));
      box.appendChild(hd);
      var pick = el("select"), o0 = el("option", null, "As saved" + (t.src ? " (" + t.src + ")" : "")); o0.value = ""; pick.appendChild(o0);
      real.forEach(function (c) { var o = el("option", null, "For " + c.Name); o.value = c.Name; pick.appendChild(o); });
      pick.value = tplTarget[tid] || "";
      pick.onchange = function () { tplTarget[tid] = pick.value; };
      box.appendChild(pick);
      var row = el("div", "qb-brow"), place = el("button", null, "Place"), del = el("button", null, "Delete");
      place.type = del.type = "button";
      place.onclick = function () {
        snapshot();
        var r = placeTemplate(tid, tplTarget[tid] || "");
        draw();
        if (r) toast("Template placed: " + r.placed + " module(s)" + (r.skipped ? ", " + r.skipped + " skipped (not found in the Code Name)." : "."));
      };
      del.onclick = function () { if (!confirm("Delete the template \"" + (t.name || tid) + "\"?")) return; snapshot(); delete L.templates[tid]; draw(); };
      row.appendChild(place); row.appendChild(del); box.appendChild(row);
      s.appendChild(box);
    });
    pane.appendChild(s);
  }

  // ---------- module clipboard (Ctrl+C / Ctrl+V between free widgets) and select all (Ctrl+A) ----------
  var modClip = null;
  function copyModules() {
    var list = selectedModuleEntries().filter(function (m) { return L.widgets[m.c] && String(m.k).indexOf("::") >= 0; });
    if (!list.length) { toast("Select modules inside a canvas widget first."); return; }
    modClip = list.map(function (m) {
      var at = m.k.indexOf("::");
      return { base: m.k.slice(0, at), name: m.k.slice(at + 2), opts: clone(ctlOptsOf(m.c, m.k)), pos: clone(L.widgets[m.c].positions[m.k] || {}) };
    });
    toast(modClip.length + " module(s) copied. Select another widget and press Ctrl+V.");
  }
  function pasteModules() {
    if (!modClip) { toast("Copy modules first (Ctrl+C)."); return; }
    if (!sel || !L.widgets[sel.c]) { toast("Select a canvas widget to paste into."); return; }
    var dst = sel.c, card = L.widgets[dst], done = [];
    snapshot();
    modClip.forEach(function (c) {
      var key = c.base + "::" + c.name;
      if (card.modules.some(function (m) { return m.base === c.base && has(m.controls, c.name); })) return;
      addModuleToWidget(dst, c.base, [c.name]);
      if (keys(c.opts).length) (L.ctl[dst] = L.ctl[dst] || {})[key] = clone(c.opts);
      card.positions[key] = Object.assign({}, c.pos, { x: (Number(c.pos.x) || 8) + 20, y: (Number(c.pos.y) || 0) + 20 });
      delete card.positions[key].grp;
      done.push({ c: dst, k: key });
    });
    if (!done.length) { histByMode[viewMode].pop(); toast("These modules are already in this widget. Select another widget."); return; }
    selectedModules = done; selectedImage = null; selExtra = [];
    sel = { c: dst, ks: done.map(function (m) { return m.k; }) };
    draw();
    toast(done.length + " module(s) pasted.");
  }
  function selectAllModules() {
    // Select every visible canvas object: module controls, text boxes, images/video/shapes and graphs.
    var mods = [], extras = [], seenM = {}, seenE = {}, renderedText = {}, renderedImages = {};
    Array.prototype.forEach.call(root.querySelectorAll(".qb-free-text[data-card][data-text-id]"), function (node) {
      renderedText[node.dataset.card + "\u0000" + node.dataset.textId] = true;
    });
    Array.prototype.forEach.call(root.querySelectorAll(".qb-image[data-card][data-image-id]"), function (node) {
      renderedImages[node.dataset.card + "\u0000" + node.dataset.imageId] = true;
    });
    compNames().filter(function (n) { return visible(n) && inActiveScope(n); }).forEach(function (n) {
      var c = findComp(n), card = L.widgets[n];
      if (!c) return;
      if (card) {
        ctlNames(c).filter(function (k) { return !ctlHidden(n, k) && !!rowNodeOf(n, k); }).forEach(function (k) {
          var key = n + "\u0000" + k;
          if (!seenM[key]) { seenM[key] = true; mods.push({ c: n, k: k }); }
        });
        card.texts.forEach(function (t) {
          var e = { c: n, t: "text", id: t.id }, key = n + "\u0000text\u0000" + t.id;
          if (!seenE[key] && renderedText[n + "\u0000" + t.id]) { seenE[key] = true; extras.push(e); }
        });
        card.images.forEach(function (im) {
          var e = { c: n, t: "img", id: im.id }, key = n + "\u0000img\u0000" + im.id;
          if (!seenE[key] && renderedImages[n + "\u0000" + im.id]) { seenE[key] = true; extras.push(e); }
        });
      }
      if (isGraphComp(n)) {
        var ge = { c: n, t: "graph" }, gk = n + "\u0000graph";
        if (!seenE[gk] && tileOf(n)) { seenE[gk] = true; extras.push(ge); }
      }
    });
    if (!mods.length && !extras.length) { toast("No canvas objects to select."); return; }
    setMixed(mods, extras);
    selectedWidgets = [];
    selectedImage = null;
    draw();
    toast((mods.length + extras.length) + " canvas object(s) selected.");
  }

  function copyProps() {
    var list = selectedModuleEntries();
    if (!list.length) { toast("Select a module first."); return; }
    var src = list[0], data = ctlData(src.c, src.k), pos = L.widgets[src.c] && L.widgets[src.c].positions[src.k];
    propsClipboard = {
      family: famOf(data),
      options: clone(ctlOptsOf(src.c, src.k)),
      size: pos ? { width: pos.width, height: pos.height, fill: pos.fill } : null
    };
    var pasteButton = root && root.querySelector(".qb-paste-props"); if (pasteButton) pasteButton.disabled = false;
    toast("Module properties copied.");
  }
  function pasteProps() {
    if (!propsClipboard) { toast("Copy module properties first."); return; }
    var list = selectedModuleEntries(), done = 0, skipped = 0;
    if (!list.length) { toast("Select one or more destination modules."); return; }
    snapshot();
    list.forEach(function (dst) {
      var data = ctlData(dst.c, dst.k);
      if (famOf(data) !== propsClipboard.family) { skipped++; return; }
      var old = ctlOptsOf(dst.c, dst.k), next = clone(propsClipboard.options);
      if (old.label !== undefined) next.label = old.label;
      if (old.note !== undefined) next.note = old.note;
      var bucket = L.ctl[dst.c] = L.ctl[dst.c] || {};
      if (keys(next).length) bucket[dst.k] = next; else delete bucket[dst.k];
      if (!keys(bucket).length) delete L.ctl[dst.c];
      if (L.widgets[dst.c] && propsClipboard.size) {
        L.widgets[dst.c].positions[dst.k] = Object.assign({}, L.widgets[dst.c].positions[dst.k] || {}, propsClipboard.size);
      }
      done++;
    });
    if (!done) histByMode[viewMode].pop();
    draw();
    toast("Properties pasted to " + done + " module(s)" + (skipped ? "; " + skipped + " incompatible module(s) skipped." : "."));
  }

  // Remove one or more selected canvas widgets without changing the underlying components.
  function removeCanvasWidget(n) {
    var c = findComp(n);
    if (!c || (L.comp[n] || {}).lock) return;
    if (L.widgets[n]) deleteCanvasWidget(n);
    else if (c.group) dropGroup(n);
    else L.hide.components[n] = true;
  }
  function removeSelectedWidgets() {
    var names = selectedWidgets.length ? selectedWidgets.slice() : (sel ? [sel.c] : []);
    if (!names.length) return;
    snapshot();
    names.forEach(removeCanvasWidget);
    selectedWidgets = []; sel = null; draw();
    toast("Removed " + names.length + " module(s) from the canvas.");
  }
  function removeAllCodeNames() {
    if (!confirm("Remove ALL objects from the canvas (modules, controls, text, images, video, shapes and graphs)? Source CodeName components and controls will not be deleted.")) return;
    snapshot();
    keys(L.groups).forEach(dropGroup);   // controls go back to their CodeName
    keys(L.widgets).forEach(function (id) {
      purgeOther(id);
      delete L.widgets[id]; delete L.comp[id]; delete L.ctl[id];
    if (L.structure && L.structure.assignments) delete L.structure.assignments[id];
      delete L.hide.components[id]; delete L.hide.controls[id]; delete L.order.controls[id];
    });
    L.order.components = L.order.components.filter(function (n) { return !!realOf(n); });
    real.forEach(function (c) { L.hide.components[c.Name] = true; });
    selectedWidgets = []; selectedModules = []; selExtra = []; selectedImage = null; sel = null; draw();
    toast("All canvas objects removed.");
  }

  // After a module frame was resized: the widget itself follows the frame
  function fitWidget(n, k, w, h) {
    var c = findComp(n), kd = ctlData(n, k), ko = ctlOptsOf(n, k), kind = effKind(c, kd, ko);
    var fq = L.widgets[n].positions[k];
    if (kind !== "slider" && fq.fill === undefined) fq.fill = true;   // only when the user has not chosen yet; an explicit false stays   // buttons, meters, inputs stretch to the frame; faders stay off by default
    if (has(BTN, kind)) { ctlOpt(n, k, "btnW", ""); ctlOpt(n, k, "btnH", ""); }
    if (fq.fill) { ctlOpt(n, k, "modW", ""); ctlOpt(n, k, "modH", ""); }   // a separate module size would keep the widget from following the frame
    if (kind === "slider" && ko.orient === "knob") ctlOpt(n, k, "knobSize", Math.max(28, Math.min(160, Math.round(Math.min(w, h) - 12))));
    else if ((kind === "slider" || kind === "meter") && ko.orient === "vertical") ctlOpt(n, k, "sliderLen", Math.max(40, Math.min(1000, Math.round(h - 36))));
  }

  // ---------- module frame vs widget size ----------
  // The frame (positions.width / height) must be able to hold the widget. Frames grow when the widget type or
  // the module size changes and when a module is newly added; overflowing modules are outlined in red.
  var pendingGrow = [], seenMods = null;
  function queueGrow(n, k) {
    if (!L || !L.widgets[n]) return;
    for (var i = 0; i < pendingGrow.length; i++) if (pendingGrow[i].n === n && pendingGrow[i].k === k) return;
    pendingGrow.push({ n: n, k: k });
  }
  function naturalSize(row, fixedW) {   // size of the module with its content unconstrained
    var w0 = row.style.width, h0 = row.style.height;
    row.style.width = fixedW ? fixedW + "px" : "max-content"; row.style.height = "auto";
    var r = { w: Math.ceil(fixedW ? Math.max(fixedW, row.scrollWidth) : row.offsetWidth), h: Math.ceil(row.offsetHeight) };
    row.style.width = w0; row.style.height = h0;
    return r;
  }
  function growPending() {
    var changed = false;
    pendingGrow.splice(0).forEach(function (g) {
      var row = rowNodeOf(g.n, g.k), card = L.widgets[g.n], p = card && card.positions[g.k];
      if (!row || !card) return;
      p = card.positions[g.k] = card.positions[g.k] || {};
      var ds = defSize(g.n, g.k), w = Number(p.width) || ds.w, h = Number(p.height) || ds.h, nat = fitSize(g.n, g.k, row, w);
      var nw = Math.min(2000, Math.max(w, nat.w)), nh = Math.min(1000, Math.max(h, nat.h));
      if (nw !== (Number(p.width) || 0) || nh !== (Number(p.height) || 0)) { p.width = nw; p.height = nh; changed = true; }
    });
    return changed;
  }
  function scanNewModules() {   // modules that appeared since the Builder opened and have no frame size yet
    var first = seenMods === null;
    if (first) seenMods = {};
    compNames().filter(visible).forEach(function (n) {
      var card = L.widgets[n], c = findComp(n);
      if (!card || !c) return;
      ctlNames(c).filter(function (k) { return !ctlHidden(n, k); }).forEach(function (k) {
        var key = n + "|" + k;
        if (seenMods[key]) return;
        seenMods[key] = 1;
        var p = card.positions[k];
        if (!first && !(p && p.width != null && p.height != null)) queueGrow(n, k);
      });
    });
  }
  function markOverflow() {
    if (!root) return;
    root.querySelectorAll(".qb-m[data-n][data-k]").forEach(function (row) {
      if (!L.widgets[row.dataset.n]) return;
      var over = row.scrollWidth > row.clientWidth + 1 || row.scrollHeight > row.clientHeight + 1;
      row.classList.toggle("qb-over", over);
      if (over) row.title = "The module does not fit its bounds. Double-click the corner handle to fit it.";
    });
  }

  // ---------- canvas widget tools ----------
  function setZ(n, dir) {
    var zs = compNames().filter(visible).filter(function (x) { return x !== n; }).map(function (x) { return Number((L.comp[x] || {}).z) || 10; }).concat([10]);
    compOpt(n, "z", dir > 0 ? Math.min(1000, Math.max.apply(null, zs) + 1) : Math.max(1, Math.min.apply(null, zs) - 1));
  }
  function duplicateWidget(n) {
    var src = L.widgets[n]; if (!src) return;
    var o = clone(L.comp[n] || {}), id = newWidget((Number(o.x) || 0) + 30, (Number(o.y) || 0) + 30);
    o.x = (Number(o.x) || 0) + 30; o.y = (Number(o.y) || 0) + 30; o.title = (o.title || n) + " copy"; L.comp[id] = o;
    var cd = clone(src); cd.texts.forEach(function (t, i) { t.id = id + "-text-" + (i + 1); }); L.widgets[id] = cd;
    if (L.ctl[n]) L.ctl[id] = clone(L.ctl[n]);
    sel = { c: id, ks: [] };
  }
  // Place a CodeName on the free canvas. When PEQ/GEQ/RTA is detected,
  // the graph and the source controls become separate canvas objects. The
  // graph references graphSrc only; it does not own/group the source controls.
  function placeModuleOnCanvas(n) {
    var c = findComp(n), o = L.comp[n] || {}; if (!c || L.widgets[n]) return;
    var ks = ctlNames(c).filter(function (k) { return !ctlHidden(n, k); });
    var view = o.view === "off" ? "" : (o.view || autoGraphView(c));
    if (!ks.length && !view) return null;

    var nw = Number(o.width) || 480;
    var x = o.x == null ? 30 : Number(o.x);
    var y = o.y == null ? 30 : Number(o.y);
    var base = c.base;
    var graphId = null, controlId = null;
    var graphH = view ? (Number(o.viewH) || 240) : 0;

    if (view) {
      graphId = newWidget(x, y);
      var go = L.comp[graphId];
      go.title = ""; go.hideTitle = true; go.noFrame = true; go.noCollapse = true;
      go.width = nw; go.height = graphH + 40;
      go.view = view; go.graphSrc = base; go.hideCtls = true; go.viewH = graphH;
      ["accent", "graphStyle", "dbRange", "overlay", "rtaMin", "rtaMax", "rtaFreq", "rtaLevel", "rtaPeak", "font", "titleSize"].forEach(function (k) {
        if (o[k] !== undefined) go[k] = o[k];
      });
      L.widgets[graphId].modules = [];
      L.widgets[graphId].positions = {};
    }

    // The source controls live in a separate transparent holder. Each control
    // remains an independently movable/resizable module on the canvas.
    if (ks.length && !(view && o.hideCtls)) {
      controlId = newWidget(x, y + (view ? graphH + 16 : 0));
      var co = L.comp[controlId];
      co.title = (o.title || ttl(n)) + " controls";
      co.hideTitle = true; co.noFrame = true; co.noCollapse = true; co.width = nw;
      var cols = Math.max(1, Math.floor((nw - 16) / 308));
      co.height = Math.ceil(ks.length / cols) * 68 + 60;
      addModuleToWidget(controlId, base, ks);

      var flow = { x: 0, y: 0, h: 0 };
      ks.forEach(function (k) {
        var key = base + "::" + k, ko = L.ctl[n] && L.ctl[n][k];
        var sz = sizeFor(c, c.controls.filter(function (z) { return z.Name === k; })[0] || { Name: k }, ko || {});
        if (flow.x > 0 && flow.x + sz.w > nw) { flow.x = 0; flow.y += flow.h + 8; flow.h = 0; }
        L.widgets[controlId].positions[key] = { x: flow.x, y: flow.y, width: sz.w, height: sz.h };
        flow.x += sz.w + 8; flow.h = Math.max(flow.h, sz.h);
        if (ko) (L.ctl[controlId] = L.ctl[controlId] || {})[key] = clone(ko);
      });
    }

    // The original Code Name must not render a second copy of controls.
    if (c.group) dropGroup(n);
    L.hide.components[base] = true;
    V_ = buildView();
    var focus = graphId || controlId;
    if (focus) sel = { c: focus, ks: [] };
    return focus;
  }

  // Migrate layouts created by the earlier graph implementation. Those graph
  // widgets stored their source Code Name controls inside the graph widget;
  // move the controls to a sibling holder and leave the graph as its own item.
  function splitLegacyGraphWidgets() {
    var ids = keys(L.widgets), oldSel = sel, oldWidgets = selectedWidgets.slice();
    ids.forEach(function (id) {
      var card = L.widgets[id], o = L.comp[id] || {};
      if (!card || !o.view || o.view === "off" || !card.modules || !card.modules.length) return;
      var sourceBase = o.graphSrc || card.modules[0].base;
      if (!sourceBase) return;
      var graphH = Number(o.viewH) || 240;
      var cid = newWidget((Number(o.x) || 0), (Number(o.y) || 0) + graphH + 16);
      var cc = L.comp[cid];
      cc.title = (o.title || sourceBase) + " controls";
      cc.hideTitle = true; cc.noFrame = true; cc.noCollapse = true;
      cc.width = Number(o.width) || 480;
      cc.height = Math.max(60, (Number(o.height) || (graphH + 80)) - graphH - 16);

      L.widgets[cid].modules = clone(card.modules);
      L.widgets[cid].texts = [];
      L.widgets[cid].images = [];
      L.widgets[cid].positions = {};
      keys(card.positions || {}).forEach(function (k) {
        if (k.indexOf("::") >= 0) L.widgets[cid].positions[k] = clone(card.positions[k]);
      });
      if (L.ctl[id]) {
        L.ctl[cid] = {};
        keys(L.ctl[id]).forEach(function (k) {
          if (k.indexOf("::") >= 0) { L.ctl[cid][k] = L.ctl[id][k]; delete L.ctl[id][k]; }
        });
        if (!keys(L.ctl[id]).length) delete L.ctl[id];
      }
      if (L.order.controls[id]) { L.order.controls[cid] = L.order.controls[id].slice(); delete L.order.controls[id]; }
      if (L.hide.controls[id]) { L.hide.controls[cid] = L.hide.controls[id]; delete L.hide.controls[id]; }

      card.modules = [];
      keys(card.positions || {}).forEach(function (k) { if (k.indexOf("::") >= 0) delete card.positions[k]; });
      if (!o.graphSrc) compOpt(id, "graphSrc", sourceBase);
    });
    sel = oldSel;
    selectedWidgets = oldWidgets;
  }
  // Convert existing CodeName cards into individually movable/resizable canvas modules.
  function convertVisibleCodeNames() {
    splitLegacyGraphWidgets();
    V_ = buildView();
    var names = compNames().filter(visible).slice(), mapped = {};
    names.forEach(function (n) {
      var c = findComp(n);
      if (!c || c.custom || L.widgets[n]) return;
      var ks = ctlNames(c).filter(function (k) { return !ctlHidden(n, k); });
      var co = L.comp[n] || {};
      var view = co.view === "off" ? "" : (co.view || autoGraphView(c));
      // A title-only CodeName has no canvas object to preserve. Hide it rather
      // than leaving a legacy Card/title behind in the initial canvas.
      if (!ks.length && !view) {
        if (c.group) dropGroup(n);
        else L.hide.components[n] = true;
        return;
      }
      var id = placeModuleOnCanvas(n);
      if (id) mapped[n] = id;
    });
    V_ = buildView();
    return mapped;
  }
  function tileOf(n) { return root && Array.prototype.filter.call(root.querySelectorAll(".qb-tile"), function (t) { return t.dataset.n === n; })[0]; }
  function rowNodeOf(n, k) { return root && Array.prototype.filter.call(root.querySelectorAll(".qb-m[data-n][data-k]"), function (r) { return r.dataset.n === n && r.dataset.k === k; })[0]; }

  // ---------- alignment (the item selected last is the reference) ----------
  // items: [{ x, y, w, h, set(x, y, w, h) }]
  function alignRun(items, kind) {
    if (items.length < 2) { toast("Select two or more items (the one selected last is the reference)."); return; }
    snapshot();
    var ref = items[items.length - 1];
    if (kind === "pl" || kind === "pc" || kind === "pr" || kind === "pt" || kind === "pb") {
      // Pack follows Q-SYS Designer's edge-oriented layout:
      // Left / Right = a vertical stack; Top / Bottom = a horizontal row.
      // Center = a compact horizontal row centered on the selection's original bounds.
      var vertical = kind === "pl" || kind === "pr";
      var ordered = items.slice().sort(function (a, b) {
        var av = vertical ? a.y : a.x, bv = vertical ? b.y : b.x;
        if (av !== bv) return av - bv;
        return vertical ? a.x - b.x : a.y - b.y;
      });
      var minX = Math.min.apply(null, items.map(function (it) { return it.x; }));
      var minY = Math.min.apply(null, items.map(function (it) { return it.y; }));
      var maxX = Math.max.apply(null, items.map(function (it) { return it.x + it.w; }));
      var maxY = Math.max.apply(null, items.map(function (it) { return it.y + it.h; }));
      if (vertical) {
        var stackY = minY;
        ordered.forEach(function (it) {
          var x = kind === "pl" ? minX : maxX - it.w;
          it.set(Math.max(0, Math.round(x)), Math.max(0, Math.round(stackY)), it.w, it.h);
          stackY += it.h;
        });
      } else {
        var rowWidth = ordered.reduce(function (sum, it) { return sum + it.w; }, 0);
        var rowX = kind === "pc" ? (minX + maxX - rowWidth) / 2 : minX;
        ordered.forEach(function (it) {
          var y;
          if (kind === "pt") y = minY;
          else if (kind === "pb") y = maxY - it.h;
          else y = (minY + maxY - it.h) / 2;
          it.set(Math.max(0, Math.round(rowX)), Math.max(0, Math.round(y)), it.w, it.h);
          rowX += it.w;
        });
      }
    } else if (kind === "dh" || kind === "dv") {
      if (items.length < 3) { histByMode[viewMode].pop(); toast("Distribute needs three or more items."); return; }
      var hz = kind === "dh";
      var s = items.slice().sort(function (a, b) { return hz ? a.x - b.x : a.y - b.y; });
      var first = s[0], last = s[s.length - 1], sum = 0;
      s.forEach(function (it) { sum += hz ? it.w : it.h; });
      var total = hz ? (last.x + last.w - first.x) : (last.y + last.h - first.y);
      var gap = (total - sum) / (s.length - 1), at = hz ? first.x : first.y;
      s.forEach(function (it) {
        if (hz) it.set(Math.max(0, Math.round(at)), it.y, it.w, it.h); else it.set(it.x, Math.max(0, Math.round(at)), it.w, it.h);
        at += (hz ? it.w : it.h) + gap;
      });
    } else {
      items.slice(0, -1).forEach(function (it) {
        var x = it.x, y = it.y, w = it.w, h = it.h;
        if (kind === "l") x = ref.x; else if (kind === "r") x = ref.x + ref.w - w; else if (kind === "c") x = ref.x + ref.w / 2 - w / 2;
        else if (kind === "t") y = ref.y; else if (kind === "b") y = ref.y + ref.h - h; else if (kind === "m") y = ref.y + ref.h / 2 - h / 2;
        else if (kind === "sw") w = ref.w; else if (kind === "sh") h = ref.h;
        it.set(Math.max(0, Math.round(x)), Math.max(0, Math.round(y)), Math.round(w), Math.round(h));
      });
    }
    draw();
  }
  function moduleAlignItems(entries) {
    return entries.map(function (entry) {
      var nd = rowNodeOf(entry.c, entry.k), card = L.widgets[entry.c];
      if (!nd || !card) return null;
      return { x: fnum(nd.style.left, 0) + anchorX(entry.c), y: fnum(nd.style.top, 0) + anchorY(entry.c), w: nd.offsetWidth, h: nd.offsetHeight,
        set: function (x, y, w, h) {
          if (isLockedMod(entry.c, entry.k)) return;
          var resized = w !== this.w || h !== this.h;
          card.positions[entry.k] = Object.assign({}, card.positions[entry.k] || {}, { x: x - anchorX(entry.c), y: y - anchorY(entry.c) });
          if (resized) { card.positions[entry.k].width = Math.max(40, w); card.positions[entry.k].height = Math.max(24, h); fitWidget(entry.c, entry.k, card.positions[entry.k].width, card.positions[entry.k].height); }
        } };
    }).filter(Boolean);
  }
  function currentAlignItems() {
    if (selectedWidgets.length) return widgetItems(selectedWidgets);
    if (selectedModules.length || selExtra.length) return mixedAlignItems();
    var entries = selectedModuleEntries();
    if (entries.length) return moduleAlignItems(entries);
    if (selectedImage) {
      var it = imageItem(selectedImage.c, imageOf(selectedImage.c, selectedImage.id));
      return it ? [ { x: it.x + it.ax, y: it.y + it.ay, w: it.nd.offsetWidth, h: it.nd.offsetHeight,
        set: function (x, y) { if (!it.lock) it.set(x - it.ax, y - it.ay); } } ] : [];
    }
    if (sel && sel.c && !sel.ks.length) return widgetItems([sel.c]);
    return [];
  }
  function alignToPage(items, kind) {
    if (!items.length) return;
    snapshot();
    var page = root && root.querySelector(".qb-page");
    var pw = canvasW(), ph = page ? page.offsetHeight : (Number(L.page.canvasHeight) || 900);
    items.forEach(function (it) {
      if (kind === "l") it.set(0, it.y, it.w, it.h);
      else if (kind === "c") it.set(Math.max(0, Math.round((pw - it.w) / 2)), it.y, it.w, it.h);
      else if (kind === "r") it.set(Math.max(0, pw - it.w), it.y, it.w, it.h);
      else if (kind === "t") it.set(it.x, 0, it.w, it.h);
      else if (kind === "m") it.set(it.x, Math.max(0, Math.round((ph - it.h) / 2)), it.w, it.h);
      else if (kind === "b") it.set(it.x, Math.max(0, ph - it.h), it.w, it.h);
    });
    draw();
  }
  function showAlignMenu(x, y) {
    var items = currentAlignItems();
    if (!items.length) return;
    var old = root.querySelector(".qb-align-menu"); if (old) old.remove();
    var menu = el("div", "qb-align-menu");
    function group(label, kinds, pageMode) {
      menu.appendChild(el("div", "qb-align-menu-title", label));
      var grid = el("div", "qb-align-grid" + (kinds === PACK_BTNS ? " qb-pack-grid" : ""));
      kinds.forEach(function (p) {
        var b = el("button", "qb-align-icon", "");
        b.type = "button"; b.title = pageMode ? p[2] + " relative to Page" : p[2]; b.setAttribute("aria-label", p[0]);
        b.appendChild(alignGlyph(p[1]));
        b.onclick = function () { menu.remove(); if (pageMode) alignToPage(currentAlignItems(), p[1]); else alignRun(currentAlignItems(), p[1]); };
        grid.appendChild(b);
      });
      menu.appendChild(grid);
    }
    if (items.length > 1) {
      group("Align to selection", ALIGN_BTNS, false);
      group("Pack", PACK_BTNS, false);
    }
    group("Align to Page", ALIGN_BTNS.slice(0, 6), true);
    root.appendChild(menu);
    var mw = menu.offsetWidth, mh = menu.offsetHeight;
    menu.style.left = Math.max(8, Math.min(x, window.innerWidth - mw - 8)) + "px";
    menu.style.top = Math.max(8, Math.min(y, window.innerHeight - mh - 8)) + "px";
    function dismiss(ev) { if (!menu.contains(ev.target)) { menu.remove(); document.removeEventListener("pointerdown", dismiss, true); document.removeEventListener("keydown", esc, true); } }
    function esc(ev) { if (ev.key === "Escape") { menu.remove(); document.removeEventListener("pointerdown", dismiss, true); document.removeEventListener("keydown", esc, true); } }
    setTimeout(function () { document.addEventListener("pointerdown", dismiss, true); document.addEventListener("keydown", esc, true); }, 0);
  }
  function widgetItems(names) {
    return names.map(function (n) {
      var o = L.comp[n] || {}, t = tileOf(n);
      if (!t) return null;
      return { x: Number(o.x) || 0, y: Number(o.y) || 0, w: t.offsetWidth, h: t.offsetHeight,
        set: function (x, y, w, h) {
          if ((L.comp[n] || {}).lock) return;
          compOpt(n, "x", x); compOpt(n, "y", y);
          if (w !== this.w) compOpt(n, "width", Math.max(MIN_W, w));
          if (h !== this.h) compOpt(n, "height", Math.max(MIN_H, h));
        } };
    }).filter(Boolean);
  }
  function moduleItems(n, ks) {
    var pos = L.widgets[n].positions;
    return ks.map(function (k) {
      var nd = rowNodeOf(n, k);
      if (!nd) return null;
      return { x: parseFloat(nd.style.left) || 0, y: parseFloat(nd.style.top) || 0, w: nd.offsetWidth, h: nd.offsetHeight,
        set: function (x, y, w, h) {
          var resized = w !== this.w || h !== this.h;
          pos[k] = Object.assign({}, pos[k] || {}, { x: x, y: y });
          if (resized) { pos[k].width = Math.max(40, w); pos[k].height = Math.max(24, h); fitWidget(n, k, pos[k].width, pos[k].height); }
        } };
    }).filter(Boolean);
  }
  function alignGlyph(kind) {
    var svg = document.createElementNS("http://www.w3.org/2000/svg", "svg");
    svg.setAttribute("viewBox", "0 0 24 24"); svg.setAttribute("aria-hidden", "true");
    function line(x1, y1, x2, y2) {
      var n = document.createElementNS(svg.namespaceURI, "line");
      n.setAttribute("x1", x1); n.setAttribute("y1", y1); n.setAttribute("x2", x2); n.setAttribute("y2", y2);
      n.setAttribute("stroke", "currentColor"); n.setAttribute("stroke-width", "1.4"); n.setAttribute("stroke-dasharray", "2 2"); svg.appendChild(n);
    }
    function rect(x, y, w, h) {
      var n = document.createElementNS(svg.namespaceURI, "rect");
      n.setAttribute("x", x); n.setAttribute("y", y); n.setAttribute("width", w); n.setAttribute("height", h);
      n.setAttribute("rx", "1.2"); n.setAttribute("fill", "currentColor"); n.setAttribute("fill-opacity", ".16");
      n.setAttribute("stroke", "currentColor"); n.setAttribute("stroke-width", "1.3"); svg.appendChild(n);
    }
    if (kind === "l" || kind === "c" || kind === "r") {
      var x = kind === "l" ? 4 : kind === "c" ? 12 : 20; line(x, 2, x, 22);
      rect(kind === "l" ? 4 : kind === "c" ? 8 : 12, 4, 8, 5);
      rect(kind === "l" ? 4 : kind === "c" ? 6 : 10, 14, 10, 5);
    } else if (kind === "t" || kind === "m" || kind === "b") {
      var y = kind === "t" ? 4 : kind === "m" ? 12 : 20; line(2, y, 22, y);
      rect(4, kind === "t" ? 4 : kind === "m" ? 8 : 12, 7, 8);
      rect(14, kind === "t" ? 4 : kind === "m" ? 6 : 10, 5, 10);
    } else if (kind === "dh" || kind === "dv") {
      if (kind === "dh") { line(2, 12, 22, 12); rect(3, 5, 4, 14); rect(10, 8, 4, 8); rect(17, 5, 4, 14); }
      else { line(12, 2, 12, 22); rect(5, 3, 14, 4); rect(8, 10, 8, 4); rect(5, 17, 14, 4); }
    } else if (kind === "sw" || kind === "sh") {
      if (kind === "sw") { rect(3, 5, 18, 5); rect(7, 14, 10, 5); }
      else { rect(5, 3, 6, 18); rect(14, 7, 5, 10); }
    } else if (kind === "pc") {
      line(12, 2, 12, 22); rect(2, 5, 6, 5); rect(9, 5, 6, 5); rect(16, 5, 6, 5);
      rect(2, 14, 6, 5); rect(9, 14, 6, 5); rect(16, 14, 6, 5);
    } else if (kind === "pl" || kind === "pr" || kind === "pt" || kind === "pb") {
      if (kind === "pl" || kind === "pr") {
        var edgeX = kind === "pl" ? 3 : 21;
        line(edgeX, 2, edgeX, 22);
        if (kind === "pl") { rect(3, 4, 7, 6); rect(10, 13, 11, 6); }
        else { rect(14, 4, 7, 6); rect(3, 13, 11, 6); }
      } else {
        var edgeY = kind === "pt" ? 3 : 21;
        line(2, edgeY, 22, edgeY);
        if (kind === "pt") { rect(4, 3, 6, 7); rect(13, 10, 6, 11); }
        else { rect(4, 14, 6, 7); rect(13, 3, 6, 11); }
      }
    }
    return svg;
  }
  function alignButtons(host, items, pageMode, customButtons) {
    var r = el("div", "qb-align-grid" + (customButtons ? " qb-pack-grid" : ""));
    var buttons = customButtons || (pageMode ? ALIGN_BTNS.slice(0, 6) : ALIGN_BTNS);
    buttons.forEach(function (p) {
      var btn = el("button", "qb-align-icon", "");
      btn.type = "button"; btn.title = pageMode ? (p[2] + " relative to Page") : p[2];
      btn.setAttribute("aria-label", pageMode ? p[0] + " to Page" : p[0]);
      btn.appendChild(alignGlyph(p[1]));
      btn.onclick = function () { if (pageMode) alignToPage(items(), p[1]); else alignRun(items(), p[1]); };
      r.appendChild(btn);
    });
    host.appendChild(r);
  }
  function alignSection(pane, title, getItems) {
    var b = section(pane, "align", title);
    b.appendChild(el("p", "qb-hint", "Last selected item is the reference."));
    alignButtons(b, getItems, false);
    var packHead = el("div", "qb-align-subhead", "Pack"); b.appendChild(packHead);
    alignButtons(b, getItems, false, PACK_BTNS);
    var pageHead = el("div", "qb-align-subhead", "Align to Page"); b.appendChild(pageHead);
    alignButtons(b, getItems, true);
  }
  function drawAlign(pane) {
    var names = selectedWidgets.slice();
    alignSection(pane, "Align " + names.length + " widgets", function () { return widgetItems(names); });
  }
  function drawAlignModules(pane, c) {
    var entries = selectedModuleEntries();
    if (!entries.length) entries = sel.ks.map(function (k) { return { c: c.Name, k: k }; });
    alignSection(pane, "Align " + entries.length + " modules", function () { return moduleAlignItems(entries); });
  }

  // ---------- center pane: canvas ----------
  function drawTile(canvas, n) {
    var c = findComp(n);
    if (!c) return;
    var o = L.comp[n] || {}, isCustom = !!(L.widgets && L.widgets[n]);
    var graphObject = !!(isCustom && o.view && o.view !== "off");
    var w = Number(o.width) || (graphObject ? 480 : DEF_W);
    // Custom widgets are only logical holders for backward-compatible storage.
    // Their child modules/text/images are the visible canvas objects; only a graph
    // remains a selectable/resizable object in its own right.
    // Card folding is intentionally disabled: there is no card title or frame on the canvas.
    var canFold = false, collapsed = false;
    // The module itself is built by app.js (same DOM and CSS as the operating page)
    var S = window.QSysShared;
    // Free widgets with a graph need the source CodeName (frequency / gain controls) to draw it
    var srcNames = [], srcs = [];
    if (c.custom && L.widgets[n]) {
      if (o.graphSrc) srcNames.push(o.graphSrc);
      (L.widgets[n].modules || []).forEach(function (m) { if (srcNames.indexOf(m.base) < 0) srcNames.push(m.base); });
      srcNames.forEach(function (bn) { var rc = realOf(bn); if (rc) srcs.push({ Name: rc.Name, controls: rc.controls || [] }); });
    }
    var tile = S.renderModule(L, { Name: n, base: c.base, group: !!c.group, custom: !!c.custom, controls: c.controls, sources: srcs });
    var isSelWidget = selectedWidgets.indexOf(n) >= 0 || (sel && sel.c === n && !sel.ks.length) || isExtraSel("graph", n);
    tile.classList.add("qb-tile");
    tile.classList.toggle("graph-object", graphObject);
    // UCI layers are page-sized coordinate planes, not zero-size free-widget anchors.
    tile.classList.toggle("uci-layer", !!o.uciLayer);
    if (c.group && !c.custom) tile.classList.add("grp");
    if (isSelWidget) tile.classList.add("sel");
    tile.dataset.n = n;
    if (o.grp) tile.dataset.grp = o.grp;
    canvas.appendChild(tile);   // attach before styling so the shared renderer can measure it
    tile._style();
    if (tile._graph) tile._graph();
    tile.style.zIndex = (selectedWidgets.indexOf(n) >= 0 || sel && sel.c === n || isExtraSel("graph", n)) ? "2000" : String(o.z != null ? o.z : 10);
    if (!o.font && L.page.font) tile.style.fontFamily = S.fontCss(L.page.font);

    // Card chrome is not part of the canvas model: hide and remove it completely.
    var hd = tile.querySelector(".card-head");
    if (hd) { hd.hidden = true; hd.style.display = "none"; hd.replaceChildren(); }
    tile.style.setProperty("padding", "0", "important");
    tile.style.setProperty("margin", "0", "important");
    if (isCustom && !graphObject && !o.uciLayer) {
      // Ordinary free widgets are zero-size anchors. Imported UCI layers retain
      // their page-sized box so child elements use the original UCI coordinates.
      tile.style.setProperty("width", "0", "important");
      tile.style.setProperty("height", "0", "important");
      tile.style.setProperty("min-width", "0", "important");
      tile.style.setProperty("min-height", "0", "important");
      tile.style.setProperty("overflow", "visible", "important");
    } else if (o.uciLayer) {
      tile.style.setProperty("width", w + "px", "important");
      tile.style.setProperty("height", (Number(o.height) || 1080) + "px", "important");
      tile.style.setProperty("min-width", "0", "important");
      tile.style.setProperty("min-height", "0", "important");
      tile.style.setProperty("overflow", "visible", "important");
    }
    // Standalone graphs remain independently selectable and resizable.
    if (graphObject) {
      // The graph canvas has CSS margins (4px 0 10px) and its height (viewH) can differ from the saved tile height.
      // Remove the margins and make the tile exactly as tall as the graph, so the resize handle sits on the graph corner.
      var gfit = tile.querySelector("canvas.gview");
      if (gfit) {
        gfit.style.margin = "0";
        gfit.style.display = "block";
        var gh = parseFloat(gfit.style.height) || Number(o.viewH) || 240;
        tile.style.setProperty("height", gh + "px", "important");
        tile.style.setProperty("min-height", "0", "important");
      }
      var tools = el("span", "qb-hd-tools");
      var x = el("button", "qb-x", "\u00D7");
      x.type = "button"; x.title = "Remove graph";
      x.onclick = function (e) {
        e.stopPropagation(); if ((L.comp[n] || {}).lock) { toast("This graph is locked."); return; }
        snapshot(); removeCanvasWidget(n); selectedWidgets = []; if (sel && sel.c === n) sel = null; draw();
      };
      tools.appendChild(x); tile.appendChild(tools);
    }

    if (!collapsed) {
      var textNodes = [], ctlsEl = tile.querySelector(".ctls"), rows = tile.querySelector(".free-layer") || ctlsEl;
      if (L.widgets && L.widgets[n]) {
        L.widgets[n].texts.forEach(function (t, ti) {
          if (t.hidden) return;
          if (t.uci && (L.widgets[n].uci || []).some(function(e){return e.on && e.id === t.uciId;})) return;
          var txt = el("div", "qb-r qb-free-text" + (t.uci ? " qb-uci-object qb-uci-" + String(t.uciKind || "object").replace(/[^a-z0-9_-]/gi, "-").toLowerCase() : ""), t.uci ? (t.text || "") : (t.text || "Text")); txt.dataset.textId = t.id; txt.dataset.card = n; if (isExtraSel("text", n, t.id)) txt.classList.add("sel"); if (t.grp) txt.dataset.grp = t.grp; if (t.lock || (L.comp[n] || {}).lock) txt.dataset.elock = "1"; txt.style.position = "absolute"; txt.style.left = (Number(t.x) || 0) + "px"; txt.style.top = (Number(t.y) || 0) + "px";
          txt.style.width = (Number(t.width) || 220) + "px"; txt.style.height = (Number(t.height) || 48) + "px";   // fixed height like the operating page txt.style.whiteSpace = "pre-wrap";
          var studioDone = false;
          if (t.uci && (L.page.skin || "studio") === "studio" && window.QSysShared && window.QSysShared.studioUci) {
            studioDone = window.QSysShared.studioUci(txt, t);
            if (studioDone) txt.classList.add("qb-uci-control");
          }
          if (t.uci && !studioDone) {
            var us = t.uciStyle || {}, kind = String(t.uciKind || "").toLowerCase();
            txt.style.boxSizing = "border-box"; txt.style.display = us.hidden ? "none" : "flex"; txt.style.alignItems = "center"; txt.style.justifyContent = "center"; txt.style.border="1px solid transparent"; txt.style.userSelect="none";
            txt.style.padding = Math.max(0, Number(us.padding)||0) + "px"; txt.style.fontSize = Math.max(8, Number(us.fontSize)||14) + "px";
            txt.style.fontWeight = String(us.weight||"").toLowerCase().indexOf("bold")>=0 || String(us.weight)==="700" ? "700" : "400";
            if (us.fg) txt.style.color = us.fg; txt.style.background = us.bg || "transparent";
            if (us.font) txt.style.fontFamily = /[\s,]/.test(us.font) ? '"'+us.font.replace(/"/g,'')+'"' : us.font;
            if (us.face) txt.style.fontStyle = String(us.face).toLowerCase().indexOf("italic")>=0 ? "italic" : "normal";
            if (us.stroke && Number(us.strokeWidth)>0) { txt.style.border = Math.max(1,Number(us.strokeWidth)) + "px solid " + us.stroke; }
            if (Number(us.radius)>0) txt.style.borderRadius = Number(us.radius)+"px";
            if (us.align) txt.style.textAlign = us.align;
            if (us.valign === "center") txt.style.alignItems="center"; else if (us.valign === "bottom") txt.style.alignItems="flex-end"; else txt.style.alignItems="flex-start";
            txt.style.whiteSpace = kind === "text" ? "nowrap" : "pre-wrap"; txt.style.overflow = "hidden"; if (kind === "text" && t.text) txt.style.fontSize = Math.max(7, Math.min(Number(us.fontSize)||14, (Number(t.width)||120) / Math.max(3,String(t.text).length) * 1.65)) + "px"; if (us.enabled === false) txt.style.opacity=".55";
            if (kind === "fader" || kind === "knob" || kind === "meter") {
              txt.classList.add("qb-uci-control"); txt.textContent = "";
              var vertical = Number(t.height) >= Number(t.width);
              var track = el("span", "qb-uci-track"), fill = el("span", "qb-uci-fill"), cap = el("span", "qb-uci-cap");
              track.appendChild(fill); track.appendChild(cap); txt.appendChild(track);
              if (kind === "knob") {
                txt.style.borderRadius = "50%";
                txt.style.background = us.bg || "#d0d0d0";
                txt.style.border = us.stroke ? txt.style.border : "1px solid #888";
                var knobFill = us.fillColor || "#3f4852";
                track.style.cssText = "position:absolute;inset:12%;border:3px solid " + (us.trackColor || "#aeb4bb") + ";border-radius:50%;box-shadow:inset 0 1px 3px rgba(0,0,0,.25),0 1px 2px rgba(0,0,0,.18);";
                // Tick marks around the knob face, plus a pointer in the imported Fill Color.
                var ticks = el("span", "qb-uci-knob-ticks");
                ticks.style.cssText = "position:absolute;inset:3%;border-radius:50%;background:repeating-conic-gradient(from -135deg, " + (us.stroke || "#606870") + " 0deg 1.2deg, transparent 1.2deg 15deg);mask:radial-gradient(circle,transparent 0 67%,#000 68% 74%,transparent 75%);";
                txt.appendChild(ticks);
                fill.style.cssText = "position:absolute;left:50%;top:10%;width:3px;height:36%;transform:translateX(-50%);transform-origin:50% 111%;background:" + knobFill + ";border-radius:3px;box-shadow:0 0 1px rgba(0,0,0,.45);";
                cap.style.cssText = "position:absolute;left:50%;top:50%;width:42%;height:42%;transform:translate(-50%,-50%);border-radius:50%;background:radial-gradient(circle at 35% 28%, #fff9, transparent 36%)," + (us.bg || "#c9cdd2") + ";border:1px solid " + (us.stroke || "#7b838b") + ";box-shadow:0 2px 4px #0004;";
              } else {
                var trackColor = us.trackColor || us.bg || "#c9c9c9";
                var fillColor = us.fillColor || "#d71920";
                var capColor = us.capColor || "#d0d0d0";
                var capH = Math.max(5, Number(us.capHeight) || (vertical ? 12 : 12));
                var capR = Math.max(0, Number(us.capRadius) || 2);
                track.style.cssText = vertical
                  ? "position:absolute;left:50%;top:5%;height:72%;width:" + Math.max(6, Number(us.slotWidth) || Math.round(Number(t.width)*0.28)) + "px;transform:translateX(-50%);border-radius:" + (Number(us.slotRadius)||3) + "px;background:" + trackColor + ";border:1px solid " + (us.stroke || "#999") + ";"
                  : "position:absolute;left:8%;top:43%;width:84%;height:" + Math.max(6, Number(us.slotWidth) || Math.round(Number(t.height)*0.28)) + "px;transform:translateY(-50%);border-radius:" + (Number(us.slotRadius)||3) + "px;background:" + trackColor + ";border:1px solid " + (us.stroke || "#999") + ";";
                fill.style.cssText = vertical
                  ? "position:absolute;left:0;bottom:0;width:100%;height:48%;border-radius:inherit;background:" + (us.fill === false ? "transparent" : fillColor) + ";"
                  : "position:absolute;left:0;top:0;height:100%;width:48%;border-radius:inherit;background:" + (us.fill === false ? "transparent" : fillColor) + ";";
                cap.style.cssText = vertical
                  ? "position:absolute;left:50%;bottom:48%;width:180%;height:" + capH + "px;transform:translate(-50%,50%);border-radius:" + capR + "px;background:" + capColor + ";border:1px solid " + (us.stroke || "#888") + ";"
                  : "position:absolute;left:48%;top:50%;width:" + capH + "px;height:180%;transform:translate(-50%,-50%);border-radius:" + capR + "px;background:" + capColor + ";border:1px solid " + (us.stroke || "#888") + ";";
              }
              if (us.icon) { var ico=el("span","qb-uci-icon",us.icon); ico.style.cssText="position:relative;z-index:2;margin-right:4px;color:"+(us.iconColor||"currentColor");txt.appendChild(ico); }
              var txtLabel = el("span","qb-uci-label",t.text||t.uciId);
              txtLabel.style.cssText = (kind === "fader" || kind === "meter" || kind === "knob")
                ? "position:absolute;z-index:3;left:2px;right:2px;bottom:1px;max-width:100%;text-align:center;font-size:"+Math.max(8,Number(us.fontSize)||12)+"px;line-height:1.1;color:"+(us.fg||"inherit")+";text-shadow:none;pointer-events:none;"
                : "position:relative;z-index:2;max-width:100%;color:"+(us.fg||"inherit")+";text-shadow:none;";
              txt.appendChild(txtLabel);
            } else if (kind === "button") {
              var buttonFill = us.fillColor || us.bg || "#c9c9c9";
              txt.style.borderRadius = txt.style.borderRadius || (Number(us.radius) > 0 ? us.radius + "px" : "3px");
              txt.style.background = us.fill === false ? "transparent" : buttonFill;
              txt.style.color = us.fg || "#111111";
              txt.style.border = us.stroke ? Math.max(1,Number(us.strokeWidth)||1)+"px solid "+us.stroke : "1px solid #777";
              txt.style.boxShadow = us.buttonVisual === 2 ? "inset 0 1px 3px #0005" : "0 1px 2px #0003";
            } else if (kind === "indicator" || kind === "led") {
              txt.classList.add("qb-uci-indicator"); txt.style.borderRadius = (Number(us.radius) > 0 ? Number(us.radius) + "px" : "2px"); txt.style.background = us.fillColor || us.bg || "#c9c9c9"; txt.style.color = us.fg || "#111111";
            } else if (kind === "combobox" || kind === "listbox") {
              txt.style.justifyContent="space-between"; txt.style.border="1px solid "+(us.stroke||"#64758a"); txt.style.borderRadius="4px"; txt.style.background=us.bg||"#202b38";
              var arrow=el("span","qb-uci-arrow","▾");arrow.style.cssText="margin-left:auto;padding-left:8px;color:"+(us.fg||"#dce5ee");txt.appendChild(arrow);
            } else if (kind === "textbox" || kind === "readonly" || kind === "text") {
              txt.style.justifyContent = us.align === "center" ? "center" : (us.align === "right" ? "flex-end" : "flex-start");
              if (!us.bg) txt.style.background = kind === "textbox" ? "#ffffff" : "transparent";
              if (!us.stroke && kind === "textbox") txt.style.border = "1px solid #999999";
            } else if (kind === "header" || kind === "groupbox" || kind === "region" || kind === "flexbox" || kind === "textblock" ||
              /rect|ellipse|oval|circle|triangle|diamond|hexagon|line|polygon|path|graphic/.test(kind)) {
              txt.style.background = us.bg || "rgba(40,52,68,.35)"; txt.style.border = us.stroke ? txt.style.border : "1px solid rgba(140,160,185,.35)"; txt.style.justifyContent = "flex-start";
              var shapeName = String(us.shape || kind).toLowerCase();
              if (kind === "region" && Array.isArray(us.regionPoints) && us.regionPoints.length >= 3) {
                var rw=Math.max(1,Number(t.width)||1), rh=Math.max(1,Number(t.height)||1);
                txt.style.clipPath="polygon("+us.regionPoints.map(function(p){return (p.x/rw*100)+"% "+(p.y/rh*100)+"%";}).join(",")+")";
              } else if (/triangle/.test(shapeName)) {
                txt.style.clipPath = "polygon(50% 0%,100% 100%,0% 100%)";
              } else if (/diamond|rhombus/.test(shapeName)) {
                txt.style.clipPath = "polygon(50% 0%,100% 50%,50% 100%,0% 50%)";
              } else if (/hexagon/.test(shapeName)) {
                txt.style.clipPath = "polygon(25% 0%,75% 0%,100% 50%,75% 100%,25% 100%,0% 50%)";
              } else if (/ellipse|oval|circle/.test(shapeName)) {
                txt.style.borderRadius = "50%";
              } else if (/line/.test(shapeName)) {
                txt.style.height = Math.max(1, Number(us.strokeWidth)||2) + "px";
                txt.style.alignSelf = "center";
                txt.style.border = "0";
                txt.style.background = us.stroke || us.fillColor || "#333";
              } else {
                txt.style.background = us.fill === false ? "transparent" : (us.fillColor || us.bg || "rgba(40,52,68,.18)");
                if (us.stroke) txt.style.border = Math.max(1,Number(us.strokeWidth)||1) + "px solid " + us.stroke;
              }
            }
            txt.title = "UCI object: " + (t.uciId || t.text || "object") + " · drag to move";
          }
          txt.contentEditable = "false";   // double-click to edit ordinary text; UCI objects stay selectable
          txt.spellcheck = false;
          var textSnapshot = false;
          txt.onfocus = function () { if (!textSnapshot) { snapshot(); textSnapshot = true; } };
          txt.onblur = function () { textSnapshot = false; txt.contentEditable = "false"; txt.style.cursor = "move"; };
          txt.style.cursor = "move";
          if (t.uci) {
            var ur = el("span", "qb-uci-resize"); ur.title="Resize UCI object"; ur.style.cssText="display:none;position:absolute;right:0;bottom:0;width:9px;height:9px;z-index:50;cursor:nwse-resize;background:linear-gradient(135deg,transparent 45%,#6f8da4 46%,#6f8da4 58%,transparent 59%);";
            ur.onpointerdown=function(ev){ev.preventDefault();ev.stopPropagation();if(t.lock||(L.comp[n]||{}).lock)return;var sx=ev.clientX,sy=ev.clientY,sw=Number(t.width)||120,sh=Number(t.height)||40,changed=false;function mv(me){var nw=Math.max(8,Math.round(sw+(me.clientX-sx)/zoom)),nh=Math.max(8,Math.round(sh+(me.clientY-sy)/zoom));if(!changed){snapshot();changed=true;}t.width=nw;t.height=nh;txt.style.width=nw+"px";txt.style.height=nh+"px";}function up(){window.removeEventListener("pointermove",mv);window.removeEventListener("pointerup",up);if(changed)draw();}window.addEventListener("pointermove",mv);window.addEventListener("pointerup",up);};
            txt.appendChild(ur);
          }
          txt.ondblclick = function (e) { e.stopPropagation(); if (t.uci) return; txt.contentEditable = "true"; txt.style.cursor = "text"; txt.focus(); };
          txt.onpointerdown = function (e) {
            e.stopPropagation();
            if (txt.isContentEditable || e.button) return;
            var meTxt = { c: n, t: "text", id: t.id };
            if (e.ctrlKey || e.metaKey || e.shiftKey) {   // Ctrl toggles, Shift adds: text boxes join the same selection as modules, frames and graphs
              e.preventDefault();
              modifySel(t.grp ? grpMembers(n, t.grp) : { mods: [], ex: [meTxt] }, (e.ctrlKey || e.metaKey) && hasExtra(currentExtras(), meTxt));
              return;
            }
            if (t.grp) { grpSelect(n, t.grp); dragGroup(e, n, t.grp); return; }
            if (isMixed() && isExtraSel("text", n, t.id)) { dragItems(e, selectionItems()); return; }   // part of a selection: move it all
            if (!isExtraSel("text", n, t.id) || selectedModules.length || selExtra.length > 1) { selectTextOnly(n, t); }
            if (t.lock || (L.comp[n] || {}).lock) return;
            var sx = e.clientX, sy = e.clientY, ox = Number(t.x) || 0, oy = Number(t.y) || 0, moved = false;
            var canvas = txt.closest(".qb-canvas"), ax = anchorX(n), ay = anchorY(n);
            function mv(m) {
              var dx = (m.clientX - sx) / zoom, dy = (m.clientY - sy) / zoom;
              if (!moved) { if (Math.abs(dx) + Math.abs(dy) < 3) return; snapshot(); moved = true; }
              var nx = Math.max(-ax, snapAbs(ox + dx, ax)), ny = Math.max(-ay, snapAbs(oy + dy, ay));
              if (canvas) {
                var gd = guides(canvas, { x: nx + ax, y: ny + ay, w: txt.offsetWidth, h: txt.offsetHeight }, canvasItemRects(canvas, [txt]), m.altKey, canvas);
                if (gd.hx) nx = Math.max(-ax, Math.round(nx + gd.ax));
                if (gd.hy) ny = Math.max(-ay, Math.round(ny + gd.ay));
              }
              t.x = nx; t.y = ny;
              txt.style.left = t.x + "px"; txt.style.top = t.y + "px";
            }
            function up() { window.removeEventListener("pointermove", mv); window.removeEventListener("pointerup", up); clearGuides(); if (moved) draw(); }
            window.addEventListener("pointermove", mv); window.addEventListener("pointerup", up);
          };
          txt.onkeydown = function (e) { e.stopPropagation(); };
          txt.oninput = function (e) { e.stopPropagation(); t.text = txt.textContent; updateBar(); };
          txt.onclick = function (e) {
            e.stopPropagation();
            if (e.ctrlKey || e.metaKey || e.shiftKey) return;   // handled in onpointerdown
            if (t.grp) { grpSelect(n, t.grp); return; }
            if (isMixed() && isExtraSel("text", n, t.id)) return;   // keep the multi-selection
            selectTextOnly(n, t);
          };
          if (!t.uci && window.QSysShared) window.QSysShared.applyTextStyle(txt, t);
          if (!t.uci) txt.title = "Click and type to edit this label"; textNodes.push(txt);
        });
      }
      if (!(o.hideCtls && o.view)) {
        var cols = Number(ctlsEl.dataset.cols) || 1;   // chosen by the real card
        var appRows = {};
        Array.prototype.forEach.call(ctlsEl.querySelectorAll(".row"), function (r) { if (r.dataset.k !== undefined) appRows[r.dataset.k] = r; });
        var axis = cols > 1 ? "x" : "y", rowNodes = {};
        ctlNames(c).filter(function (k) { return !ctlHidden(n, k); }).forEach(function (k) {
          var kd = ctlData(n, k), ko = ctlOptsOf(n, k), kind = effKind(c, kd, ko);
          var row = appRows[k];
          if (!row) return;
          row.classList.add("qb-m");
          // The free-layer parent is pointer-transparent; explicitly make each
          // module itself a reliable drag surface in the Builder.
          row.style.pointerEvents = "auto";
          row.style.userSelect = "none";
          row.style.touchAction = "none";
          if (isSel(n, k)) row.classList.add("sel");
          if (ko.locked) row.classList.add("lock");
          row.draggable = true;
          if (L.widgets[n]) {
            var pp0 = L.widgets[n].positions[k] || {};
            if (pp0.grp) row.dataset.grp = pp0.grp;
            if (isLockedMod(n, k)) row.dataset.elock = "1";
            row.style.zIndex = isSel(n, k) ? "5" : "1";
          }
          if (L.widgets && L.widgets[n]) {
            // The handle belongs to this module's own frame, not the zero-size
            // free-layer/card anchor. Keep the module as its containing block.
            row.style.position = "absolute";
            row.style.boxSizing = "border-box";
            row.style.overflow = "visible";
            var rs = el("span", "qb-module-rs");
            rs.style.position = "absolute";
            rs.style.right = "2px";
            rs.style.bottom = "2px";
            rs.style.width = "12px";
            rs.style.height = "12px";
            rs.style.zIndex = "30";
            rs.style.pointerEvents = "auto";
            rs.title = "Drag to resize module. Double-click: fit to content";
            rs.ondblclick = function (ev) {
              ev.preventDefault(); ev.stopPropagation(); if (isLockedMod(n, k)) return;
              snapshot();
              var nat = fitSize(n, k, row, Number((L.widgets[n].positions[k] || {}).width) || 0);
              L.widgets[n].positions[k] = Object.assign({}, L.widgets[n].positions[k] || {}, { width: Math.max(60, Math.min(2000, nat.w)), height: Math.max(28, Math.min(1000, nat.h)) });
              draw();
            };
            rs.onpointerdown = function (ev) {
              ev.preventDefault(); ev.stopPropagation(); if (isLockedMod(n, k)) return;
              var startX = ev.clientX, startY = ev.clientY, startW = row.offsetWidth, startH = row.offsetHeight, changed = false, lw = 0, lh = 0;
              var card = L.widgets[n], gid = card.positions[k] && card.positions[k].grp;
              var sx0 = fnum(row.style.left, 8), sy0 = fnum(row.style.top, 0);
              // Grouped: the other members of the group are scaled with this module, around its top-left corner
              var members = [], gItems = [];
              if (gid) {
                keys(card.positions).forEach(function (key) {
                  var p = card.positions[key], nd = p && p.grp === gid && key !== k ? rowNodeOf(n, key) : null;
                  if (nd && !isLockedMod(n, key)) members.push({ key: key, nd: nd, x: fnum(nd.style.left, 8), y: fnum(nd.style.top, 0), w: nd.offsetWidth, h: nd.offsetHeight });
                });
                card.texts.forEach(function (t) { if (t.grp === gid && !t.lock) gItems.push({ o: t, x: Number(t.x) || 0, y: Number(t.y) || 0, w: Number(t.width) || 220, h: Number(t.height) || 48 }); });
                card.images.forEach(function (im) { if (im.grp === gid && !im.lock) gItems.push({ o: im, x: Number(im.x) || 0, y: Number(im.y) || 0, w: Number(im.width) || 240, h: Number(im.height) || 160 }); });
              }
              var fx = 1, fy = 1;
              function scaled(it) {
                return { x: Math.max(0, Math.round(sx0 + (it.x - sx0) * fx)), y: Math.max(0, Math.round(sy0 + (it.y - sy0) * fy)),
                  w: Math.max(40, Math.round(it.w * fx)), h: Math.max(24, Math.round(it.h * fy)) };
              }
              function move(mv) {
                var nw = Math.max(60, Math.min(2000, snapV(startW + (mv.clientX - startX) / zoom)));
                var nh = Math.max(28, Math.min(1000, snapV(startH + (mv.clientY - startY) / zoom)));
                if (!changed) { snapshot(); changed = true; }
                card.positions[k] = Object.assign({}, card.positions[k] || {}, { width: nw, height: nh }); lw = nw; lh = nh;
                row.style.width = nw + "px"; row.style.height = nh + "px";
                fx = nw / startW; fy = nh / startH;
                members.forEach(function (m) {
                  var s = scaled(m);
                  m.nd.style.left = s.x + "px"; m.nd.style.top = s.y + "px"; m.nd.style.width = s.w + "px"; m.nd.style.height = s.h + "px";
                });
              }
              function done() {
                window.removeEventListener("pointermove", move); window.removeEventListener("pointerup", done);
                if (!changed) return;
                members.forEach(function (m) {
                  var s = scaled(m);
                  card.positions[m.key] = Object.assign({}, card.positions[m.key] || {}, { x: s.x, y: s.y, width: s.w, height: s.h });
                  fitWidget(n, m.key, s.w, s.h);
                });
                gItems.forEach(function (it) {
                  var s = scaled(it);
                  it.o.x = s.x; it.o.y = s.y; it.o.width = s.w; it.o.height = s.h;
                });
                fitWidget(n, k, lw, lh);
                draw();
              }
              window.addEventListener("pointermove", move); window.addEventListener("pointerup", done);
            };
            row.appendChild(rs);
          }
          row.title = "Drag to move this module. Drag on empty canvas to select multiple modules; Shift adds, Ctrl/Cmd toggles.";
          var dragKeys = [k];
          row.ondragstart = function (e) {
            e.stopPropagation();
            var ks = isSel(n, k) ? inOrder(c, sel.ks) : [k];
            dragKeys = ks.slice();
            if (!isSel(n, k)) { sel = { c: n, ks: [k] }; markSel(); }
            dragging = { t: "ctl", n: n, ks: ks };
            e.dataTransfer.setData("text/plain", ks.join(","));
          };
          if (L.widgets && L.widgets[n]) {
            row.draggable = false;
            // Capture before child controls can swallow pointer events. This is
            // important because the shared app renderer contains nested controls.
            row.addEventListener("pointerdown", function (ev) {
              if (ev.button !== 0 || ev.target.closest(".qb-module-rs")) return;
              ev.preventDefault();
              ev.stopPropagation();
              var current = { c: n, k: k };
              var mgrp = L.widgets[n].positions[k] && L.widgets[n].positions[k].grp;
              if (mgrp) { grpSelect(n, mgrp); dragGroup(ev, n, mgrp); return; }   // grouped modules move together
              var already = selectedModules.some(function (m) { return m.c === n && m.k === k; });
              if (ev.ctrlKey || ev.metaKey || ev.shiftKey) return;   // Ctrl / Shift + click adds or toggles in row.onclick; keep the current selection
              if (already && isMixed()) { dragItems(ev, selectionItems()); return; }   // frames and graphs move along
              if (!already) { selectedModules = [current]; selExtra = []; }
              selectedImage = null; selectedWidgets = [];
              var same = selectedModules.filter(function (m) { return m.c === n; }).map(function (m) { return m.k; });
              sel = { c: n, ks: same.length ? same : [k] };
              markSel();
              var sx = ev.clientX, sy = ev.clientY, moved = false;
              var starts = selectedModules.map(function (m) {
                var nd = null;
                Array.prototype.some.call(root.querySelectorAll(".qb-m[data-n][data-k]"), function (candidate) {
                  if (candidate.dataset.n === m.c && candidate.dataset.k === m.k) { nd = candidate; return true; }
                  return false;
                });
                var p = L.widgets[m.c] && L.widgets[m.c].positions[m.k] || {};
                return { c: m.c, key: m.k, nd: nd, x: nd ? fnum(nd.style.left, 8) : 8, y: nd ? fnum(nd.style.top, 0) : 0 };
              }).filter(function (s) { return !!s.nd && !isLockedMod(s.c, s.key); });
              if (!starts.length) { toast("Locked: unlock it in Properties or Objects to move it."); return; }
              function mv(m) {
                var dx = (m.clientX - sx) / zoom, dy = (m.clientY - sy) / zoom;
                if (!moved) { if (Math.abs(dx) + Math.abs(dy) < 3) return; snapshot(); moved = true; }
                var gd = starts.length ? moduleGuide(starts, dx, dy, m.altKey) : { hx: false, hy: false };
                starts.forEach(function (s) {
                  s.nx = Math.max(-anchorX(s.c), gd.hx ? Math.round(snapAbs(s.x + dx, anchorX(s.c)) + gd.ax) : snapAbs(s.x + dx, anchorX(s.c))); s.ny = Math.max(-anchorY(s.c), gd.hy ? Math.round(snapAbs(s.y + dy, anchorY(s.c)) + gd.ay) : snapAbs(s.y + dy, anchorY(s.c)));
                  s.nd.style.left = s.nx + "px"; s.nd.style.top = s.ny + "px";
                });
              }
              function up() {
                window.removeEventListener("pointermove", mv); window.removeEventListener("pointerup", up);
                clearGuides();
                if (!moved) return;
                starts.forEach(function (s) {
                  var card = L.widgets[s.c]; if (!card) return;
                  card.positions[s.key] = Object.assign({}, card.positions[s.key] || {}, { x: s.nx, y: s.ny });
                });
                draw();
              }
              window.addEventListener("pointermove", mv); window.addEventListener("pointerup", up);
            }, true);
          }
          row.ondragover = function (e) {
            if (!dragging) return;
            if (dragging.t === "kind") { e.preventDefault(); e.stopPropagation(); clearMarks(); row.dataset.drop = "on"; return; }
            if (dragging.t === "ctl" && dragging.n === n && !has(dragging.ks, k)) {
              e.preventDefault(); e.stopPropagation(); markDrop(row, firstHalf(e, row, axis), axis);
            }
          };
          row.ondrop = function (e) {
            if (!dragging) return;
            var d = dragging;
            if (d.t === "kind") {   // widget dropped on one control
              e.preventDefault(); e.stopPropagation(); dragging = null; clearMarks();
              applyWidget(d.id, n, d.id.indexOf("view:") === 0 ? [] : [k]);
              return;
            }
            if (d.t !== "ctl" || d.n !== n || has(d.ks, k)) return;
            e.preventDefault(); e.stopPropagation();
            var before = firstHalf(e, row, axis);
            dragging = null; clearMarks(); snapshot();
            var list = ctlNames(c).filter(function (z) { return !has(d.ks, z); });
            var at = list.indexOf(k); if (!before) at++;
            list.splice.apply(list, [at, 0].concat(d.ks));
            L.order.controls[n] = list;
            draw();
          };
          row.onclick = function (e) {
            e.stopPropagation();
            if (suppressNextClick) { suppressNextClick = false; return; }
            var gp = L.widgets[n] && L.widgets[n].positions[k] && L.widgets[n].positions[k].grp;
            var gm = gp ? keys(L.widgets[n].positions).filter(function (q) { return L.widgets[n].positions[q].grp === gp && rowNodeOf(n, q); }).map(function (q) { return { c: n, k: q }; }) : [{ c: n, k: k }];
            if (e.ctrlKey || e.metaKey || e.shiftKey) selExtra = currentExtras();   // keep selected frames / graphs
            if (e.ctrlKey || e.metaKey) {   // Ctrl: toggle
              var at = selectedModules.findIndex(function (m) { return m.c === n && m.k === k; });
              if (at >= 0) selectedModules = selectedModules.filter(function (m) { return !(m.c === n && gm.some(function (g) { return g.k === m.k; })); });
              else gm.forEach(function (g) { if (!selectedModules.some(function (m) { return m.c === g.c && m.k === g.k; })) selectedModules.push(g); });
            } else if (e.shiftKey) {   // Shift: add only
              gm.forEach(function (g) { if (!selectedModules.some(function (m) { return m.c === g.c && m.k === g.k; })) selectedModules.push(g); });
            } else { selectedModules = gm; selExtra = []; }
            selectedWidgets = [];
            selectedImage = null;
            var same = selectedModules.filter(function (m) { return m.c === n; }).map(function (m) { return m.k; });
            sel = { c: n, ks: same.length ? same : [k] };
            markSel();
            var rp = root && root.querySelector(".qb-right"); if (rp) drawRight(rp);
          };
          rowNodes[k] = row;
        });
        if (L.widgets && L.widgets[n]) {
          (L.widgets[n].images || []).forEach(function (im) {
            if (im.hidden) return;
            var isVid = im.type === "video", isFx = im.type === "line" || im.type === "nav";
            var frame = el("div", "qb-image-frame"), img = el(isVid || isFx ? "div" : "img", "qb-image" + (isVid ? " qb-video-ph" : "") + (isFx ? " qb-fx" : "") + ((selectedImage && selectedImage.c === n && selectedImage.id === im.id) || isExtraSel("img", n, im.id) ? " sel" : ""));
            if (isVid) {   // the editor never opens a camera stream: a labelled placeholder stands in for the picture
              img.textContent = "\u25B6 " + mediaLabel(im) + "\n" + (im.src ? shortUrl(im.src) : "Double-click to set the URL");
            } else if (isFx) { if (G.renderFx) G.renderFx(img, im, fxCtx()); }
            else { img.src = im.src || IMAGE_PLACEHOLDER; img.alt = ""; }
            img.draggable = false;
            img.dataset.card = n; img.dataset.imageId = im.id;
            frame.style.position = "absolute"; frame.style.left = (Number(im.x) || 0) + "px"; frame.style.top = (Number(im.y) || 0) + "px";
            frame.style.width = (Number(im.width) || 240) + "px"; frame.style.height = (Number(im.height) || 160) + "px";
            frame.style.zIndex = "2"; frame.title = "Drag to move; use the corner handle to resize";
            img.style.width = "100%"; img.style.height = "100%"; img.style.objectFit = im.fit === "cover" ? "cover" : "contain";
            img.onpointerdown = function (ev) {
              if (ev.button || ev.target.closest(".qb-image-rs")) return;
              // Double press is detected here: a native dblclick is lost when the canvas is redrawn between the two clicks
              var tapNow = Date.now(), dbl = !!lastImgTap && lastImgTap.c === n && lastImgTap.id === im.id && tapNow - lastImgTap.t < 500 &&
                Math.abs(ev.clientX - lastImgTap.x) + Math.abs(ev.clientY - lastImgTap.y) < 16;
              lastImgTap = dbl ? null : { c: n, id: im.id, t: tapNow, x: ev.clientX, y: ev.clientY };
              if (dbl) { ev.preventDefault(); ev.stopPropagation(); imageActivate(n, im); return; }
              ev.preventDefault(); ev.stopPropagation();
              var meImg = { c: n, t: "img", id: im.id };
              if (ev.ctrlKey || ev.metaKey || ev.shiftKey) {   // Ctrl toggles, Shift adds: frames join the module / graph selection
                modifySel(im.grp ? grpMembers(n, im.grp) : { mods: [], ex: [meImg] }, (ev.ctrlKey || ev.metaKey) && hasExtra(currentExtras(), meImg));
                return;
              }
              if (im.grp) { grpSelect(n, im.grp, { c: n, id: im.id }); dragGroup(ev, n, im.grp); return; }
              if (isMixed() && isExtraSel("img", n, im.id)) { dragItems(ev, selectionItems()); return; }   // part of a selection: move it all
              selectedWidgets = []; selectedImage = { c: n, id: im.id }; selectedModules = []; selExtra = []; sel = { c: n, ks: [] };
              markSel(); var rp = root && root.querySelector(".qb-right"); if (rp) drawRight(rp);
              if (im.lock || (L.comp[n] || {}).lock) return;
              var sx = ev.clientX, sy = ev.clientY, ox = Number(im.x) || 0, oy = Number(im.y) || 0, moved = false;
              var canvas = frame.closest(".qb-canvas"), ax = anchorX(n), ay = anchorY(n);
              function move(m) {
                var dx = (m.clientX - sx) / zoom, dy = (m.clientY - sy) / zoom;
                if (!moved) { if (Math.abs(dx) + Math.abs(dy) < 5) return; snapshot(); moved = true; lastImgTap = null; }   // ignore hand jitter
                var nx = Math.max(-ax, snapAbs(ox + dx, ax)), ny = Math.max(-ay, snapAbs(oy + dy, ay));
                if (canvas) {
                  var gd = guides(canvas, { x: nx + ax, y: ny + ay, w: frame.offsetWidth, h: frame.offsetHeight }, canvasItemRects(canvas, [frame]), m.altKey, canvas);
                  if (gd.hx) nx = Math.max(-ax, Math.round(nx + gd.ax));
                  if (gd.hy) ny = Math.max(-ay, Math.round(ny + gd.ay));
                }
                im.x = nx; im.y = ny;
                frame.style.left = im.x + "px"; frame.style.top = im.y + "px";
              }
              function up() { window.removeEventListener("pointermove", move); window.removeEventListener("pointerup", up); clearGuides(); if (moved) draw(); }
              window.addEventListener("pointermove", move); window.addEventListener("pointerup", up);
            };
            img.ondblclick = function (ev) {   // fallback; the double press is normally handled in onpointerdown
              ev.preventDefault(); ev.stopPropagation();
              if (Date.now() - imgActivatedAt < 700) return;
              imageActivate(n, im);
            };
            var resize = el("span", "qb-image-rs");
            resize.onpointerdown = function (ev) {
              ev.preventDefault(); ev.stopPropagation();
              selectedWidgets = []; selectedImage = { c: n, id: im.id }; selectedModules = []; selExtra = []; sel = { c: n, ks: [] };
              markSel(); var rp = root && root.querySelector(".qb-right"); if (rp) drawRight(rp);
              if (im.lock || (L.comp[n] || {}).lock) return;
              var sx = ev.clientX, sy = ev.clientY, sw = Number(im.width) || 240, sh = Number(im.height) || 160, changed = false;
              function move(m) {
                var nw = Math.max(24, Math.min(4000, snapV(sw + (m.clientX - sx) / zoom)));
                var nh = Math.max(24, Math.min(4000, snapV(sh + (m.clientY - sy) / zoom)));
                if (!changed) { snapshot(); changed = true; }
                im.width = nw; im.height = nh; frame.style.width = nw + "px"; frame.style.height = nh + "px";
              }
              function up() { window.removeEventListener("pointermove", move); window.removeEventListener("pointerup", up); if (changed) draw(); }
              window.addEventListener("pointermove", move); window.addEventListener("pointerup", up);
            };
            frame.appendChild(img); frame.appendChild(resize);
            rows.appendChild(frame);
          });
        }
        textNodes.forEach(function (x) { rows.appendChild(x); });
      }
      if (!isCustom) {
        var all = el("span", "qb-sa", "Select all controls");
        all.onclick = function (e) { e.stopPropagation(); setSel({ c: n, ks: ctlNames(c).filter(function (k) { return !ctlHidden(n, k); }) }); };
        tile.appendChild(all);   // absolute: not part of the measured card height
      }
    }

    // Drop targets: controls from another module, or widgets for the whole Canvas widget
    tile.ondragover = function (e) {
      if (!dragging) return;
      if (["ctl", "kind", "comp", "text", "textmove", "video", "graph", "image", "line", "nav"].indexOf(dragging.t) >= 0) { e.preventDefault(); e.stopPropagation(); }
    };
    tile.ondrop = function (e) {
      if (!dragging) return;
      var d = dragging;
      e.preventDefault(); e.stopPropagation();
      dragging = null; clearMarks();
      if (d.t === "graph" || d.t === "image" || d.t === "video" || d.t === "line" || d.t === "nav") {   // dropped over a graph: still a new item at the drop position
        var cr0 = tile.parentNode.getBoundingClientRect();
        dropNewItem(d, Math.max(0, snapV((e.clientX - cr0.left) / zoom)), Math.max(0, snapV((e.clientY - cr0.top) / zoom)));
        return;
      }
      if (d.t === "text") { if (L.widgets[n]) { snapshot(); addTextBox(n); draw(); } return; }
      if (d.t === "textmove") return;
      if (d.t === "ctl" && d.n === n && L.widgets[n]) return;
      if (d.t === "comp" && L.widgets[n]) { snapshot(); addModuleToWidget(n, d.n); draw(); return; }
      if (d.t === "ctl" && L.widgets[n]) {
        snapshot();
        d.ks.forEach(function (key) {
          var sourceCtl = ctlData(d.n, key), sourceBase = sourceCtl._source || (findComp(d.n).base || d.n), sourceName = sourceCtl._labelName || key;
          var oldPos = L.widgets[d.n] && L.widgets[d.n].positions[key] ? clone(L.widgets[d.n].positions[key]) : null; if (oldPos) delete oldPos.grp;
          addModuleToWidget(n, sourceBase, [sourceName]);
          if (L.widgets[d.n]) removeModuleControls(d.n, sourceBase, [sourceName]);
          moveOptsKey(d.n, key, n, sourceBase + "::" + sourceName);
          if (oldPos) L.widgets[n].positions[sourceBase + "::" + sourceName] = oldPos;
        });
        draw(); return;
      }
      if (d.t === "kind") { applyWidget(d.id, n, []); return; }
      if (d.t === "ctl") {
        snapshot();
        if (d.n === n || !toCard(d.n, d.ks, n)) { histByMode[viewMode].pop(); return; }
        sel = { c: n, ks: d.ks };
        draw();
      }
    };

    // Shift+click adds the widget to the selection, Ctrl+click toggles it
    tile.onclick = function (e) {
      e.stopPropagation();
      if (isCustom && !graphObject) return;
      if (suppressNextClick || !(e.ctrlKey || e.metaKey || e.shiftKey)) return;
      if (selectedModules.length || selExtra.length || selectedImage) {   // together with modules / frames: one mixed selection
        var meG = { c: n, t: "graph" };
        modifySel(o.grp ? grpMembers(n, o.grp) : { mods: [], ex: [meG] }, (e.ctrlKey || e.metaKey) && hasExtra(currentExtras(), meG));
        return;
      }
      var base = baseWidgets(), at = base.indexOf(n);
      if ((e.ctrlKey || e.metaKey) && at >= 0) base.splice(at, 1);
      else if (at < 0) base.push(n);
      selectedWidgets = base; selectedModules = []; selExtra = []; selectedImage = null;
      sel = base.length ? { c: base[base.length - 1], ks: [] } : null;
      draw();
    };

    // Move the widget (or all selected widgets) by dragging its header or empty area
    tile.onpointerdown = function (e) {
      if (isCustom && (!graphObject || !e.target.closest("canvas.gview"))) return;
      if (e.button || e.target.closest(".qb-m, .qb-r, button:not(.titlebtn), .qb-rs, .qb-sa")) return;
      if (e.ctrlKey || e.metaKey || e.shiftKey) return;   // modifier click: tile.onclick adds (Shift) or toggles (Ctrl) the graph
      e.preventDefault();
      if (graphObject && isMixed() && isExtraSel("graph", n)) { dragItems(e, selectionItems()); return; }   // part of a selection: move it all
      if (graphObject && o.grp && !(selectedWidgets.length > 1 && has(selectedWidgets, n))) {   // a grouped graph moves with its group
        grpSelect(n, o.grp); dragGroup(e, n, o.grp); return;
      }
      var inMulti = selectedWidgets.length > 1 && has(selectedWidgets, n);
      if (!inMulti) { selectedWidgets = []; setSel({ c: n, ks: [] }); }
      if ((L.comp[n] || {}).lock) return;   // locked widgets can be selected but not moved
      var names = (inMulti ? selectedWidgets : [n]).filter(function (m) { return !(L.comp[m] || {}).lock && !!tileOf(m); });
      var starts = names.map(function (m) {
        var om = L.comp[m] || {}, tm = tileOf(m);
        return { n: m, t: tm, x: Number(om.x) || 0, y: Number(om.y) || 0, w: tm.offsetWidth, h: tm.offsetHeight };
      });
      var minX = Math.min.apply(null, starts.map(function (s) { return s.x; })), minY = Math.min.apply(null, starts.map(function (s) { return s.y; }));
      var maxR = Math.max.apply(null, starts.map(function (s) { return s.x + s.w; })), maxB = Math.max.apply(null, starts.map(function (s) { return s.y + s.h; }));
      var me = starts.filter(function (s) { return s.n === n; })[0] || starts[0];
      var dOffX = me.t.offsetLeft - me.x, dOffY = me.t.offsetTop - me.y;   // measured minus stored position (normally 0)
      var sx = e.clientX, sy = e.clientY, moved = false;
      var skipTiles = starts.map(function (s) { return s.t; });
      function clampX(v) { return Math.max(-minX, Math.min(canvasW() - maxR, v)); }
      function mv(ev) {
        var ddx = clampX(snapV(me.x + (ev.clientX - sx) / zoom) - me.x), ddy = Math.max(-minY, snapV(me.y + (ev.clientY - sy) / zoom) - me.y);
        if (ddx || ddy || moved) {
          var gd = guides(tile.parentNode, { x: minX + ddx + dOffX, y: minY + ddy + dOffY, w: maxR - minX, h: maxB - minY }, canvasItemRects(tile.parentNode, skipTiles), ev.altKey, tile.parentNode);
          if (gd.hx) ddx = clampX(Math.round(ddx + gd.ax));
          if (gd.hy) ddy = Math.max(-minY, Math.round(ddy + gd.ay));
        }
        if (!moved) { if (!ddx && !ddy) return; snapshot(); moved = true; }
        starts.forEach(function (s) {
          compOpt(s.n, "x", s.x + ddx); compOpt(s.n, "y", s.y + ddy);
          s.t.style.left = (s.x + ddx) + "px"; s.t.style.top = (s.y + ddy) + "px";
        });
      }
      function up() {
        window.removeEventListener("pointermove", mv);
        window.removeEventListener("pointerup", up);
        clearGuides();
        if (moved) { tileMoved = true; setTimeout(function () { tileMoved = false; }, 80); var r = root && root.querySelector(".qb-right"); if (r) drawRight(r); updateBar(); }
        else if (inMulti) { selectedWidgets = []; setSel({ c: n, ks: [] }); }   // plain click on a group member: select only it
      }
      window.addEventListener("pointermove", mv);
      window.addEventListener("pointerup", up);
    };

    // resize handle (bottom-right corner): width and height; double-click = automatic height
    var hdl = el("div", "qb-rs");
    // Keep the graph handle inside the graph tile's border box; the tile clips
    // its contents so an external offset would otherwise look detached.
    hdl.style.position = "absolute";
    hdl.style.right = "0";
    hdl.style.bottom = "0";
    hdl.style.width = "16px";
    hdl.style.height = "16px";
    hdl.style.zIndex = "60";
    hdl.style.pointerEvents = "auto";
    hdl.title = "Drag to resize. Double-click: automatic height";
    hdl.ondblclick = function (e) { e.stopPropagation(); snapshot(); compOpt(n, "height", ""); draw(); };
    hdl.onpointerdown = function (e) {
      if (e.button) return;
      e.preventDefault(); e.stopPropagation();
      var sx = e.clientX, sy = e.clientY, ow = Number((L.comp[n] || {}).width) || DEF_W, oh = tile.offsetHeight, changed = false;
      // A card with a graph: vertical resize also grows / shrinks the graph (viewH)
      var gcv = tile.querySelector("canvas.gview"), vh0 = gcv ? gcv.offsetHeight : 0;
      function mv(ev) {
        var nw = Math.max(MIN_W, Math.min(2000, snapV(ow + (ev.clientX - sx) / zoom)));
        var nh = Math.max(MIN_H, Math.min(1600, snapV(oh + (ev.clientY - sy) / zoom)));
        if (!changed) { snapshot(); changed = true; }
        if (gcv) {
          // The graph height is the tile height, so the handle stays on the graph's bottom-right corner
          var vh = Math.max(80, Math.min(1200, Math.round(vh0 + (nh - oh))));
          compOpt(n, "width", nw); compOpt(n, "height", vh); compOpt(n, "viewH", vh);
          tile.style.width = nw + "px";
          tile.style.setProperty("height", vh + "px", "important");
          gcv.style.height = vh + "px";
        } else {
          compOpt(n, "width", nw); compOpt(n, "height", nh);
          tile.style.width = nw + "px"; tile.style.height = nh + "px";
        }
      }
      function up() {
        window.removeEventListener("pointermove", mv);
        window.removeEventListener("pointerup", up);
        if (changed) draw();
      }
      window.addEventListener("pointermove", mv);
      window.addEventListener("pointerup", up);
    };
    if (!collapsed && !o.lock && graphObject) tile.appendChild(hdl);
  }

  function drawCenter(pane) {
    var cw = canvasW(), maxR = Math.max(cw, Number(L.page.canvasWidth) || cw), maxB = Math.max(900, Number(L.page.canvasHeight) || 900);
    var names = compNames().filter(function (n) { return visible(n) && inActiveScope(n); });
    names.forEach(function (n) {
      var o = L.comp[n] || {}, c = findComp(n);
      maxR = Math.max(maxR, (Number(o.x) || 0) + (Number(o.width) || DEF_W) + 40);
      maxB = Math.max(maxB, (Number(o.y) || 0) + (Number(o.height) || (c ? estH(c) : 120)) + 220);
    });
    var wrap = el("div", "qb-zw");
    wrap.style.width = Math.round(maxR * zoom) + "px";
    wrap.style.height = Math.round(maxB * zoom) + "px";
    var canvas = el("div", "qb-canvas");
    canvas.style.width = maxR + "px";
    canvas.style.height = maxB + "px";
    canvas.style.transform = "scale(" + zoom + ")";
    var page = el("div", "qb-page", (viewMode === "mobile" ? "MOBILE PAGE AREA \u00B7 " : "PAGE AREA \u00B7 ") + cw + " px (the operating page scales this width to the window)");
    page.style.width = cw + "px";
    page.style.fontSize = Math.round(PAGE_LABEL_PX / zoom) + "px";   // divided by zoom: the on-screen size stays PAGE_LABEL_PX
    page.style.height = (Number(L.page.canvasHeight) || maxB) + "px";
    page.style.maxWidth = "100%";
    var activePageObj = activePageObject();
    var importedPageBg = (activePageObj && activePageObj.background) ||
      (L.uciPageBackgrounds && L.uciPageBackgrounds[activePageId]);
    if (importedPageBg) {
      page.style.setProperty("background-color", importedPageBg, "important");
      page.style.setProperty("background-image", "none", "important");
      page.style.setProperty("background-blend-mode", "normal", "important");
    }
    canvas.appendChild(page);
    names.forEach(function (n) { drawTile(canvas, n); });
    if (!names.length) canvas.appendChild(el("div", "qb-empty", "Drag a Code Name from the library onto the canvas"));
    // Click on empty canvas clears the selection (modifier keys keep it)
    canvas.onclick = function (e) {
      if (suppressNextClick || e.ctrlKey || e.metaKey || e.shiftKey) return;
      selectedWidgets = []; selectedModules = []; selExtra = []; selectedImage = null; setSel(null);
    };
    canvas.addEventListener("contextmenu", function (e) {
      if (!currentAlignItems().length) return;
      e.preventDefault(); e.stopPropagation(); showAlignMenu(e.clientX, e.clientY);
    });
    // Drag on empty canvas to marquee-select without holding Ctrl.
    // Shift adds to the selection; Ctrl/Cmd toggles. Dragging directly on a
    // module moves that module, while resize handles / text / images keep their
    // own pointer interactions.
    canvas.addEventListener("pointerdown", function (e) {
      if (e.button !== 0) return;
      if (e.target.closest("input,textarea,select,button,.qb-m,.qb-rs,.qb-module-rs,.qb-image-rs,.qb-image-frame,.qb-free-text,canvas.gview")) return;
      e.preventDefault(); e.stopPropagation();
      var toggle = e.ctrlKey || e.metaKey;
      var additive = toggle || e.shiftKey;
      var sx = e.clientX, sy = e.clientY, cr = canvas.getBoundingClientRect(), box = null, moved = false;
      function paint(ev) {
        var x = (ev.clientX - cr.left) / zoom, y = (ev.clientY - cr.top) / zoom;
        var x0 = (sx - cr.left) / zoom, y0 = (sy - cr.top) / zoom;
        box.className = "qb-marquee " + (ev.clientX < sx ? "cross" : "win");
        box.style.left = Math.min(x0, x) + "px"; box.style.top = Math.min(y0, y) + "px";
        box.style.width = Math.abs(x - x0) + "px"; box.style.height = Math.abs(y - y0) + "px";
      }
      function move(ev) {
        if (!moved) {
          if (Math.abs(ev.clientX - sx) + Math.abs(ev.clientY - sy) < 4) return;
          moved = true; box = el("div", "qb-marquee"); canvas.appendChild(box);
        }
        paint(ev);
      }
      function up(ev) {
        window.removeEventListener("pointermove", move); window.removeEventListener("pointerup", up);
        if (!moved) return;   // a plain click on empty canvas clears selection
        box.remove();
        var left = Math.min(sx, ev.clientX), right = Math.max(sx, ev.clientX);
        var top = Math.min(sy, ev.clientY), bottom = Math.max(sy, ev.clientY);
        var windowSelect = ev.clientX >= sx;
        function hitRect(node) {
          var r = node.getBoundingClientRect();
          return windowSelect
            ? (r.left >= left && r.right <= right && r.top >= top && r.bottom <= bottom)
            : (r.right >= left && r.left <= right && r.bottom >= top && r.top <= bottom);
        }
        suppressNextClick = true;
        setTimeout(function () { suppressNextClick = false; }, 80);

        // Modules, image / video frames and graphs under the rectangle are selected together.
        // Only when the rectangle holds nothing but graphs, the graphs are selected as widgets (below).
        var hits = [], imgHits = [];
        Array.prototype.forEach.call(canvas.querySelectorAll(".qb-m[data-n][data-k]"), function (node) {
          if (L.widgets[node.dataset.n] && hitRect(node)) hits.push({ c: node.dataset.n, k: node.dataset.k });
        });
        Array.prototype.forEach.call(canvas.querySelectorAll(".qb-image"), function (node) {
          if (node.dataset.card && hitRect(node)) imgHits.push({ c: node.dataset.card, t: "img", id: node.dataset.imageId });
        });
        var txtHits = [];
        Array.prototype.forEach.call(canvas.querySelectorAll(".qb-free-text"), function (node) {
          if (node.dataset.card && hitRect(node)) txtHits.push({ c: node.dataset.card, t: "text", id: node.dataset.textId });
        });
        if (hits.length || imgHits.length || txtHits.length) {
          var gIn = [];
          Array.prototype.forEach.call(canvas.querySelectorAll(".qb-tile.graph-object"), function (node) { if (hitRect(node)) gIn.push({ c: node.dataset.n, t: "graph" }); });
          var nextM = additive ? currentModules() : [], nextE = additive ? currentExtras() : [];
          hits.forEach(function (h) {
            // Shift or Ctrl: always add. A module that is already selected stays selected.
            if (!nextM.some(function (m) { return m.c === h.c && m.k === h.k; })) nextM.push(h);
          });
          imgHits.concat(txtHits, gIn).forEach(function (x) {
            var i = indexOfExtra(nextE, x);
            if (toggle && i >= 0) nextE.splice(i, 1); else if (i < 0) nextE.push(x);
          });
          setMixed(nextM, nextE);
          draw();
          toast((nextM.length + nextE.length) + " item(s) selected.");
          return;
        }

        var graphHits = [];
        Array.prototype.forEach.call(canvas.querySelectorAll(".qb-tile.graph-object"), function (node) {
          if (hitRect(node)) graphHits.push(node.dataset.n);
        });
        var nextW = additive ? baseWidgets() : [];
        graphHits.forEach(function (cn) {
          var i = nextW.indexOf(cn);
          if (toggle) { if (i >= 0) nextW.splice(i, 1); else nextW.push(cn); }
          else if (i < 0) nextW.push(cn);
        });
        selectedWidgets = nextW; selectedModules = []; selExtra = []; selectedImage = null;
        sel = nextW.length ? { c: nextW[nextW.length - 1], ks: [] } : null;
        draw();
        toast(nextW.length + " object(s) selected.");
      }
      window.addEventListener("pointermove", move); window.addEventListener("pointerup", up);
    }, true);
    canvas.ondragover = function (e) { if (dragging) e.preventDefault(); };
    canvas.ondrop = function (e) {
      if (!dragging) return;
      e.preventDefault();
      var d = dragging, r = canvas.getBoundingClientRect();
      dragging = null; clearMarks();
      var px = Math.max(0, snapV((e.clientX - r.left) / zoom)), py = Math.max(0, snapV((e.clientY - r.top) / zoom));
      if (d.t === "kind") { toast("Drop a widget onto a control."); return; }
      if (d.t === "graph" || d.t === "image" || d.t === "video" || d.t === "line" || d.t === "nav") { dropNewItem(d, px, py); return; }
      snapshot();
      if (d.t === "text") { var textWidget = newWidget(px, py); addTextBox(textWidget); draw(); return; }
      if (d.t === "comp") {
        delete L.hide.components[d.n];
        compOpt(d.n, "x", px); compOpt(d.n, "y", py);
        var placedId = placeModuleOnCanvas(d.n);
        if (!placedId) { V_ = buildView(); sel = { c: d.n, ks: [] }; }
      } else if (d.t === "ctl") {
        var src = findComp(d.n);
        if (src) {
          moveControlsToNewWidget(d.n, inOrder(src, d.ks));
          var gid = sel && sel.c;
          if (gid && L.widgets[gid]) {
            compOpt(gid, "x", px); compOpt(gid, "y", py);
            compOpt(gid, "width", 300); compOpt(gid, "height", 76);
            V_ = buildView();
            var flow = { x: 0, y: 0, h: 0 };
            var card = L.widgets[gid];
            (card.modules || []).forEach(function (m) {
              m.controls.forEach(function (name) {
                var key = m.base + "::" + name;
                var sz = defSize(gid, key);
                if (flow.x > 0 && flow.x + sz.w > 600) { flow.x = 0; flow.y += flow.h + 8; flow.h = 0; }
                card.positions[key] = Object.assign({}, card.positions[key] || {}, { x: flow.x, y: flow.y, width: sz.w, height: sz.h });
                flow.x += sz.w + 8; flow.h = Math.max(flow.h, sz.h);
              });
            });
          }
        }
      }
      draw();
    };
    wrap.appendChild(canvas);
    pane.appendChild(wrap);
  }

  // ---------- right pane: properties ----------
  function drawRight(pane) {
    pane.replaceChildren();
    var c = sel && findComp(sel.c);
    var head = el("div", "qb-ph");
    head.appendChild(el("span", null, "Properties"));
    head.appendChild(el("span", "qb-badge", !c ? "Page" : isMixed() ? (selectedModules.length + selExtra.length) + " items" : multiWidgets() ? selectedWidgets.length + " modules" : sel.ks.length === 1 ? "Control" : sel.ks.length > 1 ? sel.ks.length + " controls" : c.custom ? ((L.comp[c.Name] || {}).view ? "Graph" : "Modules") : c.group ? "Module group" : "Code Name module"));
    pane.appendChild(head);
    // Property filter (type part of a label to show only matching fields) and expand / collapse all
    var fr = el("div", "qb-pfilter"), fi = el("input");
    fi.type = "search"; fi.placeholder = "Filter properties..."; fi.value = propQ; fi.setAttribute("autocomplete", "off");
    fi.oninput = function () { propQ = fi.value; applyPropFilter(pane); };
    fi.onkeydown = function (e) { e.stopPropagation(); };
    var exAll = el("button", null, "\u25BE"), coAll = el("button", null, "\u25B4");
    exAll.type = coAll.type = "button"; exAll.title = "Expand all sections"; coAll.title = "Collapse all sections";
    exAll.onclick = function () { pane.querySelectorAll("details.qb-sec").forEach(function (d) { d.open = true; }); };
    coAll.onclick = function () { pane.querySelectorAll("details.qb-sec").forEach(function (d) { d.open = false; }); };
    fr.appendChild(fi); fr.appendChild(exAll); fr.appendChild(coAll);
    pane.appendChild(fr);
    if (c) {
      if (isMixed()) {   // modules, frames and graphs selected together: bulk tools, then align
        drawBulkMixed(pane);
        alignSection(pane, "Align " + (selectedModules.length + selExtra.length) + " items", mixedAlignItems);
        applyPropFilter(pane);
        return;
      }
      if (multiWidgets()) {   // several widgets: bulk tools, then align; nothing else
        drawBulkWidgets(pane);
        drawAlign(pane);
        applyPropFilter(pane);
        return;
      }
      if (sel.ks.length > 1) drawBulk(pane, c, sel.ks);   // "N controls selected" on top
      if (selectedModuleEntries().length > 1) drawAlignModules(pane, c);
      drawWidget(pane, c);
      if (L.widgets && L.widgets[c.Name]) {
        if (selectedImage && selectedImage.c === c.Name) {
          var image = (L.widgets[c.Name].images || []).filter(function (im) { return im.id === selectedImage.id; })[0];
          if (image) {
            var ib = section(pane, "imageprops", "Image properties", true);
            ib.appendChild(fld("Image X Position (px)", num((Number(image.x) || 0) + anchorX(c.Name), 0, 10000, function (v) { image.x = v === "" ? 0 : v - anchorX(c.Name); })));
            ib.appendChild(fld("Image Y Position (px)", num((Number(image.y) || 0) + anchorY(c.Name), 0, 10000, function (v) { image.y = v === "" ? 0 : v - anchorY(c.Name); })));
            ib.appendChild(fld("Image width (px)", num(image.width, 24, 4000, function (v) { image.width = v; })));
            ib.appendChild(fld("Image height (px)", num(image.height, 24, 4000, function (v) { image.height = v; })));
            if (image.type === "line") {
              ib.appendChild(fld("Direction", selectOf([["h", "Horizontal"], ["v", "Vertical"], ["d1", "Diagonal \\"], ["d2", "Diagonal /"]], image.lineDir || "h", function (v) { image.lineDir = v; })));
              ib.appendChild(fld("Line style", selectOf([["solid", "Solid"], ["dash", "Dashed"], ["dot", "Dotted"], ["wave", "Wave"]], image.lineStyle || "solid", function (v) { image.lineStyle = v; })));
              ib.appendChild(fld("Thickness (px)", num(image.lineWidth, 1, 40, function (v) { image.lineWidth = v === "" ? 4 : v; }, "4", true)));
              ib.appendChild(fld("Color", color(image.lineColor, function (v) { image.lineColor = v || "#4fb3e8"; }, "#4fb3e8")));
              if ((image.lineStyle || "solid") === "wave") {
                ib.appendChild(fld("Wave height (px)", num(image.lineAmp, 1, 60, function (v) { setOrDel(image, "lineAmp", v); }, "auto")));
                ib.appendChild(fld("Wave length (px)", num(image.lineWave, 8, 400, function (v) { setOrDel(image, "lineWave", v); }, "auto")));
              }
              ib.appendChild(el("p", "qb-hint", "Resize the frame to change the length. A diagonal line runs corner to corner."));
            } else if (image.type === "nav") {
              ib.appendChild(fld("Switches", selectOf([["page", "Page"], ["view", "Layer"]], image.navKind || "page", function (v) { image.navKind = v; })));
              ib.appendChild(fld("Direction", selectOf([["h", "Horizontal"], ["v", "Vertical"]], image.navOrient === "v" ? "v" : "h", function (v) {
                image.navOrient = v;
              })));
              ib.appendChild(fld("Font size (px)", num(image.navSize, 10, 48, function (v) { image.navSize = v === "" ? 16 : v; }, "16")));
              ib.appendChild(fld("Active color", color(image.navColor, function (v) { setOrDel(image, "navColor", v); }, "#2866a7")));
              ib.appendChild(el("p", "qb-hint", "Buttons are built from the Page / Layer tree. Use Show selected on every page to keep the switcher on all pages."));
            } else if (image.type === "video") {
              ib.appendChild(fld("Video URL / Q-SYS Code Name", text(image.src, function (v) { image.src = v.trim(); }, "https://  or  Code Name")));
              ib.appendChild(fld("Stream type", selectOf([["auto", "Auto detect"], ["whep", "WebRTC (WHEP)"], ["hls", "HLS (.m3u8)"], ["mjpeg", "MJPEG"], ["qsys", "Q-SYS camera (jpeg.data)"], ["url", "Video file (MP4 / WebM)"]], image.streamType || "auto", function (v) { image.streamType = v; draw(); })));
              if (image.streamType === "qsys") ib.appendChild(fld("Q-SYS camera", selectOf([["", "(choose a Code Name)"]].concat(real.map(function (c) {
                var cam = (c.controls || []).some(function (x) { return (x.Name || x.name) === "jpeg.data"; });
                return [c.Name, c.Name + (cam ? "  (camera)" : "")];
              })), String(image.src || "").split("/")[0], function (v) { image.src = v; draw(); })));
              ib.appendChild(fld("Image fit", selectOf([["contain", "Contain"], ["cover", "Cover"]], image.fit, function (v) { image.fit = v; })));
              ib.appendChild(el("p", "qb-hint", image.streamType === "qsys"
                ? "Reads the hidden jpeg.data control of a Camera / USB Video Bridge (about 1 frame per second). Its Code Name must be in the Code Name list with Script Access External or All."
                : "Detected: " + mediaLabel(image) + ". Auto detect reads the URL (/whep, /api/webrtc, .m3u8, mjpeg). Browsers cannot play RTSP: relay the camera with go2rtc or MediaMTX."));
              ib.appendChild(chk("Autoplay muted", image.autoplay !== false, function (v) { image.autoplay = v; }));
              ib.appendChild(chk("Show controls", image.controls !== false, function (v) { image.controls = v; }));
            } else {
              var fileRow = el("div", "qb-brow"), fileBtn = el("button", null, image.src ? "Change image file..." : "Choose image file...");
              fileBtn.type = "button";
              fileBtn.onclick = function () { chooseImageFor(c.Name, image.id); };
              fileRow.appendChild(fileBtn); ib.appendChild(fileRow);
              ib.appendChild(fld("Image fit", selectOf([["contain", "Contain"], ["cover", "Cover"]], image.fit, function (v) { image.fit = v; })));
            }
            ib.appendChild(fld("Group", groupField(L.widgets[c.Name], image)));
            ib.appendChild(chk("Lock position (builder only)", image.lock, function (v) { setOrDel(image, "lock", v); }));
            ib.appendChild(btnRow([{ t: ({ video: "Remove Video", line: "Remove Line", nav: "Remove Switcher" })[image.type] || "Remove Image", fn: function () {
              L.widgets[c.Name].images = L.widgets[c.Name].images.filter(function (im) { return im.id !== image.id; });
              selectedImage = null;
            } }]));
          }
        }
        var selectedUci = selExtra.map(function(e){return e.t === "text" ? textOf(e.c,e.id) : null;}).filter(function(t){return t && t.uci;})[0];
        if (selectedUci) {
          var ub = section(pane,"uci-object","UCI Object · "+(selectedUci.uciId||selectedUci.text),true);
          ub.appendChild(el("p","qb-hint","Object type: "+(selectedUci.uciKind||"object")+(selectedUci.uciClass ? " · "+selectedUci.uciClass.split(".").pop() : "")));
          ub.appendChild(fld("X (px)",num((Number(selectedUci.x)||0)+anchorX(c.Name),0,10000,function(v){selectedUci.x=v-anchorX(c.Name);} )));
          ub.appendChild(fld("Y (px)",num((Number(selectedUci.y)||0)+anchorY(c.Name),0,10000,function(v){selectedUci.y=v-anchorY(c.Name);} )));
          ub.appendChild(fld("Width (px)",num(selectedUci.width,4,4000,function(v){selectedUci.width=v;})));
          ub.appendChild(fld("Height (px)",num(selectedUci.height,4,3000,function(v){selectedUci.height=v;})));
          ub.appendChild(fld("Label",text(selectedUci.text,function(v){selectedUci.text=v;draw();})));
          ub.appendChild(chk("Lock object",!!selectedUci.lock,function(v){selectedUci.lock=v;}));
          ub.appendChild(chk("Hidden",!!(selectedUci.uciStyle&&selectedUci.uciStyle.hidden),function(v){selectedUci.uciStyle=selectedUci.uciStyle||{};selectedUci.uciStyle.hidden=v;draw();}));
          var us = selectedUci.uciStyle = selectedUci.uciStyle || {};
          ub.appendChild(fld("Background color",color(us.bg,function(v){us.bg=v;draw();},"#ffffff")));
          ub.appendChild(fld("Text / foreground color",color(us.fg,function(v){us.fg=v;draw();},"#333333")));
          ub.appendChild(fld("Border color",color(us.stroke,function(v){us.stroke=v;draw();},"#666666")));
          ub.appendChild(fld("Border width (px)",num(us.strokeWidth,0,24,function(v){us.strokeWidth=v;draw();},"0")));
          ub.appendChild(fld("Font size (px)",num(us.fontSize,6,200,function(v){us.fontSize=v;draw();},"14")));
          ub.appendChild(fld("Corner radius (px)",num(us.radius,0,200,function(v){us.radius=v;draw();},"0")));
          ub.appendChild(fld("Text alignment",selectOf([["left","Left"],["center","Center"],["right","Right"]],us.align||"left",function(v){us.align=v;draw();})));
          ub.appendChild(fld("Vertical alignment",selectOf([["top","Top"],["center","Center"],["bottom","Bottom"]],us.valign||"center",function(v){us.valign=v;draw();})));
          var bindEntry=(L.widgets[c.Name].uci||[]).filter(function(e){return e.id===selectedUci.uciId;})[0];
          ub.appendChild(el("p","qb-hint",bindEntry&&bindEntry.on ? "Bound to: "+bindEntry.base+" / "+bindEntry.ctl : "This object is not bound yet. Geometry and visual properties are preserved independently."));
        }
        var tb = section(pane, "textboxes", "Text Boxes", true);
        L.widgets[c.Name].texts.filter(function(t){return !t.uci;}).forEach(function (t, i) {
          tb.appendChild(fld("Text " + (i + 1), textarea(t.text, function (v) {
            t.text = v;
            var node = root && Array.prototype.filter.call(root.querySelectorAll(".qb-free-text"), function (el) { return el.dataset.textId === t.id; })[0];
            if (node) node.textContent = v || "Text";
          })));
          tb.appendChild(fld("Position X (px)", num((Number(t.x) || 0) + anchorX(c.Name), 0, 10000, function (v) { t.x = v === "" ? 0 : v - anchorX(c.Name); })));
          tb.appendChild(fld("Position Y (px)", num((Number(t.y) || 0) + anchorY(c.Name), 0, 10000, function (v) { t.y = v === "" ? 0 : v - anchorY(c.Name); })));
          tb.appendChild(fld("Width", num(t.width, 40, 2000, function (v) { t.width = v; })));
          tb.appendChild(fld("Height", num(t.height, 24, 1000, function (v) { t.height = v; })));
          tb.appendChild(fld("Font", fontInput(t.font, function (v) { setOrDel(t, "font", v); })));
          tb.appendChild(fld("Font size (px)", num(t.size, 8, 200, function (v) { setOrDel(t, "size", v); }, "14")));
          tb.appendChild(fld("Text color", color(t.color, function (v) { setOrDel(t, "color", v); }, "#223640")));
          tb.appendChild(fld("Align", selectOf(HP, t.align, function (v) { setOrDel(t, "align", v); })));
          tb.appendChild(chk("Bold", t.bold, function (v) { setOrDel(t, "bold", v); }));
          tb.appendChild(chk("Italic", t.italic, function (v) { setOrDel(t, "italic", v); }));
          tb.appendChild(chk("Drop shadow", t.shadow, function (v) { setOrDel(t, "shadow", v); }));
          tb.appendChild(chk("Transparent background", t.plain, function (v) { setOrDel(t, "plain", v); }));
          tb.appendChild(fld("Group", groupField(L.widgets[c.Name], t)));
          tb.appendChild(chk("Lock position (builder only)", t.lock, function (v) { setOrDel(t, "lock", v); }));
          tb.appendChild(btnRow([{ t: "Remove Text Box", fn: function () { L.widgets[c.Name].texts.splice(i, 1); draw(); } }]));
        });
        if (!L.widgets[c.Name].texts.some(function(t){return !t.uci;})) { tb.hidden = true; }
      }
      if (sel.ks.length === 1) drawOne(pane, c, sel.ks[0]);
    }
    if (!c) drawPage(pane, true);
    if (!c) pane.appendChild(el("p", "qb-hint qb-pad", "Select a module or control on the canvas to edit it."));
    if (c) orderSections(pane);
    applyPropFilter(pane);
  }
  // Section order of the right pane (unknown ids go last)
  var SEC_RANK = { "c-bulk": 1, "c-widgets": 1, "align": 2, "page": 3, "widget": 4, "cframe": 5, "cdefault": 6,
    "imageprops": 7, "uci": 8, "uci-object": 8, "c-source": 8, "c-widget": 9, "c-basic": 10, "c-place": 11, "c-behav": 12, "textboxes": 98, "graph": 99 };
  function orderSections(pane) {
    var list = Array.prototype.slice.call(pane.querySelectorAll("details.qb-sec"));
    function rk(d) { var r = SEC_RANK[d.dataset.id]; return r === undefined ? 99 : r; }
    list.map(function (d, i) { return { d: d, i: i }; })
      .sort(function (a, b) { return (rk(a.d) - rk(b.d)) || (a.i - b.i); })
      .forEach(function (e) { pane.appendChild(e.d); });
  }
  // Bulk tools for several selected widgets
  function drawBulkWidgets(pane) {
    var names = selectedWidgets.filter(function (n) { return !!findComp(n); });
    var b = section(pane, "c-widgets", names.length + " modules selected");
    var allLocked = names.every(function (n) { return (L.comp[n] || {}).lock; });
    b.appendChild(btnRow([
      { t: allLocked ? "Unlock all" : "Lock all", fn: function () { names.forEach(function (n) { compOpt(n, "lock", !allLocked); }); } },
      { t: "Bring to front", fn: function () { names.forEach(function (n) { setZ(n, 1); }); } },
      { t: "Send to back", fn: function () { names.forEach(function (n) { setZ(n, -1); }); } }
    ]));
    b.appendChild(btnRow([
      { t: "Group", title: "Move the selected widgets (graphs, images and video included) together", fn: function () { groupWidgets(names, false); } },
      { t: "Ungroup", title: "Dissolve the groups of the selected widgets", fn: function () { groupWidgets(names, true); } }
    ]));
    b.appendChild(btnRow([
      { t: "Remove from canvas", off: allLocked, title: "Locked modules are skipped", fn: function () { names.forEach(removeCanvasWidget); selectedWidgets = []; sel = null; } },
      { t: "Clear selection", fn: function () { selectedWidgets = []; sel = null; } }
    ]));
  }
  function applyPropFilter(pane) {
    var q = propQ.trim().toLowerCase();
    function labelOf(n) { return ((n.querySelector("span") || n).textContent || "").toLowerCase(); }
    pane.querySelectorAll("details.qb-sec").forEach(function (d) {
      var items = d.querySelectorAll(".qb-f, .qb-ck"), hints = d.querySelectorAll(".qb-hint"), hit = 0;
      if (!q) {
        d.hidden = false;
        items.forEach(function (n) { n.hidden = false; });
        hints.forEach(function (n) { n.hidden = false; });
        d.open = (d.dataset.id in openSec) ? openSec[d.dataset.id] : has(DEF_OPEN, d.dataset.id);
        return;
      }
      var sm = d.querySelector("summary").textContent.toLowerCase().indexOf(q) >= 0;
      items.forEach(function (n) { var m = sm || labelOf(n).indexOf(q) >= 0; n.hidden = !m; if (m) hit++; });
      hints.forEach(function (n) { n.hidden = true; });
      d.hidden = !hit && !sm;
      if (!d.hidden) d.open = true;
    });
  }

  function drawPage(pane, open) {
    var b = section(pane, "page", "Page", open);
    b.appendChild(fld("Theme", selectOf([["", "Auto (follow the device)"], ["light", "Light"], ["dark", "Dark"]], L.page.theme, function (v) { pageOpt("theme", v); })));
    b.appendChild(el("p", "qb-hint", viewMode === "mobile"
      ? "Editing the MOBILE layout. Canvas size and auto scale below apply to phones only."
      : "Editing the DESKTOP layout. Use Mobile in the top bar for a separate phone layout."));
    b.appendChild(fld("Page title", text(L.page.title, function (v) { pageOpt("title", v); }, "Q-SYS Web Control")));
    b.appendChild(chk("Show title header", !L.page.hideHeader, function (v) { pageOpt("hideHeader", !v); }));
    b.appendChild(chk("Show Page / Layer switcher", !L.page.hideSelector, function (v) { pageOpt("hideSelector", !v); }));
    b.appendChild(fld("Switcher layout", selectOf([["horizontal", "Horizontal"], ["vertical", "Vertical"]], L.page.selectorLayout || "horizontal", function (v) { pageOpt("selectorLayout", v); })));
    b.appendChild(fld("Control design template", selectOf([["studio", "Studio"], ["classic", "Classic"], ["modern", "Modern"], ["figma", "Figma"], ["x", "X (dark)"], ["apple", "Apple"], ["windows", "Windows / Fluent"]], L.page.skin || "studio", function (v) { pageOpt("skin", v); draw(); })));
    b.appendChild(chk("Show status line", L.page.showStatus, function (v) { pageOpt("showStatus", v); }));
    b.appendChild(chk("Show endpoint and targets line", L.page.showEndpoint, function (v) { pageOpt("showEndpoint", v); }));
    b.appendChild(chk("Show Core / Emulation description line", L.page.showHint, function (v) { pageOpt("showHint", v); }));
    b.appendChild(chk("Show the log card", L.page.showLog, function (v) { pageOpt("showLog", v); }));
    b.appendChild(fld("Header text align", selectOf([["", "Left (default)"], ["center", "Center"], ["right", "Right"]], L.page.headAlign, function (v) { pageOpt("headAlign", v); })));
    b.appendChild(fld("Auto scale of the operating page", selectOf([["", "Fit the width, also enlarge (default)"], ["shrink", "Shrink to fit the width only"], ["fit", "Fit the whole screen (width and height, no scroll)"], ["off", "No scaling"]], L.page.autoScale === "grow" ? "" : L.page.autoScale, function (v) { pageOpt("autoScale", v); })));
    b.appendChild(fld(viewMode === "mobile" ? "Mobile canvas width (px)" : "Canvas reference width (px)", num(L.page.canvasWidth, 320, 10000, function (v) { pageOpt("canvasWidth", v); }, viewMode === "mobile" ? String(MOBILE_W) : "1920")));
    b.appendChild(fld(viewMode === "mobile" ? "Mobile canvas height (px, needed for Fit the whole screen)" : "Canvas reference height (px, needed for Fit the whole screen)", num(L.page.canvasHeight, 300, 10000, function (v) { pageOpt("canvasHeight", v); }, "Auto")));
    // Shared by both views
    b.appendChild(fld("Use the mobile layout on screens up to (px)", num(L.page.mobileBelow, 320, 2000, function (v) { pageOpt("mobileBelow", v); }, "640")));
    b.appendChild(chk("Enable the Mobile layout (Desktop / Mobile switch)", L.page.useMobile, function (v) {
      if (!v && viewMode === "mobile") setViewMode("desktop");   // leave the mobile view before it is switched off
      pageOpt("useMobile", v);
    }));
    
    b.appendChild(fld("Title bar color", color(L.page.headColor, function (v) { pageOpt("headColor", v); }, "#12324a")));
    var pageObjForBg = activePageObject();
    b.appendChild(fld("Background color", color((pageObjForBg && pageObjForBg.background) || (L.uciPageBackgrounds && L.uciPageBackgrounds[activePageId]) || "", setPageBackground, "#eaf2fa")));
    b.appendChild(fld("Label position (all controls)", selectOf(LP, L.page.labelPos, function (v) { pageOpt("labelPos", v); })));
    b.appendChild(fld("Text align, horizontal", selectOf(HP, L.page.textH, function (v) { pageOpt("textH", v); })));
    b.appendChild(fld("Text align, vertical", selectOf(VP, L.page.textV, function (v) { pageOpt("textV", v); })));
    b.appendChild(fld("Label size in px", num(L.page.labelSize, 8, 120, function (v) { pageOpt("labelSize", v); }, "13", true)));
    b.appendChild(fld("Control text size in px", num(L.page.textSize, 8, 120, function (v) { pageOpt("textSize", v); }, "auto", true)));
    b.appendChild(fld("Font (whole page)", fontInput(L.page.font, function (v) { pageOpt("font", v); })));
    b.appendChild(fld("Icon font file (e.g. icons.woff2)", text(L.page.iconFontFile, function (v) { pageOpt("iconFontFile", v); }, "icons.woff2")));

  }

  function drawWidget(pane, c) {
    var n = c.Name, o = L.comp[n] || {}, isWidget = !!L.widgets[n];
    if (isWidget) drawUciBindings(pane, n);
    // Canvas widgets with a graph have one Graph section only; never create a second
    // generic section also titled "Graph". Real CodeName modules keep their Module section.
    var tgt = isWidget ? null : section(pane, "widget", "Module", sel.ks.length === 0);
    function T(label, key, ph) { tgt.appendChild(fld(label, text(o[key], function (v) { compOpt(n, key, v); }, ph))); }
    function N(label, key, min, max, ph, fl) { tgt.appendChild(fld(label, num(o[key], min, max, function (v) { compOpt(n, key, v); }, ph, fl))); }
    function S(label, key, pairs) { tgt.appendChild(fld(label, selectOf(pairs, o[key], function (v) { compOpt(n, key, v); }))); }
    function K(label, key) { tgt.appendChild(chk(label, o[key], function (v) { compOpt(n, key, v); })); }
    function C(label, key, dflt) { tgt.appendChild(fld(label, color(o[key], function (v) { compOpt(n, key, v); }, dflt))); }

    // Graph is a first-class canvas object, so its type/source settings appear first.
    if (isWidget || o.view) {
      var g = section(pane, "graph", "Graph", !!isWidget);
      g.appendChild(fld("Graph type", selectOf([["", "None"], ["peq", "PEQ"], ["geq", "GEQ"], ["rta", "RTA"]], o.view, function (v) {
        compOpt(n, "view", v);
        if (v) {
          var hit = real.filter(function (x) { return autoGraphView(x) === v; })[0] ||
            real.filter(function (x) { return String(x.Name).toLowerCase().indexOf(v) >= 0; })[0];
          if (hit) compOpt(n, "graphSrc", hit.Name);
        }
        draw();
      })));
      if (o.view && o.view !== "off") {
        g.appendChild(fld("Graph source", selectOf([["", "(first module)"]].concat(real.map(function (x) { return [x.Name, x.Name]; })), o.graphSrc, function (v) { compOpt(n, "graphSrc", v); draw(); })));
        g.appendChild(fld("Graph height (px)", num(o.viewH, 80, 1200, function (v) { compOpt(n, "viewH", v); }, "280")));
        g.appendChild(fld("Group", selectOf([["", "(none)"]].concat(groupIds(L.widgets[n]).map(function (x) { return [x, x]; })).concat([["__new", "\uFF0B New group"]]), o.grp || "", function (v) {
          if (v === "__new") v = newGroupId();
          compOpt(n, "grp", v); draw();
        })));
        g.appendChild(fld("Graph style", selectOf([["", "Curve"], ["bar", "Bars"]], o.graphStyle === "bar" ? "bar" : "", function (v) { compOpt(n, "graphStyle", v); })));
        g.appendChild(chk("Graph only", o.hideCtls !== false, function (v) { compOpt(n, "hideCtls", v); draw(); }));
        if (o.view !== "rta") {
          g.appendChild(fld("EQ range ± dB", num(o.dbRange, 3, 60, function (v) { compOpt(n, "dbRange", v); }, o.view === "geq" ? "18" : "20")));
          g.appendChild(fld("RTA overlay Code Name", text(o.overlay, function (v) { compOpt(n, "overlay", v); }, "e.g. RTA1")));
        }
        g.appendChild(fld("RTA min dB", num(o.rtaMin, -200, 0, function (v) { compOpt(n, "rtaMin", v); }, "-80")));
        g.appendChild(fld("RTA max dB", num(o.rtaMax, -100, 100, function (v) { compOpt(n, "rtaMax", v); }, "20")));
        g.appendChild(fld("RTA frequency vector", text(o.rtaFreq, function (v) { compOpt(n, "rtaFreq", v); }, "auto")));
        g.appendChild(fld("RTA level vector", text(o.rtaLevel, function (v) { compOpt(n, "rtaLevel", v); }, "auto")));
        g.appendChild(fld("RTA peak vector", text(o.rtaPeak, function (v) { compOpt(n, "rtaPeak", v); }, "auto")));
      }
    }

    if (tgt) {
    // A custom module holder has no title or outer geometry. Its child modules
    // expose their own position and size in the Control properties instead.
    // 1. Title
    T(isWidget ? "Graph label" : "Module title", "title", n);
    K("Hide the title", "hideTitle");
    K("Title drop shadow", "titleShadow");
    S("Title align", "titleAlign", [["", "Left (default)"], ["center", "Center"], ["right", "Right"]]);
    N("Title size in px", "titleSize", 8, 120, "18", true);
    // 2. Position, size, folding
    var r = el("div", "qb-two");
    r.appendChild(fld("Position X (px)", num(o.x, 0, 10000, function (v) { compOpt(n, "x", v); })));
    r.appendChild(fld("Position Y (px)", num(o.y, 0, 10000, function (v) { compOpt(n, "y", v); })));
    tgt.appendChild(r);
    r = el("div", "qb-two");
    r.appendChild(fld(isWidget ? "Canvas item width (px)" : "Module width (px)", num(o.width, MIN_W, 2000, function (v) { compOpt(n, "width", v); }, String(DEF_W))));
    r.appendChild(fld(isWidget ? "Canvas item height (px)" : "Module height (px)", num(o.height, MIN_H, 1600, function (v) { compOpt(n, "height", v); }, "auto")));
    tgt.appendChild(r);
    K("Lock this item (Builder only)", "lock");
    tgt.appendChild(chk("Disable collapsed (module always stays open)", !!o.noCollapse, function (v) {
      compOpt(n, "noCollapse", v);
      if (v) compOpt(n, "collapsed", "");
    }));
    var collapseChoice = chk("Start collapsed", o.collapsed, function (v) { compOpt(n, "collapsed", v); });
    collapseChoice.querySelector("input").disabled = !!o.noCollapse;
    if (o.noCollapse) collapseChoice.style.opacity = ".5";
    tgt.appendChild(collapseChoice);
    tgt.appendChild(btnRow([
      { t: "Bring to front", fn: function () { setZ(n, 1); } }, { t: "Send to back", fn: function () { setZ(n, -1); } },
      { t: "Duplicate", off: !isWidget, title: "Duplicates this media item", fn: function () { duplicateWidget(n); } }]));
    tgt.appendChild(btnRow([{ off: !!o.lock, t: isWidget ? "Delete media item" : c.group ? "Remove module (controls return to source)" : "Remove module from canvas",
      fn: function () { if (isWidget) deleteCanvasWidget(n); else if (c.group) dropGroup(n); else L.hide.components[n] = true; sel = null; } },
      { t: "Reset module settings", fn: function () { delete L.comp[n]; compOpt(n, "x", Number(o.x) || 0); compOpt(n, "y", Number(o.y) || 0); } }]));

    // Defaults inherited by the controls of this module.
    tgt = section(pane, "cdefault", "Module defaults", false);
    S("Label position", "labelPos", LP);
    K("Hide all labels here", "hideLabel");
    S("Text align, horizontal", "textH", HP);
    S("Text align, vertical", "textV", VP);
    if (!isWidget) N("Columns (empty = auto fit)", "columns", 1, 20, "auto");
    N("Label size in px", "labelSize", 8, 120, "auto", true);
    N("Control text size in px", "textSize", 8, 120, "auto", true);
    tgt.appendChild(fld("Font (labels / controls)", fontInput(o.font, function (v) { compOpt(n, "font", v); })));
    }
  }

  function hideButtons(c, ks) {
    var n = c.Name, cnt = ks.length > 1 ? " (" + ks.length + ")" : "", list = [];
    if (c.custom) list.push({ t: "Move to new module" + cnt, fn: function () { moveControlsToNewWidget(n, ks); } });
    if (c.custom) list.push({ t: "Delete" + cnt, title: "Delete the selected module(s) from this widget (Delete key)", fn: function () { deleteModules(ks.map(function (k) { return { c: n, k: k }; })); } });
    else if (c.group) list.push({ t: "Return to " + c.base + cnt, fn: function () { toCard(n, ks, c.base); sel = { c: n, ks: [] }; } });
    else list.push({ t: "Hide control" + (ks.length > 1 ? "s" + cnt : ""), fn: function () { ks.forEach(function (k) { setCtlHidden(n, k, true); }); sel = { c: n, ks: [] }; } });
    if (!c.custom) list.push({ t: "Move to new module" + cnt, fn: function () { toNewCard(n, inOrder(c, ks)); } });
    return list;
  }

  function drawOne(pane, c, k) {
    var n = c.Name, kd = ctlData(n, k), ko = ctlOptsOf(n, k), fam = famOf(kd), kind = effKind(c, kd, ko);
    var isBtn = has(BTN, kind), single = kind === "momentary" || kind === "trigger";
    function T(b, label, key, ph) { b.appendChild(fld(label, text(ko[key], function (v) { ctlOpt(n, k, key, v); }, ph))); }
    function N(b, label, key, min, max, ph, fl) { b.appendChild(fld(label, num(ko[key], min, max, function (v) { ctlOpt(n, k, key, v); }, ph, fl))); }
    function C(b, label, key, dflt) { b.appendChild(fld(label, color(ko[key], function (v) { ctlOpt(n, k, key, v); }, dflt))); }
    function K(b, label, key) { b.appendChild(chk(label, ko[key], function (v) { ctlOpt(n, k, key, v); })); }
    function S(b, label, key, pairs) { b.appendChild(fld(label, selectOf(pairs, ko[key], function (v) { ctlOpt(n, k, key, v); }))); }

    var b = section(pane, "c-basic", "Control: " + k, true);
    var pairs = [["", "Auto (" + KIND_TXT[autoKind(c, kd)] + ")"]].concat(BY_FAMILY[fam].map(function (v) { return [v, KIND_TXT[v]]; }));
    b.appendChild(fld("Widget type", selectOf(pairs, kindValue(ko), function (v) { if (v) applyKind(n, k, v); else { ctlOpt(n, k, "kind", ""); ctlOpt(n, k, "orient", ""); queueGrow(n, k); } })));
    T(b, "Label", "label", k);
    K(b, "Label drop shadow", "labelShadow");
    T(b, "Note (small text under the label)", "note");
    // ---- Label position & style (moved from "Control Label and Text" pane) ----
    S(b, "Label position", "labelPos", LP);
    K(b, "Hide the label", "hideLabel");
    N(b, "Label size in px", "labelSize", 8, 120, "auto", true);
    K(b, "Label bold", "labelBold");
    K(b, "Label italic", "labelItalic");
    S(b, "Text align, horizontal", "textH", HP);
    S(b, "Text align, vertical", "textV", VP);
    b.appendChild(fld("Font", fontInput(ko.font, function (v) { ctlOpt(n, k, "font", v); })));
    if (L.widgets[n]) {
      // Position and size of the module inside the canvas widget (current values are shown even before they are stored)
      var fpb = L.widgets[n].positions[k] = L.widgets[n].positions[k] || {}, nd0 = rowNodeOf(n, k);
      var pick = function (v, dflt) { return v != null && v !== "" ? v : dflt; };
      var setSize = function (key, v) {
        if (v === "") { delete fpb[key]; return; }
        fpb[key] = v;
        if (fpb.width == null) fpb.width = nd0 ? nd0.offsetWidth : 300;
        if (fpb.height == null) fpb.height = nd0 ? nd0.offsetHeight : 60;
        fitWidget(n, k, fpb.width, fpb.height);   // the widget follows the frame, as when dragging the corner
      };
      var rowXY = el("div", "qb-two"), rowWH = el("div", "qb-two");
      rowXY.appendChild(fld("Position X (px)", num(Math.round(pick(fpb.x, nd0 ? fnum(nd0.style.left, 8) : 8) + anchorX(n)), 0, 10000, function (v) { setOrDel(fpb, "x", v === "" ? "" : v - anchorX(n)); })));
      rowXY.appendChild(fld("Position Y (px)", num(Math.round(pick(fpb.y, nd0 ? fnum(nd0.style.top, 0) : 0) + anchorY(n)), 0, 10000, function (v) { setOrDel(fpb, "y", v === "" ? "" : v - anchorY(n)); })));
      rowWH.appendChild(fld("Widget width (px)", num(pick(fpb.width, nd0 ? nd0.offsetWidth : 300), 40, 2000, function (v) { setSize("width", v); })));
      rowWH.appendChild(fld("Widget height (px)", num(pick(fpb.height, nd0 ? nd0.offsetHeight : 60), 24, 1000, function (v) { setSize("height", v); })));
      b.appendChild(rowXY); b.appendChild(rowWH);
      b.appendChild(fld("Group", groupField(L.widgets[n], fpb)));
      b.appendChild(chk("Lock position and size (builder only)", fpb.lock, function (v) { setOrDel(fpb, "lock", v); }));
    }
    // b.appendChild(chk("Hide separator line", ko.hideFrame !== false, function (v) { ctlOpt(n, k, "hideFrame", v); }));
    b.appendChild(el("p", "qb-hint", "Type: " + (kd.Type || "?") + (ro(kd) ? " \u00B7 read only" : "")));
    b.appendChild(btnRow(hideButtons(c, [k])));
    if (L.widgets[n]) drawSourceBinding(pane, n, k);

    var w = section(pane, "c-widget", "Widget settings", true), d = BTN_DEF[kind];
    S(w, "Widget position", "widgetAlign", HP.slice(1));
    // Module size: the widget itself (button, fader, knob ...), independent of the frame size
    var SIZABLE = ["toggle", "momentary", "trigger", "statetrigger", "switch", "slider", "meter", "number", "textbox", "readonly", "combobox", "listbox"];
    if (has(SIZABLE, kind)) {
      var knobK = kind === "slider" && ko.orient === "knob", vertK = (kind === "slider" || kind === "meter") && ko.orient === "vertical";
      var unfill = function () { var fq = L.widgets[n] && L.widgets[n].positions[k]; if (fq) fq.fill = false; };   // module size needs a non-stretched widget
      var mw = knobK ? ko.knobSize : (ko.modW != null ? ko.modW : (isBtn ? ko.btnW : undefined));
      var mh = knobK ? ko.knobSize : vertK ? ko.sliderLen : (ko.modH != null ? ko.modH : (isBtn ? ko.btnH : undefined));
      var rowMS = el("div", "qb-two");
      rowMS.appendChild(fld("Module width (px)", num(mw, knobK ? 28 : 8, knobK ? 160 : 2000, function (v) {
        if (knobK) ctlOpt(n, k, "knobSize", v); else { ctlOpt(n, k, "modW", v); if (isBtn) ctlOpt(n, k, "btnW", ""); }
        unfill(); queueGrow(n, k);
      }, knobK ? "64" : "auto")));
      rowMS.appendChild(fld("Module height (px)", num(mh, knobK ? 28 : vertK ? 40 : 8, knobK ? 160 : vertK ? 1000 : 2000, function (v) {
        if (knobK) ctlOpt(n, k, "knobSize", v); else if (vertK) ctlOpt(n, k, "sliderLen", v); else { ctlOpt(n, k, "modH", v); if (isBtn) ctlOpt(n, k, "btnH", ""); }
        unfill(); queueGrow(n, k);
      }, knobK ? "64" : vertK ? "160" : "auto")));
      w.appendChild(rowMS);
    }
    N(w, "Control text size in px", "textSize", 8, 120, "auto", true);
    if (isBtn || kind === "switch" || kind === "led") K(w, "Hide the text on the control", "hideText");
    K(w, "Text drop shadow", "textShadow");
    K(w, "Text bold", "textBold");
    K(w, "Text italic", "textItalic");
    if ((kind === "number" || kind === "textbox") && !ro(kd)) K(w, "Send on Enter only (focus loss cancels)", "enterOnly");
    if (L.widgets[n]) {
      var fp = L.widgets[n].positions[k] = L.widgets[n].positions[k] || {};
      w.appendChild(chk("Widget fills its bounds (resize by dragging the corner)", fp.fill, function (v) { fp.fill = !!v; }));   // store false too, so a resize does not turn it on again
    }
    if (isBtn || kind === "switch") {
      if (single) {
        T(w, "Label (idle)", "offLabel", d.off); T(w, "Label (while pressed)", "onLabel", d.on);
        C(w, "Color (idle)", "offColor", d.offColor); C(w, "Color (while pressed)", "onColor", d.onColor);
      } else {
        T(w, "Label when ON", "onLabel", kind === "switch" ? "ON" : d.on); T(w, "Label when OFF", "offLabel", kind === "switch" ? "OFF" : d.off);
        C(w, "Color when ON", "onColor", kind === "switch" ? COL.swOn : d.onColor); C(w, "Color when OFF", "offColor", kind === "switch" ? COL.swOff : d.offColor);
      }
    }
    if (kind === "switch") K(w, "Show the ON/OFF text inside the switch", "swInside");
    if (kind === "trigger" || kind === "statetrigger") N(w, "Pulse length in ms (0 = shortest)", "pulseMs", 0, 10000, "0");
    if (isBtn) {
      
      N(w, "Corner radius in px", "radius", 0, 500, "6");
      T(w, single ? "Icon (idle)" : "Icon when OFF", "iconOff", "U+E8AC / \\e8ac / ligature");
      T(w, single ? "Icon (while pressed)" : "Icon when ON", "iconOn", "U+E8AC / \\e8ac / ligature");
      (function () {
        var fl = (G.getFonts && G.getFonts()) || [];
        var pairs = [["", "(page icon font)"]].concat(fl.map(function (f) { return [f.family, f.family]; }));
        if (ko.iconFont && !fl.some(function (f) { return f.family === ko.iconFont; })) pairs.push([ko.iconFont, ko.iconFont]);
        S(w, "Icon font (local fonts)", "iconFont", pairs);
        var pr = el("div", "qb-brow");
        [["Pick icon (OFF / idle)", "iconOff"], ["Pick icon (ON / pressed)", "iconOn"]].forEach(function (x) {
          var b = el("button", null, x[0]);
          b.onclick = function () {
            openIconPicker(ko.iconFont, function (family, code) {
              snapshot();
              ctlOpt(n, k, "iconFont", family);
              ctlOpt(n, k, x[1], code);
              draw();
            });
          };
          pr.appendChild(b);
        });
        w.appendChild(pr);
      })();
      N(w, "Icon size in px", "iconSize", 6, 200, "auto");
      C(w, "Icon color (empty = text color)", "iconColor", "#ffffff");
      C(w, "Icon color when ON (empty = same)", "iconColorOn", "#ffffff");
      N(w, "Icon thickness in px (0 = normal)", "iconStroke", 0, 6, "0", true);
      S(w, "Icon position", "iconPos", [["", "Left of text"], ["top", "Above text"], ["only", "Icon only"]]);
      T(w, "Image when OFF / idle (asset URL)", "offImage", "/assets/image-… or https://…");
      T(w, "Image when ON / pressed (asset URL)", "onImage", "/assets/image-… or https://…");
      (function () {
        var row = el("div", "qb-brow");
        [["Choose OFF image", "offImage"], ["Choose ON image", "onImage"]].forEach(function (item) {
          var pick = el("button", null, item[0]); pick.type = "button";
          pick.onclick = function () { controlImageTarget = { c: n, k: k, key: item[1] }; if (controlImageInput) controlImageInput.click(); };
          row.appendChild(pick);
        });
        [["Clear OFF image", "offImage"], ["Clear ON image", "onImage"]].forEach(function (item) {
          var clear = el("button", "secondary small", item[0]); clear.type = "button";
          clear.onclick = function () { snapshot(); ctlOpt(n, k, item[1], ""); draw(); };
          row.appendChild(clear);
        });
        w.appendChild(row);
      })();
    }
    if (kind === "led") {
      T(w, "Label when ON", "onLabel", "ON"); T(w, "Label when OFF", "offLabel", "OFF");
      C(w, "Color when ON", "onColor", COL.led); C(w, "Color when OFF", "offColor", COL.ledOff);
    }
    if (kind === "listbox") N(w, "Visible rows", "rows", 2, 30, "5");
    if (kind === "slider" || kind === "meter") {
      S(w, kind === "slider" ? "Display style" : "Orientation", "orient",
        kind === "slider" ? [["", "Horizontal fader"], ["vertical", "Vertical fader"], ["knob", "Rotary knob"]] :
          [["", "Horizontal"], ["vertical", "Vertical"]]);
      if (ko.orient === "vertical") N(w, "Vertical length in px", "sliderLen", 40, 1000, "160");
      C(w, kind === "meter" ? "Normal color" : "Slider / knob color", "color", kind === "meter" ? COL.ok : "#2866a7");
      if (kind === "slider" && ko.orient === "knob") {
        N(w, "Knob diameter in px", "knobSize", 28, 160, "64");
        S(w, "Value text position", "knobValue", [["", "Beside the knob"], ["center", "Center"], ["top", "Top center"], ["bottom", "Bottom center"]]);
      }
      K(w, "Hide the value text", "hideValue");
    }
    if (kind === "meter") {
      var plain = ko.basis !== "val" && !ko.invert;
      C(w, "Warning color", "warnColor", COL.warn); C(w, "Hot color", "hotColor", COL.hot);
      S(w, "Threshold unit", "basis", [["", "Bar position (0 - 100 %)"], ["val", "Control value (e.g. dB)"]]);
      N(w, "Warning threshold", "warnAt", -1000000, 1000000, plain ? "75" : "off", true);
      N(w, "Hot threshold", "hotAt", -1000000, 1000000, plain ? "90" : "off", true);
      K(w, "Invert (low values are bad)", "invert");
    }
    if (kind === "number") {
      S(w, "Number type", "numType", [["", "Auto (any number)"], ["int", "Integer"], ["float", "Float"]]);
      N(w, "Step", "step", 0, 1000000, ko.numType === "int" ? "1" : "any", true);
      if (ko.numType === "float") N(w, "Decimals (0-6)", "decimals", 0, 6, "auto");
    }
    if (kind === "readout") {
      if (fam === "bool") { T(w, "Text when ON", "onLabel", "ON"); T(w, "Text when OFF", "offLabel", "OFF"); }
      C(w, "Text color", "color", "#e3eaee");
      S(w, "Size", "size", [["", "Normal"], ["large", "Large"], ["xlarge", "Extra large"]]);
      K(w, "Drop shadow", "shadow");
    }
    if (!w.children.length) w.appendChild(el("p", "qb-hint", "This widget has no extra settings."));

    var bh = section(pane, "c-behav", "Behavior", false);
    K(bh, "Lock (view only, no input from this page)", "locked");
    if (kind !== "momentary") K(bh, "Ask for confirmation before sending", "confirm");
    bh.appendChild(btnRow([{ t: "Reset this control", fn: function () { if (L.ctl[n]) { delete L.ctl[n][k]; if (!keys(L.ctl[n]).length) delete L.ctl[n]; } } }]));
  }

  function drawBulk(pane, c, ks) {
    var n = c.Name, b = section(pane, "c-bulk", ks.length + " controls selected", true);
    // Every selected module is a target, including modules of other canvas widgets.
    // A field shows the current value only when all selected modules share it.
    var sizeTargets = selectedModuleEntries().length ? selectedModuleEntries() : ks.map(function (k) { return { c: n, k: k }; });
    function sharedOpt(key) {
      var first = ctlOptsOf(sizeTargets[0].c, sizeTargets[0].k)[key];
      return sizeTargets.every(function (t) { return ctlOptsOf(t.c, t.k)[key] === first; }) ? first : undefined;
    }
    var pairs = [["", "(choose)"]].concat(ALL_KINDS.map(function (v) { return [v, KIND_TXT[v]]; }));
    b.appendChild(fld("Widget type (where it fits)", selectOf(pairs, "", function (v) {
      if (!v) return;
      var skipped = 0;
      sizeTargets.forEach(function (t) { if (has(BY_FAMILY[famOf(ctlData(t.c, t.k))], v)) applyKind(t.c, t.k, v); else skipped++; });
      if (skipped) toast(skipped + " control(s) skipped: " + KIND_TXT[v] + " does not fit their type.");
    })));
    b.appendChild(fld("Label position", selectOf(LP, "", function (v) { if (v) sizeTargets.forEach(function (t) { ctlOpt(t.c, t.k, "labelPos", v); }); })));
    b.appendChild(fld("Widget position", selectOf([["", "(choose)"]].concat(HP.slice(1)), sharedOpt("widgetAlign") || "", function (v) {
      if (v) sizeTargets.forEach(function (t) { ctlOpt(t.c, t.k, "widgetAlign", v); });
    })));
    b.appendChild(fld("Label size in px (all selected)", num(sharedOpt("labelSize"), 8, 120, function (v) {
      sizeTargets.forEach(function (t) { ctlOpt(t.c, t.k, "labelSize", v); });
    }, "auto", true)));
    b.appendChild(fld("Control text size in px (all selected)", num(sharedOpt("textSize"), 8, 120, function (v) {
      sizeTargets.forEach(function (t) { ctlOpt(t.c, t.k, "textSize", v); });
    }, "auto", true)));
    var allLocked = ks.every(function (k) { return ctlOptsOf(n, k).locked; });
    var allHid = ks.every(function (k) { return ctlOptsOf(n, k).hideLabel; });
    b.appendChild(btnRow([
      { t: allLocked ? "Unlock all" : "Lock all", fn: function () { ks.forEach(function (k) { ctlOpt(n, k, "locked", !allLocked); }); } },
      { t: allHid ? "Show labels" : "Hide labels", fn: function () { ks.forEach(function (k) { ctlOpt(n, k, "hideLabel", !allHid); }); } }
    ]));
    var allNoFrame = ks.every(function (k) { return ctlOptsOf(n, k).hideFrame !== false; });
    b.appendChild(btnRow([{ t: allNoFrame ? "Show frames" : "Hide frames", fn: function () { ks.forEach(function (k) { ctlOpt(n, k, "hideFrame", !allNoFrame); }); } }]));
    b.appendChild(btnRow([{ t: "Copy settings of the first to the others", title: "Copies the settings of the first selected control to the others of the same type (label and note stay)", fn: function () { matchFirst(c, ks); } }]));
    b.appendChild(btnRow(hideButtons(c, ks)));
    if (L.widgets[n]) {
      var allEL = ks.every(function (k) { var p = L.widgets[n].positions[k]; return p && p.lock; });
      b.appendChild(btnRow([
        { t: "Group (Ctrl+G)", title: "Move the selected modules together", fn: function () { groupModules(n, ks, false); } },
        { t: "Ungroup (Ctrl+Shift+G)", fn: function () { groupModules(n, ks, true); } },
        { t: allEL ? "Unlock all (builder)" : "Lock all (builder)", fn: function () { ks.forEach(function (k) { var p = L.widgets[n].positions[k] = L.widgets[n].positions[k] || {}; setOrDel(p, "lock", !allEL); }); } }
      ]));
    }
    b.appendChild(btnRow([{ t: "Clear selection", fn: function () { sel = { c: n, ks: [] }; } }]));
  }
  function matchFirst(c, ks) {
    var n = c.Name, first = ks[0], fam = famOf(ctlData(n, first)), src = clone(ctlOptsOf(n, first));
    delete src.label; delete src.note;
    var done = 0;
    ks.slice(1).forEach(function (k) {
      if (famOf(ctlData(n, k)) !== fam) return;
      var old = ctlOptsOf(n, k), nw = clone(src);
      if (old.label) nw.label = old.label;
      if (old.note) nw.note = old.note;
      var all = L.ctl[n] = L.ctl[n] || {};
      if (keys(nw).length) all[k] = nw; else delete all[k];
      if (!keys(all).length) delete L.ctl[n];
      done++;
    });
    toast("Settings copied to " + done + " control(s).");
  }

  // ---------- Desktop / Mobile ----------
  var SIZE_LIM = { modW: [8, 2000], modH: [8, 2000], btnW: [1, 2000], btnH: [1, 1000], knobSize: [28, 160], sliderLen: [40, 1000] };
  function scaleNum(v, f, lo, hi) { return Math.max(lo, Math.min(hi, Math.round(Number(v) * f))); }
  function byPos(a, b) {
    var A = L.comp[a] || {}, B = L.comp[b] || {};
    return ((Number(A.y) || 0) - (Number(B.y) || 0)) || ((Number(A.x) || 0) - (Number(B.x) || 0));
  }
  // Widget order for the DOM: top to bottom, hidden widgets last (O = the layout that is stored)
  function orderFor(O) {
    var names = compNames();
    var shown = names.filter(function (n) { return !O.hide.components[n]; });
    shown.sort(function (a, b) {
      var A = O.comp[a] || {}, B = O.comp[b] || {};
      return ((Number(A.y) || 0) - (Number(B.y) || 0)) || ((Number(A.x) || 0) - (Number(B.x) || 0));
    });
    return shown.concat(names.filter(function (n) { return !!O.hide.components[n]; }));
  }
  // Fit the desktop geometry now in L into a narrow one-column canvas of width mw.
  // Widgets get the full width; modules, texts, images and widget sizes are scaled with their card.
  function autoFit(mw) {
    var M = 10, inner = mw - 2 * M;
    var names = compNames().filter(visible).filter(function (n) { return !!findComp(n); }).sort(byPos);
    names.forEach(function (n, i) {
      var o = L.comp[n] || {}, w = Number(o.width) || DEF_W, h = Number(o.height) || 0;
      var f = Math.max(0.3, Math.min(1.5, inner / w)), card = L.widgets[n];
      if (card) {
        ctlNames(findComp(n)).filter(function (k) { return !ctlHidden(n, k); }).forEach(function (k) {
          var nd = rowNodeOf(n, k);
          if (!nd) return;
          card.positions[k] = Object.assign({}, card.positions[k] || {}, {
            x: scaleNum(parseFloat(nd.style.left) || 8, f, 0, 10000), y: scaleNum(parseFloat(nd.style.top) || 0, f, 0, 10000),
            width: scaleNum(nd.offsetWidth, f, 40, 4000), height: scaleNum(nd.offsetHeight, f, 24, 4000)
          });
          var so = L.ctl[n] && L.ctl[n][k];
          if (so) keys(SIZE_LIM).forEach(function (s) { if (so[s]) so[s] = scaleNum(so[s], f, SIZE_LIM[s][0], SIZE_LIM[s][1]); });
        });
        card.texts.forEach(function (t) {
          t.x = scaleNum(t.x || 0, f, 0, 10000); t.y = scaleNum(t.y || 0, f, 0, 10000);
          t.width = scaleNum(t.width || 220, f, 40, 2000); t.height = scaleNum(t.height || 48, f, 24, 1000);
        });
        card.images.forEach(function (im) {
          im.x = scaleNum(im.x || 0, f, 0, 10000); im.y = scaleNum(im.y || 0, f, 0, 10000);
          im.width = scaleNum(im.width || 240, f, 24, 4000); im.height = scaleNum(im.height || 160, f, 24, 4000);
        });
        h = h || 260;
      }
      compOpt(n, "x", M);
      compOpt(n, "width", inner);
      compOpt(n, "height", h ? scaleNum(h, f, MIN_H, 1600) : "");
      compOpt(n, "y", i * 100);   // temporary: keeps the order until stackWidgets() measures the heights
    });
    pageOpt("canvasWidth", mw);
    pageOpt("canvasHeight", "");
  }
  // Put the widgets below each other (centered), using the heights that are on screen
  function stackWidgets() {
    var cw = canvasW(), gap = 10, y = gap;
    compNames().filter(visible).filter(function (n) { return !!findComp(n); }).sort(byPos).forEach(function (n) {
      var o = L.comp[n] || {}, t = tileOf(n), w = Number(o.width) || DEF_W, h;
      if (L.widgets[n] && !(o.view && o.view !== "off")) {
        var card = L.widgets[n], bottom = 0;
        keys(card.positions).forEach(function (k) { var q = card.positions[k] || {}; bottom = Math.max(bottom, (Number(q.y) || 0) + (Number(q.height) || 60)); });
        card.texts.forEach(function (q) { bottom = Math.max(bottom, (Number(q.y) || 0) + (Number(q.height) || 48)); });
        card.images.forEach(function (q) { bottom = Math.max(bottom, (Number(q.y) || 0) + (Number(q.height) || 160)); });
        h = Math.max(24, bottom);
      } else h = t && t.offsetHeight ? t.offsetHeight : estH(findComp(n));
      if (o.lock) { y = Math.max(y, (Number(o.y) || 0) + h + gap); return; }
      compOpt(n, "x", Math.max(0, Math.round((cw - w) / 2)));
      compOpt(n, "y", y);
      y += h + gap;
    });
  }
  // Give every visible card that has no position in the target geometry one, derived from the source geometry.
  // Visibility, widgets, groups and modules are shared; only positions and sizes are per view.
  // toMobile: stack below the existing widgets, scaled to the narrow canvas. Otherwise: flow into rows.
  function syncGeometry(target, source, toMobile) {
    var parts = ["comp", "pos", "texts", "images", "ctl"];
    target = target || {}; source = source || {};
    target.page = target.page || {};
    parts.forEach(function (k) { target[k] = target[k] || {}; source[k] = source[k] || {}; });
    var cw = Number(target.page.canvasWidth) || (toMobile ? MOBILE_W : 1920);
    // A removed card must not keep an old position in the other view (it would reappear on top of other widgets)
    compNames().filter(function (n) { return !visible(n); }).forEach(function (n) { delete target.comp[n]; });
    var names = compNames().filter(visible).filter(function (n) { return !!findComp(n); });
    function placed(n) { var g = target.comp[n]; return !!g && g.x !== undefined && g.y !== undefined; }
    var todo = names.filter(function (n) { return !placed(n); });
    if (!todo.length) return target;
    var y = 20;
    names.forEach(function (n) {
      if (!placed(n)) return;
      var g = target.comp[n];
      y = Math.max(y, (Number(g.y) || 0) + (Number(g.height) || estH(findComp(n))) + 20);
    });
    todo.sort(function (a, b) {
      var A = source.comp[a] || {}, B = source.comp[b] || {};
      return ((A.y || 0) - (B.y || 0)) || ((A.x || 0) - (B.x || 0));
    });
    var cx = 20, rowH = 0;
    todo.forEach(function (n) {
      var from = source.comp[n] || {}, fromW = Number(from.width) || DEF_W;
      var w = toMobile ? Math.max(MIN_W, Math.min(cw - 20, fromW)) : fromW, f = toMobile ? w / fromW : 1;
      var tile = tileOf(n), real = tile ? tile.offsetHeight : 0;   // measured height of the widget in the view that is on screen
      var h = from.height ? scaleNum(from.height, f, MIN_H, 1600) : undefined;
      var to = target.comp[n] = Object.assign({}, target.comp[n] || {});
      to.width = Math.round(w);
      if (h !== undefined) to.height = h; else delete to.height;
      if (from.z !== undefined && to.z === undefined) to.z = from.z;
      var eh = h || (real ? Math.round(real * f) : estH(findComp(n)));
      if (toMobile) { to.x = 10; to.y = y; y += eh + 10; }
      else {
        if (cx > 20 && cx + w > cw) { cx = 20; y += rowH + 20; rowH = 0; }
        to.x = cx; to.y = y; cx += w + 20; rowH = Math.max(rowH, eh);
      }
      if (!L.widgets[n]) return;
      // Free card: copy module / text / image boxes and widget sizes (scaled for the mobile canvas)
      ["pos", "texts", "images"].forEach(function (kind) {
        var src = source[kind][n];
        if (!src) return;
        var out = target[kind][n] = target[kind][n] || {};
        keys(src).forEach(function (id) {
          var bx = src[id], o = {};
          ["x", "y", "width", "height"].forEach(function (q) {
            if (bx[q] !== undefined) o[q] = scaleNum(bx[q], f, q === "x" || q === "y" ? 0 : 8, q === "x" || q === "y" ? 10000 : 4000);
          });
          out[id] = o;
        });
      });
      var cs = source.ctl[n];
      if (cs) {
        var co = target.ctl[n] = target.ctl[n] || {};
        keys(cs).forEach(function (k) {
          var o = {};
          keys(SIZE_LIM).forEach(function (s) { if (cs[k][s] !== undefined) o[s] = scaleNum(cs[k][s], f, SIZE_LIM[s][0], SIZE_LIM[s][1]); });
          co[k] = o;
        });
      }
    });
    return target;
  }
  function setViewMode(m) {
    if (m === viewMode) return;
    if (!G.getGeo || !G.applyGeo) { toast("app.js v33 or newer is required for the mobile layout."); return; }
    var first = false;
    if (m === "mobile") {
      var desktopGeo = G.getGeo(L);
      stash = desktopGeo;
      var mob = L.mobile ? clone(L.mobile) : null;
      delete L.mobile;
      viewMode = "mobile";
      if (mob) {
        // Items added or restored on Desktop get a mobile position now
        mob = syncGeometry(mob, desktopGeo, true);
        G.applyGeo(L, mob);
      } else first = true;
    } else {
      var mobileGeo = G.getGeo(L);
      // Items added or restored on Mobile get a desktop position now
      var desktop = syncGeometry(clone(stash || {}), mobileGeo, false);
      G.applyGeo(L, desktop);
      L.mobile = mobileGeo;
      stash = null;
      viewMode = "desktop";
    }
    sel = null; selectedWidgets = []; selectedModules = []; selExtra = []; selectedImage = null;
    if (first) autoFit(MOBILE_W);
    autoPlace();
    draw();
    if (first) {
      stackWidgets();
      draw();
      toast("Mobile layout created from Desktop. Adjust it, then press Save.");
    }
  }
  function fitFromDesktop() {
    if (viewMode !== "mobile" || !stash) return;
    if (!confirm("Rebuild the mobile layout from the Desktop layout? The current mobile positions are replaced.")) return;
    snapshot();
    var mw = Math.max(320, Number(L.page.canvasWidth) || MOBILE_W), as = L.page.autoScale;
    G.applyGeo(L, stash);   // back to the desktop geometry
    draw();                 // so that autoFit can measure the desktop modules
    autoFit(mw);
    pageOpt("autoScale", as || "");
    draw();
    stackWidgets();
    draw();
    toast("Mobile layout rebuilt from Desktop.");
  }

  // ---------- shell ----------
  // ---------- resizable panes (drag the bars between the panes; double-click resets) ----------
  function applyPanes() {
    var b = root && root.querySelector(".qb-body");
    if (!b) return;
    b.style.gridTemplateColumns = window.innerWidth > 720 ? paneL + "px 6px minmax(0,1fr) 6px " + paneR + "px" : "";   // phones keep the stacked layout
  }
  function savePanes() { try { localStorage.setItem(PANE_KEY, JSON.stringify({ l: paneL, r: paneR })); } catch (ignore) {} }
  function splitter(side) {
    var sp = el("div", "qb-split");
    sp.title = "Drag to resize the pane (double-click: reset)";
    sp.ondblclick = function () { if (side === "l") paneL = 288; else paneR = 340; applyPanes(); savePanes(); };
    sp.onpointerdown = function (e) {
      if (e.button) return;
      e.preventDefault();
      var sx = e.clientX, w0 = side === "l" ? paneL : paneR;
      sp.classList.add("drag");
      function mv(ev) {
        var dx = ev.clientX - sx;
        if (side === "l") paneL = Math.max(160, Math.min(700, Math.min(window.innerWidth - paneR - 240, w0 + dx)));
        else paneR = Math.max(220, Math.min(800, Math.min(window.innerWidth - paneL - 240, w0 - dx)));
        applyPanes();
      }
      function up() { window.removeEventListener("pointermove", mv); window.removeEventListener("pointerup", up); sp.classList.remove("drag"); savePanes(); }
      window.addEventListener("pointermove", mv); window.addEventListener("pointerup", up);
    };
    return sp;
  }
  window.addEventListener("resize", applyPanes);
  // Ctrl + wheel on the canvas zooms; "Fit" scales the page width to the canvas area
  function onWheelZoom(e) {
    if (!(e.ctrlKey || e.metaKey)) return;
    e.preventDefault();
    setZoom(zoom + (e.deltaY < 0 ? 0.1 : -0.1));
  }
  function fitZoom() {
    var c = root && root.querySelector(".qb-center");
    if (c) setZoom((c.clientWidth - 48) / canvasW());
  }
  function formatBytes(bytes) {
    return bytes >= 1024 * 1024 ? (bytes / (1024 * 1024)).toFixed(2).replace(/\.?0+$/, "") + " MB" : Math.ceil(bytes / 1024) + " KB";
  }
  function updateBar() {
    if (!root) return;
    root.querySelector(".qb-undo").disabled = !histByMode[viewMode].length;
    root.querySelector(".qb-redo").disabled = !redoByMode[viewMode].length;
    root.querySelectorAll(".qb-mode button").forEach(function (b) { b.classList.toggle("on", b.dataset.mode === viewMode); });
    root.querySelectorAll(".qb-mobonly").forEach(function (b) { b.hidden = viewMode !== "mobile"; });
    var modeSw = root.querySelector(".qb-mode");
    if (modeSw) modeSw.hidden = !L.page.useMobile && viewMode !== "mobile";   // the switch only exists when the Mobile layout is enabled
    var tag = root.querySelector(".qb-tag");
    if (tag) tag.textContent = viewMode === "mobile" ? "Canvas \u00B7 Mobile" : "Canvas";
    var sv = root.querySelector(".qb-save");
    sv.classList.toggle("dirty", dirty());
    var usage = root.querySelector(".qb-capacity");
    if (usage) {
      var bytes = new Blob([JSON.stringify(compose())]).size;
      usage.textContent = formatBytes(bytes) + " / 2 MB";
      usage.title = bytes.toLocaleString() + " / 2,097,152 bytes";
      usage.classList.toggle("over", bytes > 2097152);
    }   // color only: the label never changes, so the button size stays fixed
  }
  function draw() {
    if (!root) return;
    previewTheme();
    root.dataset.skin = L.page.skin || "studio";
    V_ = buildView();
    var _activePage = L.structure.pages.filter(function (p) { return p.id === activePageId; })[0] || L.structure.pages[0];
    if (activePageId !== _activePage.id) { activePageId = _activePage.id; activeViewId = _activePage.views[0].id; activeOverlayId = ""; }
    var _activeView = _activePage.views.filter(function (v) { return v.id === activeViewId; })[0] || _activePage.views[0];
    if (activeViewId !== _activeView.id) { activeViewId = _activeView.id; activeOverlayId = ""; }
    if (activeOverlayId && !_activeView.overlays.some(function (o) { return o.id === activeOverlayId; })) activeOverlayId = "";
    normalizeAnchors();
    selectedWidgets = selectedWidgets.filter(function (n) { return !!findComp(n); });
    selectedModules = selectedModules.filter(function (m) {
      var c = findComp(m.c);
      return !!c && c.controls.some(function (k) { return k.Name === m.k; });
    });
    selExtra = selExtra.filter(extraValid);
    if (sel && !findComp(sel.c)) sel = null;
    var body = root.querySelector(".qb-body");
    var oc = body.querySelector(".qb-center"), ol = body.querySelector(".qb-left"), or_ = body.querySelector(".qb-right");
    var cy = oc ? oc.scrollTop : 0, cx = oc ? oc.scrollLeft : 0, ly = ol ? ol.scrollTop : 0, ry = or_ ? or_.scrollTop : 0;
    body.replaceChildren();
    var l = el("div", "qb-left"), c = el("div", "qb-center"), r = el("div", "qb-right");
    drawLeft(l); drawCenter(c); drawRight(r);
    c.addEventListener("wheel", onWheelZoom, { passive: false });
    body.appendChild(l); body.appendChild(splitter("l")); body.appendChild(c); body.appendChild(splitter("r")); body.appendChild(r);
    applyPanes();
    l.scrollTop = ly; c.scrollTop = cy; c.scrollLeft = cx; r.scrollTop = ry;
    updateBar();
    scanNewModules();
    if (pendingGrow.length && growPending()) { draw(); return; }   // second pass: frames grown to hold their widgets
    markOverflow();
    if (pendingPack.length && repackPending()) draw();   // second pass with measured heights
  }
  function close(ask) {
    if (!root) return;
    if (ask && dirty() && !window.confirm("Discard unsaved changes?")) return;
    restoreTheme();
    root.remove(); root = null;
    document.body.style.overflow = "";
    if (qbMode === "edit2d") qbSetMode("run2d");
    if (window.QSysShared && window.QSysShared.syncBuilderBtn) window.QSysShared.syncBuilderBtn();
    if (savedOnce) location.reload();   // show the saved layout on the page
  }
  async function save() {
    L.page.freeLayout = true;
    var out = compose(true);   // both the desktop and the mobile geometry are stored
    out.order.components = orderFor(out);
    var body = JSON.stringify(out);
    var bodyBytes = new Blob([body]).size;
    if (bodyBytes > 2097152) { toast("Layout too large (" + bodyBytes + " bytes; limit 2 MB)."); return false; }
    try {
      var r = await fetch("api/layout", { method: "POST", credentials: "same-origin", headers: { "Content-Type": "application/json" }, body: body });
      if (!r.ok) throw new Error((await r.text()) || ("HTTP " + r.status));
    } catch (e) { toast("Save failed: " + e.message); return false; }
    baseText = fullText();
    savedOnce = true;
    try { window.dispatchEvent(new CustomEvent("qsys-layout-saved")); } catch (ignore) {}
    toast("Saved. Operating view updated.");
    updateBar();
    return true;
  }
  function download(data, name) {
    var a = document.createElement("a"), u = URL.createObjectURL(new Blob([data], { type: "application/json" }));
    a.href = u; a.download = name; document.body.appendChild(a); a.click(); a.remove();
    setTimeout(function () { URL.revokeObjectURL(u); }, 1000);
  }
  function setZoom(z) {
    zoom = Math.max(0.4, Math.min(1.5, Math.round(z * 10) / 10));
    root.querySelector(".qb-zoom").textContent = Math.round(zoom * 100) + "%";
    draw();
  }

  // ---------- Phase 2: standalone 3D scene editor (keeps the 2D project untouched) ----------
  var q3 = null;   // editor state while the 3D editor is open, otherwise null
  var Q3_FORMAT = "qsys-builder-3d", Q3_DB = "qsys-builder-3d";
  var qb3dModulesPromise = null;

  function qb3dLoadModules() {
    if (qb3dModulesPromise) return qb3dModulesPromise;
    // Three.js is loaded as ES modules from the official jsDelivr distribution.
    // The 2D Builder itself has no dependency on Three.js.
    var map = document.querySelector('script[type="importmap"][data-qb3d-importmap]');
    if (!map) {
      map = document.createElement("script"); map.type = "importmap"; map.dataset.qb3dImportmap = "1";
      map.textContent = JSON.stringify({ imports: {
        "three": "https://cdn.jsdelivr.net/npm/three@0.180.0/build/three.module.js",
        "three/addons/": "https://cdn.jsdelivr.net/npm/three@0.180.0/examples/jsm/"
      }});
      document.head.appendChild(map);
    }
    qb3dModulesPromise = Promise.all([
      import("three"),
      import("three/addons/controls/OrbitControls.js"),
      import("three/addons/loaders/GLTFLoader.js"),
      import("three/addons/controls/TransformControls.js"),
      import("three/addons/environments/RoomEnvironment.js")
    ]).then(function (m) { return { THREE: m[0], OrbitControls: m[1].OrbitControls, GLTFLoader: m[2].GLTFLoader, TransformControls: m[3].TransformControls, RoomEnvironment: m[4].RoomEnvironment }; })
      .catch(function (e) { qb3dModulesPromise = null; throw new Error("Three.js could not be loaded. Check the browser's internet access and Content Security Policy. " + e.message); });
    return qb3dModulesPromise;
  }

  function qb3dCss() {
    if (document.getElementById("qb3d-style")) return;
    var st = document.createElement("style"); st.id = "qb3d-style";
    st.textContent = `
      .qb3d{position:fixed;inset:0;z-index:10000020;background:#0b1117;color:#dce7f0;font:13px/1.45 Inter,Segoe UI,Arial,sans-serif;display:flex;flex-direction:column;min-width:680px}
      .qb3d,.qb3d .qb3d-top,.qb3d .qb3d-side,.qb3d .qb3d-panel-title,.qb3d .qb3d-bottom,.qb3d .qb3d-viewport,.qb3d .qb3d-inspector,.qb3d .qb3d-menu,.qb3d .qb3d-macro,.qb3d .qb3d-macro-step,.qb3d button,.qb3d input,.qb3d select{transition:background-color 180ms ease,color 180ms ease,border-color 180ms ease,box-shadow 180ms ease}
      @media(prefers-reduced-motion:reduce){.qb3d,.qb3d *{transition:none!important}}
      .qb3d *{box-sizing:border-box}.qb3d button{font:inherit;color:inherit;background:#1a2631;border:1px solid #304454;border-radius:5px;padding:6px 10px;cursor:pointer}.qb3d button:hover{background:#243747;border-color:#4aaee0}.qb3d button:disabled{opacity:.45;cursor:default}
      .qb3d-top{min-height:52px;flex:0 0 auto;display:flex;flex-wrap:wrap;align-items:center;gap:6px 8px;padding:6px 12px;overflow:visible;background:#111b24;border-bottom:1px solid #263846}.qb3d-brand{font-size:14px;font-weight:700;letter-spacing:.3px;margin-right:8px}.qb3d-tag{font-size:10px;color:#75c9f1;border:1px solid #285a75;border-radius:20px;padding:2px 8px;margin-right:8px}.qb3d-spacer{flex:1 0 8px}.qb3d-top>*{flex-shrink:0;white-space:nowrap}.qb3d-top>.qb3d-status{flex-shrink:1;min-width:0}.qb3d-status{font-size:11px;color:#8fa4b5;max-width:34vw;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
      .qb3d-body{display:grid;grid-template-columns:var(--q3l,245px) minmax(0,1fr) var(--q3r,265px);min-height:0;flex:1;position:relative}.qb3d-split{position:absolute;top:0;bottom:0;width:8px;cursor:col-resize;touch-action:none;z-index:5}.qb3d-split:hover{background:#42c5f566}.qb3d-split.l{left:calc(var(--q3l,245px) - 4px)}.qb3d-split.r{right:calc(var(--q3r,265px) - 4px)}.qb3d.is-running .qb3d-split{display:none}.qb3d-side{background:#111a22;min-width:0;max-width:none;margin:0;overflow:auto}.qb3d-left{border-right:1px solid #263846}.qb3d-right{border-left:1px solid #263846}.qb3d-panel-title{height:38px;padding:11px 12px 8px;color:#9fb4c4;font-size:10px;font-weight:700;letter-spacing:1px;text-transform:uppercase;border-bottom:1px solid #263846;position:sticky;top:0;background:#111a22;z-index:2}.qb3d-tree{padding:8px 6px}.qb3d-tree-row{display:flex;align-items:center;gap:6px;width:100%;text-align:left;padding:5px 7px!important;background:transparent!important;border-color:transparent!important;border-radius:4px!important;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}.qb3d-tree-row:hover{background:#1b2a36!important}.qb3d-tree-row.active{background:#17384b!important;border-color:#28688a!important;color:#8bd8ff}.qb3d-tree-icon{width:15px;flex:0 0 15px;color:#7ea7bf;text-align:center}.qb3d-tree-name{overflow:hidden;text-overflow:ellipsis}.qb3d-tree-count{margin-left:auto;color:#6e8798;font-size:10px}.qb3d-viewport{position:relative;width:auto;max-width:none;margin:0;padding:0;min-width:0;min-height:0;background:#0c141b;overflow:hidden}.qb3d-canvas{position:absolute;inset:0;width:100%;height:100%;min-width:0;min-height:0;overflow:hidden}.qb3d-canvas canvas{position:absolute;left:0;top:0;display:block;width:100%!important;height:100%!important;max-width:none;outline:none;touch-action:none}.qb3d-empty{position:absolute;inset:0;display:flex;align-items:center;justify-content:center;text-align:center;padding:28px;color:#8fa5b6;pointer-events:none}.qb3d-empty-inner{max-width:420px}.qb3d-empty-icon{font-size:42px;color:#3f8fb7;margin-bottom:12px}.qb3d-empty strong{display:block;color:#dce7f0;font-size:16px;margin-bottom:7px}.qb3d-empty small{display:block;line-height:1.7}.qb3d-drop{position:absolute;inset:14px;border:2px dashed #368db8;border-radius:10px;background:#0b1b26dd;display:none;align-items:center;justify-content:center;text-align:center;color:#bdeaff;font-size:16px;pointer-events:none}.qb3d-drop.show{display:flex}.qb3d-hud{position:absolute;left:12px;bottom:12px;display:flex;gap:6px;pointer-events:none}.qb3d-hud span{background:#101c26dd;border:1px solid #2a3e4d;border-radius:4px;padding:4px 7px;color:#91a9b9;font-size:10px}.qb3d-inspector{padding:12px}.qb3d-selected-name{font-size:14px;font-weight:650;overflow-wrap:anywhere;margin-bottom:4px}.qb3d-muted{color:#8298a9;font-size:11px}.qb3d-prop-group{margin-top:15px}.qb3d-prop-title{color:#7fa0b5;font-size:10px;font-weight:700;letter-spacing:.8px;text-transform:uppercase;margin-bottom:7px}.qb3d-prop{display:grid;grid-template-columns:66px 1fr;gap:6px;align-items:center;margin:6px 0}.qb3d-prop label{font-size:11px;color:#8fa4b5}.qb3d-prop select{width:100%;min-width:0}.qb3d-prop input{width:100%;min-width:0;background:#0b141c;color:#dce7f0;border:1px solid #2b3d4b;border-radius:4px;padding:5px 6px;font:11px/1.2 inherit}.qb3d-prop-value{font-size:11px;color:#c6d5df;overflow-wrap:anywhere}.qb3d-bottom{height:27px;flex:0 0 27px;display:flex;align-items:center;padding:0 11px;border-top:1px solid #263846;background:#111b24;color:#7f95a6;font-size:10px}.qb3d-bottom strong{color:#9bcde4;font-weight:500}.qb3d-close{background:#27333d!important}.qb3d-error{color:#ff4b4b!important;font-weight:800;background:#3b1111;padding:3px 7px;border-radius:4px;border:1px solid #e33}.qb3d-file{display:none}
      .qb3d-top{container-type:inline-size}.qb3d-mid{display:flex;flex-wrap:wrap;align-items:center;gap:6px 8px;flex:1 1 120px;min-width:0}.qb3d-r{margin-left:auto}.qb3d-mid>.qb3d-status{flex:1 1 0;min-width:0}
      .qb3d-sep{width:1px;height:22px;background:#263846;margin:0 4px}
      .qb3d-tools{position:absolute;left:12px;top:12px;display:flex;gap:6px;flex-wrap:wrap;align-items:flex-start;z-index:3;max-width:calc(100% - 24px)}
      .qb3d-tools>button,.qb3d-seg{background:#111b24ee}
      .qb3d-seg{display:flex;border:1px solid #304454;border-radius:6px;overflow:hidden}
      .qb3d-seg button{border:0!important;border-radius:0!important;background:transparent!important;padding:6px 10px}
      .qb3d-seg button+button{border-left:1px solid #263846!important}
      .qb3d button.on,.qb3d-seg button.on{background:#17384b!important;color:#8bd8ff;border-color:#28688a}
      .qb3d-addwrap{position:relative}.qb3d-addwrap>button{background:#111b24ee}
      .qb3d-menu{max-height:min(70vh,560px);overflow:auto;position:absolute;top:100%;left:0;margin-top:4px;background:#111b24;border:1px solid #304454;border-radius:6px;padding:4px;min-width:190px;display:none}.qb3d-menu.show{display:block}
      .qb3d-menu button{display:block;width:100%;text-align:left;border:0;background:transparent}.qb3d-menu button:hover{background:#1b2a36}
      .qb3d-hero{display:flex;gap:6px;align-items:center;margin-left:8px;padding-left:10px;border-left:1px solid #304454}
      .qb3d .qb3d-hero>button{font-weight:600}
      .qb3d .qb3d-hero>.qb3d-hero-add{border-color:#2d6a8c!important;color:#8bd8ff!important}
      .qb3d .qb3d-hero>.qb3d-hero-macro{border-color:#7a5f2a!important;color:#f0c46c!important}
      .qb3d .qb3d-hero>button:hover{background:#1b2a36!important}
      .qb3d .qb3d-hero>button.on{background:#17384b!important}
      .qb3d.qb3d-light .qb3d-hero{border-left-color:#c3ccd4}
      .qb3d.qb3d-light .qb3d-hero>.qb3d-hero-add{color:#155b7c!important;border-color:#7fb4cf!important}
      .qb3d.qb3d-light .qb3d-hero>.qb3d-hero-macro{color:#8a5a00!important;border-color:#d1b06a!important}
      .qb3d.qb3d-light .qb3d-hero>button:hover{background:#e9eff4!important}
      .qb3d .qb3d-addwin{right:24px;top:64px;width:min(560px,calc(100% - 48px));height:min(72%,680px)}
      .qb3d-addcats{display:flex;flex-wrap:wrap;gap:5px;margin-bottom:8px}.qb3d-addcats button{border-radius:999px;padding:3px 11px}
      .qb3d-addgrid{display:grid;grid-template-columns:repeat(auto-fill,minmax(160px,1fr));gap:6px;margin-bottom:8px}
      .qb3d-addrow{display:flex;gap:3px;align-items:stretch}.qb3d-addrow .qb3d-additem{flex:1;min-width:0;text-align:left;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
      .qb3d-addrow .qb3d-addmini{flex:0 0 auto;padding:3px 7px}
      .qb3d-addfoot{display:flex;flex-wrap:wrap;gap:6px;align-items:center;border-top:1px solid #233544;padding-top:8px;margin-top:4px}
      .qb3d-hud{flex-wrap:wrap;max-width:calc(100% - 24px)}
      .qb3d-viewport.placing canvas{cursor:crosshair}
      .qb3d-tree{overflow:auto}
      .qb3d-tree-row{cursor:pointer;user-select:none;border:1px solid transparent!important;font-size:12px}
      .qb3d-tree-row.dim{opacity:.5}
      .qb3d-tree-row.drop-in{outline:1px solid #43c5ff;outline-offset:-1px}
      .qb3d-tree-row.drop-before{box-shadow:inset 0 2px 0 #43c5ff}.qb3d-tree-row.drop-after{box-shadow:inset 0 -2px 0 #43c5ff}
      .qb3d-tree-toggle{width:12px;flex:0 0 12px;color:#7ea7bf;font-size:10px;text-align:center}
      .qb3d-tree-bind{color:#ffb020;font-size:9px}
      .qb3d-tree-eye{color:#6e8798;font-size:10px;width:16px;text-align:center;flex:0 0 16px}.qb3d-tree-eye:hover{color:#dce7f0}
      .qb3d-tree-name{flex:1 1 auto;min-width:0}
      .qb3d-tree-count{margin-left:0!important}
      .qb3d-rename,.qb3d-name{width:100%;min-width:0;background:#0b141c;color:#dce7f0;border:1px solid #2b6a8c;border-radius:4px;padding:4px 6px;font:12px/1.2 inherit}
      .qb3d-name{font-size:14px;font-weight:650;border-color:#2b3d4b;margin-bottom:4px}
      .qb3d .qb3d-gridstep{width:auto;flex:none;font:inherit;padding:3px 4px;border-radius:6px;border:1px solid #365064;background:#111a22;color:#d8e4ec}
      .qb3d.qb3d-light .qb3d-gridstep{background:#fff;color:#1d303e;border-color:#b7c5d0}
      .qb3d-prop-group{margin-bottom:6px}.qb3d-prop-group .qb3d-prop{margin:3px 0;gap:6px}.qb3d-fold{cursor:pointer;user-select:none}.qb3d-fold::before{content:"\\25BE  "}.closed>.qb3d-fold::before{content:"\\25B8  "}.qb3d-prop-group.closed>*:not(.qb3d-fold){display:none!important}
      .qb3d-iseg{display:flex;gap:2px;width:100%}.qb3d .qb3d-iseg button{flex:1;padding:4px 2px;font-size:11px;min-width:0}.qb3d .qb3d-iseg button.on,.qb3d .qb3d-pad button.on{background:#1d6f96;color:#fff}
      .qb3d-step{display:flex;gap:2px;width:100%}.qb3d .qb3d-step button{flex:none;width:26px;padding:0}.qb3d .qb3d-step input{flex:1;min-width:0;text-align:center}
      .qb3d-pad{display:grid;grid-template-columns:repeat(3,26px);gap:2px}.qb3d .qb3d-pad button{height:20px;padding:0;line-height:1}
      .qb3d-2col{display:grid;grid-template-columns:1fr 1fr;column-gap:8px}.qb3d-2col>.qb3d-fold,.qb3d-2col>:not(.qb3d-prop){grid-column:1/-1}.qb3d .qb3d-2col>.qb3d-prop{display:flex;flex-direction:column;align-items:stretch;gap:2px}.qb3d-2col.closed{display:block}
      .qb3d-vec{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:4px}
      .qb3d-vec input{padding:5px 3px!important;-moz-appearance:textfield}.qb3d-vec input::-webkit-inner-spin-button,.qb3d-vec input::-webkit-outer-spin-button{-webkit-appearance:none;margin:0}
      .qb3d-tip{position:absolute;display:none;pointer-events:none;z-index:4;background:#101c26ee;border:1px solid #28688a;color:#bdeaff;border-radius:5px;padding:3px 9px;font-size:12px;white-space:nowrap}
      .qb3d-vecrow{margin:9px 0}
      .qb3d-vechead{display:flex;align-items:center;justify-content:space-between;gap:6px;margin-bottom:4px}
      .qb3d-vechead label{font-size:11px;color:#8fa4b5}
      .qb3d-vecbtns{display:flex;gap:4px}
      .qb3d-prop-group .qb3d-vecbtns button{margin:0;padding:2px 7px;font-size:10px;line-height:1.4;color:#9fb4c4}
      .qb3d-prop-group .qb3d-vecbtns button.on{background:#17384b;color:#8bd8ff;border-color:#28688a}
      .qb3d-axis{position:relative;min-width:0}
      .qb3d-vec .qb3d-axis input{padding-left:17px!important}
      .qb3d-axis .qb3d-axbtn{position:absolute;left:1px;top:1px;bottom:1px;width:15px;padding:0;margin:0;border:0;border-radius:3px 0 0 3px;background:transparent;font-size:10px;font-weight:700;opacity:.5;cursor:pointer}
      .qb3d-axis .qb3d-axbtn:hover,.qb3d-axis.qb3d-axdirty .qb3d-axbtn{opacity:1}
      .qb3d-ax-x{color:#ff7a7a}.qb3d-ax-y{color:#7ddc7d}.qb3d-ax-z{color:#6fb5ff}
      /* X / Y / Z fields: the axis color is always visible and the whole field lights up on hover / focus (red X, green Y, blue Z like the gizmo) */
      .qb3d-axis .qb3d-axbtn{opacity:.9;font-weight:800}
      .qb3d-axis.qb3d-axc-x input,.qb3d-ctx-field.qb3d-axc-x input{border-left:3px solid #ff7a7a!important}.qb3d-axis.qb3d-axc-y input,.qb3d-ctx-field.qb3d-axc-y input{border-left:3px solid #7ddc7d!important}.qb3d-axis.qb3d-axc-z input,.qb3d-ctx-field.qb3d-axc-z input{border-left:3px solid #6fb5ff!important}
      .qb3d-axis.qb3d-axc-x:hover input,.qb3d-axis.qb3d-axc-x input:focus,.qb3d-ctx-field.qb3d-axc-x:hover input,.qb3d-ctx-field.qb3d-axc-x input:focus{background:#3a1b1b!important;border-color:#ff7a7a!important;box-shadow:0 0 0 1px #ff7a7a88}
      .qb3d-axis.qb3d-axc-y:hover input,.qb3d-axis.qb3d-axc-y input:focus,.qb3d-ctx-field.qb3d-axc-y:hover input,.qb3d-ctx-field.qb3d-axc-y input:focus{background:#1b3a1b!important;border-color:#7ddc7d!important;box-shadow:0 0 0 1px #7ddc7d88}
      .qb3d-axis.qb3d-axc-z:hover input,.qb3d-axis.qb3d-axc-z input:focus,.qb3d-ctx-field.qb3d-axc-z:hover input,.qb3d-ctx-field.qb3d-axc-z input:focus{background:#1b2c40!important;border-color:#6fb5ff!important;box-shadow:0 0 0 1px #6fb5ff88}
      .qb3d-ctx-field.qb3d-axc-x>span{color:#ff7a7a;font-weight:800}.qb3d-ctx-field.qb3d-axc-y>span{color:#7ddc7d;font-weight:800}.qb3d-ctx-field.qb3d-axc-z>span{color:#6fb5ff;font-weight:800}
      .qb3d-ctx-row>span.qb3d-ax-x,.qb3d .qb3d-ctx-mirror button.qb3d-ax-x{color:#ff7a7a;font-weight:800}.qb3d-ctx-row>span.qb3d-ax-y,.qb3d .qb3d-ctx-mirror button.qb3d-ax-y{color:#7ddc7d;font-weight:800}.qb3d-ctx-row>span.qb3d-ax-z,.qb3d .qb3d-ctx-mirror button.qb3d-ax-z{color:#6fb5ff;font-weight:800}
      .qb3d.qb3d-light .qb3d-axis.qb3d-axc-x:hover input,.qb3d.qb3d-light .qb3d-axis.qb3d-axc-x input:focus,.qb3d.qb3d-light .qb3d-ctx-field.qb3d-axc-x:hover input{background:#ffe9e9!important}
      .qb3d.qb3d-light .qb3d-axis.qb3d-axc-y:hover input,.qb3d.qb3d-light .qb3d-axis.qb3d-axc-y input:focus,.qb3d.qb3d-light .qb3d-ctx-field.qb3d-axc-y:hover input{background:#e6f7e6!important}
      .qb3d.qb3d-light .qb3d-axis.qb3d-axc-z:hover input,.qb3d.qb3d-light .qb3d-axis.qb3d-axc-z input:focus,.qb3d.qb3d-light .qb3d-ctx-field.qb3d-axc-z:hover input{background:#e4f0ff!important}
      .qb3d-prop select,.qb3d-prop input[type=text],.qb3d-prop input[type=number]{width:100%;min-width:0;background:#0b141c;color:#dce7f0;border:1px solid #2b3d4b;border-radius:4px;padding:5px 6px;font:11px/1.2 inherit}
      .qb3d-prop input[type=color]{width:44px;height:24px;padding:0;border:1px solid #2b3d4b;background:#0b141c}
      .qb3d-prop input[type=checkbox]{width:auto;margin:0 auto 0 0;justify-self:start}
      .qb3d-hint{margin-top:6px;line-height:1.5}
      .qb3d-prop-group button{margin:4px 6px 0 0}
      .qb3d-stats{margin-left:auto;color:#8fa4b5}
      .qb3d.is-running .qb3d-body{grid-template-columns:minmax(0,1fr)}.qb3d.is-running .qb3d-left,.qb3d.is-running .qb3d-right,.qb3d.is-running .qb3d-bottom{display:none}.qb3d.is-running .qb3d-viewport{grid-column:1}
      .qb3d.is-running .qb3d-tools,.qb3d.is-running .qb3d-edit-only{display:none}
      .qb3d:not(.qb3d-runonly) .qb3d-run-edit,.qb3d .qb3d-run-edit[hidden]{display:none}
      .qb3d.qb3d-runonly .qb3d-run-toggle,.qb3d.qb3d-runonly .qb3d-tag{display:none}
      .qb3d-viewsel{background:#0b141c;color:#dce7f0;border:1px solid #2b3d4b;border-radius:4px;padding:4px 6px;font-size:11px}
      .qb3d-macro{position:absolute;right:12px;top:12px;z-index:6;width:min(620px,calc(100% - 24px));height:min(78%,760px);min-width:320px;min-height:220px;max-width:calc(100% - 24px);max-height:calc(100% - 24px);resize:both;overflow:auto;background:#101b24f2;border:1px solid #2b4253;border-radius:8px;padding:10px;box-shadow:0 8px 28px #0008}.qb3d-macro[hidden]{display:none}
      .qb3d-macro input,.qb3d-macro select{background:#0b141c;color:#dce7f0;border:1px solid #2b3d4b;border-radius:4px;padding:4px 5px;font:11px/1.2 inherit;min-width:0}
      .qb3d-macro button{padding:4px 8px}.qb3d-macro-head,.qb3d-macro-meta,.qb3d-macro-run,.qb3d-macro-add{display:flex;align-items:center;gap:6px;flex-wrap:wrap;margin-bottom:8px}.qb3d-macro-head{cursor:move;user-select:none}.qb3d-macro-head select{flex:1}.qb3d-macro-x{margin-left:auto}.qb3d-macro-head button,.qb3d-macro-head select{cursor:auto}
      .qb3d-macro-meta input[type=text]{flex:1}.qb3d-macro-meta label{font-size:11px;display:flex;align-items:center;gap:3px}
      .qb3d-macro-steps{display:flex;flex-direction:column;gap:5px;margin-bottom:8px}.qb3d-macro-step{display:flex;align-items:center;gap:5px;flex-wrap:wrap;padding:5px;border:1px solid #233544;border-radius:5px;background:#0d1720}
      .qb3d-macro-fields{display:flex;align-items:center;gap:5px;flex:1 1 100%;order:3;flex-wrap:wrap;min-width:0}.qb3d-macro-fields input[type=text]{flex:1 1 110px;min-width:80px}.qb3d-macro-fields select{flex:1 1 150px;min-width:110px;max-width:100%}.qb3d-macro-step>select{flex:1 1 130px;min-width:120px}.qb3d-macro-step>input{flex:0 0 72px}.qb3d-macro-act{display:flex;gap:3px;margin-left:auto}.qb3d-macro-act button{padding:3px 6px}
      .qb3d-macro-vecs{flex:1 1 100%;display:flex;flex-direction:column;gap:4px}.qb3d-macro-vec{display:flex;align-items:center;gap:4px}.qb3d-macro-vec label{flex:0 0 112px;font-size:11px;display:flex;align-items:center}.qb3d-macro-vec input[type=number]{flex:1;min-width:0;width:0}.qb3d-macro-vec button{padding:3px 6px}.qb3d-macro-vecs .qb3d-hint{margin:0}.qb3d-ax{flex:1;min-width:0;display:flex;align-items:stretch}.qb3d-ax i{flex:0 0 15px;display:flex;align-items:center;justify-content:center;font:700 10px/1 sans-serif;font-style:normal;color:#fff;border-radius:3px 0 0 3px}.qb3d-ax input[type=number]{border-top-left-radius:0;border-bottom-left-radius:0}.qb3d-axlg{display:flex;gap:10px;flex-wrap:wrap;font-size:11px}.qb3d-axlg b{font-weight:700}.qb3d-macro-pv{font-size:11px;line-height:1.5;color:#9fb3c2;font-variant-numeric:tabular-nums}.qb3d-macro-pv .t{color:#6f8596}.qb3d-macro-pv .same{color:#ffb020}
      .qb3d-macro-sim{background:#17384b!important;border-color:#2f7fb4!important}
      .qb3d-macro-first{min-width:84px;display:inline-block}.qb3d-macro-at{font-size:11px;white-space:nowrap}
      .qb3d-macro-grip{cursor:grab;color:#6f8596;padding:0 4px;user-select:none;font-size:13px}.qb3d-macro-step.dragging{opacity:.4}
      .qb3d-macro-step[data-drop=before]{box-shadow:0 -2px 0 #43c5ff}.qb3d-macro-step[data-drop=after]{box-shadow:0 2px 0 #43c5ff}
      .qb3d-macro button:disabled{opacity:.45;cursor:default}
      .qb3d.is-running .qb3d-macro{display:none}
      .qb3d-prop-sub{margin:12px 0 2px;padding-top:8px;border-top:1px solid #22313d;color:#6f8a9c;font-size:10px;font-weight:700;letter-spacing:.6px;text-transform:uppercase}
      .qb3d-prop input[type=checkbox]{-webkit-appearance:none;appearance:none;width:34px!important;height:18px;padding:0;margin:0;justify-self:start;border-radius:999px;background:#2b3d4b;border:1px solid #3a5163;position:relative;cursor:pointer;transition:background-color 160ms,border-color 160ms}
      .qb3d-prop input[type=checkbox]::after{content:"";position:absolute;top:1px;left:1px;width:14px;height:14px;border-radius:50%;background:#dce7f0;box-shadow:0 1px 2px #0006;transition:transform 160ms}
      .qb3d-prop input[type=checkbox]:checked{background:#2f7fb4;border-color:#43c5ff}.qb3d-prop input[type=checkbox]:checked::after{transform:translateX(16px)}
      .qb3d-prop input[type=checkbox]:indeterminate{background:#4a6a80;border-color:#7aa6c0}.qb3d-prop input[type=checkbox]:indeterminate::after{transform:translateX(8px)}
      .qb3d-prop input[type=checkbox]:disabled{opacity:.45;cursor:default}.qb3d-prop input[type=checkbox]:focus-visible{outline:2px solid #43c5ff;outline-offset:2px}
      .qb3d-chk input[type=checkbox]{-webkit-appearance:none;appearance:none;width:34px!important;flex:none;height:18px;padding:0;margin:0;justify-self:start;border-radius:999px;background:#2b3d4b;border:1px solid #3a5163;position:relative;cursor:pointer;transition:background-color 160ms,border-color 160ms}
      .qb3d-chk input[type=checkbox]::after{content:"";position:absolute;top:1px;left:1px;width:14px;height:14px;border-radius:50%;background:#dce7f0;box-shadow:0 1px 2px #0006;transition:transform 160ms}
      .qb3d-chk input[type=checkbox]:checked{background:#2f7fb4;border-color:#43c5ff}.qb3d-chk input[type=checkbox]:checked::after{transform:translateX(16px)}
      .qb3d-chk input[type=checkbox]:indeterminate{background:#4a6a80;border-color:#7aa6c0}.qb3d-chk input[type=checkbox]:indeterminate::after{transform:translateX(8px)}
      .qb3d-chk input[type=checkbox]:disabled{opacity:.45;cursor:default}.qb3d-chk input[type=checkbox]:focus-visible{outline:2px solid #43c5ff;outline-offset:2px}
      .qb3d-chk{display:flex;align-items:center;gap:9px;margin:4px 0;font-size:12px;cursor:pointer;overflow-wrap:anywhere}
      .qb3d.qb3d-light .qb3d-prop input[type=checkbox]{background:#c4d0d9!important;border-color:#a9b9c4!important}.qb3d.qb3d-light .qb3d-prop input[type=checkbox]:checked{background:#2f7fb4!important;border-color:#2f7fb4!important}.qb3d.qb3d-light .qb3d-prop input[type=checkbox]::after{background:#fff}
      .qb3d-multi{display:flex;gap:4px;min-width:0}.qb3d-multi>*{flex:1;min-width:0}
      .qb3d-prop select{width:100%;min-width:0;background:#0b141c;color:#dce7f0;border:1px solid #2b3d4b;border-radius:4px;padding:4px 5px;font-size:11px}
      .qb3d-colfield{display:flex;gap:4px;align-items:center}.qb3d-colfield input{flex:1;height:24px;padding:1px!important}.qb3d-colfield button{padding:2px 7px!important;margin:0!important}.qb3d-colfield.unset input{opacity:.35}
      /* Explicit light-theme palette: avoid whole-panel inversion, which leaves hard-coded controls unreadable. */
      .qb3d.qb3d-light{background:#f3f6f8!important;color:#20313d!important;filter:none!important}
      .qb3d.qb3d-light .qb3d-top,.qb3d.qb3d-light .qb3d-side,.qb3d.qb3d-light .qb3d-panel-title,.qb3d.qb3d-light .qb3d-bottom{background:#e7edf1!important;color:#20313d!important;border-color:#c4d0d8!important}
      .qb3d.qb3d-light .qb3d-panel-title,.qb3d.qb3d-light .qb3d-prop-title,.qb3d.qb3d-light .qb3d-prop label,.qb3d.qb3d-light .qb3d-vechead label,.qb3d.qb3d-light .qb3d-muted,.qb3d.qb3d-light .qb3d-status,.qb3d.qb3d-light .qb3d-bottom{color:#526777!important}
      .qb3d.qb3d-light .qb3d-prop input:not([type=checkbox]):not([type=color]),.qb3d.qb3d-light .qb3d-prop select,.qb3d.qb3d-light .qb3d-name,.qb3d.qb3d-light .qb3d-rename,.qb3d.qb3d-light .qb3d-viewsel,.qb3d.qb3d-light .qb3d-macro input,.qb3d.qb3d-light .qb3d-macro select{background:#fff!important;color:#1d303e!important;border-color:#b7c5d0!important;color-scheme:light}
      .qb3d.qb3d-light .qb3d-macro{background:#f7f9fbf5!important;color:#20313d!important;border-color:#b7c5d0!important;box-shadow:0 8px 28px #26374622}
      .qb3d.qb3d-light .qb3d-macro-step{background:#edf2f5!important;border-color:#c7d2da!important}
      .qb3d.qb3d-light .qb3d-macro-pv{color:#405564!important}.qb3d.qb3d-light .qb3d-macro-pv .t{color:#687e8c!important}
      .qb3d.qb3d-light .qb3d-prop-sub{border-color:#c7d2da!important;color:#526777!important}
      .qb3d.qb3d-light .qb3d-prop-value{color:#20313d!important}
      .qb3d.qb3d-light button{background:#f7f9fb!important;color:#20313d!important;border-color:#b7c5d0!important}
      .qb3d.qb3d-light button:hover{background:#e0edf4!important;border-color:#6da9c8!important}
      .qb3d.qb3d-light button.on,.qb3d.qb3d-light .qb3d-seg button.on{background:#d5eaf5!important;color:#155b7c!important;border-color:#65a8cb!important}
      .qb3d.qb3d-light .qb3d-menu{background:#f7f9fb!important;border-color:#b7c5d0!important}
      .qb3d.qb3d-light .qb3d-menu button{background:transparent!important}
      .qb3d.qb3d-light .qb3d-tree-row{color:#20313d!important}
      .qb3d.qb3d-light .qb3d-tree-row:hover{background:#dce8ee!important}
      .qb3d.qb3d-light .qb3d-tree-row.active{background:#cbe5f2!important;border-color:#6da9c8!important;color:#155b7c!important}
      .qb3d.qb3d-light .qb3d-tree-icon,.qb3d.qb3d-light .qb3d-tree-eye,.qb3d.qb3d-light .qb3d-tree-count{color:#526f80!important}
      .qb3d.qb3d-light .qb3d-tools>button,.qb3d.qb3d-light .qb3d-seg,.qb3d.qb3d-light .qb3d-addwrap>button{background:#f7f9fbeF!important}
      .qb3d.qb3d-light .qb3d-hud span{background:#f7f9fbeF!important;color:#405564!important;border-color:#b7c5d0!important}
      .qb3d.qb3d-light .qb3d-vec .qb3d-axis input{background:#fff!important;color:#1d303e!important}
      .qb3d .qb3d-prop input[type=range]{width:100%!important;min-width:0;margin:0!important;padding:0!important;border:0!important;background:transparent!important}
      .qb3d-range{margin:6px 0}.qb3d-range>div{display:flex;justify-content:space-between;font-size:11px}
      .qb3d .qb3d-range input[type=range]{display:block;width:100%!important;min-width:0;margin:2px 0!important;padding:0!important;border:0!important;background:transparent!important}
      .qb3d.qb3d-light canvas,.qb3d.qb3d-light .qb3d-hsbtns,.qb3d.qb3d-light>header.qb3d-pagehead{filter:none!important}
      .qb3d-hsbtns{position:absolute;inset:0;pointer-events:none;z-index:4;overflow:hidden}
      .qb3d-hsbtn{position:absolute;transform:translate(-50%,-50%);pointer-events:auto;white-space:nowrap;padding:7px 14px!important;border-radius:999px!important;border:1px solid var(--hsc,#2f7fb4)!important;background:color-mix(in srgb,var(--hsc,#2f7fb4) 32%,#0b141cdd)!important;color:#fff!important;font:600 12px/1.2 system-ui,sans-serif!important;box-shadow:0 3px 12px #0007;transition:transform .08s}
      .qb3d-hsbtn.down{transform:translate(-50%,-50%) scale(.94)}.qb3d-hsbtn.live{background:var(--hsc,#2f7fb4)!important}
      .qb3d-hsbtn.preview{pointer-events:none;opacity:.6;border-style:dashed!important}
      .qb3d-run-active{background:#17432f!important;border-color:#32865f!important;color:#baf5d2!important}
      .qb3d-hud span{white-space:nowrap}.qb3d-hud span.on{background:#17384b;color:#8bd8ff;border-color:#28688a}
      .qb3d-viewport.mod-rot canvas{cursor:grab}.qb3d-viewport.mod-scale canvas{cursor:ns-resize}
      .qb3d-ctx{position:absolute;z-index:30;min-width:200px;max-width:280px;background:#111b24;border:1px solid #304454;border-radius:8px;padding:4px;box-shadow:0 8px 24px #0009;font-size:12px;color:#dce7f0}
      .qb3d .qb3d-ctx button{display:block;width:100%;text-align:left;border:0;background:transparent;padding:6px 10px;border-radius:5px;color:inherit;cursor:pointer;font:inherit}
      .qb3d .qb3d-ctx button:hover:not(:disabled){background:#1b2a36}.qb3d .qb3d-ctx button:disabled{opacity:.4;cursor:default}
      .qb3d-ctx-key{float:right;color:#6e8798;font-size:11px;margin-left:16px}
      .qb3d-ctx-h{padding:4px 10px 3px;font-size:10px;font-weight:700;letter-spacing:.8px;color:#6e8798;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
      .qb3d-ctx-hint{padding:2px 10px 6px;font-size:11px;white-space:normal}
      .qb3d-ctx-sep{height:1px;background:#304454;margin:4px 2px}
      .qb3d-ctx-sub{padding:2px 4px 4px;border-left:2px solid #304454;margin:0 0 4px 8px}
      .qb3d-ctx-row{display:flex;align-items:center;gap:4px;padding:2px 0}.qb3d-ctx-row>span{flex:0 0 76px;color:#9fb4c4}
      .qb3d .qb3d-ctx-row button{width:auto;flex:1;text-align:center;border:1px solid #304454;padding:4px 6px}
      .qb3d-ctx-field{display:flex;align-items:center;gap:8px;padding:3px 8px}.qb3d-ctx-field>span{flex:0 0 78px;color:#9fb4c4}
      .qb3d-ctx-field input[type=number],.qb3d-ctx-field select{flex:1;min-width:0;width:100%}
      .qb3d-ctx-bar{display:flex;gap:6px;padding:6px 4px 2px}.qb3d .qb3d-ctx-bar button{text-align:center;border:1px solid #304454}.qb3d .qb3d-ctx-bar .qb3d-ctx-ok{background:#2f7fb4;border-color:#43c5ff;color:#fff}
      .qb3d.qb3d-light .qb3d-ctx{background:#f7f9fb;border-color:#b7c5d0;color:#1d2a35}
      .qb3d.qb3d-light .qb3d-ctx button:hover:not(:disabled){background:#e3ebf1}.qb3d.qb3d-light .qb3d-ctx-sep,.qb3d.qb3d-light .qb3d-ctx-sub{background:transparent;border-color:#b7c5d0}
      .qb3d.qb3d-light .qb3d-ctx-sep{background:#b7c5d0}.qb3d.qb3d-light .qb3d-ctx-row button,.qb3d.qb3d-light .qb3d-ctx-bar button{border-color:#b7c5d0}
      .qb3d-menu-h{padding:6px 8px 2px;font-size:10px;font-weight:700;letter-spacing:.8px;color:#6e8798}
      .qb3d-tree-lock{width:16px;flex:0 0 16px;text-align:center;font-size:10px;cursor:pointer;opacity:.3}.qb3d-tree-lock.on{opacity:1}.qb3d-tree-lock.inh{opacity:.55}
      .qb3d-viewport.mod-pan canvas{cursor:grab}.qb3d-viewport.mod-pan.panning canvas{cursor:grabbing}
      .qb3d-viewport::after{content:"";position:absolute;inset:0;border:3px solid transparent;pointer-events:none;z-index:6}
      .qb3d-viewport.mod-rot::after{border-color:#ffb020}.qb3d-viewport.mod-scale::after{border-color:#43e08a}.qb3d-viewport.mod-pan::after{border-color:#43c5ff}
      .qb3d-modetag{position:absolute;left:50%;top:10px;transform:translateX(-50%);display:none;z-index:7;pointer-events:none;padding:4px 14px;border-radius:999px;font-size:12px;font-weight:700;letter-spacing:.6px;color:#0b1117}
      .qb3d-viewport.mod-rot .qb3d-modetag{display:block;background:#ffb020}.qb3d-viewport.mod-scale .qb3d-modetag{display:block;background:#43e08a}.qb3d-viewport.mod-pan .qb3d-modetag{display:block;background:#43c5ff}
      .qb3d-hud span.on[data-mod=rotate]{background:#ffb020;color:#0b1117;border-color:#ffb020}
      .qb3d-hud span.on[data-mod=scale]{background:#43e08a;color:#0b1117;border-color:#43e08a}
      .qb3d-hud span.on[data-mod=pan]{background:#43c5ff;color:#0b1117;border-color:#43c5ff}
      @media(max-width:900px){.qb3d-body{grid-template-columns:var(--q3l,190px) minmax(0,1fr) var(--q3r,220px)}.qb3d-split.l{left:calc(var(--q3l,190px) - 4px)}.qb3d-split.r{right:calc(var(--q3r,220px) - 4px)}.qb3d-status{display:none}}
      @media(max-width:700px){.qb3d{min-width:0}.qb3d-body{grid-template-columns:155px minmax(180px,1fr)}.qb3d-split{display:none}.qb3d-right{display:none}.qb3d-tag{display:none}}
    `;
    document.head.appendChild(st);
  }

  // <doc-model>
  // The scene is a flat list of records (id, parent id, name, local transform, ...).
  // Undo/Redo, project files and autosave all use this one representation.
  function q3r(n) { return Math.round(n * 1e6) / 1e6; }
  function q3Owner(o) { while (o && !(o.userData && o.userData.qid)) o = o.parent; return o; }
  function q3Attached(o) { for (; o; o = o.parent) if (o === q3.world) return true; return false; }
  function q3Visible(o) { for (; o; o = o.parent) if (o.visible === false) return false; return true; }
  function q3NewId(prefix) { return prefix + (q3.seq++); }
  function q3Clone(v) { return JSON.parse(JSON.stringify(v)); }

  function q3Rec(o, pid) {
    var u = o.userData, pz = q3.posed && q3.posed[u.qid], r = {   // while a macro animates a node, record its rest pose
      id: u.qid, pid: pid, name: o.name || "",
      pos: pz ? pz.p.slice() : [q3r(o.position.x), q3r(o.position.y), q3r(o.position.z)],
      rot: pz ? pz.e.slice() : [q3r(o.rotation.x), q3r(o.rotation.y), q3r(o.rotation.z)],
      scl: pz ? pz.s.slice() : [q3r(o.scale.x), q3r(o.scale.y), q3r(o.scale.z)],
      vis: u.qvis0 !== undefined ? u.qvis0 : o.visible !== false   // macro show/hide is temporary
    };
    if (u.qkind) r.kind = u.qkind;
    if (u.qcolor) r.color = u.qcolor;
    if (u.qhs) r.hs = q3Clone(u.qhs);
    if (u.qbind) r.bind = q3Clone(u.qbind);
    if (u.qdisplay) r.display = q3Clone(u.qdisplay);
    if (u.qfx) r.fx = q3Clone(u.qfx);
    if (u.qon) r.on = q3Clone(u.qon);
    if (u.qlock) r.lock = true;
    if (u.qflick) r.flick = true;
    if (u.qmic) r.mic = JSON.parse(JSON.stringify(u.qmic));
    if (u.qenv != null) r.env = u.qenv;
    if (u.qbright != null) r.bright = u.qbright;
    if (u.qalpha != null) r.alpha = u.qalpha;
    if (u.qlight) r.light = q3Clone(u.qlight);
    if (u.qspot) r.spot = q3Clone(u.qspot);
    if (u.qmat) r.mat = q3Clone(u.qmat);
    if (u.qsw) r.sw = u.qsw;
    if (u.qdark) r.dk = u.qdark;
    if (u.qmacro) r.macro = u.qmacro;
    return r;
  }
  function q3Records() {
    if (q3.fx && q3.fx.length && q3.fxStop) q3.fxStop();   // never snapshot a half-played effect
    var out = [];
    (function walk(o, pid) {
      var u = o.userData;
      if (!u || !u.qid) return;                       // helpers (hotspot markers) are not part of the document
      out.push(q3Rec(o, pid));
      o.children.forEach(function (c) { walk(c, u.qid); });
    })(q3.world, null);
    return out;
  }

  function q3UiRound(ctx, x, y, w, h, r) {
    ctx.beginPath(); ctx.moveTo(x + r, y); ctx.arcTo(x + w, y, x + w, y + h, r);
    ctx.arcTo(x + w, y + h, x, y + h, r); ctx.arcTo(x, y + h, x, y, r); ctx.arcTo(x, y, x + w, y, r); ctx.closePath();
  }
  function q3UiRgba(hex, alpha) {
    var h = String(hex || "#101c27").replace("#", "");
    if (h.length === 3) h = h.replace(/(.)/g, "$1$1");
    var n = parseInt(h, 16); if (!isFinite(n)) n = 0x101c27;
    return "rgba(" + ((n >> 16) & 255) + "," + ((n >> 8) & 255) + "," + (n & 255) + "," + Math.max(0, Math.min(1, Number(alpha))) + ")";
  }
  // "%" elements exchange Position (0..1) with the Core; others exchange Value
  function q3IsPct(d) { return !!d && String(d.unit || "").trim() === "%" && ["meter", "knob", "fader-h", "fader-v", "text"].indexOf(d.type) >= 0; }
  function q3Range(d) {
    if (q3IsPct(d)) return [0, 100];
    var mn = isFinite(Number(d.min)) ? Number(d.min) : 0, mx = isFinite(Number(d.max)) ? Number(d.max) : 100;
    return [mn, mx > mn ? mx : mn + 1];
  }
  // Value <-> travel (0..1). The log (audio) taper gives the upper range more travel.
  function q3Travel(d, v) { var r = q3Range(d), k = Math.max(0, Math.min(1, (v - r[0]) / (r[1] - r[0]))); return d.curve === "log" ? k * k : k; }
  function q3FromTravel(d, t) { var r = q3Range(d); return r[0] + (d.curve === "log" ? Math.sqrt(t) : t) * (r[1] - r[0]); }
  function q3Ticks(d) {
    var r = q3Range(d), last = -1;
    return [r[1], 10, 0, -10, -20, -40, -60, r[0]].concat(q3IsPct(d) ? [75, 50, 25] : [])
      .filter(function (v, i, a) { return v >= r[0] && v <= r[1] && a.indexOf(v) === i; })
      .sort(function (a, b) { return a - b; })
      .filter(function (v) { var t = q3Travel(d, v); if (last >= 0 && t - last < .08) return false; last = t; return true; });
  }
  function q3PanelRatio(o) { return Math.max(.1, Math.min(20, Math.abs(o.scale.x * 1.28) / (Math.abs(o.scale.y * .72) || 1))); }
  function q3AspectKey(o) { return ((o.userData.qdisplay || {}).aspect === "stretch" ? "stretch" : q3PanelRatio(o).toFixed(2)) + q3IsLight(); }
  // Redraw panels whose size changed (skipped while click effects scale them)
  function q3UiSync() {
    if (q3.fx.length) return;
    Object.keys(q3.objs).forEach(function (id) { var o = q3.objs[id]; if (o.userData.qcanvas && o.userData.qaspect !== q3AspectKey(o)) q3UiDraw(o); });
  }
  var Q3_FONTS = { system: "system-ui, sans-serif", gothic: "'Yu Gothic UI', 'Hiragino Sans', sans-serif", meiryo: "Meiryo, sans-serif", mincho: "'Yu Mincho', 'MS PMincho', serif",
    round: "'Arial Rounded MT Bold', 'Hiragino Maru Gothic ProN', sans-serif", arial: "Arial, sans-serif", segoe: "'Segoe UI', sans-serif", verdana: "Verdana, sans-serif",
    impact: "Impact, sans-serif", serif: "Georgia, serif", times: "'Times New Roman', serif", mono: "Consolas, monospace", script: "'Segoe Script', cursive" };
  var q3FontJobs = {}, q3PcFonts = null;
  // Imported font files are loaded once, then every panel is redrawn
  function q3FontFile(url) {
    var name = "qf_" + url.replace(/\W/g, "_");
    if (!q3FontJobs[url] && window.FontFace) q3FontJobs[url] = new FontFace(name, "url(\"" + url.replace(/^\//, "") + "\")").load().then(function (f) {
      document.fonts.add(f);
      if (q3) Object.keys(q3.objs).forEach(function (id) { q3UiDraw(q3.objs[id]); });
    }).catch(function (e) { q3Status("Font load failed: " + e.message, true); });
    return name;
  }
  function q3FontFamily(d) {
    var f = d.font || "system";
    if (f === "file" && d.fontUrl) return q3FontFile(d.fontUrl) + ", system-ui, sans-serif";
    if (f.indexOf("local:") === 0) return "\"" + f.slice(6).replace(/"/g, "") + "\", system-ui, sans-serif";
    return Q3_FONTS[f] || Q3_FONTS.system;
  }
  var q3Closed = {};   // collapsed inspector sections
  // ---------- PEQ / GEQ / RTA elements (rendered by the 2D graph code) ----------
  var Q3_GRAPH = { peq: "PEQ graph", geq: "GEQ graph", rta: "RTA graph" };
  function q3GraphPoll() {
    var me = q3;
    if (!me || me.graphBusy || document.hidden) return;
    var list = Object.keys(me.objs).map(function (id) { return me.objs[id]; }).filter(function (o) {
      var d = o.userData.qdisplay; return d && Q3_GRAPH[d.type] && d.source && q3Attached(o);
    });
    if (!list.length) return;
    function uniq(f) { return list.filter(f).map(function (o) { return o.userData.qdisplay.source; }).filter(function (n, i, a) { return a.indexOf(n) === i; }).map(encodeURIComponent).join(","); }
    var rta = list.map(function (o) { var d = o.userData.qdisplay; return d.type === "rta" ? d.source : d.overlay; })
      .filter(function (n, i, a) { return n && a.indexOf(n) === i; }).map(encodeURIComponent).join(",");
    me.graphBusy = true;
    Promise.all([getJson("api/components?names=" + uniq(function () { return true; })), rta ? getJson("api/vectors?names=" + rta) : null]).then(function (r) {
      if (q3 !== me) return;
      list.forEach(function (o) { q3GraphRender(o, r[0], r[1]); });
    }).catch(function (e) { q3Status("Graph update failed: " + e.message, true); })
      .then(function () { me.graphBusy = false; });
  }
  function q3GraphRender(o, comps, vec) {
    var d = o.userData.qdisplay, raw = (comps || []).filter(function (c) { return c.Name === d.source && !c.error; })[0];
    if (!raw || !G.drawGraph3d) return;
    o.userData.qgdata = { raw: raw, vec: vec };
    q3GraphPaint(o, false);
  }
  function q3GraphPaint(o, force) {
    var me = q3, u = o.userData, d = u.qdisplay, data = u.qgdata;
    if (!data) return;
    var cv = u.qgraph, light = q3IsLight(), dg = cv && cv._drag;
    var vec = d.type === "rta" || d.overlay ? data.vec : null;
    var key = JSON.stringify([d.type, d.overlay, data.raw, vec, light, q3PanelRatio(o), dg ? [dg.g, dg.f, dg.q, dg.bw] : 0]);
    if (!force && cv && key === u.qgraphKey) return;
    if (!me.graphHost) {
      me.graphHost = el("div"); me.graphHost.style.cssText = "position:fixed;left:-10000px;top:0;width:640px";
      me.root.appendChild(me.graphHost);
    }
    if (!cv) { cv = u.qgraph = document.createElement("canvas"); cv.style.cssText = "display:block;width:640px;max-width:none"; }
    if (!cv.parentNode) me.graphHost.appendChild(cv);
    cv.style.setProperty("--fg", light ? "#243746" : "#d8e4ec");
    cv.style.setProperty("--line", light ? "#9fb0bc" : "#2b4254");
    cv.style.setProperty("--muted", light ? "#526777" : "#9eb3c2");
    var height = Math.max(160, Math.min(640, Math.round(640 / q3PanelRatio(o) * .85)));
    G.drawGraph3d(cv, data.raw, d.type, { height: height, overlay: d.overlay || "", send: function (comp, ctl, value) {
      return q3Post({ component: comp, control: ctl, Value: value }).catch(function (e) { q3Status("Send failed: " + e.message, true); });
    } }, vec);
    u.qgraphKey = key;
    q3UiDraw(o);
  }
  // Run Test: forward a pointer on a PEQ / GEQ panel to the 2D graph drag handler
  function q3GraphEvent(o, ev) {
    var cv = o.userData.qgraph, rc = o.userData.qgraphRect;
    var hit = q3Ray(ev).filter(function (h) { return h.object === o && h.uv; })[0];
    if (!cv || !rc || !hit) return null;
    var r = cv.getBoundingClientRect();
    return { button: 0, pointerId: ev.pointerId, ctrlKey: ev.ctrlKey, preventDefault: function () {},
      clientX: r.left + (hit.uv.x - rc.x) / rc.w * r.width, clientY: r.top + (1 - hit.uv.y - rc.y) / rc.h * r.height };
  }
  function q3UiDraw(o) {
    if (!o || !o.userData || !o.userData.qcanvas) return;
    var d = o.userData.qdisplay || {}, c = o.userData.qcanvas, x = c.getContext("2d"), w = c.width, h = c.height;
    var type = d.type || "meter", v = Number(d.value);
    if (!isFinite(v)) v = 0;
    var k = q3Travel(d, v), label = d.label || type.toUpperCase(), color = d.color || "#42c5f5";
    var lightTheme = q3IsLight();
    var bgOpacity = d.backgroundOpacity == null ? 1 : Math.max(0, Math.min(1, Number(d.backgroundOpacity) / 100));
    var contentOpacity = d.contentOpacity == null ? 1 : Math.max(0, Math.min(1, Number(d.contentOpacity) / 100));
    var strokeOpacity = d.strokeOpacity == null ? 1 : Math.max(0, Math.min(1, Number(d.strokeOpacity) / 100));
    // Keep: the logical canvas follows the panel ratio, so content is never distorted
    var ratio = d.aspect === "stretch" ? 16 / 9 : q3PanelRatio(o);
    w = ratio >= 16 / 9 ? 720 * ratio : 1280; h = ratio >= 16 / 9 ? 720 : 1280 / ratio;
    var res = Math.min(2, 4096 / Math.max(w, h)), pw = Math.round(w * res), ph = Math.round(h * res);
    if (c.width !== pw || c.height !== ph) { c.width = pw; c.height = ph; if (o.userData.qtexture) o.userData.qtexture.dispose(); }
    o.userData.qaspect = q3AspectKey(o);
    x.clearRect(0, 0, pw, ph); x.save(); x.scale(pw / w, ph / h);
    if (bgOpacity > 0) { x.globalAlpha = bgOpacity; x.fillStyle = (!d.background || d.backgroundAuto) ? (lightTheme ? "#c4ccd3" : "#101c27") : d.background; q3UiRound(x, 3, 3, w - 6, h - 6, 26); x.fill(); }
    var strokeWidth = d.strokeWidth == null ? 4 : Math.max(0, Number(d.strokeWidth) || 0);
    if (strokeWidth > 0 && strokeOpacity > 0) { x.globalAlpha = strokeOpacity; x.strokeStyle = d.stroke || d.border || (lightTheme ? "#8496a4" : "#365064"); x.lineWidth = strokeWidth; q3UiRound(x, 3, 3, w - 6, h - 6, 26); x.stroke(); }
    x.globalAlpha = contentOpacity;
    var hAlign = d.contentHAlign || "center", vAlign = d.contentVAlign || "center";
    function ax(align, pad) { return align === "left" ? pad : align === "right" ? w - pad : w / 2; }
    function ay(align, pad) { return align === "top" ? pad : align === "bottom" ? h - pad : h / 2; }
    var labelPx = Number(d.labelSize) || 60, valuePx = Number(d.valueSize) || 60;
    var family = q3FontFamily(d);
    function fontOf(px, weight) { return (d.italic ? "italic " : "") + (d.bold === false ? 400 : d.bold ? 800 : weight) + " " + px + "px " + family; }
    // All text goes through here: font, color, shadow and X/Y offset per part
    function txt(part, str, tx, ty, max, px, weight, ink, align) {
      x.save(); x.font = fontOf(px, weight); x.fillStyle = d.textColor || ink; x.textAlign = align;
      if (d.shadow) {
        x.shadowColor = (d.shadowColor || "#000000") + "b0"; x.shadowBlur = (d.shadowBlur == null ? 8 : d.shadowBlur) * res;
        x.shadowOffsetX = x.shadowOffsetY = (d.shadowDist == null ? 6 : d.shadowDist) * res;
      }
      x.fillText(str, tx + (Number(d[part + "X"]) || 0), ty + (Number(d[part + "Y"]) || 0), max); x.restore();
    }
    function num() { return v.toFixed(Math.max(0, Math.min(3, Number(d.decimals) || 0))) + (d.unit || ""); }
    var uiInk = lightTheme ? "#243746" : "#d8e4ec", uiValueInk = lightTheme ? "#243746" : "#f2f7fa", uiMutedInk = lightTheme ? "#526777" : "#9eb3c2";

    var ly = d.labelVAlign === "bottom" ? h - 28 : d.labelVAlign === "center" ? h / 2 + labelPx / 3 : 28 + labelPx;
    if (d.showLabel !== false && label && ["image", "camera", "icon"].indexOf(type) < 0) txt("label", label, ax(d.labelHAlign || hAlign, 34), ly, w - 68, labelPx, 600, uiInk, d.labelHAlign || hAlign);
    if ((type === "icon" || type === "image" || type === "camera") && q3UiMediaReady(o.userData.qimage)) {
      var im = o.userData.qimage, imW = im.videoWidth || im.naturalWidth || im.width, imH = im.videoHeight || im.naturalHeight || im.height;
      var fit = d.fit || "contain", sc = fit === "cover" ? Math.max(w / imW, h / imH) : Math.min(w / imW, h / imH);
      var iw = imW * sc, ih = imH * sc;
      x.save(); x.beginPath(); x.rect(0, 0, w, h); x.clip(); x.drawImage(im, (w - iw) / 2, (h - ih) / 2, iw, ih); x.restore();
    } else if (type === "icon") {
      txt("value", d.glyph || "\u25cf", w / 2, h * .62, w - 60, Number(d.glyphSize) || 240, 400, color, "center");
    } else if (type === "meter" && d.orient === "v") {
      var mw = 72, my = 150, mh = Math.max(40, h - my - 140), mx = ax(hAlign, 120) - mw / 2;
      x.fillStyle = "#263846"; q3UiRound(x, mx, my, mw, mh, 24); x.fill();
      x.fillStyle = k > .85 ? "#ef5555" : k > .65 ? "#e9b84d" : color;
      q3UiRound(x, mx, my + mh * (1 - k), mw, mh * k, 24); x.fill();
      txt("value", num(), ax(d.valueHAlign || "center", 36), h - 50, w - 72, valuePx, 700, uiValueInk, d.valueHAlign || "center");

    } else if (Q3_GRAPH[type]) {
      var top = d.showLabel === false ? 24 : labelPx + 56, cv = o.userData.qgraph;
      o.userData.qgraphRect = { x: 24 / w, y: top / h, w: (w - 48) / w, h: (h - top - 24) / h };
      if (cv && cv.width) x.drawImage(cv, 24, top, w - 48, h - top - 24);
      else txt("value", d.source ? "Waiting for " + d.source : "Choose a component in Properties", w / 2, h / 2, w - 60, 44, 400, uiMutedInk, "center");

    } else if (type === "meter") {
      var barW = w - 120, barH = 48, barY = vAlign === "top" ? 150 : vAlign === "bottom" ? h - 190 : (h - barH) / 2 - 12;
      x.fillStyle = "#263846"; q3UiRound(x, (w - barW) / 2, barY, barW, barH, 24); x.fill();
      x.fillStyle = k > .85 ? "#ef5555" : k > .65 ? "#e9b84d" : color; q3UiRound(x, (w - barW) / 2, barY, Math.max(0, barW * k), barH, 24); x.fill();
      var valueH = d.valueHAlign || "center", valueV = d.valueVAlign || "center";
      txt("value", num(), ax(valueH, 36), ay(valueV, 36) + valuePx / 3, w - 72, valuePx, 700, uiValueInk, valueH);

    } else if (type === "knob") {
      var cx = hAlign === "left" ? 170 : hAlign === "right" ? w - 170 : w / 2;
      var cy = vAlign === "top" ? 220 : vAlign === "bottom" ? h - 210 : h * .53, a0 = Math.PI * .75, a1 = Math.PI * 2.25, a = a0 + (a1 - a0) * k;
      x.lineWidth = 24; x.lineCap = "round"; x.strokeStyle = "#2a3b49"; x.beginPath(); x.arc(cx, cy, 108, a0, a1); x.stroke();
      x.strokeStyle = color; x.beginPath(); x.arc(cx, cy, 108, a0, a); x.stroke();
      if (d.curve === "log") {
        x.fillStyle = uiMutedInk; x.textAlign = "center"; x.font = "24px system-ui, sans-serif";
        q3Ticks(d).forEach(function (tv) { var ta = a0 + (a1 - a0) * q3Travel(d, tv); x.fillText(String(tv), cx + Math.cos(ta) * 148, cy + Math.sin(ta) * 148 + 8); });
      }
      x.fillStyle = "#263846"; x.beginPath(); x.arc(cx, cy, 82, 0, Math.PI * 2); x.fill();
      x.strokeStyle = uiValueInk; x.lineWidth = 9; x.beginPath(); x.moveTo(cx, cy); x.lineTo(cx + Math.cos(a) * 65, cy + Math.sin(a) * 65); x.stroke();
      txt("value", num(), d.valueHAlign === "left" ? 180 : d.valueHAlign === "right" ? w - 180 : cx,
        d.valueVAlign === "top" ? 120 : d.valueVAlign === "bottom" ? h - 30 : Math.min(h - 30, cy + 180), w - 72, valuePx, 700, uiValueInk, "center");
    } else if (type === "fader-h" || type === "fader-v") {
      x.fillStyle = "#263846";
      var tw = Math.max(8, Math.min(120, Number(d.trackW) || 32)), thr = tw / 2, tv0 = d.curve === "log" ? q3Ticks(d) : d.scaleMarks ? q3EvenTicks(d) : [];
      if (type === "fader-h") {
        var fx = 100, fy = vAlign === "top" ? 240 : vAlign === "bottom" ? h - 220 : h / 2, fw = w - 200;
        q3UiRound(x, fx, fy - thr, fw, tw, thr); x.fill();
        x.fillStyle = color; q3UiRound(x, fx, fy - thr, Math.max(0, fw * k), tw, thr); x.fill();
        if (tv0.length) {
          x.fillStyle = uiMutedInk; x.textAlign = "center"; x.font = "24px system-ui, sans-serif";
          tv0.forEach(function (tv) { var tx = fx + fw * q3Travel(d, tv); x.fillRect(tx - 1, fy + thr + 18, 3, 14); x.fillText(String(tv), tx, fy + thr + 60); });
        }
        q3FaderHandle(x, fx + fw * k, fy, false, d);
      } else {
        var vx = hAlign === "left" ? 220 : hAlign === "right" ? w - 220 : w / 2, vy = 150, vh = h - 270;
        q3UiRound(x, vx - thr, vy, tw, vh, thr); x.fill();
        x.fillStyle = color; q3UiRound(x, vx - thr, vy + vh * (1 - k), tw, Math.max(0, vh * k), thr); x.fill();
        if (tv0.length) {
          x.fillStyle = uiMutedInk; x.textAlign = "left"; x.font = "24px system-ui, sans-serif";
          tv0.forEach(function (tv) { var ty2 = vy + vh * (1 - q3Travel(d, tv)); x.fillRect(vx + thr + 18, ty2 - 1, 14, 3); x.fillText(String(tv), vx + thr + 40, ty2 + 8); });
        }
        q3FaderHandle(x, vx, vy + vh * (1 - k), true, d);
      }
      var fvx = d.valueHAlign === "left" ? 180 : d.valueHAlign === "right" ? w - 180 : type === "fader-v" ? vx : w / 2;
      txt("value", num(), fvx, d.valueVAlign === "top" ? 130 : d.valueVAlign === "bottom" ? h - 24 : h - 44, w - 72, valuePx, 700, uiValueInk, "center");
    } else if (type === "status") {
      var on = !!d.state, sc = on ? (d.onColor || "#2bd67b") : (d.offColor || "#778895");
      x.fillStyle = sc; x.beginPath(); var sx = ax(hAlign, 180), sy = vAlign === "top" ? 200 : vAlign === "bottom" ? h - 210 : h * .55;
      x.arc(sx, sy, 62, 0, Math.PI * 2); x.fill();
      var stx = d.valueHAlign === "left" ? 180 : d.valueHAlign === "right" ? w - 180 : sx;
      txt("value", d.text || (on ? "ON" : "OFF"), stx, d.valueVAlign === "top" ? 150 : d.valueVAlign === "bottom" ? h - 30 : sy + 140, w - 72, valuePx, 700, uiValueInk, "center");
    } else if (type === "button") {
      var bw = Math.max(100, Math.min(w - 20, Number(d.btnW) || 640)), bh = Math.max(40, Math.min(h - 20, Number(d.btnH) || 130));
      var bx = ax(hAlign, 60 + bw / 2) - bw / 2, by = ay(vAlign, 30 + bh / 2) - bh / 2;
      // d.state mirrors the Core feedback (toggle / momentary): the face turns to the ON color while the control is on
      // Active look follows the object's Active Color / Active Look (solid or breathing); d.breath is 0..1 and animated by q3LiveBreath
      var faceCol = color, faceInk = "#07131c";
      if (d.state) {
        var actCol = q3ActiveColor(o), brK = (o.userData.qon && o.userData.qon.style === "breath") ? (d.breath == null ? 1 : d.breath) : 1;
        faceCol = q3MixHex(color, actCol, brK);
        if (d.pressed) faceCol = q3MixHex(faceCol, "#000000", .22);
      } else if (d.pressed) faceCol = "#1596bd";
      faceInk = q3HexLum(faceCol) > .5 ? "#07131c" : "#ffffff";
      x.fillStyle = faceCol;
      q3UiRound(x, bx, by + (d.pressed ? 4 : 0), bw, bh, 28); x.fill();
      x.strokeStyle = d.pressed ? "rgba(7,19,28,.28)" : "rgba(7,19,28,.16)"; x.lineWidth = 3;
      q3UiRound(x, bx + 2, by + (d.pressed ? 6 : 2), bw - 4, bh - 4, 26); x.stroke();
      txt("value", d.text || label, bx + bw / 2, by + bh / 2 + valuePx / 3 + (d.pressed ? 4 : 0), bw - 40, valuePx, 700, faceInk, "center");
    } else if (type === "text" || type === "display") {

      var ty = vAlign === "top" ? 150 : vAlign === "bottom" ? h - 90 : h / 2;
      var shown = d.textValue != null ? String(d.textValue) : String(d.value == null ? "—" : d.value);
      txt("value", shown, ax(hAlign, 36), ty, w - 72, valuePx, 600, uiValueInk, hAlign);
      if (d.unit) txt("value", d.unit, ax(hAlign, 38), ty + valuePx * .8, w - 72, Math.round(valuePx * .6), 400, uiMutedInk, hAlign);
    } else if (type === "camera" || type === "image") {
      txt("value", type === "camera" ? "CAMERA FEED" : "IMAGE", w / 2, h / 2, w - 60, valuePx, 700, uiValueInk, "center");
      txt("value", d.src || d.source || "Set source in Properties", w / 2, h / 2 + valuePx, w - 60, Math.round(valuePx * .7), 400, uiMutedInk, "center");
    }
    x.restore(); x.globalAlpha = 1;
    if (o.userData.qtexture) o.userData.qtexture.needsUpdate = true;
  }
  function q3UiSetImage(o, src) {
    if (!o || !o.userData || !o.userData.qcanvas || !src) return;
    if (o.userData.qimageSrc === src && o.userData.qimage) { q3UiDraw(o); return; }
    var img = new Image(); img.crossOrigin = "anonymous"; o.userData.qimageSrc = src;
    img.onload = function () { if (!o.userData || o.userData.qimageSrc !== src) return; delete o.userData.qmediaErr; o.userData.qimage = img; q3UiDraw(o); };
    img.onerror = function () { o.userData.qmediaErr = src; console.warn("Could not load media: " + src + " (object: " + o.name + ")"); };   // listed under Ctrl+F > Errors
    img.src = src;
  }
  // A picture the 3D object can draw: an image, an MJPEG <img> or a playing <video>
  function q3UiMediaReady(im) {
    if (!im) return false;
    return im.tagName === "VIDEO" ? im.readyState >= 2 && im.videoWidth > 0 : !!im.complete && (im.naturalWidth || im.width) > 0;
  }
  function q3UiStopStream(o) {
    var st = o && o.userData && o.userData.qstream; if (!st) return;
    try { if (G.stopVideoStreams) G.stopVideoStreams(st.wrap); } catch (e) {}
    if (st.wrap.parentNode) st.wrap.parentNode.removeChild(st.wrap);
    try { if (st.node.tagName === "VIDEO") { st.node.pause(); st.node.removeAttribute("src"); st.node.srcObject = null; } } catch (e) {}
    if (o.userData.qimage === st.node) o.userData.qimage = null;
    o.userData.qstream = null;
  }
  // Stream URL (WHEP / HLS / MJPEG / MP4) of a camera feed object: the player lives off-screen, its frames are drawn into the object
  function q3UiStartStream(o) {
    var d = o.userData.qdisplay;
    q3UiStopStream(o);
    if (!d || !d.url) return;
    if (!G.makeMedia) { q3Status("Stream URLs need the updated app.js (QSysShared.makeMedia).", true); return; }
    var kind = G.detectMedia(d.url, d.streamType);
    if (kind === "rtsp") { q3Status("Browsers cannot play RTSP. Relay it with go2rtc or MediaMTX and enter the WHEP / HLS / MJPEG URL.", true); return; }
    var wrap = document.createElement("div");
    wrap.style.cssText = "position:fixed;left:-9999px;top:0;width:2px;height:2px;overflow:hidden;opacity:0;pointer-events:none";
    var node = G.makeMedia({ src: d.url, streamType: d.streamType || "auto", controls: false, autoplay: true, cors: true }, "");
    wrap.appendChild(node); document.body.appendChild(wrap);
    o.userData.qstream = { wrap: wrap, node: node }; o.userData.qimage = node; o.userData.qimageSrc = "";
    q3UiStreamTimer();
  }
  function q3UiStreamTimer() {
    var me = q3; if (!me || me.streamT) return;
    me.streamT = setInterval(function () {
      var any = false, gone = q3 !== me;
      Object.keys(me.objs || {}).forEach(function (id) {
        var o = me.objs[id], st = o.userData && o.userData.qstream; if (!st) return;
        if (gone || !o.parent) { q3UiStopStream(o); return; }
        any = true;
        var n = st.wrap.firstChild; if (n && n !== st.node) { st.node = n; o.userData.qimage = n; }   // auto detect may swap <video> for an MJPEG <img>
        var fd = o.userData.qdisplay || {}, gap = 1000 / Math.min(30, Math.max(1, Number(fd.fps) || 10)), now = performance.now();
        if (now - (o.userData.qstreamAt || 0) >= gap && q3UiMediaReady(st.node)) { o.userData.qstreamAt = now; q3UiDraw(o); }
      });
      if (gone || !any) { clearInterval(me.streamT); me.streamT = 0; }
    }, 33);   // the frame rate of each object is throttled in the loop (Properties \u2192 Frame rate)
  }
  function q3UiLoadMedia(o) {
    var d = o && o.userData && o.userData.qdisplay;
    if (!d) return;
    if (d.type !== "camera") q3UiStopStream(o);
    if (d.type === "camera") {
      if (d.camMode === "url" && d.url) q3UiStartStream(o);
      else { q3UiStopStream(o); o.userData.qcamLast = ""; if (!d.source) { o.userData.qimage = null; o.userData.qimageSrc = ""; } }
      q3UiDraw(o); return;
    }
    if (Q3_GRAPH[d.type]) {
      var me = q3; if (o.userData.qgraph) o.userData.qgraph.remove(); o.userData.qgraph = o.userData.qgdata = null; o.userData.qgraphKey = "";
      if (!me.graphT) me.graphT = setInterval(function () { if (q3 !== me) clearInterval(me.graphT); else q3GraphPoll(); }, 400);
    }
    if ((d.type === "image" || d.type === "camera" || d.type === "icon") && d.src) q3UiSetImage(o, d.src);
    else { if (!d.src) { o.userData.qimage = null; o.userData.qimageSrc = ""; } q3UiDraw(o); }
  }
  // Unit from the control's display string (e.g. "-12.0dB"); Value may use the base unit
  function q3UnitOf(st) {
    var str = String(st && st.String != null ? st.String : "").trim();
    var m = /^([-+\u2212]?(?:\d[\d.,]*|\u221e|inf))\s*([^\d\s].*)?$/i.exec(str);
    if (!m) return "";
    var unit = (m[2] || "").trim(), n = parseFloat(m[1]), v = Number(st.Value);
    function near(a, b) { return Math.abs(a - b) <= Math.abs(b) * .02; }
    if (n && v && /^k/.test(unit) && near(n * 1000, v)) unit = unit.slice(1);
    else if (n && v && /^ms/.test(unit) && near(n / 1000, v)) unit = unit.slice(1);
    return unit;
  }
  function q3UiApplyState(o, st) {
    var d = o.userData.qdisplay || {}, raw = st && (st.Value != null ? st.Value : st.Position != null ? st.Position : st.String != null ? st.String : st.Bool != null ? st.Bool : st.Boolean);
    if (st && st.Bool != null) d.state = !!st.Bool;
    else if (st && st.Boolean != null) d.state = !!st.Boolean;
    else if (d.type === "status" && typeof raw === "string") d.state = /^(ok|on|true|ready|online|connected)$/i.test(raw);
    else if (typeof raw === "string" && raw.charAt(0) === "{") {
      try { var j = JSON.parse(raw); if (j && typeof j.IconData === "string") q3UiSetImage(o, "data:image/jpeg;base64," + j.IconData); } catch (ignore) {}
    }
    if (q3IsPct(d) && st && st.Position != null) raw = Number((Number(st.Position) * 100).toFixed(d.decimals || 0));
    if (raw != null) { d.value = raw; d.textValue = String(raw); }
    if (d.type === "status" && d.state === undefined) d.state = Number(raw) >= .5;
    q3UiDraw(o);
  }
  function q3Create(kind, id) {
    var T = q3.T, o, g;
    if (kind === "ui") {
      var cv = document.createElement("canvas"); cv.width = 2560; cv.height = 1440;
      var tex = new T.CanvasTexture(cv);
      tex.colorSpace = T.SRGBColorSpace;
      tex.anisotropy = q3.renderer && q3.renderer.capabilities ? q3.renderer.capabilities.getMaxAnisotropy() : 1;
      tex.minFilter = T.LinearMipmapLinearFilter; tex.magFilter = T.LinearFilter; tex.generateMipmaps = true;
      o = new T.Mesh(new T.PlaneGeometry(1.28, .72), new T.MeshBasicMaterial({ color: 0xffffff, map: tex, side: T.DoubleSide, transparent: true, toneMapped: false }));
      o.userData.qcanvas = cv; o.userData.qtexture = tex;
      o.userData.qdisplay = { type: "meter", label: "Level", min: -60, max: 0, value: -24, unit: "dB", decimals: 1, direction: "read" };
      q3UiDraw(o);
    } else if (kind === "group") o = new T.Group();
    else if (kind === "hotspot") {
      o = new T.Group();
      var mk = new T.Mesh(new T.SphereGeometry(1, 20, 14), new T.MeshBasicMaterial({ color: 0xffb020, transparent: true, opacity: .9, depthTest: false }));
      mk.renderOrder = 20; mk.userData.qhelper = true; o.add(mk);
    } else {
      g = kind === "box" ? new T.BoxGeometry(1, 1, 1) : kind === "sphere" ? new T.SphereGeometry(.5, 32, 20)
        : kind === "cylinder" ? new T.CylinderGeometry(.5, .5, 1, 32) : kind === "plane" ? new T.PlaneGeometry(1, 1) : null;
      if (!g) return null;
      o = new T.Mesh(g, new T.MeshStandardMaterial({ color: 0x8aa4b8, roughness: .6, metalness: .05, side: T.DoubleSide }));
    }
    o.userData.qid = id; o.userData.qkind = kind;
    return o;
  }

  // Keep the marker a constant world size, whatever the parent scale is
  function q3SyncHotspot(o) {
    var mk = o.children.filter(function (c) { return c.userData && c.userData.qhelper; })[0];
    if (!mk) return;
    var hs = o.userData.qhs || {}, s = hs.size > 0 ? hs.size : .12, ws = o.getWorldScale(q3.v3), b = o.userData.qbind;
    mk.scale.set(s / (ws.x || 1), s / (ws.y || 1), s / (ws.z || 1));
    if (o.userData.qfxMul) mk.scale.multiply(o.userData.qfxMul);   // click effects scale the marker through this
    var bound = !!(b && b.comp && b.ctl), live = !!o.userData.qlive;
    mk.material.color.set(live ? q3ActiveColor(o) : (hs.color || "#ffb020"));
    if (o.userData.qhoverOn) mk.scale.multiplyScalar(1.35 + .1 * Math.sin(performance.now() / 200));   // hover in Run Test
    mk.material.opacity = live ? 1 : bound ? (q3.run ? .65 + .3 * Math.sin(performance.now() / 380) : .9) : .45;   // unbound hotspots look faded, bound ones breathe in Run Test
    if (o.userData.qhoverOn) mk.material.opacity = 1;
    // hs.hide: the marker is not drawn in Run, but the hotspot stays clickable (raycasts ignore material.visible).
    // In the editor it stays as a faint ghost so it can still be found and selected.
    // hs.invisible: never drawn, in Run or in the editor (still clickable); the editor only shows it while it is selected so it can be found and edited.
    if (hs.invisible) {
      var hsSeld = !q3.run && (q3.sel === o || (q3.multi && q3.multi.indexOf(o) >= 0));
      mk.material.visible = hsSeld; if (hsSeld) mk.material.opacity = .55;
    }
    else if (hs.hide) { if (q3.run) mk.material.visible = false; else { mk.material.visible = true; mk.material.opacity = .18; } }
    else mk.material.visible = true;
  }
  function q3Look(o) {
    var u = o.userData;
    if (o.isMesh && u.qkind && u.qkind !== "hotspot") o.material.color.set(u.qkind === "ui" ? "#ffffff" : (u.qcolor || "#8aa4b8"));
    if (u.qkind === "hotspot") q3SyncHotspot(o);
    if (u.qkind === "ui") q3UiDraw(o);
    if (u.qlight || u.qmat || u.qdark || u.qown) q3ApplyLight(o);
    if (u.qspot || u.qspotL) q3SyncSpot(o);
    q3SyncDark(o);
  }
  function q3Props(o, r) {
    var u = o.userData;
    o.name = r.name || "";
    o.position.set(r.pos[0], r.pos[1], r.pos[2]);
    o.rotation.set(r.rot[0], r.rot[1], r.rot[2]);
    o.scale.set(r.scl[0], r.scl[1], r.scl[2]);
    o.visible = r.vis !== false;
    if (r.color) u.qcolor = r.color; else delete u.qcolor;
    if (r.hs) u.qhs = q3Clone(r.hs); else delete u.qhs;
    if (r.bind) u.qbind = q3Clone(r.bind); else delete u.qbind;
    if (r.display) u.qdisplay = q3Clone(r.display); else if (r.kind === "ui") u.qdisplay = u.qdisplay || { type: "meter", label: "Level", min: -60, max: 0, value: -24, unit: "dB", decimals: 1, direction: "read" };
    if (r.fx) u.qfx = q3Clone(r.fx); else delete u.qfx;
    if (r.on) u.qon = q3Clone(r.on); else delete u.qon;
    if (r.lock) u.qlock = true; else delete u.qlock;
    if (r.flick) u.qflick = true; else delete u.qflick;
    if (r.mic) u.qmic = JSON.parse(JSON.stringify(r.mic)); else delete u.qmic;
    if (r.env != null) u.qenv = r.env; else delete u.qenv;
    if (r.bright != null) u.qbright = r.bright; else delete u.qbright;
    if (r.alpha != null) u.qalpha = r.alpha; else delete u.qalpha;
    if (r.light) u.qlight = q3Clone(r.light); else delete u.qlight;
    if (r.spot) u.qspot = q3Clone(r.spot); else delete u.qspot;
    if (r.mat) u.qmat = q3Clone(r.mat); else delete u.qmat;
    if (r.sw) u.qsw = r.sw; else delete u.qsw;
    if (r.dk) u.qdark = r.dk; else delete u.qdark;
    if (r.macro) u.qmacro = r.macro; else delete u.qmacro;
    // Upgrade older UI planes (1.6 x 0.9 m geometry) so scale 1 = 1280 x 720 mm
    if (u.qkind === "ui" && u.qdisplay && u.qdisplay.sizeV !== 3) {
      var stretched = !u.qdisplay.sizeV && Math.abs(Math.abs(o.scale.x / (o.scale.y || 1)) - 1) > .02;
      if (stretched) o.scale.set(1, 1, 1); else { o.scale.x *= 1.25; o.scale.y *= 1.25; }
      u.qdisplay.sizeV = 3;
    }
    // A knob set to "Set value" without a value can only work as a rotary
    if (u.qbind && u.qbind.mode === "set" && !String(u.qbind.value || "").trim() && u.qdisplay && ["knob", "fader-h", "fader-v"].indexOf(u.qdisplay.type) >= 0) u.qbind.mode = "rotary";
    if (u.qkind === "ui") q3UiLockAspect(o);
    delete u.qvis0;
    q3Look(o);
    if (u.qkind === "ui") q3UiLoadMedia(o);
  }
  // Give every node of an imported GLB a stable id: asset id + traversal index
  function q3AssignIds(assetId, scene) {
    var i = 0;
    scene.traverse(function (o) { o.userData.qid = assetId + ":" + (i++); q3.objs[o.userData.qid] = o; if (o.isSkinnedMesh) q3SkinFix(o); });
  }
  // Skinned meshes (people, robots): bounds computed with stale matrices are offset by the model position,
  // so the model gets culled and cannot be clicked. Refresh all matrices before computing them.
  function q3SkinFix(m) {
    m.frustumCulled = false;
    ["computeBoundingSphere", "computeBoundingBox"].forEach(function (fn) {
      var orig = m[fn];
      m[fn] = function () {
        var top = this; while (top.parent) top = top.parent;
        top.updateMatrixWorld(true);   // also refreshes bindMatrixInverse and the bones
        orig.call(this);
      };
    });
    m.boundingSphere = m.boundingBox = null;
  }
  // Make the live scene equal to a record list. Objects are never destroyed here, only detached, so Undo can re-attach them.
  function q3Apply(recs) {
    var seen = {};
    recs.forEach(function (r) {
      var o = q3.objs[r.id];
      if (!o) { o = q3Create(r.kind, r.id); if (!o) return; q3.objs[r.id] = o; }
      seen[r.id] = 1;
      q3Props(o, r);
      if (r.pid !== null) { var p = q3.objs[r.pid]; if (p && p !== o) p.add(o); }   // re-adding in record order restores sibling order
    });
    Object.keys(q3.objs).forEach(function (id) {
      var o = q3.objs[id];
      if (!seen[id] && o.parent) o.parent.remove(o);
    });
    var ghosts = [];
    q3.world.traverse(function (o) {
      var id = o.userData.qid;
      if (/^a\d+:/.test(id || "") && !o.userData.qhelper && q3.objs[id] !== o) ghosts.push(o);
    });
    ghosts.forEach(function (o) { if (o.parent) o.parent.remove(o); });
    q3ApplyLight(q3.world);   // children are attached now, so inherited materials can be resolved
    q3.world.traverse(function (o) { if (o.isSkinnedMesh) o.boundingSphere = o.boundingBox = null; });   // pose may have changed
  }
  function q3UniqueName(base) {
    var used = {}, n = 2, name = base;
    Object.keys(q3.objs).forEach(function (id) { var o = q3.objs[id]; if (q3Attached(o)) used[o.name] = 1; });
    while (used[name]) name = base + " " + (n++);
    return name;
  }
  function q3IsDescendant(o, anc) { for (; o; o = o.parent) if (o === anc) return true; return false; }
  // Move obj under newParent at child index idx, keeping its world transform
  function q3Reparent(obj, newParent, idx) {
    if (obj === q3.world || q3IsDescendant(newParent, obj)) return false;
    var cur = obj.parent, from;
    if (cur === newParent) {
      from = cur.children.indexOf(obj); cur.children.splice(from, 1);
      if (from < idx) idx--;
    } else {
      newParent.attach(obj);
      from = newParent.children.indexOf(obj); newParent.children.splice(from, 1);
    }
    newParent.children.splice(Math.max(0, Math.min(idx, newParent.children.length)), 0, obj);
    return true;
  }
  // History: snapshots of the record list
  function q3HistReset() { q3.h = [JSON.stringify(q3Records())]; q3.hi = 0; }
  function q3HistPush() {
    var s = JSON.stringify(q3Records());
    if (s === q3.h[q3.hi]) return false;
    q3.h.length = q3.hi + 1; q3.h.push(s);
    if (q3.h.length > 200) q3.h.shift();
    q3.hi = q3.h.length - 1;
    return true;
  }
  // </doc-model>

  // ---------- persistence (project file + IndexedDB autosave) ----------
  function q3B64(buf) {
    var b = new Uint8Array(buf), s = "", i;
    for (i = 0; i < b.length; i += 0x8000) s += String.fromCharCode.apply(null, b.subarray(i, i + 0x8000));
    return btoa(s);
  }
  function q3FromB64(str) {
    var bin = atob(str), n = bin.length, u = new Uint8Array(n), i;
    for (i = 0; i < n; i++) u[i] = bin.charCodeAt(i);
    return u.buffer;
  }
  function q3Idb() {
    return new Promise(function (res, rej) {
      var rq = indexedDB.open(Q3_DB, 1);
      rq.onupgradeneeded = function () { rq.result.createObjectStore("kv"); };
      rq.onsuccess = function () { res(rq.result); };
      rq.onerror = function () { rej(rq.error); };
    });
  }
  function q3IdbPut(key, val) {
    return q3Idb().then(function (db) {
      return new Promise(function (res, rej) {
        var tx = db.transaction("kv", "readwrite");
        tx.objectStore("kv").put(val, key);
        tx.oncomplete = function () { db.close(); res(); };
        tx.onerror = function () { db.close(); rej(tx.error); };
      });
    });
  }
  function q3IdbGet(key) {
    return q3Idb().then(function (db) {
      return new Promise(function (res, rej) {
        var rq = db.transaction("kv", "readonly").objectStore("kv").get(key);
        rq.onsuccess = function () { db.close(); res(rq.result); };
        rq.onerror = function () { db.close(); rej(rq.error); };
      });
    });
  }
  // Only assets that are still referenced by a record are stored
  function q3Snapshot(binary) {
    var used = {}, recs = q3Records(), assets = [];
    recs.forEach(function (r) { var m = /^(a\d+):/.exec(r.id); if (m) used[m[1]] = 1; });
    Object.keys(used).forEach(function (id) {
      var a = q3.assets[id];
      if (!a) return;
      var twin = !binary && assets.filter(function (x) { return q3.assets[x.id].buf === a.buf; })[0];
      assets.push(twin ? { id: id, name: a.name, same: twin.id } : { id: id, name: a.name, data: binary ? a.buf : q3B64(a.buf) });
    });
    return { format: Q3_FORMAT, version: 3, savedAt: new Date().toISOString(), seq: q3.seq, assets: assets, records: recs, macros: q3Clone(q3.macros || []), theme: q3.theme || "", gridStep: q3.gridStep, flick: q3Clone(q3FlickCfg()), startCam: q3Clone(q3StartCamCfg()), roomLight: q3Clone(q3RoomCfg()) };
  }
  function q3Autosave() {
    if (!q3) return Promise.resolve();
    clearTimeout(q3.saveT); q3.saveT = 0;
    var snap = q3Snapshot(true);
    var empty = !snap.assets.length && snap.records.length <= 1 && !snap.macros.length;
    return q3IdbPut("autosave", empty ? null : snap).catch(function () {});
  }
  function q3SaveFile() {
    if (!q3 || !q3.ready) return;
    var name = (q3.world.name || "scene").replace(/[^\w\-]+/g, "_");
    download(JSON.stringify(q3Snapshot(false)), name + ".qb3d.json");
    q3Status("Project saved: " + name + ".qb3d.json");
  }

  // ---------- helpers ----------
  function q3Status(msg, error) {
    var n = q3 && q3.ui.status;
    if (n) { n.textContent = msg; n.classList.toggle("qb3d-error", !!error); }
  }
  function q3Dispose(obj) {
    obj.traverse(function (o) {
      if (o.geometry) o.geometry.dispose();
      if (o.material) (Array.isArray(o.material) ? o.material : [o.material]).forEach(function (m) {
        if (!m) return;
        Object.keys(m).forEach(function (k) { if (m[k] && m[k].isTexture) m[k].dispose(); });
        m.dispose();
      });
    });
  }
  function q3Parse(buf) {
    return new Promise(function (res, rej) { new q3.mods.GLTFLoader().parse(buf.slice(0), "", res, rej); });
  }
  function q3Children(o) { return o.children.filter(function (c) { return c.userData && c.userData.qid; }); }
  function q3Count(o) {
    var n = 0;
    o.traverse(function (x) { if (x.isMesh && !(x.userData && x.userData.qhelper)) n++; });
    return n;
  }
  function q3HasContent() { return q3Children(q3.world).length > 0; }
  function q3WorldRadius() {
    var box = new q3.T.Box3().setFromObject(q3.world);
    return box.isEmpty() ? 0 : box.getBoundingSphere(new q3.T.Sphere()).radius;
  }

  // ---------- selection / tools ----------
  function q3SetTool(t) {
    q3.tool = t;
    if (q3.tc) { if (t !== "select") q3.tc.setMode(t); q3.tc.enabled = t !== "select" && !q3.run; }
    q3GizmoSync();
    q3ToolBtnSync();
  }
  // Toolbar highlight: the held Shift / Ctrl mode wins over the real tool until the key is released
  function q3ToolBtnSync() {
    var hold = (q3.modKey === "rotate" || q3.modKey === "scale") ? q3.modKey : q3.tool;
    Object.keys(q3.ui.toolBtns).forEach(function (k) { q3.ui.toolBtns[k].classList.toggle("on", k === hold); });
  }
  function q3GizmoSync() {
    if (!q3.tc) return;
    if (q3.sel && q3SelList().length < 2 && q3.tool !== "select" && !q3.run && !q3.place && !q3.tplPlace && !q3IsLocked(q3.sel)) q3.tc.attach(q3.sel); else q3.tc.detach();   // no gizmo while placing or running
  }
  function q3SetSpace(local) {
    q3.space = local ? "local" : "world";
    if (q3.tc) q3.tc.setSpace(q3.space);
    q3.ui.spaceBtn.textContent = local ? "Local" : "World";
  }
  // Grid spacing in meters drives the floor grid and move snap
  var Q3_GRID_STEPS = [500, 1000, 2000, 5000];   // mm
  function q3GridStep(v) { return Q3_GRID_STEPS.indexOf(Math.round(Number(v) * 1000)) >= 0 ? Number(v) : .5; }
  function q3BuildGrids() {
    var me = q3, T = me && me.T;
    if (!me || !me.scene || !T) return;
    var s = me.gridStep, axes = me.helpers[me.helpers.length - 1];
    (me.grids || []).forEach(function (g) { me.scene.remove(g); g.geometry.dispose(); g.material.dispose(); });
    var grid = new T.GridHelper(400, Math.round(400 / s), 0x365268, 0x2b4457); grid.position.y = -.015;
    me.scene.add(grid);
    me.grids = [grid];
    me.helpers = axes && axes.type === "AxesHelper" ? [grid, axes] : [grid];
    me.helpers.forEach(function (h) { h.visible = me.gridOn && !me.run; });
    q3ApplyTheme();
  }
  function q3SetGridStep(v) {
    q3.gridStep = q3GridStep(v);
    if (q3.ui.gridSel) q3.ui.gridSel.value = String(Math.round(q3.gridStep * 1000));
    q3BuildGrids();
    q3SetSnap(q3.snap);
  }
  // Drag to resize a side pane; double-click resets. Width is remembered per browser.
  function q3Splitter(body, pane, side) {
    var h = el("div", "qb3d-split " + side), name = "--q3" + side, store = "qb3d" + name;
    try { var w = Number(localStorage.getItem(store)); if (w) body.style.setProperty(name, w + "px"); } catch (e) {}
    h.onpointerdown = function (ev) {
      ev.preventDefault(); h.setPointerCapture(ev.pointerId);
      var x = ev.clientX, start = pane.getBoundingClientRect().width;
      h.onpointermove = function (m) {
        var w = start + (m.clientX - x) * (side === "l" ? 1 : -1);
        w = Math.round(Math.max(160, Math.min(body.clientWidth * .4, w)));
        body.style.setProperty(name, w + "px");
        try { localStorage.setItem(store, String(w)); } catch (e) {}
      };
      h.onpointerup = h.onpointercancel = function () { h.onpointermove = null; };
    };
    h.ondblclick = function () { body.style.removeProperty(name); try { localStorage.removeItem(store); } catch (e) {} };
    body.appendChild(h);
  }
  function q3SetSnap(on) {
    q3.snap = on;
    var T = q3.T;
    if (q3.tc) { q3.tc.setTranslationSnap(on ? q3.gridStep : null); q3.tc.setRotationSnap(on ? T.MathUtils.degToRad(15) : null); q3.tc.setScaleSnap(on ? .1 : null); }
    q3.ui.snapBtn.classList.toggle("on", on);
  }
  function q3SetPlace(on) {
    if (on && q3.run) q3SetRun(false);
    if (on) q3StopPlaceTpl(true);
    q3.place = on;
    q3.ui.viewport.classList.toggle("placing", on);
    q3GizmoSync();
    q3Status(on ? "Click on the model to place the hotspot (Esc to cancel)" : "Ready");
  }
  // ---------- multi-selection ----------
  // q3.sel is the primary object; q3.multi holds the whole set when two or more are selected (one outline each, no gizmo)
  function q3SelList() { return (q3.multi && q3.multi.length > 1 ? q3.multi : q3.sel ? [q3.sel] : []).filter(q3Attached); }
  function q3ClearOutlines() {
    if (q3.outline) { q3.scene.remove(q3.outline); q3.outline.geometry.dispose(); q3.outline.material.dispose(); q3.outline = null; }
    (q3.outlines || []).forEach(function (b) { q3.scene.remove(b); b.geometry.dispose(); b.material.dispose(); });
    q3.outlines = []; q3.multi = [];
  }
  function q3SelectMany(list) {
    var T = q3.T, l = [];
    list.forEach(function (o) { if (o && o !== q3.world && q3Attached(o) && l.indexOf(o) < 0) l.push(o); });
    if (l.length < 2) { q3Select(l[0] || null, false); return; }
    q3ClearOutlines();
    q3.sel = l[l.length - 1]; q3.multi = l;
    if (!q3.run) l.forEach(function (o) {
      var b = new T.BoxHelper(o, 0x43c5ff);
      b.material.depthTest = false; b.material.transparent = true; b.material.opacity = .8; b.renderOrder = 999;
      q3.scene.add(b); q3.outlines.push(b);
    });
    q3GizmoSync(); q3Refresh(false);
    q3Status(l.length + " objects selected. Properties changes apply to all of them.");
  }
  function q3SelToggle(o) {
    if (!o || o === q3.world) return;
    var l = q3SelList().filter(function (x) { return x !== q3.world; }), i = l.indexOf(o);
    if (i >= 0) l.splice(i, 1); else l.push(o);
    q3SelectMany(l);
  }
  // Ctrl+A: every object you can edit. Locked objects and the parts inside an imported model are left out.
  function q3SelectAll() {
    if (!q3 || !q3.ready || q3.run) return;
    var list = [], locked = 0;
    (function walk(o) {
      q3Children(o).forEach(function (c) {
        if (/^a\d+:(?!0$)\d+$/.test(c.userData.qid)) return;
        if (q3IsLocked(c)) { locked++; return; }
        list.push(c); walk(c);
      });
    })(q3.world);
    if (!list.length) { q3Status("Nothing to select" + (locked ? " (" + locked + " locked)" : ""), true); return; }
    q3SelectMany(list);
    if (list.length > 1) q3Status(list.length + " objects selected" + (locked ? " (" + locked + " locked skipped)" : "") + ". Properties changes apply to all of them.");
  }
  function q3ToggleLockSel() {
    var l = q3SelList().filter(function (x) { return x !== q3.world; });
    if (l.length < 2) { q3ToggleLock(); return; }
    var lockAll = !l.every(function (x) { return x.userData.qlock; });
    l.forEach(function (x) { if (lockAll) x.userData.qlock = true; else delete x.userData.qlock; });
    q3GizmoSync(); q3Commit(false);
    q3Status(l.length + " objects " + (lockAll ? "locked" : "unlocked"));
  }
  function q3Select(o, focus) {
    var T = q3.T, p;
    q3.sel = o && q3Attached(o) ? o : null;
    if (q3.sel) q3MicTalk(q3.sel);
    if (q3.tempEdit && q3.tempEdit !== q3.sel) q3.tempEdit = null;
    q3ClearOutlines();
    if (q3.sel && !q3.run) {
      q3.outline = new T.BoxHelper(q3.sel, 0x43c5ff);
      q3.outline.material.depthTest = false; q3.outline.material.transparent = true; q3.outline.material.opacity = .95; q3.outline.renderOrder = 999;
      q3.scene.add(q3.outline);
      for (p = q3.sel.parent; p; p = p.parent) if (p.userData && p.userData.qid) delete q3.collapsed[p.userData.qid];
      if (focus) {
        var box = new T.Box3().setFromObject(q3.sel);
        if (!box.isEmpty()) { q3.orbit.target.copy(box.getCenter(new T.Vector3())); q3.orbit.update(); }
      }
    }
    q3GizmoSync();
    q3Refresh(false);
  }
  function q3Frame(obj) {
    var T = q3.T, box = new T.Box3().setFromObject(obj || q3.world);
    if (box.isEmpty()) { q3.camera.position.set(5, 4, 6); q3.orbit.target.set(0, 0, 0); q3.orbit.update(); return; }
    var sphere = box.getBoundingSphere(new T.Sphere()), radius = Math.max(sphere.radius, .5);
    q3.orbit.target.copy(sphere.center);
    var fov = q3.camera.fov * Math.PI / 180, distance = radius / Math.sin(fov / 2) * 1.15;
    q3.camera.up.set(0, 1, 0);
    q3.camera.position.set(sphere.center.x + distance * .85, sphere.center.y + distance * 1.35, sphere.center.z + distance * .95);
    q3.camera.lookAt(sphere.center);
    q3.camera.near = Math.max(.05, radius / 1000); q3.camera.far = Math.max(1000, distance * 20); q3.camera.updateProjectionMatrix();
    q3.orbit.minDistance = Math.max(.01, radius * .008); q3.orbit.maxDistance = Math.max(150, radius * 80); q3.orbit.update();
  }

  // ---------- camera feel ----------
  // First visible surface under the pointer, else the floor, else the orbit distance
  function q3CamHit(ev) {
    var T = q3.T, hits = q3Ray(ev), i;
    for (i = 0; i < hits.length; i++) if (q3Visible(hits[i].object)) return hits[i].distance;
    var p = q3.ray.ray.intersectPlane(new T.Plane(new T.Vector3(0, 1, 0), 0), new T.Vector3());
    return p ? p.distanceTo(q3.camera.position) : q3.camera.position.distanceTo(q3.orbit.target);
  }
  // Put the orbit pivot at the given depth straight ahead, so the view does not jump
  function q3SetPivot(depth) {
    var fwd = q3.camera.getWorldDirection(new q3.T.Vector3());
    q3.orbit.target.copy(q3.camera.position).addScaledVector(fwd, Math.max(.6, Math.min(60, depth)));
  }
  // Wheel zoom toward the pointer. It moves camera and pivot together, so it never stalls near the pivot.
  function q3Wheel(ev) {
    var me = q3;
    if (!me || !me.ready || me.walk || !me.orbit.enabled || ev.target !== me.renderer.domElement) return;
    ev.preventDefault(); ev.stopPropagation(); q3CtxClose();
    var t0 = Date.now(), d = ev.deltaY * (ev.deltaMode === 1 ? 33 : 1) * (ev.ctrlKey ? 8 : 1);   // ctrlKey = trackpad pinch
    d = Math.max(-300, Math.min(300, d));
    if (!d) return;
    var dist = Math.max(.6, Math.min(60, q3CamHit(ev))), dir = me.ray.ray.direction.clone();
    var step = Math.max(.08, dist * (1 - Math.exp(-Math.abs(d) * .0018))) * (d < 0 ? 1 : -1);
    if (step < 0 && me.camera.position.length() > 300) return;
    var cos = dir.dot(me.camera.getWorldDirection(new me.T.Vector3()));
    me.camera.position.addScaledVector(dir, step);
    q3SetPivot((dist - step) * cos);
    me.orbit.update();
    if (me.rec) q3RecordCamera(t0);
  }

  // ---------- ceiling mic talker tracking ----------
  // The mic object that owns o (itself or a parent), or null
  function q3MicOf(o) {
    for (; o && o !== q3.world; o = o.parent) if (o.userData.qmic || /ceil(ing)?[ _-]*mic|celling[ _-]*mic|MXA9|TCC ?2/i.test(o.name || "")) return o;
    return null;
  }
  // Talker positions in mic coordinates (m): x, y on the ceiling plane, z = distance below the mic
  function q3MicTalkers(cfg, data, origin, now, yaw, people) {
    var originY = origin.y, down = Math.max(.1, originY - cfg.talker);
    if (cfg.type === "demo") {
      if (!people || !people.length) return [];   // silent until someone is clicked
      var d = people[0].clone().sub(origin).applyAxisAngle(new q3.T.Vector3(0, 1, 0), -yaw);
      return [{ id: 1, x: cfg.mirror ? -d.x : d.x, y: -d.z, z: -d.y }];
    }
    if (!data) return [];
    if (cfg.type === "shure") return Array.isArray(data.talkers) ? data.talkers : [];
    // TCC2 reports angles only: elevation is measured from the ceiling plane, distance comes from the assumed head height
    if (data.az == null || data.el == null || (data.peak != null && data.peak < cfg.gate)) return [];
    var az = data.az * Math.PI / 180, el = Math.max(1, data.el) * Math.PI / 180;
    var r = Math.min(8, down / Math.tan(el));
    return [{ id: 1, x: r * Math.cos(az), y: r * Math.sin(az), z: down }];
  }
  function q3MicVisual(color) {
    var T = q3.T, g = new T.Group(), parts = [];
    function glow(geo, opacity) {
      var m = new T.Mesh(geo, new T.MeshBasicMaterial({ color: color, transparent: true, opacity: opacity, blending: T.AdditiveBlending, depthWrite: false, side: T.DoubleSide }));
      parts.push(m); return m;
    }
    var beam = glow(new T.CylinderGeometry(.02, .22, 1, 24, 1, true), .28);
    var head = glow(new T.SphereGeometry(.11, 20, 14), .8);
    var rings = [0, 1, 2].map(function () { var r = glow(new T.TorusGeometry(.2, .008, 8, 48), .6); r.rotation.x = Math.PI / 2; return r; });   // voice ripples
    var dots = [0, 1, 2, 3, 4].map(function () { return glow(new T.SphereGeometry(.035, 10, 8), .9); });   // sound travelling to the mic
    var halo = glow(new T.TorusGeometry(.42, .015, 8, 64), .7); halo.rotation.x = Math.PI / 2;   // mic is listening
    var cv = document.createElement("canvas"); cv.width = 512; cv.height = 64;
    var label = new T.Sprite(new T.SpriteMaterial({ map: new T.CanvasTexture(cv), depthTest: false }));
    label.scale.set(1.2, .15, 1); parts.push(label);
    parts.forEach(function (m) { m.raycast = function () { }; g.add(m); });   // never pickable
    g.visible = false; q3.scene.add(g);
    return { g: g, parts: parts, beam: beam, head: head, rings: rings, dots: dots, halo: halo, label: label, cv: cv, text: "", target: new T.Vector3() };
  }
  function q3MicDrop(v) {
    q3.scene.remove(v.g);
    v.label.material.map.dispose();
    v.parts.forEach(function (m) { if (m !== v.label) m.geometry.dispose(); m.material.dispose(); });
  }
  function q3MicTick() {
    var me = q3, T = me.T, now = performance.now();
    if (!me.mics) me.mics = new Map();
    if (!me.micScan || now - me.micScan > 500) {
      me.micScan = now;
      var found = new Set();
      me.world.traverse(function (o) { var c = o.userData.qmic; if (c && c.type) found.add(o); });
      found.forEach(function (o) { if (!me.mics.has(o)) me.mics.set(o, { vis: [], data: null, next: 0, busy: false }); });
      me.mics.forEach(function (st, o) { if (!found.has(o)) { st.vis.forEach(q3MicDrop); me.mics.delete(o); } });
    }
    // Demo: the talking person's head is picked up by the nearest demo mic
    var talk = me.talk && now < me.talk.until && q3Attached(me.talk.obj) && q3Visible(me.talk.obj) ? me.talk : null, picker = null, head = null;
    me.mics.forEach(function (st) { st.people = []; });
    if (talk) {
      var box = new T.Box3().setFromObject(talk.obj), bd = 1e9;
      if (!box.isEmpty()) { head = box.getCenter(new T.Vector3()); head.y = box.max.y - .12; }
      if (head) me.mics.forEach(function (st, o) {
        var m = o.getWorldPosition(new T.Vector3()), dist = Math.hypot(m.x - head.x, m.z - head.z);
        if (o.userData.qmic.type === "demo" && q3Visible(o) && dist < bd) { bd = dist; picker = st; }
      });
      if (picker) picker.people.push(head);
    }
    me.mics.forEach(function (st, o) {
      var cfg = o.userData.qmic;
      if (!cfg || !cfg.type) return;
      if (cfg.type !== "demo" && cfg.ip && !st.busy && now > st.next) {
        st.busy = true; st.next = now + 250;
        fetch("api/mic?type=" + cfg.type + "&ip=" + encodeURIComponent(cfg.ip), { credentials: "same-origin", cache: "no-store" })
          .then(function (r) { if (!r.ok) throw new Error("HTTP " + r.status); return r.json(); })
          .then(function (d) { st.data = d; st.msg = d.status; })
          .catch(function (e) { st.data = null; st.msg = "Core: " + e.message; st.next = performance.now() + 3000; })
          .then(function () { st.busy = false; });
      }
      var origin = o.getWorldPosition(new T.Vector3()); origin.y -= .04;
      var yaw = new T.Euler().setFromQuaternion(o.getWorldQuaternion(new T.Quaternion()), "YXZ").y + (cfg.rot || 0) * Math.PI / 180;
      var list = q3Visible(o) ? q3MicTalkers(cfg, st.data, origin, now, yaw, st.people) : [];
      while (st.vis.length < list.length) st.vis.push(q3MicVisual(cfg.color || "#35d0ff"));
      st.vis.forEach(function (v, i) {
        var t = list[i];
        if (!t) { v.g.visible = false; return; }
        // Device axes: X to the right, Y forward (-Z here), Z down
        v.target.set(cfg.mirror ? -t.x : t.x, -t.z, -t.y).applyAxisAngle(new T.Vector3(0, 1, 0), yaw).add(origin);
        if (!v.g.visible) v.head.position.copy(v.target); else v.head.position.lerp(v.target, .25);
        v.g.visible = true;
        // The beam reaches out from the mic, then flickers with the voice level
        var demo = cfg.type === "demo", grow = demo && talk ? Math.min(1, (now - talk.from) / 500) : 1;
        var voice = Math.abs(Math.sin(now / 90) * Math.sin(now / 230));
        v.beam.material.opacity = .2 + .22 * voice;
        v.head.scale.setScalar(1 + .5 * voice);
        v.head.visible = v.label.visible = grow >= 1;
        var dir = v.head.position.clone().sub(origin).multiplyScalar(grow), len = dir.length() || .001;
        v.beam.position.copy(origin).addScaledVector(dir, .5);
        v.beam.scale.set(1, len, 1);
        v.beam.quaternion.setFromUnitVectors(new T.Vector3(0, -1, 0), dir.normalize());
        v.label.position.copy(v.head.position); v.label.position.y += .28;
        var captured = grow >= 1;
        v.rings.forEach(function (r, k) {
          var f = (now / 900 + k / 3) % 1;
          r.visible = captured; r.position.copy(v.head.position); r.scale.setScalar(.5 + 2.2 * f); r.material.opacity = .7 * (1 - f);
        });
        v.dots.forEach(function (d, k) {
          var f = (now / 700 + k / v.dots.length) % 1;
          d.visible = captured; d.position.copy(v.head.position).lerp(origin, f);
        });
        v.halo.position.copy(origin); v.halo.scale.setScalar(1 + .25 * voice);
        var text = "X " + t.x.toFixed(2) + "  Y " + t.y.toFixed(2) + "  Z " + t.z.toFixed(2) + " m";
        if (text !== v.text) {
          v.text = text;
          var c = v.cv.getContext("2d");
          c.clearRect(0, 0, 512, 64); c.fillStyle = "rgba(8,20,30,.8)"; c.fillRect(0, 0, 512, 64);
          c.fillStyle = "#fff"; c.font = "32px sans-serif"; c.textAlign = "center"; c.textBaseline = "middle"; c.fillText(text, 256, 33);
          v.label.material.map.needsUpdate = true;
        }
      });
      if (me.micStatus && me.micStatus.mic === o) me.micStatus.el.textContent = cfg.type === "demo" ? "Demo: click a character to make it talk" : !cfg.ip ? "Enter the mic IP address." : "Status: " + (st.msg || "connecting") + (list.length ? "" : " (no talker)");
    });
  }

  // Demo: make a person talk for 8 s
  function q3MicTalk(o) {
    for (; o && o !== q3.world; o = o.parent) if (/^(person|robot|fox|flamingo)\b/i.test(o.name || "")) {
      var now = performance.now();
      q3.talk = { obj: o, from: now, until: now + 8000 };
      return;
    }
  }

  // ---------- commands ----------
  function q3Commit(soft) {
    if (!q3) return;
    if (q3.mirror) q3MirrorApply();   // spread the last edit to the whole selection before the undo step is stored
    var changed = q3HistPush();
    q3Refresh(soft);
    if (changed && q3.ui.macroPanel && !q3.ui.macroPanel.hidden && !q3.ui.macroPanel.contains(document.activeElement)) q3MacroRender();
    if (changed) { clearTimeout(q3.saveT); q3.saveT = setTimeout(q3Autosave, 900); }
  }
  function q3Step(d) {
    var i = q3.hi + d;
    if (i < 0 || i >= q3.h.length) return;
    q3.hi = i;
    q3Apply(JSON.parse(q3.h[i]));
    q3Select(q3.sel, false);
    clearTimeout(q3.saveT); q3.saveT = setTimeout(q3Autosave, 900);
    q3Status(d < 0 ? "Undo" : "Redo");
  }
  function q3DeleteSel() {
    var many = q3SelList().filter(function (x) { return x !== q3.world; });
    if (many.length > 1) {
      var del = many.filter(function (x) { return !q3HasLockedDeep(x); });
      if (!del.length) { q3Status("The selected objects are locked.", true); return; }
      if (!confirm("Delete " + del.length + " objects? (Ctrl+Z undoes it)")) return;
      del.forEach(function (x) { if (x.parent) x.parent.remove(x); });
      q3Select(null, false); q3Commit(false);
      q3Status("Deleted " + del.length + " objects" + (del.length < many.length ? " (" + (many.length - del.length) + " locked skipped)" : "") + " (Ctrl+Z to undo)");
      return;
    }
    var o = q3.sel;
    if (!o || o === q3.world) return;
    if (q3HasLockedDeep(o)) { q3LockedMsg(o); return; }
    o.parent.remove(o);
    q3.sel = null;
    q3Select(null, false);
    q3Commit(false);
    q3Status("Deleted " + (o.name || "object") + " (Ctrl+Z to undo)");
  }
  function q3AddObject(kind, displayType) {
    if (!q3 || !q3.ready) return;
    if (kind === "hotspot") { q3SetPlace(true); return; }
    var sel = q3.sel, T = q3.T, container = sel && (sel === q3.world || (!sel.isMesh && sel.userData.qkind !== "hotspot"));
    var parent = container ? sel : (sel && sel.parent ? q3Owner(sel.parent) : q3.world) || q3.world;
    var o = q3Create(kind, q3NewId("n")), rad = q3WorldRadius(), s = rad > 0 ? Math.max(.05, rad * .15) : 1;
    if (!o) return;
    o.name = q3UniqueName(kind === "ui" ? (displayType || "UI").charAt(0).toUpperCase() + (displayType || "UI").slice(1) : kind.charAt(0).toUpperCase() + kind.slice(1));
    if (kind === "ui") {
      var defaults = { button: { type: "button", label: "Button", text: "Press", direction: "write", backgroundAuto: true },
        image: { type: "image", label: "Image", src: "", direction: "read", backgroundAuto: true }, camera: { type: "camera", label: "Camera", source: "", direction: "read", backgroundAuto: true },
        icon: { type: "icon", label: "Icon", glyph: "●", direction: "both", backgroundAuto: true }, meter: { type: "meter", label: "Level", min: 0, max: 100, value: 0, unit: "%", decimals: 0, direction: "read", backgroundAuto: true },
        knob: { type: "knob", label: "Gain", min: 0, max: 100, value: 0, unit: "%", decimals: 1, direction: "both", backgroundAuto: true },
        "fader-h": { type: "fader-h", label: "Level", min: 0, max: 100, value: 0, unit: "%", decimals: 0, direction: "both", backgroundAuto: true, backgroundOpacity: 100, contentOpacity: 100, strokeOpacity: 100 },
        "fader-v": { type: "fader-v", label: "Level", min: 0, max: 100, value: 0, unit: "%", decimals: 0, direction: "both", backgroundAuto: true, backgroundOpacity: 100, contentOpacity: 100, strokeOpacity: 100 },
        "meter-v": { type: "meter", orient: "v", label: "Level", min: -60, max: 12, value: -60, unit: "dB", decimals: 1, direction: "read", backgroundAuto: true },
        peq: { type: "peq", label: "PEQ", source: "", direction: "read", backgroundAuto: true },
        geq: { type: "geq", label: "GEQ", source: "", direction: "read", backgroundAuto: true },
        rta: { type: "rta", label: "RTA", source: "", direction: "read", backgroundAuto: true },
        text: { type: "text", label: "Text", textValue: "Text", direction: "read", backgroundAuto: true }, status: { type: "status", label: "Status", direction: "read", backgroundAuto: true } };
      o.userData.qdisplay = q3Clone(defaults[displayType] || defaults.meter);
      o.userData.qdisplay.contentHAlign = "center"; o.userData.qdisplay.contentVAlign = "center";
      o.userData.qdisplay.valueHAlign = "center"; o.userData.qdisplay.valueVAlign = "center";
      o.userData.qdisplay.aspectLock = (displayType === "camera" || displayType === "icon");
      q3UiDraw(o);
      o.userData.qdisplay.sizeV = 3;
      o.scale.set(1, 1, 1);   // 1280 x 720 mm
    }
    q3.objs[o.userData.qid] = o;
    if (kind !== "group" && kind !== "ui") o.scale.set(s, s, s);
    if (kind === "plane") o.rotation.x = -Math.PI / 2;
    parent.add(o);
    if (parent === q3.world) o.position.set(q3.orbit.target.x, kind === "plane" ? .01 : s / 2, q3.orbit.target.z);
    var sp = q3.spawn;
    if (sp) {   // rest the new object on the last clicked surface
      var half = kind === "plane" ? .01 : kind === "group" ? 0 : kind === "ui" ? .4 : s / 2;
      parent.updateWorldMatrix(true, false);
      o.position.copy(parent.worldToLocal(sp.point.clone().addScaledVector(sp.normal, half)));
    }
    q3Select(o, false);
    q3Commit(false);
  }
  // Duplicate the selection with its children. Only primitives, groups and hotspots are supported:
  // parts of an imported GLB are not stored in the project file as separate objects.
  // Per-object environment intensity: undefined = Auto (scene default); the nearest ancestor value wins
  // Objects set to "Always visible" or "Show only when dark" keep this share of the environment light while the room is dark,
  // so they keep their own color, texture and shading instead of turning into flat self-lit shapes.
  var Q3_DARK_ENV = .6;
  function q3DarkPolicyOf(m) {
    var p = m, w = q3 && q3.world;
    while (p && p !== w) { var v = p.userData && p.userData.qdark; if (v) return v; p = p.parent; }
    return "";
  }
  function q3EnvRoomFor(m, room) {
    var pol = q3DarkPolicyOf(m);
    if (pol === "always") return Math.max(room, Q3_DARK_ENV);   // shading; color is topped up in q3DarkTick
    if (room >= Q3_DARK_ENV) return room;
    if (pol === "only") return Q3_DARK_ENV;
    // Own Env. intensity stays readable in a dim room, dark below "Dark below"
    for (var p = m; p; p = p.parent) if (p.userData && p.userData.qenv != null) {
      var lit = q3.amb == null ? 1 : q3.amb;
      return Math.max(room, lit * Q3_DARK_ENV);
    }
    return room;
  }
  function q3ApplyEnv(root) {
    var me = q3; if (!me || !me.world) return;
    var room = me.roomNow == null ? 1 : me.roomNow;
    (root || me.world).traverse(function (c) {
      if (!c.isMesh || !c.material) return;
      var v, p = c;
      while (p) { if (p.userData && p.userData.qenv != null) { v = p.userData.qenv; break; } p = p.parent; }
      if (v != null && !c.userData.qown && !c.userData.qhelper) {   // clone once: materials can be shared between meshes
        c.material = Array.isArray(c.material) ? c.material.map(function (m) { return m.clone(); }) : c.material.clone();
        c.userData.qown = true;
      }
      [].concat(c.material).forEach(function (m) {
        if (!m || !("envMapIntensity" in m)) return;
        if (!m.userData.qEnv0) m.userData.qEnv0 = { map: m.envMap, i: m.envMapIntensity };
        // qenv is a per-object multiplier, not an independent light source.
        // Explicit GLB/material environment maps must follow the room dimmer too.
        m.userData.qEnvScale = v == null ? m.userData.qEnv0.i : v;
        // Explicitly attach the scene environment when the material has no own map.
        // This avoids relying on renderer-version-specific scene.environmentIntensity behavior.
        m.envMap = m.userData.qEnv0.map || me.scene.environment;
        if (m.envMap) m.envMapIntensity = m.userData.qEnvScale * q3EnvRoomFor(c, room);
        else m.envMapIntensity = m.userData.qEnv0.i;
        m.needsUpdate = true;
      });
    });
    if (!root || root === me.world) me.envRoomApplied = room;
  }
  function q3UpdateEnvRoom() {
    var me = q3;
    if (!me || !me.world) return;
    var room = me.roomNow == null ? 1 : me.roomNow, lit = me.amb == null ? 1 : me.amb;
    if (me.envRoomApplied != null && Math.abs(room - me.envRoomApplied) < .002 && Math.abs(lit - (me.envLitApplied || 0)) < .002) return;
    me.envRoomApplied = room; me.envLitApplied = lit;
    me.world.traverse(function (c) {
      if (!c.isMesh || !c.material) return;
      [].concat(c.material).forEach(function (m) {
        if (!m || !m.userData || !m.userData.qEnv0 || !m.envMap) return;
        var scale = m.userData.qEnvScale == null ? m.userData.qEnv0.i : m.userData.qEnvScale;
        m.envMapIntensity = scale * q3EnvRoomFor(c, room);
      });
    });
  }
  // ---------- image textures, spotlights and room lighting ----------
  var q3TexOrig = new WeakMap();   // material -> its own map before an image texture was applied
  function q3Texture(mat) {
    var me = q3, rep = mat.repeat || [1, 1], key = mat.map + "|" + rep[0] + "|" + rep[1];
    me.texCache = me.texCache || {}; me.texFail = me.texFail || {};
    if (me.texFail[mat.map]) return null;   // known missing file: do not request it again
    if (!me.texCache[key]) {
      var t = new me.T.TextureLoader().load(mat.map, undefined, undefined, function () {
        delete me.texCache[key];
        if (me.texFail[mat.map]) return;
        me.texFail[mat.map] = true;   // report once per file, then show the object with its own look
        q3Status("Texture file not found: " + mat.map + " (shown without it). Pick another image in the object's Material, or clear it.", true);
        setTimeout(function () { if (q3 === me) q3ApplyLight(); }, 0);
      });
      t.colorSpace = me.T.SRGBColorSpace; t.wrapS = t.wrapT = me.T.RepeatWrapping;
      t.repeat.set(rep[0], rep[1]); t.anisotropy = me.renderer.capabilities.getMaxAnisotropy();
      me.texCache[key] = t;
    }
    return me.texCache[key];
  }
  function q3SpotDefaults() { return { on: true, color: "#fff2dd", power: 60, angle: 30, penumbra: .5, range: 8, tilt: 0, pan: 0, shadow: true }; }
  function q3SyncSpot(o) {
    var me = q3, u = o.userData, c = u.qspot, L = u.qspotL;
    me.spots = me.spots || {};
    if (!c) {
      if (L) { o.remove(L); if (L.target) o.remove(L.target); L.dispose(); delete u.qspotL; }
      if (o.isMesh && o.material && o.material.emissive) o.material.emissive.setRGB(0, 0, 0);
      delete me.spots[u.qid]; return;
    }
    var point = c.type === "point", amb = c.type === "all";
    if (L && (!!L.isPointLight !== point || !!L.isAmbientLight !== amb)) { o.remove(L); if (L.target) o.remove(L.target); L.dispose(); L = null; }
    if (amb) {   // invisible light that fills the whole scene
      if (!L) { L = u.qspotL = new me.T.AmbientLight(); L.userData.qhelper = true; L.intensity = c.on ? c.power : 0; o.add(L); }
      L.color.set(c.color); me.spots[u.qid] = o; return;
    }
    if (!L && point) {
      L = u.qspotL = new me.T.PointLight();
      L.userData.qhelper = true; L.intensity = c.on ? c.power : 0;
      o.add(L);
    }
    if (!L) {
      L = u.qspotL = new me.T.SpotLight();
      L.userData.qhelper = L.target.userData.qhelper = true;
      L.shadow.mapSize.set(1024, 1024); L.shadow.bias = -.0005; L.shadow.normalBias = .02; L.shadow.camera.near = .1;
      L.intensity = c.on ? c.power : 0;
      o.add(L); o.add(L.target);
    }
    L.color.set(c.color); L.distance = c.range; L.decay = 2;
    if (point) { me.spots[u.qid] = o; me.shadowFrame = 0; return; }
    L.penumbra = c.penumbra;
    L.angle = me.T.MathUtils.degToRad(c.angle);
    L.target.position.set(0, -1, 0).applyEuler(new me.T.Euler(me.T.MathUtils.degToRad(c.tilt), me.T.MathUtils.degToRad(c.pan), 0, "YXZ"));
    me.spots[u.qid] = o;
    me.shadowFrame = 0;
  }
  // ---------- how an object behaves when the room is dark ----------
  // u.qdark: "" follow the room light | "always" visible with its own look (environment light) | "hide" hidden when dark | "only" shown only when dark.
  // Dark = room brightness below Room Lighting > Dark below. Hidden meshes move to layer 1: not drawn, not picked, no shadow.
  function q3DarkRestoreMat(mt, q0) {
    if (!mt || !mt.userData || !mt.userData.qdarkOn) return;
    mt.userData.qdarkOn = false;
    if (q0 && mt.emissive) { mt.emissive.setHex(q0.e); mt.emissiveIntensity = q0.ei; }
    if (mt.userData.qdarkEm) { mt.emissiveMap = mt.userData.qdarkEm0 || null; delete mt.userData.qdarkEm; delete mt.userData.qdarkEm0; mt.needsUpdate = true; }
  }
  function q3SyncDark(o) {
    var me = q3, u = o.userData; me.darkNodes = me.darkNodes || {};
    if (u.qdark) {
      if (me.darkNodes[u.qid] === o && u.qdarkMode === u.qdark) return;   // unchanged: q3Look runs often
      me.darkNodes[u.qid] = o; u.qdarkMode = u.qdark; delete u.qdarkShow; u.qdarkMeshes = null; q3ApplyEnv(o); return;
    }
    if (!me.darkNodes[u.qid]) return;
    delete me.darkNodes[u.qid]; delete u.qdarkMode; delete u.qdarkShow; u.qdarkMeshes = null;
    o.traverse(function (m) { if (m.isMesh) m.layers.set(0); });
    q3ApplyLight(o);   // gives the emissive values back
    q3ApplyEnv(o);
  }
  function q3DarkTick() {
    var me = q3, ids = Object.keys(me.darkNodes || {});
    if (!ids.length && !me.darkLayerActive) return;
    var r = q3RoomCfg(), now = me.lit == null ? 1 : me.lit;
    me.isDark = me.isDark ? now < r.thr + .03 : now < r.thr - .03;   // small hysteresis against flicker
    var dk = Math.max(0, Math.min(1, 1 - (me.amb == null ? 1 : me.amb))), gate = me.run || me.previewDark;
    var active = false;
    // Resolve the nearest In the Dark setting for each mesh. This avoids parent/child
    // settings fighting each other and also covers imported models with nested nodes.
    me.world.traverse(function (m) {
      if (!m.isMesh) return;
      var policy = "", p = m;
      while (p && p !== me.world && !policy) {
        policy = p.userData && p.userData.qdark || "";
        p = p.parent;
      }
      if (policy) {
        active = true;
        var show = !gate || (policy === "hide" ? !me.isDark : policy === "only" ? me.isDark : true);
        var layer = show ? 0 : 1;
        if (m.userData.qdarkLayerState !== layer) { m.layers.set(layer); m.userData.qdarkLayerState = layer; }
      } else if (m.userData.qdarkLayerState != null) {
        m.layers.set(0); delete m.userData.qdarkLayerState;
      }
      if (!m.userData.qdarkOn && policy !== "always") return;
      if (m.userData.qhelper || m.userData.qkind === "ui" || m.userData.qkind === "hotspot") {
        [].concat(m.material || []).forEach(function (mt) { q3DarkRestoreMat(mt, mt && mt.userData && mt.userData.q0); });
        return;
      }
      if (m.userData.qliveOrig) return;   // live Q-SYS glow owns this material
      if (policy !== "always") {
        [].concat(m.material || []).forEach(function (mt) { q3DarkRestoreMat(mt, mt && mt.userData && mt.userData.q0); });
        return;
      }
      var l = q3LightOf(m);
      if (l && l.glowI >= 1) return;   // only a strong user Glow replaces this
      [].concat(m.material || []).forEach(function (mt) {
        var q0 = mt && mt.userData && mt.userData.q0;
        if (!q0 || !mt.emissive || !mt.color) return;
        if (dk > .01) {
          mt.userData.qdarkOn = true;
          mt.emissive.copy(mt.color); mt.emissiveIntensity = dk * .5;
          if (mt.map && mt.emissiveMap !== mt.map) {
            if (!mt.userData.qdarkEm) { mt.userData.qdarkEm = true; mt.userData.qdarkEm0 = mt.emissiveMap || null; }
            mt.emissiveMap = mt.map; mt.needsUpdate = true;
          }
        } else if (mt.userData.qdarkOn) {
          q3DarkRestoreMat(mt, q0);
          if (l && l.glowI > 0) { mt.emissive.set(l.glow || "#ffffff"); mt.emissiveIntensity = l.glowI; }
        }
      });
    });
    me.darkLayerActive = active;
  }
  // UI parts (buttons, faders, labels ...) are unlit, so they used to stay bright in a dark room. They now follow the room like any
  // other object (dimmed with the room brightness) unless Lights off is set: Always visible keeps them readable, Hide / Show only when dark use their own rule.
  function q3UiDimRefresh() {
    var me = q3, list = [];
    if (!me || !me.world) return;
    me.world.traverse(function (m) {
      if (!m.isMesh || !m.material || m.userData.qhelper) return;
      var ui = false, policy = "", p = m;
      while (p && p !== me.world) {
        if (p.userData && p.userData.qkind === "ui") ui = true;
        if (!policy && p.userData && p.userData.qdark) policy = p.userData.qdark;
        p = p.parent;
      }
      if (ui) list.push({ m: m, follow: !policy });
    });
    me.uiDim = list;
  }
  // 0..1: how much spot / point lights reach this mesh (range and cone only, no shadows)
  function q3LampReach(m) {
    var T = q3.T, pos = m.getWorldPosition(new T.Vector3()), best = 0;
    q3Lights().forEach(function (o) {
      var c = o.userData.qspot, L = o.userData.qspotL;
      if (c.type === "all" || !L || !(L.intensity > 0)) return;
      var from = L.getWorldPosition(new T.Vector3()), to = pos.clone().sub(from), dist = to.length();
      if (c.range > 0 && dist > c.range * 1.5) return;
      if (L.isSpotLight) {
        var dir = L.target.getWorldPosition(new T.Vector3()).sub(from).normalize();
        if (dist > 0 && dir.angleTo(to) > L.angle * 1.2) return;
      }
      best = Math.max(best, Math.min(1, L.intensity / c.power));
    });
    return best;
  }
  function q3UiDimTick() {
    var me = q3, f = me.amb == null ? 1 : me.amb;
    (me.uiDim || []).forEach(function (e) {
      var bright = 1, alpha = 1, live = null;
      for (var p = e.m; p && p !== me.world; p = p.parent) {
        var d = p.userData;
        if (d.qbright != null && bright === 1) bright = d.qbright;
        if (d.qalpha != null && alpha === 1) alpha = d.qalpha;
        if (!live && d.qlive) live = p;
      }
      var k = (e.follow ? (f < 1 ? Math.max(f, q3LampReach(e.m)) : 1) : 1) * bright;
      [].concat(e.m.material).forEach(function (mt) {
        if (!mt || !mt.color) return;
        var u = mt.userData, plain = Math.abs(k - 1) < .001 && alpha === 1;
        if (plain && !u.qUiDim) return;
        // Rebuild from white so a cloned material can never stay black
        mt.color.setRGB(1, 1, 1);
        if (live && e.m.userData.qliveOrig) mt.color.lerp(new me.T.Color(q3ActiveColor(live)), .55);
        mt.color.multiplyScalar(k);
        mt.opacity = alpha;
        u.qUiDim = !plain;   // boolean survives material.clone()
      });
    });
  }
  // Active-state glow follows the room light too (except "Always visible")
  function q3LiveDimTick() {
    var me = q3, f = me.amb == null ? 1 : me.amb;
    Object.keys(me.liveNodes || {}).forEach(function (id) {
      var o = me.liveNodes[id];
      if (!o.userData.qlive) return;
      var k = q3DarkPolicyOf(o) === "always" ? 1 : f, breath = o.userData.qon && o.userData.qon.style === "breath";
      q3FxMeshes(o).forEach(function (mesh) {
        (mesh.userData.qliveClones || []).forEach(function (m) {
          // breath resets the intensity every frame, solid does not
          if (m.emissive) m.emissiveIntensity = breath ? m.emissiveIntensity * k : .9 * k;
        });
      });
    });
  }
  function q3RoomCfg() { if (!q3.roomLight) q3.roomLight = q3RoomNorm(null); return q3.roomLight; }
  function q3RoomNorm(r) {
    r = r || {};
    function n(v, d, max) { v = parseFloat(v); return isFinite(v) ? Math.max(0, Math.min(max || 1, v)) : d; }   // 1 = 100 % (default); Brightness may go up to 150 %
    return { level: n(r.level, 1, 1.5), dark: n(r.dark, .15), thr: n(r.thr, .3), comp: String(r.comp || ""), ctl: String(r.ctl || "") };
  }
  // 0..1 light level from a Q-SYS control state (faders dim, toggles switch)
  function q3LightLevel(b, st) {
    if (b && b.mode === "set") return q3LiveOn(b, st) ? 1 : 0;
    var v = typeof st.Position === "number" ? st.Position : st.Bool != null ? (st.Bool ? 1 : 0) : Number(st.Value);
    return isFinite(v) ? Math.max(0, Math.min(1, v)) : 0;
  }
  // Fade factor (0..1) of an All light, from its current ambient intensity, so the room fades together with it
  function q3AllFade(a, target) {
    var L = a.userData.qspotL, p = a.userData.qspot.power;
    return p > 0 && L ? Math.max(0, Math.min(1, L.intensity / p)) : target;
  }
  // Light level 0..1 right now. Run: a switch click wins, then the Core, then the Start setting. Editor: the light's own On flag.
  function q3RunLevel(o) {
    var me = q3, u = o.userData, c = u.qspot;
    if (!me.run) return c.on ? 1 : 0;
    if (u.qrunOn != null) return u.qrunOn ? 1 : 0;
    if (u.qbind && u.qspotLv != null) return u.qspotLv;
    return me.startLightOff ? 0 : (c.on ? 1 : 0);
  }
  function q3LightTick() {
    var me = q3, r = q3RoomCfg(), now = performance.now(), k = Math.min(1, (now - (me.lightT || now)) / 120);
    me.lightT = now;
    var goal = me.previewDark && !me.run ? r.dark : me.run && me.roomPos != null ? r.dark + (r.level - r.dark) * me.roomPos : me.run && me.startLightOff ? 0 : r.level;
    // An "All light" that is on brings the room up to the Room Lighting Brightness (it fades with the light); a Core-driven room level or Preview dark is left alone
    if (!(me.previewDark && !me.run) && !(me.run && me.roomPos != null)) {
      var allLv = 0;
      Object.keys(me.spots || {}).forEach(function (id) {
        var a = me.spots[id], ac = a.userData.qspot;
        if (!ac || ac.type !== "all" || !a.userData.qspotL || !q3Attached(a)) return;
        allLv = Math.max(allLv, q3AllFade(a, q3RunLevel(a)));
      });
      if (allLv > 0) goal = Math.max(goal, r.level * allLv);
    }
    // Run Test: every light switched off means pitch black (unless the Core drives the room level)
    var lamps = q3Lights(), lampLv = 0;
    lamps.forEach(function (o) {
      var c = o.userData.qspot, L = o.userData.qspotL;
      if (L && c.power) lampLv = Math.max(lampLv, Math.min(1, L.intensity / c.power));
    });
    if (me.run && me.roomPos == null && lamps.length && !lamps.some(function (o) { return q3RunLevel(o) > .01; })) goal = 0;
    me.roomNow = me.roomNow == null ? goal : me.roomNow + (goal - me.roomNow) * k;
    (me.baseLights || []).forEach(function (L) { L.intensity = L.userData.base * me.roomNow; });
    me.scene.environmentIntensity = .6 * me.roomNow;
    if (me.bgBase && me.scene.background && me.scene.background.isColor) {   // the backdrop dims with the room, so a dark room is not under a bright sky
      me.scene.background.copy(me.bgBase).multiplyScalar(r.level > 0 ? Math.max(0, Math.min(1, me.roomNow / r.level)) : me.amb);
    }
    // Perceived light level 0..1: room level or any lit fixture (editor shows everything)
    var room01 = Math.max(0, Math.min(1, r.level > 0 ? me.roomNow / r.level : me.roomNow));
    me.lit = me.run || me.previewDark ? Math.max(room01, me.run ? lampLv : 0) : 1;
    var ambLv = 0;
    if (me.run) lamps.forEach(function (o) {
      var c = o.userData.qspot, L = o.userData.qspotL;
      if (c.type === "all" && L) ambLv = Math.max(ambLv, Math.min(1, L.intensity / c.power));
    });
    me.amb = me.run || me.previewDark ? Math.max(room01, ambLv) : 1;
    q3UpdateEnvRoom();
    q3DarkTick();
    q3UiDimTick();
    q3LiveDimTick();
    var shadows = 0;
    Object.keys(me.spots || {}).forEach(function (id) {
      var o = me.spots[id], u = o.userData, c = u.qspot, L = u.qspotL;
      if (!c || !L || !q3Attached(o)) return;
      var lv = q3RunLevel(o);
      L.intensity += (c.power * lv - L.intensity) * k;
      if (c.power > 0 && o.isMesh && o.material && o.material.emissive) { o.material.emissive.set(c.color); o.material.emissiveIntensity = c.power ? Math.min(1, L.intensity / c.power) : 0; }
      var cast = !!L.isSpotLight && !!c.shadow && shadows < 4;   // texture units are limited on iPad / iPhone
      if (cast) shadows++;
      L.castShadow = cast;
    });
    if (!(me.shadowFrame-- > 0)) {   // refresh mesh flags about once a second so new meshes are included
      me.shadowFrame = 60;
      q3UiDimRefresh();
      me.world.traverse(function (m) {
        if (!m.isMesh) return;
        var solid = !m.userData.qhelper && m.userData.qkind !== "ui";
        m.receiveShadow = solid; m.castShadow = solid && !m.userData.qspot;   // a fixture must not block its own light
      });
    }
  }
  // Remember the clicked surface; new objects are added there
  function q3SetSpawn(ev) {
    var hits = q3Ray(ev), i, h, n;
    q3.spawn = null;
    for (i = 0; i < hits.length; i++) {
      h = hits[i];
      if (!h.face || h.object.userData.qhelper || !q3Visible(h.object) || !q3Owner(h.object)) continue;
      n = h.face.normal.clone().transformDirection(h.object.matrixWorld);
      q3.spawn = { point: h.point.clone(), normal: n };
      return;
    }
  }
  function q3AddFixture(type) {
    if (!q3 || !q3.ready) return;
    var o = q3Create(type === "all" ? "group" : type === "switch" || type === "square" ? "box" : "cylinder", q3NewId("n")), sp = q3.spawn, t = q3.orbit.target;
    var x = sp ? sp.point.x : t.x, z = sp ? sp.point.z : t.z;
    if (type === "switch") {
      var n = sp ? sp.normal : new q3.T.Vector3(0, 0, 1), wall = sp && Math.abs(n.y) < .5;
      o.name = q3UniqueName("Light Switch");
      o.userData.qcolor = "#f2f2ee"; o.userData.qsw = "*";
      o.scale.set(.12, .16, .03);
      o.position.set(x, wall ? sp.point.y : 1.2, z);
      if (wall) { o.position.addScaledVector(n, .015); o.rotation.y = Math.atan2(n.x, n.z); }
    } else if (type === "all") {
      o.name = q3UniqueName("All Light");
      o.userData.qspot = q3SpotDefaults();
      o.userData.qspot.type = "all"; o.userData.qspot.power = 1.5; o.userData.qspot.shadow = false;
    } else {
      var ceil = q3CeilingY(), spot = type === "spot";
      o.name = q3UniqueName(spot ? "Spotlight" : type === "square" ? "Square Light" : "Ceiling Light");
      o.userData.qcolor = spot ? "#333a42" : "#f4f1e6";
      o.userData.qspot = q3SpotDefaults();
      if (!spot) { o.userData.qspot.type = "point"; o.userData.qspot.power = 15; o.userData.qspot.range = 10; o.userData.qspot.shadow = false; }
      o.scale.set(spot ? .18 : .45, spot ? .12 : .04, spot ? .18 : .45);
      o.position.set(x, ceil - (spot ? .06 : .03), z);
    }
    q3.objs[o.userData.qid] = o; q3.world.add(o);
    q3Look(o); q3Select(o, false); q3Commit(false);
    q3Status(o.name + " added. Assign a Q-SYS Control to link it with the Core.");
  }
  function q3AddSpotlight() { q3AddFixture("spot"); }
  function q3Lights() {
    return Object.keys(q3.spots || {}).map(function (id) { return q3.spots[id]; }).filter(function (o) { return o.userData.qspot && o.userData.qspot.power > 0 && q3Attached(o); });
  }
  // Run Test switch without a Q-SYS binding: toggles the target lights in this browser only
  // A switch target list is comma separated: "*" = all lights, "@name" = a light group, anything else = an object id
  // (a light, or a Group / folder: every light inside it)
  function q3SwitchLights(sw) { return q3LightsByTokens(sw.userData.qsw); }
  // Same token list for Light Switch objects and the Light Control macro step
  function q3LightsByTokens(str) {
    var tk = String(str || "").split(",").filter(Boolean), all = tk.indexOf("*") >= 0;
    return q3Lights().filter(function (o) {
      var g = o.userData.qspot.grp;
      if (all || tk.indexOf(o.userData.qid) >= 0 || (g && tk.indexOf("@" + g) >= 0)) return true;
      for (var p = o.parent; p; p = p.parent) if (p.userData && tk.indexOf(p.userData.qid) >= 0) return true;
      return false;
    });
  }
  function q3LightGroups() {
    var seen = {}, out = [];
    q3Lights().forEach(function (o) { var g = o.userData.qspot.grp; if (g && !seen[g]) { seen[g] = 1; out.push(g); } });
    return out.sort();
  }
  function q3SwitchToggle(sw) {
    var list = q3SwitchLights(sw);
    if (!list.length) { q3Status("This switch has no lights selected.", true); return; }
    var on = !list.every(function (o) { return q3RunLevel(o) > .01; });   // all on -> off, otherwise turn everything on
    list.forEach(function (o) { o.userData.qrunOn = on; });
    q3Status((sw.name || "Light switch") + ": " + list.length + " light" + (list.length > 1 ? "s" : "") + (on ? " ON" : " OFF") + ". Click again to turn " + (on ? "off" : "on") + ".");
  }
  // Ctrl+G: put the selected objects into a new Group (world positions are kept). Ctrl+Shift+G dissolves a Group.
  function q3GroupSelected() {
    var me = q3, T = me.T, l = q3SelList().filter(function (x) { return x !== me.world && !q3IsLocked(x); });
    l = l.filter(function (x) { return !l.some(function (y) { return y !== x && q3IsDescendant(x, y); }); });   // a selected parent already carries its children
    if (!l.length) { q3Status("Select the objects to group first.", true); return; }
    var parent = l[0].parent || me.world;
    if (!l.every(function (x) { return x.parent === parent; })) parent = me.world;
    var g = q3Create("group", q3NewId("n")), c = new T.Vector3();
    if (!g) return;
    me.objs[g.userData.qid] = g; g.name = q3UniqueName("Group");
    parent.add(g);
    l.forEach(function (x) { c.add(x.getWorldPosition(new T.Vector3())); });
    c.divideScalar(l.length);
    parent.updateWorldMatrix(true, false); g.position.copy(parent.worldToLocal(c)); g.updateMatrix(); g.updateWorldMatrix(true, false);
    l.forEach(function (x) { q3Reparent(x, g, g.children.length); });
    q3Select(g, false); q3Commit(false);
    q3Status("Grouped " + l.length + " object" + (l.length > 1 ? "s" : "") + " into " + g.name + " (Ctrl+Shift+G to ungroup)");
  }
  function q3Ungroup() {
    var me = q3, gs = q3SelList().filter(function (x) { return x.userData.qkind === "group" && x.parent && !q3IsLocked(x); }), moved = [];
    if (!gs.length) { q3Status("Select a Group to ungroup.", true); return; }
    gs.forEach(function (g) {
      var par = g.parent, idx = par.children.indexOf(g);
      q3Children(g).forEach(function (k) { if (q3Reparent(k, par, idx)) { idx++; moved.push(k); } });
      par.remove(g);
    });
    q3Commit(false); q3SelectMany(moved);
    q3Status("Ungrouped " + gs.length + " group" + (gs.length > 1 ? "s" : ""));
  }

  // Lighting overrides resolved per key: the nearest object that sets a key wins
  function q3LightOf(m) {
    var out = null;
    for (var p = m; p; p = p.parent) {
      var l = p.userData && p.userData.qlight;
      if (!l) continue;
      out = out || {};
      for (var k in l) if (!(k in out)) out[k] = l[k];
    }
    return out;
  }
  // An edit on a parent replaces older values left on its children (lamps stay per node)
  function q3ClearBelow(o, prop, key) {
    o.traverse(function (c) {
      if (c === o || !c.userData[prop]) return;
      if (key) delete c.userData[prop][key]; else delete c.userData[prop];
    });
  }
  // Per-object material overrides and an optional point light
  function q3ApplyLight(root) {
    var me = q3; if (!me || !me.world) return;
    (root || me.world).traverse(function (c) {
      var u = c.userData;
      if (u.qid) q3SyncLamp(c);
      if (!c.isMesh || !c.material || u.qhelper || u.qkind === "ui" || u.qkind === "hotspot") return;
      var l = q3LightOf(c), p;
      var tx = null; p = c;
      while (p && !tx) { tx = p.userData && p.userData.qmat; p = p.parent; }
      var dk = false; p = c;
      while (p && !dk) { dk = !!p.userData && p.userData.qdark === "always"; p = p.parent; }
      if (!l && !tx && !dk && !u.qown) return;
      if (!u.qown) {   // clone once: materials can be shared between meshes
        c.material = Array.isArray(c.material) ? c.material.map(function (m) { return m.clone(); }) : c.material.clone();
        u.qown = true;
      }
      l = l || {};
      [].concat(c.material).forEach(function (m) {
        var d = m.userData.q0;
        if (!d) d = m.userData.q0 = { c: m.color ? m.color.getHex() : 0, e: m.emissive ? m.emissive.getHex() : 0, ei: m.emissiveIntensity, r: m.roughness, m: m.metalness, o: m.opacity, t: m.transparent };
        if (m.color) {
          if (u.qkind) m.color.set(u.qcolor || "#8aa4b8"); else m.color.setHex(d.c);
          if (tx && tx.map && !(me.texFail && me.texFail[tx.map])) m.color.set("#ffffff");   // show the image in its own colors
          if (l.tint) m.color.multiply(new me.T.Color(l.tint));
        }
        if ("map" in m) {
          var tex = tx && tx.map ? q3Texture(tx) : null;
          if (tex) { if (!q3TexOrig.has(m)) q3TexOrig.set(m, m.map); m.map = tex; }
          else if (q3TexOrig.has(m)) { m.map = q3TexOrig.get(m); q3TexOrig.delete(m); }
        }
        if (m.emissive) {
          q3DarkRestoreMat(m, d);
          if (l.glowI > 0) { m.emissive.set(l.glow || "#ffffff"); m.emissiveIntensity = l.glowI; }
          else { m.emissive.setHex(d.e); m.emissiveIntensity = d.ei; }
        }
        if ("roughness" in m) m.roughness = l.rough != null ? l.rough : d.r;
        if ("metalness" in m) m.metalness = l.metal != null ? l.metal : d.m;
        m.opacity = l.opacity != null ? l.opacity : d.o;
        m.transparent = d.t || m.opacity < 1;
        m.needsUpdate = true;
      });
    });
    // q3ApplyLight may clone or replace materials; reattach room-coupled environment
    // data after those changes so GLB materials keep following the room dimmer.
    q3ApplyEnv(root);
  }
  function q3SyncLamp(o) {
    var l = o.userData.qlight, lamp = o.userData.qlamp;
    if (!l || !(l.lampI > 0)) { if (lamp) { o.remove(lamp); lamp.dispose(); delete o.userData.qlamp; } return; }
    if (!lamp) { lamp = o.userData.qlamp = new q3.T.PointLight(); lamp.userData.qhelper = true; o.add(lamp); }
    lamp.color.set(l.lamp || "#fff2cc"); lamp.intensity = l.lampI; lamp.distance = l.lampR || 5; lamp.position.y = l.lampY || 0;
  }
  // ---------- Copy / Cut / Paste (Ctrl+C / Ctrl+X / Ctrl+V) ----------
  // The clipboard lives outside the editor state, so it survives New, Open and closing the 3D editor (until the page is reloaded).
  // It holds plain records (q3Rec) plus the model files (GLB / glTF buffers) the copied objects use.
  var q3Clip = null;
  function q3ClipCopy(cut) {
    var me = q3, T = me.T, list = q3SelList().filter(function (x) { return x !== me.world; });
    list = list.filter(function (x) { return !list.some(function (y) { return y !== x && q3IsDescendant(x, y); }); });   // top-most objects only
    if (!list.length) { q3Status("Select an object first, then press Ctrl+" + (cut ? "X" : "C") + ".", true); return; }
    if (cut && list.some(q3HasLockedDeep)) { q3Status("Locked objects cannot be cut. Press L to unlock them first.", true); return; }
    var roots = {}, partial = false, assets = {};
    list.forEach(function (top) { top.traverse(function (x) { var m = /^(a\d+):0$/.exec(x.userData.qid || ""); if (m) roots[m[1]] = 1; }); });
    list.forEach(function (top) { top.traverse(function (x) { var m = /^(a\d+):/.exec(x.userData.qid || ""); if (m && !roots[m[1]]) partial = true; }); });
    if (partial) { q3Status("A single part of a model cannot be copied. Select the whole model.", true); return; }
    Object.keys(roots).forEach(function (id) { var a = me.assets[id]; if (a) assets[id] = { name: a.name, buf: a.buf }; });
    function tree(o, top) {
      var r = q3Rec(o, null);
      if (top) {   // the top-most objects are stored with their transform relative to the scene root, so they land in the same place
        var M = new T.Matrix4().copy(me.world.matrixWorld).invert().multiply(o.matrixWorld), p = new T.Vector3(), q = new T.Quaternion(), sc = new T.Vector3(), e = new T.Euler();
        o.updateWorldMatrix(true, false); M.copy(me.world.matrixWorld).invert().multiply(o.matrixWorld).decompose(p, q, sc); e.setFromQuaternion(q);
        r.pos = [q3r(p.x), q3r(p.y), q3r(p.z)]; r.rot = [q3r(e.x), q3r(e.y), q3r(e.z)]; r.scl = [q3r(sc.x), q3r(sc.y), q3r(sc.z)];
      }
      return { r: r, k: q3Children(o).map(function (k) { return tree(k, false); }) };
    }
    q3Clip = { items: list.map(function (o) { return tree(o, true); }), assets: assets, from: me, cut: !!cut, n: 0 };
    var label = list.length > 1 ? list.length + " objects" : (list[0].name || "object");
    if (cut) {
      list.forEach(function (x) { if (x.parent) x.parent.remove(x); });
      q3Select(null, false); q3Commit(false);
      q3Status("Cut " + label + ". Ctrl+V pastes it, also in a new scene (Ctrl+Z to undo)");
    } else q3Status("Copied " + label + ". Ctrl+V pastes it, also in a new scene.");
  }
  function q3ClipPaste() {
    var me = q3, c = q3Clip;
    if (!c || !c.items.length) { q3Status("Nothing to paste. Select an object and press Ctrl+C or Ctrl+X.", true); return; }
    if (me.dupBusy) return;
    me.dupBusy = true;
    var map = {};
    Promise.all(Object.keys(c.assets).map(function (old) {   // each pasted model gets its own copy of the asset, like Duplicate
      var a = c.assets[old], id = "a" + (me.seq++);
      return q3Parse(a.buf).then(function (gltf) {
        me.assets[id] = { id: id, name: a.name, buf: a.buf };
        me.clips[id] = gltf.animations || [];
        q3AssignIds(id, gltf.scene || gltf.scenes[0]);
        Object.keys(me.objs).forEach(function (k) { var n = me.objs[k]; if (k.indexOf(id + ":") === 0 && n.parent) n.parent.remove(n); });
        map[old] = id;
      });
    })).then(function () { me.dupBusy = false; if (q3 === me) q3ClipPasteNow(c, map); })
      .catch(function (e) { me.dupBusy = false; q3Status("Paste failed: " + e.message, true); });
  }
  function q3ClipPasteNow(c, map) {
    var me = q3, rad = q3WorldRadius(), step = rad > 0 ? Math.max(.05, rad * .08) : .5;
    // Copy pasted into the same scene is shifted so it does not hide the original; a cut, or a paste into another scene, keeps the place
    var mult = ((c.from === me && !c.cut) ? 1 : 0) + c.n, pasted = [];
    function build(node, par) {
      var r = node.r, m = /^(a\d+):(\d+)$/.exec(r.id || ""), o;
      if (m) o = me.objs[map[m[1]] + ":" + m[2]];
      else { o = q3Create(r.kind, q3NewId("n")); if (o) me.objs[o.userData.qid] = o; }
      if (!o) return null;
      par.add(o); q3Props(o, r);
      node.k.forEach(function (k) { build(k, o); });
      return o;
    }
    c.items.forEach(function (it) {
      var o = build(it, me.world);
      if (!o) return;
      o.position.x += step * mult;
      o.name = q3UniqueName((it.r.name || it.r.kind || "Object").replace(/ \d+$/, ""));
      pasted.push(o);
    });
    if (!pasted.length) return;
    c.n++;
    q3Select(pasted[0], false);
    for (var i = 1; i < pasted.length; i++) q3SelToggle(pasted[i]);
    q3Commit(false);
    q3Status("Pasted " + (pasted.length > 1 ? pasted.length + " objects" : (pasted[0].name || "object")) + " (Ctrl+Z to undo)");
  }

  function q3Duplicate() {
    var me = q3, src = me && me.sel, T = me && me.T;
    if (me && me.multi && me.multi.length > 1) { q3Status("Select a single object to duplicate it.", true); return; }
    if (!src || src === me.world || !src.parent || me.dupBusy) return;
    // Imported models inside the selection (their root node is "a<n>:0")
    var roots = [], partial = false, map = {};
    src.traverse(function (x) { var m = /^(a\d+):0$/.exec(x.userData.qid || ""); if (m) roots.push(m[1]); });
    src.traverse(function (x) { var m = /^(a\d+):/.exec(x.userData.qid || ""); if (m && roots.indexOf(m[1]) < 0) partial = true; });
    if (partial) { q3Status("A single part of a model cannot be duplicated. Select the whole model.", true); return; }
    me.dupBusy = true;
    Promise.all(roots.map(function (old) {
      var a = me.assets[old], id = "a" + (me.seq++);
      return q3Parse(a.buf).then(function (gltf) {
        me.assets[id] = { id: id, name: a.name, buf: a.buf };
        me.clips[id] = gltf.animations || [];
        q3AssignIds(id, gltf.scene || gltf.scenes[0]);
        // Detach every node; the hierarchy is rebuilt from the source object
        Object.keys(me.objs).forEach(function (k) { var n = me.objs[k]; if (k.indexOf(id + ":") === 0 && n.parent) n.parent.remove(n); });
        map[old] = id;
      });
    })).then(function () { me.dupBusy = false; if (q3 === me) q3DuplicateNow(src, map, T); })
      .catch(function (e) { me.dupBusy = false; q3Status("Duplicate failed: " + e.message, true); });
  }
  function q3DuplicateNow(src, map, T) {
    function copyNode(o, par) {
      var m = /^(a\d+):(\d+)$/.exec(o.userData.qid), r = q3Rec(o, null), c;
      if (m) c = q3.objs[map[m[1]] + ":" + m[2]];
      else { c = q3Create(r.kind, q3NewId("n")); if (c) q3.objs[c.userData.qid] = c; }
      if (!c) return null;
      par.add(c);
      q3Props(c, r);
      q3Children(o).forEach(function (k) { copyNode(k, c); });
      return c;
    }
    var parent = src.parent, copy = copyNode(src, parent);
    if (!copy) return;
    copy.name = q3UniqueName((src.name || src.userData.qkind || "Object").replace(/ \d+$/, ""));
    // Place the copy next to the original and right after it in the sibling order
    var rad = q3WorldRadius(), off = rad > 0 ? Math.max(.05, rad * .08) : .5;
    parent.updateWorldMatrix(true, false);
    var wp = copy.getWorldPosition(new T.Vector3()); wp.x += off;
    copy.position.copy(parent.worldToLocal(wp));
    var arr = parent.children; arr.splice(arr.indexOf(copy), 1); arr.splice(arr.indexOf(src) + 1, 0, copy);
    q3Select(copy, false);
    q3Commit(false);
    q3Status("Duplicated " + (src.name || "object") + " (Ctrl+Z to undo)");
  }

  // ---------- right-click menu on an object: Move / Rotate / Scale / Duplicate ----------
  // Units: 1 scene unit = 1 m. Rotate / Mirror work in world space around the center of the object's geometry.
  function q3CtxClose() { var me = q3; if (me && me.ctx) { me.ctx.remove(); me.ctx = null; } }
  function q3Round6(n) { return Math.round(n * 1e6) / 1e6; }
  // Apply a world-space operation (make(T) returns a Matrix4) around the pivot and write the result back as local position / rotation / scale
  // World-space center of the object's visible geometry (hotspot markers and helpers excluded); falls back to its origin
  function q3WorldCenter(o) {
    var T = q3.T, box = new T.Box3(), b = new T.Box3();
    o.updateWorldMatrix(true, true);
    o.traverse(function (m) {
      if (!m.isMesh || !m.geometry || (m.userData && (m.userData.qhelper || m.userData.qkind === "hotspot"))) return;
      if (!m.geometry.boundingBox) m.geometry.computeBoundingBox();
      if (!m.geometry.boundingBox) return;
      b.copy(m.geometry.boundingBox).applyMatrix4(m.matrixWorld); box.union(b);
    });
    return box.isEmpty() ? o.getWorldPosition(new T.Vector3()) : box.getCenter(new T.Vector3());
  }
  function q3WorldOp(o, make) {
    var T = q3.T;
    o.updateWorldMatrix(true, false);
    var p = q3WorldCenter(o), W = o.matrixWorld.clone();
    var op = new T.Matrix4().makeTranslation(p.x, p.y, p.z).multiply(make(T)).multiply(new T.Matrix4().makeTranslation(-p.x, -p.y, -p.z));
    var PW = o.parent ? o.parent.matrixWorld.clone() : new T.Matrix4();
    var L = PW.invert().multiply(op).multiply(W), pos = new T.Vector3(), quat = new T.Quaternion(), scl = new T.Vector3();
    L.decompose(pos, quat, scl);
    o.position.set(q3Round6(pos.x), q3Round6(pos.y), q3Round6(pos.z));
    o.quaternion.copy(quat);
    o.scale.set(q3Round6(scl.x), q3Round6(scl.y), q3Round6(scl.z));
    o.updateMatrix(); q3.outlineDirty = true;
  }
  function q3CtxTarget() {
    var me = q3, o = me && me.sel;
    if (!o || o === me.world) return null;
    if (q3SelList().length > 1) { q3Status("Select a single object to use Move / Rotate / Scale.", true); return null; }
    if (q3IsLocked(o)) { q3LockedMsg(o); return null; }
    return o;
  }
  function q3RotateBy(axis, deg) {
    var o = q3CtxTarget(); if (!o) return;
    var v = axis === "x" ? [1, 0, 0] : axis === "y" ? [0, 1, 0] : [0, 0, 1];
    q3WorldOp(o, function (T) { return new T.Matrix4().makeRotationAxis(new T.Vector3(v[0], v[1], v[2]), deg * Math.PI / 180); });
    q3Commit(true);
    q3Status("Rotated " + (o.name || "object") + " " + deg + "\u00B0 around " + axis.toUpperCase() + " (Ctrl+Z to undo)");
  }
  function q3MirrorBy(axis) {
    var o = q3CtxTarget(); if (!o) return;
    q3WorldOp(o, function (T) { return new T.Matrix4().makeScale(axis === "x" ? -1 : 1, axis === "y" ? -1 : 1, axis === "z" ? -1 : 1); });
    q3Commit(true);
    q3Status("Mirrored " + (o.name || "object") + " " + (axis === "x" ? "left/right" : axis === "y" ? "up/down" : "front/back") + " (Ctrl+Z to undo)");
  }
  // world = true: x / y / z are world meters; false: the Position values of Properties (relative to the parent). rel = move by an offset instead of going to a position.
  function q3MoveBy(v, world, rel) {
    var o = q3CtxTarget(); if (!o) return;
    var T = q3.T;
    if (world) {
      o.updateWorldMatrix(true, false);
      var wp = o.getWorldPosition(new T.Vector3());
      if (rel) wp.add(v); else wp.copy(v);
      if (o.parent) { o.parent.updateWorldMatrix(true, false); wp = o.parent.worldToLocal(wp); }
      o.position.copy(wp);
    } else if (rel) o.position.add(v); else o.position.copy(v);
    o.position.set(q3Round6(o.position.x), q3Round6(o.position.y), q3Round6(o.position.z));
    o.updateMatrix(); q3.outlineDirty = true;
    q3Commit(true);
    q3Status("Moved " + (o.name || "object") + " (Ctrl+Z to undo)");
  }
  // Scale by a factor relative to the current scale (1 = unchanged, 2 = double, 0.8 = 80 %)
  function q3ScaleByFactor(fx, fy, fz) {
    var o = q3CtxTarget(); if (!o) return;
    if (![fx, fy, fz].every(function (f) { return isFinite(f) && Math.abs(f) >= 1e-4; })) { q3Status("Enter a factor other than 0 (for example 2 or 0.8).", true); return; }
    o.scale.set(q3Round6(o.scale.x * fx), q3Round6(o.scale.y * fy), q3Round6(o.scale.z * fz));
    if (o.userData && o.userData.qkind === "ui") q3UiLockAspect(o);
    o.updateMatrix(); q3.outlineDirty = true;
    q3Commit(true);
    q3Status("Scaled " + (o.name || "object") + " \u00D7" + (fx === fy && fy === fz ? fx : fx + " / " + fy + " / " + fz) + " (Ctrl+Z to undo)");
  }
  // Small input panel in the same place as the menu. fields: [{ key, label, value, options }]; options = a select, otherwise a number box.
  function q3CtxDialog(x, y, title, fields, onApply, hint) {
    var me = q3, box = el("div", "qb3d-ctx qb3d-ctx-dlg"), inputs = {};
    box.appendChild(el("div", "qb3d-ctx-h", title));
    fields.forEach(function (f) {
      var r = el("label", "qb3d-ctx-field" + (/^[xyz]$/.test(f.key) ? " qb3d-axc-" + f.key : "")), inp;   // X / Y / Z fields get the axis color
      r.appendChild(el("span", null, f.label));
      if (f.options) {
        inp = el("select");
        f.options.forEach(function (m) { var op = el("option", null, m[1]); op.value = m[0]; inp.appendChild(op); });
        inp.value = f.value;
      } else if (f.check) {
        inp = el("input"); inp.type = "checkbox"; inp.checked = !!f.value;
      } else { inp = el("input"); inp.type = "number"; inp.step = f.step || "any"; inp.value = String(f.value); }
      if (f.onChange) inp.onchange = function () { f.onChange(inputs); };
      inputs[f.key] = inp; r.appendChild(inp); box.appendChild(r);
    });
    if (hint) box.appendChild(el("div", "qb3d-muted qb3d-ctx-hint", hint));
    var bar = el("div", "qb3d-ctx-bar"), ok = el("button", "qb3d-ctx-ok", "Apply"), no = el("button", null, "Cancel");
    ok.type = "button"; no.type = "button";
    function apply() { var vals = {}; Object.keys(inputs).forEach(function (k) { var i = inputs[k]; vals[k] = i.type === "checkbox" ? i.checked : i.tagName === "SELECT" ? i.value : parseFloat(i.value); }); q3CtxClose(); onApply(vals); }
    ok.onclick = apply; no.onclick = q3CtxClose;
    bar.appendChild(ok); bar.appendChild(no); box.appendChild(bar);
    q3CtxShow(box, x, y); box._apply = apply;
    var first = box.querySelector("input[type=number]") || box.querySelector("input,select"); if (first) { first.focus(); if (first.select) first.select(); }
  }
  function q3CtxShow(box, x, y) {
    var me = q3, vp = me.ui.viewport, vr = vp.getBoundingClientRect();
    q3CtxClose();
    box.style.left = "0px"; box.style.top = "0px"; box.style.visibility = "hidden";
    vp.appendChild(box); me.ctx = box;
    var px = Math.max(4, Math.min(x - vr.left, vr.width - box.offsetWidth - 4)), py = Math.max(4, Math.min(y - vr.top, vr.height - box.offsetHeight - 4));
    box.style.left = px + "px"; box.style.top = py + "px"; box.style.visibility = "";
    box.oncontextmenu = function (e) { e.preventDefault(); };
  }
  function q3CtxMenu(ev) {
    var me = q3;
    if (!me || !me.ready || me.run || me.walk || me.draw || me.place || me.tplPlace) return;
    var pk = q3Pick(ev, false, true), tgt = pk ? q3PickTarget(pk, ev) : null;
    if (!tgt) { q3CtxClose(); return; }
    var inSel = q3SelList().indexOf(tgt) >= 0;
    if (!inSel) q3Select(tgt, false);
    var multi = q3SelList().length > 1, o = me.sel, locked = !multi && q3IsLocked(o), off = multi || locked;
    var x = ev.clientX, y = ev.clientY, box = el("div", "qb3d-ctx");
    function item(label, fn, key, dis) {
      var b = el("button", null, label); b.type = "button"; b.disabled = !!dis;
      if (key) { var k = el("span", "qb3d-ctx-key", key); b.appendChild(k); }
      b.onclick = fn; box.appendChild(b); return b;
    }
    box.appendChild(el("div", "qb3d-ctx-h", (o.name || "Object") + (multi ? " (+" + (q3SelList().length - 1) + ")" : "")));
    if (me.measure && me.measure.a !== o) item("Measure to this object", function () { q3CtxClose(); q3MeasureFinish(me.measure.a, o); }, "", false);
    if (multi) box.appendChild(el("div", "qb3d-muted qb3d-ctx-hint", "Move / Rotate / Scale work on one object. Click an object to select only it."));
    if (locked) box.appendChild(el("div", "qb3d-muted qb3d-ctx-hint", "Locked. Press L to unlock."));
    item("Move\u2026", function () {
      var T = me.T; o.updateWorldMatrix(true, false);
      var wp = o.getWorldPosition(new T.Vector3()), cx = x, cy = y;
      q3CtxDialog(cx, cy, "Move (meters)", [
        { key: "space", label: "Space", value: "world", options: [["world", "World"], ["local", "Properties (parent-local)"]],
          onChange: function (ins) { var wl = ins.space.value === "world", rel = ins.rel.checked, src = wl ? wp : o.position; [["x", src.x], ["y", src.y], ["z", src.z]].forEach(function (a) { ins[a[0]].value = rel ? "0" : String(q3Round6(a[1])); }); } },
        { key: "rel", label: "Move by offset", value: true, check: true,
          onChange: function (ins) { ins.space.onchange(); } },
        { key: "x", label: "X (m)", value: 0, step: "0.01" },
        { key: "y", label: "Y (m)", value: 0, step: "0.01" },
        { key: "z", label: "Z (m)", value: 0, step: "0.01" }
      ], function (v) {
        if (![v.x, v.y, v.z].every(isFinite)) { q3Status("Enter numbers for X, Y and Z.", true); return; }
        q3MoveBy(new T.Vector3(v.x, v.y, v.z), v.space === "world", v.rel);
      }, "Offset in meters (1 = 1 m, Y is up). Untick \u201CMove by offset\u201D to type the position of the object's origin instead.");
    }, "", off);
    var rotBtn = item("Rotate / Mirror \u25B8", function () { sub.hidden = !sub.hidden; rotBtn.firstChild.nodeValue = "Rotate / Mirror " + (sub.hidden ? "\u25B8" : "\u25BE"); }, "", off), sub = el("div", "qb3d-ctx-sub");
    sub.hidden = true;
    [["x", "X axis"], ["y", "Y axis (up)"], ["z", "Z axis"]].forEach(function (a) {
      var r = el("div", "qb3d-ctx-row"); r.appendChild(el("span", "qb3d-ax-" + a[0], a[1]));
      [90, 180, 270].forEach(function (d) { var b = el("button", null, d + "\u00B0"); b.type = "button"; b.onclick = function () { q3CtxClose(); q3RotateBy(a[0], d); }; r.appendChild(b); });
      sub.appendChild(r);
    });
    var mr = el("div", "qb3d-ctx-row qb3d-ctx-mirror"); mr.appendChild(el("span", null, "Mirror"));
    [["x", "H", "Left / right"], ["y", "V", "Up / down"], ["z", "Depth", "Front / back"]].forEach(function (a) {
      var b = el("button", "qb3d-ax-" + a[0], a[1]); b.type = "button"; b.title = a[2]; b.onclick = function () { q3CtxClose(); q3MirrorBy(a[0]); }; mr.appendChild(b);
    });
    sub.appendChild(mr); box.appendChild(sub);
    item("Scale\u2026", function () {
      var s = o.scale, cx = x, cy = y;
      q3CtxDialog(cx, cy, "Scale (factor)", [
        { key: "all", label: "All \u00D7", value: 1, step: "0.1" },
        { key: "x", label: "X \u00D7", value: 1, step: "0.1" },
        { key: "y", label: "Y \u00D7", value: 1, step: "0.1" },
        { key: "z", label: "Z \u00D7", value: 1, step: "0.1" }
      ], function (v) {
        // "All" is the overall multiplier; X / Y / Z are extra per-axis factors on top of it (leave them at 1 for a uniform scale)
        if (![v.all, v.x, v.y, v.z].every(isFinite)) { q3Status("Enter numbers for the scale factors.", true); return; }
        q3ScaleByFactor(v.all * v.x, v.all * v.y, v.all * v.z);
      },
      "Type one value in All \u00D7 to scale the whole object. Relative to now: 1 = unchanged, 2 = double, 0.8 = 80 %. X / Y / Z are optional per-axis factors. Current scale " + [s.x, s.y, s.z].map(function (n) { return +n.toFixed(3); }).join(" / ") + ".");
    }, "", off);
    item("Measure distance\u2026", function () { q3CtxClose(); q3MeasureStart(o); }, "", false);
    box.appendChild(el("div", "qb3d-ctx-sep"));
    item("Duplicate", function () { q3CtxClose(); q3Duplicate(); }, "Ctrl+D", multi);
    q3CtxShow(box, x, y);
  }
  // Move the selection straight down (or up) until the lowest point of its bounding box sits on y = 0
  function q3DropToFloor() {
    var o = q3 && q3.sel, T = q3 && q3.T;
    if (!o || o === q3.world) return;
    if (q3IsLocked(o)) { q3LockedMsg(o); return; }
    var box = new T.Box3().setFromObject(o);
    if (box.isEmpty()) { q3Status("Nothing to drop: this object has no geometry.", true); return; }
    var wp = o.getWorldPosition(new T.Vector3()); wp.y -= box.min.y;
    o.parent.updateWorldMatrix(true, false);
    o.position.copy(o.parent.worldToLocal(wp));
    o.updateMatrix(); q3.outlineDirty = true;
    q3Commit(true);
    q3Status("Dropped to the floor");
  }
  function q3ResetTransform(o) {
    if (!o) return;
    if (q3IsLocked(o)) { q3LockedMsg(o); return; }
    o.position.set(0, 0, 0); o.rotation.set(0, 0, 0); o.scale.set(1, 1, 1);
    o.updateMatrix(); q3.outlineDirty = true;
    q3Commit(true);
    q3Status("Transform reset");
  }
  // Snap the camera to a standard direction, keeping the orbit target and the distance
  function q3View(name) {
    var T = q3.T, tgt = q3.orbit.target, dist = Math.max(.1, q3.camera.position.distanceTo(tgt));
    var dirs = { front: [0, 0, 1], back: [0, 0, -1], right: [1, 0, 0], left: [-1, 0, 0], top: [0, 1, .001], iso: [.6, .55, .75] };   // top is tilted a hair to keep the up vector valid
    if (!dirs[name]) return;
    var d = new T.Vector3().fromArray(dirs[name]).normalize();
    q3.camera.up.set(0, 1, 0);
    q3.camera.position.copy(tgt).addScaledVector(d, dist);
    q3.camera.lookAt(tgt); q3.orbit.update();
    q3Status("View: " + name);
  }
  // Theme of the 3D editor / runtime: "" = follow the device, "light", "dark". The page theme (data-theme) follows it while 3D is shown.
  function q3IsLight() {
    var t = q3 && q3.theme;
    return t === "light" || (t !== "dark" && window.matchMedia && window.matchMedia("(prefers-color-scheme: light)").matches);
  }
  function q3ApplyTheme() {
    var me = q3;
    if (!me || !me.root) return;
    var r = document.documentElement;
    if (me.origTheme === undefined) me.origTheme = r.dataset.theme || "";
    if (me.theme) r.dataset.theme = me.theme; else delete r.dataset.theme;
    var light = q3IsLight();
    me.root.classList.toggle("qb3d-light", light);
    // Refresh theme-dependent default UI frame and background colors without overriding custom colors.
    Object.keys(me.objs || {}).forEach(function (id) { var obj = me.objs[id]; if (obj && obj.userData && obj.userData.qkind === "ui") { var d = obj.userData.qdisplay; if (d && (d.background === "#f7f9fb" || d.background === "#F7F9FB")) { d.backgroundAuto = true; delete d.background; } q3UiDraw(obj); } });
    if (me.scene && me.T) {
      me.bgBase = new me.T.Color(light ? 0xe4eaef : 0x0c141b);   // theme color; the room dimmer darkens it in q3LightTick
      me.scene.background = me.bgBase.clone();
      (me.grids || []).forEach(function (g, i) {
        var c = light ? (i ? [0xb7c5d0, 0xb7c5d0] : [0x8ea2b2, 0xc3cfd9]) : (i ? [0x2b4457, 0x2b4457] : [0x365268, 0x1d303e]);
        if (g.geometry && g.geometry.attributes.color) {   // GridHelper keeps its colors per vertex (4 per line position): rewrite them
          var col = g.geometry.attributes.color, cc = new me.T.Color(), n = col.count;
          var div = n / 4 - 1, step = div / 2, idx = 0;
          for (var a = 0; a <= div; a++) {
            cc.setHex(a === step ? c[0] : c[1]);
            for (var v = 0; v < 4; v++) { if (idx < n) { col.setXYZ(idx, cc.r, cc.g, cc.b); idx++; } }
          }
          col.needsUpdate = true;
        }
      });
    }
  }
  function q3SetGrid(on) {
    q3.gridOn = on;
    q3.helpers.forEach(function (h) { h.visible = on && !q3.run; });
    if (q3.ui.gridBtn) q3.ui.gridBtn.classList.toggle("on", on);
  }
  // Save the current view as a PNG (gizmo and selection outline are hidden for the shot)
  function q3Screenshot() {
    if (!q3 || !q3.ready) return;
    var me = q3, gz = me.tc.getHelper(), gv = gz.visible, ov = me.outline ? me.outline.visible : false;
    gz.visible = false; if (me.outline) me.outline.visible = false; (me.outlines || []).forEach(function (b) { b.visible = false; });
    me.renderer.render(me.scene, me.camera);
    var url = me.renderer.domElement.toDataURL("image/png");   // read in the same task as the render, the buffer is not preserved
    gz.visible = gv; if (me.outline) me.outline.visible = ov; (me.outlines || []).forEach(function (b) { b.visible = true; });
    var a = document.createElement("a"), name = (me.world.name || "scene").replace(/[^\w\-]+/g, "_") + ".png";
    a.href = url; a.download = name; document.body.appendChild(a); a.click(); a.remove();
    q3Status("Saved " + name);
  }
  function q3PlaceHotspot(ev) {
    var T = q3.T, pk = q3Pick(ev, true), pt, parent = q3.world;
    if (pk) { pt = pk.point.clone(); parent = pk.owner; }
    else {
      pt = new T.Vector3();
      if (!q3.ray.ray.intersectPlane(new T.Plane(new T.Vector3(0, 1, 0), 0), pt)) return;
    }
    var rad = q3WorldRadius(), o = q3Create("hotspot", q3NewId("n"));
    o.name = q3UniqueName("Hotspot");
    o.userData.qhs = { size: rad > 0 ? Math.max(.02, +(rad * .035).toFixed(3)) : .12, color: "#ffb020", label: "" };   // a hotspot placed by hand starts visible (Show)
    o.userData.qfx = { type: "ripple" };
    q3.objs[o.userData.qid] = o;
    parent.add(o); parent.updateWorldMatrix(true, false);
    o.position.copy(parent.worldToLocal(pt));
    q3SetPlace(false);
    q3Select(o, false);
    q3Commit(false);
    q3Status("Hotspot placed. Set its Q-SYS control in Properties.");
  }


  // ---------- lock ----------
  // A locked object cannot be picked in the viewport, moved, rotated, scaled, dropped or deleted. A lock covers all children.
  function q3IsLocked(o) {
    for (; o; o = o.parent) {
      if (q3 && o === q3.tempEdit) return false;   // opened by double-click / Alt + click
      if (o.userData && o.userData.qlock) return true;
    }
    return false;
  }
  function q3EditLocked(o) {
    q3.tempEdit = o;
    q3Select(o, false);
    if (q3.tool === "select") q3SetTool("translate");   // show the handles right away
    q3Status((o.name || "Object") + ": editable while selected (M move, R rotate, S scale). It locks again when you select something else.");
  }
  function q3HasLockedDeep(o) {
    var found = q3IsLocked(o);
    o.traverse(function (x) { if (x.userData && x.userData.qlock) found = true; });
    return found;
  }
  // Clicking part of a group selects the outermost group, so a model always moves as one piece.
  // Alt + click (or the Scene Tree) selects the single part. Imported GLB nodes keep the old behavior.
  function q3TopGroup(o) {
    var top = o, u = o && o.userData || {}, match = /^(a\d+):\d+$/.exec(String(u.qid || ""));
    // Imported assets have many editable nodes but no qkind="group" marker.
    // Resolve the whole asset root first so dragging any mesh moves the model together.
    if (match) {
      var prefix = match[1] + ":";
      while (top.parent && top.parent !== q3.world && top.parent.userData && String(top.parent.userData.qid || "").indexOf(prefix) === 0) top = top.parent;
    }
    // User-created groups still take precedence around the imported asset.
    while (top.parent && top.parent !== q3.world && top.parent.userData && top.parent.userData.qkind === "group") top = top.parent;
    return top;
  }
  function q3PickTarget(pk, ev) { return ev && ev.altKey ? pk.owner : q3TopGroup(pk.owner); }
  function q3LockedMsg(o) { q3Status((o.name || "Object") + " is locked. Press L to unlock it.", true); }
  function q3ToggleLock(o) {
    o = o || (q3 && q3.sel);
    if (!o || o === q3.world) { q3Status("Select an object to lock or unlock it."); return; }
    if (o.userData.qlock) delete o.userData.qlock; else o.userData.qlock = true;
    q3GizmoSync();
    q3Commit(false);
    if (o.userData.qlock) q3Status((o.name || "Object") + " locked (L to unlock)");
    else q3Status((o.name || "Object") + (q3IsLocked(o) ? " unlocked, but a parent is still locked" : " unlocked"));
  }

  // ---------- templates ----------
  // Node spec: { k: kind, n: name, p: [x,y,z], r: [rx,ry,rz], s: [sx,sy,sz], c: "#rrggbb", hs: {...}, fx: "ripple", ch: [children] }
  // Boxes, cylinders and spheres are 1 unit wide, so "s" is the size in meters (a cylinder is [diameter, height, diameter]).
  // Template fields: w / d = footprint width and depth (m), hang = hangs from the ceiling, wall = mounts on a wall, my = default mount height (m).
  // The origin is the bottom center, the front faces +Z. For hang the origin is the top center, for wall it is the center of the back face.
  function q3sb(n, p, s, c, r) { var o = { k: "box", n: n, p: p, s: s, c: c }; if (r) o.r = r; return o; }
  function q3sc(n, p, s, c, r) { return { k: "cylinder", n: n, p: p, s: s, c: c, r: r }; }
  function q3sh(n, p, label) { return { k: "hotspot", n: n, p: p, hs: { size: .05, color: "#ffb020", label: label, invisible: true }, fx: "ripple" }; }   // template hotspots start invisible
  var Q3_HP = Math.PI / 2;
  // Soft self-glow keeps downward faces white under warm light
  function q3white(sp) { sp.lt = { glow: "#8d9299", glowI: .55 }; return sp; }
    // Plain task chair: flat seat, slim reclined backrest on a post, five-spoke base with casters.
    // Approx. 680 x 1100 x 680 mm (arms) / 560 x 1100 x 680 mm (armless).
    function q3ChairSpec(arms) {
      var ch = [
        q3sc("Central Hub", [0, .085, 0], [.09, .05, .09], "#2c3239"),
        q3sc("Gas Lift", [0, .29, 0], [.05, .30, .05], "#7a838d"),
        q3sb("Seat Mechanism", [0, .455, 0], [.24, .045, .22], "#22272d"),
        q3sh("Chair", [0, 1.15, 0], "Office Chair")
      ];
      for (var i = 0; i < 5; i++) {
        var a = i * Math.PI * 2 / 5, sx = Math.sin(a), cz = Math.cos(a);
        // Radial spoke, centred at half length
        ch.push(q3sb("Base Spoke " + (i + 1), [sx * .15, .07, cz * .15], [.04, .03, .30], "#3a424b", [0, a, 0]));
        ch.push(q3sc("Caster Stem " + (i + 1), [sx * .28, .075, cz * .28], [.03, .05, .03], "#555e68"));
        ch.push({ k: "sphere", n: "Caster Wheel " + (i + 1), p: [sx * .28, .03, cz * .28], s: [.055, .055, .055], c: "#15191e" });
      }
      ch.push(q3sb("Seat", [0, .5, .01], [.50, .07, .48], "#2b3239"));
      ch.push(q3sb("Seat Top", [0, .54, .01], [.46, .015, .44], "#3a434c"));
      ch.push(q3sb("Back Post", [0, .66, -.225], [.05, .26, .035], "#3a424b", [-.12, 0, 0]));
      ch.push(q3sb("Backrest", [0, .87, -.25], [.46, .46, .06], "#2b3239", [-.12, 0, 0]));
      if (arms) {
        [-1, 1].forEach(function (side) {
          var t = side < 0 ? " L" : " R";
          ch.push(q3sb("Arm Upright" + t, [side * .28, .65, -.02], [.035, .21, .035], "#3a424b"));
          ch.push(q3sb("Arm Pad" + t, [side * .28, .765, .03], [.07, .03, .26], "#15191e"));
        });
      }
      return { k: "group", ch: ch };
    }

  var Q3_TPL = [
    { id: "floor", cat: "Room", label: "Floor", w: 4, d: 4, root: { k: "group", ch: [q3sb("Slab", [0, .025, 0], [4, .05, 4], "#8a7f72")] } },
    { id: "wall", cat: "Room", label: "Wall", w: 3, d: .1, root: { k: "group", ch: [q3sb("Slab", [0, 1.35, 0], [3, 2.7, .1], "#c9ced3")] } },
    { id: "walldoor", cat: "Room", label: "Wall with door", w: 3, d: .1, root: { k: "group", ch: [
      q3sb("Left", [-.975, 1.35, 0], [1.05, 2.7, .1], "#c9ced3"), q3sb("Right", [.975, 1.35, 0], [1.05, 2.7, .1], "#c9ced3"),
      q3sb("Lintel", [0, 2.4, 0], [.9, .6, .1], "#c9ced3")] } },
    { id: "wallwindow", cat: "Room", label: "Wall with window", w: 3, d: .1, root: { k: "group", ch: [
      q3sb("Left", [-1.15, 1.35, 0], [.7, 2.7, .1], "#c9ced3"), q3sb("Right", [1.15, 1.35, 0], [.7, 2.7, .1], "#c9ced3"),
      q3sb("Sill", [0, .45, 0], [1.6, .9, .1], "#c9ced3"), q3sb("Lintel", [0, 2.4, 0], [1.6, .6, .1], "#c9ced3"),
      q3sb("Glass", [0, 1.5, 0], [1.6, 1.2, .02], "#9fd4ee")] } },
    { id: "desk", cat: "Furniture", label: "Desk", w: 1.6, d: .8, root: { k: "group", ch: [
      q3sb("Top", [0, .73, 0], [1.6, .04, .8], "#b08a62"),
      q3sb("Leg FL", [-.75, .355, .35], [.05, .71, .05], "#3b3f45"), q3sb("Leg FR", [.75, .355, .35], [.05, .71, .05], "#3b3f45"),
      q3sb("Leg BL", [-.75, .355, -.35], [.05, .71, .05], "#3b3f45"), q3sb("Leg BR", [.75, .355, -.35], [.05, .71, .05], "#3b3f45")] } },
    { id: "table", cat: "Furniture", label: "Table", w: 2.4, d: 1.2, root: { k: "group", ch: [
      q3sb("Top", [0, .725, 0], [2.4, .05, 1.2], "#a67c52"),
      q3sc("Leg FL", [-1.1, .35, .5], [.08, .7, .08], "#3b3f45"), q3sc("Leg FR", [1.1, .35, .5], [.08, .7, .08], "#3b3f45"),
      q3sc("Leg BL", [-1.1, .35, -.5], [.08, .7, .08], "#3b3f45"), q3sc("Leg BR", [1.1, .35, -.5], [.08, .7, .08], "#3b3f45")] } },
    { id: "office-chair", cat: "Furniture", label: "Office Chair (Arms)", w: .68, d: .68, root: q3ChairSpec(true) },
    { id: "office-chair-no-arms", cat: "Furniture", label: "Office Chair (No Arms)", w: .62, d: .68, root: q3ChairSpec(false) },
    { id: "monitor", cat: "AV", label: "Monitor", w: .9, d: .2, root: { k: "group", ch: [
      // Stand shortened by the user (base raised, panel unchanged); the whole set is lowered so the base sits on y = 0
      q3sb("Base", [0, .01, 0], [.3, .02, .2], "#2a2d31"), q3sb("Neck", [0, .11, -.03], [.05, .22, .04], "#2a2d31"),
      q3sb("Panel", [0, .36, 0], [.9, .52, .04], "#16191d"), q3sb("Screen", [0, .36, .0225], [.86, .48, .005], "#27506b"),
      q3sh("Power", [.38, .14, .045], "Monitor Power")] } },
    { id: "display", cat: "AV", label: "Display (wall mount)", w: 1.2, d: .06, wall: true, my: 1.4, root: { k: "group", ch: [
      q3sb("Panel", [0, 0, .025], [1.2, .7, .05], "#16191d"), q3sb("Screen", [0, 0, .052], [1.16, .66, .005], "#27506b"),
      q3sh("Power", [.5, -.3, .06], "Display Power")] } },
    // Black fixed web camera, front faces +Z.
    { id: "web-camera", cat: "AV", label: "Web Camera", w: .22, d: .08, wall: true, my: 2, root: { k: "group", ch: [
      q3sb("Housing", [0, 0, .025], [.22, .065, .05], "#17191d"), q3sb("Front Bezel", [0, 0, .052], [.214, .058, .006], "#080a0d"),
      q3sc("Lens Ring", [0, 0, .058], [.034, .008, .034], "#343a42", [Q3_HP, 0, 0]), q3sc("Lens", [0, 0, .063], [.023, .003, .023], "#050d18", [Q3_HP, 0, 0]),
      { k: "sphere", n: "Status LED", p: [.094, -.018, .058], s: [.006, .006, .006], c: "#39d98a" },
      q3sb("Mount", [0, -.047, .012], [.07, .018, .035], "#24282e"), q3sh("Camera", [0, .045, .025], "Web Camera") ] } },
    // Black PTZ remote camera inspired by the supplied Q-SYS/ QSC reference photo.
    // Wide low base, substantial side yokes, rounded optical head and concentric lens details.
    { id: "remote-camera", cat: "AV", label: "Remote Camera", w: .22, d: .20, my: 0, root: { k: "group", ch: [
      // Short PTZ camera: wide low base, squat swivel body, thick side arms, large lens barrel.
      q3sc("Base", [0, .03, 0], [.22, .06, .20], "#14171b"),
      q3sc("Base Rim", [0, .063, 0], [.19, .012, .17], "#2a3037"),
      q3sb("Front Panel", [0, .03, .097], [.11, .03, .008], "#1e2329"),
      { k: "sphere", n: "Status LED", p: [.04, .03, .102], s: [.01, .01, .006], c: "#39d98a" },
      q3sc("Swivel Body", [0, .10, -.005], [.15, .075, .14], "#1b1f25"),
      // Thin C-shaped arms: outer lower leg, curved top (stacked cylinders), tapering toward the lens
      // Arms sit flush against the lens barrel (barrel radius .0525 + half arm thickness .011)
      q3sb("Arm Left", [-.0645, .165, -.005], [.022, .11, .10], "#1b1f25"),
      q3sb("Arm Right", [.0645, .165, -.005], [.022, .11, .10], "#1b1f25"),
      q3sc("Arm Curve Left", [-.0645, .215, -.005], [.10, .022, .10], "#1b1f25", [0, 0, Q3_HP]),
      q3sc("Arm Curve Right", [.0645, .215, -.005], [.10, .022, .10], "#1b1f25", [0, 0, Q3_HP]),
      q3sc("Pivot Left", [-.0775, .215, 0], [.05, .004, .05], "#303943", [0, 0, Q3_HP]),
      q3sc("Pivot Right", [.0775, .215, 0], [.05, .004, .05], "#303943", [0, 0, Q3_HP]),
      q3sc("Lens Barrel", [0, .215, 0], [.105, .11, .105], "#0f1216", [Q3_HP, 0, 0]),
      q3sc("Lens Ring", [0, .215, .056], [.098, .012, .098], "#3a424b", [Q3_HP, 0, 0]),
      q3sc("Lens Bezel", [0, .215, .062], [.08, .008, .08], "#07090c", [Q3_HP, 0, 0]),
      q3sc("Optical Glass", [0, .215, .067], [.056, .008, .056], "#0a2236", [Q3_HP, 0, 0]),
      q3sh("Camera", [0, .30, 0], "Remote Camera") ] } },
    { id: "ceilmic-round", cat: "AV", label: "Ceiling Mic (Round)", w: .6, d: .6, hang: true, root: { k: "group", ch: [
      q3white(q3sc("Panel", [0, -.015, 0], [.6, .03, .6], "#f4f5f6")), q3white(q3sc("Grille", [0, -.032, 0], [.5, .005, .5], "#e9ebed")),
      q3sh("Mic", [0, -.07, 0], "Ceiling Mic")] } },
    { id: "ceilmic-square", cat: "AV", label: "Ceiling Mic (Square)", w: .6, d: .6, hang: true, root: { k: "group", ch: [
      q3white(q3sb("Panel", [0, -.015, 0], [.6, .03, .6], "#f4f5f6")), q3white(q3sb("Grille", [0, -.032, 0], [.5, .005, .5], "#e9ebed")),
      q3sh("Mic", [0, -.07, 0], "Ceiling Mic")] } },
    { id: "speaker", cat: "AV", label: "Speaker Box", w: .2, d: .2, root: { k: "group", ch: [
      q3sb("Body", [0, .15, 0], [.2, .3, .2], "#22262b"), q3sc("Cone", [0, .15, .1], [.14, .01, .14], "#555b63", [Q3_HP, 0, 0]),
      q3sh("Speaker", [0, .15, .115], "Speaker")] } }
  ];
  // Build a spec as real scene objects (they are saved like any other object)
  function q3BuildSpec(sp, parent) {
    var o = q3Create(sp.k, q3NewId("n"));
    q3.objs[o.userData.qid] = o;
    o.name = sp.n || "";
    if (sp.p) o.position.set(sp.p[0], sp.p[1], sp.p[2]);
    if (sp.r) o.rotation.set(sp.r[0], sp.r[1], sp.r[2]);
    if (sp.s) o.scale.set(sp.s[0], sp.s[1], sp.s[2]);
    if (sp.c) o.userData.qcolor = sp.c;
    if (sp.hs) o.userData.qhs = q3Clone(sp.hs);
    if (sp.fx) o.userData.qfx = { type: sp.fx };
    if (sp.lt) o.userData.qlight = q3Clone(sp.lt);
    parent.add(o);
    q3Look(o);
    (sp.ch || []).forEach(function (c) { q3BuildSpec(c, o); });
    return o;
  }
  // Semi-transparent preview that follows the pointer. It lives in the scene, not in the world, so it is never saved or picked.
  function q3BuildGhost(spec) {
    var T = q3.T, mat = new T.MeshBasicMaterial({ color: 0x43c5ff, transparent: true, opacity: .4, depthWrite: false });
    function build(sp) {
      var o, g;
      if (sp.k === "box") g = new T.BoxGeometry(1, 1, 1);
      else if (sp.k === "cylinder") g = new T.CylinderGeometry(.5, .5, 1, 24);
      else if (sp.k === "sphere") g = new T.SphereGeometry(.5, 16, 12);
      else if (sp.k === "plane") g = new T.PlaneGeometry(1, 1);
      else if (sp.k === "hotspot") g = new T.SphereGeometry(.03, 10, 8);
      if (g) { o = new T.Mesh(g, mat); o.raycast = function () {}; } else o = new T.Group();
      if (sp.p) o.position.set(sp.p[0], sp.p[1], sp.p[2]);
      if (sp.r) o.rotation.set(sp.r[0], sp.r[1], sp.r[2]);
      if (sp.s && sp.k !== "hotspot") o.scale.set(sp.s[0], sp.s[1], sp.s[2]);
      (sp.ch || []).forEach(function (c) { o.add(build(c)); });
      return o;
    }
    var root = build({ k: "group", ch: spec.ch });
    root.userData.qghostMat = mat;
    return root;
  }
  function q3Walls() {
    var out = [];
    Object.keys(q3.objs).forEach(function (id) {
      var o = q3.objs[id];
      if (o === q3.world || !q3Attached(o) || !q3Visible(o)) return;
      if (/^wall( |$)/i.test(o.name || "")) out.push(o);   // anything named "Wall ..." counts as a wall
    });
    return out;
  }
  // Ceiling height: the top of the highest wall, or 2.7 m when there is no wall
  function q3CeilingY() {
    var T = q3.T, y = 0;
    q3Walls().forEach(function (w) { var b = new T.Box3().setFromObject(w); if (!b.isEmpty()) y = Math.max(y, b.max.y); });
    return y > .5 ? y : 2.7;
  }
  // Height of the first surface below a point (0 when nothing is there)
  function q3SupportY(pt) {
    var T = q3.T, rc = new T.Raycaster(pt.clone(), new T.Vector3(0, -1, 0)), hits = rc.intersectObject(q3.world, true), i, ow;
    for (i = 0; i < hits.length; i++) {
      if (hits[i].object.userData && hits[i].object.userData.qhelper) continue;
      ow = q3Owner(hits[i].object);
      if (!ow || ow.userData.qkind === "hotspot" || !q3Visible(hits[i].object)) continue;
      return hits[i].point.y;
    }
    return 0;
  }
  // Look for a wall within reach in the four axis directions and put the back of the object against it
  function q3WallSnap(pos, d, w) {
    var T = q3.T, walls = q3Walls(), rc = new T.Raycaster(), org = pos.clone(), best = null;
    if (!walls.length) return null;
    org.y += .3;
    rc.far = Math.max(w, d) / 2 + .25;
    [[1, 0], [-1, 0], [0, 1], [0, -1]].forEach(function (v) {
      var dir = new T.Vector3(v[0], 0, v[1]), h;
      rc.set(org, dir);
      h = rc.intersectObjects(walls, true)[0];
      if (h && (!best || h.distance < best.dist)) best = { dist: h.distance, pt: h.point, dir: dir };
    });
    if (!best) return null;
    var f = best.dir.clone().negate(), p = pos.clone(), gap = d / 2 + .005;
    if (best.dir.x !== 0) p.x = best.pt.x + f.x * gap; else p.z = best.pt.z + f.z * gap;
    return { pos: p, yaw: Math.atan2(f.x, f.z) };
  }
  // Work out where and how the template would stand for the pointer position
  function q3TplSolve(ev) {
    var tp = q3.tplPlace, tpl = tp.tpl, T = q3.T, hits = q3Ray(ev), hit = null, i, ow, n, pos, yaw, snapped = false;
    for (i = 0; i < hits.length; i++) {
      if (hits[i].object.userData && hits[i].object.userData.qhelper) continue;   // markers and glows are not surfaces
      if (!q3Visible(hits[i].object)) continue;
      ow = q3Owner(hits[i].object);
      if (!ow || ow.userData.qkind === "hotspot") continue;
      hit = hits[i]; break;   // locked objects still count as surfaces: you can place things on a locked floor
    }
    if (hit) {
      pos = hit.point.clone();
      n = hit.face ? hit.face.normal.clone().transformDirection(hit.object.matrixWorld).normalize() : new T.Vector3(0, 1, 0);
      if (n.dot(q3.ray.ray.direction) > 0) n.negate();   // always the side facing the camera
    } else {
      pos = new T.Vector3(); n = new T.Vector3(0, 1, 0);
      if (!q3.ray.ray.intersectPlane(new T.Plane(new T.Vector3(0, 1, 0), 0), pos)) return null;
    }
    var f = new T.Vector3(n.x, 0, n.z), vertical = Math.abs(n.y) < .5 && f.lengthSq() > 1e-6, d = tpl.d || .5;
    yaw = tp.yaw * Q3_HP;
    if (vertical) {
      f.normalize();
      yaw = Math.atan2(f.x, f.z);   // the front faces away from the wall
      snapped = true;
      if (tpl.wall) pos.addScaledVector(f, .001);
      else { pos.addScaledVector(f, d / 2 + .005); pos.y = q3SupportY(pos); }
    } else if (tpl.wall) {
      pos.y += tpl.my || 1.2;
    } else if (!tpl.hang && q3.wallSnap) {
      var sn = q3WallSnap(pos, d, tpl.w || d);
      if (sn) { pos = sn.pos; yaw = sn.yaw; snapped = true; }
    }
    if (tpl.hang) pos.y = q3CeilingY();
    if (q3.snap && !snapped) { pos.x = Math.round(pos.x / q3.gridStep) * q3.gridStep; pos.z = Math.round(pos.z / q3.gridStep) * q3.gridStep; }
    return { pos: pos, yaw: yaw, snapped: snapped };
  }
  function q3StartPlaceTpl(tpl) {
    if (!q3 || !q3.ready) return;
    if (q3.run) q3SetRun(false);
    q3SetPlace(false);
    q3StopPlaceTpl(true);
    q3Select(null, false);
    var ghost = q3BuildGhost(tpl.root);
    ghost.visible = false;
    q3.scene.add(ghost);
    q3.tplPlace = { tpl: tpl, yaw: 0, ghost: ghost, ev: null };
    q3.ui.viewport.classList.add("placing");
    q3GizmoSync(); q3HudSync();
    q3Status("Placing " + tpl.label + ": click to place · T rotate 90° · G wall snap · Esc to end");
  }
  function q3StopPlaceTpl(silent) {
    var tp = q3 && q3.tplPlace;
    if (!tp) return;
    q3.tplPlace = null;
    q3.scene.remove(tp.ghost);
    tp.ghost.traverse(function (x) { if (x.geometry) x.geometry.dispose(); });
    tp.ghost.userData.qghostMat.dispose();
    q3.ui.viewport.classList.remove("placing");
    q3GizmoSync(); q3HudSync();
    if (!silent) q3Status("Ready");
  }
  function q3TplMove(ev) {
    var tp = q3.tplPlace;
    if (!tp) return;
    tp.ev = ev;
    var s = q3TplSolve(ev);
    if (!s) { tp.ghost.visible = false; return; }
    tp.ghost.visible = true;
    tp.ghost.position.copy(s.pos);
    tp.ghost.rotation.set(0, s.yaw, 0);
  }
  function q3TplRotate() {
    var tp = q3.tplPlace;
    if (!tp) return;
    tp.yaw = (tp.yaw + 1) % 4;
    if (tp.ev) q3TplMove(tp.ev);
    q3Status("Rotation " + (tp.yaw * 90) + "° (a wall overrides it while snapped)");
  }
  function q3SetWallSnap(on) {
    q3.wallSnap = on;
    if (q3.ui.wallBtn) q3.ui.wallBtn.classList.toggle("on", on);
    if (q3.tplPlace && q3.tplPlace.ev) q3TplMove(q3.tplPlace.ev);
    q3Status("Wall snap " + (on ? "on" : "off"));
  }
  function q3PlaceTemplate(ev) {
    var tp = q3.tplPlace, s = tp && q3TplSolve(ev);
    if (!s) return;
    if (tp.tpl.user) { var ut = tp.tpl.user; q3StopPlaceTpl(true); q3PlaceUserTemplate(ut, s); return; }   // library templates carry real records
    var o = q3BuildSpec(tp.tpl.root, q3.world);
    o.name = q3UniqueName(tp.tpl.label);
    q3.world.updateWorldMatrix(true, false);
    o.position.copy(q3.world.worldToLocal(s.pos.clone()));
    o.rotation.set(0, s.yaw, 0);
    o.updateMatrix();
    q3CollapseDeep(o, 0, 0);   // placed templates start collapsed in the tree
    q3Select(o, false);
    q3Commit(false);
    // Templates are single-shot: one menu selection creates one object, then returns to Select mode.
    q3StopPlaceTpl(true);
    q3Status("Placed " + o.name + (s.snapped ? " (snapped to a wall)" : "") + " · ready to select or edit");
  }
  // Generate a floor and three walls (the front is open so the default camera can see inside). The room is locked so it stays put.
  function q3AddRoom() {
    if (!q3 || !q3.ready) return;
    var txt = window.prompt("Room size: width x depth x height (meters)", "6 x 4 x 2.7");
    if (txt === null) return;
    var m = String(txt).match(/\d+(\.\d+)?/g), W, D, H;
    if (!m || m.length < 3) { q3Status("Enter three numbers, for example 6 x 4 x 2.7", true); return; }
    W = +m[0]; D = +m[1]; H = +m[2];
    if (!(W > 0.5 && D > 0.5 && H > 0.5) || W > 200 || D > 200 || H > 50) { q3Status("The room size is out of range (0.5 to 200 m).", true); return; }
    var wc = "#c9ced3", t = .1;
    var room = q3BuildSpec({ k: "group", ch: [
      q3sb("Floor", [0, -t / 2, -t / 2], [W + 2 * t, t, D + t], "#8a7f72"),
      q3sb("Wall Back", [0, H / 2, -D / 2 - t / 2], [W + 2 * t, H, t], wc),
      q3sb("Wall Left", [-W / 2 - t / 2, H / 2, 0], [t, H, D], wc),
      q3sb("Wall Right", [W / 2 + t / 2, H / 2, 0], [t, H, D], wc)] }, q3.world);
    room.name = q3UniqueName("Room");
    room.userData.qlock = true;
    q3CollapseDeep(room, 0, 0);
    q3Select(room, false);
    q3Commit(false);
    q3Frame(room);
    q3Status(room.name + " created and locked (L to unlock). Pick a template and click inside to place it.");
  }

  // ---------- first-person room exploration ----------
  function q3WalkStart() {
    var me = q3, dom = me && me.renderer && me.renderer.domElement;
    if (!me || !me.ready || me.run || !dom) return;
    if (me.walk) { q3WalkStop(true); return; }
    if (me.plan2d) q3SetPlan(false);
    var dir = me.camera.getWorldDirection(new me.T.Vector3()).normalize(), yaw = Math.atan2(dir.x, dir.z);
    var center = me.orbit.target.clone();
    me.walk = { yaw: yaw, pitch: Math.asin(Math.max(-.95, Math.min(.95, dir.y))), keys: {}, last: performance.now() };
    me.orbit.enabled = false;
    me.camera.position.set(center.x - Math.sin(yaw) * 1.5, 1.6, center.z - Math.cos(yaw) * 1.5);
    me.walk.eyeY = 1.6;
    me.ui.walkBtn.classList.add("on");
    me.ui.viewport.classList.add("qb3d-walking");
    me.camera.lookAt(me.camera.position.clone().add(dir));
    q3HudSync();
    if (dom.requestPointerLock) {
      try { var r = dom.requestPointerLock(); if (r && r.catch) r.catch(function () { q3Status("Walk mode · click the 3D view to capture the mouse. WASD to move, Esc to exit."); }); } catch (e) {}
    }
    q3Status("Walk mode · click the 3D view to capture the mouse · WASD move · double-click to walk there · Shift faster · Esc exit");
  }
  function q3WalkStop(release) {
    var me = q3; if (!me || !me.walk) return;
    me.walk = null;
    me.orbit.enabled = true;
    if (me.ui.walkBtn) me.ui.walkBtn.classList.remove("on");
    if (me.ui.viewport) me.ui.viewport.classList.remove("qb3d-walking");
    if (release !== false && document.pointerLockElement === me.renderer.domElement && document.exitPointerLock) document.exitPointerLock();
    if (me.orbit) me.orbit.update();
    q3HudSync();
    q3Status("Orbit mode · drag to look around");
  }
  function q3WalkTick() {
    var me = q3, w = me && me.walk; if (!w) return;
    var now = performance.now(), dt = Math.min(.05, Math.max(0, (now - w.last) / 1000)); w.last = now;
    var f = new me.T.Vector3(Math.sin(w.yaw), 0, Math.cos(w.yaw)), r = new me.T.Vector3(f.z, 0, -f.x), move = new me.T.Vector3();
    if (w.keys.KeyW || w.keys.ArrowUp) move.add(f);
    if (w.keys.KeyS || w.keys.ArrowDown) move.sub(f);
    if (w.keys.KeyD || w.keys.ArrowRight) move.add(r);
    if (w.keys.KeyA || w.keys.ArrowLeft) move.sub(r);
    if (move.lengthSq()) { w.goto = null; me.camera.position.addScaledVector(move.normalize(), dt * (w.keys.ShiftLeft || w.keys.ShiftRight ? 4.5 : 2.2)); }   // keys cancel a double-click walk
    if (w.goto) {   // glide toward the double-clicked point: fast when far, easing in near the end
      var cp0 = me.camera.position, gx = w.goto.x - cp0.x, gz = w.goto.z - cp0.z, gd = Math.sqrt(gx * gx + gz * gz), gs = Math.min(5, Math.max(1.4, gd * 1.7)) * dt;
      if (gd <= gs) { cp0.x = w.goto.x; cp0.z = w.goto.z; w.goto = null; }
      else { cp0.x += gx / gd * gs; cp0.z += gz / gd * gs; }
    }
    me.camera.position.y = w.eyeY;
    var cp = Math.cos(w.pitch), look = new me.T.Vector3(Math.sin(w.yaw) * cp, Math.sin(w.pitch), Math.cos(w.yaw) * cp);
    me.camera.lookAt(me.camera.position.clone().add(look));
    me.orbit.target.copy(me.camera.position).addScaledVector(look, 1.5);
  }
  // Double-click in Walk mode: find the surface under the pointer and walk there (stopping short of walls, furniture and other upright things)
  function q3WalkGoTo(ev, locked) {
    var me = q3, w = me && me.walk; if (!w) return;
    var T = me.T, dom = me.renderer.domElement, rect = dom.getBoundingClientRect();
    me.ptr.set(locked ? 0 : ((ev.clientX - rect.left) / rect.width) * 2 - 1, locked ? 0 : -((ev.clientY - rect.top) / rect.height) * 2 + 1);
    me.ray.setFromCamera(me.ptr, me.camera);
    var hits = me.ray.intersectObject(me.world, true), hit = null, i, ow, cam = me.camera.position, pt = null, floor = false;
    for (i = 0; i < hits.length; i++) {
      if (hits[i].object.userData && hits[i].object.userData.qhelper) continue;
      if (!q3Visible(hits[i].object)) continue;
      ow = q3Owner(hits[i].object);
      if (!ow || ow.userData.qkind === "hotspot") continue;
      hit = hits[i]; break;
    }
    if (hit) {
      pt = hit.point.clone();
      var n = hit.face ? hit.face.normal.clone().transformDirection(hit.object.matrixWorld).normalize() : new T.Vector3(0, 1, 0);
      floor = n.y > .7 && pt.y < .5;   // a floor-level surface can be walked onto; everything else is an obstacle
    } else {
      var d = me.ray.ray.direction, fp = new T.Vector3();
      if (d.y < -.02 && me.ray.ray.intersectPlane(new T.Plane(new T.Vector3(0, 1, 0), 0), fp)) { pt = fp; floor = true; }   // empty floor below the horizon
      else { pt = cam.clone().addScaledVector(new T.Vector3(d.x, 0, d.z).normalize(), 3); floor = true; }                  // nothing hit: step 3 m ahead
    }
    var hx = pt.x - cam.x, hz = pt.z - cam.z, hd = Math.sqrt(hx * hx + hz * hz);
    if (hd < .05) return;
    var stop = floor ? 0 : .6, go = Math.max(0, hd - stop);
    if (go < .05) { q3Status("Walk mode · already next to it"); return; }
    w.goto = { x: cam.x + hx / hd * go, z: cam.z + hz / hd * go };
    q3Status("Walk mode · walking there (any move key stops)");
  }
  function q3WalkPointer(ev) {
    var me = q3, w = me && me.walk;
    if (!w || document.pointerLockElement !== me.renderer.domElement) return false;
    w.yaw -= (ev.movementX || 0) * .0022;
    w.pitch = Math.max(-1.15, Math.min(1.15, w.pitch - (ev.movementY || 0) * .0022));
    ev.preventDefault();
    return true;
  }

  // ---------- floor planner: 2D plan, wall drawing, direct drag, cutaway ----------
  function q3SetPlan(on) {
    var me = q3, T = me.T;
    if (on && me.walk) q3WalkStop(true);
    me.plan2d = on;
    q3View(on ? "top" : "iso");
    me.orbit.enableRotate = !on;
    me.orbit.mouseButtons.LEFT = on ? T.MOUSE.PAN : T.MOUSE.ROTATE;
    me.orbit.touches.ONE = on ? T.TOUCH.PAN : T.TOUCH.ROTATE;
    if (me.ui.planBtn) me.ui.planBtn.textContent = on ? "3D" : "2D";
    if (!on) q3DrawStop();
  }
  // Point on a horizontal plane under the pointer
  function q3PlanePoint(ev, y) {
    q3Ray(ev);
    return q3.ray.ray.intersectPlane(new q3.T.Plane(new q3.T.Vector3(0, 1, 0), -y), new q3.T.Vector3());
  }
  function q3DrawStart() {
    var me = q3;
    if (!me.ready || me.run) return;
    if (me.draw) { q3DrawStop(); return; }
    q3StopPlaceTpl(true); q3Select(null, false); q3SetPlan(true);
    var line = new me.T.Line(new me.T.BufferGeometry(), new me.T.LineBasicMaterial({ color: 0x2f9bff, depthTest: false }));
    var tag = el("div");
    tag.style.cssText = "position:absolute;display:none;pointer-events:none;padding:2px 8px;border-radius:4px;background:#2f9bff;color:#fff;font-size:12px;z-index:5";
    line.renderOrder = 30; line.frustumCulled = false;
    me.scene.add(line); me.ui.viewport.appendChild(tag);
    me.draw = { pts: [], line: line, tag: tag };
    me.ui.drawBtn.classList.add("on");
    q3Status("Click to place wall corners. Click the first corner to close the room. Esc / Enter to finish.");
  }
  function q3DrawStop() {
    var d = q3 && q3.draw;
    if (!d) return;
    q3.draw = null;
    q3.scene.remove(d.line); d.line.geometry.dispose(); d.line.material.dispose(); d.tag.remove();
    q3.ui.drawBtn.classList.remove("on");
    q3Status("Ready");
  }
  // Snap to 0.1 m and straighten nearly horizontal / vertical segments
  function q3DrawPoint(ev) {
    var p = q3PlanePoint(ev, 0), d = q3.draw, a = d.pts[d.pts.length - 1], f = d.pts[0];
    if (!p) return null;
    p.x = Math.round(p.x * 10) / 10; p.z = Math.round(p.z * 10) / 10;
    if (a && !ev.shiftKey) {
      if (Math.abs(p.x - a.x) < Math.abs(p.z - a.z) * .14) p.x = a.x;
      else if (Math.abs(p.z - a.z) < Math.abs(p.x - a.x) * .14) p.z = a.z;
    }
    if (d.pts.length > 2 && Math.hypot(p.x - f.x, p.z - f.z) < .25) p.copy(f);
    return p;
  }
  function q3DrawMove(ev) {
    var d = q3.draw, p = q3DrawPoint(ev);
    if (!p) return;
    d.line.geometry.setFromPoints(d.pts.concat([p]).map(function (v) { return new q3.T.Vector3(v.x, .02, v.z); }));
    var a = d.pts[d.pts.length - 1], r = q3.ui.viewport.getBoundingClientRect();
    d.tag.style.display = a ? "block" : "none";
    if (a) {
      d.tag.textContent = Math.hypot(p.x - a.x, p.z - a.z).toFixed(2) + " m";
      d.tag.style.left = (ev.clientX - r.left + 14) + "px"; d.tag.style.top = (ev.clientY - r.top + 14) + "px";
    }
  }
  function q3DrawClick(ev) {
    var d = q3.draw, p = q3DrawPoint(ev), a = d.pts[d.pts.length - 1];
    if (!p) return;
    if (a) {
      var dx = p.x - a.x, dz = p.z - a.z, len = Math.hypot(dx, dz);
      if (len < .1) return;
      var w = q3BuildSpec(q3sb("Wall", [(a.x + p.x) / 2, 1.35, (a.z + p.z) / 2], [len + .1, 2.7, .1], "#c9ced3", [0, -Math.atan2(dz, dx), 0]), q3.world);
      w.name = q3UniqueName("Wall"); w.userData.qlock = true;
      q3Commit(false);
    }
    var closed = d.pts.length > 2 && p.equals(d.pts[0]);
    d.pts.push(p);
    if (closed) { q3DrawFloor(d.pts.slice(0, -1)); q3DrawStop(); }
  }
  // Fill a right-angled outline (rectangle, L shape ...) with floor slabs
  function q3DrawFloor(pts) {
    var square = pts.every(function (a, i) { var b = pts[(i + 1) % pts.length]; return a.x === b.x || a.z === b.z; });
    if (!square) { q3Status("Walls created. Auto floor supports right angles only; add a Floor from + Add.", true); return; }
    function uniq(k) { return pts.map(function (p) { return p[k]; }).sort(function (a, b) { return a - b; }).filter(function (v, i, l) { return !i || v !== l[i - 1]; }); }
    function inside(x, z) {
      var c = false;
      pts.forEach(function (a, i) {
        var b = pts[(i + 1) % pts.length];
        if ((a.z > z) !== (b.z > z) && x < (b.x - a.x) * (z - a.z) / (b.z - a.z) + a.x) c = !c;
      });
      return c;
    }
    var xs = uniq("x"), zs = uniq("z"), slabs = [];
    for (var j = 0; j < zs.length - 1; j++) for (var i = 0; i < xs.length - 1; i++) {
      var w = xs[i + 1] - xs[i], h = zs[j + 1] - zs[j], cx = xs[i] + w / 2, cz = zs[j] + h / 2;
      if (inside(cx, cz)) slabs.push(q3sb("Slab", [cx, -.05, cz], [w, .1, h], "#8a7f72"));
    }
    var f = q3BuildSpec({ k: "group", ch: slabs }, q3.world);
    f.name = q3UniqueName("Floor"); f.userData.qlock = true;
    q3CollapseDeep(f, 0, 0);
    q3Commit(false);
    q3Status("Room created. Add furniture from + Add.");
  }
  // ---------- snap to other objects: faces butt against or line up with the faces of nearby objects ----------
  // Candidates are leaf objects (not Groups, lights, hotspots or the floor), measured once when the drag starts.
  function q3SnapBegin(o, pos0) {
    var T = q3.T, cands = [];
    Object.keys(q3.objs).forEach(function (id) {
      var c = q3.objs[id], k = c.userData && c.userData.qkind;
      if (!c || c === o || c === q3.world || k === "group" || k === "hotspot" || c.userData.qspot || c.visible === false) return;
      if (q3IsDescendant(c, o) || q3IsDescendant(o, c)) return;
      for (var p = c; p && p !== q3.world; p = p.parent) if (/^(floor|slab)/i.test(p.name || "")) return;   // floor slabs would only add noise
      var b = new T.Box3().setFromObject(c);
      if (!b.isEmpty()) cands.push({ n: c.name || "object", b: b });
    });
    var d = q3.camera && q3.orbit ? q3.camera.position.distanceTo(q3.orbit.target) : 5;
    return { cands: cands, box0: new T.Box3().setFromObject(o), pos0: pos0.clone(), thr: Math.max(.04, Math.min(.3, d * .012)) };
  }
  // Moves p (world position) onto the nearest face of a candidate along the given axes ("x", "z", "xz", "xyz"). Returns the object name or "".
  function q3SnapApply(sn, p, axes) {
    if (!sn || !sn.cands.length) return "";
    var b = sn.box0.clone().translate(p.clone().sub(sn.pos0)), name = "";
    axes.split("").forEach(function (a) {
      var others = ["x", "y", "z"].filter(function (k) { return k !== a; }), best = null;
      sn.cands.forEach(function (c) {
        for (var i = 0; i < 2; i++) if (b.min[others[i]] > c.b.max[others[i]] + sn.thr || b.max[others[i]] < c.b.min[others[i]] - sn.thr) return;   // too far away on the other axes
        [c.b.max[a] - b.min[a], c.b.min[a] - b.max[a], c.b.min[a] - b.min[a], c.b.max[a] - b.max[a]].forEach(function (dl) {
          if (Math.abs(dl) < sn.thr && (!best || Math.abs(dl) < Math.abs(best.d))) best = { d: dl, n: c.n };
        });
      });
      if (best) { p[a] += best.d; b.translate(new q3.T.Vector3(a === "x" ? best.d : 0, a === "y" ? best.d : 0, a === "z" ? best.d : 0)); name = best.n; }
    });
    return name;
  }
  // ---------- measure: from one object to another (right-click > Measure distance) ----------
  function q3MeasureClear() {
    var me = q3;
    if (!me || !me.measureGrp) return;
    me.scene.remove(me.measureGrp);
    me.measureGrp.traverse(function (c) { if (c.geometry) c.geometry.dispose(); if (c.material) { if (c.material.map) c.material.map.dispose(); c.material.dispose(); } });
    me.measureGrp = null;
  }
  function q3MeasureStart(a) {
    q3MeasureClear(); q3.measure = { a: a };
    q3Status("MEASURE · from " + (a.name || "object") + " · click the second object (Esc cancels)");
  }
  function q3MeasureLabel(text, color, pos) {
    var T = q3.T, cv = document.createElement("canvas"), x;
    cv.width = 320; cv.height = 72; x = cv.getContext("2d");
    x.fillStyle = "rgba(8,16,22,.88)"; x.strokeStyle = color; x.lineWidth = 4;
    x.beginPath(); x.rect(3, 3, 314, 66); x.fill(); x.stroke();
    x.fillStyle = color; x.font = "700 38px system-ui, sans-serif"; x.textAlign = "center"; x.textBaseline = "middle"; x.fillText(text, 160, 38);
    var tex = new T.CanvasTexture(cv); tex.colorSpace = T.SRGBColorSpace;
    var sp = new T.Sprite(new T.SpriteMaterial({ map: tex, depthTest: false, transparent: true, sizeAttenuation: false }));
    sp.scale.set(.2, .045, 1); sp.renderOrder = 1000; sp.position.copy(pos);
    return sp;
  }
  function q3MeasureFinish(a, b) {
    var me = q3, T = me.T, A = new T.Box3().setFromObject(a), B = new T.Box3().setFromObject(b);
    me.measure = null;
    if (A.isEmpty() || B.isEmpty()) { q3Status("Measure: an object has no size to measure.", true); return; }
    var pa = new T.Vector3(), pb = new T.Vector3(), gap = {};
    ["x", "y", "z"].forEach(function (k) {   // nearest points of the two boxes (the middle of the overlap where they overlap)
      if (A.max[k] < B.min[k]) { pa[k] = A.max[k]; pb[k] = B.min[k]; }
      else if (B.max[k] < A.min[k]) { pa[k] = A.min[k]; pb[k] = B.max[k]; }
      else { var m = (Math.max(A.min[k], B.min[k]) + Math.min(A.max[k], B.max[k])) / 2; pa[k] = pb[k] = m; }
      gap[k] = Math.abs(pb[k] - pa[k]);
    });
    function mm(v) { return Math.round(v * 1000) + " mm"; }
    var dist = pa.distanceTo(pb), cd = A.getCenter(new T.Vector3()).distanceTo(B.getCenter(new T.Vector3()));
    q3MeasureClear();
    var g = me.measureGrp = new T.Group(), cols = { x: "#ff7a7a", y: "#7ddc7d", z: "#6fb5ff" }, cur = pa.clone();
    function seg(p, q, color) {
      var ln = new T.Line(new T.BufferGeometry().setFromPoints([p.clone(), q.clone()]), new T.LineBasicMaterial({ color: color, depthTest: false, transparent: true }));
      ln.renderOrder = 999; g.add(ln);
    }
    ["x", "y", "z"].forEach(function (k) {   // the distance split into its X / Y / Z parts, in the axis colors
      if (gap[k] < 1e-4) return;
      var nx = cur.clone(); nx[k] = pb[k];
      seg(cur, nx, cols[k]);
      g.add(q3MeasureLabel(k.toUpperCase() + " " + mm(gap[k]), cols[k], cur.clone().add(nx).multiplyScalar(.5)));
      cur = nx;
    });
    seg(pa, pb, "#ffd25a");
    g.add(q3MeasureLabel(mm(dist), "#ffd25a", pa.clone().add(pb).multiplyScalar(.5)));
    me.scene.add(g);
    q3Status("Measure " + (a.name || "object") + " \u2194 " + (b.name || "object") + " · gap " + mm(dist) + " (X " + mm(gap.x) + " · Y " + mm(gap.y) + " · Z " + mm(gap.z) + ") · centers " + mm(cd) + " · Esc clears");
  }
  // Double-click or Alt + click on a locked object opens it for editing (Alt picks the single part)
  function q3OpenLockedAt(ev) {
    var me = q3;
    if (me.run || me.place || me.tplPlace || me.panKey || me.measure || ev.button !== 0 || ev.ctrlKey || ev.metaKey) return false;
    var now = performance.now(), last = me.lastDown; me.lastDown = { t: now, x: ev.clientX, y: ev.clientY };
    var dbl = last && now - last.t < 500 && Math.hypot(ev.clientX - last.x, ev.clientY - last.y) < 8;
    if (!dbl && !ev.altKey) return false;
    var pk = q3Pick(ev, false, false);
    if (!pk || !q3IsLocked(pk.owner)) return false;
    me.lastDown = null;
    q3EditLocked(q3PickTarget(pk, ev));
    return true;
  }
  // Drag objects along the floor with the Select tool
  function q3MoveDown(ev) {
    var me = q3;
    if (me.run || me.place || me.tplPlace || me.panKey || me.measure || me.tool !== "select" || ev.button !== 0) return false;
    var pk = q3Pick(ev, false, true);
    if (!pk) return false;
    var o = q3PickTarget(pk, ev);
    for (var n = pk.owner; n; n = n.parent) if (n === me.tempEdit) { o = n; break; }   // keep dragging the opened object
    if (!o || q3IsLocked(o)) return false;
    var ctrl = ev.ctrlKey || ev.metaKey;   // Ctrl / Cmd: a click adds / removes the object in the selection, a drag moves it straight up / down
    var added = false;
    if (!ctrl) q3Select(o, false); else if (q3SelList().indexOf(o) < 0) { q3SelToggle(o); added = true; }
    var hit = q3PlanePoint(ev, pk.point.y);
    if (!hit) return false;
    var start = o.getWorldPosition(new me.T.Vector3());
    var vplane = null, vy = 0;
    if (ctrl) {   // vertical drag plane through the grab point, facing the camera horizontally
      var cd = me.camera.getWorldDirection(new me.T.Vector3()); cd.y = 0;
      if (cd.lengthSq() < 1e-6) cd.set(0, 0, 1);
      vplane = new me.T.Plane().setFromNormalAndCoplanarPoint(cd.normalize(), pk.point);
      q3Ray(ev); var vh = me.ray.ray.intersectPlane(vplane, new me.T.Vector3());
      if (!vh) return false;
      vy = start.y - vh.y;
    }
    me.move = { ctrl: ctrl, added: added, vplane: vplane, vy: vy, o: o, y: pk.point.y, off: start.clone().sub(hit), sy: start.y, sx: start.x, sz: start.z, x: ev.clientX, z: ev.clientY, on: false, snap: q3SnapBegin(o, start) };
    return true;
  }
  function q3MoveDrag(ev) {
    var m = q3.move;
    if (!m.on && Math.hypot(ev.clientX - m.x, ev.clientY - m.z) < 5) return;
    if (m.ctrl) {   // Ctrl + drag: up / down only, X and Z stay where they were
      q3Ray(ev);
      var vp = q3.ray.ray.intersectPlane(m.vplane, new q3.T.Vector3());
      if (!vp) return;
      m.on = true;
      var wp = new q3.T.Vector3(m.sx, vp.y + m.vy, m.sz);
      if (q3.snap) wp.y = Math.round(wp.y / q3.gridStep) * q3.gridStep;
      if (q3.magnet && !ev.altKey) { var vhit = q3SnapApply(m.snap, wp, "y"); if (vhit) q3Status("Snapped to " + vhit); }
      m.o.parent.updateWorldMatrix(true, false);
      m.o.position.copy(m.o.parent.worldToLocal(wp));
      q3.outlineDirty = true; q3SyncFields();
      return;
    }
    var p = q3PlanePoint(ev, m.y);
    if (!p) return;
    m.on = true;
    p.add(m.off); p.y = m.sy;
    if (q3.snap) { p.x = Math.round(p.x / q3.gridStep) * q3.gridStep; p.z = Math.round(p.z / q3.gridStep) * q3.gridStep; }
    var axes = "xz";
    if (ev.shiftKey) {   // Shift: keep the move on the axis the pointer travelled furthest along
      if (Math.abs(p.x - m.sx) >= Math.abs(p.z - m.sz)) { p.z = m.sz; axes = "x"; } else { p.x = m.sx; axes = "z"; }
    }
    if (q3.magnet && !ev.altKey) { var hit = q3SnapApply(m.snap, p, axes); if (hit) q3Status("Snapped to " + hit); }   // Alt: no snapping
    m.o.parent.updateWorldMatrix(true, false);
    m.o.position.copy(m.o.parent.worldToLocal(p));
    q3.outlineDirty = true; q3SyncFields();
  }
  function q3MoveUp() {
    var m = q3.move;
    q3.move = null; q3.orbit.enabled = true;
    if (m.on) q3Commit(true);
    else if (m.ctrl && !m.added) q3SelToggle(m.o);   // Ctrl + click on a selected object removes it (a newly added one was already added on pointer down)
  }
  // Hide the walls between the camera and the room (3D view)
  function q3CutTick() {
    var me = q3, walls = [], mid = new me.T.Vector3();
    me.world.traverse(function (o) { if (/^Wall/.test(o.name) && !(o.parent && /^Wall/.test(o.parent.name))) walls.push(o); });
    var list = walls.map(function (o) {
      var box = new me.T.Box3().setFromObject(o), c = box.getCenter(new me.T.Vector3());
      mid.add(c);
      return { o: o, c: c };
    });
    mid.divideScalar(list.length || 1);
    list.forEach(function (w) {
      var m = w.o.isMesh ? w.o : w.o.children[0], hide = false;
      if (!m) return;
      if (me.cutaway && !me.plan2d && list.length > 2) {
        var n = new me.T.Vector3(0, 0, 1).applyQuaternion(m.getWorldQuaternion(new me.T.Quaternion()));
        if (n.dot(w.c.clone().sub(mid)) < 0) n.negate();
        hide = n.dot(me.camera.position.clone().sub(w.c)) > 0;
      }
      if (hide === !!w.o.userData.qcut) return;
      w.o.userData.qcut = hide;
      w.o.traverse(function (x) { if (x.isMesh) x.layers.set(hide ? 1 : 0); });
    });
  }

  // ---------- picking ----------
  function q3Ray(ev) {
    var rect = q3.renderer.domElement.getBoundingClientRect();
    q3.ptr.set(((ev.clientX - rect.left) / rect.width) * 2 - 1, -((ev.clientY - rect.top) / rect.height) * 2 + 1);
    q3.ray.setFromCamera(q3.ptr, q3.camera);
    return q3.ray.intersectObject(q3.world, true);
  }
  // Hotspot markers are drawn on top, so they win over surfaces behind them
  function q3Pick(ev, skipHotspots, skipLocked) {
    var hits = q3Ray(ev), best = null, i, ow;
    for (i = 0; i < hits.length; i++) {
      if (!q3Visible(hits[i].object)) continue;
      ow = q3Owner(hits[i].object);
      if (!ow) continue;
      if (skipLocked && q3IsLocked(ow)) continue;
      if (ow.userData.qkind === "hotspot") { if (skipHotspots) continue; return { owner: ow, point: hits[i].point, uv: hits[i].uv }; }
      if (!best) best = { owner: ow, point: hits[i].point, uv: hits[i].uv };
    }
    return best;
  }
  // ---------- Q-SYS control binding (sent in Run Test) ----------
  // ---------- macro recording ----------
  function q3RecordStart() {
    var me = q3;
    if (me.macroDirty) { q3Status("Save or Revert the current macro first.", true); return; }
    if (!confirm("Record in Run Test? Your actions will operate the Core. Press Esc to finish.")) return;
    q3MacroStop(); q3SetRun(true);
    if (!me.run) return;
    me.rec = { steps: [], last: 0 };
    q3MacroPanel(false);
    q3Status("● RECORDING — press Esc to finish");
  }
  function q3RecordStep(step, at, end) {
    var r = q3.rec;
    step.start = "after"; step.delay = r.last ? Math.max(0, Math.round(at - r.last)) : 0;
    r.last = end || at; r.steps.push(step);
  }
  function q3RecordSend(p) {
    var r = q3 && q3.rec; if (!r) return;
    var as = ["Position", "Value", "String", "Bool"].filter(function (k) { return p[k] !== undefined; })[0]; if (!as) return;
    var v = as === "Bool" ? (p[as] ? "1" : "0") : String(p[as]), now = Date.now(), prev = r.steps[r.steps.length - 1];
    // Merge the stream of values from one knob / fader drag
    if (prev && as !== "Bool" && prev.comp === p.component && prev.ctl === p.control && now - r.last < 400) { prev.value = v; r.last = now; return; }
    q3RecordStep({ type: "send", comp: p.component, ctl: p.control, mode: "set", value: v, as: as }, now);
  }
  function q3RecordCamera(t0) {
    var r = q3 && q3.rec; if (!r) return;
    var c = q3.camera.position, t = q3.orbit.target, now = Date.now();
    var pos = [q3r(c.x), q3r(c.y), q3r(c.z)], tg = [q3r(t.x), q3r(t.y), q3r(t.z)];
    var key = String(pos) + "|" + String(tg);
    if (key === r.view) return;   // a click without camera movement
    r.view = key;
    q3RecordStep({ type: "camera", pos: pos, target3: tg, dur: Math.max(300, now - t0) }, t0, now);
  }
  function q3RecordStop() {
    var me = q3, r = me.rec; me.rec = null;
    if (!r.steps.length) { setTimeout(function () { q3Status("Nothing was recorded."); }, 0); return; }
    var m = q3MacroNew(); m.name = "Recorded " + m.id; m.steps = r.steps;
    me.macroSel = m.id; me.macroDraft = null; q3MacroSaved();
    setTimeout(function () { if (q3 === me) { q3MacroPanel(true); q3Status("Recorded " + r.steps.length + " steps"); } }, 0);
  }
  function q3Post(payload) {
    q3RecordSend(payload);
    return fetch("api/set", { method: "POST", credentials: "same-origin", headers: { "Content-Type": "application/json" }, body: JSON.stringify(payload) })
      .then(function (r) { if (!r.ok) return r.text().then(function (t) { throw new Error(t || ("HTTP " + r.status)); }); });
  }
  function q3BindIsPct(b) {
    return Object.keys(q3.objs).some(function (id) { var u = q3.objs[id].userData; return u.qbind === b && q3IsPct(u.qdisplay); });
  }
  function q3Fire(b, phase) {
    if (!b || !b.comp || !b.ctl || b.mode === "none" || b.mode === "rotary" || b.mode === "input") return Promise.resolve();
    if (b.mode === "set" && !String(b.value == null ? "" : b.value).trim()) { q3Status("Set value: enter a value first", true); return Promise.resolve(); }
    var payload = { component: b.comp, control: b.ctl }, mode = b.mode || "toggle", send;
    if (mode === "press") { payload.Bool = phase === "down"; send = q3Post(payload); }
    else if (phase === "up") return Promise.resolve();
    else if (mode === "set") {
      var n = Number(b.value);
      if (String(b.value).trim() !== "" && isFinite(n) && q3BindIsPct(b)) payload.Position = Math.max(0, Math.min(1, n / 100));
      else if (String(b.value).trim() !== "" && isFinite(n)) payload.Value = n; else payload.String = String(b.value == null ? "" : b.value);
      send = q3Post(payload);
    } else {
      send = getJson("api/components?names=" + encodeURIComponent(b.comp)).then(function (list) {
        var c = (list || []).filter(function (x) { return x.Name === b.comp; })[0];
        var st = c && (c.controls || []).filter(function (k) { return k.Name === b.ctl; })[0];
        if (!st) throw new Error("Control not found");
        var cur = st.Bool != null ? !!st.Bool : (st.Boolean != null ? !!st.Boolean : Number(st.Value != null ? st.Value : st.Position) >= .5);
        payload.Bool = !cur;
        return q3Post(payload);
      });
    }
    return send.then(function () { q3Status("Sent " + b.comp + " / " + b.ctl + " (" + mode + ")"); })
      .catch(function (e) { q3Status("Send failed: " + e.message, true); });
  }

  // ---------- rotary drag (Run Test): up / right raises the value ----------
  function q3DialSend(dial) {
    if (dial.busy || dial.next === null) return;
    var b = dial.o.userData.qbind, v = dial.next;
    dial.next = null; dial.busy = true;
    var payload = { component: b.comp, control: b.ctl };
    if (q3IsPct(dial.o.userData.qdisplay)) payload.Position = Math.max(0, Math.min(1, v / 100)); else payload.Value = v;
    q3Post(payload)
      .then(function () { q3Status("Sent " + b.comp + " / " + b.ctl + " = " + v); })
      .catch(function (e) { q3Status("Send failed: " + e.message, true); })
      .then(function () { dial.busy = false; q3DialSend(dial); });
  }
  // The fader / knob panel under the pointer when it has no Q-SYS control (component + control) to send to
  function q3LocalDialAt(ev) {
    var pk = q3Pick(ev, false), o = pk && pk.owner, d = o && o.userData && o.userData.qdisplay, b = o && o.userData && o.userData.qbind;
    if (!d || o.userData.qkind !== "ui" || ["fader-h", "fader-v", "knob"].indexOf(d.type) < 0 || d.direction === "read") return null;
    if (b && b.mode !== "none" && b.comp && b.ctl) return null;
    return q3UiControlHit(o, pk.uv) ? o : null;
  }
  function q3DialMove(dial, ev) {
    if (!dial.active) {
      // Dead zone: small pointer movement is a click (value input), not a drag. Nothing is changed or sent until the pointer really moves.
      if (Math.hypot(ev.clientX - dial.x, ev.clientY - dial.y) < (dial.touch ? 14 : 8)) return;
      dial.active = true; dial.x = ev.clientX; dial.y = ev.clientY;   // the drag starts from here, so the value does not jump
      return;
    }
    var d = dial.o.userData.qdisplay || {};
    var type = d.type || "knob", px = type === "fader-v" ? (dial.y - ev.clientY) : type === "fader-h" ? (ev.clientX - dial.x) : (ev.clientX - dial.x) - (ev.clientY - dial.y), p = Math.pow(10, d.decimals == null ? 1 : d.decimals);
    var t = Math.max(0, Math.min(1, q3Travel(d, dial.v) + px / (ev.shiftKey ? 1000 : 250)));
    var v = Math.round(q3FromTravel(d, t) * p) / p;
    dial.o.userData.qhold = Date.now() + 1500;   // keep polling from snapping the knob back
    if (v === Number(d.value)) return;
    d.value = v; d.textValue = String(v); q3UiDraw(dial.o);
    if (dial.local) { q3Status((d.label ? d.label + " " : "") + v + (d.unit ? " " + d.unit : "") + " (not bound to a Q-SYS control)"); return; }
    dial.next = v; q3DialSend(dial);
  }

  // Run Test: type a value (knob / fader: click without dragging; text: Action "Keyboard input")
  function q3AskValue(o, ev) {
    var vp = q3.ui.viewport, r = vp.getBoundingClientRect(), d = o.userData.qdisplay || {}, b = o.userData.qbind;
    var isText = d.type === "text", i = el("input", "qb3d-runin");
    i.type = "text"; if (!isText) i.inputMode = "decimal";
    i.value = String((isText ? d.textValue : d.value) == null ? "" : isText ? d.textValue : d.value);
    var first = i.value;
    i.style.cssText = "position:absolute;z-index:20;width:160px;font-size:20px;padding:6px 8px;border-radius:6px;border:2px solid #42c5f5;background:#fff;color:#111;left:" +
      Math.max(4, Math.min(r.width - 170, ev.clientX - r.left - 80)) + "px;top:" + Math.max(4, ev.clientY - r.top - 22) + "px";
    i.onblur = function () {   // Enter / click outside sends, Esc cancels
      var raw = i.value.trim(), cancel = i.dataset.cancel; i.remove();
      if (cancel || raw === first) return;
      var payload = { component: b.comp, control: b.ctl }, n = Number(raw);
      if (isText && !(q3IsPct(d) && isFinite(n))) payload.String = raw;
      else {
        if (!raw || !isFinite(n)) { q3Status("Enter a number", true); return; }
        var rg = q3Range(d); n = Math.max(rg[0], Math.min(rg[1], n)); raw = String(n);
        if (q3IsPct(d)) payload.Position = n / 100; else payload.Value = n;
      }
      o.userData.qhold = Date.now() + 1500;
      d.textValue = raw; if (!isText) d.value = Number(raw); q3UiDraw(o);
      q3Post(payload).then(function () { q3Status("Sent " + b.comp + " / " + b.ctl + " = " + raw); setTimeout(q3LivePoll, 1600); })
        .catch(function (e) { q3Status("Send failed: " + e.message, true); });
    };
    vp.appendChild(i); i.focus(); i.select();
  }

  // ---------- click effects ----------
  // An effect temporarily animates a node (transform deltas, material tint, overlay objects) and then restores it exactly.
  function q3Ease(k) { return 1 - Math.pow(1 - k, 3); }
  function q3EaseIO(k) { return k < .5 ? 4 * k * k * k : 1 - Math.pow(-2 * k + 2, 3) / 2; }
  // Easing curves for Transform move (k: 0..1 -> progress; back / elastic overshoot past 1 on purpose)
  var Q3_EASE = {
    smooth: q3EaseIO,
    linear: function (k) { return k; },
    out: q3Ease,
    "in": function (k) { return k * k * k; },
    back: function (k) { var c1 = 1.70158, c3 = c1 + 1; return 1 + c3 * Math.pow(k - 1, 3) + c1 * Math.pow(k - 1, 2); },
    bounce: function (k) {
      var n = 7.5625, d = 2.75;
      if (k < 1 / d) return n * k * k;
      if (k < 2 / d) return n * (k -= 1.5 / d) * k + .75;
      if (k < 2.5 / d) return n * (k -= 2.25 / d) * k + .9375;
      return n * (k -= 2.625 / d) * k + .984375;
    },
    elastic: function (k) { return k <= 0 ? 0 : k >= 1 ? 1 : Math.pow(2, -10 * k) * Math.sin((k * 10 - .75) * (2 * Math.PI / 3)) + 1; }
  };
  var Q3_EASE_LIST = [["smooth", "Smooth (ease in-out)"], ["linear", "Linear"], ["out", "Ease out (fast \u2192 slow)"], ["in", "Ease in (slow \u2192 fast)"], ["back", "Overshoot (back)"], ["bounce", "Bounce"], ["elastic", "Elastic (springy)"]];
  function q3FxMeshes(node) { var out = []; node.traverse(function (o) { if (o.isMesh && !o.userData.qhover) out.push(o); }); return out; }
  function q3FxCloneMats(st) {
    q3FxMeshes(st.node).forEach(function (mesh) {
      var orig = mesh.material, arr = Array.isArray(orig) ? orig : [orig];
      var clones = arr.map(function (m) { var c = m.clone(); c.userData = { c0: c.color ? c.color.clone() : null }; return c; });
      st.mats.push({ mesh: mesh, orig: orig, clones: clones });
      mesh.material = Array.isArray(orig) ? clones : clones[0];
    });
  }
  function q3FxTint(st, col, amount) {
    st.mats.forEach(function (e) {
      e.clones.forEach(function (m) {
        if (m.emissive) { m.emissive.copy(col); m.emissiveIntensity = amount * 2.6; }
        else if (m.color && m.userData.c0) {
          var c0 = m.userData.c0, near = Math.abs(c0.r - col.r) + Math.abs(c0.g - col.g) + Math.abs(c0.b - col.b) < .4;
          m.color.copy(c0).lerp(near ? c0.clone().multiplyScalar(.25) : col, Math.min(1, amount));   // white on white: dim instead
        }
      });
    });
  }
  function q3FxRestore(st) {
    var n = st.node;
    n.position.copy(st.pos); n.rotation.copy(st.rot);
    if (n.userData.qkind === "hotspot") delete n.userData.qfxMul; else n.scale.copy(st.scl);
    st.mats.forEach(function (e) { e.mesh.material = e.orig; e.clones.forEach(function (m) { m.dispose(); }); });
    st.over.forEach(function (o) { q3.scene.remove(o); if (o.geometry) o.geometry.dispose(); if (o.material) o.material.dispose(); });
  }
  // Show / Hide transitions reuse the effect engine; they are not listed as click effects
  function q3TransAlphaInit(st) {
    q3FxCloneMats(st);
    st.mats.forEach(function (e) { e.clones.forEach(function (m) { m.userData.o0 = m.opacity; m.transparent = true; m.depthWrite = false; m.needsUpdate = true; }); });
  }
  function q3TransAlpha(st, a) {
    st.mats.forEach(function (e) { e.clones.forEach(function (m) { m.opacity = m.userData.o0 * Math.max(0, Math.min(1, a)); }); });
  }
  function q3TransHide(st) { q3MacroVis(st.node, false); }
  function q3FxStopAll() {
    if (!q3 || !q3.fx) return;
    q3.fx.forEach(q3FxRestore); q3.fx = [];
  }
  function q3FxOverlay(st, obj) { if (q3IsLight() && obj.material) obj.material.blending = q3.T.NormalBlending;   // additive is invisible on light
    obj.renderOrder = 30; q3.scene.add(obj); st.over.push(obj); }

  var Q3_TRANS = {
    fadeIn: { dur: 600, init: q3TransAlphaInit, upd: function (st, k) { q3TransAlpha(st, q3EaseIO(k)); } },
    fadeOut: { dur: 600, init: q3TransAlphaInit, upd: function (st, k) { q3TransAlpha(st, 1 - q3EaseIO(k)); }, done: q3TransHide },
    popIn: { dur: 700, upd: function (st, k) { st.mul.setScalar(Math.max(.001, Q3_EASE.back(k))); } },
    popOut: { dur: 450, upd: function (st, k) { st.mul.setScalar(Math.max(.001, 1 - q3EaseIO(k))); }, done: q3TransHide },
    dropIn: { dur: 900, init: q3TransAlphaInit,
      upd: function (st, k) { st.dp.y = Math.max(st.bh, st.s * 1.5) * 1.2 * (1 - Q3_EASE.bounce(k)); q3TransAlpha(st, k / .2); } },
    zoomIn: { dur: 700, init: q3TransAlphaInit,   // starts big, settles to normal size
      upd: function (st, k) { st.mul.setScalar(1 + 1.5 * (1 - q3Ease(k))); q3TransAlpha(st, k / .5); } },
    zoomOut: { dur: 600, init: q3TransAlphaInit,   // grows big and fades away
      upd: function (st, k) { st.mul.setScalar(1 + 1.5 * Q3_EASE["in"](k)); q3TransAlpha(st, 1 - q3EaseIO(k)); }, done: q3TransHide },
    dropOut: { dur: 600, init: q3TransAlphaInit,
      upd: function (st, k) { st.dp.y = -Math.max(st.bh, st.s * 1.5) * 1.2 * Q3_EASE["in"](k); q3TransAlpha(st, 1 - q3EaseIO(k)); }, done: q3TransHide }
  };
  var Q3_TRANS_LIST = [["", "Cut (instant)"], ["fade", "Fade"], ["pop", "Pop (scale)"], ["drop", "Drop (falls in / sinks out)"], ["zoom", "Zoom (big \u2192 normal / grows away)"]];
  function q3TransKey(trans, on) { var m = { fade: ["fadeIn", "fadeOut"], pop: ["popIn", "popOut"], drop: ["dropIn", "dropOut"], zoom: ["zoomIn", "zoomOut"] }[trans]; return m ? m[on ? 0 : 1] : null; }
  var Q3_FX = {
    glow: { label: "Glow", dur: 800, init: q3FxCloneMats,
      upd: function (st, k) { q3FxTint(st, st.col, Math.pow(Math.sin(Math.PI * k), .8)); } },
    flash: { label: "Flash", dur: 560, init: q3FxCloneMats,
      upd: function (st, k) { q3FxTint(st, st.white, Math.abs(Math.sin(k * Math.PI * 2)) * (1 - k)); } },
    spin: { label: "Spin", dur: 850, upd: function (st, k) { st.dr.y = Math.PI * 2 * q3EaseIO(k); } },
    shrink: { label: "Shrink", dur: 600, upd: function (st, k) { var m = 1 - .18 * Math.sin(Math.PI * k); st.mul.set(m, m, m); } },
    pulse: { label: "Pulse (scale)", dur: 600, upd: function (st, k) { var m = 1 + .22 * Math.sin(Math.PI * k); st.mul.set(m, m, m); } },
    bounce: { label: "Bounce", dur: 950,
      upd: function (st, k) { st.dp.y = Math.abs(Math.sin(k * Math.PI * 2.5)) * Math.pow(1 - k, 1.3) * st.s * .6; } },
    shake: { label: "Shake", dur: 560,
      upd: function (st, k) { var d = 1 - k; st.dr.z = Math.sin(k * Math.PI * 14) * d * .1; st.dp.x = Math.sin(k * Math.PI * 22) * d * st.s * .03; } },
    squash: { label: "Squash", dur: 750,
      upd: function (st, k) { var d = Math.exp(-5 * k) * Math.cos(k * 16) * Math.min(1, k / .07); st.mul.set(1 + .16 * d, 1 - .32 * d, 1 + .16 * d); } },
    jelly: { label: "Jelly", dur: 1000,
      upd: function (st, k) {
        var d = Math.exp(-4 * k), s = d * Math.sin(k * 22), c = d * Math.cos(k * 19);
        st.mul.set(1 + .14 * s, 1 - .14 * s, 1 + .14 * s); st.dr.z = .09 * c; st.dr.x = .06 * s;
      } },
    press: { label: "Press", dur: 650,
      init: function (st) {   // push away from the camera, then spring back
        var T = q3.T, pq = new T.Quaternion();
        if (st.node.parent) st.node.parent.getWorldQuaternion(pq);
        st.dir = q3.camera.getWorldDirection(new T.Vector3()).applyQuaternion(pq.invert()).normalize();
      },
      upd: function (st, k) {
        var p = k < .16 ? q3Ease(k / .16) : Math.exp(-6 * (k - .16)) * Math.cos((k - .16) * 18);
        st.dp.copy(st.dir).multiplyScalar(st.s * .2 * p); var m = 1 - .1 * p; st.mul.set(m, m, m);
      } },
    ripple: { label: "Ripple", dur: 1000,
      init: function (st) {
        var T = q3.T, i;
        q3FxCloneMats(st);
        for (i = 0; i < 3; i++) {
          var m = new T.Mesh(new T.RingGeometry(.88, 1, 64), new T.MeshBasicMaterial({ color: st.col, transparent: true, opacity: 0, depthTest: false, depthWrite: false, side: T.DoubleSide, blending: T.AdditiveBlending }));
          m.position.copy(st.point); m.scale.setScalar(1e-4); q3FxOverlay(st, m);
        }
      },
      upd: function (st, k) {
        q3FxTint(st, st.col, .5 * Math.sin(Math.PI * Math.min(1, k * 2)));
        st.over.forEach(function (m, i) {
          var kk = Math.max(0, Math.min(1, (k - i * .18) / .7));
          m.scale.setScalar(Math.max(1e-4, st.rs * (.15 + 1.7 * q3Ease(kk))));
          m.material.opacity = kk <= 0 ? 0 : Math.pow(1 - kk, 1.4);
          m.quaternion.copy(q3.camera.quaternion);   // always face the camera
        });
      } },
    burst: { label: "Burst (sparks)", dur: 950,
      init: function (st) {
        var T = q3.T, N = 32, pos = new Float32Array(N * 3), i, geo = new T.BufferGeometry();
        q3FxCloneMats(st); st.vel = [];
        for (i = 0; i < N; i++) {
          var th = Math.random() * Math.PI * 2, ph = Math.acos(2 * Math.random() - 1), sp = st.rs * (1.2 + Math.random() * 2.2);
          st.vel.push(new T.Vector3(Math.sin(ph) * Math.cos(th), Math.abs(Math.cos(ph)) * .8 + .3, Math.sin(ph) * Math.sin(th)).multiplyScalar(sp));
          pos[i * 3] = st.point.x; pos[i * 3 + 1] = st.point.y; pos[i * 3 + 2] = st.point.z;
        }
        geo.setAttribute("position", new T.BufferAttribute(pos, 3));
        var pts = new T.Points(geo, new T.PointsMaterial({ color: st.col, size: Math.max(.01, st.rs * .22), sizeAttenuation: true, transparent: true, depthTest: false, depthWrite: false, blending: T.AdditiveBlending }));
        pts.frustumCulled = false; q3FxOverlay(st, pts);
      },
      upd: function (st, k) {
        q3FxTint(st, st.col, .6 * Math.sin(Math.PI * Math.min(1, k * 2)));
        var pts = st.over[0], a = pts.geometry.attributes.position, t = k * .95, i;
        for (i = 0; i < st.vel.length; i++) {
          a.array[i * 3] = st.point.x + st.vel[i].x * t;
          a.array[i * 3 + 1] = st.point.y + st.vel[i].y * t - st.rs * 2.4 * t * t;
          a.array[i * 3 + 2] = st.point.z + st.vel[i].z * t;
        }
        a.needsUpdate = true; pts.material.opacity = 1 - k * k;
      } },
    pop: { label: "Pop (elastic)", dur: 800, init: q3FxCloneMats,
      upd: function (st, k) {
        var m = 1 + .2 * Math.exp(-4.5 * k) * Math.sin(k * 17);
        st.mul.set(m, m, m); q3FxTint(st, st.col, .55 * (1 - k));
      } },
    wave: { label: "Ground Wave", dur: 1100,
      init: function (st) {
        var T = q3.T, i;
        for (i = 0; i < 3; i++) {
          var m = new T.Mesh(new T.RingGeometry(.9, 1, 72), new T.MeshBasicMaterial({ color: st.col, transparent: true, opacity: 0, depthTest: false, depthWrite: false, side: T.DoubleSide, blending: T.AdditiveBlending }));
          m.rotation.x = -Math.PI / 2; m.position.copy(st.base); m.position.y += .004; m.scale.setScalar(1e-4); q3FxOverlay(st, m);
        }
      },
      upd: function (st, k) {
        st.over.forEach(function (m, i) {
          var kk = Math.max(0, Math.min(1, (k - i * .16) / .72));
          m.scale.setScalar(Math.max(1e-4, st.gr * (.4 + 2.2 * q3Ease(kk))));
          m.material.opacity = kk <= 0 ? 0 : .9 * Math.pow(1 - kk, 1.6);
        });
      } },
    beam: { label: "Light Beam", dur: 1000,
      init: function (st) {
        var T = q3.T, r = Math.max(.04, st.gr * .55);
        var m = new T.Mesh(new T.CylinderGeometry(r, r, 1, 40, 1, true), new T.MeshBasicMaterial({ color: st.col, transparent: true, opacity: 0, depthTest: false, depthWrite: false, side: T.DoubleSide, blending: T.AdditiveBlending }));
        m.position.copy(st.base); m.scale.set(1, 1e-3, 1); q3FxOverlay(st, m);
        q3FxCloneMats(st);
      },
      upd: function (st, k) {
        var m = st.over[0], h = st.bh * 1.6 + .3, e = q3Ease(Math.min(1, k * 2.4));
        m.scale.set(1 - .35 * k, Math.max(1e-3, h * e), 1 - .35 * k);
        m.position.y = st.base.y + h * e / 2;
        m.material.opacity = .6 * Math.pow(1 - k, 1.3);
        q3FxTint(st, st.col, .4 * Math.sin(Math.PI * Math.min(1, k * 1.5)));
      } },
    sparkle: { label: "Sparkle (rising)", dur: 1300,
      init: function (st) {
        var T = q3.T, N = 44, pos = new Float32Array(N * 3), i, geo = new T.BufferGeometry(), b = st.box;
        st.sp = [];
        for (i = 0; i < N; i++) {
          var x = b.min.x + Math.random() * (b.max.x - b.min.x), z = b.min.z + Math.random() * (b.max.z - b.min.z), y = b.min.y + Math.random() * (b.max.y - b.min.y) * .6;
          st.sp.push({ x: x, y: y, z: z, v: .4 + Math.random() * .9, ph: Math.random() * 6.28, d: Math.random() * .35 });
          pos[i * 3] = x; pos[i * 3 + 1] = y; pos[i * 3 + 2] = z;
        }
        geo.setAttribute("position", new T.BufferAttribute(pos, 3));
        var pts = new T.Points(geo, new T.PointsMaterial({ color: st.col, size: Math.max(.012, st.gr * .09), sizeAttenuation: true, transparent: true, depthTest: false, depthWrite: false, blending: T.AdditiveBlending }));
        pts.frustumCulled = false; q3FxOverlay(st, pts);
      },
      upd: function (st, k) {
        var pts = st.over[0], a = pts.geometry.attributes.position, i, p, t, rise = Math.max(.15, st.bh * .8);
        for (i = 0; i < st.sp.length; i++) {
          p = st.sp[i]; t = Math.max(0, k - p.d);
          a.array[i * 3] = p.x + Math.sin(p.ph + k * 6) * st.gr * .06;
          a.array[i * 3 + 1] = p.y + rise * p.v * t * 1.4;
          a.array[i * 3 + 2] = p.z + Math.cos(p.ph + k * 5) * st.gr * .06;
        }
        a.needsUpdate = true; pts.material.opacity = Math.min(1, k * 6) * (1 - k * k);
      } }
  };
  // The effect a node plays: its own setting, else glow if it has a control binding, else none
  function q3FxType(node) {
    var u = node.userData, f = u.qfx;
    if (f && f.type) return f.type;
    return u.qbind && u.qbind.mode !== "none" && u.qbind.comp && u.qbind.ctl ? "glow" : "none";
  }
  function q3PlayEffect(node, point, typeOverride, durMs) {
    if (!q3 || !q3.T || !node) return;
    var type = typeOverride || q3FxType(node), def = Q3_FX[type] || Q3_TRANS[type];
    if (!def) return;
    var T = q3.T, u = node.userData, hs = u.qhs;
    q3.fx = q3.fx.filter(function (e) { if (e.node !== node) return true; q3FxRestore(e); return false; });
    var box = new T.Box3().setFromObject(node), ref = .1, wr = q3WorldRadius();
    if (hs) ref = Math.max(.01, hs.size || .12);
    else if (!box.isEmpty()) ref = Math.max(.02, box.getBoundingSphere(new T.Sphere()).radius);
    var st = {
      node: node, type: type, def: def, start: performance.now(), dur: def.dur, over: [], mats: [],
      s: hs ? ref * 3 : ref,                                         // visual size used by the offsets
      rs: hs ? ref * 3 : Math.min(ref, Math.max(.05, wr * .12)),     // ring / spark size, capped for big objects
      point: point ? point.clone() : node.getWorldPosition(new T.Vector3()),
      box: box.clone(), bh: box.isEmpty() ? .1 : box.max.y - box.min.y,
      base: box.isEmpty() ? node.getWorldPosition(new T.Vector3()) : new T.Vector3((box.min.x + box.max.x) / 2, box.min.y, (box.min.z + box.max.z) / 2),
      gr: box.isEmpty() ? .15 : Math.max(.1, Math.min(Math.hypot(box.max.x - box.min.x, box.max.z - box.min.z) * .5, Math.max(.3, wr * .25))),
      pos: node.position.clone(), rot: node.rotation.clone(), scl: node.scale.clone(),
      col: new T.Color((u.qfx && u.qfx.color) || (hs && hs.color) || "#43c5ff"), white: new T.Color(1, 1, 1),
      mul: new T.Vector3(1, 1, 1), dp: new T.Vector3(), dr: new T.Vector3()
    };
    if (durMs) st.dur = Math.max(1, durMs);
    if (def.init) def.init(st);
    q3.fx.push(st);
    return st;
  }
  function q3FxUpdate() {
    if (!q3.fx.length) return;
    var now = performance.now(), keep = [];
    q3.fx.forEach(function (st) {
      var k = Math.min(1, (now - st.start) / st.dur), n = st.node;
      if (k >= 1) { q3FxRestore(st); if (st.def.done) st.def.done(st); return; }
      st.mul.set(1, 1, 1); st.dp.set(0, 0, 0); st.dr.set(0, 0, 0);
      st.def.upd(st, k);
      n.position.copy(st.pos).add(st.dp);
      n.rotation.set(st.rot.x + st.dr.x, st.rot.y + st.dr.y, st.rot.z + st.dr.z);
      if (n.userData.qkind === "hotspot") n.userData.qfxMul = st.mul; else n.scale.copy(st.scl).multiply(st.mul);
      keep.push(st);
    });
    q3.fx = keep;
    q3.outlineDirty = true;
    if (!keep.length) q3LiveFlush();
  }

  // ---------- Run Test: live control state ----------
  // Bound objects show an "on" look while their control is on; the state is polled from the Core.
  // Active ("on") look of a bound object: color and style (solid / breathing), set per object
  // Small colour helpers for the Button face
  function q3HexRgb(h) { var m = /^#?([0-9a-f]{6})$/i.exec(String(h || "")); var n = m ? parseInt(m[1], 16) : 0x42c5f5; return [n >> 16 & 255, n >> 8 & 255, n & 255]; }
  function q3MixHex(a, b, k) { var p = q3HexRgb(a), q = q3HexRgb(b); return "rgb(" + p.map(function (v, i) { return Math.round(v + (q[i] - v) * k); }).join(",") + ")"; }
  function q3HexLum(c) { var m = /rgb\((\d+),(\d+),(\d+)\)/.exec(c), r = m ? [+m[1], +m[2], +m[3]] : q3HexRgb(c); return (.2126 * r[0] + .7152 * r[1] + .0722 * r[2]) / 255; }
  function q3ActiveColor(o) { var a = o.userData.qon; return (a && a.color) || "#ff4b4b"; }
  function q3LiveBreath() {
    if (!q3.liveNodes) return;
    var t = performance.now() / 420;
    if (q3.run) Object.keys(q3.objs).forEach(function (id) {   // a lit Button breathes on its own canvas face
      var bo = q3.objs[id], bd = bo.userData.qdisplay;
      if (!bd || bd.type !== "button" || !bd.state || !bo.userData.qon || bo.userData.qon.style !== "breath") return;
      var k = .5 + .5 * Math.sin(t);
      if (bd.breath == null || Math.abs(k - bd.breath) > .04) { bd.breath = k; q3UiDraw(bo); }
    });
    Object.keys(q3.liveNodes).forEach(function (id) {
      var o = q3.liveNodes[id], a = o.userData.qon;
      if (!a || a.style !== "breath" || !o.userData.qlive) return;
      q3FxMeshes(o).forEach(function (mesh) {
        var cl = mesh.userData.qliveClones;
        if (cl) cl.forEach(function (m) { if (m.emissive) m.emissiveIntensity = .55 + .55 * Math.sin(t); });
      });
    });
  }
  function q3SetLive(o, on, force) {
    if (o.userData.qfx && o.userData.qfx.type === "none") on = false;
    delete q3.livePending[o.userData.qid];
    if (!!o.userData.qlive === on) return;
    if (o.userData.qkind === "hotspot") { o.userData.qlive = on; if (on) q3.liveNodes[o.userData.qid] = o; return; }
    if (q3.fx.length && !force) { q3.livePending[o.userData.qid] = [o, on]; return; }   // applied as soon as the effects end
    o.userData.qlive = on;
    if (on) q3.liveNodes[o.userData.qid] = o;
    q3FxMeshes(o).forEach(function (mesh) {
      var u = mesh.userData;
      if (on) {
        if (u.qliveOrig) return;
        var orig = mesh.material, arr = Array.isArray(orig) ? orig : [orig];
        var clones = arr.map(function (m) {
          var c = m.clone();
          var ac = new q3.T.Color(q3ActiveColor(o));
          if (c.emissive) { c.emissive.copy(ac); c.emissiveIntensity = .9; } else if (c.color) c.color.lerp(ac, .55);
          return c;
        });
        u.qliveOrig = orig; u.qliveClones = clones; mesh.material = Array.isArray(orig) ? clones : clones[0];
      } else if (u.qliveOrig) {
        mesh.material = u.qliveOrig; u.qliveClones.forEach(function (m) { m.dispose(); });
        delete u.qliveOrig; delete u.qliveClones;
      }
    });
  }
  function q3LiveFlush() {
    var p = q3.livePending, ids = Object.keys(p);
    q3.livePending = {};
    ids.forEach(function (id) { q3SetLive(p[id][0], p[id][1]); });
  }
  function q3LiveClear() {
    if (!q3 || !q3.liveNodes) return;
    q3.livePending = {};
    Object.keys(q3.liveNodes).forEach(function (id) { q3SetLive(q3.liveNodes[id], false, true); delete q3.liveNodes[id]; });
  }
  function q3LiveOn(b, st) {
    if (!st || b.mode === "rotary" || b.mode === "input") return false;
    if (b.mode === "set" && st.Position != null && q3BindIsPct(b)) return Math.abs(st.Position * 100 - Number(b.value)) < .5;
    if (b.mode === "set") return String(st.Value != null ? st.Value : st.Position) === String(b.value) || (st.String != null && String(st.String) === String(b.value));
    return st.Bool != null ? !!st.Bool : (st.Boolean != null ? !!st.Boolean : Number(st.Value != null ? st.Value : st.Position) >= .5);
  }
  function q3LivePoll() {
    var me = q3;
    if (!me || !me.run) return;
    clearTimeout(me.liveT);
    var nodes = [], comps = {};
    Object.keys(me.objs).forEach(function (id) {
      var o = me.objs[id], b = o.userData.qbind, d = o.userData.qdisplay;
      if (q3Attached(o) && b && b.comp && b.ctl && (!d || d.direction !== "write" || d.type === "button")) { nodes.push(o); comps[b.comp] = 1; }   // a Button defaults to Write but still follows the Core feedback
      if (q3Attached(o) && d && d.type === "camera" && d.source && d.camMode !== "url") { comps[d.source] = 1; if (nodes.indexOf(o) < 0) nodes.push(o); }
    });
    var room = q3RoomCfg();
    if (room.comp && room.ctl) comps[room.comp] = 1;
    var names = Object.keys(comps);
    (names.length ? getJson("api/components?names=" + names.map(encodeURIComponent).join(",")) : Promise.resolve([])).then(function (list) {
      if (q3 !== me || !me.run) return;
      var rc = (list || []).filter(function (x) { return x.Name === room.comp; })[0];
      var rs = rc && (rc.controls || []).filter(function (k) { return k.Name === room.ctl; })[0];
      if (rs) me.roomPos = q3LightLevel(null, rs);
      nodes.forEach(function (o) {
        var b = o.userData.qbind, d = o.userData.qdisplay;
        var c = b && b.comp ? (list || []).filter(function (x) { return x.Name === b.comp; })[0] : null;
        var st = c && b && b.ctl ? (c.controls || []).filter(function (k) { return k.Name === b.ctl; })[0] : null;
        if (o.userData.qspot && st) {
          var nv = q3LightLevel(b, st);
          if (o.userData.qspotLv != null && Math.abs(o.userData.qspotLv - nv) > .001) delete o.userData.qrunOn;   // the Core changed: its value wins again
          o.userData.qspotLv = nv;
        }
        if (b && b.comp && b.ctl) {
          var isBtn = !!d && d.type === "button";
          q3SetLive(o, !isBtn && !o.userData.qspot && q3LiveOn(b, st));   // a Button shows its state on its own face instead of a tint
          if (d && st && !isBtn && !(o.userData.qhold > Date.now())) q3UiApplyState(o, st);   // not for a Button: its label and value stay as authored
          if (isBtn && st) { var bon = q3LiveOn(b, st); if (!!d.state !== bon) { d.state = bon; q3UiDraw(o); } }
        }
        d = o.userData.qdisplay;
        if (d && d.type === "camera" && d.source && d.camMode !== "url") {
          var cc = (list || []).filter(function (x) { return x.Name === d.source; })[0], jpeg = cc && (cc.controls || []).filter(function (k) { return k.Name === "jpeg.data"; })[0];
          var js = jpeg && jpeg.state ? jpeg.state : jpeg;
          var raw = js && (js.String != null ? js.String : js.Value != null ? js.Value : "");
          if (raw && raw !== o.userData.qcamLast) { try { var cj = typeof raw === "string" ? JSON.parse(raw) : raw; if (cj && cj.IconData) { o.userData.qcamLast = raw; q3UiSetImage(o, "data:image/jpeg;base64," + cj.IconData); } } catch (ignore) {} }
        }
      });
    }).catch(function (e) { if (q3 === me) q3Status("Live update failed: " + e.message, true); })
      .then(function () { if (q3 === me && me.run) me.liveT = setTimeout(q3LivePoll, 700); });
  }
  // What a click in Run Test does: the nearest control binding and effect on the picked object or its ancestors
  // True when a hit (uv) lies on the operable part of a fader / knob panel: track, handle and ticks.
  // The rest of the panel (frame, label, value text) can be grabbed and flicked. Other panel types: always true.
  // Fader handle ("tick"): style and size come from the panel settings (handleStyle, handleSize in %, handleColor)
  function q3EvenTicks(d) {
    var mn = Number(d.min) || 0, mx = d.max == null ? 100 : Number(d.max), out = [], i;
    for (i = 0; i < 5; i++) out.push(Math.round((mn + (mx - mn) * i / 4) * 100) / 100);
    return out;
  }
  function q3FaderHandle(x, cx, cy, vert, d) {
    var s = Math.max(.3, Math.min(4, (Number(d.handleSize) || 100) / 100)), st = d.handleStyle || "circle", fill = d.handleColor || "#f2f7fa";
    function box(perp, along, r) { var w = vert ? perp : along, h = vert ? along : perp; q3UiRound(x, cx - w / 2, cy - h / 2, w, h, r); }
    x.save();
    x.fillStyle = fill; x.strokeStyle = "rgba(5,12,18,.55)"; x.lineWidth = 4;
    if (st === "cap") {   // moving fader cap: a wide cap with a line across the middle
      var g = vert ? x.createLinearGradient(cx, cy - 32 * s, cx, cy + 32 * s) : x.createLinearGradient(cx - 32 * s, cy, cx + 32 * s, cy);
      g.addColorStop(0, q3MixHex(fill, "#ffffff", .45)); g.addColorStop(.5, fill); g.addColorStop(1, q3MixHex(fill, "#000000", .22));
      x.fillStyle = g; box(120 * s, 64 * s, 12 * s); x.fill(); x.stroke();
      x.strokeStyle = "#1d2a34"; x.lineWidth = Math.max(4, 7 * s); x.beginPath();
      if (vert) { x.moveTo(cx - 44 * s, cy); x.lineTo(cx + 44 * s, cy); } else { x.moveTo(cx, cy - 44 * s); x.lineTo(cx, cy + 44 * s); }
      x.stroke();
    } else if (st === "bar") { box(110 * s, 20 * s, 6 * s); x.fill(); x.stroke(); }
    else if (st === "pill") { box(96 * s, 48 * s, 24 * s); x.fill(); x.stroke(); }
    else if (st === "square") { box(56 * s, 56 * s, 8 * s); x.fill(); x.stroke(); }
    else if (st === "diamond") {
      var r = 38 * s; x.beginPath(); x.moveTo(cx, cy - r); x.lineTo(cx + r, cy); x.lineTo(cx, cy + r); x.lineTo(cx - r, cy); x.closePath(); x.fill(); x.stroke();
    } else { x.beginPath(); x.arc(cx, cy, 28 * s, 0, Math.PI * 2); x.fill(); x.stroke(); }
    x.restore();
  }
  function q3UiControlHit(o, uv) {
    var d = o && o.userData && o.userData.qdisplay, type = d && d.type;
    if (!uv || ["fader-h", "fader-v", "knob"].indexOf(type) < 0) return true;
    var ratio = d.aspect === "stretch" ? 16 / 9 : q3PanelRatio(o);
    var w = ratio >= 16 / 9 ? 720 * ratio : 1280, h = ratio >= 16 / 9 ? 720 : 1280 / ratio;   // same logical size as q3UiDraw
    var px = uv.x * w, py = (1 - uv.y) * h, hAlign = d.contentHAlign || "center", vAlign = d.contentVAlign || "center";
    var reach = Math.max(110, 62 * ((Number(d.handleSize) || 100) / 100) + 30);   // bigger handles are easier to grab
    if (type === "fader-h") {
      var fy = vAlign === "top" ? 240 : vAlign === "bottom" ? h - 220 : h / 2;
      return px >= 40 && px <= w - 40 && Math.abs(py - fy) <= reach;
    }
    if (type === "fader-v") {
      var vx = hAlign === "left" ? 220 : hAlign === "right" ? w - 220 : w / 2;
      return Math.abs(px - vx) <= reach && py >= 100 && py <= h - 90;
    }
    var cx = hAlign === "left" ? 170 : hAlign === "right" ? w - 170 : w / 2;
    var cy = vAlign === "top" ? 220 : vAlign === "bottom" ? h - 210 : h * .53;
    return Math.hypot(px - cx, py - cy) <= 190;
  }
  function q3RunTarget(ev) {
    var pk = q3Pick(ev, false), o, bindNode = null, fxNode = null, macroNode = null, buttonNode = null, swNode = null;
    if (!pk) return null;
    for (o = pk.owner; o; o = o.parent) {
      var u = o.userData || {}, d = u.qdisplay || {};
      if (!buttonNode && u.qkind === "ui" && d.type === "button") buttonNode = o;
      if (!swNode && u.qsw) swNode = o;
      if (!macroNode && u.qmacro && q3MacroById(u.qmacro)) macroNode = o;
      if (!bindNode && u.qbind && u.qbind.mode !== "none" && u.qbind.comp && u.qbind.ctl && (!u.qdisplay || u.qdisplay.direction !== "read")) bindNode = o;
      if (!fxNode && u.qfx && u.qfx.type && u.qfx.type !== "none") fxNode = o;
    }
    if (!fxNode && bindNode && !bindNode.userData.qfx) fxNode = bindNode;   // bound objects glow by default
    return bindNode || fxNode || macroNode || buttonNode || swNode ? { bind: bindNode, fx: fxNode || swNode, macro: macroNode, button: buttonNode, sw: swNode, point: pk.point } : null;
  }
  function q3UiButtonPress(o, pressed) {
    var d = o && o.userData && o.userData.qdisplay;
    if (!d || d.type !== "button" || !!d.pressed === !!pressed) return;
    d.pressed = !!pressed;
    q3UiDraw(o);
  }
  // ---------- Run Test: hover glow ----------
  // The object under the pointer glows in its effect color and shows its name. A touch shows the glow while the finger is down.
  function q3FxColor(node) { var u = node.userData; return (u.qfx && u.qfx.color) || (u.qhs && u.qhs.color) || "#43c5ff"; }
  function q3HoverSet(node) {
    var me = q3; if (!me) return;
    if (me.hover && me.hover.node === node) return;
    q3HoverClear();
    if (!node || (node.userData.qfx && node.userData.qfx.type === "none")) return;
    var T = me.T, col = new T.Color(q3FxColor(node)), over = [];
    if (node.userData.qkind === "hotspot") node.userData.qhoverOn = true;
    else q3FxMeshes(node).forEach(function (m) {
      if (m.isSkinnedMesh || m.isInstancedMesh || !m.geometry || !q3Visible(m)) return;
      var h = new T.Mesh(m.geometry, new T.MeshBasicMaterial({ color: col, transparent: true, opacity: .3, blending: T.AdditiveBlending, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -1, polygonOffsetUnits: -1 }));
      h.userData.qhelper = true; h.userData.qhover = true; h.renderOrder = 25;
      h.raycast = function () {};   // the glow must never be picked
      m.add(h); over.push(h);
    });
    me.hover = { node: node, over: over };
  }
  function q3HoverClear() {
    var h = q3 && q3.hover; if (!h) return;
    q3.hover = null;
    delete h.node.userData.qhoverOn;
    h.over.forEach(function (m) { if (m.parent) m.parent.remove(m); m.material.dispose(); });   // the geometry is shared with the real mesh
    if (q3.ui.tip) q3.ui.tip.style.display = "none";
  }
  function q3HoverUpdate() {
    var h = q3.hover; if (!h || !h.over.length) return;
    var a = (.2 + .18 * (.5 + .5 * Math.sin(performance.now() / 260))) * (1 + 1.8 * Math.max(0, Math.min(1, 1 - (q3.roomNow == null ? 1 : q3.roomNow))));
    a = Math.min(.85, a);   // brighter in a dark room so the hover light still shows
    h.over.forEach(function (m) { m.material.opacity = a; });
  }
  function q3Tip(node, ev) {
    var tip = q3.ui.tip; if (!tip) return;
    var u = node && node.userData, text = node ? ((u.qhs && u.qhs.label) || node.name || "") : "";
    if (!text) { tip.style.display = "none"; return; }
    var r = q3.ui.viewport.getBoundingClientRect();
    tip.textContent = text; tip.style.display = "block";
    tip.style.left = Math.min(ev.clientX - r.left + 14, Math.max(0, r.width - tip.offsetWidth - 8)) + "px";
    tip.style.top = Math.max(0, ev.clientY - r.top + 16) + "px";
  }
  // ---------- start camera of the operating page: auto (fit scene) / saved view / last view of this device ----------
  function q3StartCamNorm(c) {
    c = c || {};
    function v3(a) { return Array.isArray(a) && a.length === 3 && a.every(function (x) { return isFinite(Number(x)); }) ? a.map(Number) : null; }
    var pos = v3(c.pos), tgt = v3(c.target), ok = pos && tgt;
    return { mode: c.mode === "saved" || c.mode === "last" ? c.mode : "auto", pos: ok ? pos : null, target: ok ? tgt : null, light: c.light === "off" ? "off" : "on" };
  }
  function q3StartCamCfg() { if (!q3.startCam) q3.startCam = q3StartCamNorm(null); return q3.startCam; }
  function q3CamPose() {
    var p = q3.camera.position, t = q3.orbit.target;
    function r(x) { return Math.round(x * 1000) / 1000; }
    return { pos: [r(p.x), r(p.y), r(p.z)], target: [r(t.x), r(t.y), r(t.z)] };
  }
  function q3CamGoto(pos, tgt) {
    q3.camera.up.set(0, 1, 0);
    q3.camera.position.set(pos[0], pos[1], pos[2]); q3.orbit.target.set(tgt[0], tgt[1], tgt[2]);
    q3.camera.lookAt(q3.orbit.target); q3.orbit.update();
  }
  function q3LastCamKey() { return "qb3d-lastcam:" + location.origin + location.pathname; }
  // Runtime start: Auto keeps the fitted view from loading. Last falls back to the saved view, then to Auto.
  function q3StartCamApply() {
    var c = q3StartCamCfg(), v = null;
    if (c.mode === "last") {
      try { var l = JSON.parse(localStorage.getItem(q3LastCamKey()) || "null"); if (l) { l = q3StartCamNorm({ mode: "saved", pos: l.pos, target: l.target }); if (l.pos) v = l; } } catch (e) {}
    }
    if (!v && c.mode !== "auto" && c.pos) v = c;
    if (v) q3CamGoto(v.pos, v.target);
  }
  // Remember the camera of the operating page (throttled; covers orbiting and macro camera moves)
  function q3LastCamTick() {
    var me = q3; if (!me.runOnly || !me.run || q3StartCamCfg().mode !== "last") return;
    var now = performance.now(); if (now - (me.lastCamT || 0) < 600) return; me.lastCamT = now;
    var cp = q3CamPose(), sig = JSON.stringify(cp); if (sig === me.lastCamS) return; me.lastCamS = sig;
    try { localStorage.setItem(q3LastCamKey(), sig); } catch (e) {}
  }
  // ---------- flick: throw objects in Run Test (drag, release, slide until friction stops them) ----------
  function q3FlickNorm(f) {
    f = f || {};
    function num(v, d, lo, hi) { v = Number(v); if (!isFinite(v)) v = d; return Math.min(hi, Math.max(lo, v)); }
    return { on: !!f.on, power: num(f.power, 1, .1, 5), decel: num(f.decel, 4, .2, 40), maxSpeed: num(f.maxSpeed, 6, .5, 30), spin: num(f.spin, 0, 0, 10), collide: f.collide !== false, bounce: num(f.bounce, .5, 0, 1), plane: f.plane === "ground" ? "ground" : "screen" };
  }
  function q3FlickCfg() { if (!q3.flick) q3.flick = q3FlickNorm(null); return q3.flick; }
  // Drag plane: "screen" = facing the camera (up / down / left / right on screen), "ground" = horizontal floor plane
  function q3FlickGround(ev, pt0) {
    var T = q3.T;
    var rect = q3.renderer.domElement.getBoundingClientRect(), pt = new T.Vector3();
    q3.ptr.set(((ev.clientX - rect.left) / rect.width) * 2 - 1, -((ev.clientY - rect.top) / rect.height) * 2 + 1);
    q3.ray.setFromCamera(q3.ptr, q3.camera);
    var nrm = q3FlickCfg().plane === "ground" ? new T.Vector3(0, 1, 0) : q3.camera.getWorldDirection(new T.Vector3()).negate();
    return q3.ray.ray.intersectPlane(new T.Plane().setFromNormalAndCoplanarPoint(nrm, pt0), pt) ? pt : null;
  }
  function q3FlickMove(o, wp) { o.position.copy(o.parent.worldToLocal(wp.clone())); o.updateMatrix(); q3.outlineDirty = true; }
  // Pointer down on a flickable object (Run Test, no control under the pointer): start grabbing it
  function q3FlickDown(ev) {
    var T = q3.T;
    var me = q3, cfg = q3FlickCfg();
    if (!me.run || !cfg.on || ev.button !== 0) return false;
    var rt = q3RunTarget(ev), bm = rt && rt.bind && rt.bind.userData.qbind.mode;
    if (bm === "press") return false;   // momentary controls keep the pointer
    var pk = q3Pick(ev, true, true); if (!pk) return false;
    if (bm === "rotary" && q3UiControlHit(pk.owner, pk.uv)) return false;   // drag controls keep the pointer on the track / knob; the rest of the panel can be flicked
    var o = q3TopGroup(pk.owner), f = null, n;
    // The outermost Flickable ancestor moves, so a whole model flies as one piece (Alt = only the part under the pointer)
    for (n = pk.owner; n && n !== me.world; n = n.parent) if (n.userData && n.userData.qflick) { f = n; if (ev.altKey) break; }
    if (!f) return false;
    o = f;
    var wp = o.getWorldPosition(new T.Vector3()), g = q3FlickGround(ev, pk.point);
    if (!g) return false;
    (me.flickMove = me.flickMove || []).forEach(function (m, i) { if (m.o === o) me.flickMove.splice(i, 1); });   // grabbing stops a sliding object
    me.flickBack = (me.flickBack || []).filter(function (b) { return b.o !== o; });   // ...and a returning one
    me.flk = { o: o, pt: pk.point.clone(), off: wp.sub(g), samples: [{ t: performance.now(), p: o.getWorldPosition(new T.Vector3()) }] };
    if (rt) {   // it also has a click action: wait until the pointer has moved, a plain click still operates it
      me.flk.pending = true; me.flk.x0 = ev.clientX; me.flk.y0 = ev.clientY; me.flk.thr = ev.pointerType === "mouse" ? 6 : 12;
      me.pd = { x: ev.clientX, y: ev.clientY, gizmo: false, rt: rt };
      if (rt.button) q3UiButtonPress(rt.button, true);
      if (ev.pointerType !== "mouse") q3HoverSet(rt.fx || rt.bind || rt.macro || rt.button);
    } else q3FlickHold(me.flk);
    return true;
  }
  // The object is really grabbed now: remember its default pose for Return flicked objects
  function q3FlickHold(k) {
    var me = q3, o = k.o;
    if (!me.flickHome) me.flickHome = {};
    if (!me.flickHome[o.userData.qid]) me.flickHome[o.userData.qid] = { o: o, pos: o.position.clone(), rot: o.rotation.clone() };
  }
  function q3FlickDrag(ev) {
    var T = q3.T;
    var k = q3.flk;
    if (k.pending) {
      if (Math.hypot(ev.clientX - k.x0, ev.clientY - k.y0) <= k.thr) return;
      k.pending = false;   // moved far enough: a throw, not a click
      var pd = q3.pd; if (pd && pd.rt && pd.rt.button) q3UiButtonPress(pd.rt.button, false);
      q3.pd = null; q3HoverSet(null); q3FlickHold(k);
    }
    var g = q3FlickGround(ev, k.pt); if (!g) return;
    var wp = g.add(k.off); if (q3FlickCfg().plane === "ground") wp.y = k.o.getWorldPosition(new T.Vector3()).y;
    q3FlickMove(k.o, wp);
    var now = performance.now(); k.samples.push({ t: now, p: wp.clone() });
    while (k.samples.length > 2 && now - k.samples[0].t > 120) k.samples.shift();
  }
  function q3FlickUp() {
    var k = q3.flk, cfg = q3FlickCfg(); q3.flk = null;
    if (!k) return;
    var a = k.samples[0], b = k.samples[k.samples.length - 1], dt = (b.t - a.t) / 1000;
    if (dt < .01 || performance.now() - b.t > 150) return;   // held still before release: no throw
    var v = b.p.clone().sub(a.p).divideScalar(dt).multiplyScalar(cfg.power); if (cfg.plane === "ground") v.y = 0;
    var sp = v.length(); if (sp > cfg.maxSpeed) v.multiplyScalar(cfg.maxSpeed / sp);
    if (v.length() > .05) q3.flickMove.push({ o: k.o, v: v });
  }
  // Static boxes of everything a sliding object can hit: visible meshes outside the thrown object, excluding other flickables, UI and hotspots
  function q3FlickObstacles(o) {
    var T = q3.T, out = [];
    q3.world.updateMatrixWorld(true);
    q3.world.traverse(function (n) {
      var u = n.userData || {};
      if (!n.isMesh || u.qhelper || u.qhover || u.qkind === "hotspot" || u.qkind === "ui" || !q3Visible(n)) return;
      var hasId = false;
      for (var p = n; p; p = p.parent) {
        if (p === o || (p.userData && p.userData.qflick)) return;
        if (p.userData && p.userData.qid) hasId = true;
      }
      if (!hasId) return;
      var b = new T.Box3().setFromObject(n); if (!b.isEmpty()) out.push(b);
    });
    return out;
  }
  // Push a sliding object out of obstacle boxes along the axis of least penetration and bounce its velocity
  function q3FlickCollide(m, cfg) {
    var T = q3.T;
    if (!m.obs) { m.obs = q3FlickObstacles(m.o); m.box = new T.Box3(); }
    var b = m.box, axes = cfg.plane === "ground" ? ["x", "z"] : ["x", "y", "z"];
    m.o.updateMatrixWorld(true); b.setFromObject(m.o);
    for (var i = 0; i < m.obs.length; i++) {
      var ob = m.obs[i];
      if (!b.intersectsBox(ob)) continue;
      if (b.min.y >= ob.max.y - .03 || b.max.y <= ob.min.y + .03) continue;   // standing on it or passing under it
      var ax = null, pen = Infinity, sg = 1;
      axes.forEach(function (a) {
        var d = Math.min(b.max[a], ob.max[a]) - Math.max(b.min[a], ob.min[a]);
        if (d < pen) { pen = d; ax = a; sg = (b.min[a] + b.max[a]) < (ob.min[a] + ob.max[a]) ? -1 : 1; }
      });
      if (!ax) continue;
      var wp = m.o.getWorldPosition(new T.Vector3()); wp[ax] += sg * pen;
      q3FlickMove(m.o, wp); b.translate(new T.Vector3(ax === "x" ? sg * pen : 0, ax === "y" ? sg * pen : 0, ax === "z" ? sg * pen : 0));
      if (m.v[ax] * sg < 0) m.v[ax] = -m.v[ax] * cfg.bounce;
    }
  }
  function q3FlickTick() {
    var T = q3.T;
    q3FlickBackTick();
    var me = q3, list = me.flickMove; if (!list || !list.length) { me.flickLast = 0; return; }
    var now = performance.now(), dt = me.flickLast ? Math.min(.05, (now - me.flickLast) / 1000) : .016, cfg = q3FlickCfg();
    me.flickLast = now;
    for (var i = list.length - 1; i >= 0; i--) {
      var m = list[i], sp = m.v.length(), ns = Math.max(0, sp - cfg.decel * dt);
      if (ns <= .02) { list.splice(i, 1); continue; }
      m.v.multiplyScalar(ns / sp);
      var wp = m.o.getWorldPosition(new T.Vector3()).addScaledVector(m.v, dt);
      q3FlickMove(m.o, wp);
      if (cfg.collide) q3FlickCollide(m, cfg);
      if (cfg.spin) { m.o.rotation.y += (m.v.x + m.v.z) * cfg.spin * .1 * dt; m.o.updateMatrix(); }
    }
  }
  // Smoothly return every flicked object to the pose it had before its first grab
  function q3FlickHome(dur, ease, target) {
    var me = q3, T = me.T, n = 0, ef = Q3_EASE[ease] || Q3_EASE.smooth, now = performance.now();
    dur = Math.max(50, Number(dur) || 900);
    me.flickBack = me.flickBack || [];
    var tn = target ? me.objs[target] : null;   // empty target = every flicked object
    Object.keys(me.flickHome || {}).forEach(function (id) {
      var h = me.flickHome[id], o = h.o;
      if (!o.parent) { delete me.flickHome[id]; return; }
      if (tn) { var p = o; while (p && p !== tn) p = p.parent; if (!p) return; }   // only the target and its descendants
      if (me.flk && me.flk.o === o) return;   // still held by the pointer
      me.flickMove = (me.flickMove || []).filter(function (m) { return m.o !== o; });   // stop any slide
      me.flickBack = me.flickBack.filter(function (b) { return b.o !== o; });
      me.flickBack.push({ id: id, h: h, o: o, t0: now, dur: dur, ef: ef, p0: o.position.clone(), q0: o.quaternion.clone(), p1: h.pos.clone(), q1: new T.Quaternion().setFromEuler(h.rot) });
      n++;
    });
    q3Status(n ? "Returning " + n + " object" + (n > 1 ? "s" : "") + " to the default position" : (target ? "The chosen object has not been moved" : "No moved objects to return"));
  }
  function q3FlickBackTick() {
    var me = q3, list = me.flickBack; if (!list || !list.length) return;
    var now = performance.now();
    for (var i = list.length - 1; i >= 0; i--) {
      var b = list[i], k = Math.min(1, (now - b.t0) / b.dur);
      if (!b.o.parent) { list.splice(i, 1); continue; }
      var e = k >= 1 ? 1 : b.ef(k);
      b.o.position.lerpVectors(b.p0, b.p1, e);
      b.o.quaternion.copy(b.q0).slerp(b.q1, e);
      if (k >= 1) { b.o.position.copy(b.h.pos); b.o.rotation.copy(b.h.rot); delete me.flickHome[b.id]; list.splice(i, 1); }   // land exactly on the home pose
      b.o.updateMatrix();
    }
    me.outlineDirty = true;
  }
  function q3FlickReset() {
    var me = q3; me.flk = null; me.flickMove = []; me.flickBack = []; me.flickLast = 0;
    Object.keys(me.flickHome || {}).forEach(function (id) { var h = me.flickHome[id]; if (!h.o.parent) return; h.o.position.copy(h.pos); h.o.rotation.copy(h.rot); h.o.updateMatrix(); });
    me.flickHome = {}; me.outlineDirty = true;
  }
  function q3SetRun(on) {
    if (!on && q3 && q3.rec) q3RecordStop();
    if (!q3 || !q3.ready || q3.run === on || (q3.runOnly && !on)) return;   // run-only view never leaves Run Mode
    if (on && q3.publishBusy) { q3Status("Publish to Core is still in progress. Wait for it to finish before entering Run Test.", true); return; }
    if (on) { if (q3.walk) q3WalkStop(true); q3SetPlace(false); q3StopPlaceTpl(true); }
    q3MacroStop(); q3FxStopAll(); q3HoverClear(); q3FlickReset();
    q3.startLightOff = !!on && q3StartCamCfg().light === "off";
    if (on && q3.ui.macroPanel) q3MacroPanel(false);
    q3.run = on;
    q3.roomPos = null; q3.previewDark = false;
    Object.keys(q3.spots || {}).forEach(function (id) { delete q3.spots[id].userData.qspotLv; delete q3.spots[id].userData.qrunOn; });
    q3.root.classList.toggle("is-running", on);
    qbFace(q3.ui.runBtn, on ? QB_ICON["Exit Test"] : QB_ICON["Run Test"], on ? "Exit Test" : "Run Test");
    q3.ui.runBtn.classList.toggle("qb3d-run-active", on);
    q3.helpers.forEach(function (h) { h.visible = !on && q3.gridOn; });   // hide grid and axes in Run Test
    if (on) { q3Select(null, false); q3LivePoll(); } else {
      clearTimeout(q3.liveT); q3LiveClear();
      Object.keys(q3.objs).forEach(function (id) {   // Buttons go back to their idle look
        var bd = q3.objs[id].userData.qdisplay;
        if (bd && bd.type === "button" && (bd.state || bd.pressed)) { delete bd.state; delete bd.breath; bd.pressed = false; q3UiDraw(q3.objs[id]); }
      });
    }
    q3SetTool(q3.tool); q3GizmoSync(); q3HudSync();
    q3.modKey = null; q3ModSync(null);   // rebuild the highlight state for the new mode
    q3Status(on ? (q3.runOnly ? "RUN MODE · clicks operate the Core · Esc to exit" : "RUN TEST · trial run in the editor · clicks send real commands to the Core · Esc to exit") : "EDIT MODE");
  }
  function q3HudSync() {
    var hud = q3.ui.hud, items = q3.walk
      ? [["WALK MODE"], ["W / A / S / D · Move"], ["Mouse · Look"], ["Double-click · Walk There"], ["Shift · Faster"], ["Esc · Exit Walk"]]
      : q3.tplPlace
      ? [["PLACING · " + q3.tplPlace.tpl.label], ["Click · Place"], ["Rotate 90° · T"], ["Wall Snap · G"], ["Move View · Space + Drag", "pan"], ["End · Esc"]]
      : q3.run
      ? [[q3.runOnly ? "RUN MODE" : "RUN TEST"], ["Hover to highlight · Click / Tap to operate"], ["Orbit · Left Drag"], ["Move View · Middle / Right Drag"], ["Move View · Space + Drag", "pan"], ["Zoom · Wheel"], ["Exit · Esc"]]
      : [["Orbit · Left Drag"], ["Move View · Middle / Right Drag"], ["Move View · Space + Drag", "pan"], ["Multi-select · Ctrl + Click"], ["Up / Down Move · Ctrl + Drag"], ["Horizontal Axis Lock · Shift + Drag"], ["Snap to Objects · Magnet (Alt = off)"], ["Measure · Right-click"], ["Zoom · Wheel"], ["Select Group · Click"], ["Select Part · Alt + Click"], ["Gizmo · M / R / S"], ["Frame · F"], ["Views · 1-4"], ["Duplicate · Ctrl+D"], ["Lock · L"], ["Undo · Ctrl+Z"]];
    hud.textContent = "";
    items.forEach(function (it) { var s = el("span", null, it[0]); if (it[1]) s.dataset.mod = it[1]; hud.appendChild(s); });
    q3.modKey = null; q3ModSync(null);   // the chips were rebuilt, so the highlight must be applied again
  }
  // Which object gesture the modifier keys select: Shift rotates, Ctrl / Cmd scales (Shift wins when both are held)
  function q3ModMode(e) {
    // Shift + drag rotates and Ctrl + drag scales were removed: Ctrl + click now multi-selects and Shift + drag locks the move to one axis.
    // Use the gizmo (M / R / S), the right-click menu or the Properties fields to rotate and scale.
    return null;
  }
  // Show the active mode (rotate / scale / pan) as a colored frame, a label, a HUD chip and a toolbar highlight
  function q3ModSync(e) {
    if (!q3 || !q3.ui || !q3.ui.viewport) return;
    var mode = q3.gesture ? q3.gesture.mode : q3ModMode(e);   // a running gesture keeps its own mode
    var key = q3.panKey ? "pan" : (mode || "");
    if (q3.modKey === key) return;   // nothing changed, pointer moves call this often
    q3.modKey = key;
    var vp = q3.ui.viewport, labels = { rotate: "ROTATE OBJECT", scale: "SCALE OBJECT", pan: "MOVE VIEW" };
    vp.classList.toggle("mod-rot", key === "rotate");
    vp.classList.toggle("mod-scale", key === "scale");
    vp.classList.toggle("mod-pan", key === "pan");
    if (q3.ui.modeTag) q3.ui.modeTag.textContent = labels[key] || "";
    Array.prototype.forEach.call(q3.ui.hud.children, function (s) { s.classList.toggle("on", !!key && s.dataset.mod === key); });
    q3ToolBtnSync();
  }
  // Space held: left drag moves (pans) the camera instead of orbiting it, and the gizmo is disabled so it cannot grab the drag
  function q3SetPanKey(on) {
    if (!q3 || !q3.orbit || !!q3.panKey === on) return;
    q3.panKey = on;
    q3.orbit.mouseButtons.LEFT = on || q3.plan2d ? q3.T.MOUSE.PAN : q3.T.MOUSE.ROTATE;
    if (q3.tc) q3.tc.enabled = on ? false : (q3.tool !== "select" && !q3.run);
    if (!on) q3.ui.viewport.classList.remove("panning");
  }

  // ---------- (unused) the former Shift + drag rotate / Ctrl + drag scale gestures; q3ModMode() no longer starts them ----------
  function q3GestureMove(ev) {
    var g = q3.gesture, T = q3.T;
    if (!g) return;
    var dx = ev.clientX - g.x, dy = ev.clientY - g.y, o = g.obj;
    g.x = ev.clientX; g.y = ev.clientY;
    if (g.mode === "rotate") {
      // yaw around world Y, pitch around the camera's right axis: the object follows the pointer
      var wq = o.getWorldQuaternion(new T.Quaternion()), pq = new T.Quaternion(), right = new T.Vector3(1, 0, 0).applyQuaternion(q3.camera.quaternion);
      var dq = new T.Quaternion().setFromAxisAngle(new T.Vector3(0, 1, 0), dx * .01).multiply(new T.Quaternion().setFromAxisAngle(right, dy * .01));
      wq.premultiply(dq);
      if (o.parent) o.parent.getWorldQuaternion(pq);
      o.quaternion.copy(pq.invert().multiply(wq));
    } else {
      var f = Math.exp(-dy * .01), s = Math.max(Math.abs(o.scale.x), Math.abs(o.scale.y), Math.abs(o.scale.z)) * f, mn = Math.min(Math.abs(o.scale.x), Math.abs(o.scale.y), Math.abs(o.scale.z)) * f;
      if (s < 1000 && mn > .001) o.scale.multiplyScalar(f);   // uniform, keeps proportions
    }
    q3.outlineDirty = true; q3SyncFields();
  }
  function q3GestureEnd(ev) {
    var g = q3.gesture;
    if (!g) return;
    q3.gesture = null;
    q3ModSync(ev);   // the pointer event carries the current modifier state
    try { q3.renderer.domElement.releasePointerCapture(ev.pointerId); } catch (e) {}
    q3Commit(true);
    q3Status((g.mode === "rotate" ? "Rotated " : "Scaled ") + (g.obj.name || "object") + " (Ctrl+Z to undo)");
  }

  // ---------- macros (step 2): manual step editor, Simulate playback, Run Macro on objects ----------
  // A macro is { id, name, loop, steps: [{ t, type, ... }] }. t is ms from the macro start.
  // Step types: send (Q-SYS control), fx (click effect on an object), camera (smooth view move), show / hide (object visibility).
  // Macros live in q3.macros and are saved with the project (format version 3). They are not part of Undo.
  var Q3_STEP = { send: "Send control", fx: "Play effect", camera: "Camera move", show: "Show object", hide: "Hide object", anim: "Play animation", macro: "Run macro", animstop: "Stop animation", tween: "Transform move", orbit: "Orbit around", camorbit: "Camera orbit", light: "Light Control", flickhome: "Return flicked objects" };
  // Built-in macro for buttons: pick it in Run Macro (it is not listed in the macro editor)
  var Q3_HOME_ID = "__flickhome";
  var Q3_HOME_MACRO = { id: Q3_HOME_ID, name: "Return flicked objects", loop: false, builtin: true, steps: [{ type: "flickhome", dur: 900, ease: "smooth", start: "after" }] };
  function q3MacroById(id) { return (q3 && q3.macros || []).filter(function (m) { return m.id === id; })[0] || (id === Q3_HOME_ID ? Q3_HOME_MACRO : null); }
  function q3MacroNew() {
    var n = 1, ids = {};
    q3.macros.forEach(function (m) { ids[m.id] = 1; });
    while (ids["m" + n]) n++;
    var m = { id: "m" + n, name: "Macro " + n, loop: false, steps: [] };
    q3.macros.push(m);
    return m;
  }
  function q3DurStep(t) { return t === "camera" || t === "tween" || t === "orbit" || t === "camorbit" || t === "flickhome"; }
  function q3MacroSaved() { if (!q3) return; clearTimeout(q3.saveT); q3.saveT = setTimeout(q3Autosave, 900); }
  // Visibility changed by a macro is temporary: the record keeps the authored value in qvis0
  function q3MacroVis(o, on) {
    if (!o) return;
    if (o.userData.qvis0 === undefined) { o.userData.qvis0 = o.visible !== false; q3.macroVis.push(o); }
    o.visible = on;
  }
  // GLB animations (AnimationMixer per imported asset). Poses are saved before the first play and restored on Stop.
  function q3AnimRoot(qid) { var m = /^(a\d+):/.exec(qid || ""); return m && q3.objs[m[1] + ":0"] ? { asset: m[1], root: q3.objs[m[1] + ":0"] } : null; }
  function q3AnimStart(st) {
    var me = q3, ar = q3AnimRoot(st.target);
    if (!ar) { q3Status("Animation step: choose an imported GLB model", true); return; }
    var clips = me.clips[ar.asset] || [], clip = clips.filter(function (c) { return c.name === st.clip; })[0] || (st.clip ? null : clips[0]);
    if (!clip) { q3Status("Animation step: clip \u201C" + (st.clip || "") + "\u201D not found", true); return; }
    var T = me.T, mixer = me.mixers[ar.asset];
    if (!mixer) mixer = me.mixers[ar.asset] = new T.AnimationMixer(ar.root);
    if (!me.posedAsset) me.posedAsset = {};
    if (!me.posedAsset[ar.asset]) {
      me.posedAsset[ar.asset] = 1;
      ar.root.traverse(function (n) {
        if (!n.userData || !n.userData.qid) return;
        me.posed[n.userData.qid] = { p: [n.position.x, n.position.y, n.position.z], e: [n.rotation.x, n.rotation.y, n.rotation.z], s: [n.scale.x, n.scale.y, n.scale.z] };
      });
    }
    var a = mixer.clipAction(clip);
    a.reset(); a.setLoop(st.loop === "repeat" ? T.LoopRepeat : T.LoopOnce, Infinity);
    a.clampWhenFinished = true; a.timeScale = Number(st.speed) || 1; a.play();
  }
  function q3AnimReset(asset) {
    var me = q3;
    if (!me || !me.mixers) return;
    if (!asset && me.tweenPosed) {   // objects moved by Transform move go back to their rest pose
      me.tweens = [];
      Object.keys(me.tweenPosed).forEach(function (id) {
        var n = me.objs[id], z = me.posed[id];
        if (n && z) { n.position.set(z.p[0], z.p[1], z.p[2]); n.rotation.set(z.e[0], z.e[1], z.e[2]); n.scale.set(z.s[0], z.s[1], z.s[2]); n.updateMatrix(); }
        delete me.posed[id];
      });
      me.tweenPosed = {}; me.outlineDirty = true;
    }
    Object.keys(me.mixers).forEach(function (id) {
      if (asset && id !== asset) return;
      me.mixers[id].stopAllAction();
      var root = me.objs[id + ":0"];
      if (root) root.traverse(function (n) {
        var z = n.userData && me.posed[n.userData.qid];
        if (!z) return;
        n.position.set(z.p[0], z.p[1], z.p[2]); n.rotation.set(z.e[0], z.e[1], z.e[2]); n.scale.set(z.s[0], z.s[1], z.s[2]);
        delete me.posed[n.userData.qid];
      });
      if (me.posedAsset) delete me.posedAsset[id];
    });
  }
  // Predict start -> end of a Transform move step by replaying the earlier steps of the same object in time order (overlaps are ignored)
  function q3TweenPreview(m, step) {
    var me = q3, tid = step.target === "self" ? q3MacroSelfId() : step.target, o = tid ? me.objs[tid] : null, D = 180 / Math.PI;
    if (!o) return null;
    var rp = me.posed && me.posed[o.userData.qid];   // rest pose while a simulation is running
    var cur = {
      tp: rp ? rp.p.slice() : [o.position.x, o.position.y, o.position.z],
      tr: (rp ? rp.e : [o.rotation.x, o.rotation.y, o.rotation.z]).map(function (v) { return v * D; }),
      ts: rp ? rp.s.slice() : [o.scale.x, o.scale.y, o.scale.z]
    };
    var order = [];
    m.steps.forEach(function (x, i) { if (x.type === "tween" && x.target === step.target) order.push({ s: x, i: i }); });
    var tsv = q3MacroTimes(m);
    order.sort(function (a, b) { return (tsv[a.i] - tsv[b.i]) || a.i - b.i; });
    for (var k = 0; k < order.length; k++) {
      var st = order[k].s, res = {}, rel = (st.mode || "abs") !== "abs", loc = st.mode === "loc";
      ["tp", "tr", "ts"].forEach(function (key) {
        if (!st[key]) return;
        var from = cur[key].slice(), d = [0, 1, 2].map(function (j) { return Number(st[key][j]) || 0; });
        if (loc && key === "tp") {   // local move: turn the step by the object's rotation at the step start
          var R = Math.PI / 180, dv = new me.T.Vector3(d[0], d[1], d[2]).applyEuler(new me.T.Euler(cur.tr[0] * R, cur.tr[1] * R, cur.tr[2] * R, o.rotation.order));
          d = [dv.x, dv.y, dv.z];
        }
        var to = from.map(function (v, j) { return rel ? (key === "ts" ? v * d[j] : v + d[j]) : d[j]; });
        res[key] = { from: from, to: to }; cur[key] = to;
      });
      if (st === step) return res;
    }
    return null;
  }
  function q3Fmt(a) { return "(" + a.map(function (v) { return Math.round(v * 1000) / 1000; }).join(", ") + ")"; }
  function q3PreviewRefresh() {
    Array.prototype.forEach.call(document.querySelectorAll(".qb3d-macro-pv"), function (d) { if (d._upd) d._upd(); });
  }
  // Transform move: tween an object's position / rotation / scale (works for any object, no rig needed).
  // Step: { target, mode: "abs" | "rel" | "loc" (rel along the object's own axes), tp: [x,y,z] m, tr: [x,y,z] degrees, ts: [x,y,z], dur ms, ease: key of Q3_EASE }; a missing array leaves that channel alone.
  function q3TweenStart(st) {
    var me = q3, o = st.target ? me.objs[st.target] : null;
    if (!o || !o.parent) { q3Status("Transform move: choose an object", true); return; }
    var id = o.userData.qid, T = me.T;
    if (!me.posed[id]) {   // rest pose: restored on Stop, and what saving / Undo see meanwhile
      me.posed[id] = { p: [o.position.x, o.position.y, o.position.z], e: [o.rotation.x, o.rotation.y, o.rotation.z], s: [o.scale.x, o.scale.y, o.scale.z] };
      (me.tweenPosed = me.tweenPosed || {})[id] = 1;
    }
    var rel = (st.mode || "abs") !== "abs", loc = st.mode === "loc", D = Math.PI / 180, p0 = o.position.clone(), s0 = o.scale.clone(), e0 = [o.rotation.x, o.rotation.y, o.rotation.z];
    var tw = { o: o, t0: performance.now(), dur: Math.max(1, Number(st.dur) || 1000), ef: Q3_EASE[st.ease] || q3EaseIO, p0: p0, s0: s0, e0: e0, p1: null, s1: null, e1: null };
    if (st.tp) {
      var dv = new T.Vector3(st.tp[0], st.tp[1], st.tp[2]);
      if (loc) dv.applyEuler(o.rotation);   // local move: along the object's own axes (glTF models face +Z)
      tw.p1 = rel ? dv.add(p0) : dv;
    }
    if (st.ts) tw.s1 = rel ? new T.Vector3(s0.x * st.ts[0], s0.y * st.ts[1], s0.z * st.ts[2]) : new T.Vector3(st.ts[0], st.ts[1], st.ts[2]);
    if (st.tr) tw.e1 = rel ? [e0[0] + st.tr[0] * D, e0[1] + st.tr[1] * D, e0[2] + st.tr[2] * D] : [st.tr[0] * D, st.tr[1] * D, st.tr[2] * D];
    me.tweens = (me.tweens || []).filter(function (x) { return x.o !== o; });
    me.tweens.push(tw);
  }
  // Orbit around: the object circles a center (another object, or the scene origin) about the vertical axis.
  // Step: { target, center: id | "" (scene origin), ang: degrees (+ = counter-clockwise from above), turn: false keeps its heading, dur, ease }
  function q3OrbitStart(st) {
    var me = q3, o = st.target ? me.objs[st.target] : null;
    if (!o || !o.parent) { q3Status("Orbit: choose an object", true); return; }
    var T = me.T, id = o.userData.qid, cn = st.center ? me.objs[st.center] : me.world;
    if (!cn || cn === o) { q3Status("Orbit: choose another object as the center", true); return; }
    if (!me.posed[id]) {   // rest pose, restored on Stop (same as Transform move)
      me.posed[id] = { p: [o.position.x, o.position.y, o.position.z], e: [o.rotation.x, o.rotation.y, o.rotation.z], s: [o.scale.x, o.scale.y, o.scale.z] };
      (me.tweenPosed = me.tweenPosed || {})[id] = 1;
    }
    var c = cn.getWorldPosition(new T.Vector3()), pw = o.getWorldPosition(new T.Vector3());
    var tw = { o: o, t0: performance.now(), dur: Math.max(1, Number(st.dur) || 1000), ef: Q3_EASE[st.ease] || q3EaseIO,
      p1: null, s1: null, e1: null, e0: [o.rotation.x, o.rotation.y, o.rotation.z],
      orb: { c: c, v0: pw.sub(c), ang: (st.ang == null ? 360 : Number(st.ang) || 0) * Math.PI / 180, turn: st.turn !== false } };
    me.tweens = (me.tweens || []).filter(function (x) { return x.o !== o; });
    me.tweens.push(tw);
  }
  // Camera orbit: circles the camera around its orbit target, keeping distance and height
  function q3CamOrbitStart(st) {
    var me = q3, T = me.T;
    me.camTween = null;
    me.camOrbit = { t0: performance.now(), dur: Math.max(1, Number(st.dur) || 1000), ef: Q3_EASE[st.ease] || q3EaseIO,
      ang: (st.ang == null ? 360 : Number(st.ang) || 0) * Math.PI / 180, c: me.orbit.target.clone(), v0: me.camera.position.clone().sub(me.orbit.target) };
  }
  function q3TweenTick() {
    var me = q3;
    if (!me || !me.tweens || !me.tweens.length) return;
    var now = performance.now();
    me.tweens = me.tweens.filter(function (w) {
      var k = Math.min(1, (now - w.t0) / w.dur), e = k >= 1 ? 1 : w.ef(k), o = w.o;
      if (w.p1) o.position.lerpVectors(w.p0, w.p1, e);
      if (w.s1) o.scale.lerpVectors(w.s0, w.s1, e);
      if (w.orb) {
        var ov = w.orb.v0.clone().applyAxisAngle(new q3.T.Vector3(0, 1, 0), w.orb.ang * e).add(w.orb.c);
        o.parent.updateWorldMatrix(true, false);
        o.position.copy(o.parent.worldToLocal(ov));
        if (w.orb.turn) o.rotation.y = w.e0[1] + w.orb.ang * e;
      }
      if (w.e1) o.rotation.set(w.e0[0] + (w.e1[0] - w.e0[0]) * e, w.e0[1] + (w.e1[1] - w.e0[1]) * e, w.e0[2] + (w.e1[2] - w.e0[2]) * e);
      o.updateMatrix(); q3.outlineDirty = true;
      return k < 1;
    });
  }
  function q3AnimTick() {
    var me = q3, now = performance.now(), dt = me.animLast ? Math.min(.1, (now - me.animLast) / 1000) : 0;
    me.animLast = now;
    Object.keys(me.mixers).forEach(function (id) { me.mixers[id].update(dt); });
  }
  function q3MacroVisRestore() {
    if (!q3) return;
    q3AnimReset();
    q3FxStopAll();   // unfinished transitions put materials and transforms back
    if (!q3.macroVis) return;
    q3.macroVis.forEach(function (o) { if (o.userData.qvis0 !== undefined) { o.visible = o.userData.qvis0; delete o.userData.qvis0; } });
    q3.macroVis = [];
  }
  function q3MacroStop(keepVis) {
    var me = q3;
    if (!me) return;
    // Clear camera motion even when the timed macro has already finished. Some visual
    // steps (for example orbit / transform effects) can outlive the macro timer.
    if (me.macroPlay) {
      me.macroPlay.timers.forEach(clearTimeout);
      me.macroPlay = null;
    }
    me.camTween = null; me.camOrbit = null;
    if (!keepVis) q3MacroVisRestore();
    q3MacroUiSync();
  }
  // Play a macro. simulate = true: nothing is sent to the Core, sends are only shown in the status line.
  // origin: id of the object that started the macro. A step target of "self" means that object (in the editor: the selected one).
  function q3MacroPlay(m, simulate, origin) {
    var me = q3;
    if (!me || !me.ready || !m) return;
    // Start each run from a clean visual state so a completed effect / transform
    // cannot leave the next click looking like it did nothing.
    q3MacroStop(false);
    // Run Test passes the clicked object's id; in the editor, use the current selection.
    var self = origin && me.objs[origin] ? origin : q3MacroSelfId();
    var steps = q3MacroFlatten(m, self, 0, 0, []).sort(function (a, b) { return a.t - b.t; });   // nested macros are expanded; "self" is resolved
    var play = me.macroPlay = { macro: m, simulate: !!simulate, timers: [], origin: origin || "" }, end = 0, tag = simulate ? "[Simulate] " : "";
    if (!self && (m.steps || []).some(function (x) { return x.target === "self" || x.center === "self" || x.focus === "self" || x.type === "macro"; })) q3Status("This macro targets \u201CSelf\u201D: select an object first, or start it from an object's Run Macro.", true);
    q3Status(tag + "Macro \u201C" + m.name + "\u201D started");
    steps.forEach(function (e) {
      var s = e.s, t = e.t;
      var tk = (s.type === "show" || s.type === "hide") && s.trans ? q3TransKey(s.trans, s.type === "show") : null;
      end = Math.max(end, t + (q3DurStep(s.type) ? (Number(s.dur) || 1000) : tk ? (Number(s.dur) || Q3_TRANS[tk].dur) : 0));
      play.timers.push(setTimeout(function () { if (q3 === me && me.macroPlay === play) q3MacroDo(s, play.simulate); }, t));
    });
    play.timers.push(setTimeout(function () {
      if (q3 !== me || me.macroPlay !== play) return;
      if (m.loop && steps.length) { q3MacroPlay(m, simulate, play.origin); return; }
      me.macroPlay = null; q3MacroUiSync();
      q3Status(tag + "Macro \u201C" + m.name + "\u201D finished");
      if (simulate && !me.run) setTimeout(function () { if (q3 === me && !me.macroPlay) q3MacroVisRestore(); }, 1500);   // a simulation in the editor leaves nothing moved or hidden
    }, end + 50));
    q3MacroUiSync();
  }
  // Expands "Run macro" steps into one flat list of { t, s }. A nested macro acts on its own "self" = the step's target
  // (or the caller's self when the step has none). Depth is limited, so a macro that calls itself cannot run forever.
  function q3MacroFlatten(m, self, off, depth, out) {
    var ts = q3MacroTimes(m, depth);
    (m.steps || []).forEach(function (s, i) {
      var t = off + ts[i];
      if (s.type === "macro") {
        var sub = q3MacroById(s.macro);
        if (sub && depth < 5) q3MacroFlatten(sub, s.target && s.target !== "self" ? s.target : self, t, depth + 1, out);
        return;
      }
      out.push({ t: t, s: q3MacroResolve(s, self) });
    });
    return out;
  }
  // ---------- macro timing ----------
  // Every step has start = "after" (when everything above has finished) or "with" (together with the step above) and a delay in ms.
  // Start times are computed from the order, so dragging a step changes when it plays.
  function q3StepSpan(s, depth) {
    if (s.type === "macro") { var sub = q3MacroById(s.macro); return sub && (depth || 0) < 5 ? q3MacroLength(sub, (depth || 0) + 1) : 0; }
    var tk = (s.type === "show" || s.type === "hide") && s.trans ? q3TransKey(s.trans, s.type === "show") : null;
    return q3DurStep(s.type) ? (Number(s.dur) || 1000) : tk ? (Number(s.dur) || Q3_TRANS[tk].dur) : 0;
  }
  function q3MacroTimes(m, depth) {
    var out = [], prevStart = 0, maxEnd = 0;
    (m.steps || []).forEach(function (s, i) {
      var dl = Math.max(0, Number(s.delay) || 0), t = i === 0 ? dl : (s.start === "with" ? prevStart : maxEnd) + dl;
      out.push(t); prevStart = t; maxEnd = Math.max(maxEnd, t + q3StepSpan(s, depth || 0));
    });
    return out;
  }
  function q3MacroLength(m, depth) {
    var ts = q3MacroTimes(m, depth || 0), e = 0;
    (m.steps || []).forEach(function (s, i) { e = Math.max(e, ts[i] + q3StepSpan(s, depth || 0)); });
    return e;
  }
  // Older macros (and the presets) use absolute start times: convert them without changing when anything plays
  function q3MacroNormalize(m) {
    var steps = m.steps || [];
    if (!steps.some(function (s) { return s.start === undefined && s.t !== undefined; })) { steps.forEach(function (s) { if (s.start === undefined) s.start = "after"; delete s.t; }); return m; }
    var ix = steps.map(function (st, k) { return [st, k]; });
    ix.sort(function (a, b) { return ((Number(a[0].t) || 0) - (Number(b[0].t) || 0)) || (a[1] - b[1]); });
    m.steps = steps = ix.map(function (e) { return e[0]; });
    var maxEnd = 0, prevStart = 0, hasMacro = false;
    steps.forEach(function (s, i) {
      var t = Math.max(0, Number(s.t) || 0);
      if (i === 0) { s.start = "after"; s.delay = t; }
      else if (t >= maxEnd && !hasMacro) { s.start = "after"; s.delay = t - maxEnd; }
      else { s.start = "with"; s.delay = t - prevStart; }   // exact whatever the nested macros last
      delete s.t;
      if (s.type === "macro") hasMacro = true;
      prevStart = t; maxEnd = Math.max(maxEnd, t + (s.type === "macro" ? 0 : q3StepSpan(s, 0)));
    });
    return m;
  }
  function q3MacroDirtySync() {
    var ui = q3 && q3.ui, d = !!(q3 && q3.macroDirty);
    if (!ui) return;
    if (ui.macroSaveBtn) { ui.macroSaveBtn.disabled = !d; ui.macroSaveBtn.textContent = d ? "Save *" : "Save"; ui.macroSaveBtn.style.boxShadow = d ? "0 0 0 2px #ffb020" : ""; }
    if (ui.macroRevertBtn) ui.macroRevertBtn.disabled = !d;
  }
  function q3MacroDirty() { if (!q3) return; q3.macroDirty = true; q3MacroDirtySync(); }
  function q3MacroSelfId() { var o = q3 && q3.sel; return o && o.userData && o.userData.qid ? o.userData.qid : ""; }
  // A copy of the step with "self" replaced by the real object id (the stored macro is never changed)
  function q3MacroResolve(s, self) {
    if (s.target !== "self" && s.center !== "self" && s.focus !== "self") return s;
    var c = {}, k; for (k in s) c[k] = s[k];
    if (c.focus === "self") c.focus = self || "";
    if (c.target === "self") c.target = self || "";
    if (c.center === "self") delete c.center;   // orbiting around itself makes no sense: fall back to the scene origin
    return c;
  }
  function q3MacroDo(s, simulate) {
    var me = q3, o = s.target ? me.objs[s.target] : null;
    if (s.type === "send") {
      var b = { comp: s.comp, ctl: s.ctl, mode: s.mode || "set", value: s.value };
      if (!b.comp || !b.ctl) return;
      if (simulate) { q3Status("[Simulate] would send " + b.comp + " / " + b.ctl + " (" + b.mode + (b.mode === "set" ? " " + b.value : "") + ")"); return; }
      if (s.as) {   // recorded step: send exactly what was sent
        var p = { component: s.comp, control: s.ctl };
        p[s.as] = s.as === "Bool" ? s.value === "1" : s.as === "String" ? String(s.value) : Number(s.value);
        q3Post(p).catch(function (e) { q3Status("Send failed: " + e.message, true); });
      } else if (b.mode === "press") q3Fire(b, "down").then(function () { setTimeout(function () { q3Fire(b, "up"); }, 250); });
      else q3Fire(b, "down");
      setTimeout(q3LivePoll, 300);
    } else if (s.type === "fx") {
      if (o) q3PlayEffect(o, null, s.fx || null);
    } else if (s.type === "tween") {
      q3TweenStart(s);
    } else if (s.type === "light") {
      // Browser-side light switching (nothing is sent to the Core), so it also works in Simulate
      var ll = q3LightsByTokens(s.lights), act = s.act || "on";
      if (!ll.length) { q3Status("Light Control: no lights selected.", true); return; }
      var lon = act === "toggle" ? !ll.some(function (l) { return q3RunLevel(l) > .01; }) : act !== "off";
      ll.forEach(function (l) { l.userData.qrunOn = lon; });
      q3Status((simulate ? "[Simulate] " : "") + "Light Control: " + ll.length + " light" + (ll.length > 1 ? "s" : "") + (lon ? " ON" : " OFF") + (!me.run ? " (visible in Run Test)" : ""));
    } else if (s.type === "flickhome") {
      q3FlickHome(s.dur, s.ease, s.target);
    } else if (s.type === "orbit") {
      q3OrbitStart(s);
    } else if (s.type === "camorbit") {
      q3CamOrbitStart(s);
    } else if (s.type === "anim") {
      q3MicTalk(q3.objs[s.target]);
      q3AnimStart(s);
    } else if (s.type === "animstop") {
      var ar = q3AnimRoot(s.target); if (ar) q3AnimReset(ar.asset);
    } else if (s.type === "show" || s.type === "hide") {
      if (!o) return;
      var on = s.type === "show", tk = s.trans ? q3TransKey(s.trans, on) : null;
      if (!tk || (!on && o.visible === false)) { q3MacroVis(o, on); return; }
      if (on) q3MacroVis(o, true);   // visible at once, the transition animates how it appears
      if (q3PlayEffect(o, null, tk, Number(s.dur) || 0)) q3FxUpdate();   // hide: q3TransHide runs when it ends
    } else if (s.type === "camera") {
      var T = me.T, cpos = s.pos, ctg = s.target3;
      if (s.focus !== undefined) {   // view relative to an object: the camera looks at it from the stored offset
        var fo = me.objs[s.focus]; if (!fo) return;
        var wp = new T.Vector3(); fo.getWorldPosition(wp);
        var of = s.offset || [0, 1.5, 3];
        cpos = [wp.x + of[0], wp.y + of[1], wp.z + of[2]]; ctg = [wp.x, wp.y, wp.z];
      }
      if (!cpos || !ctg) return;
      me.camTween = { t0: performance.now(), dur: Math.max(1, Number(s.dur) || 1000),
        p0: me.camera.position.clone(), q0: me.orbit.target.clone(),
        p1: new T.Vector3(cpos[0], cpos[1], cpos[2]), q1: new T.Vector3(ctg[0], ctg[1], ctg[2]) };
    }
  }
  // Called every frame: eases the camera toward a macro camera step
  function q3MacroTick() {
    var me = q3, tw = me && me.camTween, co = me && me.camOrbit;
    if (co) {
      var ck = Math.min(1, (performance.now() - co.t0) / co.dur), ce = ck >= 1 ? 1 : co.ef(ck);
      me.camera.position.copy(co.v0).applyAxisAngle(new me.T.Vector3(0, 1, 0), co.ang * ce).add(co.c);
      me.orbit.target.copy(co.c);
      if (ck >= 1) me.camOrbit = null;
    }
    if (!tw) return;
    var k = Math.min(1, (performance.now() - tw.t0) / tw.dur), e = q3EaseIO(k);
    me.camera.position.lerpVectors(tw.p0, tw.p1, e);
    me.orbit.target.lerpVectors(tw.q0, tw.q1, e);
    if (k >= 1) me.camTween = null;
  }
  // Objects a step can point at: every named node, as "path" labels
  function q3MacroTargets() {
    var out = [];
    (function walk(o, path) {
      q3Children(o).forEach(function (c) {
        var p = path ? path + " / " + (c.name || "(unnamed)") : (c.name || "(unnamed)");
        out.push([c.userData.qid, p]);
        walk(c, p);
      });
    })(q3.world, "");
    return out;
  }

  // ---------- macro library: duplicate, retarget, export / import, built-in presets ----------
  // A library file holds macros whose targets are written as names paths ("Desk / Monitor") instead of scene-specific ids,
  // so a macro can move to another scene. "self" stays "self".
  var Q3_MACRO_FORMAT = "qsys-builder-3d-macros";
  function q3MacroSquare() {
    var st = [], i;
    for (i = 0; i < 4; i++) {
      st.push({ t: i * 1200, type: "tween", target: "self", mode: "loc", tp: [0, 0, 1], dur: 800, ease: "smooth" });
      st.push({ t: i * 1200 + 800, type: "tween", target: "self", mode: "rel", tr: [0, 90, 0], dur: 400, ease: "smooth" });
    }
    return st;
  }
  // Presets act on "self": the object selected when the preset is added (it also gets this macro as its Run Macro)
  var Q3_MACRO_PRESETS = [
    { name: "Bounce", steps: [
      { t: 0, type: "tween", target: "self", mode: "rel", tp: [0, .3, 0], dur: 250, ease: "out" },
      { t: 250, type: "tween", target: "self", mode: "rel", tp: [0, -.3, 0], dur: 600, ease: "bounce" }] },
    { name: "Pop in and out", steps: [
      { t: 0, type: "show", target: "self", trans: "pop", dur: 400 },
      { t: 1500, type: "hide", target: "self", trans: "pop", dur: 400 }] },
    { name: "Walk a square (1 m)", steps: null },
    { name: "Orbit the scene origin", steps: [{ t: 0, type: "orbit", target: "self", ang: 360, dur: 4000, ease: "linear" }] },
    { name: "Spin", steps: [{ t: 0, type: "fx", target: "self", fx: "spin" }] },
    { name: "Shake", steps: [{ t: 0, type: "fx", target: "self", fx: "shake" }] },
    { name: "Camera orbit (360\u00B0)", steps: [{ t: 0, type: "camorbit", ang: 360, dur: 6000, ease: "smooth" }] },
    { name: "Jelly wobble", steps: [{ t: 0, type: "fx", target: "self", fx: "jelly" }] },
    { name: "Flash and glow", steps: [{ t: 0, type: "fx", target: "self", fx: "flash" }, { t: 600, type: "fx", target: "self", fx: "glow" }] },
    { name: "Sparks and sparkle", steps: [{ t: 0, type: "fx", target: "self", fx: "burst" }, { t: 150, type: "fx", target: "self", fx: "sparkle" }] },
    { name: "Ripple and ground wave", steps: [{ t: 0, type: "fx", target: "self", fx: "ripple" }, { t: 250, type: "fx", target: "self", fx: "wave" }] },
    { name: "Light beam", steps: [{ t: 0, type: "fx", target: "self", fx: "beam" }, { t: 300, type: "fx", target: "self", fx: "pulse" }] },
    { name: "Triple hop", steps: [
      { t: 0, type: "tween", target: "self", mode: "rel", tp: [0, .25, 0], dur: 200, ease: "out" }, { t: 200, type: "tween", target: "self", mode: "rel", tp: [0, -.25, 0], dur: 300, ease: "bounce" },
      { t: 500, type: "tween", target: "self", mode: "rel", tp: [0, .25, 0], dur: 200, ease: "out" }, { t: 700, type: "tween", target: "self", mode: "rel", tp: [0, -.25, 0], dur: 300, ease: "bounce" },
      { t: 1000, type: "tween", target: "self", mode: "rel", tp: [0, .25, 0], dur: 200, ease: "out" }, { t: 1200, type: "tween", target: "self", mode: "rel", tp: [0, -.25, 0], dur: 300, ease: "bounce" }] },
    { name: "Spin up and drop", steps: [
      { t: 0, type: "tween", target: "self", mode: "rel", tp: [0, .6, 0], tr: [0, 360, 0], dur: 700, ease: "out" },
      { t: 700, type: "tween", target: "self", mode: "rel", tp: [0, -.6, 0], dur: 500, ease: "bounce" }] },
    { name: "Grow and settle", steps: [
      { t: 0, type: "tween", target: "self", mode: "rel", ts: [1.4, 1.4, 1.4], dur: 300, ease: "back" },
      { t: 300, type: "tween", target: "self", mode: "rel", ts: [.714286, .714286, .714286], dur: 600, ease: "elastic" }] },
    { name: "Wiggle", steps: [
      { t: 0, type: "tween", target: "self", mode: "rel", tr: [0, 0, 15], dur: 120 },
      { t: 120, type: "tween", target: "self", mode: "rel", tr: [0, 0, -30], dur: 200 },
      { t: 320, type: "tween", target: "self", mode: "rel", tr: [0, 0, 30], dur: 200 },
      { t: 520, type: "tween", target: "self", mode: "rel", tr: [0, 0, -15], dur: 120 }] },
    { name: "Fade out and back", steps: [
      { t: 0, type: "hide", target: "self", trans: "fade", dur: 500 },
      { t: 1200, type: "show", target: "self", trans: "fade", dur: 500 }] },
    { name: "Camera focus on it", steps: [{ t: 0, type: "camera", focus: "self", offset: [0, 1.2, 3], dur: 1200 }] },
    { name: "Show-off combo", steps: [
      { t: 0, type: "camera", focus: "self", offset: [0, 1, 2.6], dur: 900 },
      { t: 300, type: "fx", target: "self", fx: "spin" },
      { t: 900, type: "fx", target: "self", fx: "burst" },
      { t: 900, type: "fx", target: "self", fx: "sparkle" },
      { t: 1100, type: "fx", target: "self", fx: "pulse" }] }
  ];
  function q3MacroDuplicate(m) {
    var c = q3MacroNew();
    c.name = m.name + " copy"; c.loop = !!m.loop; c.steps = q3Clone(m.steps || []);
    return c;
  }
  // Replace one target by another in every step of the macro; returns how many references changed
  function q3MacroRetarget(m, from, to) {
    var n = 0;
    (m.steps || []).forEach(function (s) {
      if (s.target === from) { s.target = to; n++; }
      if (s.center === from) { if (to === "self") delete s.center; else s.center = to; n++; }
      if (s.focus === from) { s.focus = to; n++; }
    });
    return n;
  }
  function q3SaveText(name, text) {
    var url = URL.createObjectURL(new Blob([text], { type: "application/json" })), a = document.createElement("a");
    a.href = url; a.download = name; document.body.appendChild(a); a.click(); a.remove();
    setTimeout(function () { URL.revokeObjectURL(url); }, 1500);
  }
  function q3MacroExport(list, fileName) {
    var paths = {}, lost = 0;
    q3MacroTargets().forEach(function (t) { paths[t[0]] = t[1]; });
    var out = list.map(function (m) {
      return { name: m.name, loop: !!m.loop, steps: q3Clone(m.steps || []).map(function (s) {
        if (s.type === "macro") { var sub = q3MacroById(s.macro); delete s.macro; if (sub) s.macroName = sub.name; else lost++; }   // nested macros are linked by name
        [["target", "targetPath"], ["center", "centerPath"], ["focus", "focusPath"]].forEach(function (k) {
          var v = s[k[0]];
          if (!v || v === "self") return;
          delete s[k[0]];
          if (paths[v]) s[k[1]] = paths[v]; else lost++;   // the object no longer exists
        });
        return s;
      }) };
    });
    q3SaveText(fileName.replace(/[^\w\-]+/g, "_") + ".qb3d-macros.json", JSON.stringify({ format: Q3_MACRO_FORMAT, version: 1, macros: out }, null, 1));
    q3Status("Exported " + out.length + " macro(s)" + (lost ? " (" + lost + " target(s) were missing and were left empty)" : ""));
  }
  // Returns the imported macros; target paths are matched against the objects of the current scene
  function q3MacroImportData(data) {
    if (!data || data.format !== Q3_MACRO_FORMAT || !Array.isArray(data.macros)) throw new Error("Not a macro library file");
    var ids = {}, unresolved = 0, made = [];
    q3MacroTargets().forEach(function (t) { if (!ids[t[1]]) ids[t[1]] = t[0]; });
    data.macros.forEach(function (src) {
      var m = q3MacroNew();
      m.name = String(src.name || m.id); m.loop = !!src.loop;
      m.steps = (Array.isArray(src.steps) ? q3Clone(src.steps) : []).map(function (s) {
        [["targetPath", "target"], ["centerPath", "center"], ["focusPath", "focus"]].forEach(function (k) {
          var v = s[k[0]];
          if (v === undefined) return;
          delete s[k[0]];
          if (ids[v]) s[k[1]] = ids[v]; else unresolved++;
        });
        return s;
      });
      q3MacroNormalize(m);
      made.push(m);
    });
    made.forEach(function (m) {   // second pass: nested macro names -> ids (imported ones first, then existing ones)
      m.steps.forEach(function (s) {
        if (s.macroName === undefined) return;
        var nm = s.macroName; delete s.macroName;
        var hit = made.filter(function (x) { return x.name === nm; })[0] || q3.macros.filter(function (x) { return x.name === nm && made.indexOf(x) < 0; })[0];
        if (hit) s.macro = hit.id; else unresolved++;
      });
    });
    return { macros: made, unresolved: unresolved };
  }
  function q3MacroImportPick() {
    var me = q3, i = el("input"); i.type = "file"; i.accept = ".json,application/json";
    if (me.macroDirty && !confirm("Discard the unsaved changes to this macro?")) return;
    i.onchange = function () {
      var f = i.files && i.files[0]; if (!f) return;
      var rd = new FileReader();
      rd.onload = function () {
        if (q3 !== me) return;
        try {
          var r = q3MacroImportData(JSON.parse(String(rd.result)));
          if (r.macros.length) me.macroSel = r.macros[0].id;
          q3MacroSaved(); q3MacroRender();
          q3Status("Imported " + r.macros.length + " macro(s)" + (r.unresolved ? "; " + r.unresolved + " target(s) were not found in this scene and are empty (use Replace target)" : ""), !!r.unresolved);
        } catch (e) { q3Status("Import failed: " + e.message, true); }
      };
      rd.readAsText(f);
    };
    i.click();
  }
  // Add a built-in preset as a new macro; a selected, unlocked object gets it as its Run Macro
  function q3MacroAddPreset(index) {
    var pr = Q3_MACRO_PRESETS[index];
    if (!pr) return null;
    var m = q3MacroNew();
    m.name = pr.name; m.steps = q3Clone(pr.steps || q3MacroSquare()); q3MacroNormalize(m);
    var sel = q3.sel;
    if (sel && sel.userData && sel.userData.qid && !q3IsLocked(sel)) {
      sel.userData.qmacro = m.id; q3Commit(true);
      q3Status("Added \u201C" + m.name + "\u201D and linked it to " + (sel.name || "the selected object") + " (Properties \u2192 Run Macro)");
    } else q3Status("Added \u201C" + m.name + "\u201D. Select an object and set Properties \u2192 Run Macro to use it (it acts on Self).");
    return m;
  }

  // ---------- + Add window: built-in parts plus a template library (save, export, import) ----------
  // Library templates are stored in the browser (IndexedDB) and travel as .qb3d-templates.json files.
  // A template keeps the same records as Copy / Paste (with model files), with the origin at the bottom center of the saved objects.
  var Q3_LIB_FORMAT = "qsys-builder-3d-templates", Q3_LIB_KEY = "template-library";
  var q3Lib = { list: [], loaded: false };
  function q3LibLoad() {
    if (q3Lib.loaded) return Promise.resolve(q3Lib.list);
    return q3IdbGet(Q3_LIB_KEY).then(function (v) { if (!q3Lib.loaded && Array.isArray(v)) q3Lib.list = v; q3Lib.loaded = true; return q3Lib.list; })
      .catch(function () { q3Lib.loaded = true; return q3Lib.list; });   // without IndexedDB the library lasts for this page only
  }
  function q3LibSave() {
    return q3IdbPut(Q3_LIB_KEY, q3Lib.list).catch(function (e) { q3Status("The library could not be stored in this browser (" + (e && e.message || e) + "). Use Export to keep it.", true); });
  }
  // Placement spec for a library template: the ghost is a box of the saved footprint, the real objects are built on click
  function q3LibTpl(t) {
    return { id: t.id, cat: "My Library", label: t.name, w: t.w, d: t.d, my: 0, user: t, root: { k: "group", ch: [{ k: "box", n: "", p: [0, t.h / 2, 0], s: [t.w, t.h, t.d] }] } };
  }
  function q3TplSaveSel() {
    var me = q3, T = me.T, list = q3SelList().filter(function (x) { return x !== me.world; });
    list = list.filter(function (x) { return !list.some(function (y) { return y !== x && q3IsDescendant(x, y); }); });
    if (!list.length) { q3Status("Select the object(s) in the scene first, then use Save selection as template.", true); return; }
    var roots = {}, partial = false, assets = {};
    list.forEach(function (top) { top.traverse(function (x) { var m = /^(a\d+):0$/.exec(x.userData.qid || ""); if (m) roots[m[1]] = 1; }); });
    list.forEach(function (top) { top.traverse(function (x) { var m = /^(a\d+):/.exec(x.userData.qid || ""); if (m && !roots[m[1]]) partial = true; }); });
    if (partial) { q3Status("A single part of a model cannot be saved. Select the whole model.", true); return; }
    Object.keys(roots).forEach(function (id) { var a = me.assets[id]; if (a) assets[id] = { name: a.name, buf: a.buf }; });
    var nm = window.prompt("Template name", list.length === 1 ? (list[0].name || "Template") : "Template");
    if (nm === null) return;
    nm = nm.trim(); if (!nm) return;
    // Footprint and origin (bottom center) from the visible geometry
    var box = new T.Box3(), b = new T.Box3();
    list.forEach(function (top) {
      top.updateWorldMatrix(true, true);
      top.traverse(function (m) {
        if (!m.isMesh || !m.geometry || (m.userData && (m.userData.qhelper || m.userData.qkind === "hotspot"))) return;
        if (!m.geometry.boundingBox) m.geometry.computeBoundingBox();
        if (!m.geometry.boundingBox) return;
        b.copy(m.geometry.boundingBox).applyMatrix4(m.matrixWorld); box.union(b);
      });
    });
    if (box.isEmpty()) list.forEach(function (top) { box.expandByPoint(top.getWorldPosition(new T.Vector3())); });
    var size = box.getSize(new T.Vector3()), cen = box.getCenter(new T.Vector3());
    me.world.updateWorldMatrix(true, false);
    var inv = new T.Matrix4().copy(me.world.matrixWorld).invert(), orgL = new T.Vector3(cen.x, box.min.y, cen.z).applyMatrix4(inv);
    function tree(o, top) {
      var r = q3Rec(o, null); delete r.macro;   // macros are scene specific
      if (top) {
        var M = new T.Matrix4().copy(inv).multiply(o.matrixWorld), p = new T.Vector3(), q = new T.Quaternion(), sc = new T.Vector3(), e = new T.Euler();
        M.premultiply(new T.Matrix4().makeTranslation(-orgL.x, -orgL.y, -orgL.z)).decompose(p, q, sc); e.setFromQuaternion(q);
        r.pos = [q3r(p.x), q3r(p.y), q3r(p.z)]; r.rot = [q3r(e.x), q3r(e.y), q3r(e.z)]; r.scl = [q3r(sc.x), q3r(sc.y), q3r(sc.z)];
      }
      return { r: r, k: q3Children(o).map(function (k) { return tree(k, false); }) };
    }
    q3LibLoad().then(function () {
      var i, at = -1, old = null;
      for (i = 0; i < q3Lib.list.length; i++) if (q3Lib.list[i].name === nm) at = i;
      if (at >= 0) { if (!confirm("A template named \u201C" + nm + "\u201D already exists. Replace it?")) return; old = q3Lib.list[at]; }
      var t = { id: old ? old.id : "t" + Date.now().toString(36) + Math.random().toString(36).slice(2, 6), name: nm, cat: "My Library",
        w: q3r(Math.max(size.x, .05)), d: q3r(Math.max(size.z, .05)), h: q3r(Math.max(size.y, .05)),
        tree: list.map(function (o) { return tree(o, true); }), assets: assets };
      if (old) q3Lib.list[at] = t; else q3Lib.list.push(t);
      return q3LibSave().then(function () {
        if (q3 !== me) return;
        me.addUi = me.addUi || { cat: "All", q: "" }; me.addUi.cat = "My Library";
        q3AddPanel(true);
        q3Status("Saved \u201C" + nm + "\u201D to the template library. Use Export in the Add window to share it as a file.");
      });
    });
  }
  function q3LibExport(list, fileName) {
    var out = list.map(function (t) {
      var as = {};
      Object.keys(t.assets || {}).forEach(function (k) { as[k] = { name: t.assets[k].name, b64: q3B64(t.assets[k].buf) }; });
      return { id: t.id, name: t.name, cat: t.cat, w: t.w, d: t.d, h: t.h, tree: t.tree, assets: as };
    });
    q3SaveText(String(fileName || "templates").replace(/[\\\/:*?"<>|\s]+/g, "_") + ".qb3d-templates.json", JSON.stringify({ format: Q3_LIB_FORMAT, version: 1, templates: out }));
    q3Status("Exported " + out.length + " template(s)");
  }
  // Same id = update, same name with another id = renamed copy
  function q3LibImportData(data) {
    if (!data || data.format !== Q3_LIB_FORMAT || !Array.isArray(data.templates)) throw new Error("Not a template library file");
    var n = 0;
    data.templates.forEach(function (src) {
      if (!src || !Array.isArray(src.tree) || !src.tree.length) return;
      var t = { id: String(src.id || "t" + Date.now().toString(36) + Math.random().toString(36).slice(2, 6)), name: String(src.name || "Template"), cat: "My Library",
        w: Number(src.w) || .5, d: Number(src.d) || .5, h: Number(src.h) || .5, tree: src.tree, assets: {} };
      Object.keys(src.assets || {}).forEach(function (k) { var a = src.assets[k]; if (a && a.b64) t.assets[k] = { name: a.name, buf: q3FromB64(a.b64) }; });
      var i, at = -1, base = t.name, c = 2;
      for (i = 0; i < q3Lib.list.length; i++) if (q3Lib.list[i].id === t.id) at = i;
      if (at >= 0) q3Lib.list[at] = t;
      else {
        while (q3Lib.list.some(function (x) { return x.name === t.name; })) t.name = base + " " + (c++);
        q3Lib.list.push(t);
      }
      n++;
    });
    return n;
  }
  function q3LibImportPick() {
    var me = q3, i = el("input"); i.type = "file"; i.accept = ".json,application/json"; i.multiple = true;
    i.onchange = function () {
      var files = Array.prototype.slice.call(i.files || []); if (!files.length) return;
      q3LibLoad().then(function () {
        return Promise.all(files.map(function (f) { return f.text().then(function (txt) { return q3LibImportData(JSON.parse(txt)); }); }));
      }).then(function (counts) {
        var n = counts.reduce(function (a, c) { return a + c; }, 0);
        return q3LibSave().then(function () {
          if (q3 !== me) return;
          me.addUi = me.addUi || { cat: "All", q: "" }; me.addUi.cat = "My Library"; q3AddRender();
          q3Status("Imported " + n + " template(s) into the library");
        });
      }).catch(function (e) { q3Status("Import failed: " + e.message, true); });
    };
    i.click();
  }
  // Build a library template at the solved placement; ids are new, model files are copied like Paste
  function q3PlaceUserTemplate(t, s) {
    var me = q3;
    if (me.dupBusy) return;
    me.dupBusy = true;
    var map = {};
    Promise.all(Object.keys(t.assets || {}).map(function (old) {
      var a = t.assets[old], id = "a" + (me.seq++);
      return q3Parse(a.buf).then(function (gltf) {
        me.assets[id] = { id: id, name: a.name, buf: a.buf };
        me.clips[id] = gltf.animations || [];
        q3AssignIds(id, gltf.scene || gltf.scenes[0]);
        Object.keys(me.objs).forEach(function (k) { var n = me.objs[k]; if (k.indexOf(id + ":") === 0 && n.parent) n.parent.remove(n); });
        map[old] = id;
      });
    })).then(function () { me.dupBusy = false; if (q3 === me) q3PlaceUserNow(t, s, map); })
      .catch(function (e) { me.dupBusy = false; q3Status("Placing the template failed: " + e.message, true); });
  }
  function q3PlaceUserNow(t, s, map) {
    var me = q3, T = me.T;
    function build(node, par) {
      var r = node.r, m = /^(a\d+):(\d+)$/.exec(r.id || ""), o;
      if (m) o = me.objs[map[m[1]] + ":" + m[2]];
      else { o = q3Create(r.kind, q3NewId("n")); if (o) me.objs[o.userData.qid] = o; }
      if (!o) return null;
      par.add(o); q3Props(o, r);
      node.k.forEach(function (k) { build(k, o); });
      return o;
    }
    me.world.updateWorldMatrix(true, false);
    var inv = new T.Matrix4().copy(me.world.matrixWorld).invert(),
      W = new T.Matrix4().compose(s.pos, new T.Quaternion().setFromEuler(new T.Euler(0, s.yaw, 0)), new T.Vector3(1, 1, 1));
    function setLocal(o, R) {   // world matrix W * R -> local transform under the scene root
      var L = new T.Matrix4().copy(inv).multiply(W).multiply(R), p = new T.Vector3(), q = new T.Quaternion(), sc = new T.Vector3();
      L.decompose(p, q, sc); o.position.copy(p); o.quaternion.copy(q); o.scale.copy(sc); o.updateMatrix();
    }
    var top = null;
    if (t.tree.length > 1) {   // several saved objects come back as one group
      top = q3Create("group", q3NewId("n"));
      if (!top) return;
      me.objs[top.userData.qid] = top; me.world.add(top);
      t.tree.forEach(function (it) { build(it, top); });
      setLocal(top, new T.Matrix4());
    } else {
      var it = t.tree[0], r = it.r;
      top = build(it, me.world);
      if (!top) return;
      setLocal(top, new T.Matrix4().compose(new T.Vector3(r.pos[0], r.pos[1], r.pos[2]), new T.Quaternion().setFromEuler(new T.Euler(r.rot[0], r.rot[1], r.rot[2])), new T.Vector3(r.scl[0], r.scl[1], r.scl[2])));
    }
    top.name = q3UniqueName(t.name);
    q3CollapseDeep(top, 0, 0);
    q3Select(top, false);
    q3Commit(false);
    q3Status("Placed " + top.name + (s.snapped ? " (snapped to a wall)" : "") + " from the library \u00B7 ready to select or edit");
  }

  var Q3_ADD_CATS = ["All", "Basic", "Lights", "3D UI", "Room", "Furniture", "AV", "My Library"];
  function q3AddItems() {
    var out = [];
    [["Group", "group"], ["Box", "box"], ["Sphere", "sphere"], ["Cylinder", "cylinder"], ["Plane", "plane"], ["Hotspot (click to place)", "hotspot"]].forEach(function (a) {
      out.push({ cat: "Basic", label: a[0], run: function () { q3AddObject(a[1]); } });
    });
    [["Spotlight", "spot"], ["Ceiling light", "point"], ["Ceiling light (square)", "square"], ["All light (invisible)", "all"], ["Light switch", "switch"]].forEach(function (a) {
      out.push({ cat: "Lights", label: a[0], run: function () { q3AddFixture(a[1]); } });
    });
    [["Button", "button"], ["Rotary knob", "knob"], ["Fader (horizontal)", "fader-h"], ["Fader (vertical)", "fader-v"], ["Level meter (horizontal)", "meter"], ["Level meter (vertical)", "meter-v"], ["Text / value", "text"], ["Status indicator", "status"], ["PEQ graph", "peq"], ["GEQ graph", "geq"], ["RTA graph", "rta"], ["Image plane", "image"], ["Camera feed", "camera"], ["Icon", "icon"]].forEach(function (a) {
      out.push({ cat: "3D UI", label: a[0], run: function () { q3AddObject("ui", a[1]); } });
    });
    out.push({ cat: "Room", label: "Add Room\u2026", title: "Generate a floor and three walls from W x D x H", run: function () { q3AddRoom(); } });
    ["Room", "Furniture", "AV"].forEach(function (cat) {
      Q3_TPL.filter(function (t) { return t.cat === cat; }).forEach(function (t) { out.push({ cat: cat, label: t.label, run: function () { q3StartPlaceTpl(t); } }); });
    });
    q3Lib.list.forEach(function (t) { out.push({ cat: "My Library", label: t.name, tpl: t, run: function () { q3StartPlaceTpl(q3LibTpl(t)); } }); });
    return out;
  }
  function q3AddPanel(show) {
    var me = q3, ui = me.ui;
    if (show === undefined) show = !ui.addPanel || ui.addPanel.hidden;
    if (!ui.addPanel) { ui.addPanel = el("div", "qb3d-macro qb3d-addwin"); ui.viewport.appendChild(ui.addPanel); }
    ui.addPanel.hidden = !show;
    if (ui.addBtn) ui.addBtn.classList.toggle("on", show);
    if (show) { q3AddRender(); q3LibLoad().then(function () { if (q3 === me && ui.addPanel && !ui.addPanel.hidden) q3AddRender(); }); }
  }
  function q3AddRender() {
    var me = q3, ui = me.ui, P = ui.addPanel;
    if (!P || P.hidden) return;
    var st = me.addUi || (me.addUi = { cat: "All", q: "" });
    P.textContent = "";
    function btn(label, fn, title, parent, cls) { var b = el("button", cls || null, label); b.type = "button"; if (title) b.title = title; b.onclick = fn; (parent || P).appendChild(b); return b; }
    var head = el("div", "qb3d-macro-head"); P.appendChild(head);
    head.appendChild(el("strong", null, "+ Add"));
    head.onpointerdown = function (ev) {   // drag the window by its header
      if (ev.target && /^(BUTTON|SELECT|INPUT)$/.test(ev.target.tagName)) return;
      if (ev.button !== 0) return;
      var rect = P.getBoundingClientRect(), vr = ui.viewport.getBoundingClientRect();
      var sx = ev.clientX, sy = ev.clientY, ox = rect.left - vr.left, oy = rect.top - vr.top;
      P.style.right = "auto"; P.style.left = ox + "px"; P.style.top = oy + "px";
      function move(e) {
        P.style.left = Math.max(0, Math.min(Math.max(0, ui.viewport.clientWidth - P.offsetWidth), ox + e.clientX - sx)) + "px";
        P.style.top = Math.max(0, Math.min(Math.max(0, ui.viewport.clientHeight - 44), oy + e.clientY - sy)) + "px";
      }
      function up() { document.removeEventListener("pointermove", move); document.removeEventListener("pointerup", up); }
      document.addEventListener("pointermove", move); document.addEventListener("pointerup", up);
      ev.preventDefault();
    };
    var qi = el("input"); qi.type = "text"; qi.placeholder = "Search\u2026"; qi.value = st.q; qi.style.flex = "1";
    qi.oninput = function () { st.q = qi.value; fill(); };
    head.appendChild(qi);
    btn("\u2715", function () { q3AddPanel(false); }, "Close the Add window", head, "qb3d-macro-x");
    var cats = el("div", "qb3d-addcats"), body = el("div", "qb3d-addbody"); P.appendChild(cats); P.appendChild(body);
    function choose(it) { q3AddPanel(false); it.run(); }
    function fill() {
      cats.textContent = ""; body.textContent = "";
      var all = q3AddItems(), q = st.q.trim().toLowerCase();
      Q3_ADD_CATS.forEach(function (c) {
        var b = btn(c, function () { st.cat = c; fill(); }, "", cats);
        if (st.cat === c) b.classList.add("on");
      });
      var shown = 0;
      Q3_ADD_CATS.slice(1).forEach(function (c) {
        if (st.cat !== "All" && st.cat !== c) return;
        var its = all.filter(function (it) { return it.cat === c && (!q || it.label.toLowerCase().indexOf(q) >= 0); });
        if (!its.length) return;
        shown += its.length;
        body.appendChild(el("div", "qb3d-menu-h", c.toUpperCase()));
        var grid = el("div", "qb3d-addgrid"); body.appendChild(grid);
        its.forEach(function (it) {
          var row = el("div", "qb3d-addrow"); grid.appendChild(row);
          btn(it.label, function () { choose(it); }, it.title || it.label, row, "qb3d-additem");
          if (it.tpl) {
            btn("\u2B07", function () { q3LibExport([it.tpl], it.tpl.name); }, "Export this template as a file", row, "qb3d-addmini");
            btn("\u2715", function () {
              if (!confirm("Delete the template \u201C" + it.tpl.name + "\u201D from the library?")) return;
              q3Lib.list = q3Lib.list.filter(function (x) { return x !== it.tpl; });
              q3LibSave().then(function () { if (q3 === me) q3AddRender(); });
            }, "Delete this template from the library", row, "qb3d-addmini");
          }
        });
      });
      if (st.cat === "My Library" && !q3Lib.list.length) body.appendChild(el("div", "qb3d-muted qb3d-hint", "The library is empty. Select objects in the scene and use Save selection as template, or Import a .qb3d-templates.json file."));
      else if (!shown) body.appendChild(el("div", "qb3d-muted qb3d-hint", "Nothing matches."));
    }
    fill();
    var foot = el("div", "qb3d-addfoot"); P.appendChild(foot);
    btn("Save selection as template", function () { q3TplSaveSel(); }, "Add the selected object(s) to the template library (kept in this browser)", foot);
    btn("Export library", function () {
      q3LibLoad().then(function () { if (!q3Lib.list.length) { q3Status("The library is empty. Save a template first.", true); return; } q3LibExport(q3Lib.list, "library"); });
    }, "Download every library template as one file", foot);
    btn("Import\u2026", function () { q3LibImportPick(); }, "Add templates from a .qb3d-templates.json file", foot);
  }

  // Macro editor panel (floating inside the viewport, Edit Mode only)
  function q3MacroPanel(show) {
    var me = q3, ui = me.ui;
    if (show === undefined) show = !ui.macroPanel || ui.macroPanel.hidden;
    if (!ui.macroPanel) { ui.macroPanel = el("div", "qb3d-macro"); ui.viewport.appendChild(ui.macroPanel); }
    ui.macroPanel.hidden = !show;
    if (ui.macroBtn) ui.macroBtn.classList.toggle("on", show);
    if (show) q3MacroRender();
  }
  function q3MacroUiSync() {
    var ui = q3 && q3.ui;
    if (!ui || !ui.macroPlayState) return;
    var p = q3.macroPlay;
    ui.macroPlayState.textContent = p ? (p.simulate ? "Simulating\u2026" : "Running\u2026") : "";
  }
  function q3MacroRender() {
    var me = q3, ui = me.ui, P = ui.macroPanel;
    if (!P || P.hidden) return;
    P.textContent = "";
    if (!me.macroSel || !q3MacroById(me.macroSel)) me.macroSel = me.macros[0] ? me.macros[0].id : null;
    // The panel edits a draft copy: Simulate plays the draft, Run Test and objects use the saved macro until Save
    var orig = q3MacroById(me.macroSel);
    if (!orig) me.macroDraft = null;
    else if (!me.macroDraft || me.macroDraft.id !== orig.id) { me.macroDraft = q3Clone(orig); me.macroDirty = false; }
    var m = orig ? me.macroDraft : null;
    function discardOk() { return !me.macroDirty || confirm("Discard the unsaved changes to this macro?"); }
    function btn(label, fn, title, parent) { var b = el("button", null, label); b.type = "button"; if (title) b.title = title; b.onclick = fn; (parent || P).appendChild(b); return b; }
    function inp(v, ph, w) { var i = el("input"); i.type = "text"; i.value = v == null ? "" : String(v); if (ph) i.placeholder = ph; if (w) i.style.width = w; return i; }
    function sel(opts, v) { var s = el("select"); opts.forEach(function (o) { var op = el("option", null, o[1]); op.value = o[0]; s.appendChild(op); }); s.value = v == null ? "" : v; return s; }

    var head = el("div", "qb3d-macro-head"); P.appendChild(head);
    head.appendChild(el("strong", null, "Macros"));
    // Drag the floating editor by its header; keep it inside the viewport.
    head.onpointerdown = function (ev) {
      if (ev.target && /^(BUTTON|SELECT|INPUT)$/.test(ev.target.tagName)) return;
      if (ev.button !== 0) return;
      var rect = P.getBoundingClientRect(), vr = ui.viewport.getBoundingClientRect();
      var sx = ev.clientX, sy = ev.clientY, ox = rect.left - vr.left, oy = rect.top - vr.top;
      P.style.right = "auto"; P.style.left = ox + "px"; P.style.top = oy + "px";
      function move(e) {
        var maxX = Math.max(0, ui.viewport.clientWidth - P.offsetWidth), maxY = Math.max(0, ui.viewport.clientHeight - 44);
        P.style.left = Math.max(0, Math.min(maxX, ox + e.clientX - sx)) + "px";
        P.style.top = Math.max(0, Math.min(maxY, oy + e.clientY - sy)) + "px";
      }
      function up() { document.removeEventListener("pointermove", move); document.removeEventListener("pointerup", up); }
      document.addEventListener("pointermove", move); document.addEventListener("pointerup", up);
      ev.preventDefault();
    };
    var ms = sel(me.macros.map(function (x) { return [x.id, x.name]; }), me.macroSel);
    ms.onchange = function () { if (!discardOk()) { ms.value = me.macroSel; return; } q3MacroStop(); me.macroSel = ms.value; me.macroDraft = null; me.macroDirty = false; q3MacroRender(); };
    if (me.macros.length) head.appendChild(ms);
    btn("+ New", function () { if (!discardOk()) return; var x = q3MacroNew(); me.macroSel = x.id; q3MacroSaved(); q3MacroRender(); }, "Add a macro", head);
    btn("\u2715", function () { q3MacroPanel(false); }, "Close the macro editor", head).className = "qb3d-macro-x";
    if (!m) {
      P.appendChild(el("div", "qb3d-muted qb3d-hint", "No macros yet. Click + New, add steps, then try them with Simulate (nothing is sent to the Core). Or start from a preset or a library file."));
      var e1 = el("div", "qb3d-macro-add"); P.appendChild(e1);
      var eps = sel(Q3_MACRO_PRESETS.map(function (x, i) { return [String(i), x.name]; }), "0"); e1.appendChild(eps);
      btn("Add preset", function () { if (!discardOk()) return; var x = q3MacroAddPreset(Number(eps.value)); if (x) { me.macroSel = x.id; q3MacroSaved(); q3MacroRender(); } }, "Add the preset as a new macro", e1);
      btn("Import\u2026", function () { q3MacroImportPick(); }, "Load macros from a library file", e1);
      return;
    }

    var meta = el("div", "qb3d-macro-meta"); P.appendChild(meta);
    var nm = inp(m.name, "Name"); nm.onchange = function () { m.name = nm.value.trim() || m.id; q3MacroDirty(); q3MacroRender(); };
    meta.appendChild(nm);
    var lp = el("label"), lc = el("input"); lc.type = "checkbox"; lc.checked = !!m.loop;
    lc.onchange = function () { m.loop = lc.checked; q3MacroDirty(); };
    lp.appendChild(lc); lp.appendChild(document.createTextNode(" Loop")); meta.appendChild(lp);
    ui.macroSaveBtn = btn("Save", function () {
      orig.name = m.name; orig.loop = !!m.loop; orig.steps = q3Clone(m.steps || []);
      me.macroDirty = false; q3MacroSaved(); q3MacroRender(); q3Status("Saved \u201C" + m.name + "\u201D");
    }, "Apply the changes to the macro. Run Test, Run Macro links and the project file use the saved version.", meta);
    ui.macroRevertBtn = btn("Revert", function () { me.macroDraft = null; me.macroDirty = false; q3MacroRender(); q3Status("Reverted to the saved macro"); }, "Throw away the unsaved changes", meta);
    q3MacroDirtySync();
    btn("Duplicate", function () { var x = q3MacroDuplicate(m); me.macroSel = x.id; q3MacroSaved(); q3MacroRender(); q3Status("Duplicated as \u201C" + x.name + "\u201D"); }, "Copy this macro with all its steps", meta);
    btn("Delete", function () {
      if (!confirm("Delete the macro \u201C" + m.name + "\u201D?")) return;
      q3MacroStop(); me.macros = me.macros.filter(function (x) { return x !== orig; }); me.macroSel = null; me.macroDraft = null; me.macroDirty = false;
      q3MacroSaved(); q3MacroRender();
    }, "Delete this macro (objects that run it keep a dead link until changed)", meta);

    var list = el("div", "qb3d-macro-steps"); P.appendChild(list);
    var targets = [["self", "\u2605 Self (the object that runs this macro)"]].concat(q3MacroTargets()), tmap = {};
    targets.forEach(function (t) { tmap[t[0]] = t[1]; });
    var tsAt = q3MacroTimes(m);
    m.steps.forEach(function (s, i) {
      var r = el("div", "qb3d-macro-step"); list.appendChild(r);
      // Drag the handle to reorder. The start times of the steps are redistributed in the new order, so the order is what plays.
      var grip = el("span", "qb3d-macro-grip", "\u2630"); grip.draggable = true; grip.title = "Drag to reorder";
      grip.ondragstart = function (ev) {
        me.macroDragI = i; r.classList.add("dragging");
        try { ev.dataTransfer.effectAllowed = "move"; ev.dataTransfer.setData("text/plain", String(i)); ev.dataTransfer.setDragImage(r, 12, 12); } catch (e) {}
      };
      grip.ondragend = function () { me.macroDragI = null; r.classList.remove("dragging"); Array.prototype.forEach.call(list.children, function (n) { delete n.dataset.drop; }); };
      r.ondragover = function (ev) {
        if (me.macroDragI == null) return;
        ev.preventDefault();
        var bb = r.getBoundingClientRect(); r.dataset.drop = ev.clientY > bb.top + bb.height / 2 ? "after" : "before";
      };
      r.ondragleave = function () { delete r.dataset.drop; };
      r.ondrop = function (ev) {
        ev.preventDefault(); ev.stopPropagation();
        var from = me.macroDragI, after = r.dataset.drop === "after"; me.macroDragI = null; delete r.dataset.drop;
        if (from == null) return;
        var to = i + (after ? 1 : 0); if (from < to) to--;
        if (to === from) return;
        m.steps.splice(to, 0, m.steps.splice(from, 1)[0]);   // the order is the play order
        q3MacroDirty(); q3MacroRender();
      };
      r.appendChild(grip);
      if (i === 0) r.appendChild(el("span", "qb3d-muted qb3d-macro-first", "Start"));
      else {
        var sw = sel([["after", "After previous"], ["with", "With previous"]], s.start === "with" ? "with" : "after");
        sw.title = "After previous: starts when everything above has finished. With previous: starts together with the step above.";
        sw.onchange = function () { s.start = sw.value; q3MacroDirty(); q3MacroRender(); };
        r.appendChild(sw);
      }
      var t = inp(s.delay || 0, "ms", "62px"); t.type = "number"; t.min = "0"; t.step = "100"; t.title = "Delay (ms) added to the start";
      t.onchange = function () { s.delay = Math.max(0, Math.round(Number(t.value) || 0)); q3MacroDirty(); q3MacroRender(); };
      r.appendChild(el("span", "qb3d-muted", "+"));
      r.appendChild(t);
      r.appendChild(el("span", "qb3d-muted qb3d-macro-at", "@" + (tsAt[i] / 1000).toFixed(2) + "s"));
      var ty = sel(Object.keys(Q3_STEP).map(function (k) { return [k, Q3_STEP[k]]; }), s.type);
      ty.onchange = function () { s.type = ty.value; q3MacroDirty(); q3MacroRender(); };
      r.appendChild(ty);
      var f = el("div", "qb3d-macro-fields"); r.appendChild(f);
      function ch() { q3MacroDirty(); }
      if (s.type === "send") {
        function compList() { return me.catalog && me.catalog.length ? me.catalog : real; }
        function compOptions(keep) {
          var o = [["", "(select Component)"]].concat(compList().map(function (c) { return [c.Name, c.Name]; }).sort(function (a, b) { return a[1].localeCompare(b[1]); }));
          if (keep && !o.some(function (x) { return x[0] === keep; })) o.push([keep, "(missing) " + keep]);
          return o;
        }
        var c1 = sel(compOptions(s.comp), s.comp || ""), c2 = sel([["", "(select Control)"]], s.ctl || ""), md = sel([["set", "Set"], ["toggle", "Toggle"], ["press", "Pulse"]], s.mode || "set"), v = inp(s.value, "Value", "64px");
        c1.title = "Choose a Q-SYS component Code Name"; c2.title = "Choose a control in the selected component";
        function fillMacroControls(keep) {
          var c = compList().filter(function (x) { return x.Name === c1.value; })[0], opts = [["", "(select Control)"]].concat(((c && c.controls) || []).map(function (k) { return [k.Name, k.Name]; }).sort(function (a, b) { return a[1].localeCompare(b[1]); }));
          if (keep && !opts.some(function (x) { return x[0] === keep; })) opts.push([keep, "(missing) " + keep]);
          c2.textContent = ""; opts.forEach(function (x) { var op = el("option", null, x[1]); op.value = x[0]; c2.appendChild(op); });
          c2.value = keep || "";
        }
        fillMacroControls(s.ctl || "");
        q3LoadCatalog().then(function () {
          c1.textContent = ""; compOptions(s.comp).forEach(function (x) { var op = el("option", null, x[1]); op.value = x[0]; c1.appendChild(op); });
          c1.value = s.comp || ""; fillMacroControls(s.ctl || "");
        });
        c1.onchange = function () { s.comp = c1.value; s.ctl = ""; fillMacroControls(""); ch(); };
        c2.onchange = function () { s.ctl = c2.value; ch(); };
        md.onchange = function () { s.mode = md.value; v.style.display = md.value === "set" ? "" : "none"; ch(); }; v.onchange = function () { s.value = v.value; ch(); };
        v.style.display = (s.mode || "set") === "set" ? "" : "none";
        f.appendChild(c1); f.appendChild(c2); f.appendChild(md); f.appendChild(v);
      } else if (s.type === "camera") {
        var d = inp(s.dur || 1000, "ms", "62px"); d.type = "number"; d.min = "1"; d.step = "100"; d.title = "Move duration (ms)";
        d.onchange = function () { s.dur = Math.max(1, Math.round(Number(d.value) || 1000)); ch(); };
        var cvm = sel([["fixed", "Fixed view"], ["focus", "Follow an object"]], s.focus !== undefined ? "focus" : "fixed");
        cvm.title = "Fixed view: a stored camera position. Follow an object: the camera keeps the stored offset from the object and looks at it, wherever the object is.";
        cvm.onchange = function () {
          if (cvm.value === "focus") { s.focus = s.focus || "self"; delete s.pos; delete s.target3; } else { delete s.focus; delete s.offset; }
          ch(); q3MacroRender();
        };
        f.appendChild(cvm);
        if (s.focus !== undefined) {
          var fts = sel([["self", "\u2605 Self (the object that runs this macro)"]].concat(q3MacroTargets()), s.focus || "self");
          fts.onchange = function () { s.focus = fts.value; ch(); };
          f.appendChild(fts);
          f.appendChild(el("span", "qb3d-muted", s.offset ? "offset saved" : "no offset yet (default 3 m in front)"));
          btn("Use current view", function () {
            var fid = s.focus === "self" ? q3MacroSelfId() : s.focus, fo = fid && me.objs[fid];
            if (!fo) { q3Status("Select the object first (Self = the selected object in the editor).", true); return; }
            var wp = new me.T.Vector3(); fo.getWorldPosition(wp);
            var c = me.camera.position; s.offset = [q3r(c.x - wp.x), q3r(c.y - wp.y), q3r(c.z - wp.z)];
            ch(); q3MacroRender(); q3Status("Camera step: offset from the object stored");
          }, "Store where the camera is now, relative to the object", f);
        } else {
          f.appendChild(el("span", "qb3d-muted", s.pos ? "view saved" : "no view yet"));
          btn("Use current view", function () {
            var c = me.camera.position, q = me.orbit.target;
            s.pos = [q3r(c.x), q3r(c.y), q3r(c.z)]; s.target3 = [q3r(q.x), q3r(q.y), q3r(q.z)];
            ch(); q3MacroRender(); q3Status("Camera step: current view stored");
          }, "Store the current camera position and orbit target in this step", f);
        }
        f.appendChild(el("span", "qb3d-muted", "over")); f.appendChild(d);
      } else if (s.type === "tween") {
        var tg2 = sel([["", "(choose object)"]].concat(targets), s.target || "");
        tg2.onchange = function () { s.target = tg2.value; ch(); };
        var mo = sel([["abs", "Go to position (absolute)"], ["rel", "Move from current (relative)"], ["loc", "Move along its facing (local)"]], s.mode || "abs");
        mo.title = "Absolute: go to exactly these values. Relative: add these values to where the object is when the step starts.";
        mo.onchange = function () { s.mode = mo.value; delete s.tp; delete s.tr; delete s.ts; ch(); q3MacroRender(); };
        var du = inp(s.dur || 1000, "ms", "62px"); du.type = "number"; du.min = "1"; du.step = "100"; du.title = "Move duration (ms)";
        du.onchange = function () { s.dur = Math.max(1, Math.round(Number(du.value) || 1000)); ch(); };
        var ea = sel(Q3_EASE_LIST, s.ease || "smooth"); ea.title = "Speed curve of the move"; ea.onchange = function () { s.ease = ea.value; ch(); };
        f.appendChild(tg2); f.appendChild(mo); f.appendChild(el("span", "qb3d-muted", "over")); f.appendChild(du); f.appendChild(ea);
        var loc = s.mode === "loc", rel = s.mode === "rel" || loc, vecs = el("div", "qb3d-macro-vecs"); f.appendChild(vecs);
        // Axis legend: same colors as the gizmo and the grid axes
        var AX = [["X", "#e5484d"], ["Y", "#2ea043"], ["Z", "#3b82f6"]];
        var lg = el("div", "qb3d-muted qb3d-axlg"); vecs.appendChild(lg);
        (loc ? [["X", "red", "+ its left / \u2212 its right"], ["Y", "green", "+ up / \u2212 down"], ["Z", "blue", "+ forward / \u2212 back"]] : [["X", "red", "+ right / \u2212 left"], ["Y", "green", "+ up / \u2212 down"], ["Z", "blue", "+ toward you / \u2212 away"]]).forEach(function (a, i) {
          var sp = el("span"), bb = el("b", null, a[0]); bb.style.color = AX[i][1];
          sp.appendChild(bb); sp.appendChild(document.createTextNode(" " + a[1] + ": " + a[2])); lg.appendChild(sp);
        });
        var TIP = {
          tp: loc ? ["X (red): + its left / \u2212 its right", "Y (green): + up / \u2212 down", "Z (blue): + forward / \u2212 back (the way it faces)"] : ["X (red): + right / \u2212 left", "Y (green): + up / \u2212 down", "Z (blue): + toward you / \u2212 away (default view)"],
          tr: ["Rotate around the X (red) axis, degrees", "Rotate around the Y (green) axis, degrees", "Rotate around the Z (blue) axis, degrees"],
          ts: ["Scale along X (red)", "Scale along Y (green)", "Scale along Z (blue)"]
        };
        [["tp", "Position (m)", 0, rel ? 0 : null], ["tr", "Rotation (\u00B0)", 1, 0], ["ts", rel ? "Scale (\u00D7)" : "Scale", 2, 1]].forEach(function (c) {
          var key = c[0], line = el("div", "qb3d-macro-vec"), on = el("input"), lab = el("label");
          on.type = "checkbox"; on.checked = !!s[key]; lab.appendChild(on); lab.appendChild(document.createTextNode(" " + c[1])); line.appendChild(lab);
          [0, 1, 2].forEach(function (i) {
            var w = el("span", "qb3d-ax"), chip = el("i", null, AX[i][0]), n = el("input");
            chip.style.background = AX[i][1]; w.title = TIP[key][i];
            n.type = "number"; n.step = key === "tr" ? "5" : ".1"; w.style.display = s[key] ? "" : "none";
            n.value = s[key] ? s[key][i] : "";
            n.oninput = function () { if (!s[key]) return; s[key][i] = Number(n.value) || 0; q3PreviewRefresh(); };
            n.onchange = function () { s[key][i] = Number(n.value) || 0; ch(); q3PreviewRefresh(); };
            w.appendChild(chip); w.appendChild(n); line.appendChild(w);
          });
          function current() {
            var o = s.target ? me.objs[s.target] : null, D = 180 / Math.PI;
            if (rel) return key === "ts" ? [1, 1, 1] : [0, 0, 0];
            if (!o) return key === "ts" ? [1, 1, 1] : [0, 0, 0];
            return key === "tp" ? [q3r(o.position.x), q3r(o.position.y), q3r(o.position.z)] : key === "tr" ? [q3r(o.rotation.x * D), q3r(o.rotation.y * D), q3r(o.rotation.z * D)] : [q3r(o.scale.x), q3r(o.scale.y), q3r(o.scale.z)];
          }
          on.onchange = function () {
            if (on.checked) s[key] = current(); else delete s[key];
            ch(); q3MacroRender();
          };
          if (s[key] && !rel) {
            var use = el("button", null, "Use current"); use.type = "button"; use.title = "Take this value from the object as it is now";
            use.onclick = function () { s[key] = current(); ch(); q3MacroRender(); }; line.appendChild(use);
          }
          vecs.appendChild(line);
        });
        // Start -> end preview, computed from the earlier steps of the same object
        var pv = el("div", "qb3d-macro-pv"); vecs.appendChild(pv);
        pv._upd = function () {
          pv.textContent = "";
          var r = q3TweenPreview(m, s);
          if (!r || !(r.tp || r.tr || r.ts)) return;
          pv.appendChild(el("div", "t", "Preview: start \u2192 end (X, Y, Z)"));
          [["tp", "Position"], ["tr", "Rotation"], ["ts", "Scale"]].forEach(function (c) {
            var d = r[c[0]]; if (!d) return;
            var same = d.from.every(function (v, j) { return Math.abs(v - d.to[j]) < 1e-6; });
            pv.appendChild(el("div", same ? "same" : "", c[1] + ": " + q3Fmt(d.from) + " \u2192 " + q3Fmt(d.to) + (same ? "  (no change)" : "")));
          });
        };
        pv._upd();
        vecs.appendChild(el("div", "qb3d-muted qb3d-hint", loc
          ? "Like relative, but the position values follow the object's own direction: Z = 3 moves it 3 m forward (the way it faces, glTF models face +Z), Z = \u22123 backs up. Turn it first with a rotation step and the next move follows the new direction."
          : rel
          ? "Adds these values to where the object is when the step starts. X = 3 moves it 3 m to the right; run it again and it moves another 3 m. To come back, use the opposite values (\u22123) or an absolute step. Tick only the parts to change."
          : "Goes to exactly these values, wherever the object is now. X = 3 puts it 3 m to the right of the scene origin (0, 0, 0). Tick a part and press Use current to start from the present value. Stop / Simulate end puts the object back."));
      } else if (s.type === "orbit" || s.type === "camorbit") {
        var isCam = s.type === "camorbit";
        if (!isCam) {
          var og = sel([["", "(choose object)"]].concat(targets), s.target || ""); og.onchange = function () { s.target = og.value; ch(); };
          var oc = sel([["", "around Scene origin"]].concat(targets.filter(function (t) { return t[0] !== "self"; }).map(function (t) { return [t[0], "around " + t[1]]; })), s.center || "");
          oc.title = "Center of the circle: another object, or the scene origin";
          oc.onchange = function () { if (oc.value) s.center = oc.value; else delete s.center; ch(); };
          f.appendChild(og); f.appendChild(oc);
        }
        var oa = inp(s.ang == null ? 360 : s.ang, "deg", "62px"); oa.type = "number"; oa.step = "45";
        oa.title = "Angle to travel in degrees (360 = one lap, negative = the other way)";
        oa.onchange = function () { s.ang = Number(oa.value) || 0; ch(); };
        var od = inp(s.dur || 1000, "ms", "62px"); od.type = "number"; od.min = "1"; od.step = "100"; od.title = "Duration (ms)";
        od.onchange = function () { s.dur = Math.max(1, Math.round(Number(od.value) || 1000)); ch(); };
        var oe = sel(Q3_EASE_LIST, s.ease || "smooth"); oe.onchange = function () { s.ease = oe.value; ch(); };
        f.appendChild(el("span", "qb3d-muted", "angle")); f.appendChild(oa); f.appendChild(el("span", "qb3d-muted", "over")); f.appendChild(od); f.appendChild(oe);
        if (!isCam) {
          var tl = el("label"), tc = el("input"); tc.type = "checkbox"; tc.checked = s.turn !== false;
          tc.onchange = function () { if (tc.checked) delete s.turn; else s.turn = false; ch(); };
          tl.appendChild(tc); tl.appendChild(document.createTextNode(" Turn with it")); tl.title = "Rotate the object along the circle so the same side keeps facing the center"; f.appendChild(tl);
        }
        f.appendChild(el("div", "qb3d-muted qb3d-hint", isCam
          ? "Circles the camera around the point it is looking at, keeping its distance and height. Positive angles go counter-clockwise seen from above."
          : "Circles the object around the center on the floor plane, keeping its height. Positive angles go counter-clockwise seen from above. Stop / Simulate end puts the object back."));
      } else if (s.type === "macro") {
        var others = me.macros.filter(function (x) { return x !== m; }).map(function (x) { return [x.id, x.name]; });
        var ns = sel([["", "(choose macro)"]].concat(others), s.macro || ""); ns.onchange = function () { s.macro = ns.value; ch(); };
        var nt = sel([["", "Same Self as this macro"]].concat(targets.filter(function (t) { return t[0] !== "self"; })), s.target && s.target !== "self" ? s.target : "");
        nt.title = "Object the nested macro acts on as its Self"; nt.onchange = function () { if (nt.value) s.target = nt.value; else delete s.target; ch(); };
        f.appendChild(ns); f.appendChild(nt);
        f.appendChild(el("div", "qb3d-muted qb3d-hint", "Starts the other macro at this time. Its steps run in parallel with the steps that follow here."));
      } else if (s.type === "light") {
        var lm = sel([["on", "Turn ON"], ["off", "Turn OFF"], ["toggle", "Toggle"]], s.act || "on");
        lm.onchange = function () { s.act = lm.value; ch(); };
        var ltok = String(s.lights || "").split(",").filter(Boolean), lboxes = [];
        var ldet = el("details"), lsum = el("summary"), llist = el("div");
        lsum.style.cursor = "pointer"; llist.style.cssText = "max-height:180px;overflow:auto;padding:2px 0";
        function lsync() { var n = q3LightsByTokens(ltok.join(",")).length; lsum.textContent = ltok.length ? "Lights: " + n + " selected" : "Lights: none selected"; }
        function lbox(label, tok) {
          var lb = el("label", "qb3d-chk"), cb = el("input");
          cb.type = "checkbox"; cb.checked = ltok.indexOf(tok) >= 0 || (ltok.indexOf("*") >= 0 && tok !== "*"); cb.disabled = ltok.indexOf("*") >= 0 && tok !== "*";
          cb.onchange = function () {
            var i = ltok.indexOf(tok);
            if (tok === "*") { ltok = cb.checked ? ["*"] : []; lboxes.forEach(function (x) { if (x.tok !== "*") { x.cb.disabled = cb.checked; x.cb.checked = cb.checked; } }); }
            else if (cb.checked && i < 0) ltok.push(tok); else if (!cb.checked && i >= 0) ltok.splice(i, 1);
            if (ltok.length) s.lights = ltok.join(","); else delete s.lights;
            lsync(); ch();
          };
          lboxes.push({ tok: tok, cb: cb });
          lb.appendChild(cb); lb.appendChild(el("span", null, label)); llist.appendChild(lb);
        }
        lbox("All lights", "*");
        q3LightGroups().forEach(function (n) { lbox("Light group: " + n, "@" + n); });
        var lfold = [];
        q3Lights().forEach(function (l) { for (var p = l.parent; p && p !== q3.world; p = p.parent) if (p.userData && p.userData.qid && lfold.indexOf(p) < 0) lfold.push(p); });
        lfold.forEach(function (g) { lbox("Group: " + (g.name || "Group"), g.userData.qid); });
        q3Lights().forEach(function (l) { lbox("Light: " + (l.name || "(unnamed)") + (l.userData.qspot.type === "all" ? " (ambient)" : ""), l.userData.qid); });
        if (!q3Lights().length) llist.appendChild(el("div", "qb3d-muted qb3d-hint", "No lights in the scene yet. Add one from + Add > LIGHTS."));
        lsync(); ldet.appendChild(lsum); ldet.appendChild(llist);
        f.appendChild(lm); f.appendChild(ldet);
        f.appendChild(el("div", "qb3d-muted qb3d-hint", "Turns the chosen lights, light groups or Groups on or off in the browser, like a Light Switch object. Nothing is sent to the Core. Place it before or after Return flicked objects."));
      } else if (s.type === "flickhome") {
        var fg = sel([["", "All flicked objects"]].concat(targets), s.target || ""); fg.title = "Which flicked object to return";
        fg.onchange = function () { if (fg.value) s.target = fg.value; else delete s.target; ch(); };
        f.appendChild(fg);
        var fd = inp(s.dur || 900, "ms", "62px"); fd.type = "number"; fd.min = "50"; fd.step = "100"; fd.title = "Duration (ms)";
        fd.onchange = function () { s.dur = Math.max(50, Math.round(Number(fd.value) || 900)); ch(); };
        var fe = sel(Q3_EASE_LIST, s.ease || "smooth"); fe.onchange = function () { s.ease = fe.value; ch(); };
        f.appendChild(el("span", "qb3d-muted", "over")); f.appendChild(fd); f.appendChild(fe);
        f.appendChild(el("div", "qb3d-muted qb3d-hint", "Run Test: glides the chosen flicked object (and its children) back to its default position. \u201CAll\u201D returns everything that was flicked. Add one step per object to return several."));
      } else if (s.type === "anim" || s.type === "animstop") {
        var roots = Object.keys(me.clips).filter(function (id) { var r = me.objs[id + ":0"]; return r && r.parent; });   // detached (deleted) models are skipped
        var mt = sel([["", "(choose GLB model)"]].concat(roots.map(function (id) { return [id + ":0", me.objs[id + ":0"].name || me.assets[id].name]; })), s.target || "");
        mt.onchange = function () { s.target = mt.value; delete s.clip; ch(); q3MacroRender(); };
        f.appendChild(mt);
        if (s.type === "anim") {
          var ar2 = q3AnimRoot(s.target), cl = ar2 ? (me.clips[ar2.asset] || []) : [];
          var cs = sel(cl.length ? cl.map(function (c) { return [c.name, c.name + " (" + (Math.round(c.duration * 10) / 10) + "s)"]; }) : [["", s.target ? "(no clips in this model)" : "(choose model first)"]], s.clip || (cl[0] && cl[0].name) || "");
          cs.onchange = function () { s.clip = cs.value; ch(); };
          if (cl.length && !s.clip) s.clip = cl[0].name;
          var lo = sel([["once", "Once"], ["repeat", "Repeat"]], s.loop || "once"); lo.onchange = function () { s.loop = lo.value; ch(); };
          var sp = inp(s.speed || 1, "speed", "52px"); sp.type = "number"; sp.step = ".25"; sp.min = ".1"; sp.title = "Playback speed (1 = normal)";
          sp.onchange = function () { s.speed = Number(sp.value) || 1; ch(); };
          f.appendChild(cs); f.appendChild(lo); f.appendChild(sp);
        }
      } else {
        var tg = sel([["", "(choose object)"]].concat(targets), s.target || "");
        tg.onchange = function () { s.target = tg.value; ch(); };
        f.appendChild(tg);
        if (s.type === "show" || s.type === "hide") {
          var tr2 = sel(Q3_TRANS_LIST, s.trans || ""); tr2.title = "How the object appears / disappears";
          tr2.onchange = function () { if (tr2.value) s.trans = tr2.value; else delete s.trans; delete s.dur; ch(); q3MacroRender(); };
          f.appendChild(tr2);
          var tk2 = s.trans ? q3TransKey(s.trans, s.type === "show") : null;
          if (tk2) {
            var td = inp(s.dur || Q3_TRANS[tk2].dur, "ms", "62px"); td.type = "number"; td.min = "50"; td.step = "100"; td.title = "Transition duration (ms)";
            td.onchange = function () { s.dur = Math.max(50, Math.round(Number(td.value) || Q3_TRANS[tk2].dur)); ch(); };
            f.appendChild(td);
          }
        }
        if (s.type === "fx") {
          var fx = sel([["", "Object's own effect"]].concat(Object.keys(Q3_FX).map(function (k) { return [k, Q3_FX[k].label]; })), s.fx || "");
          fx.onchange = function () { if (fx.value) s.fx = fx.value; else delete s.fx; ch(); };
          f.appendChild(fx);
        }
      }
      var act = el("span", "qb3d-macro-act"); r.appendChild(act);
      btn("\u25B6", function () {
        if (s.type === "macro") { var sm = q3MacroById(s.macro); if (sm) q3MacroPlay(sm, true, s.target && s.target !== "self" ? s.target : ""); return; }
        q3MacroDo(q3MacroResolve(s, q3MacroSelfId()), true);
      }, "Try this step only (Simulate)", act);
      btn("\u29C9", function () { var c = q3Clone(s); m.steps.splice(i + 1, 0, c); ch(); q3MacroRender(); }, "Duplicate the step", act);
      var others2 = me.macros.filter(function (x) { return x.id !== m.id; });
      if (others2.length) {
        var cp = sel([["", "\u21E2"]].concat(others2.map(function (x) { return [x.id, x.name]; })), "");
        cp.title = "Copy this step to the end of another macro (saved at once)";
        cp.onchange = function () {
          var dst = q3MacroById(cp.value); if (!dst) return;
          var c = q3Clone(s); c.start = "after"; if (!dst.steps.length) c.delay = 0;
          dst.steps.push(c); q3MacroSaved(); cp.value = ""; q3Status("Copied the step to \u201C" + dst.name + "\u201D");
        };
        act.appendChild(cp);
      }
      btn("\u2715", function () { m.steps.splice(i, 1); ch(); q3MacroRender(); }, "Remove the step", act);
    });
    var add = el("div", "qb3d-macro-add"); P.appendChild(add);
    btn("+ Step", function () {
      var c = me.camera.position, q = me.orbit.target;
      m.steps.push({ start: "after", delay: 0, type: "camera", pos: [q3r(c.x), q3r(c.y), q3r(c.z)], target3: [q3r(q.x), q3r(q.y), q3r(q.z)], dur: 1000 });
      q3MacroDirty(); q3MacroRender();
    }, "Add a step (starts as a camera move with the current view)", add);

    var run = el("div", "qb3d-macro-run"); P.appendChild(run);
    btn("\u25B6 Simulate", function () { q3MacroPlay(m, true); }, "Play on screen only. Nothing is sent to the Core.", run).className = "qb3d-macro-sim";
    btn("\u25CF Record", q3RecordStart, "Record Run Test actions and camera moves as a new macro", run);
    btn("\u25B6 Run (live)", function () {
      if (confirm("Run \u201C" + m.name + "\u201D for real? Send steps will operate the Core.")) q3MacroPlay(m, false);
    }, "Play and send the Send steps to the Core", run);
    btn("\u25A0 Stop", function () { q3MacroStop(); q3Status("Macro stopped"); }, "Stop and restore objects shown or hidden by the macro", run);
    ui.macroPlayState = el("span", "qb3d-muted"); run.appendChild(ui.macroPlayState); q3MacroUiSync();
    // Replace a target in all steps at once (reuse a macro for another object)
    var used = [];
    m.steps.forEach(function (s) { [s.target, s.center, s.focus].forEach(function (v) { if (v && used.indexOf(v) < 0) used.push(v); }); });
    if (used.length) {
      var rt = el("div", "qb3d-macro-add"); P.appendChild(rt);
      rt.appendChild(el("span", "qb3d-muted", "Replace target"));
      var rf = sel(used.map(function (v) { return [v, tmap[v] || ("(missing: " + v + ")")]; }), used[0]);
      var rto = sel(targets, "self");
      rt.appendChild(rf); rt.appendChild(el("span", "qb3d-muted", "\u2192")); rt.appendChild(rto);
      btn("Replace", function () {
        var n = q3MacroRetarget(m, rf.value, rto.value);
        q3MacroDirty(); q3MacroRender(); q3Status("Replaced " + n + " target reference(s)");
      }, "Change this target in every step of the macro", rt);
    }
    // Library: presets, export / import (JSON file, works across projects)
    var lb = el("div", "qb3d-macro-add"); P.appendChild(lb);
    lb.appendChild(el("span", "qb3d-muted", "Library"));
    var ps = sel(Q3_MACRO_PRESETS.map(function (x, i) { return [String(i), x.name]; }), "0");
    lb.appendChild(ps);
    btn("Add preset", function () { if (!discardOk()) return; var x = q3MacroAddPreset(Number(ps.value)); if (x) { me.macroSel = x.id; q3MacroSaved(); q3MacroRender(); } }, "Add the preset as a new macro. A selected object gets it as its Run Macro.", lb);
    var lb2 = el("div", "qb3d-macro-add"); P.appendChild(lb2);
    btn("Export this", function () { q3MacroExport([m], m.name); }, "Save this macro as a JSON file (targets are stored by name)", lb2);
    btn("Export all", function () { q3MacroExport(me.macros, (me.world.name || "scene") + "-macros"); }, "Save every macro of this project as one JSON file", lb2);
    btn("Import\u2026", function () { q3MacroImportPick(); }, "Load macros from a library file. Targets are matched by name in this scene.", lb2);
    P.appendChild(el("div", "qb3d-muted qb3d-hint", "Steps play from top to bottom: \u201CAfter previous\u201D waits until everything above has finished, \u201CWith previous\u201D starts together with the step above; the delay is added to that. Drag \u2630 to reorder. Show / Hide and animations only last while playing; Stop restores the original state. Link a macro to an object under Properties \u2192 Run Macro."));
  }

  // Button style keys (hs.ui): font, size, weight, italic, underline, transform, spacing, lineHeight, align,
  // color, bg, bgOpacity, borderColor, borderWidth, borderStyle, radius, padX, padY, minWidth,
  // tsColor, tsX, tsY, tsBlur (text shadow), bsColor, bsX, bsY, bsBlur, bsSpread (box shadow), opacity
  var Q3_BTN_FONTS = ["system-ui", "Yu Gothic", "Meiryo", "Yu Mincho", "MS Gothic", "Hiragino Sans", "Noto Sans JP", "Arial", "Segoe UI", "Helvetica", "Verdana", "Georgia", "Times New Roman", "Consolas", "Courier New"];
  function q3BtnStyleFields(box, ui, row, save) {
    function sec(t) { box.appendChild(el("div", "qb3d-prop-sub", t)); }
    function num(k, ph, step, min, max) {
      var i = el("input"); i.type = "number"; i.step = step || "1"; if (min != null) i.min = min; if (max != null) i.max = max; i.placeholder = ph;
      i.value = ui[k] == null ? "" : ui[k];
      i.onchange = function () { if (i.value === "") delete ui[k]; else ui[k] = Number(i.value); save(); };
      return i;
    }
    function pick(k, opts) {
      var sl = el("select"); opts.forEach(function (o) { var op = el("option", null, o[1]); op.value = o[0]; sl.appendChild(op); });
      sl.value = ui[k] || ""; sl.onchange = function () { if (sl.value) ui[k] = sl.value; else delete ui[k]; save(); };
      return sl;
    }
    function col(k, def) {
      var w = el("div", "qb3d-colfield"), c = el("input"), x = el("button", null, "\u00D7");
      c.type = "color"; c.value = ui[k] || def; x.type = "button"; x.title = "Back to default";
      w.classList.toggle("unset", !ui[k]);
      c.onchange = function () { ui[k] = c.value; w.classList.remove("unset"); save(); };
      x.onclick = function () { delete ui[k]; c.value = def; w.classList.add("unset"); save(); };
      w.appendChild(c); w.appendChild(x); return w;
    }
    function multi() { var w = el("div", "qb3d-multi"); for (var a = 0; a < arguments.length; a++) w.appendChild(arguments[a]); return w; }
    sec("Text");
    var fi = el("input"), dl = el("datalist"); fi.type = "text"; fi.placeholder = "(default)"; fi.value = ui.font || "";
    dl.id = "qb3d-btnfonts"; Q3_BTN_FONTS.concat(typeof localFonts !== "undefined" ? localFonts : []).forEach(function (f) { var o = el("option"); o.value = f; dl.appendChild(o); });
    fi.setAttribute("list", dl.id); fi.onchange = function () { if (fi.value.trim()) ui.font = fi.value.trim(); else delete ui.font; save(); };
    row(box, "Font", fi); box.appendChild(dl);
    row(box, "Size (px)", num("size", "12", "1", "6", "200"));
    row(box, "Weight", pick("weight", [["", "(default 600)"], ["300", "Light 300"], ["400", "Regular 400"], ["500", "Medium 500"], ["600", "Semibold 600"], ["700", "Bold 700"], ["800", "Extra bold 800"], ["900", "Black 900"]]));
    row(box, "Style", multi(pick("italic", [["", "Normal"], ["italic", "Italic"]]), pick("underline", [["", "No line"], ["underline", "Underline"], ["line-through", "Strike"], ["overline", "Overline"]])));
    row(box, "Case", pick("transform", [["", "As typed"], ["uppercase", "UPPERCASE"], ["lowercase", "lowercase"], ["capitalize", "Capitalize"]]));
    row(box, "Spacing", multi(num("spacing", "letter px", ".1"), num("lineHeight", "line", ".05", "0.5", "4")));
    row(box, "Align", pick("align", [["", "Center"], ["left", "Left"], ["right", "Right"]]));
    row(box, "Color", col("color", "#ffffff"));
    sec("Text shadow");
    row(box, "Color", col("tsColor", "#000000"));
    row(box, "X / Y / Blur", multi(num("tsX", "x"), num("tsY", "y"), num("tsBlur", "blur", "1", "0")));
    sec("Box");
    row(box, "Fill", col("bg", "#2f7fb4"));
    row(box, "Fill opacity", num("bgOpacity", "100", "5", "0", "100"));
    row(box, "Border", multi(col("borderColor", "#2f7fb4"), num("borderWidth", "1", "1", "0")));
    row(box, "Line", pick("borderStyle", [["", "Solid"], ["dashed", "Dashed"], ["dotted", "Dotted"], ["double", "Double"], ["none", "None"]]));
    row(box, "Radius (px)", num("radius", "pill", "1", "0"));
    row(box, "Padding", multi(num("padY", "7 v", "1", "0"), num("padX", "14 h", "1", "0")));
    row(box, "Min width", num("minWidth", "auto", "1", "0"));
    row(box, "Opacity %", num("opacity", "100", "5", "0", "100"));
    sec("Box shadow");
    row(box, "Color", col("bsColor", "#000000"));
    row(box, "X / Y", multi(num("bsX", "0"), num("bsY", "3")));
    row(box, "Blur / Spread", multi(num("bsBlur", "12", "1", "0"), num("bsSpread", "0")));
    var rs = el("button", null, "Reset button style"); rs.type = "button";
    rs.onclick = function () { Object.keys(ui).forEach(function (k) { if (k !== "type" && k !== "text") delete ui[k]; }); save(); };
    box.appendChild(rs);
  }
  function q3Hex(c, a) {   // #rrggbb + 0..1 alpha -> rgba()
    var m = /^#?([0-9a-f]{2})([0-9a-f]{2})([0-9a-f]{2})$/i.exec(c || "");
    return m ? "rgba(" + parseInt(m[1], 16) + "," + parseInt(m[2], 16) + "," + parseInt(m[3], 16) + "," + a + ")" : c;
  }
  // Inline styles with !important so they beat the default button look; unset keys keep the default
  function q3BtnApplyStyle(b, ui, hsColor) {
    var key = JSON.stringify(ui) + hsColor;
    if (b._sk === key) return;
    b._sk = key;
    var css = {}, has = function (k) { return ui[k] != null && ui[k] !== ""; }, px = function (v) { return v + "px"; };
    if (has("font")) css["font-family"] = /[,"']/.test(ui.font) ? ui.font : "\"" + ui.font + "\", system-ui, sans-serif";
    if (has("size")) css["font-size"] = px(ui.size);
    if (has("weight")) css["font-weight"] = ui.weight;
    if (has("italic")) css["font-style"] = ui.italic;
    if (has("underline")) css["text-decoration"] = ui.underline;
    if (has("transform")) css["text-transform"] = ui.transform;
    if (has("spacing")) css["letter-spacing"] = px(ui.spacing);
    if (has("lineHeight")) css["line-height"] = String(ui.lineHeight);
    if (has("align")) css["text-align"] = ui.align;
    if (has("color")) css.color = ui.color;
    if (has("tsColor") || has("tsX") || has("tsY") || has("tsBlur"))
      css["text-shadow"] = px(ui.tsX || 0) + " " + px(ui.tsY == null ? 1 : ui.tsY) + " " + px(ui.tsBlur == null ? 2 : ui.tsBlur) + " " + (ui.tsColor || "#000000");
    if (has("bg") || has("bgOpacity")) css.background = q3Hex(ui.bg || hsColor || "#2f7fb4", has("bgOpacity") ? ui.bgOpacity / 100 : 1);
    if (has("borderColor")) css["border-color"] = ui.borderColor;
    if (has("borderWidth")) css["border-width"] = px(ui.borderWidth);
    if (has("borderStyle")) css["border-style"] = ui.borderStyle;
    if (has("radius")) css["border-radius"] = px(ui.radius);
    if (has("padX") || has("padY")) css.padding = px(has("padY") ? ui.padY : 7) + " " + px(has("padX") ? ui.padX : 14);
    if (has("minWidth")) css["min-width"] = px(ui.minWidth);
    if (has("opacity")) css.opacity = String(ui.opacity / 100);
    if (has("bsColor") || has("bsX") || has("bsY") || has("bsBlur") || has("bsSpread"))
      css["box-shadow"] = px(ui.bsX || 0) + " " + px(ui.bsY == null ? 3 : ui.bsY) + " " + px(ui.bsBlur == null ? 12 : ui.bsBlur) + " " + px(ui.bsSpread || 0) + " " + (ui.bsColor || "#000000");
    ["font-family", "font-size", "font-weight", "font-style", "text-decoration", "text-transform", "letter-spacing", "line-height", "text-align", "color", "text-shadow",
      "background", "border-color", "border-width", "border-style", "border-radius", "padding", "min-width", "opacity", "box-shadow"].forEach(function (p) {
      if (css[p] != null) b.style.setProperty(p, css[p], "important"); else b.style.removeProperty(p);
    });
  }

  // ---------- Hotspot screen buttons: an HTML button that follows a hotspot (hs.ui = { type: "button", text }) ----------
  // Shown while the hotspot is visible, so macros can bring it in with Show / take it away with Hide.
  // Hide the hotspot (eye in Properties) to start with the button hidden. Clicks work in Run Test only.
  function q3ChainTargets(o) {
    var bind = null, fx = null, macro = null;
    for (var n = o; n; n = n.parent) {
      var u = n.userData || {};
      if (!bind && u.qbind && u.qbind.mode !== "none" && u.qbind.comp && u.qbind.ctl) bind = n;
      if (!fx && u.qfx && u.qfx.type && u.qfx.type !== "none") fx = n;
      if (!macro && u.qmacro && q3MacroById(u.qmacro)) macro = n;
    }
    if (!fx && bind && !bind.userData.qfx) fx = bind;
    return { bind: bind, fx: fx, macro: macro };
  }
  function q3BtnMake(o) {
    var b = el("button", "qb3d-hsbtn"); b.type = "button";
    b.onpointerdown = function (ev) {
      ev.stopPropagation();
      if (!q3 || !q3.run) return;
      var t = q3ChainTargets(o);
      b.classList.add("down");
      if (t.bind && t.bind.userData.qbind.mode === "press") { b._held = t.bind; q3Fire(t.bind.userData.qbind, "down"); }
    };
    function release(fire) {
      b.classList.remove("down");
      if (!q3 || !q3.run) return;
      if (b._held) { var h = b._held; b._held = null; q3Fire(h.userData.qbind, "up").then(function () { setTimeout(q3LivePoll, 200); }); return; }
      if (!fire) return;
      var t = q3ChainTargets(o);
      if (t.fx) q3PlayEffect(t.fx, null);
      if (t.bind) q3Fire(t.bind.userData.qbind, "down").then(function () { setTimeout(q3LivePoll, 200); });
      if (t.macro) q3MacroPlay(q3MacroById(t.macro.userData.qmacro), false, t.macro.userData.qid);
    }
    b.onpointerup = function (ev) { ev.stopPropagation(); release(true); };
    b.onpointerleave = function () { if (b.classList.contains("down")) release(false); };
    return b;
  }
  // Called every frame: create, place and remove the buttons
  function q3BtnSync() {
    var me = q3, ui = me.ui, layer = ui.btnLayer;
    if (!layer) return;
    var w = layer.clientWidth, h = layer.clientHeight, seen = {}, v = me.v3b || (me.v3b = new me.T.Vector3());
    me.btns = me.btns || {};
    me.hs.forEach(function (o) {
      var hs = o.userData.qhs, id = o.userData.qid;
      if (!hs || !hs.ui || hs.ui.type !== "button") return;
      seen[id] = 1;
      var b = me.btns[id] || (me.btns[id] = layer.appendChild(q3BtnMake(o)));
      var txt = hs.ui.text || hs.label || o.name || "Button";
      if (b.textContent !== txt) b.textContent = txt;
      o.getWorldPosition(v); v.project(me.camera);
      var show = q3Visible(o) && v.z > -1 && v.z < 1;
      b.style.display = show ? "" : "none";
      if (!show) return;
      b.style.left = ((v.x + 1) / 2 * w) + "px"; b.style.top = ((1 - v.y) / 2 * h) + "px";
      b.style.setProperty("--hsc", hs.color || "#2f7fb4");
      q3BtnApplyStyle(b, hs.ui, hs.color);
      b.classList.toggle("live", !!o.userData.qlive);
      b.classList.toggle("preview", !me.run);
    });
    Object.keys(me.btns).forEach(function (id) { if (!seen[id]) { me.btns[id].remove(); delete me.btns[id]; } });
  }

  // ---------- project load / import ----------
  function q3Clear() {
    q3MacroStop(); q3FxStopAll(); q3LiveClear();
    q3.macros = []; q3.macroSel = null; q3.macroDraft = null; q3.macroDirty = false; q3.clips = {}; q3.mixers = {}; q3.posed = {}; q3.tweens = []; q3.tweenPosed = {}; q3.theme = ""; q3.roomLight = null; q3.roomNow = null; q3.darkNodes = {}; q3.previewDark = false; q3.isDark = false; q3SetGridStep(.5);
    if (q3.ui.macroPanel) q3MacroRender();
    q3.sel = null;
    if (q3.tc) q3.tc.detach();
    q3ClearOutlines();
    q3.world.children.slice().forEach(function (c) { q3.world.remove(c); });
    Object.keys(q3.objs).forEach(function (id) { if (id !== "root") q3Dispose(q3.objs[id]); });
    q3.objs = { root: q3.world }; q3.assets = {}; q3.collapsed = {};
    q3.world.name = "Scene";
  }
  // Collapse tree nodes at depth >= min (default 2)
  function q3CollapseDeep(o, d, min) {
    var kids = q3Children(o);
    if (d >= (min == null ? 2 : min) && kids.length) q3.collapsed[o.userData.qid] = 1;
    kids.forEach(function (k) { q3CollapseDeep(k, d + 1, min); });
  }
  // MTL transparency maps (map_d) are separate grayscale masks. Some exporters
  // incorrectly point map_d at the same image as map_Kd; interpreting the color
  // texture as an opacity mask makes otherwise opaque surfaces look patchy or
  // transparent. In that case keep map_Kd and ignore the redundant map_d entry.
  function q3SanitizeMtlAlphaMaps(source) {
    var lines = String(source || "").split(/\r?\n/), out = [], colorMap = "";
    function cleanRef(value) {
      var v = String(value || "").trim().replace(/^['"]|['"]$/g, "").replace(/\\/g, "/");
      // MTL map options precede the filename; for this comparison the final
      // token is the referenced image path (quoted paths with spaces stay intact).
      var m = v.match(/(?:^|\s)(?:-\w+\s+(?:\d+(?:\.\d+)?\s*)*)*(.+)$/);
      v = m ? m[1].trim().replace(/^['"]|['"]$/g, "") : v;
      try { v = decodeURIComponent(v); } catch (e) {}
      return v.replace(/^\.\//, "").toLowerCase();
    }
    lines.forEach(function (line) {
      var kd = line.match(/^\s*map_Kd\s+(.+?)\s*$/i);
      var d = line.match(/^\s*map_d\s+(.+?)\s*$/i);
      if (/^\s*newmtl\s+/i.test(line)) colorMap = "";
      if (kd) colorMap = cleanRef(kd[1]);
      if (d && colorMap) {
        var alphaRef = cleanRef(d[1]);
        var colorBase = colorMap.split("/").pop(), alphaBase = alphaRef.split("/").pop();
        if (alphaRef === colorMap || (colorBase && alphaBase && alphaBase === colorBase)) return;
      }
      out.push(line);
    });
    return out.join("\n");
  }
  // Convert .glb/.gltf/.obj/.fbx into a GLB ArrayBuffer so stored assets stay GLB
  function q3ToGlb(file, extra) {
    var ext = (file.name.match(/\.(\w+)$/) || [])[1].toLowerCase();
    if (ext === "glb") return file.arrayBuffer();
    var files = {}, urls = [], mtlFile = null;
    function norm(p) {
      var b = String(p || "").split("?")[0].replace(/\\/g, "/");
      try { b = decodeURIComponent(b); } catch (e) {}
      return b.replace(/^\.\//, "").replace(/\/+/g, "/").toLowerCase();
    }
    function base(p) { return norm(p).split("/").pop(); }
    var stems = {}, missing = [];
    function stem(n) { return n.replace(/\.[^.]*$/, ""); }
    (extra || []).forEach(function (f) {
      if (/\.mtl$/i.test(f.name) && !mtlFile) mtlFile = f;
      var u = URL.createObjectURL(f), rel = f.webkitRelativePath || f.name, b = base(rel);
      urls.push(u); files[norm(rel)] = u; files[b] = u; stems[stem(b)] = u;
    });
    var pick = (extra || []).filter(function (f) { return /\.mtl$/i.test(f.name); });   // prefer the MTL the OBJ names, then one named like the OBJ
    if (pick.length > 1) mtlFile = pick.filter(function (f) { return base(f.name) === base(file.name).replace(/\.\w+$/, ".mtl"); })[0] || pick[0];
    return Promise.all([qb3dLoadModules(), import("three/addons/exporters/GLTFExporter.js"), file.arrayBuffer(), mtlFile ? mtlFile.text() : null]).then(function (r) {
      var mods = r[0], buf = r[2], T = mods.THREE, started = false, obj;
      var mgr = new T.LoadingManager();
      mgr.setURLModifier(function (u) {
        if (/^(blob|data):/i.test(u)) return u;
        var key = norm(u), b = base(u), hit = files[key] || files[b] || stems[stem(b)];   // support folder-relative paths and extension changes (.tga in the MTL, .png on disk)
        if (!hit) missing.push(b);
        return hit || u;
      });
      mgr.onStart = function () { started = true; };
      var loaded = new Promise(function (res) { mgr.onLoad = res; setTimeout(function () { if (!started) res(); }, 300); });   // no textures: nothing to wait for
      var exp = function (o) {
        return loaded.then(function () {
          var bad = 0, shrunk = 0;   // a texture that failed to load has no image: the exporter would stop on it, so drop it and report it
          o.traverse(function (c) {
            if (!c.isMesh) return;
            [].concat(c.material).forEach(function (m) {
              if (!m) return;
              Object.keys(m).forEach(function (k) {
                var t = m[k], im = t && t.isTexture ? t.image : null;
                if (im && Math.max(im.width || im.naturalWidth || 0, im.height || im.naturalHeight || 0) > 2048 && im.getContext === undefined) {   // 4K / 8K maps make the GLB huge and slow
                  var f = 2048 / Math.max(im.width || im.naturalWidth, im.height || im.naturalHeight), cv = document.createElement("canvas");
                  cv.width = Math.max(1, Math.round((im.width || im.naturalWidth) * f)); cv.height = Math.max(1, Math.round((im.height || im.naturalHeight) * f));
                  cv.getContext("2d").drawImage(im, 0, 0, cv.width, cv.height); t.image = cv; t.needsUpdate = true; im = cv; shrunk++;
                }
                if (t && t.isTexture && !(im && (im.width || im.videoWidth || im.naturalWidth || (im.data && im.data.length)))) { m[k] = null; bad++; m.needsUpdate = true; }
              });
            });
          });
          if (bad || missing.length) q3.importNote = bad + " texture(s) could not be loaded" + (missing.length ? " (not found: " + missing.filter(function (v, i, l) { return l.indexOf(v) === i; }).slice(0, 4).join(", ") + ")" : "") + ". Select the OBJ, MTL and all referenced PNG/JPG files together (or choose the whole folder).";
          if (shrunk) q3.importNote = (q3.importNote ? q3.importNote + " " : "") + shrunk + " large texture(s) were reduced to 2048 px.";
          return q3Export(r[1], o);
        });
      };
      if (ext === "gltf") {
        return new Promise(function (res, rej) { new mods.GLTFLoader(mgr).parse(buf, "", res, rej); }).then(function (g) { return exp(g.scene); });
      }
      var imp;
      if (ext === "obj") {
        imp = Promise.all([import("three/addons/loaders/OBJLoader.js"), mtlFile ? import("three/addons/loaders/MTLLoader.js") : null]).then(function (m) {
          var loader = new m[0].OBJLoader(mgr);
          if (m[1]) {
            var mc = new m[1].MTLLoader(mgr).setMaterialOptions({ side: T.DoubleSide }).parse(q3SanitizeMtlAlphaMaps(r[3]), "");
            mc.preload(); loader.setMaterials(mc);
          }
          return loader.parse(new TextDecoder().decode(buf));
        });
      } else imp = import("three/addons/loaders/FBXLoader.js").then(function (m) { return new m.FBXLoader(mgr).parse(buf, ""); });
      return imp.then(function (o) { q3FixMaterials(o, T, !!mtlFile); return exp(o); });
    }).then(function (out) { urls.forEach(URL.revokeObjectURL); return out; }, function (e) { urls.forEach(URL.revokeObjectURL); throw e; });
  }
  // OBJ / FBX come with Phong materials that glTF cannot express well (they turn out black). Rebuild them as standard PBR materials.
  function q3FixMaterials(root, T, hasMtl) {
    root.traverse(function (c) {
      if (!c.isMesh) return;
      if (c.geometry && c.geometry.attributes && !c.geometry.attributes.normal) c.geometry.computeVertexNormals();
      var list = [].concat(c.material).map(function (m) {
        if (!m || m.isMeshStandardMaterial) return m;
        var n = new T.MeshStandardMaterial({ color: m.color ? m.color.clone() : 0xcfd4d8, map: m.map || null, transparent: !!m.transparent, opacity: m.opacity == null ? 1 : m.opacity, side: T.DoubleSide, roughness: .8, metalness: 0 });
        if (m.normalMap) n.normalMap = m.normalMap;
        if (m.emissive && m.emissive.getHex()) { n.emissive.copy(m.emissive); n.emissiveMap = m.emissiveMap || null; }
        if (m.alphaMap) { n.alphaMap = m.alphaMap; n.transparent = true; }
        if (n.map) { n.map.colorSpace = T.SRGBColorSpace; n.color.set(0xffffff); }
        else if (!hasMtl && n.color.getHex() === 0xffffff) n.color.set(0xcfd4d8);   // no MTL: neutral grey instead of glaring white
        n.name = m.name || "";
        return n;
      });
      c.material = Array.isArray(c.material) ? list : list[0];
    });
  }
  function q3Export(mod, obj) {
    return new Promise(function (res, rej) { new mod.GLTFExporter().parse(obj, res, rej, { binary: true }); });
  }
  // ---------- Blueprint3D (.blueprint3d) import ----------
  // The file is JSON in centimeters: corners, walls, floor rooms and items. It holds no 3D models (only model_url paths),
  // so furniture is placed as colored boxes / cylinders. Windows and doors cut openings into the walls.
  var Q3_BP_ITEMS = [   // [name pattern, width, depth, height, shape, color]; height 0 = 2 x ypos (floor standing)
    [/rug|carpet/i, 60, 96, .5, "box", "#2d4f8a"], [/sofa|couch/i, 200, 90, 0, "box", "#6b7078"],
    [/coffee table|table - wood/i, 110, 60, 0, "box", "#8b6b4a"], [/tv cabinet|cabinet|dresser|shelf/i, 140, 45, 0, "box", "#7a5a3e"],
    [/television|\btv\b/i, 100, 8, 62, "box", "#15181c"], [/monitor|display/i, 55, 20, 0, "box", "#15181c"],
    [/bedside|nightstand/i, 50, 40, 0, "box", "#8b7d6a"], [/table lamp|desk lamp/i, 30, 30, 45, "cylinder", "#e8e0c8"], [/lamp/i, 35, 35, 0, "cylinder", "#e8e0c8"],
    [/plant/i, 45, 45, 0, "cylinder", "#3f7d46"], [/round|side table/i, 45, 45, 0, "cylinder", "#8b6b4a"],
    [/bed\b/i, 160, 200, 50, "box", "#b9b2a6"], [/chair|stool/i, 50, 50, 0, "box", "#6b7078"], [/desk|table/i, 140, 70, 0, "box", "#8b6b4a"]
  ];
  // Pure conversion (no three.js): Blueprint3D JSON -> specs for q3BuildSpec, in meters
  function q3BpSpec(d) {
    var fp = d && d.floorplan;
    if (!fp || !fp.corners || !fp.walls) throw new Error("This is not a Blueprint3D file (no floorplan).");
    var C = fp.corners, items = d.items || [], info = { walls: 0, openings: 0, floors: 0, items: 0 }, m = function (v) { return Math.round(v) / 100; };
    var wallCol = "#d9d6cf", ch = [], used = {};
    fp.walls.forEach(function (w) {
      var a = C[w.corner1], b = C[w.corner2]; if (!a || !b) return;
      var dx = b.x - a.x, dz = b.y - a.y, len = Math.hypot(dx, dz), t = w.thickness || 10, H = w.height || 250; if (len < 1) return;
      var ops = [];
      items.forEach(function (it, i) {
        if (it.item_type !== 3 && it.item_type !== 7 || used[i]) return;
        var u = ((it.xpos - a.x) * dx + (it.zpos - a.y) * dz) / len, perp = Math.abs(((it.xpos - a.x) * -dz + (it.zpos - a.y) * dx) / len);
        if (u < 0 || u > len || perp > t / 2 + 12) return;
        used[i] = 1;
        var door = it.item_type === 7 || /door/i.test(it.item_name || ""), wd = (door ? 90 : 100) * (it.scale_x || 1), y = it.ypos || 0;
        ops.push({ u: u, w: wd, lo: door ? 0 : Math.max(0, y - 60 * (it.scale_y || 1)), hi: Math.min(H, door ? (y > 20 ? 2 * y : 205) : y + 60 * (it.scale_y || 1)), door: door, name: it.item_name });
      });
      ops.sort(function (p, q) { return p.u - q.u; });
      var kids = [], cur = 0, n = 0;
      function box(nm, u0, u1, y0, y1, th, col) {
        if (u1 - u0 < .5 || y1 - y0 < .5) return;
        kids.push(q3sb(nm, [m((u0 + u1) / 2 - len / 2), m((y0 + y1) / 2), 0], [m(u1 - u0), m(y1 - y0), m(th)], col));
      }
      ops.forEach(function (o) {
        var u0 = Math.max(cur, o.u - o.w / 2), u1 = Math.min(len, o.u + o.w / 2);
        box("Wall", cur - (cur === 0 ? t / 2 : 0), u0, 0, H, t, wallCol);
        box("Below", u0, u1, 0, o.lo, t, wallCol); box("Above", u0, u1, o.hi, H, t, wallCol);
        if (!o.door) box("Glass", u0, u1, o.lo, o.hi, t * .15, "#9ec7e6");
        cur = Math.max(cur, u1); info.openings++;
      });
      box("Wall", cur, len + t / 2, 0, H, t, wallCol);
      var g = q3sb("Wall", [m((a.x + b.x) / 2), 0, m((a.y + b.y) / 2)], [1, 1, 1], wallCol, [0, -Math.atan2(dz, dx), 0]);
      delete g.k; g.k = "group"; g.ch = kids; ch.push(g); info.walls++;
    });
    // Floors: one per room key ("a,b,c,d" corner ids), else the bounding box of all corners
    var keys = Object.keys(fp.newFloorTextures || {}), polys = [];
    keys.forEach(function (k) { var ids = k.split(","), pts = ids.map(function (id) { return C[id]; }); if (pts.length > 2 && pts.every(Boolean)) polys.push({ pts: pts, tex: fp.newFloorTextures[k] }); });
    if (!polys.length) {
      var xs = Object.keys(C).map(function (k) { return C[k].x; }), ys = Object.keys(C).map(function (k) { return C[k].y; });
      if (xs.length) polys.push({ pts: [{ x: Math.min.apply(0, xs), y: Math.min.apply(0, ys) }, { x: Math.max.apply(0, xs), y: Math.min.apply(0, ys) }, { x: Math.max.apply(0, xs), y: Math.max.apply(0, ys) }, { x: Math.min.apply(0, xs), y: Math.max.apply(0, ys) }], tex: null });
    }
    polys.forEach(function (pl) {
      var url = pl.tex && pl.tex.url || "", col = /walnut|dark|brown/i.test(url) ? "#7a5638" : /oak|wood|parquet/i.test(url) ? "#b08a5e" : /tile|marble/i.test(url) ? "#cfcfca" : "#8a7f72";
      var P = pl.pts, rect = P.every(function (p, i) { var q = P[(i + 1) % P.length]; return p.x === q.x || p.y === q.y; });
      function uniq(k) { return P.map(function (p) { return p[k]; }).sort(function (x, y) { return x - y; }).filter(function (v, i, l) { return !i || v !== l[i - 1]; }); }
      function inside(x, z) { var c = false; P.forEach(function (p, i) { var q = P[(i + 1) % P.length]; if ((p.y > z) !== (q.y > z) && x < (q.x - p.x) * (z - p.y) / (q.y - p.y) + p.x) c = !c; }); return c; }
      var X = uniq("x"), Z = uniq("y");
      if (!rect) { X = [X[0], X[X.length - 1]]; Z = [Z[0], Z[Z.length - 1]]; }   // slanted outline: bounding box
      for (var j = 0; j < Z.length - 1; j++) for (var i = 0; i < X.length - 1; i++) {
        var cx = (X[i] + X[i + 1]) / 2, cz = (Z[j] + Z[j + 1]) / 2;
        if (!rect || inside(cx, cz)) ch.push(q3sb("Floor", [m(cx), -.05, m(cz)], [m(X[i + 1] - X[i]), .1, m(Z[j + 1] - Z[j])], col));
      }
      info.floors++;
    });
    var furn = [];
    items.forEach(function (it, i) {
      if (used[i]) return;
      var def = null, nm = it.item_name || "Item";
      Q3_BP_ITEMS.some(function (r) { if (r[0].test(nm)) { def = r; return true; } });
      var h = def && def[3] ? def[3] : Math.max(10, 2 * (it.ypos || 30)), w = (def ? def[1] : 60) * (it.scale_x || 1), dp = (def ? def[2] : 60) * (it.scale_z || 1);
      h *= it.scale_y || 1;
      var sp = { k: def && def[4] === "cylinder" ? "cylinder" : "box", n: nm, p: [m(it.xpos), m(it.ypos || h / 2), m(it.zpos)], s: [m(w), m(h), m(dp)], c: def ? def[5] : "#9aa4ad", r: [0, it.rotation || 0, 0] };
      furn.push(sp); info.items++;
    });
    var wt = fp.walls.map(function (w) { return w.frontTexture && w.frontTexture.url || ""; }).filter(Boolean)[0] || "";
    info.wallKind = /brick/i.test(wt) ? "brick" : "plaster";
    info.floorKind = polys.length && polys[0].tex ? (/tile|marble|stone/i.test(polys[0].tex.url || "") ? "tile" : "wood") : "";
    return { room: { k: "group", n: "Room (Blueprint3D)", ch: ch }, items: furn, info: info };
  }
  // Canvas-drawn tileable textures (the .blueprint3d file only points at image paths that are not available here)
  function q3ProcCanvas(kind) {
    var N = 512, cv = document.createElement("canvas"), g, i, j, k; cv.width = cv.height = N; g = cv.getContext("2d");
    function rnd(a) { return (Math.random() - .5) * a; }
    function shade(h, d) { var n = parseInt(h.slice(1), 16), c = [n >> 16, (n >> 8) & 255, n & 255].map(function (v) { return Math.max(0, Math.min(255, Math.round(v + d))); }); return "rgb(" + c.join(",") + ")"; }
    if (kind === "wood") {
      for (i = 0; i < 8; i++) {
        var off = Math.random() * 256, y = i * 64;
        for (j = -1; j < 3; j++) { g.fillStyle = shade("#b08a5e", rnd(30)); g.fillRect(off + j * 256, y, 256, 64); g.strokeStyle = "rgba(60,35,15,.55)"; g.strokeRect(off + j * 256, y, 256, 64); }
      }
      g.strokeStyle = "rgba(70,40,15,.12)";
      for (k = 0; k < 260; k++) { var gy = Math.random() * N; g.beginPath(); g.moveTo(0, gy); g.lineTo(N, gy + rnd(3)); g.stroke(); }
    } else if (kind === "tile") {
      g.fillStyle = "#d4d4cf"; g.fillRect(0, 0, N, N);
      for (i = 0; i < 4; i++) for (j = 0; j < 4; j++) { g.fillStyle = shade("#d9d9d4", rnd(10)); g.fillRect(i * 128 + 3, j * 128 + 3, 122, 122); }
    } else if (kind === "brick") {
      g.fillStyle = "#cfc6bb"; g.fillRect(0, 0, N, N);
      for (j = 0; j < 8; j++) for (i = -1; i < 5; i++) { g.fillStyle = shade("#a8553f", rnd(34)); g.fillRect(i * 128 + (j % 2 ? 64 : 0) + 3, j * 64 + 3, 122, 58); }
    } else {
      g.fillStyle = "#d9d6cf"; g.fillRect(0, 0, N, N);
      for (k = 0; k < 3500; k++) { g.fillStyle = "rgba(" + (Math.random() < .5 ? "0,0,0" : "255,255,255") + ",.035)"; g.fillRect(Math.random() * N, Math.random() * N, 2, 2); }
    }
    return cv;
  }
  function q3ProcTexture(kind) {
    var me = q3; me.procTex = me.procTex || {};
    if (!me.procTex[kind]) me.procTex[kind] = new Promise(function (res) { q3ProcCanvas(kind).toBlob(res, "image/png"); }).then(function (b) { return uploadAsset(new File([b], "bp-" + kind + ".png", { type: "image/png" }), "image/png", "png"); }).then(function (u) { return u.replace(/^\//, ""); });
    return me.procTex[kind];
  }
  // Put the texture on every wall and floor piece (tile size in meters so the pattern keeps its scale)
  function q3BpTexture(room, info) {
    var jobs = [];
    function put(kind, tile, test) {
      if (!kind) return;
      jobs.push(q3ProcTexture(kind).then(function (url) {
        room.traverse(function (o) {
          if (!o.isMesh || !test(o.name) || !o.userData.qid) return;
          var sc = o.scale, floor = /^Floor/.test(o.name);
          o.userData.qmat = { map: url, repeat: floor ? [Math.max(.25, sc.x / tile), Math.max(.25, sc.z / tile)] : [Math.max(.25, sc.x / tile), Math.max(.25, sc.y / tile)] };
          q3Look(o);
        });
      }));
    }
    put(info.floorKind, 1.2, function (n) { return /^Floor/.test(n); });
    put(info.wallKind, 1.5, function (n) { return /^(Wall|Below|Above)/.test(n); });
    return Promise.all(jobs).then(function () { q3Commit(false); }).catch(function (e) { q3Status("Textures could not be saved to the Core: " + e.message, true); });
  }
  function q3ImportBlueprint(file) {
    var me = q3;
    if (!me || !me.ready) return;
    q3Status("Reading " + file.name + "…");
    file.text().then(function (txt) {
      var spec = q3BpSpec(JSON.parse(txt)), room = q3BuildSpec(spec.room, me.world);
      room.name = q3UniqueName("Room (Blueprint3D)"); room.userData.qlock = true;
      q3CollapseDeep(room, 0, 0);
      var made = spec.items.map(function (sp) { var o = q3BuildSpec(sp, me.world); o.name = q3UniqueName(sp.n); return o; });
      q3Select(room, false); q3Commit(false); q3Frame(room);
      q3BpTexture(room, spec.info);
      q3Status(file.name + ": " + spec.info.walls + " walls, " + spec.info.openings + " windows / doors, " + spec.info.floors + " floor, " + made.length + " items placed as boxes (the file has no 3D models; replace them with your own GLB).");
    }).catch(function (e) { q3Status("Blueprint3D import failed: " + e.message, true); });
  }
  // Files of a drop event; dropped folders are read recursively
  function q3DropFiles(ev) {
    var dt = ev.dataTransfer, items = dt && dt.items ? Array.prototype.slice.call(dt.items) : [], plain = Array.prototype.slice.call((dt && dt.files) || []);
    var ents = items.map(function (i) { return i.webkitGetAsEntry ? i.webkitGetAsEntry() : null; }).filter(Boolean);   // must be read inside the event
    if (!ents.length) return Promise.resolve(plain);
    function walk(e) {
      if (e.isFile) return new Promise(function (res) { e.file(function (f) { res([f]); }, function () { res([]); }); });
      var out = [];
      return new Promise(function (res) {
        var rd = e.createReader();
        (function more() { rd.readEntries(function (list) {
          if (!list.length) { res(out); return; }
          Promise.all(list.map(walk)).then(function (parts) { parts.forEach(function (p) { out = out.concat(p); }); more(); });
        }, function () { res(out); }); })();
      });
    }
    return Promise.all(ents.map(walk)).then(function (parts) { return [].concat.apply([], parts); });
  }
  // Single entry for every 3D file: .glb .gltf .obj .fbx .blueprint3d (+ .mtl / .bin / images that belong to a model)
  function q3ImportAny(input) {
    var me = q3, all = Array.isArray(input) ? input : Array.prototype.slice.call(input || []);
    if (!me || !me.ready || !all.length) return;
    var bp = all.filter(function (f) { return /\.blueprint3d$/i.test(f.name); })[0];
    if (bp) { q3ImportBlueprint(bp); return; }
    var main = all.filter(function (f) { return /\.(glb|gltf|obj|fbx)$/i.test(f.name); })[0];
    if (!main) { if (/\.json$/i.test(all[0].name)) me.openFile(all[0]); else q3Status("Supported: .glb .gltf .obj .fbx .blueprint3d", true); return; }
    if (!/\.obj$/i.test(main.name) || all.some(function (f) { return /\.mtl$/i.test(f.name); })) { q3ImportGlb(all); return; }
    main.text().then(function (t) {
      var m = /^\s*mtllib\s+(.+?)\s*$/m.exec(t);
      if (m) q3ObjAsk(all, main, m[1]); else q3ImportGlb(all);   // the OBJ has no material file
    });
  }
  // An OBJ cannot find its .mtl and textures on its own: ask for them (a browser only reads files the person picks)
  function q3ObjAsk(all, main, mtlName) {
    var me = q3, box = el("div"), card = el("div");
    box.style.cssText = "position:absolute;inset:0;z-index:60;display:flex;align-items:center;justify-content:center;background:rgba(0,0,0,.45)";
    card.style.cssText = "max-width:420px;padding:18px 20px;border-radius:10px;background:#1d2630;color:#e8eef3;font-size:13px;line-height:1.55;box-shadow:0 8px 30px rgba(0,0,0,.5)";
    card.appendChild(el("div", null, main.name + " uses the material file \u201C" + mtlName + "\u201D. Select the .mtl and every referenced PNG/JPG together, or pick the whole folder. Missing image files will be reported after import."));
    var row = el("div"); row.style.cssText = "display:flex;flex-wrap:wrap;gap:8px;margin-top:14px"; card.appendChild(row);
    function done(extra) { box.remove(); q3ImportGlb(all.concat((extra || []).filter(function (f) { return f.name !== main.name; }))); }
    function input(folder) {
      var i = el("input", "qb3d-file"); i.type = "file"; i.multiple = true;
      if (folder) i.webkitdirectory = true; else i.accept = ".mtl,image/*";
      i.onchange = function () { var fs = Array.prototype.slice.call(i.files || []); if (fs.length) done(fs); };
      row.appendChild(i); return i;
    }
    var fi = input(false), di = input(true);
    function btn(label, fn) { var b = el("button", null, label); b.type = "button"; b.onclick = fn; row.appendChild(b); }
    btn("Choose .mtl and images\u2026", function () { fi.click(); });
    btn("Choose folder\u2026", function () { di.click(); });
    btn("Import without materials", function () { done([]); });
    btn("Cancel", function () { box.remove(); });
    box.appendChild(card); me.root.appendChild(box);
  }
  // Accepts one File or several: the model (.glb .gltf .obj .fbx) plus its .mtl / .bin / texture images
  function q3ImportGlb(input) {
    var me = q3, all = Array.isArray(input) ? input : [input];
    if (!me || !me.ready) return;
    var file = all.filter(function (f) { return /\.(glb|gltf|obj|fbx)$/i.test(f.name); })[0] || all[0], extra = all.filter(function (f) { return f !== file; });
    if (!file || !/\.(glb|gltf|obj|fbx)$/i.test(file.name)) { q3Status("Supported: .glb .gltf .obj .fbx (export .blend as GLB from Blender).", true); return; }
    q3Status("Loading " + file.name + "…");
    me.importNote = "";
    q3ToGlb(file, extra).then(function (buf) {
      var id = "a" + (me.seq++);
      return q3Parse(buf).then(function (gltf) {
        if (q3 !== me) return;
        var scene = gltf.scene || (gltf.scenes && gltf.scenes[0]);
        if (!scene) throw new Error("The file contains no scene.");
        // Enable vertex colors only where the geometry carries them
        scene.traverse(function (c) {
          if (c.isMesh && c.geometry && c.geometry.attributes && c.geometry.attributes.color && c.material) {
            [].concat(c.material).forEach(function (m) { m.vertexColors = true; m.needsUpdate = true; });
          }
        });
        var nm = 0, nt = 0;
        scene.traverse(function (c) { if (c.isMesh) [].concat(c.material).forEach(function (m) { if (m) { nm++; if (m.map) nt++; } }); });
        me.importInfo = nm + " materials, " + nt + " with a texture, " + (buf.byteLength / 1048576).toFixed(1) + " MB";
        if (/\.(obj|fbx)$/i.test(file.name)) {   // OBJ / FBX have no unit: a model in mm or cm arrives 100 or 1000 times too big
          var sb = new me.T.Box3().setFromObject(scene), sd = sb.isEmpty() ? 0 : Math.max(sb.max.x - sb.min.x, sb.max.y - sb.min.y, sb.max.z - sb.min.z), uf = sd > 100 ? .001 : sd > 20 ? .01 : 1;
          if (uf !== 1) { scene.scale.multiplyScalar(uf); me.importInfo += ", scaled x" + uf + " (looked like " + (uf === .001 ? "mm" : "cm") + ")"; }
        }
        var first = !q3HasContent();
        me.assets[id] = { id: id, name: file.name, buf: buf };
        me.clips[id] = gltf.animations || [];
        q3AssignIds(id, scene);
        scene.name = file.name.replace(/\.(glb|gltf|obj|fbx)$/i, "");
        me.world.add(scene);
        if (me.spawn) {   // bottom center of the model goes to the last clicked point
          var bb = new me.T.Box3().setFromObject(scene), c0 = bb.getCenter(new me.T.Vector3());
          if (!bb.isEmpty()) scene.position.add(me.world.worldToLocal(me.spawn.point.clone()).sub(me.world.worldToLocal(new me.T.Vector3(c0.x, bb.min.y, c0.z))));
        }
        q3CollapseDeep(scene, 0);
        if (first) q3Frame(scene);
        q3Select(scene, false);
        q3Commit(false);
        q3Status(file.name + " imported (" + me.importInfo + ")" + (me.importNote ? " \u2013 " + me.importNote : ""), !!me.importNote); me.importNote = "";
      });
    }).catch(function (e) { q3Status("Import failed: " + e.message, true); });
  }
  function q3LoadProject(p) {
    var me = q3;
    if (!p || p.format !== Q3_FORMAT || !Array.isArray(p.records)) return Promise.reject(new Error("Not a Q-SYS Builder 3D project file."));
    q3Clear();
    me.spawn = null;
    var token = me.loadToken = (me.loadToken || 0) + 1;
    var maxSeq = Number(p.seq) || 1, failed = [];
    p.records.forEach(function (r) { var m = /^[an](\d+)/.exec(r.id); if (m) maxSeq = Math.max(maxSeq, +m[1] + 1); });
    me.seq = maxSeq;
    return Promise.all((p.assets || []).map(function (a) {
      if (a.same) { var src = p.assets.filter(function (x) { return x.id === a.same; })[0]; a = { id: a.id, name: a.name, data: src.data, url: src.url }; }
      function get(n) {
        return fetch(a.url, { credentials: "same-origin", cache: "no-store" }).then(function (r) { if (!r.ok) throw new Error("HTTP " + r.status + " " + a.url); return r.arrayBuffer(); })
          .catch(function (e) { if (n > 0) return new Promise(function (ok) { setTimeout(ok, 800); }).then(function () { return get(n - 1); }); throw e; });
      }
      var job = a.url
        ? get(1)
        : Promise.resolve(typeof a.data === "string" ? q3FromB64(a.data) : a.data);
      return job.then(function (buf) {
        if (token !== me.loadToken) return;
        me.assets[a.id] = { id: a.id, name: a.name, buf: buf };
        return q3Parse(buf).then(function (gltf) {
          if (token !== me.loadToken) return;
          me.clips[a.id] = gltf.animations || [];
          q3AssignIds(a.id, gltf.scene || gltf.scenes[0]);
        });
      }).catch(function (e) { failed.push(a.name + " (" + (e && e.message || e) + ")"); });
    })).then(function () {
      if (q3 !== me || token !== me.loadToken) return;
      q3Apply(p.records);
      me.macros = Array.isArray(p.macros) ? q3Clone(p.macros) : []; me.macros.forEach(q3MacroNormalize); me.macroDraft = null; me.macroDirty = false;   // version 2 files have none
      me.theme = p.theme === "light" || p.theme === "dark" ? p.theme : ""; q3ApplyTheme();
      q3SetGridStep(p.gridStep);
      me.flick = q3FlickNorm(p.flick); me.startCam = q3StartCamNorm(p.startCam); me.roomLight = q3RoomNorm(p.roomLight); me.roomNow = null;
      if (me.ui.macroPanel) q3MacroRender();
      q3Children(me.world).forEach(function (c) { q3CollapseDeep(c, 0, 0); });
      q3HistReset();
      q3Select(null, false);
      q3Frame(null);
      me.loadFailed = failed;
      if (failed.length) throw new Error("Could not read: " + failed.join(", "));
    });
  }

  // ---------- Scene Tree ----------
  var Q3_ICON = { root: "◈", group: "▱", hotspot: "◎", box: "▢", sphere: "○", cylinder: "◯", plane: "▭" };
  function q3Icon(o) { var k = o.userData.qkind; return Q3_ICON[k] || (o.isMesh ? "◇" : "▱"); }
  function q3Rename(o, nameEl) {
    var inp = el("input", "qb3d-rename"), done = false;
    inp.type = "text"; inp.value = o.name || "";
    nameEl.replaceWith(inp); inp.focus(); inp.select();
    inp.onblur = function () {
      if (done) return; done = true;
      if (!inp.dataset.cancel) { o.name = inp.value.trim(); q3Commit(false); } else q3BuildTree();
    };
  }
  function q3BuildTree() {
    var host = q3.ui.tree, selL = q3SelList();
    host.textContent = ""; q3.treeOrder = [];
    function add(o, depth) {
      q3.treeOrder.push(o);
      var u = o.userData, kids = q3Children(o), collapsed = !!q3.collapsed[u.qid];
      var row = el("div", "qb3d-tree-row" + (selL.indexOf(o) >= 0 ? " active" : "") + (o.visible === false ? " dim" : ""));
      row.style.setProperty("padding-left", (4 + depth * 14) + "px", "important");   // the stylesheet padding is !important
      row.draggable = o !== q3.world && !q3IsLocked(o);
      var tg = el("span", "qb3d-tree-toggle", kids.length ? (collapsed ? "▸" : "▾") : "");
      tg.onclick = function (ev) { ev.stopPropagation(); if (collapsed) delete q3.collapsed[u.qid]; else q3.collapsed[u.qid] = 1; q3BuildTree(); };
      var name = el("span", "qb3d-tree-name", o.name || (u.qkind || o.type));
      var bound = u.qbind && u.qbind.comp && u.qbind.ctl;
      row.appendChild(tg); row.appendChild(el("span", "qb3d-tree-icon", q3Icon(o))); row.appendChild(name);
      if (bound) { var bd = el("span", "qb3d-tree-bind", "◆"); bd.title = u.qbind.comp + " / " + u.qbind.ctl; row.appendChild(bd); }
      if (o.isMesh && !u.qkind) row.appendChild(el("span", "qb3d-tree-count", "MESH"));
      if (u.qkind === "hotspot") row.appendChild(el("span", "qb3d-tree-count", "HOTSPOT"));
      if (o !== q3.world) {
        var eye = el("span", "qb3d-tree-eye", o.visible === false ? "○" : "●");
        eye.title = o.visible === false ? "Show" : "Hide";
        eye.onclick = function (ev) { ev.stopPropagation(); o.visible = o.visible === false; q3Commit(false); };
        row.appendChild(eye);
        var lk = el("span", "qb3d-tree-lock" + (u.qlock ? " on" : q3IsLocked(o) ? " inh" : ""), u.qlock || q3IsLocked(o) ? "🔒" : "🔓");
        lk.title = u.qlock ? "Unlock" : q3IsLocked(o) ? "Locked by a parent" : "Lock";
        lk.onclick = function (ev) { ev.stopPropagation(); q3ToggleLock(o); };
        row.appendChild(lk);
      }
      row.title = (o.name || u.qkind || o.type) + " · " + o.type;
      row.onclick = function (ev) {
        if (o !== q3.world && (ev.ctrlKey || ev.metaKey)) { q3SelToggle(o); q3.anchor = o; return; }   // Ctrl / Cmd: add or remove
        if (o !== q3.world && ev.shiftKey && q3.anchor && q3.anchor !== o) {   // Shift: the rows between the last click and this one
          var ord = q3.treeOrder, a = ord.indexOf(q3.anchor), b = ord.indexOf(o);
          if (a >= 0 && b >= 0) { q3SelectMany(ord.slice(Math.min(a, b), Math.max(a, b) + 1)); return; }
        }
        q3.anchor = o; q3Select(o, true);
      };
      row.ondblclick = function (ev) { ev.preventDefault(); q3Rename(o, name); };
      row.ondragstart = function (ev) { q3.dragObj = o; ev.dataTransfer.effectAllowed = "move"; try { ev.dataTransfer.setData("text/plain", u.qid); } catch (e) {} };
      row.ondragend = function () { q3.dragObj = null; q3ClearDrop(); };
      row.ondragover = function (ev) {
        var d = q3.dragObj; if (!d) return;
        var z = q3DropZone(ev, row, o);
        if (!z || q3IsDescendant(o, d)) { q3ClearDrop(); return; }
        ev.preventDefault(); q3ClearDrop(); row.classList.add("drop-" + z);
      };
      row.ondrop = function (ev) {
        var d = q3.dragObj; if (!d) return;
        ev.preventDefault(); ev.stopPropagation();
        var z = q3DropZone(ev, row, o); q3ClearDrop();
        if (!z) return;
        var np = z === "in" ? o : o.parent, idx = z === "in" ? np.children.length : np.children.indexOf(o) + (z === "after" ? 1 : 0);
        if (q3Reparent(d, np, idx)) { delete q3.collapsed[np.userData.qid]; q3Commit(false); }
      };
      host.appendChild(row);
      if (!collapsed) kids.forEach(function (k) { add(k, depth + 1); });
    }
    add(q3.world, 0);
    var act = host.querySelector(".qb3d-tree-row.active");
    if (act && act.scrollIntoView) act.scrollIntoView({ block: "nearest" });
  }
  function q3DropZone(ev, row, o) {
    var r = row.getBoundingClientRect(), y = (ev.clientY - r.top) / Math.max(1, r.height);
    if (o === q3.world) return "in";
    return y < .25 ? "before" : y > .75 ? "after" : "in";
  }
  function q3ClearDrop() {
    Array.prototype.forEach.call(q3.ui.tree.querySelectorAll(".drop-in,.drop-before,.drop-after"), function (n) { n.classList.remove("drop-in", "drop-before", "drop-after"); });
  }

  // ---------- Properties ----------
  function q3SyncFields() {
    var o = q3.sel, f = q3.fields;
    if (!o || !f.pos) return;
    function put(inps, vals, dp) {
      inps.forEach(function (inp, i) {
        if (document.activeElement !== inp) inp.value = String(+vals[i].toFixed(dp));
        if (inp.parentNode) inp.parentNode.classList.toggle("qb3d-axdirty", Math.abs(vals[i] - Number(inp.dataset.def)) > 1e-6);
      });
    }
    put(f.pos, o.position.toArray(), 3);
    put(f.rot, [o.rotation.x, o.rotation.y, o.rotation.z].map(function (v) { return v * 180 / Math.PI; }), 2);
    put(f.scl, o.scale.toArray(), 3);
    if (f.dim) {
      var ds = q3Dimensions(o);
      f.dim.forEach(function (inp, i) {
        if (document.activeElement !== inp) inp.value = String(+(ds[i] * 1000).toFixed(1));
      });
    }
    if (f.name && document.activeElement !== f.name) f.name.value = o.name || "";
  }
  // Return the selected object's physical W/H/D in meters, excluding hotspot helpers.
  function q3Dimensions(o) {
    var T = q3.T, box = new T.Box3(), inv = new T.Matrix4();
    o.updateWorldMatrix(true, true);
    inv.copy(o.matrixWorld).invert();
    o.traverse(function (m) {
      if (!m.isMesh || !m.geometry || (m.userData && m.userData.qkind === "hotspot")) return;
      if (!m.geometry.boundingBox) m.geometry.computeBoundingBox();
      if (!m.geometry.boundingBox) return;
      var rel = new T.Matrix4().copy(m.matrixWorld).premultiply(inv);
      var b = m.geometry.boundingBox.clone().applyMatrix4(rel);
      box.union(b);
    });
    if (box.isEmpty()) return [0, 0, 0];
    var z = box.getSize(new T.Vector3());
    return [z.x * Math.abs(o.scale.x), z.y * Math.abs(o.scale.y), z.z * Math.abs(o.scale.z)];
  }
  function q3UiLockAspect(o) {
    var d = o && o.userData && o.userData.qdisplay;
    if (!d || d.aspectLock === false || ["camera", "icon"].indexOf(d.type) < 0) return;
    var ds = q3Dimensions(o);
    if (ds[0] > 1e-8 && ds[1] > 1e-8) o.scale.y *= (ds[0] / ds[1]) / (16 / 9);
    o.updateMatrix(); o.updateWorldMatrix(true, true);
  }
  function q3SetDimension(o, axis, mm) {
    var i = axis === "x" ? 0 : axis === "y" ? 1 : 2;
    var current = q3Dimensions(o)[i], target = mm / 1000;
    if (!(target > 0) || !(current > 1e-8)) return false;
    o.scale[axis] *= target / current;
    if (o.userData && o.userData.qkind === "ui") q3UiLockAspect(o);
    o.updateMatrix(); o.updateWorldMatrix(true, true);
    q3.outlineDirty = true;
    return true;
  }
  // Component list for the pickers; works even when the 2D builder has not loaded it
  function q3LoadCatalog() {
    var me = q3;
    if (me.catalogJob) return me.catalogJob;
    me.catalogJob = getJson("config.json").then(function (cfg) {
      var names = cfg.components || [];
      return names.length ? getJson("api/components?names=" + names.map(encodeURIComponent).join(",")) : [];
    }).then(function (list) {
      me.catalog = list.filter(function (c) { return !c.error; });
      setTimeout(function () { me.catalogJob = null; }, 5000);   // refresh later selections
    }).catch(function (e) { me.catalogJob = null; q3Status("Component list failed: " + e.message, true); });
    return me.catalogJob;
  }
  // ---------- multi-selection editing ----------
  // The Properties panel always edits the last selected object. While several objects are selected, every change made to it is
  // copied to the others: Position / Rotation by the same amount, Scale by the same factor, everything else as the same value.
  function q3MirrorApply() {
    var me = q3, m = me && me.mirror, o = me && me.sel;
    if (!m || me.run) return false;
    var list = q3SelList().filter(function (x) { return x !== me.world; });
    if (list.length < 2 || !o || list.indexOf(o) < 0) { me.mirror = null; return false; }
    var cur = q3Rec(o, null), base = m.base, SKIP = { id: 1, pid: 1, name: 1, kind: 1 };
    function same(a, b) { return JSON.stringify(a) === JSON.stringify(b); }
    var ch = [];   // list of [key, kind, payload]
    Object.keys(cur).concat(Object.keys(base)).forEach(function (k) {
      if (SKIP[k] || ch.some(function (c) { return c[0] === k; }) || same(cur[k], base[k])) return;
      if (k === "pos" || k === "rot" || k === "scl") { ch.push([k, "xf", [0, 1, 2].map(function (n) { return k === "scl" ? (base[k][n] ? cur[k][n] / base[k][n] : 1) : cur[k][n] - base[k][n]; })]); return; }
      var a = base[k], b = cur[k], obj = (a && typeof a === "object") || (b && typeof b === "object");
      if (!obj) { ch.push([k, "val", b]); return; }
      if (a == null) { ch.push([k, "add", b]); return; }
      if (b == null) { ch.push([k, "del"]); return; }
      var sub = {};
      Object.keys(b).concat(Object.keys(a)).forEach(function (sk) { if (!same(a[sk], b[sk])) sub[sk] = b[sk]; });
      ch.push([k, "sub", sub]);
    });
    m.base = q3Clone(cur);
    if (!ch.length) return false;
    var done = 0;
    list.forEach(function (p) {
      if (p === o) return;
      var r = q3Rec(p, null), pk = p.userData.qkind, touched = false;
      ch.forEach(function (c) {
        var k = c[0], t = c[1], v = c[2];
        if (t === "xf") {
          if (q3IsLocked(p)) return;
          for (var n = 0; n < 3; n++) r[k][n] = k === "scl" ? r[k][n] * v[n] : r[k][n] + v[n];
          touched = true;
        } else if (t === "val") {
          if (k === "color" && !r.color) return;   // only shapes have a color
          if (v === undefined) delete r[k]; else r[k] = v;
          touched = true;
        } else if (t === "add") {
          if ((k === "display" && pk !== "ui") || (k === "hs" && pk !== "hotspot")) return;
          r[k] = q3Clone(v); touched = true;
        } else if (t === "del") {
          if (r[k] === undefined) return;
          delete r[k]; touched = true;
        } else if (t === "sub") {
          if (!r[k] || typeof r[k] !== "object") return;
          Object.keys(v).forEach(function (sk) { if (v[sk] === undefined) delete r[k][sk]; else r[k][sk] = q3Clone(v[sk]); });
          touched = true;
        }
      });
      if (touched) { q3Props(p, r); done++; }
    });
    if (done) { q3GizmoSync(); q3OutlineSync && q3OutlineSync(); }
    return done > 0;
  }
  function q3OutlineSync() { (q3.outlines || []).forEach(function (b) { b.update(); }); }

  // Header of the multi-selection panel (the old bulk panel below is no longer shown)
  function q3BuildMultiInspector(host, headerOnly) {
    var list = q3SelList().filter(function (x) { return x !== q3.world; });
    function plain(o) { var k = o.userData.qkind; return k !== "ui" && k !== "hotspot"; }
    var shape = list.filter(plain), lights = shape.filter(function (o) { return o.userData.qspot; });
    function group(title) {
      var g = el("div", "qb3d-prop-group"), head = el("div", "qb3d-prop-title qb3d-fold", title);
      if (q3Closed["multi:" + title]) g.classList.add("closed");
      head.onclick = function () { q3Closed["multi:" + title] = g.classList.toggle("closed"); };
      g.appendChild(head); host.appendChild(g); return g;
    }
    function row(parent, label, ctl) { var r = el("div", "qb3d-prop"); r.appendChild(el("label", null, label)); r.appendChild(ctl); parent.appendChild(r); return r; }
    // A switch for a yes / no property; shows the in-between state when the objects differ
    function sw(parent, label, targets, get, set) {
      var cb = el("input"), n = targets.filter(get).length; cb.type = "checkbox";
      cb.checked = n === targets.length && n > 0; cb.indeterminate = n > 0 && n < targets.length;
      if (cb.indeterminate) cb.title = n + " of " + targets.length + " are on. Click to set all.";
      cb.onchange = function () { targets.forEach(function (o) { set(o, cb.checked); }); q3Commit(false); };
      return row(parent, label, cb);
    }
    function slider(parent, label, value, min, max, step, onInput, mixed) {
      var box = el("div", "qb3d-range"), head = el("div"), out = el("span", "qb3d-muted"), s = el("input");
      s.type = "range"; s.min = min; s.max = max; s.step = step; s.value = value;
      function show() { out.textContent = Number(s.value).toFixed(step < 1 ? 2 : 0); }
      show();
      s.oninput = function () { show(); onInput(Number(s.value)); };
      s.onchange = function () { q3Commit(false); };
      head.appendChild(el("span", "qb3d-muted", label + (mixed ? " *" : ""))); head.appendChild(out);
      if (mixed) head.title = "The selected objects differ. Moving the slider sets them all.";
      box.appendChild(head); box.appendChild(s); parent.appendChild(box);
    }
    function color(parent, label, value, onInput) {
      var c = el("input"); c.type = "color"; c.value = value;
      c.oninput = function () { onInput(c.value); }; c.onchange = function () { q3Commit(false); };
      row(parent, label, c);
    }
    function differs(vals) { return vals.some(function (v) { return v !== vals[0]; }); }

    var hg = el("div", "qb3d-prop-group"); hg.appendChild(el("div", "qb3d-prop-title", list.length + " objects selected")); host.appendChild(hg);
    var hb = el("div", "qb3d-multi");
    if (lights.length && lights.length < list.length) {
      var ol = el("button", null, "Keep lights only (" + lights.length + ")"); ol.type = "button"; ol.onclick = function () { q3SelectMany(lights); }; hb.appendChild(ol);
    }
    var gb = el("button", null, "Group (Ctrl+G)"); gb.type = "button"; gb.onclick = q3GroupSelected; hb.appendChild(gb);
    var cl = el("button", null, "Clear selection"); cl.type = "button"; cl.onclick = function () { q3Select(null, false); }; hb.appendChild(cl);
    hg.appendChild(hb);
    hg.appendChild(el("div", "qb3d-muted qb3d-hint", "The panel below shows the last selected object. Every change you make is applied to all selected objects that support it: Position / Rotation moves or turns each object by the same amount, Scale multiplies each one, other values are copied. Name stays per object. Locked objects keep their position. Shift + click in the viewport, Ctrl / Shift + click in the Scene Tree or double-click a locked object to add it."));

    if (headerOnly) return;
    var gg = group("General");
    sw(gg, "Visible", list, function (o) { return o.visible !== false; }, function (o, v) { o.visible = v; });
    sw(gg, "Locked", list, function (o) { return !!o.userData.qlock; }, function (o, v) { if (v) o.userData.qlock = true; else delete o.userData.qlock; });
    sw(gg, "Flickable", list, function (o) { return !!o.userData.qflick; }, function (o, v) { if (v) o.userData.qflick = true; else delete o.userData.qflick; });
    var dsel = el("select"), dvals = list.map(function (o) { return o.userData.qdark || ""; }), dmixed = differs(dvals);
    (dmixed ? [["__mixed", "(mixed)"]] : []).concat([["", "Follow room light"], ["always", "Always visible (keeps its look)"], ["hide", "Hide when dark"], ["only", "Show only when dark"]]).forEach(function (m) { var op = el("option", null, m[1]); op.value = m[0]; dsel.appendChild(op); });
    dsel.value = dmixed ? "__mixed" : dvals[0];
    dsel.onchange = function () {
      if (dsel.value === "__mixed") return;
      list.forEach(function (o) { if (dsel.value) o.userData.qdark = dsel.value; else delete o.userData.qdark; q3SyncDark(o); if (o.userData.qdark) q3ApplyLight(o); });
      q3Commit(false);
    };
    row(gg, "Lights off", dsel);

    if (shape.length) {
      var sg = group("Light");
      sw(sg, "Enable", shape, function (o) { return !!o.userData.qspot; }, function (o, v) {
        if (v) o.userData.qspot = o.userData.qspot || q3SpotDefaults(); else delete o.userData.qspot;
        q3SyncSpot(o);
      });
      if (lights.length) {
        var gvals = lights.map(function (o) { return o.userData.qspot.grp || ""; }), mg = el("input");
        mg.type = "text"; mg.placeholder = differs(gvals) ? "(mixed)" : "e.g. Stage"; mg.value = differs(gvals) ? "" : gvals[0]; mg.setAttribute("list", "qb3d-lgroups");
        var mgDl = el("datalist"); mgDl.id = "qb3d-lgroups";
        q3LightGroups().forEach(function (n) { var op = el("option"); op.value = n; mgDl.appendChild(op); });
        mg.onchange = function () { var v = mg.value.trim(); lights.forEach(function (o) { if (v) o.userData.qspot.grp = v; else delete o.userData.qspot.grp; }); q3Commit(false); };
        row(sg, "Group", mg); sg.appendChild(mgDl);
        sg.appendChild(el("div", "qb3d-muted qb3d-hint", lights.length + " of " + shape.length + " have a light. The controls below change those " + lights.length + ". A * marks values that differ."));
        [["Lit", "on", "checkbox"], ["Cast shadow", "shadow", "checkbox"], ["Color", "color", "color"], ["Power", "power", "range", 0, 300, 5],
         ["Beam angle", "angle", "range", 5, 80, 1], ["Soft edge", "penumbra", "range", 0, 1, .05], ["Range (m)", "range", "range", 1, 30, .5],
         ["Tilt", "tilt", "range", -90, 90, 1], ["Pan", "pan", "range", -180, 180, 1]].forEach(function (d) {
          var key = d[1], type = d[2];
          var targets = lights.filter(function (o) { var sp = o.userData.qspot; return sp.type === "all" ? /^(on|color)$/.test(key) : sp.type !== "point" || /^(on|color|power|range)$/.test(key); });
          if (!targets.length) return;
          var vals = targets.map(function (o) { return o.userData.qspot[key]; }), mixed = differs(vals), v0 = vals[0];
          function put(v) { targets.forEach(function (o) { o.userData.qspot[key] = v; q3SyncSpot(o); }); }
          if (type === "checkbox") sw(sg, d[0], targets, function (o) { return !!o.userData.qspot[key]; }, function (o, v) { o.userData.qspot[key] = v; q3SyncSpot(o); });
          else if (type === "color") color(sg, d[0], v0, put);
          else slider(sg, d[0], v0, d[3], d[4], d[5], put, mixed);
        });
      }
      var lg = group("Lighting"), l0 = shape[0].userData.qlight || {};
      function lset(k, v) { shape.forEach(function (o) { q3ClearBelow(o, "qlight", k); o.userData.qlight = o.userData.qlight || {}; o.userData.qlight[k] = v; q3ApplyLight(o); }); }
      function lvals(k, d) { return shape.map(function (o) { var l = o.userData.qlight; return l && l[k] != null ? l[k] : d; }); }
      var envNow = 1;
      var ev = list.map(function (o) { return o.userData.qenv != null ? o.userData.qenv : envNow; });
      slider(lg, "Env. intensity", ev[0], 0, 4, .05, function (v) { list.forEach(function (o) { q3ClearBelow(o, "qenv"); o.userData.qenv = v; q3ApplyEnv(o); }); }, differs(ev));
      color(lg, "Tint", l0.tint || "#ffffff", function (v) { lset("tint", v); });
      color(lg, "Glow color", l0.glow || "#ffffff", function (v) { lset("glow", v); });
      [["Glow strength", "glowI", 0, 0, 5, .05], ["Roughness", "rough", .6, 0, 1, .01], ["Metalness", "metal", 0, 0, 1, .01], ["Opacity", "opacity", 1, 0, 1, .01]].forEach(function (d) {
        var vals = lvals(d[1], d[2]);
        slider(lg, d[0], vals[0], d[3], d[4], d[5], function (v) { lset(d[1], v); }, differs(vals));
      });
      var lr = el("button", null, "Reset lighting"); lr.type = "button";
      lr.onclick = function () { list.forEach(function (o) { q3ClearBelow(o, "qlight"); q3ClearBelow(o, "qenv"); delete o.userData.qlight; delete o.userData.qenv; q3ApplyLight(o); q3ApplyEnv(o); }); q3Commit(false); };
      lg.appendChild(lr);
      lg.appendChild(el("div", "qb3d-muted qb3d-hint", "Applies to the selected objects and their children. The first selected object's values are shown."));
    }
  }
  function q3BuildInspector() {
    var host = q3.ui.insp, o = q3.sel;
    host.textContent = ""; q3.fields = {};
    var multiSel = !!o && q3SelList().length > 1;
    q3.mirror = multiSel ? { base: q3Clone(q3Rec(o, null)) } : null;   // edits of this object are copied to the rest of the selection
    if (multiSel) q3BuildMultiInspector(host, true);
    if (!o) {
      var dg = el("div", "qb3d-prop-group"); dg.appendChild(el("div", "qb3d-prop-title", "Display"));
      var th = el("select");
      [["", "System (follow the device)"], ["light", "Light mode"], ["dark", "Dark mode"]].forEach(function (m) { var op = el("option", null, m[1]); op.value = m[0]; th.appendChild(op); });
      th.value = q3.theme || "";
      th.onchange = function () { q3.theme = th.value; q3ApplyTheme(); q3MacroSaved(); };
      var tr = el("div", "qb3d-prop"); tr.appendChild(el("label", null, "Theme")); tr.appendChild(th); dg.appendChild(tr);
      dg.appendChild(el("div", "qb3d-muted qb3d-hint", "Saved with this 3D scene and used by the operating page."));
      host.appendChild(dg);
      // Room lighting and spotlights
      var rg = el("div", "qb3d-prop-group"), rl = q3RoomCfg();
      rg.appendChild(el("div", "qb3d-prop-title", "Room Lighting"));
      [["Brightness", "level"], ["When Core is off", "dark"], ["Dark below", "thr"]].forEach(function (d) {
        var box = el("div", "qb3d-range"), head = el("div"), out = el("span", "qb3d-muted"), i = el("input");
        i.type = "range"; i.min = 0; i.max = d[1] === "level" ? 1.5 : 1; i.step = .05; i.value = rl[d[1]];
        function show() { out.textContent = Math.round(Number(i.value) * 100) + "%"; }
        i.oninput = function () { rl[d[1]] = Number(i.value); show(); };
        i.onchange = function () { q3MacroSaved(); };
        show(); head.appendChild(el("span", null, d[0])); head.appendChild(out);
        box.appendChild(head); box.appendChild(i); rg.appendChild(box);
      });
      // Component / Control pulldowns, filled from the Core catalog
      var rComp = el("select"), rCtl = el("select");
      function rList() { return q3.catalog && q3.catalog.length ? q3.catalog : real; }
      function rFill(sel, names, value, head) {
        sel.textContent = "";
        if (value && names.indexOf(value) < 0) names = [value].concat(names);
        [["", head]].concat(names.map(function (n) { return [n, n]; })).forEach(function (m) {
          var op = el("option", null, m[1]); op.value = m[0]; sel.appendChild(op);
        });
        sel.value = value || "";
      }
      function rRefresh() {
        rFill(rComp, rList().map(function (c) { return c.Name; }), rl.comp, "(select component)");
        var c = rList().filter(function (x) { return x.Name === rl.comp; })[0] || realOf(rl.comp);
        rFill(rCtl, ((c && c.controls) || []).map(function (k) { return k.Name; }).sort(), rl.ctl, "(select control)");
      }
      rComp.onchange = function () { rl.comp = rComp.value; rl.ctl = ""; q3.roomPos = null; rRefresh(); q3MacroSaved(); };
      rCtl.onchange = function () { rl.ctl = rCtl.value; q3.roomPos = null; q3MacroSaved(); };
      row(rg, "Component", rComp); row(rg, "Control", rCtl);
      rRefresh();
      q3LoadCatalog().then(function () { if (rComp.isConnected) rRefresh(); });
      // Shortcuts to floor / wall objects, which are hard to click inside a locked room
      var surf = [];
      q3.world.traverse(function (m) { if (m.userData.qid && /^(floor|wall|slab)/i.test(m.name)) surf.push(m); });
      if (surf.length) {
        rg.appendChild(el("div", "qb3d-prop-sub", "Select a surface to texture"));
        surf.slice(0, 12).forEach(function (m) {
          var sb = el("button", null, m.name); sb.type = "button"; sb.onclick = function () { q3Select(m, false); };
          rg.appendChild(sb);
        });
      }
      var pvIn = el("input"); pvIn.type = "checkbox"; pvIn.checked = !!q3.previewDark;
      pvIn.title = "Edit view only (not saved): shows the room with the lights off, so you can check each object's In the Dark setting";
      pvIn.onchange = function () { q3.previewDark = pvIn.checked; };
      row(rg, "Preview dark", pvIn);
      var addSpot = el("button", null, "+ Add Spotlight"); addSpot.type = "button"; addSpot.onclick = q3AddSpotlight;
      rg.appendChild(addSpot);
      rg.appendChild(el("div", "qb3d-muted qb3d-hint", "For a dim room set Brightness to about 20 %. 100 % is the default; up to 150 % brightens it further. With a Component / Control, Run Test follows the Core."));
      host.appendChild(rg);
      // Start camera of the operating page
      var cg = el("div", "qb3d-prop-group"), sc = q3StartCamCfg();
      cg.appendChild(el("div", "qb3d-prop-title", "Start Camera"));
      var csel = el("select"), cinfo = el("div", "qb3d-muted qb3d-hint");
      [["auto", "Auto (fit the whole scene)"], ["saved", "Saved view"], ["last", "Last view (resume)"]].forEach(function (m) { var op = el("option", null, m[1]); op.value = m[0]; csel.appendChild(op); });
      csel.value = sc.mode;
      function cinfoText() { cinfo.textContent = sc.pos ? "Saved view: set." : "Saved view: not set yet."; }
      function cdraw() { var cp = q3CamPose(); sc.pos = cp.pos; sc.target = cp.target; cinfoText(); q3MacroSaved(); }
      csel.onchange = function () {
        sc.mode = csel.value;
        if (sc.mode !== "auto" && !sc.pos) { cdraw(); q3Status("Current view saved as the start view"); }
        q3MacroSaved();
      };
      row(cg, "Start with", csel);
      var lsel = el("select");
      [["on", "Lights ON"], ["off", "Lights OFF"]].forEach(function (m) { var op = el("option", null, m[1]); op.value = m[0]; lsel.appendChild(op); });
      lsel.value = sc.light || "on";
      lsel.onchange = function () { sc.light = lsel.value; q3MacroSaved(); };
      row(cg, "Light state", lsel);
      var cset = el("button", null, "Set current view as saved view"); cset.type = "button";
      cset.onclick = function () { cdraw(); q3Status("Start view saved"); };
      var cgo = el("button", null, "Go to saved view"); cgo.type = "button";
      cgo.onclick = function () { if (sc.pos) q3CamGoto(sc.pos, sc.target); else q3Status("No saved view yet", true); };
      cg.appendChild(cset); cg.appendChild(cgo); cinfoText(); cg.appendChild(cinfo);
      cg.appendChild(el("div", "qb3d-muted qb3d-hint", "Operating page start: Auto fits the whole scene. Saved view always opens with the view stored here. Last view resumes where this device left the camera, and falls back to the saved view (then Auto) the first time. Light state sets the default room / fixture lights when Run Test or Run Mode starts; linked Q-SYS light controls can still override it."));
      host.appendChild(cg);
      // Flick (throw) settings for objects marked Flickable
      var fg = el("div", "qb3d-prop-group"), fc = q3FlickCfg();
      fg.appendChild(el("div", "qb3d-prop-title", "Flick"));
      var fon = el("input"); fon.type = "checkbox"; fon.checked = fc.on;
      fon.onchange = function () { fc.on = fon.checked; q3MacroSaved(); };
      row(fg, "Enable", fon);
      function fnum(label, key, lo, hi, step, tip) {
        var i = el("input"); i.type = "number"; i.min = lo; i.max = hi; i.step = step; i.value = fc[key]; i.title = tip;
        i.onchange = function () { var c = q3FlickNorm(Object.assign({}, fc, (function () { var d = {}; d[key] = i.value; return d; })())); fc[key] = c[key]; i.value = fc[key]; q3MacroSaved(); };
        row(fg, label, i);
      }
      var fpl = el("select");
      [["screen", "Screen (up / down / left / right)"], ["ground", "Ground (floor only)"]].forEach(function (m) { var op = el("option", null, m[1]); op.value = m[0]; fpl.appendChild(op); });
      fpl.value = fc.plane; fpl.onchange = function () { fc.plane = fpl.value; q3MacroSaved(); };
      row(fg, "Plane", fpl);
      fnum("Power", "power", .1, 5, .1, "Throw strength: multiplies the release speed");
      fnum("Deceleration", "decel", .2, 40, .2, "How fast it slows down (m/s\u00B2). Small = slides far, large = stops soon");
      fnum("Max speed", "maxSpeed", .5, 30, .5, "Upper limit of the throw speed (m/s)");
      fnum("Spin", "spin", 0, 10, .5, "Turns the object while it slides (0 = none)");
      var fcol = el("input"); fcol.type = "checkbox"; fcol.checked = fc.collide; fcol.title = "Sliding objects stop at walls and furniture (axis-aligned boxes)";
      fcol.onchange = function () { fc.collide = fcol.checked; q3MacroSaved(); };
      row(fg, "Collide", fcol);
      fnum("Bounce", "bounce", 0, 1, .1, "Speed kept after hitting something (0 = stop dead, 1 = perfect bounce)");
      var fclr = el("button", null, "Clear Flickable on all objects"); fclr.type = "button";
      fclr.onclick = function () {
        var n = 0; q3.world.traverse(function (x) { if (x.userData && x.userData.qflick) { delete x.userData.qflick; n++; } });
        q3Status(n ? "Flickable cleared on " + n + " object" + (n > 1 ? "s" : "") : "No Flickable objects"); if (n) q3Commit(false);
      };
      var fall = el("button", null, "Flickable on all objects"); fall.type = "button";
      fall.title = "Marks every unlocked object, including UI controls and imported model nodes. Locked subtrees and hotspots are skipped.";
      fall.onclick = function () {
        var n = 0, skipped = 0;
        fc.on = true; fon.checked = true;   // marking objects is pointless while Flick is off
        (function walk(o) {
          (o.children || []).slice().forEach(function (c) {
            var cu = c.userData || {};
            // Always walk through structural nodes; imported GLB scenes can contain
            // intermediate nodes that are not editable document objects themselves.
            if (q3IsLocked(c)) { skipped++; return; }   // a locked parent locks its whole subtree
            // UI controls are document objects too. Include them in the bulk flag;
            // active press/rotary bindings retain pointer priority in Run Test.
            if (cu.qkind === "hotspot") { skipped++; return; }
            if (cu.qid) {
              if (!cu.qflick) n++;
              cu.qflick = true;
            }
            walk(c);
          });
        })(q3.world);
        q3Status(n ? "Flickable set on " + n + " object" + (n > 1 ? "s" : "") + (skipped ? " (" + skipped + " excluded)" : "") : "Nothing to change"); if (n) q3Commit(false);
      };
      fg.appendChild(fall);
      fg.appendChild(fclr);
      fg.appendChild(el("div", "qb3d-muted qb3d-hint", "Run Test: drag a Flickable object and release to throw it. UI controls are included in the bulk flag; active press/rotary bindings keep their normal interaction priority. Positions reset when you leave Run Test."));
      host.appendChild(fg);
      host.appendChild(el("div", "qb3d-muted", "Select an object in the viewport or Scene Tree to edit it."));
      return;
    }
    var u = o.userData, kind = u.qkind || (o.isMesh ? "mesh" : "node");
    function group(title) {
      var g = el("div", "qb3d-prop-group"), head = el("div", "qb3d-prop-title qb3d-fold", title);
      if (q3Closed[title]) g.classList.add("closed");
      head.onclick = function () { q3Closed[title] = g.classList.toggle("closed"); };
      g.appendChild(head); host.appendChild(g); return g;
    }
    function seg(parent, title, value, options, set) {
      var box = el("div", "qb3d-iseg");
      options.forEach(function (m) {
        var b = el("button", m[0] === value ? "on" : null, m[1]); b.type = "button"; if (m[2]) b.title = m[2];
        b.onclick = function () { Array.prototype.forEach.call(box.children, function (c) { c.classList.toggle("on", c === b); }); set(m[0]); };
        box.appendChild(b);
      });
      return row(parent, title, box);
    }
    function row(parent, label, ctl) { var r = el("div", "qb3d-prop"); r.appendChild(el("label", null, label)); r.appendChild(ctl); parent.appendChild(r); return r; }
    // Uploaded images on the Core: choose again instead of re-uploading
    function assetPick(parent, cur, onPick) {
      var s = el("select"), file = String(cur || "").split("/").pop();
      function opt(v, t) { var op = el("option", null, t); op.value = v; s.appendChild(op); }
      opt("", "(uploaded images)");
      getJson("api/assets").then(function (list) {
        (list || []).forEach(function (n) { opt(n, n); });
        if ((list || []).indexOf(file) >= 0) s.value = file;
      }).catch(function () {});
      s.onchange = function () { if (s.value) onPick("/assets/" + s.value); };
      row(parent, "Library", s);
      parent.appendChild(el("div", "qb3d-muted qb3d-hint", "Saved on the Core in media/WebServerAssets/ (design/ when emulating)."));
    }
    function text(v, ph) { var i = el("input"); i.type = "text"; i.value = v || ""; if (ph) i.placeholder = ph; return i; }
    // Vector row: a colored X/Y/Z button on every field resets that axis, the "0 0 0" button resets all three.
    // def is the neutral value (0 for position / rotation, 1 for scale); set(i, v, isReset) writes one axis.
    function vec3(parent, label, set, step, def, lockable) {
      var wrap = el("div", "qb3d-vecrow"), head = el("div", "qb3d-vechead"), btns = el("span", "qb3d-vecbtns"), box = el("div", "qb3d-vec"), ins = [];
      function commit() { o.updateMatrix(); q3.outlineDirty = true; q3Commit(true); }
      function blurActive() { var a = document.activeElement; if (a && a.blur && host.contains(a)) a.blur(); }   // Safari does not focus buttons on click
      head.appendChild(el("label", null, label));
      if (lockable) {
        var lk = el("button", q3.scaleLock ? "on" : "", "Uniform"); lk.type = "button";
        lk.title = "Uniform scale: changing one axis scales all three by the same factor";
        lk.onclick = function () { q3.scaleLock = !q3.scaleLock; lk.classList.toggle("on", q3.scaleLock); };
        btns.appendChild(lk);
      }
      var all = el("button", null, "\u21BA " + [def, def, def].join(" ")); all.type = "button";
      all.title = "Reset " + label + " to " + [def, def, def].join(", ");
      all.onclick = function () { blurActive(); [0, 1, 2].forEach(function (i) { set(i, def, true); }); commit(); };
      btns.appendChild(all); head.appendChild(btns);
      [0, 1, 2].forEach(function (i) {
        var cell = el("div", "qb3d-axis qb3d-axc-" + AX[i]), ab = el("button", "qb3d-axbtn qb3d-ax-" + AX[i], AX[i].toUpperCase()), inp = el("input");
        ab.type = "button"; ab.title = "Reset " + AX[i].toUpperCase() + " to " + def;
        ab.onclick = function () { blurActive(); set(i, def, true); commit(); };
        inp.type = "number"; inp.step = step; inp.dataset.def = String(def);
        inp.onchange = function () { var v = parseFloat(inp.value); if (isFinite(v)) { set(i, v, false); commit(); } else q3SyncFields(); };
        cell.appendChild(ab); cell.appendChild(inp); box.appendChild(cell); ins.push(inp);
      });
      wrap.appendChild(head); wrap.appendChild(box); parent.appendChild(wrap);
      return ins;
    }
    var nameIn = el("input", "qb3d-name"); nameIn.type = "text"; nameIn.placeholder = "(unnamed)"; nameIn.value = o.name || "";
    nameIn.onchange = function () { o.name = nameIn.value.trim(); q3Commit(true); };
    q3.fields.name = nameIn;
    host.appendChild(nameIn);
    host.appendChild(el("div", "qb3d-muted", o.type + " · " + kind.toUpperCase()));

    var tr = group("Transform"), D = 180 / Math.PI, R = Math.PI / 180, AX = ["x", "y", "z"];
    q3.fields.pos = vec3(tr, "Position (m)", function (i, v) { o.position[AX[i]] = v; }, .01, 0);
    q3.fields.rot = vec3(tr, "Rotation (\u00B0)", function (i, v) { o.rotation[AX[i]] = v * R; }, 1, 0);
    q3.fields.scl = vec3(tr, "Scale (\u00D7)", function (i, v, isReset) {
      var old = o.scale[AX[i]];
      if (q3.scaleLock && !isReset) { if (Math.abs(old) > 1e-9) o.scale.multiplyScalar(v / old); else o.scale.set(v, v, v); }   // uniform: keep the proportions
      else o.scale[AX[i]] = v;
      if (o.userData && o.userData.qkind === "ui") q3UiLockAspect(o);
    }, .01, 1, true);
    var dg = group("Dimensions (mm)"), dimBox = el("div", "qb3d-vec"), dimInputs = [];
    ["W", "H", "D"].forEach(function (axis, i) {
      var cell = el("div", "qb3d-axis qb3d-axc-" + ["x", "y", "z"][i]), lab = el("span", "qb3d-axbtn qb3d-ax-" + ["x", "y", "z"][i], axis), inp = el("input");
      inp.type = "number"; inp.min = ".1"; inp.step = "1"; inp.title = ["Width", "Height", "Depth"][i] + " in millimeters";
      inp.onchange = function () {
        var v = parseFloat(inp.value);
        if (isFinite(v) && v > 0 && q3SetDimension(o, ["x", "y", "z"][i], v)) q3Commit(true);
        else q3SyncFields();
      };
      cell.appendChild(lab); cell.appendChild(inp); dimBox.appendChild(cell); dimInputs.push(inp);
    });
    dg.appendChild(dimBox);
    if (u.qkind === "ui") {
      var std = el("button", null, "Reset size (1280 \u00d7 720)"); std.type = "button";
      std.onclick = function () { o.scale.set(1, 1, 1); o.updateMatrix(); q3.outlineDirty = true; q3Commit(true); q3SyncFields(); };
      dg.appendChild(std);
    }
    dg.appendChild(el("div", "qb3d-muted qb3d-hint", "Physical size in mm. Change W / H / D independently; Scale remains a multiplier."));
    q3.fields.dim = dimInputs;
    var locked = q3IsLocked(o);
    if (locked) Array.prototype.forEach.call(tr.querySelectorAll("input,button"), function (x) { x.disabled = true; });
    if (locked) Array.prototype.forEach.call(dg.querySelectorAll("input,button"), function (x) { x.disabled = true; });   // a locked object cannot be transformed
    var vis = el("input"); vis.type = "checkbox"; vis.checked = o.visible !== false;
    vis.onchange = function () { o.visible = vis.checked; q3Commit(true); };
    row(tr, "Visible", vis);
    var lkIn = el("input"); lkIn.type = "checkbox"; lkIn.checked = !!u.qlock;
    lkIn.onchange = function () { q3ToggleLock(o); };
    row(tr, "Locked", lkIn);
    var flIn = el("input"); flIn.type = "checkbox"; flIn.checked = !!u.qflick; flIn.title = "Run Test: can be thrown with a drag (needs Flick enabled in the scene properties)";
    flIn.onchange = function () { if (flIn.checked) u.qflick = true; else delete u.qflick; q3Commit(true); };
    row(tr, "Flickable", flIn);
    var fkids = o.children.filter(function (c) { return c.userData && c.userData.qid && c.userData.qkind !== "hotspot"; });
    if (fkids.length) {   // one switch for all direct children: on when every child is flickable
      var fch = el("input"); fch.type = "checkbox"; fch.checked = fkids.every(function (c) { return c.userData.qflick; }); fch.disabled = locked;
      fch.title = "Make every direct child flickable so each can be thrown on its own";
      fch.onchange = function () {
        fkids.forEach(function (c) { if (fch.checked) c.userData.qflick = true; else delete c.userData.qflick; });
        q3Status("Flickable " + (fch.checked ? "on" : "off") + " for " + fkids.length + " child object" + (fkids.length > 1 ? "s" : "")); q3Commit(false);
      };
      row(tr, "Children", fch);
    }
    // Hotspot markers of this object (and of everything inside it): Show / Hide. A hidden marker is not drawn in Run Mode but can still be clicked.
    var hsAll = [];
    o.traverse(function (x) { if (x.userData && x.userData.qkind === "hotspot") hsAll.push(x); });
    if (hsAll.length) {
      function hsMode(x) { var h = x.userData.qhs || {}; return h.invisible ? "invisible" : h.hide ? "hide" : "show"; }
      var hsModes = hsAll.map(hsMode), hsSame = hsModes.every(function (m) { return m === hsModes[0]; });
      var hsSel = el("select");
      [["show", "Show"], ["hide", "Hide (faint in editor, still clickable)"], ["invisible", "Invisible (still clickable)"]].concat(hsSame ? [] : [["mixed", "Mixed"]]).forEach(function (m) { var op = el("option", null, m[1]); op.value = m[0]; hsSel.appendChild(op); });
      hsSel.value = hsSame ? hsModes[0] : "mixed";
      hsSel.title = "Show: marker dots are drawn. Hide: not drawn in Run Test / Run Mode, a faint ghost in the editor. Invisible: never drawn (the editor shows it only while selected). Clicking the spot always works.";
      hsSel.onchange = function () {
        if (hsSel.value === "mixed") return;
        hsAll.forEach(function (x) {
          var h = x.userData.qhs = x.userData.qhs || { size: .12, color: "#ffb020", label: "" };
          delete h.hide; delete h.invisible;
          if (hsSel.value === "hide") h.hide = true; else if (hsSel.value === "invisible") h.invisible = true;
        });
        q3Commit(false);
        q3Status("Hotspot marker" + (hsAll.length > 1 ? "s (" + hsAll.length + ")" : "") + (hsSel.value === "hide" ? " hidden (still clickable)" : hsSel.value === "invisible" ? " invisible (still clickable)" : " shown"));
      };
      row(tr, hsAll.length > 1 || u.qkind !== "hotspot" ? "Hotspots (" + hsAll.length + ")" : "Hotspot marker", hsSel);
    }
    if (locked && !u.qlock) tr.appendChild(el("div", "qb3d-muted qb3d-hint", "Locked by a parent object."));
    if (locked) {
      var openBtn = el("button", null, "Edit while locked"); openBtn.type = "button";
      openBtn.onclick = function () { q3EditLocked(o); };
      tr.appendChild(openBtn);
    }
    q3SyncFields();

    var mic = q3MicOf(o);
    if (mic) {
      var mg = group("Mic Tracking"), mc = mic.userData.qmic || { type: "", ip: "", rot: 0, mirror: false, talker: 1.2, gate: -50 };
      var mset = function (k, v) { mc[k] = v; mic.userData.qmic = mc; q3.micScan = 0; q3Commit(true); };
      var mtype = el("select");
      [["", "Off"], ["shure", "Shure MXA9xx"], ["tcc2", "Sennheiser TCC2"], ["demo", "Demo (no hardware)"]].forEach(function (a) { var op = el("option", null, a[1]); op.value = a[0]; mtype.appendChild(op); });
      mtype.value = mc.type; mtype.onchange = function () { mset("type", mtype.value); }; row(mg, "Model", mtype);
      var mip = text(mc.ip, "192.168.1.10"); mip.onchange = function () { mset("ip", mip.value.trim()); }; row(mg, "IP address", mip);
      [["rot", "Angle offset (\u00B0)", 1], ["talker", "Head height (m)", .05], ["gate", "TCC2 gate (dB)", 1]].forEach(function (a) {
        var inp = el("input"); inp.type = "number"; inp.step = String(a[2]); inp.value = String(mc[a[0]]);
        inp.onchange = function () { var v = parseFloat(inp.value); if (isFinite(v)) mset(a[0], v); }; row(mg, a[1], inp);
      });
      var mm = el("input"); mm.type = "checkbox"; mm.checked = !!mc.mirror; mm.onchange = function () { mset("mirror", mm.checked); }; row(mg, "Mirror X", mm);
      var mst = el("div", "qb3d-muted"); mg.appendChild(mst); q3.micStatus = { mic: mic, el: mst };
    }

    if (u.qkind && u.qkind !== "hotspot" && u.qkind !== "group" && u.qkind !== "root") {
      var ap = group("Appearance"), col = el("input"); col.type = "color"; col.value = u.qcolor || "#8aa4b8";
      col.oninput = function () { u.qcolor = col.value; q3Look(o); };
      col.onchange = function () { u.qcolor = col.value; q3Look(o); q3Commit(true); };
      row(ap, "Color", col);
    }
    if (u.qkind === "hotspot") {
      var hs = u.qhs = u.qhs || { size: .12, color: "#ffb020", label: "" }, hg = group("Hotspot");
      var lab = text(hs.label, "Label"); lab.onchange = function () { hs.label = lab.value; q3Commit(true); }; row(hg, "Label", lab);
      var sz = el("input"); sz.type = "number"; sz.step = ".01"; sz.min = "0.001"; sz.value = String(hs.size);
      sz.onchange = function () { var v = parseFloat(sz.value); if (v > 0) hs.size = v; sz.value = String(hs.size); q3Commit(true); }; row(hg, "Size", sz);
      var hc = el("input"); hc.type = "color"; hc.value = hs.color || "#ffb020";
      hc.oninput = function () { hs.color = hc.value; }; hc.onchange = function () { hs.color = hc.value; q3Commit(true); }; row(hg, "Color", hc);
      // Screen button: a clickable HTML button that follows the hotspot; every common text / box style can be set
      var sb = el("input"); sb.type = "checkbox"; sb.checked = !!(hs.ui && hs.ui.type === "button");
      var bui = hs.ui && hs.ui.type === "button" ? hs.ui : { type: "button" };
      var st = text(bui.text, "Button text (default: Label)");
      var styleBox = el("div");
      function saveUi() { if (sb.checked) { bui.text = st.value; hs.ui = bui; } else delete hs.ui; stRow.style.display = styleBox.style.display = sb.checked ? "" : "none"; q3Commit(true); }
      sb.onchange = saveUi; st.onchange = saveUi;
      row(hg, "Button", sb); var stRow = row(hg, "Text", st);
      hg.appendChild(styleBox);
      stRow.style.display = styleBox.style.display = sb.checked ? "" : "none";
      q3BtnStyleFields(styleBox, bui, row, function () { if (sb.checked) { hs.ui = bui; q3Commit(true); } });
      hg.appendChild(el("div", "qb3d-muted qb3d-hint", "The button shows while the hotspot is visible. Hide the hotspot to start hidden, then use a macro Show step. It sends this object's Q-SYS Control and runs its macro."));
    }

    // 3D UI elements: a plane-based visual that can show media or live Q-SYS values.
    if (u.qkind === "ui") {
      var d = u.qdisplay = u.qdisplay || { type: "meter", label: "Level", min: 0, max: 100, value: 0, direction: "read" };
      var ug = group("3D UI Element"), typ = el("select");
      [["button", "Button"], ["image", "Image"], ["camera", "Camera feed"], ["icon", "Icon"], ["meter", "Level meter"], ["knob", "Rotary knob"], ["fader-h", "Fader (horizontal)"], ["fader-v", "Fader (vertical)"], ["text", "Text / value"], ["status", "Status indicator"], ["peq", "PEQ graph"], ["geq", "GEQ graph"], ["rta", "RTA graph"]].forEach(function (m) { var op = el("option", null, m[1]); op.value = m[0]; typ.appendChild(op); });
      typ.value = d.type || "meter"; typ.onchange = function () { d.type = typ.value; q3UiDraw(o); q3UiLoadMedia(o); q3BuildInspector(); q3Commit(true); };
      row(ug, "Element", typ);
      var dl = text(d.label, "Label"); dl.onchange = function () { d.label = dl.value; q3UiDraw(o); q3Commit(true); }; row(ug, "Label", dl);
      if (d.type === "icon") {
        var glyph = text(d.glyph, "● / ◆ / ★ / Unicode"); glyph.onchange = function () { d.glyph = glyph.value; q3UiDraw(o); q3Commit(true); }; row(ug, "Fallback glyph", glyph);
        var iconSrc = text(d.src, "Image URL"); iconSrc.onchange = function () { d.src = iconSrc.value.trim(); q3UiLoadMedia(o); q3Commit(true); }; row(ug, "Icon image", iconSrc);
        var iconPick = el("button", null, "Choose icon image…"); iconPick.type = "button"; iconPick.onclick = function () {
          var fi = el("input"); fi.type = "file"; fi.accept = "image/png,image/jpeg,image/gif,image/webp,image/svg+xml,.svg";
          fi.onchange = function () { var f = fi.files && fi.files[0]; if (!f) return; uploadAsset(f, f.type || "image/png", (f.name.split(".").pop() || "png").toLowerCase()).then(function (url) { d.src = url; iconSrc.value = url; q3UiLoadMedia(o); q3Commit(true); }).catch(function (e) { q3Status("Icon upload failed: " + e.message, true); }); };
          fi.click();
        }; ug.appendChild(iconPick);
        assetPick(ug, d.src, function (url) { d.src = url; iconSrc.value = url; q3UiLoadMedia(o); q3Commit(true); });
        var fit = el("select"); [["contain", "Contain"], ["cover", "Cover"]].forEach(function (m) { var op = el("option", null, m[1]); op.value = m[0]; fit.appendChild(op); }); fit.value = d.fit || "contain"; fit.onchange = function () { d.fit = fit.value; q3UiDraw(o); q3Commit(true); }; row(ug, "Image fit", fit);
      }
      if (d.type === "button") { var bt = text(d.text, "Button text"); bt.onchange = function () { d.text = bt.value; q3UiDraw(o); q3Commit(true); }; row(ug, "Text", bt); }
      if (d.type === "meter") seg(ug, "Direction", d.orient || "h", [["h", "Horizontal"], ["v", "Vertical"]], function (v) { d.orient = v; q3UiDraw(o); q3Commit(true); });
      if (Q3_GRAPH[d.type]) {
        var gs = el("select");
        var fillG = function () {
          var names = (q3.catalog && q3.catalog.length ? q3.catalog : real).map(function (c) { return c.Name; }).sort();
          if (d.source && names.indexOf(d.source) < 0) names.unshift(d.source);
          gs.textContent = "";
          [""].concat(names).forEach(function (n) { var op = el("option", null, n || "(select component)"); op.value = n; gs.appendChild(op); });
          gs.value = d.source || "";
        };
        fillG(); q3LoadCatalog().then(fillG);
        gs.onchange = function () { d.source = gs.value; q3UiLoadMedia(o); q3Commit(true); };
        row(ug, "Component", gs);
        if (d.type !== "rta") {
          var ov = el("select");
          var fillO = function () {
            var names = (q3.catalog && q3.catalog.length ? q3.catalog : real).map(function (c) { return c.Name; }).sort();
            if (d.overlay && names.indexOf(d.overlay) < 0) names.unshift(d.overlay);
            ov.textContent = "";
            [""].concat(names).forEach(function (n) { var op = el("option", null, n || "(none)"); op.value = n; ov.appendChild(op); });
            ov.value = d.overlay || "";
          };
          fillO(); q3LoadCatalog().then(fillO);
          ov.onchange = function () { d.overlay = ov.value; q3UiLoadMedia(o); q3Commit(true); };
          row(ug, "RTA overlay", ov);
          ug.appendChild(el("div", "qb3d-muted qb3d-hint", "Run Test: drag the points to control the Core (PEQ: Ctrl + drag changes Q)."));
        }
      }
      if (["meter", "knob", "fader-h", "fader-v"].indexOf(d.type) >= 0) {
        var mn = el("input"); mn.type = "number"; mn.value = d.min == null ? 0 : d.min; mn.onchange = function () { d.min = parseFloat(mn.value) || 0; q3UiDraw(o); q3Commit(true); }; row(ug, "Minimum", mn);
        var mx = el("input"); mx.type = "number"; mx.value = d.max == null ? 100 : d.max; mx.onchange = function () { d.max = parseFloat(mx.value) || 100; q3UiDraw(o); q3Commit(true); }; row(ug, "Maximum", mx);
        var un = text(d.unit, "Unit"); un.placeholder = "Auto from Control"; un.onchange = function () { d.unit = un.value; d.unitAuto = !un.value;
          if (q3IsPct(d)) { d.min = 0; d.max = 100; mn.value = 0; mx.value = 100; } q3UiDraw(o); q3Commit(true); }; row(ug, "Unit", un);
        var dec = el("input"); dec.type = "number"; dec.min = 0; dec.max = 3; dec.step = 1; dec.value = d.decimals == null ? 0 : d.decimals; dec.onchange = function () { d.decimals = Math.max(0, Math.min(3, parseInt(dec.value, 10) || 0)); q3UiDraw(o); q3Commit(true); }; row(ug, "Decimals", dec);
        seg(ug, "Curve", d.curve || "linear", [["linear", "Linear"], ["log", "Log", "Audio taper"]], function (v) { d.curve = v; q3UiDraw(o); q3Commit(true); });
      }
      if (d.type === "fader-h" || d.type === "fader-v") {
        var hs = el("select");
        [["circle", "Circle"], ["cap", "Moving fader cap"], ["bar", "Bar"], ["pill", "Pill"], ["square", "Square"], ["diamond", "Diamond"]].forEach(function (m) { var op = el("option", null, m[1]); op.value = m[0]; hs.appendChild(op); });
        hs.value = d.handleStyle || "circle";
        hs.onchange = function () { d.handleStyle = hs.value; q3UiDraw(o); q3Commit(true); };
        row(ug, "Handle", hs);
        var rngRow = function (label, key, def, min, max, step, suffix) {
          var box = el("div", "qb3d-range"), head = el("div"), out = el("span", "qb3d-muted"), i = el("input");
          i.type = "range"; i.min = min; i.max = max; i.step = step; i.value = d[key] == null ? def : d[key];
          function show() { out.textContent = i.value + suffix; }
          show();
          i.oninput = function () { d[key] = Number(i.value); show(); q3UiDraw(o); };
          i.onchange = function () { q3Commit(true); };
          head.appendChild(el("span", null, label)); head.appendChild(out); box.appendChild(head); box.appendChild(i); ug.appendChild(box);
        };
        rngRow("Handle size", "handleSize", 100, 40, 300, 5, " %");
        rngRow("Track width", "trackW", 32, 8, 120, 2, "");
        var hcol = el("input"); hcol.type = "color"; hcol.value = d.handleColor || "#f2f7fa";
        hcol.oninput = function () { d.handleColor = hcol.value; q3UiDraw(o); }; hcol.onchange = function () { q3Commit(true); };
        row(ug, "Handle color", hcol);
        var smk = el("input"); smk.type = "checkbox"; smk.checked = !!d.scaleMarks;
        smk.onchange = function () { d.scaleMarks = smk.checked; q3UiDraw(o); q3Commit(true); };
        row(ug, "Scale marks", smk);
      }
      if (d.type === "text") { var tv = text(d.textValue, "Displayed text"); tv.onchange = function () { d.textValue = tv.value; q3UiDraw(o); q3Commit(true); }; row(ug, "Text", tv); }
      if (d.type === "camera") {
        // Source: a Q-SYS camera picked from the detected list, or a stream URL (WHEP / HLS / MJPEG / MP4)
        var selOf = function (opts, v) { var s = el("select"); opts.forEach(function (x) { var op = el("option", null, x[1]); op.value = x[0]; s.appendChild(op); }); s.value = v == null ? "" : v; return s; };
        var cmode = d.camMode === "url" ? "url" : "qsys";
        var msel = selOf([["qsys", "Q-SYS camera"], ["url", "Stream URL (WHEP / HLS / MJPEG / MP4)"]], cmode);
        msel.onchange = function () { d.camMode = msel.value; q3UiLoadMedia(o); q3BuildInspector(); q3Commit(true); };
        row(ug, "Source", msel);
        if (cmode === "url") {
          var curl = text(d.url, "https://\u2026/whep   .m3u8   mjpeg   .mp4"); curl.onchange = function () { d.url = curl.value.trim(); q3UiLoadMedia(o); q3BuildInspector(); q3Commit(true); }; row(ug, "Stream URL", curl);
          var cst = selOf([["auto", "Auto detect"], ["whep", "WebRTC (WHEP)"], ["hls", "HLS (.m3u8)"], ["mjpeg", "MJPEG"], ["url", "Video file (MP4 / WebM)"]], d.streamType || "auto");
          cst.onchange = function () { d.streamType = cst.value; q3UiLoadMedia(o); q3BuildInspector(); q3Commit(true); }; row(ug, "Stream type", cst);
          var cfps = el("input"); cfps.type = "number"; cfps.min = "1"; cfps.max = "30"; cfps.step = "1"; cfps.value = d.fps || 10;
          cfps.onchange = function () { d.fps = Math.min(30, Math.max(1, Math.round(Number(cfps.value) || 10))); cfps.value = d.fps; q3Commit(true); };
          row(ug, "Frame rate (fps)", cfps);
          var ckind = d.url ? G.detectMedia(d.url, d.streamType) : "";
          ug.appendChild(el("div", "qb3d-muted qb3d-hint", ckind === "rtsp"
            ? "Browsers cannot play RTSP. Relay the camera with go2rtc or MediaMTX and enter the WHEP / HLS / MJPEG URL here."
            : (ckind ? "Detected: " + (MEDIA_LABEL[ckind] || ckind) + ". " : "") + "The picture is drawn into the 3D scene (1\u201330 fps; a lower rate is lighter with many cameras), so the server must allow CORS. WHEP / HLS / MJPEG / MP4 work; RTSP does not."));
        } else {
          var cams = real.filter(function (c) { return (c.controls || []).some(function (x) { return (x.Name || x.name) === "jpeg.data"; }); });
          var copts = [["", cams.length ? "(choose a camera)" : "(no camera found)"]].concat(cams.map(function (c) { return [c.Name, c.Name]; }));
          if (d.source && !cams.some(function (c) { return c.Name === d.source; })) copts.push([d.source, d.source + "  (not in the list)"]);
          var csel = selOf(copts, d.source || "");
          csel.onchange = function () { d.source = csel.value; o.userData.qcamLast = ""; q3UiLoadMedia(o); q3Commit(true); };
          row(ug, "Camera", csel);
          var cname = text(d.source, "or type a Code Name"); cname.onchange = function () { d.source = cname.value.trim(); o.userData.qcamLast = ""; q3UiLoadMedia(o); q3BuildInspector(); q3Commit(true); }; row(ug, "Code Name", cname);
          ug.appendChild(el("div", "qb3d-muted qb3d-hint", cams.length
            ? "Cameras are detected automatically (components that have jpeg.data). Shown about once per second."
            : "No camera found in the Code Name list. Add the Camera / USB Video Bridge there (Script Access External or All) and reload, or type its Code Name above."));
        }
      }
      if (d.type === "image") {
        var src = text(d.type === "camera" ? d.source : d.src, d.type === "camera" ? "Camera Code Name" : "Image URL");
        src.onchange = function () { if (d.type === "camera") d.source = src.value.trim(); else d.src = src.value.trim(); q3UiLoadMedia(o); q3Commit(true); };
        row(ug, d.type === "camera" ? "Code Name" : "Image URL", src);
        if (d.type === "image") {
          var pick = el("button", null, "Choose image file…"); pick.type = "button"; pick.onclick = function () {
            var fi = el("input"); fi.type = "file"; fi.accept = "image/png,image/jpeg,image/gif,image/webp,image/svg+xml,.svg";
            fi.onchange = function () { var f = fi.files && fi.files[0]; if (!f) return; uploadAsset(f, f.type || "image/png", (f.name.split(".").pop() || "png").toLowerCase()).then(function (url) { d.src = url; src.value = url; q3UiLoadMedia(o); q3Commit(true); }).catch(function (e) { q3Status("Image upload failed: " + e.message, true); }); };
            fi.click();
          }; ug.appendChild(pick);
          assetPick(ug, d.src, function (url) { d.src = url; src.value = url; q3UiLoadMedia(o); q3Commit(true); });
        }
        ug.appendChild(el("div", "qb3d-muted qb3d-hint", d.type === "camera" ? "Q-SYS Camera / USB Video Bridge: reads jpeg.data (IconData JPEG) from the Code Name. Script Access must allow external access." : "Choose an image or enter an http(s) image URL."));
      }
      var al = group("Text & Layout");
      function redraw() { q3UiDraw(o); q3Commit(true); }
      function stepper(key, def, min, max, step) {
        var box = el("div", "qb3d-step"), n = el("input"); n.type = "number"; n.min = min; n.max = max; n.step = step;
        n.value = d[key] == null ? def : d[key];
        function set(v) { v = Math.max(min, Math.min(max, isFinite(v) ? v : def)); n.value = v; d[key] = v; redraw(); }
        n.onchange = function () { set(parseFloat(n.value)); };
        var dn = el("button", null, "\u2212"), up = el("button", null, "+"); dn.type = up.type = "button";
        dn.onclick = function () { set(Number(n.value) - step); }; up.onclick = function () { set(Number(n.value) + step); };
        box.appendChild(dn); box.appendChild(n); box.appendChild(up); return box;
      }
      // 3 x 3 position pad (center = default position of the part)
      function pad(hk, vk, defH, defV) {
        var box = el("div", "qb3d-pad");
        ["top", "center", "bottom"].forEach(function (vv) {
          ["left", "center", "right"].forEach(function (hh) {
            var on = (d[hk] || defH) === hh && (d[vk] || defV) === vv, b = el("button", on ? "on" : null, "\u25aa");
            b.type = "button"; b.title = vv + " / " + hh;
            b.onclick = function () {
              if (hk === "contentHAlign" && !d.labelHAlign) d.labelHAlign = d.contentHAlign || "center";   // label stays put
              d[hk] = hh; d[vk] = vv;
              Array.prototype.forEach.call(box.children, function (c) { c.classList.toggle("on", c === b); });
              redraw();
            };
            box.appendChild(b);
          });
        });
        return box;
      }
      function part(title, sizeRows, position, offset) {
        al.appendChild(el("div", "qb3d-prop-sub", title));
        sizeRows.forEach(function (f) { row(al, f[0], stepper(f[1], f[2], f[3], f[4], f[5])); });
        if (position) row(al, "Position", position);
        if (offset) { row(al, "Offset X", stepper(offset + "X", 0, -2000, 2000, 10)); row(al, "Offset Y", stepper(offset + "Y", 0, -2000, 2000, 10)); }
      }
      seg(al, "Aspect", d.aspect || "keep", [["keep", "Keep"], ["stretch", "Stretch"]], function (v) { d.aspect = v; redraw(); });
      var media = ["image", "camera", "icon"].indexOf(d.type) >= 0;
      if (media) part(d.type === "icon" ? "Icon" : "Caption", [d.type === "icon" ? ["Size", "glyphSize", 240, 40, 600, 20] : ["Size", "valueSize", 60, 10, 300, 4]], null, "value");
      if (!media) {
        part("Label", [["Size", "labelSize", 60, 10, 300, 4]], pad("labelHAlign", "labelVAlign", d.contentHAlign || "center", "top"), "label");
        var size = [["Size", "valueSize", 60, 10, 300, 4]];
        if (d.type === "button") part("Button", [["Width", "btnW", 640, 100, 1260, 20], ["Height", "btnH", 130, 40, 700, 10]].concat([["Text size", "valueSize", 60, 10, 300, 4]]), pad("contentHAlign", "contentVAlign", "center", "center"), "value");
        else if (d.type === "text") part("Text", size, pad("contentHAlign", "contentVAlign", "center", "center"), "value");
        else {
          part("Value", size, pad("valueHAlign", "valueVAlign", "center", "center"), "value");
          part("Graphic", [], pad("contentHAlign", "contentVAlign", "center", "center"), "");
        }
      }
      {
        al.appendChild(el("div", "qb3d-prop-sub", "Font"));
        var fs = el("select"), cur3 = d.font || "system";
        var opts = Object.keys(Q3_FONTS).map(function (k) { return [k, k.charAt(0).toUpperCase() + k.slice(1)]; });
        (q3PcFonts || []).forEach(function (n) { opts.push(["local:" + n, n]); });
        if (cur3.indexOf("local:") === 0 && !q3PcFonts) opts.push([cur3, cur3.slice(6)]);
        if (d.fontUrl) opts.push(["file", "File: " + (d.fontName || "imported")]);
        opts.forEach(function (m) { var op = el("option", null, m[1]); op.value = m[0]; fs.appendChild(op); });
        fs.value = cur3; fs.onchange = function () { d.font = fs.value; redraw(); }; row(al, "Family", fs);
        var pcb = el("button", null, "PC fonts"), imp = el("button", null, "Import file"), fbox = el("div", "qb3d-iseg");
        pcb.type = imp.type = "button";
        pcb.onclick = function () {   // listed only on demand, so startup stays fast
          if (!window.queryLocalFonts) { q3Status("PC fonts need Chrome / Edge on localhost or https. Use Import file.", true); return; }
          window.queryLocalFonts().then(function (list) {
            q3PcFonts = list.map(function (f) { return f.family; }).filter(function (n, i, a) { return a.indexOf(n) === i; }).sort();
            q3BuildInspector();
          }).catch(function (e) { q3Status("PC fonts: " + e.message, true); });
        };
        imp.onclick = function () {
          var fi = el("input"); fi.type = "file"; fi.accept = ".ttf,.otf,.woff,.woff2";
          fi.onchange = function () {
            var f = fi.files && fi.files[0]; if (!f) return;
            var ext = f.name.split(".").pop().toLowerCase();
            uploadAsset(f, "font/" + ext, ext).then(function (url) { d.fontUrl = url; d.fontName = f.name; d.font = "file"; redraw(); q3BuildInspector(); })
              .catch(function (e) { q3Status("Font upload failed: " + e.message, true); });
          };
          fi.click();
        };
        fbox.appendChild(pcb); fbox.appendChild(imp); row(al, "Add font", fbox);
        var sty = el("div", "qb3d-iseg");
        [["bold", "B", "Bold"], ["italic", "I", "Italic"], ["shadow", "S", "Shadow"]].forEach(function (m) {
          var b = el("button", d[m[0]] ? "on" : null, m[1]); b.type = "button"; b.title = m[2];
          b.onclick = function () { d[m[0]] = !d[m[0]]; b.classList.toggle("on", d[m[0]]); redraw(); };
          sty.appendChild(b);
        });
        row(al, "Style", sty);
        var shc = el("input"); shc.type = "color"; shc.value = d.shadowColor || "#000000";
        shc.onchange = function () { d.shadowColor = shc.value; d.shadow = true; redraw(); q3BuildInspector(); }; row(al, "Shadow color", shc);
        row(al, "Shadow blur", stepper("shadowBlur", 8, 0, 60, 2)); row(al, "Shadow dist.", stepper("shadowDist", 6, -40, 40, 2));
        var tc = el("input"); tc.type = "color"; tc.value = d.textColor || (d.type === "button" ? "#07131c" : q3IsLight() ? "#243746" : "#d8e4ec");
        tc.onchange = function () { d.textColor = tc.value; redraw(); }; row(al, "Color", tc);
      }
      if (d.type === "camera" || d.type === "icon") {
        var ar = group("Aspect Ratio"), lock = el("input"); lock.type = "checkbox"; lock.checked = d.aspectLock !== false;
        lock.onchange = function () { d.aspectLock = lock.checked; q3Commit(true); };
        row(ar, "Lock 16:9", lock);
      }
      var appearance = group("Appearance"); appearance.classList.add("qb3d-2col");
      function colorField(parent, title, key, fallback) { var ci = el("input"); ci.type = "color"; ci.value = (d[key] && !(key === "background" && d.backgroundAuto)) || fallback; ci.onchange = function () { d[key] = ci.value; if (key === "background") d.backgroundAuto = false; q3UiDraw(o); q3Commit(true); }; row(parent, title, ci); }
      function percentField(parent, title, key, fallback) { var pi = el("input"); pi.type = "number"; pi.min = 0; pi.max = 100; pi.step = 1; pi.value = d[key] == null ? fallback : d[key]; pi.onchange = function () { d[key] = Math.max(0, Math.min(100, Number(pi.value) || 0)); q3UiDraw(o); q3Commit(true); }; row(parent, title, pi); }
      colorField(appearance, "Background (Fill)", "background", q3IsLight() ? "#c4ccd3" : "#101c27"); percentField(appearance, "Background Opacity", "backgroundOpacity", 100);
      colorField(appearance, "Stroke", "stroke", q3IsLight() ? "#8496a4" : "#365064");
      var sw = el("input"); sw.type = "number"; sw.min = 0; sw.max = 24; sw.step = .5; sw.value = d.strokeWidth == null ? 4 : d.strokeWidth; sw.onchange = function () { d.strokeWidth = Math.max(0, Math.min(24, Number(sw.value) || 0)); q3UiDraw(o); q3Commit(true); }; row(appearance, "Stroke Width", sw);
      percentField(appearance, "Stroke Opacity", "strokeOpacity", 100); percentField(appearance, "Content Opacity", "contentOpacity", 100);
      ug.appendChild(appearance);
      seg(ug, "Direction", d.direction || "both", [["read", "Read"], ["write", "Write"], ["both", "R + W"]], function (v) { d.direction = v; q3Commit(true); });
      var uc = el("input"); uc.type = "color"; uc.value = d.color || "#42c5f5"; uc.onchange = function () { d.color = uc.value; q3UiDraw(o); q3Commit(true); }; row(ug, "Accent", uc);
    }

    // Q-SYS control binding: any node can carry one; a binding on a parent covers its children
    var bg = group("Q-SYS Control"), b = u.qbind || {};
    if (u.qdisplay && Q3_GRAPH[u.qdisplay.type]) (bg.closest(".qb3d-prop-group") || bg).style.display = "none";
    var comp = el("select"), ctl = el("select");
    var mode = el("select");
    [["none", "None (display only)"], ["toggle", "Toggle (click)"], ["press", "Momentary (press)"], ["set", "Set value (click)"], ["rotary", "Knob / Fader (drag)"], ["input", "Keyboard input"]].forEach(function (m) { var op = el("option", null, m[1]); op.value = m[0]; mode.appendChild(op); });
    mode.value = b.mode || (u.qdisplay && ["knob", "fader-h", "fader-v"].indexOf(u.qdisplay.type) >= 0 ? "rotary" : u.qdisplay && ["meter", "text"].indexOf(u.qdisplay.type) >= 0 ? "none" : "toggle");
    var val = text(b.value, "e.g. -10 (sent on click)");
    var MANUAL = "__manual__";
    function findComp(n) { return (q3.catalog || []).filter(function (c) { return c.Name === n; })[0] || realOf(n); }
    function fill(sel, names, value, head) {
      sel.textContent = "";
      if (value && names.indexOf(value) < 0) names = [value].concat(names);
      [["", head]].concat(names.map(function (n) { return [n, n]; }), [[MANUAL, "Type a name\u2026"]]).forEach(function (m) {
        var op = el("option", null, m[1]); op.value = m[0]; sel.appendChild(op);
      });
      sel.value = value || "";
    }
    function fillComp(value) {
      var names = (q3.catalog && q3.catalog.length ? q3.catalog : real).map(function (c) { return c.Name; });
      fill(comp, names, value, "(select component)");
    }
    function fillCtl(value) {
      var c = findComp(comp.value);
      fill(ctl, ((c && c.controls) || []).map(function (k) { return k.Name; }).sort(), value, "(select control)");
    }
    function pick(sel, refill) {
      if (sel.value !== MANUAL) return;
      var v = (window.prompt("Name", "") || "").trim();
      refill(v);
    }
    // Fill unit (and a typical range) when the bound control changes; manual edits stay
    function autoUnit(nb) {
      var d = u.qdisplay;
      if (!d || ["meter", "knob", "text"].indexOf(d.type) < 0 || !nb.comp || !nb.ctl) return;
      function find(list) {
        var c = (list || []).filter(function (x) { return x.Name === nb.comp; })[0];
        return c && (c.controls || []).filter(function (k) { return k.Name === nb.ctl; })[0];
      }
      getJson("api/components?names=" + encodeURIComponent(nb.comp)).then(find, function () { return null; }).then(function (st) {
        st = st || find([realOf(nb.comp)].filter(Boolean));
        var now = u.qbind;
        if (!st || !now || now.comp !== nb.comp || now.ctl !== nb.ctl) return;
        d.unit = q3UnitOf(st); d.unitAuto = true;
        var preset = d.unit === "dB" ? [-100, 20] : d.unit === "%" ? [0, 100] : null;
        var untouched = ["0,100", "-60,0", "-100,20"].indexOf([d.min, d.max].join()) >= 0;
        if (preset && untouched && d.type !== "text") { d.min = preset[0]; d.max = preset[1]; }
        if (isFinite(Number(st.Value))) { d.value = Number(st.Value); if (d.type === "text") d.textValue = String(st.Value); }
        q3UiDraw(o); q3Commit(true);
        if (q3.sel === o) q3BuildInspector();
      });
    }
    function saveBind() {
      var old = u.qbind || {};
      var nb = { comp: comp.value, ctl: ctl.value, mode: mode.value, value: val.value };
      if (!nb.comp && !nb.ctl) delete u.qbind; else u.qbind = nb;
      if (old.comp !== nb.comp || old.ctl !== nb.ctl) autoUnit(nb);
      valRow.style.display = mode.value === "set" ? "" : "none";
      q3Commit(true);
    }
    row(bg, "Component", comp); row(bg, "Control", ctl); row(bg, "Action", mode);
    var valRow = row(bg, "Value", val); valRow.style.display = mode.value === "set" ? "" : "none";
    comp.onchange = function () { pick(comp, fillComp); fillCtl(""); saveBind(); };
    ctl.onchange = function () { pick(ctl, fillCtl); saveBind(); }; mode.onchange = saveBind; val.onchange = saveBind;
    fillComp(b.comp); fillCtl(b.ctl);
    q3LoadCatalog().then(function () { if (comp.isConnected) { fillComp(comp.value); fillCtl(ctl.value); } });
    // Active look: color and style shown while the bound control is on
    var onCol = el("input"); onCol.type = "color"; onCol.value = (u.qon && u.qon.color) || "#ff4b4b";
    var onSty = el("select");
    [["solid", "Solid"], ["breath", "Breathing"]].forEach(function (m) { var op = el("option", null, m[1]); op.value = m[0]; onSty.appendChild(op); });
    onSty.value = (u.qon && u.qon.style) || "solid";
    function saveOn() {
      u.qon = { color: onCol.value, style: onSty.value };
      if (u.qlive) { q3SetLive(o, false, true); q3SetLive(o, true, true); }   // re-apply the live look
      q3Commit(true);
    }
    onCol.onchange = saveOn; onSty.onchange = saveOn;
    row(bg, "Active Color", onCol); row(bg, "Active Look", onSty);
    var clr = el("button", null, "Clear binding"); clr.type = "button";
    clr.onclick = function () { delete u.qbind; q3Commit(false); };
    bg.appendChild(clr);
    bg.appendChild(el("div", "qb3d-muted qb3d-hint", u.qdisplay && u.qdisplay.direction === "read" ? "Read-only: the control value updates this 3D element in Run Test." : "Use Run Test (top bar) to operate the binding on the Core. Read + write elements can display the live value and send actions."));

    // Click effect: played when the object is clicked in Run Test (or with Preview)
    var eg = group("Click Effect"), fxSel = el("select"), cur = u.qfx || {};
    [["", "Auto (glow if bound)"], ["none", "None"]].concat(Object.keys(Q3_FX).map(function (k) { return [k, Q3_FX[k].label]; })).forEach(function (m) {
      var op = el("option", null, m[1]); op.value = m[0]; fxSel.appendChild(op);
    });
    fxSel.value = cur.type || "";
    var fxCol = el("input"); fxCol.type = "color"; fxCol.value = cur.color || (u.qhs && u.qhs.color) || "#43c5ff";
    function saveFx() {
      if (!fxSel.value) delete u.qfx; else u.qfx = { type: fxSel.value, color: u.qfx && u.qfx.color ? u.qfx.color : undefined };
      if (u.qfx && !u.qfx.color) delete u.qfx.color;
      q3Commit(true);
    }
    fxSel.onchange = function () { saveFx(); q3PreviewFx(o); };
    fxCol.onchange = function () { if (!fxSel.value) fxSel.value = q3FxType(o) === "none" ? "glow" : q3FxType(o); u.qfx = { type: fxSel.value, color: fxCol.value }; q3Commit(true); q3PreviewFx(o); };
    row(eg, "Effect", fxSel); row(eg, "Color", fxCol);
    var pv = el("button", null, "Preview"); pv.type = "button"; pv.onclick = function () { q3PreviewFx(o); };
    eg.appendChild(pv);
    eg.appendChild(el("div", "qb3d-muted qb3d-hint", "Plays when the object is clicked in Run Test."));

    // Run Macro: clicking the object in Run Test plays the macro (after its own control and effect)
    var mg = group("Run Macro"), mSel = el("select");
    [["", "None"], [Q3_HOME_ID, "↺ Return flicked objects (built-in)"]].concat(q3.macros.map(function (x) { return [x.id, x.name]; })).forEach(function (m) { var op = el("option", null, m[1]); op.value = m[0]; mSel.appendChild(op); });
    if (u.qmacro && !q3MacroById(u.qmacro)) { var dead = el("option", null, "(deleted: " + u.qmacro + ")"); dead.value = u.qmacro; mSel.appendChild(dead); }
    mSel.value = u.qmacro || "";
    mSel.onchange = function () { if (mSel.value) u.qmacro = mSel.value; else delete u.qmacro; q3Commit(true); };
    row(mg, "On click", mSel);
    var me2 = el("button", null, "Edit macros\u2026"); me2.type = "button"; me2.onclick = function () { q3MacroPanel(true); }; mg.appendChild(me2);

    var lg = group("Lighting"), lt = u.qlight || {};
    function lset(k, v) { if (k.indexOf("lamp") !== 0) q3ClearBelow(o, "qlight", k); u.qlight = u.qlight || {}; u.qlight[k] = v; q3ApplyLight(o); }
    function slider(label, value, min, max, step, onInput) {
      var box = el("div", "qb3d-range"), head = el("div"), out = el("span", "qb3d-muted"), s = el("input");
      s.type = "range"; s.min = min; s.max = max; s.step = step; s.value = value;
      out.textContent = Number(s.value).toFixed(2);
      s.oninput = function () { out.textContent = Number(s.value).toFixed(2); onInput(Number(s.value)); };
      s.onchange = function () { q3Commit(false); };
      head.appendChild(el("span", "qb3d-muted", label)); head.appendChild(out);
      box.appendChild(head); box.appendChild(s); lg.appendChild(box);
    }
    function color(label, value, onInput) {
      var c = el("input"); c.type = "color"; c.value = value;
      c.oninput = function () { onInput(c.value); };
      c.onchange = function () { q3Commit(false); };
      row(lg, label, c);
    }
    if (u.qkind === "ui") {
      slider("Brightness", u.qbright != null ? u.qbright : 1, .1, 1, .05, function (v) { u.qbright = v; });
      slider("Opacity", u.qalpha != null ? u.qalpha : 1, .1, 1, .05, function (v) { u.qalpha = v; });
    } else slider("Env. intensity", u.qenv != null ? u.qenv : 1, 0, 4, .05, function (v) { q3ClearBelow(o, "qenv"); u.qenv = v; q3ApplyEnv(o); q3.envRoomApplied = null; });
    if (u.qkind !== "ui" && u.qkind !== "hotspot") {
      color("Tint", lt.tint || "#ffffff", function (v) { lset("tint", v); });
      color("Glow color", lt.glow || "#ffffff", function (v) { lset("glow", v); });
      slider("Glow strength", lt.glowI || 0, 0, 5, .05, function (v) { lset("glowI", v); });
      slider("Roughness", lt.rough != null ? lt.rough : .6, 0, 1, .01, function (v) { lset("rough", v); });
      slider("Metalness", lt.metal != null ? lt.metal : 0, 0, 1, .01, function (v) { lset("metal", v); });
      slider("Opacity", lt.opacity != null ? lt.opacity : 1, 0, 1, .01, function (v) { lset("opacity", v); });
    }
    color("Lamp color", lt.lamp || "#fff2cc", function (v) { lset("lamp", v); });
    slider("Lamp power (0 = off)", lt.lampI || 0, 0, 30, .1, function (v) { lset("lampI", v); });
    slider("Lamp range (m)", lt.lampR || 5, .5, 30, .5, function (v) { lset("lampR", v); });
    slider("Lamp height (m)", lt.lampY || 0, -3, 3, .05, function (v) { lset("lampY", v); });
    var lr = el("button", null, "Reset lighting"); lr.type = "button";
    lr.onclick = function () { q3ClearBelow(o, "qlight"); q3ClearBelow(o, "qenv"); delete u.qlight; delete u.qenv; delete u.qbright; delete u.qalpha; q3ApplyLight(o); q3ApplyEnv(o); q3Commit(false); q3BuildInspector(); };
    lg.appendChild(lr);
    lg.appendChild(el("div", "qb3d-muted qb3d-hint", "Applies to this object and its children."));

    var dkg = group("In the Dark"), dsel = el("select");
    [["", "Follow room light"], ["always", "Always visible (keeps its look)"], ["hide", "Hide when dark"], ["only", "Show only when dark"]].forEach(function (m) { var op = el("option", null, m[1]); op.value = m[0]; dsel.appendChild(op); });
    dsel.value = u.qdark || "";
    dsel.onchange = function () { if (dsel.value) u.qdark = dsel.value; else delete u.qdark; q3SyncDark(o); if (u.qdark) q3ApplyLight(o); q3Commit(false); };
    row(dkg, "Lights off", dsel);
    dkg.appendChild(el("div", "qb3d-muted qb3d-hint", "Dark = Room Lighting brightness below \u201CDark below\u201D (including when the Core control is off). UI parts follow it too (set Always visible to keep them readable); hotspots are never lit. Hidden objects cannot be clicked. Use Preview dark in Room Lighting to check."));
    if (u.qkind !== "ui" && u.qkind !== "hotspot") {
      var sg = group("Light"), sp = u.qspot;
      var son = el("input"); son.type = "checkbox"; son.checked = !!sp;
      son.onchange = function () { if (son.checked) u.qspot = q3SpotDefaults(); else delete u.qspot; q3SyncSpot(o); q3Commit(false); q3BuildInspector(); };
      row(sg, "Enable", son);
      if (sp) {
        var lgIn = el("input"); lgIn.type = "text"; lgIn.placeholder = "e.g. Stage"; lgIn.value = sp.grp || ""; lgIn.setAttribute("list", "qb3d-lgroups");
        var lgDl = el("datalist"); lgDl.id = "qb3d-lgroups";
        q3LightGroups().forEach(function (n) { var op = el("option"); op.value = n; lgDl.appendChild(op); });
        lgIn.onchange = function () { sp.grp = lgIn.value.trim(); if (!sp.grp) delete sp.grp; q3Commit(false); };
        row(sg, "Group", lgIn); sg.appendChild(lgDl);
        [["Lit", "on", "checkbox"], ["Cast shadow", "shadow", "checkbox"], ["Color", "color", "color"], ["Power", "power", "range", 0, 300, 5],
         ["Beam angle", "angle", "range", 5, 80, 1], ["Soft edge", "penumbra", "range", 0, 1, .05], ["Range (m)", "range", "range", 1, 30, .5],
         ["Tilt", "tilt", "range", -90, 90, 1], ["Pan", "pan", "range", -180, 180, 1]].filter(function (d) {
          if (sp.type === "all") return /^(on|color|power)$/.test(d[1]);
          return sp.type !== "point" || /^(on|color|power|range)$/.test(d[1]);
        }).forEach(function (d) {
          var i = el("input"), key = d[1], type = d[2]; i.type = type;
          if (type === "range") { i.min = d[3]; i.max = d[4]; i.step = d[5]; }
          if (key === "power" && sp.type === "all") { i.max = 5; i.step = .1; }
          if (type === "checkbox") i.checked = !!sp[key]; else i.value = sp[key];
          i.oninput = function () { sp[key] = type === "checkbox" ? i.checked : type === "range" ? Number(i.value) : i.value; q3SyncSpot(o); };
          i.onchange = function () { i.oninput(); q3Commit(false); };
          row(sg, d[0], i);
        });
        sg.appendChild(el("div", "qb3d-muted qb3d-hint", "Assign a Q-SYS Control to this object: a toggle switches the light, a fader dims it."));
      }
      if (u.qsw) {
        // "-" = a switch with no target yet. An empty string would make the object a plain object and the panel would vanish.
        var wg = group("Light Switch"), tokens = String(u.qsw).split(",").filter(function (t) { return t && t !== "-"; }), allOn = tokens.indexOf("*") >= 0;
        var wlist = el("div"); wlist.style.cssText = "max-height:240px;overflow:auto;padding:2px 0";
        function wbox(label, tok, count) {
          var lb = el("label", "qb3d-chk"), cb = el("input"), tx = el("span", null, label + (count != null ? " (" + count + ")" : ""));
          cb.type = "checkbox"; cb.checked = tokens.indexOf(tok) >= 0 || (allOn && tok !== "*"); cb.disabled = allOn && tok !== "*";
          cb.onchange = function () {
            var i = tokens.indexOf(tok);
            if (tok === "*") tokens = cb.checked ? ["*"] : [];
            else if (cb.checked && i < 0) tokens.push(tok); else if (!cb.checked && i >= 0) tokens.splice(i, 1);
            u.qsw = tokens.length ? tokens.join(",") : "-";
            q3Commit(tok !== "*");   // only the All switch changes which boxes are enabled, so only it rebuilds the panel (keeps the list scroll)
          };
          lb.appendChild(cb); lb.appendChild(tx); wlist.appendChild(lb);
        }
        function inside(g) { return q3Lights().filter(function (l) { return q3IsDescendant(l, g); }).length; }
        wbox("All lights", "*", q3Lights().length);
        q3LightGroups().forEach(function (n) { wbox("Light group: " + n, "@" + n, q3Lights().filter(function (l) { return l.userData.qspot.grp === n; }).length); });
        var folders = [];
        q3Lights().forEach(function (l) { for (var p = l.parent; p && p !== q3.world; p = p.parent) if (p !== o && p.userData && p.userData.qid && folders.indexOf(p) < 0) folders.push(p); });
        folders.forEach(function (g) { wbox("Group: " + (g.name || "Group"), g.userData.qid, inside(g)); });
        q3Lights().forEach(function (l) { wbox("Light: " + (l.name || "(unnamed)") + (l.userData.qspot.type === "all" ? " (ambient)" : ""), l.userData.qid); });
        if (!q3Lights().length) wlist.appendChild(el("div", "qb3d-muted qb3d-hint", "No lights in the scene yet. Add one from + Add > LIGHTS."));
        var tn = q3SwitchLights(o).length;
        wg.appendChild(el("div", "qb3d-muted", tokens.length ? "Controls " + tn + " light" + (tn === 1 ? "" : "s") + " now" : "No target selected: this switch does nothing yet"));
        wg.appendChild(el("div", "qb3d-muted qb3d-hint", "In Run mode a click turns these lights on, or off if any is on. The first state follows Start > Lights. This is a browser-side switch: to operate the Core, bind the light itself to a Q-SYS control."));
        wg.appendChild(wlist);
        wg.appendChild(el("div", "qb3d-muted qb3d-hint", "Tick the lights, light groups or Groups this switch turns on and off together. All lights also covers lights you add later. Name a light's Group in its Light settings, or select objects and press Ctrl+G. Works in Run Test; to operate the Core, assign the same toggle Control to this switch and to the lights."));
      }
      var tg = group("Texture"), tm = u.qmat;
      var file = el("input"); file.type = "file"; file.accept = "image/jpeg,image/png,image/webp";
      file.onchange = function () {
        var f = file.files[0], ext = f && { "image/jpeg": "jpg", "image/png": "png", "image/webp": "webp" }[f.type];
        if (!f) return;
        if (!ext || f.size > 4 * 1048576) { q3Status("Use JPG, PNG or WebP up to 4 MB.", true); return; }
        q3Status("Uploading texture...");
        uploadAsset(f, f.type, ext).then(function (url) {
          q3ClearBelow(o, "qmat"); u.qmat = { map: url.replace(/^\//, ""), repeat: (u.qmat && u.qmat.repeat) || [1, 1] };
          q3ApplyLight(o); q3Commit(false); q3BuildInspector(); q3Status("Texture applied");
        }).catch(function (e) { q3Status("Upload failed: " + e.message, true); });
      };
      row(tg, "Image", file);
      // Imported OBJ materials can be assigned after import. Select the MTL and its image maps together.
      if (o.userData && o.userData.qid && /^a\d+:/.test(o.userData.qid)) {
        var mtlPick = el("button", null, "Apply MTL file…"); mtlPick.type = "button";
        mtlPick.onclick = function () {
          var fi = el("input"); fi.type = "file"; fi.multiple = true; fi.accept = ".mtl,image/png,image/jpeg,image/webp,.png,.jpg,.jpeg,.webp";
          fi.onchange = function () {
            var fs = Array.prototype.slice.call(fi.files || []), mf = fs.filter(function (f) { return /\.mtl$/i.test(f.name); })[0];
            if (!mf) { q3Status("Select an .mtl file and its PNG/JPG texture images together.", true); return; }
            q3Status("Applying " + mf.name + "…");
            var urls = [], byName = {};
            function normPath(v) { return String(v || "").replace(/\\/g, "/").replace(/^\.\//, "").toLowerCase(); }
            fs.forEach(function (f) { if (f === mf) return; var u0 = URL.createObjectURL(f); urls.push(u0); byName[normPath(f.webkitRelativePath || f.name)] = u0; byName[normPath(f.name)] = u0; byName[normPath(f.name).split("/").pop()] = u0; });
            Promise.all([qb3dLoadModules(), import("three/addons/loaders/MTLLoader.js"), import("three/addons/exporters/GLTFExporter.js")]).then(function (loaded) {
              var mods = loaded[0], MTL = loaded[1].MTLLoader, exporter = loaded[2], T = mods.THREE, mgr = new T.LoadingManager();
              mgr.setURLModifier(function (url) { var k = normPath(url), b = k.split("/").pop(); return byName[k] || byName[b] || url; });
              var matLib;
              return mf.text().then(function (src) {
                matLib = new MTL(mgr).setMaterialOptions({ side: T.DoubleSide }).parse(q3SanitizeMtlAlphaMaps(src), ""); matLib.preload();
                return new Promise(function (resolve) { mgr.onLoad = resolve; setTimeout(resolve, 1500); }).then(function () {
                  var applied = 0;
                  o.traverse(function (mesh) {
                    if (!mesh.isMesh) return;
                    var oldList = Array.isArray(mesh.material) ? mesh.material : [mesh.material];
                    var next = oldList.map(function (oldMat) {
                      if (!oldMat) return oldMat;
                      var replacement = matLib.materials[oldMat.name];
                      if (!replacement) return oldMat;
                      applied++; return replacement;
                    });
                    mesh.material = Array.isArray(mesh.material) ? next : next[0];
                  });
                  q3FixMaterials(o, T, true);
                  if (!applied) q3Status("No material names in the MTL matched this model. Check the OBJ usemtl names.", true);
                  else q3Status(applied + " material slot(s) updated. Save the project to keep the changes.");
                  var assetId = o.userData.qid.split(":")[0], assetRoot = q3.objs[assetId + ":0"] || o;
                  return q3Export(exporter, assetRoot).then(function (glb) {
                    if (q3.assets[assetId]) q3.assets[assetId].buf = glb;
                    q3Commit(false); q3BuildInspector();
                  });
                });
              });
            }).catch(function (err) { q3Status("MTL apply failed: " + err.message, true); }).then(function () { urls.forEach(URL.revokeObjectURL); });
          };
          fi.click();
        };
        tg.appendChild(mtlPick);
        tg.appendChild(el("div", "qb3d-muted qb3d-hint", "After import, apply the .mtl together with every referenced PNG/JPG. The image field above can also replace the texture directly."));
      }
      if (tm) {
        [["Repeat X", 0], ["Repeat Y", 1]].forEach(function (d) {
          var i = el("input"); i.type = "number"; i.min = .1; i.max = 100; i.step = .5; i.value = tm.repeat[d[1]];
          i.onchange = function () { tm.repeat[d[1]] = Math.max(.1, Math.min(100, Number(i.value) || 1)); q3ApplyLight(o); q3Commit(false); };
          row(tg, d[0], i);
        });
        var tc = el("button", null, "Remove texture"); tc.type = "button";
        tc.onclick = function () { delete u.qmat; q3ApplyLight(o); q3Commit(false); q3BuildInspector(); };
        tg.appendChild(tc);
      }
    }

    var meta = group("Object Info");
    function info(l, v) { row(meta, l, el("div", "qb3d-prop-value", v)); }
    info("Children", String(q3Children(o).length)); info("Meshes", String(q3Count(o)));
    if (o.isMesh) {
      info("Geometry", o.geometry ? o.geometry.type : "—");
      var mats = Array.isArray(o.material) ? o.material : [o.material];
      info("Material", mats.map(function (m) { return m && m.name ? m.name : (m ? m.type : "—"); }).join(", "));
    }
    var act = group("Actions"), fr = el("button", null, "Frame"), del = el("button", null, "Delete");
    var dup = el("button", null, "Duplicate"), drp = el("button", null, "Drop to Floor"), rst = el("button", null, "Reset Transform");
    fr.type = "button"; del.type = "button"; dup.type = "button"; drp.type = "button"; rst.type = "button";
    dup.title = "Duplicate with its children (Ctrl+D)"; drp.title = "Move the object down until its lowest point touches the floor (y = 0)"; rst.title = "Position 0, Rotation 0, Scale 1";
    fr.onclick = function () { q3Frame(o); };
    dup.onclick = q3Duplicate; drp.onclick = q3DropToFloor; rst.onclick = function () { q3ResetTransform(o); };
    del.onclick = q3DeleteSel; del.disabled = o === q3.world; dup.disabled = o === q3.world; drp.disabled = o === q3.world;
    act.appendChild(fr); act.appendChild(dup); act.appendChild(drp); act.appendChild(rst); act.appendChild(del);
  }

  function q3Refresh(soft) {
    if (!soft) { q3ApplyEnv(); q3ApplyLight(); }
    var n = 0, m = 0;
    q3.hs = [];
    Object.keys(q3.objs).forEach(function (id) {
      var o = q3.objs[id];
      if (!q3Attached(o)) return;
      n++; if (o.isMesh) m++;
      if (o.userData.qkind === "hotspot") q3.hs.push(o);
    });
    q3.outlineDirty = true;
    q3BuildTree();
    if (soft) q3SyncFields(); else q3BuildInspector();
    q3.ui.undo.disabled = q3.hi <= 0; q3.ui.redo.disabled = q3.hi >= q3.h.length - 1;
    q3.ui.stats.textContent = n + " objects · " + m + " meshes · " + q3.hs.length + " hotspots";
    q3.ui.empty.style.display = q3HasContent() ? "none" : "flex";
    if (q3.ui.lockBtn) q3.ui.lockBtn.classList.toggle("on", !!(q3.sel && q3IsLocked(q3.sel)));
  }

  function q3PreviewFx(o) {
    if (o.userData.qfx && o.userData.qfx.type === "none") { q3Status("Click effect is None."); return; }
    var T = q3.T, box = new T.Box3().setFromObject(o);
    q3PlayEffect(o, box.isEmpty() ? null : box.getCenter(new T.Vector3()), q3FxType(o) === "none" ? "glow" : undefined);
  }
  function q3ModBlur() { q3SetPanKey(false); q3ModSync(null); }
  function q3KeyUp(e) {
    if (!q3) return;
    if (q3.walk && q3.walk.keys) delete q3.walk.keys[e.code];
    if (e.code === "Space" || e.key === " ") {
      if (q3.panKey) e.preventDefault();   // a focused button must not be clicked by the release of Space
      q3SetPanKey(false);
    }
    q3ModSync(e);
  }

  // ---------- search (Ctrl+F) ----------
  // Problems of one object, as short messages
  function q3Problems(o) {
    var u = o.userData, d = u.qdisplay, out = [];
    if (d && d.src && u.qmediaErr === d.src) out.push("Could not load media: " + d.src);
    if (u.qmat && u.qmat.map && q3.texFail && q3.texFail[u.qmat.map]) out.push("Texture file not found: " + u.qmat.map);
    if (u.qmacro && u.qmacro !== Q3_HOME_ID && !q3MacroById(u.qmacro)) out.push("Deleted macro: " + u.qmacro);
    if (u.qsw && !q3SwitchLights(o).length) out.push("Switch has no lights");
    return out;
  }
  function q3FindRows(filter, text) {
    var words = text.toLowerCase().split(/\s+/).filter(Boolean), rows = [];
    function add(title, info, run) {
      var hay = (title + " " + info).toLowerCase();
      if (words.every(function (w) { return hay.indexOf(w) >= 0; })) rows.push({ title: title, info: info, run: run });
    }
    Object.keys(q3.objs).forEach(function (id) {
      var o = q3.objs[id], u = o.userData;
      if (o === q3.world || !q3Attached(o)) return;
      var err = q3Problems(o), mc = u.qmacro ? q3MacroById(u.qmacro) : null;
      var light = !!(u.qsw || (u.qspot && u.qspot.power > 0));
      if ((filter === "error" && !err.length) || (filter === "macro" && !u.qmacro) || (filter === "light" && !light)) return;
      var info = [u.qsw ? "switch" : u.qspot ? "light" : u.qdisplay ? u.qdisplay.type : u.qkind || "model"];
      if (u.qdisplay && u.qdisplay.label) info.push(u.qdisplay.label);
      if (u.qbind && u.qbind.comp) info.push(u.qbind.comp + " / " + u.qbind.ctl);
      if (u.qmacro) info.push("macro: " + (mc ? mc.name : u.qmacro));
      add(o.name || id, info.concat(err).join(" | "), function () {
        q3Select(o, true);
        if (q3.run) q3Status((o.name || id) + " (exit Run Test to edit it)");
      });
    });
    if (filter === "" || filter === "macro") q3.macros.forEach(function (m) {
      add(m.name || m.id, "macro definition", function () { q3.macroSel = m.id; q3MacroPanel(true); q3MacroRender(); });
    });
    return rows;
  }
  function q3FindClose() {
    if (q3 && q3.findBox) { q3.findBox.remove(); q3.findBox = null; }
  }
  function q3FindOpen() {
    if (q3.findBox) { q3.findBox.querySelector("input").focus(); return; }
    var box = el("div"), inp = el("input", "qb3d-find-in"), bar = el("div"), list = el("div"), filter = "";
    box.style.cssText = "position:absolute;left:50%;top:60px;transform:translateX(-50%);width:min(480px,92%);z-index:50;background:#111c26;border:1px solid #304454;border-radius:8px;padding:8px;box-shadow:0 8px 24px #0008;color:#dce8f0";
    inp.type = "text"; inp.placeholder = "Search name, type, control, macro (Esc: close)";
    inp.style.cssText = "width:100%;padding:6px 8px;background:#1a2631;color:inherit;border:1px solid #304454;border-radius:5px";
    bar.style.cssText = "display:flex;gap:4px;margin:6px 0";
    list.style.cssText = "max-height:45vh;overflow:auto";
    function render() {
      var rows = q3FindRows(filter, inp.value);
      list.textContent = "";
      if (!rows.length) list.appendChild(el("div", "qb3d-muted", "No match"));
      rows.slice(0, 200).forEach(function (r) {
        var b = el("button"); b.type = "button";
        b.style.cssText = "display:block;width:100%;text-align:left;margin-bottom:2px;overflow-wrap:anywhere";
        b.appendChild(el("div", null, r.title)); b.appendChild(el("div", "qb3d-muted", r.info));
        b.onclick = r.run; list.appendChild(b);
      });
    }
    [["", "All"], ["error", "Errors"], ["macro", "Macros"], ["light", "Lights"]].forEach(function (f) {
      var b = el("button", null, f[1]); b.type = "button";
      b.onclick = function () {
        filter = f[0];
        Array.prototype.forEach.call(bar.children, function (c) { c.style.borderColor = c === b ? "#43c5ff" : ""; });
        render();
      };
      if (!f[0]) b.style.borderColor = "#43c5ff";
      bar.appendChild(b);
    });
    var x = el("button", null, "Close"); x.type = "button"; x.style.marginLeft = "auto"; x.onclick = q3FindClose; bar.appendChild(x);
    inp.oninput = render;
    box.appendChild(inp); box.appendChild(bar); box.appendChild(list);
    q3.root.appendChild(box); q3.findBox = box;
    render(); inp.focus();
  }

  // ---------- keyboard ----------
  function q3Key(e) {
    if (!q3) return;
    var me = q3;
    e.stopPropagation();   // keep the 2D Builder shortcuts (Ctrl+S, Esc, Delete, Ctrl+Z ...) from firing under this overlay
    q3ModSync(e);
    if (e.isComposing) return;
    var t = e.target, tg = t && t.tagName, typing = tg === "INPUT" || tg === "TEXTAREA" || tg === "SELECT" || (t && t.isContentEditable);
    if (me.ctx && (e.key === "Enter" || e.key === "Escape")) {   // right-click menu / dialog
      e.preventDefault();
      if (e.key === "Enter" && me.ctx._apply && me.ctx.contains(t)) me.ctx._apply(); else q3CtxClose();
      return;
    }
    if (me.walk && !typing) {
      if (e.code === "Escape") { e.preventDefault(); q3WalkStop(true); return; }
      if (/^(Key[WASD]|Arrow(Up|Down|Left|Right)|ShiftLeft|ShiftRight)$/.test(e.code)) { me.walk.keys[e.code] = true; e.preventDefault(); return; }
    }
    var mod = e.ctrlKey || e.metaKey, k = (e.key || "").toLowerCase();
    if (tg === "INPUT" && t.classList.contains("qb3d-find-in") && (e.key === "Enter" || e.key === "Escape")) {
      e.preventDefault();
      if (e.key === "Escape") q3FindClose();
      else { var hit = t.parentNode.lastChild.querySelector("button"); if (hit) hit.click(); }
      return;
    }
    if (mod && k === "f" && !me.root.classList.contains("qb3d-runonly")) { e.preventDefault(); if (me.ready) q3FindOpen(); return; }
    if (tg === "INPUT" && (e.key === "Enter" || e.key === "Escape")) {
      if (e.key === "Escape" && (t.classList.contains("qb3d-rename") || t.classList.contains("qb3d-runin"))) t.dataset.cancel = "1";
      t.blur(); e.preventDefault(); return;
    }
    if (mod && k === "s") { e.preventDefault(); q3SaveFile(); return; }
    if (typing) return;
    if (q3.draw && (e.key === "Escape" || e.key === "Enter")) { e.preventDefault(); q3DrawStop(); return; }
    if (e.key === "Escape" && (q3.measure || q3.measureGrp)) { e.preventDefault(); q3.measure = null; q3MeasureClear(); q3Status("Measure cleared"); return; }
    if ((e.code === "Space" || e.key === " ") && !mod && !e.altKey && !q3.overPane) {   // Space + drag moves the view, also in Run Test
      e.preventDefault();   // no page scroll, no click on a focused button
      if (tg === "BUTTON" && t.blur) t.blur();
      if (!e.repeat) q3SetPanKey(true);
      q3ModSync(e);
      return;
    }
    if (!q3.ready) return;
    if (q3.run) { if (e.key === "Escape") q3SetRun(false); return; }   // no editing shortcuts while running
    if (mod && k === "z") { e.preventDefault(); q3Step(e.shiftKey ? 1 : -1); return; }
    if (mod && k === "y") { e.preventDefault(); q3Step(1); return; }
    if (mod && k === "d") { e.preventDefault(); q3Duplicate(); return; }
    if (mod && (k === "c" || k === "x" || k === "v") && !e.shiftKey) {   // a text selection in a panel keeps the normal browser copy
      if (k !== "v" && window.getSelection && String(window.getSelection()).length) return;
      e.preventDefault(); if (k === "v") q3ClipPaste(); else q3ClipCopy(k === "x"); return;
    }
    if (mod && k === "a") { e.preventDefault(); q3SelectAll(); return; }
    if (mod && k === "g") { e.preventDefault(); if (e.shiftKey) q3Ungroup(); else q3GroupSelected(); return; }
    if (mod || e.altKey) return;
    if (k === "q") q3SetTool("select");
    else if (k === "m" || k === "w") q3SetTool("translate");   // M = Move (W kept as the familiar alias)
    else if (k === "r" || k === "e") q3SetTool("rotate");      // R = Rotate (E kept as an alias)
    else if (k === "s") q3SetTool("scale");                    // S = Scale (Ctrl+S still saves)
    else if (k === "f") q3Frame(q3.sel);
    else if (k === "l") q3ToggleLockSel();
    else if (k === "t" && q3.tplPlace) q3TplRotate();
    else if (k === "g") q3SetWallSnap(!q3.wallSnap);
    else if (k === "1") q3View("front");
    else if (k === "2") q3View("right");
    else if (k === "3") q3View("top");
    else if (k === "4") q3View("iso");
    else if (e.key === "Delete" || e.key === "Backspace") { e.preventDefault(); q3DeleteSel(); }
    else if (e.key === "Escape") { if (q3.tplPlace) q3StopPlaceTpl(false); else if (q3.place) q3SetPlace(false); else q3Select(null, false); }
  }

  // ---------- open / close ----------
  function open3DEditor(runOnly) {
    if (q3) return;
    qb3dCss();
    var me = q3 = { seq: 1, objs: {}, assets: {}, collapsed: {}, h: [], hi: 0, tool: "select", cutaway: true, plan2d: false, draw: null, move: null, space: "world", snap: false, place: false,
      ready: false, ui: { toolBtns: {} }, fields: {}, hs: [], saveT: 0, sel: null, multi: [], outlines: [], outline: null, raf: 0, held: null, pd: null, dragObj: null,
      run: false, fx: [], liveNodes: {}, livePending: {}, liveT: 0, gesture: null, helpers: [], lastMove: 0, gridOn: true, scaleLock: false,
      clips: {}, mixers: {}, posed: {}, animLast: 0, gridStep: .5, theme: "", flick: null, startCam: null, flickMove: [], flickHome: {}, macros: [], macroSel: null, macroPlay: null, macroVis: [], camTween: null };
    var root3 = el("div", "qb3d"), ui = me.ui;
    if (runOnly) root3.classList.add("qb3d-runonly", "qb3d-loading-run");
    me.root = root3;

    // top bar
    var top = el("div", "qb3d-top");
    // left group (always visible), middle (tools, may wrap), right group (always visible)
    var gL = el("div", "qb-grp"), gM = el("div", "qb3d-mid"), gR = el("div", "qb-grp qb3d-r"), tgt = gR;
    var EDIT_ONLY = /^(New|Open|Export|Export ZIP|Import ZIP|Import 3D file|Load from Core|Publish to Core)$/;
    function tbtn(label, fn, title) {
      var b = el("button", null); b.type = "button"; if (title) b.title = title; b.onclick = fn;
      if (QB_ICON[label]) qbFace(b, QB_ICON[label], label); else b.textContent = label;
      if (EDIT_ONLY.test(label)) b.classList.add("qb3d-edit-only");
      tgt.appendChild(b); return b;
    }
    gL.appendChild(el("span", "qb3d-brand", "UI Builder"));
    gL.appendChild(el("span", "qb3d-tag qb-tag", "3D Canvas"));
    gL.appendChild(qbDefaultRun(q3Status));
    top.appendChild(gL); top.appendChild(gM); top.appendChild(gR);
    var glbIn = el("input", "qb3d-file"); glbIn.type = "file"; glbIn.multiple = true; glbIn.accept = ".glb,.gltf,.obj,.fbx,.blueprint3d,.mtl,.bin,image/*,model/gltf-binary"; top.appendChild(glbIn);
        var prjIn = el("input", "qb3d-file"); prjIn.type = "file"; prjIn.accept = ".json,.qb3d,application/json"; top.appendChild(prjIn);
    var zipIn3 = el("input", "qb3d-file"); zipIn3.type = "file"; zipIn3.accept = ".zip,application/zip"; top.appendChild(zipIn3);
    zipIn3.onchange = function () { var f = zipIn3.files && zipIn3.files[0]; zipIn3.value = ""; qbpImport(f, qbpSay3d); };
    tgt = gR;
    tbtn("New", function () {
      if (!me.ready) return;
      if (q3HasContent() && !confirm("Discard the current 3D scene? (Save it first if you need it.)")) return;
      q3Clear(); q3HistReset(); q3Select(null, false); q3Autosave(); q3Status("New scene");
    }, "Start an empty 3D project");
    tgt = gM;
    tbtn("Open", function () { if (me.ready) prjIn.click(); }, "Open a 3D project file (.qb3d.json)");
    tbtn("Export", q3SaveFile, "Download the 3D project as a file (Ctrl+S). Also autosaved in this browser.");
    tbtn("Load from Core", function () { if (me.ready) q3LoadFromCore(); }, "Replace the editor scene with the one stored on the Core");
    tbtn("Export ZIP", function () { if (me.ready) qbpExport(qbpSay3d, qbpScene3dOverride(), "3D"); }, "Download the whole project as a ZIP: the scene open in this editor (with its models) plus the 2D layout, settings and assets stored on the Core. No Publish needed.");
    tbtn("Import ZIP", function () { zipIn3.click(); }, "Replace the whole project on the Core with a project ZIP");
    tgt.appendChild(el("span", "qb3d-sep qb3d-edit-only"));
    tbtn("Import 3D file", function () { if (me.ready) glbIn.click(); }, "Add a 3D file to the scene: .glb .gltf .obj .fbx .blueprint3d. For .obj / .gltf, the .mtl / .bin and texture images can be selected together; an .obj asks for them.");
    tbtn("Frame All", function () { if (me.ready) q3Frame(null); }, "Fit the camera to the scene");
    ui.runBtn = tbtn("Run Test", function () { if (me.ready) q3SetRun(!me.run); }, "Try the scene here in the editor before publishing: clicks play effects and send the bound controls to the connected Core for real. The real runtime (Run Mode) is the published scene on the operating page");
    ui.runBtn.className += " qb3d-run-toggle";
    Array.prototype.forEach.call(gM.querySelectorAll("select"), function (c) { c.classList.add("qb3d-edit-only"); });
    ui.status = el("span", "qb3d-status", "Loading…"); gM.appendChild(ui.status);
    tgt = gR;
    if (!me.runOnly) gR.appendChild(qbModeBar("edit3d"));
    tbtn("Publish to Core", function () { if (me.ready) q3PublishScene(); }, "Store this 3D scene on the Core so the operating page (IP:port) can show it in Run Mode (the real runtime)").classList.add("qb3d-edit-only");
    tbtn("Close", function () { qbGo(qbPreferredRun("run3d"), true); }, "Close the editor and return to the operating view").className += " qb3d-close";
    root3.appendChild(top);
    glbIn.onchange = function () { var fs = Array.prototype.slice.call(glbIn.files || []); glbIn.value = ""; if (fs.length) q3ImportAny(fs); };
    prjIn.onchange = function () {
      var f = prjIn.files && prjIn.files[0]; prjIn.value = "";
      if (f) q3OpenProjectFile(f);
    };

    // body
    var body = el("div", "qb3d-body");
    var left = el("aside", "qb3d-side qb3d-left"); left.appendChild(el("div", "qb3d-panel-title", "Scene Tree"));
    ui.tree = el("div", "qb3d-tree"); left.appendChild(ui.tree);
    // Not <main>: the host page styles main globally
    var viewport = el("div", "qb3d-viewport"), canvas = el("div", "qb3d-canvas"); ui.viewport = viewport; viewport.appendChild(canvas);
    ui.empty = el("div", "qb3d-empty");
    ui.empty.innerHTML = '<div class="qb3d-empty-inner"><div class="qb3d-empty-icon">⬡</div><strong>Import a 3D model or add objects</strong><small>Import 3D file, drop a .glb / .obj / .fbx here, or use + Add.<br>Orbit: drag · Zoom: wheel · Select: click</small></div>';
    viewport.appendChild(ui.empty);
    ui.tip = el("div", "qb3d-tip"); viewport.appendChild(ui.tip);
    var drop = el("div", "qb3d-drop", "Drop a .glb model or a 3D project file"); viewport.appendChild(drop);

    // floating tools
    var tools = el("div", "qb3d-tools"); viewport.appendChild(tools);
    var seg = el("div", "qb3d-seg");
    [["select", "Q", "Select (Q)"], ["translate", "Move", "Move (M)"], ["rotate", "Rotate", "Rotate (R)"], ["scale", "Scale", "Scale (S)"]].forEach(function (t) {
      var b = el("button", null, t[1]); b.type = "button"; b.title = t[2]; b.onclick = function () { q3SetTool(t[0]); };
      ui.toolBtns[t[0]] = b; seg.appendChild(b);
    });
    tools.appendChild(seg);
    function tool(label, fn, title) { var b = el("button", null, label); b.type = "button"; if (title) b.title = title; b.onclick = fn; tools.appendChild(b); return b; }
    ui.spaceBtn = tool("World", function () { q3SetSpace(me.space === "world"); }, "Gizmo space: World / Local");
    ui.snapBtn = tool("Snap", function () { q3SetSnap(!me.snap); }, "Snap: move by grid spacing / 15° / 0.1 scale");
    ui.magnetBtn = tool("Magnet", function () { me.magnet = !me.magnet; ui.magnetBtn.classList.toggle("on", me.magnet); }, "Magnet: moved objects snap to the faces of nearby objects (hold Alt to move freely)");
    me.magnet = true; ui.magnetBtn.classList.add("on");
    ui.planBtn = tool("2D", function () { if (me.ready) q3SetPlan(!me.plan2d); }, "Switch between the 2D floor plan and the 3D view");
    ui.drawBtn = tool("Draw Wall", q3DrawStart, "Draw walls corner by corner on the floor plan");
    var cutBtn = tool("Cutaway", function () { me.cutaway = !me.cutaway; cutBtn.classList.toggle("on", me.cutaway); }, "Hide the walls in front of the camera");
    cutBtn.classList.add("on");
    ui.walkBtn = tool("Walk", q3WalkStart, "Explore the room at eye level · WASD move · mouse look · Shift faster · Esc exit");
    var viewWrap = el("div", "qb3d-addwrap"), viewBtn = el("button", null, "View \u25BE"); viewBtn.type = "button"; viewBtn.title = "Snap the camera to a standard view"; viewWrap.appendChild(viewBtn);
    var vmenu = el("div", "qb3d-menu"); viewWrap.appendChild(vmenu);
    [["Front (1)", "front"], ["Right (2)", "right"], ["Top (3)", "top"], ["Iso (4)", "iso"], ["Back", "back"], ["Left", "left"]].forEach(function (a) {
      var b = el("button", null, a[0]); b.type = "button"; b.onclick = function () { vmenu.classList.remove("show"); q3View(a[1]); }; vmenu.appendChild(b);
    });
    viewBtn.onclick = function () { vmenu.classList.toggle("show"); };
    root3.addEventListener("pointerdown", function (ev) { if (me.ctx && !me.ctx.contains(ev.target) && (!me.renderer || ev.target !== me.renderer.domElement)) q3CtxClose(); }, true);
    root3.addEventListener("pointerdown", function (ev) {
      [[viewWrap, vmenu]].forEach(function (p) { if (p[1].classList.contains("show") && !p[0].contains(ev.target)) p[1].classList.remove("show"); });
    }, true);
    tools.appendChild(viewWrap);
    ui.gridBtn = tool("Grid", function () { q3SetGrid(!me.gridOn); }, "Show or hide the grid and axes"); ui.gridBtn.classList.add("on");
    ui.gridSel = el("select", "qb3d-gridstep"); ui.gridSel.title = "Grid spacing (floor grid and move snap)";
    Q3_GRID_STEPS.forEach(function (mm) { var op = el("option", null, mm + " mm"); op.value = String(mm); ui.gridSel.appendChild(op); });
    ui.gridSel.value = String(Math.round(me.gridStep * 1000));
    ui.gridSel.onchange = function () { q3SetGridStep(Number(ui.gridSel.value) / 1000); q3MacroSaved(); };
    tools.appendChild(ui.gridSel);
    tool("Screenshot", q3Screenshot, "Save the current view as a PNG image");
    ui.undo = tool("Undo", function () { q3Step(-1); }, "Undo (Ctrl+Z)");
    ui.redo = tool("Redo", function () { q3Step(1); }, "Redo (Ctrl+Shift+Z)");
    tool("Duplicate", q3Duplicate, "Duplicate the selected object (Ctrl+D)");
    tool("Delete", q3DeleteSel, "Delete the selected object (Delete)");
    ui.lockBtn = tool("Lock", function () { q3ToggleLock(); }, "Lock / unlock the selected object (L). Locked objects cannot be picked, moved or deleted.");
    me.wallSnap = true;
    ui.wallBtn = tool("Wall Snap", function () { q3SetWallSnap(!me.wallSnap); }, "Snap placed templates to walls (G)"); ui.wallBtn.classList.add("on");
    // + Add and Macros stand apart at the end of the bar and are drawn in accent colors
    var hero = el("div", "qb3d-hero"); tools.appendChild(hero);
    function heroBtn(label, cls, fn, title) { var b = el("button", cls, label); b.type = "button"; b.title = title; b.onclick = fn; hero.appendChild(b); return b; }
    ui.addBtn = heroBtn("+ Add", "qb3d-hero-add", function () { if (me.ready) q3AddPanel(); }, "Open the Add window: basic shapes, lights, 3D UI elements, rooms, furniture, AV and your own template library");
    ui.macroBtn = heroBtn("Macros", "qb3d-hero-macro", function () { if (me.ready) q3MacroPanel(); }, "Edit macros: timed steps (send, effect, camera, show / hide) with Simulate playback");

    ui.btnLayer = el("div", "qb3d-hsbtns"); viewport.appendChild(ui.btnLayer);   // hotspot screen buttons
    var hud = el("div", "qb3d-hud"); ui.hud = hud; q3HudSync();
    viewport.appendChild(hud);
    ui.modeTag = el("div", "qb3d-modetag"); viewport.appendChild(ui.modeTag);   // big label for Shift / Ctrl / Space modes

    var right = el("aside", "qb3d-side qb3d-right"); right.appendChild(el("div", "qb3d-panel-title", "Properties"));
    ui.insp = el("div", "qb3d-inspector"); right.appendChild(ui.insp);
    ui.insp.addEventListener("input", function () { if (q3 && q3.mirror) q3MirrorApply(); });   // live copy while typing or dragging a slider
    ui.insp.addEventListener("change", function () { if (q3 && q3.mirror && q3MirrorApply()) q3Commit(false); });
    body.appendChild(left); body.appendChild(viewport); body.appendChild(right); root3.appendChild(body);
    q3Splitter(body, left, "l"); q3Splitter(body, right, "r");
    [left, right].forEach(function (p) {
      p.addEventListener("pointerenter", function () { me.overPane = true; q3SetPanKey(false); q3ModSync(null); });
      p.addEventListener("pointerleave", function () { me.overPane = false; });
    });
    var bottom = el("div", "qb3d-bottom");
    bottom.innerHTML = "<strong>Phase 2</strong>&nbsp; · Objects &nbsp;·&nbsp; Move / Rotate / Scale &nbsp;·&nbsp; Hierarchy &nbsp;·&nbsp; Hotspots &nbsp;·&nbsp; Undo / Redo &nbsp;·&nbsp; Project Save &nbsp;·&nbsp; Click Effects &nbsp;·&nbsp; Run Test";
    ui.stats = el("span", "qb3d-stats"); bottom.appendChild(ui.stats); root3.appendChild(bottom);

    // datalists for the control picker
    var dlComp = el("datalist"); dlComp.id = "qb3d-dl-comp";
    real.forEach(function (c) { var op = el("option"); op.value = c.Name; dlComp.appendChild(op); });
    ui.dlCtl = el("datalist"); ui.dlCtl.id = "qb3d-dl-ctl";
    root3.appendChild(dlComp); root3.appendChild(ui.dlCtl);

    document.body.appendChild(root3);
    window.addEventListener("keydown", q3Key, true);
    window.addEventListener("keyup", q3KeyUp, true); window.addEventListener("blur", q3ModBlur);
    me.plockFn = function () { if (q3 === me && me.walk && document.pointerLockElement !== me.renderer.domElement) { me.walk.keys = {}; q3Status("Walk mode · click the 3D view to resume mouse look · WASD move · Esc exit"); } };
    document.addEventListener("pointerlockchange", me.plockFn);

    function q3OpenProjectFile(f) {
      if (!me.ready) return;
      if (q3HasContent() && !confirm("Replace the current 3D scene with this project?")) return;
      me.ready = false; q3Status("Opening " + f.name + "…");
      f.text().then(function (txt) { return q3LoadProject(JSON.parse(txt)); })
        .then(function () { q3Status(f.name + " opened"); q3Autosave(); })
        .catch(function (e) { q3Status("Open failed: " + e.message, true); q3Refresh(false); })
        .then(function () { if (q3 === me) me.ready = true; });
    }
    me.openFile = function (f) { if (/\.(glb|gltf|obj|fbx|blueprint3d)$/i.test(f.name)) q3ImportAny([f]); else q3OpenProjectFile(f); };

    qb3dLoadModules().then(function (mods) {
      if (q3 !== me) return;
      var T = mods.THREE;
      me.T = T; me.mods = mods; me.v3 = new T.Vector3(); me.ray = new T.Raycaster(); me.ptr = new T.Vector2();
      me.scene = new T.Scene(); me.scene.background = new T.Color(0x0c141b);
      me.world = new T.Group(); me.world.name = "Scene"; me.world.userData.qid = "root"; me.world.userData.qkind = "root";
      me.objs.root = me.world; me.scene.add(me.world);
      me.camera = new T.PerspectiveCamera(45, 1, .05, 10000); me.camera.position.set(5, 4, 6);
      me.renderer = new T.WebGLRenderer({ antialias: true, alpha: false, powerPreference: "high-performance" });
      me.renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2)); me.renderer.outputColorSpace = T.SRGBColorSpace;
      me.renderer.shadowMap.enabled = true; me.renderer.shadowMap.type = T.PCFSoftShadowMap;
      me.renderer.toneMapping = T.ACESFilmicToneMapping; me.renderer.toneMappingExposure = 1.0;
      canvas.appendChild(me.renderer.domElement);
      me.orbit = new mods.OrbitControls(me.camera, me.renderer.domElement); me.orbit.enableDamping = true; me.orbit.dampingFactor = .2; me.orbit.screenSpacePanning = true; me.orbit.panSpeed = 1; me.orbit.rotateSpeed = .8; me.orbit.zoomSpeed = 2.0; me.orbit.zoomToCursor = true;
      me.orbit.addEventListener("start", function () { me.camT0 = Date.now(); });
      me.orbit.addEventListener("end", function () { if (q3 === me && me.rec) q3RecordCamera(me.camT0 || Date.now()); });
      me.orbit.mouseButtons.MIDDLE = T.MOUSE.PAN;   // wheel press + drag pans; right drag pans by default
      me.tc = new mods.TransformControls(me.camera, me.renderer.domElement);
      me.scene.add(me.tc.getHelper());
      me.fxStop = q3FxStopAll;
      me.tc.addEventListener("dragging-changed", function (e) {
        me.orbit.enabled = !e.value; if (!e.value) q3Commit(true);
        me.gsnap = e.value && me.tool === "translate" && me.sel ? q3SnapBegin(me.sel, me.sel.getWorldPosition(new T.Vector3())) : null;
      });
      me.tc.addEventListener("objectChange", function () {
        if (me.gsnap && me.magnet && me.space !== "local" && me.sel && me.tc.axis) {   // Magnet also works on the Move handles
          var ax = String(me.tc.axis).toLowerCase().replace(/[^xyz]/g, ""), o = me.sel;
          if (ax) {
            var wp = o.getWorldPosition(new T.Vector3()), hit = q3SnapApply(me.gsnap, wp, ax);
            if (hit) { o.parent.updateWorldMatrix(true, false); o.position.copy(o.parent.worldToLocal(wp)); o.updateMatrix(); q3Status("Snapped to " + hit); }
          }
        }
        me.outlineDirty = true; q3SyncFields();
      });
      // Image-based lighting so PBR/metallic materials do not render dark
      try {
        var pmrem = new T.PMREMGenerator(me.renderer);
        me.scene.environment = pmrem.fromScene(new mods.RoomEnvironment(), 0.04).texture;
        me.scene.environmentIntensity = 0.6;   // IBL strength; lower if pre-graded models blow out
        pmrem.dispose();
      } catch (e) { /* keep plain lights */ }
      var hemi = new T.HemisphereLight(0xd8eaff, 0x28313a, 0.7); me.scene.add(hemi);
      var key = new T.DirectionalLight(0xffffff, 1.3); key.position.set(5, 9, 7); me.scene.add(key);
      var fill = new T.DirectionalLight(0x83cfff, .4); fill.position.set(-6, 3, -5); me.scene.add(fill);
      me.baseLights = [hemi, key, fill];
      me.baseLights.forEach(function (L) { L.userData.base = L.intensity; });
      // Grids follow the orbit target in 5 m steps (lines stay put, the floor never seems to end): 0.5 m cells for 40 m around, 5 m cells for 400 m
      var axes = new T.AxesHelper(1.2); axes.position.set(-.01, 0, -.01); me.scene.add(axes);
      me.helpers = [axes];
      q3BuildGrids();
      if (window.matchMedia) { me.mq = window.matchMedia("(prefers-color-scheme: light)"); me.mqFn = function () { if (q3 === me && !me.theme) q3ApplyTheme(); }; me.mq.addEventListener("change", me.mqFn); }

      function resize() {
        if (q3 !== me) return;
        var rect = viewport.getBoundingClientRect(), w = Math.max(1, Math.round(rect.width)), h = Math.max(1, Math.round(rect.height));
        me.camera.aspect = w / h; me.camera.updateProjectionMatrix();
        me.renderer.setSize(w, h, false);
        me.renderer.domElement.style.width = "100%"; me.renderer.domElement.style.height = "100%";
      }
      me.resize = resize; resize(); requestAnimationFrame(resize);
      if (window.ResizeObserver) { me.observer = new ResizeObserver(resize); me.observer.observe(viewport); }
      window.addEventListener("resize", resize);

      function animate() {
        if (q3 !== me) return;
        me.raf = requestAnimationFrame(animate);
        q3MacroTick(); q3TweenTick(); q3FlickTick(); q3LastCamTick(); q3AnimTick(); q3BtnSync(); q3UiSync(); q3LightTick(); q3CutTick(); q3WalkTick(); q3MicTick();
        if (me.grids) { var gm = me.gridStep, gx = Math.round(me.orbit.target.x / gm) * gm, gz = Math.round(me.orbit.target.z / gm) * gm; me.grids.forEach(function (g) { g.position.x = gx; g.position.z = gz; }); }
        if (!me.walk) me.orbit.update();
        me.hs.forEach(q3SyncHotspot);
        q3FxUpdate(); q3HoverUpdate(); q3LiveBreath();
        if (me.outlineDirty) { if (me.outline) me.outline.update(); (me.outlines || []).forEach(function (b) { b.update(); }); me.outlineDirty = false; }
        me.renderer.render(me.scene, me.camera);
      }
      animate();

      var dom = me.renderer.domElement;
      // Registered on the parent in the capture phase so they run before OrbitControls
      viewport.addEventListener("wheel", q3Wheel, { capture: true, passive: false });
      viewport.addEventListener("pointerdown", function (ev) {
        if (ev.target === dom && !me.walk && ev.pointerType === "mouse") q3SetPivot(q3CamHit(ev));   // orbit / pan speed follows what you point at
      }, true);
      // Wall drawing and direct drag come first so the camera stays still
      dom.addEventListener("pointerdown", function (ev) {
        if (me.walk) {
          var wasLocked = document.pointerLockElement === dom;
          if (!wasLocked && dom.requestPointerLock) { try { var lockResult = dom.requestPointerLock(); if (lockResult && lockResult.catch) lockResult.catch(function () {}); } catch (e) {} }
          // Double-click (or double-tap) walks toward the point under the pointer; with the mouse captured that is the screen center
          var wnow = performance.now(), wl = me.walkClick;
          if (ev.button === 0 && wl && wnow - wl.t < 400 && (wasLocked || Math.hypot(ev.clientX - wl.x, ev.clientY - wl.y) < 20)) { me.walkClick = null; q3WalkGoTo(ev, wasLocked); }
          else if (ev.button === 0) me.walkClick = { t: wnow, x: ev.clientX, y: ev.clientY };
          ev.preventDefault(); ev.stopImmediatePropagation(); return;
        }
        if (me.draw && !me.run && !me.panKey && ev.button === 0) q3DrawClick(ev);
        else if (me.draw && ev.button === 2) q3DrawStop();
        else if (me.tc.axis !== null && me.tool !== "select") return;
        else if (!q3OpenLockedAt(ev) && !q3MoveDown(ev)) return;
        me.pd = null; me.orbit.enabled = !!me.draw && ev.button !== 0;
        if (me.move) try { dom.setPointerCapture(ev.pointerId); } catch (e) {}
        ev.preventDefault(); ev.stopImmediatePropagation();
        if (!me.move) me.orbit.enabled = true;
      }, true);
      // Former modifier gestures (rotate / scale). q3ModMode() returns null now, so this handler never starts one.
      dom.addEventListener("pointerdown", function (ev) {
        if (me.run || me.place || me.tplPlace || me.panKey || ev.button !== 0 || !q3ModMode(ev)) return;
        if (me.tc.axis !== null && me.tool !== "select") return;   // a gizmo handle wins
        var target = me.sel;
        if (!target) { var pk = q3Pick(ev, false, true); if (pk) { target = q3PickTarget(pk, ev); q3Select(target, false); } }
        if (!target) { q3Status("Click an object first, then Shift + drag to rotate or Ctrl + drag to scale."); return; }
        if (q3IsLocked(target)) { q3LockedMsg(target); return; }
        me.gesture = { mode: q3ModMode(ev), obj: target, x: ev.clientX, y: ev.clientY };
        q3ModSync(ev);
        me.pd = null;
        try { dom.setPointerCapture(ev.pointerId); } catch (e) {}
        ev.preventDefault(); ev.stopImmediatePropagation();
      }, true);
      dom.addEventListener("pointerdown", function (ev) {
        if (!me.run || ev.button !== 0) return;
        var pk = q3Pick(ev, true, false), g = pk && pk.owner, gd = g && g.userData.qdisplay;
        if (!gd || (gd.type !== "peq" && gd.type !== "geq") || !g.userData.qgraph) return;
        var ge = q3GraphEvent(g, ev), cv = g.userData.qgraph;
        if (!ge || !cv.onpointerdown) return;
        cv.onpointerdown(ge);
        if (!cv._drag) return;   // no handle there: let the camera orbit
        me.graphDrag = g; me.pd = null; q3GraphPaint(g, true);
        try { dom.setPointerCapture(ev.pointerId); } catch (e) {}
        ev.preventDefault(); ev.stopImmediatePropagation();
      }, true);
      dom.addEventListener("pointerdown", function (ev) {
        if (!q3FlickDown(ev)) return;
        if (!me.flk.pending) me.pd = null;
        try { dom.setPointerCapture(ev.pointerId); } catch (e) {}
        ev.preventDefault(); ev.stopImmediatePropagation();   // the camera must not orbit
      }, true);
      dom.addEventListener("pointerdown", function (ev) {
        if (!me.run || ev.button !== 0) return;
        var rt = q3RunTarget(ev), o = rt && rt.bind, local = false;
        if (!o || !o.userData.qbind || o.userData.qbind.mode !== "rotary") {
          o = q3LocalDialAt(ev);   // not bound to a Q-SYS control: the fader / knob still slides on screen
          if (!o) return;
          local = true;
        }
        var d = o.userData.qdisplay || {};
        me.dial = { o: o, local: local, x: ev.clientX, y: ev.clientY, active: false, touch: ev.pointerType !== "mouse", v: isFinite(Number(d.value)) ? Number(d.value) : Number(d.min) || 0, next: null, busy: false };
        me.pd = null;
        try { dom.setPointerCapture(ev.pointerId); } catch (e) {}
        ev.preventDefault(); ev.stopImmediatePropagation();   // the camera must not orbit
      }, true);
      dom.addEventListener("pointerdown", function (ev) {
        if (me.panKey && ev.button === 0) me.ui.viewport.classList.add("panning");
        me.pd = { x: ev.clientX, y: ev.clientY, gizmo: me.tc.axis !== null && me.tool !== "select" && !me.run && !me.place };
        if (me.run && ev.button === 0) {
          var rt = q3RunTarget(ev); me.pd.rt = rt;
          if (rt && rt.button) q3UiButtonPress(rt.button, true);
          if (rt && ev.pointerType !== "mouse") q3HoverSet(rt.fx || rt.bind || rt.macro || rt.button);   // touch: glow while the finger is down
          if (rt && rt.bind && rt.bind.userData.qbind.mode === "press") {   // momentary: true on press, false on release
            me.held = rt.bind; me.pd.done = true;
            q3Fire(rt.bind.userData.qbind, "down");
            if (rt.fx) q3PlayEffect(rt.fx, rt.point);
          }
        }
      });
      dom.addEventListener("pointermove", function (ev) {
        if (q3WalkPointer(ev)) return;
        if (me.move) { q3MoveDrag(ev); return; }
        if (me.draw) { q3DrawMove(ev); return; }
        if (me.gesture) { q3GestureMove(ev); ev.preventDefault(); return; }
        if (me.flk) { q3FlickDrag(ev); return; }
        if (me.dial) { q3DialMove(me.dial, ev); return; }
        if (me.graphDrag) { var gm = q3GraphEvent(me.graphDrag, ev); if (gm) { me.graphDrag.userData.qgraph.onpointermove(gm); q3GraphPaint(me.graphDrag, true); } return; }
        q3ModSync(ev);   // keeps the mode display right even if a key event was missed
        if (me.tplPlace && !ev.buttons) { q3TplMove(ev); return; }   // the ghost follows the pointer
        var now = performance.now();
        if (!me.run) return;
        if (ev.buttons) { q3HoverSet(null); return; }   // no glow while orbiting
        if (now - me.lastMove < 40) return;
        me.lastMove = now;
        var hv = q3RunTarget(ev), hn = hv ? (hv.fx || hv.bind || hv.macro || hv.button) : null;
        dom.style.cursor = hv ? "pointer" : "";
        q3HoverSet(hn); q3Tip(hn, ev);
      });
      dom.addEventListener("pointerleave", function () { if (me.tplPlace) me.tplPlace.ghost.visible = false; if (me.run) { q3HoverSet(null); dom.style.cursor = ""; } });
      function graphUp(ev) {
        var g = me.graphDrag; if (!g) return false;
        me.graphDrag = null;
        var cv = g.userData.qgraph, f = cv && (cv.onpointerup || cv.onpointercancel);
        if (f) f({ pointerId: ev.pointerId, preventDefault: function () {} });
        return true;
      }
      dom.addEventListener("pointercancel", function (ev) { if (me.move) q3MoveUp(); me.flk = null; graphUp(ev); me.ui.viewport.classList.remove("panning"); if (me.pd && me.pd.rt && me.pd.rt.button) q3UiButtonPress(me.pd.rt.button, false); me.pd = null; me.dial = null; q3GestureEnd(ev); });
      dom.addEventListener("pointerup", function (ev) {
        me.ui.viewport.classList.remove("panning");
        if (me.move) { q3MoveUp(); return; }
        if (me.gesture) { q3GestureEnd(ev); return; }
        if (me.flk) { if (me.flk.pending) me.flk = null; else { q3FlickUp(); return; } }   // pending = never moved: it is a click
        if (graphUp(ev)) return;
        if (me.dial) {
          var dl = me.dial; me.dial = null;
          if (dl.local) return;   // local faders only move the picture, nothing is sent
          if (!dl.active) q3AskValue(dl.o, ev); else setTimeout(q3LivePoll, 1600);   // a drag never opens the input
          return;
        }
        if (me.run && ev.pointerType !== "mouse") q3HoverSet(null);
        var pd = me.pd; me.pd = null;
        if (pd && pd.rt && pd.rt.button) q3UiButtonPress(pd.rt.button, false);
        if (!pd || ev.button !== 0) return;
        if (me.held) { var h = me.held; me.held = null; q3Fire(h.userData.qbind, "up").then(function () { setTimeout(q3LivePoll, 200); }); return; }
        var moved = Math.hypot(ev.clientX - pd.x, ev.clientY - pd.y) > (ev.pointerType === "mouse" ? 6 : 12);   // forgiving click threshold, touch jitters more
        if (me.run) {   // Run Test: a click operates the object
          var rt = pd.rt;
          if (!moved) { var tk = q3Pick(ev, false); if (tk) q3MicTalk(tk.owner); }
          if (rt && !moved) {
            if (rt.fx) q3PlayEffect(rt.fx, rt.point);
            if (rt.sw && !rt.bind && !rt.macro) q3SwitchToggle(rt.sw);
            if (rt.bind && rt.bind.userData.qbind.mode === "input") q3AskValue(rt.bind, ev);
            else if (rt.bind && rt.bind.userData.qbind.mode !== "rotary") q3Fire(rt.bind.userData.qbind, "down").then(function () { setTimeout(q3LivePoll, 200); });
            if (rt.macro) q3MacroPlay(q3MacroById(rt.macro.userData.qmacro), false, rt.macro.userData.qid);   // Run Test: macros operate the Core
            if (rt.button && !rt.bind && !rt.macro) q3Status("Button pressed. Assign a Q-SYS Control or macro to trigger an action.");
          }
          return;
        }
        if (pd.gizmo || moved) return;   // drags orbit/gizmo, they do not select
        if (!me.place && !me.tplPlace) q3SetSpawn(ev);
        if (me.tplPlace) { q3PlaceTemplate(ev); return; }
        if (me.place) { q3PlaceHotspot(ev); return; }
        var pk = q3Pick(ev, false, true);   // locked objects are skipped, so they never get in the way
        if (!pk) { var lk = q3Pick(ev, false, false); if (lk) q3Status((lk.owner.name || "Object") + " is locked. Double-click or Alt + click to edit it."); }
        var tgt = pk ? q3PickTarget(pk, ev) : null;
        if (me.measure) {   // Measure mode: the second click picks the other object
          if (tgt && tgt !== me.measure.a) q3MeasureFinish(me.measure.a, tgt); else q3Status("Measure: click the second object (Esc cancels).");
          return;
        }
        if (ev.ctrlKey || ev.metaKey) { if (tgt) q3SelToggle(tgt); }   // Ctrl / Cmd + click adds / removes; an empty click keeps the selection
        else q3Select(tgt, false);
      });
      // Right click (no drag: a right drag pans the view) opens the object menu
      dom.addEventListener("pointerdown", function (ev) {
        if (ev.button === 2) me.rc = { x: ev.clientX, y: ev.clientY, id: ev.pointerId }; else q3CtxClose();
      }, true);
      dom.addEventListener("pointerup", function (ev) {
        var rc = me.rc; if (ev.button !== 2 || !rc) return;
        me.rc = null;
        if (Math.hypot(ev.clientX - rc.x, ev.clientY - rc.y) > 5) return;
        q3CtxMenu(ev);
      });
      dom.addEventListener("contextmenu", function (ev) { ev.preventDefault(); });
      dom.addEventListener("wheel", q3CtxClose, { passive: true });
      viewport.addEventListener("dragover", function (ev) { if (ev.dataTransfer && Array.prototype.indexOf.call(ev.dataTransfer.types || [], "Files") >= 0) { ev.preventDefault(); drop.classList.add("show"); } });
      viewport.addEventListener("dragleave", function (ev) { if (!viewport.contains(ev.relatedTarget)) drop.classList.remove("show"); });
      viewport.addEventListener("drop", function (ev) {
        ev.preventDefault(); drop.classList.remove("show");
        q3DropFiles(ev).then(function (fs) {
          if (fs.length > 1 && fs.some(function (x) { return /\.(glb|gltf|obj|fbx|blueprint3d)$/i.test(x.name); })) q3ImportAny(fs);   // model + mtl + textures dropped together
          else if (fs[0]) me.openFile(fs[0]);
        });
      });

      q3SetTool(me.tool); q3SetSpace(false); q3SetSnap(false);
      q3HistReset();
      q3Refresh(false);
      return q3IdbGet("autosave").then(function (snap) {
        if (q3 !== me || !snap || snap.format !== Q3_FORMAT) return;
        return q3LoadProject(snap).then(function () { q3Status("Restored the autosaved scene (" + new Date(snap.savedAt).toLocaleString() + ")"); });
      }).catch(function (e) { q3Status("Autosave could not be restored: " + e.message, true); q3Refresh(false); })
        .then(function () { if (q3 === me) { me.ready = true; if (!me.ui.status.classList.contains("qb3d-error") && /^Loading/.test(me.ui.status.textContent)) q3Status("Ready"); } });
    }).catch(function (e) { q3Status(e.message, true); });
  }
  // ---------- Core storage and operating view ----------
  // The 3D scene lives on the Core (api/scene3d), separate from the 2D layout (api/layout).
  function q3PublishScene() {
    var me = q3; if (!me || !me.ready || me.publishBusy) return;
    if (me.loadFailed && me.loadFailed.length && !confirm("These models could not be loaded and will be removed from the Core: " + me.loadFailed.join(", ") + ". Publish anyway?")) return;
    me.publishBusy = true;
    q3Status("PUBLISHING TO CORE — WAIT. Run Test is unavailable until upload completes.", true);
    var snap, body = "";
    function fail(e) { if (q3 === me) { me.publishBusy = false; q3Status("PUBLISH FAILED — Run Mode on the Core may use an old scene: " + e.message, true); } }
    try { snap = q3Snapshot(true); } catch (e) { fail(e); return; }
    var assets = snap.assets, out = [];
    assets.reduce(function (job, a, i) {
      return job.then(function () {
        q3Status("PUBLISHING — model " + (i + 1) + " / " + assets.length + ": " + a.name, true);
        return q3PushAsset(a).then(function (ref) { out.push(ref); });
      });
    }, Promise.resolve()).then(function () {
      snap.assets = out; body = JSON.stringify(snap);
      q3Status("PUBLISHING — scene data…", true);
      return fetch("api/scene3d", { method: "POST", cache: "no-store", credentials: "same-origin", headers: { "Content-Type": "application/json" }, body: body });
    }).then(function (r) {
      if (!r.ok) throw new Error("HTTP " + r.status);
      if (q3 === me) { me.publishBusy = false; q3Status("Published to the Core (scene " + (body.length / 1024).toFixed(0) + " KB). The operating page will now show this scene (Run Mode)."); }
    }).catch(fail);
  }
  // Content hash (FNV-1a) used as the file name, so unchanged models are not sent again
  function q3Hash(buf) {
    var u = new Uint8Array(buf), h = 0x811c9dc5, i;
    for (i = 0; i < u.length; i++) h = Math.imul(h ^ u[i], 0x01000193);
    return (h >>> 0).toString(16) + "-" + u.length;
  }
  function q3PushAsset(a) {
    var name = "s3d-" + q3Hash(a.data) + ".glb", ref = { id: a.id, name: a.name, url: "assets/" + name };
    return fetch(ref.url, { method: "HEAD", cache: "no-store", credentials: "same-origin" }).then(function (r) {
      if (r.ok && Number(r.headers.get("Content-Length")) === a.data.byteLength) return ref;
      return fetch("api/assets/" + name, { method: "POST", credentials: "same-origin", headers: { "Content-Type": "model/gltf-binary" }, body: a.data })
        .then(function (p) { if (!p.ok) throw new Error("Model upload HTTP " + p.status); return ref; });
    });
  }
  function q3FetchScene() {
    return fetch("api/scene3d", { cache: "no-store", credentials: "same-origin" })
      .then(function (r) { if (!r.ok) throw new Error("HTTP " + r.status); return r.json(); })
      .then(function (p) { return p && Array.isArray(p.records) ? p : null; });
  }
  function q3LoadFromCore() {
    var me = q3; if (!me || !me.ready) return;
    if (q3HasContent() && !confirm("Replace the current 3D scene with the one stored on the Core?")) return;
    me.ready = false; q3Status("Loading from the Core…");
    q3FetchScene().then(function (p) {
      if (!p) throw new Error("No 3D scene is stored on the Core yet.");
      return q3LoadProject(p);
    }).then(function () { q3Status("Loaded from the Core"); q3Autosave(); })
      .catch(function (e) { q3Status("Load failed: " + e.message, true); q3Refresh(false); })
      .then(function () { if (q3 === me) me.ready = true; });
  }
  function q3GetOperatingView() {
    return fetch("api/view", { cache: "no-store", credentials: "same-origin" })
      .then(function (r) { return r.ok ? r.json() : { view: "2d", mode: "both" }; })
      .then(function (j) { return { view: j && j.view === "3d" ? "3d" : "2d", mode: j && /^(2d|3d|both)$/.test(j.mode) ? j.mode : "both" }; })
      .catch(function () { return { view: "2d", mode: "both" }; });
  }
  function q3SetOperatingView(v) {
    return q3GetOperatingView().then(function (cfg) {
      return fetch("api/view", { method: "POST", cache: "no-store", credentials: "same-origin", headers: { "Content-Type": "application/json" }, body: JSON.stringify({ view: v, mode: cfg.mode }) });
    }).then(function (r) { if (!r.ok) throw new Error("HTTP " + r.status); q3Status("The operating page now opens in " + v.toUpperCase()); })
      .catch(function (e) { q3Status("Could not save the view: " + e.message, true); });
  }
  // Operating page: open the stored scene in Run Mode only (no editing). Resolves false if there is no scene.
  // ---------- Unified mode control ----------
  // Modes: run2d | run3d (operating page) and edit2d | edit3d (editors). Every switch goes through qbGo().
  var qbMode = "run2d", qbHasScene = false, qbEditOk = true, qbDockEl = null, qbRunMode = "both";
  function qbPreferredRun(fallback) { return qbRunMode === "2d" ? "run2d" : (qbRunMode === "3d" ? "run3d" : fallback); }
  // Icon + label button face; labels hide via container query when the bar is narrow
  var QB_ICON = { "New": "\uFF0B", "Open": "\u21E9", "Export": "\u21E7", "Export ZIP": "\u25A4", "Import ZIP": "\u25A5", "Import": "\u21E9",
    "Load from Core": "\u21BB", "Import 3D file": "\u25C8", "Frame All": "\u26F6", "Publish to Core": "\u2601", "Close": "\u2715", "Save": "\u2713",
    "Undo": "\u21B6", "Redo": "\u21B7", "Copy Props": "\u2398", "Paste Props": "\u2399", "Fit": "\u2922", "Fit modules": "\u2922", "Page": "\u25A1",
    "Stack": "\u2630", "Fit from Desktop": "\u2922", "Remove all": "\u2716", "Reset": "\u27F2", "Edit": "\u270E", "Run": "\u25B6", "Run Test": "\u25B6", "Exit Test": "\u25A0", "Default Run": "\u2699" };
  function qbFace(b, icon, text) {
    b.textContent = "";
    var i = document.createElement("span"); i.className = "qb-ic"; i.textContent = icon;
    var t = document.createElement("span"); t.className = "qb-lbl"; t.textContent = text;
    b.appendChild(i); b.appendChild(t);
    b.setAttribute("aria-label", text);
    if (!b.title) b.title = text;
    return b;
  }
  function qbStyle() {
    if (document.getElementById("qb-mode-style")) return;
    var st = document.createElement("style"); st.id = "qb-mode-style";
    st.textContent = ".qb-bar,.qb3d-top{container-type:inline-size}.qb-ic{display:inline-block;min-width:1em;text-align:center;margin-right:5px}.qb-lbl{white-space:nowrap}"
      + ".qb-grp{display:inline-flex;align-items:center;gap:8px;flex:none;white-space:nowrap}"
      + "@container (max-width:1280px){.qb-lbl{display:none}.qb-ic{margin-right:0}.qb-tag{display:none}}"
      + ".qb-runsw{display:inline-flex;align-items:center;gap:6px;font-size:11px;margin:0 4px}.qb-runsw>span{opacity:.7}"
      + ".qb-seg{display:inline-flex;border:1px solid #4a6275;border-radius:6px;overflow:hidden}"
      + ".qb-runsw button,.qb-dock button{border:0!important;border-radius:0!important;margin:0!important;padding:6px 12px!important;background:transparent;color:inherit;font:600 12px system-ui,sans-serif;cursor:pointer}"
      + ".qb-seg button+button{border-left:1px solid #4a6275!important}.qb-runsw button.on,.qb-dock button.on{background:#2f7fb4!important;color:#fff!important}"
      + ".qb-dock{position:fixed;right:12px;bottom:12px;z-index:2147483000;display:flex;gap:8px;align-items:center;padding:4px;border:1px solid #2b3d4b;border-radius:10px;background:#111a22ee;color:#dce7f0;font:12px system-ui,sans-serif}"
      + ".qb-dock .qb-seg{border-color:#304454}.qb-dock .qb-editbtn{border:1px solid #304454!important;border-radius:6px!important}.qb-dock[hidden]{display:none}"
      + ".qb3d.qb3d-runonly .qb3d-close{display:none}"
      // 2D editor tag uses the same pill look as the 3D editor tag
      + ".qb-tag.qb-ed-tag{font-size:10px;color:#75c9f1;border:1px solid #285a75;border-radius:20px;padding:2px 8px;background:transparent}"
      + ".qb-defrun{margin-left:4px}"
      // Run-only 3D: the 3D top bar is replaced by the 2D page header (editor access stays in the bottom-right dock)
      + ".qb3d.qb3d-runonly>.qb3d-top{display:none}"
      + ".qb3d.qb3d-loading-run .qb3d-body{visibility:hidden}"
      + ".qb-runpick{height:30px;min-width:66px;padding:4px 8px;border:1px solid #304454;border-radius:6px;background:#111b24;color:#dce7f0;font:600 12px system-ui,sans-serif}"
      + ".qb3d>header.qb3d-pagehead{flex:0 0 auto;font-size:16px;line-height:normal}.qb3d>header.qb3d-pagehead[hidden]{display:none}";
    document.head.appendChild(st);
  }
  // ---------- Project ZIP (Export / Import) ----------
  // Package layout: manifest.json + project/<WebServer*.json> + project/assets/<file>.
  // The ZIP is built and read here (store-only writer, no external library, so it works offline).
  // The Token file is never part of the package.
  var QBP_FORMAT = "qsys-webserver-project", QBP_VERSION = 1;
  var QBP_PATH = /^project\/(WebServer(?:Layout|Scene3D|View|Hidden)\.json|assets\/([A-Za-z0-9_-][A-Za-z0-9._-]*))$/;
  var qbpBusy = false, qbpCrcTable = null;
  var QBP_K = new Int32Array([
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
    0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da, 0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
    0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2
  ]);

  function qbpCrc32(u8) {
    var i, j, c, crc = -1;
    if (!qbpCrcTable) {
      qbpCrcTable = new Int32Array(256);
      for (i = 0; i < 256; i++) { c = i; for (j = 0; j < 8; j++) c = (c & 1) ? (c >>> 1) ^ 0xEDB88320 : c >>> 1; qbpCrcTable[i] = c; }
    }
    for (i = 0; i < u8.length; i++) crc = qbpCrcTable[(crc ^ u8[i]) & 255] ^ (crc >>> 8);
    return (crc ^ -1) >>> 0;
  }
  // Pure JS SHA-256 (crypto.subtle is unavailable on plain http pages such as the Core's address)
  function qbpSha256(u8) {
    var H = new Int32Array([0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19]);
    var W = new Int32Array(64), len = u8.length, rem = len % 64, full = len - rem, tl = rem < 56 ? 64 : 128, tail = new Uint8Array(tl), off, i, hex = "";
    function run(b, o) {
      var j, s0, s1, x, y, a = H[0], bb = H[1], c = H[2], d = H[3], e = H[4], f = H[5], g = H[6], h = H[7], t1, t2;
      for (j = 0; j < 16; j++) W[j] = (b[o + j * 4] << 24) | (b[o + j * 4 + 1] << 16) | (b[o + j * 4 + 2] << 8) | b[o + j * 4 + 3];
      for (j = 16; j < 64; j++) {
        x = W[j - 15]; y = W[j - 2];
        s0 = ((x >>> 7) | (x << 25)) ^ ((x >>> 18) | (x << 14)) ^ (x >>> 3);
        s1 = ((y >>> 17) | (y << 15)) ^ ((y >>> 19) | (y << 13)) ^ (y >>> 10);
        W[j] = W[j - 16] + s0 + W[j - 7] + s1;
      }
      for (j = 0; j < 64; j++) {
        t1 = (h + (((e >>> 6) | (e << 26)) ^ ((e >>> 11) | (e << 21)) ^ ((e >>> 25) | (e << 7))) + ((e & f) ^ (~e & g)) + QBP_K[j] + W[j]) | 0;
        t2 = ((((a >>> 2) | (a << 30)) ^ ((a >>> 13) | (a << 19)) ^ ((a >>> 22) | (a << 10))) + ((a & bb) ^ (a & c) ^ (bb & c))) | 0;
        h = g; g = f; f = e; e = (d + t1) | 0; d = c; c = bb; bb = a; a = (t1 + t2) | 0;
      }
      H[0] += a; H[1] += bb; H[2] += c; H[3] += d; H[4] += e; H[5] += f; H[6] += g; H[7] += h;
    }
    for (off = 0; off < full; off += 64) run(u8, off);
    tail.set(u8.subarray(full)); tail[rem] = 0x80;
    tail[tl - 8] = Math.floor(len / 0x20000000) >>> 24; tail[tl - 7] = Math.floor(len / 0x20000000) >>> 16 & 255;
    tail[tl - 6] = Math.floor(len / 0x20000000) >>> 8 & 255; tail[tl - 5] = Math.floor(len / 0x20000000) & 255;
    tail[tl - 4] = (len << 3) >>> 24 & 255; tail[tl - 3] = (len << 3) >>> 16 & 255; tail[tl - 2] = (len << 3) >>> 8 & 255; tail[tl - 1] = (len << 3) & 255;
    for (off = 0; off < tl; off += 64) run(tail, off);
    for (i = 0; i < 8; i++) hex += ("00000000" + (H[i] >>> 0).toString(16)).slice(-8);
    return hex;
  }
  function qbpYield() { return new Promise(function (r) { setTimeout(r, 0); }); }
  function qbpSize(n) { return n >= 1048576 ? (n / 1048576).toFixed(1) + " MB" : Math.max(1, Math.round(n / 1024)) + " KB"; }
  function qbpStamp() {
    var d = new Date(), p = function (n) { return (n < 10 ? "0" : "") + n; };
    return d.getFullYear() + p(d.getMonth() + 1) + p(d.getDate()) + "_" + p(d.getHours()) + p(d.getMinutes()) + p(d.getSeconds());
  }
  function qbpSame(a, b) {
    var i;
    if (a.length !== b.length) return false;
    for (i = 0; i < a.length; i++) if (a[i] !== b[i]) return false;
    return true;
  }

  // Store-only ZIP writer. entries: [{ name, data: Uint8Array }] -> Blob
  function qbpZipBuild(entries) {
    var enc = new TextEncoder(), parts = [], central = [], offset = 0, d = new Date(), cdSize = 0;
    var dt = ((d.getFullYear() - 1980) << 9) | ((d.getMonth() + 1) << 5) | d.getDate();
    var tm = (d.getHours() << 11) | (d.getMinutes() << 5) | (d.getSeconds() >> 1);
    if (entries.length > 65534) throw new Error("too many files for a ZIP");
    entries.forEach(function (e) {
      var nm = enc.encode(e.name), n = e.data.length, crc = qbpCrc32(e.data), lh = new DataView(new ArrayBuffer(30)), ch = new DataView(new ArrayBuffer(46));
      if (n > 0xFFFFFFF0 || offset > 0xFFFFFFF0) throw new Error("the project is too large for a ZIP (4 GB)");
      lh.setUint32(0, 0x04034b50, true); lh.setUint16(4, 20, true); lh.setUint16(6, 0x0800, true); lh.setUint16(8, 0, true);
      lh.setUint16(10, tm, true); lh.setUint16(12, dt, true); lh.setUint32(14, crc, true); lh.setUint32(18, n, true); lh.setUint32(22, n, true);
      lh.setUint16(26, nm.length, true); lh.setUint16(28, 0, true);
      parts.push(lh.buffer, nm, e.data);
      ch.setUint32(0, 0x02014b50, true); ch.setUint16(4, 20, true); ch.setUint16(6, 20, true); ch.setUint16(8, 0x0800, true); ch.setUint16(10, 0, true);
      ch.setUint16(12, tm, true); ch.setUint16(14, dt, true); ch.setUint32(16, crc, true); ch.setUint32(20, n, true); ch.setUint32(24, n, true);
      ch.setUint16(28, nm.length, true); ch.setUint32(42, offset, true);
      central.push(ch.buffer, nm);
      cdSize += 46 + nm.length; offset += 30 + nm.length + n;
    });
    var end = new DataView(new ArrayBuffer(22));
    end.setUint32(0, 0x06054b50, true); end.setUint16(8, entries.length, true); end.setUint16(10, entries.length, true);
    end.setUint32(12, cdSize, true); end.setUint32(16, offset, true);
    return new Blob(parts.concat(central, [end.buffer]), { type: "application/zip" });
  }
  async function qbpInflate(raw) {
    if (typeof DecompressionStream !== "function") throw new Error("this browser cannot read compressed ZIPs; use a ZIP made by Export ZIP");
    var res = new Response(new Blob([raw]).stream().pipeThrough(new DecompressionStream("deflate-raw")));
    return new Uint8Array(await res.arrayBuffer());
  }
  // ZIP reader (stored + deflate). Checks sizes and CRC. -> [{ name, data }]
  async function qbpZipRead(buf) {
    var dv = new DataView(buf), u8 = new Uint8Array(buf), dec = new TextDecoder("utf-8"), out = [], total = 0, i, p, eocd = -1, n, flags, method, crc, cs, us, nl, xl, cl, lo, name, ds, data;
    for (i = buf.byteLength - 22; i >= 0 && i >= buf.byteLength - 22 - 65535; i--) if (dv.getUint32(i, true) === 0x06054b50) { eocd = i; break; }
    if (eocd < 0) throw new Error("not a ZIP file");
    n = dv.getUint16(eocd + 10, true); p = dv.getUint32(eocd + 16, true);
    if (n === 0xFFFF || p === 0xFFFFFFFF) throw new Error("ZIP64 is not supported");
    for (i = 0; i < n; i++) {
      if (p + 46 > buf.byteLength || dv.getUint32(p, true) !== 0x02014b50) throw new Error("the ZIP directory is damaged");
      flags = dv.getUint16(p + 8, true); method = dv.getUint16(p + 10, true); crc = dv.getUint32(p + 16, true);
      cs = dv.getUint32(p + 20, true); us = dv.getUint32(p + 24, true); nl = dv.getUint16(p + 28, true); xl = dv.getUint16(p + 30, true); cl = dv.getUint16(p + 32, true); lo = dv.getUint32(p + 42, true);
      name = dec.decode(u8.subarray(p + 46, p + 46 + nl));
      p += 46 + nl + xl + cl;
      if (name.charAt(name.length - 1) === "/") continue;   // folder entry
      if (flags & 1) throw new Error("encrypted ZIP is not supported");
      if (cs === 0xFFFFFFFF || us === 0xFFFFFFFF) throw new Error("ZIP64 is not supported");
      total += us;
      if (total > 1073741824) throw new Error("the ZIP is larger than 1 GB when unpacked");
      if (lo + 30 > buf.byteLength || dv.getUint32(lo, true) !== 0x04034b50) throw new Error("the ZIP is damaged: " + name);
      ds = lo + 30 + dv.getUint16(lo + 26, true) + dv.getUint16(lo + 28, true);
      if (ds + cs > buf.byteLength) throw new Error("the ZIP is truncated: " + name);
      if (method === 0) data = u8.subarray(ds, ds + cs);
      else if (method === 8) data = await qbpInflate(u8.subarray(ds, ds + cs));
      else throw new Error("unsupported ZIP compression in " + name);
      if (data.length !== us) throw new Error("size mismatch in the ZIP: " + name);
      if (qbpCrc32(data) !== crc) throw new Error("CRC mismatch in the ZIP: " + name);
      out.push({ name: name, data: data });
    }
    return out;
  }

  async function qbpFetch(url) {
    var r = await fetch(url, { cache: "no-store", credentials: "same-origin" });
    if (!r.ok) { var e = new Error("HTTP " + r.status); e.status = r.status; throw e; }
    return new Uint8Array(await r.arrayBuffer());
  }
  async function qbpPost(url, body, type) {
    var r = await fetch(url, { method: "POST", cache: "no-store", credentials: "same-origin", headers: { "Content-Type": type || "application/json" }, body: body });
    if (!r.ok) {
      var m = ""; try { m = (await r.text()).trim(); } catch (e) {}
      throw new Error(m ? m.slice(0, 300) : "HTTP " + r.status);
    }
  }

  // Export everything stored on the Core (layout, 3D scene, view, hidden list, all assets) as one ZIP.
  // say(message, isError) shows progress in the calling editor.
  // over (optional): the calling editor's current state, used instead of the stored copy:
  // { layout: Uint8Array, scene: Uint8Array, assets: [{ name, data: Uint8Array }] }.
  async function qbpExport(say, over, tag) {   // tag: "2D" or "3D" = the editor the export was started from
    var i, items = [], failed = [], enc = new TextEncoder();
    if (qbpBusy) { say("Project ZIP: another export / import is running.", true); return; }
    qbpBusy = true;
    try {
      say("Export: reading layout, 3D scene and settings\u2026");
      over = over || {};
      var layout = over.layout || await qbpFetch("api/layout"), scene = over.scene || await qbpFetch("api/scene3d"), view = await qbpFetch("api/view"), hidden = null;
      try { hidden = await qbpFetch("api/project/hidden"); } catch (e) { if (e.status !== 404) throw e; }
      items.push({ path: "project/WebServerLayout.json", data: layout }, { path: "project/WebServerScene3D.json", data: scene }, { path: "project/WebServerView.json", data: view });
      if (hidden) items.push({ path: "project/WebServerHidden.json", data: hidden });
      var list = await getJson("api/project/assets"), names = list.assets || [], skipped = list.skipped || [], sceneText = new TextDecoder().decode(scene), unused = 0;
      names = names.filter(function (n) {
        if (!/^s3d-[0-9a-f]+-\d+\.glb$/.test(n) || sceneText.indexOf(n) >= 0) return true;
        unused++; return false;
      });
      for (i = 0; i < names.length; i++) {
        say("Export: asset " + (i + 1) + " / " + names.length + " (" + names[i] + ")");
        try { items.push({ path: "project/assets/" + names[i], data: await qbpFetch("assets/" + encodeURIComponent(names[i])) }); }
        catch (e) { failed.push(names[i] + " (" + e.message + ")"); }
      }
      (over.assets || []).forEach(function (x) {
        var path = "project/assets/" + x.name, k = -1;
        items.forEach(function (it, j) { if (it.path === path) k = j; });
        if (k >= 0) items[k].data = x.data; else items.push({ path: path, data: x.data });
      });
      if (failed.length) throw new Error("could not read " + failed.length + " asset(s): " + failed.slice(0, 4).join(", ") + (failed.length > 4 ? ", \u2026" : ""));
      // The project must not change while it is being read
      var again = [over.layout ? layout : await qbpFetch("api/layout"), over.scene ? scene : await qbpFetch("api/scene3d"), await qbpFetch("api/view")];
      if (!qbpSame(again[0], layout) || !qbpSame(again[1], scene) || !qbpSame(again[2], view)) throw new Error("the project changed while it was being exported; try again");
      var files = [];
      for (i = 0; i < items.length; i++) {
        say("Export: checksum " + (i + 1) + " / " + items.length);
        files.push({ path: items[i].path, size: items[i].data.length, sha256: qbpSha256(items[i].data) });
        await qbpYield();
      }
      var manifest = { format: QBP_FORMAT, formatVersion: QBP_VERSION, createdAt: new Date().toISOString().replace(/\.\d+Z$/, "Z"), files: files };
      try { var vr = await fetch("version", { cache: "no-store", credentials: "same-origin" }); if (vr.ok) manifest.appVersion = (await vr.text()).trim(); } catch (e) {}
      var entries = [{ name: "manifest.json", data: enc.encode(JSON.stringify(manifest, null, 2)) }];
      items.forEach(function (it) { entries.push({ name: it.path, data: it.data }); });
      var blob = qbpZipBuild(entries), fname = "QSYS-WebServer-Project_" + (tag ? tag + "_" : "") + qbpStamp() + ".zip";
      var a = document.createElement("a"), u = URL.createObjectURL(blob);
      a.href = u; a.download = fname; document.body.appendChild(a); a.click(); a.remove();
      setTimeout(function () { URL.revokeObjectURL(u); }, 60000);
      say("Exported " + fname + ": " + items.length + " files, " + qbpSize(blob.size) + "." + (unused ? " Left out " + unused + " unused 3D model(s)." : "") + (over.layout ? " 2D layout: current editor state." : "") + (over.scene ? " 3D scene: current editor state." : "") + (skipped.length ? " Skipped unsupported file names: " + skipped.slice(0, 3).join(", ") : ""));
    } catch (e) {
      say("Export failed: " + e.message, true);
    } finally { qbpBusy = false; }
  }

  // Read and verify a project ZIP. -> { manifest, files: [{ kind, name, data }], total, assets }
  async function qbpParse(file) {
    var entries = await qbpZipRead(await file.arrayBuffer()), map = {}, lower = {}, dec = new TextDecoder("utf-8"), mf, listed = {}, files = [], total = 0, assets = 0, req = ["WebServerLayout.json", "WebServerScene3D.json", "WebServerView.json"];
    entries.forEach(function (e) {
      if (map[e.name]) throw new Error("duplicate file in the ZIP: " + e.name);
      map[e.name] = e.data;
    });
    if (!map["manifest.json"]) throw new Error("manifest.json is missing: this is not a project ZIP");
    try { mf = JSON.parse(dec.decode(map["manifest.json"])); } catch (e) { throw new Error("manifest.json is not valid JSON"); }
    if (!mf || mf.format !== QBP_FORMAT) throw new Error("this ZIP is not a Q-SYS WebServer project");
    if (mf.formatVersion !== QBP_VERSION) throw new Error("unsupported project format version: " + mf.formatVersion);
    if (!Array.isArray(mf.files)) throw new Error("manifest.json has no file list");
    mf.files.forEach(function (f) {
      if (!f || typeof f.path !== "string" || listed[f.path]) throw new Error("invalid or duplicate entry in manifest.json");
      listed[f.path] = f;
    });
    Object.keys(listed).forEach(function (p) { if (!map[p]) throw new Error("listed in the manifest but missing from the ZIP: " + p); });
    for (var name in map) {
      if (name === "manifest.json") continue;
      var m = QBP_PATH.exec(name), f = listed[name], data = map[name], kind, short;
      if (!m || (m[2] && m[2].length > 120)) throw new Error("unexpected file in the ZIP: " + name);
      if (!f) throw new Error("not listed in the manifest: " + name);
      if (f.size !== data.length) throw new Error("size does not match the manifest: " + name);
      if (String(f.sha256).toLowerCase() !== qbpSha256(data)) throw new Error("checksum does not match the manifest: " + name);
      kind = m[2] ? "asset" : "file"; short = m[2] || m[1];
      if (kind === "asset") {
        if (lower[short.toLowerCase()]) throw new Error("asset names differ only by case: " + short);
        lower[short.toLowerCase()] = 1; assets++;
      } else {
        var obj; try { obj = JSON.parse(dec.decode(data)); } catch (e) { throw new Error(short + " is not valid JSON"); }
        if (!obj || typeof obj !== "object" || Array.isArray(obj)) throw new Error(short + " must be a JSON object");
        if (short === "WebServerView.json" && ((obj.view !== undefined && obj.view !== "2d" && obj.view !== "3d") || (obj.mode !== undefined && !/^(2d|3d|both)$/.test(obj.mode)))) throw new Error("WebServerView.json has invalid values");
      }
      files.push({ kind: kind, name: short, data: data }); total += data.length;
    }
    req.forEach(function (n) { if (!files.some(function (f) { return f.kind === "file" && f.name === n; })) throw new Error("required file is missing: " + n); });
    return { manifest: mf, files: files, total: total, assets: assets };
  }

  // Replace the whole project on the Core with a project ZIP. The Core backs up first and restores on failure.
  async function qbpImport(file, say) {
    var started = false, committing = false, i;
    if (!file) return;
    if (qbpBusy) { say("Project ZIP: another export / import is running.", true); return; }
    qbpBusy = true;
    try {
      say("Import: checking " + file.name + "\u2026");
      var pkg = await qbpParse(file), hasHidden = pkg.files.some(function (f) { return f.name === "WebServerHidden.json"; });
      var msg = "Replace the whole project on this Core with \"" + file.name + "\"?\n\n"
        + "Created: " + (pkg.manifest.createdAt || "unknown") + "\n"
        + "Contents: 2D layout, 3D scene, view settings" + (hasHidden ? ", hidden list" : "") + " and " + pkg.assets + " asset(s), " + qbpSize(pkg.total) + "\n\n"
        + "\u2022 The current project is backed up on the Core first (the latest 2 backups are kept).\n"
        + "\u2022 Assets that are not in the ZIP are removed.\n"
        + "\u2022 Token / login settings are not changed.\n"
        + "\u2022 Unsaved edits in this editor are discarded.";
      if (!confirm(msg)) { say("Import cancelled."); return; }
      started = true;
      await qbpPost("api/project/abort", "{}");   // clear leftovers of an earlier attempt
      for (i = 0; i < pkg.files.length; i++) {
        say("Import: uploading " + (i + 1) + " / " + pkg.files.length + " (" + pkg.files[i].name + ")");
        await qbpPost("api/project/stage/" + pkg.files[i].kind + "/" + encodeURIComponent(pkg.files[i].name), pkg.files[i].data, "application/octet-stream");
      }
      say("Import: applying on the Core\u2026");
      committing = true;
      await qbpPost("api/project/commit", JSON.stringify({
        files: pkg.files.filter(function (f) { return f.kind === "file"; }).map(function (f) { return f.name; }),
        assets: pkg.files.filter(function (f) { return f.kind === "asset"; }).map(function (f) { return f.name; })
      }));
      // The editor autosave must not bring the old scene back
      try { if (q3) { clearTimeout(q3.saveT); q3.saveT = 0; } await q3IdbPut("autosave", null); } catch (e) {}
      say("Import complete (" + pkg.files.length + " files). Reloading\u2026");
      setTimeout(function () { location.reload(); }, 1200);
    } catch (e) {
      if (started) { try { await qbpPost("api/project/abort", "{}"); } catch (e2) {} }
      say("Import failed: " + e.message + (started && !committing ? " (the current project was not changed)" : ""), true);
    } finally { qbpBusy = false; }
  }

  // The 3D editor's current scene in package form (models become assets/s3d-<hash>.glb, same as Publish)
  function qbpScene3dOverride() {
    if (!q3 || !q3.ready || !q3HasContent()) return undefined;
    var snap = q3Snapshot(true), assets = [], seen = {};
    snap.assets = snap.assets.map(function (a) {
      var name = "s3d-" + q3Hash(a.data) + ".glb";
      if (!seen[name]) { seen[name] = 1; assets.push({ name: name, data: new Uint8Array(a.data) }); }
      return { id: a.id, name: a.name, url: "assets/" + name };
    });
    return { scene: new TextEncoder().encode(JSON.stringify(snap)), assets: assets };
  }
  function qbpSay3d(msg, error) { q3Status(msg, error); if (error) alert(msg); }
  // Status line of the 2D editor: toast for progress, alert for errors (the toast fades out quickly)
  function qbpSay2d(msg, error) { toast(msg); if (error) alert(msg); }

  // Default operating mode: 2D, 3D, or Both. The selected view is used when Both is enabled.
  function qbDefaultRun(say) {
    qbStyle();
    var w = el("span", "qb-runsw qb-defrun"), seg = el("div", "qb-seg"), btns = {};
    w.title = "Choose which operating views are available";
    w.appendChild(qbFace(el("span", "qb-runlbl"), QB_ICON["Default Run"], "Default Run"));
    function mark(mode) { Object.keys(btns).forEach(function (k) { btns[k].classList.toggle("on", k === mode); }); }
    [["2d", "2D"], ["3d", "3D"], ["both", "Both"]].forEach(function (m) {
      var b = el("button", null, m[1]); b.type = "button"; btns[m[0]] = b;
      b.onclick = function () {
        if (b.classList.contains("on")) return;
        q3GetOperatingView().then(function (cfg) {
          var view = m[0] === "2d" ? "2d" : (m[0] === "3d" ? "3d" : cfg.view);
          return fetch("api/view", { method: "POST", cache: "no-store", credentials: "same-origin", headers: { "Content-Type": "application/json" }, body: JSON.stringify({ view: view, mode: m[0] }) });
        }).then(function (r) { if (!r.ok) throw new Error("HTTP " + r.status); qbRunMode = m[0]; mark(m[0]); say("Default Run mode saved: " + m[1]); })
          .catch(function (e) { say("Could not save Default Run mode: " + e.message, true); });
      };
      seg.appendChild(b);
    });
    w.appendChild(seg);
    q3GetOperatingView().then(function (cfg) { mark(cfg.mode); });
    return w;
  }
  // Mode bar placed in both editor bars: Edit [2D|3D]  Run [2D|3D]
  function qbModeBar(cur) {
    qbStyle();
    var w = el("span", "qb-runsw");
    [["Edit", "edit"], ["Run", "run"]].forEach(function (g) {
      w.appendChild(qbFace(el("span", "qb-runlbl"), QB_ICON[g[0]], g[0]));
      var seg = el("div", "qb-seg");
      [["2d", "2D"], ["3d", "3D"]].forEach(function (m) {
        var t = g[1] + m[0], b = el("button", cur === t ? "on" : null, m[1]); b.type = "button";
        b.title = g[0] + " " + m[1];
        b.onclick = function () { qbGo(t); };
        seg.appendChild(b);
      });
      w.appendChild(seg);
    });
    return w;
  }
  function qbDock() {
    qbStyle();
    if (!qbDockEl) { qbDockEl = el("div", "qb-dock"); document.body.appendChild(qbDockEl); }
    var d = qbDockEl; d.innerHTML = "";
    if (qbMode.indexOf("run") !== 0) { d.hidden = true; return; }
    d.hidden = false;
    if (qbRunMode === "both") {
      var pick = el("select", "qb-runpick");
      [["run2d", "2D"], ["run3d", "3D"]].forEach(function (m) {
        if (m[0] === "run3d" && !qbHasScene) return;
        var op = el("option", null, m[1]); op.value = m[0]; pick.appendChild(op);
      });
      pick.value = qbMode;
      pick.onchange = function () { if (qbMode !== pick.value) qbGo(pick.value); };
      d.appendChild(pick);
    }
    if (qbEditOk) {
      var e = el("button", "qb-editbtn", "✎ Edit " + (qbMode === "run3d" ? "3D" : "2D")); e.type = "button";
      e.title = "Open the editor for this view (Ctrl+Shift+E)";
      e.onclick = function () { qbGo(qbMode === "run3d" ? "edit3d" : "edit2d"); };
      d.appendChild(e);
    }
  }
  function qbSetMode(m) { qbMode = m; qbDock(); }
  var qbBusy = false;
  function qbGo(t, quiet) {
    if (qbBusy) return Promise.resolve();   // ignore clicks while a switch is loading
    qbBusy = true;
    function done() { qbBusy = false; }
    return qbSwitch(t, quiet).then(done, function (e) { done(); alert("Could not switch view: " + e.message); });
  }
  function qbSwitch(t, quiet) {
    var edit = t.indexOf("edit") === 0;
    return (edit ? getJson("config.json").catch(function () { return null; }) : Promise.resolve(null)).then(function (c) {
      if (edit && c && c.browserEdit === false) { qbEditOk = false; qbDock(); alert("Editing is disabled on the Core (BrowserEdit is off)."); return; }
      var fromRun = qbMode.indexOf("run") === 0;
      if (root) {   // 2D Builder open: may ask to discard; a saved Builder reloads the page, so remember the target
        try { if (savedOnce) sessionStorage.setItem("qbNext", t); } catch (e) {}
        close(true);
        if (root) { try { sessionStorage.removeItem("qbNext"); } catch (e) {} return; }
        if (savedOnce) return;   // the page is reloading; qbNext continues afterwards
      }
      if (q3) close3DEditor();
      if (t === "run2d") { qbSetMode("run2d"); return; }
      if (t === "run3d") {
        return qbRun3D().then(function (ok) {
          if (ok) { qbSetMode("run3d"); return; }
          if (q3) close3DEditor();
          if (!quiet) alert("No 3D scene is stored on the Core yet. Publish it from the 3D editor first.");
          qbSetMode("run2d");
        });
      }
      if (t === "edit2d") { qbSetMode("edit2d"); return open().then(function () { if (!root) qbSetMode("run2d"); }); }
      // edit3d: from the operating page start with the scene stored on the Core
      qbSetMode("edit3d");
      var p = fromRun ? q3FetchScene().catch(function () { return null; }) : Promise.resolve(null);
      return p.then(function (scene) {
        open3DEditor();
        var me = q3, t0 = Date.now();
        if (!me || !scene) return;
        return new Promise(function (res) {
          (function wait() {
            if (q3 !== me) return res();
            if (me.ready) { me.ready = false; q3LoadProject(scene).catch(function (e) { q3Status(e.message, true); }).then(function () { me.ready = true; res(); }); }
            else if (Date.now() - t0 < 30000) setTimeout(wait, 100); else res();
          })();
        });
      });
    });
  }
  // Called once by app.js after config + layout are ready
  function qbStart(view) {
    qbStyle();
    var cfg0 = view && typeof view === "object" ? view : { view: view === "3d" ? "3d" : "2d", mode: "both" };
    var mode0 = /^(2d|3d|both)$/.test(cfg0.mode) ? cfg0.mode : "both";
    return Promise.all([
      getJson("config.json").catch(function () { return {}; }),
      mode0 === "2d" ? Promise.resolve(null) : q3FetchScene().catch(function () { return null; })
    ]).then(function (r) {
      qbEditOk = r[0].browserEdit !== false;
      qbHasScene = !!(r[1] && r[1].records && r[1].records.length > 1);
      var next = null;
      try { next = sessionStorage.getItem("qbNext"); sessionStorage.removeItem("qbNext"); } catch (e) {}
      var cfg = cfg0;
      qbRunMode = mode0;
      if (qbRunMode === "2d") cfg.view = "2d";
      if (qbRunMode === "3d") cfg.view = "3d";
      qbSetMode(cfg.view === "3d" ? "run3d" : "run2d");
      if (next && (next.indexOf("edit") !== 0 || qbEditOk)) return qbGo(next, true);
      if (cfg.view === "3d") return qbRun3D(r[1]).then(function (ok) { if (ok) qbSetMode("run3d"); else qbSetMode("run2d"); });
    });
  }
  function qbRun3D(prefetched) {
    if (q3) return Promise.resolve(true);
    return (prefetched ? Promise.resolve(prefetched) : q3FetchScene()).then(function (p) {
      if (!p) return false;
      open3DEditor(true);
      var me = q3, t0 = Date.now();
      me.runOnly = true;
      q3AdoptPageHeader(me);
      return new Promise(function (res) {
        (function wait() {
          if (q3 !== me) return res(false);
          if (me.ready) {
            me.ready = false;
            q3LoadProject(p).then(function () { me.ready = true; q3StartCamApply(); me.root.classList.remove("qb3d-loading-run"); q3SetRun(true); res(true); })
              .catch(function (e) { me.ready = true; q3Status("Scene load failed: " + e.message, true); res(false); });
          } else if (Date.now() - t0 > 30000) res(false); else setTimeout(wait, 100);
        })();
      });
    }).catch(function () { return false; });
  }

  // Run-only 3D: borrow the real 2D page header so title, color, align and hideHeader carry over (and stay live)
  function q3AdoptPageHeader(me) {
    var head = document.querySelector("body > header") || document.querySelector("header");
    if (!head || !me.root) return;
    me.pageHead = { el: head, parent: head.parentNode, next: head.nextSibling, font: head.style.fontFamily };
    head.classList.add("qb3d-pagehead");
    head.style.fontFamily = document.body.style.fontFamily || "";
    me.root.insertBefore(head, me.root.firstChild);
  }
  function q3ReturnPageHeader(me) {
    var h = me && me.pageHead;
    if (!h) return;
    h.el.classList.remove("qb3d-pagehead");
    h.el.style.fontFamily = h.font;
    if (h.next && h.next.parentNode === h.parent) h.parent.insertBefore(h.el, h.next); else h.parent.appendChild(h.el);
    me.pageHead = null;
  }

  function close3DEditor() {
    var me = q3;
    if (!me) return;
    q3ReturnPageHeader(me);   // put the 2D header back before the 3D root is removed
    if (me.origTheme !== undefined) { if (me.origTheme) document.documentElement.dataset.theme = me.origTheme; else delete document.documentElement.dataset.theme; }
    if (me.mq) me.mq.removeEventListener("change", me.mqFn);
    if (me.runOnly && me.ready) { me.lastCamT = 0; q3LastCamTick(); }   // keep the very last view
    if (me.ready && me.world) { q3MacroStop(); q3FxStopAll(); q3LiveClear(); if (!me.runOnly) q3Autosave(); }   // run-only must not overwrite the editor autosave   // snapshot is taken synchronously, the write finishes in the background
    clearTimeout(me.liveT);
    if (me.walk) q3WalkStop(true);
    q3 = null;
    if (qbMode === "edit3d" || qbMode === "run3d") qbSetMode("run2d");
    window.removeEventListener("keydown", q3Key, true);
    window.removeEventListener("keyup", q3KeyUp, true); window.removeEventListener("blur", q3ModBlur);
    if (me.plockFn) document.removeEventListener("pointerlockchange", me.plockFn);
    clearTimeout(me.saveT);
    if (me.raf) cancelAnimationFrame(me.raf);
    if (me.observer) me.observer.disconnect();
    if (me.resize) window.removeEventListener("resize", me.resize);
    if (me.tc) me.tc.dispose();
    if (me.orbit) me.orbit.dispose();
    if (me.outline) { me.outline.geometry.dispose(); me.outline.material.dispose(); }
    if (me.objs) Object.keys(me.objs).forEach(function (id) { q3Dispose(me.objs[id]); });
    if (me.renderer) { me.renderer.dispose(); if (me.renderer.domElement.parentNode) me.renderer.domElement.parentNode.removeChild(me.renderer.domElement); }
    me.root.remove();
  }

  async function open(selName) {
    seenMods = null; pendingGrow = [];
    if (root) return;
    var bad = 0;
    try {
      var cfg = await getJson("config.json"), names = cfg.components || [];
      if (cfg.browserEdit === false) return;   // editing is disabled on the Core
      real = names.length ? await getJson("api/components?names=" + names.map(encodeURIComponent).join(",")) : [];
      bad = real.filter(function (c) { return c.error; }).length;
      real = real.filter(function (c) { return !c.error; });
      choices = {};
      try { choices = await getJson("api/choices"); } catch (e) {}
      if (window.QSysShared && window.QSysShared.setChoices) window.QSysShared.setChoices(choices);
      L = fix(await getJson("api/layout"));
      flattenLegacyOverlays();
      hideLibrarySources();
    } catch (e) { alert("Builder: " + e.message); return; }
    histByMode = { desktop: [], mobile: [] }; redoByMode = { desktop: [], mobile: [] }; sel = null; selectedWidgets = []; selectedModules = []; selExtra = []; selectedImage = null; propsClipboard = null; savedOnce = false; leftQ = "";
    V_ = buildView();
    activePageId = L.structure.pages[0].id; activeViewId = L.structure.pages[0].views[0].id; activeOverlayId = "";
    viewMode = "desktop"; stash = null;
    // First run (nothing saved yet): start with an empty canvas. Every Code Name stays in the library
    // and is placed by dragging it onto the canvas. This must run before autoPlace(), which writes positions.
    var hasNonCodeObjects = keys(L.comp).some(function (n) { return !realOf(n); });
    var freshLayout = !keys(L.widgets).length && !keys(L.groups).length && !hasNonCodeObjects && !keys(L.hide.components).length;
    if (freshLayout) real.forEach(function (c) { L.hide.components[c.Name] = true; });
    autoPlace();
    // Keep the pre-conversion layout as the save baseline. The automatic
    // first-open migration is therefore marked as an unsaved layout change.
    baseText = fullText();
    hideLibrarySources();
    var convertedNames = convertVisibleCodeNames();
    var focusName = convertedNames[selName] || selName;
    if (focusName && findComp(focusName) && visible(focusName)) sel = { c: focusName, ks: [] };

    origTheme = document.documentElement.dataset.theme || "";
    root = el("div", "qb");
    var bar = el("div", "qb-bar");
    function B(cls, label, fn, title) {
      var b = el("button", cls, label); b.type = "button"; if (title) b.title = title; b.onclick = fn;
      if (QB_ICON[label]) qbFace(b, QB_ICON[label], label);
      bar.appendChild(b); return b;
    }
    var gL2 = el("span", "qb-grp");
    gL2.appendChild(el("span", "qb-brand", "UI Builder"));
    gL2.appendChild(el("span", "qb-tag qb-ed-tag", "Canvas"));
    gL2.appendChild(qbDefaultRun(toast));
    bar.appendChild(gL2);
    var modes = el("span", "qb-mode");
    [["desktop", "Desktop"], ["mobile", "Mobile"]].forEach(function (p) {
      var mb = el("button", "", p[1]);
      mb.type = "button"; mb.dataset.mode = p[0];
      mb.title = p[0] === "mobile" ? "Edit the separate layout used on phone screens" : "Edit the main layout (PC, tablet)";
      mb.onclick = function () { setViewMode(p[0]); };
      modes.appendChild(mb);
    });
    bar.appendChild(modes);
    B("qb-mobonly", "Fit from Desktop", fitFromDesktop, "Rebuild the mobile layout from the Desktop layout");
    B("qb-mobonly", "Stack", function () { snapshot(); stackWidgets(); draw(); }, "Arrange modules below each other");
    bar.appendChild(el("span", "qb-toast"));
    // Snap grid step in px: "-" / "+" change it by 5, 0 = off (same look as the zoom control)
    var snapVal = el("span", "qb-snapv");
    function setSnap(v) {
      snapStep = Math.max(0, Math.min(50, Math.round(v / 5) * 5));
      snapVal.textContent = snapStep > 0 ? "Snap " + snapStep : "Snap off";
    }
    B("", "\u2212", function () { setSnap(snapStep - 5); }, "Snap: smaller grid step (0 = off)");
    bar.appendChild(snapVal);
    B("", "+", function () { setSnap(snapStep + 5); }, "Snap: larger grid step (px)");
    setSnap(snapStep);
    B("", "Copy Props", copyProps, "Copy module size, position and text/widget properties");
    var pastePropsButton = B("qb-paste-props", "Paste Props", pasteProps, "Paste copied properties to selected modules");
    pastePropsButton.disabled = !propsClipboard;
    B("", "\u2212", function () { setZoom(zoom - 0.1); }, "Zoom out");
    bar.appendChild(el("span", "qb-zoom", Math.round(zoom * 100) + "%"));
    B("", "+", function () { setZoom(zoom + 0.1); }, "Zoom in (Ctrl + wheel on the canvas)");
    B("", "Fit", fitZoom, "Fit the page width to the canvas area");
    B("", "Page", function () { selectedWidgets = []; setSel(null); selectedImage = null; draw(); }, "Page settings");
    B("qb-undo", "Undo", undo, "Ctrl+Z");
    B("qb-redo", "Redo", redoStep, "Ctrl+Y");
    B("", "Fit modules", fitAllModules, "Reset all module frames to the default size and fit them to their content");
    B("qb-remove-all", "Remove all", removeAllCodeNames, "Remove all modules and widgets from the canvas (Desktop and Mobile)");
    B("qb-reset", "Reset", function () {
      if (!dirty()) { toast("Nothing to reset: the layout is the same as the last saved state."); return; }
      if (!confirm("Discard all changes made since the last Save (or since the Builder was opened)?")) return;
      // baseText always holds the last saved layout (or the layout at open). Undo still works after a reset.
      if (viewMode === "mobile") { histByMode = { desktop: [], mobile: [] }; redoByMode = { desktop: [], mobile: [] }; }
      else snapshot();
      viewMode = "desktop"; stash = null;
      L = fix(JSON.parse(baseText));
      activePageId = L.structure.pages[0].id; activeViewId = L.structure.pages[0].views[0].id; activeOverlayId = "";
      V_ = buildView(); autoPlace(); convertVisibleCodeNames();
      selectedWidgets = []; selectedModules = []; selExtra = []; selectedImage = null; sel = null;
      draw();
      toast("Reset to the last saved state.");
    }, "Discard changes and return to the last saved state (or the state when the Builder was opened)");
    imageInput = el("input"); imageInput.type = "file"; imageInput.accept = "image/png,image/jpeg,image/gif,image/webp,image/svg+xml,.svg"; imageInput.hidden = true;
    imageInput.onchange = function () { var f = imageInput.files && imageInput.files[0]; imageInput.value = ""; uploadImageFile(f); };
    bar.appendChild(imageInput);
    controlImageInput = el("input"); controlImageInput.type = "file";
    controlImageInput.accept = "image/png,image/jpeg,image/gif,image/webp,image/svg+xml,.svg"; controlImageInput.hidden = true;
    controlImageInput.onchange = function () { var f = controlImageInput.files && controlImageInput.files[0]; controlImageInput.value = ""; uploadControlImageFile(f); };
    bar.appendChild(controlImageInput);
    var file = el("input"); file.type = "file"; file.accept = ".json,application/json,.svg,image/svg+xml"; file.hidden = true;
    file.onchange = async function () {
      var f = file.files && file.files[0]; file.value = "";
      if (!f) return;
      // SVG (Figma export) goes to the design importer, everything else stays a layout JSON
      if (/\.svg$/i.test(f.name)) {
        try { await importSvgDesign(f); } catch (e) { toast("SVG import failed: " + e.message); }
        return;
      }
      try { var j = JSON.parse(await f.text()); snapshot(); var keepT = L.templates; viewMode = "desktop"; stash = null; histByMode = { desktop: [], mobile: [] }; redoByMode = { desktop: [], mobile: [] }; L = fix(j); flattenLegacyOverlays(); hideLibrarySources(); activePageId = L.structure.pages[0].id; activeViewId = L.structure.pages[0].views[0].id; activeOverlayId = ""; if (!j.templates) L.templates = keepT || {}; V_ = buildView(); autoPlace(); convertVisibleCodeNames(); sel = null; selectedModules = []; selExtra = []; selectedImage = null; draw(); toast("Layout imported. Press Save to store it."); }
      catch (e) { toast("Import failed: " + e.message); }
    };
    bar.appendChild(file);
    var uciIn = el("input"); uciIn.type = "file"; uciIn.accept = ".uci"; uciIn.hidden = true;
    uciIn.onchange = function () { var f = uciIn.files && uciIn.files[0]; uciIn.value = ""; importUci(f); };
    bar.appendChild(uciIn);
    var zipIn = el("input"); zipIn.type = "file"; zipIn.accept = ".zip,application/zip"; zipIn.hidden = true;
    zipIn.onchange = function () { var f = zipIn.files && zipIn.files[0]; zipIn.value = ""; qbpImport(f, qbpSay2d); };
    bar.appendChild(zipIn);
    var impBtn = B("", "Import", function () {
      var r = impBtn.getBoundingClientRect();
      showCtx(r.left, r.bottom + 4, [
        { t: "Project ZIP (.zip)...", fn: function () { zipIn.click(); } },
        { t: "Layout JSON / SVG design...", fn: function () { file.click(); } },
        { t: "Q-SYS UCI (.uci)...", fn: function () { uciIn.click(); } },
        { t: "Figma frame...", fn: importFigmaDesign }
      ]);
    }, "Import a project ZIP, a layout, an SVG design, a Q-SYS UCI file or a Figma frame");
    B("", "Export", function () { download(JSON.stringify(compose(true), null, 2), "web-control-layout.json"); }, "Download the layout as JSON");
    B("", "Export ZIP", function () {
      // The layout open in this editor (including unsaved changes), saved the same way as Save does
      var out = clone(compose(true)); out.page.freeLayout = true; out.order.components = orderFor(out);
      qbpExport(qbpSay2d, { layout: new TextEncoder().encode(JSON.stringify(out)) }, "2D");
    }, "Download the whole project as a ZIP: the layout open in this editor (including unsaved changes) plus the 3D scene, settings and assets stored on the Core");
    bar.appendChild(el("span", "qb-capacity", "0 KB / 2 MB"));
    var saveBtn = B("qb-save", "Save", save, "Store the layout on the Core");
    var closeBtn = B("qb-cancel", "Close", function () { qbGo(qbPreferredRun("run2d")); }, "Close the editor and return to the operating view");
    // Save / Close stay pinned at the right edge while the rest of the bar scrolls
    var endBox = el("span", "qb-end");
    endBox.appendChild(qbModeBar("edit2d")); endBox.appendChild(saveBtn); endBox.appendChild(closeBtn);
    bar.appendChild(endBox);
    root.appendChild(bar);
    root.appendChild(el("div", "qb-body"));
    // The bar wraps onto more rows on narrow screens; keep the slide-in panel below it
    if (window.ResizeObserver) new ResizeObserver(function () { root.style.setProperty("--qb-bar-h", bar.offsetHeight + "px"); }).observe(bar);
    document.body.appendChild(root);
    document.body.style.overflow = "hidden";
    var fab = document.getElementById("qbopen"); if (fab) fab.hidden = true;
    draw();
    if (bad) toast(bad + " Code Name(s) could not be read and are not listed.");
  }

  // Publish the Builder entry point as soon as its implementation exists.
  // This prevents later optional UI/style setup from blocking app.js access.
  window.QSysBuilder = { open: function (n) { qbSetMode("edit2d"); return open(n).then(function () { if (!root) qbSetMode("run2d"); }); }, run3D: qbRun3D, getView: q3GetOperatingView };

  document.addEventListener("dragend", function () { dragging = null; clearMarks(); });
  document.addEventListener("keydown", function (e) {
    var tg = e.target && e.target.tagName;
    var typing = !!(e.target && (e.target.isContentEditable ||
      (e.target.closest && e.target.closest("[contenteditable='true']")) ||
      (tg === "INPUT" && !/^(button|checkbox|radio|file|submit|reset)$/i.test(e.target.type || "text")) ||
      tg === "TEXTAREA" || tg === "SELECT"));
    if (!root) {
      if (!typing && !e.isComposing && (e.ctrlKey || e.metaKey) && e.shiftKey && e.key.toLowerCase() === "e") { e.preventDefault(); qbGo(qbMode === "run3d" ? "edit3d" : "edit2d"); }
      return;
    }
    if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === "s") {   // Ctrl+S saves and closes the editor
      e.preventDefault();
      if (document.activeElement && document.activeElement.blur) document.activeElement.blur();   // commit a field that is still being edited
      save().then(function (ok) { if (ok) close(false); });
      return;
    }
    if ((e.ctrlKey || e.metaKey) && !typing && e.key.toLowerCase() === "z") { e.preventDefault(); if (e.shiftKey) redoStep(); else undo(); return; }
    if ((e.ctrlKey || e.metaKey) && !typing && e.key.toLowerCase() === "y") { e.preventDefault(); redoStep(); return; }
    if (typing) return;
    if ((e.ctrlKey || e.metaKey) && !(document.activeElement && document.activeElement.isContentEditable)) {
      var kk = e.key.toLowerCase();
      if (kk === "c") { e.preventDefault(); copyModules(); return; }
      if (kk === "v") { e.preventDefault(); pasteModules(); return; }
      if (kk === "a") { e.preventDefault(); selectAllModules(); return; }
      if (kk === "g") {   // Ctrl+G group, Ctrl+Shift+G ungroup
        e.preventDefault();
        if (isMixed()) { snapshot(); groupSelection(e.shiftKey); draw(); return; }
        var ml = selectedModuleEntries().filter(function (m) { return L.widgets[m.c]; });
        if (!ml.length || (!e.shiftKey && ml.length < 2)) { toast("Select two or more modules. Ctrl+G groups, Ctrl+Shift+G ungroups."); return; }
        snapshot(); groupModules(ml[0].c, ml.filter(function (m) { return m.c === ml[0].c; }).map(function (m) { return m.k; }), e.shiftKey); draw();
        return;
      }
    }
    if (e.key === "Escape") { close(true); return; }
    if ((e.key === "Delete" || e.key === "Backspace") && isMixed()) { e.preventDefault(); snapshot(); deleteMixed(); draw(); return; }
    if ((e.key === "Delete" || e.key === "Backspace") && !selectedModules.length && selExtra.length === 1 && selExtra[0].t === "text") {   // one selected text box
      e.preventDefault(); snapshot(); deleteMixed(); draw(); return;
    }
    if ((e.key === "Delete" || e.key === "Backspace") && selectedWidgets.length && sel && !sel.ks.length && !selectedImage && !selectedModules.length) {
      e.preventDefault(); removeSelectedWidgets(); return;
    }
    if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === "d") {   // Ctrl+D duplicates the selected free card
      e.preventDefault();
      if (sel && !sel.ks.length && L.widgets[sel.c]) { snapshot(); duplicateWidget(sel.c); draw(); }
      else toast("Select a media item to duplicate (Ctrl+D).");
      return;
    }
    if (!sel) return;
    var c = findComp(sel.c);
    if (!c) return;
    if (e.key === "Delete" || e.key === "Backspace") {
      if (!sel.ks.length && (L.comp[c.Name] || {}).lock) { e.preventDefault(); toast("This module is locked."); return; }
      e.preventDefault(); snapshot();
      if (c.custom && sel.ks.length) { deleteModules(selectedModuleEntries().length ? selectedModuleEntries() : sel.ks.map(function (k) { return { c: c.Name, k: k }; })); }
      else if (sel.ks.length) { if (c.group) toCard(c.Name, sel.ks, c.base); else sel.ks.forEach(function (k) { setCtlHidden(c.Name, k, true); }); sel = { c: c.Name, ks: [] }; if (!findComp(c.Name)) sel = null; }
      else { if (L.widgets[c.Name]) deleteCanvasWidget(c.Name); else if (c.group) dropGroup(c.Name); else L.hide.components[c.Name] = true; sel = null; }
      draw();
      return;
    }
    var step = (snapStep > 1 ? snapStep : 1) * (e.shiftKey ? 5 : 1), dx = 0, dy = 0;   // Shift = 5x step
    if (e.key === "ArrowLeft") dx = -step; else if (e.key === "ArrowRight") dx = step;
    else if (e.key === "ArrowUp") dy = -step; else if (e.key === "ArrowDown") dy = step;
    if ((dx || dy) && (isMixed() || (!selectedModules.length && selExtra.length === 1 && selExtra[0].t === "text"))) {   // arrow keys nudge modules, frames, text boxes and graphs together
      var nudge = selectionItems().filter(function (it) { return !it.lock; });
      if (!nudge.length) return;
      e.preventDefault(); snapshot();
      nudge.forEach(function (it) { it.set(Math.max(-it.ax, it.x + dx), Math.max(-it.ay, it.y + dy)); });
      draw();
      return;
    }
    if ((dx || dy) && selectedModules.length) {   // arrow keys nudge the selected modules of free widgets
      e.preventDefault(); snapshot();
      selectedModules.forEach(function (m) {
        var card = L.widgets[m.c]; if (!card || isLockedMod(m.c, m.k)) return;
        var nd = rowNodeOf(m.c, m.k), p = card.positions[m.k] = Object.assign({}, card.positions[m.k] || {});
        var x0 = p.x != null ? Number(p.x) : (nd ? fnum(nd.style.left, 8) : 8), y0 = p.y != null ? Number(p.y) : (nd ? fnum(nd.style.top, 0) : 0);
        p.x = Math.max(-anchorX(m.c), x0 + dx); p.y = Math.max(-anchorY(m.c), y0 + dy);
      });
      draw();
      return;
    }
    if ((dx || dy) && !sel.ks.length) {   // arrow keys move the selected widget(s)
      var movers = (multiWidgets() ? selectedWidgets : [c.Name]).filter(function (m) { return !!findComp(m) && !(L.comp[m] || {}).lock; });
      if (!movers.length) return;
      e.preventDefault(); snapshot();
      movers.forEach(function (m) {
        var om = L.comp[m] || {};
        compOpt(m, "x", Math.max(0, (Number(om.x) || 0) + dx));
        compOpt(m, "y", Math.max(0, (Number(om.y) || 0) + dy));
      });
      draw();
    }
  }, true);

  // ---------- icon picker (local icon fonts from fontN components) ----------
  // Curated Font Awesome Free names -> code points; any other glyph can still be typed by code.
  var ICON_SETS = {
    solid: "house:f015 user:f007 users:f0c0 gear:f013 sliders:f1de volume-high:f028 volume-low:f027 volume-off:f026 volume-xmark:f6a9 microphone:f130 microphone-slash:f131 video:f03d video-slash:f4e2 camera:f030 play:f04b pause:f04c stop:f04d forward:f04e backward:f04a forward-step:f051 backward-step:f048 eject:f052 power-off:f011 lightbulb:f0eb wifi:f1eb bell:f0f3 lock:f023 unlock:f09c magnifying-glass:f002 star:f005 heart:f004 check:f00c xmark:f00d plus:f067 minus:f068 arrow-up:f062 arrow-down:f063 arrow-left:f060 arrow-right:f061 chevron-up:f077 chevron-down:f078 chevron-left:f053 chevron-right:f054 bars:f0c9 list:f03a calendar:f073 clock:f017 envelope:f0e0 phone:f095 trash:f1f8 pen:f304 download:f019 upload:f093 tv:f26c desktop:f108 laptop:f109 tablet:f3fa mobile:f3ce music:f001 headphones:f025 fire:f06d snowflake:f2dc sun:f185 moon:f186 cloud:f0c2 eye:f06e eye-slash:f070 circle-info:f05a triangle-exclamation:f071 circle-check:f058 circle-xmark:f057 circle-play:f144 rotate:f2f1 repeat:f363 shuffle:f074 shield:f132 key:f084 tower-broadcast:f519 network-wired:f6ff chart-line:f201 folder:f07b file:f15b thermometer:f2c9 door-open:f52b bolt:f0e7 fan:f863 plug:f1e6 expand:f065 compress:f066 circle:f111 square:f0c8 circle-dot:f192 spinner:f110 location-dot:f3c5 comments:f086 message:f27a share-nodes:f1e0 hand:f256 ellipsis:f141 ellipsis-vertical:f142 circle-half-stroke:f042",
    regular: "bell:f0f3 heart:f004 star:f005 user:f007 clock:f017 circle:f111 square:f0c8 eye:f06e calendar:f133 envelope:f0e0 comment:f075 file:f15b folder:f07b lightbulb:f0eb moon:f186 sun:f185 circle-check:f058 circle-xmark:f057 circle-play:f144 circle-pause:f28b circle-stop:f28d hand:f256 trash-can:f2ed bookmark:f02e image:f03e keyboard:f11c snowflake:f2dc window-maximize:f2d0",
    brands: "youtube:f167 apple:f179 windows:f17a android:f17b linux:f17c github:f09b spotify:f1bc bluetooth:f293 usb:f287 chromecast:f838 google:f1a0 microsoft:f3ca slack:f198 discord:f392 whatsapp:f232 facebook:f09a twitter:f099 instagram:f16d amazon:f270"
  };

  function iconSetFor(family) {
    var f = String(family || "").toLowerCase();
    var key = f.indexOf("brands") >= 0 ? "brands" : f.indexOf("regular") >= 0 ? "regular" : f.indexOf("solid") >= 0 ? "solid" : "";
    if (!key) return [];
    return ICON_SETS[key].split(" ").map(function (s) { var p = s.split(":"); return { name: p[0], code: p[1] }; });
  }

  var CODE_RANGES = [
    ["E000-F8FF", "Private use E000\u2013F8FF"],
    ["0021-00FF", "Latin 0021\u201300FF"],
    ["2000-2BFF", "Symbols 2000\u20132BFF"],
    ["F0000-FFFFD", "Supplementary PUA F0000\u2013FFFFD"]
  ];

  // Opens a modal; onPick(family, "U+XXXX") is called when an icon is chosen.
  // Two views: the curated catalog, and "All glyphs" (every code the font actually draws, paged).
  function openIconPicker(curFamily, onPick, retried) {
    var fonts = (G.getFonts && G.getFonts()) || [];
    // Fonts not loaded yet: fetch once, then reopen
    if (!fonts.length && !retried && G.reloadFonts) {
      G.reloadFonts().then(function () { openIconPicker(curFamily, onPick, true); });
      return;
    }
    var fam = curFamily && fonts.some(function (f) { return f.family === curFamily; }) ? curFamily : (fonts[0] && fonts[0].family) || "";
    var back = el("div", "qb-ipk-back"), box = el("div", "qb-ipk");
    var head = el("div", "qb-ipk-head"), head2 = el("div", "qb-ipk-head");
    var sel = el("select");
    fonts.forEach(function (f) { var o = el("option", null, f.family); o.value = f.family; sel.appendChild(o); });
    sel.value = fam;
    var viewSel = selectLite([["cat", "Catalog"], ["all", "All glyphs"]]);
    var q = el("input"); q.type = "search"; q.placeholder = "Search name";
    var man = el("input"); man.type = "text"; man.placeholder = "Code (e.g. f015)"; man.style.width = "120px";
    var useBtn = el("button", null, "Use code");
    var close = el("button", null, "Close");
    head.appendChild(sel); head.appendChild(viewSel); head.appendChild(q); head.appendChild(man); head.appendChild(useBtn); head.appendChild(close);
    // Paging bar (All glyphs view)
    var sizeSel = selectLite([["50", "50 / page"], ["100", "100 / page"], ["250", "250 / page"]]);
    sizeSel.value = "50";
    var rangeSel = selectLite(CODE_RANGES);
    var prev = el("button", null, "◀"), next = el("button", null, "▶");
    var jump = el("input"); jump.type = "text"; jump.placeholder = "Jump to code"; jump.style.width = "110px";
    var info = el("span", "small");
    [rangeSel, sizeSel, prev, info, next, jump].forEach(function (x) { head2.appendChild(x); });
    var grid = el("div", "qb-ipk-grid");
    box.appendChild(head); box.appendChild(head2); box.appendChild(grid); back.appendChild(box);

    var page = 0, glyphs = null;
    function done(code) { document.body.removeChild(back); onPick(sel.value, "U+" + code.toUpperCase()); }
    function cell(code, name) {
      var b = el("button", "qb-ipk-it"); b.title = name + " (" + code + ")";
      var g = el("span", "qb-ipk-g", String.fromCodePoint(parseInt(code, 16)));
      g.style.fontFamily = '"' + sel.value + '"';
      b.appendChild(g); b.appendChild(el("span", "qb-ipk-n", name));
      b.onclick = function () { done(code); };
      return b;
    }
    function fillCat() {
      grid.textContent = "";
      var items = iconSetFor(sel.value), t = q.value.trim().toLowerCase();
      if (!fonts.length) { grid.appendChild(el("p", "qb-hint", "No local fonts. Add font1, font2 ... code components.")); return; }
      if (!items.length) grid.appendChild(el("p", "qb-hint", "No catalog for this font. Use All glyphs or type a code above."));
      items.forEach(function (it) {
        if (t && it.name.indexOf(t) < 0) return;
        grid.appendChild(cell(it.code, it.name));
      });
    }
    function fillAll() {
      grid.textContent = "";
      if (!fonts.length) { grid.appendChild(el("p", "qb-hint", "No local fonts. Add font1, font2 ... code components.")); return; }
      var rg = rangeSel.value.split("-"), lo = parseInt(rg[0], 16), hi = parseInt(rg[1], 16);
      var size = +sizeSel.value || 50;
      function show(list) {
        var pages = Math.max(1, Math.ceil(list.length / size));
        page = Math.max(0, Math.min(pages - 1, page));
        var from = page * size;
        info.textContent = (page + 1) + " / " + pages + "  (" + list.length + " codes)";
        prev.disabled = page <= 0; next.disabled = page >= pages - 1;
        grid.textContent = "";
        for (var i = from; i < Math.min(list.length, from + size); i++) {
          var h = list[i].toString(16).toUpperCase();
          grid.appendChild(cell(h, h));
        }
        glyphs = list;
      }
      var all = [];
      for (var c = lo; c <= hi; c++) all.push(c);
      show(all);
    }
    function fill() {
      var all = viewSel.value === "all";
      head2.style.display = all ? "" : "none";
      q.style.display = all ? "none" : "";
      if (all) fillAll(); else fillCat();
    }
    sel.onchange = function () { glyphs = null; page = 0; fill(); };
    viewSel.onchange = function () { page = 0; fill(); };
    sizeSel.onchange = function () { page = 0; fillAll(); };
    rangeSel.onchange = function () { page = 0; fillAll(); };
    prev.onclick = function () { page--; fillAll(); };
    next.onclick = function () { page++; fillAll(); };
    jump.onchange = function () {
      var c = parseInt(jump.value.replace(/[^0-9a-f]/gi, ""), 16);
      if (!glyphs || isNaN(c)) return;
      var i = 0; while (i < glyphs.length && glyphs[i] < c) i++;
      page = Math.floor(i / (+sizeSel.value || 50)); fillAll();
    };
    q.oninput = fillCat;
    useBtn.onclick = function () { var c = man.value.replace(/[^0-9a-f]/gi, ""); if (c.length >= 2) done(c); };
    close.onclick = function () { document.body.removeChild(back); };
    back.onclick = function (e) { if (e.target === back) document.body.removeChild(back); };
    document.body.appendChild(back);
    fill();
  }

  function selectLite(pairs) {
    var s = el("select");
    pairs.forEach(function (p) { var o = el("option", null, p[1]); o.value = p[0]; s.appendChild(o); });
    return s;
  }

  async function uploadControlImageFile(file) {
    var target = controlImageTarget; controlImageTarget = null;
    if (!file || !target) return;
    var type = file.type || (/\.svg$/i.test(file.name) ? "image/svg+xml" : "");
    if (!/^image\/(png|jpeg|gif|webp|svg\+xml)$/.test(type) || file.size > 1048576) {
      toast("Use PNG, JPG, GIF, WebP or SVG up to 1 MB."); return;
    }
    var ext = type === "image/jpeg" ? "jpg" : type === "image/svg+xml" ? "svg" : type.split("/")[1];
    try {
      var url = await uploadAsset(file, type, ext);
      snapshot(); ctlOpt(target.c, target.k, target.key, url); draw();
      toast((target.key === "onImage" ? "ON" : "OFF") + " image uploaded to the Core.");
    } catch (e) { toast("Button image upload failed: " + (e && e.message ? e.message : String(e))); }
  }

  // ===========================================================
  // UCI import (Q-SYS Designer .uci -> one canvas widget)
  // Every UCI control becomes a module of a canvas widget. widget.uci keeps the list of items, so the
  // Code Name / control of each item can be changed later (Objects > select the widget > "UCI bindings").
  // Items whose Code Name is not found stay in widget.uci (not drawn) until they are bound.
  // ===========================================================
  var UCI_BUTTON = { 1: "toggle", 2: "momentary", 3: "trigger", 4: "trigger", 5: "trigger", 6: "trigger", 7: "statetrigger" };
  var UCI_VIS = { 1: "fader", 2: "knob", 3: "button", 4: "text", 5: "meter", 6: "indicator", 10: "listbox", 11: "combobox" };
  var UCI_UNIT = { 0: "db", 1: "hz", 2: "float", 3: "integer", 4: "pan", 5: "percent", 6: "position", 7: "seconds" };

  // Minimal MS-NRBF reader (only what a .uci needs)
  function UciRef(id) { this.id = id; }
  function UciReader(buf) {
    this.v = new DataView(buf); this.u8 = new Uint8Array(buf); this.p = 0;
    this.objs = {}; this.classes = {}; this.td = new TextDecoder("utf-8");
  }
  UciReader.prototype = {
    b: function () { return this.u8[this.p++]; },
    i32: function () { var x = this.v.getInt32(this.p, true); this.p += 4; return x; },
    vlq: function () { var n = 0, sh = 0, c; do { c = this.b(); n |= (c & 127) << sh; sh += 7; } while (c & 128); return n; },
    str: function () { var n = this.vlq(), s = this.td.decode(this.u8.subarray(this.p, this.p + n)); this.p += n; return s; },
    prim: function (t) {
      var v = this.v, p = this.p, r;
      switch (t) {
        case 1: this.p += 1; return !!this.u8[p];
        case 2: this.p += 1; return this.u8[p];
        case 3: this.p += 1; return String.fromCharCode(this.u8[p]);
        case 6: this.p += 8; return v.getFloat64(p, true);
        case 7: this.p += 2; return v.getInt16(p, true);
        case 8: this.p += 4; return v.getInt32(p, true);
        case 9: case 12: case 13: case 17: this.p += 8; return Number(v.getBigInt64(p, true));
        case 10: this.p += 1; return v.getInt8(p);
        case 11: this.p += 4; return v.getFloat32(p, true);
        case 14: this.p += 2; return v.getUint16(p, true);
        case 15: this.p += 4; return v.getUint32(p, true);
        case 16: this.p += 8; return Number(v.getBigUint64(p, true));
        case 18: return this.str();
      }
      throw new Error("primitive type " + t);
    },
    memberTypes: function (n) {
      var bt = [], ex = [], i, t;
      for (i = 0; i < n; i++) bt.push(this.b());
      for (i = 0; i < n; i++) {
        t = bt[i];
        if (t === 0 || t === 7) ex.push(this.b());
        else if (t === 3) ex.push(this.str());
        else if (t === 4) { ex.push(this.str()); this.i32(); }
        else ex.push(null);
      }
      return bt.map(function (b, k) { return [b, ex[k]]; });
    },
    members: function (o, names, types) {
      for (var i = 0; i < names.length; i++) o[names[i]] = types[i][0] === 0 ? this.prim(types[i][1]) : this.rec();
    },
    items: function (arr, len, getter) {
      while (arr.length < len) {
        var x = getter();
        if (x && x.nulls) { for (var k = 0; k < x.nulls; k++) arr.push(null); } else arr.push(x);
      }
    },
    rec: function (rt) {
      if (rt === undefined) rt = this.b();
      var id, name, n, names, types, o, i, arr;
      switch (rt) {
        case 0: this.p += 16; return null;
        case 12: this.i32(); this.str(); return this.rec();
        case 6: id = this.i32(); o = this.str(); this.objs[id] = o; return o;
        case 9: return new UciRef(this.i32());
        case 10: return null;
        case 13: return { nulls: this.b() };
        case 14: return { nulls: this.i32() };
        case 8: return this.prim(this.b());
        case 11: return "END";
        case 2: case 3: case 4: case 5:
          id = this.i32(); name = this.str(); n = this.i32(); names = [];
          for (i = 0; i < n; i++) names.push(this.str());
          types = (rt === 4 || rt === 5) ? this.memberTypes(n) : names.map(function () { return [1, null]; });
          if (rt === 3 || rt === 5) this.i32();
          o = { $cls: name }; this.classes[id] = [name, names, types]; this.objs[id] = o;
          this.members(o, names, types); return o;
        case 1: {
          id = this.i32(); var meta = this.classes[this.i32()];
          o = { $cls: meta[0] }; this.classes[id] = meta; this.objs[id] = o;
          this.members(o, meta[1], meta[2]); return o;
        }
        case 15: case 16: case 17:
          id = this.i32(); n = this.i32(); arr = []; this.objs[id] = arr;
          if (rt === 15) { var pt = this.b(); for (i = 0; i < n; i++) arr.push(this.prim(pt)); }
          else this.items(arr, n, this.rec.bind(this));
          return arr;
        case 7: {
          id = this.i32(); var at = this.b(), rank = this.i32(), tot = 1;
          for (i = 0; i < rank; i++) tot *= this.i32();
          if (at >= 3 && at <= 5) for (i = 0; i < rank; i++) this.i32();
          var bt = this.b(), ex = null;
          if (bt === 0 || bt === 7) ex = this.b(); else if (bt === 3) ex = this.str(); else if (bt === 4) { ex = this.str(); this.i32(); }
          arr = []; this.objs[id] = arr;
          this.items(arr, tot, bt === 0 ? this.prim.bind(this, ex) : this.rec.bind(this));
          return arr;
        }
      }
      throw new Error("unsupported record " + rt);
    },
    parse: function () {
      this.rec();
      for (;;) { var x; try { x = this.rec(); } catch (e) { break; } if (x === "END") break; }
      return this;
    },
    get: function (v) { return v instanceof UciRef ? this.objs[v.id] : v; }
  };

  // Read the complete UCI document: Panel -> Page -> Layer -> Element.
  // The first importer only extracted controls and discarded the actual layer/page tree.
  async function uciReadDocument(file) {
    var raw = await new Response(file.stream().pipeThrough(new DecompressionStream("gzip"))).arrayBuffer();
    var rd = new UciReader(raw).parse();
    function R(v) { return rd.get(v); }
    function E(v) { v = R(v); return v && typeof v === "object" && "value__" in v ? v.value__ : v; }
    function arr(listRef) {
      var list = R(listRef);
      if (list && list.items !== undefined) list = R(list.items);
      if (Array.isArray(list)) return list.map(R).filter(Boolean);
      var a = list && R(list._items);
      return Array.isArray(a) ? a.slice(0, Math.max(0, Number(list._size) || a.length)).map(R).filter(Boolean) : [];
    }
    function num(v, d) { v = Number(v); return isFinite(v) ? v : d; }
    function color(v) {
      v = Number(v); if (!isFinite(v)) return "";
      var a = (v >>> 24) & 255, r = (v >>> 16) & 255, g = (v >>> 8) & 255, b = v & 255;
      return (a < 255 ? "rgba(" + r + "," + g + "," + b + "," + (a / 255).toFixed(3) + ")" : "#" + [r,g,b].map(function(x){return x.toString(16).padStart(2,"0");}).join(""));
    }
    function element(it, layerName, index) {
      if (!it) return null;
      var sp = R(it._spec), pos = R(it._Position) || {}, size = R(it._Size) || {};
      var cls = String(it.$cls || "");
      var control = !!sp;
      var id = control ? String(R(sp._Name) || ("Control " + (index + 1))) : (String(R(it._Label) || "") || cls.split(".").pop() + " " + (index + 1));
      var vs = E(it._VisualStyle), kind = control ? (UCI_VIS[vs] || "text") : (cls.split(".").pop() || "graphic").toLowerCase();
      if (control && layerName.toLowerCase() === "knobs" && kind === "text") kind = "knob";
      if (control && layerName.toLowerCase() === "indicators") kind = "indicator";
      var label = String(R(it._Label) || (sp && R(sp._Name)) || "");
      var ha = E(it._HorizontalTextAlignment); if (ha == null) ha = E(it._HorizontalAlignment);
      var va = E(it._VerticalTextAlignment); if (va == null) va = E(it._VerticalAlignment);
      var wt = E(it._Weight);
      var sty = {
        // Q-SYS exposes three distinct colors here: Background, Text and Fill.
        // Do not use _Color as a text-color fallback: it is the control Fill Color.
        bg: color(E(it._BackgroundColor)), fg: color(E(it._TextColor)),
        fillColor: color(E(it._Color)), stroke: color(E(it._StrokeColor)), strokeWidth: num(E(it._StrokeWidth), 0),
        fontSize: num(E(it._FontSize), 14), weight: Number(wt) === 1 ? "bold" : "normal", font:String(R(it._Font)||""), face:String(R(it._Face)||""),
        icon:String(R(it._IconString)||""), iconColor:color(E(it._IconColor)), iconType:E(it._IconType),
        onImage:String(R(it._OnImageEncodedString)||""), offImage:String(R(it._OffImageEncodedString)||""),
        buttonStringDown:String(R(it._ButtonStringDown)||""), buttonVisual:E(it._ButtonVisualStyle),
        align: ({0:"left",1:"center",2:"right"})[ha] || "left", valign: ({0:"top",1:"center",2:"bottom"})[va] || "top",
        radius: num(E(it._CornerRadius), 0), padding: num(E(it._Padding), 0),
        fill: E(it._Fill), visual: vs, fader: E(it._FaderStyle), meter: E(it._MeterStyle),
        button: E(it._ButtonStyle), textbox: E(it._TextBoxStyle),
        shape: cls.split(".").pop().toLowerCase(),
        hidden: !!E(it._IsHidden), locked: !!E(it._IsLocked), enabled: E(it._Enabled) !== false,
        value: R(it._Value), unit: sp ? E(sp._ControlUnit) : null,
        indicator: sp ? E(sp._IndicatorType) : null,
        buttonPresentation: sp ? E(sp._ButtonPresentation) : null,
        textType: sp ? E(sp._TextType) : null,
        textboxVisible: E(it._IsTextboxVisible) !== false,
        capHeight: num(E(it._CapHeight), 0), capRadius: num(E(it._CapRadius), 0),
        slotWidth: num(E(it._SlotWidth), 0), slotRadius: num(E(it._SlotRadius), 0),
        labelColor: color(E(it._Color)),
        className: cls
      };
      var x = num(pos._x,0), y = num(pos._y,0), w = num(size._width, 120), h = num(size._height, 40), regionPoints = [];
      if (kind === "region") {
        regionPoints = arr(it._Points).map(function(p){return {x:num(p._x,0),y:num(p._y,0)};});
        if (regionPoints.length >= 3) {
          var minPX=Math.min.apply(null,regionPoints.map(function(p){return p.x;})), maxPX=Math.max.apply(null,regionPoints.map(function(p){return p.x;}));
          var minPY=Math.min.apply(null,regionPoints.map(function(p){return p.y;})), maxPY=Math.max.apply(null,regionPoints.map(function(p){return p.y;}));
          x += minPX; y += minPY; w = maxPX-minPX; h = maxPY-minPY;
          regionPoints = regionPoints.map(function(p){return {x:p.x-minPX,y:p.y-minPY};});
          sty.regionPoints = regionPoints;
        }
      }
      if (w <= 0 || h <= 0) return null;
      var sub = "";
      if (kind === "button") sub = UCI_BUTTON[E(sp && sp._ButtonPresentation)] || "trigger";
      else if (kind === "indicator") sub = ({2:"readout",3:"status"})[E(sp && sp._IndicatorType)] || "led";
      else if (kind === "text") sub = (E(sp && sp._TextType) === 0 && E(sp && sp._IndicatorType) !== 2) ? "textbox" : "readonly";
      return { id:id, kind:kind, sub:sub, unit:UCI_UNIT[E(sp && sp._ControlUnit)] || "", label:label, x:x, y:y, w:w, h:h,
        layer:layerName, control:control, style:sty, sourceClass:cls };
    }
    var panel = Object.keys(rd.objs).map(function(k){return rd.objs[k];}).filter(function(o){return o && o.$cls === "QSC.QSys.Design.WebPanels.Panel";})[0];
    if (!panel) throw new Error("UCI Panel not found");
    var pages = arr(panel._Pages).map(function(pg, pi) {
      var page = { name:String(R(pg._Title) || R(pg._Name) || R(pg.Name) || ("Page " + (pi+1))), background:color(E(pg._Color)), layers:[] };
      arr(pg._Layers).forEach(function(layerObj, li) {
        var layerName = String(R(layerObj._Name) || ("Layer " + (li+1)));
        var layer = { name:layerName, hidden:!!R(layerObj._IsHidden), locked:!!R(layerObj._IsLocked), items:[] };
        var children = R(layerObj._Children);
        arr(children && children.items).forEach(function(it, ei) {
          var v = element(it, layerName, ei); if (v) layer.items.push(v);
        });
        page.layers.push(layer);
      });
      return page;
    });
    return { title:String(R(panel._Title) || file.name || "Imported UCI"), width:num(R(panel._HorizontalResolution2),1920), height:num(R(panel._VerticalResolution2),1080), pages:pages };
  }

  // Real Code Names currently known to the Builder: [{ name, controls: [names] }]
  function uciNames() {
    return real.map(function (c) { return { name: c.Name, controls: (c.controls || []).map(function (k) { return k.Name; }) }; });
  }

  // Control of a Code Name for a UCI item: the hint name, else a usual one, else the only / first control
  function uciPick(base, hint) {
    var rc = realOf(base), pref = [String(hint || "").toLowerCase(), "value", "position", "string", "state", "gain", "mute", "level"];
    if (!rc || !rc.controls.length) return "";
    var names = rc.controls.map(function (k) { return k.Name; }), i, j;
    for (i = 0; i < pref.length; i++) {
      for (j = 0; j < names.length; j++) if (pref[i] && names[j].toLowerCase() === pref[i]) return names[j];
    }
    return names.slice().sort()[0];
  }

  // Match a UCI control name (case-insensitive): a Code Name of that name, else a control of that name
  function uciMatch(id, list) {
    var key = id.toLowerCase(), i, j;
    for (i = 0; i < list.length; i++) {
      if (list[i].name.toLowerCase() === key && list[i].controls.length) return { base: list[i].name, ctl: uciPick(list[i].name, id) };
    }
    for (i = 0; i < list.length; i++) {
      for (j = 0; j < list[i].controls.length; j++) if (list[i].controls[j].toLowerCase() === key) return { base: list[i].name, ctl: list[i].controls[j] };
    }
    return null;
  }

  // Detect common embedded image encodings used by Q-SYS UCI control states.
  function decodeUciImage(value) {
    var raw = String(value || "").trim();
    if (!raw) return null;
    var dataMatch = /^data:image\/(png|jpeg|gif|webp|svg\+xml);base64,([A-Za-z0-9+/=\s]+)$/i.exec(raw);
    if (dataMatch) return { type: "image/" + dataMatch[1].toLowerCase(), b64: dataMatch[2].replace(/\s+/g, "") };
    if (/^https?:\/\//i.test(raw) || /^\/(?:assets|media|design)\//i.test(raw) || /^(?:\.\.\/|\.\/)?assets\//i.test(raw)) return { url: raw };
    var b64 = raw.replace(/\s+/g, "");
    if (b64.length < 80 || !/^[A-Za-z0-9+/]+={0,2}$/.test(b64)) return null;
    try {
      var bin = atob(b64), head = Array.prototype.slice.call(bin, 0, 16).map(function(ch){return ch.charCodeAt(0);});
      var type = "";
      if (head.slice(0,8).join(",") === "137,80,78,71,13,10,26,10") type = "image/png";
      else if (head[0] === 255 && head[1] === 216 && head[2] === 255) type = "image/jpeg";
      else if (bin.slice(0,6) === "GIF87a" || bin.slice(0,6) === "GIF89a") type = "image/gif";
      else if (bin.slice(0,4) === "RIFF" && bin.slice(8,12) === "WEBP") type = "image/webp";
      else if (/^\s*(?:<\?xml[^>]*>\s*)?<svg[\s>]/i.test(atob(b64.slice(0, Math.min(b64.length, 1024)))) || /PHN2Zy/i.test(b64.slice(0, 100))) type = "image/svg+xml";
      if (!type) return null;
      return { type: type, b64: b64 };
    } catch (e) { return null; }
  }
  async function storeUciImage(value) {
    var decoded = decodeUciImage(value); if (!decoded) return "";
    if (decoded.url) return decoded.url;
    var raw = atob(decoded.b64), bytes = new Uint8Array(raw.length);
    for (var i = 0; i < raw.length; i++) bytes[i] = raw.charCodeAt(i);
    var ext = decoded.type === "image/jpeg" ? "jpg" : decoded.type === "image/svg+xml" ? "svg" : decoded.type.split("/")[1];
    return await uploadAsset(new Blob([bytes], { type: decoded.type }), decoded.type, ext);
  }

  // Widget kind and options of one UCI control (w, h = frame size in px)
  function uciOpts(u, w, h) {
    var kind = { button: u.sub, knob: "slider", text: u.sub, combobox: "combobox", listbox: "listbox", fader: "slider", meter: "meter", indicator: u.sub }[u.kind] || "readout";
    var o = { kind: kind, note: ("uci:" + u.id).slice(0, 160), hideLabel: false };
    if (u.label) o.label = String(u.label).slice(0, 100);
    if (u.style && u.style.locked) o.locked = true;
    if (u.kind === "button") {
      if (u.label) o.onLabel = o.offLabel = u.label.slice(0, 24);
      if (u.style && u.style.fillColor) o.onColor = u.style.fillColor;
      if (u.style && u.style.bg && u.style.fillColor) o.offColor = u.style.bg;
      if (u.style && u.style.onImage) o.onImage = u.style.onImage;
      if (u.style && u.style.offImage) o.offImage = u.style.offImage;
    } else o.hideLabel = true;
    if ((kind === "slider" || kind === "meter") && u.style && u.style.fillColor) o.color = u.style.fillColor;
    if ((kind === "slider" || kind === "meter") && h > w) { o.orient = "vertical"; o.sliderLen = Math.max(40, Math.min(1000, h - 36)); }
    if (u.kind === "knob") { o.orient = "knob"; o.numType = u.unit === "integer" ? "int" : "float"; o.decimals = u.unit === "integer" ? 0 : (u.unit === "db" ? 1 : 2); }
    if (u.style && u.style.textboxVisible === false) o.hideValue = true;
    return o;
  }

  // Place an item into its widget (base / ctl) or take it out. Geometry and options travel with the item,
  // so a later re-binding never loses the position or the settings. entry.pos is absolute while the item is not placed.
  function uciBind(wid, e, base, ctl) {
    var card = L.widgets[wid];
    if (!card) return false;
    var ax = anchorX(wid), ay = anchorY(wid), pos = e.pos, opts = e.opts;
    if (e.on) {   // take it out of its current module
      var old = e.base + "::" + e.ctl, p = card.positions[old];
      if (p) pos = Object.assign({}, p, { x: (Number(p.x) || 0) + ax, y: (Number(p.y) || 0) + ay });
      if (L.ctl[wid] && L.ctl[wid][old]) opts = L.ctl[wid][old];
      removeModuleControls(wid, e.base, [e.ctl]);
      if (L.ctl[wid]) { delete L.ctl[wid][old]; if (!keys(L.ctl[wid]).length) delete L.ctl[wid]; }
      if (L.hide.controls[wid]) { delete L.hide.controls[wid][old]; if (!keys(L.hide.controls[wid]).length) delete L.hide.controls[wid]; }
      e.on = false;
    }
    e.base = base; e.ctl = ctl;
    var rc = base && ctl ? realOf(base) : null, alias = base + "::" + ctl;
    var exists = !!rc && rc.controls.some(function (k) { return k.Name === ctl; });
    var taken = exists && (!!card.positions[alias] || card.modules.some(function (m) { return m.base === base && has(m.controls, ctl); }));
    if (!exists || taken) { e.pos = pos; e.opts = opts; return false; }
    var mod = card.modules.filter(function (m) { return m.base === base; })[0];
    if (!mod) { mod = { base: base, controls: [] }; card.modules.push(mod); }
    mod.controls.push(ctl);
    var rel = Object.assign({}, pos || {});
    if (pos) { rel.x = (Number(pos.x) || 0) - ax; rel.y = (Number(pos.y) || 0) - ay; }
    card.positions[alias] = rel;
    if (opts && keys(opts).length) (L.ctl[wid] = L.ctl[wid] || {})[alias] = opts;
    if (e.style && e.style.hidden) setCtlHidden(wid,alias,true);
    delete e.pos; delete e.opts;
    e.on = true;
    return true;
  }

  // Move one module of a canvas widget to another Code Name / control (position and settings stay)
  function rebindModule(wid, oldBase, oldCtl, nb, nc) {
    var card = L.widgets[wid], rc = realOf(nb);
    if (!card) return false;
    if (!rc || !rc.controls.some(function (k) { return k.Name === nc; })) { toast("Not found: " + nb + " / " + nc); return false; }
    var oa = oldBase + "::" + oldCtl, na = nb + "::" + nc;
    if (oa === na) return false;
    if (card.positions[na] || card.modules.some(function (m) { return m.base === nb && has(m.controls, nc); })) { toast("Already in this widget: " + na); return false; }
    var pos = card.positions[oa], opts = L.ctl[wid] && L.ctl[wid][oa];
    removeModuleControls(wid, oldBase, [oldCtl]);
    if (L.ctl[wid]) delete L.ctl[wid][oa];
    var mod = card.modules.filter(function (m) { return m.base === nb; })[0];
    if (!mod) { mod = { base: nb, controls: [] }; card.modules.push(mod); }
    mod.controls.push(nc);
    if (pos) card.positions[na] = pos;
    if (opts) (L.ctl[wid] = L.ctl[wid] || {})[na] = opts;
    if (L.ctl[wid] && !keys(L.ctl[wid]).length) delete L.ctl[wid];
    (card.uci || []).forEach(function (e) { if (e.on && e.base === oldBase && e.ctl === oldCtl) { e.base = nb; e.ctl = nc; } });
    selectedModules = selectedModules.map(function (m) { return m.c === wid && m.k === oa ? { c: wid, k: na } : m; });
    if (sel && sel.c === wid) sel.ks = sel.ks.map(function (k) { return k === oa ? na : k; });
    return true;
  }

  // Import the real page/layer tree as independent, editable canvas layers.
  // Each object keeps its original geometry/style; matching controller objects are live-bound when possible.
  async function importUci(file) {
    if (!file) return;
    try {
      var doc = await uciReadDocument(file);
      var total = doc.pages.reduce(function(n,p){return n+p.layers.reduce(function(a,l){return a+l.items.length;},0);},0);
      if (!total) throw new Error("No supported objects found in the UCI pages/layers");
      var ans = window.prompt("Scale of imported UCI geometry (1 = original coordinates)", "1");
      if (ans === null) return;
      var S = Number(ans) > 0 ? Number(ans) : 1;
      // Layers hidden in the .uci are imported as hidden by default; offer to show them all
      var hiddenCount = doc.pages.reduce(function(n,p){return n+p.layers.filter(function(l){return l.hidden;}).length;},0);
      var showHidden = hiddenCount > 0 && window.confirm(hiddenCount + " layer(s) are hidden in this UCI.\nOK = import them as visible, Cancel = keep them hidden.");
      // Save embedded ON/OFF artwork as Core assets so the shared layout stays small.
      var imageCount = 0;
      for (var pidx = 0; pidx < doc.pages.length; pidx++) {
        for (var lidx = 0; lidx < doc.pages[pidx].layers.length; lidx++) {
          var uitems = doc.pages[pidx].layers[lidx].items;
          for (var uidx = 0; uidx < uitems.length; uidx++) {
            var us = uitems[uidx].style; if (!us) continue;
            for (var stateIdx = 0; stateIdx < 2; stateIdx++) {
              var imageKey = stateIdx === 0 ? "onImage" : "offImage";
              if (!us[imageKey]) continue;
              try { var storedImage = await storeUciImage(us[imageKey]); if (storedImage) { us[imageKey] = storedImage; imageCount++; } }
              catch (imageErr) { console.warn("UCI state image import failed", uitems[uidx].id, imageKey, imageErr); }
            }
          }
        }
      }
      snapshot();
      // Add imported UCI pages to the existing Page / View tree.
      var pageMap = [], stamp = Date.now().toString(36);
      doc.pages.forEach(function(up, pi) {
        var importedPageName = String(up.name || ("Page " + (pi + 1))).trim() || ("Page " + (pi + 1));
        var studioSkin = (L.page.skin || "studio") === "studio";
        var pg = { id:"uci-page-" + Date.now().toString(36) + "-" + pi, name:importedPageName, background:studioSkin ? "" : (up.background || ""), views:[] };
        L.structure.pages.push(pg); pageMap.push(pg);
        if (!studioSkin && up.background && /^(#[0-9a-f]{6}|rgba?\([^)]*\))$/i.test(up.background)) {
          L.uciPageBackgrounds = L.uciPageBackgrounds || {};
          L.uciPageBackgrounds[pg.id] = up.background;
        }
      });
      var count = 0, layerCount = 0, bound = 0, boundAliases = {}, maxX = doc.width * S, maxY = doc.height * S;
      doc.pages.forEach(function(up, pi) {
        var pg = pageMap[pi];
        up.layers.forEach(function(ul, li) {
          var vw = pg.views[0];
          if (!vw) { vw = { id:"uci-layer-" + stamp + "-" + pi, name:"Layer 1", overlays:[] }; pg.views.push(vw); }
          var bounds = { minX: Infinity, minY: Infinity, maxX: 0, maxY: 0 };
          ul.items.forEach(function(u){ var x=Math.round(u.x*S), y=Math.round(u.y*S), w=Math.max(4,Math.round(u.w*S)), h=Math.max(4,Math.round(u.h*S)); bounds.minX=Math.min(bounds.minX,x); bounds.minY=Math.min(bounds.minY,y); bounds.maxX=Math.max(bounds.maxX,x+w); bounds.maxY=Math.max(bounds.maxY,y+h); });
          if (!isFinite(bounds.minX)) { bounds.minX=0; bounds.minY=0; }
          var layerX=Math.max(0,bounds.minX), layerY=Math.max(0,bounds.minY);
          var layerW=Math.max(MIN_W,bounds.maxX-layerX), layerH=Math.max(MIN_H,bounds.maxY-layerY);
          var id = newWidget(layerX,layerY), card = L.widgets[id];
          card.uci = []; var layerItems = [], layerBound = 0, bindList = uciNames();
          ul.items.forEach(function(u, ui) {
            var w = Math.max(4, Math.round(u.w*S)), h = Math.max(4, Math.round(u.h*S)), x = Math.round(u.x*S), y = Math.round(u.y*S);
            maxX = Math.max(maxX, x+w); maxY = Math.max(maxY, y+h);
            var entry = { id:u.id, kind:u.kind+(u.sub?" / "+u.sub:""), base:"", ctl:"", on:false,
              pos:{x:x,y:y,width:w,height:h}, opts:uciOpts(u,w,h), style:u.style, control:!!u.control };
            card.uci.push(entry);
            layerItems.push({ id:id+"-uci-"+(ui+1), text:u.label || (u.control ? u.id : ""), x:x-layerX, y:y-layerY, width:w, height:h,
              uci:true, uciId:u.id, uciKind:u.kind, uciControl:u.control, uciStyle:u.style, uciClass:u.sourceClass,
              protected:true, lock:!!ul.locked || !!(u.style && u.style.locked) });
            if (u.control) { var match=uciMatch(u.id,bindList), alias=match ? match.base+"::"+match.ctl : "";
              if(match && !boundAliases[alias] && !inGroup(match.base,match.ctl) && uciBind(id,entry,match.base,match.ctl)) {
                boundAliases[alias]=true; layerBound++;
                if (u.style && u.style.hidden) setCtlHidden(id,alias,true);
              }
            }
          });
          card.texts = layerItems;
          bound += layerBound;
          var co = L.comp[id] = Object.assign({},L.comp[id],{ title:ul.name, hideTitle:true,noFrame:true,noCollapse:true,x:layerX,y:layerY,width:layerW,height:layerH,z:100+layerCount,uciLayer:true,uciPage:pg.id,uciLayerName:ul.name,lock:!!ul.locked });
          // UCI Page -> Builder Page; UCI Layer -> Builder Layer. Objects remain children of that Layer.
          L.structure.assignments[id] = { pageId:pg.id,viewId:vw.id,overlayId:"" };
          if (ul.hidden && !showHidden) L.hide.components[id] = true;
          count += layerItems.length; layerCount++;
        });
        if (!pg.views.length) pg.views.push({id:"uci-layer-"+stamp+"-"+pi+"-empty",name:"Layer 1",overlays:[]});
      });
      pageMap.forEach(function(pg){ if(pg.id===pageMap[0].id){activePageId=pg.id;activeViewId=pg.views[0] ? pg.views[0].id : "";activeOverlayId="";} });
      // Preserve the resolution stored in the UCI panel (e.g. exactly 1920 x 1080).
      // Object extents must not silently enlarge the page by the old 24 px safety margin.
      pageOpt("canvasWidth", Math.max(320, Math.round(doc.width * S)));
      pageOpt("canvasHeight", Math.max(240, Math.round(doc.height * S)));
      openSec.uci = true; selectedModules=[];selExtra=[];selectedImage=null;selectedWidgets=[];sel=null;
      V_=buildView(); draw();
      toast("UCI imported: "+doc.pages.length+" page(s), "+layerCount+" layer(s), "+count+" object(s), "+bound+" browser-bound control(s), "+imageCount+" state image(s).");
    } catch (err) { toast("UCI import failed: " + (err && err.message ? err.message : String(err))); }
  }

  // Properties of a canvas widget made from a .uci: one row per item, CodeName / control can be changed at any time
  function drawUciBindings(pane, wid) {
    var card = L.widgets[wid];
    if (!card || !Array.isArray(card.uci) || !card.uci.length) return;
    var bindItems = card.uci.filter(function(e){return e.control;});
    if (!bindItems.length) return;
    var unbound = bindItems.filter(function (e) { return !e.on; }).length;
    var b = section(pane, "uci", "UCI bindings (" + bindItems.length + (unbound ? ", " + unbound + " not bound" : "") + ")");
    var dl = el("datalist"); dl.id = "qb-uci-codenames";
    real.forEach(function (c) { var o = el("option"); o.value = c.Name; dl.appendChild(o); });
    b.appendChild(dl);
    b.appendChild(el("p", "qb-hint", "Items are matched by name (Control_1 = Code Name Control_1). Change the Code Name and the control of any item here; position and settings stay."));
    b.appendChild(btnRow([{ t: "Auto-bind unbound items (" + unbound + ")", off: !unbound, fn: function () {
      var list = uciNames();
      bindItems.forEach(function (e) { if (!e.on) { var m = uciMatch(e.id, list); if (m && !inGroup(m.base,m.ctl)) uciBind(wid, e, m.base, m.ctl); } });
    } }]));
    bindItems.forEach(function (e) {
      var placed = e.on && card.modules.some(function (m) { return m.base === e.base && has(m.controls, e.ctl); });
      var rc = e.base ? realOf(e.base) : null, ok = placed && !!rc && rc.controls.some(function (k) { return k.Name === e.ctl; });
      var row = el("div", "qb-uci-row");
      row.appendChild(el("div", "qb-uci-n", e.id + " \u00B7 " + e.kind + " \u00B7 " + (ok ? "OK" : (!e.base && !e.ctl ? "not bound" : (placed ? "source not found" : "not placed")))));
      var two = el("div", "qb-two");
      var iBase = text(e.base, function (v) {
        v = v.trim();
        var next = realOf(v) ? (realOf(v).controls.some(function (k) { return k.Name === e.ctl; }) ? e.ctl : uciPick(v, e.id)) : "";
        uciBind(wid, e, v, next);
      }, "Code Name");
      iBase.setAttribute("list", dl.id);
      var ctlNamesOf = rc ? rc.controls.map(function (k) { return k.Name; }).sort() : null, iCtl;
      if (ctlNamesOf) iCtl = selectOf([["", "(choose control)"]].concat(ctlNamesOf.map(function (k) { return [k, k]; })), e.ctl, function (v) { uciBind(wid, e, e.base, v); });
      else iCtl = text(e.ctl, function (v) { uciBind(wid, e, e.base, v.trim()); }, "control");
      two.appendChild(iBase); two.appendChild(iCtl);
      row.appendChild(two);
      b.appendChild(row);
    });
  }

  // Properties of one module of a canvas widget: the Code Name / control it shows can be changed
  function drawSourceBinding(pane, wid, alias) {
    var at = String(alias).indexOf("::");
    if (!L.widgets[wid] || at < 0) return;
    var base = alias.slice(0, at), ctl = alias.slice(at + 2), rc = realOf(base);
    var b = section(pane, "c-source", "Source (Code Name / control)", false);
    var MANUAL = "__manual__";
    var cnOpts = real.map(function (c) { return [c.Name, c.Name]; });
    if (!rc) cnOpts.unshift([base, base]);
    cnOpts.unshift(["", "(select component)"]);
    cnOpts.push([MANUAL, "Type a name…"]);
    var iBase = selectOf(cnOpts, base, function (v) {
      if (v === MANUAL) { v = window.prompt("Name", ""); if (v == null) { drawSourceBinding(pane, wid, alias); return; } }
      v = String(v).trim();
      if (!v || v === base) return;
      var target = realOf(v);
      if (!target) { toast("Code Name not found: " + v); return; }
      var nc = target.controls.some(function (k) { return k.Name === ctl; }) ? ctl : uciPick(v, ctl);
      if (!nc) { toast(v + " has no controls."); return; }
      rebindModule(wid, base, ctl, v, nc);
    });
    b.appendChild(fld("Code Name", iBase));
    var names = rc ? rc.controls.map(function (k) { return k.Name; }).sort() : [ctl];
    b.appendChild(fld("Control", selectOf(names.map(function (k) { return [k, k]; }), ctl, function (v) { rebindModule(wid, base, ctl, base, v); })));
    b.appendChild(el("p", "qb-hint", "Moves this module to another Code Name or control. Position, size and widget settings are kept."));
  }

  // ---------- styles ----------
  var st = document.createElement("style");
  st.textContent = [
    ".qb{position:fixed;inset:0;z-index:1000;display:flex;flex-direction:column;background:var(--bg);color:var(--fg);font:14px/1.45 system-ui,'Segoe UI',sans-serif;--pn:var(--card);--bd:var(--line);--qb-input:var(--field-bg);--qb-hover:var(--hover);--qb-soft:var(--soft);--qb-muted:var(--muted)}",
    "@media(prefers-reduced-motion:no-preference){.qb,.qb .qb-bar,.qb .qb-left,.qb .qb-right,.qb .qb-center,.qb .qb-tile,.qb .qb-f,.qb input,.qb select,.qb textarea,.qb button{transition:background-color 180ms ease,color 180ms ease,border-color 180ms ease,box-shadow 180ms ease}}",
    ".qb *{box-sizing:border-box}",
    ".qb input:not(.card *),.qb textarea:not(.card *),.qb select:not(.card *){font:inherit;color:var(--fg);background:var(--field-bg);border:1px solid var(--field-border);border-radius:6px;padding:7px;min-width:0}",
    ".qb textarea{width:100%;min-height:96px;resize:vertical;user-select:text;-webkit-user-select:text;cursor:text;pointer-events:auto;position:relative;z-index:2;touch-action:auto}",
    ".qb button:not(.card *){font:inherit;cursor:pointer;border:1px solid var(--bd);background:var(--qb-soft);color:var(--fg);border-radius:7px;padding:6px 10px}",
    ".qb button:not(.card *):hover:not(:disabled){border-color:var(--accent);background:var(--qb-hover)}",
    ".qb button:not(.card *):disabled{opacity:.4;cursor:default}",
    ".qb button:not(.card *).on{background:var(--qb-hover);border-color:var(--accent)}",
    ".qb-bar{min-height:52px;flex:none;display:flex;flex-wrap:wrap;align-items:center;gap:6px 8px;padding:6px 14px;border-bottom:1px solid var(--bd);background:var(--card)}",
    ".qb-bar>*{flex:none}",
    ".qb-end{display:flex;align-items:center;gap:8px;margin-left:auto;padding-left:10px}",
    ".qb-brand{font-weight:700;letter-spacing:.3px;font-size:15px}",
    ".qb-tag{font-size:11px;color:var(--muted);border:1px solid var(--bd);padding:3px 7px;border-radius:20px}",
    ".qb-bar .qb-toast{flex:1 1 60px;min-width:60px;color:#f0bd72;font-size:12px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}",
    ".qb-bar select{height:30px;padding:4px 7px;border:1px solid var(--bd);border-radius:6px;background:var(--field-bg);color:var(--fg);font:inherit;flex:none;width:auto}",
    ".qb-zoom{min-width:42px;text-align:center;color:var(--muted);font-size:12px}",
    ".qb-snapv{min-width:58px;text-align:center;color:var(--muted);font-size:12px;white-space:nowrap}",
    ".qb .qb-save{font-weight:700;min-width:72px}",
    ".qb .qb-save.dirty{background:#2866a7;border-color:#2866a7;color:#fff}",
    ".qb .qb-save.dirty:hover:not(:disabled){background:#2f78c4;border-color:#2f78c4;color:#fff}",
    ".qb .qb-capacity{font-size:11px;color:var(--muted);white-space:nowrap;padding:0 4px}",
    ".qb .qb-capacity.over{color:#c93a2b;font-weight:700}",
    ".qb .qb-cancel{background:transparent}",
    ".qb .qb-remove-all{padding:3px 8px;font-size:12px}",
    ".qb-body{flex:1;display:grid;grid-template-columns:minmax(216px,288px) minmax(0,1fr) minmax(288px,360px);min-height:0;min-width:0}",
    ".qb-left,.qb-right{overflow:auto;background:var(--pn);min-width:0}",
    ".qb-left{border-right:1px solid var(--bd)}.qb-right{border-left:1px solid var(--bd)}",
    ".qb-ph{padding:13px 14px 10px;font-weight:700;border-bottom:1px solid var(--bd);position:sticky;top:0;background:var(--pn);z-index:2;display:flex;align-items:center;justify-content:space-between;gap:8px}",
    ".qb-badge{font-size:10px;color:#a9d9ff;background:#1b3a50;padding:3px 6px;border-radius:5px;font-weight:400;white-space:nowrap}",
    ".qb-sc{padding:12px;border-bottom:1px solid var(--bd)}",
    ".qb h3{margin:0 0 9px;font-size:12px;color:var(--muted);text-transform:uppercase;letter-spacing:.7px}",
    ".qb h4{margin:12px 0 4px;font-size:11px;color:#b8c8d8}",
    ".qb-ipk-back{position:fixed;inset:0;z-index:3000;background:rgba(0,0,0,.55);display:flex;align-items:center;justify-content:center}",
    ".qb-ipk{width:min(720px,94vw);max-height:80vh;display:flex;flex-direction:column;background:var(--card);color:var(--fg);border:1px solid var(--line);border-radius:10px;padding:10px;gap:8px}",
    ".qb-ipk-head{display:flex;flex-wrap:wrap;gap:6px}.qb-ipk-head input,.qb-ipk-head select{background:var(--field-bg);color:var(--fg);border:1px solid var(--field-border);border-radius:6px;padding:6px}",
    ".qb-ipk-grid{overflow:auto;display:grid;grid-template-columns:repeat(auto-fill,minmax(84px,1fr));gap:6px}",
    ".qb-ipk-it{display:flex;flex-direction:column;align-items:center;gap:4px;padding:8px 4px;border:1px solid var(--line);border-radius:8px;background:var(--soft);color:var(--fg);cursor:pointer}.qb-ipk-it:hover{border-color:var(--accent)}",
    ".qb-ipk-g{font-size:24px;line-height:1}.qb-ipk-n{font-size:10px;color:var(--muted);word-break:break-all;text-align:center}",
    ".qb-hint{margin:4px 0 10px;color:var(--muted);font-size:11px}.qb-pad{padding:0 12px}.small{font-size:11px;color:var(--muted)}",
    ".qb-search{width:100%;margin:3px 0 10px;padding:8px;border:1px solid var(--bd);border-radius:6px;background:var(--field-bg);color:var(--fg);font:inherit}",
    ".qb-lib{display:flex;align-items:center;gap:9px;padding:8px;margin:4px 0;border:1px solid transparent;border-radius:8px;background:var(--qb-soft);color:var(--fg);cursor:grab}",
    ".qb-lib:hover{border-color:var(--accent)}.qb-lib.off{opacity:.55;border:1px dashed var(--bd)}",
    ".qb-li{flex:none;min-width:27px;height:27px;padding:0 3px;display:grid;place-items:center;background:var(--qb-hover);border-radius:7px;font-weight:700;color:var(--fg);font-size:11px;cursor:pointer}",
    ".qb-sub{margin:0 0 6px 10px}",
    ".qb-chip{display:inline-block;margin:3px;padding:4px 8px;border:1px solid var(--bd);border-radius:6px;cursor:grab;background:var(--qb-soft);color:var(--fg);user-select:none;font-size:11px}",
    ".qb-chip.off{opacity:.5;border-style:dashed}.qb-chip.grp{border-color:#5d8fb8;color:#9fd0f5}",
    ".qb-center{overflow:auto;padding:24px;background-color:var(--bg);background-image:radial-gradient(var(--line) 1px,transparent 1px);background-size:20px 20px;min-width:0}",
    ".qb-zw{position:relative}",
    ".qb-canvas{position:absolute;left:0;top:0;transform-origin:0 0;max-width:none}",
    ".qb-page{min-height:300px}",
    "@media(max-width:720px){.qb-body{grid-template-columns:minmax(0,1fr);grid-template-rows:minmax(150px,30vh) minmax(220px,1fr)}.qb-left{grid-row:1;overflow:auto;border-right:0;border-bottom:1px solid var(--bd)}.qb-center{grid-row:2;padding:10px}.qb-right{position:fixed;right:0;top:var(--qb-bar-h,54px);bottom:0;width:min(320px,92vw);z-index:5}.qb-bar{padding:0 8px}}",
    "@media(max-width:900px){.qb-bar{gap:6px;padding:6px 8px}.qb-bar .qb-toast{min-width:40px}}",
    "@media(max-width:460px){.qb-body{grid-template-rows:minmax(120px,25vh) minmax(200px,1fr)}.qb-tag{display:none}.qb-center{padding:6px}}",
    ".qb-page{position:absolute;left:0;top:0;bottom:0;border-right:1px dashed #4a6178;background:#ffffff06;color:#6f8399;letter-spacing:1px;/* font-size: see PAGE_LABEL_PX */padding:6px 10px;pointer-events:none}",
    ".qb-empty{position:absolute;left:40px;top:70px;color:#7e8ea1;pointer-events:none}",
    ".qb-tile{position:absolute;display:flex;flex-direction:column;min-height:56px;max-width:calc(100vw - 32px);border:1px solid var(--line);border-top:4px solid var(--accent);border-radius:9px;background:var(--card);color:var(--fg);box-shadow:0 5px 18px var(--shadow);overflow:hidden;cursor:move}",
    ".qb-tile.grp{border-style:dashed;border-top-style:solid}.qb-tile.sel{outline:2px solid var(--accent);outline-offset:2px}",
    ".qb-th{flex:none;display:flex;align-items:center;gap:8px;padding:6px 8px;background:var(--qb-soft);border-bottom:1px solid var(--line);font-size:12px;color:var(--fg)}",
    ".qb-tt{flex:1;min-width:0;font-weight:650;color:var(--fg);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}",
    ".qb .qb-fold,.qb .qb-x{border:0;background:transparent;padding:0 4px;font-size:14px;color:var(--fg)}",
    ".qb .qb-x{font-size:18px;line-height:1;opacity:.6}.qb .qb-x:hover:not(:disabled){opacity:1;color:#ff8b83;background:transparent}",
    ".qb-tb{flex:1;min-height:0;overflow:auto;padding:8px}",
    ".qb-sa{display:inline-block;margin:6px 0 0 2px;font-size:11px;opacity:.7;cursor:pointer;text-decoration:underline}",
    ".qb-rows{display:grid;gap:2px 12px}",
    ".qb-r{display:grid;grid-template-columns:minmax(0,1fr);gap:3px;padding:5px 6px;border:1px solid transparent;border-radius:6px;cursor:grab;border-top:1px solid #2c3948}",
    ".qb-r.one{grid-template-columns:minmax(60px,32%) minmax(0,1fr);align-items:center}",
    ".qb-r:hover{background:var(--qb-hover)}.qb-r.sel{background:var(--qb-hover);border-color:var(--accent)}.qb-r.lock .qb-pv{opacity:.55}",
    ".qb-r[data-drop=on]{outline:2px dashed var(--accent)}",
    ".qb-free-text{display:block;padding:8px;border:1px dashed var(--muted);border-radius:6px;background:var(--qb-soft);color:var(--fg);cursor:text;white-space:pre-wrap;overflow-wrap:anywhere;user-select:text;-webkit-user-select:text;outline-offset:2px}.qb-free-text:focus{outline:2px solid var(--accent);border-style:solid}",
    ".qb-tree .qb-lay{cursor:pointer}.qb-tree .qb-lay.path{border-color:var(--line)}.qb-tree .qb-lay.cur{border-color:var(--accent);font-weight:600}",
    ".qb-tree .qb-visibility{flex:none;width:22px;height:22px;padding:0!important;border:1px solid var(--line);border-radius:50%;background:transparent;color:var(--accent);font-size:13px;line-height:20px;cursor:pointer}.qb-tree .qb-visibility[aria-label^='Hide']{color:#24a36a}.qb-tree .qb-visibility[aria-label^='Show']{color:var(--muted);opacity:.7}",
    ".qb-tree .qb-tk{flex:none;width:16px;text-align:center;font-size:10px;font-weight:700;color:var(--muted)}.qb-tree .qb-cnt{flex:none;min-width:14px;text-align:right;font-size:11px;color:var(--muted)}",
    ".qb-tree .ops{display:none!important}.qb-tree .qb-tree-object{cursor:pointer}.qb-tree .qb-tree-module{opacity:.9}.qb-tree .qb-tree-delete{flex:none;width:22px;height:22px;padding:0!important;border:1px solid var(--line);border-radius:6px;background:transparent;color:var(--muted);font-size:16px;line-height:18px;cursor:pointer}.qb-tree .qb-tree-delete:disabled{opacity:.35;cursor:not-allowed}.qb-tree [data-drop=on]{outline:2px dashed var(--accent)}.qb-tree .qb-tree-object.protected .qb-tree-delete{display:none}.qb-tree-edit{flex:1;min-width:0;font:inherit;padding:1px 4px}",
    ".qb-ctx{position:fixed;z-index:3000;min-width:180px;padding:4px;border:1px solid var(--line);border-radius:8px;background:var(--card);color:var(--fg);box-shadow:0 8px 24px var(--pop-shadow);display:flex;flex-direction:column}",
    ".qb-ctx button{text-align:left;padding:6px 10px;border:0;background:transparent;color:var(--fg);font:inherit;font-size:13px;border-radius:5px;cursor:pointer}.qb-ctx button:hover:not(:disabled){background:var(--hover)}.qb-ctx button:disabled{opacity:.4;cursor:default}.qb-ctx-sep{height:1px;margin:4px 2px;background:var(--line)}",
    ".qb-image.qb-fx{border:0;border-radius:0;background:transparent;outline:1px dashed var(--line);outline-offset:0;overflow:hidden}.qb-image.qb-fx.sel{outline:2px solid var(--accent);outline-offset:2px}.qb-image.qb-fx .fx-nav-btn{pointer-events:none}",
    ".qb-image-frame{overflow:visible;cursor:move;user-select:none}.qb-image{display:block;max-width:none;border:1px solid var(--field-border);border-radius:4px;pointer-events:auto}.qb-image.sel{outline:2px solid var(--accent);outline-offset:2px}.qb-image-rs{position:absolute;right:-3px;bottom:-3px;width:13px;height:13px;background:linear-gradient(135deg,transparent 50%,var(--accent) 50%);cursor:nwse-resize;border:1px solid var(--card)}.qb-marquee{position:absolute;border:1px solid #3b9cff;background:#3b9cff22;pointer-events:none;z-index:10000}",
    ".qb-r{touch-action:none;position:relative}",
    ".qb-module-rs{position:absolute;right:0;bottom:0;width:12px;height:12px;cursor:nwse-resize;background:linear-gradient(135deg,transparent 50%,var(--accent) 50%);border-bottom-right-radius:5px;z-index:3;opacity:0;pointer-events:none!important;transition:opacity .12s ease}",
    ".qb-m:hover .qb-module-rs,.qb-m.sel .qb-module-rs{opacity:1;pointer-events:auto!important}",
    ".qb-r[data-drop=before][data-axis=y]{box-shadow:0 -3px 0 0 var(--accent)}.qb-r[data-drop=after][data-axis=y]{box-shadow:0 3px 0 0 var(--accent)}",
    ".qb-r[data-drop=before][data-axis=x]{box-shadow:-4px 0 0 0 var(--accent)}.qb-r[data-drop=after][data-axis=x]{box-shadow:4px 0 0 0 var(--accent)}",
    ".qb-rl{font-size:11px;color:#c3d1df;min-width:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}",
    ".qb-pv{display:flex;align-items:center;gap:6px;min-width:0;pointer-events:none}",
    ".qb-pv small{color:var(--muted);font-size:10px;white-space:nowrap}",
    ".qb-trk{position:relative;flex:1;min-width:40px;height:8px;border-radius:4px;background:#111923;border:1px solid #526174}",
    ".qb-trk.v{flex:none;min-width:0;width:8px}",
    ".qb-trk i{position:absolute;left:0;top:0;bottom:0;border-radius:3px}.qb-trk.v i{top:auto;right:0;bottom:0}",
    ".qb-trk b{position:absolute;width:13px;height:13px;border-radius:50%;background:#cbd5e1;box-shadow:0 1px 4px #0008}",
    ".qb-trk:not(.v) b{top:50%;transform:translate(-50%,-50%)}.qb-trk.v b{left:50%;transform:translate(-50%,50%)}",
    ".qb-pb{display:inline-flex;align-items:center;justify-content:center;padding:4px 12px;border-radius:6px;font-size:12px;max-width:100%;white-space:nowrap;overflow:hidden}",
    ".qb-sw{position:relative;flex:none;width:40px;height:22px;border-radius:11px}.qb-sw i{position:absolute;top:3px;width:16px;height:16px;border-radius:50%;background:#fff}",
    ".qb-dot{flex:none;width:11px;height:11px;border-radius:50%}",
    ".qb-in{flex:1;min-width:0;display:flex;justify-content:space-between;gap:4px;padding:4px 7px;border:1px solid #526174;border-radius:5px;background:#121922;font-size:12px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}",
    ".qb-in.ro{background:#1a232d;color:#9fb0c1}.qb-in em{font-style:normal;color:var(--muted)}",
    ".qb-ro{font-size:13px;color:#e3eaee}",
    ".qb-tile .gview{pointer-events:none}",
    ".qb-tile .title-off{color:var(--muted)!important;opacity:.55;font-style:italic}",
    ".qb-m.qb-over{outline:1px dashed #e5484d;outline-offset:-1px}",
    ".qb-lay[draggable=true]{cursor:grab}.qb-lay.dragging{opacity:.45}",
    ".qb-lay[data-drop=before]{box-shadow:0 -3px 0 0 var(--accent)}.qb-lay[data-drop=after]{box-shadow:0 3px 0 0 var(--accent)}",
    ".qb-view{position:relative;margin:0 0 8px;border-radius:7px;background:#17212b;overflow:hidden;pointer-events:none}",
    ".qb-view svg{display:block;width:100%;height:100%}.qb-view span{position:absolute;left:8px;top:4px;font-size:10px;color:var(--muted)}",
    ".qb-rs{position:absolute;right:0;bottom:0;width:16px;height:16px;box-sizing:border-box;z-index:50;cursor:nwse-resize;background:linear-gradient(135deg,transparent 50%,var(--accent) 50%);border-bottom-right-radius:8px}",
    ".qb-sec{border-bottom:1px solid var(--bd)}",
    ".qb-sec>summary{padding:10px 12px;cursor:pointer;font-weight:600;color:#b8c8d8}",
    ".qb-sec>div{padding:0 12px 12px}",
    ".qb-f{display:flex;flex-direction:column;gap:4px;margin:8px 0;color:#b8c8d8;font-size:11px}",
    ".qb-f input:not([type=checkbox]),.qb-f select{flex:none;width:100%;min-width:0;padding:7px;border:1px solid var(--bd);border-radius:6px;background:#121922;color:#e8edf3;font:inherit;max-width:none}",
    ".qb-two{display:grid;grid-template-columns:1fr 1fr;gap:8px}",
    ".qb-ck{display:flex;gap:8px;align-items:center;margin:8px 0;font-size:12px;color:#d9e1ea}",
    ".qb-color{display:flex;flex-wrap:wrap;gap:8px;align-items:center}",
    ".qb .qb-color input.qb-csw{flex:none;width:46px;height:32px;padding:0;border:1px solid var(--field-border);border-radius:6px;background:none}",
    ".qb .qb-color input.qb-hex{flex:none;width:112px;font-family:ui-monospace,Consolas,monospace;font-size:13px}",
    ".qb .qb-color .qb-apct{min-width:40px;font-size:12px;color:var(--muted);text-align:right}",
    ".qb-color.isdef .qb-csw{opacity:.5}",
    ".qb .qb-color input.qb-alpha{-webkit-appearance:none;appearance:none;flex:1 1 90px;width:auto;min-width:90px;max-width:none;height:14px;padding:0;border:0;border-radius:7px;box-shadow:inset 0 0 0 1px var(--field-border);background:linear-gradient(to right,transparent,var(--c,#2866a7)),repeating-conic-gradient(#b8bec4 0% 25%,#fff 0% 50%) 0 0/10px 10px}",
    ".qb-alpha::-webkit-slider-runnable-track{height:14px;background:transparent;border:0}",
    ".qb-alpha::-webkit-slider-thumb{-webkit-appearance:none;box-sizing:border-box;width:20px;height:20px;margin-top:-3px;border-radius:50%;background:var(--cur,#2866a7);border:2px solid #fff;box-shadow:0 0 0 1px #0007,0 1px 4px #0007}",
    ".qb-alpha::-moz-range-track{height:14px;background:transparent;border:0}",
    ".qb-alpha::-moz-range-thumb{box-sizing:border-box;width:20px;height:20px;border-radius:50%;background:var(--cur,#2866a7);border:2px solid #fff;box-shadow:0 0 0 1px #0007,0 1px 4px #0007}",
    ".qb-f{font-size:13px;color:var(--fg);gap:5px;margin:10px 0}",
    ".qb .qb-f input:not([type=checkbox]),.qb .qb-f select,.qb .qb-f textarea{font-size:14px;padding:8px}",
    ".qb-sec>summary{font-size:14px;padding:11px 12px;color:var(--fg)}",
    ".qb-ck{font-size:13px}.qb-hint{font-size:12px}.qb-brow button{font-size:13px}",
    ".qb-trk b{width:16px;height:16px;border:2px solid #fff;box-sizing:border-box}",
    ".qb-trk{height:9px}",
    ".qb-brow{display:flex;gap:6px;flex-wrap:wrap;margin:8px 0}",
    "@media(max-width:1000px){.qb-body{grid-template-columns:190px minmax(0,1fr) 260px}.qb-center{padding:14px}}",
    "@media(max-width:720px){.qb-body{grid-template-columns:150px minmax(0,1fr)}.qb-right{position:absolute;right:0;top:var(--qb-bar-h,54px);bottom:0;width:min(290px,85vw);z-index:3;box-shadow:-10px 0 30px var(--pop-shadow)}}",
    ".qb{color:var(--fg);background:var(--bg)}",
    ".qb-bar,.qb-left,.qb-right{background:var(--card);color:var(--fg);border-color:var(--line)}",
    ".qb button:not(.card *){background:var(--soft);color:var(--fg);border-color:var(--line)}.qb button:not(.card *):hover:not(:disabled){background:var(--hover)}",
    ".qb-bar select{background:var(--field-bg);color:var(--fg);border-color:var(--field-border)}",
    ".qb-center{background-color:var(--bg);background-image:radial-gradient(var(--line) 1px,transparent 1px)}",
    ".qb-tile{background:var(--card);border-color:var(--field-border);box-shadow:0 5px 18px var(--shadow)}",
    ".qb-th{background:var(--soft);border-color:var(--line);color:var(--fg)}.qb-tt{color:var(--fg)}",
    ".qb-r{border-top-color:var(--line)}.qb-r:hover{background:var(--hover)}.qb-r.sel{background:var(--hover)}",
    ".qb-free-text{background:var(--soft);border-color:var(--field-border);color:var(--fg)}",
    ".qb-ck{color:var(--fg)}.qb-badge{background:var(--soft);color:var(--muted)}.qb-chip.grp{background:var(--soft);color:var(--fg);border-color:var(--accent)}",
    ".qb-in,.qb-ro{background:var(--field-bg);color:var(--fg);border-color:var(--field-border)}.qb-in em{color:var(--muted)}",
    ".qb-page{background:color-mix(in srgb,var(--card) 35%,transparent);color:var(--muted);border-color:var(--line)}.qb-empty{color:var(--muted)}",
    ".qb-view{background:var(--soft)}.qb-view svg line{stroke:var(--line)}.qb-view span{color:var(--muted)}",
    ".qb-sec{border-color:var(--line)}.qb-sec>summary,.qb-f,.qb-rl,.qb-hint{color:var(--muted)}",
    ".qb-f input:not([type=checkbox]),.qb-f select,.qb-search{background:var(--field-bg);color:var(--fg);border-color:var(--field-border)}",
    ".qb-lib{background:var(--soft);color:var(--fg)}.qb-lib:hover{background:var(--hover)}",
    ".qb-knob{display:inline-block;flex:none;width:34px;height:34px;border-radius:50%;background:conic-gradient(from 225deg,var(--knob-color,var(--accent)) 0deg var(--knob-fill),var(--track) var(--knob-fill) 270deg,transparent 270deg);position:relative}",
    ".qb-knob:after{content:'';position:absolute;inset:12%;border-radius:50%;background:var(--card);box-shadow:inset 0 0 0 1px var(--field-border)}",
    ".qb-kp{position:absolute;z-index:1;left:50%;top:calc(var(--knob-size,34px)*.14);width:3px;height:calc(var(--knob-size,34px)*.24);border-radius:3px;background:var(--fg);transform-origin:50% calc(var(--knob-size,34px)*.36);transform:translateX(-50%) rotate(var(--knob-angle,0deg))}",
    ".qb-r[data-lp=left]{grid-template-columns:minmax(60px,32%) minmax(0,1fr)}",
    ".qb-r[data-lp=right]{grid-template-columns:minmax(0,1fr) minmax(60px,32%)}",
    ".qb-r[data-lp=top],.qb-r[data-lp=bottom]{grid-template-columns:minmax(0,1fr)}",
    ".qb-r[data-lp=right]>.qb-rl,.qb-r[data-lp=bottom]>.qb-rl{order:2}",
    ".qb-pv.sized .qb-pb,.qb-pv.sized .qb-in,.qb-pv.sized .qb-ro,.qb-pv.sized small{font-size:inherit}",
    ".qb-r.fill{grid-template-rows:minmax(0,1fr)}.qb-r.fill .qb-pv{height:100%}.qb-r.fill .qb-pb{flex:1;height:100%}.qb-r.fill .qb-in{height:100%}.qb-r.fill .qb-trk:not(.v){height:100%}",
    // ---- v9: exact metrics of the operating page (style.css) ----
    ".qb-tile{font:16px/normal system-ui,sans-serif;overflow-wrap:anywhere;max-width:none;min-height:0;border:0;border-radius:12px}",
    ".qb-tile.sel{outline:2px solid var(--accent)!important}",
    ".qb-th{min-height:41px;padding:6px 8px;background:transparent;border-bottom:1px solid var(--line)}",
    ".qb-tt{font-size:18px;font-weight:600}",
    ".qb-r:not(.qb-free-text){padding:8px 0;border:0;border-top:1px solid var(--line);gap:6px 12px;align-items:center;font-size:16px}",
    ".qb-r.sel:not(.qb-free-text){border-top-color:var(--line);outline:1px solid var(--accent);outline-offset:-1px}",
    ".qb-r.one{grid-template-columns:minmax(120px,30%) minmax(0,1fr)}",
    ".qb-r[data-lp=left]{grid-template-columns:minmax(80px,30%) minmax(0,1fr)}",
    ".qb-r[data-lp=right]{grid-template-columns:minmax(0,1fr) minmax(80px,30%)}",
    ".qb-r.one[data-lp=top],.qb-r.one[data-lp=bottom],.qb-r.one[data-nolabel]{grid-template-columns:minmax(0,1fr)}",
    ".qb-r.fill[data-lp=top]{grid-template-rows:auto minmax(0,1fr)}.qb-r.fill[data-lp=bottom]{grid-template-rows:minmax(0,1fr) auto}",
    ".qb-rl{font-size:13px;color:var(--fg)}",
    ".qb-pv{gap:8px;flex-wrap:wrap}.qb-r.fill .qb-pv{flex-wrap:nowrap}",
    ".qb-pv small,.qb-ro{font-size:inherit;color:inherit}",
    ".qb-pb{padding:8px 14px;min-width:64px;gap:8px;font-family:inherit;font-size:14px;line-height:normal;border-radius:6px}",
    ".qb-r.fill .qb-pb{max-width:none}",
    ".qb-in{padding:8px;font-size:inherit;border:1px solid var(--field-border);border-radius:5px;background:var(--field-bg);color:var(--fg)}",
    ".qb-in.ro{background:var(--ro-bg);border-color:var(--ro-border)}",
    ".qb-trk{border:1px solid var(--field-border);border-radius:8px}",
    ".qb-trk b{width:20px;height:20px}",
    ".qb-trk.m{height:14px;border:0;border-radius:7px;background:var(--track);overflow:hidden}.qb-trk.m i{border-radius:0}.qb-trk.m.v{width:14px}",
    ".qb-sw{width:46px;height:26px;border-radius:13px}.qb-sw i{top:3px;width:20px;height:20px}",
    ".qb-dot{width:12px;height:12px}",
    ".qb-status{display:inline-flex;align-items:center;gap:8px;padding:4px 12px;border-radius:999px;background:var(--soft);font-size:14px}",
    ".qb-view{margin:4px 0 10px;border-radius:8px}",
    // Free text: same frame as .free-text; the dashed outline is an editor-only aid
    ".qb-free-text{border:1px solid var(--line);background:rgba(120,140,160,.12);outline:1px dashed var(--muted);outline-offset:2px;box-sizing:border-box}",
    ".qb-free-text:focus{outline:2px solid var(--accent)}",
    // Left pane (library): larger, easier to read text
    ".qb-left .qb-lib{font-size:14px;padding:9px 8px}",
    ".qb-left .qb-lib .small{font-size:12px}",
    ".qb-left .qb-li{font-size:14px;min-width:30px;height:30px}",
    ".qb-left .qb-sub{margin:0 0 8px 10px}",
    ".qb-left .qb-chip{font-size:14px;padding:6px 10px;margin:4px 4px 4px 0}",
    ".qb-left .qb-hint,.qb-left .qb-ck{font-size:13px}",
    ".qb-left .qb-search{font-size:14px}",
    // Pane splitters and the property filter
    ".qb-split{width:6px;cursor:col-resize;background:var(--line);touch-action:none}",
    ".qb-split:hover,.qb-split.drag{background:var(--accent)}",
    "@media(max-width:720px){.qb-split{display:none}}",
    ".qb-pfilter{position:sticky;top:44px;z-index:2;display:flex;gap:6px;align-items:center;padding:8px 12px;background:var(--pn);border-bottom:1px solid var(--bd)}",
    ".qb-pfilter input{flex:1;min-width:0}.qb-pfilter button{padding:4px 9px}",
    // Preview of the switch inside text and of the knob value text
    ".qb-intext{position:absolute;top:0;bottom:0;display:flex;align-items:center;font-size:11px;font-weight:700;line-height:1;color:#fff;pointer-events:none}",
    ".qb-pv .qb-kv{position:absolute;z-index:2;left:50%;margin:0;white-space:nowrap;line-height:1;pointer-events:none;color:var(--fg);font-size:clamp(9px,calc(var(--knob-size,34px)*.18),20px);transform:translateX(-50%)}",
    ".qb-pv .qb-kv.pos-center{top:50%;transform:translate(-50%,-50%)}",
    ".qb-pv .qb-kv.pos-top{top:calc(var(--knob-size,34px)*.2)}",
    ".qb-pv .qb-kv.pos-bottom{bottom:calc(var(--knob-size,34px)*.08)}",
    ".qb-r.noframe:not(.qb-free-text){border-top-color:transparent}",
    ".qb-pv.sized .qb-intext{font-size:inherit}",
    ".qb-pv.fstyled .qb-pb,.qb-pv.fstyled .qb-in,.qb-pv.fstyled .qb-ro,.qb-pv.fstyled small,.qb-pv.fstyled .qb-status{font-weight:inherit;font-style:inherit}",
    // Light theme: grayer editor panes and canvas (the widgets keep the real page colors)
    ".qb{--pn:#e7edf1;--qb-canvas:#e4eaef;--qb-dot:#b7c5d0;--qb-edge:#8ea2b2}",
    ":root[data-theme=dark] .qb{--pn:var(--card);--qb-canvas:var(--bg);--qb-dot:var(--line);--qb-edge:var(--field-border)}",
    "@media(prefers-color-scheme:dark){:root:not([data-theme=light]) .qb{--pn:var(--card);--qb-canvas:var(--bg);--qb-dot:var(--line);--qb-edge:var(--field-border)}}",
    ".qb-bar,.qb-left,.qb-right{background:var(--pn)}",
    ".qb-center{background-color:var(--qb-canvas);background-image:radial-gradient(var(--qb-dot) 1px,transparent 1px)}",
    ".qb-page{font-weight:600;letter-spacing:.5px;color:var(--muted);border-right:2px dashed var(--qb-edge);padding:10px 14px}",
    ".qb-guide{position:absolute;background:#e5484d;pointer-events:none;z-index:9999}",
    ".qb-r[data-grp]:not(.qb-free-text),.qb-free-text[data-grp]{box-shadow:inset 3px 0 0 #8b5cf6}",
    ".qb-r[data-elock]::before,.qb-free-text[data-elock]::before{content:'\\1F512';position:absolute;right:3px;top:1px;font-size:11px;opacity:.75;pointer-events:none;z-index:4}",
    ".qb-r[data-elock] .qb-module-rs{display:none}",
    ".qb-r[data-elock]{cursor:default}",
    ".qb-lay{display:flex;align-items:center;gap:4px;padding:3px 6px;margin:2px 0;border:1px solid transparent;border-radius:6px;background:var(--qb-soft);font-size:13px}",
    ".qb-lay.sel{border-color:var(--accent)}.qb-lay.sub{margin-left:20px;font-size:12px}",
    ".qb-lay .nm{flex:1;min-width:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;cursor:pointer}",
    ".qb-tree-object-row{align-items:center;min-height:38px;padding-top:4px;padding-bottom:4px;gap:6px}",
    ".qb-tree-object-meta{display:flex;flex:1 1 auto;min-width:0;flex-direction:column;align-items:flex-start;justify-content:center;gap:1px;line-height:1.15}",
    ".qb-tree-object-meta .nm{display:block;max-width:100%;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;line-height:1.25}",
    ".qb-tree-object-type{display:block;max-width:100%;font-size:9px;line-height:1.1;letter-spacing:.45px;text-transform:uppercase;color:var(--muted);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}",
    ".qb-tree-object-row .qb-lt{align-self:flex-start;padding-top:3px}",
    ".qb-tree-object-row.selected,.qb-tree-object.selected{background:color-mix(in srgb,var(--accent) 18%,var(--qb-soft));border-color:var(--accent)}",
    ".qb-tree-object-row[draggable=true]{cursor:grab}.qb-tree-object-row.dragging{opacity:.45}",
    ".qb-tree-object-row[data-drop=before]{box-shadow:inset 0 2px 0 var(--accent)}.qb-tree-object-row[data-drop=after]{box-shadow:inset 0 -2px 0 var(--accent)}",
    ".qb-lay button{padding:1px 6px;font-size:12px}.qb-lt{width:14px;flex:none;text-align:center;cursor:pointer;color:var(--muted)}",
    ".qb-tpl{margin:6px 0;padding:8px;border:1px solid var(--bd);border-radius:7px;background:var(--qb-soft)}",
    ".qb-tpl-h{display:flex;gap:6px;align-items:center;justify-content:space-between}.qb-tpl select{width:100%;margin:6px 0}",
    // Marquee: solid blue = window (enclosed), dashed green = crossing (touched)
    ".qb-marquee.win{border:1px solid #3b9cff;background:#3b9cff22}",
    ".qb-marquee.cross{border:2px dashed #1f9d55;background:#1f9d5522}",
    // Layer lock: colored closed lock when locked, gray open lock when unlocked
    ".qb .qb-lockbtn{display:inline-flex;align-items:center;justify-content:center;padding:2px 6px;background:transparent;border-color:transparent}",
    ".qb .qb-lockbtn svg{display:block}",
    ".qb .qb-lockbtn.locked{color:#e0a100;background:color-mix(in srgb,#e0a100 16%,transparent);border-color:#e0a100}",
    ".qb .qb-lockbtn.open{color:var(--muted);opacity:.7}",
    ".qb .qb-lockbtn.open:hover:not(:disabled){opacity:1}",
    // Match CodeName card geometry and row flow to style.css.
    /* Modern control template inspired by the supplied mixer SVG */
    ".qb[data-skin=modern] .qb-center{background-color:var(--qb-canvas)!important;background-image:radial-gradient(#344258 1px,transparent 1px)!important}",
    ".qb[data-skin=studio] .qb-r{border-top:0!important}",
    ".qb[data-skin=studio]{--qb-canvas:#1b2230}",
    ".qb[data-skin=studio] .qb-center{color:#e8edf5}",
    ".qb[data-skin=studio] .qb-center{background-color:var(--qb-canvas)!important;background-image:radial-gradient(#344258 1px,transparent 1px)!important}",
    ".qb[data-skin=modern] .qb-page{background:var(--qb-canvas);border-color:#4b5a70;color:#8a96ab}",
    ".qb[data-skin=studio] .qb-page{background:var(--qb-canvas);border-color:#4b5a70;color:#8a96ab}",
    ".qb[data-skin=modern] .qb-tile{background:#252e3f;color:#e8edf5;border:1px solid #344258;box-shadow:0 8px 24px #0b142244;border-radius:14px}",
    ".qb[data-skin=studio] .qb-tile{background:#252e3f;color:#e8edf5;border:1px solid #344258;box-shadow:0 8px 24px #0b142244;border-radius:14px}",
    ".qb[data-skin=modern] .qb-th{background:transparent;border-color:#344258;color:#e8edf5}",
    ".qb[data-skin=studio] .qb-th{background:transparent;border-color:#344258;color:#e8edf5}",
    ".qb[data-skin=modern] .qb-rl,.qb[data-skin=modern] .qb-ro{color:#e8edf5}",
    ".qb[data-skin=studio] .qb-rl,.qb[data-skin=studio] .qb-ro{color:#e8edf5}",
    ".qb[data-skin=modern] .qb-r:not(.qb-free-text){border-top-color:#344258}",
    ".qb[data-skin=modern] .qb-pb{background:#2f3a4e!important;color:#e8edf5!important;border:1px solid #40516a!important;border-radius:10px!important;box-shadow:0 2px 5px #0003}",
    ".qb[data-skin=studio] .qb-pb{background:#2f3a4e!important;color:#e8edf5!important;border:1px solid #40516a!important;border-radius:10px!important;box-shadow:0 2px 5px #0003}",
    ".qb[data-skin=modern] .qb-pb:hover{background:#3b4a61!important}",
    ".qb[data-skin=studio] .qb-pb:hover{background:#3b4a61!important}",
    ".qb[data-skin=modern] .qb-trk{background:#2f3a4e;border-color:#3c4b61}",
    ".qb[data-skin=studio] .qb-trk{background:#2f3a4e;border-color:#3c4b61}",
    ".qb[data-skin=modern] .qb-trk i{background:#4fb3e8}",
    ".qb[data-skin=studio] .qb-trk i{background:#4fb3e8}",
    ".qb[data-skin=modern] .qb-in{background:#1b2230!important;color:#e8edf5!important;border-color:#40516a!important;border-radius:8px!important}",
    ".qb[data-skin=studio] .qb-in{background:#1b2230!important;color:#e8edf5!important;border-color:#40516a!important;border-radius:8px!important}",
    ".qb[data-skin=modern] .qb-sw{background:#2f3a4e!important}",
    ".qb[data-skin=studio] .qb-sw{background:#2f3a4e!important}",
    ".qb[data-skin=modern] .qb-status{background:#2f3a4e;color:#e8edf5}",
    ".qb[data-skin=studio] .qb-status{background:#2f3a4e;color:#e8edf5}",
    // Light theme: the Studio canvas follows the light editor palette (tiles and controls keep their own dark look)
    ":root[data-theme=light] .qb[data-skin=studio]{--qb-canvas:#e4eaef}",
    ":root[data-theme=light] .qb[data-skin=studio] .qb-center{color:var(--fg);background-image:radial-gradient(#b7c5d0 1px,transparent 1px)!important}",
    ":root[data-theme=light] .qb[data-skin=studio] .qb-page{border-color:#8ea2b2;color:var(--muted)}",
    "@media(prefers-color-scheme:light){:root:not([data-theme=dark]):not([data-theme=light]) .qb[data-skin=studio]{--qb-canvas:#e4eaef}:root:not([data-theme=dark]):not([data-theme=light]) .qb[data-skin=studio] .qb-center{color:var(--fg);background-image:radial-gradient(#b7c5d0 1px,transparent 1px)!important}:root:not([data-theme=dark]):not([data-theme=light]) .qb[data-skin=studio] .qb-page{border-color:#8ea2b2;color:var(--muted)}}",
    // Figma-like soft violet, X dark, Apple glass, and Windows Fluent editor previews.
    ".qb[data-skin=figma] .qb-center{background-color:var(--qb-canvas)!important;background-image:radial-gradient(#dedaf0 1px,transparent 1px)!important}",
    ".qb[data-skin=figma] .qb-page{background:var(--qb-canvas);border-color:#dcd6f7;color:#726c8b}",
    ".qb[data-skin=figma] .qb-tile{background:#fff;color:#2d2b3a;border:1px solid #e4e0f2;box-shadow:0 5px 18px #3f2e7a12;border-radius:12px}",
    ".qb[data-skin=figma] .qb-th{background:transparent;border-color:#e4e0f2;color:#2d2b3a}",
    ".qb[data-skin=figma] .qb-pb{background:#f0edfb!important;color:#35304b!important;border:1px solid #ddd6f8!important;border-radius:9px!important}",
    ".qb[data-skin=figma] .qb-trk i{background:#7c5cff}",
    ".qb[data-skin=x] .qb-center{background-color:var(--qb-canvas)!important;background-image:radial-gradient(#24272b 1px,transparent 1px)!important}",
    ".qb[data-skin=x] .qb-page{background:var(--qb-canvas);border-color:#2f3336;color:#71767b}",
    ".qb[data-skin=x] .qb-tile{background:#16181c;color:#e7e9ea;border:1px solid #2f3336;box-shadow:none;border-radius:16px}",
    ".qb[data-skin=x] .qb-th{background:transparent;border-color:#2f3336;color:#e7e9ea}",
    ".qb[data-skin=x] .qb-pb{background:#202327!important;color:#e7e9ea!important;border:1px solid #2f3336!important;border-radius:999px!important}",
    ".qb[data-skin=x] .qb-trk i{background:#1d9bf0}",
    ".qb[data-skin=apple] .qb-center{background-color:var(--qb-canvas)!important;background-image:radial-gradient(#dcdce1 1px,transparent 1px)!important}",
    ".qb[data-skin=apple] .qb-page{background:var(--qb-canvas);border-color:#d2d2d7;color:#65656b}",
    ".qb[data-skin=apple] .qb-tile{background:#ffffffd9;color:#1d1d1f;border:1px solid #e0e0e5;box-shadow:0 8px 22px #0000000d;border-radius:14px;backdrop-filter:blur(14px)}",
    ".qb[data-skin=apple] .qb-th{background:transparent;border-color:#dedee3;color:#1d1d1f}",
    ".qb[data-skin=apple] .qb-pb{background:#e9edf2!important;color:#1d1d1f!important;border:1px solid #d2d2d7!important;border-radius:10px!important}",
    ".qb[data-skin=apple] .qb-trk i{background:#007aff}",
    ".qb[data-skin=windows] .qb-center{background-color:var(--qb-canvas)!important;background-image:radial-gradient(#d8e4f2 1px,transparent 1px)!important}",
    ".qb[data-skin=windows] .qb-page{background:var(--qb-canvas);border-color:#c8d7e8;color:#5b6d82}",
    ".qb[data-skin=windows] .qb-tile{background:#f8fbff;color:#1f1f1f;border:1px solid #d7e2ee;box-shadow:0 4px 16px #29435e14;border-radius:8px}",
    ".qb[data-skin=windows] .qb-th{background:transparent;border-color:#d7e2ee;color:#1f1f1f}",
    ".qb[data-skin=windows] .qb-pb{background:#eaf2fb!important;color:#1f1f1f!important;border:1px solid #c8d7e8!important;border-radius:6px!important}",
    ".qb[data-skin=windows] .qb-trk i{background:#0067c0}",
    ".qb .qb-pb{transition:background .16s ease,border-color .16s ease,box-shadow .16s ease,transform .12s ease}",
    ".qb .qb-pb:active{transform:scale(.97)}",
    ".qb-switcher-icon-row{display:flex;align-items:center;gap:7px;flex-wrap:wrap;margin:8px 0}",
    ".qb-switcher-icon-row .qb-hint{flex:0 0 88px;margin:0}",
    ".qb-switcher-icon-current{flex:1;min-width:0;font-size:11px;color:var(--muted);overflow-wrap:anywhere}",
    ".qb-switcher-icon-head{margin-top:12px;font-size:12px;font-weight:700;color:var(--fg)}",
    ".qb-tile{box-shadow:0 2px 10px var(--shadow)}",
    ".qb-tile.code-name-card{padding:18px}",
    ".qb-tile.code-name-card.compact{padding:12px}",
    ".qb-tile.code-name-card .qb-th{min-height:28px;padding:0;margin:0 0 12px;border:0;background:transparent;font-size:16px;gap:8px}",
    ".qb-tile.code-name-card .qb-fold{font-size:12px;padding:0}",
    ".qb-tile.code-name-card .qb-tt{font-weight:600}",
    ".qb-tile.code-name-card.collapsed .qb-th{margin-bottom:0}",
    ".qb-tile.code-name-card .qb-tb{padding:0}",
    ".qb-tile.code-name-card .qb-rows{row-gap:0}",
    ".qb-tile.code-name-card .qb-view{margin-top:0;margin-bottom:10px;border-radius:8px;background:var(--soft)}",
    ".qb-tile.code-name-card.compact .qb-r:not(.qb-free-text){padding-top:4px;padding-bottom:4px}",
    ".qb-tile.code-name-card .qb-r.full{grid-column:1/-1}",
    ".qb-tile.code-name-card .qb-rl{white-space:normal;overflow:visible;overflow-wrap:anywhere;text-overflow:clip}",
    ".qb-tile.code-name-card .qb-sa{position:absolute;right:18px;bottom:4px;margin:0;z-index:6}",
    // Real preview inputs: same metrics as the operating page (style.css)
    ".qb .qb-pv input,.qb .qb-pv select{flex:1;width:auto;max-width:100%;min-width:0;padding:8px;border:1px solid var(--field-border);border-radius:5px;font:inherit;color:inherit;background:var(--field-bg)}",
    ".qb .qb-pv input[readonly]{background:var(--ro-bg);border-color:var(--ro-border)}",
    ".qb .qb-pv select.listbox{padding:4px}",
    ".qb-r.fill .qb-pv input,.qb-r.fill .qb-pv select:not(.listbox){height:100%}",
    // Desktop / Mobile switch
    ".qb-mode{display:inline-flex}",
    ".qb .qb-mode button{border-radius:0}.qb .qb-mode button:first-child{border-radius:7px 0 0 7px}.qb .qb-mode button:last-child{border-radius:0 7px 7px 0}",
    ".qb .qb-mode button.on{background:var(--accent);border-color:var(--accent);color:#fff}",
    // v19: the widget is the real app.js card; only editor aids are added here
    ".qb .qb-tile.card{display:block;flex-direction:row;overflow:visible;min-height:0;max-width:none;cursor:move;border-radius:12px}",
    ".qb-hd-tools{position:absolute;top:18px;right:18px;height:28px;display:flex;align-items:center;gap:6px;z-index:6}",
    ".qb-tile.custom-card .qb-hd-tools{top:6px;right:8px}",
    ".qb-tile .card-head > button.icon{visibility:hidden}",
    ".qb-tile .titlebtn{cursor:pointer}",
    ".qb-tile .qb-sa{position:absolute;right:18px;bottom:4px;margin:0;z-index:6}",
    ".qb-m{touch-action:none;cursor:grab;user-select:none;-webkit-user-select:none;pointer-events:auto}.qb-m:active{cursor:grabbing}",
    ".qb-m .holder{pointer-events:none}",
    ".qb-m:hover{background:var(--hover)}",
    ".qb-m.sel{background:var(--hover);outline:1px solid var(--accent);outline-offset:-1px}",
    ".qb-m[data-drop=on]{outline:2px dashed var(--accent)}",
    ".qb-m[data-drop=before][data-axis=y]{box-shadow:0 -3px 0 0 var(--accent)}.qb-m[data-drop=after][data-axis=y]{box-shadow:0 3px 0 0 var(--accent)}",
    ".qb-m[data-drop=before][data-axis=x]{box-shadow:-4px 0 0 0 var(--accent)}.qb-m[data-drop=after][data-axis=x]{box-shadow:4px 0 0 0 var(--accent)}",
    ".qb-m[data-grp]{box-shadow:inset 3px 0 0 #8b5cf6}",
    ".qb-tile.graph-object[data-grp]{box-shadow:inset 3px 0 0 #8b5cf6}",
    ".qb-video-ph{display:flex;align-items:center;justify-content:center;text-align:center;white-space:pre-line;box-sizing:border-box;padding:6px;overflow:hidden;background:#10161c;color:#cfe3f2;font:12px/1.5 sans-serif}",
    ".qb-m[data-elock]::before{content:'\\1F512';position:absolute;right:3px;top:1px;font-size:11px;opacity:.75;pointer-events:none;z-index:4}",
    ".qb-m[data-elock] .qb-module-rs{display:none}",
    ".qb-m[data-elock]{cursor:default}",
    ".qb .qb-tile.card{padding:0!important;margin:0!important;border:0!important;border-top:0!important;border-radius:0!important;background:transparent!important;box-shadow:none!important;overflow:visible!important;min-width:0!important;min-height:0!important}",
    ".qb .qb-tile.card>.card-head{display:none!important;padding:0!important;margin:0!important;border:0!important;background:transparent!important;box-shadow:none!important;height:0!important;min-height:0!important}",
    ".qb .qb-tile.card>.ctls{padding:0!important;margin:0!important}",
    ".qb .qb-tile.card.sel,.qb .qb-tile.card:not(.sel){outline:0!important;outline-offset:0!important}",
    ".qb .qb-tile.card.custom-card{padding:0!important;margin:0!important;border:0!important;border-top:0!important;border-radius:0!important;background:transparent!important;background-color:transparent!important;box-shadow:none!important;overflow:visible!important;min-width:0!important;min-height:0!important}",
    ".qb .qb-tile.card.custom-card:not(.graph-object):not(.uci-layer){width:0!important;height:0!important}",
    ".qb .qb-tile.custom-card:not(.uci-layer)>.ctls{position:relative!important;padding:0!important;margin:0!important;width:0!important;height:0!important;overflow:visible!important}",
    ".qb .qb-tile.custom-card:not(.uci-layer) .free-layer{position:relative!important;pointer-events:none!important;overflow:visible!important;width:0!important;height:0!important;min-height:0!important}",
    ".qb .qb-tile.custom-card.uci-layer>.ctls{position:relative!important;display:block!important;box-sizing:border-box!important;padding:0!important;margin:0!important;width:100%!important;height:100%!important;min-height:0!important;overflow:visible!important;flex:1 1 auto!important}",
    ".qb .qb-tile.custom-card.uci-layer .free-layer{position:relative!important;pointer-events:none!important;overflow:visible!important;width:100%!important;height:100%!important;min-height:100%!important}",
    ".qb .qb-tile.custom-card .qb-m,.qb .qb-tile.custom-card .qb-free-text,.qb .qb-tile.custom-card .qb-image-frame{pointer-events:auto!important}",
    ".qb .qb-tile.custom-card:not(.graph-object)>.qb-rs{display:none!important}",
    ".qb .qb-tile.graph-object{padding:0!important;margin:0!important;overflow:hidden!important}",
    ".qb .qb-tile.graph-object .gview{pointer-events:auto!important;cursor:move}",
    // One selected look for every canvas item: modules, text boxes, image / video frames and graphs
    ".qb-m.sel,.qb-free-text.sel,.qb-image.sel,.qb .qb-tile.graph-object.sel{outline:2px solid var(--accent)!important;outline-offset:1px!important}",
    // Selected / hovered widgets and UCI objects keep the page (UCI) background: no theme tint. Inline styles still win.
    ".qb .qb-m:hover,.qb .qb-m.sel,.qb .qb-r.qb-uci-object:hover,.qb .qb-r.qb-uci-object.sel{background:transparent}",
    ".qb-uci-row{margin:8px 0;padding-bottom:8px;border-bottom:1px solid var(--line)}",
    ".qb-uci-n{font-size:12px;color:var(--muted);margin-bottom:4px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}"
  ].join("\n");
  document.head.appendChild(st);

  // ---------- public entry ----------
  window.QSysBuilder = { open: open, run3D: qbRun3D, getView: q3GetOperatingView, start: qbStart, go: qbGo };
})();
]=]--