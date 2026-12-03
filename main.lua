local fsgl = dofile("fsgl.lua")
local utils = dofile("utils.lua")
local component = require("component")
local serialization = require("serialization")
local event = require("event")
local tty = require("tty")

local gpu = component.gpu
local reservedCPUs = 0
local page = 1
local needCheckFile = true
local stocked = {}
local me
if component.me_interface then
    me = component.me_interface
else
    print("ERROR: No ME Interface detected!")
    exit(1)
end

local oldWidth, oldHeight = gpu.getResolution()
local oldBackgroundColor = gpu.getBackground()
local oldForegroundColor = gpu.getForeground()

local function getIndexRoot()
    local indexFile = io.open("index.dat", "r")
    local index = serialization.unserialize(indexFile:read "*a")
    io.close(indexFile)

    local stylesFile = io.open("styles.dat", "r")
    local styles = serialization.unserialize(stylesFile:read "*a")
    io.close(stylesFile)

    local indexRoot = fsgl.computeTree(index, styles)

    gpu.setResolution(styles.default.resolution_x, styles.default.resolution_y)

    fsgl.computeLayout(indexRoot)
    fsgl.cacheTree(indexRoot)
    return indexRoot
end

local stock_items = {}

local indexRoot = getIndexRoot()

local selectedStockItem = nil
local trackedItems = {}
local query = {}
local buttonsSet = false
local function tickStock(root) end
local function setButtons(root)
    local main_header = fsgl.getNode(root, "main_header")
    if not main_header.onClick then
        main_header.onClick = function(node, x, y)
            indexRoot = getIndexRoot()
            fsgl.bufferedRender(indexRoot)
            main_header = fsgl.getNode(indexRoot, "main_header")
            buttonsSet = false
            selectedStockItem = nil
            trackedItems = {}
            query = {}
        end
    end

    stock_items = {}
    for i = 1, 10, 1 do
        table.insert(stock_items, fsgl.getNode(root, "stock_item" .. i))
        stock_items[i].onSelected = function (node, x, y)
            node.selected = not node.selected
            if node.selected_foreground then
                local temp = node.foreground
                node.foreground = node.selected_foreground
                node.selected_foreground = temp
                fsgl.markDirty(node)
            end
        end
    end

    local stockContainer = fsgl.getNode(root, "stock_container1")
    stockContainer.onClick = function (node, x, y)
        local clickedItem = nil
        selectedStockItem = nil
        for i, stockItem in ipairs(stockContainer.children) do
            if fsgl.wasClicked(stockItem, x, y) then
                clickedItem = i
                selectedStockItem = stockItem
                stockItem.onSelected(stockItem)
            end
        end
        for i, stockItem in ipairs(stockContainer.children) do
            if clickedItem and clickedItem == i then
            else
                if stockItem.selected then
                    stockItem.onSelected(stockItem)
                end
            end
        end
    end

    local buttonLeftPage = fsgl.getNode(root, "page_left_button")
    local buttonRightPage = fsgl.getNode(root, "page_right_button")
    local pageCount = fsgl.getNode(root, "page_count")

    buttonLeftPage.onClick = function (node, x, y)
        if page ~= 1 then page = page - 1 end
        pageCount.text = tostring(page)
        fsgl.markDirty(pageCount)
        trackedItems = {}
        query = {}
        tickStock(root)
    end

    buttonRightPage.onClick = function (node, x, y)
        page = page + 1
        pageCount.text = tostring(page)
        fsgl.markDirty(pageCount)
        trackedItems = {}
        query = {}
        tickStock(root)
    end


    buttonsSet = true
end

local function parseItemId(itemId)
    local name, dmg = string.match(itemId, "^([^/]+)/(%d+)$")
    return name or itemId, tonumber(dmg) or 0
end

local craftingJobs = {}
local function updateTrackedItem(item, queryResult, fluid, cpus)
    local itemName = item.children[1]
    local progressBar = item.children[2]
    local itemCount = item.children[3]

    local newNameText = queryResult.label
    local oldNameText = itemName.text

    local newItemCountText = queryResult.size .. "/" .. item.max
    local oldItemCountText = itemCount.text

    local newProgress = math.min(1, queryResult.size / item.max)
    local oldProgress = progressBar.progress

    

    itemName.text = newNameText
    itemCount.text = newItemCountText
    progressBar.progress = newProgress

    local request = { name = queryResult.name }
    if not fluid then 
        request["damage"] = queryResult.damage
    end

    local pattern = me.getCraftable(request, fluid and "fluid" or "item")
    if pattern then
        local availableCPUs = {}
        for _, cpu in ipairs(cpus) do
            if not cpu.busy then
                table.insert(availableCPUs, cpu)
            end
        end

        if not item.crafting then item.crafting = 0 end
        local validCpuCount = math.min(#availableCPUs - reservedCPUs, item.parallels)
        if craftingJobs[item.id] then
            for i = #craftingJobs[item.id], 1, -1 do
                local job = craftingJobs[item.id][i]
                if job.job.isDone() or job.job.isCanceled() or job.job.hasFailed() then
                    item.crafting = item.crafting - job.outcome
                    event.cancel(job.timer)
                    table.remove(craftingJobs[item.id], i)
                else
                    validCpuCount = validCpuCount - 1
                end
            end
        end
        if validCpuCount > 0 and (queryResult.size + item.crafting) < item.max then
            for i = 1 , validCpuCount do
                if (queryResult.size + item.crafting) >= item.max then break end
                local request = pattern.request(item.batch, false, availableCPUs[i].name)
                if not request then break end --If somehow the job request is nill then break
                local job = {job = request}
                availableCPUs[i].busy = true
                local cpuExpectedOutput = availableCPUs[i].cpu.finalOutput()
                job.outcome = (cpuExpectedOutput and cpuExpectedOutput.size) or item.batch
                item.crafting = item.crafting + job.outcome
                if not craftingJobs[item.id] then
                    craftingJobs[item.id] = {}
                end
                local pos = #craftingJobs[item.id] + 1
                table.insert(craftingJobs[item.id],pos,job)
                job.timer = event.timer(300, function ()
                    if job then
                        availableCPUs[i].cpu.cancel()
                    end
                end)            
            end
        end
        
    else
        newNameText = "NO PATTERN - " .. itemName.text
        itemName.text = newNameText
    end
    
    local changed = oldNameText ~= newNameText or oldItemCountText ~= newItemCountText or oldProgress ~= newProgress
    if changed then fsgl.markDirty(item) end
end

tickStock = function (root)

    if needCheckFile then
        local stockedFile = io.open("stocked.dat", "r")
        if not stockedFile then
            stockedFile = io.open("stocked.dat", "w")
            stockedFile:write(serialization.serialize({}, true))
            stockedFile:close()
            stockedFile = io.open("stocked.dat", "r")
        end
        stocked = serialization.unserialize(stockedFile:read "*a")
        stockedFile:close()

        needCheckFile = false
    end

    local pageStart = 1 + 10 * (page -  1)
    local pageEnd = 10*page
    for i = pageStart, pageEnd do
        local item = stock_items[((i-1) % 10) + 1]
        local itemName = item.children[1]
        local progressBar = item.children[2]
        local itemCount = item.children[3]
        if stocked[i] then
            item.item_id = stocked[i].id
            item.max = stocked[i].max
            item.batch = stocked[i].batch
            item.parallels = stocked[i].parallels

            item.marked = false
        else
            item.item_id = ""
            item.max = 1000
            item.batch = 64
            item.parallels = 1

            itemName.text = "No Stocked Item"
            itemCount.text = "0/1000"
            progressBar.progress = 0
            
            if not item.marked then
                fsgl.markDirty(item)
                item.marked = true
            end
        end
    end

    for i, item in ipairs(stock_items) do
        local id, damage = parseItemId(item.item_id)
        if not trackedItems[id] then trackedItems[id] = {} end
        if item.item_id ~= "" and not trackedItems[id][damage] then
            trackedItems[id][damage] = item
            table.insert(query, id)
        end
    end

    local cpus = me.getCpus()
    local meResults = {}
    if #query > 0 then 
        meResults = me.getItemsInNetworkById(query)
    end
        
    for _, result in ipairs(meResults) do
            if trackedItems[result.name] then
                if trackedItems[result.name][result.damage] then
                    local item = trackedItems[result.name][result.damage]
                    updateTrackedItem(item, result, false, cpus)
                    
                end
            end
        end

    meResults = me.getFluidsInNetwork()
    for _, result in ipairs(meResults) do
        if trackedItems[result.name] then
            local fluid = trackedItems[result.name][0]
            if fluid then 
                updateTrackedItem(fluid, result, true, cpus)
            end
        end
    end
    meResults = nil
end



fsgl.bufferedRender(indexRoot)
setButtons(indexRoot)



local function callbackTickStock()
    local ok, err = xpcall(tickStock, debug.traceback, indexRoot)
    fsgl.drawDirty()
    if not ok then print(err) end
end

callbackTickStock()
local tickStockTimer = event.timer(3, callbackTickStock, math.huge)

local ok, err = xpcall(function () while true do

    local id, _, x, y = event.pull(3)
    if id == "interrupted" then
        break
    else 
        if id == "touch" then
            fsgl.handleButtonPress(indexRoot,x,y)
            if not buttonsSet then setButtons(indexRoot) end
        end
    end
    
    fsgl.drawDirty()
end
    
end, debug.traceback)

if craftingJobs then
    for itemId, jobTable in pairs(craftingJobs) do
        for i, job in ipairs(jobTable) do
            event.cancel(job.timer)
        end
    end
end

event.cancel(tickStockTimer)
gpu.setResolution(oldWidth, oldHeight)
gpu.setBackground(oldBackgroundColor)
gpu.setForeground(oldForegroundColor)
gpu.freeAllBuffers()
tty.clear()

if not ok then
    print(err)
end