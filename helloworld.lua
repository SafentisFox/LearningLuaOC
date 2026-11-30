local glib = dofile("graphiclib.lua")
local serialization = require("serialization")

local colors = {
    main_background = 0x14153a,
    white_text = 0xffffff,
    secondary_background = 0x7D51E8,
    third_background = 0x68202,
    light_background = 0x8AB4C9,
    highlight = 0xA72227
}


glib.newBase(150,50, colors.main_background, colors.white_text)

local rootNode = glib.node {
    type = "column",
    bcolor = colors.main_background,
    fcolor = colors.white_text,
    margin = 1,
    grow = 1,
        glib.node {
            type = "row",
            bcolor = colors.secondary_background,
            fcolor = colors.white_text,
            margin = 1,
            grow = 1,

            glib.node {
                type = "row",
                bcolor = colors.highlight,
                fcolor = colors.white_text,
                margin = 1,
                grow = 1,
            },
            glib.node {
                type = "row",
                bcolor = colors.highlight,
                fcolor = colors.white_text,
                margin = 1,
                grow = 1,
            },
            glib.node {
                type = "row",
                bcolor = colors.highlight,
                fcolor = colors.white_text,
                margin = 1,
                grow = 1,
            },
        },
        glib.node {
            type = "column",
            bcolor = colors.third_background,
            fcolor = colors.white_text,
            margin = 1,
            grow = 1,
            
            glib.node {
                type = "row",
                bcolor = colors.light_background,
                fcolor = colors.white_text,
                margin = 1,
                grow = 1,
            },
            glib.node {
                type = "row",
                bcolor = colors.light_background,
                fcolor = colors.white_text,
                margin = 1,
                grow = 1,
            },
        }
}

glib.nodeTreeBuilder(rootNode)

local response = glib.mainloop()
