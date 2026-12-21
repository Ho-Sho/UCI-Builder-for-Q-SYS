local Colors = {
  Black      = {0,0,0}, --Black
  White      = {255,255,255}, --White
  Gray       = {124,124,124},
  LightBlue  = {0,128,255},
  LightGreen = {0,255,0},
  WineRed    = {207,0,33},
  WaterBlue  = {110,198,241},
}
local label = {size={s={60,16},m={90,16},l={128,16}}}
local ctrls = {btn={36,16},color={64,16},combo={90,16}}

-- GroupBoxes, Header
table.insert(graphics, {Type = "GroupBox", Text = "Lua Server Embedded Web UI Builder", Fill = {0,0,0,0}, CornerRadius = 8, StrokeWidth = 1, Position = {0,0}, Size = {354,870}, FontSize = 12, IsBold = true, FontStyle = "Medium", HTextAlign = "Left"})
table.insert(graphics, {Type = "Header", Text = "Status", Color = Colors.Black, Position = {28,414}, Size = {300,24}, FontSize = 12, HTextAlign = "Center"})
table.insert(graphics, {Type = "Header", Text = "Except Name(Code Name split , )", Color = Colors.Black, Position = {28,688}, Size = {300,24}, FontSize = 12, HTextAlign = "Center"})
-- left align Labels
local labels = {
  Text = {[[Note: When using a Core device, create an account and generate a token in Core Manager under Access Management → Access Tokens →
+ New Token.
Also, enable Network → Services → Management →
Q-SYS Remote WebSocket Control.]],[[Note: On the first upload, a folder with the Directory Name is created directly under the core root. Any Control Script v2 code with Code Names "html", "qpp", "builder", or "css", as well as icon fonts "font1-5", will be uploaded if present.]],

"Server Run","Browser Edit Eable","Access Token","Token Show/Hide","Directory Name","Directory Create","Directory Remove","Delete WebServer Folder","Upload","OverwriteDefault","ConnectionType","Set Open Port",},
  Position = {{23,96},{23,288},{28,30},{28,52},{28,74},{28,162},{28,184},{28,206},{28,228},{28,250},{28,272},{28,348},{28,370},{28,392},},
  Size = {{310,60}, {310,60},
label.size.l, label.size.l, label.size.l, label.size.l, label.size.l, label.size.l, label.size.l, label.size.l, label.size.l, label.size.l, label.size.l, label.size.l,},
}
for i=1,#labels.Text do
  table.insert(graphics,{Type = "Label",Text = labels.Text[i],Position = labels.Position[i],Size = labels.Size[i],Color = Colors.Black, CornerRadius = 0, Margin = 0, Padding = 0,FontSize = i==1 and 9 or i==2 and 9 or 11,Font ="Roboto",FontStyle = i==1 and "Bold" or i==2 and "Bold" or "Regular",HTextAlign = "Left",})
end

--Controls
layout["Run"] = { PrettyName = "Server~Run", Style = "Button", ButtonStyle = "Toggle", Position = {156,30}, Size = ctrls.btn, Color = Colors.LightGreen, UnlinkOffColor = true, OffColor = Colors.Gray, }
layout["BrowserEdit"] = { PrettyName = "Server~Browser Edit Visible", Style = "Button", ButtonStyle = "Toggle", Position = {156,52}, Size = ctrls.btn, Color = Colors.LightGreen, UnlinkOffColor = true, OffColor = Colors.Gray, }
layout["Token"] = { PrettyName = "Access Token~Token", Style = "Text", Position = {156,74}, Size = {172,16}, TextColor = Colors.Black, FontSize = 9, CornerRadius = 0, Margin = 0, Padding = 3, HTextAlign = "Center",}
layout["TokenShow"] = { PrettyName = "Access Token~Show", Style = "Button", ButtonStyle = "Toggle", Position = {156,162}, Icon = "eye", IconType = "Icon", Size = ctrls.btn, Color = Colors.LightGreen, UnlinkOffColor = true, OffColor = Colors.Gray, }
layout["DirectoryName"] = { PrettyName = "Directory~Name", Style = "Text", Position = {156,184}, Size = {120,16}, TextColor = Colors.Black, FontSize = 9, CornerRadius = 0, Margin = 0, Padding = 3, HTextAlign = "Center",}
layout["DirectoryCreate"] = { PrettyName = "Directory~Create", Style = "Button", ButtonStyle = "Trigger", Position = {156,206}, Size = ctrls.btn, Color = Colors.LightBlue, UnlinkOffColor = true, OffColor = Colors.Gray, }
layout["DirectoryRemove"] = { PrettyName = "Directory~Remove", Style = "Button", ButtonStyle = "Trigger", Position = {156,228}, Size = ctrls.btn, Color = Colors.WineRed, UnlinkOffColor = true, OffColor = Colors.Gray, }
layout["DeleteWebServer"] = { PrettyName = "Directory~Delete WebServer Folder", Style = "Button", ButtonStyle = "Trigger", Position = {156,250}, Size = ctrls.btn, Color = Colors.WineRed, UnlinkOffColor = true, OffColor = Colors.Gray, }
layout["Upload"] = { PrettyName = "Directory~Upload", Style = "Button", ButtonStyle = "Trigger", Position = {156,272}, Size = ctrls.btn, Color = Colors.LightBlue, UnlinkOffColor = true, OffColor = Colors.Gray, }
layout["OverwriteDefault"] = { PrettyName = "Directory~Overwrite Default Server", Style = "Button", ButtonStyle = "Trigger", Position = {156,348}, Size = ctrls.btn, Color = Colors.LightBlue, UnlinkOffColor = true, OffColor = Colors.Gray, }
layout["ConnectionType"] = { PrettyName = "Server~Connection Type", Style = "ComboBox", Position = {156,370}, Size = {120,16}, TextColor = Colors.Black, Margin = 0, Padding = 0, HTextAlign = "Center",}
layout["Port"] = { PrettyName = "Server~Set Open Port", Style = "Text", Position = {156,392}, Size = ctrls.btn, TextColor = Colors.Black, CornerRadius = 0, Margin = 0, Padding = 0, HTextAlign = "Center",}
layout["Status"] = { PrettyName = "Server~Status", Style = "Text", Position = {28,438}, Size = {300,250}, CornerRadius = 0, Margin = 0, Padding = 5, HTextAlign = "Left", FontSize = 11, VTextAlign = "Top",}
layout["ExceptName"] = { PrettyName = "Server~Except Code Name", Style = "Text", Position = {28,712}, Size = {300,140}, TextColor = Colors.Black, CornerRadius = 0, Margin = 0, Padding = 5, FontSize = 11, HTextAlign = "Left", VTextAlign = "Top",}