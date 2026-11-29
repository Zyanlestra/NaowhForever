-- Score.lua: the Gear Score card: the score big, a bar to its share of the best, and the best under it; a bare card centres it all, bigger, under the game's plate on Forever (CP.ScoreCard).
local ns = _G.NaowhForever

local T = ns.THEME
local S = ns.QoLSettings
local CP = ns.CharacterPanel
local C = CP.C

local CARD_W = CP.PANE_W - 2 * CP.EDGE
local KICKER_SIZE = C.SMALL_SIZE
local VALUE_TOP, VALUE_SIZE = 13, 26
local SHADOW_ALPHA, SHADOW_X = C.SHADOW_ALPHA, C.SHADOW_X
local BAR_TOP, BAR_H = 46, 6
local LEGEND_GAP, LEGEND_SIZE = 4, C.SMALL_SIZE
local LEGEND_BOTTOM = 2
local BARE_VALUE_SIZE, BARE_LEGEND_SIZE = 34, C.TEXT_SIZE
local BARE_H = VALUE_TOP + BARE_VALUE_SIZE + LEGEND_GAP + BARE_LEGEND_SIZE + LEGEND_BOTTOM
local TRACK_GREY = C.TRACK_GREY
local GOAL_RGB, BLACK_RGB = C.GOLD_RGB, C.BLACK_RGB
local TICK_W, TICK_OUT = 2, 3
local REST_LAYER, GOAL_LAYER = 2, 2
local NO_LEVEL = 0
local TENTHS = 10
local WAITING = "..."
local LEVEL_COMPARE, BOTH_COMPARE = ns.NaowhScore.COMPARE.LEVEL, ns.NaowhScore.COMPARE.BOTH
local TEXT_KICKER = ns.L("GEAR SCORE")
local TEXT_PLATE = ns.L("Gear Score")
local PLATE_GAP = 2
local FOREVER_VALUE_SIZE = 26
local PLATE_LIFT = C.PLATE_H + PLATE_GAP + FOREVER_VALUE_SIZE - VALUE_TOP - BARE_VALUE_SIZE
local TEXT_LEVEL_BEST, TEXT_BEST = ns.L("Level %d best %%.1f"), ns.L("Best %.1f")

local legends = {}

local function Legend(ofLevel, level, best)
    local key = ofLevel and level or NO_LEVEL
    local byLevel = legends[key]
    if not byLevel then
        byLevel = {}
        legends[key] = byLevel
    end
    local tenths = math.floor(best * TENTHS + C.HALF)
    local text = byLevel[tenths]
    if not text then
        text = (ofLevel and TEXT_LEVEL_BEST:format(level) or TEXT_BEST):format(tenths / TENTHS)
        byLevel[tenths] = text
    end
    return text
end

local function PaintGoal(card, level, best)
    local goal = S.Get("naowhScoreCompare") == BOTH_COMPARE and ns.NaowhScore.Best(level)
    local show = goal and best and goal < best
    card.goal:SetShown(show and true or false)
    if not show then return end
    local x = math.floor(card.barW * goal / best + C.HALF)
    card.goal:ClearAllPoints()
    card.goal:SetPoint("CENTER", card.bar, "LEFT", x, 0)
end

local function Fill(card, x)
    local rest = card.rest
    rest:ClearAllPoints()
    rest:SetPoint("TOPLEFT", card.bar, "TOPLEFT", x, 0)
    rest:SetPoint("BOTTOMRIGHT", card.bar, "BOTTOMRIGHT")
    rest:SetShown(x < card.barW)
end

local function Bar(parent)
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetPoint("TOPLEFT", 0, -BAR_TOP)
    bar:SetHeight(BAR_H)
    local edge = bar:CreateTexture(nil, "BACKGROUND")
    edge:SetColorTexture(BLACK_RGB.r, BLACK_RGB.g, BLACK_RGB.b, 1)
    ns.PixelInset(edge, C.RING_OUT)
    parent.segments = {}
    for i, band in ipairs(ns.NaowhScore.BANDS) do
        local segment = bar:CreateTexture(nil, "ARTWORK")
        segment:SetColorTexture(band[3], band[4], band[5], 1)
        parent.segments[i] = segment
    end
    parent.rest = bar:CreateTexture(nil, "ARTWORK", nil, REST_LAYER)
    parent.rest:SetColorTexture(TRACK_GREY, TRACK_GREY, TRACK_GREY, 1)
    parent.best = ns.Font(parent, LEGEND_SIZE, nil, T.muted)
    parent.best:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT", 0, -LEGEND_GAP)
    parent.goal = bar:CreateTexture(nil, "OVERLAY", nil, GOAL_LAYER)
    parent.goal:SetColorTexture(GOAL_RGB.r, GOAL_RGB.g, GOAL_RGB.b, 1)
    parent.goal:SetSize(TICK_W, BAR_H + TICK_OUT * 2)
    parent.goal:Hide()
    return bar
end

CP.BADGE_H = BAR_TOP + BAR_H + LEGEND_GAP + LEGEND_SIZE + LEGEND_BOTTOM
CP.BARE_H = BARE_H

function CP.ScoreLift()
    return CP.Forever() and PLATE_LIFT or 0
end
CP.WAITING = WAITING
CP.CARD_W, CP.LEGEND_SIZE, CP.LEGEND_GAP, CP.GOAL_RGB = CARD_W, LEGEND_SIZE, LEGEND_GAP, GOAL_RGB

function CP.PaintScoreCard(card, score, level)
    local Score = ns.NaowhScore
    card.value:SetText(Score.Colored(score, level))
    local ofLevel = S.Get("naowhScoreCompare") == LEVEL_COMPARE
    local best = Score.Best(ofLevel and level or nil)
    local share = Score.Grade(score, level) or 0
    Fill(card, math.floor(card.barW * math.min(1, share) + C.HALF))
    card.best:SetText(best and Legend(ofLevel, level, best) or "")
    PaintGoal(card, level, best)
end

function CP.ScoreCardWaiting(card)
    card.value:SetText(WAITING)
    Fill(card, 0)
    card.best:SetText("")
    card.goal:Hide()
end

function CP.SizeScoreCard(card, width)
    card.barW = width
    card:SetWidth(width)
    card.bar:SetWidth(width)
    for i, segment in ipairs(card.segments) do
        local band = ns.NaowhScore.BANDS[i]
        segment:ClearAllPoints()
        segment:SetPoint("TOPLEFT", band[1] * width, 0)
        segment:SetSize((band[2] - band[1]) * width, BAR_H)
    end
end

local function Plated(card)
    card.kicker:Hide()
    card.plate = CP.Plate(card)
    card.plate:SetPoint("TOP")
    card.plate.title:SetText(TEXT_PLATE)
    card.value:SetFont(ns.UIFontPath(), FOREVER_VALUE_SIZE, "")
    card.value:ClearAllPoints()
    card.value:SetPoint("TOP", 0, -(C.PLATE_H + PLATE_GAP))
end

function CP.ScoreCard(parent, width, bare)
    local card = CreateFrame("Button", nil, parent)
    card:SetHeight(CP.BADGE_H)
    local kicker = ns.Font(card, KICKER_SIZE, nil, T.accentSoft)
    kicker:SetPoint("TOPLEFT")
    kicker:SetText(TEXT_KICKER)
    card.kicker = kicker
    card.value = ns.Font(card, bare and BARE_VALUE_SIZE or VALUE_SIZE, nil, T.fg)
    card.value:SetPoint("TOPLEFT", 0, -VALUE_TOP)
    card.value:SetShadowColor(BLACK_RGB.r, BLACK_RGB.g, BLACK_RGB.b, SHADOW_ALPHA)
    card.value:SetShadowOffset(SHADOW_X, -SHADOW_X)
    card.bar = Bar(card)
    CP.SizeScoreCard(card, width or CARD_W)
    if bare then
        card.bar:Hide()
        kicker:ClearAllPoints()
        kicker:SetPoint("TOP")
        card.value:ClearAllPoints()
        card.value:SetPoint("TOP", 0, -VALUE_TOP)
        card.best:SetFont(ns.UIFontPath(), BARE_LEGEND_SIZE, "")
        card.best:ClearAllPoints()
        card.best:SetPoint("TOP", card.value, "BOTTOM", 0, -LEGEND_GAP)
        card:SetHeight(BARE_H)
        if CP.Forever() then Plated(card) end
    end
    return card
end
