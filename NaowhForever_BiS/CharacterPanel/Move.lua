-- Move.lua: the character and inspect windows dragged by their title bar while Naowh's panel is on, each kept where you left it (CP.Movable).
local ns = _G.NaowhForever

local CP = ns.CharacterPanel

local DRAG_BUTTON = "LeftButton"
local CLOSE_ROOM = 28
local STRIP_LEVEL = 40

local movers = {}

local function Saved(mover)
    local spot = ns.AccountSettings()[mover.key]
    return type(spot) == "table" and spot[1] and spot or nil
end

local function Free(window)
    return not (InCombatLockdown() and window:IsProtected())
end

local function Place(mover)
    local window = mover.window
    if mover.moving or not (mover.isOn() and window:IsShown() and Free(window)) then return end
    local spot = Saved(mover)
    if not spot then return end
    window:ClearAllPoints()
    window:SetPoint(spot[1], UIParent, spot[2], spot[3], spot[4])
end

local function PlaceAll()
    for _, mover in ipairs(movers) do Place(mover) end
end

local function DragStart(strip)
    local mover = strip.mover
    local window = mover.window
    if mover.moving or not (mover.isOn() and Free(window)) then return end
    mover.moving = true
    window:SetMovable(true)
    window:StartMoving()
end

local function DragStop(strip)
    local mover = strip.mover
    if not mover.moving then return end
    mover.moving = false
    local window = mover.window
    window:StopMovingOrSizing()
    window:SetUserPlaced(false)
    local point, _, relativePoint, x, y = window:GetPoint(1)
    ns.AccountSettings()[mover.key] = { point, relativePoint, x, y }
end

local function Strip(mover)
    local window = mover.window
    local strip = CreateFrame("Frame", nil, window)
    strip:SetPoint("TOPLEFT")
    strip:SetPoint("TOPRIGHT", -CLOSE_ROOM, 0)
    strip:SetHeight(CP.HEADER)
    strip:SetFrameLevel(window:GetFrameLevel() + STRIP_LEVEL)
    strip:EnableMouse(true)
    strip:RegisterForDrag(DRAG_BUTTON)
    strip:SetScript("OnDragStart", DragStart)
    strip:SetScript("OnDragStop", DragStop)
    strip:SetScript("OnHide", DragStop)
    strip.mover = mover
    return strip
end

function CP.Movable(window, key, isOn)
    if not window then return nil end
    local mover = { window = window, key = key, isOn = isOn }
    mover.strip = Strip(mover)
    if #movers == 0 then
        hooksecurefunc("ShowUIPanel", PlaceAll)
        hooksecurefunc("HideUIPanel", PlaceAll)
        if UpdateUIPanelPositions then hooksecurefunc("UpdateUIPanelPositions", PlaceAll) end
    end
    movers[#movers + 1] = mover
    return mover
end

function CP.ShowMover(mover, on)
    if mover then mover.strip:SetShown(on) end
end
