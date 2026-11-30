-- Lua script for learning how to work with AE2 utilizing Open Computers

local params = { ... }

local component = require("component")
local os =  require("os")
local serialization require("serialization")

local meInterface = component.me_interface

if not meInterface then
    print("Error! ME Interface not found within components.")
    os.exit(1)
end


local event = require("event")
local gpu = component.gpu

local oldX, oldY = gpu.getResolution()

gpu.setResolution(5, 3)

while true do
    gpu.fill(1,1,5,2," ")
    local id, _, x, y = event.pull(0.5)
    if id == "interrupt" then
        gpu.setResolution(oldX, oldY)
        break
    end
end

