local fsgl = dofile("fsgl.lua")
local component = require("component")
local serialization = require("serialization")
local event = require("event")
local tty = require("tty")

local gpu = component.gpu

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
local buttonsSet = false
local function setButtons(root)
    local main_header = fsgl.getNode(root, "main_header")
    if not main_header.onClick then
        main_header.onClick = function(node, x, y)
            indexRoot = getIndexRoot()
            fsgl.bufferedRender(indexRoot)
            main_header = fsgl.getNode(indexRoot, "main_header")
            buttonsSet = false
            selectedStockItem = nil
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
        for i, stockItem in ipairs(stockContainer.children) do
            if fsgl.wasClicked(stockItem, x, y) then
                clickedItem = i
                selectedStockItem = stockItem
                stockItem.onSelected(stockItem)
            end
        end
        for i, stockItem in ipairs(stockContainer.children) do
            if clickedItem and clickedItem == i then
                selectedStockItem = nil
            else
                if stockItem.selected then
                    stockItem.onSelected(stockItem)
                end
            end
        end
    end


    buttonsSet = true
end



fsgl.bufferedRender(indexRoot)
setButtons(indexRoot)

local ok, err = xpcall(function () while true do

    fsgl.drawDirty()

    local id, _, x, y = event.pull(3)
    if id == "interrupted" then
        break
    else 
        if id == "touch" then
            fsgl.handleButtonPress(indexRoot,x,y)
            if not buttonsSet then setButtons(indexRoot) end
        end
    end
end
    
end, debug.traceback)

gpu.setResolution(oldWidth, oldHeight)
gpu.setBackground(oldBackgroundColor)
gpu.setForeground(oldForegroundColor)
gpu.freeAllBuffers()
tty.clear()

if not ok then
    print(err)
end