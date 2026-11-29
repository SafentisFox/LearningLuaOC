local internet = require("internet")
local io = require("io")

pcall(internet.request, "https://raw.githubusercontent.com/SafentisFox/LearningLuaOC/refs/heads/main/Testing.lua",
function(code, data)
    if code == 200 then
        local file = io.open("Testing.lua", "w")
        file:write(data)
        file:close()
        print("Testing.lua has been updated successfully.")
    else
        print("Failed to update Testing.lua. HTTP response code:", code)
    end
end)