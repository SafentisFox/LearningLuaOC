local fsgl = dofile("fsgl.lua")
local utils = dofile("utils.lua")
local component = require("component")
local serialization = require("serialization")
local keyboard = require("keyboard")
local unicode = require("unicode")
local event = require("event")
local fs = require("filesystem")
local computer = require("computer")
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
local selectedStockIndex = nil
local lastClick = nil
local buttonsSet = false
local function tickStock(root) end



local currentInput = nil

local function finishInput(enter)
    if currentInput then
        if enter then
            currentInput.onEnter()
        else
            currentInput.onCancel()
        end
        currentInput = nil
    end
end

local function getNewInputTableForNumericProperty(property, button)
    return {
            buffer = "",
            cursor = "|",
            oldText = button.text,
            onEnter = function()
                if not currentInput then return end
                local i = selectedStockIndex
                local item = stockCatalogue[i]
                
                if item then
                    local inputNumber = tonumber(currentInput.buffer) or 0
                    item[string.lower(property)] = inputNumber
                    button.text = property .. " = " .. inputNumber
                end
                
                fsgl.markDirty(button)
                needWriteFile = true
                tickStock(indexRoot)
            end,

            onCancel = function()
                button.text = currentInput.oldText
                fsgl.markDirty(button)
            end,
            onTyped = function()
                button.text = currentInput.buffer .. currentInput.cursor
                fsgl.markDirty(button)
            end
        }
end

local function setButtons(root)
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
    
    stockContainer.onClick = function(node, x, y)
        selectedStockItem = nil
        selectedStockIndex = nil
        local wasClickedNow = false

        for i, stockItem in ipairs(stockContainer.children) do
            if fsgl.wasClicked(stockItem, x, y) then
                stockItem.onSelected(stockItem)

                if stockItem.selected then
                    selectedStockItem = stockItem
                    selectedStockIndex = (page - 1) * 10 + i
                    wasClickedNow = true

                    local entry = stockCatalogue[selectedStockIndex]
                    if entry and entry.id then
                        setMax.visible = true
                        setMax.text = "Max = " .. entry.max

                        setBatch.visible = true
                        setBatch.text = "Batch = " .. entry.batch

                        setParallels.visible = true
                        setParallels.text = "Parallels = " .. entry.parallels
                    else
                        setMax.visible = false
                        setBatch.visible = false
                        setParallels.visible = false
                    end

                    buttonsContainer.visible = true
                    fsgl.markDirty(buttonsContainer)
                end
                break
            end
        end

        for _, stockItem in ipairs(stockContainer.children) do
            if selectedStockItem ~= stockItem and stockItem.selected then
                stockItem.onSelected(stockItem)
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
        local maxPage = math.floor(#stockCatalogue / 10) + 1
        if page < maxPage then page = page + 1 end
        pageCount.text = tostring(page)
        fsgl.markDirty(pageCount)
        stockContainer.onClick(node, x, y)
        tickStock(root)
    end

    setItem.onClick = function (node, x, y)
        currentInput = {
            buffer = "",
            cursor = "|",
            oldText = setItem.text,
            onEnter = function ()
                setItem.text = currentInput.oldText
                local i = selectedStockIndex
                local item = stockCatalogue[i]
                if not item then
                    for index = 1, i, 1 do
                        if not stockCatalogue[index] then
                            stockCatalogue[index] = {}
                        end
                    end
                    item = stockCatalogue[i]
                end

                if currentInput.buffer == "" then
                    stockCatalogue[selectedStockIndex] = {}
                    item = {}
                    setMax.visible = false
                    setBatch.visible = false
                    setParallels.visible = false
                else
                    item.id = currentInput.buffer
                    item.max = item.max or 1000
                    item.batch = item.batch or 64
                    item.parallels = item.parallels or 1
                    item.timeout = item.timeout or 300
                    
                    setMax.visible = true
                    setMax.text = "Max = " .. item.max

                    setBatch.visible = true
                    setBatch.text = "Batch = " .. item.batch

                    setParallels.visible = true
                    setParallels.text = "Parallels = " .. item.parallels
                end
                fsgl.markDirty(buttonsContainer)
                
                needWriteFile = true
                tickStock(indexRoot)
            end,
            onCancel = function ()
                setItem.text = currentInput.oldText
                fsgl.markDirty(setItem)
            end,
            onTyped = function ()
                setItem.text = currentInput.buffer .. currentInput.cursor
                fsgl.markDirty(setItem)
            end
        }
        setItem.text = currentInput.buffer .. currentInput.cursor
        fsgl.markDirty(setItem)
    end

    setMax.onClick = function (node, x, y)
        currentInput = getNewInputTableForNumericProperty("Max", setMax)
        setMax.text = currentInput.buffer .. currentInput.cursor
        fsgl.markDirty(setMax)
    end
    setBatch.onClick = function(node, x, y)
        currentInput = getNewInputTableForNumericProperty("Batch", setBatch)
        setBatch.text = currentInput.buffer .. currentInput.cursor
        fsgl.markDirty(setBatch)
    end
    setParallels.onClick = function(node, x, y)
        currentInput = getNewInputTableForNumericProperty("Parallels", setParallels)
        setParallels.text = currentInput.buffer .. currentInput.cursor
        fsgl.markDirty(setParallels)
    end
    -- setTimeout.onClick = function(node, x, y)
    --     currentInput = getNewInputTableForNumericProperty("timeout", setTimeout, buttonsContainer)
    --     setTimeout.text = currentInput.buffer .. currentInput.cursor
    --     fsgl.markDirty(setTimeout)
    -- end


    buttonsSet = true
end

-- -------------------------------------------------------------------------- --
--                           STOCKING FUNCTIONALITY                           --
-- -------------------------------------------------------------------------- --

-- Unserializes the catalogue from the file. If file doesn't exist, it creates it
local function readCatalogueFromFile(fileName)
    local file = io.open(fileName, "r")
    if not file then
        local temp = io.open(fileName, "w")
        if temp then
            temp:write("{}")
            temp:close()
        end
        file = io.open(fileName, "r")
    end
    local catalogue = serialization.unserialize(file:read "*a")
    file:close()
    needCheckFile = false
    return catalogue or {}
end


-- Keeps stock of items based on the catalogue's details
local function keepStock(catalogue)
-- ---------------------------- Catalogue parsing --------------------------- --
    for _, item in ipairs(catalogue) do
        if item.id then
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
            localItem.id = id
            localItem.damage = damage
        end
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

            local crafts = activeCraftJobs[id][damage]


            if #crafts > 0 then

                for i = #crafts, 1, -1 do
                    local craft = crafts[i]
                    local job = craft.job

                    if job.isDone() or job.hasFailed() or job.isCanceled() then
                        table.remove(crafts, i)
                    elseif computer.uptime() >= craft.expiresAt then
                        craft.cpu.cancel()
                        table.remove(crafts, i)
                    else
                        activeCrafts = activeCrafts + 1
                        craftsResults = craftsResults + craft.result
                    end

                end
            end

            -- Handle crafting requests --
            local maxQueueCrafts = item.parallels - activeCrafts
            if #availableCpus > 0 and (item.amount + craftsResults) < item.max and maxQueueCrafts > 0 and item.batch > 0 then
                local pattern = me.getCraftable({name = id, damage = damage}, item.item and "item" or "fluid")
                if pattern then
                    local limit = math.max(#availableCpus - maxQueueCrafts + 1, 1)
                    for i = #availableCpus, limit, - 1 do
                        local cpu = availableCpus[i]
                        local job = pattern.request(item.batch, false, cpu.name) 
                        if not job then break end
                        cpu = cpu.cpu -- Why are you like this 

                        local finalOutput = cpu.finalOutput()
                        local result = finalOutput and finalOutput.size or item.batch
                        table.insert(activeCraftJobs[id][damage], {
                            job = job,
                            result = result,
                            cpu = cpu,
                            expiresAt = computer.uptime() + item.timeout,
                        })
                        table.remove(availableCpus, i)

                        craftsResults = craftsResults + result
                        if (item.amount + craftsResults) >= item.max then break end
                    end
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

        if catalogue[i] and catalogue[i].id then
            local id, damage = utils.parseItemId(catalogue[i].id)
            local item = items[id][damage]
            
            local extraText = ""
            if not item.hasPattern then extraText = "No Pattern! - " end

            itemName.text = extraText .. item.name
            itemProgressBar.progress = math.min(1, item.max > 0 and (item.amount / item.max) or 0)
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
    needWriteFile = false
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
            finishInput(false)
            fsgl.handleButtonPress(indexRoot,x,y)
            
            if not buttonsSet then setButtons(indexRoot) end

        elseif id == "key_down" and currentInput then
            local char, code = x, y

            if code == keyboard.keys.enter then
                finishInput(true)
            elseif code == keyboard.keys.back then
                    currentInput.buffer = unicode.sub(currentInput.buffer, 1, -2)
            elseif char >= 32 then
                    currentInput.buffer = currentInput.buffer .. unicode.char(char)
            end

            if currentInput then currentInput.onTyped() end
        elseif id == "clipboard" and currentInput then
            local clipboard = x
            if currentInput then
                    currentInput.buffer = currentInput.buffer .. tostring(clipboard)
                    currentInput.onTyped()
            end
    end
        
    end
    
    fsgl.drawDirty()
end
    
end, debug.traceback)

event.cancel(tickStockTimer)
gpu.setResolution(oldWidth, oldHeight)
gpu.setBackground(oldBackgroundColor)
gpu.setForeground(oldForegroundColor)
gpu.setActiveBuffer(0)
gpu.freeAllBuffers()
tty.clear()

if not ok then
    print(err)
end