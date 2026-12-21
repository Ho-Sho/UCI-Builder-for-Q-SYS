-- UCI Builder
-- by Hori Shogo
-- December 2026

--[[ #include "info.lua" ]]

function GetColor(props)
  return { 100, 100, 100 }
end

function GetPrettyName(props)
  return "UCI Builder\nv"..PluginInfo.Version
end

function GetProperties()
  local props = {}
  --[[ #include "properties.lua" ]]
  return props
end

function GetControls(props)
  local ctrls = {}
  --[[ #include "controls.lua" ]]
  return ctrls
end

function GetControlLayout(props)
  local layout = {}
  local graphics = {}
  --[[ #include "layout.lua" ]]
  return layout, graphics
end

if Controls then
  --[[ #include "runtime.lua" ]]
end