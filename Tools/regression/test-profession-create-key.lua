-- Run with Lua 5.1 from the repository root: the Create key presses Create, and with the game's
-- Replace Enchant prompt up it answers that instead. Only a secure click may call
-- C_Item.ReplaceEnchant, so the key is a secure button that clicks the prompt's own button; the
-- addon never calls it or clicks the prompt from Lua. A druid's press leaves the shapeshift form
-- first, as the Create button's own secure layer does: Forever refuses a craft in a form.
local checks = 0
local function check(label, value) assert(value, label); checks = checks + 1 end

local SOURCE = "NaowhForever_Professions/UI/CreateKey.lua"

local frames = {}
local function Frame(name, template)
    local f = { name = name, template = template, attributes = {}, scripts = {}, events = {} }
    function f:SetAttribute(k, v) self.attributes[k] = v end
    function f:SetScript(k, fn) self.scripts[k] = fn end
    function f:RegisterForClicks(...) self.clicks = { ... } end
    function f:RegisterEvent(e) self.events[e] = true end
    function f:UnregisterEvent(e) self.events[e] = nil end
    function f:IsVisible() return self.visible ~= false end
    function f:IsEnabled() return self.enabled ~= false end
    frames[#frames + 1] = f
    return f
end

local state = { combat = false, dialog = nil, class = "WARRIOR" }
local yes = {}
local prompt = { GetButton1 = function() return yes end }
local env = {
    NaowhForever = { Professions = {} },
    CreateFrame = function(_, name, _, template) return Frame(name, template) end,
    InCombatLockdown = function() return state.combat end,
    UnitClass = function() return "Class", state.class end,
    StaticPopup_FindVisible = function(which)
        assert(which == "REPLACE_ENCHANT")
        return state.dialog
    end,
    UIParent = {},
}
env._G = env
local fn = assert(loadfile(SOURCE))
setfenv(fn, setmetatable(env, { __index = _G }))
fn()
local Build = env.NaowhForever.Professions.CreateKey.Build

local create = Frame()
local crafted = 0
local function OnCreate() crafted = crafted + 1 end

state.combat = true
local made = #frames
Build(create, OnCreate)
local events = frames[made + 1]
check("built in combat, it only waits for combat to end",
    #frames == made + 1 and events.events.PLAYER_REGEN_ENABLED and events.template == nil)
state.combat = false
events.scripts.OnEvent(events, "PLAYER_REGEN_ENABLED")
local key = frames[made + 2]
check("after combat the key is made, once", key and not events.events.PLAYER_REGEN_ENABLED)
check("it is the secure button the binding clicks",
    key.name == "NaowhForeverCreate" and key.template == "SecureActionButtonTemplate")
check("it acts on the key-up only", key.attributes.useOnKeyDown == false and #key.clicks == 2)

local function Press()
    key.scripts.PreClick(key, "LeftButton", true)
    key.scripts.PostClick(key, "LeftButton", true)
    key.scripts.PreClick(key, "LeftButton", false)
    local armed, before = key.attributes.type, crafted
    key.scripts.PostClick(key, "LeftButton", false)
    return armed, before
end

local armed, before = Press()
check("a press crafts once and arms nothing", armed == nil and crafted == 1)
check("after the secure action, so a druid is out of the form by then", before == 0)
check("the macro it carries only leaves the form", key.attributes.macrotext == "/cancelform")

state.dialog = prompt
check("with the prompt up a press arms a click", Press() == "click")
check("on the prompt's own first button", key.attributes.clickbutton == yes)
check("and crafts nothing", crafted == 1)
check("the click is disarmed after the press", key.attributes.type == nil)
state.dialog = nil

create.enabled = false
check("a disabled Create crafts nothing", Press() == nil and crafted == 1)
create.enabled = true

create.visible = false
state.dialog = prompt
check("with the window closed the key answers no prompt and crafts nothing", Press() == nil and crafted == 1)
create.visible = nil

state.combat = true
check("in combat the key does nothing", Press() == nil and crafted == 1)
state.combat = false
state.dialog = nil

state.class = "DRUID"
made = #frames
Build(create, OnCreate)
key = frames[made + 1]
armed = Press()
check("a druid's press leaves the form, then crafts", armed == "macro" and crafted == 2)
check("and is disarmed after", key.attributes.type == nil)
state.dialog = prompt
check("a druid's press on the prompt only answers it", Press() == "click" and crafted == 2)
state.dialog = nil

local function Read(path)
    local f = assert(io.open(path, "rb"))
    local s = f:read("*a"):gsub("\r\n", "\n"); f:close()
    return s
end
local source = Read(SOURCE)
check("the addon never replaces the enchant itself", not source:find("ReplaceEnchant", 1, true))
check("nor clicks the prompt from Lua", not source:find(":Click(", 1, true))
check("Create builds the key",
    Read("NaowhForever_Professions/UI/Detail.lua"):find("P.CreateKey.Build(create, OnCreate)", 1, true))
local xml = Read("NaowhForever_Professions/Professions.xml")
check("it loads before the window that builds it",
    xml:find("UI\\CreateKey.lua", 1, true) < xml:find("UI\\Detail.lua", 1, true))
check("the binding names the button",
    Read("Bindings.xml"):find('"CLICK NaowhForeverCreate:LeftButton"', 1, true))

print(checks .. " profession create key checks passed")
