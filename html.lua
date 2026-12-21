--[[
<!doctype html>
<!-- Q-SYS Web Control v21 Editor -->
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width,initial-scale=1">
  <title>Q-SYS Web Control</title>
  <link rel="stylesheet" href="style.css">
</head>
<body>
  <header>
    <div class="wrap">
      <h1><span id="title">Q-SYS Web Control</span></h1>
      <p id="statusline">Status: <strong id="status" data-state="off">Disconnected</strong> <span id="engine"></span></p>
      <p id="endpointline">Endpoint: <span id="endpoint">—</span> / Targets: <span id="targets">—</span></p>
      <p class="hint" id="hintline">Core: QRWC (ws/wss) + HTTP API for components QRWC cannot see / Emulation: HTTP API /api/components</p>
    </div>
  </header>
  <main>
    <p id="error" role="alert"></p>

    <!-- Edit mode: page-level tools; every CodeName card has its own Edit button -->
    <div class="editbar" id="editbar">
      <button id="edit" type="button" disabled>Quick Edit</button>
      <button id="save" type="button" hidden>Save</button>
      <button id="cancel" type="button" class="secondary" hidden>Cancel</button>
      <button id="pagebtn" type="button" class="secondary" hidden>Page settings</button>
      <button id="foldall" type="button" class="secondary" hidden>Fold all</button>
      <button id="unfoldall" type="button" class="secondary" hidden>Unfold all</button>
      <input id="importfile" type="file" accept="application/json,.json" hidden>
      <span id="editnote"></span>
    </div>

    <!-- Page settings (Edit mode only, filled by the script) -->
    <section class="card" id="pagepanel" hidden></section>

    <!-- Page / View / Overlay navigation (shown when the Builder structure has multiple states) -->
    <nav id="structure-nav" aria-label="Page, view and overlay navigation" hidden></nav>

    <!-- Dynamic component cards -->
    <div id="components"></div>

    <section class="card" id="logcard">
      <div class="card-head">
        <h2>Log</h2>
        <!-- Kebab menu: show / hide and clear the log -->
        <div class="menu">
          <button id="logmenu" type="button" class="icon" aria-haspopup="menu" aria-expanded="false" aria-label="Log menu" title="Log menu">&#8942;</button>
          <div id="logmenulist" class="menu-list" role="menu" hidden>
            <button id="logtoggle" type="button" role="menuitem">Hide log</button>
            <button id="logclear" type="button" role="menuitem">Clear log</button>
            <button id="logdump" type="button" role="menuitem">Dump controls</button>
          </div>
        </div>
      </div>
      <pre id="log" role="log"></pre>
    </section>
  </main>
  <script src="qrwc.js"></script>
  <script src="app.js"></script>
  <script src="builder.js"></script>
</body>
</html>
]]--