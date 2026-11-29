-- Run with Lua 5.1 from the repository root: the inspect panel on the Forever skin. It reuses the stubs of
-- test-inspect-panel.lua (everything before its Load), with the skin turned on once the files have loaded. The window is widened as on the
-- other skin, but its art, title, model and slot frames stay the game's; our pane sits inside the game's
-- frame, all of it over Naowh's window art. As on the character panel, the model's grey race scene moves into a
-- box between the slot columns, in the game's paper-doll border, the model fills it and the weapons sit
-- centered under it, the slot columns as far down as the character panel's and their badge on the level row. The pane
-- is see-through, the score under the game's plate, and each section of the Player and History tabs under a smaller
-- plate of its own, in words.
local function Read(path)
    local f = assert(io.open(path, "rb"))
    local s = f:read("*a"):gsub("\r\n", "\n"); f:close()
    return s
end

local source = Read("Tools/regression/test-inspect-panel.lua")
local cut = assert(source:find("\nLoad(files, env)\n", 1, true))
local harness = source:sub(1, cut) .. [[
local atlases = {}
local window = Window
Window = function()
    local f = window()
    local model = env.InspectModelFrame
    for _, key in ipairs({ "BackgroundTopLeft", "BackgroundTopRight", "BackgroundBotLeft", "BackgroundBotRight" }) do
        local quad = Frame(model)
        quad.GetTexture = function() return "race-" .. key end
        quad.GetTexCoord = function() return 0, 1, 0, 1 end
        model[key] = quad
    end
    model.BackgroundOverlay = Frame(model)
    model.BackgroundOverlay.GetAlpha = function() return 0.7 end
    model.GetPoint = function() return "TOPLEFT", env.InspectPaperDollFrame, "TOPLEFT", 52, -66 end
    env.InspectMainHandSlot.GetPoint = function() return "BOTTOMLEFT", env.InspectPaperDollFrame, "BOTTOMLEFT", 108, 16 end
    env.InspectHeadSlot.GetPoint = function() return "TOPLEFT", f.Inset, "TOPLEFT", 4, -2 end
    env.InspectHandsSlot.GetPoint = function() return "TOPRIGHT", f.Inset, "TOPRIGHT", -4, -2 end
    return f
end
Load(files, env)
ns.foreverSkin = true
ns.Shared.Parts.ForeverAtlas = function(texture, name) atlases[texture] = name; return true end
local solids = {}
local solid = ns.Solid
local arts = {}
ns.Shared.Parts.ForeverWindowArt = function(window) arts[#arts + 1] = window end
ns.Solid = function(parent, layer, color, alpha, ...)
    local f = solid(parent, layer, color, alpha, ...)
    f.color, f.fill = color, alpha
    f.SetAllPoints = function(self, region) self.all = region end
    solids[#solids + 1] = f
    return f
end
local backdrops = 0
ns.Shared.Parts.Backdrop = function() backdrops = backdrops + 1; return { Paint = function() end } end
return { ns = ns, S = S, state = state, slots = slots, Window = Window, env = env, atlases = atlases,
    solids = solids, arts = arts, backdrops = function() return backdrops end, check = check, count = function() return checks end }
]]
local t = assert(loadstring(harness, "test-inspect-panel harness"))()
local ns, S, check, atlases = t.ns, t.S, t.check, t.atlases
local IP, CP = ns.InspectPanel, ns.CharacterPanel
local C = CP.C

ns.Apply()
S.Set("inspectPanel", true)
local frame = t.Window()
frame.h = 440
t.env.CHARACTER_FRAME_WIDTH, t.env.CHARACTER_FRAME_HEIGHT = 631, 484
t.env.CharacterFrame = { GetHeight = function() return 484 end, GetWidth = function() return 398 end }
t.state.onLoaded()
check("the window as wide as the game's character panel with its stats pane open, whatever the character window is now,"
    .. " and split as it is: our pane its right pane's width", frame.w == 631
    and t.env.InspectPaperDollFrame.right == -233 and frame.Inset.right == -6 - 233)
check("and as tall as the character panel with Naowh's panel on", frame.h == 484 + C.GROW)
check("the game's frame and portrait keep their art", frame.NineSlice.alpha ~= 0
    and frame.PortraitContainer.alpha ~= 0)
local box = IP.box
local model, weapon = t.env.InspectModelFrame, t.env.InspectMainHandSlot
check("a box for the model between the slot columns, in the game's paper-doll border", box
    and box.points.TOPLEFT == t.env.InspectHeadSlot and box.points.BOTTOMRIGHT == t.env.InspectTrinket1Slot
    and #box.border.corners == 4)
check("the game's own scene and model border faded from the moment it is on", model.BackgroundTopLeft.alpha == 0
    and model.BackgroundOverlay.alpha == 0 and t.env.InspectModelFrameBorderTopLeft.alpha == 0)
local area = box.area
check("the scene and its overlay run 3 under the border all round, no window art between", area
    and area.args.TOPLEFT[1] == box and area.args.TOPLEFT[3] == -3 and area.args.TOPLEFT[4] == 3
    and area.args.BOTTOMRIGHT[3] == 3 and area.args.BOTTOMRIGHT[4] == -3
    and box.scene[1].points.TOPLEFT == area and box.scene[4].points.BOTTOMRIGHT == area
    and box.overlay.points.all == area)
check("on a dark backing as the game's scene lies on its dark pane, so the textures' faded foot shows no window art",
    box.backing and box.backing.points.all == area and box.backing.color == 0)
for _, quad in ipairs(box.scene) do
    quad.SetTexture = function(self, texture) self.texture = texture end
    quad.SetTexCoord = function(self, ...) self.coords = { ... } end
end
model.BackgroundTopLeft.alpha = 1
t.env.InspectPaperDollFrame.hooks.OnShow()
check("the model's race scene copied into it as the paper doll shows, grey, the game's faded again",
    box.scene[1].texture == "race-BackgroundTopLeft" and box.scene[1].desaturated == true
    and box.scene[1].coords[1] == 0.171875 and box.scene[4].coords[2] == 0.296875
    and box.overlay.alpha == 0.7 and model.BackgroundTopLeft.alpha == 0)
check("the lower textures cut where the character panel cuts them, not shown whole as the inspect window does,"
    .. " so their faded foot leaves no gap", box.scene[3].coords[4] == 0.62 and box.scene[4].coords[4] == 0.62
    and box.scene[1].coords[4] == 1)
check("the model fills the box, the weapons centered under it", model.points.all == box
    and weapon.points.TOP == box)
local headSlot, hands = t.env.InspectHeadSlot, t.env.InspectHandsSlot
local function Fire(f, script)
    for _, hook in ipairs(rawget(f, "allHooks") or {}) do
        if hook.script == script then hook.fn(f) end
    end
end
local page = t.env.InspectPaperDollFrame
check("the box shows on the paper doll tab", box.shown ~= false)
page.shown = false
Fire(page, "OnHide")
check("and hides with it on the guild tab", box.shown == false)
page.shown = true
Fire(page, "OnShow")
check("and comes back with it", box.shown == true)
local doll = t.env.InspectPaperDollFrame
check("both slot columns where the character panel has them: 24 and 20 in, 80 down",
    headSlot.args.TOPLEFT[1] == doll and headSlot.args.TOPLEFT[3] == 24 and headSlot.args.TOPLEFT[4] == -80
    and hands.args.TOPRIGHT[1] == doll and hands.args.TOPRIGHT[3] == -20 and hands.args.TOPRIGHT[4] == -80)
local badge = IP.plate
local spot = badge.points.LEFT
check("their badge on the level row, as yours: right of the portrait, level with their level line", spot
    and spot.points.TOPLEFT == frame and spot.points.BOTTOMRIGHT == t.env.InspectLevelText
    and badge.compact == true)
check("its side tabs keep the game's colors", frame.ModeTabs.Tabs[1].Background.desaturated ~= true)
check("none of our backdrop is built", t.backdrops() == 0)
check("Naowh's window art under the window, the inset's own background and border faded", t.arts[1] ~= nil
    and t.arts[1].parent == frame and frame.Inset.Bg.alpha == 0 and frame.Inset.NineSlice.alpha == 0
    and frame.Bg.alpha == 0 and frame.TopTileStreaks.alpha == 0)
local head = t.slots[1]
check("the game's slot frames stay, the icon uncropped", head.normal.alpha ~= 0 and head.icon.crop ~= C.CROP_IN)

local pane = IP.pane
local fill
for _, made in ipairs(t.solids) do
    if made.parent == pane then fill = made end
end
check("our pane see-through to the window art, as the character panel's stats side", fill == nil)
frame.shown, frame.unit = true, "target"
IP.Refresh()
local classArt = IP.classArt
check("their class's art over the whole pane, from the title bar's foot", classArt
    and atlases[classArt] == "UI-Character-Info-WARRIOR-BG" and classArt.shown ~= false
    and classArt.args.TOPLEFT[1] == pane and classArt.args.TOPLEFT[4] == 32 - 20
    and classArt.points.BOTTOMRIGHT == frame)
check("and where its right pane is: flush with the window's right, its width", pane.args.TOPRIGHT[1] == 0
    and pane.args.BOTTOMRIGHT[1] == 0 and pane.w == IP.PANE_W)
local holder = pane.divider and pane.divider.parent
check("the game's divider between the window and our pane, from the title bar's foot", pane.divider
    and atlases[pane.divider] == C.DIVIDER_ART and holder.args.TOPLEFT[2] == C.DIVIDER_Y + 32 - 20)
check("down to the frame's bottom edge and over it and the title bar, as on the character panel, so its ends join them",
    holder.args.BOTTOMLEFT[2] == -6 and holder.level == 505)
check("the switch at the pane's foot, without the rail under it", IP.switch.rail == nil)
check("the score under the game's plate, the card taller by its room", IP.card.plate
    and IP.card.plate.title.text == "Gear Score" and IP.CARD_H == CP.BARE_H + CP.ScoreLift() + CP.LEGEND_GAP
    + C.TEXT_SIZE and IP.BODY_Y > IP.CARD_H)

local titles = {}
for texture, name in pairs(atlases) do
    if name == C.PLATE_ART and texture.title and texture ~= IP.card.plate then
        titles[texture.title.text or ""] = true
    end
end
check("the Player tab's sections under plates of their own, in words", titles.Talents and titles["Their Gear"]
    and titles.Guild and titles.Note)
check("the History tab's too", titles.Groups and titles.Chat)
local widths = true
for texture, name in pairs(atlases) do
    if name == C.PLATE_ART and (texture.w ~= C.PLATE_W or texture.h ~= C.PLATE_H) then widths = false end
end
check("every plate one size, the score's, centered, each section its room", IP.PLATE_ROOM == C.PLATE_H + 2 and widths and IP.card.plate.args.TOP ~= nil
    and IP.card.plate.points.TOPLEFT == nil)

S.Set("inspectPanel", false)
check("off: the game's art back, the window its own width", frame.NineSlice.alpha ~= 0
    and frame.Inset.Bg.alpha == 1 and frame.w == 338 and frame.h == 440)
check("the model and weapons where the game put them", model.points.TOPLEFT == t.env.InspectPaperDollFrame
    and model.points.all == nil and weapon.points.BOTTOMLEFT == t.env.InspectPaperDollFrame
    and weapon.points.TOP == nil)
check("the slot columns back where the game hangs them", headSlot.args.TOPLEFT[1] == frame.Inset
    and headSlot.args.TOPLEFT[4] == -2 and hands.args.TOPRIGHT[1] == frame.Inset and hands.args.TOPRIGHT[4] == -2)

print("test-inspect-panel-forever: " .. t.count() .. " checks passed")
