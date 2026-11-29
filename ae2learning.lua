-- Lua script for learning how to work with AE2 utilizing Open Computers

local params = { ... }

local component = require("component")
local os =  require("os")

local meInterface = component.me_interface

if not meInterface then
    print("Error! ME Interface not found within components.")
    os.exit(1)
end

local cpus = meInterface.getCpus()

for i, cpu in ipairs(cpus) do
    print(string.format(
        "CPU #%d, storage: %d, coprocessors: %d",
        i, cpu.storage, cpu.coprocessors
    ))
end
