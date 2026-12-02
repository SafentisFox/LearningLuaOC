local glib = dofile("graphiclib.lua")
local serialization = require("serialization")

local colors = {
    main_background      = 0x121024,
    secondary_background = 0x1e1b3a,
    third_background     = 0x2d2854,
    light_background     = 0x433b78,
    highlight            = 0x38bdf8, -- electric sky blue
    white_text           = 0xf8fafc,
    dark_text            = 0x121024,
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
                margin = 0,
                grow = 1,

                glib.node {
                    type = "column",
                    bcolor = colors.light_background,
                    fcolor = colors.white_text,
                    margin = 1,
                    grow = 1,
                },
                glib.node {
                type = "column",
                    bcolor = colors.light_background,
                    fcolor = colors.white_text,
                    margin = 1,
                    grow = 1,
                },
                glib.node {
                type = "column",
                    bcolor = colors.light_background,
                    fcolor = colors.white_text,
                    margin = 1,
                    grow = 1,
                },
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
