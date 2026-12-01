-- Run with Lua 5.1 from the repository root: the Reputation Bar. Off, it builds nothing and leaves
-- Blizzard's reputation bar up; on, it fades that bar and draws the watched faction with the XP Bar's
-- look: its fill, texts and standing color, Exalted as a full bar. It hides with no faction watched and
-- in combat with Hide in Combat on, and Unlock Mode shows a sample in its place.
local checks = 0
local function check(label, value) assert(value, label); checks = checks + 1 end

local function Read(path)
    local f = assert(io.open(path, "rb"))
    local s = f:read("*a"):gsub("\r\n", "\n")
    f:close()
    return s
end

local DEFAULTS = { enabled = true, repBar = false, repBarLeftText = "name", repBarCenterText = "value",
    repBarRightText = "standing", repBarStandingColors = true, repBarHideCombat = false, repBarKeepBlizzard = false,
    repBarPos = { point = "CENTER", relPoint = "CENTER", x = 0, y = 390 }, xpBarWidth = 520, xpBarHeight = 26 }
local db = {}
local S = {}
function S.Get(k)
    if db[k] == nil then return DEFAULTS[k] end
    return db[k]
end
function S.Set(k, v) db[k] = v end

local FRAME = {}
FRAME.__index = FRAME
function FRAME:SetScript(_, fn) self.onEvent = fn end
function FRAME:RegisterEvent(e) self.events[e] = true end
function FRAME:UnregisterEvent(e) self.events[e] = nil end
function FRAME:UnregisterAllEvents() self.events = {} end
function FRAME:Show() self.shown = true end
function FRAME:Hide() self.shown = false end
function FRAME:SetShown(on) self.shown = on end
function FRAME:GetWidth() return self.w or 0 end
function FRAME:GetHeight() return self.h or 0 end
function FRAME:SetPoint(point, _, rel, x, y) self.at = { point, rel, x, y } end
local function Noop() end
for _, name in ipairs({ "SetMovable", "SetClampedToScreen", "EnableMouse", "ClearAllPoints", "SetAllPoints",
    "SetScale" }) do
    FRAME[name] = Noop
end

local built, frames = {}, {}
local function NewFrame(_, name)
    local f = setmetatable({ events = {} }, FRAME)
    if name then built[name] = f end
    frames[#frames + 1] = f
    return f
end

local function FontString()
    return { SetText = function(self, t) self.text = t end, SetPoint = Noop }
end

local Look = {}
function Look.New(b)
    b.inside = { FontString(), FontString(), FontString() }
    b.fill = { SetGradient = function(self, _, _, to) self.to = to end }
end
function Look.Paint(b) b.fill.to = "xp" end
function Look.Size(b, w, h) b.w, b.h = w, h end
function Look.Segments(b, _, pct) b.pct = pct end
Look.Fit = Noop

local hidden = {}
local hooks, onApply, card = {}, nil, nil
local GREEN = { r = 0.4, g = 0.8, b = 0.35 }
local STANDING_RGB = { {}, {}, {}, {}, GREEN, {}, {}, { r = 0.65, g = 0.55, b = 1 } }
local ns = {
    L = dofile("Tools/regression/locale_stub.lua").L,
    QoLSettings = S,
    THEME = { accent = { r = 0, g = 0.57, b = 0.93 }, muted = {} },
    XPBarLook = Look,
    XPBarMinWidth = 400,
    QoLConstants = { PERCENT = 100 },
    Shared = {
        Style = { STANDING_RGB = STANDING_RGB, STAGE_NOTE_Y = 8, STAGE_NOTE_SIZE = 11, STAGE_MARGIN = 12 },
        Settings = { Group = function(title) return { group = title } end,
            Page = function() return { Card = function(_, c) card = c end } end },
    },
    UI = { AttachMover = function() return setmetatable({ events = {} }, FRAME) end },
    Font = FontString,
    OnApply = function(fn) onApply = fn end,
    HideBlizzardBar = function(kind, hide) hidden[kind] = hide end,
    ShowUnlockMode = Noop, HideUnlockMode = Noop,
}

local watched
local env = setmetatable({
    NaowhForever = ns,
    C_Reputation = { GetWatchedFactionData = function() return watched end },
    CreateFrame = NewFrame,
    UIParent = {},
    hooksecurefunc = function(t, name, fn) hooks[t == S and "Set" or name] = fn end,
    GetText = function(key) return ({ FACTION_STANDING_LABEL5 = "Friendly",
        FACTION_STANDING_LABEL8 = "Exalted" })[key] end,
    UnitSex = function() return 2 end,
    UnitAffectingCombat = function() return false end,
    BreakUpLargeNumbers = function(n) return tostring(n) end,
    CreateColor = function(r, g, b, a) return { r = r, g = g, b = b, a = a } end,
}, { __index = _G })
env._G = env
local chunk = assert(loadstring(Read("NaowhForever_QoL/XP/RepBar.lua"), "RepBar.lua"))
setfenv(chunk, env)
chunk()
local events = frames[1]

local function Set(k, v)
    S.Set(k, v)
    hooks.Set(k)
end

check("its card sits on the XP page, off until switched on", card and card.id == "repBar" and card.switch == "repBar")
onApply()
check("off, it builds no bar", built.NaowhForeverRepBar == nil)
check("and leaves Blizzard's reputation bar up", hidden.Reputation == false)

Set("repBar", true)
local bar = built.NaowhForeverRepBar
check("on, it builds its bar", bar ~= nil)
check("and fades Blizzard's reputation bar", hidden.Reputation == true)
check("at the XP Bar's size", bar.w == 520 and bar.h == 26)
check("with no faction watched, it stays hidden", bar.shown == false)

watched = { name = "Darnassus", reaction = 5, currentReactionThreshold = 3000, nextReactionThreshold = 9000,
    currentStanding = 4500 }
events.onEvent(events, "UPDATE_FACTION")
check("a watched faction shows it", bar.shown == true)
check("filled by its progress through the standing", bar.pct == 25)
check("with its name, progress and standing", bar.inside[1].text == "Darnassus"
    and bar.inside[2].text == "1500 / 6000" and bar.inside[3].text == "Friendly")
check("in the standing's color", bar.fill.to.r == GREEN.r and bar.fill.to.g == GREEN.g)

Set("repBarRightText", "percent")
check("a text can show the percent", bar.inside[3].text == "25.0%")
Set("repBarStandingColors", false)
check("Standing Colors off keeps the XP Bar's fill", bar.fill.to == "xp")

watched = { name = "Darnassus", reaction = 8, currentReactionThreshold = 42000, nextReactionThreshold = 42000,
    currentStanding = 42999 }
events.onEvent(events, "UPDATE_FACTION")
check("Exalted is a full bar", bar.pct == 100)
check("with no progress text to repeat the standing", bar.inside[2].text == "" and bar.inside[3].text == "100.0%")

Set("repBarHideCombat", true)
check("Hide in Combat listens for combat", events.events.PLAYER_REGEN_DISABLED and events.events.PLAYER_REGEN_ENABLED)
events.onEvent(events, "PLAYER_REGEN_DISABLED")
check("and hides it in combat", bar.shown == false)
events.onEvent(events, "PLAYER_REGEN_ENABLED")
check("and brings it back after", bar.shown == true)

watched = nil
hooks.ShowUnlockMode()
check("Unlock Mode shows a sample with no faction watched", bar.shown == true and bar.inside[1].text == "Stormwind")
hooks.HideUnlockMode()
check("and it hides again after", bar.shown == false)

Set("repBarKeepBlizzard", true)
check("Keep Blizzard Reputation Bar brings Blizzard's back", hidden.Reputation == false)
Set("repBar", false)
check("off again, it hides", bar.shown == false and next(events.events) == nil)

print(("test-rep-bar: %d checks passed"):format(checks))
