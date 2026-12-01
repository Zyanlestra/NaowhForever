-- Consumables.lua: the consumables that suit you, by class, mana and level, each kind's best for your level marked, and every enchant by the gear it goes on (P.Consumables).
local ns = _G.NaowhForever

local P = ns.Professions
local D = P.ConsumableItems
local Items = ns.Shared.Items

local REQUIRED_LEVEL = 5
local MANA = "mana"
local NO_STAT = ""
local SEP = ":"
local EMPTY = {}
local ENCHANTING = 333
local SLOT_CLASS, SLOT_INV, SLOT_SUBCLASS = 1, 2, 3
local WEAPON_CLASS = 2
local WEAPON, TWO_HAND, SHIELD = "weapon", "twohand", 14
local ENCHANT_SLOTS = { WEAPON, TWO_HAND, 5, 16, 9, 10, 8, SHIELD, 23, 2 }

local levels = {}
local best, soonest, lowest, highest = {}, {}, {}, {}
local lines = {}
local groups, groupPool, rowPool = {}, {}, {}
local shared = {}

local Consumables = {}
P.Consumables = Consumables

local function Tagged(list, tag)
    local out = {}
    for _, id in ipairs(list or EMPTY) do out[#out + 1] = { id, tag and tag(id) } end
    return out
end

local function WeaponStat(id)
    return D.WEAPON_STATS[id] or D.WEAPON_STAT
end

local function ManaTag()
    return MANA
end

local function SharedList(group)
    if shared[group] then return shared[group] end
    local list
    if group == "potion" then
        list = Tagged(ns.HEALING_POTIONS)
        for _, e in ipairs(Tagged(ns.MANA_POTIONS, ManaTag)) do list[#list + 1] = e end
    elseif group == "weapon" then
        local buffs = ns.BuffReminderData
        list = Tagged(buffs and buffs.WEAPON_ITEMS or D.WEAPON_ITEMS, WeaponStat)
    elseif group == "bandage" then
        local macros = ns.Macros
        list = Tagged(macros and macros.Items and macros.Items.BANDAGES or D.BANDAGES)
    end
    shared[group] = list
    return list
end

local function Entries(group)
    return D.ITEMS[group] or SharedList(group)
end

local function Level(id)
    local level = levels[id]
    if level then return level end
    level = select(REQUIRED_LEVEL, C_Item.GetItemInfo(id))
    levels[id] = level
    return level
end

local function Lines(group, e, stats, mine, mana)
    wipe(lines)
    if #e == 1 then
        lines[1] = group .. SEP .. NO_STAT
        return lines
    end
    for i = 2, #e do
        local stat = e[i]
        if not mine or (stat == MANA and mana) or (stat ~= MANA and stats[stat]) then
            lines[#lines + 1] = group .. SEP .. stat
        end
    end
    return lines
end

local function ByLevel(a, b)
    if a.level ~= b.level then return a.level > b.level end
    if a.name ~= b.name then return a.name < b.name end
    return a.id < b.id
end

local function Measure(group, level, stats, mine, mana)
    for _, e in ipairs(Entries(group)) do
        local lv = Level(e[1])
        if lv then
            for _, line in ipairs(Lines(group, e, stats, mine, mana)) do
                if lv <= level then
                    if lv > (best[line] or -1) then best[line] = lv end
                elseif lv < (soonest[line] or math.huge) then
                    soonest[line] = lv
                end
                if lv < (lowest[line] or math.huge) then lowest[line] = lv end
                if lv > (highest[line] or -1) then highest[line] = lv end
            end
        end
    end
end

local function Fill(row, e, lv, level, group, stats, mine, mana)
    local shown, isBest = not mine, false
    for _, line in ipairs(Lines(group, e, stats, mine, mana)) do
        if lv <= level or lv == soonest[line] then shown = true end
        if lv == best[line] and lowest[line] < highest[line] then isBest = true end
    end
    if not shown then return false end
    row.level, row.name = lv, Items.Name(e[1])
    row.best, row.later = isBest, lv > level
    return true
end

local function Collect(group, level, stats, mine, mana, n)
    local out = groupPool[group] or { key = group, rows = {} }
    groupPool[group] = out
    local rows = out.rows
    wipe(rows)
    for _, e in ipairs(Entries(group)) do
        local id, lv = e[1], Level(e[1])
        if lv then
            local row = rowPool[id] or { id = id }
            rowPool[id] = row
            if Fill(row, e, lv, level, group, stats, mine, mana) then rows[#rows + 1] = row end
        end
    end
    if #rows == 0 then return n end
    table.sort(rows, ByLevel)
    groups[n + 1] = out
    return n + 1
end

function Consumables.Pick(level, class, mine, mana)
    local stats = D.CLASS_STATS[class] or EMPTY
    wipe(best)
    wipe(soonest)
    wipe(lowest)
    wipe(highest)
    for _, group in ipairs(D.GROUPS) do Measure(group, level, stats, mine, mana) end
    local n = 0
    for _, group in ipairs(D.GROUPS) do n = Collect(group, level, stats, mine, mana, n) end
    for i = n + 1, #groups do groups[i] = nil end
    return groups
end

local function SlotKey(slot)
    if slot[SLOT_CLASS] == WEAPON_CLASS then
        -- One-handed axes are subclass 0: a weapon enchant without them is for two-handers only.
        return slot[SLOT_SUBCLASS] % 2 == 0 and TWO_HAND or WEAPON
    end
    local inv = slot[SLOT_INV]
    if inv == 0 then return SHIELD end
    local n = 0
    while inv % 2 == 0 do
        inv = inv / 2
        n = n + 1
    end
    return n
end

local function ByEnchantSkill(a, b)
    if a.skill ~= b.skill then return a.skill > b.skill end
    return a.name < b.name
end

function Consumables.Enchants()
    local skills = {}
    for _, r in ipairs(ns.RecipeData[ENCHANTING].recipes) do skills[r.spell] = r.skill end
    local bySlot = {}
    for spell, slot in pairs(P.EnchantSlots) do
        local mats, name = P.RecipeReagents[spell], C_Spell.GetSpellName(spell)
        if mats and name and skills[spell] then
            local need = {}
            for i = 1, #mats, 2 do need[mats[i]] = mats[i + 1] end
            local key = SlotKey(slot)
            bySlot[key] = bySlot[key] or {}
            table.insert(bySlot[key], { spell = spell, name = name, skill = skills[spell],
                icon = C_Spell.GetSpellTexture(spell), need = need })
        end
    end
    local out = {}
    for _, key in ipairs(ENCHANT_SLOTS) do
        if bySlot[key] then
            table.sort(bySlot[key], ByEnchantSkill)
            out[#out + 1] = { key = key, rows = bySlot[key] }
        end
    end
    return out
end

function Consumables.IDs()
    local ids = {}
    for _, group in ipairs(D.GROUPS) do
        for _, e in ipairs(Entries(group)) do ids[#ids + 1] = e[1] end
    end
    return ids
end
