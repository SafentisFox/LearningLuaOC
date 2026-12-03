-- wget -fq https://raw.githubusercontent.com/SafentisFox/LearningLuaOC/refs/heads/main/setup.lua && setup

local shell = require("shell")

local links = {
    githubSyncLink = "https://raw.githubusercontent.com/SafentisFox/LearningLuaOC/refs/heads/main/githubSync.lua",
    mainLink = "https://raw.githubusercontent.com/SafentisFox/LearningLuaOC/refs/heads/main/main.lua",
    fsglLink = "https://raw.githubusercontent.com/SafentisFox/LearningLuaOC/refs/heads/main/fsgl.lua",
    utilsLink = "https://raw.githubusercontent.com/SafentisFox/LearningLuaOC/refs/heads/main/utils.lua",
    indexLink = "https://raw.githubusercontent.com/SafentisFox/LearningLuaOC/refs/heads/main/index.dat",
    stylesLink = "https://raw.githubusercontent.com/SafentisFox/LearningLuaOC/refs/heads/main/styles.dat",
}

shell.setWorkingDirectory("/home")

for _, link in pairs(links) do
    shell.execute("wget -fq " .. link)
end

shell.execute("main")