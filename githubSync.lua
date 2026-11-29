-- Lua Script made for use in GTNH Open Computers for syncing a local file with a remote github

local params = { ... }

local internet = require("internet")
local os = require("os")

local baseURL
if params[2] then
    baseURL = tostring(params[2])
else
    baseURL = "https://raw.githubusercontent.com/SafentisFox/LearningLuaOC/refs/heads/main/"
end

local fileUrl
if params[1] then
    fileUrl = tostring(params[1])
else 
    --fileUrl = "Testing.lua"
    print("You need to include a file name as the first parameter! Usage: 'githubSync [fileName] [optional - raw github repo link raw.githubusercontent.../heads/main/]'")
    os.exit(1)
end

local URL = baseURL .. fileUrl .. "?t=" .. tostring(os.time())

local ok, response = pcall(internet.request, URL)
if ok and response then
    local chunks = {}
    local readOk, err = pcall(function()
       for chunk in response do
            table.insert(chunks, chunk)
       end 
    end)

    if readOk and #chunks>0 then
        local file = io.open(fileUrl, "w")
        if file then
            file:write(table.concat(chunks))
            file:close()
            print("File: " .. fileUrl .. " written successfully!")
        else 
            print("Error, failed to write file " .. fileUrl)
        end
    else
        print("Download failed: " .. tostring(err))
    end
else
    print("Request Error: " .. tostring(response))
end