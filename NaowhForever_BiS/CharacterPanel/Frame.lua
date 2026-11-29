-- Frame.lua: the frame both panels wear, ours or on Forever the game's (CP.Chrome, CP.ModelPanel, CP.Split, CP.Plate, CP.ClassArt).
local ns = _G.NaowhForever

local T = ns.THEME
local CP = ns.CharacterPanel
local C = CP.C
local St = ns.Shared.Style
local Parts = ns.Shared.Parts

local HEADER = 20
local LOGO = 14
local LOGO_IN = 6
local MODEL_INSET = 4
local CLOSE = 10
local TITLE_SIZE, LEVEL_SIZE = C.TEXT_SIZE, 14
local BACKDROP_ALPHA = St.BACKDROP_ALPHA
local MODEL_ALPHA = 0.35

local BOX_GAP = 10
local SCENE_RIGHT, SCENE_BOTTOM = 80, 130
local SCENE_BLEED = 3
local SCENE_BACKING_SUBLEVEL = -1
local CLASS_ART, CLASS_ART_SUBLEVEL = "UI-Character-Info-%s-BG", -4
local SCENE_TOP, SCENE_CUT = 0.0392156862745098, 0.62
local SCENE = {
    { "BackgroundTopLeft", "TOPLEFT", "BOTTOMRIGHT", 1 - SCENE_RIGHT, SCENE_BOTTOM - 1, nil, nil,
        { 0.171875, 1, SCENE_TOP, 1 } },
    { "BackgroundTopRight", "TOPRIGHT", "BOTTOMRIGHT", 0, SCENE_BOTTOM - 1, SCENE_RIGHT, nil,
        { 0, 0.296875, SCENE_TOP, 1 } },
    { "BackgroundBotLeft", "BOTTOMLEFT", "BOTTOMRIGHT", 1 - SCENE_RIGHT, 0, nil, SCENE_BOTTOM,
        { 0.171875, 1, 0, SCENE_CUT } },
    { "BackgroundBotRight", "BOTTOMRIGHT", nil, nil, nil, SCENE_RIGHT, SCENE_BOTTOM,
        { 0, 0.296875, 0, SCENE_CUT } },
}
local SCENE_OVERLAY = "UI-Character-Info-RaceBG-Overlay"
local CORNER, SIDE, BORDER_OUT, SIDE_IN = 7, 5, 4, 1
local CORNERS = {
    { "TOPLEFT", -1, 1, 0.8046875, 0.859375 },
    { "TOPRIGHT", 1, 1, 0.734375, 0.7890625 },
    { "BOTTOMLEFT", -1, -1, 0.6640625, 0.71875 },
    { "BOTTOMRIGHT", 1, -1, 0.59375, 0.6484375 },
}
local CORNER_L, CORNER_R = 0.40625, 0.43359375
local SIDES = {
    { 1, 3, "TOPLEFT", "BOTTOMLEFT", "BOTTOMLEFT", "TOPLEFT", -SIDE_IN, 0, true, 0.0625, 0.375, 0, 1 },
    { 2, 4, "TOPRIGHT", "BOTTOMRIGHT", "BOTTOMRIGHT", "TOPRIGHT", SIDE_IN, 0, true, 0.5, 0.8125, 0, 1 },
    { 1, 2, "TOPLEFT", "TOPRIGHT", "TOPRIGHT", "TOPLEFT", 0, SIDE_IN, false, 0, 1, 0.5, 0.8125 },
    { 3, 4, "BOTTOMLEFT", "BOTTOMRIGHT", "BOTTOMRIGHT", "BOTTOMLEFT", 0, -SIDE_IN, false, 0, 1, 0.0625, 0.375 },
}

local function Border(box)
    local corners, sides = {}, {}
    for i, c in ipairs(CORNERS) do
        local corner = box:CreateTexture(nil, "ARTWORK")
        corner:SetTexture(C.BORDER_PARTS)
        corner:SetTexCoord(CORNER_L, CORNER_R, c[4], c[5])
        corner:SetSize(CORNER, CORNER)
        corner:SetPoint(c[1], box, c[1], c[2] * BORDER_OUT, c[3] * BORDER_OUT)
        corners[i] = corner
    end
    for i, s in ipairs(SIDES) do
        local side = box:CreateTexture(nil, "ARTWORK")
        side:SetTexture(s[9] and C.BORDER_SIDES or C.BORDER_ENDS, s[9] and nil or "REPEAT", s[9] and "REPEAT" or nil)
        if s[9] then side:SetVertTile(true) else side:SetHorizTile(true) end
        side:SetTexCoord(s[10], s[11], s[12], s[13])
        if s[9] then side:SetWidth(SIDE) else side:SetHeight(SIDE) end
        side:SetPoint(s[3], corners[s[1]], s[4], s[7], s[8])
        side:SetPoint(s[5], corners[s[2]], s[6], s[7], s[8])
        sides[i] = side
    end
    return { corners = corners, sides = sides }
end

function CP.ModelBox(parent, first, last, fallback, page)
    local box = CreateFrame("Frame", nil, parent)
    if first and last then
        box:SetPoint("TOPLEFT", first, "TOPRIGHT", BOX_GAP, 0)
        box:SetPoint("BOTTOMRIGHT", last, "BOTTOMLEFT", -BOX_GAP, 0)
    else
        box:SetAllPoints(fallback)
    end
    box.border = Border(box)
    local area = CreateFrame("Frame", nil, box)
    area:SetPoint("TOPLEFT", box, "TOPLEFT", -SCENE_BLEED, SCENE_BLEED)
    area:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", SCENE_BLEED, -SCENE_BLEED)
    box.area = area
    box.backing = box:CreateTexture(nil, "BACKGROUND", nil, SCENE_BACKING_SUBLEVEL)
    box.backing:SetColorTexture(0, 0, 0, 1)
    box.backing:SetAllPoints(area)
    box.scene = {}
    for i, s in ipairs(SCENE) do
        local quad = box:CreateTexture(nil, "BACKGROUND")
        quad:SetPoint(s[2], area, s[2])
        if s[3] then quad:SetPoint(s[3], area, s[3], s[4], s[5]) end
        if s[6] then quad:SetWidth(s[6]) end
        if s[7] then quad:SetHeight(s[7]) end
        box.scene[i] = quad
    end
    box.overlay = box:CreateTexture(nil, "BORDER")
    Parts.ForeverAtlas(box.overlay, SCENE_OVERLAY)
    box.overlay:SetAllPoints(area)
    if page then
        local function Follow() box:SetShown(page:IsShown()) end
        page:HookScript("OnShow", Follow)
        page:HookScript("OnHide", Follow)
        Follow()
    end
    return box
end

function CP.CopyScene(box, model)
    if not (box and model) then return end
    for i, s in ipairs(SCENE) do
        local from, quad = model[s[1]], box.scene[i]
        local texture = from and from:GetTexture()
        if texture then
            quad:SetTexture(texture)
            quad:SetTexCoord(unpack(s[8]))
            quad:SetDesaturated(true)
        end
    end
    local overlay = model.BackgroundOverlay
    local alpha = overlay and overlay:GetAlpha()
    if alpha and alpha > 0 then box.overlay:SetAlpha(alpha) end
end

local function CloseCross(close)
    local cross = close:CreateTexture(nil, "OVERLAY")
    cross:SetTexture(St.CROSS, nil, nil, C.FILTER)
    cross:SetSize(CLOSE, CLOSE)
    cross:SetPoint("CENTER")
    cross:SetVertexColor(T.muted.r, T.muted.g, T.muted.b)
    close:HookScript("OnEnter", function() cross:SetVertexColor(T.fg.r, T.fg.g, T.fg.b) end)
    close:HookScript("OnLeave", function() cross:SetVertexColor(T.muted.r, T.muted.g, T.muted.b) end)
    return cross
end

CP.HEADER, CP.TITLE_SIZE, CP.LEVEL_SIZE = HEADER, TITLE_SIZE, LEVEL_SIZE

function CP.Chrome(frame)
    local back = CreateFrame("Frame", nil, frame)
    back:SetAllPoints()
    back:SetFrameLevel(frame:GetFrameLevel())
    if CP.Forever() then
        Parts.ForeverWindowArt(back)
        back.light = Parts.ForeverLight(back, back)
        return back
    end
    back.backdrop = Parts.Backdrop(back)
    back.backdrop:Paint(BACKDROP_ALPHA)
    ns.Border(back, St.BORDER_RGB)
    local rule = ns.Solid(back, "ARTWORK", St.BORDER_RGB, 1)
    rule:SetPoint("TOPLEFT", 0, -HEADER)
    rule:SetPoint("TOPRIGHT", 0, -HEADER)
    ns.Hairline(rule, "h")
    local logo = back:CreateTexture(nil, "ARTWORK")
    logo:SetTexture(St.LOGO_SMALL, nil, nil, C.FILTER)
    logo:SetSize(LOGO, LOGO)
    logo:SetPoint("LEFT", back, "TOPLEFT", LOGO_IN, -HEADER / 2)
    local close = frame.CloseButton
    if close then back.cross = CloseCross(close) end
    return back
end

function CP.ModelPanel(back, box)
    if CP.Forever() then return nil end
    local panel = ns.Solid(back, "BACKGROUND", T.panel, MODEL_ALPHA)
    panel:SetPoint("TOPLEFT", box, "TOPLEFT", MODEL_INSET, -MODEL_INSET)
    panel:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -MODEL_INSET, MODEL_INSET)
    return panel
end

function CP.ClassArt(parent)
    local art = parent:CreateTexture(nil, "BACKGROUND", nil, CLASS_ART_SUBLEVEL)
    art:Hide()
    return art
end

function CP.PaintClassArt(art, class)
    local shown = type(class) == "string" and Parts.ForeverAtlas(art, CLASS_ART:format(class)) or false
    art:SetShown(shown)
    return shown
end

local function Divider(pane, rise, drop)
    local holder = CreateFrame("Frame", nil, pane)
    holder:SetFrameLevel(C.DIVIDER_LEVEL)
    holder:SetPoint("TOPLEFT", 0, C.DIVIDER_Y + (rise or 0))
    holder:SetPoint("BOTTOMLEFT", 0, -(drop or 0))
    holder:SetWidth(C.DIVIDER_W)
    local line = holder:CreateTexture(nil, "OVERLAY")
    Parts.ForeverAtlas(line, C.DIVIDER_ART, true)
    line:SetPoint("TOPLEFT", holder, "TOPLEFT", C.DIVIDER_X, 0)
    line:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT", C.DIVIDER_X, 0)
    return line
end

function CP.Split(back, pane, rise, drop)
    if CP.Forever() then
        pane.divider = Divider(pane, rise, drop)
        return pane.divider
    end
    local split = ns.Solid(back, "ARTWORK", St.BORDER_RGB, 1)
    split:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, 0)
    split:SetPoint("BOTTOMLEFT", pane, "BOTTOMLEFT", 0, 0)
    ns.Hairline(split, "v")
    return split
end

function CP.Plate(parent, size)
    local plate = parent:CreateTexture(nil, "BORDER")
    Parts.ForeverAtlas(plate, C.PLATE_ART)
    plate:SetSize(C.PLATE_W, C.PLATE_H)
    plate.title = ns.Font(parent, size or C.PLATE_SIZE, nil, C.WHITE_RGB)
    plate.title:SetPoint("CENTER", plate, "CENTER", 0, C.PLATE_TITLE_Y)
    return plate
end
