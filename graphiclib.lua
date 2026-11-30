-- Basic Lua graphics library for Open Computers

local graphiclib = {}

local component = require("component")
local event = require("event")
local colors = require("colors")
local serialization = require("serialization")

local gpu = component.gpu

local origX, origY = gpu.getResolution()
local resX, resY

local areas = {}

function graphiclib.NewBase(x,y,backgroundColor, foregroundColor)
    resX = x
    resY = y
    areas["base"] = {x=1, y=1, width = x, height = y, background = backgroundColor, foreground = foregroundColor, zindex = 1}

    print("Area Base registered")
end

function graphiclib.mainloop()

    print("Main loop started.")

    local originalScreen = gpu.allocateBuffer(origX, origY)
    gpu.bitblt(originalScreen, 1,1,origX, origY, 0, 1, 1) -- Copy current screen to a buffer

    gpu.setResolution(resX, resY)

    print("Indexing Areas...")
    local indexedAreas = {}

    -- prefill the table
    for i = 0, #areas do
        table.insert(indexedAreas, 0)
    end

    for areaName, area in pairs(areas) do
        if indexedAreas[area["zindex"]] == 0 then
            table.insert(indexedAreas, area["zindex"], area)
        else
            return {false, "Error! Duplicate Z-Index Values"}
        end
    end

    print("Areas Indexed, starting loop...")

    while true do
        local newBuffer = gpu.allocateBuffer(resX, resY)
        gpu.setActiveBuffer(newBuffer)
        for index, area in ipairs(indexedAreas) do
            print("Drawing: " .. serialization.serialize(area))
            gpu.setBackground(area["background"])
            gpu.setForeground(area["foreground"])
            gpu.fill(area["x"], area["y"], area["width"], area["height"], " ")
        end
        gpu.bitblt()
        gpu.freeBuffer()
        local id, _, x, y = event.pull(0.5)
        if id == "interrupted" then
            gpu.setResolution(origX, origY)
            gpu.bitblt(0, 1, 1, origX, origY, originalScreen, 1, 1) --Restore Original Screen
            break
        end
    end
end

return graphiclib