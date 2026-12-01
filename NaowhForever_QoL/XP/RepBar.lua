-- RepBar.lua: the Reputation Bar, your watched faction drawn with the XP Bar's look, and its settings card.
local ns = _G.NaowhForever

local GetWatchedFactionData = C_Reputation.GetWatchedFactionData

local S = ns.QoLSettings
local T = ns.THEME
local Look = ns.XPBarLook
local St = ns.Shared.Style

local PERCENT = ns.QoLConstants.PERCENT
local EXALTED = 8
local FILL_DARK = 0.55
local STANDING_LABEL = "FACTION_STANDING_LABEL"
local EVENTS = { "UPDATE_FACTION", "PLAYER_ENTERING_WORLD" }
local SPOTS = { "repBarLeftText", "repBarCenterText", "repBarRightText" }
local SAMPLE = { name = ns.L("Stormwind"), reaction = 5, currentReactionThreshold = 3000, nextReactionThreshold = 9000,
    currentStanding = 4840 }
local STAGE_H = 100
local NOTE_Y, NOTE_SIZE = St.STAGE_NOTE_Y, St.STAGE_NOTE_SIZE
local STAGE_MARGIN = St.STAGE_MARGIN
local BAR_TEXTS = {
    values = { none = "None", name = "Faction Name", standing = "Standing", value = "Current / Max",
        percent = "Percent" },
    order = { "none", "name", "standing", "value", "percent" },
}
local TEXT = {
    MOVER = "Reputation Bar",
    OF = " / ",
    PERCENT = "%.1f%%",
    NOTE = ns.L("Sized and styled by the XP Bar's settings."),
    SAMPLE_NOTE = ns.L("A sample faction: watch one in the Reputation window to see yours."),
    SUMMARY = "%s%s",
    STANDING_COLORS = ns.L("Standing colors"),
    FILL_COLOR = ns.L("XP Bar fill"),
    IN_COMBAT = ns.L(", hidden in combat"),
}

local bar, unlocked, inCombat
local labels = {}

local function On()
    return S.Get("enabled") and S.Get("repBar")
end

local function StandingLabel(reaction)
    local label = labels[reaction]
    if label then return label end
    label = GetText(STANDING_LABEL .. reaction, UnitSex("player")) or tostring(reaction)
    labels[reaction] = label
    return label
end

local function Watched()
    local data = GetWatchedFactionData()
    if data and data.name and data.reaction then return data end
end

local function Progress(data)
    if data.reaction >= EXALTED then return 1, 0, 0 end
    local low = data.currentReactionThreshold or 0
    local span = math.max(1, (data.nextReactionThreshold or low + 1) - low)
    local done = data.currentStanding - low
    return done / span, done, span
end

local function BarText(which, data, share, done, span)
    if which == "name" then return data.name end
    if which == "standing" then return StandingLabel(data.reaction) end
    if which == "value" then
        if span == 0 then return "" end
        return BreakUpLargeNumbers(done) .. TEXT.OF .. BreakUpLargeNumbers(span)
    end
    if which == "percent" then return TEXT.PERCENT:format(share * PERCENT) end
    return ""
end

local function Style(b)
    Look.Paint(b)
    Look.Size(b, math.max(S.Get("xpBarWidth"), ns.XPBarMinWidth), S.Get("xpBarHeight"))
end

local function Draw(b, data)
    if S.Get("repBarStandingColors") then
        local c = St.STANDING_RGB[data.reaction] or T.accent
        b.fill:SetGradient("HORIZONTAL", CreateColor(c.r * FILL_DARK, c.g * FILL_DARK, c.b * FILL_DARK, 1),
            CreateColor(c.r, c.g, c.b, 1))
    end
    local share, done, span = Progress(data)
    local total, h = b:GetWidth(), b:GetHeight()
    Look.Segments(b, total, share * PERCENT, 0, 0, 0, 1, true)
    for i, key in ipairs(SPOTS) do
        b.inside[i]:SetText(BarText(S.Get(key), data, share, done, span))
    end
    Look.Fit(b, total, h)
end

local function Update()
    if not bar then return end
    local data = Watched()
    if not unlocked and (not data or (inCombat and S.Get("repBarHideCombat"))) then
        bar:Hide()
        return
    end
    Draw(bar, data or SAMPLE)
    bar:Show()
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" then
        inCombat = true
    elseif event == "PLAYER_REGEN_ENABLED" then
        inCombat = false
    end
    Update()
end)

local function Place()
    local pos = S.Get("repBarPos")
    bar:ClearAllPoints()
    bar:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
end

local function Create()
    bar = CreateFrame("Frame", "NaowhForeverRepBar", UIParent)
    bar:SetMovable(true)
    bar:SetClampedToScreen(true)
    bar:EnableMouse(false)
    Look.New(bar)
    bar.mover = ns.UI.AttachMover(bar, TEXT.MOVER, function(pos) S.Set("repBarPos", pos) end, "QoL/XP",
        "QoL/XP:repBar")
end

local function Apply()
    if not On() then
        events:UnregisterAllEvents()
        if bar then bar:Hide() end
        ns.HideBlizzardBar("Reputation", false)
        return
    end
    if not bar then Create() end
    Style(bar)
    Place()
    for _, e in ipairs(EVENTS) do events:RegisterEvent(e) end
    inCombat = UnitAffectingCombat("player")
    if S.Get("repBarHideCombat") then
        events:RegisterEvent("PLAYER_REGEN_DISABLED")
        events:RegisterEvent("PLAYER_REGEN_ENABLED")
    else
        events:UnregisterEvent("PLAYER_REGEN_DISABLED")
        events:UnregisterEvent("PLAYER_REGEN_ENABLED")
    end
    ns.HideBlizzardBar("Reputation", not S.Get("repBarKeepBlizzard"))
    bar.mover:SetShown(unlocked == true)
    Update()
end

local STATES = {
    { key = "watching", label = "Watching", tip = "Your watched faction, or a sample when you watch none." },
}

local function NewPreview(stage)
    local preview = CreateFrame("Frame", nil, stage)
    preview:SetAllPoints()
    preview.bar = CreateFrame("Frame", nil, preview)
    Look.New(preview.bar)
    preview.note = ns.Font(preview, NOTE_SIZE, nil, T.muted)
    preview.note:SetPoint("BOTTOM", 0, NOTE_Y)
    return preview
end

local function PaintPreview(preview)
    local b, data = preview.bar, Watched()
    preview.note:SetText(data and TEXT.NOTE or TEXT.SAMPLE_NOTE)
    Style(b)
    Draw(b, data or SAMPLE)
    local w, h = b:GetWidth(), b:GetHeight()
    local roomW = preview:GetWidth() - STAGE_MARGIN * 2
    local roomH = preview:GetHeight() - STAGE_MARGIN * 2 - NOTE_Y * 2
    local scale = 1
    if roomW > 0 and w > roomW then scale = roomW / w end
    if roomH > 0 and h * scale > roomH then scale = roomH / h end
    b:SetScale(scale)
    b:ClearAllPoints()
    b:SetPoint("CENTER", preview, "CENTER", 0, NOTE_Y / scale)
end

local function Summary(store)
    return TEXT.SUMMARY:format(store.Get("repBarStandingColors") and TEXT.STANDING_COLORS or TEXT.FILL_COLOR,
        store.Get("repBarHideCombat") and TEXT.IN_COMBAT or "")
end

local ROWS = {
    { key = "repBarHideCombat", label = "Hide in Combat", toggle = true, help = "Hides it while you fight." },
    { key = "repBarKeepBlizzard", label = "Keep Blizzard Reputation Bar", toggle = true,
      help = "Leaves Blizzard's reputation bar up as well, so your action bars keep their spacing." },
    { key = "repBarStandingColors", label = "Standing Colors", toggle = true,
      help = "Fills the bar in your standing's color. Off: the XP Bar's fill color." },
    ns.Shared.Settings.Group("Text"),
    { key = "repBarLeftText", label = "Left Text", choice = BAR_TEXTS },
    { key = "repBarCenterText", label = "Center Text", choice = BAR_TEXTS },
    { key = "repBarRightText", label = "Right Text", choice = BAR_TEXTS },
}

ns.Shared.Settings.Page("QoL/XP", S):Card({
    id = "repBar", name = "Reputation Bar", order = 15, switch = "repBar",
    help = "Your watched faction on a bar that looks like the XP Bar, with its size, texture, font and effects. "
        .. "Replaces Blizzard's reputation bar while it is on. Move it in the HUD Editor.",
    summary = Summary,
    studio = { height = STAGE_H, states = STATES, new = NewPreview, paint = PaintPreview },
    rows = ROWS,
})

hooksecurefunc(S, "Set", function(key)
    if key == "enabled" or (key:find("^repBar") and key ~= "repBarPos")
        or (key:find("^xpBar") and key ~= "xpBarPos") then
        Apply()
    end
end)
ns.OnApply(Apply)
hooksecurefunc(ns, "ShowUnlockMode", function()
    unlocked = On() == true
    Apply()
end)
hooksecurefunc(ns, "HideUnlockMode", function()
    unlocked = false
    if bar then
        bar.mover:Hide()
        Apply()
    end
end)

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", Apply)
