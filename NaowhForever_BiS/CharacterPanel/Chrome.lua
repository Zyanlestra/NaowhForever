-- Chrome.lua: the character panel dressed in the BiS List's look, or on Forever the game's frame over Naowh's art.
local ns = _G.NaowhForever

local T = ns.THEME
local S = ns.QoLSettings
local CP = ns.CharacterPanel
local St = ns.Shared.Style
local Parts = ns.Shared.Parts
local StatsLook = CP.StatsLook

local TOGGLE_EDGE, TOGGLE_W, LINK_GAP = 6, 28, 12
local BADGE_MID_FALLBACK = 32
local COVER_LIFT = 20
local LEVEL_STRIP_Y = 2
local SIDE_TABS, SIDEBAR_TABS = 6, 3
local TEXTURE = CP.C.TEXTURE
local SIDE_TAB, SIDEBAR_TAB = "CharacterFrameModeTab", "PaperDollSidebarTab"
local TEXT_BIS_LIST = ns.L(" BiS List")
local POSITION = "characterPanelPosition"
local BIS_BUTTON = ns.L("BiS List")
local BIS_W, BIS_H = 66, 22
local TAB_RGB, HOVER_ALPHA = CP.C.TAB_RGB, CP.C.HOVER_ALPHA
local MODEL_ART = { "BackgroundTopLeft", "BackgroundTopRight", "BackgroundBotLeft", "BackgroundBotRight",
    "BackgroundOverlay" }
local GROW = CP.C.GROW
local game = CP.PanelArt
local chrome, installed, levelMoved, frameH, weaponPoint, modelPoints

local function OpenBis()
    ns.OpenBisWindow()
end

local function BisLink(parent)
    local bis = Parts.Link(parent, OpenBis, true)
    Parts.SetLink(bis, Parts.Inline(St.STAR, St.BIS_RGB, Parts.CARD_DROP) .. TEXT_BIS_LIST)
    return bis
end

local function Cover(frame, controls)
    local cover = CreateFrame("Frame", nil, PaperDollFrame or frame)
    cover:SetAllPoints(controls)
    cover:SetFrameLevel(CharacterModelScene:GetFrameLevel() + COVER_LIFT)
    cover:EnableMouse(true)
    BisLink(cover):SetPoint("RIGHT", frame.LeftPaneHost, "TOPRIGHT", -(TOGGLE_EDGE + TOGGLE_W + LINK_GAP),
        -(CP.BADGE_MID or BADGE_MID_FALLBACK))
    return cover
end

local function FadeModel()
    local model = CharacterModelScene
    if model then
        for _, key in ipairs(MODEL_ART) do game.Fade(model[key]) end
    end
end

local function CopyScene()
    CP.CopyScene(chrome.box, CharacterModelScene)
    FadeModel()
end

local function Grow(on)
    local frame, weapon = CharacterFrame, _G.CharacterMainHandSlot
    frameH = frameH or frame:GetHeight()
    frame:SetHeight(frameH + (on and GROW or 0))
    if not weapon then return end
    weaponPoint = weaponPoint or { weapon:GetPoint(1) }
    local point, relative, relativePoint, x, y = unpack(weaponPoint)
    if not point then return end
    weapon:ClearAllPoints()
    weapon:SetPoint(point, relative, relativePoint, x, y + (on and GROW or 0))
end

local function FitModel(on)
    local model, box = CharacterModelScene, chrome.box
    if not (model and box) then return end
    if not modelPoints then
        modelPoints = {}
        for i = 1, model:GetNumPoints() do modelPoints[i] = { model:GetPoint(i) } end
    end
    model:ClearAllPoints()
    if on then return model:SetAllPoints(box) end
    for _, point in ipairs(modelPoints) do model:SetPoint(unpack(point)) end
end

local function Resized()
    frameH = CharacterFrame:GetHeight()
    if CP.On() then Grow(true) end
end

local function ShowClassArt()
    chrome.classArt:SetShown(chrome.hasClassArt == true and CharacterFrame.RightPaneHost:IsShown())
end

local function GameButton(frame)
    local holder = CreateFrame("Frame", nil, PaperDollFrame or frame)
    holder:SetAllPoints(frame.LeftPaneHost)
    holder:SetFrameLevel(frame.LeftPaneHost:GetFrameLevel() + COVER_LIFT)
    local bis = ns.Button(holder, BIS_BUTTON, BIS_W, BIS_H, OpenBis)
    local toggle = frame.RightPaneToggleButton
    if toggle then
        bis:SetPoint("RIGHT", toggle, "LEFT", -LINK_GAP, 0)
    else
        bis:SetPoint("RIGHT", frame.LeftPaneHost, "TOPRIGHT", -(TOGGLE_EDGE + TOGGLE_W + LINK_GAP),
            -BADGE_MID_FALLBACK)
    end
    return holder
end

local function Build()
    local frame = CharacterFrame
    chrome = CP.Chrome(frame)
    if CP.Forever() then
        chrome.box = CP.ModelBox(chrome, CharacterHeadSlot, _G.CharacterTrinket1Slot, frame.LeftPaneHost,
            PaperDollFrame)
        chrome.cover = GameButton(frame)
        local right = frame.RightPaneHost
        chrome.classArt = CP.ClassArt(chrome)
        chrome.classArt:SetAllPoints(right)
        chrome.hasClassArt = CP.PaintClassArt(chrome.classArt, select(2, UnitClass("player")))
        right:HookScript("OnShow", ShowClassArt)
        right:HookScript("OnHide", ShowClassArt)
        ShowClassArt()
        if frame.UpdateSize then hooksecurefunc(frame, "UpdateSize", Resized) end
        return
    end
    CP.ModelPanel(chrome, frame.LeftPaneHost)
    CP.Split(chrome, frame.RightPaneHost)
    local controls = CharacterModelScene and CharacterModelScene.ControlFrame
    if controls then chrome.cover = Cover(frame, controls) end
end

local function FadeAmmo()
    local ammo = _G.CharacterAmmoSlot
    if not ammo then return end
    for _, region in ipairs({ ammo:GetRegions() }) do
        if region ~= ammo.icon and region:GetObjectType() == TEXTURE then game.Fade(region) end
    end
end

local function PaperDollShown()
    if not CP.On() then return end
    if CP.Forever() then return CopyScene() end
    FadeModel()
end

local function FadeGame()
    local frame = CharacterFrame
    game.Fade(frame.NineSlice)
    game.Fade(frame.PortraitContainer)
    game.FadeRegions(frame.LeftPaneHost)
    local right = frame.RightPaneHost
    game.FadeRegions(right)
    if right then
        for _, child in ipairs({ right:GetChildren() }) do game.Fade(child) end
    end
    FadeModel()
    game.Fade(CharacterLevelTextBackground)
    game.FadeTree(PaperDollFrame and PaperDollFrame.TopBackgroundStripHost)
    game.FadeRegions(CharacterStatsPaneScrollBox)
    FadeAmmo()
    game.FadeClose(frame.CloseButton)
end

local function TintSidebarTab(tab)
    for _, region in ipairs({ tab:GetRegions() }) do
        if region ~= tab.Icon and region:GetObjectType() == TEXTURE then game.Tint(region, TAB_RGB) end
    end
    game.Tint(tab:GetCheckedTexture(), T.accent)
    game.Tint(tab:GetHighlightTexture(), T.accent, HOVER_ALPHA)
end

local function TintGame()
    for i = 1, SIDE_TABS do game.TintSideTab(_G[SIDE_TAB .. i]) end
    for i = 1, SIDEBAR_TABS do
        local tab = _G[SIDEBAR_TAB .. i]
        if tab then TintSidebarTab(tab) end
    end
    local toggle = CharacterFrame.RightPaneToggleButton
    if toggle then
        game.Tint(toggle:GetNormalTexture(), T.muted)
        game.Tint(toggle:GetPushedTexture(), T.accent)
    end
    game.TintTree(CharacterStatsPaneScrollBox and CharacterStatsPaneScrollBox.ScrollBar, T.muted)
    game.FadeTree(CharacterModelScene and CharacterModelScene.ControlFrame)
end

local function PlaceLevel(onRow)
    local info, strip = PaperDollLevelInfo, PaperDollFrame and PaperDollFrame.TopBackgroundStripHost
    if not (info and strip) or (not onRow and not levelMoved) then return end
    info:ClearAllPoints()
    if onRow then
        info:SetPoint("CENTER", CharacterFrame.LeftPaneHost, "TOP", 0, -CP.BADGE_MID)
    else
        info:SetPoint("CENTER", strip, "CENTER", 0, -LEVEL_STRIP_Y)
    end
    levelMoved = onRow
end

local function StatsList()
    return CharacterStatsPaneScrollBox and CharacterStatsPaneScrollBox.ScrollBox
end

local function Install()
    installed = true
    Build()
    chrome.mover = CP.Movable(CharacterFrame, POSITION, CP.On)
    if PaperDollFrame then PaperDollFrame:HookScript("OnShow", PaperDollShown) end
    local list = StatsList()
    if list and ScrollUtil and ScrollUtil.AddInitializedFrameCallback then
        ScrollUtil.AddInitializedFrameCallback(list, CP.Forever() and StatsLook.Plate or StatsLook.Style, chrome, true)
    end
end

local function ShowChrome(on)
    chrome:SetShown(on)
    CP.ShowMover(chrome.mover, on)
    if chrome.cross then chrome.cross:SetShown(on) end
    if chrome.cover then chrome.cover:SetShown(on) end
end

local function FadePanes()
    local frame = CharacterFrame
    game.Fade(CharacterLevelTextBackground)
    game.FadeTree(PaperDollFrame and PaperDollFrame.TopBackgroundStripHost)
    game.FadeRegions(frame.LeftPaneHost)
    game.FadeRegions(frame.RightPaneHost)
    game.FadeRegions(CharacterStatsPaneScrollBox)
end

local function Dress()
    ShowChrome(true)
    if CP.Forever() then
        FadePanes()
        Grow(true)
        FitModel(true)
        StatsLook.PlateAll(StatsList())
        return CopyScene()
    end
    FadeGame()
    TintGame()
    game.Restyle(CharacterFrameTitleText, CP.TITLE_SIZE, T.fg)
    game.Restyle(CharacterLevelText, CP.LEVEL_SIZE, T.fg)
    PlaceLevel(true)
    StatsLook.StyleAll(StatsList())
end

local function Apply()
    local on = CP.On()
    if on and not installed and CharacterFrame then Install() end
    if not installed then return end
    if on then return Dress() end
    game.Restore()
    if CP.Forever() then
        Grow(false)
        FitModel(false)
    end
    PlaceLevel(false)
    StatsLook.Unstyle()
    ShowChrome(false)
end

local function OnSetting(key)
    if key == "enabled" or key:find("^characterPanel") then Apply() end
end

S.OnChange(OnSetting)
ns.OnApply(Apply)
