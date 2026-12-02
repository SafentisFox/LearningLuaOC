local fsgl = dofile("fsgl.lua")
local component = require("component")
local serialization = require("serialization")
local event = require("event")
local tty = require("tty")

local gpu = component.gpu

local function drawScreen()
    local indexFile = io.open("index.dat", "r")
    local index = serialization.unserialize(indexFile:read "*a")
    io.close(indexFile)

    local stylesFile = io.open("styles.dat", "r")
    local styles = serialization.unserialize(stylesFile:read "*a")
    io.close(stylesFile)

    local indexRoot = fsgl.computeTree(index, styles)

    local oldWidth, oldHeight = gpu.getResolution()
    local oldBackgroundColor = gpu.getBackground()
    local oldForegroundColor = gpu.getForeground()
    gpu.setResolution(styles.default.resolution_x, styles.default.resolution_y)

    fsgl.computeLayout(indexRoot)
    fsgl.cacheTree(indexRoot)
    fsgl.render(indexRoot)
end

drawScreen()

while true do
    local id, _, x, y = event.pull(3)
    if id == "interrupted" then
        gpu.setResolution(oldWidth, oldHeight)
        break
    else 
        if id == "touch" then
            if y < 20 then
                drawScreen()
            end
        end
    end
end

gpu.setBackground(oldBackgroundColor)
gpu.setForeground(oldForegroundColor)
tty.clear()