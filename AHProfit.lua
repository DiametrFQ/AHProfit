local ADDON_NAME = "AHProfit"
local frame = CreateFrame("Frame", ADDON_NAME .. "Frame")

local scanInProgress = false
local totalFound = 0
local totalScanned = 0
local allResults = {}
local currentCategoryIndex = 1

-- List of categories
local categories = {
    { name = "Оружие", filter = Enum.AuctionHouseFilter.Weapon },
    { name = "Броня", filter = Enum.AuctionHouseFilter.Armor },
    { name = "Расходуемые", filter = Enum.AuctionHouseFilter.Consumable },
    { name = "Реагенты", filter = Enum.AuctionHouseFilter.TradeGoods },
    { name = "Контейнеры", filter = Enum.AuctionHouseFilter.Container },
    { name = "Разное", filter = Enum.AuctionHouseFilter.Miscellaneous },
}

------------------------------------------------------------
-- UI
------------------------------------------------------------
local function CreateUIPanel()
    if frame.ui then return end
    local parent = AuctionHouseFrame or UIParent
    local ui = CreateFrame("Frame", ADDON_NAME .. "UI", parent, "BackdropTemplate")

    ui:SetSize(250, 90)
    ui:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", 10, 10)
    ui:SetBackdrop({
        bgFile = "Interface/Tooltips/UI-Tooltip-Background",
        edgeFile = "Interface/Tooltips/UI-Tooltip-Border",
        edgeSize = 8,
        insets = { left = 2, right = 2, top = 2, bottom = 2 },
    })
    ui:SetBackdropColor(0, 0, 0, 0.6)

    ui.title = ui:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    ui.title:SetPoint("TOPLEFT", 10, -5)
    ui.title:SetText("AHProfit")

    ui.progress = ui:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ui.progress:SetPoint("TOPLEFT", ui.title, "BOTTOMLEFT", 0, -5)
    ui.progress:SetText("Ожидание...")

    ui.scanButton = CreateFrame("Button", nil, ui, "UIPanelButtonTemplate")
    ui.scanButton:SetSize(100, 24)
    ui.scanButton:SetPoint("BOTTOMLEFT", 10, 5)
    ui.scanButton:SetText("Сканировать")

    ui.scanButton:SetScript("OnClick", function()
        if scanInProgress then
            print("AHProfit: уже выполняется сканирование.")
            return
        end
        if not AuctionHouseFrame or not AuctionHouseFrame:IsShown() then
            print("AHProfit: открой аукцион перед сканированием.")
            return
        end

        scanInProgress = true
        totalFound = 0
        totalScanned = 0
        allResults = {}
        currentCategoryIndex = 1
        ui.progress:SetText("Сканирование...")

        print("AHProfit: начало сканирования категорий аукциона...")
        C_AuctionHouse.SendBrowseQuery({
            searchString = "",
            sorts = { { sortOrder = Enum.AuctionHouseSortOrder.Price, reverseSort = false } },
            filters = { categories[currentCategoryIndex].filter },
        })
    end)

    frame.ui = ui
end

------------------------------------------------------------
-- Analyze results
------------------------------------------------------------
local function AnalyzeResults()
    local found = {}
    for _, item in ipairs(allResults) do
        if item and item.itemKey then
            local info = C_AuctionHouse.GetItemKeyInfo(item.itemKey)
            local itemID = item.itemKey.itemID
            if info and item.minPrice and itemID then
                local vendorPrice = select(11, GetItemInfo(itemID))
                if vendorPrice and vendorPrice > 0 and vendorPrice > item.minPrice then
                    local profit = vendorPrice - item.minPrice
                    table.insert(found, {
                        name = info.itemName or ("item:" .. itemID),
                        price = item.minPrice,
                        vendor = vendorPrice,
                        profit = profit,
                    })
                end
            end
        end
    end

    totalFound = #found
    scanInProgress = false

    if totalFound > 0 then
        table.sort(found, function(a, b) return a.profit > b.profit end)
        print("AHProfit: найдено выгодных предметов: " .. totalFound)
        for i = 1, math.min(10, totalFound) do
            local item = found[i]
            print(string.format("• %s — покупка: %dg, продажа: %dg, прибыль: %dg",
                item.name,
                math.floor(item.price / 10000),
                math.floor(item.vendor / 10000),
                math.floor(item.profit / 10000)
            ))
        end
        frame.ui.progress:SetText("Готово! Найдено: " .. totalFound)
    else
        frame.ui.progress:SetText("Нет выгодных предметов.")
        print("AHProfit: ничего выгодного не найдено.")
    end
end

------------------------------------------------------------
-- Scan next category
------------------------------------------------------------
local function ScanNextCategory()
    currentCategoryIndex = currentCategoryIndex + 1
    if categories[currentCategoryIndex] then
        print("AHProfit: сканирование категории " .. categories[currentCategoryIndex].name .. "...")
        C_AuctionHouse.SendBrowseQuery({
            searchString = "",
            sorts = { { sortOrder = Enum.AuctionHouseSortOrder.Price, reverseSort = false } },
            filters = { categories[currentCategoryIndex].filter },
        })
    else
        print("AHProfit: все категории обработаны, анализируем...")
        C_Timer.After(1, AnalyzeResults)
    end
end

------------------------------------------------------------
-- Events
------------------------------------------------------------
frame:RegisterEvent("AUCTION_HOUSE_SHOW")
frame:RegisterEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")

frame:SetScript("OnEvent", function(_, event)
    if event == "AUCTION_HOUSE_SHOW" then
        if not frame.ui then CreateUIPanel() end
        frame.ui:Show()
    elseif event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" and scanInProgress then
        local results = C_AuctionHouse.GetBrowseResults()
        for _, r in ipairs(results) do
            table.insert(allResults, r)
        end
        totalScanned = #allResults
        frame.ui.progress:SetText("Сканирование... " .. totalScanned .. " предметов")

        if not C_AuctionHouse.HasFullBrowseResults() then
            C_Timer.After(0.3, function()
                C_AuctionHouse.RequestMoreBrowseResults()
            end)
        else
            C_Timer.After(0.5, ScanNextCategory)
        end
    end
end)
