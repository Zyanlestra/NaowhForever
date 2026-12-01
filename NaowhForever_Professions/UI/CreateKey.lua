-- CreateKey.lua: a key for Create. With the game's Replace Enchant prompt up, the press answers it instead: only a secure click may. A druid leaves the form first.
local ns = _G.NaowhForever

local P = ns.Professions

local NAME = "NaowhForeverCreate"
local REPLACE = "REPLACE_ENCHANT"
local DRUID = "DRUID"
local MACRO = "/cancelform"

local create, onCreate, key, events
local druid, crafting

local function OnPreClick(self, _, down)
    if down or InCombatLockdown() or not create:IsVisible() then return end
    local dialog = StaticPopup_FindVisible(REPLACE)
    if dialog then
        self:SetAttribute("clickbutton", dialog:GetButton1())
        self:SetAttribute("type", "click")
    elseif create:IsEnabled() then
        crafting = true
        if druid then self:SetAttribute("type", "macro") end
    end
end

local function OnPostClick(self, _, down)
    if down then return end
    if crafting then
        crafting = false
        onCreate()
    end
    if not InCombatLockdown() then self:SetAttribute("type", nil) end
end

local function Build()
    key = CreateFrame("Button", NAME, UIParent, "SecureActionButtonTemplate")
    key:RegisterForClicks("LeftButtonUp", "LeftButtonDown")
    key:SetAttribute("useOnKeyDown", false)
    key:SetAttribute("macrotext", MACRO)
    druid = select(2, UnitClass("player")) == DRUID
    key:SetScript("PreClick", OnPreClick)
    key:SetScript("PostClick", OnPostClick)
end

local function OnEvent(self)
    self:UnregisterEvent("PLAYER_REGEN_ENABLED")
    Build()
end

local CreateKey = {}
P.CreateKey = CreateKey

function CreateKey.Build(button, onClick)
    create, onCreate = button, onClick
    if not InCombatLockdown() then return Build() end
    events = CreateFrame("Frame")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:SetScript("OnEvent", OnEvent)
end
