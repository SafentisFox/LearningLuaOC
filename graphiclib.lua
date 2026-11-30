-- Basic Lua graphics library for Open Computers

local graphiclib = {}

local component = require("component")
local event = require("event")
local colors = require("colors")
local serialization = require("serialization")

local gpu = component.gpu

local origX, origY = gpu.getResolution()
local resX, resY

local zindexCounter = 1

local areas = {}

function graphiclib.newBase(x,y,backgroundColor, foregroundColor)
    resX = x
    resY = y
    table.insert(areas, {x=1, y=1, width = x, height = y, background = backgroundColor, foreground = foregroundColor, zindex = 1})
end

function graphiclib.newArea(x,y,width,height,backgroundColor, foregroundColor)
    zindexCounter = zindexCounter + 1
    return table.insert(areas, {
        x=x or 1,
        y=y or 1,
        width = width or resX,
        height = height or resY,
        background = backgroundColor or colors.black,
        foreground = foregroundColor or colors.white,
        zindex = zindexCounter
    })
end

function graphiclib.newText(x, y, backgroundColor, foregroundColor, text)
    zindexCounter = zindexCounter + 1
    return table.insert(areas, {
        x = x or 1,
        y = y or 1,
        width = string.len(text),
        height = 1,
        background = backgroundColor or colors.black,
        foreground = foregroundColor or colors.white,
        text = text,
        zindex = zindexCounter
    })
end

function graphiclib.newTextCentered(x, y, backgroundColor, foregroundColor, text)
    zindexCounter = zindexCounter + 1
    local length = string.len(text)
    x = x - length/2
    return table.insert(areas, {
        x = x or 1,
        y = y or 1,
        width = length,
        height = 1,
        background = backgroundColor or colors.black,
        foreground = foregroundColor or colors.white,
        text = text,
        zindex = zindexCounter
    })
end

---------------------------------------------------

---------------------------------------------------
---@class NodeParams
---@field type string Either "column" or "row"
---@field bcolor colors Background color
---@field fcolor colors Foreground color
---@field margin integer Margin around the box
---@field grow integer Relative Growth Value
---@field [integer] NodeParams Child nodes

---@param params NodeParams
---@return NodeParams
function graphiclib.node(params)
    return {
        type = params.type,
        bcolor = params.bcolor,
        fcolor = params.fcolor,
        margin = params.margin,
        grow = params.grow,
        x = 1,
        y = 1,
        width = resX,
        height = resY,
        children = { table.unpack(params) }
    }
end

--local structureTree = {}

local function applyMargin(node)
    local margin = node.margin
    node.x = node.x + margin
    node.y = node.y + margin
    node.width = node.width - 2 * margin
    node.height = node.height - 2 * margin
end

local function buildNode(root)
    local children = root.children
    
    if  #children == 0 then 
        return
    end

    local totalGrowth = 0
    for i, child in ipairs(children) do
        totalGrowth = totalGrowth + child.grow
        child.x = root.x
        child.y = root.y
        child.width = root.width
        child.height = root.height
    end
    local accumulatedHeight = 0
    local accumulatedWidth = 0
    for i, child in ipairs(children) do
        local weight = totalGrowth / child.grow

        if root.type == "column" then
            child.height = child.height/weight
            child.y = child.y + accumulatedHeight
            accumulatedHeight = accumulatedHeight + child.height
        else
            child.width = child.width / weight
            child.x = child.x + accumulatedWidth
            accumulatedWidth = accumulatedWidth + child.width
        end
        
        applyMargin(child)

        graphiclib.newArea(child.x, child.y, child.width, child.height, child.bcolor, child.fcolor)
        buildNode(child)
    end
end

function graphiclib.nodeTreeBuilder(rootNode)

    applyMargin(rootNode)
    graphiclib.newArea(rootNode.x,rootNode.y,rootNode.width,rootNode.height,rootNode.bcolor, rootNode.fcolor)
    buildNode(rootNode)
end

---------------------------------------------------

---------------------------------------------------
function graphiclib.mainloop()

    local originalScreen = gpu.allocateBuffer(origX, origY)
    gpu.bitblt(originalScreen, 1,1,origX, origY, 0, 1,1)
    gpu.setResolution(resX, resY)

    print(serialization.serialize(areas))

    local newBuffer, error = gpu.allocateBuffer(resX, resY)
    if not newBuffer then
        return error
    end

    while true do
        gpu.setActiveBuffer(newBuffer)
        for i, area in ipairs(areas) do
            gpu.setBackground(area["background"])
            gpu.setForeground(area["foreground"])
            gpu.fill(area["x"], area["y"], area["width"], area["height"], " ")
            if area["text"] then
                gpu.set(area["x"], area["y"], area["text"])
            end
        end
        gpu.set(1,1,serialization.serialize(areas))


        gpu.bitblt(0, 1, 1, resX, resY, newBuffer, 1, 1)
        gpu.setActiveBuffer(0)
        local id, _, x, y = event.pull(0.5)
        if id == "interrupted" then
            gpu.setResolution(origX, origY)
            gpu.bitblt(0,1,1,origX,origY,originalScreen,1,1)
            gpu.freeAllBuffers()
            break
        end
    end
end

return graphiclib