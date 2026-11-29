-- Lua script for learning how to work with AE2 utilizing Open Computers

local params = { ... }

local component = require("component")
local os =  require("os")

local meInterface = component.me_interface

if not meInterface then
    print("Error! ME Interface not found within components.")
    os.exit(1)
end

local items = meInterface.getItemsInNetwork()

local counter = 0

for item in items do
    print(tostring(item))
    counter = counter + 1
    if counter == 10 then
        os.exit(0)
    end
end
