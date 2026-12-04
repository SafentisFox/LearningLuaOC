-- FoxgirlMew's Simple Gui Library
local fsgl = {}

-- REQUIRES --
local utils = dofile("utils.lua")
local math = require("math")
local component = require("component")
local gpu = component.gpu

-- VARIABLES --
local backgroundColor = gpu.getBackground()
local foregroundColor = gpu.getForeground()
local hasCache = false

-- BASIC FUNCTIONS --
local function setDrawColors(bcolor, fcolor)

    if backgroundColor ~= bcolor then
        gpu.setBackground(bcolor)
        backgroundColor = bcolor
    end
    if foregroundColor ~= fcolor then
        gpu.setForeground(fcolor)
        foregroundColor = fcolor
    end
end

local function swapDrawColors()
    local bcolor = backgroundColor
    local fcolor = foregroundColor
    setDrawColors(fcolor, bcolor)
end

local function drawBox(x,y,width,height)
    gpu.fill(x,y,width,height, " ")
end

local function drawTextLine(x,y,text)
    gpu.set(x,y,text)
end

local function clipWrappedText(width, height, text)
    local maxText = width * height
    if maxText > 3 and string.len(text) > maxText then
        return string.sub(text, 1, maxText - 3) .. "..."
    else
        return maxText > 0 and string.sub(text, 1, maxText) or ""
    end
end

local function drawWrappedText(x,y,width,text)
    local textToDraw = text
    if string.len(textToDraw) > width and width > 0 then
        while string.len(textToDraw) > width do
            local line = string.sub(textToDraw, 1, width)
            textToDraw = string.sub(textToDraw, width+1)
            drawTextLine(x, y, line)
            y = y + 1
        end
    end
    drawTextLine(x, y, textToDraw)
end

---Draws a progress bar at x,y, width long, but only filled up (with foregroundColor) to progress percent, rest is background color
---@param progress number 0 - 1.0 float, anything above is assumed as 1
local function drawProgressBar(x,y,width,height,progress)
    if progress > 1 then progress = 1 end
    drawBox(x,y,width,height)
    local progressWidth = math.floor(width*progress)
    if progressWidth > 0 then
        swapDrawColors()
        drawBox(x,y,progressWidth,height)
        swapDrawColors()
    end
end

local function drawBorder(x,y,width,height)
    if width < 2 or height < 2 then return end
    gpu.set(x, y, "┌")
    if width > 2 then
        gpu.set(x + 1, y, string.rep("─",width-2,""))
        gpu.set(x + 1, y + height - 1, string.rep("─", width - 2, ""))
    end
    gpu.set(x + width - 1, y, "┐")
    if height > 2 then
        gpu.set(x, y + 1, string.rep("│", height - 2, ""), true)
        gpu.set(x + width - 1, y + 1, string.rep("│", height - 2, ""), true)
    end
    gpu.set(x, y + height - 1, "└")
    gpu.set(x + width - 1, y + height - 1, "┘")
end

-- TREE PROCESSING --

local cachedTree = {}

local function cacheChildren(root)
    if not root.children then return end
    for i, child in ipairs(root.children) do
        if child.id then
            cachedTree[child.id] = child
        end
        cacheChildren(child)
    end
end

function fsgl.cacheTree(root)
    cachedTree = {}
    if root.id then
        cachedTree[root.id] = root
    end
    cacheChildren(root)
    hasCache = true
end

function fsgl.getNode(root, nodeID)
    if root.id == nodeID then return root end
    if hasCache then
        return cachedTree[nodeID]
    else
        if root.children == nil then return end
        for i, child in ipairs(root.children) do
            if child.id == nodeID then return child end

            local found = fsgl.getNode(child, nodeID)
            if found then return found end
        end
    end
end

local dirtyNodes = {}

function fsgl.markDirty(node) 
    if not node.dirty then
        node.dirty = true
        table.insert(dirtyNodes, node)
    end
end

-- RENDERING --
local function computeChildren(parent, children, styles)
    for i, child in ipairs(children) do
        utils.mergeTableIntoTable(styles.default, child)
        local inherited = {
            background = parent.background,
            foreground = parent.foreground,
            align_text = parent.align_text,
        }
        utils.mergeTableIntoTable(inherited, child)
        utils.mergeTableIntoTable(styles[child.class], child)

        if child.children then
            computeChildren(child, child.children, styles)
        end
    end
end

local function convertStylesColors(styles)
    for _, style in pairs(styles) do
        if type(style.background) == "string" then
            style.background = utils.color(tostring(style.background))
        end
        if type(style.foreground) == "string" then
            style.foreground = utils.color(tostring(style.foreground))
        end
        if style.selected_background then
            if type(style.selected_background) == "string" then
                style.selected_background = utils.color(tostring(style.selected_background))
            end
        end
        if style.selected_foreground then
            if type(style.selected_foreground) == "string" then
                style.selected_foreground = utils.color(tostring(style.selected_foreground))
            end
        end
    end
end

function fsgl.computeTree(tree, styles)
    convertStylesColors(styles)
    local root = {}
    -- The tree should only have 1 root node: the body
    for i, node in ipairs(tree) do
        root = utils.deepCopyTable(node)
        utils.mergeTableIntoTable(styles.default, root)
        utils.mergeTableIntoTable(styles[root.class], root)
        root.x = 1
        root.y = 1
        root.width = root.resolution_x
        root.height = root.resolution_y
    end

    if root.children then
        computeChildren(root, root.children, styles)
    end

    return root
end

local function getAlignedX(x, width, text, align)
    if not align or align == "left" then return x
    else
        local len = string.len(text)
        local space = math.max(0, width - len)

        if align == "center" then
            return x + math.floor(space/2)
        else
            return x + space
        end
    end
end

local function applyMargin(node)
    local margin = node.margin
    local top = margin + (node.margin_top or 0)
    local right = margin + (node.margin_right or 0)
    local bottom = margin + (node.margin_bottom or 0)
    local left = margin + (node.margin_left or 0)

    return {
        x = node.x + left,
        y = node.y + top,
        width = math.max(0, node.width - left - right),
        height = math.max(0, node.height - top - bottom)
    }
end

local function getContentBox(node)
    local padding = node.padding + (node.border and 1 or 0)
    local top = padding + (node.padding_top or 0)
    local right = padding + (node.padding_right or 0)
    local bottom = padding + (node.padding_bottom or 0)
    local left = padding + (node.padding_left or 0)
    
    return {
        x = node.x + left,
        y = node.y + top,
        width = math.max (0, node.width - left - right),
        height = math.max(0, node.height - top - bottom)
    }
end

local display = {
    flex = function(parent, children)
        local cbox = getContentBox(parent)
        local totalGrow = 0
        for i, child in ipairs(children) do
            totalGrow = totalGrow + child.grow
            utils.mergeTableIntoTable(cbox, child)
        end
        local ftype = parent.flex_type
        local drawPos = {x = cbox.x, y = cbox.y}
        -- if the flex type is column, then remaining space holds the height, otherwise it holds the width
        local remainingSpace = ftype == "column" and cbox.height or cbox.width
        for i,child in ipairs(children) do
            utils.mergeTableIntoTable(drawPos, child)
            if (ftype == "column") then
                if i == #children then -- If it's the last child
                    child.height = remainingSpace
                    child.height = child.max_height and math.min(child.height, math.floor(child.max_height * child.resolution_y)) or child.height
                else
                    child.height = math.floor(remainingSpace * child.grow/totalGrow)
                    child.height = child.max_height and math.min(child.height, math.floor(child.max_height * child.resolution_y)) or child.height
                    remainingSpace = remainingSpace - child.height
                    drawPos.y = drawPos.y + child.height
                    totalGrow = totalGrow - child.grow
                end
            else
                if i == #children then -- If it's the last child
                    child.width = remainingSpace
                    child.width = child.max_width and math.min(child.width, math.floor(child.max_width * child.resolution_x)) or child.width
                    child.height = child.max_height and math.min(child.height, math.floor(child.max_height * child.resolution_y)) or child.height
                    else
                    child.width = math.floor(remainingSpace * child.grow / totalGrow)
                    child.width = child.max_width and math.min(child.width, math.floor(child.max_width * child.resolution_x)) or child.width
                    child.height = child.max_height and math.min(child.height, math.floor(child.max_height * child.resolution_y)) or child.height
                    remainingSpace = remainingSpace - child.width
                    drawPos.x = drawPos.x + child.width
                    totalGrow = totalGrow - child.grow
                end
            end
            fsgl.computeLayout(child)
        end
    end,
    basic = function(parent, children)
        local cbox = getContentBox(parent)
        local drawPos = { x = cbox.x, y = cbox.y }
        for i, child in ipairs(children) do
            utils.mergeTableIntoTable(drawPos, child)
            drawPos.x = drawPos.x + child.width
            fsgl.computeLayout(child)
        end
    end
}

function fsgl.computeLayout(root)
    utils.mergeTableIntoTable(applyMargin(root), root)
    if root.children then display[root.display](root, root.children) end
end

local draw = {}
draw = {
    box = function(node)
        setDrawColors(node.background, node.foreground)
        drawBox(node.x, node.y, node.width, node.height)
        if node.border then
            drawBorder(node.x, node.y, node.width, node.height)
        end
    end,
    textbox = function(node)
        draw.box(node)
        local cbox = getContentBox(node)
        local text = node.text or ""
        local textLen = string.len(text)
        
        if node.wrapped then
            if node.clip_text then
                text = clipWrappedText(cbox.width, cbox.height, text)
            end
            cbox.x = getAlignedX(cbox.x, cbox.width, text, node.align_text)
            drawWrappedText(cbox.x, cbox.y, cbox.width, text)
        else
            if node.clip_text then
                if textLen > cbox.width then
                    if cbox.width > 3 then
                        text = string.sub(text, 1, cbox.width - 3) .. "..."
                    else
                        text = cbox.width > 0 and string.sub(text, 1, cbox.width) or ""
                    end
                end
            end
            cbox.x = getAlignedX(cbox.x, cbox.width, text, node.align_text)
            cbox.y = cbox.y + math.floor(math.max(0, cbox.height - 1) / 2)
            drawTextLine(cbox.x, cbox.y, text)
        end
    end,
    progressbar = function(node) 
        local cbox = getContentBox(node)
        setDrawColors(node.background, node.foreground)
        drawProgressBar(cbox.x, cbox.y, cbox.width, cbox.height, node.progress or 0)
    end,

}

local function drawNode(node)
    if node.width <= 0 or node.height <= 0 then return end
    draw[node.type](node)
end

function fsgl.render(root)
    if not root.visible then return end
    drawNode(root)
    if not root.children then return end
    for _, child in ipairs(root.children) do
        fsgl.render(child)
    end
end

local dirtyBuffer = nil

function fsgl.bufferedRender(root)
    local drawBuffer = gpu.allocateBuffer(root.resolution_x, root.resolution_y)
    if not dirtyBuffer then dirtyBuffer = gpu.allocateBuffer(root.resolution_x, root.resolution_y) end
    gpu.setActiveBuffer(drawBuffer)
    fsgl.render(root)
    gpu.bitblt()
    gpu.setActiveBuffer(0)
    gpu.freeBuffer(drawBuffer)
end

function fsgl.drawDirty()
    if #dirtyNodes > 0 then
        gpu.setActiveBuffer(dirtyBuffer)
        for _, node in ipairs(dirtyNodes) do
            
            fsgl.render(node)
            gpu.bitblt(0,node.x, node.y, node.width, node.height, dirtyBuffer, node.x, node.y)
            node.dirty = false
        end
        gpu.setActiveBuffer(0)
        dirtyNodes = {}
    end
end

-- HANDLE BUTTON PRESSING --

function fsgl.wasClicked(node, x, y)
    return x >= node.x and x < node.x + node.width 
        and y >= node.y and y < node.y + node.height
end

function fsgl.handleButtonPress(root,x,y)
    if not root.visible or not fsgl.wasClicked(root,x,y) then
        return false
    end

    if root.children then
        for i = #root.children, 1, -1 do
            if fsgl.handleButtonPress(root.children[i], x, y) then
                return true
            end
        end
    end
    
    if root.onClick then
        root.onClick(root, x, y)
        return true
    end

    return false
end


return fsgl