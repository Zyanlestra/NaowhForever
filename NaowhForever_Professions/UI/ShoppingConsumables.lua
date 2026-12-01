-- ShoppingConsumables.lua: the Consumables picker beside the Shopping List: food, flasks, elixirs and more that suit you, and every enchant's materials, searched by name, favourites first, put on the list by the amount.
local ns = _G.NaowhForever

local T = ns.THEME
local Shared = ns.Shared
local Parts, Items = Shared.Parts, Shared.Items

local P = ns.Professions
local S = P.Settings
local Shopping = P.Shopping
local Consumables = P.Consumables
local Text = P.Text
local Style = P.Style
local Widgets = P.Widgets

local ROW_H = 20
local ROW_SHRINK = 2
local ICON_SHRINK = Style.ROW_ICON_SHRINK
local NAME_GAP = Style.ICON_NAME_GAP
local SMALL_BUTTON = 16
local QTY_W, QTY_H = 44, 18
local QTY_LETTERS = #tostring(P.C.MAX_ITEMS)
local STEP_GAP, NOTE_GAP = 2, 6
local HEAD_X, HEAD_STEP, GROUP_GAP, TOP_GAP = 4, 18, 8, 2
local CHECK_GAP, TITLE_GAP = 6, 8
local STAR_GAP, SEARCH_GAP = 2, 4
local SEARCH_TOP = Style.PANEL_HEADER + Style.PANEL_INSET
local FULL_OPACITY = 1
local SEPARATOR = "  "
local LATER_CODE, BEST_CODE, END_CODE = Text.Hex(Style.RED_RGB), Text.Hex(Style.READY_RGB), "|r"
local EVENTS = { "BAG_UPDATE_DELAYED", "PLAYER_LEVEL_UP" }
local TEXT_TITLE = ns.L("Consumables")
local TEXT_MINE = ns.L("Only for my class")
local TEXT_EMPTY = ns.L("No consumables to show yet.")
local TEXT_NO_MATCH = ns.L("No consumable matches your search.")
local TEXT_SEARCH = ns.L("Search consumables")
local TEXT_FAVORITES = ns.L("Favorites")
local TEXT_BEST = ns.L("Best")
local TEXT_LEVEL = ns.L("Lv %d")
local TEXT_OWNED = ns.L("(%d owned)")
local TEXT_SKILL = ns.L("Skill %d")
local TEXT_ENCHANTS = ns.L("Enchants: ")
local ENCHANT_KEY = "enchant:"
local GROUP_NAMES = {
    food = ns.L("Food & Drink"), flask = ns.L("Flasks"), elixir = ns.L("Elixirs"), potion = ns.L("Potions"),
    scroll = ns.L("Scrolls"), weapon = ns.L("Weapon Enhancements"), bandage = ns.L("Bandages"),
}
local SLOT_NAMES = {
    weapon = ns.L("Weapon"), twohand = ns.L("Two-Hand"), [5] = ns.L("Chest"), [16] = ns.L("Back (slot)"),
    [9] = ns.L("Wrist"), [10] = ns.L("Hands"), [8] = ns.L("Feet"), [14] = ns.L("Shield"), [23] = ns.L("Off Hand"),
    [2] = ns.L("Neck"),
}
local TIP_MINE, TIP_MINE_HELP = ns.L("Only for My Class"),
    ns.L("Shows what suits your class and level, or everything when off.")
local TIP_MORE, TIP_MORE_HELP = ns.L("One More"), ns.L("Puts one more on the shopping list.")
local TIP_FEWER, TIP_FEWER_HELP = ns.L("One Fewer"), ns.L("Takes one off the shopping list.")
local TIP_QTY, TIP_QTY_HELP = ns.L("How Many"), ns.L("How many the shopping list buys.")
local TIP_FAVORITE, TIP_FAVORITE_HELP = ns.L("Favorite"),
    ns.L("Adds it to Favorites at the top of the list, or takes it off.")

local panel, body, empty, only, search, events
local rows, heads = {}, {}
local picked, enchants = {}, {}
local shownRows = 0
local query = ""
local favorites, heading
local at, shownHeads = 0, 0
local queued, repick, newLevel = false, false, nil

local function Opacity()
    return FULL_OPACITY
end

local function NewBody(scroll)
    body = CreateFrame("Frame", nil, scroll)
    return body
end

local function Listed(e)
    if not e.spell then return Shopping.Manual()[e.id] or 0 end
    local craft = Shopping.List()[e.spell]
    return craft and craft.count or 0
end

local function SetCrafts(e, n)
    local count = Listed(e)
    n = math.min(P.C.MAX_CRAFTS, n)
    if n <= 0 then
        if count > 0 then Shopping.Remove(e.spell) end
    elseif count > 0 then
        Shopping.Step(e.spell, n - count)
    else
        Shopping.Add({ recipeID = e.spell, name = e.name, icon = e.icon, need = e.need }, n, nil, true)
    end
end

local function Set(e, n)
    if e.spell then return SetCrafts(e, n) end
    Shopping.SetItem(e.id, n)
end

local function FavoriteKey(e)
    return e.spell and (ENCHANT_KEY .. e.spell) or e.id
end

local function OnRowEnter(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip_SuppressAutomaticCompareItem(GameTooltip)
    if self.entry.spell then
        GameTooltip:SetSpellByID(self.entry.spell)
    else
        GameTooltip:SetItemByID(self.id)
    end
    GameTooltip:Show()
end

local function OnlyMine()
    return not ns.AccountSettings().profShopAllConsumables
end

local function Favorites()
    local db = S.DB()
    if type(db.shopFavorites) ~= "table" then db.shopFavorites = {} end
    return db.shopFavorites
end

local function Matches(name)
    return query == "" or ns.Lower(name):find(query, 1, true) ~= nil
end

local function OnQtyEnter(box)
    local e = box:GetParent().entry
    box:ClearFocus()
    Set(e, tonumber(box:GetText()) or 0)
    box:SetText(tostring(Listed(e)))
end

local function OnQtyEscape(box)
    box:SetText(tostring(Listed(box:GetParent().entry)))
    box:ClearFocus()
end

local Layout

local function OnStar(star)
    local key = FavoriteKey(star:GetParent().entry)
    local list = Favorites()
    list[key] = not list[key] or nil
    Layout()
end

local function NewRow()
    local row = CreateFrame("Frame", nil, body)
    row:SetHeight(ROW_H - ROW_SHRINK)
    row:EnableMouse(true)
    row.star = Widgets.StarButton(row)
    row.star:SetPoint("LEFT")
    row.star:SetScript("OnClick", OnStar)
    ns.Tooltip(row.star, TIP_FAVORITE, TIP_FAVORITE_HELP)
    row.icon = Widgets.Crop(row:CreateTexture(nil, "ARTWORK"))
    row.icon:SetSize(ROW_H - ICON_SHRINK, ROW_H - ICON_SHRINK)
    row.icon:SetPoint("LEFT", row.star, "RIGHT", STAR_GAP, 0)
    row.plus = ns.Button(row, "+", SMALL_BUTTON, SMALL_BUTTON, function()
        if row.entry.spell then return SetCrafts(row.entry, Listed(row.entry) + 1) end
        Shopping.AddItem(row.id, 1)
    end)
    row.plus:SetPoint("RIGHT")
    ns.Tooltip(row.plus, TIP_MORE, TIP_MORE_HELP)
    row.qty = Widgets.QtyBox(row)
    row.qty:SetSize(QTY_W, QTY_H)
    row.qty:SetMaxLetters(QTY_LETTERS)
    row.qty:SetPoint("RIGHT", row.plus, "LEFT", -STEP_GAP, 0)
    row.qty:SetScript("OnEnterPressed", OnQtyEnter)
    row.qty:SetScript("OnEscapePressed", OnQtyEscape)
    ns.Tooltip(row.qty, TIP_QTY, TIP_QTY_HELP)
    row.minus = ns.Button(row, "-", SMALL_BUTTON, SMALL_BUTTON, function()
        Set(row.entry, Listed(row.entry) - 1)
    end)
    row.minus:SetPoint("RIGHT", row.qty, "LEFT", -STEP_GAP, 0)
    ns.Tooltip(row.minus, TIP_FEWER, TIP_FEWER_HELP)
    row.note = ns.Font(row, Style.FONT_SMALL, nil, T.muted)
    row.note:SetJustifyH("RIGHT")
    row.note:SetPoint("RIGHT", row.minus, "LEFT", -NOTE_GAP, 0)
    row.name = ns.Font(row, Style.FONT, nil)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)
    row.name:SetPoint("LEFT", row.icon, "RIGHT", NAME_GAP, 0)
    row.name:SetPoint("RIGHT", row.note, "LEFT", -NAME_GAP, 0)
    row:SetScript("OnEnter", OnRowEnter)
    row:SetScript("OnLeave", GameTooltip_Hide)
    return row
end

local function Head(i)
    local head = heads[i]
    if head then return head end
    head = ns.Font(body, Style.FONT, nil, Style.GOLD_RGB)
    heads[i] = head
    return head
end

local function Note(e)
    if e.spell then return TEXT_SKILL:format(e.skill) end
    local level = TEXT_LEVEL:format(e.level)
    if e.later then level = LATER_CODE .. level .. END_CODE end
    local note = level .. SEPARATOR .. TEXT_OWNED:format(C_Item.GetItemCount(e.id, true) or 0)
    if e.best then note = BEST_CODE .. TEXT_BEST .. END_CODE .. SEPARATOR .. note end
    return note
end

local function FillCounts(row)
    local e = row.entry
    row.note:SetText(Note(e))
    local listed = Listed(e)
    if not row.qty:HasFocus() then row.qty:SetText(tostring(listed)) end
    Widgets.EnableButton(row.minus, listed > 0)
end

local function FillRow(row, e)
    row.id, row.entry = e.id, e
    Widgets.Star(row.star.tex, favorites[FavoriteKey(e)] == true)
    if e.spell then
        row.icon:SetTexture(e.icon)
        row.name:SetText(e.name)
    else
        row.icon:SetTexture(C_Item.GetItemIconByID(e.id))
        row.name:SetText(Items.QualityHex(e.id) .. Items.Name(e.id) .. END_CODE)
    end
    FillCounts(row)
end

local function PlaceHead(head, y)
    head:ClearAllPoints()
    head:SetPoint("TOPLEFT", HEAD_X, y)
    head:Show()
    return y - HEAD_STEP
end

local function PlaceRow(row, y)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", 0, y)
    row:SetPoint("TOPRIGHT", 0, y)
    row:Show()
    return y - ROW_H
end

local function AddHead()
    shownHeads = shownHeads + 1
    if shownHeads > 1 then at = at - GROUP_GAP end
    local head = Head(shownHeads)
    head:SetText(heading)
    at = PlaceHead(head, at)
    heading = nil
end

local function AddRows(list, favorite)
    for _, e in ipairs(list) do
        if (favorites[FavoriteKey(e)] == true) == favorite and Matches(e.name) then
            if heading then AddHead() end
            shownRows = shownRows + 1
            rows[shownRows] = rows[shownRows] or NewRow()
            local row = rows[shownRows]
            FillRow(row, e)
            at = PlaceRow(row, at)
        end
    end
end

function Layout()
    favorites = Favorites()
    at, shownRows, shownHeads = -TOP_GAP, 0, 0
    heading = TEXT_FAVORITES
    for _, group in ipairs(picked) do AddRows(group.rows, true) end
    for _, group in ipairs(enchants) do AddRows(group.rows, true) end
    for _, group in ipairs(picked) do
        heading = GROUP_NAMES[group.key]
        AddRows(group.rows, false)
    end
    for _, group in ipairs(enchants) do
        heading = TEXT_ENCHANTS .. SLOT_NAMES[group.key]
        AddRows(group.rows, false)
    end
    for i = shownHeads + 1, #heads do heads[i]:Hide() end
    for i = shownRows + 1, #rows do rows[i]:Hide() end
    body:SetHeight(math.max(1, -at))
    empty:SetText(query == "" and TEXT_EMPTY or TEXT_NO_MATCH)
    empty:SetShown(shownRows == 0)
end

local function Repick()
    local _, class = UnitClass("player")
    picked = Consumables.Pick(newLevel or UnitLevel("player"), class, OnlyMine(), ns.UsesMana())
    enchants = Consumables.Enchants()
    newLevel = nil
    Layout()
end

local function Refresh()
    for i = 1, shownRows do FillCounts(rows[i]) end
end

local function Flush()
    queued = false
    if not (panel and panel:IsShown()) then return end
    if repick then
        repick = false
        Repick()
    else
        Refresh()
    end
end

local function Queue(full)
    if not (panel and panel:IsShown()) then return end
    if full then repick = true end
    if queued then return end
    queued = true
    C_Timer.After(0, Flush)
end

local function Repicked()
    Queue(true)
end

local function Recount()
    Queue(false)
end

local function OnEvent(_, event, level)
    if event == "PLAYER_LEVEL_UP" then
        newLevel = level
        return Repicked()
    end
    Recount()
end

local function OnMine(box)
    ns.AccountSettings().profShopAllConsumables = not box:GetChecked() or nil
    panel.scroll:SetVerticalScroll(0)
    Repick()
end

local function OnSearch(text)
    query = ns.Lower(text)
    if not (panel and panel:IsShown()) then return end
    panel.scroll:SetVerticalScroll(0)
    Layout()
end

local function OnShow()
    for _, event in ipairs(EVENTS) do events:RegisterEvent(event) end
end

local function OnHide()
    events:UnregisterAllEvents()
end

local function Build()
    panel = Parts.SidePanel({}, NewBody, Opacity)
    only = Widgets.CheckBox(panel)
    only.text = ns.Font(panel, Style.FONT, nil)
    only.text:SetPoint("RIGHT", panel.close, "LEFT", -TITLE_GAP, 0)
    only.text:SetText(TEXT_MINE)
    only:SetPoint("RIGHT", only.text, "LEFT", -CHECK_GAP, 0)
    only:SetChecked(OnlyMine())
    only:SetScript("OnClick", OnMine)
    ns.Tooltip(only, TIP_MINE, TIP_MINE_HELP)
    panel.title:SetText(TEXT_TITLE)
    panel.title:SetPoint("RIGHT", only, "LEFT", -TITLE_GAP, 0)
    search = Parts.SearchBox(panel, TEXT_SEARCH, OnSearch)
    search:SetHeight(Style.SEARCH_H)
    search:SetPoint("TOPLEFT", Style.PANEL_PAD, -SEARCH_TOP)
    search:SetPoint("TOPRIGHT", -Style.PANEL_PAD, -SEARCH_TOP)
    panel.scroll:SetPoint("TOPLEFT", search, "BOTTOMLEFT", 0, -SEARCH_GAP)
    empty = ns.Font(panel, Style.FONT, nil, T.muted)
    empty:SetPoint("CENTER", panel.scroll, "CENTER")
    empty:SetText(TEXT_EMPTY)
    events = CreateFrame("Frame")
    events:SetScript("OnEvent", OnEvent)
    panel:HookScript("OnShow", OnShow)
    panel:HookScript("OnHide", OnHide)
    panel:Hide()
    Items.OnLoaded(Consumables.IDs(), Repicked)
end

function Shopping.ToggleConsumables(from)
    if panel and panel:IsShown() then return panel:Hide() end
    if not panel then Build() end
    query = ""
    search:SetText("")
    Parts.ShowBeside(panel, from)
    repick = false
    Repick()
end

Shopping.OnChange(Recount)
