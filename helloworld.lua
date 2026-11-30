local glib = dofile("graphiclib.lua")
local serialization = require("serialization")

glib.newBase(150,50, 0x14153a, 0xffffff)

glib.newArea("box",2,2,148,20,0x4428a9, 0xffffff)
glib.newText("text", 70, 15, 0x5938d0, 0xffffff, "Hello World!")
glib.newTextCentered("text2", 70, 20, 0x5938d0, 0xffffff, "Hello World! But now Centered! Hopefully...")

local response = glib.mainloop()

print(serialization.serialize(response))
