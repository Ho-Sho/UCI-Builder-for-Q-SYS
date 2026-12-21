--[[
/* Q-SYS Web Control style mobile layout + fit whole screen */
/* ---------- Theme variables ---------- */
:root {
  color-scheme: light;
  /* Soft slate-gray light theme (Tailwind slate / GitHub light tones): no pure white surfaces */
  --bg: #e5e9ee; --fg: #1e293b; --card: #f4f6f9; --muted: #5b6b7d; --line: #d0d7df;
  --field-border: #94a3b8; --field-bg: #fafbfc; --ro-bg: #e6eaef; --ro-border: #c5ced8;
  --head: #1e3a5f; --accent: #2866a7; --danger: #a33323; --secondary: #5f6e78;
  --hover: #dbe1e8; --soft: #e9edf2; --track: #d3dae2;
  --shadow: #0f172a14; --pop-shadow: #0f172a2e; --ok-text: #7dffb0;
}
:root[data-theme="dark"] {
  color-scheme: dark;
  --bg: #11181d; --fg: #e3eaee; --card: #1a242b; --muted: #93a5b0; --line: #2b3944;
  --field-border: #4d6272; --field-bg: #141d23; --ro-bg: #1f2b33; --ro-border: #34454f;
  --head: #0b2233; --accent: #2f78c4; --danger: #ff8a7a; --secondary: #5f6e78;
  --hover: #26333c; --soft: #1f2b33; --track: #2b3944;
  --shadow: #0006; --pop-shadow: #000a; --ok-text: #7dffb0;
}
@media (prefers-color-scheme: dark) {
  :root:not([data-theme="light"]) {
    color-scheme: dark;
    --bg: #11181d; --fg: #e3eaee; --card: #1a242b; --muted: #93a5b0; --line: #2b3944;
    --field-border: #4d6272; --field-bg: #141d23; --ro-bg: #1f2b33; --ro-border: #34454f;
    --head: #0b2233; --accent: #2f78c4; --danger: #ff8a7a; --secondary: #5f6e78;
    --hover: #26333c; --soft: #1f2b33; --track: #2b3944;
    --shadow: #0006; --pop-shadow: #000a; --ok-text: #7dffb0;
  }
}

/* ---------- Base ---------- */
:root { font-family: system-ui, sans-serif; color: var(--fg); background: var(--bg); }
* { box-sizing: border-box; }
[hidden] { display: none !important; }
body { margin: 0; overflow-wrap: anywhere; }
:focus-visible { outline: 2px solid var(--accent); outline-offset: 2px; }

header { padding: 20px; color: #fff; background: var(--head); }
.wrap { max-width: 960px; margin: 0 auto; }
h1 { margin: 0 0 6px; font-size: 26px; }
header p { margin: 2px 0; font-size: 14px; }
header .hint { margin: 6px 0 0; font-size: 12px; color: inherit; opacity: .8; }
#status[data-state="on"] { color: var(--ok-text); }

/* Grid tracks use minmax(0, 1fr) so long content can never widen the page */
main { max-width: 960px; margin: 20px auto; padding: 0 20px; display: flex; flex-direction: column; gap: 16px; }
main > * { flex: none; min-width: 0; }
#components { display: grid; grid-template-columns: minmax(0, 1fr); gap: 16px; }
.hint { margin: 6px 0 0; font-size: 12px; color: var(--muted); }
.empty { margin: 0; padding: 20px; text-align: center; color: var(--muted); }
#error { margin: 0; color: var(--danger); }
#error:empty { display: none; }

/* Page width and density (page settings) */
:root[data-width="wide"] .wrap, :root[data-width="wide"] main { max-width: 1400px; }
:root[data-width="full"] .wrap, :root[data-width="full"] main { max-width: none; }
:root[data-density="compact"] main, :root[data-density="compact"] #components { gap: 10px; }
:root[data-density="compact"] .card { padding: 12px; }
:root[data-density="compact"] .row { padding: 4px 0; }

/* ---------- Cards ---------- */
.card { padding: 18px; border-radius: 12px; background: var(--card); box-shadow: 0 2px 10px var(--shadow); }
.card.accented { border-top: 4px solid var(--card-accent, var(--accent)); }
.card-head { display: flex; justify-content: space-between; align-items: center; flex-wrap: wrap; gap: 12px; margin-bottom: 12px; }
.card.collapsed .card-head { margin-bottom: 0; }
h2 { margin: 0 0 12px; font-size: 18px; }
.card-head h2 { margin: 0; min-width: 0; }
.head-tools { display: flex; align-items: center; flex-wrap: wrap; gap: 8px; }

/* Folding a CodeName card (the title is a button) */
.titlebtn { display: inline-flex; align-items: baseline; gap: 8px; padding: 0; background: transparent; color: inherit; font: inherit; font-weight: 600; text-align: left; }
.caret { font-size: 12px; color: var(--muted); }
/* !important: free cards set display inline on .ctls, which used to keep a folded card open */
.card.folded .ctls { display: none !important; }
.card.folded .card-head { margin-bottom: 0; }
/* v24: "Disable collapsed" (default): the title is plain text, no caret */
.titlebtn.nocollapse { cursor: default; }
.titlebtn.nocollapse .caret { display: none; }

/* ---------- Toolbar ---------- */
.editbar { display: flex; gap: 8px; flex-wrap: wrap; align-items: center; }
#editnote { font-size: 12px; color: var(--muted); }

/* ---------- Control grid and rows ---------- */
.ctls { display: grid; grid-template-columns: minmax(0, 1fr); column-gap: 20px; }
.ctls[data-cols="2"] { grid-template-columns: repeat(2, minmax(0, 1fr)); }
.ctls[data-cols="3"] { grid-template-columns: repeat(3, minmax(0, 1fr)); }
.ctls[data-cols="4"] { grid-template-columns: repeat(4, minmax(0, 1fr)); }
.full-note { grid-column: 1 / -1; margin: 0; }

/* A row is stacked (label above widget) unless it has the whole width */
.row { display: grid; grid-template-columns: minmax(0, 1fr); gap: 6px 12px; align-items: center; padding: 8px 0; border-top: 1px solid var(--line); }
.ctls[data-cols="1"] .row, .ctls .row.full { grid-template-columns: minmax(120px, 30%) minmax(0, 1fr); }
.row.full { grid-column: 1 / -1; }
/* Hide frame: remove the divider line above the module */
.row[data-noframe] { border-top-color: transparent; }
.name { min-width: 0; font-size: 15px; }
.note { display: block; margin-top: 2px; font-size: 11px; color: var(--muted); }
.holder { min-width: 0; }
.input { display: flex; gap: 8px; align-items: center; flex-wrap: wrap; min-width: 0; }
.holder.preview { opacity: .9; }

/* ---------- Inputs ---------- */
input[type=text], input[type=password], input[type=number], select {
  flex: 1; min-width: 0; max-width: 100%; padding: 8px; border: 1px solid var(--field-border); border-radius: 5px;
  font: inherit; color: inherit; background: var(--field-bg);
}
input[type=text], input[type=password], input[type=number] { width: 100%; }
.holder input[type=text], .holder input[type=number] { width: auto; }
input[readonly] { background: var(--ro-bg); border-color: var(--ro-border); }
input[type=range] { flex: 1; min-width: 120px; max-width: 100%; }

/* Vertical slider: a horizontal range rotated by -90deg inside a fixed box */
.input.vert { flex-direction: column; align-items: flex-start; gap: 4px; }
.vslider { position: relative; flex: none; width: 44px; height: var(--len, 160px); }
.vslider input[type=range] {
  position: absolute; left: 50%; top: 50%; flex: none;
  width: var(--len, 160px); min-width: 0; max-width: none; height: 24px;
  margin: -12px 0 0 calc(var(--len, 160px) / -2);
  transform: rotate(-90deg);
}

/* List Box (select with a visible size) */
select.listbox { padding: 4px; }
output { min-width: 70px; max-width: 100%; font-variant-numeric: tabular-nums; }
.readout { min-width: 0; font-variant-numeric: tabular-nums; }
.readout[data-size="large"] { font-size: 22px; font-weight: 600; }
.readout[data-size="xlarge"] { font-size: 36px; font-weight: 700; line-height: 1.1; }

/* ---------- Buttons ---------- */
button { padding: 8px 14px; border: 0; border-radius: 6px; background: var(--accent); color: #fff; cursor: pointer; }
button.secondary { background: var(--secondary); }
button.small { padding: 4px 10px; font-size: 12px; }
button:disabled, input:disabled, select:disabled { opacity: .45; cursor: default; }

/* Toggle / momentary / trigger / state trigger buttons (colors come from the script) */
.tbtn { display: inline-flex; flex: none; align-items: center; justify-content: center; gap: 8px; min-width: 64px; }
.tbtn[data-ipos="top"] { flex-direction: column; gap: 2px; }
.tbtn.held, .tbtn:active:not(:disabled) { filter: brightness(.75); }
/* Icon font glyph; ligature fonts (e.g. Material Icons) need liga on */
.ico { font-family: "QSysIcons", sans-serif; font-size: 1.25em; font-style: normal; font-weight: normal; line-height: 1; font-feature-settings: "liga"; letter-spacing: normal; text-transform: none; white-space: nowrap; }

/* Slide switch */
.switch { display: inline-flex; align-items: center; gap: 10px; padding: 4px 2px; background: transparent; color: inherit; }
.switch .track { position: relative; flex: none; width: 46px; height: 26px; border-radius: 13px; background: var(--secondary); transition: background .15s; }
.switch .knob { position: absolute; top: 3px; left: 3px; width: 20px; height: 20px; border-radius: 50%; background: #fff; box-shadow: 0 1px 3px #0005; transition: transform .15s; }
.switch[aria-checked=true] .knob { transform: translateX(var(--sw-dx, 20px)); }
.swlabel { min-width: 2.5em; font-size: 14px; text-align: left; }
@media (prefers-reduced-motion: reduce) { .switch .track, .switch .knob { transition: none; } }

/* ---------- Kebab menu (log) ---------- */
.menu { position: relative; }
button.icon { padding: 2px 10px; font-size: 20px; line-height: 1.2; background: transparent; color: var(--fg); }
button.icon:hover, button.icon[aria-expanded=true] { background: var(--hover); }
.menu-list { position: absolute; right: 0; top: calc(100% + 4px); z-index: 10; min-width: 150px; padding: 4px; border: 1px solid var(--ro-border); border-radius: 8px; background: var(--card); box-shadow: 0 6px 18px var(--pop-shadow); }
.menu-list button { display: block; width: 100%; padding: 8px 12px; text-align: left; background: transparent; color: inherit; border-radius: 5px; }
.menu-list button:hover { background: var(--soft); }

/* ---------- Status pill / LED ---------- */
.status { display: inline-flex; align-items: center; gap: 8px; padding: 4px 12px; border-radius: 999px; background: var(--soft); font-size: 14px; }
.dot { flex: none; width: 12px; height: 12px; border-radius: 50%; background: #8a97a0; }
.status[data-level="0"] { background: #1f9d5530; }  .status[data-level="0"] .dot { background: #1f9d55; }
.status[data-level="1"] { background: #d99a0033; }  .status[data-level="1"] .dot { background: #d99a00; }
.status[data-level="2"] { background: #c93a2b30; }  .status[data-level="2"] .dot { background: #c93a2b; }
.status[data-level="3"] .dot { background: #8a97a0; }
.status[data-level="4"] .dot { background: #5f6e78; }
.status[data-level="5"] { background: #2866a730; }  .status[data-level="5"] .dot { background: #2866a7; }

/* ---------- Meter bar ---------- */
.meter { position: relative; flex: 1; min-width: 120px; height: 14px; border-radius: 7px; background: var(--track); overflow: hidden; }
.meter .fill { width: 0; height: 100%; background: #1f9d55; transition: width .08s linear; }
.meter .tick { position: absolute; top: 0; bottom: 0; width: 2px; margin-left: -1px; background: #0000005c; }
@media (prefers-reduced-motion: reduce) { .meter .fill { transition: none; } }

/* ---------- Edit mode ---------- */
.hide { display: flex; align-items: center; gap: 4px; font-size: 12px; color: var(--muted); white-space: nowrap; }
.row.is-hidden { opacity: .45; }
.card.is-hidden > :not(.card-head), .card.is-hidden h2 { opacity: .45; }

.etools { grid-column: 1 / -1; display: flex; align-items: center; flex-wrap: wrap; gap: 6px; padding: 4px 8px; border-radius: 6px; background: var(--soft); }
.kindtag { margin-left: auto; font-size: 11px; color: var(--muted); }

.settings { grid-column: 1 / -1; padding: 12px; border: 1px dashed var(--field-border); border-radius: 8px; background: var(--soft); }
.card > .settings { margin-bottom: 12px; }
.fields { display: grid; grid-template-columns: repeat(auto-fill, minmax(210px, 1fr)); gap: 10px 14px; align-items: start; }
.fields h3 { grid-column: 1 / -1; margin: 8px 0 0; font-size: 11px; letter-spacing: .05em; text-transform: uppercase; color: var(--muted); }
.field { display: flex; flex-direction: column; gap: 3px; min-width: 0; font-size: 12px; color: var(--muted); }
.field input[type=text], .field input[type=number], .field select { flex: none; width: 100%; }
.field.chk { flex-direction: row; align-items: center; gap: 6px; }
.colorrow { display: flex; align-items: center; gap: 8px; }
input[type=color] { width: 44px; height: 30px; padding: 0; border: 1px solid var(--field-border); border-radius: 5px; background: none; cursor: pointer; }
.colorfield.isdefault input[type=color] { opacity: .55; }
.colorfield.isdefault button { opacity: .45; }
#pagepanel h2 { margin-bottom: 10px; }

/* ---------- Log ---------- */
pre { margin: 0; white-space: pre-wrap; overflow-wrap: anywhere; font-size: 12px; max-height: 240px; overflow: auto; }

/* ---------- Text size overrides (the script adds .sized only when a size is set) ---------- */
.holder.sized button, .holder.sized input, .holder.sized select, .holder.sized output,
.holder.sized .status, .holder.sized .swlabel { font-size: inherit; }

/* ---------- Drag and drop (Edit mode) ---------- */
.grip { padding: 0 6px; font-size: 15px; line-height: 1; color: var(--muted); cursor: grab; user-select: none; }
.grip:active { cursor: grabbing; }
.row.dragging, .card.dragging { opacity: .4; }
/* Drop marks: a bar before / after the target (horizontal axis in multi-column grids) */
.row[data-drop="before"][data-axis="y"] { box-shadow: 0 -3px 0 0 var(--accent); }
.row[data-drop="after"][data-axis="y"]  { box-shadow: 0 3px 0 0 var(--accent); }
.row[data-drop="before"][data-axis="x"] { box-shadow: -4px 0 0 0 var(--accent); }
.row[data-drop="after"][data-axis="x"]  { box-shadow: 4px 0 0 0 var(--accent); }
.card[data-drop="before"] { box-shadow: 0 -4px 0 0 var(--accent); }
.card[data-drop="after"]  { box-shadow: 0 4px 0 0 var(--accent); }

/* ---------- v19: edit bar, card edit state, small menus ---------- */
.editbar.on { position: sticky; top: 0; z-index: 20; padding: 8px 0; background: var(--bg); }
.head-left { display: flex; align-items: center; gap: 8px; min-width: 0; }
.card.editing { outline: 2px solid var(--accent); }
.etools button.icon, .head-tools button.icon, .editbar button.icon { font-size: 18px; padding: 0 8px; }
.card-head > button.icon { font-size: 16px; opacity: .55; }
.card-head > button.icon:hover { opacity: 1; }

@media (max-width: 900px) {
  .ctls[data-cols="3"], .ctls[data-cols="4"] { grid-template-columns: repeat(2, minmax(0, 1fr)); }
}
@media (max-width: 640px) {
  main { padding: 0 12px; }
  .ctls[data-cols] { grid-template-columns: minmax(0, 1fr); }
  :where(:root:not([data-mlayout])) .ctls[data-cols="1"] .row, :where(:root:not([data-mlayout])) .ctls .row.full { grid-template-columns: minmax(0, 1fr); }
}

/* ---------- layout fixes (nothing may be wider than its grid cell) ---------- */
#components > .card, .ctls > .row, .row > *, .settings, .etools { min-width: 0; }
/* Fader and horizontal meter share the same base width (--ctl-w) so they line up */
:root { --ctl-w: 129px; }
input[type=range] { flex: 1 1 var(--ctl-w); width: var(--ctl-w); min-width: 0; }
.meter { flex: 1 1 var(--ctl-w); width: var(--ctl-w); min-width: 0; }
.tbtn { max-width: 100%; }
output { min-width: 0; }
.fields { grid-template-columns: repeat(auto-fill, minmax(min(210px, 100%), 1fr)); }
.etools, .settings, .head-tools { text-align: left; }
#components > .empty { grid-column: 1 / -1; }

/* ---------- page columns and alignment ---------- */
#components { align-items: start; }
.row { align-items: var(--tv, center); align-content: var(--tv, normal); }
.name, .readout, output, .card-head h2 { text-align: var(--th, start); }
.input { justify-content: var(--thf, flex-start); }
.head-left { flex: 1 1 auto; justify-content: var(--thf, flex-start); }
.card[data-drop="before"][data-axis="y"] { box-shadow: 0 -4px 0 0 var(--accent); }
.card[data-drop="after"][data-axis="y"]  { box-shadow: 0 4px 0 0 var(--accent); }
.card[data-drop="before"][data-axis="x"] { box-shadow: -5px 0 0 0 var(--accent); }
.card[data-drop="after"][data-axis="x"]  { box-shadow: 5px 0 0 0 var(--accent); }

/* ---------- label position, hidden label, vertical meter, button text align ---------- */
/* Fixed order of the row parts so the label can move below / right of the control */
.row > .etools { order: 0; }
.row > .name { order: 1; }
.row > .holder { order: 2; }
.row > .settings { order: 3; }
.row[data-lp="bottom"] > .name, .row[data-lp="right"] > .name { order: 2; }
.row[data-lp="bottom"] > .holder, .row[data-lp="right"] > .holder { order: 1; }

/* Explicit label position: stacked (top / bottom) or side by side (left / right) */
.ctls .row[data-lp="top"], .ctls .row[data-lp="bottom"] { grid-template-columns: minmax(0, 1fr); }
.ctls .row[data-lp="left"]  { grid-template-columns: minmax(80px, 30%) minmax(0, 1fr); }
.ctls .row[data-lp="right"] { grid-template-columns: minmax(0, 1fr) minmax(80px, 30%); }

/* Hidden label (dimmed instead in Edit) */
.ctls .row[data-nolabel] { grid-template-columns: minmax(0, 1fr); }
.row[data-nolabel] > .name { display: none; }
.name.dimmed { opacity: .45; }

/* Vertical meter */
.input.vert .meter.vmeter { flex: none; width: 14px; height: var(--len, 160px); min-width: 0; }
.meter.vmeter .fill { position: absolute; left: 0; right: 0; bottom: 0; width: 100%; height: 0; transition: height .08s linear; }
.meter.vmeter .tick { top: auto; left: 0; right: 0; width: auto; height: 2px; margin: 0 0 -1px; }
@media (prefers-reduced-motion: reduce) { .meter.vmeter .fill { transition: none; } }

/* Button face text follows the text align settings (visible when the button has a fixed size) */
.tbtn { justify-content: var(--thf, center); align-items: var(--tv, center); }
.tbtn[data-ipos="top"] { justify-content: var(--tv, center); align-items: var(--thf, center); }

/* Widget alignment inside each control row */
.holder { display: flex; width: 100%; }
.holder[data-wa="left"] { justify-content: flex-start; }
.holder[data-wa="center"] { justify-content: center; }
.holder[data-wa="right"] { justify-content: flex-end; }
.holder:not([data-wa]) { justify-content: flex-start; }

/* ---------- graph views (Parametric EQ / Graphic EQ / RTA) ---------- */
.gview { display: block; width: 100%; margin: 4px 0 10px; border-radius: 8px; background: var(--soft); }
.card.folded .gview { display: none; }


/* ---------- v21 editor: the Editor replaces Quick Edit ---------- */
#edit { display: none !important; }
#qbopen { font-weight: 600; }
@media (max-width: 640px) {
  :where(:root:not([data-mlayout])) #components.free-layout { display: block !important; min-height: 0 !important; }
  :where(:root:not([data-mlayout])) #components.free-layout > .card { position: static !important; width: auto !important; height: auto !important; margin-bottom: 12px; }
}

.free-text{z-index:2;padding:8px;border:1px solid var(--line,var(--border,#9aa));border-radius:6px;background:var(--card-bg,rgba(120,140,160,.12));white-space:pre-wrap;overflow-wrap:anywhere;pointer-events:none}

@media(max-width:640px){
  :where(:root:not([data-mlayout])) #components.free-layout > .card.custom-card .ctls{position:static!important;display:grid!important;grid-template-columns:minmax(0,1fr)!important}
  :where(:root:not([data-mlayout])) #components.free-layout > .card.custom-card .ctls > .row{position:static!important;width:auto!important;min-height:0!important}
  :where(:root:not([data-mlayout])) #components.free-layout > .card.custom-card .free-text{position:static!important;width:auto!important;min-height:0!important;margin:6px 0}
  /* a folded card must stay folded on a phone too */
  #components.free-layout > .card.custom-card.folded .ctls{display:none!important}
}


/* ---------- v24: slider = filled track + round colored thumb ---------- */
input[type=range].fader { -webkit-appearance: none; appearance: none; background: transparent; height: 24px; }
input[type=range].fader::-webkit-slider-runnable-track {
  height: 9px; border-radius: 8px; border: 1px solid var(--field-border);
  background: linear-gradient(to right, var(--fc, var(--accent)) var(--p, 0%), var(--track) var(--p, 0%));
}
input[type=range].fader::-webkit-slider-thumb {
  -webkit-appearance: none; box-sizing: border-box; width: 20px; height: 20px; margin-top: -6px; border-radius: 50%;
  background: var(--fc, var(--accent)); border: 2px solid #fff; box-shadow: 0 1px 5px #0009;
}
input[type=range].fader::-moz-range-track { height: 9px; border-radius: 8px; border: 1px solid var(--field-border); background: var(--track); }
input[type=range].fader::-moz-range-progress { height: 9px; border-radius: 8px; background: var(--fc, var(--accent)); }
input[type=range].fader::-moz-range-thumb {
  box-sizing: border-box; width: 20px; height: 20px; border-radius: 50%;
  background: var(--fc, var(--accent)); border: 2px solid #fff; box-shadow: 0 1px 5px #0009;
}

/* Rotary gain control */
.knob-input { flex-wrap: wrap; align-items: center; justify-content: center; gap: 8px; }
.gain-knob {
  --knob-angle: 0deg;
  --knob-fill: 0deg;   /* arc length in degrees (0..270) */
  position: relative; flex: none; width: var(--knob-size, 64px); height: var(--knob-size, 64px); border-radius: 50%;
  background: conic-gradient(from 225deg, var(--knob-color, var(--accent)) 0deg var(--knob-fill), var(--track) var(--knob-fill) 270deg, transparent 270deg);
  cursor: ns-resize; touch-action: none; outline-offset: 3px;
}
.gain-knob:before {
  content: ""; position: absolute; inset: calc(var(--knob-size, 64px) * .12); border-radius: 50%;
  background: var(--card); box-shadow: inset 0 0 0 1px var(--field-border), 0 2px 5px var(--shadow);
}
.gain-knob-pointer {
  position: absolute; z-index: 1; left: 50%; top: calc(var(--knob-size, 64px) * .14); width: 3px; height: calc(var(--knob-size, 64px) * .24);
  border-radius: 3px; background: var(--fg); transform-origin: 50% calc(var(--knob-size, 64px) * .36);   /* = knob centre */
  transform: translateX(-50%) rotate(var(--knob-angle));
}
.gain-knob-value { min-width: 0; text-align: center; }

/* ---------- v24: free canvas always uses the whole window; JS scales it to fit ---------- */
:root[data-free] .wrap, :root[data-free] main { max-width: none; }

/* ---------- v25: free-card module whose widget fills its frame (resized by dragging in the editor) ---------- */
.row.fill { grid-template-rows: minmax(0, 1fr); }
.row.fill[data-lp="top"] { grid-template-rows: auto minmax(0, 1fr); }
.row.fill[data-lp="bottom"] { grid-template-rows: minmax(0, 1fr) auto; }
.row.fill > .holder { height: 100%; }
.row.fill .holder > .input { width: 100%; height: 100%; flex-wrap: nowrap; }
.row.fill .tbtn { flex: 1; height: 100%; max-width: none; }
.row.fill .meter:not(.vmeter) { height: 100%; }
.row.fill input[type=text], .row.fill input[type=number], .row.fill select:not(.listbox) { height: 100%; }

/* Freeform cards: coordinate origin matches the editor's padded canvas. */
#components.free-layout > .card.custom-card .ctls { position:relative; display:block; box-sizing:border-box; padding:8px; flex:1 1 auto; min-height:0; overflow:auto; }
#components.free-layout > .card.custom-card .free-layer { position:relative; width:100%; height:100%; min-height:100%; }
#components.free-layout > .card.custom-card .ctls > .row { box-sizing:border-box; min-height:0; }
.free-image { position:absolute; display:block; max-width:none; border:1px solid var(--field-border); border-radius:4px; pointer-events:none; }
@media(max-width:640px){
  #components.free-layout > .card.custom-card .ctls { position:relative!important; display:block!important; grid-template-columns:none!important; overflow:auto!important; }
  #components.free-layout > .card.custom-card .free-layer { position:relative!important; width:100%!important; height:100%!important; min-height:100%!important; }
  #components.free-layout > .card.custom-card .ctls > .row { position:absolute!important; min-height:0!important; }
  #components.free-layout > .card.custom-card .free-text,
  #components.free-layout > .card.custom-card .free-image { position:absolute!important; }
}

/* ---------- v28: free layout matches the editor canvas ---------- */
/* Canvas origin matches the editor (no outer margin / padding) */
:root[data-free] main { margin-top: 0; margin-bottom: 0; padding-left: 0; padding-right: 0; gap: 0; }
:root[data-free] #logcard { margin: 16px 20px; }
/* Button face: explicit font so the editor preview can use the same metrics */
.tbtn { font-family: inherit; font-size: 14px; line-height: normal; }

/* ---------- v29: ON/OFF text inside the slide switch, value text on the rotary knob ---------- */
.switch.inside .track { width: 60px; }
.switch.inside[aria-checked=true] .knob { transform: translateX(var(--sw-dx, 34px)); }
.switch .intext { position: absolute; top: 0; bottom: 0; display: flex; align-items: center; font-size: 11px; font-weight: 700; line-height: 1; color: #fff; pointer-events: none; }
.switch.inside[aria-checked=true] .intext { left: 8px; }
.switch.inside[aria-checked=false] .intext { right: 8px; }

.gain-knob-value.on-dial {
  position: absolute; z-index: 2; left: 50%; min-width: 0; margin: 0; white-space: nowrap; line-height: 1; text-align: center; pointer-events: none;
  font-size: clamp(9px, calc(var(--knob-size, 64px) * .18), 20px); transform: translateX(-50%);
}
.gain-knob-value.pos-center { top: 50%; transform: translate(-50%, -50%); }
.gain-knob-value.pos-top { top: calc(var(--knob-size, 64px) * .2); }
.gain-knob-value.pos-bottom { bottom: calc(var(--knob-size, 64px) * .08); }

/* ---------- v30: the control text size only changes the text inside the slide switch ---------- */
.holder.sized .switch .intext { font-size: inherit; }

/* Bold / italic of the widget text */
.holder.fstyled button, .holder.fstyled input, .holder.fstyled select, .holder.fstyled output,
.holder.fstyled .status, .holder.fstyled .swlabel { font-weight: inherit; font-style: inherit; }
input[readonly] { cursor: default; }

/* Typed value of a knob / fader */
.val-edit { flex: none; width: 96px !important; text-align: center; }

/* ---------- v31: mobile layout and fit whole screen ---------- */
/* Fit whole screen: the canvas is scaled to the window, so the page itself must not scroll */
:root[data-fit], :root[data-fit] body { overflow: hidden; }
/* Independent canvas widgets: custom containers are transparent and titleless by default. */
#components.free-layout > .card.custom-card { background: transparent !important; border: 0 !important; box-shadow: none !important; outline: 0; padding: 0 !important; overflow: visible; }
#components.free-layout > .card.custom-card > .card-head { display: none !important; }
#components.free-layout > .card.custom-card > .ctls { padding: 0 !important; overflow: visible !important; }
.free-video { display: block; max-width: none; background: #000; border: 1px solid var(--field-border); border-radius: 4px; }


/* ---------- v32: frameless free canvas and persistent Builder entry ---------- */
#components.free-layout > .card {
  border: 0 !important;
  outline: 0 !important;
  background: transparent !important;
  box-shadow: none !important;
  border-radius: 0 !important;
  padding: 0 !important;
  overflow: visible !important;
}
#components.free-layout > .card:not(.custom-card) > .card-head {
  padding: 0 !important;
  margin: 0 0 6px !important;
  border: 0 !important;
  background: transparent !important;
  box-shadow: none !important;
}
#components.free-layout > .card:not(.custom-card) > .ctls { padding: 0 !important; }
#components.free-layout > .card > .ctls > .row:first-child { border-top-color: transparent; }
#components.free-layout > .card.custom-card > .ctls { padding: 0 !important; }
.free-video { border: 0 !important; border-radius: 0 !important; }
.free-video.media-error { outline: 2px dashed #c93a2b; outline-offset: -2px; }   /* connection failed; the reason is in the tooltip */
#qbopen.qb-fab {
  position: fixed;
  right: 20%;
  bottom: 20%;
  transform: translateX(50%);
  z-index: 990;
  display: flex;
  align-items: center;
  justify-content: center;
  width: 52px;
  height: 52px;
  padding: 0;
  border: 1px solid var(--field-border);
  border-radius: 50%;
  background: var(--accent);
  color: #fff;
  box-shadow: 0 4px 16px var(--pop-shadow);
  font-size: 24px;
  line-height: 1;
  cursor: pointer;
}
/* Keep the button still on hover: the base rule centers it with translateX(50%), so any other transform makes it jump */
#qbopen.qb-fab:hover, #qbopen.qb-fab:active { filter: brightness(1.08); transform: translateX(50%); }
#qbopen.qb-fab:focus-visible { outline: 3px solid var(--fg); outline-offset: 3px; }


/* ---------- v33: canvas widgets never block the controls underneath (operating page only) ---------- */
#components.free-layout > .card.custom-card:not(.qb-tile) { pointer-events: none; }
#components.free-layout > .card.custom-card:not(.qb-tile) .row,
#components.free-layout > .card.custom-card:not(.qb-tile) canvas.gview,
#components.free-layout > .card.custom-card:not(.qb-tile) video { pointer-events: auto; }

/* ---------- v33b: status pill / LED text never wraps letter by letter ---------- */
.status { max-width: 100%; min-width: 0; }
.status-text { min-width: 0; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }

/* Page / View / Overlay navigation generated from the Builder structure */
#structure-nav { display:flex; flex-wrap:wrap; align-items:center; gap:8px; margin:0 0 14px; padding:8px 10px; border:1px solid var(--line); border-radius:10px; background:var(--card); }
#structure-nav[hidden] { display:none !important; }
.structure-nav-group { display:flex; flex-wrap:wrap; align-items:center; gap:5px; }
.structure-nav-label { margin:0 3px 0 5px; color:var(--muted); font-size:10px; font-weight:700; letter-spacing:.08em; }
.structure-nav-button { border:1px solid var(--line); border-radius:7px; padding:6px 11px; background:var(--soft); color:var(--fg); font:inherit; cursor:pointer; }
.structure-nav-button:hover { border-color:var(--accent); }
.structure-nav-button.active { color:#fff; background:var(--accent); border-color:var(--accent); }

/* ---------- line and Page / View / Overlay switcher elements ---------- */
/* !important: the Builder has its own generic button rules; the switcher must look the same in both */
.free-image.is-svg { border:0; border-radius:0; }
.free-fx { box-sizing:border-box; overflow:hidden; }
.fx-nav { display:flex; gap:6px; align-items:flex-start; justify-content:flex-start; width:100%; height:100%; }
.fx-nav-h { flex-direction:row; }
.fx-nav-v { flex-direction:column; }
.fx-nav .fx-nav-btn { box-sizing:border-box!important; flex:0 0 auto!important; width:auto!important; min-width:max-content!important; min-height:32px!important; height:auto!important; margin:0!important; padding:6px 12px!important;
  display:inline-flex!important; align-items:center; justify-content:center; gap:7px; border:1px solid var(--line)!important; border-radius:8px!important;
  background:var(--soft)!important; color:var(--fg)!important; font-family:inherit!important; font-size:var(--fx-size,16px)!important; font-weight:500!important;
  line-height:1.2!important; cursor:pointer; overflow:visible; white-space:nowrap; }
.fx-nav .fx-nav-btn:hover { border-color:var(--fx-active,var(--accent))!important; }
.fx-nav .fx-nav-btn.active { color:#fff!important; background:var(--fx-active,var(--accent))!important; border-color:var(--fx-active,var(--accent))!important; }
.fx-nav-txt { min-width:0; overflow:visible; text-overflow:clip; }
.fx-nav-v .fx-nav-btn { align-self:flex-start; }
.fx-nav-ico { flex:none; }
/* Tree object labels: readable names first, object type below */
.qb-tree-object-row{align-items:center;min-height:38px;padding-top:4px;padding-bottom:4px;gap:6px}
.qb-tree-object-meta{display:flex;flex:1 1 auto;min-width:0;flex-direction:column;align-items:flex-start;justify-content:center;gap:1px;line-height:1.15}
.qb-tree-object-meta .nm{display:block;max-width:100%;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;line-height:1.25}
.qb-tree-object-type{display:block;max-width:100%;font-size:9px;line-height:1.1;letter-spacing:.45px;text-transform:uppercase;color:var(--muted);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.qb-tree-object-row .qb-lt{align-self:flex-start;padding-top:3px}
.qb-tree-object-row.selected,.qb-tree-object.selected{background:color-mix(in srgb,var(--accent) 18%,var(--qb-soft));border-color:var(--accent)}
.qb-tree-object-row[draggable=true]{cursor:grab}.qb-tree-object-row.dragging{opacity:.45}
.qb-tree-object-row[data-drop=before]{box-shadow:inset 0 2px 0 var(--accent)}.qb-tree-object-row[data-drop=after]{box-shadow:inset 0 -2px 0 var(--accent)}


/* Modern template: dark slate surfaces, cyan accents and clean control faces */
#components[data-skin="modern"] {
  color: #e8edf5;
  background: #1b2230;
}
#components[data-skin="modern"] .card {
  background: #252e3f;
  color: #e8edf5;
  border: 1px solid #344258;
  border-radius: 14px;
  box-shadow: 0 8px 24px #0b142244;
}
#components[data-skin="modern"] .row { border-top-color: #344258; }
#components[data-skin="modern"] .name,
#components[data-skin="modern"] .readout,
#components[data-skin="modern"] .status { color: #e8edf5; }
#components[data-skin="modern"] .tbtn {
  min-height: 42px;
  padding: 9px 16px;
  border: 1px solid #40516a;
  border-radius: 10px;
  background: #2f3a4e;
  box-shadow: 0 3px 9px #0003, inset 0 1px 0 #ffffff12;
  font-weight: 600;
}
#components[data-skin="modern"] .tbtn[aria-pressed="true"],
#components[data-skin="modern"] .tbtn.held { background: #4fb3e8; color: #1b2230; }
#components[data-skin="modern"] .switch .track,
#components[data-skin="modern"] .meter { background: #2f3a4e; }
#components[data-skin="modern"] .switch[aria-checked="true"] .track { background: #3dd68c; }
#components[data-skin="modern"] input[type="range"] { accent-color: #4fb3e8; }
#components[data-skin="modern"] input:not([type="range"]),
#components[data-skin="modern"] select {
  background: #1b2230;
  color: #e8edf5;
  border-color: #40516a;
  border-radius: 8px;
}
#components[data-skin="modern"] .meter .fill { background: linear-gradient(90deg,#3dd68c 0%,#f5c542 72%,#e5484d 100%); }
#components[data-skin="modern"] .status { background: #2f3a4e; border: 1px solid #40516a; }
#components[data-skin="modern"] .dot { box-shadow: 0 0 0 4px #4fb3e822; }

/* Page and layer switcher */
#structure-nav[data-layout="horizontal"] { flex-direction: row; }
#structure-nav[data-layout="vertical"] { flex-direction: column; align-items: stretch; }
#structure-nav[data-layout="vertical"] .structure-nav-group { display: flex; flex-direction: column; align-items: stretch; }
#structure-nav[data-layout="vertical"] .structure-nav-label { margin: 3px 0; }
.structure-nav-group { gap: 7px; }
.structure-nav-button {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: 8px;
  min-height: 42px;
  min-width: 104px;
  padding: 9px 16px;
  border-radius: 10px;
  font-weight: 600;
  line-height: 1.15;
}
.structure-nav-icon { display: inline-flex; align-items: center; justify-content: center; font-size: 1.25em; line-height: 1; }
.structure-nav-text { min-width: 0; }
#structure-nav[data-layout="vertical"] .structure-nav-button { width: 100%; justify-content: flex-start; }
@media (max-width: 640px) {
  .structure-nav-button { min-height: 44px; min-width: 90px; padding: 10px 13px; }
}

/* Structure tree editing and reordering */
.qb-tree-page[draggable=true],.qb-tree-layer[draggable=true]{cursor:grab}
.qb-tree-page.dragging,.qb-tree-layer.dragging{opacity:.45}
.qb-tree-page[data-drop=before],.qb-tree-layer[data-drop=before]{box-shadow:inset 0 2px 0 var(--accent)}
.qb-tree-page[data-drop=after],.qb-tree-layer[data-drop=after]{box-shadow:inset 0 -2px 0 var(--accent)}
.qb-tree-edit{min-width:0;width:100%;max-width:220px;font:inherit;color:var(--fg);background:var(--panel);border:1px solid var(--accent);border-radius:4px;padding:2px 5px}


/* ---------- Enhanced switchers: true wrapping + tactile feedback ---------- */
.fx-nav { flex-wrap: wrap; align-content: flex-start; min-width: 0; max-width: 100%; }
.fx-nav-h { flex-flow: row wrap; }
.fx-nav .fx-nav-btn { transition: transform .14s ease, box-shadow .18s ease, background-color .18s ease, border-color .18s ease; }
.fx-nav .fx-nav-btn:active { transform: scale(.96); }
.fx-nav .fx-nav-btn.active { box-shadow: 0 2px 7px color-mix(in srgb, var(--fx-active, var(--accent)) 25%, transparent); }
.fx-nav .fx-nav-btn:focus-visible, .structure-nav-button:focus-visible { outline: 2px solid var(--accent); outline-offset: 2px; }
.structure-nav { flex-wrap: wrap; }
.structure-nav-group { flex-wrap: wrap; min-width: 0; }
.structure-nav-button { transition: transform .14s ease, box-shadow .18s ease, background-color .18s ease, border-color .18s ease; }
.structure-nav-button:active { transform: scale(.97); }
.structure-nav-button.active { box-shadow: 0 3px 10px color-mix(in srgb, var(--accent) 23%, transparent); }
@keyframes qsys-nav-pop { 0% { transform: scale(.96); } 65% { transform: scale(1.025); } 100% { transform: scale(1); } }
.structure-nav-button.active, .fx-nav .fx-nav-btn.active { animation: qsys-nav-pop .18s ease-out; }
.tbtn { position: relative; overflow: hidden; }
.tbtn .txt { position: relative; z-index: 1; }
.btn-state-image { position:absolute; inset:0; display:block; width:100%; height:100%; max-width:none; max-height:none; box-sizing:border-box; padding:2px; object-fit:contain; pointer-events:none; z-index:0; }
@media (prefers-reduced-motion: reduce) {
  .fx-nav .fx-nav-btn, .structure-nav-button { transition: none; }
  .structure-nav-button.active, .fx-nav .fx-nav-btn.active { animation: none; }
}

/* ---------- Skin: Figma / X / Apple / Windows Fluent ---------- */
#components[data-skin="figma"] { color:#2d2b3a; background:#f6f5fb!important; }
#components[data-skin="figma"] .card { background:#fff; color:#2d2b3a; border:1px solid #e4e0f2; border-radius:12px; box-shadow:0 5px 18px #3f2e7a12; }
#components[data-skin="figma"] .row { border-top-color:#ece8f7; }
#components[data-skin="figma"] .tbtn { border-radius:9px; box-shadow:0 2px 5px #3f2e7a14; }
#components[data-skin="figma"] .switch .track, #components[data-skin="figma"] .meter { background:#e9e5f5; }
#components[data-skin="figma"] input:not([type="range"]), #components[data-skin="figma"] select { background:#fbfaff; border-color:#dcd6f7; border-radius:8px; }
#components[data-skin="figma"] .structure-nav-button { border-radius:9px; }
#components[data-skin="figma"] .structure-nav-button.active { background:#7c5cff; border-color:#7c5cff; }
#components[data-skin="figma"] .fx-nav .fx-nav-btn.active { background:#7c5cff!important; border-color:#7c5cff!important; }

#components[data-skin="x"] { color:#e7e9ea; background:#000!important; }
#components[data-skin="x"] .card { background:#16181c; color:#e7e9ea; border:1px solid #2f3336; border-radius:16px; box-shadow:none; }
#components[data-skin="x"] .row { border-top-color:#2f3336; }
#components[data-skin="x"] .name, #components[data-skin="x"] .readout, #components[data-skin="x"] .status { color:#e7e9ea; }
#components[data-skin="x"] .tbtn { border-radius:999px; box-shadow:none; }
#components[data-skin="x"] .switch .track, #components[data-skin="x"] .meter { background:#2f3336; }
#components[data-skin="x"] input:not([type="range"]), #components[data-skin="x"] select { background:#000; color:#e7e9ea; border-color:#2f3336; border-radius:10px; }
#components[data-skin="x"] .structure-nav-button { background:#16181c; color:#e7e9ea; border-color:#2f3336; border-radius:999px; }
#components[data-skin="x"] .structure-nav-button.active, #components[data-skin="x"] .fx-nav .fx-nav-btn.active { background:#1d9bf0!important; border-color:#1d9bf0!important; color:#fff!important; }

#components[data-skin="apple"] { color:#1d1d1f; background:#f5f5f7!important; }
#components[data-skin="apple"] .card { background:#ffffffd9; color:#1d1d1f; border:1px solid #e0e0e5; border-radius:14px; box-shadow:0 8px 22px #0000000d; backdrop-filter:blur(14px); }
#components[data-skin="apple"] .row { border-top-color:#e4e4e8; }
#components[data-skin="apple"] .tbtn { border-radius:11px; box-shadow:0 1px 2px #0000000a; }
#components[data-skin="apple"] .switch .track, #components[data-skin="apple"] .meter { background:#e3e5e8; }
#components[data-skin="apple"] input:not([type="range"]), #components[data-skin="apple"] select { background:#fbfbfd; border-color:#d2d2d7; border-radius:10px; }
#components[data-skin="apple"] .structure-nav-button { border-radius:10px; }
#components[data-skin="apple"] .structure-nav-button.active, #components[data-skin="apple"] .fx-nav .fx-nav-btn.active { background:#007aff!important; border-color:#007aff!important; }

#components[data-skin="windows"] { color:#1f1f1f; background:#f3f6fa!important; }
#components[data-skin="windows"] .card { background:#f8fbff; color:#1f1f1f; border:1px solid #d7e2ee; border-radius:8px; box-shadow:0 4px 16px #29435e14; }
#components[data-skin="windows"] .row { border-top-color:#d7e2ee; }
#components[data-skin="windows"] .tbtn { border-radius:6px; box-shadow:0 1px 2px #29435e12; }
#components[data-skin="windows"] .switch .track, #components[data-skin="windows"] .meter { background:#e2ebf5; }
#components[data-skin="windows"] input:not([type="range"]), #components[data-skin="windows"] select { background:#fff; border-color:#c8d7e8; border-radius:6px; }
#components[data-skin="windows"] .structure-nav-button { border-radius:6px; }
#components[data-skin="windows"] .structure-nav-button.active, #components[data-skin="windows"] .fx-nav .fx-nav-btn.active { background:#0067c0!important; border-color:#0067c0!important; }

/* ---------- SVG-like modern audio controls ---------- */
#components[data-skin="modern"] input[type="range"].fader { filter: drop-shadow(0 2px 3px #0004); }
#components[data-skin="modern"] input[type="range"].fader::-webkit-slider-runnable-track {
  height:12px; border:1px solid #43536b; border-radius:999px;
  background:linear-gradient(to right, var(--fc,#4fb3e8) var(--p,0%), #293448 var(--p,0%));
  box-shadow:inset 0 2px 4px #0005, inset 0 1px 0 #ffffff12;
}
#components[data-skin="modern"] input[type="range"].fader::-webkit-slider-thumb {
  width:22px;height:22px;margin-top:-6px;border:2px solid #f7fbff;
  background:radial-gradient(circle at 35% 25%,#ffffff 0%,#dce9f4 22%,var(--fc,#4fb3e8) 68%,#24749c 100%);
  box-shadow:0 2px 6px #0008,0 0 0 2px #4fb3e833;
}
#components[data-skin="modern"] input[type="range"].fader::-moz-range-track { height:12px;border:1px solid #43536b;border-radius:999px;background:#293448;box-shadow:inset 0 2px 4px #0005; }
#components[data-skin="modern"] input[type="range"].fader::-moz-range-progress { height:12px;border-radius:999px;background:var(--fc,#4fb3e8); }
#components[data-skin="modern"] input[type="range"].fader::-moz-range-thumb { width:22px;height:22px;border:2px solid #8a96ab;background:var(--fc,#4fb3e8);box-shadow:none; }
#components[data-skin="modern"] .meter { height:17px;border:1px solid #40516a;border-radius:5px;background:linear-gradient(180deg,#192333,#2b384d);box-shadow:inset 0 2px 4px #0007,0 1px 0 #ffffff10; }
#components[data-skin="modern"] .meter .fill { position:relative;border-radius:3px;background:linear-gradient(180deg,#7cf0b7 0%,#3dd68c 36%,#b8df65 70%,#f5c542 87%,#e5484d 100%);box-shadow:0 0 8px #3dd68c44; }
#components[data-skin="modern"] .meter .fill::after { content:"";position:absolute;inset:0;background:repeating-linear-gradient(90deg,transparent 0 9px,#18233366 9px 11px);pointer-events:none; }
#components[data-skin="modern"] .meter.vmeter { width:18px;border-radius:5px; }
#components[data-skin="modern"] .meter.vmeter .fill::after { background:repeating-linear-gradient(0deg,transparent 0 9px,#18233366 9px 11px); }
#components[data-skin="modern"] .gain-knob { filter:drop-shadow(0 5px 7px #0005); }
#components[data-skin="modern"] .gain-knob:before { background:radial-gradient(circle at 30% 22%,#52627b,#202a3a 72%);box-shadow:inset 0 0 0 2px #536581,inset 0 3px 6px #0008,0 2px 5px #0005; }
#components[data-skin="modern"] .gain-knob-pointer { background:#f4fbff;box-shadow:0 0 5px #4fb3e8; }


/* ---------- Enhanced runtime control templates (v2) ---------- */
/* Explicitly disable the platform range appearance. Without this, browsers ignore most
   track/thumb rules and every design template falls back to the same native slider. */
#components[data-skin="classic"] {
  --skin-accent:#2866a7; --skin-track:#d3dae2; --skin-track-edge:#aeb9c6;
  --skin-thumb:#ffffff; --skin-thumb-edge:#ffffff; --skin-thumb-ink:#2866a7;
}
#components[data-skin="modern"] {
  --skin-accent:#4fb3e8; --skin-track:#293448; --skin-track-edge:#43536b;
  --skin-thumb:#4fb3e8; --skin-thumb-edge:#f7fbff; --skin-thumb-ink:#1b2230;
}
#components[data-skin="figma"] {
  --skin-accent:#7c5cff; --skin-track:#e9e5f5; --skin-track-edge:#d4cbee;
  --skin-thumb:#ffffff; --skin-thumb-edge:#7c5cff; --skin-thumb-ink:#4e38b8;
}
#components[data-skin="x"] {
  --skin-accent:#1d9bf0; --skin-track:#2f3336; --skin-track-edge:#45494d;
  --skin-thumb:#16181c; --skin-thumb-edge:#1d9bf0; --skin-thumb-ink:#1d9bf0;
}
#components[data-skin="apple"] {
  --skin-accent:#007aff; --skin-track:#e3e5e8; --skin-track-edge:#d2d2d7;
  --skin-thumb:#ffffff; --skin-thumb-edge:#ffffff; --skin-thumb-ink:#007aff;
}
#components[data-skin="windows"] {
  --skin-accent:#0067c0; --skin-track:#e2ebf5; --skin-track-edge:#c8d7e8;
  --skin-thumb:#ffffff; --skin-thumb-edge:#ffffff; --skin-thumb-ink:#0067c0;
}
#components[data-skin] input[type="range"].fader {
  -webkit-appearance:none !important; appearance:none !important;
  display:block; width:var(--len,100%); height:28px; min-height:28px; padding:0; margin:0;
  border:0; border-radius:0; background:transparent; cursor:pointer;
  touch-action:pan-y; outline:none;
}
#components[data-skin] input[type="range"].fader::-webkit-slider-runnable-track {
  height:10px; border:1px solid var(--skin-track-edge); border-radius:999px;
  background:linear-gradient(to right,var(--fc,var(--skin-accent)) var(--p,0%),var(--skin-track) var(--p,0%));
  box-shadow:inset 0 1px 3px #0002,0 1px 0 #ffffff45;
}
#components[data-skin] input[type="range"].fader::-webkit-slider-thumb {
  -webkit-appearance:none; width:20px; height:20px; margin-top:-6px;
  border:2px solid #8a96ab; border-radius:50%;
  background:var(--fc,var(--skin-accent));
  box-shadow:none;
}
#components[data-skin] input[type="range"].fader::-moz-range-track {
  height:10px; border:1px solid var(--skin-track-edge); border-radius:999px;
  background:var(--skin-track); box-shadow:inset 0 1px 3px #0002;
}
#components[data-skin] input[type="range"].fader::-moz-range-progress {
  height:10px; border:0; border-radius:999px; background:var(--fc,var(--skin-accent));
}
#components[data-skin] input[type="range"].fader::-moz-range-thumb {
  width:16px; height:16px; border:2px solid #8a96ab; border-radius:50%;
  background:var(--fc,var(--skin-accent));
  box-shadow:0 2px 5px #0004;
}
#components[data-skin] input[type="range"].fader:focus-visible { outline:2px solid var(--skin-accent); outline-offset:3px; border-radius:8px; }
#components[data-skin="modern"] input[type="range"].fader { filter:none; }
#components[data-skin="modern"] input[type="range"].fader::-webkit-slider-runnable-track {
  height:12px; border-color:#43536b;
  background:linear-gradient(to right,var(--fc,#4fb3e8) var(--p,0%),#293448 var(--p,0%));
  box-shadow:inset 0 2px 4px #0006,inset 0 1px 0 #ffffff12;
}
#components[data-skin="modern"] input[type="range"].fader::-webkit-slider-thumb {
  width:22px; height:22px; margin-top:-6px;
  background:var(--fc,#4fb3e8);
}
#components[data-skin="modern"] input[type="range"].fader::-moz-range-track { height:12px; }
#components[data-skin="modern"] input[type="range"].fader::-moz-range-progress { height:12px; }
#components[data-skin="modern"] input[type="range"].fader::-moz-range-thumb { width:18px; height:18px; background:var(--fc,#4fb3e8); }

/* Meter faces are visibly different by template even when the current level is very low. */
#components[data-skin] .meter { position:relative; overflow:hidden; transition:filter .15s ease; }
#components[data-skin] .meter .fill { position:relative; border-radius:inherit; min-width:0; }
#components[data-skin] .meter .tick { z-index:2; opacity:.55; }
#components[data-skin="modern"] .meter {
  height:17px; border:1px solid #40516a; border-radius:5px;
  background:linear-gradient(180deg,#192333,#2b384d);
  box-shadow:inset 0 2px 4px #0007,0 1px 0 #ffffff10;
}
#components[data-skin="modern"] .meter .fill {
  position:relative; border-radius:3px;
  background:linear-gradient(180deg,#7cf0b7 0%,#3dd68c 36%,#b8df65 70%,#f5c542 87%,#e5484d 100%);
  box-shadow:0 0 8px #3dd68c44;
}
#components[data-skin="modern"] .meter .fill::after,
#components[data-skin="x"] .meter .fill::after,
#components[data-skin="windows"] .meter .fill::after {
  content:""; position:absolute; inset:0; pointer-events:none;
  background:repeating-linear-gradient(90deg,transparent 0 8px,#10182055 8px 10px);
}
#components[data-skin="modern"] .meter.vmeter { width:18px; border-radius:5px; }
#components[data-skin="modern"] .meter.vmeter .fill::after,
#components[data-skin="x"] .meter.vmeter .fill::after,
#components[data-skin="windows"] .meter.vmeter .fill::after {
  background:repeating-linear-gradient(0deg,transparent 0 8px,#10182055 8px 10px);
}
#components[data-skin="figma"] .meter { height:16px; border:1px solid #d8d0f1; border-radius:6px; background:linear-gradient(180deg,#f4f0ff,#e6e0f5); }
#components[data-skin="figma"] .meter .fill { box-shadow:0 0 6px #7c5cff30; }
#components[data-skin="x"] .meter { height:15px; border:1px solid #34383c; border-radius:3px; background:linear-gradient(180deg,#08090a,#202327); box-shadow:inset 0 1px 3px #000; }
#components[data-skin="x"] .meter .fill { box-shadow:0 0 5px #1d9bf044; }
#components[data-skin="apple"] .meter { height:14px; border:1px solid #d4d6da; border-radius:999px; background:linear-gradient(180deg,#d5d7db,#f0f1f3); box-shadow:inset 0 1px 2px #0001; }
#components[data-skin="apple"] .meter .fill { border-radius:999px; box-shadow:0 0 4px #34c75925; }
#components[data-skin="windows"] .meter { height:15px; border:1px solid #c8d7e8; border-radius:2px; background:linear-gradient(180deg,#e0eaf5,#f5f9fd); }
#components[data-skin="windows"] .meter .fill { box-shadow:0 0 4px #0067c022; }

/* Control design templates also apply to the Page / View bar, which is outside #components. */
#structure-nav { flex-wrap:wrap; min-width:0; }
#structure-nav[data-skin="modern"] { background:#1a2230; border-color:#344258; }
#structure-nav[data-skin="modern"] .structure-nav-label { color:#91a3bd; }
#structure-nav[data-skin="modern"] .structure-nav-button { background:#2f3a4e; border-color:#40516a; color:#e8edf5; border-radius:10px; }
#structure-nav[data-skin="modern"] .structure-nav-button.active { background:#4fb3e8; border-color:#4fb3e8; color:#13202b; }
#structure-nav[data-skin="figma"] { background:#fff; border-color:#e4e0f2; }
#structure-nav[data-skin="figma"] .structure-nav-label { color:#726c8b; }
#structure-nav[data-skin="figma"] .structure-nav-button { background:#f0edfb; border-color:#ddd6f8; color:#35304b; border-radius:9px; }
#structure-nav[data-skin="figma"] .structure-nav-button.active { background:#7c5cff; border-color:#7c5cff; color:#fff; }
#structure-nav[data-skin="x"] { background:#16181c; border-color:#2f3336; }
#structure-nav[data-skin="x"] .structure-nav-label { color:#71767b; }
#structure-nav[data-skin="x"] .structure-nav-button { background:#202327; border-color:#2f3336; color:#e7e9ea; border-radius:999px; }
#structure-nav[data-skin="x"] .structure-nav-button.active { background:#1d9bf0; border-color:#1d9bf0; color:#fff; }
#structure-nav[data-skin="apple"] { background:#fff; border-color:#e0e0e5; border-radius:14px; }
#structure-nav[data-skin="apple"] .structure-nav-label { color:#65656b; }
#structure-nav[data-skin="apple"] .structure-nav-button { background:#e9edf2; border-color:#d2d2d7; color:#1d1d1f; border-radius:10px; }
#structure-nav[data-skin="apple"] .structure-nav-button.active { background:#007aff; border-color:#007aff; color:#fff; }
#structure-nav[data-skin="windows"] { background:#f8fbff; border-color:#d7e2ee; border-radius:8px; }
#structure-nav[data-skin="windows"] .structure-nav-label { color:#5b6d82; }
#structure-nav[data-skin="windows"] .structure-nav-button { background:#eaf2fb; border-color:#c8d7e8; color:#1f1f1f; border-radius:6px; }
#structure-nav[data-skin="windows"] .structure-nav-button.active { background:#0067c0; border-color:#0067c0; color:#fff; }

/* A canvas Page/View/Overlay module can wrap when its width is narrow. Let the extra
   rows remain visible instead of clipping them at the editor's original one-row height. */
.free-fx { overflow:visible !important; }
.free-fx .fx-nav { height:auto !important; min-height:100%; max-width:100%; flex-wrap:wrap; align-content:flex-start; }
.free-fx .fx-nav-h { flex-flow:row wrap; }
.free-fx .fx-nav .fx-nav-btn { flex:0 1 auto !important; min-width:0 !important; max-width:100%; white-space:normal; overflow-wrap:anywhere; }
@media (prefers-reduced-motion:reduce) {
  #components[data-skin] input[type="range"].fader, #components[data-skin] .meter { transition:none; filter:none; }
}


/* The Builder preview renders the same live modules under .qb rather than #components. */
.qb[data-skin="classic"] { --skin-accent:#2866a7; --skin-track:#d3dae2; --skin-track-edge:#aeb9c6; --skin-thumb:#fff; --skin-thumb-edge:#fff; --skin-thumb-ink:#2866a7; }
.qb[data-skin="modern"] { --skin-accent:#4fb3e8; --skin-track:#293448; --skin-track-edge:#43536b; --skin-thumb:#4fb3e8; --skin-thumb-edge:#f7fbff; --skin-thumb-ink:#1b2230; }
.qb[data-skin="figma"] { --skin-accent:#7c5cff; --skin-track:#e9e5f5; --skin-track-edge:#d4cbee; --skin-thumb:#fff; --skin-thumb-edge:#7c5cff; --skin-thumb-ink:#4e38b8; }
.qb[data-skin="x"] { --skin-accent:#1d9bf0; --skin-track:#2f3336; --skin-track-edge:#45494d; --skin-thumb:#16181c; --skin-thumb-edge:#1d9bf0; --skin-thumb-ink:#1d9bf0; }
.qb[data-skin="apple"] { --skin-accent:#007aff; --skin-track:#e3e5e8; --skin-track-edge:#d2d2d7; --skin-thumb:#fff; --skin-thumb-edge:#fff; --skin-thumb-ink:#007aff; }
.qb[data-skin="windows"] { --skin-accent:#0067c0; --skin-track:#e2ebf5; --skin-track-edge:#c8d7e8; --skin-thumb:#fff; --skin-thumb-edge:#fff; --skin-thumb-ink:#0067c0; }
.qb[data-skin] input[type="range"].fader { -webkit-appearance:none!important; appearance:none!important; display:block; width:var(--len,100%); height:28px; min-height:28px; padding:0; margin:0; border:0; background:transparent; cursor:pointer; }
.qb[data-skin] input[type="range"].fader::-webkit-slider-runnable-track { height:10px; border:1px solid var(--skin-track-edge); border-radius:999px; background:linear-gradient(to right,var(--fc,var(--skin-accent)) var(--p,0%),var(--skin-track) var(--p,0%)); box-shadow:inset 0 1px 3px #0002,0 1px 0 #ffffff45; }
.qb[data-skin] input[type="range"].fader::-webkit-slider-thumb { -webkit-appearance:none; width:20px; height:20px; margin-top:-6px; border:2px solid #8a96ab; border-radius:50%; background:var(--fc,var(--skin-accent)); box-shadow:none; }
.qb[data-skin] input[type="range"].fader::-moz-range-track { height:10px; border:1px solid var(--skin-track-edge); border-radius:999px; background:var(--skin-track); box-shadow:inset 0 1px 3px #0002; }
.qb[data-skin] input[type="range"].fader::-moz-range-progress { height:10px; border:0; border-radius:999px; background:var(--fc,var(--skin-accent)); }
.qb[data-skin] input[type="range"].fader::-moz-range-thumb { width:16px; height:16px; border:2px solid #8a96ab; border-radius:50%; background:var(--fc,var(--skin-accent)); box-shadow:0 2px 5px #0004; }
.qb[data-skin="modern"] input[type="range"].fader { filter:none; }
.qb[data-skin="modern"] input[type="range"].fader::-webkit-slider-runnable-track { height:12px; border-color:#43536b; background:linear-gradient(to right,var(--fc,#4fb3e8) var(--p,0%),#293448 var(--p,0%)); box-shadow:inset 0 2px 4px #0006,inset 0 1px 0 #ffffff12; }
.qb[data-skin="modern"] input[type="range"].fader::-webkit-slider-thumb { width:22px; height:22px; margin-top:-6px; background:var(--fc,#4fb3e8); }
.qb[data-skin="modern"] input[type="range"].fader::-moz-range-track,.qb[data-skin="modern"] input[type="range"].fader::-moz-range-progress { height:12px; }
.qb[data-skin="modern"] input[type="range"].fader::-moz-range-thumb { width:18px; height:18px; background:var(--fc,#4fb3e8); }
.qb[data-skin] .meter { position:relative; overflow:hidden; }
.qb[data-skin] .meter .fill { position:relative; }
.qb[data-skin="modern"] .meter { height:17px; border:1px solid #40516a; border-radius:5px; background:linear-gradient(180deg,#192333,#2b384d); box-shadow:inset 0 2px 4px #0007,0 1px 0 #ffffff10; }
.qb[data-skin="modern"] .meter .fill { position:relative; border-radius:3px; background:linear-gradient(180deg,#7cf0b7 0%,#3dd68c 36%,#b8df65 70%,#f5c542 87%,#e5484d 100%); box-shadow:0 0 8px #3dd68c44; }
.qb[data-skin="modern"] .meter .fill::after,.qb[data-skin="x"] .meter .fill::after,.qb[data-skin="windows"] .meter .fill::after { content:""; position:absolute; inset:0; pointer-events:none; background:repeating-linear-gradient(90deg,transparent 0 8px,#10182055 8px 10px); }
.qb[data-skin="figma"] .meter { height:16px; border:1px solid #d8d0f1; border-radius:6px; background:linear-gradient(180deg,#f4f0ff,#e6e0f5); }
.qb[data-skin="figma"] .meter .fill { box-shadow:0 0 6px #7c5cff30; }
.qb[data-skin="x"] .meter { height:15px; border:1px solid #34383c; border-radius:3px; background:linear-gradient(180deg,#08090a,#202327); box-shadow:inset 0 1px 3px #000; }
.qb[data-skin="x"] .meter .fill { box-shadow:0 0 5px #1d9bf044; }
.qb[data-skin="apple"] .meter { height:14px; border:1px solid #d4d6da; border-radius:999px; background:linear-gradient(180deg,#d5d7db,#f0f1f3); box-shadow:inset 0 1px 2px #0001; }
.qb[data-skin="apple"] .meter .fill { border-radius:999px; }
.qb[data-skin="windows"] .meter { height:15px; border:1px solid #c8d7e8; border-radius:2px; background:linear-gradient(180deg,#e0eaf5,#f5f9fd); }
.qb[data-skin="windows"] .meter .fill { box-shadow:0 0 4px #0067c022; }

/* ================================================================
   Studio skin: flat dark panels, rounded-rect fader caps, thin-ring knobs,
   gradient meters. Default skin; pick Classic etc. in Page settings.
   ================================================================ */
:is(#components, .qb)[data-skin="studio"] {
  --accent:#4FB3E8; --skin-accent:#4FB3E8; --skin-track:#2F3A4E; --skin-track-edge:transparent;
  --st-cap:max(var(--thb, 40px), 28px);
  color:#E8EDF5; background:#1B2230;
}
:is(#components, .qb)[data-skin="studio"] .card { background:#252E3F; color:#E8EDF5; border:0; border-radius:14px; box-shadow:none; }
:is(#components, .qb)[data-skin="studio"] .row { border-top:0 !important; }
:is(#components, .qb)[data-skin="studio"] .name,
:is(#components, .qb)[data-skin="studio"] .readout,
:is(#components, .qb)[data-skin="studio"] .status { color:#E8EDF5; }
:is(#components, .qb)[data-skin="studio"] .status { background:#2F3A4E; border:0; }
:is(#components, .qb)[data-skin="studio"] .dot { box-shadow:none; }
#components[data-skin="studio"] input:not([type="range"]),
.qb[data-skin="studio"] .qb-center input:not([type="range"]),
#components[data-skin="studio"] select,
.qb[data-skin="studio"] .qb-center select { background:#2F3A4E; color:#E8EDF5; border:0; border-radius:6px; }
#components[data-skin="studio"] input:not([type="range"]):focus,
.qb[data-skin="studio"] .qb-center input:not([type="range"]):focus,
#components[data-skin="studio"] select:focus,
.qb[data-skin="studio"] .qb-center select:focus { outline:2px solid #4FB3E8; outline-offset:0; }
#components[data-skin="studio"] input[readonly],
.qb[data-skin="studio"] .qb-center input[readonly] { background:#2F3A4E; }

/* Buttons */
:is(#components, .qb)[data-skin="studio"] .tbtn {
  min-height:40px; padding:8px 16px; border-radius:10px; box-shadow:none; font-weight:600;
  transition:background .08s, transform .06s;
}
:is(#components, .qb)[data-skin="studio"] .tbtn.held,
:is(#components, .qb)[data-skin="studio"] .tbtn:active:not(:disabled) { filter:none; transform:scale(.97); }
:is(#components, .qb)[data-skin="studio"] .switch .track { background:#2F3A4E; }
:is(#components, .qb)[data-skin="studio"] .switch .knob { box-shadow:none; background:#E8EDF5; }

/* Fader: thin track, flat rounded-rect cap with a center line (vertical = same input rotated) */
:is(#components, .qb)[data-skin="studio"] input[type="range"].fader { -webkit-appearance:none !important; appearance:none !important; display:block; width:var(--len,100%); padding:0; margin:0; border:0; border-radius:0; background:transparent; cursor:pointer; touch-action:pan-y; height:var(--st-cap); min-height:var(--st-cap); filter:none; }
:is(#components, .qb)[data-skin="studio"] .vslider input[type="range"] { margin:calc(var(--st-cap) / -2) 0 0 calc(var(--len, 160px) / -2); }
:is(#components, .qb)[data-skin="studio"] input[type="range"].fader::-webkit-slider-runnable-track {
  height:var(--tkh, 6px); border:0; border-radius:99px; box-shadow:none;
  background:linear-gradient(to right, var(--fc,#4FB3E8) var(--p,0%), #2F3A4E var(--p,0%));
}
:is(#components, .qb)[data-skin="studio"] input[type="range"].fader::-webkit-slider-thumb {
  -webkit-appearance:none; width:24px; height:var(--st-cap); margin-top:calc((var(--tkh, 6px) - var(--st-cap)) / 2);
  border:0; border-radius:6px; box-shadow:0 1px 3px #0007;
  background:linear-gradient(#1B2230,#1B2230) center / 2px 62% no-repeat, #E8EDF5;
}
:is(#components, .qb)[data-skin="studio"] input[type="range"].fader::-moz-range-track { height:var(--tkh, 6px); border:0; border-radius:99px; background:#2F3A4E; box-shadow:none; }
:is(#components, .qb)[data-skin="studio"] input[type="range"].fader::-moz-range-progress { height:var(--tkh, 6px); border-radius:99px; background:var(--fc,#4FB3E8); }
:is(#components, .qb)[data-skin="studio"] input[type="range"].fader::-moz-range-thumb {
  width:24px; height:var(--st-cap); border:0; border-radius:6px; box-shadow:0 1px 3px #0007;
  background:linear-gradient(#1B2230,#1B2230) center / 2px 62% no-repeat, #E8EDF5;
}
:is(#components, .qb)[data-skin="studio"] input[type="range"].fader:active::-webkit-slider-thumb { box-shadow:0 0 0 2px var(--fc,#4FB3E8), 0 1px 3px #0007; }
:is(#components, .qb)[data-skin="studio"] input[type="range"].fader:active::-moz-range-thumb { box-shadow:0 0 0 2px var(--fc,#4FB3E8), 0 1px 3px #0007; }
:is(#components, .qb)[data-skin="studio"] input[type="range"].fader:focus-visible { outline:2px solid #4FB3E8; outline-offset:2px; border-radius:6px; }

/* Rotary knob: thin value ring, flat cap, round pointer */
:is(#components, .qb)[data-skin="studio"] .gain-knob {
  filter:none;
  background:conic-gradient(from 225deg, var(--knob-color,#4FB3E8) 0deg var(--knob-fill), #2F3A4E var(--knob-fill) 270deg, transparent 270deg);
}
:is(#components, .qb)[data-skin="studio"] .gain-knob:before {
  inset:calc(var(--knob-size,64px) * .11); background:#252E3F; box-shadow:inset 0 0 0 2px #2F3A4E;
}
:is(#components, .qb)[data-skin="studio"] .gain-knob-pointer { width:4px; background:#E8EDF5; box-shadow:none; }

/* Meter: flat track, green / yellow / red scale (gradient is set by the script) */
:is(#components, .qb)[data-skin="studio"] .meter { border:0; border-radius:99px; background:#2F3A4E; box-shadow:none; }
:is(#components, .qb)[data-skin="studio"] .meter:not(.vmeter) { height:10px; }
:is(#components, .qb)[data-skin="studio"] .meter .fill { border-radius:99px; box-shadow:none; background-color:#3DD68C; }
:is(#components, .qb)[data-skin="studio"] .meter .fill::after { content:none; }
:is(#components, .qb)[data-skin="studio"] .meter.vmeter { width:10px; }
:is(#components, .qb)[data-skin="studio"] .input.vert .meter.vmeter { width:10px; }

/* Page / layer switcher */
#structure-nav[data-skin="studio"] .structure-nav-button, :is(#components, .qb)[data-skin="studio"] .structure-nav-button { background:#252E3F; color:#8A96AB; border:0; border-radius:10px; font-weight:600; }
#structure-nav[data-skin="studio"] .structure-nav-button.active { background:#4FB3E8; color:#1B2230; }

/* Studio page background: the whole page, not only the module container */
html:has(#components[data-skin="studio"]), body:has(#components[data-skin="studio"]) { background:#E4EAEF; color:var(--fg); }
:root[data-theme="dark"]:has(#components[data-skin="studio"]), :root[data-theme="dark"] body:has(#components[data-skin="studio"]) { background:#1B2230; color:#E8EDF5; }
@media (prefers-color-scheme: dark) {
  :root:not([data-theme="light"]):has(#components[data-skin="studio"]), :root:not([data-theme="light"]) body:has(#components[data-skin="studio"]) { background:#1B2230; color:#E8EDF5; }
}

/* Theme variables for the widgets: the live page, and only the canvas area inside the Builder */
#components[data-skin="studio"], .qb[data-skin="studio"] .qb-center { --card:#252E3F; --track:#2F3A4E; --fg:#E8EDF5; --field-border:#2F3A4E; --accent:#4FB3E8; }
/* Canvas alignment controls */
.qb-align-grid {
  display: grid;
  grid-template-columns: repeat(5, minmax(0, 1fr));
  gap: 5px;
  margin: 6px 0 10px;
}
.qb-align-icon {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  min-width: 0;
  min-height: 34px;
  padding: 5px;
  border: 1px solid var(--line);
  border-radius: 7px;
  background: var(--card);
  color: var(--fg);
  cursor: pointer;
}
.qb-align-icon:hover { background: var(--hover); border-color: var(--accent); }
.qb-align-icon svg { width: 21px; height: 21px; display: block; }
.qb-align-subhead {
  margin: 10px 0 2px;
  color: var(--muted);
  font-size: 11px;
  font-weight: 700;
  letter-spacing: .04em;
  text-transform: uppercase;
}
.qb-align-menu {
  position: fixed;
  z-index: 100000;
  width: 232px;
  padding: 10px;
  border: 1px solid var(--line);
  border-radius: 10px;
  background: var(--card);
  color: var(--fg);
  box-shadow: 0 8px 28px #0005;
}
.qb-align-menu-title {
  margin: 2px 2px 6px;
  color: var(--muted);
  font-size: 11px;
  font-weight: 700;
  letter-spacing: .04em;
  text-transform: uppercase;
}
.qb-align-menu .qb-align-grid { grid-template-columns: repeat(3, minmax(0, 1fr)); margin: 0 0 10px; }
.qb-align-grid.qb-pack-grid { grid-template-columns: repeat(4, minmax(0, 1fr)); }
.qb-align-menu .qb-align-grid:last-child { margin-bottom: 0; }
.qb-align-menu .qb-align-icon { min-height: 38px; }
]]--