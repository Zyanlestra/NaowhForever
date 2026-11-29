-- InspectPanel.lua: the Naowh Inspect Panel (ns.InspectPanel): its switch, the window widened and dressed, or on Forever laid out as the character panel.
local ns = _G.NaowhForever

local T = ns.THEME
local S = ns.QoLSettings
local CP = ns.CharacterPanel
local Parts = ns.Shared.Parts

local IP = {
    NO_ITEM = 0,
    SECTION_TITLE_SIZE = 11,
    SECTION_LINE_SIZE = 12,
    SECTION_TITLE_H = 22,
    SECTION_GAP = 6,
}
ns.InspectPanel = IP

local PANE_W, EDGE = CP.PANE_W, CP.EDGE
local CARD_GAP, BODY_GAP = 10, 14
local SWITCH_H, SWITCH_GAP = 26, 6
local PANE_LEVEL = 20
local FOREVER_TOP, FOREVER_EDGE = 32, 6
local PLATE_GAP = 2
local SECTION_PLATE_SIZE = 12
local DIVIDER_ROOM = 16
local WEAPON_GAP, WEAPON_DROP = 5, 4
local TITLE_H, SLOT_TOP = 20, 80
local TOP_SLOTS = { { "InspectHeadSlot", "TOPLEFT", 24 }, { "InspectHandsSlot", "TOPRIGHT", -20 } }
local LEVEL_SIZE = CP.C.TEXT_SIZE
local HOVER_ALPHA = 0.5
local NO_ITEM = IP.NO_ITEM
local MODEL_BORDER = "InspectModelFrameBorder"
local INSPECT_ADDON = "Blizzard_InspectUI"
local POSITION = "inspectPanelPosition"
local LOAD_SETTLE = 0.2
local MODEL_BORDERS = { "TopLeft", "TopRight", "BottomLeft", "BottomRight", "Left", "Right", "Top", "Bottom",
    "Bottom2" }
local MODEL_ART = { "BackgroundTopLeft", "BackgroundTopRight", "BackgroundBotLeft", "BackgroundBotRight",
    "BackgroundOverlay" }
local LABELS = { { key = "player", label = "Player" }, { key = "history", label = "History" } }
local NONE = {}

IP.PANE_W, IP.EDGE, IP.CARD_GAP = PANE_W, EDGE, CARD_GAP
IP.BODY_W = PANE_W - 2 * EDGE
IP.PLATE_ROOM = CP.C.PLATE_H + PLATE_GAP

local function Measure()
    IP.CARD_H = CP.BARE_H + CP.ScoreLift() + CP.LEGEND_GAP + CP.C.TEXT_SIZE
    IP.BODY_Y = CARD_GAP + IP.CARD_H + BODY_GAP
end
Measure()

function IP.Plate(parent, y, title)
    local plate = CP.Plate(parent, SECTION_PLATE_SIZE)
    plate:SetPoint("TOP", 0, -y)
    plate.title:SetText(title)
    return plate
end

local rival = CP.Rival({ key = "inspectPanel", winKey = "inspect", dbKey = "themedInspectSheet",
    name = ns.L("inspect window") })
IP.EllesmereSheet = rival.Styled
IP.On = rival.On

local game = CP.Restyler()
local parts, applies = {}, {}
local installed, built, loadHooked, widened, base, baseH, widenBy, back, events, barHeight, readyGUID, mover
local box, modelPoint, weaponPoint
local slotPoints = {}
local waiting, settleQueued = false, false
local tab, hasHistory = "player", false

local function Readable(value)
    return value ~= nil and not issecretvalue(value)
end
IP.Readable = Readable

function IP.Current()
    local frame = InspectFrame
    local unit = frame and frame:IsShown() and frame.unit
    if type(unit) ~= "string" or issecretvalue(unit) then return nil end
    local guid = UnitGUID(unit)
    if not Readable(guid) then return nil end
    return unit, guid
end

function IP.FullName(unit)
    local first, second = UnitFullName(unit)
    if not Readable(first) then return nil end
    if Readable(second) and second ~= "" then return first .. " " .. second end
    return first
end

function IP.Ready(guid)
    return guid ~= nil and guid == readyGUID
end

function IP.OnRefresh(fn) parts[#parts + 1] = fn end
function IP.OnApply(fn) applies[#applies + 1] = fn end

local function Refresh()
    if not (built and IP.On() and InspectFrame:IsShown()) then return end
    local unit, guid = IP.Current()
    IP.unit, IP.guid = unit, guid
    if IP.classArt then
        local class = unit and select(2, UnitClass(unit))
        CP.PaintClassArt(IP.classArt, Readable(class) and class or nil)
    end
    for i = 1, #parts do parts[i](unit, guid) end
end
IP.Refresh = Refresh

local function Settled()
    settleQueued, waiting = false, false
    events:UnregisterEvent("GET_ITEM_INFO_RECEIVED")
    Refresh()
end

local reasked

function IP.HasGear(unit, guid)
    for _, entry in ipairs(ns.Shared.Items.GEAR_SLOTS) do
        local id = GetInventoryItemID(unit, entry[1])
        if id and id ~= NO_ITEM then return true end
    end
    local level = C_PaperDollInfo.GetInspectItemLevel and C_PaperDollInfo.GetInspectItemLevel(unit)
    if not (level and level > 0) then return true end
    if guid and reasked ~= guid and CanInspect(unit) then
        reasked = guid
        NotifyInspect(unit)
    end
    return false
end

function IP.Wait()
    if waiting or not events then return end
    waiting = true
    events:RegisterEvent("GET_ITEM_INFO_RECEIVED")
end

local function OnEvent(_, event, arg)
    if event == "INSPECT_READY" then
        if not Readable(arg) then return end
        readyGUID = arg
        local _, guid = IP.Current()
        if arg == guid then Refresh() end
    elseif event == "UNIT_INVENTORY_CHANGED" then
        if Readable(arg) and arg == IP.unit then Refresh() end
    elseif not settleQueued then
        settleQueued = true
        C_Timer.After(LOAD_SETTLE, Settled)
    end
end

local function Shown()
    if not IP.On() then return end
    local _, guid = IP.Current()
    readyGUID = guid
    events:RegisterEvent("UNIT_INVENTORY_CHANGED")
    Refresh()
end

local function Hidden()
    events:UnregisterEvent("UNIT_INVENTORY_CHANGED")
    events:UnregisterEvent("GET_ITEM_INFO_RECEIVED")
    waiting = false
    IP.unit, IP.guid = nil, nil
    reasked = nil
end

local function PlaceInset()
    local inset = InspectFrame.Inset
    if not inset then return end
    inset:SetPoint("BOTTOMRIGHT", InspectFrame, "BOTTOMRIGHT",
        (PANEL_INSET_RIGHT_OFFSET or 0) - (widened and widenBy or 0), barHeight or PANEL_INSET_BOTTOM_OFFSET or 0)
end

local function BarSet(frame, height)
    if frame ~= InspectFrame then return end
    barHeight = height
    if widened then PlaceInset() end
end

local function Widen(on)
    if on == (widened == true) then return end
    local frame = InspectFrame
    base = base or frame:GetWidth()
    widened = on
    widenBy = PANE_W
    local width = base + PANE_W
    if CP.Forever() then
        width = math.max(base + PANE_W + DIVIDER_ROOM, CHARACTER_FRAME_WIDTH or 0)
    end
    frame:SetWidth(on and width or base)
    if CP.Forever() then
        baseH = baseH or frame:GetHeight()
        local tall = CHARACTER_FRAME_HEIGHT and CHARACTER_FRAME_HEIGHT + CP.C.GROW or baseH
        frame:SetHeight(on and math.max(baseH, tall) or baseH)
    end
    for _, name in ipairs(INSPECTFRAME_SUBFRAMES or NONE) do
        local sub = _G[name]
        if sub then
            sub:ClearAllPoints()
            if on then
                sub:SetPoint("TOPLEFT", frame, "TOPLEFT")
                sub:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -widenBy, 0)
            else
                sub:SetAllPoints(frame)
            end
        end
    end
    PlaceInset()
end

local function FadeModel()
    local model = InspectModelFrame
    if model then
        for _, key in ipairs(MODEL_ART) do game.Fade(model[key]) end
    end
    for _, name in ipairs(MODEL_BORDERS) do game.Fade(_G[MODEL_BORDER .. name]) end
end

local function CopyScene()
    if not (box and IP.On()) then return end
    CP.CopyScene(box, InspectModelFrame)
    FadeModel()
end

local function PlaceSlots(on)
    local doll = InspectPaperDollFrame
    for _, entry in ipairs(TOP_SLOTS) do
        local slot = _G[entry[1]]
        if slot and doll then
            slotPoints[slot] = slotPoints[slot] or { slot:GetPoint(1) }
            slot:ClearAllPoints()
            if on then
                slot:SetPoint(entry[2], doll, entry[2], entry[3], -SLOT_TOP)
            elseif slotPoints[slot][1] then
                slot:SetPoint(unpack(slotPoints[slot]))
            end
        end
    end
end

local function Fit(on)
    local model, weapon = InspectModelFrame, _G.InspectMainHandSlot
    if not box then return end
    PlaceSlots(on)
    if model then
        modelPoint = modelPoint or { model:GetPoint(1) }
        model:ClearAllPoints()
        if on then model:SetAllPoints(box) elseif modelPoint[1] then model:SetPoint(unpack(modelPoint)) end
    end
    if weapon then
        weaponPoint = weaponPoint or { weapon:GetPoint(1) }
        weapon:ClearAllPoints()
        if on then
            weapon:SetPoint("TOP", box, "BOTTOM", -(weapon:GetWidth() + WEAPON_GAP), -WEAPON_DROP)
        elseif weaponPoint[1] then
            weapon:SetPoint(unpack(weaponPoint))
        end
    end
end

local function FadeGame()
    local frame = InspectFrame
    if CP.Forever() then
        game.Fade(frame.Bg)
        game.Fade(frame.TopTileStreaks)
        local inset = frame.Inset
        if inset then
            game.Fade(inset.Bg)
            game.Fade(inset.NineSlice)
        end
        return CopyScene()
    end
    game.Fade(frame.NineSlice)
    game.Fade(frame.PortraitContainer)
    game.Fade(frame.Bg)
    game.Fade(frame.TopTileStreaks)
    local inset = frame.Inset
    if inset then
        game.Fade(inset.Bg)
        game.Fade(inset.NineSlice)
    end
    FadeModel()
    game.FadeClose(frame.CloseButton)
    for _, mode in ipairs(frame.ModeTabs and frame.ModeTabs.Tabs or NONE) do game.TintSideTab(mode) end
    local talents = InspectPaperDollFrame and InspectPaperDollFrame.InspectTalents
    if talents then
        game.TintTree(talents, CP.TAB_RGB)
        game.Tint(talents:GetHighlightTexture(), T.accent, HOVER_ALPHA)
    end
    game.Restyle(frame.TitleContainer and frame.TitleContainer.TitleText, CP.TITLE_SIZE, T.fg)
    game.Restyle(InspectLevelText, LEVEL_SIZE, T.fg)
end

local function ShowBodies()
    local picked = hasHistory and tab or "player"
    IP.switch:SetShown(hasHistory)
    Parts.PaintTabs(IP.switch, picked)
    for key, body in pairs(IP.bodies) do body:SetShown(key == picked) end
end

function IP.SetHistory(on)
    hasHistory = on == true
    ShowBodies()
end

local function Picked(key)
    tab = key
    ShowBodies()
end

local function Build()
    built = true
    Measure()
    local frame = InspectFrame
    back = CP.Chrome(frame)
    if InspectModelFrame then CP.ModelPanel(back, InspectModelFrame) end
    if CP.Forever() then
        box = CP.ModelBox(back, _G.InspectHeadSlot, _G.InspectTrinket1Slot, InspectModelFrame,
            InspectPaperDollFrame)
        IP.box = box
        if InspectPaperDollFrame then InspectPaperDollFrame:HookScript("OnShow", CopyScene) end
    end
    local pane = CreateFrame("Frame", nil, frame)
    if CP.Forever() then
        pane:SetPoint("TOPRIGHT", 0, -FOREVER_TOP)
        pane:SetPoint("BOTTOMRIGHT", 0, FOREVER_EDGE)
    else
        pane:SetPoint("TOPRIGHT", 0, -CP.HEADER)
        pane:SetPoint("BOTTOMRIGHT")
    end
    pane:SetWidth(PANE_W)
    pane:SetFrameLevel(frame:GetFrameLevel() + PANE_LEVEL)
    if CP.Forever() then
        local art = CP.ClassArt(back)
        art:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, FOREVER_TOP - TITLE_H)
        art:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT")
        IP.classArt = art
    end
    CP.Split(back, pane, FOREVER_TOP - TITLE_H, FOREVER_EDGE)
    IP.pane = pane
    local forever = CP.Forever()
    IP.switch = Parts.Tabs(pane, IP.BODY_W, LABELS, Picked, forever)
    IP.switch:SetPoint("BOTTOM", 0, forever and 0 or SWITCH_GAP)
    IP.bodies = {}
    for _, item in ipairs(LABELS) do
        local body = CreateFrame("Frame", nil, pane)
        body:SetPoint("TOPLEFT", EDGE, -IP.BODY_Y)
        body:SetPoint("BOTTOMRIGHT", -EDGE, SWITCH_H + 2 * SWITCH_GAP)
        IP.bodies[item.key] = body
    end
    ShowBodies()
end

local function Install()
    installed = true
    events = CreateFrame("Frame")
    events:SetScript("OnEvent", OnEvent)
    InspectFrame:HookScript("OnShow", Shown)
    InspectFrame:HookScript("OnHide", Hidden)
    hooksecurefunc("FrameTemplate_SetButtonBarHeight", BarSet)
    Build()
    mover = CP.Movable(InspectFrame, POSITION, IP.On)
end

local function Apply()
    local on = IP.On()
    if on and not installed then
        if not InspectFrame then
            if not loadHooked then
                loadHooked = true
                EventUtil.ContinueOnAddOnLoaded(INSPECT_ADDON, Apply)
            end
            return
        end
        Install()
    end
    if not installed then return end
    Widen(on)
    Fit(on)
    if on then
        FadeGame()
        events:RegisterEvent("INSPECT_READY")
    else
        game.Restore()
        events:UnregisterAllEvents()
        waiting = false
    end
    back:SetShown(on)
    if back.cross then back.cross:SetShown(on) end
    IP.pane:SetShown(on)
    CP.ShowMover(mover, on)
    for i = 1, #applies do applies[i](on) end
    if on and InspectFrame:IsShown() then Shown() end
end
IP.Apply = Apply

S.OnChange(function(key)
    if key == "enabled" or key:find("^inspectPanel") then Apply() end
end)
ns.OnApply(Apply)
