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
    areas["base"] = {x=1, y=1, width = x, height = y, background = backgroundColor, foreground = foregroundColor, zindex = 1}
end

function graphiclib.newArea(name,x,y,width,height,backgroundColor, foregroundColor)
    zindexCounter = zindexCounter + 1
    areas[name or "area" .. zindexCounter] = {
        x=x or 1,
        y=y or 1,
        width = width or resX,
        height = height or resY,
        background = backgroundColor or colors.black,
        foreground = foregroundColor or colors.white,
        zindex = zindexCounter
    }
end

function graphiclib.newText(name, x, y, backgroundColor, foregroundColor, text)
    zindexCounter = zindexCounter + 1
    areas[name or "area" .. zindexCounter] = {
        x = x or 1,
        y = y or 1,
        width = string.len(text),
        height = 1,
        background = backgroundColor or colors.black,
        foreground = foregroundColor or colors.white,
        text = text,
        zindex = zindexCounter
    }
end

function graphiclib.newTextCentered(name, x, y, backgroundColor, foregroundColor, text)
    zindexCounter = zindexCounter + 1
    local length = string.len(text)
    x = x - length/2
    areas[name or "area" .. zindexCounter] = {
        x = x or 1,
        y = y or 1,
        width = length,
        height = 1,
        background = backgroundColor or colors.black,
        foreground = foregroundColor or colors.white,
        text = text,
        zindex = zindexCounter
    }
end

function graphiclib.mainloop()

    local originalScreen = gpu.allocateBuffer(origX, origY)
    gpu.bitblt(originalScreen, 1,1,origX, origY, 0, 1,1)
    gpu.setResolution(resX, resY)

    local indexedAreas = {}

    -- prefill the table
    for i = 0, #areas do
        table.insert(indexedAreas, 0)
    end

    print(serialization.serialize(areas))

    for areaName, area in pairs(areas) do
        if indexedAreas[area["zindex"]] == 0 then
            indexedAreas[area["zindex"]] = area
        else
            return {false, "Error! Duplicate Z-Index Values"}
        end
    end

    local newBuffer, error = gpu.allocateBuffer(resX, resY)
    if not newBuffer then
        return error
    end

    while true do
        gpu.setActiveBuffer(newBuffer)
        for i, area in ipairs(indexedAreas) do
            gpu.setBackground(area["background"])
            gpu.setForeground(area["foreground"])
            gpu.fill(area["x"], area["y"], area["width"], area["height"], " ")
        end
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