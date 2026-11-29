-- Run with Lua 5.1 from the repository root: the character panel on the Forever skin. It reuses the stubs of
-- test-character-panel.lua (everything before its Load), with the skin turned on once the files have loaded.
-- The game's frame, portrait, close, title, level, model and slot frames stay as they are; its panes' own
-- backgrounds give way to Naowh's window art, the stats side see-through, and the model's own grey race
-- scene moves into a box between the slot columns, as tall as they are, in the game's paper-doll border; and the window grows a
-- little under the weapons. The slots' marks sit inside the icon, clear of the game's slot frame. Your score sits under the game's plate,
-- your spec's stats under a plate in rows as on the other skin, a little wider. The slots keep only our marks, the BiS List is the game's red button left of its toggle, and your
-- badge sits on your level's row where a Forever window's title starts, clear of the portrait.
local function Read(path)
    local f = assert(io.open(path, "rb"))
    local s = f:read("*a"):gsub("\r\n", "\n"); f:close()
    return s
end

local source = Read("Tools/regression/test-character-panel.lua")
local cut = assert(source:find("\nLoad(files, env)\n", 1, true))
local harness = source:sub(1, cut) .. [[
local atlases, made, timers = {}, {}, {}
leftArt.GetObjectType = function() return "Texture" end
local strip = Frame(character)
env.CharacterLevelTextBackground = strip
env.C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
for _, key in ipairs({ "BackgroundTopLeft", "BackgroundTopRight", "BackgroundBotLeft", "BackgroundBotRight" }) do
    local quad = Frame(modelScene)
    quad.GetTexture = function() return "race-" .. key end
    quad.GetTexCoord = function() return 0.171875 end
    modelScene[key] = quad
end
modelScene.BackgroundOverlay.GetAlpha = function(self) return rawget(self, "alpha") or 1 end
local MODEL_POINTS = { { "TOPLEFT", strip, "BOTTOMLEFT" }, { "TOPRIGHT", strip, "BOTTOMRIGHT" },
    { "BOTTOMRIGHT", character.LeftPaneHost, "BOTTOMRIGHT" } }
modelScene.GetNumPoints = function() return #MODEL_POINTS end
modelScene.GetPoint = function(_, i) return unpack(MODEL_POINTS[i]) end
modelScene.SetAllPoints = function(self, box) self.points = { all = box } end
character.UpdateSize = function(self) self.h = 484 end
local heading = Frame(statsList.ScrollBox)
heading.Background, heading.Title = Frame(heading), Frame(heading)
heading.Background.SetAllPoints = function(self, region) self.points = { all = region } end
local listHooks = {}
env.ScrollUtil = { AddInitializedFrameCallback = function(list, fn) listHooks[#listHooks + 1] = { list, fn } end }
statsList.ScrollBox.ForEachFrame = function(_, fn) fn(heading) end
local weapon = buttons[16]
weapon.GetPoint = function() return "BOTTOM", character.LeftPaneHost, "BOTTOM", -40, 30 end
weapon.SetPoint = function(self, point, relative, _, x, y) self.points = { [point] = relative }; self.x, self.y = x, y end
Load(files, env)
ns.foreverSkin = true
local Parts = ns.Shared.Parts
Parts.ForeverAtlas = function(texture, name) atlases[texture] = name; return true end
ns.Font = function(parent, _, _, color) local f = Frame(parent); f.color = color; return f end
ns.Button = function(parent, text, w, h, onClick)
    local button = Frame(parent)
    button.label, button.w, button.h, button.onClick = text, w, h, onClick
    made[#made + 1] = button
    return button
end
local solids, arts = {}, {}
ns.Solid = function(parent, _, color, alpha)
    local f = Frame(parent)
    f.color, f.fill = color, alpha
    f.SetAllPoints = function(self, box) self.all = box end
    solids[#solids + 1] = f
    return f
end
Parts.ForeverWindowArt = function(window) arts[#arts + 1] = window; return Frame(window) end
local lights = {}
Parts.ForeverLight = function(window, area) lights[#lights + 1] = { window, area }; return {} end
local backdrops = 0
Parts.Backdrop = function() backdrops = backdrops + 1; return { Paint = function() end } end
state.badgeTiers = ns.BADGE_TIERS
state.badges = { ["Player-1-ME"] = { tier = "developer", title = "Lead Developer" } }
return { ns = ns, S = S, state = state, buttons = buttons, character = character, leftArt = leftArt,
    rightArt = rightArt, closeArt = closeArt, modelScene = modelScene, paperDoll = paperDoll,
    statsList = statsList, stoneArt = stoneArt, title = title, levelText = levelText, Fire = Fire,
    backdrops = function() return backdrops end, Frame = Frame, atlases = atlases, made = made, solids = solids, arts = arts,
    lights = lights, strip = strip, timers = timers, weapon = weapon, heading = heading, listHooks = listHooks,
    check = check, count = function() return checks end }
]]
local t = assert(loadstring(harness, "test-character-panel harness"))()
local ns, S, check, atlases = t.ns, t.S, t.check, t.atlases
local CP = ns.CharacterPanel
local C = CP.C

check("the skin is Forever", CP.Forever())
ns.Apply()
t.state.worn = { [1] = 101, [5] = 200, [16] = 300 }
t.state.links = { link1 = 30, link5 = 25, link16 = 1 }
S.Set("characterPanel", true)
local head = t.buttons[1]
check("the game's frame, portrait and close keep their art", t.character.NineSlice.alpha ~= 0
    and t.character.PortraitContainer.alpha ~= 0 and t.closeArt.alpha ~= 0)
check("its panes' own backgrounds give way", t.leftArt.alpha == 0 and t.rightArt.alpha == 0)
check("and the model's own art, from the moment it is turned on", t.modelScene.BackgroundTopLeft.alpha == 0)
local shade, drawn = nil, 0
for _, solid in ipairs(t.solids) do
    if solid.all == t.character.RightPaneHost then shade = solid end
    if solid.parent == t.arts[1] then drawn = drawn + 1 end
end
check("to Naowh's window art under the whole panel, with the options window's light", t.arts[1] ~= nil
    and t.arts[1].parent == t.character and t.lights[1] and t.lights[1][1] == t.arts[1])
check("one smooth background: the level row's own strip faded too", t.strip.alpha == 0)
check("the stats side see-through: no shade, no line", shade == nil and drawn == 0)
check("its title and level keep the game's font", t.title.size == nil and t.levelText.size == nil)
local box
for _, child in ipairs(t.character.children or {}) do
    for _, inner in ipairs(child.children or {}) do
        if inner.border then box = inner end
    end
end
check("a box for the class art between the slot columns", box and box.points.TOPLEFT == head
    and box.points.BOTTOMRIGHT == t.buttons[14])
check("in the game's paper-doll border, four corners and four sides", #box.border.corners == 4
    and #box.border.sides == 4 and box.border.corners[1].points.TOPLEFT == box)
for _, quad in ipairs(box.scene) do
    quad.SetTexture = function(self, texture) self.texture = texture end
end
t.modelScene.BackgroundTopLeft.alpha, t.modelScene.BackgroundOverlay.alpha = 1, 0.7
check("the box shows on the character tab", box.shown ~= false)
t.paperDoll.shown = false
t.Fire(t.paperDoll, "OnHide")
check("and hides with the paper doll on the other tabs (reputation, currency)", box.shown == false)
t.paperDoll.shown = true
t.Fire(t.paperDoll, "OnShow")
check("and comes back with it", box.shown == true)
local otherTab = { IsShown = function() return false end, HookScript = function() end }
check("a box built while another tab shows starts hidden",
    CP.ModelBox(t.character, nil, nil, t.character, otherTab).shown == false)
local scene = box.scene
check("the model's race scene copied into it as the paper doll shows, grey as the game shows it",
    #scene == 4 and scene[1].texture == "race-BackgroundTopLeft" and scene[4].texture == "race-BackgroundBotRight"
    and scene[1].crop == 0.171875 and scene[1].desaturated == true)
check("under the game's overlay, as dark as the game makes it for your race",
    atlases[box.overlay] == "UI-Character-Info-RaceBG-Overlay" and box.overlay.alpha == 0.7)
check("the model's own race scene faded", t.modelScene.BackgroundTopLeft.alpha == 0
    and t.modelScene.BackgroundOverlay.alpha == 0)
local crest
for texture, name in pairs(atlases) do
    if name:find("^UI%-Character%-Info%-%u+%-BG$") then crest = texture end
end
local right = t.character.RightPaneHost
check("your class's art, the game's own, over the whole stats side", crest and atlases[crest] == "UI-Character-Info-ROGUE-BG"
    and crest.points and crest.points.all == right and crest.shown ~= false)
right.shown = false
right.hooks.OnHide()
check("gone with the stats side when the game's toggle folds it away", crest.shown == false)
right.shown = nil
right.hooks.OnShow()
check("and back with it", crest.shown == true)
check("the window taller, the weapons kept where they were", t.character.h == 37 + 20
    and t.weapon.y == 30 + 20 and t.weapon.points.BOTTOM == t.character.LeftPaneHost)
t.character:UpdateSize()
check("and taller again after the game sizes it", t.character.h == 484 + 20)
check("the model fills the box, as on the inspect panel, not the whole left pane", t.modelScene.points.all == box)
check("the game's slot frames stay, the icon uncropped", head.normal.alpha ~= 0 and head.IconBorder.alpha ~= 0
    and head.icon.crop ~= C.CROP_IN)
check("none of our backdrop is built", t.backdrops() == 0)
local marks = head.children[1].marks
marks.SetAllPoints = function(self, region) self.all = region end
head.icon.GetHeight = function() return 30 end
S.Set("characterPanelLevels", true)
check("the slot's marks inside the icon, clear of the game's slot frame", marks.all == head.icon)
check("nor our panel behind the model", CP.ModelPanel(t.Frame(), t.Frame()) == nil)

local badge = CP.badge
check("your Gear Score under the game's plate, in place of the small heading", badge.plate
    and atlases[badge.plate] == C.PLATE_ART and badge.plate.title.text == "Gear Score")
check("the card is taller by the plate's room", badge.h == CP.BARE_H + CP.ScoreLift() + CP.LEGEND_GAP + C.TEXT_SIZE
    and CP.ScoreLift() > 0)

local view
for _, child in ipairs(t.statsList.children or {}) do
    if child.rows then view = child end
end
check("your spec's stats are made", view ~= nil)
view.h = 300
view.rows[1].SetPoint = function(self, point, _, _, x, y) if point == "TOPLEFT" then self.x, self.y = x, y end end
view:SetShown(true)
t.Fire(t.statsList, "OnShow")
local plate
for texture, name in pairs(atlases) do
    if name == C.PLATE_ART and texture.parent == view then plate = texture end
end
check("their heading is the game's plate, in words", plate and plate.title == view.title
    and view.title.text == "Best for Assassination")
check("the yardstick and your total head the columns under it", view.head.points.TOPLEFT == plate)
check("both plates one width, centered", plate.w == C.PLATE_W
    and badge.plate.w == C.PLATE_W and plate.points.TOPLEFT == nil and badge.plate.points.TOPLEFT == nil)
local heading = t.heading
check("the game's All Stats headings our plates' size, centered in the pane, clear of the list's scrollbar",
    heading.Background.w == C.PLATE_W and heading.Background.h == C.PLATE_H
    and heading.Background.points.CENTER == heading and heading.Title.points.CENTER == 10)
heading.Background.w = nil
local hook = t.listHooks[1]
hook[2](nil, heading)
check("and each one the list makes after, from its own callback", hook[1] == t.statsList.ScrollBox
    and heading.Background.w == C.PLATE_W)
check("the rows start under the plate", view.rows[1].y == -(2 + C.PLATE_H + 20))
check("a little wider than on the other skin, the names taking the room", view.rows[1].x == 8 - 4
    and view.rows[1].name.w == view.nameW and view.nameW > CP.PANE_W - 2 * CP.EDGE - 44 - 10 - 50 - 6)
local shown = 0
for _, row in ipairs(view.rows) do if row.shown ~= false then shown = shown + 1 end end
check("every stat shown at once, in rows as on the other skin", shown > 3 and view.rows[1].track.shown ~= false
    and view.rows[1].name.color ~= C.GOLD_RGB)

local bis = t.made[#t.made]
check("the BiS List is the game's red button, left of its toggle", bis and bis.label == "BiS List"
    and bis.points.RIGHT == t.character.RightPaneToggleButton)
t.character.LeftPaneHost.GetTop = function() return 500 end
head.GetTop = function() return 440 end
CP.supportBadge.scripts.OnShow(CP.supportBadge)
local spot = CP.supportBadge.points.LEFT
check("your badge on your level's row from the start, where a Forever window's title starts, nothing measured",
    spot and spot.points.TOPLEFT == t.character and spot.points.BOTTOMRIGHT == t.levelText and #t.timers == 0)

S.Set("characterPanel", false)
check("off: the game's art back", t.character.NineSlice.alpha ~= 0 and head.normal.alpha ~= 0
    and t.leftArt.alpha == 1 and t.rightArt.alpha == 1)
check("and its height, the weapons where the game put them", t.character.h == 484 and t.weapon.y == 30)
check("the game's headings back on their full width", heading.Background.points.all == heading
    and heading.Title.points.CENTER == 0)
local mp = t.modelScene.points
check("the model on all three of the game's points again", mp.all == nil and mp.TOPLEFT == t.strip
    and mp.TOPRIGHT == t.strip and mp.BOTTOMRIGHT == t.character.LeftPaneHost)

print("test-character-panel-forever: " .. t.count() .. " checks passed")
