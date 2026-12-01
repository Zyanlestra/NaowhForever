-- DestroyCheapest.lua: when bags are full, the state the scan, the popup and the delete share.
local ns = _G.NaowhForever

local GetContainerNumFreeSlots = C_Container.GetContainerNumFreeSlots

local S = ns.QoLSettings
local Coins = ns.Shared.Parts.Coins

local D = {}
ns.DestroyCheapest = D

local PLAIN = ns.QoLConstants.PLAIN_BAG
local REAGENT_BAG_INDEX = Enum.BagIndex and Enum.BagIndex.ReagentBag
local TRANSFER_FRAMES = {
    "BankFrame", "EUI_BankFrame", "MailFrame", "TradeFrame",
    "MerchantFrame", "GuildBankFrame", "QuestFrame",
}
D.TRANSFER_FRAMES = TRANSFER_FRAMES

D.STALE_DAYS = 7
D.STALE_RANGE = { 1, 30, 1 }
D.TEXT = {
    BLANK_DESTROY = ns.L("Nothing safe to destroy"),
    DESTROY = ns.L("Destroy"),
    WAITING = ns.L("Waiting for the bags to update."),
    DIALOG = ns.L("Confirm the delete in the game window. Cancel puts it back."),
    STUCK = ns.L("That item is still on your cursor. Click its bag slot to put it back."),
    NOT_WORTH = ns.L("Not worth it: this loot is worth less than the item that would be destroyed."),
    NONE = ns.L("Nothing here is safe to destroy. Quest items, books, recipes, tools, set pieces and turned-off qualities stay."),
    HOLDING = ns.L("put down what you are holding first."),
    MOVED = ns.L("that item changed in your bags. The list has been refreshed."),
    COMBAT = ns.L("leave combat, then destroy it."),
    DESTROYED = ns.L("destroyed %s (%s)."),
    LOOT_AGAIN = ns.L("made room. Loot it again."),
    LOOT_UNAVAILABLE = ns.L("The incoming item is unavailable."),
    LOOT_COMBAT = ns.L("made room. Loot it again once combat ends."),
    ROOM = ns.L("made room."),
    AGAIN = ns.L("Loot it again after making room."),
    BLOCKED = ns.L("the game did not delete that, so it is back in your bags."),
    RETURNED = ns.L("that item is back in your bags."),
    IGNORED = ns.L("will not suggest %s again."),
    MARKET_OLD = ns.L("%s (%s)"),
    COUNT = ns.L("%d/%d"),
    LIST_HEAD = ns.L("Ignored Items (%d)"),
    LIST_EMPTY = ns.L("Nothing ignored yet. Ignore Item on the popup adds the one you are looking at."),
    LIST_NONE = ns.L("No ignored item matches your search."),
    ITEM = ns.L("Item "),
    CLEAR_ASK = "Offer every item you ignored again?",
    CONFIRM = "Click again to destroy",
    ANYWAY = "Destroy Anyway",
    DESTROY_LOOT = "Destroy & Loot",
    DESTROY_ONLY = "Destroy",
    INCOMING = ns.L("Incoming"),
    VENDOR_TAG = ns.L("Vendor:"),
    VENDOR_EST_TAG = ns.L("Vendor est."),
    AH_TAG = ns.L("AH est."),
    UNAVAILABLE = ns.L("unavailable"),
    COL_EACH = ns.L("Individual"),
    COL_STACK = ns.L("Stack (column)"),
    COL_TOTAL = ns.L("Total"),
    CMP_VENDOR = ns.L("Vendor"),
    WORD_PROFIT = ns.L("Profit"),
    WORD_DEFICIT = ns.L("Deficit"),
}

D.picks, D.pool, D.used = {}, {}, 0
D.loots, D.lootPool, D.lootUsed = {}, {}, 0
D.index, D.lootIndex = 1, 1
D.waitingInfo, D.requested = {}, {}
D.pendingLoads, D.loadCount = {}, 0
D.setItems = {}
D.transferHooks = {}
D.watch = CreateFrame("Frame")
local priceCells, compareGaps = {}, {}

function D.On()
    return S.Get("enabled") and S.Get("destroyCheapest")
end

function D.IsPlain(bag)
    if bag == REAGENT_BAG_INDEX then return false end
    local _, family = GetContainerNumFreeSlots(bag)
    return family == nil or family == PLAIN
end

function D.ReagentBagIndex()
    return REAGENT_BAG_INDEX
end

function D.ReagentFree()
    return GetContainerNumFreeSlots(REAGENT_BAG_INDEX)
end

function D.PlainFree()
    local free = 0
    local last = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS
    for bag = BACKPACK_CONTAINER, last do
        if D.IsPlain(bag) then
            local n = GetContainerNumFreeSlots(bag)
            free = free + (n or 0)
        end
    end
    return free
end

function D.BagsFull(a, b)
    return b == ERR_INV_FULL or b == ERR_BAG_FULL or a == ERR_INV_FULL or a == ERR_BAG_FULL
end

function D.LootShown()
    return LootFrame:IsShown()
end

function D.TransferShown()
    if not S.Get("destroyCheapestTransfers") then return false end
    for i = 1, #TRANSFER_FRAMES do
        local frame = _G[TRANSFER_FRAMES[i]]
        if frame and frame.IsShown and frame:IsShown() then return true end
    end
    return false
end

function D.CursorHolds(itemID)
    local kind, id = GetCursorInfo()
    return kind == "item" and id == itemID
end

function D.Ignored(itemID)
    local db = S.DB()
    local own = db and db.destroyCheapestIgnore
    return own and own[itemID] ~= nil or false
end

function D.IgnoreAdd(itemID)
    local db = S.DB()
    local list = db.destroyCheapestIgnore
    if type(list) ~= "table" then
        list = {}
        db.destroyCheapestIgnore = list
    end
    list[itemID] = time()
end

function D.Opened()
    return D.popup and D.popup:IsShown()
end

function D.RankQty()
    return S.Get("destroyCheapestRankQty") == "unit" and "unit" or "batch"
end

function D.EnsureMarket(e)
    if e.marketChecked or not e.itemID then return end
    e.marketChecked = true
    local price, age, fresh = D.Quote(e.itemID)
    if not price then return end
    e.market, e.marketUnit, e.marketAge, e.marketFresh = price * e.count, price, age, fresh
end

function D.PriceCells(e)
    local cells = wipe(priceCells)
    local count = e.count
    cells.showStack = count > 1
    cells.vendorLabel = e.vendorEstimated and D.TEXT.VENDOR_EST_TAG or D.TEXT.VENDOR_TAG
    cells.vendorEach, cells.vendorTone = D.TEXT.UNAVAILABLE, "muted"
    if e.vendor then
        cells.vendorEach = Coins(e.vendor)
        if e.vendor > 0 then cells.vendorTone = "fg" end
        if cells.showStack then cells.vendorStack = Coins(e.vendor * count) end
    end
    if not D.UseMarket() then return cells end
    D.EnsureMarket(e)
    cells.ahEach, cells.ahTone = D.TEXT.UNAVAILABLE, "muted"
    if e.marketUnit then
        local coins = Coins(e.marketUnit)
        cells.ahEach = e.marketAge and D.TEXT.MARKET_OLD:format(coins, ns.AuctionAge(e.marketAge)) or coins
        if e.marketFresh then cells.ahTone = "fg" end
        if cells.showStack then cells.ahStack = Coins(e.marketUnit * count) end
    end
    return cells
end

function D.CompareGaps(pick, loot)
    local offer, gain = D.WorthValues(pick, loot)
    if not offer then return end
    local rank = S.Get("destroyCheapestMarketRank") == true
    local market = D.UseMarket()
    if rank and not market then return end
    local out = wipe(compareGaps)
    local pickCount, lootCount = pick.count, loot.count
    if loot.vendor then
        out.vendorEach = loot.vendor - pick.vendor
        out.vendorStack = loot.vendor * lootCount - pick.vendor * pickCount
    end
    if rank then
        out.ahEach = gain / lootCount - offer / pickCount
        out.ahStack = gain - offer
    elseif market then
        D.EnsureMarket(pick)
        D.EnsureMarket(loot)
        if pick.marketFresh and loot.marketFresh then
            out.ahEach = loot.marketUnit - pick.marketUnit
            out.ahStack = loot.market - pick.market
        end
    end
    out.stacks = pickCount > 1 or lootCount > 1
    if out.stacks then out.stackLabel = lootCount == 1 and D.TEXT.COL_TOTAL or D.TEXT.COL_STACK end
    return out
end

function D.GapTone(delta)
    if delta > 0 then return "good" end
    if delta < 0 then return "bad" end
    return "neutral"
end

function D.SignedCoin(delta)
    if delta > 0 then return "+" .. Coins(delta) end
    if delta < 0 then return "-" .. Coins(-delta) end
    return Coins(0)
end
