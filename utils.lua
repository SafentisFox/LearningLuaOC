-- GENERAL HELPER FUNCTIONS --
local utils = {}

---Takes in a string CSS-style color and returns a hexadecimal.
---@param color string CSS-style color within a string, example "#65045a"
---@return integer color Returns a hexadecimal readable by OC in the form of 0x65045a
function utils.color (color) 
    return tonumber(string.match(color, "#(.+)"), 16)
end

function utils.mergeTableIntoTable(source, destination)
    if not source then return destination end
    for key, value in pairs(source) do
        destination[key] = value
    end
    return destination
end

function utils.copyTable(source)
    return utils.mergeTableIntoTable(source, {})
end

function utils.deepCopyTable(source)
    local result = utils.copyTable(source)
    for key, value in pairs(result) do
        if type(value) == "table" then
            result[key] = utils.deepCopyTable(value)
        end
    end
    return result
end

function utils.parseItemId(itemId)
    local name, dmg = string.match(itemId, "^([^/]+)/(%d+)$")
    return name or itemId, tonumber(dmg) or 0
end

return utils