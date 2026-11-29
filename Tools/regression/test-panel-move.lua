-- Run with Lua 5.1 from the repository root: the character and inspect windows dragged by their title bar
-- (CharacterPanel/Move.lua). Nothing is hooked until a panel asks; the strip lies over the title, clear of the
-- close button; a drag while the panel is on moves the game's window and keeps its spot per account; the spot
-- is put back after the game's panel manager places its windows; nothing moves while the panel is off, while
-- the window is hidden, or in combat on a protected window; and each window keeps its own spot.
local checks = 0
local function check(name, ok)
    checks = checks + 1
    assert(ok, name)
end

local hooks, account = {}, {}
local state = { combat = false }
local UIPARENT = { name = "UIParent" }

local function Frame(parent)
    local f = { parent = parent, points = {}, scripts = {}, shown = true, level = 1, calls = {} }
    function f:SetPoint(point, relative, relativePoint, x, y)
        self.points[point] = { relative, relativePoint, x, y }
        self.last = { point, relative, relativePoint, x, y }
    end
    function f:ClearAllPoints() self.points = {}; self.last = nil; self.calls.clear = (self.calls.clear or 0) + 1 end
    function f:GetPoint() if self.last then return unpack(self.last) end end
    function f:SetHeight(h) self.h = h end
    function f:SetFrameLevel(level) self.level = level end
    function f:GetFrameLevel() return self.level end
    function f:EnableMouse(on) self.mouse = on end
    function f:RegisterForDrag(button) self.drag = button end
    function f:SetScript(script, fn) self.scripts[script] = fn end
    function f:SetShown(on) self.shown = on and true or false end
    function f:IsShown() return self.shown end
    function f:IsProtected() return self.protected == true end
    function f:SetMovable(on) self.movable = on end
    function f:StartMoving() self.calls.start = (self.calls.start or 0) + 1 end
    function f:StopMovingOrSizing() self.calls.stop = (self.calls.stop or 0) + 1 end
    function f:SetUserPlaced(on) self.userPlaced = on end
    return f
end

local CP = { HEADER = 20 }
local ns = { CharacterPanel = CP, AccountSettings = function() return account end }
local env = setmetatable({
    CreateFrame = function(_, _, parent) return Frame(parent) end,
    hooksecurefunc = function(name, fn)
        hooks[name] = hooks[name] or {}
        table.insert(hooks[name], fn)
    end,
    InCombatLockdown = function() return state.combat end,
    UIParent = UIPARENT,
    UpdateUIPanelPositions = function() end,
}, { __index = _G })
env._G = env
env.NaowhForever = ns

local chunk = assert(loadfile("NaowhForever_BiS/CharacterPanel/Move.lua"))
setfenv(chunk, env)
chunk()

local function Fire(name)
    for _, fn in ipairs(hooks[name] or {}) do fn() end
end

check("nothing hooked at load", next(hooks) == nil)
check("no window, no mover", CP.Movable(nil, "x", function() return true end) == nil and next(hooks) == nil)

local on = { character = true, inspect = true }
local character, inspect = Frame(), Frame()
character.level = 10
character:SetPoint("TOPLEFT", UIPARENT, "TOPLEFT", 16, -116)
local mover = CP.Movable(character, "characterPanelPosition", function() return on.character end)
local strip = mover.strip
check("a strip over the title bar, the close button left free", strip.parent == character
    and strip.points.TOPLEFT and strip.points.TOPRIGHT and strip.points.TOPRIGHT[1] == -28 and strip.h == 20)
check("above the window's own parts, dragged with the left button", strip.level == 10 + 40 and strip.mouse == true
    and strip.drag == "LeftButton")
check("the game's panel manager hooked once", #hooks.ShowUIPanel == 1 and #hooks.HideUIPanel == 1
    and #hooks.UpdateUIPanelPositions == 1)

local other = CP.Movable(inspect, "inspectPanelPosition", function() return on.inspect end)
check("and still once with the inspect window too", #hooks.ShowUIPanel == 1 and other.strip.parent == inspect)

Fire("ShowUIPanel")
check("nothing placed before you moved it", character.calls.clear == nil)

strip.scripts.OnDragStart(strip)
check("a drag moves the game's window", character.movable == true and character.calls.start == 1)
character:SetPoint("CENTER", UIPARENT, "CENTER", 120, 40)
Fire("UpdateUIPanelPositions")
check("not put back while you are still dragging it", character.last[4] == 120)
strip.scripts.OnDragStop(strip)
check("let go: stopped, not left to the game's own memory", character.calls.stop == 1 and character.userPlaced == false)
local spot = account.characterPanelPosition
check("its spot kept per account", spot and spot[1] == "CENTER" and spot[2] == "CENTER" and spot[3] == 120
    and spot[4] == 40)

strip.scripts.OnDragStart(strip)
character:SetPoint("TOP", UIPARENT, "TOP", 0, -60)
Fire("UpdateUIPanelPositions")
check("nor the spot from before while a new drag is under way", character.last[1] == "TOP")
character:SetPoint("CENTER", UIPARENT, "CENTER", 120, 40)
strip.scripts.OnDragStop(strip)

character:SetPoint("TOPLEFT", UIPARENT, "TOPLEFT", 16, -116)
Fire("ShowUIPanel")
check("put back where you left it after the game places it", character.last[1] == "CENTER"
    and character.last[2] == UIPARENT and character.last[4] == 120 and character.last[5] == 40)
check("the inspect window left alone, with no spot of its own", inspect.calls.clear == nil)

character:SetPoint("TOPLEFT", UIPARENT, "TOPLEFT", 16, -116)
character.shown = false
Fire("HideUIPanel")
check("not while it is hidden", character.last[1] == "TOPLEFT")
character.shown = true

on.character = false
Fire("UpdateUIPanelPositions")
check("not while the panel is off: the game's spot stays", character.last[1] == "TOPLEFT")
strip.scripts.OnDragStart(strip)
check("and no drag", character.calls.start == 2)
CP.ShowMover(mover, false)
check("the strip hidden with the panel", strip.shown == false)
CP.ShowMover(mover, true)
CP.ShowMover(nil, true)
check("and back with it", strip.shown == true)
on.character = true

state.combat, character.protected = true, true
Fire("ShowUIPanel")
strip.scripts.OnDragStart(strip)
check("in combat a protected window is neither moved nor placed", character.last[1] == "TOPLEFT"
    and character.calls.start == 2)
character.protected = false
Fire("ShowUIPanel")
check("an unprotected one is, in combat too", character.last[1] == "CENTER")
state.combat = false

local ostrip = other.strip
ostrip.scripts.OnDragStart(ostrip)
inspect:SetPoint("TOPLEFT", UIPARENT, "TOPLEFT", 300, -80)
ostrip.scripts.OnHide(ostrip)
check("a window hidden mid-drag stops and keeps where it got to", inspect.calls.stop == 1
    and account.inspectPanelPosition[3] == 300)
check("each window its own spot", account.characterPanelPosition[3] == 120)
ostrip.scripts.OnDragStop(ostrip)
check("a stop with no drag does nothing", inspect.calls.stop == 1)

account.characterPanelPosition = "junk"
character:SetPoint("TOPLEFT", UIPARENT, "TOPLEFT", 16, -116)
Fire("ShowUIPanel")
check("a broken saved spot is ignored", character.last[1] == "TOPLEFT")

print("test-panel-move: " .. checks .. " checks passed")
