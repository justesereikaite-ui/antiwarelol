-- Always runs the newest version of main.lua.
-- GitHub keeps files by branch name in a cache for five minutes, so the newest commit is looked up first
-- and the file is loaded from that exact commit.

local Repository = "justesereikaite-ui/antiwarelol"
-- The development branch comes first, "main" takes over once that branch is merged and deleted.
local Branches = { "chatclaude/adoring-noether-kbeoou", "main" }

local HttpService = game:GetService("HttpService")

local function Get(Url)
    local Worked, Body = pcall(game.HttpGet, game, Url .. "?t=" .. os.time())
    return Worked and type(Body) == "string" and Body or nil
end

local function GetNewestCommit(Branch)
    local Body = Get(("https://api.github.com/repos/%s/git/ref/heads/%s"):format(Repository, Branch))
    local Decoded, Reference = pcall(HttpService.JSONDecode, HttpService, Body or "")
    local Commit = Decoded and type(Reference) == "table" and type(Reference.object) == "table" and Reference.object.sha
    return type(Commit) == "string" and #Commit == 40 and Commit or nil
end

local function GetScript(Version)
    local Source = Get(("https://raw.githubusercontent.com/%s/%s/main.lua"):format(Repository, Version))
    -- An error page is not a script, and compiling it would only give a confusing message.
    return Source and Source:find("LinoriaLib", 1, true) and Source or nil
end

local Source, Version
for _, Branch in Branches do
    Version = GetNewestCommit(Branch)
    Source = Version and GetScript(Version)
    if not Source then
        Version = nil
        Source = GetScript(Branch)
    end
    if Source then
        break
    end
end
if not Source then
    error("[antiwarelol] the script could not be downloaded, check your connection and try again", 0)
end

local Chunk, Problem = loadstring(Source, "=main.lua")
if not Chunk then
    error("[antiwarelol] main.lua did not compile: " .. tostring(Problem), 0)
end

local Env = getgenv and getgenv() or shared
Env.AntiwareVersion = Version and Version:sub(1, 7) or "unknown"
Chunk()
