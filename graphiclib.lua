-- Basic Lua graphics library for Open Computers

local graphiclib = {}

local component = require("component")
local event = require("event")
local gpu = component.gpu

local origX, origY = gpu.getResolution()
local resX, resY

local areas = {}

function graphiclib.NewBase(x,y,backgroundColor, foregroundColor)
    resX = x
    resY = y
    areas["base"] = {x=1, y=1, width = x, height = y, background = backgroundColor, foreground = foregroundColor, zindex = 0}
end

function graphiclib.mainloop()

    local originalScreen = gpu.allocateBuffer(origX, origY)
    gpu.bitblt(originalScreen, 1,1,origX, origY, 0, 1, 1) -- Copy current screen to a buffer

    local indexedAreas = {}

    for areaName, area in pairs(areas) do
        if not indexedAreas[area["zindex"]] then
            table.insert(indexedAreas, area["zindex"], area)
        else
            return {false, "Error! Duplicate Z-Index Values"}
        end
    end

    while true do
        local newBuffer = gpu.allocateBuffer(resX, resY)
        gpu.setActiveBuffer(newBuffer)
        for index, area in ipairs(indexedAreas) do
            gpu.setBackground(area["background"])
            gpu.setForeground(area["foreground"])
            gpu.fill(area["x"], area["y"], area["width"], area["height"], " ")
        end
        id, _, x, y = event.pull(0.5)
        if id == "interrupted" then
            gpu.setResolution(origX, origY)
            gpu.bitblt(0, 1, 1, origX, origY, originalScreen, 1, 1) --Restore Original Screen
            break
        end
    end
end

return graphiclib