--[=[
/* Q-SYS Web Control panel */
(function (Qrwc) {
  "use strict";

  // Stylesheet guard: if style.css failed to load or apply, retry with a cache-busting URL
  (function cssGuard() {
    var tries = 0;
    function ok() { try { return !!getComputedStyle(document.documentElement).getPropertyValue("--bg").trim(); } catch (e) { return true; } }
    function retry() {
      if (ok() || tries >= 5) return;
      tries++;
      var old = document.querySelector('link[rel~="stylesheet"][href*="style.css"]');
      var l = document.createElement("link");
      l.rel = "stylesheet"; l.href = "style.css?r=" + Date.now() + "_" + tries;
      l.onload = function () { if (old && old.parentNode) old.parentNode.removeChild(old); };
      l.onerror = function () { setTimeout(retry, 400 * tries); };
      document.head.appendChild(l);
      setTimeout(retry, 800 * tries);
    }
    if (document.readyState === "complete") setTimeout(retry, 300);
    else window.addEventListener("load", function () { setTimeout(retry, 300); });
  })();

  // ===========================================================
  // Settings
  // ===========================================================
  var QRWC_POLL_MS       = 200;    // QRWC change-group poll interval
  var HTTP_POLL_EMU_MS   = 300;    // HTTP API poll interval in emulation
  var HTTP_POLL_CORE_MS  = 500;    // HTTP API poll interval for Core components QRWC cannot see
  var CHOICE_POLL_MS     = 10000;  // combo box choices refresh interval
  var SLIDER_THROTTLE_MS = 80;     // min interval between slider writes
  var LOG_MAX_LINES      = 500;    // log lines kept in the browser
  var MAX_LAYOUT_BYTES   = 2097152; // 2 MiB; must match MAX_LAYOUT on the Core side
  var LOG_HIDDEN_KEY     = "qsys_log_hidden";
  var FOLD_KEY           = "qsys_folded";
  var STATUS_NAMES       = ["OK", "Compromised", "Fault", "Not Present", "Missing", "Initializing"];
  var RETRY_MS           = 5000;   // first retry delay after a failed connection
  var RETRY_MAX_MS       = 30000;  // maximum retry delay
  var retryAttempt       = 0;

  // Default colors, used whenever a color option is not set
  var COLORS = {
    toggleOn: "#2866a7", toggleOff: "#b94b38",
    switchOn: "#1f9d55", switchOff: "#8a97a0",
    ledOn: "#1f9d55",    ledOff: "#8a97a0",
    pulse: "#5f6e78",
    slider: "#2866a7",
    meterOk: "#1f9d55",  meterWarn: "#d99a00", meterHot: "#c93a2b",
    text: "#223640",
    accent: "#2866a7"
  };
  var METER_WARN_AT = 75;   // default warning threshold (% of the meter range)
  var METER_HOT_AT  = 90;   // default hot threshold (% of the meter range)
  var MAX_COLUMNS       = 20;    // max columns of a CodeName module
  var MOBILE_MAX_COLS   = 2;     // max columns on a phone (screen width <= 640 px)
  var MIN_COL_PX        = 240;   // keep labels and widgets readable; avoid cramped multi-column layouts
  var MIN_COL_EDIT_PX   = 260;   // narrowest control column of a CodeName that is in Edit (its tools need room)
  var MAX_PAGE_COLUMNS  = 20;     // max columns of CodeName modules on the page
  var DEFAULT_CANVAS_W  = 1920;  // reference width of the free canvas when not set
  var DEFAULT_MOBILE_W  = 430;   // reference width of the mobile canvas when not set
  var MOBILE_BELOW_PX   = 640;   // default: screens up to this width use the mobile layout
  var MOBILE_PAGE_COLS  = 1;     // page columns on a phone (screen width <= 640 px)
  var MIN_CARD_PX       = 360;   // avoid narrow CodeName cards that force labels and controls to collide
  var EDIT_START_FOLDED = true;  // true: every card starts folded when Edit mode is entered
  var COL_OPT = { t: "num", min: 1, max: 20, int: true, pos: true };
  var H_ALIGN = ["left", "center", "right"];
  var V_ALIGN = ["top", "center", "bottom"];
  var H_CHOICES = [["left", "Left"], ["center", "Center"], ["right", "Right"]];
  var V_CHOICES = [["top", "Top"], ["center", "Center"], ["bottom", "Bottom"]];
  var LABEL_POS = ["left", "top", "right", "bottom"];
  var LABEL_POS_CHOICES = [["", "Default"], ["left", "Left of the control"], ["top", "Above the control"],
    ["right", "Right of the control"], ["bottom", "Below the control"]];
  // Keyword maps used when writing CSS
  var H_TEXT = { left: "left", center: "center", right: "right" };            // text-align
  var H_FLEX = { left: "flex-start", center: "center", right: "flex-end" };   // justify-content (flex)
  var SELF   = { left: "start", top: "start", center: "center", right: "end", bottom: "end" };  // *-self / align-*

  // ===========================================================
  // Widget kinds
  // ===========================================================
  var KIND_LABELS = {
    toggle:       "Toggle",
    momentary:    "Momentary",
    trigger:      "Trigger",
    statetrigger: "State Trigger",
    "switch":     "Slide switch",
    led:          "Indicator (LED)",
    textbox:      "Text Box",
    readonly:     "Read Only",
    combobox:     "Combo Box",
    listbox:      "List Box",
    slider:       "Slider",
    number:       "Number box",
    meter:        "Meter bar",
    status:       "Status pill",
    readout:      "Text readout"
  };
  var ALL_KINDS = Object.keys(KIND_LABELS);

  // Button-like kinds (share labels, colors, size, shape and icon options)
  var BTN_KINDS = ["toggle", "momentary", "trigger", "statetrigger"];

  // Which kinds make sense for which family of control
  var KINDS_BY_FAMILY = {
    bool:    ["toggle", "momentary", "trigger", "statetrigger", "switch", "led", "readout"],
    text:    ["textbox", "readonly", "combobox", "listbox", "readout"],
    numeric: ["slider", "number", "combobox", "listbox", "meter", "readonly", "readout"],
    status:  ["status", "readout"]
  };

  // Default face of each button kind (used only when an option is not set)
  var BTN_DEFAULTS = {
    toggle:       { on: "ON",      off: "OFF",     onColor: COLORS.toggleOn, offColor: COLORS.toggleOff },
    statetrigger: { on: "ON",      off: "OFF",     onColor: COLORS.toggleOn, offColor: COLORS.toggleOff },
    "switch":     { on: "ON",      off: "OFF",     onColor: COLORS.switchOn, offColor: COLORS.switchOff },
    momentary:    { on: "Press",   off: "Press",   onColor: COLORS.toggleOn, offColor: COLORS.pulse },
    trigger:      { on: "Trigger", off: "Trigger", onColor: COLORS.toggleOn, offColor: COLORS.pulse }
  };

  // ===========================================================
  // Saved layout (stored on the Core, shared by all browsers)
  // Only options that differ from the defaults are stored.
  // ===========================================================
  var SIZE_OPT = { t: "num", min: 8, max: 120, pos: true };   // font size in px (must be defined first)

  var PAGE_OPTS = {
    title:   { t: "str", max: 80 },
    theme:   { t: "enum", values: ["light", "dark"] },
    density: { t: "enum", values: ["compact"] },
    width:   { t: "enum", values: ["wide", "full"] },
    canvasWidth: { t: "num", min: 320, max: 10000, int: true, pos: true },
    canvasHeight: { t: "num", min: 300, max: 10000, int: true, pos: true },
    autoScale: { t: "enum", values: ["off", "grow", "shrink", "fit"] },   // "" = fit the width (also enlarge, default), shrink = only shrink, fit = whole canvas (width and height), off = none
    mobileBelow: { t: "num", min: 320, max: 2000, int: true, pos: true },   // screens up to this width use the mobile layout
    useMobile: { t: "bool" },   // true = enable the separate mobile layout (default: off)
    showStatus: { t: "bool" }, showEndpoint: { t: "bool" }, showHint: { t: "bool" }, showLog: { t: "bool" },   // header lines and log are hidden by default
    font: { t: "str", max: 80 },   // free canvas: "" = shrink to fit, grow = also enlarge, off = none
    headColor: { t: "color" }, headAlign: { t: "enum", values: H_ALIGN },   // header text align (default left)
    
    columns: COL_OPT,
    labelPos: { t: "enum", values: LABEL_POS },
    textH:   { t: "enum", values: H_ALIGN },
    textV:   { t: "enum", values: V_ALIGN },
    hideLog: { t: "bool" },
    hideStatus:   { t: "bool" },
    hideEndpoint: { t: "bool" },
    hideHint:     { t: "bool" },
    hideHeader:   { t: "bool" },   // true = hide the title header
    hideSelector: { t: "bool" },   // true = hide the Page / View / Overlay selector under the header
    selectorLayout: { t: "enum", values: ["horizontal", "vertical"] },
    skin: { t: "enum", values: ["studio", "classic", "modern", "figma", "x", "apple", "windows"] },
    freeLayout:  { t: "bool" },
    iconFontFile: { t: "str", max: 120 },
    labelSize:    SIZE_OPT,
    textSize:     SIZE_OPT
  };

  var COMP_OPTS = {
    title:     { t: "str", max: 80 },
    x:         { t: "num", min: 0, max: 10000, int: true },
    y:         { t: "num", min: 0, max: 10000, int: true },
    width:     { t: "num", min: 120, max: 2000, int: true, pos: true },
    height:    { t: "num", min: 60, max: 1600, int: true, pos: true },
    columns:   COL_OPT,
    accent:    { t: "color" },
    collapsed: { t: "bool" },
    noCollapse: { t: "bool" },   // true = "Disable collapsed" (card always open); default is collapsible
    hideTitle:   { t: "bool" },  // hide the card title text
    titleShadow: { t: "bool" },  // drop shadow of the card title
    titleAlign:  { t: "enum", values: H_ALIGN },   // card title align
    span:      COL_OPT,
    labelPos:  { t: "enum", values: LABEL_POS },
    hideLabel: { t: "bool" },
    alignH:    { t: "enum", values: H_ALIGN },              // block position in its page cell
    alignV:    { t: "enum", values: V_ALIGN },
    textH:     { t: "enum", values: H_ALIGN },              // text alignment inside the card
    textV:     { t: "enum", values: V_ALIGN },
    titleSize: SIZE_OPT,
    labelSize: SIZE_OPT,
    view:      { t: "enum", values: ["peq", "geq", "rta", "off"] },   // "off" = never show a graph
    graphSrc:  { t: "str", max: 200 },                        // canvas widget: CodeName the graph is drawn from
    z:         { t: "num", min: 1, max: 1000, int: true },    // stacking order on the free canvas
    font:      { t: "str", max: 80 },
    bgColor:     { t: "color" },                              // frame background color
    bgAlpha:     { t: "num", min: 0, max: 100, int: true },   // frame background opacity in %
    strokeW:     { t: "num", min: 0, max: 20, int: true },    // frame stroke width in px
    strokeColor: { t: "color" },
    noFrame:     { t: "bool" },                               // hide the frame (transparent, no border, no shadow)   // graph view of this CodeName
    viewH:     { t: "num", min: 80, max: 1200, int: true, pos: true },
    hideCtls:  { t: "bool" },                                  // graph only, no control rows
    dbRange:   { t: "num", min: 3, max: 60, int: true, pos: true },   // +/- dB of EQ views
    graphStyle:{ t: "enum", values: ["bar", "curve"] },        // RTA / overlay / GEQ drawing style
    overlay:   { t: "str", max: 80 },                          // RTA CodeName drawn behind an EQ
    rtaMin:    { t: "num", min: -200, max: 0, int: true },
    rtaMax:    { t: "num", min: -100, max: 100, int: true },
    rtaFreq:   { t: "str", max: 40 },                          // control name or "in1"
    rtaLevel:  { t: "str", max: 40 },                          // control name or "in2"
    rtaPeak:   { t: "str", max: 40 },                          // max RMS control name or "in3"
    textSize:  SIZE_OPT
  };

  var CTL_OPTS = {
    kind:       { t: "enum", values: ALL_KINDS },
    label:      { t: "str", max: 80, blank: true },
    note:       { t: "str", max: 160 },
    locked:     { t: "bool" },
    confirm:    { t: "bool" },
    full:       { t: "bool" },
    span:       COL_OPT,
    widgetAlign: { t: "enum", values: H_ALIGN },
    labelPos:   { t: "enum", values: LABEL_POS },
    hideLabel:  { t: "bool" },
    hideText:   { t: "bool" },
    shadow:     { t: "bool" },   // drop shadow of a readout text
    textBold:   { t: "bool" },   // bold / italic of the widget text and of the label
    textItalic: { t: "bool" },
    textShadow: { t: "bool" },  // drop shadow of the widget text
    labelBold:  { t: "bool" },
    labelItalic: { t: "bool" },
    enterOnly:  { t: "bool" },   // number / text box: send on Enter only
    labelShadow: { t: "bool" },  // drop shadow of the control label
    numType:    { t: "enum", values: ["int", "float"] },
    decimals:   { t: "num", min: 0, max: 6, int: true },
    textH:      { t: "enum", values: H_ALIGN },
    textV:      { t: "enum", values: V_ALIGN },
    labelSize:  SIZE_OPT,
    font:       { t: "str", max: 80 },
    textSize:   SIZE_OPT,
    // Button / indicator / readout face (shared by every button kind)
    onLabel:    { t: "str", max: 24, blank: true },
    offLabel:   { t: "str", max: 24, blank: true },
    onColor:    { t: "color" },
    offColor:   { t: "color" },
    pulseMs:    { t: "num", min: 0, max: 10000, pos: true },
    // Button size and shape
    btnW:       { t: "num", min: 0, max: 2000, pos: true },
    btnH:       { t: "num", min: 0, max: 1000, pos: true },
    radius:     { t: "num", min: 0, max: 500 },
    // Button icon (icon font)
    iconOn:     { t: "str", max: 40 },
    iconOff:    { t: "str", max: 40 },
    onImage:    { t: "str", max: 400 },
    offImage:   { t: "str", max: 400 },
    iconFont:   { t: "str", max: 80 },
    iconSize:   { t: "num", min: 6, max: 200, pos: true },
    iconColor:   { t: "color" },                    // glyph color (idle / OFF)
    iconColorOn: { t: "color" },                    // glyph color while ON / pressed
    iconStroke:  { t: "num", min: 0, max: 6 },      // extra glyph thickness in px
    iconPos:    { t: "enum", values: ["top", "only"] },
    // Slider
    orient:     { t: "enum", values: ["vertical", "knob"] },
    knobSize:   { t: "num", min: 28, max: 160, int: true, pos: true },
    knobValue:  { t: "enum", values: ["center", "top", "bottom"] },   // value text drawn on the knob (empty = beside it)
    swInside:   { t: "bool" },                                          // slide switch: ON / OFF text inside the switch
    sliderLen:  { t: "num", min: 40, max: 1000, pos: true },
    hideFrame:  { t: "bool" },                                          // hide the divider line above the module
    modW:       { t: "num", min: 8, max: 2000, int: true, pos: true },  // module (widget) size, not the frame
    modH:       { t: "num", min: 8, max: 2000, int: true, pos: true },
    // List box
    rows:       { t: "num", min: 2, max: 30, pos: true },
    // Meter / slider / readout
    color:      { t: "color" },
    warnColor:  { t: "color" },
    hotColor:   { t: "color" },
    warnAt:     { t: "num", min: -1000000, max: 1000000 },
    hotAt:      { t: "num", min: -1000000, max: 1000000 },
    basis:      { t: "enum", values: ["val"] },
    invert:     { t: "bool" },
    hideValue:  { t: "bool" },
    step:       { t: "num", min: 0, max: 1000000, pos: true },
    size:       { t: "enum", values: ["large", "xlarge"] }
  };

  var EMPTY = Object.freeze({});

  // Number or default (keeps 0, unlike "|| default")
  function numOr(v, d) {
    var n = Number(v);
    return v != null && v !== "" && isFinite(n) ? n : d;
  }

  // Default frame size (px) of a module on the free canvas, by widget kind.
  // Width = label column (120 px) + gap (12 px) + widget; the frame height is refined by the Builder from the real content.
  // Label position defaults to "bottom", so add ~24px for the label height.
  // lbl: label text (o.label || ctl._labelName || ctl.name) used to size the label column (lblW).
  function defaultModSize(kind, o, lbl) {
    o = o || {};
    var len = Number(o.sliderLen) || 160;
    var lblH = 24;   // extra height for the label when it sits below the control
    // lblW: width needed for the label text (below the control). 7px per char + 36px padding.
    var lblW = lbl ? Math.min(500, Math.max(120, String(lbl).length * 7 + 36)) : 120;
    // TEXTISH kinds keep their default width (text never stretches the module);
    // other kinds widen to fit the label when the label is wider than the widget.
    var TEXTISH = ["textbox", "readonly", "readout", "combobox", "listbox", "status", "led"];
    var isTextish = TEXTISH.indexOf(kind) >= 0;
    switch (kind) {
      case "toggle": case "momentary": case "trigger": case "statetrigger":
        return { w: isTextish ? Math.max(230, lblW) : Math.max(230, lblW), h: 64 + lblH };
      case "switch": return { w: Math.max(230, lblW), h: 64 + lblH };
      case "led": case "status": return { w: Math.max(230, lblW), h: 64 + lblH };
      case "slider":
        if (o.orient === "knob") { var ks = Number(o.knobSize) || 64; return { w: Math.max(ks + 230, lblW), h: ks + 28 + lblH }; }
        if (o.orient === "vertical") return { w: Math.max(230, lblW), h: len + 50 + lblH };
        return { w: Math.max(230, lblW), h: 64 + lblH };
      case "meter":
        if (o.orient === "vertical") return { w: Math.max(230, lblW), h: len + 50 + lblH };
        return { w: Math.max(230, lblW), h: 64 + lblH };
      case "number": return { w: Math.max(230, lblW), h: 64 + lblH };
      case "listbox": return { w: Math.max(230, lblW), h: Math.round(Number(o.rows) || 5) * 28 + 30 + lblH };
      case "readout": return { w: Math.max(230, lblW), h: (o.size === "xlarge" ? 80 : o.size === "large" ? 70 : 64) + lblH };
      default: return { w: Math.max(230, lblW), h: 64 + lblH };   // text box, read only, combo box
    }
  }

  // Floating Builder button: hidden when browser edit is off (Controls.BrowserEdit = false) or while the Builder is open
  function syncBuilderBtn() {
    var b = document.getElementById("qbopen");
    if (b) b.hidden = !browserEdit || !!document.querySelector(".qb");
  }

  // Font stacks for text boxes of canvas widgets (shared with builder.js)
  var FONT_STACKS = {
    sans: 'system-ui, "Segoe UI", "Hiragino Sans", "Yu Gothic UI", sans-serif',
    gothic: '"Yu Gothic", "Meiryo", "Hiragino Kaku Gothic ProN", sans-serif',
    mincho: '"Yu Mincho", "Hiragino Mincho ProN", serif',
    rounded: '"Hiragino Maru Gothic ProN", "Arial Rounded MT Bold", "Meiryo", sans-serif',
    serif: '"Times New Roman", serif',
    mono: 'ui-monospace, Consolas, monospace'
  };
  // Drop shadow by theme: light=gray, dark=white-ish
  function TEXT_SHADOW() {
    var theme = document.documentElement.getAttribute("data-theme");
    if (theme === "dark" || (!theme && window.matchMedia("(prefers-color-scheme: dark)").matches))
      return "0 1px 1px rgba(255,255,255,.7), 0 0 2px rgba(255,255,255,.5)";
    return "0 1px 1px rgba(0,0,0,.5), 0 0 2px rgba(0,0,0,.35)";
  }
  // Keep only valid style fields of a text box
  // ---------- line and Page / View / Overlay switcher elements ----------
  var FX_LINE_STYLES = ["solid", "dash", "dot", "wave"], FX_LINE_DIRS = ["h", "v", "d1", "d2"], FX_NAV_KINDS = ["page", "view", "overlay"];
  var FX_HEX = /^#[0-9a-f]{6}([0-9a-f]{2})?$/i;
  // Whitelist the extra fields of a drawn element
  function fxExtras(im) {
    var o = {}, n;
    if (im.type === "line") {
      o.lineStyle = FX_LINE_STYLES.indexOf(im.lineStyle) >= 0 ? im.lineStyle : "solid";
      o.lineDir = FX_LINE_DIRS.indexOf(im.lineDir) >= 0 ? im.lineDir : "h";
      n = Number(im.lineWidth); o.lineWidth = n >= 1 && n <= 40 ? Math.round(n * 2) / 2 : 4;
      o.lineColor = typeof im.lineColor === "string" && FX_HEX.test(im.lineColor) ? im.lineColor.toLowerCase() : "#4fb3e8";
      n = Number(im.lineAmp); if (n >= 1 && n <= 60) o.lineAmp = Math.round(n);
      n = Number(im.lineWave); if (n >= 8 && n <= 400) o.lineWave = Math.round(n);
    } else if (im.type === "nav") {
      o.navKind = FX_NAV_KINDS.indexOf(im.navKind) >= 0 ? im.navKind : "page";
      o.navOrient = im.navOrient === "v" ? "v" : "h";
      n = Number(im.navSize); o.navSize = n >= 10 && n <= 48 ? Math.round(n) : 16;
      o.navFace = ["text", "icon", "both"].indexOf(im.navFace) >= 0 ? im.navFace : "both";
      n = Number(im.navIconSize); if (n >= 8 && n <= 120) o.navIconSize = Math.round(n);
      if (typeof im.navColor === "string" && FX_HEX.test(im.navColor)) o.navColor = im.navColor.toLowerCase();
    }
    return o;
  }
  function svgNode(tag, attrs) {
    var e = document.createElementNS("http://www.w3.org/2000/svg", tag);
    Object.keys(attrs).forEach(function (k) { e.setAttribute(k, attrs[k]); });
    return e;
  }
  function renderLine(node, im) {
    var w = Math.max(8, Number(im.width) || 240), h = Math.max(8, Number(im.height) || 24);
    var th = Number(im.lineWidth) || 4, style = im.lineStyle || "solid", dir = im.lineDir || "h";
    var amp = style === "wave" ? (Number(im.lineAmp) || Math.max(3, th * 1.5)) : 0;
    var p = th / 2 + amp + 1, x1, y1, x2, y2, d;
    if (dir === "v") { x1 = x2 = w / 2; y1 = p; y2 = h - p; }
    else if (dir === "d1") { x1 = p; y1 = p; x2 = w - p; y2 = h - p; }
    else if (dir === "d2") { x1 = p; y1 = h - p; x2 = w - p; y2 = p; }
    else { x1 = p; x2 = w - p; y1 = y2 = h / 2; }
    var len = Math.hypot(x2 - x1, y2 - y1) || 1, ux = (x2 - x1) / len, uy = (y2 - y1) / len;
    if (style === "wave") {
      var wl = Number(im.lineWave) || Math.max(12, th * 6), step = Math.max(1, len / 2000), pts = [];
      for (var t = 0; t < len + step; t += step) {
        var tt = Math.min(t, len), off = Math.sin(2 * Math.PI * tt / wl) * amp;
        pts.push((x1 + ux * tt - uy * off).toFixed(1) + " " + (y1 + uy * tt + ux * off).toFixed(1));
        if (tt >= len) break;
      }
      d = "M" + pts.join(" L");
    } else d = "M" + x1.toFixed(1) + " " + y1.toFixed(1) + " L" + x2.toFixed(1) + " " + y2.toFixed(1);
    var svg = svgNode("svg", { width: "100%", height: "100%", viewBox: "0 0 " + w + " " + h, preserveAspectRatio: "none" });
    svg.style.display = "block"; svg.style.overflow = "visible";
    var path = svgNode("path", { d: d, fill: "none", stroke: im.lineColor || "#4fb3e8", "stroke-width": th, "stroke-linejoin": "round", "vector-effect": "non-scaling-stroke",
      "stroke-linecap": style === "dash" ? "butt" : "round" });
    if (style === "dash") path.setAttribute("stroke-dasharray", (th * 3) + " " + (th * 2));
    if (style === "dot") path.setAttribute("stroke-dasharray", "0.1 " + (th * 2));
    svg.appendChild(path); node.appendChild(svg);
  }
  function navEntries(kind, ctx) {
    var st = ctx && ctx.structure;
    if (!st || !st.pages || !st.pages.length) return { list: [], active: "" };
    var page = st.pages.filter(function (x) { return x.id === ctx.pageId; })[0] || st.pages[0];
    var view = page.views.filter(function (x) { return x.id === ctx.viewId; })[0] || page.views[0];
    if (kind === "view") return { list: page.views, active: view.id };
    if (kind === "overlay") return { list: [{ id: "", name: "Base" }].concat((view.overlays || []).filter(function (o) { return !o.base; })), active: ctx.overlayId || "" };
    return { list: st.pages, active: page.id };
  }
  function renderNav(node, im, ctx) {
    var kind = im.navKind || "page", e = navEntries(kind, ctx);
    node.classList.add("fx-nav", im.navOrient === "v" ? "fx-nav-v" : "fx-nav-h");
    node.style.setProperty("--fx-size", (Number(im.navSize) || 16) + "px");
    if (im.navColor) node.style.setProperty("--fx-active", im.navColor);
    e.list.forEach(function (it) {
      var b = document.createElement("button"); b.type = "button";
      b.className = "fx-nav-btn" + (it.id === e.active ? " active" : "");
      var face = im.navFace || "both", useIcon = !!it.icon;   // Always render configured Page / View icons
      if (useIcon) {
        var ic = document.createElement("span"); ic.className = "ico fx-nav-ico"; ic.textContent = iconChar(it.icon);
        iconStyle(ic, { iconFont: it.iconFont, iconSize: im.navIconSize });
        b.appendChild(ic); b.title = it.name;
      }
      if (!useIcon || face !== "icon") { var tx = document.createElement("span"); tx.className = "fx-nav-txt"; tx.textContent = it.name; b.appendChild(tx); }
      if (ctx && ctx.interactive) b.onclick = function () { ctx.onPick(kind, it.id); }; else b.tabIndex = -1;
      node.appendChild(b);
    });
  }
  function renderFx(node, im, ctx) {
    node.replaceChildren();
    if (im.type === "line") renderLine(node, im); else if (im.type === "nav") renderNav(node, im, ctx);
  }
  // A switcher button was pressed: change the active Page / View / Overlay
  function fxPick(kind, id) {
    var st = layout && layout.structure; if (!st) return;
    if (kind === "page") { var pg = st.pages.filter(function (x) { return x.id === id; })[0]; if (!pg) return; activePageId = pg.id; activeViewId = pg.views[0].id; activeOverlayId = ""; }
    else if (kind === "view") { activeViewId = id; activeOverlayId = ""; }
    else activeOverlayId = id;
    render();
  }

  function textExtras(t) {
    var o = {};
    var sz = Number(t.size);
    if (sz >= 8 && sz <= 200) o.size = Math.round(sz);
    if (typeof t.font === "string" && /^[^<>;{}"\\]{1,80}$/.test(t.font)) o.font = t.font;
    // v24: #rrggbb or #rrggbbaa
    if (typeof t.color === "string" && /^#[0-9a-f]{6}([0-9a-f]{2})?$/i.test(t.color)) o.color = t.color.toLowerCase();
    if (t.bold === true) o.bold = true;
    if (t.italic === true) o.italic = true;
    if (t.plain === true) o.plain = true;
    if (t.shadow === true) o.shadow = true;
    if (t.align === "left" || t.align === "center" || t.align === "right") o.align = t.align;
    return o;
  }
  // Preset key or any installed font family name
  function fontCss(name) {
    if (!name) return "";
    if (FONT_STACKS[name]) return FONT_STACKS[name];
    return '"' + String(name).replace(/["\\]/g, "") + '", sans-serif';
  }
  function applyTextStyle(node, t) {
    var s = node.style;
    s.fontSize = t.size ? t.size + "px" : "";
    s.fontFamily = fontCss(t.font);
    s.color = t.color || "";
    s.fontWeight = t.bold ? "700" : "";
    s.fontStyle = t.italic ? "italic" : "";
    s.textAlign = t.align || "";
    s.border = t.plain ? "none" : "";
    s.background = t.plain ? "transparent" : "";
    s.textShadow = t.shadow ? TEXT_SHADOW() : "";
  }
  // Studio look for imported UCI fader / knob / meter objects (static preview, same drawing rules as the live widgets)
  function studioUciObject(node, item, u, kind) {
    var done = studioUciDraw(node, item, u, kind);
    if (done && u.hidden) node.style.display = "none";
    return done;
  }
  function studioUciDraw(node, item, u, kind) {
    var w = Math.max(4, Number(item.width) || 36), h = Math.max(4, Number(item.height) || 112), vert = h >= w, s = node.style;
    var modern = pageOpts(cur()).skin === "modern" || pageOpts(cur()).skin === "studio";
    var pal = modern
      ? { panel: "#252E3F", track: "#2F3A4E", text: "#E8EDF5", muted: "#8A96AB", accent: "#4FB3E8", page: "#1B2230" }
      : { panel: "#F4F6F9", track: "#D5DDE6", text: "#1E293B", muted: "#64748B", accent: "#2866A7", page: "#FFFFFF" };
    var abs = "position:absolute;box-sizing:border-box;";
    node.textContent = ""; s.background = "transparent"; s.border = "0"; s.borderRadius = "0"; s.overflow = "visible";
    var v = 0.55, fs = Math.max(8, Math.min(Number(u.fontSize) || 14, h * 0.6));
    var flat = "display:flex;align-items:center;box-sizing:border-box;overflow:hidden;white-space:nowrap;";
    if (kind === "button") {
      s.cssText += ";" + flat + "justify-content:center;background:" + (u.fill === false ? "transparent" : "" + pal.track + "") + ";color:" + pal.text + ";border-radius:" + (Number(u.radius) > 0 ? Number(u.radius) : 10) + "px;font-weight:600;font-size:" + fs + "px;border:0;box-shadow:none";
      node.textContent = item.text || ""; return true;
    }
    if (kind === "indicator" || kind === "led") {
      if (u.indicator === 2 || u.indicator === 3) {   // readout / status
        s.cssText += ";" + flat + "justify-content:center;background:" + pal.track + ";color:" + pal.text + ";border-radius:" + (u.indicator === 3 ? 99 : 6) + "px;font-size:" + fs + "px;border:0;padding:0 6px";
        node.textContent = item.text || (u.indicator === 3 ? "Status" : "0.00"); return true;
      }
      var dd = Math.min(w, h), lc = u.fillColor || "#E5484D", led = make("span");
      led.style.cssText = abs + "left:" + (w - dd) / 2 + "px;top:" + (h - dd) / 2 + "px;width:" + dd + "px;height:" + dd + "px;border-radius:50%;background:" + lc + ";box-shadow:0 0 10px 1px " + lc;
      node.appendChild(led); return true;
    }
    if (kind === "text" || kind === "combobox" || kind === "listbox") {
      var isList = kind === "listbox";
      s.cssText += ";" + flat + "background:" + pal.track + ";color:" + pal.text + ";border-radius:" + (isList ? 8 : 6) + "px;font-size:" + fs + "px;border:0;padding:" + (isList ? "4px" : "0 8px") + ";" + (isList ? "flex-direction:column;align-items:stretch;justify-content:flex-start" : "justify-content:space-between");
      if (isList) { ["Item 1", "Item 2", "Item 3", "Item 4"].forEach(function (t, i) { var r = make("span"); r.textContent = t; r.style.cssText = "padding:2px 6px;border-radius:5px;" + (i === 0 ? "background:" + pal.accent + ";color:" + pal.page + "" : "color:" + pal.muted + ""); node.appendChild(r); }); }
      else { var tx = make("span"); tx.textContent = item.text || ""; node.appendChild(tx); if (kind === "combobox") node.appendChild(make("span", "", "▾")); }
      return true;
    }
    if (kind === "header" || kind === "textblock") {
      s.cssText += ";" + flat + "background:transparent;color:" + pal.text + ";border:0;font-size:" + Math.max(10, Number(u.fontSize) || 14) + "px;font-weight:" + (kind === "header" ? 700 : 400);
      node.textContent = item.text || ""; return true;
    }
    if (kind === "groupbox" || kind === "flexbox") {
      s.cssText += ";background:transparent;border:2px solid " + pal.track + ";border-radius:" + (Number(u.radius) > 0 ? Number(u.radius) : 12) + "px";
      node.textContent = ""; return true;
    }
    if (kind === "region") {
      s.background = "rgba(79,179,232,.18)"; s.border = "0";
      if (Array.isArray(u.regionPoints) && u.regionPoints.length >= 3) s.clipPath = "polygon(" + u.regionPoints.map(function (p) { return (p.x / w * 100) + "% " + (p.y / h * 100) + "%"; }).join(",") + ")";
      node.textContent = ""; return true;
    }
    if (kind !== "fader" && kind !== "knob" && kind !== "meter") return false;
    if (kind === "knob") {
      var d = Math.min(w, h), ring = make("span");
      ring.style.cssText = abs + "left:" + (w - d) / 2 + "px;top:" + (h - d) / 2 + "px;width:" + d + "px;height:" + d + "px;border-radius:50%;background:conic-gradient(from 225deg," + pal.accent + " 0deg " + v * 270 + "deg," + pal.track + " " + v * 270 + "deg 270deg,transparent 270deg)";
      var cap = make("span");
      cap.style.cssText = abs + "inset:11%;border-radius:50%;background:" + pal.panel + ";box-shadow:inset 0 0 0 2px " + pal.track + "";
      var ptr = make("span");
      ptr.style.cssText = abs + "left:50%;top:14%;width:4px;height:24%;border-radius:4px;background:" + pal.text + ";transform-origin:50% 36%;transform:translateX(-50%) rotate(" + (-135 + v * 270) + "deg)";
      ring.append(cap, ptr); node.appendChild(ring);
    } else if (kind === "meter") {
      var m = make("span"), f = make("span"), th = vert ? w : h;
      m.style.cssText = abs + "inset:0;border-radius:" + th / 2 + "px;background:" + pal.track + ";overflow:hidden";
      f.style.cssText = abs + (vert ? "left:0;right:0;bottom:0;height:" + v * 100 + "%;background:linear-gradient(to top,#3DD68C,#F5C542 70%,#E5484D);background-size:100% " + (100 / v) + "%;background-position:0 100%"
        : "left:0;top:0;bottom:0;width:" + v * 100 + "%;background:linear-gradient(to right,#3DD68C,#F5C542 70%,#E5484D);background-size:" + (100 / v) + "% 100%");
      m.appendChild(f); node.appendChild(m);
    } else {
      var cross = vert ? w : h, tl = Math.max(12, Math.min(24, Math.min(cross, (vert ? h : w) * 0.2) * 0.55)), tk = Math.max(4, Math.min(8, cross * 0.14)), span = (vert ? h : w) - tl;
      var tr = make("span"), fl = make("span"), cp = make("span");
      var capCss = "background:linear-gradient(" + pal.page + "," + pal.page + ") center/" + (vert ? "62% 2px" : "2px 62%") + " no-repeat," + pal.text + ";border-radius:6px;box-shadow:0 1px 3px #0007;";
      if (vert) {
        tr.style.cssText = abs + "left:" + (w - tk) / 2 + "px;width:" + tk + "px;top:" + tl / 2 + "px;height:" + span + "px;border-radius:99px;background:" + pal.track + "";
        fl.style.cssText = abs + "left:" + (w - tk) / 2 + "px;width:" + tk + "px;bottom:" + (tl / 2) + "px;height:" + span * v + "px;border-radius:99px;background:" + pal.accent + "";
        cp.style.cssText = abs + capCss + "left:0;width:" + w + "px;height:" + tl + "px;top:" + (span * (1 - v)) + "px";
      } else {
        tr.style.cssText = abs + "top:" + (h - tk) / 2 + "px;height:" + tk + "px;left:" + tl / 2 + "px;width:" + span + "px;border-radius:99px;background:" + pal.track + "";
        fl.style.cssText = abs + "top:" + (h - tk) / 2 + "px;height:" + tk + "px;left:" + tl / 2 + "px;width:" + span * v + "px;border-radius:99px;background:" + pal.accent + "";
        cp.style.cssText = abs + capCss + "top:0;height:" + h + "px;width:" + tl + "px;left:" + (span * v) + "px";
      }
      node.append(tr, fl, cp);
    }
    if (item.text) {
      var label = make("span", "uci-object-label", item.text);
      label.style.cssText = "position:absolute;z-index:3;left:0;right:0;bottom:-" + Math.max(12, (Number(u.fontSize) || 12) + 2) + "px;text-align:center;font-size:" + Math.max(8, Number(u.fontSize) || 12) + "px;color:" + pal.muted + ";line-height:1.1;pointer-events:none;";
      node.appendChild(label);
    }    return true;
  }
  // Render imported Q-SYS UCI objects with their own style channels.
  // BackgroundColor, TextColor and FillColor must remain independent.
  function applyUciObjectStyle(node, item) {
    var u = item.uciStyle || {}, kind = String(item.uciKind || "text").toLowerCase(), s = node.style;
    var modern = pageOpts(cur()).skin === "modern";
    s.boxSizing = "border-box"; s.position = "absolute"; s.display = u.hidden ? "none" : "flex";
    s.alignItems = u.valign === "bottom" ? "flex-end" : (u.valign === "top" ? "flex-start" : "center");
    s.justifyContent = u.align === "right" ? "flex-end" : (u.align === "center" ? "center" : "flex-start");
    s.padding = Math.max(0, Number(u.padding) || 0) + "px";
    s.fontSize = Math.max(8, Number(u.fontSize) || 14) + "px";
    s.fontWeight = String(u.weight || "").toLowerCase().indexOf("bold") >= 0 ? "700" : "400";
    s.fontFamily = fontCss(u.font); s.fontStyle = String(u.face || "").toLowerCase().indexOf("italic") >= 0 ? "italic" : "normal";
    s.color = u.fg || "inherit"; s.background = u.bg || "transparent";
    s.border = u.stroke && Number(u.strokeWidth) > 0 ? Math.max(1, Number(u.strokeWidth)) + "px solid " + u.stroke : "1px solid transparent";
    if (Number(u.radius) > 0) s.borderRadius = Number(u.radius) + "px";
    s.whiteSpace = kind === "text" ? "nowrap" : "pre-wrap"; s.overflow = "hidden"; s.textOverflow = "clip"; s.opacity = u.enabled === false ? ".55" : "1";
    if (kind === "text" && item.text) s.fontSize = Math.max(7, Math.min(Number(u.fontSize) || 14, (Number(item.width) || 120) / Math.max(3, String(item.text).length) * 1.65)) + "px";
    if (studioUciObject(node, item, u, kind)) return;
    if (kind === "fader" || kind === "knob" || kind === "meter") {
      node.textContent = "";
      var vertical = Number(item.height) >= Number(item.width);
      var track = make("span", "uci-track"), fill = make("span", "uci-fill");
      track.style.cssText = "position:absolute;box-sizing:border-box;";
      fill.style.cssText = "position:absolute;border-radius:inherit;background:" + (u.fillColor || "#777");
      if (kind === "knob") {
        s.borderRadius = "50%"; s.background = u.bg || "#d0d0d0";
        track.style.cssText += "inset:12%;border:3px solid " + (u.trackColor || "#aeb4bb") + ";border-radius:50%;box-shadow:inset 0 1px 3px #0004,0 1px 2px #0003;";
        var ticks = make("span", "uci-knob-ticks");
        ticks.style.cssText = "position:absolute;inset:3%;border-radius:50%;background:repeating-conic-gradient(from -135deg," + (u.stroke || "#606870") + " 0deg 1.2deg,transparent 1.2deg 15deg);mask:radial-gradient(circle,transparent 0 67%,#000 68% 74%,transparent 75%);";
        node.appendChild(ticks);
        fill.style.cssText += ";left:50%;top:10%;width:3px;height:36%;transform:translateX(-50%);";
        var cap = make("span", "uci-knob-cap");
        cap.style.cssText = "position:absolute;left:50%;top:50%;width:42%;height:42%;transform:translate(-50%,-50%);border-radius:50%;background:" + (u.bg || "#c9cdd2") + ";border:1px solid " + (u.stroke || "#7b838b") + ";box-shadow:0 2px 4px #0004;";
        node.append(track, fill, cap);
      } else {
        var fc = u.fill === false ? "transparent" : (u.fillColor || "#d71920");
        if (vertical) {
          track.style.cssText += "left:50%;top:8%;height:84%;width:" + Math.max(6, Number(u.slotWidth) || Math.round(Number(item.width)*.28)) + "px;transform:translateX(-50%);border-radius:" + (Number(u.slotRadius)||3) + "px;background:" + (u.bg || "#c9c9c9") + ";border:1px solid " + (u.stroke || "#999") + ";";
          fill.style.cssText += ";left:0;bottom:0;width:100%;height:48%;background:" + fc;
        } else {
          track.style.cssText += "left:8%;top:50%;width:84%;height:" + Math.max(6, Number(u.slotWidth) || Math.round(Number(item.height)*.28)) + "px;transform:translateY(-50%);border-radius:" + (Number(u.slotRadius)||3) + "px;background:" + (u.bg || "#c9c9c9") + ";border:1px solid " + (u.stroke || "#999") + ";";
          fill.style.cssText += ";left:0;top:0;height:100%;width:48%;background:" + fc;
        }
        track.appendChild(fill); node.appendChild(track);
      }
      if (item.text) {
        var label = make("span", "uci-object-label", item.text);
        label.style.cssText = "position:absolute;z-index:3;left:2px;right:2px;bottom:1px;text-align:center;font-size:".concat(Math.max(8, Number(u.fontSize)||12), "px;color:", u.fg || "inherit", ";line-height:1.1;pointer-events:none;");
        node.appendChild(label);
      }
    } else if (kind === "button") {
      s.background = u.fill === false ? "transparent" : (u.fillColor || u.bg || "#c9c9c9");
      s.color = u.fg || "#111"; s.borderRadius = Number(u.radius) > 0 ? Number(u.radius) + "px" : "3px";
      s.border = u.stroke ? Math.max(1, Number(u.strokeWidth)||1) + "px solid " + u.stroke : "1px solid #777";
      s.boxShadow = "0 1px 2px #0003";
    } else if (kind === "indicator" || kind === "led") {
      s.background = u.fillColor || u.bg || "#c9c9c9"; s.borderRadius = Number(u.radius) > 0 ? Number(u.radius) + "px" : "2px";
    } else if (/triangle/.test(kind)) s.clipPath = "polygon(50% 0%,100% 100%,0% 100%)";
    else if (/ellipse|oval|circle/.test(kind)) s.borderRadius = "50%";
    else if (kind === "region" && Array.isArray(u.regionPoints) && u.regionPoints.length >= 3) {
      var rw = Math.max(1, Number(item.width)||1), rh = Math.max(1, Number(item.height)||1);
      s.clipPath = "polygon(" + u.regionPoints.map(function(p){return (p.x/rw*100)+"% "+(p.y/rh*100)+"%";}).join(",") + ")";
    } else {
      s.background = u.fill === false ? "transparent" : (u.fillColor || u.bg || "rgba(40,52,68,.18)");
    }
    if (kind !== "fader" && kind !== "knob" && kind !== "meter") node.textContent = item.text || "";
  }
  window.QSysShared = { studioUci: function (node, t) { return studioUciObject(node, { width: t.width, height: t.height, text: t.text }, t.uciStyle || {}, String(t.uciKind || "").toLowerCase()); }, renderFx: renderFx, SHADOW: TEXT_SHADOW(), FONT_STACKS: FONT_STACKS, applyTextStyle: applyTextStyle, fontCss: fontCss, defaultModSize: defaultModSize, syncBuilderBtn: syncBuilderBtn };

  // ===========================================================
  // State
  // ===========================================================
  var cfg         = null;   // /config.json from the Core
  var mode        = null;   // "qrwc" | "emu" | null
  var session     = 0;      // bumped on teardown; stale async callbacks compare against it
  var lastError   = "";
  var notice      = "";     // persistent message (e.g. a failed save)

  var targets     = [];     // all CodeNames in default order
  var qrwc        = null;   // active QRWC session
  var availText   = "";     // component names the Core exposes to QRWC (error hint)

  var httpNames   = [];     // CodeNames read through the HTTP API
  var httpModel   = {};     // name -> { name, error, controls } from the last HTTP poll
  var httpCtls    = {};     // "comp/ctl" -> live control object
  var httpSig     = null;   // signature of the HTTP control structure
  var httpTimer   = null;
  var httpKick    = null;   // pending "poll now" timeout
  var httpBusy    = false;  // a poll is in flight
  var httpAgain   = false;  // another poll was requested while busy
  var fetchError  = "";     // last HTTP API error, cleared on success

  var choices     = {};     // comp -> ctl -> [choice, ...] (from /api/choices)
  var choicesSig  = "";     // raw text of the last choices response
  var choiceTimer = null;

  var rows        = {};     // "comp/ctl" -> refresh function
  var layout      = emptyLayout();  // saved layout (shared by all browsers)
  var activePageId = "", activeViewId = "", activeOverlayId = "";
  var mobileView  = false;          // true while the mobile layout is shown
  var effLayout   = null;           // saved layout with the mobile geometry applied (mobile view only)
  var draft       = null;           // working copy while in Edit mode (null = not editing)
  var openKeys    = {};             // settings panels that are open in Edit mode
  var pageOpen    = false;          // page settings panel is open in Edit mode
  var editComp    = {};             // CodeNames whose controls are in Edit (Edit mode)
  var editFold    = {};             // CodeNames folded in Edit mode (not stored)
  var dirty       = false;          // the draft differs from the saved layout
  var fileMenu    = null;           // "..." menu of the edit bar
  var foldState   = loadFolded();   // modules folded by the user in this browser
  var logLines    = [];

  var retryTimer  = null;   // pending reconnect after a failed first connect
  var browserEdit = false;  // Edit allowed (from config.json)

  // ===========================================================
  // Small helpers
  // ===========================================================
  function $(id) { return document.getElementById(id); }

  function make(tag, cls, text) {
    var el = document.createElement(tag);
    if (cls) el.className = cls;
    if (text != null) el.textContent = text;
    return el;
  }

  function msgOf(e) { return (e && e.message) || String(e); }

  function sleep(ms) { return new Promise(function (resolve) { setTimeout(resolve, ms); }); }

  function hasKeys(o) { return !!o && Object.keys(o).length > 0; }

  function setStatus(text, connected) {
    var el = $("status");
    if (!el) return;
    el.textContent = text;
    el.dataset.state = connected ? "on" : "off";
  }

  function setError(text) {
    var el = $("error");
    var value = text || "";
    if (el && el.textContent !== value) el.textContent = value;
  }

  function engineText(s) {
    return s ? [s.Platform, s.DesignName, s.State].filter(Boolean).join(" / ") : "";
  }

  function byName(a, b) { return String(a.Name).localeCompare(String(b.Name)); }

  // Text of a control state: String first, then Value
  function stateText(s) {
    return s.String != null ? s.String : (s.Value != null ? String(s.Value) : "");
  }

  // A blank text (e.g. one space) is shown as a no-break space so the line keeps its height
  function vis(s) { return String(s).trim() === "" ? "\u00A0" : s; }

  // Black or white text, whichever reads better on the given #rrggbb (or #rrggbbaa) background
  function textOn(hex) {
    var n = parseInt(String(hex).slice(1, 7), 16) || 0;   // v24: ignore the alpha digits
    var r = n >> 16;
    var g = (n >> 8) & 255;
    var b = n & 255;
    return (r * 299 + g * 587 + b * 114) / 1000 > 150 ? "#111111" : "#ffffff";
  }

  function paint(el, bg) {
    el.style.background = bg;
    el.style.color = textOn(bg);
  }

  function loadFolded() {
    try {
      var v = JSON.parse(localStorage.getItem(FOLD_KEY) || "{}");
      return v && typeof v === "object" ? v : {};
    } catch (e) {
      return {};
    }
  }

  function saveFolded() {
    try { localStorage.setItem(FOLD_KEY, JSON.stringify(foldState)); } catch (e) {}
  }

  // The layout being shown: the draft while editing, otherwise the saved one
  var previewSources = null;   // Builder only: snapshots of the source CodeNames of the card being rendered, by name
  var previewL = null;   // layout of a Builder card that is being rendered (null on the operating page)
  function cur() { return previewL || draft || (mobileView && effLayout) || layout; }

  // ===========================================================
  // Log (kebab menu: show / hide, clear, dump)
  // ===========================================================
  function renderLog() {
    var el = $("log");
    if (!el) return;
    el.textContent = logLines.join("\n");
    el.scrollTop = el.scrollHeight;
  }

  function log(msg) {
    logLines.push(new Date().toLocaleTimeString() + " " + msg);
    if (logLines.length > LOG_MAX_LINES) logLines.splice(0, logLines.length - LOG_MAX_LINES);
    renderLog();
  }

  // The log keeps collecting while hidden; the choice is remembered in this browser
  function setLogHidden(on, save) {
    $("log").hidden = on;
    $("logcard").classList.toggle("collapsed", on);
    $("logtoggle").textContent = on ? "Show log" : "Hide log";
    if (!on) renderLog();
    if (save) {
      try { localStorage.setItem(LOG_HIDDEN_KEY, on ? "1" : "0"); } catch (e) {}
    }
  }

  function closeLogMenu() {
    $("logmenulist").hidden = true;
    $("logmenu").setAttribute("aria-expanded", "false");
  }

  function toggleLogMenu() {
    var opening = $("logmenulist").hidden;
    $("logmenulist").hidden = !opening;
    $("logmenu").setAttribute("aria-expanded", String(opening));
  }

  // ===========================================================
  // Layout: validation, normalization, accessors
  // Shape: { page, hide: { components, controls }, comp, ctl, order: { components, controls } }
  // ===========================================================
  function emptyLayout() {
    return {
      page: {},
      hide: { components: {}, controls: {} },
      comp: {},
      ctl: {},
      order: { components: [], controls: {} },
      groups: {}, widgets: {},
      structure: null,
      mobile: null   // mobile geometry set (see "Mobile layout" below)
    };
  }

  // Check one option value against its definition; returns undefined when it is invalid or empty
  function cleanOpt(def, v) {
    if (!def || v === undefined || v === null) return undefined;
    switch (def.t) {
      case "str":
        // blank: true allows a whitespace-only text (e.g. one space = blank label)
        if (typeof v !== "string" || v === "" || (!def.blank && !v.trim())) return undefined;
        return v.slice(0, def.max);
      case "bool":
        return v === true ? true : undefined;
      case "color":
        // v24: #rrggbb or #rrggbbaa (alpha)
        return (typeof v === "string" && /^#[0-9a-f]{6}([0-9a-f]{2})?$/i.test(v)) ? v.toLowerCase() : undefined;
      case "num":
        if (v === "") return undefined;
        v = Number(v);
        if (!isFinite(v)) return undefined;
        if (def.int) v = Math.round(v);
        if (def.pos && v <= 0) return undefined;
        v = Math.max(def.min, Math.min(def.max, v));
        return v === def.dflt ? undefined : v;
      case "enum":
        return def.values.indexOf(v) >= 0 ? v : undefined;
    }
    return undefined;
  }

  function cleanObj(defs, raw) {
    var out = {};
    if (!raw || typeof raw !== "object") return out;
    Object.keys(defs).forEach(function (k) {
      var v = cleanOpt(defs[k], raw[k]);
      if (v !== undefined) out[k] = v;
    });
    return out;
  }

  // Visit the own keys of a plain object (a prototype key can never be used as a name)
  function eachKey(obj, fn) {
    if (!obj || typeof obj !== "object" || Array.isArray(obj)) return;
    Object.keys(obj).forEach(function (k) {
      if (k !== "__proto__") fn(k, obj[k]);
    });
  }

  function cleanNames(list) {
    var out = [];
    if (!Array.isArray(list)) return out;
    list.forEach(function (n) {
      if (typeof n === "string" && n.length <= 200 && out.indexOf(n) < 0) out.push(n);
    });
    return out;
  }
  
  // Convert options saved by older versions (v11-v14) to the current kinds.
  // Returns a shallow copy; the input is not modified.
  function migrateCtl(src) {
    if (!src || typeof src !== "object") return src;
    var o = {};
    Object.keys(src).forEach(function (k) { o[k] = src[k]; });
    var isPulse = o.kind === "pulse" || (!o.kind && o.hold === true);
    if (isPulse) {
      o.kind = o.hold === true ? "momentary" : "trigger";
      if (o.pulseLabel && !o.offLabel) o.offLabel = o.pulseLabel;
      if (o.pulseColor && !o.offColor) o.offColor = o.pulseColor;
    } else if (o.kind === "togglepulse") {
      o.kind = "toggle";
    } else if (o.kind === "text") {
      delete o.kind;              // back to Auto
    } else if (o.kind === "dropdown") {
      o.kind = "combobox";
    }
     // radiusX / radiusY were merged into one radius
    if (o.radius == null && (o.radiusX != null || o.radiusY != null)) {
      o.radius = o.radiusX != null ? o.radiusX : o.radiusY;
    }
    return o;
  }

  // Accept only the expected shape from the server or from an imported file.
  // Old v11 files kept the hide lists at the top level, so that shape is read too.
  // Optional icon of a Page / View / Overlay (used by the switcher buttons): a code such as U+F015 or a ligature name
  function keepIcon(dst, src) {
    if (typeof src.icon === "string" && src.icon.trim()) dst.icon = src.icon.trim().slice(0, 40);
    if (typeof src.iconFont === "string" && /^[^<>;{}"\\]{1,80}$/.test(src.iconFont)) dst.iconFont = src.iconFont;
    return dst;
  }
  function normalizeStructure(raw) {
    if (!raw || typeof raw !== "object" || !Array.isArray(raw.pages) || !raw.pages.length) return null;
    var out = { pages: [], assignments: {} }, seen = {};
    raw.pages.slice(0, 100).forEach(function (p, pi) {
      if (!p || typeof p !== "object") return;
      var pid = String(p.id || ("page-" + (pi + 1))).slice(0, 100);
      if (!pid || seen[pid]) return; seen[pid] = true;
      var pg = keepIcon({ id: pid, name: String(p.name || ("Page " + (pi + 1))).slice(0, 100),
        background: (typeof p.background === "string" && /^(#[0-9a-f]{6}([0-9a-f]{2})?|rgba?\([^)]*\))$/i.test(p.background)) ? p.background : "", views: [] }, p), vseen = {};
      (Array.isArray(p.views) ? p.views : []).slice(0, 100).forEach(function (v, vi) {
        if (!v || typeof v !== "object") return;
        var vid = String(v.id || (pid + "-view-" + (vi + 1))).slice(0, 100);
        if (!vid || vseen[vid]) return; vseen[vid] = true;
        var vw = keepIcon({ id: vid, name: String(v.name || ("View " + (vi + 1))).slice(0, 100), overlays: [] }, v), oseen = {};
        (Array.isArray(v.overlays) ? v.overlays : []).slice(0, 100).forEach(function (o, oi) {
          if (!o || typeof o !== "object") return;
          var oid = String(o.id || (vid + "-overlay-" + (oi + 1))).slice(0, 100);
          if (!oid || oseen[oid]) return; oseen[oid] = true;
          var ovn = keepIcon({ id: oid, name: String(o.name || ("Overlay " + (oi + 1))).slice(0, 100) }, o);
          if (o.base === true) ovn.base = true;   // base = shown together with the view, always
          vw.overlays.push(ovn);
        });
        pg.views.push(vw);
      });
      if (!pg.views.length) pg.views.push({ id: pid + "-view-1", name: "Default", overlays: [] });
      out.pages.push(pg);
    });
    if (!out.pages.length) return null;
    Object.keys(raw.assignments || {}).forEach(function (name) {
      var a = raw.assignments[name]; if (!a || typeof a !== "object") return;
      var pg = out.pages.filter(function (p) { return p.id === a.pageId; })[0] || out.pages[0];
      var vw = pg.views.filter(function (v) { return v.id === a.viewId; })[0] || pg.views[0];
      var ov = vw.overlays.filter(function (o) { return o.id === a.overlayId; })[0];
      var asg = { pageId: pg.id, viewId: vw.id, overlayId: ov ? ov.id : "" }; if (a.all === true) asg.all = true;   // all = shown on every page / view / overlay
      out.assignments[String(name).slice(0, 200)] = asg;
    });
    return out;
  }

  function normalizeLayout(raw) {
    var out = emptyLayout();
    if (!raw || typeof raw !== "object") return out;

    var hide = (raw.hide && typeof raw.hide === "object") ? raw.hide : raw;
    eachKey(hide.components, function (c, v) {
      if (v) out.hide.components[c] = true;
    });
    eachKey(hide.controls, function (c, src) {
      eachKey(src, function (k, v) {
        if (v) setCtlHidden(out, c, k, true);
      });
    });

    out.page = cleanObj(PAGE_OPTS, raw.page);
    out.structure = normalizeStructure(raw.structure);

    eachKey(raw.comp, function (c, v) {
      var o = cleanObj(COMP_OPTS, v);
      if (hasKeys(o)) out.comp[c] = o;
    });

    // Per-control settings (this block must exist, otherwise they are dropped)
    eachKey(raw.ctl, function (c, src) {
      eachKey(src, function (k, v) {
        var o = cleanObj(CTL_OPTS, migrateCtl(v));
        if (!hasKeys(o)) return;
        if (!out.ctl[c]) out.ctl[c] = {};
        out.ctl[c][k] = o;
      });
    });

    // Groups: a module that shows selected controls from one CodeName.
    eachKey(raw.groups, function (gid, g) {
      if (!g || typeof g !== "object" || typeof g.base !== "string" || gid.length > 200) return;
      var names = cleanNames(g.controls);
      if (names.length) out.groups[gid] = { base: g.base.slice(0, 200), controls: names };
    });
    eachKey(raw.widgets || raw.cards, function (id, card) {
      if (!card || typeof card !== "object" || id.length > 200) return;
      var modules = [];
      (Array.isArray(card.modules) ? card.modules : []).forEach(function (m) {
        if (!m || typeof m.base !== "string") return;
        var names = cleanNames(m.controls);
        if (names.length) modules.push({ base: m.base.slice(0, 200), controls: names });
      });
      var texts = [];
      (Array.isArray(card.texts) ? card.texts : []).forEach(function (t, i) {
        if (!t || typeof t !== "object") return;
        texts.push(Object.assign({ id: String(t.id || (id + "-text-" + i)).slice(0, 200), text: String(t.text || "").slice(0, 4000), x: Math.max(0, Number(t.x) || 0), y: Math.max(0, Number(t.y) || 0), width: Math.max(40, Math.min(2000, Number(t.width) || 180)), height: Math.max(24, Math.min(1000, Number(t.height) || 48)) }, textExtras(t)));
      });
      var images = [];
      (Array.isArray(card.images) ? card.images : []).forEach(function (im, i) {
        if (!im || typeof im !== "object") return;
        var isFx = im.type === "line" || im.type === "nav";   // drawn elements: no file / URL
        if (!isFx && typeof im.src !== "string") return;
        var isVideo = im.type === "video";
        if (isFx) { /* nothing to validate */ } else if (isVideo ? !(im.streamType === "qsys" ? /^[^\s<>"'\\]{1,200}$/.test(im.src) : /^https?:\/\//i.test(im.src)) : !(/^\/?assets\/[A-Za-z0-9_.-]+$/.test(im.src) || /^data:image\/svg\+xml;base64,[A-Za-z0-9+\/=]{1,400000}$/.test(im.src))) return;   // assets file, or an SVG embedded in the layout   // qsys: Code Name of a camera
        images.push({
          id: String(im.id || (id + "-image-" + i)).slice(0, 200), src: isFx ? "" : im.src,
          type: isVideo ? "video" : isFx ? im.type : "image", streamType: ["auto", "whep", "hls", "mjpeg", "qsys", "url"].indexOf(im.streamType) >= 0 ? im.streamType : "auto",
          autoplay: im.autoplay !== false, controls: im.controls !== false,
          x: Math.max(0, Number(im.x) || 0), y: Math.max(0, Number(im.y) || 0),
          width: Math.max(24, Math.min(4000, Number(im.width) || 240)),
          height: Math.max(24, Math.min(4000, Number(im.height) || 160)),
          fit: im.fit === "contain" ? "contain" : "cover"
        });
        if (isFx) Object.assign(images[images.length - 1], fxExtras(im));
      });
      out.widgets[id] = { modules: modules, texts: texts, images: images, positions: card.positions && typeof card.positions === "object" ? card.positions : {} };
    });

    if (raw.order && typeof raw.order === "object") {
      out.order.components = cleanNames(raw.order.components);
      eachKey(raw.order.controls, function (c, list) {
        var names = cleanNames(list);
        if (names.length) out.order.controls[c] = names;
      });
    }
    out.mobile = raw.mobile ? cleanGeo(raw.mobile) : null;
    return out;
  }

  function serializeLayout(L) {
    var o = { v: 3, page: L.page, hide: L.hide, comp: L.comp, ctl: L.ctl, order: L.order, groups: L.groups, widgets: L.widgets };
    if (L.structure) o.structure = L.structure;
    if (L.mobile) o.mobile = L.mobile;
    return o;
  }

  // ===========================================================
  // Mobile layout: a second set of positions and sizes (layout.mobile)
  // Widgets, modules and settings are shared; only the geometry differs.
  // The Builder swaps the two sets with getGeo / applyGeo.
  // ===========================================================
  var COMP_GEO = { x: [0, 10000], y: [0, 10000], width: [120, 2000], height: [60, 1600], z: [1, 1000] };   // module frame
  var BOX_GEO  = { x: [0, 10000], y: [0, 10000], width: [8, 4000], height: [8, 4000] };                    // module, text, image
  var SIZE_GEO = { modW: [8, 2000], modH: [8, 2000], btnW: [1, 2000], btnH: [1, 1000], knobSize: [28, 160], sliderLen: [40, 1000] };   // widget size options
  var PAGE_GEO = ["canvasWidth", "canvasHeight", "autoScale"];
  var SCALE_MODES = ["off", "grow", "shrink", "fit"];

  // Rounded number inside [lo, hi], or undefined when empty or invalid
  function geoNum(v, lo, hi) {
    if (v === undefined || v === null || v === "") return undefined;
    v = Number(v);
    return isFinite(v) ? Math.max(lo, Math.min(hi, Math.round(v))) : undefined;
  }

  // Keep only the numeric fields named in defs
  function pickGeo(src, defs) {
    var o = {};
    if (!src || typeof src !== "object") return o;
    Object.keys(defs).forEach(function (k) {
      var n = geoNum(src[k], defs[k][0], defs[k][1]);
      if (n !== undefined) o[k] = n;
    });
    return o;
  }

  // group -> item -> numeric box
  function pickBoxMap(raw, defs) {
    var out = {};
    eachKey(raw, function (g, items) {
      var m = {};
      eachKey(items, function (k, v) {
        var o = pickGeo(v, defs);
        if (hasKeys(o)) m[k] = o;
      });
      if (hasKeys(m)) out[g] = m;
    });
    return out;
  }

  function ownGet(map, key) {
    return map && Object.prototype.hasOwnProperty.call(map, key) ? map[key] : null;
  }

  function newGeo() { return { page: {}, comp: {}, pos: {}, texts: {}, images: {}, ctl: {} }; }   // visibility is shared by Desktop and Mobile, so it is not part of the geometry

  // Accept only the expected shape from the server or from an imported file
  function cleanGeo(raw) {
    if (!raw || typeof raw !== "object") return null;
    var g = newGeo();
    var rp = raw.page && typeof raw.page === "object" ? raw.page : {};
    var cw = geoNum(rp.canvasWidth, 320, 10000);
    var chh = geoNum(rp.canvasHeight, 300, 10000);
    if (cw !== undefined) g.page.canvasWidth = cw;
    if (chh !== undefined) g.page.canvasHeight = chh;
    if (SCALE_MODES.indexOf(rp.autoScale) >= 0) g.page.autoScale = rp.autoScale;
    eachKey(raw.comp, function (id, v) {
      var o = pickGeo(v, COMP_GEO);
      if (hasKeys(o)) g.comp[id] = o;
    });
    g.pos = pickBoxMap(raw.pos, BOX_GEO);
    g.texts = pickBoxMap(raw.texts, BOX_GEO);
    g.images = pickBoxMap(raw.images, BOX_GEO);
    g.ctl = pickBoxMap(raw.ctl, SIZE_GEO);
    return g;
  }

  // Read the geometry that is currently in layout L
  function getGeo(L) {
    var g = newGeo();
    var P = L.page || {};
    var cw = geoNum(P.canvasWidth, 320, 10000);
    var chh = geoNum(P.canvasHeight, 300, 10000);
    if (cw !== undefined) g.page.canvasWidth = cw;
    if (chh !== undefined) g.page.canvasHeight = chh;
    if (SCALE_MODES.indexOf(P.autoScale) >= 0) g.page.autoScale = P.autoScale;
    eachKey(L.comp, function (id, v) {
      var o = pickGeo(v, COMP_GEO);
      if (hasKeys(o)) g.comp[id] = o;
    });
    var pos = {}, texts = {}, images = {};
    eachKey(L.widgets, function (id, card) {
      var t = {}, im = {};
      pos[id] = card.positions;
      (card.texts || []).forEach(function (x) { t[x.id] = x; });
      (card.images || []).forEach(function (x) { im[x.id] = x; });
      texts[id] = t;
      images[id] = im;
    });
    g.pos = pickBoxMap(pos, BOX_GEO);
    g.texts = pickBoxMap(texts, BOX_GEO);
    g.images = pickBoxMap(images, BOX_GEO);
    g.ctl = pickBoxMap(L.ctl, SIZE_GEO);
    return g;
  }

  // Copy the fields of g into obj; fields missing from g are removed
  function applyBox(obj, g, defs) {
    if (!g) return;
    Object.keys(defs).forEach(function (k) {
      if (g[k] !== undefined) obj[k] = g[k]; else delete obj[k];
    });
  }

  // Write a geometry set into layout L. Page fields are replaced (the hidden list is shared and untouched);
  // items that the set does not know keep their current geometry.
  function applyGeo(L, geo) {
    if (!geo) return;
    var gp = geo.page || {};
    PAGE_GEO.forEach(function (k) {
      if (gp[k] !== undefined) L.page[k] = gp[k]; else delete L.page[k];
    });
    eachKey(geo.comp, function (id, g) {
      var o = L.comp[id] || (L.comp[id] = {});
      applyBox(o, g, COMP_GEO);
      if (!hasKeys(o)) delete L.comp[id];
    });
    eachKey(geo.pos, function (cid, m) {
      var card = L.widgets && L.widgets[cid];
      if (!card) return;
      eachKey(m, function (k, g) {
        var p = card.positions[k] || (card.positions[k] = {});
        applyBox(p, g, BOX_GEO);
        if (!hasKeys(p)) delete card.positions[k];
      });
    });
    ["texts", "images"].forEach(function (kind) {
      eachKey(geo[kind], function (cid, m) {
        var card = L.widgets && L.widgets[cid];
        if (!card) return;
        (card[kind] || []).forEach(function (it) { applyBox(it, ownGet(m, it.id), BOX_GEO); });
      });
    });
    // Widget sizes are replaced as a whole: clear everywhere, then set from the geometry
    Object.keys(L.ctl).forEach(function (c) {
      Object.keys(L.ctl[c]).forEach(function (k) {
        Object.keys(SIZE_GEO).forEach(function (s) { delete L.ctl[c][k][s]; });
      });
    });
    eachKey(geo.ctl, function (c, m) {
      eachKey(m, function (k, g) {
        var bucket = L.ctl[c] || (L.ctl[c] = {});
        var o = bucket[k] || (bucket[k] = {});
        Object.keys(SIZE_GEO).forEach(function (s) { if (g[s] !== undefined) o[s] = g[s]; });
      });
    });
    Object.keys(L.ctl).forEach(function (c) {
      Object.keys(L.ctl[c]).forEach(function (k) { if (!hasKeys(L.ctl[c][k])) delete L.ctl[c][k]; });
      if (!hasKeys(L.ctl[c])) delete L.ctl[c];
    });
  }

  // Which layout this screen should use
  function wantMobile() {
    if (!layout.mobile || !layout.page.useMobile) return false;
    return window.innerWidth <= (Number(layout.page.mobileBelow) || MOBILE_BELOW_PX);
  }

  // Decide between the desktop and the mobile layout, then restyle the page
  function refreshView() {
    mobileView = wantMobile();
    effLayout = null;
    if (mobileView) {
      effLayout = cloneLayout(layout);
      applyGeo(effLayout, layout.mobile);
      effLayout.mobile = null;
    }
    applyPage(cur().page);
  }

  window.QSysShared.getGeo = getGeo;
  window.QSysShared.applyGeo = applyGeo;

  // Static control for the Builder: a snapshot of the state, never sends anything
  function snapCtl(k) {
    var state = Object.assign({}, k);
    if (!state.Type) state.Type = guessType(state);
    if (!state.Direction) state.Direction = "ReadWrite";
    return { name: k.Name, _source: k._source, _labelName: k._labelName, http: true, state: state,
      update: function () { return Promise.resolve(); } };
  }

  // The Builder renders every module with the operating-page renderer.
  // comp = { Name, base, group, custom, controls: [snapshot, ...] }; attach the element, then call _style().
  window.QSysShared.renderModule = function (L2, comp) {
    var prev = previewL, prevSrc = previewSources;
    previewL = L2;
    previewSources = {};
    (comp.sources || []).forEach(function (s) {
      previewSources[s.Name] = { name: s.Name, controls: (s.controls || []).map(snapCtl) };
    });
    try {
      var snaps = comp.controls.slice();
      if (!comp.group) snaps.sort(byName);   // same order as the operating page
      var card = buildModule({ name: comp.Name, base: comp.base, group: !!comp.group, custom: !!comp.custom,
        controls: snaps.map(snapCtl) }, 0, 1);
      var orig = card._style;
      card._style = function () {
        var p = previewL;
        previewL = L2;
        try { orig(); } finally { previewL = p; }
      };
      return card;
    } finally {
      previewL = prev;
      previewSources = prevSrc;
    }
  };
  // Shared renderer API (single source of truth for the operating page and the Builder):
  //   renderModule(layout, comp)         -> module element (call _style() after attaching it)
  //   renderWidget(layout, comp, ctl, o) -> one static widget element, for palettes and property previews
  //   setChoices(map)                    -> enum choices used by combo / list widgets
  window.QSysShared.renderWidget = function (L2, compName, k, o) {
    var prev = previewL;
    previewL = L2;
    try {
      var w = buildWidget({ name: compName, controls: [] }, snapCtl(k), o || {});
      w.node.inert = true;   // preview only: never sends anything
      return w.node;
    } finally {
      previewL = prev;
    }
  };
  window.QSysShared.getFonts = function () { return localFonts.slice(); };
  window.QSysShared.reloadFonts = loadLocalFonts;
  window.QSysShared.onFonts = function (fn) { fontListeners.push(fn); };
  window.QSysShared.setChoices = function (c) { if (c && typeof c === "object") choices = c; };
  window.QSysShared.detectMedia = detectMedia;   // the Builder labels video frames with the detected type

  // A deep, cleaned copy
  function cloneLayout(L) { return normalizeLayout(serializeLayout(L)); }

  // ----- groups -----
  // Real CodeName behind a card name (a group id maps to its CodeName)
  function baseOf(L, name) { var g = L.groups && L.groups[name]; return g ? g.base : name; }
  // True when a control of a real CodeName module has been moved into a group card
  function inGroup(L, comp, ctl) {
    var ids = Object.keys(L.groups || {});
    for (var i = 0; i < ids.length; i++) {
      var g = L.groups[ids[i]];
      if (g.base === comp && g.controls.indexOf(ctl) >= 0) return true;
    }
    var widgetIds = Object.keys(L.widgets || {});
    for (var j = 0; j < widgetIds.length; j++) {
      var mods = L.widgets[widgetIds[j]].modules || [];
      for (var m = 0; m < mods.length; m++) if (mods[m].base === comp && mods[m].controls.indexOf(ctl) >= 0) return true;
    }
    return false;
  }

  // ----- hide lists -----
  function isCompHidden(L, comp) { return !!L.hide.components[comp]; }

  function isCtlHidden(L, comp, ctl) { return !!(L.hide.controls[comp] && L.hide.controls[comp][ctl]); }

  function setCompHidden(L, comp, on) {
    if (on) L.hide.components[comp] = true;
    else delete L.hide.components[comp];
  }

  function setCtlHidden(L, comp, ctl, on) {
    if (on) {
      if (!L.hide.controls[comp]) L.hide.controls[comp] = {};
      L.hide.controls[comp][ctl] = true;
    } else if (L.hide.controls[comp]) {
      delete L.hide.controls[comp][ctl];
      if (!hasKeys(L.hide.controls[comp])) delete L.hide.controls[comp];
    }
  }

  // ----- options -----
  function pageOpts(L) { return L.page; }

  function compOpts(L, comp) { return L.comp[comp] || EMPTY; }

  function ctlOpts(L, comp, ctl) { return (L.ctl[comp] && L.ctl[comp][ctl]) || EMPTY; }

  // v24: may this card be folded? Default = no ("Disable collapsed" is checked)
  function canFoldCard(L, comp) { return !compOpts(L, comp).noCollapse; }

  // An empty or invalid value removes the option, which means "use the default"
  function setPageOpt(L, key, raw) {
    var v = cleanOpt(PAGE_OPTS[key], raw);
    if (v === undefined) delete L.page[key];
    else L.page[key] = v;
  }

  function setCompOpt(L, comp, key, raw) {
    var v = cleanOpt(COMP_OPTS[key], raw);
    var o = L.comp[comp];
    if (v === undefined) {
      if (o) {
        delete o[key];
        if (!hasKeys(o)) delete L.comp[comp];
      }
      return;
    }
    if (!o) o = L.comp[comp] = {};
    o[key] = v;
  }

  function resetCtl(L, comp, ctl) {
    if (!L.ctl[comp]) return;
    delete L.ctl[comp][ctl];
    if (!hasKeys(L.ctl[comp])) delete L.ctl[comp];
  }

  function setCtlOpt(L, comp, ctl, key, raw) {
    var v = cleanOpt(CTL_OPTS[key], raw);
    var map = L.ctl[comp];
    var o = map && map[ctl];
    if (v === undefined) {
      if (o) {
        delete o[key];
        if (!hasKeys(o)) resetCtl(L, comp, ctl);
      }
      return;
    }
    if (!map) map = L.ctl[comp] = {};
    if (!o) o = map[ctl] = {};
    o[key] = v;
  }

  // ----- order -----
  // Saved names first (when they still exist), then the rest in default order
  function applyOrder(names, saved) {
    var out = [];
    var seen = {};
    (saved || []).forEach(function (n) {
      if (names.indexOf(n) >= 0 && !seen[n]) {
        seen[n] = true;
        out.push(n);
      }
    });
    names.forEach(function (n) {
      if (!seen[n]) out.push(n);
    });
    return out;
  }

  function orderedModel(L) {
    var list = model();
    var map = {};
    list.forEach(function (c) { map[c.name] = c; });
    return applyOrder(list.map(function (c) { return c.name; }), L.order.components)
      .map(function (n) { return map[n]; });
  }

  function orderedControls(L, comp) {
    var map = {};
    comp.controls.forEach(function (c) { map[c.name] = c; });
    var names = comp.controls.map(function (c) { return c.name; })
      .filter(function (n) { return comp.group || !inGroup(L, comp.name, n); });
    return applyOrder(names, L.order.controls[comp.name]).map(function (n) { return map[n]; });
  }

  function moveComp(name, delta) {
    var names = orderedModel(draft).map(function (c) { return c.name; });
    var i = names.indexOf(name);
    var k = i + delta;
    if (i < 0 || k < 0 || k >= names.length) return;
    names[i] = names[k];
    names[k] = name;
    draft.order.components = names;
    render();
  }

  function moveCtl(comp, name, delta) {
    var names = orderedControls(draft, comp).map(function (c) { return c.name; });
    var i = names.indexOf(name);
    var k = i + delta;
    if (i < 0 || k < 0 || k >= names.length) return;
    names[i] = names[k];
    names[k] = name;
    draft.order.controls[comp.name] = names;
    render();
  }

  // ----- load / save -----
  async function loadLayout() {
    try {
      var r = await fetch("api/layout", { cache: "no-store", credentials: "same-origin" });
      if (!r.ok) throw new Error("HTTP " + r.status);
      layout = normalizeLayout(await r.json());
    } catch (e) {
      log("Layout load err: " + msgOf(e));
    }
    refreshView();
  }

  async function saveLayout(L) {
    var body = JSON.stringify(serializeLayout(L));
    var bodyBytes = new Blob([body]).size;
    if (bodyBytes > MAX_LAYOUT_BYTES) throw new Error("Layout too large (" + bodyBytes + " bytes)");
    var r = await fetch("api/layout", {
      method: "POST",
      credentials: "same-origin",
      headers: { "Content-Type": "application/json" },
      body: body
    });
    if (!r.ok) throw new Error((await r.text()) || ("HTTP " + r.status));
  }

  // ===========================================================
  // Page settings (title, theme, density, width, log card)
  // ===========================================================
  function setData(el, key, value) {
    if (value) el.dataset[key] = value;
    else delete el.dataset[key];
  }

  // Icon font: a font file placed in the served folder is registered as "QSysIcons"
  var wantFont  = "";     // requested font file name
  var fontTimer = null;
  var fontFace  = null;

  function loadIconFont(file) {
    file = file || "";
    if (file === wantFont) return;
    wantFont = file;
    if (fontTimer) clearTimeout(fontTimer);
    // Debounced because page settings fire on every keystroke
    fontTimer = setTimeout(function () {
      fontTimer = null;
      if (fontFace) {
        try { document.fonts.delete(fontFace); } catch (e) {}
        fontFace = null;
      }
      // Plain file name only (no path separators)
      if (!file || !/^[\w.\- ]+$/.test(file) || !window.FontFace) return;
      var ff = new FontFace("QSysIcons", 'url("' + encodeURIComponent(file) + '")');
      ff.load().then(function (f) {
        if (wantFont !== file) return;   // changed while loading
        document.fonts.add(f);
        fontFace = f;
        log("Icon font loaded: " + file);
      }).catch(function (e) {
        log("Icon font err: " + file + " (" + msgOf(e) + ")");
      });
    }, 400);
  }

  // Local icon fonts: Core code components font1, font2, ... (see api/fonts).
  // Each file is registered as its own family named by the file stem (e.g. "fa-solid-900").
  var localFonts = [];        // [{ file, family }]
  var localFaces = {};        // family -> FontFace
  var fontListeners = [];

  function fontFamilyOf(file) { return String(file).replace(/\.[^.]+$/, ""); }

  function loadLocalFonts() {
    if (!window.FontFace) return Promise.resolve(localFonts);
    return fetch("api/fonts", { cache: "no-store", credentials: "same-origin" })
      .then(function (r) { return r.ok ? r.json() : { fonts: [] }; })
      .then(function (j) {
        var list = (j && j.fonts) || [];
        var next = [];
        var jobs = list.map(function (f) {
          var fam = fontFamilyOf(f.file);
          var key = fam + ":" + f.size;
          next.push({ file: f.file, family: fam, comp: f.comp });
          if (localFaces[fam] && localFaces[fam].key === key) return null;
          if (localFaces[fam]) { try { document.fonts.delete(localFaces[fam].face); } catch (e) {} }
          var face = new FontFace(fam, 'url("fonts/' + encodeURIComponent(f.file) + '")');
          return face.load().then(function (ff) {
            document.fonts.add(ff);
            localFaces[fam] = { face: ff, key: key };
            log("Local font loaded: " + f.file + " (" + f.comp + ")");
          }).catch(function (e) {
            log("Local font err: " + f.file + " (" + msgOf(e) + ")");
          });
        });
        return Promise.all(jobs).then(function () {
          localFonts = next;
          fontListeners.forEach(function (fn) { try { fn(localFonts); } catch (e) {} });
          return localFonts;
        });
      })
      .catch(function () { return localFonts; });
  }

  function applyPage(P) {
    var root = document.documentElement;
    var title = P.title || "Q-SYS Web Control";
    $("title").textContent = title;
    document.title = title;
    setData(root, "theme", P.theme);
    setData(root, "density", P.density);
    setData(root, "width", P.width);
    setData(root, "free", P.freeLayout ? "1" : "");
    setData(root, "mlayout", mobileView && !draft ? "1" : "");   // mobile layout: the phone fallback rules of style.css are off
    // Fit whole screen: the page itself must not scroll
    var fitOn = P.autoScale === "fit" && !!P.freeLayout && !!P.canvasHeight && (mobileView || window.innerWidth > MOBILE_BELOW_PX);
    setData(root, "fit", fitOn ? "1" : "");
    // Title bar color; the text color is chosen automatically for contrast
    var head = document.querySelector("header");
    if (head) head.style.textAlign = P.headAlign || "";   // header text align
    if (head) head.hidden = !!P.hideHeader;   // show / hide the whole title header
    if (P.headColor) {
      var fg = textOn(P.headColor);
      root.style.setProperty("--head", P.headColor);
      root.style.setProperty("--ok-text", fg === "#ffffff" ? "#7dffb0" : "#14783f");
      if (head) head.style.color = fg;
    } else {
      root.style.removeProperty("--head");
      root.style.removeProperty("--ok-text");
      if (head) head.style.color = "";
    }
    // The log card stays visible in Edit mode so that Dump controls is always reachable
    $("logcard").hidden = !P.showLog && !draft;
    $("statusline").hidden = !P.showStatus;
    $("endpointline").hidden = !P.showEndpoint;
    $("hintline").hidden = !P.showHint;
    document.body.style.fontFamily = fontCss(P.font);
    loadIconFont(P.iconFontFile);
    resizeAll();   // page-level text sizes apply to every row
  }

  // ===========================================================
  // Combo box choices (from the Lua side)
  // ===========================================================
  async function loadChoices(my) {
    try {
      var r = await fetch("api/choices", { cache: "no-store", credentials: "same-origin" });
      if (!r.ok) throw new Error("HTTP " + r.status);
      var text = await r.text();
      if (my !== session || text === choicesSig) return;   // stale or unchanged
      choicesSig = text;
      choices = JSON.parse(text);
      render();   // control kinds can change when choices arrive
    } catch (e) {
      log("Choices load err: " + msgOf(e));
    }
  }

  // Returns the first load so callers can wait for it before rendering
  function startChoicePolling() {
    var my = session;
    if (choiceTimer) clearInterval(choiceTimer);
    if (vecTimer) { clearInterval(vecTimer); vecTimer = null; }
    vectors = { comps: {}, inputs: [] };
    graphs = {};
    choiceTimer = setInterval(function () {
      if (!document.hidden) loadChoices(my);
    }, CHOICE_POLL_MS);
    return loadChoices(my);
  }

  function isNumericText(s) { return /^\s*[-+]?\d/.test(s); }

  // Two-state enumerations report their names as StringMin / StringMax (values differ by 1)
  function enumNames(st) {
    var lo = st.StringMin;
    var hi = st.StringMax;
    if (typeof lo !== "string" || typeof hi !== "string") return [];
    if (st.ValueMax - st.ValueMin !== 1) return [];
    if (lo === hi || isNumericText(lo) || isNumericText(hi)) return [];
    return [lo, hi];
  }

  // Choices: QRWC state (if the Core sends them), /api/choices, then the two-state names
  function choiceList(comp, ctl) {
    var s = ctl.state;
    if (Array.isArray(s.Choices) && s.Choices.length) return s.Choices;
    var byCtl = choices[ctl._source || baseOf(cur(), comp)];
    var list = byCtl && byCtl[ctl._labelName || ctl.name];
    if (Array.isArray(list) && list.length) return list;
    return enumNames(s);
  }

  function fillSelect(sel, list) {
    var sig = list.join("\u0001");
    if (sel.dataset.sig === sig) return;
    sel.replaceChildren();
    list.forEach(function (c) {
      var opt = make("option", "", c);
      opt.value = c;
      sel.appendChild(opt);
    });
    sel.dataset.sig = sig;
  }

  // ===========================================================
  // Control type detection
  // ===========================================================
  function isReadOnly(st) {
    return /^read(\s*only)?$/i.test(String(st.Direction || ""));
  }

  function isStatusValue(v) {
    return typeof v === "number" && v >= 0 && v <= 5 && v === Math.floor(v);
  }

  // Returns: status | bool | text | numeric
  function ctlFamily(ctl) {
    var st = ctl.state;
    var type = String(st.Type || "");
    if (/status/i.test(type)) return "status";
    if (/status/i.test(ctl.name) && isReadOnly(st) && isStatusValue(st.Value)) return "status";
    if (/bool|trigger/i.test(type)) return "bool";
    if (/text|string/i.test(type)) return "text";
    return "numeric";
  }

  // Auto detect: names that look like hold-to-act buttons (inc / dec / pan / tilt) become Momentary.
  // camelCase is split first ("ZoomInc" -> "zoom inc"), then the word start is matched in lower case.
  function isHoldName(name) {
    var n = String(name || "").replace(/([a-z0-9])([A-Z])/g, "$1 $2").toLowerCase();
    return /(^|[^a-z])(inc(?!lud|om)|dec(?!od|lar|ay)|pan(?!el)|tilt)/.test(n);
  }

  // Automatic widget kind
  function detectKind(comp, ctl) {
    var st = ctl.state;
    var ro = isReadOnly(st);
    switch (ctlFamily(ctl)) {
      case "status": return "status";
      case "bool":
        if (ro) return "led";
        if (isHoldName(ctl._labelName || ctl.name)) return "momentary";
        return /trigger/i.test(String(st.Type || "")) ? "trigger" : "toggle";
      case "text":
        return choiceList(comp, ctl).length > 0 ? "combobox" : "textbox";
    }
    if (choiceList(comp, ctl).length > 1) return "combobox";
    if (typeof st.Position === "number") return ro ? "meter" : "slider";
    return "number";
  }

  // The kind picked in Edit mode wins when it fits the control; otherwise the automatic one is used
  function effectiveKind(comp, ctl, o) {
    if (o.kind && KINDS_BY_FAMILY[ctlFamily(ctl)].indexOf(o.kind) >= 0) return o.kind;
    return detectKind(comp, ctl);
  }

  // ===========================================================
  // Widgets - each returns { node, refresh }
  // cx = { comp, ctl, o (saved options), ro (read only or locked), label, fam }
  // refresh() re-reads ctl.state and updates the DOM in place
  // ===========================================================

  // Ask before sending when the control is marked "confirm"
  function confirmed(cx) {
    return !cx.o.confirm || window.confirm("Send this change to \"" + cx.label + "\"?");
  }

  function buildStatus(cx) {
    var ctl = cx.ctl;
    var box = make("div", "input");
    var pill = make("div", "status");
    var dot = make("span", "dot");
    var text = make("span", "status-text");
    pill.append(dot, text);
    box.appendChild(pill);
    return {
      node: box,
      refresh: function () {
        var s = ctl.state;
        var level = Number(s.Value);
        var known = STATUS_NAMES[level] != null;
        pill.dataset.level = known ? String(level) : "";
        text.textContent = s.String ? s.String : (known ? STATUS_NAMES[level] : "");
      }
    };
  }

  // Read-only boolean shown as an indicator light
  function buildLed(cx) {
    var ctl = cx.ctl;
    var o = cx.o;
    var box = make("div", "input");
    var pill = make("div", "status led");
    var dot = make("span", "dot");
    var text = make("span", "status-text");
    pill.append(dot, text);
    box.appendChild(pill);
    return {
      node: box,
      refresh: function () {
        var on = !!ctl.state.Bool;
        pill.dataset.on = on ? "1" : "0";
        dot.style.background = on ? (o.onColor || COLORS.ledOn) : (o.offColor || COLORS.ledOff);
        text.textContent = vis(on ? (o.onLabel || "ON") : (o.offLabel || "OFF"));
        text.hidden = !!o.hideText;
      }
    };
  }

  // Momentary behavior: true while the button is held, false on release
  function bindHold(btn, ctl) {
    var down = false;
    function press() {
      if (down) return;
      down = true;
      btn.classList.add("held");
      ctl.update(true);
    }
    function release() {
      if (!down) return;
      down = false;
      btn.classList.remove("held");
      ctl.update(false);
    }
    btn.onpointerdown = function (e) {
      if (e.button) return;
      try { btn.setPointerCapture(e.pointerId); } catch (x) {}
      press();
    };
    btn.onpointerup = release;
    btn.onpointercancel = release;
    btn.onlostpointercapture = release;
    btn.onkeydown = function (e) {
      if (e.key === " " || e.key === "Enter") {
        e.preventDefault();
        if (!e.repeat) press();
      }
    };
    btn.onkeyup = release;
    btn.onblur = release;
    btn.oncontextmenu = function (e) { e.preventDefault(); };
  }

  // Icon text: accepts U+E8AC, \e8ac, \u e8ac, 0xe8ac, &#xe8ac; or a ligature name
  function iconChar(s) {
    s = String(s || "").trim();
    var m = /^(?:U\+|\\u|\\|0x|&#x|#x)([0-9a-f]{2,6});?$/i.exec(s);
    if (m) {
      try { return String.fromCodePoint(parseInt(m[1], 16)); } catch (e) {}
    }
    return s;
  }

  function iconStyle(el, o) {
    el.style.fontFamily = o.iconFont
      ? '"' + String(o.iconFont).replace(/["\\]/g, "") + '", "QSysIcons"'
      : "";
    el.style.fontSize = o.iconSize ? o.iconSize + "px" : "";
    // Thickness: a stroke in the glyph's own color makes it bolder
    el.style.webkitTextStroke = o.iconStroke > 0 ? o.iconStroke + "px currentColor" : "";
  }

  // Size and corner radius (X / Y radii differ for an elliptical corner)
  function applyShape(btn, o) {
    if (o.btnW) { btn.style.width = o.btnW + "px"; btn.style.minWidth = "0"; }
    if (o.btnH) btn.style.height = o.btnH + "px";
    if (o.radius != null) btn.style.borderRadius = o.radius + "px";
  }

  // Text and color of a button face. Options are shared by every button kind,
  // so switching the kind keeps whatever the user already typed.
  function faceOf(kind, o, on) {
    var d = BTN_DEFAULTS[kind];
    var single = kind === "momentary" || kind === "trigger";
    if (on) {
      return {
        text:  o.onLabel || (single ? o.offLabel : "") || d.on,
        color: o.onColor || d.onColor
      };
    }
    return { text: o.offLabel || d.off, color: o.offColor || d.offColor };
  }

  // Button images may be Core asset paths or safe image URLs; never allow script/data HTML schemes.
  function buttonImageSource(value) {
    var s = String(value || "").trim();
    if (/^data:image\/(?:png|jpeg|gif|webp|svg\+xml);base64,/i.test(s)) return s;
    if (/^https?:\/\//i.test(s) || /^\/(?:assets|media|design)\//i.test(s) || /^(?:\.\.\/|\.\/)?assets\//i.test(s)) return s;
    return "";
  }

  // toggle, momentary, trigger, statetrigger and the slide switch
  function buildButtons(cx, kind) {
    var ctl = cx.ctl;
    var o = cx.o;
    var box = make("div", "input");
    var isSwitch = kind === "switch";
    var btn = make("button", isSwitch ? "switch" : "tbtn");
    btn.type = "button";
    btn.disabled = cx.ro;

    var textEl;
    var track = null;
    var iconEl = null;
    var imageEl = null;
    var insideEl = null;
    if (isSwitch) {
      btn.setAttribute("role", "switch");
      track = make("span", "track");
      track.appendChild(make("span", "knob"));
      textEl = make("span", "swlabel");
      if (o.swInside) {
        // ON / OFF text drawn inside the switch track
        btn.classList.add("inside");
        insideEl = make("span", "intext");
        track.appendChild(insideEl);
      }
      btn.append(track, textEl);
    } else {
      iconEl = make("span", "ico");
      imageEl = make("img", "btn-state-image");
      imageEl.alt = ""; imageEl.draggable = false; imageEl.hidden = true;
      textEl = make("span", "txt");
      btn.append(iconEl, imageEl, textEl);
      btn.dataset.ipos = o.iconPos || "left";
      applyShape(btn, o);
      iconStyle(iconEl, o);
    }

    if (kind === "toggle" || isSwitch) {
      // Flip the boolean on every click
      btn.onclick = function () {
        if (!confirmed(cx)) return;
        ctl.update(!ctl.state.Bool);
      };
    } else if (kind === "momentary") {
      // true while pressed, false on release
      bindHold(btn, ctl);
    } else {
      // trigger / statetrigger: send one pulse (true, then false)
      btn.onclick = async function () {
        if (!confirmed(cx)) return;
        try {
          await ctl.update(true);
          if (o.pulseMs > 0) await sleep(o.pulseMs);
          await ctl.update(false);
        } catch (e) {
          log("Pulse err: " + msgOf(e));
        }
      };
    }
    box.appendChild(btn);

    return {
      node: box,
      refresh: function () {
        // A plain trigger has no state of its own, so it always shows the idle face
        var on = kind === "trigger" ? false : !!ctl.state.Bool;
        var f = faceOf(kind, o, on);
        textEl.textContent = vis(f.text);
        if (isSwitch) {
          textEl.hidden = !!o.hideText || !!o.swInside;
          if (insideEl) { insideEl.textContent = vis(f.text); insideEl.hidden = !!o.hideText; }
          btn.setAttribute("aria-checked", String(on));
          var switchTheme = {
            studio: { on: "#3DD68C", off: "#2F3A4E" },
            modern: { on: "#3DD68C", off: "#2F3A4E" },
            figma: { on: "#7C5CFF", off: "#E9E5F5" },
            x: { on: "#1D9BF0", off: "#2F3336" },
            apple: { on: "#34C759", off: "#D2D2D7" },
            windows: { on: "#0067C0", off: "#D7E2EE" }
          }[pageOpts(cur()).skin || "studio"];
          track.style.background = switchTheme ? (on ? switchTheme.on : switchTheme.off) : f.color;
          return;
        }
        var skin = pageOpts(cur()).skin || "studio";
        var themed = {
          studio:  { on: "#4FB3E8", off: "#2F3A4E", border: "transparent" },
          modern:  { on: "#4FB3E8", off: "#2F3A4E", border: "#40516A" },
          figma:   { on: "#7C5CFF", off: "#FFFFFF", border: "#DCD6F7" },
          x:       { on: "#1D9BF0", off: "#16181C", border: "#2F3336" },
          apple:   { on: "#007AFF", off: "#E9EDF2", border: "#D2D2D7" },
          windows: { on: "#0067C0", off: "#F3F6FA", border: "#C8D7E8" }
        }[skin];
        paint(btn, themed ? (on ? themed.on : themed.off) : f.color);
        if (themed) btn.style.border = "1px solid " + themed.border;
        if (kind === "toggle") btn.setAttribute("aria-pressed", String(on));
        var icon = on ? (o.iconOn || o.iconOff) : (o.iconOff || o.iconOn);
        var imageUrl = buttonImageSource(on ? o.onImage : o.offImage);
        if (imageEl) {
          if (imageUrl && imageEl.getAttribute("src") !== imageUrl) imageEl.src = imageUrl;
          imageEl.hidden = !imageUrl;
        }
        iconEl.textContent = imageUrl ? "" : (icon ? iconChar(icon) : "");
        iconEl.hidden = !!imageUrl || !icon;
        iconEl.style.color = (on ? (o.iconColorOn || o.iconColor) : o.iconColor) || "";
        textEl.hidden = (o.iconPos === "only" && (!!icon || !!imageUrl)) || !!o.hideText;
        btn.dataset.state = on ? "on" : "off";
        btn.setAttribute("aria-label", f.text.trim() || cx.label.trim() || ctl.name);
      }
    };
  }

  // Which zone the meter is in: ok | warm | hot
  function meterZone(o, s) {
    var byValue = o.basis === "val";
    var val = byValue ? Number(s.Value) : Math.max(0, Math.min(1, Number(s.Position) || 0)) * 100;
    var useDefaults = !byValue && !o.invert;
    var warn = o.warnAt != null ? o.warnAt : (useDefaults ? METER_WARN_AT : null);
    var hot = o.hotAt != null ? o.hotAt : (useDefaults ? METER_HOT_AT : null);
    function past(t) { return o.invert ? val <= t : val >= t; }
    if (hot != null && past(hot)) return "hot";
    if (warn != null && past(warn)) return "warm";
    return "ok";
  }

  // Read-only float with Position (meters, levels) shown as a horizontal or vertical bar
  function buildMeter(cx) {
    var ctl = cx.ctl;
    var o = cx.o;
    var vert = o.orient === "vertical";
    var box = make("div", vert ? "input vert" : "input");
    var bar = make("div", vert ? "meter vmeter" : "meter");
    var fill = make("div", "fill");
    var out = make("output");
    if (vert) bar.style.setProperty("--len", (o.sliderLen || 160) + "px");
    bar.appendChild(fill);
    if (o.basis !== "val" && !o.invert && o.showTicks) {
      // Threshold marks (hidden unless requested) on the bar (only when the thresholds are in position percent)
      [o.warnAt != null ? o.warnAt : METER_WARN_AT, o.hotAt != null ? o.hotAt : METER_HOT_AT].forEach(function (t) {
        if (t < 0 || t > 100) return;
        var tick = make("span", "tick");
        tick.style[vert ? "bottom" : "left"] = t + "%";
        bar.appendChild(tick);
      });
    }
    out.hidden = !!o.hideValue;
    box.append(bar, out);
    var zoneColor = {
      ok: o.color || COLORS.meterOk,
      warm: o.warnColor || COLORS.meterWarn,
      hot: o.hotColor || COLORS.meterHot
    };
    // Soft zone blend (position-based thresholds only): colours fade into each other, no hard edge
    var smooth = o.basis !== "val" && !o.invert;
    var warnP = Math.max(0, Math.min(100, o.warnAt != null ? o.warnAt : METER_WARN_AT));
    var hotP = Math.max(warnP, Math.min(100, o.hotAt != null ? o.hotAt : METER_HOT_AT));
    var grad = "linear-gradient(" + (vert ? "to top" : "to right") + ", " +
      zoneColor.ok + " 0%, " + zoneColor.ok + " " + Math.max(0, warnP - 14) + "%, " +
      zoneColor.warm + " " + warnP + "%, " + zoneColor.warm + " " + Math.max(warnP, hotP - 6) + "%, " +
      zoneColor.hot + " " + hotP + "%, " + zoneColor.hot + " 100%)";
    return {
      node: box,
      refresh: function () {
        var s = ctl.state;
        var pos = Math.max(0, Math.min(1, Number(s.Position) || 0));
        fill.style[vert ? "height" : "width"] = (pos * 100).toFixed(1) + "%";
        var studioMeter = (pageOpts(cur()).skin || "studio") === "studio" && !o.color && !o.warnColor && !o.hotColor;
        if (studioMeter && pos > 0) {
          // Studio: one fixed green / yellow / red scale, revealed up to the level
          fill.style.backgroundImage = "linear-gradient(" + (vert ? "to top" : "to right") + ",#3DD68C 0%,#F5C542 70%,#E5484D 100%)";
          fill.style.backgroundSize = vert ? "100% " + (100 / pos).toFixed(2) + "%" : (100 / pos).toFixed(2) + "% 100%";
          fill.style.backgroundPosition = vert ? "0 100%" : "0 0";
          fill.style.backgroundRepeat = "no-repeat";
          fill.style.backgroundColor = "transparent";
        } else if (smooth && pos > 0) {
          // One gradient spans the whole bar; the fill only reveals the part up to the level
          fill.style.backgroundImage = grad;
          fill.style.backgroundSize = vert ? "100% " + (100 / pos).toFixed(2) + "%" : (100 / pos).toFixed(2) + "% 100%";
          fill.style.backgroundPosition = vert ? "0 100%" : "0 0";
          fill.style.backgroundRepeat = "no-repeat";
        } else if (pageOpts(cur()).skin === "modern" && !o.color && !o.warnColor && !o.hotColor) {
          // The modern skin gets a hardware-style green/yellow/red VU scale by default.
          fill.style.backgroundImage = vert
            ? "linear-gradient(to top,#3dd68c 0%,#3dd68c 36%,#f5c542 78%,#e5484d 100%)"
            : "linear-gradient(to right,#3dd68c 0%,#3dd68c 36%,#f5c542 78%,#e5484d 100%)";
          fill.style.backgroundSize = "100% 100%";
          fill.style.backgroundPosition = "0 0";
          fill.style.backgroundRepeat = "no-repeat";
          fill.style.backgroundColor = "transparent";
        } else {
          fill.style.backgroundImage = "none";
          fill.style.backgroundColor = zoneColor[meterZone(o, s)];
        }
        out.textContent = stateText(s);
      }
    };
  }

  // Type a number into a knob / fader: double-click it (or its value), or press a digit key / Enter
  function attachValueEdit(cx, box, out, focusEl) {
    if (cx.ro) return;
    var ctl = cx.ctl, editing = false;
    function begin(first) {
      if (editing) return;
      editing = true;
      var st = ctl.state, n = Number(st.Value);
      var inp = make("input", "val-edit");
      inp.type = "text";
      inp.inputMode = "decimal";
      inp.autocomplete = "off";
      inp.setAttribute("aria-label", "Type a value for " + cx.label);
      inp.value = first != null ? first : (isFinite(n) ? String(Math.round(n * 1000) / 1000) : "");
      var wasHidden = out.hidden, done = false;
      out.hidden = true;
      box.appendChild(inp);
      inp.focus();
      if (first == null) inp.select();
      function finish(apply, refocus) {
        if (done) return;
        done = true;
        editing = false;
        var v = parseFloat(inp.value.replace(",", "."));
        inp.remove();
        out.hidden = wasHidden;
        if (apply && isFinite(v)) {
          if (typeof st.ValueMin === "number") v = Math.max(st.ValueMin, v);
          if (typeof st.ValueMax === "number") v = Math.min(st.ValueMax, v);
          if (confirmed(cx)) ctl.update({ Value: v });
        }
        if (refocus) { try { focusEl.focus(); } catch (e) {} }
      }
      inp.onkeydown = function (e) {
        e.stopPropagation();
        if (e.key === "Enter") { e.preventDefault(); finish(true, true); }
        else if (e.key === "Escape") { e.preventDefault(); finish(false, true); }
      };
      inp.onblur = function () { finish(false, false); };
    }
    out.title = "Double-click to type a value";
    out.addEventListener("dblclick", function () { begin(); });
    focusEl.addEventListener("dblclick", function () { begin(); });
    focusEl.addEventListener("keydown", function (e) {
      if (e.ctrlKey || e.metaKey || e.altKey) return;
      if (/^[0-9.\-+]$/.test(e.key)) { e.preventDefault(); begin(e.key); }
      else if (e.key === "Enter") { e.preventDefault(); begin(); }
    });
  }

  // Horizontal or vertical slider (the vertical one is a rotated range input)
  function buildSlider(cx) {
    var ctl = cx.ctl;
    var o = cx.o;
    var vert = o.orient === "vertical";
    var knob = o.orient === "knob";
    var box = make("div", knob ? "input knob-input" : vert ? "input vert" : "input");
    if (knob) {
      var dial = make("div", "gain-knob");
      dial.style.setProperty("--knob-size", (Number(o.knobSize) || 64) + "px");
      dial.style.setProperty("--knob-color", o.color || "var(--accent)");
      dial.appendChild(make("span", "gain-knob-pointer"));
      var knobValue = make("output", "gain-knob-value");
      knobValue.hidden = !!o.hideValue;
      var active = false, lastY = 0, posNow = 0, timer = null;
      function setKnob(v, send) {
        posNow = Math.max(0, Math.min(1, v));
        dial.style.setProperty("--knob-angle", (-135 + posNow * 270) + "deg");
        dial.style.setProperty("--knob-fill", (posNow * 270) + "deg");   // arc spans 270deg, same as the pointer
        if (send) ctl.update({ Position: posNow });
      }
      dial.onpointerdown = function (e) {
        if (cx.ro) return;
        active = true; lastY = e.clientY;
        try { dial.setPointerCapture(e.pointerId); } catch (x) {}
        e.preventDefault();
      };
      dial.onpointermove = function (e) {
        if (!active) return;
        var dy = lastY - e.clientY; lastY = e.clientY;
        setKnob(posNow + dy / 180, false);
        if (timer) clearTimeout(timer);
        timer = setTimeout(function () { timer = null; ctl.update({ Position: posNow }); }, SLIDER_THROTTLE_MS);
      };
      function stopKnob() {
        if (!active) return;
        active = false;
        if (timer) { clearTimeout(timer); timer = null; }
        ctl.update({ Position: posNow });
      }
      dial.onpointerup = dial.onpointercancel = stopKnob;
      dial.setAttribute("role", "slider");
      dial.setAttribute("aria-label", ctl.name);
      dial.tabIndex = cx.ro ? -1 : 0;
      dial.onkeydown = function (e) {
        if (cx.ro) return;
        if (e.key === "ArrowUp" || e.key === "ArrowRight") { e.preventDefault(); setKnob(posNow + 0.01, true); }
        if (e.key === "ArrowDown" || e.key === "ArrowLeft") { e.preventDefault(); setKnob(posNow - 0.01, true); }
      };
      if (o.knobValue) {
        // Value text on the knob face: center, top center or bottom center
        knobValue.classList.add("on-dial", "pos-" + o.knobValue);
        dial.appendChild(knobValue);
        box.append(dial);
      } else {
        box.append(dial, knobValue);
      }
      attachValueEdit(cx, box, knobValue, dial);
      return {
        node: box,
        refresh: function () {
          if (!active) setKnob(ctl.state.Position, false);
          knobValue.textContent = stateText(ctl.state);
          dial.setAttribute("aria-valuenow", String(Math.round(posNow * 100)));
        }
      };
    }
    var range = make("input", "fader");   // v24: filled track and round colored thumb (see style.css)
    range.type = "range";
    range.min = 0;
    range.max = 1;
    range.step = 0.001;
    range.disabled = cx.ro;
    if (o.color) {
      range.style.accentColor = o.color;
      range.style.setProperty("--fc", o.color);
    }
    function setFill(v) { range.style.setProperty("--p", (Math.max(0, Math.min(1, Number(v) || 0)) * 100) + "%"); }
    setFill(0);
    var out = make("output");
    out.hidden = !!o.hideValue;
    var dragging = false;
    var timer = null;

    range.onpointerdown = function () { dragging = true; };
    range.onpointerup = range.onpointercancel = function () { dragging = false; };
    // Throttle writes while dragging
    range.oninput = function () {
      setFill(range.value);
      if (timer) return;
      timer = setTimeout(function () {
        timer = null;
        ctl.update({ Position: Number(range.value) });
      }, SLIDER_THROTTLE_MS);
    };

    if (vert) {
      var wrap = make("div", "vslider");
      wrap.style.setProperty("--len", (o.sliderLen || 160) + "px");
      wrap.appendChild(range);
      box.append(wrap, out);
    } else {
      box.append(range, out);
    }
    attachValueEdit(cx, box, out, range);
    return {
      node: box,
      refresh: function () {
        var s = ctl.state;
        if (!dragging) { range.value = s.Position; setFill(s.Position); }
        out.textContent = stateText(s);
      }
    };
  }

  function buildNumber(cx) {
    var ctl = cx.ctl;
    var o = cx.o;
    var isInt = o.numType === "int";
    var box = make("div", "input");
    var num = make("input");
    num.type = "number";
    // Integer: whole-number step (default 1); otherwise "any" unless a step is set
    num.step = isInt ? String(Math.max(1, Math.round(o.step || 1))) : (o.step ? String(o.step) : "any");
    num.disabled = cx.ro;
    var st = ctl.state;
    if (typeof st.ValueMin === "number" && typeof st.ValueMax === "number" && st.ValueMax > st.ValueMin) {
      num.min = String(st.ValueMin);
      num.max = String(st.ValueMax);
    }
    // Text shown in the box: rounded for Integer, fixed decimals for Float (when set)
    function shown(v) {
      if (v == null || v === "") return "";
      var n = Number(v);
      if (!isFinite(n)) return String(v);
      if (isInt) return String(Math.round(n));
      if (o.numType === "float" && o.decimals != null) return n.toFixed(o.decimals);
      return String(n);
    }
    // Applied on Enter or when the field loses focus
    function applyNum() {
      var v = Number(num.value);
      if (num.value === "" || isNaN(v)) return;
      if (isInt) { v = Math.round(v); num.value = String(v); }
      if (!confirmed(cx)) {
        num.value = shown(ctl.state.Value);
        return;
      }
      ctl.update(v);
    }
    if (o.enterOnly) {
      // Enter sends; leaving the field restores the live value
      num.onkeydown = function (e) { if (e.key === "Enter") { e.preventDefault(); applyNum(); } };
      num.onblur = function () { num.value = shown(ctl.state.Value); };
    } else {
      num.onchange = applyNum;
    }
    box.appendChild(num);
    return {
      node: box,
      refresh: function () {
        if (document.activeElement === num) return;
        num.value = shown(ctl.state.Value);
      }
    };
  }

  // Text control: Text Box, Read Only, Combo Box or List Box.
  // Combo / List fall back to a plain text box while the control has no choices.
  function buildText(cx, mode) {
    var ctl = cx.ctl;
    var o = cx.o;
    var readOnly = mode === "readonly";
    var useList = mode === "combobox" || mode === "listbox";
    var box = make("div", "input");
    var input = make("input");
    input.type = "text";
    input.readOnly = cx.ro || readOnly;
    var select = make("select");
    select.disabled = cx.ro;
    if (mode === "listbox") {
      select.size = Math.max(2, Math.round(o.rows || 5));
      select.classList.add("listbox");
    }

    // Applied immediately: list on change, text on Enter / focus loss
    function applyText() {
      if (readOnly) return;
      if (!confirmed(cx)) { input.value = stateText(ctl.state); return; }
      ctl.update(input.value);
    }
    if (o.enterOnly && !readOnly) {
      input.onkeydown = function (e) { if (e.key === "Enter") { e.preventDefault(); applyText(); } };
      input.onblur = function () { input.value = stateText(ctl.state); };
    } else {
      input.onchange = applyText;
    }
    select.onchange = function () {
      if (!confirmed(cx)) { select.value = stateText(ctl.state); return; }
      ctl.update(select.value);
    };

    box.append(input, select);
    return {
      node: box,
      refresh: function () {
        var text = stateText(ctl.state);
        var list = useList ? choiceList(cx.comp, ctl) : [];
        var useSelect = list.length > 0;
        input.hidden = useSelect;
        select.hidden = !useSelect;
        if (useSelect) {
          fillSelect(select, list);
          if (document.activeElement !== select) select.value = text;
        } else if (document.activeElement !== input) {
          input.value = text;
        }
      }
    };
  }

  // HTTP API and text controls take the choice itself; numeric enumerations via QRWC use a position
  function writeChoice(ctl, list, value) {
    var idx = list.indexOf(value);
    var textual = /text|string/i.test(String(ctl.state.Type || ""));
    if (ctl.http || textual || idx < 0 || list.length < 2) return ctl.update(value);
    return ctl.update({ Position: idx / (list.length - 1) });
  }

  // Combo Box or List Box for a numeric (enumerated) control
  function buildChoice(cx, asList) {
    var ctl = cx.ctl;
    var o = cx.o;
    var box = make("div", "input");
    var select = make("select");
    select.disabled = cx.ro;
    if (asList) {
      select.size = Math.max(2, Math.round(o.rows || 5));
      select.classList.add("listbox");
    }
    select.onchange = function () {
      if (!confirmed(cx)) { select.value = stateText(ctl.state); return; }
      writeChoice(ctl, choiceList(cx.comp, ctl), select.value);
    };
    box.appendChild(select);
    return {
      node: box,
      refresh: function () {
        var text = stateText(ctl.state);
        fillSelect(select, choiceList(cx.comp, ctl));
        if (document.activeElement !== select) select.value = text;
      }
    };
  }

  // Plain read-only text (any kind of control)
  function buildReadout(cx) {
    var ctl = cx.ctl;
    var o = cx.o;
    var box = make("div", "input");
    var out = make("div", "readout");
    if (o.size) out.dataset.size = o.size;
    if (o.color) out.style.color = o.color;
    if (o.shadow) out.style.textShadow = TEXT_SHADOW();
    box.appendChild(out);
    return {
      node: box,
      refresh: function () {
        var s = ctl.state;
        if (cx.fam === "bool") out.textContent = s.Bool ? (o.onLabel || "ON") : (o.offLabel || "OFF");
        else out.textContent = stateText(s);
      }
    };
  }

  function buildWidget(comp, ctl, o) {
    var w = buildWidgetRaw(comp, ctl, o);
    applyModuleSize(effectiveKind(comp, ctl, o), o, w.node);
    return w;
  }

  // Module size (modW / modH) scales the widget itself, not the row frame.
  // Knob diameter (knobSize) and vertical length (sliderLen) have their own options.
  function applyModuleSize(kind, o, node) {
    var W = Number(o.modW) || 0, H = Number(o.modH) || 0;
    if (!W && !H) return;
    function q(s) { return node.querySelector(s); }
    function px(v) { return v + "px"; }
    var el;
    switch (kind) {
      case "toggle": case "momentary": case "trigger": case "statetrigger":
        el = q(".tbtn");
        if (el) {
          if (W) { el.style.width = px(W); el.style.minWidth = "0"; }
          if (H) el.style.height = px(H);
        }
        break;
      case "switch":
        el = q(".switch");
        var track = q(".track"), knob = q(".knob");
        if (!el || !track || !knob) break;
        var sw = W || (o.swInside ? 60 : 46), sh = H || 26;
        track.style.width = px(sw); track.style.height = px(sh); track.style.borderRadius = px(sh / 2);
        knob.style.width = knob.style.height = px(Math.max(4, sh - 6));
        el.style.setProperty("--sw-dx", px(sw - sh));
        break;
      case "slider":
        if (o.orient === "knob") break;
        var vert = o.orient === "vertical", r = q("input.fader");
        if (!r) break;
        var thick = vert ? W : H;   // horizontal: W = length, H = thickness; vertical: W = thickness
        if (thick) {
          r.style.setProperty("--tkh", px(thick));
          r.style.setProperty("--thb", px(thick + 11));
          if (!vert) r.style.height = px(Math.max(24, thick + 15));
          else if (q(".vslider")) q(".vslider").style.width = px(Math.max(44, thick + 24));
        }
        if (!vert && W) { r.style.flex = "none"; r.style.width = px(W); }
        break;
      case "meter":
        el = q(".meter");
        if (!el) break;
        if (W) { if (o.orient !== "vertical") el.style.flex = "none"; el.style.width = px(W); }
        if (H && o.orient !== "vertical") el.style.height = px(H);
        break;
      case "number": case "textbox": case "readonly": case "combobox": case "listbox":
        Array.prototype.forEach.call(node.querySelectorAll("input, select"), function (x) {
          if (W) { x.style.flex = "none"; x.style.width = px(W); }
          if (H) x.style.height = px(H);
        });
        break;
    }
  }

  function buildWidgetRaw(comp, ctl, o) {
    var kind = effectiveKind(comp, ctl, o);
    var cx = {
      comp: comp,
      ctl: ctl,
      o: o,
      ro: isReadOnly(ctl.state) || !!o.locked,
      label: o.label || ctl.name,
      fam: ctlFamily(ctl)
    };
    switch (kind) {
      case "status":    return buildStatus(cx);
      case "led":       return buildLed(cx);
      case "toggle":
      case "momentary":
      case "trigger":
      case "statetrigger":
      case "switch":    return buildButtons(cx, kind);
      case "textbox":
      case "readonly":  return buildText(cx, kind);
      case "combobox":
      case "listbox":
        return cx.fam === "text" ? buildText(cx, kind) : buildChoice(cx, kind === "listbox");
      case "meter":     return buildMeter(cx);
      case "slider":    return buildSlider(cx);
      case "readout":   return buildReadout(cx);
      default:          return buildNumber(cx);
    }
  }

  // ===========================================================
  // Edit mode form fields
  // ===========================================================
  function fieldWrap(text, input) {
    var label = make("label", "field");
    label.appendChild(make("span", "", text));
    label.appendChild(input);
    return label;
  }

  function fieldText(text, get, set, placeholder) {
    var input = make("input");
    input.type = "text";
    input.value = get() || "";
    if (placeholder) input.placeholder = placeholder;
    input.oninput = function () { set(input.value); };
    return fieldWrap(text, input);
  }

  function fieldNum(text, get, set, placeholder) {
    var input = make("input");
    input.type = "number";
    input.step = "any";
    var v = get();
    input.value = v != null ? v : "";
    if (placeholder) input.placeholder = placeholder;
    input.oninput = function () { set(input.value); };
    return fieldWrap(text, input);
  }

  // Integer input (min..max); an empty box means the default
  function fieldInt(text, get, set, placeholder, min, max) {
    var input = make("input");
    input.type = "number";
    input.step = "1";
    input.min = String(min);
    input.max = String(max);
    if (placeholder) input.placeholder = placeholder;
    function sync() { var v = get(); input.value = v != null ? v : ""; }
    input.oninput = function () { set(input.value); };
    input.onchange = sync;   // show the value that was really stored
    sync();
    return fieldWrap(text, input);
  }

  function fieldBool(text, get, set) {
    var label = make("label", "field chk");
    var cb = make("input");
    cb.type = "checkbox";
    cb.checked = !!get();
    cb.onchange = function () { set(cb.checked); };
    label.append(cb, make("span", "", text));
    return label;
  }

  function fieldSelect(text, options, get, set) {
    var select = make("select");
    options.forEach(function (o) {
      var opt = make("option", "", o[1]);
      opt.value = o[0];
      select.appendChild(opt);
    });
    select.value = get() || "";
    select.onchange = function () { set(select.value); };
    return fieldWrap(text, select);
  }

  // Color picker with a button that goes back to the default color
  // (the legacy Edit mode only picks #rrggbb; the Editor also supports alpha)
  function fieldColor(text, get, set, dflt) {
    var box = make("div", "field colorfield");
    var input = make("input");
    input.type = "color";
    var reset = make("button", "secondary small", "Default");
    reset.type = "button";
    var row = make("div", "colorrow");
    function sync() {
      var v = get();
      input.value = v ? String(v).slice(0, 7) : dflt;
      box.classList.toggle("isdefault", !v);
    }
    input.oninput = function () { set(input.value); sync(); };
    reset.onclick = function () { set(undefined); sync(); };
    row.append(input, reset);
    box.append(make("span", "", text), row);
    sync();
    return box;
  }

  function fieldHead(text) { return make("h3", "", text); }

  // ===========================================================
  // Settings panels (Edit mode)
  // ===========================================================
  function buildPagePanel() {
    var box = $("pagepanel");
    function get(key) { return pageOpts(draft)[key]; }
    function put(key, v) {
      setPageOpt(draft, key, v);
      applyPage(draft.page);
    }
    // Checked = shown; the stored option is the "hide" flag
    function show(label, key) {
      return fieldBool(label, function () { return !get(key); }, function (v) { put(key, !v); });
    }
    var grid = make("div", "fields");
    grid.append(
      fieldText("Page title", function () { return get("title"); }, function (v) { put("title", v); }, "Q-SYS Web Control"),
      fieldSelect("Theme", [["", "Auto (follow the device)"], ["light", "Light"], ["dark", "Dark"]],
        function () { return get("theme"); }, function (v) { put("theme", v); }),
      fieldSelect("Density", [["", "Normal"], ["compact", "Compact"]],
        function () { return get("density"); }, function (v) { put("density", v); }),
      fieldSelect("Width", [["", "Normal (960 px)"], ["wide", "Wide (1400 px)"], ["full", "Full width"]],
        function () { return get("width"); }, function (v) { put("width", v); }),
      fieldColor("Title bar color",
        function () { return get("headColor"); }, function (v) { put("headColor", v); }, "#12324a"),
      fieldSelect("Header text align", [["", "Left (default)"], ["center", "Center"], ["right", "Right"]],
        function () { return get("headAlign"); }, function (v) { put("headAlign", v); }),
      fieldInt("Columns of Code Name modules (1-20)",
        function () { return get("columns"); }, function (v) { put("columns", v); }, "1", 1, 20),
      fieldSelect("Label position (all controls)", LABEL_POS_CHOICES,
        function () { return get("labelPos"); }, function (v) { put("labelPos", v); }),
      fieldSelect("Text align, horizontal (all modules)", H_CHOICES,
        function () { return get("textH") || "left"; }, function (v) { put("textH", v); }),
      fieldSelect("Text align, vertical (all modules)", V_CHOICES,
        function () { return get("textV") || "top"; }, function (v) { put("textV", v); }),
      fieldHead("Text sizes in px (empty = default)"),
      fieldNum("Label size (all controls)",
        function () { return get("labelSize"); }, function (v) { put("labelSize", v); }, "13"),
      fieldNum("Control text size (buttons, inputs, readouts)",
        function () { return get("textSize"); }, function (v) { put("textSize", v); }, "auto"),
      fieldHead("Icons"),
      fieldText("Icon font file (in the served folder, e.g. icons.woff2)",
        function () { return get("iconFontFile"); }, function (v) { put("iconFontFile", v); }, "icons.woff2"),
      fieldHead("Header lines"),
      show("Show title header", "hideHeader"),
      show("Show status line", "hideStatus"),
      show("Show endpoint and targets line", "hideEndpoint"),
      show("Show Core / Emulation description line", "hideHint"),
      fieldHead("Log"),
      show("Show log panel (always shown in Edit mode)", "hideLog")
    );
    box.replaceChildren(make("h2", "", "Page settings"), grid);
  }

  function buildModulePanel(comp, style) {
    var box = make("div", "settings");
    function get(key) { return compOpts(draft, comp)[key]; }
    function put(key, v) {
      setCompOpt(draft, comp, key, v);
      style();
      scheduleGraphs();
    }
    var grid = make("div", "fields");
    var reset = make("button", "secondary small", "Reset this Code Name");
    reset.type = "button";
    reset.onclick = function () {
      delete draft.comp[comp];
      style();
      render();
    };
    grid.append(
      fieldText("Title", function () { return get("title"); }, function (v) { put("title", v); }, comp),
      fieldSelect("Title align", [["", "Left (default)"], ["center", "Center"], ["right", "Right"]],
        function () { return get("titleAlign"); }, function (v) { put("titleAlign", v); }),
      fieldInt("Columns inside this Code Name (1-20, empty = auto fit)",
        function () { return get("columns"); }, function (v) { put("columns", v); }, "auto", 1, 20),
      fieldInt("Width on the page, columns used (1-20)",
        function () { return get("span"); }, function (v) { put("span", v); }, "1", 1, 20),
      fieldSelect("Label position (all controls here)", LABEL_POS_CHOICES,
        function () { return get("labelPos"); }, function (v) { put("labelPos", v); }),
      fieldBool("Hide all labels here", function () { return get("hideLabel"); }, function (v) { put("hideLabel", v); }),
      fieldSelect("Block align, horizontal", H_CHOICES,
        function () { return get("alignH") || "left"; }, function (v) { put("alignH", v); }),
      fieldSelect("Block align, vertical", V_CHOICES,
        function () { return get("alignV") || "top"; }, function (v) { put("alignV", v); }),
      fieldSelect("Text align, horizontal", H_CHOICES,
        function () { return get("textH") || pageOpts(draft).textH || "left"; }, function (v) { put("textH", v); }),
      fieldSelect("Text align, vertical", V_CHOICES,
        function () { return get("textV") || pageOpts(draft).textV || "top"; }, function (v) { put("textV", v); }),
      fieldColor("Accent color", function () { return get("accent"); }, function (v) { put("accent", v); }, COLORS.accent),
      fieldBool("Disable collapsed (module always stays open)", function () { return !!get("noCollapse"); },
        function (v) { put("noCollapse", v); if (v) put("collapsed", false); render(); }),
      fieldBool("Hide the module title", function () { return get("hideTitle"); }, function (v) { put("hideTitle", v); }),
      fieldBool("Title drop shadow", function () { return get("titleShadow"); }, function (v) { put("titleShadow", v); }),
      fieldBool("Start collapsed (a choice made in a browser overrides this)", function () { return get("collapsed"); },
        function (v) { if (!get("noCollapse")) put("collapsed", v); }),
      fieldHead("Graph view (Parametric EQ / Graphic EQ / RTA)"),
      fieldSelect("Show as", [["", "Controls only"], ["peq", "PEQ graph"], ["geq", "GEQ graph"], ["rta", "RTA graph"]],
        function () { return get("view"); }, function (v) { put("view", v); render(); }),
      fieldNum("Graph height in px", function () { return get("viewH"); }, function (v) { put("viewH", v); }, "240"),
      fieldSelect("Graph style", [["", "Curve (default)"], ["bar", "Bars"]],
        function () { return get("graphStyle") === "bar" ? "bar" : ""; }, function (v) { put("graphStyle", v); render(); }),
      fieldBool("Graph only (hide the control rows)", function () { return get("hideCtls"); }, function (v) { put("hideCtls", v); }),
      fieldNum("EQ range +/- dB", function () { return get("dbRange"); }, function (v) { put("dbRange", v); }, "PEQ 20 / GEQ 18"),
      fieldText("RTA Code Name to draw behind this EQ", function () { return get("overlay"); }, function (v) { put("overlay", v); }, "e.g. RTA1"),
      fieldNum("RTA min dB", function () { return get("rtaMin"); }, function (v) { put("rtaMin", v); }, "-80"),
      fieldNum("RTA max dB", function () { return get("rtaMax"); }, function (v) { put("rtaMax", v); }, "20"),
      fieldText("RTA frequency vector (control name, or in1)", function () { return get("rtaFreq"); }, function (v) { put("rtaFreq", v); }, "auto"),
      fieldText("RTA level vector (control name, or in2)", function () { return get("rtaLevel"); }, function (v) { put("rtaLevel", v); }, "auto"),
      fieldText("RTA max RMS vector (control name, or in3)", function () { return get("rtaPeak"); }, function (v) { put("rtaPeak", v); }, "auto"),
      fieldHead("Text sizes in px (empty = follow the page)"),
      fieldNum("Title size", function () { return get("titleSize"); }, function (v) { put("titleSize", v); }, "18"),
      fieldNum("Label size (all controls here)", function () { return get("labelSize"); }, function (v) { put("labelSize", v); }, "auto"),
      fieldNum("Control text size (all controls here)", function () { return get("textSize"); }, function (v) { put("textSize", v); }, "auto"),
      reset
    );
    box.appendChild(grid);
    return box;
  }

  // The settings of one control; the fields depend on the widget kind that is in effect
  function buildCtlPanel(comp, ctl, paintRow) {
    var name = ctl.name;
    var fam = ctlFamily(ctl);
    var box = make("div", "settings");

    function get(key) {
      var v = ctlOpts(draft, comp, name)[key];
      if (v === undefined || v === null || v === "") {
        // Fall back to the CodeName / page value, then to the built-in default
        var co = compOpts(draft, comp);
        var po = pageOpts(draft);
        if (key === "textH") return co.textH || po.textH || "left";
        if (key === "textV") return co.textV || po.textV || "top";
        if (key === "widgetAlign") return "left";
      }
      return v;
    }
    
    function put(key, v, refill) {
      setCtlOpt(draft, comp, name, key, v);
      paintRow();
      if (refill) fill();
    }
    function txt(label, key, ph) {
      return fieldText(label, function () { return get(key); }, function (v) { put(key, v); }, ph);
    }
    function num(label, key, ph) {
      return fieldNum(label, function () { return get(key); }, function (v) { put(key, v); }, ph);
    }
    function chk(label, key, refill) {
      return fieldBool(label, function () { return get(key); }, function (v) { put(key, v, refill); });
    }
    function clr(label, key, dflt) {
      return fieldColor(label, function () { return get(key); }, function (v) { put(key, v); }, dflt);
    }
    function sel(label, key, options, refill) {
      return fieldSelect(label, options, function () { return get(key); }, function (v) { put(key, v, refill); });
    }
    function col(label, key, ph) {
      return fieldInt(label, function () { return get(key); }, function (v) { put(key, v); }, ph, 1, 20);
    }

    function fill() {
      var kind = effectiveKind(comp, ctl, ctlOpts(draft, comp, name));
      var isBtn = BTN_KINDS.indexOf(kind) >= 0;
      var single = kind === "momentary" || kind === "trigger";
      var g = make("div", "fields");

      // 1. Basic information
      var kinds = [["", "Auto (" + KIND_LABELS[detectKind(comp, ctl)] + ")"]];
      KINDS_BY_FAMILY[fam].forEach(function (k) { kinds.push([k, KIND_LABELS[k]]); });
      g.append(
        fieldHead("Basic"),
        sel("Widget type", "kind", kinds, true),
        txt("Label", "label", name),
        txt("Note (small text under the label)", "note")
      );

      // 2. Placement and label visibility
      g.append(
        fieldHead("Placement and label"),
        sel("Widget Position", "widgetAlign", H_CHOICES),
        sel("Label position", "labelPos", LABEL_POS_CHOICES),
        chk("Hide the label", "hideLabel")
      );
      if (isBtn || kind === "switch" || kind === "led") {
        g.append(chk("Hide the text on the control", "hideText"));
      }

      // 3. Text formatting (common to every widget kind)
      g.append(
        fieldHead("Text formatting"),
        sel("Text align, horizontal", "textH", H_CHOICES),
        sel("Text align, vertical", "textV", V_CHOICES),
        fieldHead("Text size in px (empty = follow the Code Name / page)"),
        num("Label size", "labelSize", "auto"),
        num("Control text size", "textSize", "auto")
      );

      // 4. Widget-specific settings
      if (isBtn || kind === "switch") {
        var d = BTN_DEFAULTS[kind];
        g.append(fieldHead("Button labels and colors"));
        if (single) {
          g.append(
            txt("Label (idle)", "offLabel", d.off),
            txt("Label (while pressed)", "onLabel", d.on),
            clr("Color (idle)", "offColor", d.offColor),
            clr("Color (while pressed)", "onColor", d.onColor)
          );
        } else {
          g.append(
            txt("Label when ON", "onLabel", d.on),
            txt("Label when OFF", "offLabel", d.off),
            clr("Color when ON (active)", "onColor", d.onColor),
            clr("Color when OFF (inactive)", "offColor", d.offColor)
          );
        }
      }
      if (kind === "trigger" || kind === "statetrigger") {
        g.append(
          fieldHead("Trigger"),
          num("Pulse length in ms (0 = shortest)", "pulseMs", "0")
        );
      }
      if (isBtn) {
        g.append(
          fieldHead("Button size and shape"),
          num("Width in px (empty = auto)", "btnW", "auto"),
          num("Height in px (empty = auto)", "btnH", "auto"),
          num("Corner radius in px", "radius", "6"),
          fieldHead("Button icon"),
          txt(single ? "Icon (idle)" : "Icon when OFF", "iconOff", "U+E8AC / \\e8ac / ligature"),
          txt(single ? "Icon (while pressed)" : "Icon when ON", "iconOn", "U+E8AC / \\e8ac / ligature"),
          txt("Font family (empty = page icon font)", "iconFont", "QSysIcons"),
          num("Icon size in px", "iconSize", "auto"),
          sel("Icon position", "iconPos", [["", "Left of text"], ["top", "Above text"], ["only", "Icon only"]])
        );
      }
      if (kind === "led") {
        g.append(
          fieldHead("Indicator labels and colors"),
          txt("Label when ON", "onLabel", "ON"),
          txt("Label when OFF", "offLabel", "OFF"),
          clr("Color when ON", "onColor", COLORS.ledOn),
          clr("Color when OFF", "offColor", COLORS.ledOff)
        );
      }
      if (kind === "listbox") {
        g.append(fieldHead("List box"), num("Visible rows", "rows", "5"));
      }
      if (kind === "slider") {
        g.append(
          fieldHead("Slider"),
          sel("Display style", "orient", [["", "Horizontal fader"], ["vertical", "Vertical fader"], ["knob", "Rotary knob"]], true),
          clr("Slider color", "color", COLORS.slider),
          chk("Hide the value text", "hideValue")
        );
        if (get("orient") === "vertical") g.append(num("Vertical length in px", "sliderLen", "160"));
      }
      if (kind === "number") {
        g.append(
          fieldHead("Number box"),
          sel("Number type", "numType", [["", "Auto (any number)"], ["int", "Integer"], ["float", "Float"]], true),
          num("Step", "step", get("numType") === "int" ? "1" : "any")
        );
        if (get("numType") === "float") g.append(num("Decimals (0-6)", "decimals", "auto"));
      }
      if (kind === "meter") {
        var plain = get("basis") !== "val" && !get("invert");
        g.append(
          fieldHead("Meter"),
          sel("Orientation", "orient", [["", "Horizontal"], ["vertical", "Vertical"]], true),
          clr("Normal color", "color", COLORS.meterOk),
          clr("Warning color", "warnColor", COLORS.meterWarn),
          clr("Hot color", "hotColor", COLORS.meterHot),
          sel("Threshold unit", "basis", [["", "Bar position (0 - 100 %)"], ["val", "Control value (e.g. dB)"]], true),
          num("Warning threshold", "warnAt", plain ? String(METER_WARN_AT) : "off"),
          num("Hot threshold", "hotAt", plain ? String(METER_HOT_AT) : "off"),
          chk("Invert (low values are bad)", "invert", true),
          chk("Hide the value text", "hideValue")
        );
        if (get("orient") === "vertical") g.append(num("Vertical length in px", "sliderLen", "160"));
      }
      if (kind === "readout") {
        g.append(fieldHead("Readout"));
        if (fam === "bool") {
          g.append(txt("Text when ON", "onLabel", "ON"), txt("Text when OFF", "offLabel", "OFF"));
        }
        g.append(
          clr("Text color", "color", COLORS.text),
          chk("Drop shadow", "shadow"),
          sel("Size", "size", [["", "Normal"], ["large", "Large"], ["xlarge", "Extra large"]])
        );
      }

      // 5. Behavior and grid layout
      var reset = make("button", "secondary small", "Reset this control");
      reset.type = "button";
      reset.onclick = function () {
        resetCtl(draft, comp, name);
        paintRow();
        fill();
      };
      g.append(
        fieldHead("Behavior and layout"),
        chk("Lock (view only, no input from this page)", "locked")
      );
      // Momentary sends on pointer down, so a confirm dialog cannot be used there
      if (kind !== "momentary") g.append(chk("Ask for confirmation before sending", "confirm"));
      g.append(
        chk("Full-width row (when the Code Name has several columns)", "full"),
        col("Column span (1-20, when the Code Name has several columns)", "span", "1"),
        reset
      );
      box.replaceChildren(g);
    }

    fill();
    return box;
  }
  
    function hideBox(checked, text, onChange) {
    var label = make("label", "hide");
    var cb = make("input");
    cb.type = "checkbox";
    cb.checked = checked;
    cb.onchange = function () { onChange(cb.checked); };
    label.append(cb, document.createTextNode(text));
    return label;
  }

  // ----- small popup menus (the "..." buttons) -----
  var openMenuEl = null;

  function closeMenus() {
    if (!openMenuEl) return;
    openMenuEl.hidden = true;
    if (openMenuEl._btn) openMenuEl._btn.setAttribute("aria-expanded", "false");
    openMenuEl = null;
  }

  // items: [{ text, onClick, disabled, cls }]; returns the wrapper node
  function makeMenu(title, items) {
    var wrap = make("div", "menu");
    var btn = make("button", "icon", "\u22EF");
    btn.type = "button";
    btn.title = title;
    btn.setAttribute("aria-label", title);
    btn.setAttribute("aria-haspopup", "menu");
    btn.setAttribute("aria-expanded", "false");
    var list = make("div", "menu-list");
    list.setAttribute("role", "menu");
    list.hidden = true;
    list._btn = btn;
    items.forEach(function (it) {
      var b = make("button", it.cls || "", it.text);
      b.type = "button";
      b.setAttribute("role", "menuitem");
      b.disabled = !!it.disabled;
      b.onclick = function () {
        closeMenus();
        it.onClick();
      };
      list.appendChild(b);
    });
    btn.onclick = function (e) {
      e.stopPropagation();   // the document click handler would close the menu again
      var opening = list.hidden;
      closeMenus();
      if (opening) {
        list.hidden = false;
        btn.setAttribute("aria-expanded", "true");
        openMenuEl = list;
      }
    };
    wrap.append(btn, list);
    return wrap;
  }

  // ----- drag and drop (Edit mode; HTML5 DnD, desktop browsers) -----
  var dragInfo = null;   // { type: "ctl" | "comp", comp, name } while dragging

  function clearDropMarks() {
    document.querySelectorAll("[data-drop]").forEach(function (el) {
      delete el.dataset.drop;
      delete el.dataset.axis;
    });
  }

  function markDrop(el, before, axis) {
    clearDropMarks();
    el.dataset.drop = before ? "before" : "after";
    el.dataset.axis = axis;
  }

  // True when the pointer is in the first half of the element
  function inFirstHalf(e, el, axis) {
    var r = el.getBoundingClientRect();
    return axis === "x" ? (e.clientX - r.left) < r.width / 2 : (e.clientY - r.top) < r.height / 2;
  }

  // Drop direction inside a CodeName grid: left / right with several columns, otherwise up / down
  function rowAxis(row, compName, ctlName) {
    var cols = Number(row.parentNode && row.parentNode.dataset.cols) || 1;
    var wide = cols < 2 || !!ctlOpts(draft, compName, ctlName).full;
    return wide ? "y" : "x";
  }

  // el is dimmed while dragging; img (optional) is the picture that follows the pointer
  function startDrag(e, info, el, img) {
    dragInfo = info;
    e.dataTransfer.effectAllowed = "move";
    try { e.dataTransfer.setData("text/plain", info.name); } catch (x) {}   // Firefox needs data
    try { e.dataTransfer.setDragImage(img || el, 12, 12); } catch (x) {}
    // Dim after the drag image has been captured
    setTimeout(function () { el.classList.add("dragging"); }, 0);
  }

  function endDrag(el) {
    dragInfo = null;
    el.classList.remove("dragging");
    clearDropMarks();
  }

  // Move "from" next to "to" inside a name list; returns the new list or null
  function dropMove(names, from, to, before) {
    var i = names.indexOf(from);
    if (i < 0 || from === to) return null;
    names.splice(i, 1);
    var k = names.indexOf(to);
    if (k < 0) return null;
    names.splice(before ? k : k + 1, 0, from);
    return names;
  }

  // ----- copy / paste of control settings (Edit mode) -----
  var clip = null;   // { fam, src, opts } copied from one control

  function refreshPasteButtons() {
    document.querySelectorAll(".pastebtn").forEach(function (b) {
      b.disabled = !clip;
      if (clip) b.title = "Paste the settings copied from " + clip.src;
    });
  }

  function copyProps(compName, ctl) {
    clip = {
      fam: ctlFamily(ctl),
      src: compName + "/" + ctl.name,
      opts: JSON.parse(JSON.stringify(ctlOpts(draft, compName, ctl.name)))
    };
    refreshPasteButtons();
    log("Copied settings of " + clip.src + " (" + Object.keys(clip.opts).length + " options)");
  }

  // Replace the options of one control with the copied ones.
  // label / note always stay; kind is only taken from a control of the same family.
  function applyClip(compName, ctl) {
    var fam = ctlFamily(ctl);
    var old = ctlOpts(draft, compName, ctl.name);
    var keep = {};
    ["label", "note"].forEach(function (k) { if (old[k] !== undefined) keep[k] = old[k]; });
    if (clip.fam !== fam && old.kind) keep.kind = old.kind;

    resetCtl(draft, compName, ctl.name);
    Object.keys(keep).forEach(function (k) { setCtlOpt(draft, compName, ctl.name, k, keep[k]); });
    Object.keys(clip.opts).forEach(function (k) {
      if (k === "label" || k === "note") return;
      if (k === "kind" && clip.fam !== fam) return;
      setCtlOpt(draft, compName, ctl.name, k, clip.opts[k]);
    });
  }

  function pasteProps(compName, ctl) {
    if (!clip) return;
    applyClip(compName, ctl);
    log("Pasted settings to " + compName + "/" + ctl.name);
    render();
  }

  // Paste to every control of the same family as the copied one
  function pasteAll(comp) {
    if (!clip) return;
    var n = 0;
    comp.controls.forEach(function (ctl) {
      if (ctlFamily(ctl) !== clip.fam) return;
      applyClip(comp.name, ctl);
      n++;
    });
    log("Pasted settings to " + n + " control(s) in " + comp.name);
    render();
  }

  function setAllHidden(comp, on) {
    comp.controls.forEach(function (ctl) { setCtlHidden(draft, comp.name, ctl.name, on); });
    render();
  }

  function foldAll(on) {
    model().forEach(function (c) { editFold[c.name] = on; });
    render();
  }

  // ----- columns and restyle -----
  // Columns that really fit: the configured count, limited by the card width (and by the phone limit).
  // minPx is the narrowest column; a CodeName that is in Edit needs more room for its tools.
  function effectiveCols(card, wanted, minPx) {
    if (wanted < 2 || !card.isConnected) return 1;   // an unattached card has no width yet
    var cap = window.innerWidth <= 640 ? MOBILE_MAX_COLS : MAX_COLUMNS;
    var w = card.clientWidth - 40;                                   // card padding
    var fit = Math.floor((w + 20) / ((minPx || MIN_COL_PX) + 20));   // 20 = column gap
    return Math.max(1, Math.min(wanted, cap, fit));
  }

  // Columns of CodeName modules on the page: the configured count, limited by the page width
  function pageColsNow() {
    var box = $("components");
    var wanted = Number(pageOpts(cur()).columns) || 1;
    if (wanted < 2 || !box || !box.clientWidth) return 1;
    if (window.innerWidth <= 640) return MOBILE_PAGE_COLS;
    var fit = Math.floor((box.clientWidth + 16) / (MIN_CARD_PX + 16));   // 16 = gap between cards
    return Math.max(1, Math.min(wanted, MAX_PAGE_COLUMNS, fit));
  }

  // Text alignment variables, read by the CSS. An unset value is removed, so it is inherited
  // (control -> CodeName module -> page).
  function setAlignVars(el, h, v) {
    var st = el.style;
    if (h) {
      st.setProperty("--th", H_TEXT[h]);    // text-align
      st.setProperty("--thf", H_FLEX[h]);   // justify-content of the widgets
    } else {
      st.removeProperty("--th");
      st.removeProperty("--thf");
    }
    if (v) st.setProperty("--tv", SELF[v]); // align-items / align-content of a control row
    else st.removeProperty("--tv");
  }

  // The grid of CodeName modules: column count and the page-wide text alignment
  function layoutPage() {
    var box = $("components");
    if (!box) return;
    var cols = pageColsNow();
    var free = !!pageOpts(cur()).freeLayout;
    box.dataset.cols = String(cols);
    box.classList.toggle("free-layout", free);
    box.style.position = free ? "relative" : "";
    box.style.display = free ? "block" : "";
    box.style.minHeight = free ? ((Number(pageOpts(cur()).canvasHeight) || 900) + "px") : "";
    box.style.height = free && pageOpts(cur()).canvasHeight ? (Number(pageOpts(cur()).canvasHeight) + "px") : "";
    // Free canvas: fixed reference width, scaled (CSS zoom) to the window so it looks like the editor
    var phone = window.innerWidth <= MOBILE_BELOW_PX && !mobileView;   // old phone fallback: the cards are stacked
    var P = pageOpts(cur());
    var cw = Number(P.canvasWidth) || (mobileView ? DEFAULT_MOBILE_W : DEFAULT_CANVAS_W);
    var ch = Number(P.canvasHeight) || 0;
    var scale = 1;
    var shift = 0;
    if (free && !phone) {
      var mainEl = box.parentNode, mcs = getComputedStyle(mainEl);
      var avail = mainEl.clientWidth - parseFloat(mcs.paddingLeft) - parseFloat(mcs.paddingRight);
      var sm = P.autoScale || "grow";   // default: fit the width, also enlarge
      if (avail > 0 && sm !== "off") {
        if (sm === "fit" && ch) {
          // Whole canvas (width and height) inside the window, enlarged when there is room
          var boxTop = Math.max(0, box.getBoundingClientRect().top + window.scrollY);
          var availH = Math.max(120, window.innerHeight - boxTop);
          scale = Math.min(avail / cw, availH / ch);
        } else {
          scale = (sm === "grow" || sm === "fit") ? avail / cw : Math.min(1, avail / cw);
        }
        // Center the canvas when it is narrower than the window
        if ((mobileView || sm === "fit") && cw * scale < avail) shift = (avail - cw * scale) / 2 / scale;
      }
    }
    box.style.zoom = scale === 1 ? "" : String(scale);
    box.style.marginLeft = shift > 0 ? shift + "px" : "";
    box.style.width = free && !phone ? cw + "px" : "";
    box.style.maxWidth = "none";
    box.style.overflowX = "";
    box.style.gridTemplateColumns = free ? "none" : "repeat(" + cols + ", minmax(0, 1fr))";
    setAlignVars(box, pageOpts(cur()).textH, pageOpts(cur()).textV);
  }

  // Drop direction between CodeName modules: left / right in a multi-column page, otherwise up / down
  function cardAxis(card) {
    var cols = Number($("components").dataset.cols) || 1;
    var m = /span (\d+)/.exec(card.style.gridColumn || "");
    var span = m ? Number(m[1]) : 1;
    return (cols > 1 && span < cols) ? "x" : "y";
  }

  // Restyle every card (columns, text sizes, spans) without rebuilding the widgets.
  // The page grid is laid out first because the card widths depend on it.
  function resizeAll() {
    layoutPage();
    document.querySelectorAll("#components > .card").forEach(function (c) { if (c._style) c._style(); });
    // Free layout: the container is as tall as the lowest card
    var fbox = $("components");
    var fitFixed = pageOpts(cur()).autoScale === "fit" && !!pageOpts(cur()).canvasHeight;   // fixed canvas height: keep it
    if (fbox && fbox.classList.contains("free-layout") && !fitFixed) {
      var bottom = 0;
      Array.prototype.forEach.call(fbox.children, function (c) {
        if (c.classList.contains("card")) bottom = Math.max(bottom, c.offsetTop + c.offsetHeight);
      });
      fbox.style.minHeight = (bottom + 24) + "px";
    }
  }

  // ----- unsaved changes -----
  function layoutText(L) { return JSON.stringify(serializeLayout(cloneLayout(L))); }

  function refreshDirty() {
    var d = !!draft && layoutText(draft) !== layoutText(layout);
    if (d === dirty) return;
    dirty = d;
    updateEditBar();
  }

  var dirtyTimer = null;

  function scheduleDirty() {
    if (!draft || dirtyTimer) return;
    dirtyTimer = setTimeout(function () {
      dirtyTimer = null;
      refreshDirty();
    }, 200);
  }

  // ----- one control row -----
  function buildRow(comp, ctl, idx, count) {
    var key = comp.name + "/" + ctl.name;
    var row = make("div", "row");
    var nameEl = make("div", "name");
    var holder = make("div", "holder");
    var kindTag = null;
    var panel = null;
    // The per-control tools exist only inside a CodeName that is in Edit
    var withTools = !!draft && !!editComp[comp.name];
    if (previewL) { row.dataset.n = comp.name; row.dataset.k = ctl.name; holder.inert = true; }   // Builder preview: static

    // Text sizes (control > CodeName > page) and column span; does not rebuild the widget
    function styleRow() {
      var L = cur();
      var o = ctlOpts(L, comp.name, ctl.name);
      var co = compOpts(L, comp.name);
      var po = pageOpts(L);
      var lbl = o.labelSize || co.labelSize || po.labelSize;
      var txt = o.textSize || co.textSize || po.textSize;
      nameEl.style.fontSize = lbl ? lbl + "px" : "";
      nameEl.style.textShadow = o.labelShadow ? TEXT_SHADOW() : "";
      nameEl.style.fontWeight = o.labelBold ? "700" : "";
      nameEl.style.fontStyle = o.labelItalic ? "italic" : "";
      holder.style.fontWeight = o.textBold ? "700" : "";
      holder.style.fontStyle = o.textItalic ? "italic" : "";
      holder.style.textShadow = o.textShadow ? TEXT_SHADOW() : "";
      // Apply the shadow to the actual control text nodes, not only the holder.
      holder.querySelectorAll(".status-text, .txt, .swlabel, .intext, output, .gain-knob-value").forEach(function (el) {
        el.style.textShadow = o.textShadow ? TEXT_SHADOW() : "";
      });
      holder.classList.toggle("fstyled", !!(o.textBold || o.textItalic));
      holder.style.fontSize = txt ? txt + "px" : "";
      holder.classList.toggle("sized", !!txt);
      row.style.fontFamily = fontCss(o.font || co.font || po.font);
      // The span is capped by the number of columns that really fit
      var cols = row.parentNode ? (Number(row.parentNode.dataset.cols) || 1) : (Number(co.columns) || 1);
      var span = Math.min(Number(o.span) || 1, cols);
      row.style.gridColumn = (!o.full && span > 1) ? "span " + span : "";
      // Label position (control > CodeName > page) and hidden label; default = Below
      setData(row, "lp", o.labelPos || co.labelPos || po.labelPos || "bottom");
      setData(row, "noframe", o.hideFrame !== false ? "1" : "");
      var hideLbl = !!(o.hideLabel || co.hideLabel);
      setData(row, "nolabel", hideLbl && !withTools ? "1" : "");   // in Edit the label stays visible, dimmed
      nameEl.classList.toggle("dimmed", hideLbl && withTools);
      // control > CodeName > page > built-in default
      // Free layout: no forced left/top defaults, so rows behave exactly like the editor preview
      var freeMode = !!po.freeLayout;
      setAlignVars(row, o.textH || co.textH || po.textH || (freeMode ? "" : "left"),
                        o.textV || co.textV || po.textV || (freeMode ? "" : "top"));
      setData(holder, "wa", o.widgetAlign || "left");
    }
    row._style = styleRow;

    // (Re)build the label and the widget from the current options
    function paintRow() {
      var o = ctlOpts(cur(), comp.name, ctl.name);
      row.classList.toggle("full", !!o.full);
      nameEl.replaceChildren(make("span", "", vis(o.label || ctl._labelName || ctl.name)));
      if (o.note) nameEl.appendChild(make("small", "note", o.note));
      var widgetCtl = ctl._source ? aliasCtl(ctl, ctl._labelName || ctl.name, ctl._source, ctl._labelName) : ctl;
      var w = buildWidget(ctl._source || comp.name, widgetCtl, o);
      holder.replaceChildren(w.node);
      if (!previewL) rows[key] = w.refresh;   // a Builder preview must not replace the live refresh
      w.refresh();
      if (kindTag) kindTag.textContent = KIND_LABELS[effectiveKind(comp.name, ctl, o)];
      styleRow();
    }

    if (draft) {
      // The preview shows live values but never sends anything while editing
      holder.inert = true;
      holder.classList.add("preview");
    }

    if (withTools) {
      var off = isCtlHidden(draft, comp.name, ctl.name);
      row.classList.add("editing");
      row.classList.toggle("is-hidden", off);

      var bar = make("div", "etools");

      // Drag handle: only the handle starts a drag, so inputs keep working
      var grip = make("span", "grip", "\u2630");
      grip.draggable = true;
      grip.title = "Drag to reorder";
      grip.ondragstart = function (e) { startDrag(e, { type: "ctl", comp: comp.name, name: ctl.name }, row, null); };
      grip.ondragend = function () { endDrag(row); };
      bar.appendChild(grip);

      // Drop target: controls of the same CodeName only
      row.ondragover = function (e) {
        if (!dragInfo || dragInfo.type !== "ctl" || dragInfo.comp !== comp.name || dragInfo.name === ctl.name) return;
        e.preventDefault();
        e.dataTransfer.dropEffect = "move";
        var axis = rowAxis(row, comp.name, ctl.name);
        markDrop(row, inFirstHalf(e, row, axis), axis);
      };
      row.ondrop = function (e) {
        if (!dragInfo || dragInfo.type !== "ctl" || dragInfo.comp !== comp.name) return;
        e.preventDefault();
        var axis = row.dataset.axis || "y";
        var before = inFirstHalf(e, row, axis);
        var names = dropMove(orderedControls(draft, comp).map(function (c) { return c.name; }),
          dragInfo.name, ctl.name, before);
        if (names) draft.order.controls[comp.name] = names;
        dragInfo = null;
        clearDropMarks();
        render();
      };

      bar.appendChild(hideBox(off, " Hide", function (on) {
        setCtlHidden(draft, comp.name, ctl.name, on);
        row.classList.toggle("is-hidden", on);
      }));

      var gear = make("button", "secondary small");
      gear.type = "button";
      panel = buildCtlPanel(comp.name, ctl, paintRow);
      panel.hidden = !openKeys[key];
      var gearText = function () { gear.textContent = openKeys[key] ? "Settings \u25B2" : "Settings \u25BC"; };
      gearText();
      gear.onclick = function () {
        openKeys[key] = !openKeys[key];
        panel.hidden = !openKeys[key];
        gearText();
      };
      bar.appendChild(gear);

      bar.appendChild(makeMenu("More actions", [
        { text: "Move up", disabled: idx === 0, onClick: function () { moveCtl(comp, ctl.name, -1); } },
        { text: "Move down", disabled: idx === count - 1, onClick: function () { moveCtl(comp, ctl.name, 1); } },
        { text: "Copy settings", onClick: function () { copyProps(comp.name, ctl); } },
        { text: "Paste settings", cls: "pastebtn", disabled: !clip, onClick: function () { pasteProps(comp.name, ctl); } },
        { text: "Reset this control", onClick: function () { resetCtl(draft, comp.name, ctl.name); render(); } }
      ]));

      kindTag = make("span", "kindtag");
      bar.appendChild(kindTag);
      row.appendChild(bar);
    }

    row.append(nameEl, holder);
    if (panel) row.appendChild(panel);
    paintRow();
    return row;
  }

  // ----- one CodeName module -----
  // Close peer connections before rebuilding the component tree.
  // ----- Video / camera sources (WHEP, HLS, MJPEG, plain video files) -----
  // The type is guessed from the URL unless the layout names it: whep / hls / mjpeg, or "url" = plain video file.
  // Returns "whep" | "hls" | "mjpeg" | "qsys" | "video" | "rtsp" (rtsp cannot be played by a browser).
  function detectMedia(src, hint) {
    if (hint === "whep" || hint === "hls" || hint === "mjpeg" || hint === "qsys") return hint;   // qsys: src is a Code Name, not a URL
    if (hint === "url") return "video";
    var s = String(src || "").trim().toLowerCase(), path = s.split(/[?#]/)[0];
    if (/^rtsps?:\/\//.test(s)) return "rtsp";
    if (/\/whep(?:\/|$)/.test(path) || /\/api\/webrtc$/.test(path) || /[?&]whep(?:=|&|$)/.test(s)) return "whep";   // go2rtc: /api/webrtc?src=...
    if (/\.m3u8$/.test(path)) return "hls";
    if (/\.mjpe?g$/.test(path) || /mjpe?g|action=stream|\/video\.cgi/.test(s)) return "mjpeg";
    return "video";
  }

  function mediaFail(node, msg) {
    node.dataset.error = msg;
    node.title = "Video connection failed: " + msg;
    node.classList.add("media-error");
  }
  function mediaOk(node) {
    delete node.dataset.error;
    node.removeAttribute("title");
    node.classList.remove("media-error");
  }

  // Run start(); when it fails (camera offline, relay restarting) try again every RETRY_MS until the element is stopped
  function connectLoop(node, start) {
    function go() {
      if (node._mediaDead) return;
      Promise.resolve().then(start).then(function () { mediaOk(node); }, function (err) {
        mediaFail(node, String(err && err.message || err));
        node._mediaTimer = setTimeout(go, RETRY_MS);
      });
    }
    go();
  }

  // MJPEG (multipart/x-mixed-replace) is drawn natively by <img>
  function makeMjpeg(src, cls) {
    var img = make("img", cls);
    img.alt = ""; img.draggable = false; img.dataset.media = "mjpeg";
    img.addEventListener("error", function () { if (!img._mediaDead) mediaFail(img, "MJPEG stream could not be loaded"); });
    img.addEventListener("load", function () { mediaOk(img); });
    img.src = src;
    return img;
  }

  var hlsLoading = null;
  // hls.js is only needed by browsers without native HLS (everything except Safari / iOS).
  // First try assets/hls.min.js on the Core (works offline), then a pinned copy from the CDN.
  function loadHlsLib() {
    if (window.Hls) return Promise.resolve(window.Hls);
    if (hlsLoading) return hlsLoading;
    function add(url) {
      return new Promise(function (ok, ng) {
        var s = document.createElement("script");
        s.src = url; s.onload = ok;
        s.onerror = function () { s.remove(); ng(new Error("could not load " + url)); };
        document.head.appendChild(s);
      });
    }
    hlsLoading = add("assets/hls.min.js").catch(function () {
      return add("https://cdn.jsdelivr.net/npm/hls.js@1.5.17/dist/hls.min.js");
    }).then(function () {
      if (!window.Hls) throw new Error("hls.js is not available");
      return window.Hls;
    });
    hlsLoading.catch(function () { hlsLoading = null; });
    return hlsLoading;
  }

  function startHls(video, url) {
    if (video.canPlayType("application/vnd.apple.mpegurl")) {   // Safari / iOS
      video.src = url; video.play().catch(function () {});
      return Promise.resolve();
    }
    return loadHlsLib().then(function (Hls) {
      if (!Hls.isSupported()) throw new Error("HLS is not supported by this browser");
      if (video._mediaDead) return;
      if (video._hls) { try { video._hls.destroy(); } catch (ignore) {} }
      var h = new Hls({ lowLatencyMode: true });
      video._hls = h;
      h.on(Hls.Events.MANIFEST_PARSED, function () { mediaOk(video); video.play().catch(function () {}); });
      h.on(Hls.Events.ERROR, function (ev, data) {
        if (!data || !data.fatal || video._mediaDead) return;
        if (data.type === Hls.ErrorTypes.NETWORK_ERROR) {
          mediaFail(video, "HLS network error");
          video._mediaTimer = setTimeout(function () { if (!video._mediaDead) h.startLoad(); }, RETRY_MS);
        } else if (data.type === Hls.ErrorTypes.MEDIA_ERROR) h.recoverMediaError();
        else {
          try { h.destroy(); } catch (ignore) {}
          video._hls = null;
          connectLoop(video, function () { return startHls(video, url); });
        }
      });
      h.loadSource(url); h.attachMedia(video);
    });
  }

  // Q-SYS camera: the Camera / USB Video Bridge component keeps a JPEG snapshot (about 1 frame per second) in its hidden
  // "jpeg.data" control. Its text is JSON; the picture is the base64 string IconData. ref = "CodeName" or "CodeName/control".
  function camControl(ref) {
    var i = ref.lastIndexOf("/"), name = i > 0 ? ref.slice(0, i) : ref, ctl = i > 0 ? ref.slice(i + 1) : "jpeg.data";
    var q = qrwc && qrwc.components && qrwc.components[name];
    if (q && q.controls && q.controls[ctl]) return q.controls[ctl];
    var h = httpModel[name];   // Code Names that QRWC cannot see come from the HTTP poll
    return h && h.controls ? h.controls.filter(function (c) { return c.name === ctl; })[0] || null : null;
  }
  function makeQsysCamera(ref, cls) {
    var img = make("img", cls), last = "";
    img.alt = ""; img.draggable = false; img.dataset.media = "qsys";
    function tick() {
      var ctl = camControl(ref);
      if (!ctl) { mediaFail(img, "Control not found: " + ref + ". The Code Name must be in the Code Name list (Script Access: External or All)."); return; }
      var raw = stateText(ctl.state || {});
      if (!raw || raw === last) return;   // no picture yet, or nothing new
      last = raw;
      try {
        var j = JSON.parse(raw);
        if (!j || typeof j.IconData !== "string" || !/^[A-Za-z0-9+\/=\r\n]+$/.test(j.IconData)) throw new Error("no IconData");
        img.src = "data:image/jpeg;base64," + j.IconData;
        mediaOk(img);
      } catch (e) { mediaFail(img, "jpeg.data is not a picture (" + e.message + ")"); }
    }
    img._camTimer = setInterval(tick, 500);   // reads the live state held by QRWC; the source itself only changes once a second
    tick();
    return img;
  }

  // Build the element that plays one video / camera item; the caller sets its position and size
  function makeMedia(im, cls) {
    var kind = detectMedia(im.src, im.streamType), explicit = !!im.streamType && im.streamType !== "auto";
    if (kind === "mjpeg") return makeMjpeg(im.src, cls);
    if (kind === "qsys") return makeQsysCamera(im.src, cls);
    var node = make("video", cls);
    node.controls = im.controls !== false; node.autoplay = im.autoplay !== false;
    node.muted = true; node.playsInline = true; node.preload = "none";
    node.dataset.media = kind;
    if (kind === "rtsp") {
      mediaFail(node, "RTSP cannot be played in a browser. Relay the stream (go2rtc / MediaMTX) as WHEP, HLS or MJPEG.");
    } else if (kind === "whep") {
      node.addEventListener("loadedmetadata", function () { node.play().catch(function () {}); });
      connectLoop(node, function () { return startWhep(node, im.src); });
    } else if (kind === "hls") {
      connectLoop(node, function () { return startHls(node, im.src); });
    } else {
      node.src = im.src;
      if (!explicit) node.addEventListener("error", function () {   // auto detect: not a video file, so try it as an MJPEG stream
        if (node._mediaDead || !node.parentNode) return;
        var img = makeMjpeg(im.src, cls);
        img.style.cssText = node.style.cssText;
        node.removeAttribute("src");
        node.parentNode.replaceChild(img, node);
      });
    }
    return node;
  }

  // Close peer connections / streams before rebuilding the component tree.
  function stopVideoStreams(root) {
    if (!root) return;
    Array.prototype.forEach.call(root.querySelectorAll("video, img[data-media]"), function (node) {
      node._mediaDead = true; clearTimeout(node._mediaTimer); clearInterval(node._camTimer);
      if (node._whepPeer) { try { node._whepPeer.close(); } catch (ignore) {} node._whepPeer = null; }
      if (node._hls) { try { node._hls.destroy(); } catch (ignore) {} node._hls = null; }
      if (node.tagName === "IMG") node.removeAttribute("src");   // closes the MJPEG connection
    });
  }

  // Receive a WHEP stream after ICE gathering; the endpoint must allow browser CORS.
  async function startWhep(video, endpoint) {
    if (video._whepPeer) { try { video._whepPeer.close(); } catch (ignore) {} }   // a retry starts from a clean connection
    var pc = new RTCPeerConnection({ iceServers: [{ urls: "stun:stun.l.google.com:19302" }] });
    video._whepPeer = pc;
    pc.onconnectionstatechange = function () {   // the camera or the relay went away: reconnect
      if (pc.connectionState !== "failed" || video._whepPeer !== pc || video._mediaDead) return;
      try { pc.close(); } catch (ignore) {}
      video._whepPeer = null;
      mediaFail(video, "WebRTC connection lost");
      video._mediaTimer = setTimeout(function () { connectLoop(video, function () { return startWhep(video, endpoint); }); }, RETRY_MS);
    };
    pc.addTransceiver("video", { direction: "recvonly" });
    pc.addTransceiver("audio", { direction: "recvonly" });
    pc.ontrack = function (ev) {
      if (ev.streams && ev.streams[0]) video.srcObject = ev.streams[0];
      else {
        var stream = video.srcObject || new MediaStream();
        stream.addTrack(ev.track); video.srcObject = stream;
      }
      video.play().catch(function () {});
    };
    await pc.setLocalDescription(await pc.createOffer());
    if (pc.iceGatheringState !== "complete") await new Promise(function (resolve) {
      var timer = setTimeout(resolve, 8000);
      pc.addEventListener("icegatheringstatechange", function () {
        if (pc.iceGatheringState === "complete") { clearTimeout(timer); resolve(); }
      });
    });
    var response = await fetch(endpoint, { method: "POST", headers: { "Content-Type": "application/sdp", "Accept": "application/sdp" }, body: pc.localDescription.sdp });
    if (!response.ok) throw new Error("WHEP HTTP " + response.status);
    await pc.setRemoteDescription({ type: "answer", sdp: await response.text() });
  }

  function buildModule(comp, idx, total) {
    var L = cur();
    var card = make("section", "card");
    var head = make("div", "card-head");
    var left = make("div", "head-left");
    var h2 = make("h2");
    var titleNode = make("span", "title");
    var ctls = make("div", "ctls");
    var customCard = L.widgets && L.widgets[comp.name];
    var freeLayer = comp.custom ? make("div", "free-layer") : ctls;
    if (comp.custom) {
      freeLayer.style.position = "relative";
      freeLayer.style.width = "100%";
      freeLayer.style.height = "100%";
      ctls.appendChild(freeLayer);
    }
    var contentLayer = comp.custom ? freeLayer : ctls;
    var cpanel = null;
    // This card shows its own Edit tools (CodeName settings and per-control tools)
    var inEdit = !!draft && !!editComp[comp.name];
    var caret = make("span", "caret");
    var titleBtn = make("button", "titlebtn");

    // Title, title size, columns and accent color (also used for the live preview)
    function style() {
      var co = compOpts(cur(), comp.name);
      // Columns: the saved count, or "auto" (as many as fit) for CodeName modules, like the editor
      var cols = effectiveCols(card, Number(co.columns) || (comp.custom ? 1 : MAX_COLUMNS), inEdit ? MIN_COL_EDIT_PX : MIN_COL_PX);
      titleNode.textContent = co.title || comp.name;
      titleNode.hidden = !!co.hideTitle && !previewL;   // Builder: keep it visible, greyed out (class title-off)
      titleNode.classList.toggle("title-off", !!co.hideTitle && !!previewL);
      titleNode.title = co.hideTitle && previewL ? "Hidden on the operating page" : "";
      titleNode.style.textShadow = co.titleShadow ? TEXT_SHADOW() : "";
      left.style.justifyContent = co.titleAlign ? H_FLEX[co.titleAlign] : "";   // title align
      h2.style.fontSize = co.titleSize ? co.titleSize + "px" : "";
      card.style.fontFamily = fontCss(co.font);
      ctls.dataset.cols = String(cols);
      // Keep the free-card coordinate origin identical to the editor's padded canvas layer.
      if (comp.custom) {
        ctls.style.position = "relative";
        ctls.style.display = card.classList.contains("folded") ? "none" : "block";
        ctls.style.boxSizing = "border-box";
        ctls.style.padding = "8px";
        ctls.style.flex = "1 1 auto";
        ctls.style.minHeight = "0";
        ctls.style.overflow = "auto";
        card.style.display = "flex";
        card.style.flexDirection = "column";
        card.style.padding = "0";
        head.style.padding = "6px 8px";
        head.style.marginBottom = "0";
        head.style.borderBottom = co.hideTitle && !previewL ? "none" : "1px solid var(--line)";   // no divider when the title is hidden
      }
      titleBtn.classList.toggle("nocollapse", !canFoldCard(cur(), comp.name));
      titleBtn.hidden = !!co.hideTitle && !previewL && !canFoldCard(cur(), comp.name);   // a foldable card keeps its caret
      // Graph only: hide the control rows (they stay visible while this CodeName is in Edit)
      ctls.hidden = !!co.hideCtls && !!(co.view || (graphSource(comp) || {}).view) && !inEdit;
      ctls.style.gridTemplateColumns = cols > 1 ? "repeat(" + cols + ", minmax(0, 1fr))" : "";
      if (co.accent) card.style.setProperty("--card-accent", co.accent);
      else card.style.removeProperty("--card-accent");
      card.classList.toggle("accented", !!co.accent && !co.noFrame);
      // Frame: background color / opacity, stroke, or no frame at all
      var fAlpha = co.bgAlpha != null ? co.bgAlpha : 100, fSw = co.noFrame ? 0 : (Number(co.strokeW) || 0);
      // Free-layout CodeName widgets are transparent containers; their controls and UCI objects draw their own fills.
      card.style.background = (comp.custom || co.noFrame) ? "transparent" : ((co.bgColor || fAlpha < 100) ? "color-mix(in srgb, " + (co.bgColor || "var(--card)") + " " + fAlpha + "%, transparent)" : "");
      card.style.boxShadow = co.noFrame ? "none" : "";
      card.style.border = fSw ? fSw + "px solid " + (co.strokeColor || "var(--line)") : "";
      if (fSw && co.accent) card.style.borderTop = "4px solid " + co.accent;
      card.classList.toggle("custom-card", !!comp.custom);
      // Placement on the page grid or free canvas
      var free = !!pageOpts(cur()).freeLayout;
      card.style.position = free ? "absolute" : "";
      card.style.left = free ? ((Number(co.x) || 0) + "px") : "";
      card.style.top = free ? ((Number(co.y) || 0) + "px") : "";
      card.style.width = free ? ((Number(co.width) || 320) + "px") : "";
      card.style.height = free && co.height && !card.classList.contains("folded") ? (co.height + "px") : "";   // a folded card shrinks to its header
      card.style.zIndex = free ? String(co.z != null ? co.z : 10) : "";
      card.style.gridColumn = free ? "auto" : card.style.gridColumn;
      var span = Math.min(Number(co.span) || 1, Number($("components").dataset.cols) || 1);
      card.style.gridColumn = span > 1 ? "span " + span : "";
      card.style.justifySelf = co.alignH ? SELF[co.alignH] : "";
      card.style.alignSelf = co.alignV ? SELF[co.alignV] : "";
      // Text alignment inside the card (an unset value is inherited from the page)
      setAlignVars(card, co.textH, co.textV);
      // CodeName module with a fixed height (free layout): the control area scrolls, graph and header stay, like the editor
      if (!comp.custom) {
        var fixedH = free && !!co.height && !card.classList.contains("folded");
        card.style.display = fixedH ? "flex" : "";
        card.style.flexDirection = fixedH ? "column" : "";
        ctls.style.flex = fixedH ? "1 1 auto" : "";
        ctls.style.minHeight = fixedH ? "0" : "";
        ctls.style.overflow = fixedH ? "auto" : "";
      }
      // Row text sizes and spans depend on the CodeName options and on the column count
      Array.prototype.forEach.call(ctls.children, function (r) { if (r._style) r._style(); });
    }
    card._style = style;

    // The title folds the card (only when "Disable collapsed" is off for this card)
    titleBtn.type = "button";
    titleBtn.append(caret, titleNode);
    h2.appendChild(titleBtn);
    function fold(on) {
      on = on && canFoldCard(cur(), comp.name);      // v24: a card that cannot be folded is always open
      card.classList.toggle("folded", on);
      if (card._style) card._style();                // the fixed height must not stay on a folded card
      if (card.isConnected) resizeAll();
      caret.textContent = on ? "\u25B8" : "\u25BE";
      titleBtn.setAttribute("aria-expanded", String(!on));
    }
    if (draft) {
      // Edit mode: a temporary fold state (not stored, not shared with the normal view)
      fold(!!editFold[comp.name]);
      titleBtn.onclick = function () {
        if (!canFoldCard(cur(), comp.name)) return;
        var on = !card.classList.contains("folded");
        editFold[comp.name] = on;
        fold(on);
      };
    } else if (previewL) {
      fold(!!compOpts(L, comp.name).collapsed);
    } else {
      // Normal view: the choice is remembered in this browser
      var saved = Object.prototype.hasOwnProperty.call(foldState, comp.name);
      fold(saved ? !!foldState[comp.name] : !!compOpts(L, comp.name).collapsed);
      titleBtn.onclick = function () {
        if (!canFoldCard(cur(), comp.name)) return;
        var on = !card.classList.contains("folded");
        foldState[comp.name] = on;
        saveFolded();
        fold(on);
      };
    }
    left.appendChild(h2);
    head.appendChild(left);

    if (draft) {
      card.classList.toggle("is-hidden", isCompHidden(draft, comp.name));
      card.classList.toggle("editing", inEdit);

      // Drag handle for the whole card (the header is the drag picture, so tall cards stay light)
      var grip = make("span", "grip", "\u2630");
      grip.draggable = true;
      grip.title = "Drag to reorder Code Names (fold the cards first)";
      grip.ondragstart = function (e) { startDrag(e, { type: "comp", name: comp.name }, card, head); };
      grip.ondragend = function () { endDrag(card); };
      left.insertBefore(grip, h2);

      card.ondragover = function (e) {
        if (!dragInfo || dragInfo.type !== "comp" || dragInfo.name === comp.name) return;
        e.preventDefault();
        e.dataTransfer.dropEffect = "move";
        var axis = cardAxis(card);   // "x": left / right half, "y": upper / lower half
        markDrop(card, inFirstHalf(e, card, axis), axis);
      };
      card.ondrop = function (e) {
        if (!dragInfo || dragInfo.type !== "comp") return;
        e.preventDefault();
        var before = inFirstHalf(e, card, card.dataset.axis || "y");
        var names = dropMove(orderedModel(draft).map(function (c) { return c.name; }),
          dragInfo.name, comp.name, before);
        if (names) draft.order.components = names;
        dragInfo = null;
        clearDropMarks();
        render();
      };

      var bar = make("div", "head-tools");
      bar.appendChild(hideBox(isCompHidden(draft, comp.name), " Hide Code Name", function (on) {
        setCompHidden(draft, comp.name, on);
        card.classList.toggle("is-hidden", on);
      }));

      if (inEdit) {
        // CodeName settings (title, columns, colors, text sizes)
        var gear = make("button", "secondary small");
        gear.type = "button";
        cpanel = buildModulePanel(comp.name, style);
        cpanel.hidden = !openKeys[comp.name];
        var gearText = function () { gear.textContent = openKeys[comp.name] ? "Settings \u25B2" : "Settings \u25BC"; };
        gearText();
        gear.onclick = function () {
          openKeys[comp.name] = !openKeys[comp.name];
          cpanel.hidden = !openKeys[comp.name];
          gearText();
        };
        bar.appendChild(gear);
      }

      // Edit / Done: opens or closes the edit tools of this CodeName only
      var ed = make("button", inEdit ? "small" : "secondary small", inEdit ? "Done" : "Edit");
      ed.type = "button";
      ed.title = inEdit ? "Close the edit tools of this Code Name" : "Edit the controls of this Code Name";
      ed.onclick = function () {
        if (inEdit) {
          delete editComp[comp.name];
        } else {
          editComp[comp.name] = true;
          editFold[comp.name] = false;   // unfold it so that the tools are visible
        }
        render();
      };
      bar.appendChild(ed);

      bar.appendChild(makeMenu("More actions", [
        { text: "Move up", disabled: idx === 0, onClick: function () { moveComp(comp.name, -1); } },
        { text: "Move down", disabled: idx === total - 1, onClick: function () { moveComp(comp.name, 1); } },
        { text: "Hide all controls", disabled: !comp.controls.length, onClick: function () { setAllHidden(comp, true); } },
        { text: "Show all controls", disabled: !comp.controls.length, onClick: function () { setAllHidden(comp, false); } },
        { text: "Paste settings to all (same type)", cls: "pastebtn", disabled: !clip || !comp.controls.length,
          onClick: function () { pasteAll(comp); } }
      ]));
      head.appendChild(bar);
    } else if (browserEdit && mode) {
      // Normal view: a small pencil enters Edit mode with this CodeName already open
      var pen = make("button", "icon", "\u270E");
      pen.type = "button";
      pen.title = "Edit this Code Name";
      pen.setAttribute("aria-label", "Edit this Code Name");
      pen.onclick = function () {
        if (window.QSysBuilder && typeof window.QSysBuilder.open === "function") window.QSysBuilder.open(comp.name);
        else enterEdit(comp.name);
      };
      head.appendChild(pen);
    }

    card.appendChild(head);
    if (cpanel) card.appendChild(cpanel);
    // Automatically show an EQ / RTA graph. A custom widget uses the first graph-capable CodeName module.
    var graphInfo = graphSource(comp);
    if (graphInfo && graphInfo.view) {
      var canvas = make("canvas", "gview");
      var graphOpts = Object.assign({}, compOpts(L, graphInfo.comp.name), compOpts(L, comp.name), { view: graphInfo.view });
      canvas.style.height = (graphOpts.viewH || 240) + "px";
      canvas.style.flex = "none";   // keep the graph height inside a flex module
      card.appendChild(canvas);
      if (previewL) {
        // Edit mode (Builder): the same graph renderer as the operating page, drawn once from the snapshot.
        // No drag handles and no live registration; the caller invokes card._graph() after the card is attached.
        var graphL = previewL;
        card._graph = function () {
          var p = previewL;
          previewL = graphL;
          try { drawGraph(canvas, graphInfo.comp, graphOpts); } finally { previewL = p; }
        };
      } else {
        if (graphInfo.view === "peq" || graphInfo.view === "geq") bindGraphDrag(canvas, graphInfo.view);
        graphs[comp.name] = function () { drawGraph(canvas, graphInfo.comp, graphOpts); };
        if (window.ResizeObserver) new ResizeObserver(scheduleGraphs).observe(canvas);
      }
    }
    card.appendChild(ctls);


    var list = orderedControls(L, comp);
    var shown = 0;
    list.forEach(function (ctl, i) {
      // Hidden controls are only listed inside a CodeName that is in Edit
      if (!inEdit && isCtlHidden(L, comp.name, ctl.name)) return;
      var row = buildRow(comp, ctl, i, list.length);
      if (comp.custom) {
        var pos = (customCard && customCard.positions && customCard.positions[ctl.name]) || {};
        var rowOpts = ctlOpts(L, comp.name, ctl.name);
        var lbl = ctl ? (ctl._labelName || ctl.name) : "";
        var rowSize = defaultModSize(effectiveKind(comp.name, ctl, rowOpts), rowOpts, lbl);
        row.style.position = "absolute"; row.style.left = numOr(pos.x, 8) + "px"; row.style.top = numOr(pos.y, shown * 68) + "px";
        row.style.width = (Number(pos.width) || rowSize.w) + "px";
        row.style.height = (Number(pos.height) || rowSize.h) + "px";
        row.style.minHeight = "0";
        row.style.boxSizing = "border-box";
        if (pos.fill) row.classList.add("fill");   // widget fills its frame
      }
      contentLayer.appendChild(row);
      shown++;
    });

    if (customCard && Array.isArray(customCard.images) && !previewL) {   // the Builder adds editable images / texts itself
      customCard.images.forEach(function (im) {
        var isVideo = im.type === "video", isFx = im.type === "line" || im.type === "nav";
        var node;
        if (isVideo) node = makeMedia(im, "free-video");   // type (WHEP / HLS / MJPEG / file) is detected from the URL
        else if (isFx) {
          node = make("div", "free-fx");
          renderFx(node, im, { structure: layout && layout.structure, pageId: activePageId, viewId: activeViewId, overlayId: activeOverlayId, interactive: true, onPick: fxPick });
        } else {
          node = make("img", "free-image"); node.src = im.src; node.alt = ""; node.draggable = false;
          if (/^data:image\/svg\+xml/i.test(im.src) || /\.svg$/i.test(im.src)) node.classList.add("is-svg");   // SVG: no frame
        }
        node.style.position = "absolute";
        node.style.left = (Number(im.x) || 0) + "px";
        node.style.top = (Number(im.y) || 0) + "px";
        node.style.width = (Number(im.width) || 240) + "px";
        node.style.height = (Number(im.height) || 160) + "px";
        node.style.objectFit = im.fit === "contain" ? "contain" : "cover";
        node.style.pointerEvents = (isVideo || im.type === "nav") ? "auto" : "none";
        contentLayer.appendChild(node);
      });
    }
    if (customCard && Array.isArray(customCard.texts) && !previewL) {
      customCard.texts.forEach(function (t) {
        // Match the Builder: a live-bound UCI object is represented by its
        // CodeName control row, so do not draw the imported static object again.
        if (t.uci && (customCard.uci || []).some(function (e) { return e.on && e.id === t.uciId; })) return;
        var node = make("div", "free-text", t.text || "");
        node.style.position = "absolute"; node.style.left = (Number(t.x) || 0) + "px"; node.style.top = (Number(t.y) || 0) + "px";
        node.style.width = (Number(t.width) || 180) + "px"; node.style.height = (Number(t.height) || 48) + "px";
        node.style.whiteSpace = "pre-wrap"; node.style.pointerEvents = "none";
        if (t.uci) applyUciObjectStyle(node, t); else applyTextStyle(node, t);
        contentLayer.appendChild(node);
      });
    }

    if (!list.length) {
      // Empty canvas widget: hint only in the Builder, and not when it shows a graph
      if (!comp.custom) contentLayer.appendChild(make("p", "full-note", comp.error ? "(error: " + comp.error + ")" : "(no controls)"));
      else if (previewL && !(graphInfo && graphInfo.view)) { /* empty widget hint removed */ }
    } else if (!shown) {
      contentLayer.appendChild(make("p", "full-note", "(all controls hidden)"));
    }
    style();
    return card;
  }
  
    // ===========================================================
  // Graph views: Parametric EQ / Graphic EQ / RTA (canvas)
  // Values come from the CodeName controls (QRWC or HTTP API); RTA arrays from /api/vectors
  // ===========================================================
  var GV_FS       = 48000;   // sample rate of the filter math (display approximation)
  var GV_FMIN     = 20;
  var GV_FMAX     = 20000;
  var RTA_POLL_MS = 150;     // /api/vectors poll interval while an RTA view exists
  var GEQ_ISO31 = [20, 25, 31.5, 40, 50, 63, 80, 100, 125, 160, 200, 250, 315, 400, 500, 630, 800,
    1000, 1250, 1600, 2000, 2500, 3150, 4000, 5000, 6300, 8000, 10000, 12500, 16000, 20000];
  var GEQ_OCT11 = [16, 31.5, 63, 125, 250, 500, 1000, 2000, 4000, 8000, 16000];

  var graphs    = {};     // CodeName -> draw function (rebuilt by render)
  var vectors   = { comps: {}, inputs: [] };   // last /api/vectors result
  var vecTimer  = null;
  var vecBusy   = false;
  var vecError  = "";
  var gvPending = false;

  // Redraw every graph at most once per frame
  function scheduleGraphs() {
    if (gvPending) return;
    gvPending = true;
    requestAnimationFrame(function () {
      gvPending = false;
      Object.keys(graphs).forEach(function (k) { graphs[k](); });
    });
  }

  function numOf(ctl) {
    if (!ctl) return undefined;
    var n = Number(ctl.state.Value);
    return isFinite(n) ? n : undefined;
  }

  function bypassed(ctl) {
    return !!ctl && (!!ctl.state.Bool || Number(ctl.state.Value) >= 0.5);
  }

  // ----- control name -> EQ meaning (frequency.1, gain.3, bypass, "gain.1kHz" ...) -----
  var EQ_KIND_RX = [
    ["freq",   /freq/i],
    ["bw",     /bandwidth|octave|(^|[^a-z])bw([^a-z]|$)/i],
    ["q",      /(^|[^a-z])q([^a-z]|$)|q[-_ ]?factor/i],
    ["type",   /type|shape/i],
    ["bypass", /bypass/i],
    ["gain",   /gain|level|band\s*\d+/i]
  ];

  // Returns { kind, idx, hz } or null. idx = first number in the name, hz = a "1kHz" style label
  function parseEqName(name) {
    var kind = "";
    for (var i = 0; i < EQ_KIND_RX.length; i++) {
      if (EQ_KIND_RX[i][1].test(name)) { kind = EQ_KIND_RX[i][0]; break; }
    }
    if (!kind) return null;
    var hz = /(\d+(?:\.\d+)?)\s*(k?)\s*hz/i.exec(name);
    var n = /\d+/.exec(name);
    return {
      kind: kind,
      hz: hz ? Number(hz[1]) * (hz[2] ? 1000 : 1) : null,
      idx: hz ? null : (n ? Number(n[0]) : null)
    };
  }

  // Group the controls of a component by band; names without a number are master controls
  function eqBands(comp) {
    var map = {};
    var master = {};
    comp.controls.forEach(function (ctl) {
      var p = parseEqName(ctl.name);
      if (!p) return;
      if (p.idx == null && p.hz == null) { master[p.kind] = ctl; return; }
      var key = p.hz != null ? "f" + p.hz : "i" + p.idx;
      var b = map[key] || (map[key] = { idx: p.idx, hz: p.hz });
      b[p.kind] = ctl;
    });
    var list = Object.keys(map).map(function (k) { return map[k]; });
    list.sort(function (a, b) { return (a.hz != null ? a.hz : a.idx) - (b.hz != null ? b.hz : b.idx); });
    return { bands: list, master: master };
  }

  // ----- filter math (RBJ biquads; the shelf corner is a display approximation) -----
  function peqParams(b) {
    var f = numOf(b.freq);
    var gain = numOf(b.gain);
    if (!(f > 0) || gain === undefined) return null;
    var type = "peak";
    if (b.type) {
      var s = String(b.type.state.String || "");
      if (/low/i.test(s)) type = "low";
      else if (/high/i.test(s)) type = "high";
      else if (!s) { var tv = numOf(b.type); type = tv === 2 ? "low" : tv === 3 ? "high" : "peak"; }
    }
    return { n: b.idx != null ? b.idx : 0, f: f, g: gain, type: type,
      q: numOf(b.q), bw: numOf(b.bw), off: bypassed(b.bypass),
      fc: b.freq, gc: b.gain, qc: b.q, bc: b.bw };   // control objects, used by dragging
  }

  // Returns [b0, b1, b2, a0, a1, a2]
  function biquad(p) {
    var A = Math.pow(10, p.g / 40);
    var w0 = 2 * Math.PI * Math.min(p.f, GV_FS * 0.49) / GV_FS;
    var cs = Math.cos(w0);
    var sn = Math.sin(w0);
    var alpha;
    if (p.type === "peak") {
      if (p.q > 0) alpha = sn / (2 * p.q);
      else if (p.bw > 0) alpha = sn * Math.sinh(Math.LN2 / 2 * p.bw * w0 / sn);   // bandwidth in octaves
      else alpha = sn / 2;
    } else {
      alpha = sn / 2 * Math.SQRT2;   // shelf slope S = 1
    }
    var sa = 2 * Math.sqrt(A) * alpha;
    if (p.type === "low") {
      return [A * ((A + 1) - (A - 1) * cs + sa), 2 * A * ((A - 1) - (A + 1) * cs), A * ((A + 1) - (A - 1) * cs - sa),
        (A + 1) + (A - 1) * cs + sa, -2 * ((A - 1) + (A + 1) * cs), (A + 1) + (A - 1) * cs - sa];
    }
    if (p.type === "high") {
      return [A * ((A + 1) + (A - 1) * cs + sa), -2 * A * ((A - 1) + (A + 1) * cs), A * ((A + 1) + (A - 1) * cs - sa),
        (A + 1) - (A - 1) * cs + sa, 2 * ((A - 1) - (A + 1) * cs), (A + 1) - (A - 1) * cs - sa];
    }
    return [1 + alpha * A, -2 * cs, 1 - alpha * A, 1 + alpha / A, -2 * cs, 1 - alpha / A];
  }

  // Magnitude in dB at the angular frequency w
  function biquadDb(c, w) {
    var cw = Math.cos(w), sw = Math.sin(w), c2 = Math.cos(2 * w), s2 = Math.sin(2 * w);
    var nr = c[0] + c[1] * cw + c[2] * c2;
    var ni = c[1] * sw + c[2] * s2;
    var dr = c[3] + c[4] * cw + c[5] * c2;
    var di = c[4] * sw + c[5] * s2;
    return 10 * Math.log10((nr * nr + ni * ni) / (dr * dr + di * di));
  }

  function logFreqs(n) {
    var out = [];
    for (var i = 0; i < n; i++) out.push(GV_FMIN * Math.pow(GV_FMAX / GV_FMIN, i / (n - 1)));
    return out;
  }

  // Band center: from the control name, from the standard 31 / 11 band tables, else log spaced
  function geqFreq(b, i, n) {
    if (b.hz != null) return b.hz;
    if (n === 31) return GEQ_ISO31[i];
    if (n === 11) return GEQ_OCT11[i];
    return GV_FMIN * Math.pow(GV_FMAX / GV_FMIN, n > 1 ? i / (n - 1) : 0);
  }

  // ----- canvas frame (grid, axes) -----
  function gvStep(R) { return R <= 12 ? 3 : R <= 24 ? 6 : R <= 40 ? 10 : 20; }

  // Returns the drawing context + mappings, or null while the canvas has no width (folded)
  function gvBegin(canvas, height, lo, hi, step) {
    var W = canvas.clientWidth;
    if (!W) return null;
    if (hi <= lo) hi = lo + 1;
    var dpr = window.devicePixelRatio || 1;
    canvas.style.height = height + "px";
    if (canvas.width !== Math.round(W * dpr) || canvas.height !== Math.round(height * dpr)) {
      canvas.width = Math.round(W * dpr);
      canvas.height = Math.round(height * dpr);
    }
    var g = canvas.getContext("2d");
    g.setTransform(dpr, 0, 0, dpr, 0, 0);
    g.clearRect(0, 0, W, height);
    var cs = getComputedStyle(canvas);
    var v = {
      g: g, W: W, H: height, L: 34, R: 14, T: 8, B: 18,
      fg: cs.getPropertyValue("--fg").trim() || "#223640",
      line: cs.getPropertyValue("--line").trim() || "#e3e8eb",
      muted: cs.getPropertyValue("--muted").trim() || "#5a6d78",
      accent: cs.getPropertyValue("--card-accent").trim() || cs.getPropertyValue("--accent").trim() || "#2866a7"
    };
    v.pw = W - v.L - v.R;
    v.ph = height - v.T - v.B;
    var lg = Math.log10(GV_FMAX / GV_FMIN);
    v.x = function (f) { return v.L + Math.log10(Math.max(f, GV_FMIN) / GV_FMIN) / lg * v.pw; };
    v.y = function (db) { return v.T + (hi - Math.max(lo, Math.min(hi, db))) / (hi - lo) * v.ph; };

    // Inverse mappings and range, used by dragging
    v.lo = lo;
    v.hi = hi;
    v.fx = function (px) { return GV_FMIN * Math.pow(10, (px - v.L) / v.pw * lg); };
    v.dy = function (py) { return hi - (py - v.T) / v.ph * (hi - lo); };

    g.font = "10px system-ui, sans-serif";
    g.lineWidth = 1;
    g.textAlign = "right";
    g.textBaseline = "middle";
    for (var d = Math.ceil(lo / step) * step; d <= hi + 1e-6; d += step) {
      var y = v.y(d);
      g.strokeStyle = (d === 0 && lo < 0) ? v.muted : v.line;
      g.beginPath(); g.moveTo(v.L, y); g.lineTo(W - v.R, y); g.stroke();
      g.fillStyle = v.muted;
      g.fillText(String(d), v.L - 4, y);
    }
    g.textAlign = "center";
    g.textBaseline = "top";
    [20, 50, 100, 200, 500, 1000, 2000, 5000, 10000, 20000].forEach(function (f) {
      var x = v.x(f);
      g.strokeStyle = v.line;
      g.beginPath(); g.moveTo(x, v.T); g.lineTo(x, v.T + v.ph); g.stroke();
      g.fillStyle = v.muted;
      g.fillText(f >= 1000 ? (f / 1000) + "k" : String(f), x, v.T + v.ph + 3);
    });
    return v;
  }

  function gvNote(v, text) {
    v.g.fillStyle = v.muted;
    v.g.textAlign = "center";
    v.g.textBaseline = "middle";
    v.g.fillText(text, v.W / 2, v.H / 2);
  }

  // ----- RTA -----
  function rtaRange(co) {
    return [co.rtaMin != null ? co.rtaMin : -80, co.rtaMax != null ? co.rtaMax : 20];
  }

  // Frequencies, live RMS (l) and max RMS (p, optional) of an RTA CodeName.
  // Sources: its vector controls, else Controls.Inputs[1] / [2] / [3]
  function rtaData(name) {
    var co = compOpts(cur(), name);
    var vc = vectors.comps[name] || {};
    var keys = Object.keys(vc);
    var ins = vectors.inputs;
    function pick(spec) {                       // "in1" = Controls.Inputs[1]
      var m = /^in(\d+)$/i.exec(spec || "");
      return m ? ins[Number(m[1]) - 1] : vc[spec];
    }
    var f = pick(co.rtaFreq);
    var l = pick(co.rtaLevel);
    var p = pick(co.rtaPeak);
    var isMax = /max|peak|hold/i;
    var lvKeys = keys.filter(function (k) { return !/freq/i.test(k); });
    if (!f) {
      var fk = keys.filter(function (k) { return /freq/i.test(k); })[0];
      f = fk && vc[fk];
    }
    if (!l) {
      var lk = lvKeys.filter(function (k) { return !isMax.test(k) && /rms|level|rta|magnitude/i.test(k); })[0] ||
        lvKeys.filter(function (k) { return !isMax.test(k); })[0];
      l = lk && vc[lk];
    }
    if (!p) {
      var pk = lvKeys.filter(function (k) { return isMax.test(k); })[0];
      p = pk && vc[pk];
    }
    if ((!f || !f.length) && ins[0] && ins[0].length) f = ins[0];
    if ((!l || !l.length) && ins[1] && ins[1].length) l = ins[1];
    if ((!p || !p.length) && ins[2] && ins[2].length) p = ins[2];
    if (!l || !l.length) { l = p; p = null; }   // only a max vector exists: draw it as the main curve
    if (p === l || (p && !p.length)) p = null;
    return (f && l && f.length && l.length) ? { f: f, l: l, p: p || null } : null;
  }

  // Max RMS in light red behind, live RMS in front
  function gvRtaAll(v, d, lo, hi, alpha, style) {
    if (d.p) gvRta(v, { f: d.f, l: d.p }, lo, hi, alpha * 0.55, style, "#e5484d");
    gvRta(v, d, lo, hi, alpha, style);
  }

  // Bars between the geometric midpoints of neighbouring bands; levels in dB (lo..hi)
  function gvRta(v, data, lo, hi, alpha, style, col) {
    var g = v.g;
    var n = Math.min(data.f.length, data.l.length);
    var base = v.T + v.ph;
    if (style !== "bar") { gvRtaCurve(v, data, lo, hi, alpha, n, col); return; }   // default: curve
    g.globalAlpha = alpha;
    g.fillStyle = col || v.accent;
    for (var i = 0; i < n; i++) {
      var f = data.f[i];
      if (!(f > 0)) continue;
      var a = i ? Math.sqrt(data.f[i - 1] * f) : (n > 1 ? f / Math.sqrt(data.f[1] / f) : f / 1.1);
      var b = i < n - 1 ? Math.sqrt(f * data.f[i + 1]) : (n > 1 ? f * Math.sqrt(f / data.f[n - 2]) : f * 1.1);
      var x1 = v.x(a);
      var w = Math.min(v.x(b), v.L + v.pw) - x1;
      var y = v.T + (hi - Math.max(lo, Math.min(hi, data.l[i]))) / (hi - lo) * v.ph;
      if (w > 4) { x1 += 0.5; w -= 1; }
      if (w > 0) g.fillRect(x1, y, w, base - y);
    }
    g.globalAlpha = 1;
  }

  // Smooth spectrum line with a soft fill below it (Catmull-Rom converted to Bezier segments)
  function gvRtaCurve(v, data, lo, hi, alpha, n, col) {
    var g = v.g;
    var base = v.T + v.ph;
    var xy = [];
    for (var i = 0; i < n; i++) {
      var f = data.f[i];
      if (!(f > 0)) continue;
      var lv = Math.max(lo, Math.min(hi, data.l[i]));
      xy.push({ x: v.x(f), y: v.T + (hi - lv) / (hi - lo) * v.ph });
    }
    var m = xy.length;
    if (m < 2) return;
    function path() {
      g.beginPath();
      g.moveTo(xy[0].x, xy[0].y);
      for (var k = 0; k < m - 1; k++) {
        var p0 = xy[Math.max(0, k - 1)], p1 = xy[k], p2 = xy[k + 1], p3 = xy[Math.min(m - 1, k + 2)];
        // Clamp control points so the curve does not overshoot below the baseline
        var c1y = Math.min(base, p1.y + (p2.y - p0.y) / 6);
        var c2y = Math.min(base, p2.y - (p3.y - p1.y) / 6);
        g.bezierCurveTo(p1.x + (p2.x - p0.x) / 6, c1y, p2.x - (p3.x - p1.x) / 6, c2y, p2.x, p2.y);
      }
    }
    g.save();
    g.beginPath();
    g.rect(v.L, v.T, v.pw, v.ph);
    g.clip();
    path();
    g.lineTo(xy[m - 1].x, base);
    g.lineTo(xy[0].x, base);
    g.closePath();
    g.globalAlpha = alpha * 0.28;
    g.fillStyle = col || v.accent;
    g.fill();
    g.globalAlpha = alpha;
    g.lineWidth = 2;
    g.lineJoin = "round";
    g.strokeStyle = col || v.accent;
    path();
    g.stroke();
    g.restore();
    g.globalAlpha = 1;
  }

    // ----- dragging the EQ points -----
  // A control can be driven only outside Edit mode, when it is writable and not locked
  function canDrive(comp, ctl) {
    return !!ctl && !draft && !isReadOnly(ctl.state) && !ctlOpts(layout, comp.name, ctl.name).locked;
  }

  // Narrow [lo, hi] by the control's own range
  function limitOf(ctl, lo, hi) {
    var s = ctl.state;
    if (typeof s.ValueMin === "number") lo = Math.max(lo, s.ValueMin);
    if (typeof s.ValueMax === "number") hi = Math.min(hi, s.ValueMax);
    return [lo, hi];
  }

  // PEQ: drag a handle in x (frequency) and y (gain). GEQ: drag in y (gain) only.
  // Double click resets the gain to 0 dB.
  function bindGraphDrag(canvas, view) {
    var drag = null;
    var timer = null;
    var holdTimer = null;
    var sent = {};

    canvas.style.touchAction = "none";   // lets touch drags work on the graph

    function pt(e) {
      var r = canvas.getBoundingClientRect();
      var k = r.width ? canvas.clientWidth / r.width : 1;   // page zoom / scale correction
      return { x: (e.clientX - r.left) * k, y: (e.clientY - r.top) * k };
    }

    // Nearest handle: PEQ within 14 px, GEQ nearest column
    function pick(p) {
      var v = canvas._v;
      if (!v || draft) return null;
      var best = null;
      var bd = Infinity;
      (canvas._hits || []).forEach(function (h) {
        var dx = h.x - p.x;
        var dy = view === "geq" ? 0 : h.y - p.y;
        var d = dx * dx + dy * dy;
        if (d < bd) { bd = d; best = h; }
      });
      if (!best) return null;
      if (view === "geq") return (p.y >= v.T - 4 && p.y <= v.T + v.ph + 4) ? best : null;
      return bd <= 14 * 14 ? best : null;
    }

    // Keep the dragged value on screen until the Core echoes it back
    function holdThenClear() {
      if (holdTimer) clearTimeout(holdTimer);
      holdTimer = setTimeout(function () {
        holdTimer = null;
        if (drag) return;
        canvas._drag = null;
        scheduleGraphs();
      }, 600);
    }

    // Send changed values only (throttled while dragging)
    function flush() {
      timer = null;
      if (!drag) return;
      var h = drag.h;
      if (drag.g != null && drag.g !== sent.g) { sent.g = drag.g; h.gc.update(drag.g); }
      if (drag.f != null && h.fc && drag.f !== sent.f) { sent.f = drag.f; h.fc.update(drag.f); }
      if (drag.q != null && h.qc && drag.q !== sent.q) { sent.q = drag.q; h.qc.update(drag.q); }
      if (drag.bw != null && h.bc && drag.bw !== sent.bw) { sent.bw = drag.bw; h.bc.update(drag.bw); }
    }

    function move(p) {
      var v = canvas._v;
      var h = drag.h;
      if (drag.mode) {
        // Ctrl drag: horizontal movement scales Q (or Bandwidth); right = larger value
        var k = Math.pow(2, (p.x - drag.px0) / 80);
        if (drag.mode === "q") {
          var qr = limitOf(h.qc, 0.05, 100);
          drag.q = Math.round(Math.max(qr[0], Math.min(qr[1], drag.q0 * k)) * 100) / 100;
        } else {
          var br = limitOf(h.bc, 0.01, 10);
          drag.bw = Math.round(Math.max(br[0], Math.min(br[1], drag.bw0 * k)) * 1000) / 1000;
        }
        canvas._drag = { gc: h.gc, q: drag.q, bw: drag.bw };
        scheduleGraphs();
        if (!timer) timer = setTimeout(flush, SLIDER_THROTTLE_MS);
        return;
      }
      var db = Math.max(v.lo, Math.min(v.hi, v.dy(p.y + drag.oy)));
      if (h.half) db *= 2;   // a shelf handle is drawn at half of its gain
      var gr = limitOf(h.gc, -100, 100);
      drag.g = Math.round(Math.max(gr[0], Math.min(gr[1], db)) * 10) / 10;
      if (view === "peq" && h.fc) {
        var fr = limitOf(h.fc, GV_FMIN, GV_FMAX);
        var f = Math.max(fr[0], Math.min(fr[1], v.fx(p.x + drag.ox)));
        drag.f = f >= 100 ? Math.round(f) : Math.round(f * 10) / 10;
      }
      canvas._drag = { gc: h.gc, g: drag.g, f: drag.f };
      scheduleGraphs();
      if (!timer) timer = setTimeout(flush, SLIDER_THROTTLE_MS);
    }

    canvas.onpointerdown = function (e) {
      if (e.button) return;
      var p = pt(e);
      var h = pick(p);
      if (!h) return;
      e.preventDefault();
      if (holdTimer) { clearTimeout(holdTimer); holdTimer = null; }
      try { canvas.setPointerCapture(e.pointerId); } catch (x) {}
      drag = {
        h: h, id: e.pointerId, g: numOf(h.gc), f: numOf(h.fc),
        ox: view === "peq" ? h.x - p.x : 0,   // keep the grab offset so the handle does not jump
        oy: view === "peq" ? h.y - p.y : 0
      };
      sent = { g: drag.g, f: drag.f, q: numOf(h.qc), bw: numOf(h.bc) };
      // Ctrl + drag on a PEQ point edits Q (preferred) or Bandwidth
      if (view === "peq" && e.ctrlKey) {
        if (h.qc && numOf(h.qc) > 0) { drag.mode = "q"; drag.q0 = numOf(h.qc); drag.q = drag.q0; }
        else if (h.bc && numOf(h.bc) > 0) { drag.mode = "bw"; drag.bw0 = numOf(h.bc); drag.bw = drag.bw0; }
        drag.px0 = p.x;
      }
      canvas.style.cursor = drag.mode ? "ew-resize" : "grabbing";
      move(p);
    };

    canvas.onpointermove = function (e) {
      if (drag && e.pointerId === drag.id) { move(pt(e)); return; }
      if (!drag) canvas.style.cursor = pick(pt(e)) ? "grab" : "";
    };

    function finish(e) {
      if (!drag || e.pointerId !== drag.id) return;
      if (timer) { clearTimeout(timer); timer = null; }
      flush();
      drag = null;
      canvas.style.cursor = "";
      holdThenClear();
    }
    canvas.onpointerup = finish;
    canvas.onpointercancel = finish;

    canvas.ondblclick = function (e) {
      var h = pick(pt(e));
      if (!h) return;
      canvas._drag = { gc: h.gc, g: 0 };
      h.gc.update(0);
      scheduleGraphs();
      holdThenClear();
    };
  }

  // ----- the three views -----
  function drawPeq(canvas, comp, co, over) {
    var R = co.dbRange || 20;
    var v = gvBegin(canvas, co.viewH || 240, -R, R, gvStep(R));
    if (!v) return;
    var g = v.g;
    canvas._v = v;
    canvas._hits = [];
    if (over && over.d) gvRtaAll(v, over.d, over.r[0], over.r[1], 0.3, co.graphStyle);

    var eq = eqBands(comp);
    var bands = eq.bands.map(peqParams).filter(Boolean);
    if (!bands.length) { gvNote(v, "No frequency / gain controls found (see Dump controls)"); return; }

    // While dragging, show the dragged values instead of the (delayed) Core values
    var dg = canvas._drag;
    if (dg) {
      bands.forEach(function (p) {
        if (p.gc !== dg.gc) return;
        if (dg.f != null) p.f = dg.f;
        if (dg.g != null) p.g = dg.g;
        if (dg.q != null) p.q = dg.q;
        if (dg.bw != null) p.bw = dg.bw;
      });
    }

    var flat = bypassed(eq.master.bypass);
    var mg = numOf(eq.master.gain) || 0;
    var fr = logFreqs(256);
    var ws = fr.map(function (f) { return 2 * Math.PI * f / GV_FS; });
    var sum = fr.map(function () { return flat ? 0 : mg; });
    function trace(vals) {
      g.beginPath();
      vals.forEach(function (d, i) {
        var x = v.x(fr[i]);
        var y = v.y(d);
        if (i) g.lineTo(x, y); else g.moveTo(x, y);
      });
      g.stroke();
    }

    // Each band thin, the sum thick
    g.lineWidth = 1;
    g.strokeStyle = v.muted;
    bands.forEach(function (p) {
      var c = biquad(p);
      var curve = ws.map(function (w) { return biquadDb(c, w); });
      if (!p.off && !flat) curve.forEach(function (d, i) { sum[i] += d; });
      g.globalAlpha = p.off ? 0.15 : 0.45;
      trace(curve);
    });
    g.globalAlpha = 1;
    g.lineWidth = 2;
    g.strokeStyle = v.accent;
    trace(sum);

    // Band handles with the band number (also the drag targets)
    g.font = "9px system-ui, sans-serif";
    g.textAlign = "center";
    g.textBaseline = "middle";
    bands.forEach(function (p) {
      var x = v.x(p.f);
      var y = v.y(p.type === "peak" ? p.g : p.g / 2);
      if (canDrive(comp, p.gc)) {
        canvas._hits.push({ x: x, y: y, gc: p.gc, fc: canDrive(comp, p.fc) ? p.fc : null,
          qc: canDrive(comp, p.qc) ? p.qc : null, bc: canDrive(comp, p.bc) ? p.bc : null, half: p.type !== "peak" });
      }
      g.globalAlpha = p.off ? 0.5 : 1;
      g.fillStyle = p.off ? v.muted : v.accent;
      g.beginPath(); g.arc(x, y, 7, 0, 2 * Math.PI); g.fill();
      g.globalAlpha = 1;
      g.fillStyle = "#fff";
      g.fillText(String(p.n), x, y + 0.5);
    });
  }

  function drawGeq(canvas, comp, co, over) {
    var R = co.dbRange || 18;
    var v = gvBegin(canvas, co.viewH || 240, -R, R, gvStep(R));
    if (!v) return;
    var g = v.g;
    canvas._v = v;
    canvas._hits = [];
    if (over && over.d) gvRtaAll(v, over.d, over.r[0], over.r[1], 0.3, co.graphStyle);

    var bands = eqBands(comp).bands.filter(function (b) { return !!b.gain; });
    var n = bands.length;
    if (!n) { gvNote(v, "No gain controls found (see Dump controls)"); return; }

    var dg = canvas._drag;
    var pts = bands.map(function (b, i) {
      var gainDb = numOf(b.gain);
      var gv = gainDb === undefined ? 0 : gainDb;
      if (dg && dg.gc === b.gain && dg.g != null) gv = dg.g;   // value being dragged
      return { f: geqFreq(b, i, n), g: gv, off: bypassed(b.bypass), gc: b.gain };
    });
    var xy = pts.map(function (p) { return { x: v.x(p.f), y: v.y(p.off ? 0 : p.g) }; });
    var y0 = v.y(0);

    // Smooth curve through the band points (Catmull-Rom converted to Bezier segments)
    function path() {
      g.beginPath();
      g.moveTo(xy[0].x, xy[0].y);
      for (var i = 0; i < n - 1; i++) {
        var p0 = xy[Math.max(0, i - 1)];
        var p1 = xy[i];
        var p2 = xy[i + 1];
        var p3 = xy[Math.min(n - 1, i + 2)];
        g.bezierCurveTo(
          p1.x + (p2.x - p0.x) / 6, p1.y + (p2.y - p0.y) / 6,
          p2.x - (p3.x - p1.x) / 6, p2.y - (p3.y - p1.y) / 6,
          p2.x, p2.y);
      }
    }

    // Clip so the curve never leaves the plot area
    g.save();
    g.beginPath();
    g.rect(v.L, v.T, v.pw, v.ph);
    g.clip();

    if (co.graphStyle === "bar") {
      // Bars from the 0 dB line, spanning the midpoints between neighbouring bands
      g.globalAlpha = 0.55;
      g.fillStyle = v.accent;
      for (var bi = 0; bi < n; bi++) {
        var xa = bi ? (xy[bi - 1].x + xy[bi].x) / 2 : xy[bi].x - (n > 1 ? (xy[1].x - xy[0].x) / 2 : 6);
        var xb = bi < n - 1 ? (xy[bi].x + xy[bi + 1].x) / 2 : xy[bi].x + (n > 1 ? (xy[n - 1].x - xy[n - 2].x) / 2 : 6);
        var bw = Math.max(1, xb - xa - (xb - xa > 4 ? 1 : 0));
        g.fillRect(xa + 0.5, Math.min(xy[bi].y, y0), bw, Math.abs(y0 - xy[bi].y));
      }
      g.globalAlpha = 1;
      g.restore();
      pts.forEach(function (p, i) {
        if (canDrive(comp, p.gc)) canvas._hits.push({ x: xy[i].x, y: xy[i].y, gc: p.gc, half: false });
        g.globalAlpha = p.off ? 0.4 : 1;
        g.fillStyle = v.accent;
        g.beginPath(); g.arc(xy[i].x, xy[i].y, 3.5, 0, 2 * Math.PI); g.fill();
      });
      g.globalAlpha = 1;
      return;
    }

    path();
    g.lineTo(xy[n - 1].x, y0);
    g.lineTo(xy[0].x, y0);
    g.closePath();
    g.globalAlpha = 0.15;
    g.fillStyle = v.accent;
    g.fill();
    g.globalAlpha = 1;

    g.lineWidth = 2;
    g.strokeStyle = v.accent;
    path();
    g.stroke();
    g.restore();

    // Band dots (drag targets)
    pts.forEach(function (p, i) {
      if (canDrive(comp, p.gc)) canvas._hits.push({ x: xy[i].x, y: xy[i].y, gc: p.gc, half: false });
      g.globalAlpha = p.off ? 0.4 : 1;
      g.fillStyle = v.accent;
      g.beginPath(); g.arc(xy[i].x, xy[i].y, 3.5, 0, 2 * Math.PI); g.fill();
    });
    g.globalAlpha = 1;
  }

  function drawRtaView(canvas, comp, co) {
    var r = rtaRange(co);
    var v = gvBegin(canvas, co.viewH || 240, r[0], r[1], 20);
    if (!v) return;
    var d = rtaData(comp.name);
    if (!d) { gvNote(v, "No RTA vectors yet (open api/vectors?names=" + comp.name + " to check)"); return; }
    gvRtaAll(v, d, r[0], r[1], 1, co.graphStyle);
  }

  // Graph kind from control names, with a CodeName fallback (e.g. "RTA", "GEQ1", "PEQ_Main")
  function detectGraphView(comp) {
    if (!comp) return "";
    var names = Array.isArray(comp.controls) ? comp.controls.map(function (c) { return String(c.name || ""); }) : [];
    function count(rx) { return names.filter(function (n) { return rx.test(n); }).length; }
    var fq = count(/^freq(uency)?[._ -]?\d+$/i), gn = count(/^gain[._ -]?\d+$/i);
    var cn = String(comp.name || "");
    if (count(/rta|spectrum|fft|magnitude/i) && count(/freq/i)) return "rta";
    if (count(/^\d+(\.\d+)?\s*k?hz[._ -]?gain$/i) >= 8 || (gn >= 8 && !fq)) return "geq";
    if (fq >= 2 && gn >= 2) return "peq";
    // Fallbacks by CodeName
    if (/(^|[^a-z])(rta|spectrum|analy[sz]er)/i.test(cn) || /^rta/i.test(cn)) return "rta";
    if (/geq/i.test(cn) && count(/gain/i) >= 3) return "geq";
    if (/peq/i.test(cn) && count(/gain/i) >= 1 && count(/freq/i) >= 1) return "peq";
    return "";
  }

  // CodeName modules detect automatically (unless view = "off"); canvas widgets only show an explicitly chosen graph
  function graphSource(comp) {
    var co = compOpts(cur(), comp.name);
    if (co.view === "off") return null;
    if (!comp.custom) return { comp: comp, view: co.view || detectGraphView(comp) };
    if (!co.view) return null;
    var mods = (cur().widgets[comp.name] && cur().widgets[comp.name].modules) || [];
    var want = co.graphSrc || (mods[0] && mods[0].base);
    var src = (previewL && previewSources && previewSources[want]) || model().filter(function (c) { return c.name === want; })[0];
    return src && !src.error ? { comp: src, view: co.view } : null;
  }

  function drawGraph(canvas, comp, overrideCo) {
    var co = overrideCo || compOpts(cur(), comp.name);
    if (co.view === "rta") { drawRtaView(canvas, comp, co); return; }
    var over = co.overlay
      ? { d: rtaData(co.overlay), r: rtaRange(compOpts(cur(), co.overlay)) }
      : null;
    (co.view === "geq" ? drawGeq : drawPeq)(canvas, comp, co, over);
  }

  // ----- RTA vector polling (HTTP API, both in emulation and on a Core) -----
  // CodeNames whose vectors are needed: RTA views and overlay sources
  function rtaNames() {
    var out = {};
    model().forEach(function (c) {
      var co = compOpts(cur(), c.name);
      var gi = graphSource(c);
      if ((co.view || (gi && gi.view)) === "rta") out[gi && gi.comp ? gi.comp.name : c.name] = true;
      else if (co.overlay) out[co.overlay] = true;
    });
    return Object.keys(out);
  }

  async function vecFetch(my) {
    var names = rtaNames();
    if (!names.length || vecBusy) return;
    vecBusy = true;
    try {
      var r = await fetch("api/vectors?names=" + names.map(encodeURIComponent).join(","),
        { cache: "no-store", credentials: "same-origin" });
      if (!r.ok) throw new Error("HTTP " + r.status);
      var d = await r.json();
      if (my !== session) return;
      vectors = { comps: d.comps || {}, inputs: d.inputs || [] };
      vecError = "";
      scheduleGraphs();
    } catch (e) {
      var msg = msgOf(e);
      if (msg !== vecError) log("Vectors err: " + msg);
      vecError = msg;
    } finally {
      vecBusy = false;
    }
  }

  function startVecTimer() {
    var my = session;
    if (vecTimer) clearInterval(vecTimer);
    vecTimer = setInterval(function () {
      if (!document.hidden) vecFetch(my);
    }, RTA_POLL_MS);
  }

  // ===========================================================
  // Model: one entry per CodeName, in CodeName order
  // QRWC first; CodeNames QRWC cannot see come from the HTTP API
  // ===========================================================
  function qrwcComp(name) {
    var comp = qrwc && qrwc.components[name];
    if (!comp) return null;
    var ctls = Object.keys(comp.controls).sort().map(function (k) { return comp.controls[k]; });
    return { name: name, controls: ctls };
  }

  // Live alias of a control inside a canvas widget: state and update always go through the source control
  function aliasCtl(src, name, base, label) {
    return { name: name, _source: base, _labelName: label, http: src.http,
      get state() { return src.state; },
      update: function (v) { return src.update(v); } };
  }

  function model() {
    var real = targets.map(function (name) {
      return qrwcComp(name) || httpModel[name] || { name: name, controls: [], error: "not available" };
    });
    var L = cur(), out = real.slice(), byName = {};
    real.forEach(function (c) { byName[c.name] = c; });
    Object.keys(L.groups || {}).forEach(function (gid) {
      var g = L.groups[gid], b = byName[g.base];
      if (!b || b.error) return;
      var map = {};
      b.controls.forEach(function (c) { map[c.name] = c; });
      var ctls = g.controls.filter(function (k) { return map[k]; }).map(function (k) { return map[k]; });
      if (ctls.length) out.push({ name: gid, base: g.base, group: true, controls: ctls });
    });
    Object.keys(L.widgets || {}).forEach(function (id) {
      var card = L.widgets[id], ctls = [];
      (card.modules || []).forEach(function (m) {
        var b = byName[m.base]; if (!b || b.error) return;
        var map = {}; b.controls.forEach(function (c) { map[c.name] = c; });
        m.controls.forEach(function (k) {
          if (!map[k]) return;
          var src = map[k], alias = m.base + "::" + k;
          var copy = aliasCtl(src, alias, m.base, k);
          ctls.push(copy);
        });
      });
      out.push({ name: id, base: "", group: true, custom: true, controls: ctls });
    });
    return out;
  }

  // Browser editor saves through /api/layout; refresh the operating view immediately.
  window.addEventListener("qsys-layout-saved", function () {
    fetch("api/layout", { cache: "no-store", credentials: "same-origin" })
      .then(function (r) { if (!r.ok) throw new Error("HTTP " + r.status); return r.json(); })
      .then(function (j) { layout = normalizeLayout(j); if (!draft) { if (layout.structure && layout.structure.pages.length) { activePageId = layout.structure.pages[0].id; activeViewId = layout.structure.pages[0].views[0].id; activeOverlayId = ""; } refreshView(); render(); } })
      .catch(function (e) { log("Layout refresh failed: " + msgOf(e)); });
  });

  // Problem line: CodeNames nobody could serve (hidden ones are ignored), HTTP errors, notices
  function updateProblem() {
    if (!mode) return;
    var bad = [];
    model().forEach(function (c) {
      if (c.error && !isCompHidden(cur(), c.name)) bad.push(c.name + " (" + c.error + ")");
    });
    var parts = [];
    if (notice) parts.push(notice);
    if (fetchError) parts.push("HTTP API error: " + fetchError);
    if (bad.length) {
      parts.push("Code Name not available: " + bad.join(", ") +
        (availText ? " [QRWC exposes: " + availText + "]" : ""));
    }
    setError(parts.join(" / "));
  }

  function structureScope(L, name) {
    var st = L && L.structure;
    if (!st || !st.pages || !st.pages.length) return { pageId: "", viewId: "", overlayId: "" };
    var a = st.assignments && st.assignments[name], p = st.pages[0], v = p.views[0];
    return a || { pageId: p.id, viewId: v.id, overlayId: "" };
  }
  // True when the overlay of assignment a is flagged "base" (always shown with its view)
  function overlayPinned(L, a) {
    var pg = L.structure.pages.filter(function (p) { return p.id === a.pageId; })[0];
    var vw = pg && pg.views.filter(function (v) { return v.id === a.viewId; })[0];
    var ov = vw && vw.overlays.filter(function (o) { return o.id === a.overlayId; })[0];
    return !!(ov && ov.base);
  }
  function structureVisible(L, name) {
    var st = L && L.structure; if (!st || !st.pages || !st.pages.length) return true;
    var a = structureScope(L, name);
    if (a.all) return true;
    if (a.pageId !== activePageId || a.viewId !== activeViewId) return false;
    if (a.overlayId && overlayPinned(L, a)) return true;   // "Show with the view" overlay
    return activeOverlayId ? (!a.overlayId || a.overlayId === activeOverlayId) : !a.overlayId;
  }
  function renderStructureNav(L) {
    var nav = $("structure-nav"); if (!nav) return;
    nav.dataset.skin = (L && L.page && L.page.skin) || "studio";
    nav.replaceChildren();
    if (L && L.page && L.page.hideSelector) { nav.hidden = true; return; }   // Page settings: Show Page selector is off
    var st = L && L.structure;
    if (!st || !st.pages || !st.pages.length) { nav.hidden = true; return; }
    nav.dataset.layout = L.page.selectorLayout === "vertical" ? "vertical" : "horizontal";
    var page = st.pages.filter(function (p) { return p.id === activePageId; })[0] || st.pages[0];
    if (activePageId !== page.id) { activePageId = page.id; activeViewId = page.views[0].id; activeOverlayId = ""; }
    var view = page.views.filter(function (v) { return v.id === activeViewId; })[0] || page.views[0];
    if (activeViewId !== view.id) { activeViewId = view.id; activeOverlayId = ""; }
    function group(label, entries, active, click) {
      if (!entries.length) return;
      var wrap = document.createElement("div"); wrap.className = "structure-nav-group";
      var cap = document.createElement("span"); cap.className = "structure-nav-label"; cap.textContent = label; wrap.appendChild(cap);
      entries.forEach(function (entry) {
        var b = document.createElement("button"); b.type = "button"; b.className = "structure-nav-button" + (entry.id === active ? " active" : "");
        if (entry.icon) {
          var ic = document.createElement("span"); ic.className = "structure-nav-icon";
          ic.textContent = iconChar(entry.icon);
          iconStyle(ic, { iconFont: entry.iconFont, iconSize: 18 });
          if (!entry.iconFont) ic.style.fontFamily = '"QSysIcons", sans-serif';
          ic.style.fontFeatureSettings = '"liga"';
          b.appendChild(ic);
        }
        var label = document.createElement("span"); label.className = "structure-nav-text"; label.textContent = entry.name; b.appendChild(label);
        b.onclick = function () { click(entry); }; wrap.appendChild(b);
      });
      nav.appendChild(wrap);
    }
    group("PAGE", st.pages, page.id, function (p) { activePageId = p.id; activeViewId = p.views[0].id; activeOverlayId = ""; render(); });
    group("VIEW", page.views, view.id, function (v) { activeViewId = v.id; activeOverlayId = ""; render(); });
    var switchable = (view.overlays || []).filter(function (o) { return !o.base; });   // pinned overlays have nothing to switch
    if (switchable.length) {
      var overlays = [{ id: "", name: "Base" }].concat(switchable);
      group("OVERLAY", overlays, activeOverlayId, function (o) { activeOverlayId = o.id; render(); });
    }
    nav.hidden = false;   // Keep the imported Page / Layer names visible even when there is only one Page.
  }

  // Full rebuild - only on connect, structure change, or an Edit mode change that needs it
  function render() {
    closeMenus();
    var scrollY = window.scrollY;   // keep the scroll position across the rebuild
    rows = {};
    graphs = {};
    var L = cur();
    var root = $("components");
    root.dataset.skin = pageOpts(L).skin || "studio";
    renderStructureNav(L);
    stopVideoStreams(root);
    root.replaceChildren();
    var activePage = (L.structure && L.structure.pages || []).filter(function (p) { return p.id === activePageId; })[0];
    var pageBackground = activePage && activePage.background || (L.uciPageBackgrounds && L.uciPageBackgrounds[activePageId]) || "";
    // The design template styles controls; the Page Theme and any imported UCI background
    // own the canvas background. Do not replace a dark page with a white Figma/Apple canvas.
    root.style.setProperty("background-color", pageBackground || "transparent", "important");
    root.style.setProperty("background-image", "none", "important");
    root.style.setProperty("background-blend-mode", "normal", "important");
    root.style.minHeight = "100vh";
    var list = orderedModel(L);
    // The Builder always stores freeLayout. Without it there is no canvas layout yet, so nothing is placed
    // (the old card grid is never shown automatically).
    var noLayout = !pageOpts(L).freeLayout && !draft;
    list.forEach(function (comp, i) {
      if (noLayout) return;
      if (!draft && isCompHidden(L, comp.name)) return;
      if (!draft && !structureVisible(L, comp.name)) return;   // other Page / View / Overlay
      root.appendChild(buildModule(comp, i, list.length));
    });
    if (noLayout) {
      root.appendChild(make("p", "empty", "No layout yet. Open the Builder and drag a Code Name onto the canvas."));
    } else if (mode && !root.children.length) {
      root.appendChild(make("p", "empty", "Everything is hidden. Press Open Builder to show items again."));
    }
    resizeAll();   // the column count depends on the card width, which is known after attaching
    syncBuilderBtn();   // the floating Builder button follows Controls.BrowserEdit
    window.scrollTo(0, scrollY);
    updateProblem();
    scheduleDirty();
    scheduleGraphs();
  }

  // Cheap in-place update of all values
  function refreshAll() {
    Object.keys(rows).forEach(function (k) { rows[k](); });
    scheduleGraphs();
  }

  // Log the raw state, the detected kind and the saved options of every control
  function dumpControls() {
    var keys = ["Type", "Direction", "Value", "String", "Position", "ValueMin", "ValueMax", "StringMin", "StringMax"];
    model().forEach(function (comp) {
      comp.controls.forEach(function (ctl) {
        var raw = {};
        keys.forEach(function (k) {
          var v = ctl.state[k];
          if (v === undefined) return;
          raw[k] = (typeof v === "string" && v.length > 60) ? v.slice(0, 60) + "..." : v;
        });
        var o = ctlOpts(layout, comp.name, ctl.name);
        log("DUMP " + comp.name + "/" + ctl.name +
          " family=" + ctlFamily(ctl) +
          " auto=" + detectKind(comp.name, ctl) +
          " kind=" + effectiveKind(comp.name, ctl, o) +
          " choices=" + choiceList(comp.name, ctl).length +
          " " + JSON.stringify(raw) +
          (hasKeys(o) ? " opts=" + JSON.stringify(o) : ""));
      });
    });
  }

  // ===========================================================
  // Edit mode (page, CodeName and control settings)
  // ===========================================================
  function updateEditBar() {
    var editing = !!draft;
    var bar = $("editbar");
    bar.hidden = !browserEdit;
    syncBuilderBtn();
    bar.classList.toggle("on", editing);   // sticky only while editing
    $("edit").hidden = editing;
    $("edit").disabled = !mode;
    ["save", "cancel", "pagebtn", "foldall", "unfoldall"].forEach(function (id) {
      var el = $(id);
      if (el) el.hidden = !editing;
    });
    if (fileMenu) fileMenu.hidden = !editing;
    $("save").textContent = dirty ? "Save \u25CF" : "Save";
    $("pagepanel").hidden = !editing || !pageOpen;
    $("editnote").textContent = editing
      ? (dirty ? "Unsaved changes" : "No changes") + " - use Edit on a Code Name to change its controls"
      : "";
  }

  // name (optional): open that CodeName for editing right away
  function enterEdit(name) {
    if (!mode || !browserEdit) return;
    notice = "";
    draft = cloneLayout(layout);
    openKeys = {};
    pageOpen = false;
    dirty = false;
    editComp = {};
    editFold = {};
    // Start folded so that the cards are easy to drag
    model().forEach(function (c) { editFold[c.name] = EDIT_START_FOLDED; });
    if (typeof name === "string") {
      editComp[name] = true;
      editFold[name] = false;
    }
    applyPage(draft.page);
    updateEditBar();
    render();
  }

  function leaveEdit() {
    draft = null;
    openKeys = {};
    pageOpen = false;
    editComp = {};
    editFold = {};
    dirty = false;
    refreshView();
    updateEditBar();
    render();
  }

  function cancelEdit() {
    refreshDirty();   // make sure the flag is current
    if (dirty && !window.confirm("Discard the unsaved changes?")) return;
    notice = "";
    leaveEdit();
  }

  async function saveEdit() {
    var next = cloneLayout(draft);
    try {
      await saveLayout(next);
    } catch (e) {
      log("Layout save err: " + msgOf(e));
      notice = "Save failed: " + msgOf(e);
      updateProblem();
      return;
    }
    notice = "";
    layout = next;
    log("Layout saved");
    leaveEdit();
  }

  function togglePageSettings() {
    pageOpen = !pageOpen;
    if (pageOpen) buildPagePanel();
    updateEditBar();
  }

  function resetAll() {
    if (!window.confirm("Reset every setting (page, Code Names, controls, order, hidden items)? Nothing is stored until you press Save.")) return;
    draft = emptyLayout();
    openKeys = {};
    applyPage(draft.page);
    if (pageOpen) buildPagePanel();
    render();
  }

  // Download the layout that is being shown as a JSON file
  function exportLayout() {
    var text = JSON.stringify(serializeLayout(cloneLayout(cur())), null, 2);
    var a = document.createElement("a");
    a.href = URL.createObjectURL(new Blob([text], { type: "application/json" }));
    a.download = "web-control-layout.json";
    document.body.appendChild(a);
    a.click();
    a.remove();
    setTimeout(function () { URL.revokeObjectURL(a.href); }, 1000);
  }

  // Load a layout file into the draft; it is stored only when Save is pressed
  function importLayout(file) {
    if (!file) return;
    if (file.size > MAX_LAYOUT_BYTES) {
      notice = "Import failed: file too large";
      updateProblem();
      return;
    }
    var reader = new FileReader();
    reader.onload = function () {
      try {
        draft = normalizeLayout(JSON.parse(String(reader.result)));
      } catch (e) {
        notice = "Import failed: " + msgOf(e);
        updateProblem();
        return;
      }
      notice = "";
      openKeys = {};
      applyPage(draft.page);
      if (pageOpen) buildPagePanel();
      log("Layout imported (press Save to store it)");
      render();
    };
    reader.onerror = function () {
      notice = "Import failed: could not read the file";
      updateProblem();
    };
    reader.readAsText(file);
  }

  // ===========================================================
  // Teardown (both modes)
  // ===========================================================
  function teardown() {
    session++;
    if (retryTimer) { clearTimeout(retryTimer); retryTimer = null; }
    if (httpTimer) { clearInterval(httpTimer); httpTimer = null; }
    if (httpKick) { clearTimeout(httpKick); httpKick = null; }
    if (choiceTimer) { clearInterval(choiceTimer); choiceTimer = null; }
    var q = qrwc;
    qrwc = null;
    if (q) { try { q.close(); } catch (e) {} }

    mode = null;
    draft = null;
    openKeys = {};
    pageOpen = false;
    notice = "";
    rows = {};
    targets = [];
    availText = "";
    httpNames = [];
    httpModel = {};
    httpCtls = {};
    httpSig = null;
    httpBusy = false;
    httpAgain = false;
    fetchError = "";
    choices = {};
    choicesSig = "";
    stopVideoStreams($("components"));
    $("components").replaceChildren();
    applyPage(cur().page);
    updateEditBar();
  }

  // ===========================================================
  // HTTP API (emulation, and Core components that QRWC cannot see)
  // ===========================================================
  function guessType(st) {
    if (st.Type) return st.Type;
    if (typeof st.Position === "number") return "Float";
    if (typeof st.Value === "string") return "Text";
    return "Float";
  }

  function httpState(st) {
    return {
      Type: guessType(st),
      Value: st.Value,
      String: st.String,
      Bool: st.Bool != null ? st.Bool : st.Boolean,
      Position: st.Position,
      Direction: st.Direction || "ReadWrite"
    };
  }

  // Merge a poll result into live control objects (kept across polls)
  function httpApply(data) {
    var map = {};
    var sig = [];
    data.forEach(function (comp) {
      var states = Array.isArray(comp.controls) ? comp.controls.slice().sort(byName) : [];
      var ctls = states.map(function (st) {
        var key = comp.Name + "/" + st.Name;
        var ctl = httpCtls[key];
        if (!ctl) {
          ctl = httpCtls[key] = {
            name: st.Name,
            http: true,
            update: function (v) { return httpUpdate(comp.Name, st.Name, v); }
          };
        }
        ctl.state = httpState(st);
        sig.push(key);
        return ctl;
      });
      sig.push(comp.Name + (comp.error ? "!" + comp.error : ""));
      map[comp.Name] = { name: comp.Name, error: comp.error, controls: ctls };
    });
    return { map: map, sig: sig.join("|") };
  }

  // Draw a 2D graph (PEQ / GEQ / RTA) for the 3D editor from an api/components entry.
  // The canvas keeps its controls, so the 2D drag handler works on it too.
  window.QSysShared.drawGraph3d = function (canvas, raw, view, opts, vec) {
    var comp = canvas._comp;
    if (!comp || comp.name !== raw.Name) comp = canvas._comp = { name: raw.Name, controls: [], byName: {} };
    comp.controls = (raw.controls || []).map(function (st) {
      var c = comp.byName[st.Name] || (comp.byName[st.Name] = { name: st.Name, update: function (v) { return opts.send(raw.Name, st.Name, v); } });
      c.state = httpState(st);
      return c;
    });
    if (vec) {
      vectors.inputs = vec.inputs || [];
      Object.keys(vec.comps || {}).forEach(function (n) { vectors.comps[n] = vec.comps[n]; });
    }
    drawGraph(canvas, comp, { view: view, viewH: opts.height, dbRange: opts.dbRange, overlay: opts.overlay });
    if (view !== "rta" && canvas._bound !== view) { canvas._bound = view; bindGraphDrag(canvas, view); }
  };

  async function httpFetch(my) {
    if (!httpNames.length) return;
    if (httpBusy) { httpAgain = true; return; }
    httpBusy = true;
    try {
      var url = "api/components?names=" + httpNames.map(encodeURIComponent).join(",");
      var r = await fetch(url, { cache: "no-store", credentials: "same-origin" });
      if (!r.ok) throw new Error("HTTP " + r.status);
      var data = await r.json();
      if (my !== session) return;
      var res = httpApply(Array.isArray(data) ? data : []);
      httpModel = res.map;
      fetchError = "";
      if (res.sig !== httpSig) {
        httpSig = res.sig;
        render();
      } else {
        refreshAll();
        updateProblem();
      }
      if (mode === "emu") setStatus("Connected (Emulation)", true);
    } catch (e) {
      if (my !== session) return;
      var msg = msgOf(e);
      if (msg !== fetchError) log("HTTP fetch err: " + msg);
      fetchError = msg;
      updateProblem();
    } finally {
      httpBusy = false;
      if (httpAgain && my === session) {
        httpAgain = false;
        httpFetch(my);
      }
    }
  }

  function startHttpTimer(my) {
    if (httpTimer) clearInterval(httpTimer);
    var ms = mode === "emu" ? HTTP_POLL_EMU_MS : HTTP_POLL_CORE_MS;
    httpTimer = setInterval(function () {
      if (!document.hidden) httpFetch(my);
    }, ms);
  }

  // Poll soon after a write so the UI reflects it quickly
  function kickHttpPoll() {
    if (httpKick || !httpNames.length) return;
    var my = session;
    httpKick = setTimeout(function () {
      httpKick = null;
      httpFetch(my);
    }, 40);
  }

  async function httpUpdate(compName, ctrlName, v) {
    var payload = { component: compName, control: ctrlName };
    if (v && typeof v === "object" && !Array.isArray(v)) {
      ["Position", "Value", "String", "Bool"].forEach(function (k) {
        if (v[k] != null) payload[k] = v[k];
      });
    } else if (typeof v === "boolean") {
      payload.Bool = v;
    } else if (typeof v === "string") {
      payload.String = v;
    } else if (typeof v === "number") {
      payload.Value = v;   // plain numbers are real values (sliders send Position explicitly)
    } else {
      payload.value = v;
    }
    try {
      var r = await fetch("api/set", {
        method: "POST",
        credentials: "same-origin",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(payload)
      });
      if (!r.ok) throw new Error((await r.text()) || ("HTTP " + r.status));
      log("HTTP set " + compName + "." + ctrlName + " = " + JSON.stringify(v));
      kickHttpPoll();
    } catch (e) {
      log("HTTP set err: " + msgOf(e));
      notice = "Set failed: " + msgOf(e);
      updateProblem();
    }
  }

  function startEmulation(names) {
    var my = session;
    mode = "emu";
    targets = names;
    httpNames = names;
    $("targets").textContent = names.join(", ") || "(none)";
    $("endpoint").textContent = location.origin + "/api/components (emulation)";
    $("engine").textContent = "Emulation / HTTP API";
    setStatus("Connecting (Emulation)...", false);
    log("EMU polling: " + names.join(", "));
    updateEditBar();
    httpFetch(my);
    startHttpTimer(my);
    startChoicePolling();
    startVecTimer();
  }

  // ===========================================================
  // Real Core mode (QRWC)
  // ===========================================================

  // The Core hands over the token set in the Text Controller (Basic auth has already passed)
  async function loadApiKey() {
    try {
      var r = await fetch("api/token", { cache: "no-store", credentials: "same-origin" });
      if (!r.ok) throw new Error("HTTP " + r.status);
      var t = await r.json();
      return (t && typeof t.token === "string" && t.token) || undefined;
    } catch (e) {
      log("Token load err: " + msgOf(e));
      return undefined;
    }
  }

  function qrwcHost() {
    var host = location.hostname;
    // The Web Control HTTP port is not the QRWC port. Only use an explicit
    // QRWC port when the Core config provides one; otherwise WSS uses 443.
    var port = Number(cfg && (cfg.qrwcPort || cfg.websocketPort)) || 0;
    return cfg.scheme + "://" + host + (port > 0 && port !== 443 ? ":" + port : "");
  }

  function certificateUrl(host) {
    try {
      var u = new URL(host);
      return "https://" + u.host;
    } catch (e) {
      return "https://" + location.hostname;
    }
  }

  function certificateHint(host) {
    if (!cfg || cfg.scheme !== "wss") return "";
    return " Open " + certificateUrl(host) + " in this browser and accept the Core certificate if it is yours. The Web Control page port is separate from the QRWC WSS port.";
  }

  function scheduleReconnect(my) {
    if (my !== session || retryTimer) return;
    var delay = Math.min(RETRY_MAX_MS, RETRY_MS * Math.pow(1.5, retryAttempt++));
    log("Reconnect scheduled in " + Math.round(delay / 1000) + "s");
    retryTimer = setTimeout(function () {
      retryTimer = null;
      if (my === session) connect();
    }, delay);
  }

  async function connect() {
    teardown();
    var my = session;
    setError("");
    lastError = "";
    if (!cfg) { setError("No config.json"); return; }

    var names = cfg.components || [];
    if (!names.length) {
      setStatus("Disconnected", false);
      setError("Code Name empty. Enter it in the Text Controller Code Name control. Available controls: " +
        (cfg.availableControls || []).join(", "));
      return;
    }
    if (cfg.emulating) { startEmulation(names); return; }

    var url = qrwcHost();
    var certHint = certificateHint(url);
    $("endpoint").textContent = url + "/qrc-public-api/v0";
    log("QRWC endpoint: " + $("endpoint").textContent + (cfg.authRequired ? " (Basic auth required)" : ""));
    setStatus("Connecting...", false);

    var report = function (e) {
      lastError = msgOf(e);
      log("QRWC: " + lastError);
      if (my === session && !qrwc) {
        setError("Trying... (" + lastError + ")." + certHint);
      }
    };

    var apiKey = await loadApiKey();
    if (my !== session) return;
    if (!apiKey) log("No token received from the Core; connecting without an API key");

    var q = null;
    try {
      q = await Qrwc.createQrwc({
        host: url,
        apiKey: apiKey,
        pollingInterval: QRWC_POLL_MS,
        timeout: 5000,
        componentFilter: function (c) { return names.indexOf(c.Name) >= 0; },
        logger: { error: report, warn: report },
        reconnect: { maxAttempts: 12, delay: 2000, maxDelay: 5000, backoffFactor: 1.5 }
      });
    } catch (e) {
      lastError = msgOf(e);
    }

    if (my !== session) { if (q) q.close(); return; }
    if (!q) {
      setStatus("Disconnected", false);
      setError("Connect failed: " + (lastError || "no response") +
        (apiKey ? "" : " (no token from the Core: set the Token control of the Text Controller)") +
        certHint + " Retrying automatically.");
      scheduleReconnect(my);
      return;
    }

    // QRWC only sees components whose Script Access is External or All
    var found = names.filter(function (n) { return !!q.components[n]; });
    var missing = names.filter(function (n) { return !q.components[n]; });

    q.on("update", function (component, control) {
      if (my !== session) return;
      var rk = component.name + "/" + control.name, refresh = rows[rk];
      if (refresh) refresh();
      // Module groups ("Base~gN/ctl") and canvas widgets ("Widget/Base::ctl") show the same control under another row key
      var gTail = "/" + control.name, aTail = "/" + component.name + "::" + control.name;
      Object.keys(rows).forEach(function (k) {
        if (k === rk) return;
        if ((k.indexOf(component.name + "~g") === 0 && k.slice(-gTail.length) === gTail) || k.slice(-aTail.length) === aTail) rows[k]();
      });
      scheduleGraphs();
    });
    q.on("disconnected", function (reason) {
      if (my !== session) return;
      setStatus("Disconnected, retrying...", false);
      setError("Connection lost: " + (reason || "WebSocket closed") + ". QRWC is retrying automatically." + certHint);
      log("Disconnected: " + (reason || "no reason supplied"));
    });
    q.on("reconnected", function () {
      if (my !== session) return;
      retryAttempt = 0;
      lastError = "";
      setError("");
      startVecTimer();
      render();
      setStatus("Connected", true);
      log("Reconnected");
    });
    q.on("error", function (e) { if (my === session) log("QRWC error: " + msgOf(e)); });
    q.on("engineStatus", function (s) { if (my === session) $("engine").textContent = engineText(s); });

    qrwc = q;
    retryAttempt = 0;
    lastError = "";
    setError("");
    mode = "qrwc";
    targets = names;
    httpNames = missing;
    $("engine").textContent = engineText(q.engineStatus);
    updateEditBar();
    setStatus("Connected", true);
    log("Connected / QRWC: " + (found.join(", ") || "(none)"));

    // CodeNames QRWC cannot see are read through the HTTP API instead
    if (missing.length) {
      try {
        var list = await q.qrcClient.sendRpc("Component.GetComponents", "test");
        availText = list.map(function (c) { return c.Name; }).join(", ");
      } catch (e) {}
      if (my !== session) return;
      log("Not exposed to QRWC, using HTTP API: " + missing.join(", ") +
        " (set Script Access to External or All to use QRWC)");
      await httpFetch(my);
      if (my !== session) return;
      startHttpTimer(my);
    }

    await startChoicePolling();
    if (my !== session) return;
    startVecTimer();   // startChoicePolling() clears the vector timer
    render();
  }

  // ===========================================================
  // Startup
  // ===========================================================
  async function init() {
    try {
      var r = await fetch("config.json", { cache: "no-store", credentials: "same-origin" });
      if (!r.ok) {
        if (r.status === 401) throw new Error("401 Unauthorized - Enter Web token in browser Basic auth dialog (user:any, pass:token)");
        throw new Error("HTTP " + r.status);
      }
      cfg = await r.json();
    } catch (e) {
      setError("config.json failed: " + msgOf(e));
      setStatus("Disconnected", false);
      $("endpoint").textContent = "config.json error";
      log("init err: " + msgOf(e));
      return;
    }
    browserEdit = cfg.browserEdit !== false;
    updateEditBar();

    var dbg = "";
    if (cfg.raw) dbg += " raw=\"" + cfg.raw + "\"";
    if (cfg.availableControls) dbg += " controls=[" + cfg.availableControls.join(",") + "]";
    if (dbg) log("CFG debug:" + dbg);
    $("targets").textContent = (cfg.components || []).join(", ") || "(none)";
    if (cfg.authRequired) log("Web auth: enabled");

    await loadLayout();
    connect();
    start3DView();
  }

  // Operating view: builder.js owns the 2D/3D/Edit dock; ?view=2d|3d overrides the Core's stored view
  async function start3DView() {
    try {
      if (!window.QSysBuilder || !window.QSysBuilder.start) return;
      var q = new URLSearchParams(location.search).get("view");
      var cfg = await window.QSysBuilder.getView();
      if (q === "2d" || q === "3d") cfg.view = q;
      await window.QSysBuilder.start(cfg);
    } catch (e) { log("3D view: " + msgOf(e)); }
  }

  // Wire a button by id; a missing element (old index.html) is skipped instead of stopping the script
  function wire(id, fn) {
    var el = $(id);
    if (el) el.onclick = fn;
  }

  wire("edit", function () { enterEdit(); });
  wire("save", saveEdit);
  wire("cancel", cancelEdit);
  wire("pagebtn", togglePageSettings);
  wire("foldall", function () { foldAll(true); });
  wire("unfoldall", function () { foldAll(false); });

  var importInput = $("importfile");
  if (importInput) {
    importInput.onchange = function () {
      var file = this.files && this.files[0];
      this.value = "";
      importLayout(file);
    };
  }

  // "..." menu of the edit bar (shown only in Edit mode)
  fileMenu = makeMenu("More page actions", [
    { text: "Export layout", onClick: exportLayout },
    { text: "Import layout", onClick: function () { if (importInput) importInput.click(); } },
    { text: "Reset all settings", onClick: resetAll }
  ]);
  fileMenu.hidden = true;
  $("editbar").insertBefore(fileMenu, $("editnote"));

  // Close the popup menus on an outside click or Escape
  document.addEventListener("click", closeMenus);
  document.addEventListener("keydown", function (e) {
    if (e.key === "Escape") closeMenus();
  });

  // Unsaved changes: re-check after every edit event (capture phase, so the field handlers run first)
  ["input", "change", "click", "drop"].forEach(function (t) {
    document.addEventListener(t, scheduleDirty, true);
  });

  // The column count depends on the card width
  var resizeTimer = null;
  window.addEventListener("resize", function () {
    if (resizeTimer) clearTimeout(resizeTimer);
    resizeTimer = setTimeout(function () {
      resizeTimer = null;
      if (draft) { resizeAll(); return; }
      if (wantMobile() !== mobileView) { refreshView(); if (mode) render(); }   // crossed the mobile breakpoint
      else applyPage(cur().page);   // restyles and rescales
    }, 120);
  });

  // Warn before leaving the page with unsaved changes
  window.addEventListener("beforeunload", function (e) {
    if (!dirty) return;
    e.preventDefault();
    e.returnValue = "";
  });

  // Log menu: open / close, show / hide, clear
  $("logmenu").onclick = function (e) {
    e.stopPropagation();
    toggleLogMenu();
  };
  $("logtoggle").onclick = function () {
    setLogHidden(!$("log").hidden, true);
    closeLogMenu();
  };
  $("logclear").onclick = function () {
    logLines = [];
    renderLog();
    closeLogMenu();
  };
  $("logdump").onclick = function () {
    if ($("log").hidden) setLogHidden(false, true);
    dumpControls();
    closeLogMenu();
  };
  document.addEventListener("click", function (e) {
    var list = $("logmenulist");
    if (!list.hidden && !list.contains(e.target)) closeLogMenu();
  });
  document.addEventListener("keydown", function (e) {
    if (e.key === "Escape") closeLogMenu();
  });

  window.addEventListener("beforeunload", function () {
    try { if (qrwc) qrwc.close(); } catch (e) {}
  });

  // Restore the log visibility chosen earlier in this browser
  var logWasHidden = false;
  try { logWasHidden = localStorage.getItem(LOG_HIDDEN_KEY) === "1"; } catch (e) {}
  setLogHidden(logWasHidden, false);

  updateEditBar();
  log("Ready");
  loadLocalFonts();
  init();
})(window.Qrwc);
]=]--