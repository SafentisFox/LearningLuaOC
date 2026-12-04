local fsgl = dofile("fsgl.lua")
local utils = dofile("utils.lua")
local component = require("component")
local serialization = require("serialization")
local keyboard = require("keyboard")
local unicode = require("unicode")
local event = require("event")
local fs = require("filesystem")
local tty = require("tty")

local gpu = component.gpu
local me
if component.me_interface then
    me = component.me_interface
else
    print("ERROR: No ME Interface detected!")
    os.exit(1)
end

local oldWidth, oldHeight = gpu.getResolution()
local oldBackgroundColor = gpu.getBackground()
local oldForegroundColor = gpu.getForeground()

local page = 1

-- --------------------------- Stocking Variables --------------------------- --
local needCheckFile = true
local needWriteFile = false

local stockCatalogue = {}
local activeCraftJobs = {}
local items = {} -- The items it's currently keeping track of

-- -------------------------------- Main Body ------------------------------- --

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
            needWriteFile = true
            tickStock(indexRoot)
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
    local buttonsContainer = fsgl.getNode(root, "buttons_container")
    local buttonsArea = fsgl.getNode(root, "buttons_area")
    local setItem = fsgl.getNode(root, "set_item_button")
    local setMax = fsgl.getNode(root, "set_max_button")
    local setBatch = fsgl.getNode(root, "set_batch_button")
    local setParallels = fsgl.getNode(root, "set_parallels_button")
    stockContainer.onClick = function (node, x, y)
        local clickedItem = nil
        selectedStockItem = nil
        local wasClickedNow = false
        for i, stockItem in ipairs(stockContainer.children) do
            if fsgl.wasClicked(stockItem, x, y) then
                clickedItem = i
                selectedStockItem = stockItem
                stockItem.onSelected(stockItem)
                wasClickedNow = true

                local entry = stockCatalogue[(page - 1) * 10 + i]

                if entry then
                    setMax.text = "Max = " .. entry.max
                    setBatch.text = "Batch = " .. entry.batch
                    setParallels.text = "Parallels = " .. entry.parallels
                    
                    -- it's laggier apparently to do 3 different calls for max/batch/parallels instead of just always 1 call here
                    buttonsContainer.visible = true
                    fsgl.markDirty(buttonsContainer)
                end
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
        if not wasClickedNow then 
            buttonsContainer.visible = false 
            fsgl.markDirty(buttonsArea)
        end
    end

    local buttonLeftPage = fsgl.getNode(root, "page_left_button")
    local buttonRightPage = fsgl.getNode(root, "page_right_button")
    local pageCount = fsgl.getNode(root, "page_count")

    buttonLeftPage.onClick = function (node, x, y)
        if page ~= 1 then page = page - 1 end
        pageCount.text = tostring(page)
        fsgl.markDirty(pageCount)
        stockContainer.onClick(node,x,y)
        tickStock(root)
    end

    buttonRightPage.onClick = function (node, x, y)
        page = page + 1
        pageCount.text = tostring(page)
        fsgl.markDirty(pageCount)
        stockContainer.onClick(node, x, y)
        tickStock(root)
    end


    buttonsSet = true
end

-- -------------------------------------------------------------------------- --
--                           STOCKING FUNCTIONALITY                           --
-- -------------------------------------------------------------------------- --

-- Unserializes the catalogue from the file. If file doesn't exist, it creates it
local function readCatalogueFromFile(fileName)
    if not fs.exists(fileName) then
        local temp = io.open(fileName, "w")
        if temp then
            temp:write("{}")
            temp:close()        
         end
    end
    local file = io.open(fileName, "r")
    local catalogue = serialization.unserialize(file:read "*a")
    file:close()
    needCheckFile = false
    return catalogue
end


-- Keeps stock of items based on the catalogue's details
local function keepStock(catalogue)
-- ---------------------------- Catalogue parsing --------------------------- --
    for _, item in ipairs(catalogue) do
        local id, damage = utils.parseItemId(item.id)
        if not items[id] then items[id] = {} end
        if not items[id][damage] then items[id][damage] = {} end
        
        local localItem = items[id][damage]
        localItem.amount = 0
        localItem.name = "Not found! - " .. item.id
        localItem.max = item.max
        localItem.batch = item.batch
        localItem.parallels = item.parallels
        localItem.timeout = item.timeout and item.timeout or 300
    end
    
-- ------------------------------- ME Queries ------------------------------- --
    local meQuery = {}
    for id, _ in pairs(items) do table.insert(meQuery, id) end


    if #meQuery > 0 then
        local queryResults = me.getItemsInNetworkById(meQuery)
        for _,result in ipairs(queryResults) do
            local item = nil
            if items[result.name] then
                item = items[result.name][result.damage]     
            end
            if item then
                item.name = result.label
                item.item = true
                item.amount = result.size
                item.hasPattern = result.isCraftable
            end
        end

        queryResults = me.getFluidsInNetwork()
        for _, result in ipairs(queryResults) do
            if items[result.name] then
                local item = items[result.name][0]
                if item then
                    item.name = result.label
                    item.item = false
                    item.amount = result.amount
                    item.hasPattern = result.isCraftable
                end
            end
        end
    end
-- ------------------------------- Keep Stock ------------------------------- --
    local cpus = me.getCpus()
    local availableCpus = {}
    for _, cpu in ipairs(cpus) do if not cpu.busy then table.insert(availableCpus, cpu) end end

    for id, damageTable in pairs(items) do
    for damage, item in pairs(damageTable) do
        if item.hasPattern then
            
            -- Handle active crafts --
            local activeCrafts = 0
            local craftsResults = 0

            if not activeCraftJobs[id] then activeCraftJobs[id] = {} end
            if not activeCraftJobs[id][damage] then activeCraftJobs[id][damage] = {} end

            if #activeCraftJobs[id][damage] > 0 then

                for i = #activeCraftJobs[id][damage], 1, -1 do
                    local craft = activeCraftJobs[id][damage][i]
                    local job = craft.job

                    if job.isDone() or job.hasFailed() or job.isCanceled() then
                        event.cancel(craft.timer)
                        table.remove(activeCraftJobs[id][damage], i)
                    else
                        activeCrafts = activeCrafts + 1
                        craftsResults = craftsResults + craft.result
                    end

                end
            end

            -- Handle crafting requests --
            local maxQueueCrafts = item.parallels - activeCrafts
            if #availableCpus > 0 and (item.amount + craftsResults) < item.max and maxQueueCrafts > 0 then
                local pattern = me.getCraftable({name = id, damage = damage}, item.item and "item" or "fluid")
                
                local limit = math.max(#availableCpus - maxQueueCrafts + 1, 1)
                for i = #availableCpus, limit, - 1 do
                    local cpu = availableCpus[i]
                    local job = pattern.request(item.batch, false, cpu.name) 
                    cpu = cpu.cpu -- Why are you like this 

                    local finalOutput = cpu.finalOutput()
                    local result = finalOutput and finalOutput.size or item.batch
                    table.insert(activeCraftJobs[id][damage], {
                        job = job,
                        result = result,
                        timer = event.timer(item.timeout, function ()
                            if job then cpu.cancel() end
                        end)
                    })
                    
                    table.remove(availableCpus, i)
                end                
            end
        end
    end
    end
end

local function updateStockDisplay(root, catalogue, items, page)
    local partitionStart = page*10 - 9
    local partitionEnd = page*10

    local stockItems = fsgl.getNode(root, "stock_container1").children

    for i = partitionStart, partitionEnd do
        local index = ((i-1) % 10) + 1

        local ibox = stockItems[index].children
        local itemName = ibox[1]
        local itemProgressBar = ibox[2]
        local itemCount = ibox[3]

        local oldName = itemName.text
        local oldProgress = itemProgressBar.progress
        local oldItemCount = itemCount.text

        if catalogue[i] then
            local id, damage = utils.parseItemId(catalogue[i].id)
            local item = items[id][damage]
            
            itemName.text = item.name
            itemProgressBar.progress = math.min(1, item.amount / item.max)
            itemCount.text = item.amount .. "/" .. item.max
        else
            itemName.text = "No Stocked Item"
            itemProgressBar.progress = 0
            itemCount.text = "0/0"
        end

        if itemName.text ~= oldName then fsgl.markDirty(itemName) end
        if itemProgressBar.progress ~= oldProgress then fsgl.markDirty(itemProgressBar) end
        if itemCount.text ~= oldItemCount then fsgl.markDirty(itemCount) end
    end
end

local function writeCatalogueToFile (catalogue, fileName)
    local file = io.open(fileName, "w")
    if not file then return end
    file:write(serialization.serialize(catalogue))
    file:close()
    
    stockCatalogue = {}
    items = {}
    needCheckFile = true
end

tickStock = function (root)
    
    local catalogueFileName = "stocked.dat"

    if needWriteFile then
        writeCatalogueToFile(stockCatalogue, catalogueFileName)
    end
    if needCheckFile then
        stockCatalogue = readCatalogueFromFile(catalogueFileName)
    end

    if #stockCatalogue > 0 then
        keepStock(stockCatalogue)
    end

    updateStockDisplay(root, stockCatalogue, items, page)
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
        elseif id == "key_down" then
            
        elseif id == "clipboard" then
    end
        
    end
    
    fsgl.drawDirty()
end
    
end, debug.traceback)

if activeCraftJobs then
    for id, damageTable in pairs(activeCraftJobs) do
    for damage, crafts in pairs(damageTable) do
    for _, craft in ipairs(crafts) do
        event.cancel(craft.timer)
    end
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