local component = require("component")

for address, type in component.list() do
  print(address, type)
end