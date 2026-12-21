--[[
  CoreWebServer Freeform Editor
  - Serves a browser control panel for the components listed in Controls.CodeName
  - Real Core: the browser talks to the Core directly via QRWC (WebSocket
  - Real Core: CodeNames that QRWC cannot see (Script Access = Script only) are read
    through this script's HTTP API automatically
  - Emulation: the browser polls this script's HTTP API (/api/components, /api/set)
  - Auth (real Core): Basic auth, user = any, password = Controls.Token
    (set Controls.Token to the Core's External Control API token)
  - Code controllers and embedded hold Lua-comment-wrapped text (--[[ ... ) so the Core sees valid Lua
  - All comments concise English
]]--

local json = require("rapidjson")

------------------------------------------------------------
-- Config
------------------------------------------------------------
local CURRENT_VERSION = "v26-wrapped-code"   -- embedded content version; older controller / disk content is re-synced
local REQUIRE_LOGIN   = false   -- true: browser Basic auth (user = any, password = Token)

local BASE_DIR        = System.IsEmulating and "design" or "media"
local DEFAULT_DIR     = "GUI"
local DEFAULT_PORT    = 8088

local MAX_HEADER      = 16384
local WEB_DIR_NAME    = "WebServer"
local WEB_DIR         = BASE_DIR .. "/" .. WEB_DIR_NAME
local ASSET_NAME      = WEB_DIR_NAME .. "/assets"
local ASSET_DIR       = BASE_DIR .. "/" .. ASSET_NAME
local MAX_FILE        = 1073741824
local MAX_LAYOUT      = 1073741824 --2097152 -- max size of the saved panel layout (JSON), matches the browser limit
local MAX_CLIENTS     = 64
local CONFIRM_SECONDS = 5

local TOKEN_FILE_MEDIA   = "media/WebServer/WebServerToken.json"
local TOKEN_FILE_DESIGN  = "design/WebServer/WebServerToken.json"
local LAYOUT_FILE_MEDIA  = "media/WebServer/WebServerLayout.json"
local LAYOUT_FILE_DESIGN = "design/WebServer/WebServerLayout.json"
-- 3D scene and the operating-view choice are stored separately from the 2D layout
local SCENE_FILE_MEDIA   = "media/WebServer/WebServerScene3D.json"
local SCENE_FILE_DESIGN  = "design/WebServer/WebServerScene3D.json"
local VIEW_FILE_MEDIA    = "media/WebServer/WebServerView.json"
local VIEW_FILE_DESIGN   = "design/WebServer/WebServerView.json"
-- v11 visibility list, only read as a fallback when no layout file exists yet
local HIDDEN_FILE_MEDIA  = "media/WebServer/WebServerHidden.json"
local HIDDEN_FILE_DESIGN = "design/WebServer/WebServerHidden.json"
local LEGACY_TOKEN_MEDIA, LEGACY_TOKEN_DESIGN = "media/WebServerToken.json", "design/WebServerToken.json"
local LEGACY_LAYOUT_MEDIA, LEGACY_LAYOUT_DESIGN = "media/WebServerLayout.json", "design/WebServerLayout.json"
local LEGACY_SCENE_MEDIA, LEGACY_SCENE_DESIGN = "media/WebServerScene3D.json", "design/WebServerScene3D.json"
local LEGACY_VIEW_MEDIA, LEGACY_VIEW_DESIGN = "media/WebServerView.json", "design/WebServerView.json"
local LEGACY_HIDDEN_MEDIA, LEGACY_HIDDEN_DESIGN = "media/WebServerHidden.json", "design/WebServerHidden.json"

local CODE_CONTROL    = "code"  -- control name inside the html / qrwc / app / builder / css code components

local JSON_MIME = "application/json; charset=utf-8"
local TEXT_MIME = "text/plain; charset=utf-8"

local MIME_MAP = {
  html  = "text/html; charset=utf-8",
  htm   = "text/html; charset=utf-8",
  js    = "application/javascript; charset=utf-8",
  mjs   = "application/javascript; charset=utf-8",
  css   = "text/css; charset=utf-8",
  json  = JSON_MIME,
  txt   = TEXT_MIME,
  map   = JSON_MIME,
  png   = "image/png",
  jpg   = "image/jpeg",
  jpeg  = "image/jpeg",
  gif   = "image/gif",
  svg   = "image/svg+xml",
  webp  = "image/webp",
  ico   = "image/x-icon",
  woff  = "font/woff",
  woff2 = "font/woff2",
  ttf   = "font/ttf",
  otf   = "font/otf",
}

WebClients = {}
WebServer  = nil

------------------------------------------------------------
-- Web assets are stored in the Embedded Code component, not in this Lua file.
local FILE_MAP = {
  { control = "html",    name = "index.html", mime = "text/html; charset=utf-8" },
  -- qrwc.js must load before app.js (index.html lists it first)
  { control = "qrwc",    name = "qrwc.js",    mime = "application/javascript; charset=utf-8" },
  { control = "app",     name = "app.js",     mime = "application/javascript; charset=utf-8" },
  -- builder.js (3-pane canvas editor) loads after app.js
  { control = "builder", name = "builder.js", mime = "application/javascript; charset=utf-8" },
  { control = "css",     name = "style.css",  mime = "text/css; charset=utf-8" },
}

local EMBEDDED_BUNDLE = {}
local getControllerContent -- forward declaration

local ROUTES = {
  ["/"]           = FILE_MAP[1],
  ["/index.html"] = FILE_MAP[1],
  ["/qrwc.js"]    = FILE_MAP[2],
  ["/app.js"]     = FILE_MAP[3],
  ["/builder.js"] = FILE_MAP[4],
  ["/style.css"]  = FILE_MAP[5],
}

------------------------------------------------------------
-- Generic helpers
------------------------------------------------------------

-- Print to the console and mirror into the Status control (global on purpose)
function report(msg)
  print("[WebServer] " .. msg)
  pcall(function()
    local status = Controls.Status
    if status then
      status.String = msg
    end
  end)
end

-- Compare two strings without bailing out on the first difference
function safeEqual(a, b)
  if #a ~= #b then return false end
  local diff = 0
  for i = 1, #a do
    if a:byte(i) ~= b:byte(i) then diff = diff + 1 end
  end
  return diff == 0
end

-- Read a file; with a limit, reads limit+1 bytes so callers can detect oversize files
function readFile(path, limit)
  local f = io.open(path, "rb")
  if not f then return nil end
  local ok, data = pcall(function() return f:read("*a") end)
  f:close()
  if not ok then return nil end
  return data or ""
end

function writeFile(path, data)
  local f, err = io.open(path, "wb")
  if not f then return false, tostring(err) end
  local ok, res, werr = pcall(function() return f:write(data) end)
  f:close()
  if not ok then return false, tostring(res) end
  if not res then return false, tostring(werr) end
  return true
end

-- Read the first existing file from the given paths
function readFirst(...)
  for _, path in ipairs({ ... }) do
    local data = readFile(path)
    if data then return data end
  end
  return nil
end

-- Write to the first path that succeeds; returns ok, lastError
function writeFirst(data, ...)
  local lastErr
  for _, path in ipairs({ ... }) do
    local ok, err = writeFile(path, data)
    if ok then return true end
    lastErr = err
  end
  return false, lastErr
end

function getMime(path)
  local ext = path:match("%.([^./]+)$")
  if ext then
    local mime = MIME_MAP[ext:lower()]
    if mime then return mime end
  end
  return "application/octet-stream"
end

-- Minimal JSON string / array encoders (keeps empty lists as [] for the browser)
local JSON_ESCAPES = { ['"'] = '\\"', ["\\"] = "\\\\", ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t" }

function jsonString(s)
  s = tostring(s or "")
  s = s:gsub('[%c"\\]', function(ch)
    return JSON_ESCAPES[ch] or string.format("\\u%04x", ch:byte())
  end)
  return '"' .. s .. '"'
end

function jsonArray(list)
  local parts = {}
  for _, v in ipairs(list) do parts[#parts + 1] = jsonString(v) end
  return "[" .. table.concat(parts, ",") .. "]"
end

------------------------------------------------------------
-- Components and code controls (html / app / css editors)
------------------------------------------------------------
local componentCache = {}

-- Code wrapper: the Core accepts only Lua in code controls, so text is stored as --[[ ... ]]--
-- The bracket level grows (--[=[ ... ]=]--) when the text itself contains "]]".
function wrapCode(s)
  s = s or ""
  if s == "" then return "" end
  local level = 0
  while s:find("]" .. string.rep("=", level) .. "]", 1, true) do level = level + 1 end
  local eq = string.rep("=", level)
  return "--[" .. eq .. "[\n" .. s .. "\n]" .. eq .. "]--"
end

function isWrapped(s)
  return type(s) == "string" and s:match("^%s*%-%-%[=*%[") ~= nil
end

-- Remove the wrapper; unwrapped (legacy) text is returned unchanged
function unwrapCode(s)
  s = s or ""
  local eq, pos = s:match("^%s*%-%-%[(=*)%[()")
  if not eq then return s end
  local body = (s:sub(pos):gsub("%s+$", ""))
  local tail = "]" .. eq .. "]--"
  if body:sub(-#tail) ~= tail then return s end   -- closing mark missing: keep as is
  body = body:sub(1, #body - #tail)
  body = body:gsub("^\r?\n", ""):gsub("\r?\n$", "")
  return body
end

function getComponent(name)
  local comp = componentCache[name]
  if comp then return comp end
  local ok, res = pcall(Component.New, name)
  if ok and res then
    componentCache[name] = res
    return res
  end
  return nil
end

------------------------------------------------------------
-- Plugin sources (#include) replace Component.New(<name>).code
------------------------------------------------------------
local PLUGIN_SRC = {}
local PLUGIN_FONTS = { "font1", "font2", "font3", "font4", "font5" }
local PLUGIN_THREEJS = { "threejs1", "threejs2", "threejs3", "threejs4" }   -- Three.js bundle parts (offline 3D)

PLUGIN_SRC.html = [==========[
--[[ #include "html.lua" ]]
]==========]
PLUGIN_SRC.qrwc = [==========[
--[[ #include "qrwc.lua" ]]
]==========]
PLUGIN_SRC.app = [==========[
--[[ #include "app.lua" ]]
]==========]
PLUGIN_SRC.builder = [==========[
--[[ #include "builder.lua" ]]
]==========]
PLUGIN_SRC.css = [==========[
--[[ #include "css.lua" ]]
]==========]
PLUGIN_SRC.embedded = [==========[
--[[ #include "embedded.lua" ]]
]==========]
PLUGIN_SRC.font1 = [==========[
--[[ #include "font1.lua" ]]
]==========]
PLUGIN_SRC.font2 = [==========[
--[[ #include "font2.lua" ]]
]==========]
PLUGIN_SRC.font3 = [==========[
--[[ #include "font3.lua" ]]
]==========]
PLUGIN_SRC.font4 = [==========[
--[[ #include "font4.lua" ]]
]==========]
PLUGIN_SRC.font5 = [==========[
--[[ #include "font5.lua" ]]
]==========]
PLUGIN_SRC.threejs1 = [==========[
--[[ #include "threejs1.lua" ]]
]==========]
PLUGIN_SRC.threejs2 = [==========[
--[[ #include "threejs2.lua" ]]
]==========]
PLUGIN_SRC.threejs3 = [==========[
--[[ #include "threejs3.lua" ]]
]==========]
PLUGIN_SRC.threejs4 = [==========[
--[[ #include "threejs4.lua" ]]
]==========]

-- Virtual "code" controls; edits live in memory only (use Upload to persist to disk)
local virtualControls = {}

function virtualControl(name)
  local v = virtualControls[name]
  if v ~= nil then return v or nil end
  local text = PLUGIN_SRC[name]
  if type(text) == "string" and text:match("%S") and not text:find("#include", 1, true) then
    v = { String = text, IsVirtual = true }
    virtualControls[name] = v
    return v
  end
  virtualControls[name] = false   -- negative cache: fall back to the component
  return nil
end

function codeControl(name)
  local virt = virtualControl(name)
  if virt then return virt end
  local comp = getComponent(name)
  if not comp then return nil end
  local ok, ctl = pcall(function() return comp[CODE_CONTROL] end)
  if ok and ctl then return ctl end
  return nil
end

-- The Embedded CodeName stores one JSON bundle in its "code" String control.
function embeddedControl()
  return codeControl("embedded")
end

function readEmbeddedBundle()
  local ctl = embeddedControl()
  if not ctl then return nil end
  local raw = unwrapCode(ctl.String)
  if raw == "" then return nil end
  local ok, data = pcall(json.decode, raw)
  if not ok or type(data) ~= "table" then return nil end
  return data
end

function writeEmbeddedBundle(data)
  local ctl = embeddedControl()
  if not ctl then return false end
  local ok, raw = pcall(json.encode, data)
  if not ok or type(raw) ~= "string" then return false end
  return pcall(function() ctl.String = wrapCode(raw) end)
end

-- Seed Embedded once from the individual Code components.
function initializeEmbeddedBundle()
  local stored = readEmbeddedBundle()
  if stored then
    local changed = false
    for _, e in ipairs(FILE_MAP) do
      if type(stored[e.control]) ~= "string" or stored[e.control] == "" then
        local current = getControllerContent(e.control)
        if current then stored[e.control] = current; changed = true end
      end
    end
    EMBEDDED_BUNDLE = stored
    -- Also re-save when the stored text is still a legacy unwrapped one
    local ectl = embeddedControl()
    local legacy = ectl and (ectl.String or "") ~= "" and not isWrapped(ectl.String)
    if (changed or legacy) and not writeEmbeddedBundle(stored) then report("Embedded bundle update failed") end
    return
  end
  local bundle, hasContent = {}, false
  for _, e in ipairs(FILE_MAP) do
    local current = getControllerContent(e.control) or ""
    bundle[e.control] = current
    if current ~= "" then hasContent = true end
  end
  EMBEDDED_BUNDLE = bundle
  if not hasContent then
    report("embedded CodeName is empty and no Code component contains source code")
  elseif not writeEmbeddedBundle(bundle) then
    report("embedded bundle not saved: Component.New('embedded').code is unavailable")
  else
    report("embedded bundle initialized in embedded CodeName")
  end
end

function embeddedCode(control)
  local value = EMBEDDED_BUNDLE[control]
  return type(value) == "string" and value or ""
end

getControllerContent = function(name)
  local ctl = codeControl(name)
  if not ctl then return nil end
  local s = unwrapCode(ctl.String)
  if s == "" then return nil end
  return s
end

function setControllerContent(name, content)
  local ctl = codeControl(name)
  if not ctl then return false end
  ctl.String = wrapCode(content)
  return true
end

------------------------------------------------------------
-- Bumped only when files change, NOT on control writes
------------------------------------------------------------
local versionCounter = 0
local contentVersion = "0"

function bumpVersion()
  versionCounter = versionCounter + 1
  contentVersion = tostring(os.time()) .. "." .. versionCounter
end
bumpVersion()

local LIVE_RELOAD = [==[<script>(function(){var cur=null;function poll(){fetch("version",{cache:"no-store",credentials:"same-origin"}).then(function(r){return r.ok?r.text():null}).then(function(t){if(t===null)return;if(cur===null)cur=t;else if(t!==cur)location.reload()}).catch(function(){}).then(function(){setTimeout(poll,1000)})}poll()})();</script>
]==]

-- Browser Edit switch (Controls.BrowserEdit); enabled when the control does not exist
function browserEditEnabled()
  local ok, ctl = pcall(function() return Controls.BrowserEdit end)
  if ok and ctl then return ctl.Boolean end
  return true
end

-- Live reload switch (Controls.LiveReload); enabled when the control does not exist
function liveReloadEnabled()
  local ok, ctl = pcall(function() return Controls.LiveReload end)
  if ok and ctl then return ctl.Boolean end
  return true
end

function injectLiveReload(html)
  local i = html:lower():match(".*()</body>")
  if i then return html:sub(1, i - 1) .. LIVE_RELOAD .. html:sub(i) end
  return html .. LIVE_RELOAD
end

------------------------------------------------------------
-- Directory handling
------------------------------------------------------------

-- Returns "<BASE_DIR>/<DirectoryName>", segments  |  nil, reason
function resolveDir()
  local name = Controls.DirectoryName.String or ""
  name = name:gsub("^%s+", ""):gsub("%s+$", ""):gsub("^/+", ""):gsub("/+$", "")
  if name == "" then return nil, "DirectoryName empty" end

  local segs = {}
  for seg in name:gmatch("[^/]+") do
    if seg == "." or seg == ".." then return nil, "Invalid segment: " .. seg end
    if not seg:match("^[%w%._%- ]+$") then return nil, "Invalid segment: " .. seg end
    segs[#segs + 1] = seg
  end
  return BASE_DIR .. "/" .. table.concat(segs, "/"), segs
end

function ensureDir(segments)
  local p = BASE_DIR
  for _, seg in ipairs(segments) do
    p = p .. "/" .. seg
    local ok = pcall(function()
      if dir.get(p) == nil then dir.create(p) end
    end)
    if not ok then return false end
  end
  return dir.get(p) ~= nil
end

function removeTree(path)
  local list = dir.get(path)
  if not list then return end
  for _, e in ipairs(list) do
    local child = path .. "/" .. e.name
    if e.type == "directory" then removeTree(child) else os.remove(child) end
  end
  dir.remove(path)
end

-- Move legacy WebServer files into the consolidated folder without overwriting newer files.
function migrateWebServerFiles()
  ensureDir({ WEB_DIR_NAME, "assets" })
  local moves = {
    { LEGACY_TOKEN_MEDIA, TOKEN_FILE_MEDIA }, { LEGACY_LAYOUT_MEDIA, LAYOUT_FILE_MEDIA },
    { LEGACY_SCENE_MEDIA, SCENE_FILE_MEDIA }, { LEGACY_VIEW_MEDIA, VIEW_FILE_MEDIA },
    { LEGACY_HIDDEN_MEDIA, HIDDEN_FILE_MEDIA },
    { LEGACY_TOKEN_DESIGN, TOKEN_FILE_DESIGN }, { LEGACY_LAYOUT_DESIGN, LAYOUT_FILE_DESIGN },
    { LEGACY_SCENE_DESIGN, SCENE_FILE_DESIGN }, { LEGACY_VIEW_DESIGN, VIEW_FILE_DESIGN },
    { LEGACY_HIDDEN_DESIGN, HIDDEN_FILE_DESIGN }
  }
  for _, pair in ipairs(moves) do
    if not readFile(pair[2]) then
      local data = readFile(pair[1])
      if data then
        local ok = writeFile(pair[2], data)
        if ok then os.remove(pair[1]) end
      end
    end
  end
  local oldAssets = BASE_DIR .. "/WebServerAssets"
  local ok, list = pcall(dir.get, oldAssets)
  for _, f in ipairs(ok and list or {}) do
    if f.type ~= "directory" and f.name:match("^[%w%._%-]+$") then
      local dst = ASSET_DIR .. "/" .. f.name
      if not readFile(dst) then
        local data = readFile(oldAssets .. "/" .. f.name, MAX_FILE)
        if data then local saved = writeFile(dst, data); if saved then os.remove(oldAssets .. "/" .. f.name) end end
      end
    end
  end
  if ok and list and #list == 0 then pcall(dir.remove, oldAssets) end
end

-- Find the real file of a FILE_MAP entry; extension is optional, case is ignored
function findFilePath(base, e)
  local ok, list = pcall(dir.get, base)
  if not ok or not list then return nil end
  local want = e.name:lower()                        -- index.html
  local stem = want:match("^(.-)%.[^.]+$") or want   -- index
  local alt
  for _, f in ipairs(list) do
    if f.type ~= "directory" then
      local n = f.name:lower()
      if n == want then return base .. "/" .. f.name end
      if n == stem and not alt then alt = base .. "/" .. f.name end
    end
  end
  return alt
end

-- Read by the normal name first, then by the extensionless name; returns data, real name
function readCoreFile(base, e, limit)
  local data = readFile(base .. "/" .. e.name, limit)
  if data then return data, e.name end
  local alt = findFilePath(base, e)
  if alt then
    data = readFile(alt, limit)
    if data then return data, alt:match("[^/]+$") end
  end
  return nil
end

------------------------------------------------------------
-- Web access token
-- One token for everything: the browser Basic auth password and the QRWC API key.
-- It is stored as plain text because the browser needs it to open the QRWC connection.
------------------------------------------------------------
local tokenValue = nil          -- plain token (nil = not set)
local lastShown  = nil          -- last text written to the Token control

function tokenTail()
  if tokenValue and #tokenValue > 3 then return tokenValue:sub(-3) end
  return ""
end

function saveToken()
  if not tokenValue then
    pcall(os.remove, TOKEN_FILE_MEDIA)
    pcall(os.remove, TOKEN_FILE_DESIGN)
    return
  end
  ensureDir({ WEB_DIR_NAME })
  local data = json.encode({ alg = "plain", token = tokenValue })
  local ok, err = writeFirst(data, TOKEN_FILE_MEDIA, TOKEN_FILE_DESIGN)
  if not ok then report("Token save failed: " .. tostring(err)) end
end

function loadToken()
  local raw = readFirst(TOKEN_FILE_MEDIA, TOKEN_FILE_DESIGN, LEGACY_TOKEN_MEDIA, LEGACY_TOKEN_DESIGN)
  if not raw or raw == "" then return end
  local ok, t = pcall(json.decode, raw)
  if ok and type(t) == "table" and t.alg == "plain" and type(t.token) == "string" and t.token ~= "" then
    tokenValue = t.token
  elseif ok and type(t) == "table" and t.alg == "pbkdf2-sha256" then
    report("Old hashed token file ignored: enter the token again in the Token control")
  else
    report("Token file invalid, ignored")
  end
end

function setToken(plain)
  tokenValue = plain
  saveToken()
end

function clearToken()
  tokenValue = nil
  saveToken()
end

function verifyToken(candidate)
  return tokenValue ~= nil and safeEqual(candidate, tokenValue)
end

function refreshTokenDisplay()
  local shown
  if Controls.TokenShow.Boolean and tokenValue then
    shown = tokenValue
  elseif tokenValue then
    shown = "***" .. tokenTail()
  else
    shown = ""
  end
  lastShown = shown
  Controls.Token.String = shown
end

-- Reload the token file when no token is held, then refresh the display
function persistToken()
  if tokenValue then saveToken() else loadToken() end
  refreshTokenDisplay()
  if tokenValue then
    report("Token ready")
  elseif not System.IsEmulating then
    report("WARN: token not set, the panel will answer 403")
  end
end

-- Lock settings that must not change while the server is running
function applyLocks()
  local running = Controls.Run.Boolean
  Controls.DirectoryName.IsDisabled = running
  Controls.ConnectionType.IsDisabled = running
  Controls.DirectoryCreate.IsDisabled = running
  Controls.DirectoryRemove.IsDisabled = running
  Controls.DeleteWebServer.IsDisabled = running
end

Controls.Token.EventHandler = function()
  local v = Controls.Token.String or ""
  if v == lastShown then return end
  if v == "" then clearToken() else setToken(v) end
  refreshTokenDisplay()
end
Controls.TokenShow.EventHandler = refreshTokenDisplay

------------------------------------------------------------
-- HTTP layer
------------------------------------------------------------
function cleanup(sock)
  local c = WebClients[sock]
  if c and c.timer then c.timer:Stop() end
  WebClients[sock] = nil
end

function disconnect(sock)
  cleanup(sock)
  pcall(function() sock:Disconnect() end)
end

-- Send one response, then close the socket after a short delay
function send(sock, statusLine, mime, body, headOnly, extraHeaders)
  local c = WebClients[sock]
  if not c or c.sent then return end
  c.sent = true

  local header = "HTTP/1.1 " .. statusLine .. "\r\n"
    .. "Content-Type: " .. mime .. "\r\n"
    .. "Content-Length: " .. tostring(#body) .. "\r\n"
    .. ((extraHeaders and extraHeaders:find("Cache-Control:", 1, true)) and "" or "Cache-Control: no-store\r\n")
    .. "X-Content-Type-Options: nosniff\r\n"
    .. (extraHeaders or "")
    .. "Connection: close\r\n\r\n"

  local ok = pcall(function() sock:Write(header .. (headOnly and "" or body)) end)
  if not ok then disconnect(sock); return end

  c.timer = Timer.New()
  c.timer.EventHandler = function() disconnect(sock) end
  -- Give large responses time to flush; the client closes first in the normal case (Events.Closed)
  c.timer:Start(15)
end

function fail(sock, statusLine, body, headOnly, extraHeaders)
  send(sock, statusLine, TEXT_MIME, body, headOnly, extraHeaders)
end

function parseHeaders(head)
  local headers, first = {}, true
  for line in head:gmatch("([^\r\n]+)") do
    if first then
      first = false   -- request line
    else
      local k, v = line:match("^([^:]+):%s*(.-)%s*$")
      if k then headers[k:lower()] = v end
    end
  end
  return headers
end

-- Basic auth: user is ignored, password must match the Web token
function authorized(headers)
  local auth = headers["authorization"]
  if not auth then return false end
  local b64 = auth:match("^[Bb]asic%s+(.+)$")
  if not b64 then return false end
  local ok, decoded = pcall(Crypto.Base64Decode, b64)
  if not ok or not decoded then return false end
  local _, pass = decoded:match("^([^:]*):(.*)$")
  if not pass then return false end
  return verifyToken(pass)
end

------------------------------------------------------------
-- CodeName lookup (which components the panel controls)
------------------------------------------------------------
local CODENAME_CANDIDATES = {
  "CodeName", "Code Name", "CodeNames", "Code Names",
  "Target", "Targets", "Component", "Components",
  "CompName", "Comp Name",
}

-- Returns raw text, source name ("" / nil when nothing found)
function getRawCodeName()
  -- 1) Well-known control names
  for _, name in ipairs(CODENAME_CANDIDATES) do
    local ok, ctl = pcall(function() return Controls[name] end)
    if ok and ctl then
      local ok2, str = pcall(function() return ctl.String end)
      if ok2 and type(str) == "string" and str:match("%S") then return str, name end
    end
  end

  -- 2) Scan all controls whose name looks like "...CodeName..."
  for k, v in pairs(Controls) do
    if type(k) == "string" then
      local lk = k:lower()
      local looksLikeCode = lk:find("ede", 1, true) or lk:find("code", 1, true)
      if looksLikeCode and lk:find("name", 1, true) then
        local ok2, str = pcall(function() return v.String end)
        if ok2 and type(str) == "string" and str:match("%S") then return str, k end
      end
    end
  end

  -- 3) Fallback files
  local f1 = readFile("media/CodeName.txt", 1024)
  if f1 and f1:match("%S") then return f1, "media/CodeName.txt" end
  local f2 = readFile("design/CodeName.txt", 1024)
  if f2 and f2:match("%S") then return f2, "design/CodeName.txt" end

  return "", nil
end

-- Split "A, B C" into a validated list of component names
function splitNames(raw)
  local list, seen = {}, {}
  raw = raw:gsub("，", ","):gsub("、", ",")
  for name in raw:gmatch("[^,%s]+") do
    if name:match("^[%w_%.%-]+$") and not seen[name] then
      seen[name] = true
      list[#list + 1] = name
    end
  end
  return list
end

-- Discover every Code Name in the design. Component.GetComponents() returns
-- the Named Components / Code Names visible to this script.
function discoveredCodeNames()
  local out, seen = {}, {}
  local ok, components = pcall(function() return Component.GetComponents() end)
  if not ok or type(components) ~= "table" then return nil end
  for _, item in ipairs(components) do
    local name = type(item) == "table" and item.Name or nil
    if type(name) == "string" and name:match("^[%w_%.%-]+$") and not seen[name] then
      seen[name] = true
      out[#out + 1] = name
    end
  end
  table.sort(out)
  return out
end

-- Names listed in Controls.ExceptName.String are excluded from discovery.
-- Accept comma, semicolon, whitespace, Japanese comma, or newline separators.
local ALWAYS_EXCLUDED = { "CoreWebServer", "builder", "css", "html", "app", "js", "qrwc", "embedded" }

function excludedCodeNames()
  local raw = ""
  pcall(function() raw = tostring((Controls.ExceptName and Controls.ExceptName.String) or "") end)
  raw = raw:gsub("，", ","):gsub("、", ","):gsub(";", ",")
  local out = {}
  for name in raw:gmatch("[^,%s]+") do out[name:lower()] = true end
  -- Internal components are always excluded, regardless of ExceptName
  for _, name in ipairs(ALWAYS_EXCLUDED) do out[name:lower()] = true end
  return out
end

function applyCodeNameExclusions(names)
  local excluded, out = excludedCodeNames(), {}
  for _, name in ipairs(names or {}) do
    -- fontN / threejsN components hold font / Three.js data, not controls
    local lower = name:lower()
    if not excluded[lower] and not lower:match("^font%d+$") and not lower:match("^threejs%d+$") then out[#out + 1] = name end
  end
  return out
end

-- Lightweight: names only (used on every poll). Manual CodeName text remains
-- a fallback for older firmware / emulation where discovery is unavailable.
function codeNameList()
  local found = discoveredCodeNames()
  if found and #found > 0 then return applyCodeNameExclusions(found) end
  local raw = getRawCodeName()
  return applyCodeNameExclusions(splitNames(raw or ""))
end


------------------------------------------------------------
-- Icon fonts: code components "font1", "font2", ... (any number)
-- Format of the code string:  --[[ <file name.ext>, <base64 data> ]]--
------------------------------------------------------------
local FONT_EXT = { woff2 = "font/woff2", woff = "font/woff", ttf = "font/ttf", otf = "font/otf" }
local fontCache = {}   -- component name -> { raw = string, file = ..., data = ... }

function parseFontComponent(name)
  local ctl = codeControl(name)
  if not ctl then return nil end
  local okS, raw = pcall(function() return ctl.String end)
  if not okS or type(raw) ~= "string" or raw == "" then return nil end
  local c = fontCache[name]
  if c and c.raw == raw then return c.file and c or nil end
  fontCache[name] = { raw = raw }   -- negative cache until parsed OK
  local body = unwrapCode(raw)
  local file, b64 = body:match("^%s*([^,\r\n]+)%s*,(.*)$")
  if not file then return nil end
  file = file:gsub("^%s+", ""):gsub("%s+$", "")
  local ext = file:match("%.([%w]+)$")
  ext = ext and ext:lower()
  if not ext or not FONT_EXT[ext] or not file:match("^[%w_%.%- ]+$") then return nil end
  b64 = b64:gsub("%s+", "")
  if b64 == "" then return nil end
  local ok, data = pcall(Crypto.Base64Decode, b64)
  if not ok or type(data) ~= "string" or #data == 0 then return nil end
  local entry = { raw = raw, file = file, data = data, mime = FONT_EXT[ext], comp = name }
  fontCache[name] = entry
  return entry
end

-- Returns a list of { file, comp, size } for every valid fontN component
function fontList()
  local out, seen = {}, {}
  function add(name)
    if seen[name] then return end
    seen[name] = true
    local e = parseFontComponent(name)
    if e then out[#out + 1] = { file = e.file, comp = name, size = #e.data } end
  end
  -- Plugin font sources first, then real fontN components
  for _, name in ipairs(PLUGIN_FONTS) do add(name) end
  local ok, components = pcall(function() return Component.GetComponents() end)
  if ok and type(components) == "table" then
    for _, item in ipairs(components) do
      local name = type(item) == "table" and item.Name or nil
      if type(name) == "string" and name:lower():match("^font%d+$") then add(name) end
    end
  end
  table.sort(out, function(a, b)
    return (tonumber(a.comp:match("%d+")) or 0) < (tonumber(b.comp:match("%d+")) or 0)
  end)
  return out
end

function findFontByFile(file)
  for _, f in ipairs(fontList()) do
    if f.file == file then return parseFontComponent(f.comp) end
  end
  return nil
end

------------------------------------------------------------
-- Three.js for offline 3D: code components "threejs1", "threejs2", ... (any number)
-- Together they hold ONE JavaScript bundle (three.bundle.js) split into parts.
-- Format of each part:  --[[ <file name.js>, <base64 part> ]]--
-- Parts are joined in numeric order of the component name, then decoded once.
-- Served as /vendor/<file name.js>; if no part exists the request falls through to the
-- static directory, and the browser falls back to the CDN (needs internet access).
------------------------------------------------------------
local threeCache = { raws = nil, entry = nil }   -- raws: raw text of every part (change detection)

function threeNames()
  local names, seen = {}, {}
  local function add(name)
    if not seen[name] then seen[name] = true; names[#names + 1] = name end
  end
  for _, name in ipairs(PLUGIN_THREEJS) do add(name) end
  local ok, components = pcall(function() return Component.GetComponents() end)
  if ok and type(components) == "table" then
    for _, item in ipairs(components) do
      local name = type(item) == "table" and item.Name or nil
      if type(name) == "string" and name:lower():match("^threejs%d+$") then add(name) end
    end
  end
  table.sort(names, function(a, b)
    return (tonumber(a:match("%d+")) or 0) < (tonumber(b:match("%d+")) or 0)
  end)
  return names
end

-- Returns { file, data, mime, parts } or nil when no valid part exists
function loadThreeBundle()
  local raws, comps = {}, {}
  for _, name in ipairs(threeNames()) do
    local ctl = codeControl(name)
    if ctl then
      local okS, raw = pcall(function() return ctl.String end)
      if okS and type(raw) == "string" and raw ~= "" then
        raws[#raws + 1] = raw
        comps[#comps + 1] = name
      end
    end
  end
  if #raws == 0 then threeCache = { raws = nil, entry = nil }; return nil end

  -- parts must be numbered without gaps (threejs1, threejs2, ...); a gap would serve a broken file
  for i = 2, #comps do
    if (tonumber(comps[i]:match("%d+")) or 0) ~= (tonumber(comps[i - 1]:match("%d+")) or 0) + 1 then
      if not threeCache.warned then report("threejs: part missing between " .. comps[i - 1] .. " and " .. comps[i]) end
      threeCache = { raws = nil, entry = nil, warned = true }
      return nil
    end
  end

  -- unchanged since the last request?
  local c = threeCache
  if c.raws and #c.raws == #raws then
    local same = true
    for i = 1, #raws do if c.raws[i] ~= raws[i] then same = false; break end end
    if same then return c.entry end
  end

  threeCache = { raws = raws, entry = nil }   -- negative cache until parsed OK
  local file, chunks = nil, {}
  for i, raw in ipairs(raws) do
    local body = unwrapCode(raw)
    local f, b64 = body:match("^%s*([^,\r\n]+)%s*,(.*)$")
    if f then
      f = f:gsub("^%s+", ""):gsub("%s+$", "")
      if f:match("^[%w_%.%-]+%.m?js$") and (file == nil or file == f) then
        file = f
        chunks[#chunks + 1] = (b64:gsub("%s+", ""))
      else
        report("threejs: skipped " .. comps[i] .. " (bad or different file name)")
      end
    else
      report("threejs: skipped " .. comps[i] .. " (format: --[[ file.js, base64 ]]--)")
    end
  end
  if not file or #chunks == 0 then return nil end
  local ok, data = pcall(Crypto.Base64Decode, table.concat(chunks))
  if not ok or type(data) ~= "string" or #data == 0 then
    report("threejs: base64 decode failed (are all parts present and in order?)")
    return nil
  end
  threeCache.entry = { file = file, data = data, mime = "application/javascript; charset=utf-8", parts = #chunks }
  return threeCache.entry
end

function listAvailableControls()
  local list = {}
  for k in pairs(Controls) do
    if type(k) == "string" then list[#list + 1] = k end
  end
  table.sort(list)
  return list
end

-- Full info: names, raw text, source, available control names (config / debug)
function codeNames()
  local found = discoveredCodeNames()
  if found and #found > 0 then
    local filtered = applyCodeNameExclusions(found)
    return filtered, table.concat(filtered, ", "), "Component.GetComponents() (ExceptName filtered)", listAvailableControls()
  end
  local raw, src = getRawCodeName()
  local filtered = applyCodeNameExclusions(splitNames(raw or ""))
  return filtered, raw or "", src, listAvailableControls()
end

function currentScheme()
  local s = Controls.ConnectionType.String
  return (s == "ws" or s == "wss") and s or "wss"
end

-- Priority: exact file on disk > code controller > Embedded CodeName bundle
function getServedContent(route, base)
  -- Temporary v18-compatible test:
  -- Do not select extensionless files for browser delivery.
  local disk = readFile(base .. "/" .. route.name, MAX_FILE)
  if disk then return disk, "disk" end

  local ctrl = getControllerContent(route.control)
  if ctrl then return ctrl, "controller" end

  return embeddedCode(route.control), "embedded CodeName"
end

------------------------------------------------------------
-- API helpers
------------------------------------------------------------
local SNAPSHOT_FIELDS = {
  { key = "Type",      prop = "Type" },
  { key = "Value",     prop = "Value" },
  { key = "String",    prop = "String" },
  { key = "Bool",      prop = "Boolean" },
  { key = "Position",  prop = "Position" },
  { key = "Direction", prop = "Direction" },
}

function getProp(ctl, prop) return ctl[prop] end

function isControlObject(v)
  return type(v) == "table" or type(v) == "userdata"
end

function getControlSnapshot(ctl)
  local snap = {}
  for _, f in ipairs(SNAPSHOT_FIELDS) do
    local ok, v = pcall(getProp, ctl, f.prop)
    if ok then snap[f.key] = v end
  end
  return snap
end

-- Current values of every control of the given components
function collectComponents(names)
  local result = {}
  for _, compName in ipairs(names) do
    local comp = getComponent(compName)
    if not comp then
      result[#result + 1] = { Name = compName, controls = {}, error = "not found" }
    else
      local ctrls = {}
      local ok = pcall(function()
        for ctlName, ctl in pairs(comp) do
          if isControlObject(ctl) then
            local snap = getControlSnapshot(ctl)
            snap.Name = ctlName
            ctrls[#ctrls + 1] = snap
          end
        end
      end)
      if ok then
        result[#result + 1] = { Name = compName, controls = ctrls }
      else
        result[#result + 1] = { Name = compName, controls = {}, error = "iterate failed" }
      end
    end
  end
  return result
end

-- Choices of a combo box or enumerated control (any control type), or nil
function readChoices(ctl)
  local ok, list = pcall(getProp, ctl, "Choices")
  if not ok or type(list) ~= "table" or #list == 0 then return nil end
  local out = {}
  for _, c in ipairs(list) do out[#out + 1] = tostring(c) end
  return out
end

-- {"Comp":{"Ctl":["a","b"]}} for every control that has choices
function choicesJson(names)
  local comps = {}
  for _, compName in ipairs(names) do
    local entries = {}
    local comp = getComponent(compName)
    if comp then
      pcall(function()
        for ctlName, ctl in pairs(comp) do
          if isControlObject(ctl) then
            local list = readChoices(ctl)
            if list then
              entries[#entries + 1] = jsonString(ctlName) .. ":" .. jsonArray(list)
            end
          end
        end
      end)
    end
    comps[#comps + 1] = jsonString(compName) .. ":{" .. table.concat(entries, ",") .. "}"
  end
  return "{" .. table.concat(comps, ",") .. "}"
end

-- Vector (table) values: RTA / Responsalyzer / meters publish arrays through .Values
function readValues(ctl)
  local ok, v = pcall(getProp, ctl, "Values")
  if not ok or type(v) ~= "table" or #v == 0 then return nil end
  local out = {}
  for i = 1, #v do out[i] = tonumber(v[i]) or 0 end
  return out
end

function numArray(list)
  local parts = {}
  for i, v in ipairs(list) do
    if v ~= v or v == math.huge or v == -math.huge then v = 0 end
    parts[i] = string.format("%.2f", v)
  end
  return "[" .. table.concat(parts, ",") .. "]"
end

-- {"comps":{"Comp":{"ctl":[...]}},"inputs":[[...],[...]]}
function vectorsJson(names)
  local comps = {}
  for _, compName in ipairs(names) do
    local entries = {}
    local comp = getComponent(compName)
    if comp then
      pcall(function()
        for ctlName, ctl in pairs(comp) do
          if isControlObject(ctl) then
            local list = readValues(ctl)
            if list then entries[#entries + 1] = jsonString(ctlName) .. ":" .. numArray(list) end
          end
        end
      end)
    end
    comps[#comps + 1] = jsonString(compName) .. ":{" .. table.concat(entries, ",") .. "}"
  end
  -- Control Script input pins (RTA Frequencies / RMS Levels wired to Inputs[1] / Inputs[2])
  local pins = {}
  local okIn, inputs = pcall(function() return Controls.Inputs end)
  if okIn and type(inputs) == "table" then
    for i = 1, #inputs do
      local list = readValues(inputs[i])
      pins[#pins + 1] = list and numArray(list) or "[]"
    end
  end
  return '{"comps":{' .. table.concat(comps, ",") .. '},"inputs":[' .. table.concat(pins, ",") .. "]}"
end

-- Apply a write from the browser (HTTP API)
function setControlValue(compName, ctrlName, payload)
  local comp = getComponent(compName)
  if not comp then return false, "component not found: " .. compName end

  local okCtl, ctrl = pcall(function() return comp[ctrlName] end)
  if not okCtl or not ctrl then return false, "control not found: " .. compName .. "." .. ctrlName end

  local ok, err = pcall(function()
    if payload.Bool ~= nil then ctrl.Boolean = payload.Bool
    elseif payload.Boolean ~= nil then ctrl.Boolean = payload.Boolean
    elseif payload.String ~= nil then ctrl.String = payload.String
    elseif payload.Value ~= nil then
      -- Prefer the control's engineering value. For controls that expose only Position,
      -- fall back to the normalized Position supplied by the 3D knob/fader.
      local valueOk, valueErr = pcall(function() ctrl.Value = payload.Value end)
      if not valueOk then
        if payload.Position ~= nil then ctrl.Position = payload.Position else error(valueErr) end
      end
    elseif payload.Position ~= nil then ctrl.Position = payload.Position
    elseif payload.value ~= nil then
      local v = payload.value
      if type(v) == "boolean" then
        ctrl.Boolean = v
      elseif type(v) == "string" then
        ctrl.String = v
      elseif type(v) == "number" then
        local hasPos = false
        pcall(function() hasPos = (type(ctrl.Position) == "number") end)
        if hasPos then ctrl.Position = v else ctrl.Value = v end
      end
    else
      error("no value")
    end
  end)
  if not ok then return false, tostring(err) end
  return true
end

-- Saved panel layout (hidden items, widget settings, order, page settings).
-- The body is stored as-is (validated as JSON), never re-encoded.
-- A v11 visibility list is served as a fallback until the first layout is saved.
function handleLayout(sock, method, body, headOnly)
  if method == "POST" then
    if not browserEditEnabled() then
      fail(sock, "403 Forbidden", "Browser edit is disabled")
      return
    end
    if #body > MAX_LAYOUT then
      fail(sock, "413 Payload Too Large", "Too large")
      return
    end
    local ok, data = pcall(json.decode, body)
    if not ok or type(data) ~= "table" then
      fail(sock, "400 Bad Request", "Invalid JSON")
      return
    end
    ensureDir({ WEB_DIR_NAME })
    local saved, err = writeFirst(body, LAYOUT_FILE_MEDIA, LAYOUT_FILE_DESIGN)
    if not saved then
      fail(sock, "500 Internal Server Error", "Write failed: " .. tostring(err))
      return
    end
    send(sock, "200 OK", JSON_MIME, '{"ok":true}')
    return
  end

  local data = readFirst(LAYOUT_FILE_MEDIA, LAYOUT_FILE_DESIGN, LEGACY_LAYOUT_MEDIA, LEGACY_LAYOUT_DESIGN)
  if not data or data == "" then
    data = readFirst(HIDDEN_FILE_MEDIA, HIDDEN_FILE_DESIGN, LEGACY_HIDDEN_MEDIA, LEGACY_HIDDEN_DESIGN)
  end
  if not data or data == "" then data = "{}" end
  send(sock, "200 OK", JSON_MIME, data, headOnly)
end

-- 3D scene (records + GLB assets as base64). Stored as-is in its own file; only the opening brace is checked
-- so that a very large body is not decoded in memory.
-- Delete published models (s3d-*.glb) that the saved scene no longer references
function pruneModels(scene)
  local function prune(path)
    local ok, list = pcall(dir.get, path)
    for _, f in ipairs(ok and list or {}) do
      if f.type ~= "directory" and f.name:match("^s3d%-[%x]+%-%d+%.glb$") and not scene:find(f.name, 1, true) then
        os.remove(path .. "/" .. f.name)
        print("[WebServer] unused model removed: " .. path .. "/" .. f.name)
      end
    end
  end
  prune(ASSET_DIR)
  local base = resolveDir()
  if base then prune(base .. "/assets") end
end

function handleScene3d(sock, method, body, headOnly)
  if method == "POST" then
    if not browserEditEnabled() then
      fail(sock, "403 Forbidden", "Browser edit is disabled")
      return
    end
    if #body > MAX_LAYOUT then
      fail(sock, "413 Payload Too Large", "Too large")
      return
    end
    if not body:match("^%s*{") then
      fail(sock, "400 Bad Request", "Invalid JSON")
      return
    end
    ensureDir({ WEB_DIR_NAME })
    local saved, err = writeFirst(body, SCENE_FILE_MEDIA, SCENE_FILE_DESIGN)
    if not saved then
      fail(sock, "500 Internal Server Error", "Write failed: " .. tostring(err))
      return
    end
    pcall(pruneModels, body)
    send(sock, "200 OK", JSON_MIME, '{"ok":true}')
    return
  end
  local data = readFirst(SCENE_FILE_MEDIA, SCENE_FILE_DESIGN, LEGACY_SCENE_MEDIA, LEGACY_SCENE_DESIGN)
  if not data or data == "" then data = "{}" end
  send(sock, "200 OK", JSON_MIME, data, headOnly)
end

-- Which operating view the root page opens with: "2d" (default) or "3d"
function handleView(sock, method, body, headOnly)
  if method == "POST" then
    if not browserEditEnabled() then
      fail(sock, "403 Forbidden", "Browser edit is disabled")
      return
    end
    local ok, data = pcall(json.decode, body)
    if not ok or type(data) ~= "table" or (data.view ~= "2d" and data.view ~= "3d") or (data.mode ~= nil and data.mode ~= "2d" and data.mode ~= "3d" and data.mode ~= "both") then
      fail(sock, "400 Bad Request", "view must be 2d or 3d; mode must be 2d, 3d or both")
      return
    end
    local mode = data.mode or "both"
    local out = '{"view":"' .. data.view .. '","mode":"' .. mode .. '"}'
    ensureDir({ WEB_DIR_NAME })
    local saved, err = writeFirst(out, VIEW_FILE_MEDIA, VIEW_FILE_DESIGN)
    if not saved then
      fail(sock, "500 Internal Server Error", "Write failed: " .. tostring(err))
      return
    end
    send(sock, "200 OK", JSON_MIME, out)
    return
  end
  local data = readFirst(VIEW_FILE_MEDIA, VIEW_FILE_DESIGN, LEGACY_VIEW_MEDIA, LEGACY_VIEW_DESIGN)
  if not data or data == "" then data = '{"view":"2d","mode":"both"}' end
  send(sock, "200 OK", JSON_MIME, data, headOnly)
end

------------------------------------------------------------
-- Project package (ZIP Export / Import)
-- The browser builds and unpacks the ZIP. The Core only lists files, stages uploads and
-- commits them: backup first, then replace, and restore the backup if anything fails.
-- A commit runs inside one request handler, so no other request can save in the middle of it.
------------------------------------------------------------
local PROJECT = {
  json     = { "WebServerLayout.json", "WebServerScene3D.json", "WebServerView.json", "WebServerHidden.json" },
  required = { "WebServerLayout.json", "WebServerScene3D.json", "WebServerView.json" },
  stage    = "import-stage",
  backup   = "backup",
  keep     = 2   -- number of backups kept
}

function isProjectJsonName(name)
  for _, n in ipairs(PROJECT.json) do
    if n == name then return true end
  end
  return false
end

-- Asset names: ASCII letters, digits, "_", "-", "."; no leading dot
function isAssetName(name)
  return type(name) == "string" and #name <= 120 and name:match("^[%w_%-][%w%._%-]*$") ~= nil
end

-- Both candidate locations of a project JSON file (same order as writeFirst / readFirst)
function projectJsonPaths(name)
  return "media/" .. WEB_DIR_NAME .. "/" .. name, "design/" .. WEB_DIR_NAME .. "/" .. name
end

-- Set of file names (not directories) in a folder
function listFileSet(path)
  local set = {}
  local ok, list = pcall(dir.get, path)
  for _, f in ipairs(ok and list or {}) do
    if f.type ~= "directory" then set[f.name] = true end
  end
  return set
end

function copyFile(src, dst)
  local data = readFile(src)
  if not data then return false, "cannot read " .. src end
  local ok, err = writeFile(dst, data)
  if not ok then return false, "cannot write " .. dst .. ": " .. tostring(err) end
  return true
end

-- Keep only the newest PROJECT.keep backups
function pruneBackups()
  local root = WEB_DIR .. "/" .. PROJECT.backup
  local ok, list = pcall(dir.get, root)
  if not ok or not list then return end
  local names = {}
  for _, f in ipairs(list) do
    if f.type == "directory" then names[#names + 1] = f.name end
  end
  table.sort(names)
  while #names > PROJECT.keep do
    pcall(removeTree, root .. "/" .. table.remove(names, 1))
  end
end

-- Replace the whole project with the staged files. Returns true, backupName | false, message
function commitProject(spec)
  local stageDir = WEB_DIR .. "/" .. PROJECT.stage
  local stagedJson, stagedAssets = {}, {}
  for _, n in ipairs(spec.files or {}) do
    if not isProjectJsonName(n) then return false, "Invalid file name: " .. tostring(n) end
    stagedJson[n] = true
  end
  for _, n in ipairs(spec.assets or {}) do
    if not isAssetName(n) then return false, "Invalid asset name: " .. tostring(n) end
    stagedAssets[n] = true
  end
  for _, n in ipairs(PROJECT.required) do
    if not stagedJson[n] then return false, "Missing required file: " .. n end
  end
  local haveJson, haveAssets = listFileSet(stageDir), listFileSet(stageDir .. "/assets")
  for n in pairs(stagedJson) do
    if not haveJson[n] then return false, "Staged file is missing: " .. n end
  end
  for n in pairs(stagedAssets) do
    if not haveAssets[n] then return false, "Staged asset is missing: " .. n end
  end

  -- Backup of the current project (nothing is changed if this fails)
  local okDate, stamp = pcall(os.date, "%Y%m%d-%H%M%S")
  if not okDate or not stamp then stamp = tostring(os.time()) end
  if not ensureDir({ WEB_DIR_NAME, PROJECT.backup, stamp, "assets" }) then return false, "Could not create the backup folder" end
  local bdir = WEB_DIR .. "/" .. PROJECT.backup .. "/" .. stamp
  local function backupFailed(msg)
    pcall(removeTree, bdir)
    return false, msg
  end
  for _, n in ipairs(PROJECT.json) do
    local m, d = projectJsonPaths(n)
    local cur = readFirst(m, d)
    if cur then
      local ok, err = writeFile(bdir .. "/" .. n, cur)
      if not ok then return backupFailed("Backup failed: " .. tostring(err)) end
    end
  end
  local oldAssets, backed = listFileSet(ASSET_DIR), {}
  for n in pairs(oldAssets) do
    if isAssetName(n) then
      local ok, err = copyFile(ASSET_DIR .. "/" .. n, bdir .. "/assets/" .. n)
      if not ok then return backupFailed("Backup failed: " .. tostring(err)) end
      backed[n] = true
    end
  end

  -- Put the backed-up state back
  local function restore()
    local failures = 0
    for _, n in ipairs(PROJECT.json) do
      local m, d = projectJsonPaths(n)
      local b = readFile(bdir .. "/" .. n)
      if b then
        if not writeFirst(b, m, d) then failures = failures + 1 end
      else
        pcall(os.remove, m)
        pcall(os.remove, d)
      end
    end
    for n in pairs(stagedAssets) do
      if not backed[n] then pcall(os.remove, ASSET_DIR .. "/" .. n) end
    end
    for n in pairs(backed) do
      if not copyFile(bdir .. "/assets/" .. n, ASSET_DIR .. "/" .. n) then failures = failures + 1 end
    end
    return failures == 0
  end

  local applied, applyErr = pcall(function()
    for _, n in ipairs(PROJECT.json) do
      local m, d = projectJsonPaths(n)
      if stagedJson[n] then
        local data = readFile(stageDir .. "/" .. n)
        if not data then error("cannot read staged " .. n, 0) end
        local ok, err = writeFirst(data, m, d)
        if not ok then error("cannot write " .. n .. ": " .. tostring(err), 0) end
      else
        -- Optional file that is not in the package (WebServerHidden.json)
        pcall(os.remove, m)
        pcall(os.remove, d)
      end
    end
    for n in pairs(stagedAssets) do
      local ok, err = copyFile(stageDir .. "/assets/" .. n, ASSET_DIR .. "/" .. n)
      if not ok then error(err, 0) end
    end
    for n in pairs(oldAssets) do
      if isAssetName(n) and not stagedAssets[n] then pcall(os.remove, ASSET_DIR .. "/" .. n) end
    end
  end)
  if not applied then
    local restored = restore()
    return false, tostring(applyErr) .. (restored and " (previous project restored)"
      or " (restore incomplete, backup is in " .. WEB_DIR_NAME .. "/" .. PROJECT.backup .. "/" .. stamp .. ")")
  end

  pcall(removeTree, stageDir)
  pcall(pruneBackups)
  return true, stamp
end

-- /api/project/*  (the Token file is never read, written or exported)
function handleProject(sock, method, path, body, headOnly)
  -- Every asset file, including ones that the image list does not show
  if path == "/api/project/assets" and method == "GET" then
    local names, skipped, seen = {}, {}, {}
    local function scan(p)
      local ok, list = pcall(dir.get, p)
      for _, f in ipairs(ok and list or {}) do
        if f.type ~= "directory" and not seen[f.name] then
          seen[f.name] = true
          if isAssetName(f.name) then names[#names + 1] = f.name else skipped[#skipped + 1] = f.name end
        end
      end
    end
    scan(ASSET_DIR)
    local base = resolveDir()
    if base then scan(base .. "/assets") end
    table.sort(names)
    table.sort(skipped)
    send(sock, "200 OK", JSON_MIME, '{"assets":' .. jsonArray(names) .. ',"skipped":' .. jsonArray(skipped) .. "}", headOnly)
    return
  end

  if path == "/api/project/hidden" and method == "GET" then
    local data = readFirst(HIDDEN_FILE_MEDIA, HIDDEN_FILE_DESIGN, LEGACY_HIDDEN_MEDIA, LEGACY_HIDDEN_DESIGN)
    if not data or data == "" then
      fail(sock, "404 Not Found", "No hidden file", headOnly)
      return
    end
    send(sock, "200 OK", JSON_MIME, data, headOnly)
    return
  end

  if method ~= "POST" then
    fail(sock, "404 Not Found", "Not found: " .. path, headOnly)
    return
  end
  if not browserEditEnabled() then
    fail(sock, "403 Forbidden", "Browser edit is disabled")
    return
  end
  local stageDir = WEB_DIR .. "/" .. PROJECT.stage

  -- Stage one file: /api/project/stage/file/<WebServer*.json> or /api/project/stage/asset/<name>
  local kind, name = path:match("^/api/project/stage/(%a+)/([^/]+)$")
  if kind then
    local dst
    if kind == "file" and isProjectJsonName(name) then
      if not body:match("^%s*{") then
        fail(sock, "400 Bad Request", "Invalid JSON")
        return
      end
      dst = stageDir .. "/" .. name
    elseif kind == "asset" and isAssetName(name) then
      dst = stageDir .. "/assets/" .. name
    else
      fail(sock, "400 Bad Request", "Invalid file name")
      return
    end
    if #body == 0 then
      fail(sock, "400 Bad Request", "Empty file")
      return
    end
    if not ensureDir({ WEB_DIR_NAME, PROJECT.stage, "assets" }) then
      fail(sock, "500 Internal Server Error", "Could not create the staging folder")
      return
    end
    local ok, err = writeFile(dst, body)
    if not ok then
      fail(sock, "500 Internal Server Error", "Write failed: " .. tostring(err))
      return
    end
    send(sock, "200 OK", JSON_MIME, '{"ok":true}')
    return
  end

  if path == "/api/project/abort" then
    pcall(removeTree, stageDir)
    send(sock, "200 OK", JSON_MIME, '{"ok":true}')
    return
  end

  if path == "/api/project/commit" then
    local ok, spec = pcall(json.decode, body)
    if not ok or type(spec) ~= "table" then
      fail(sock, "400 Bad Request", "Invalid JSON")
      return
    end
    local done, info = commitProject(spec)
    if not done then
      print("[WebServer] project import failed: " .. tostring(info))
      fail(sock, "500 Internal Server Error", tostring(info))
      return
    end
    print("[WebServer] project imported (backup " .. WEB_DIR .. "/" .. PROJECT.backup .. "/" .. info .. ")")
    send(sock, "200 OK", JSON_MIME, '{"ok":true,"backup":' .. jsonString(info) .. "}")
    return
  end

  fail(sock, "404 Not Found", "Not found: " .. path)
end

function configJson()
  local list, raw, src, avail = codeNames()
  return string.format(
    '{"scheme":%s,"authRequired":%s,"emulating":%s,"browserEdit":%s,"components":%s,"raw":%s,"source":%s,"availableControls":%s}',
    jsonString(currentScheme()),
    tostring(REQUIRE_LOGIN and not System.IsEmulating),
    tostring(System.IsEmulating and true or false),
    tostring(browserEditEnabled()),
    jsonArray(list),
    jsonString(raw),
    jsonString(src or ""),
    jsonArray(avail))
end

-- One value of a query string (names are plain ASCII, so no URL decoding is needed)
function queryValue(query, key)
  return query:match("^" .. key .. "=([^&]*)") or query:match("&" .. key .. "=([^&]*)")
end

-- Optional ?names=A,B filter; the result is always limited to the configured CodeNames
function filterNames(allowed, query)
  local raw = queryValue(query, "names")
  if not raw then return allowed end
  local want = {}
  for n in raw:gmatch("[^,]+") do want[n] = true end
  local out = {}
  for _, n in ipairs(allowed) do
    if want[n] then out[#out + 1] = n end
  end
  return out
end

-- Writes are only accepted for components listed in CodeName
function isConfiguredName(name)
  for _, n in ipairs(codeNameList()) do
    if n == name then return true end
  end
  return false
end

------------------------------------------------------------
-- Request router
------------------------------------------------------------
------------------------------------------------------------
-- Ceiling mic bridge (browsers cannot open raw TCP / UDP)
--   Shure MXA9xx: command strings, TCP 2202
--   Sennheiser TCC2: SSC (JSON), UDP 45
------------------------------------------------------------
MicSessions = {}
MIC_IDLE, MIC_MAX = 8, 8   -- close a session when no browser asks for it

function micClose(key)
  local s = MicSessions[key]
  if not s then return end
  MicSessions[key] = nil
  s.poll:Stop()
  if s.tcp then
    -- Put the report rate back if this script changed it
    if s.restore then pcall(function() s.tcp:Write(string.format("< SET TALKER_POSITION_RATE %05d >", s.restore)) end) end
    s.tcp.EventHandler = nil
    pcall(function() s.tcp:Disconnect() end)
  end
  if s.udp then s.udp.Data = nil; pcall(function() s.udp:Close() end) end
end

function micShureMessage(s, msg)
  local rate = tonumber(msg:match("REP%s+TALKER_POSITION_RATE%s+(%d+)"))
  if rate and not s.restore and (rate == 0 or rate > 500) then
    s.restore = rate
    s.tcp:Write("< SET TALKER_POSITION_RATE 00200 >")
  end
  local list = msg:match("SAMPLE%s+TALKER_POSITIONS%s+(.*)")
  if not list then return end
  local n, out = {}, {}
  for v in list:gmatch("-?%d+") do n[#n + 1] = tonumber(v) end
  -- Each set: lobe, coverage area, x, y, z (cm), reserved
  for i = 1, #n - 5, 6 do
    out[#out + 1] = { id = n[i], x = n[i + 2] / 100, y = n[i + 3] / 100, z = n[i + 4] / 100 }
  end
  s.talkers, s.at = out, Timer.Now()
end

function micOpen(key, kind, ip)
  local s = { seen = Timer.Now(), at = 0, talkers = {}, status = "connecting", buf = "" }
  MicSessions[key] = s
  if kind == "shure" then
    s.tcp = TcpSocket.New()
    s.tcp.ReadTimeout, s.tcp.ReconnectTimeout = 0, 5
    s.tcp.EventHandler = function(sock, event)
      if event == TcpSocket.Events.Connected then
        s.status, s.buf = "connected", ""
        sock:Write("< GET TALKER_POSITION_RATE >")
      elseif event == TcpSocket.Events.Data then
        s.buf = s.buf .. (sock:Read(sock.BufferLength) or "")
        for msg in s.buf:gmatch("<([^<>]*)>") do micShureMessage(s, msg) end
        s.buf = (s.buf:match("(<[^<>]*)$") or ""):sub(1, 2000)   -- keep the unfinished part
      elseif event ~= TcpSocket.Events.Reconnect then
        s.status = "disconnected"
      end
    end
    s.tcp:Connect(ip, 2202)
  else
    s.udp = UdpSocket.New()
    s.udp:Open()
    s.status = "waiting for reply"
    s.udp.Data = function(_, packet)
      if packet.Address ~= ip then return end
      local ok, msg = pcall(json.decode, packet.Data)
      local m = ok and type(msg) == "table" and msg.m
      if not m or not m.beam then return end
      s.status, s.at = "connected", Timer.Now()
      s.az, s.el = tonumber(m.beam.azimuth), tonumber(m.beam.elevation)
      s.peak = m.in1 and tonumber(m.in1.peak)
    end
  end
  s.poll = Timer.New()
  s.poll.EventHandler = function()
    if Timer.Now() - s.seen > MIC_IDLE then micClose(key); return end
    if s.udp then
      if Timer.Now() - s.at > 3 then s.status = "waiting for reply" end
      s.udp:Send(ip, 45, '{"m":{"beam":{"azimuth":null,"elevation":null},"in1":{"peak":null}}}')
    end
  end
  s.poll:Start(0.2)
  return s
end

-- Only private IPv4 addresses are accepted
function micValidIp(ip)
  local a, b, c, d = ip:match("^(%d+)%.(%d+)%.(%d+)%.(%d+)$")
  a, b, c, d = tonumber(a), tonumber(b), tonumber(c), tonumber(d)
  if not a or a > 255 or b > 255 or c > 255 or d > 255 then return false end
  return a == 10 or (a == 192 and b == 168) or (a == 172 and b >= 16 and b <= 31) or (a == 169 and b == 254)
end

function handleMic(sock, query, headOnly)
  local kind = query:match("type=(%w+)")
  local ip = query:match("ip=([%d%.]+)") or ""
  if (kind ~= "shure" and kind ~= "tcc2") or not micValidIp(ip) then
    fail(sock, "400 Bad Request", "Invalid type or ip", headOnly)
    return
  end
  local key = kind .. ":" .. ip
  local s = MicSessions[key]
  if not s then
    local count = 0
    for _ in pairs(MicSessions) do count = count + 1 end
    if count >= MIC_MAX then fail(sock, "503 Service Unavailable", "Too many microphones", headOnly); return end
    s = micOpen(key, kind, ip)
  end
  s.seen = Timer.Now()
  local age = Timer.Now() - s.at
  local out = { status = s.status }
  if kind == "shure" then
    if age < 1.5 and #s.talkers > 0 then out.talkers = s.talkers end
  elseif age < 1.5 then
    out.az, out.el, out.peak = s.az, s.el, s.peak
  end
  send(sock, "200 OK", JSON_MIME, json.encode(out), headOnly)
end

function serve(sock, request, body)
  local method, target, version = request:match("^(%u+) ([^ ]+) (HTTP/%d%.%d)\r\n")
  if not method or (version ~= "HTTP/1.1" and version ~= "HTTP/1.0") then
    fail(sock, "400 Bad Request", "Invalid request")
    return
  end
  local headOnly = (method == "HEAD")
  if method ~= "GET" and method ~= "POST" and not headOnly then
    fail(sock, "405 Method Not Allowed", "GET/HEAD/POST only")
    return
  end

  local path    = target:match("^[^?]*")
  local query   = target:match("%?(.*)$") or ""
  local headers = parseHeaders(request:match("^(.-)\r\n\r\n") or request)

  -- Open endpoints (no auth)
  if path == "/health" then
    send(sock, "200 OK", TEXT_MIME, "OK\n", headOnly)
    return
  end
  if path == "/version" then
    send(sock, "200 OK", TEXT_MIME, contentVersion, headOnly)
    return
  end
  if path == "/config.json" then
    send(sock, "200 OK", JSON_MIME, configJson(), headOnly)
    return
  end

  -- Auth gate: token must be set on a real Core; the login prompt is optional
  if not System.IsEmulating then
    if not tokenValue then
      fail(sock, "403 Forbidden", "Token not set. Enter it in the Token control of the Text Controller.", headOnly)
      return
    end
    if REQUIRE_LOGIN and not authorized(headers) then
      fail(sock, "401 Unauthorized", "Auth required", headOnly,
        'WWW-Authenticate: Basic realm="Q-SYS Web", charset="UTF-8"\r\n')
      return
    end
  end

  -- API endpoints
  if path == "/api/token" and method == "GET" then
    -- The browser uses this as the QRWC API key (only reachable after the auth gate)
    local token = System.IsEmulating and "" or tokenValue
    send(sock, "200 OK", JSON_MIME, '{"token":' .. jsonString(token) .. "}", headOnly)
    return
  end

  if path == "/api/mic" and method == "GET" then
    handleMic(sock, query, headOnly)
    return
  end

  if path == "/api/debug" then
    local list, raw, src, avail = codeNames()
    local info = { components = list, raw = raw, source = src, availableControls = avail, dir = (resolveDir() or "invalid") }
    send(sock, "200 OK", JSON_MIME, json.encode(info), headOnly)
    return
  end

  if path == "/api/components" and method == "GET" then
    local result = collectComponents(filterNames(codeNameList(), query))
    local out = "[]"   -- keep an empty result as an array for the browser
    if #result > 0 then
      local ok, enc = pcall(json.encode, result)
      if not ok then fail(sock, "500 Internal Server Error", "Encode failed: " .. tostring(enc)); return end
      out = enc
    end
    send(sock, "200 OK", JSON_MIME, out, headOnly)
    return
  end

  if path == "/api/choices" and method == "GET" then
    send(sock, "200 OK", JSON_MIME, choicesJson(codeNameList()), headOnly)
    return
  end

  if path == "/api/vectors" and method == "GET" then
    send(sock, "200 OK", JSON_MIME, vectorsJson(filterNames(codeNameList(), query)), headOnly)
    return
  end

  if path == "/api/set" and method == "POST" then
    local ok, data = pcall(json.decode, body or "")
    if not ok or type(data) ~= "table" then
      fail(sock, "400 Bad Request", "Invalid JSON")
      return
    end
    local compName = data.component or data.comp
    local ctrlName = data.control or data.ctrl
    if not compName or not ctrlName then
      fail(sock, "400 Bad Request", "missing comp/ctrl")
      return
    end
    if not isConfiguredName(compName) then
      fail(sock, "403 Forbidden", "Component not in CodeName list")
      return
    end
    local done, err = setControlValue(compName, ctrlName, data)
    if not done then
      fail(sock, "404 Not Found", tostring(err))
      return
    end
    -- No bumpVersion() here: it made every connected page reload after each write
    send(sock, "200 OK", JSON_MIME, '{"ok":true}', headOnly)
    return
  end

  -- Icon fonts from fontN code components
  if path == "/api/fonts" and method == "GET" then
    local ok, js = pcall(json.encode, { fonts = fontList() })
    send(sock, "200 OK", JSON_MIME, ok and js or '{"fonts":[]}', headOnly)
    return
  end
  if path:match("^/fonts/") and (method == "GET" or headOnly) then
    local file = path:match("^/fonts/([%w_%.%- ]+)$")
    local e = file and findFontByFile((file:gsub("%%20", " ")))
    if not e then
      fail(sock, "404 Not Found", "Font not found", headOnly)
      return
    end
    send(sock, "200 OK", e.mime, e.data, headOnly)
    return
  end

  if path:sub(1, 13) == "/api/project/" then
    handleProject(sock, method, path, body or "", headOnly)
    return
  end

  -- Three.js bundle from threejsN code components (offline 3D). Missing -> falls through to the static dir.
  if path:match("^/vendor/") and (method == "GET" or headOnly) then
    local file = path:match("^/vendor/([%w_%.%-]+)$")
    local e = file and loadThreeBundle()
    if e and e.file == file then
      send(sock, "200 OK", e.mime, e.data, headOnly, "Cache-Control: public, max-age=86400\r\n")
      return
    end
  end

  if path == "/api/layout" and (method == "GET" or method == "POST") then
    handleLayout(sock, method, body or "", headOnly)
    return
  end

  if path == "/api/scene3d" and (method == "GET" or method == "POST") then
    handleScene3d(sock, method, body or "", headOnly)
    return
  end
  if path == "/api/view" and (method == "GET" or method == "POST") then
    handleView(sock, method, body or "", headOnly)
    return
  end

  -- List uploaded images so the editor can reuse them
  if path == "/api/assets" and method == "GET" then
    local names, seen = {}, {}
    local function scan(path)
      local ok, list = pcall(dir.get, path)
      for _, f in ipairs(ok and list or {}) do
        if f.type ~= "directory" and not seen[f.name] and getMime(f.name):match("^image/") then
          seen[f.name] = true
          names[#names + 1] = f.name
        end
      end
    end
    scan(ASSET_DIR)
    local base = resolveDir()
    if base then scan(base .. "/assets") end
    table.sort(names)
    send(sock, "200 OK", JSON_MIME, jsonArray(names), headOnly)
    return
  end

  -- Browser editor image uploads are stored as ordinary Core assets, not in the layout JSON.
  if path:match("^/api/assets/") and method == "POST" then
    if not browserEditEnabled() then
      fail(sock, "403 Forbidden", "Browser edit is disabled")
      return
    end
    local name = path:match("^/api/assets/([%w%._%-]+)$")
    local ext = name and name:match("%.([^.]+)$")
    ext = ext and ext:lower() or ""
    if not name or not (ext == "png" or ext == "jpg" or ext == "jpeg" or ext == "gif" or ext == "webp" or ext == "svg"
      or ext == "glb" or ext == "ttf" or ext == "otf" or ext == "woff" or ext == "woff2") then   -- fonts for 3D UI text
      fail(sock, "400 Bad Request", "Invalid image filename")
      return
    end
    if not body or #body == 0 or #body > MAX_FILE then
      fail(sock, "413 Payload Too Large", "Image must be between 1 byte and 1 MB")
      return
    end
    if not ensureDir({ WEB_DIR_NAME, "assets" }) then
      fail(sock, "500 Internal Server Error", "Could not create assets directory")
      return
    end
    local ok, err = writeFile(ASSET_DIR .. "/" .. name, body)
    if not ok then
      fail(sock, "500 Internal Server Error", "Image write failed: " .. tostring(err))
      return
    end
    print("[WebServer] asset saved: " .. ASSET_DIR .. "/" .. name)
    send(sock, "200 OK", JSON_MIME, '{"ok":true,"url":"/assets/' .. name .. '"}')
    return
  end

  -- Static files
  local base, reason = resolveDir()
  if not base then
    fail(sock, "500 Internal Server Error", "Invalid Dir: " .. tostring(reason), headOnly)
    return
  end

  local route = ROUTES[path]
  if route then
    local content, src = getServedContent(route, base)
    if #content > MAX_FILE then
      fail(sock, "500 Internal Server Error", "File too large", headOnly)
      return
    end
    -- Inject the live-reload poller into the served page
    if route == FILE_MAP[1] and liveReloadEnabled() then content = injectLiveReload(content) end
    send(sock, "200 OK", route.mime, content, headOnly, "X-Source: " .. src .. "\r\n")
    return
  end

  local clean = path:gsub("^/+", "")
  if clean:find("..", 1, true) or clean:find("//", 1, true) or clean:find(string.char(92), 1, true) then
    fail(sock, "400 Bad Request", "Invalid path", headOnly)
    return
  end
  if clean == "" then clean = "index.html" end

  local asset = clean:match("^assets/([%w%._%-]+)$")
  local data = asset and (readFile(ASSET_DIR .. "/" .. asset, MAX_FILE) or readFile(BASE_DIR .. "/WebServerAssets/" .. asset, MAX_FILE)) or readFile(base .. "/" .. clean, MAX_FILE)
  if not data then
    fail(sock, "404 Not Found", "Not found: " .. path, headOnly)
    return
  end
  if #data > MAX_FILE then
    fail(sock, "500 Internal Server Error", "File too large", headOnly)
    return
  end
  local mime = getMime(clean)
  if mime:find("text/html", 1, true) and liveReloadEnabled() then data = injectLiveReload(data) end
  -- SVG: no scripts when opened directly (still renders normally inside <img>)
  local extra = clean:lower():match("%.svg$")
    and "Content-Security-Policy: sandbox; default-src 'none'; style-src 'unsafe-inline'; img-src data:\r\n" or nil
  send(sock, "200 OK", mime, data, headOnly, extra)
end

------------------------------------------------------------
-- Socket server
------------------------------------------------------------
function onSocket(sock, event)
  local c = WebClients[sock]
  if not c then return end

  if event == TcpSocket.Events.Data then
    if c.sent then return end

    local avail = sock.BufferLength
    if c.size + avail > MAX_HEADER + math.max(MAX_FILE, MAX_LAYOUT) then
      fail(sock, "431 Header Too Large", "Header too large")
      return
    end
    -- Collect chunks and join once (repeated concatenation is O(n^2))
    local chunk = sock:Read(avail) or ""
    c.chunks[#c.chunks + 1] = chunk
    c.size = c.size + #chunk

    if not c.need then
      local head = table.concat(c.chunks)
      c.chunks = { head }
      local hdrEnd = head:find("\r\n\r\n", 1, true)
      if not hdrEnd then return end
      c.header = head:sub(1, hdrEnd + 3)
      local len = 0
      if c.header:match("^(%u+) ") == "POST" then
        len = tonumber(c.header:lower():match("content%-length:%s*(%d+)")) or 0
      end
      c.bodyLen = len
      c.need = hdrEnd + 3 + len
    end
    if c.size < c.need then return end

    local request = table.concat(c.chunks)
    c.chunks = {}
    local header = c.header
    local body = c.bodyLen > 0 and request:sub(#header + 1, c.need) or ""

    local ok, prob = pcall(function() serve(sock, header, body) end)
    if not ok then
      print("[WebServer] err: " .. tostring(prob))
      fail(sock, "500 Internal Server Error", "Error")
    end

  elseif event == TcpSocket.Events.Closed
      or event == TcpSocket.Events.Error
      or event == TcpSocket.Events.Timeout then
    disconnect(sock)
  end
end

function onConnect(sock)
  local count = 0
  for _ in pairs(WebClients) do count = count + 1 end
  if count >= MAX_CLIENTS then
    pcall(function() sock:Disconnect() end)
    return
  end
  WebClients[sock] = { chunks = {}, size = 0, sent = false }
  sock.ReadTimeout  = 10
  sock.WriteTimeout = 10
  sock.EventHandler = onSocket
end

function stopServer()
  local server = WebServer
  WebServer = nil
  if server then
    pcall(function() server.EventHandler = nil end)
    pcall(function() server:Close() end)
  end
  for sock in pairs(WebClients) do disconnect(sock) end
  collectgarbage()
end

------------------------------------------------------------
-- Startup helpers
------------------------------------------------------------

-- Fill missing Code controllers from Embedded CodeName.

function autoSyncControllers()
  local synced = {}
  for _, e in ipairs(FILE_MAP) do
    -- Migrate legacy unwrapped controller text
    local mctl = codeControl(e.control)
    local rawText = mctl and (mctl.String or "") or ""
    if rawText ~= "" and not isWrapped(rawText) then mctl.String = wrapCode(rawText) end
    local cur = getControllerContent(e.control)
    local needsUpdate = (not cur) --local needsUpdate = (not cur) or (not cur:find(CURRENT_VERSION, 1, true))
    if needsUpdate and setControllerContent(e.control, embeddedCode(e.control)) then
      synced[#synced + 1] = e.name
    end
  end
  if #synced > 0 then
    report("Auto-synced controllers to " .. CURRENT_VERSION .. ": " .. table.concat(synced, ", "))
  end
end

-- Write only the files that do not exist yet. A file that already exists is never replaced.
function seedFiles()
  local base, segments = resolveDir()
  if not base then report(segments); return end
  if not ensureDir(segments) then report("Could not create dir: " .. base); return end

  local seeded = {}
  for _, e in ipairs(FILE_MAP) do
    local full = base .. "/" .. e.name
    if readCoreFile(base, e) == nil then
      local ctrlContent = getControllerContent(e.control)
      local toWrite = ctrlContent or embeddedCode(e.control)
      local src = ctrlContent and "controller" or "embedded CodeName"
      if toWrite == "" then
        report("Seed skipped: no content in embedded CodeName or " .. e.control .. " controller")
      else
      local ok, err = writeFile(full, toWrite)
      if ok then
        seeded[#seeded + 1] = e.name .. " (" .. src .. ")"
        local ctl = codeControl(e.control)
        if ctl and (ctl.String or "") == "" then ctl.String = wrapCode(toWrite) end
      else
        report("Write failed " .. full .. ": " .. tostring(err))
      end
    end
  end
  end
  if #seeded > 0 then report("Seeded files in " .. base .. ": " .. table.concat(seeded, ", ")) end
end

-- Listen on port (optionally on a specific IP); returns true or false, error
function tryListen(srv, port, ip)
  local ok, res
  if ip then
    ok, res = pcall(function() return srv:Listen(port, ip) end)
    if not ok and tostring(res):lower():find("bad argument") then
      ok, res = pcall(function() return srv:Listen(port) end)
    end
  else
    ok, res = pcall(function() return srv:Listen(port) end)
  end
  if ok and not res then return true end
  return false, res
end

function startServer()
  stopServer()
  local port = math.floor(Controls.Port.Value)
  if port < 1 or port > 65535 then
    report("Invalid port " .. port)
    Controls.Run.Boolean = false
    return
  end

  server = TcpSocketServer.New()
  server.EventHandler = onConnect

  local bound, lastErr = false, nil
  if System.IsEmulating then
    -- Emulation: listen on all interfaces for LAN access
    local attempts = {
      { ip = nil, label = "0.0.0.0:" .. port },
    }
    for _, a in ipairs(attempts) do
      local ok, err = tryListen(server, port, a.ip)
      if ok then
        bound = true
        report("Emulation bind " .. a.label)
        break
      end
      lastErr = lastErr or err
    end
  else
    local ok, err = tryListen(server, port, nil)
    if ok then bound = true else lastErr = err end
  end

  if not bound then
    report("Listen failed " .. port .. ": " .. tostring(lastErr))
    pcall(function() server:Close() end)
    Controls.Run.Boolean = false
    return
  end

  WebServer = server
  local base = resolveDir() or "(invalid)"
  local access = "open (emulation)"
  if not System.IsEmulating then
    access = tokenValue and "token required" or "token NOT SET"
  end
  local _, raw, src = codeNames()
  report("OK Listening Port : " .. port .. " \n root: " .. base .. " \n access: " .. access ..
    " \n Code Name Target = \n│" .. (raw or "none") .. "│")
end

function runStart()
  bumpVersion()
  persistToken()

  local base, segments = resolveDir()
  if not base then
    report("Run failed: " .. tostring(segments))
    return
  end
  -- Existing Core directory: run without seeding or overwriting files
  if dir.get(base) ~= nil then startServer() return end
  -- Missing directory: restore source from embedded CodeName.
  for _, e in ipairs(FILE_MAP) do
    local source = embeddedCode(e.control)
    if source == "" then
      report("Run failed: embedded CodeName has no source for " .. e.name)
      return
    end
    local ctl = codeControl(e.control)
    if ctl then
      ctl.String = wrapCode(source)
    else
      report("Run failed: controller not found: " .. e.control)
      return
    end
  end
  -- Create the directory and upload the embedded defaults
  if not ensureDir(segments) then
    report("Run failed: could not create dir: " .. base)
    return
  end

  for _, e in ipairs(FILE_MAP) do
    local path = base .. "/" .. e.name
    local ctl = codeControl(e.control)
    local ok, err = writeFile(path, getControllerContent(e.control) or embeddedCode(e.control))

    if not ok then
      report("Run failed: write " .. path .. ": " .. tostring(err))
      return
    end
  end

  report("Run: embedded defaults uploaded to " .. base)
  bumpVersion()
  startServer()
end

initializeEmbeddedBundle()

------------------------------------------------------------
-- Control handlers
------------------------------------------------------------
Controls.Run.EventHandler = function()
  if Controls.Run.Boolean then
    runStart()
  else
    stopServer()
    report("Initializing Stopped")
  end
  applyLocks()
end

Controls.Port.EventHandler = function()
  if Controls.Run.Boolean then startServer() end
end

-- OverwriteDefault: replace code controllers with embedded defaults
Controls.OverwriteDefault.EventHandler = function()
  local written, failed = {}, {}

  for _, e in ipairs(FILE_MAP) do
    local ctl = codeControl(e.control)

    local source = embeddedCode(e.control)
    if not ctl then
      failed[#failed + 1] = e.name .. " (no component)"
    elseif source == "" then
      failed[#failed + 1] = e.name .. " (missing in embedded CodeName)"
    else
      ctl.String = wrapCode(source)
      written[#written + 1] = e.name
    end
  end

  if #failed > 0 then
    report("OverwriteDefault failed: " .. table.concat(failed, ", "))
  else
    report("OverwriteDefault: controllers replaced [" ..
      table.concat(written, ", ") .. "]")
  end
end

-- Edit: load Core files when present; otherwise load embedded defaults
Controls.Edit.EventHandler = function()
  local base, reason = resolveDir()
  if not base then report(reason); return end

  local dirExists = dir.get(base) ~= nil
  local loaded, defaults, failed = {}, {}, {}

  for _, e in ipairs(FILE_MAP) do
    local ctl = codeControl(e.control)

    if not ctl then
      failed[#failed + 1] = e.name .. " (no comp)"
    else
      local data, found

      if dirExists then
        data, found = readCoreFile(base, e)
      end

      if data and data ~= "" then
        ctl.String = wrapCode(data)
        loaded[#loaded + 1] = found
      else
        local source = embeddedCode(e.control)
        if source ~= "" then
          ctl.String = wrapCode(source)
          defaults[#defaults + 1] = e.name
        else
          failed[#failed + 1] = e.name .. " (missing in embedded CodeName)"
        end
      end
    end
  end

  local msg = "Edit: " .. base .. (dirExists and "" or " (no dir)")
    .. " | default [" .. table.concat(defaults, ", ") .. "]"
    .. " | from Core [" .. table.concat(loaded, ", ") .. "]"
    .. " | failed [" .. table.concat(failed, ", ") .. "]"

  if dirExists and #loaded < #FILE_MAP then
    local names = {}
    for _, f in ipairs(dir.get(base) or {}) do
      names[#names + 1] = f.name
    end
    msg = msg .. " | files in dir [" .. table.concat(names, ", ") .. "]"
  end

  report(msg)
end

-- Upload: write the code controllers to disk
Controls.Upload.EventHandler = function()
  local base, segments = resolveDir()
  if not base then report(segments); return end
  if not ensureDir(segments) then report("Could not create dir: " .. base); return end

  local written, skipped, failed = {}, {}, {}
  for _, e in ipairs(FILE_MAP) do
    local ctl = codeControl(e.control)
    if not ctl then
      failed[#failed + 1] = e.name .. " (no comp)"
    else
      local data = unwrapCode(ctl.String)
      if data == "" then
        skipped[#skipped + 1] = e.name
      else
        -- overwrite the existing file (even without extension) instead of making a duplicate
       local path = findFilePath(base, e) or (base .. "/" .. e.name)
       local ok, err = writeFile(path, data)
       if ok then written[#written + 1] = path:match("[^/]+$")
        else failed[#failed + 1] = e.name .. " (" .. tostring(err) .. ")" end
      end
    end
  end

  local bundle = {}
  for _, e in ipairs(FILE_MAP) do
    local ctl = codeControl(e.control)
    local v = ctl and unwrapCode(ctl.String) or ""
    if v == "" then v = embeddedCode(e.control) end
    bundle[e.control] = v
  end
  if writeEmbeddedBundle(bundle) then
    EMBEDDED_BUNDLE = bundle
    local ok, raw = pcall(json.encode, bundle)
    if ok and raw then
      local path = base .. "/embedded.json"
      local saved, err = writeFile(path, raw)
      if saved then written[#written + 1] = "embedded.json" else failed[#failed + 1] = "embedded.json (" .. tostring(err) .. ")" end
    end
  else
    failed[#failed + 1] = "embedded CodeName (save failed)"
  end
  if #written > 0 then bumpVersion() end   -- tells open pages to reload
  local msg = "Upload: wrote [" .. table.concat(written, ", ") .. "] to " .. base
  if #skipped > 0 then msg = msg .. " | skipped [" .. table.concat(skipped, ", ") .. "]" end
  if #failed > 0 then msg = msg .. " | FAIL [" .. table.concat(failed, "; ") .. "]" end
  report(msg)
end

Controls.DirectoryCreate.EventHandler = function()
  if Controls.Run.Boolean then report("DirCreate locked while Run ON"); return end
  local base, segments = resolveDir()
  if not base then report(segments); return end
  if ensureDir(segments) then report("Dir ready: " .. base) else report("Could not create: " .. base) end
end

-- DirectoryRemove: press twice within CONFIRM_SECONDS to delete
local removeArmed = false
local removeLegend = nil
pcall(function() removeLegend = Controls.DirectoryRemove.Legend end)

armTimer = Timer.New()
function disarmRemove()
  armTimer:Stop()
  removeArmed = false
  pcall(function() Controls.DirectoryRemove.Legend = removeLegend end)
end
armTimer.EventHandler = disarmRemove

Controls.DirectoryRemove.EventHandler = function()
  if Controls.Run.Boolean then report("DirRemove locked while Run ON"); return end
  local base = resolveDir()
  if not base then report("Invalid DirName"); return end

  if not removeArmed then
    removeArmed = true
    pcall(function() Controls.DirectoryRemove.Legend = "OK?" end)
    armTimer:Start(CONFIRM_SECONDS)
    report("Press again within " .. CONFIRM_SECONDS .. "s to delete " .. base)
    return
  end

  disarmRemove()
  local ok, err = pcall(removeTree, base)
  if ok and dir.get(base) == nil then report("Removed: " .. base) else report("Remove failed: " .. tostring(err)) end
end

-- Delete the complete WebServer data folder after a two-press confirmation.
local deleteWebArmed = false
local deleteWebLegend = nil
deleteWebLegend = Controls.DeleteWebServer.Legend
local deleteWebTimer = Timer.New()
function disarmDeleteWeb()
  deleteWebTimer:Stop()
  deleteWebArmed = false
  Controls.DeleteWebServer.Legend = deleteWebLegend
end
deleteWebTimer.EventHandler = disarmDeleteWeb
Controls.DeleteWebServer.EventHandler = function()
  if Controls.Run.Boolean then report("DeleteWebServer locked while Run ON"); return end
  if not deleteWebArmed then
    deleteWebArmed = true
    Controls.DeleteWebServer.Legend = "OK?"
    deleteWebTimer:Start(CONFIRM_SECONDS)
    report("Press DeleteWebServer again within " .. CONFIRM_SECONDS .. "s to delete " .. BASE_DIR .. "/" .. WEB_DIR_NAME)
    return
  end
  disarmDeleteWeb()
  local failed = {}
  for _, path in ipairs({ "media/" .. WEB_DIR_NAME, "design/" .. WEB_DIR_NAME }) do
    local ok, err = pcall(removeTree, path)
    if not ok or dir.get(path) ~= nil then failed[#failed + 1] = path .. ": " .. tostring(err or "still exists") end
  end
  if #failed == 0 then report("Deleted media/design WebServer folders")
  else report("Delete WebServer failed: " .. table.concat(failed, "; ")) end
end

-- BrowserEdit: reload open pages so the Edit button appears / disappears
do
  local ok, ctl = pcall(function() return Controls.BrowserEdit end)
  if ok and ctl then ctl.EventHandler = function() bumpVersion() end end
end

------------------------------------------------------------
-- Init
------------------------------------------------------------
if (Controls.DirectoryName.String or "") == "" then Controls.DirectoryName.String = DEFAULT_DIR end
if (Controls.Port.Value or 0) < 1 then Controls.Port.Value = DEFAULT_PORT end
pcall(migrateWebServerFiles)

Controls.ConnectionType.Choices = { "ws", "wss" }
if Controls.ConnectionType.String ~= "ws" and Controls.ConnectionType.String ~= "wss" then
  Controls.ConnectionType.String = "wss"
end

loadToken()
do
  -- A plain token typed before the first run becomes the token
  local initial = Controls.Token.String or ""
  if initial ~= "" and not initial:match("^%*%*%*") and not tokenValue then
    pcall(function() setToken(initial) end)
  end
end
refreshTokenDisplay()
applyLocks()
autoSyncControllers()
do   -- startup log: helps to find out when uploaded files disappear
  local ok, list = pcall(dir.get, ASSET_DIR)
  print("[WebServer] " .. ASSET_DIR .. ": " .. (ok and list and #list or 0) .. " file(s)")
end
report("Ready")
if Controls.Run.Boolean then runStart() end