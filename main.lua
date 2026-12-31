-- LinoriaLib full pack: Library + ThemeManager + SaveManager
-- Source: https://github.com/mstudio45/LinoriaLib (MIT), pinned to a fixed commit.

local Config = {
    Title = "antiwarelol",
    Folder = "antiwarelol",
    MenuKey = "RightShift",
    Commit = "a990198f968861412ce79519018ebfa438ea801e",
}

local Repo = "https://raw.githubusercontent.com/mstudio45/LinoriaLib/" .. Config.Commit .. "/"

local function Import(Path)
    local Fetched, Source = pcall(game.HttpGet, game, Repo .. Path)
    if not Fetched then
        error(("[%s] download failed for %s: %s"):format(Config.Title, Path, tostring(Source)), 0)
    end

    local Chunk, CompileError = loadstring(Source, "=" .. Path)
    if not Chunk then
        error(("[%s] %s did not compile: %s"):format(Config.Title, Path, tostring(CompileError)), 0)
    end

    return Chunk()
end

-- Running the script again replaces the old menu instead of stacking a second one.
local Env = getgenv and getgenv() or shared
if Env.AntiwareLibrary and not Env.AntiwareLibrary.Unloaded then
    Env.AntiwareLibrary:Unload()
end

local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")

local Library = Import("Library.lua")
Env.AntiwareLibrary = Library

local Options = Library.Options
local Toggles = Library.Toggles

-- Themes and configs are stored on disk, so both addons need the executor's file functions.
local HasFileSystem = isfolder and makefolder and isfile and readfile and writefile and listfiles and delfile

local Window = Library:CreateWindow({
    Title = Config.Title,
    Center = true,
    AutoShow = true,
    Resizable = true,
    ShowCustomCursor = true,
    UnlockMouseWhileOpen = true,
    NotifySide = "Left",
    TabPadding = 8,
    MenuFadeTime = 0.2,
})

local Tabs = {
    Main = Window:AddTab("Main"),
    Settings = Window:AddTab("UI Settings"),
}

--// Main: left side \\--
local Controls = Tabs.Main:AddLeftGroupbox("Controls")

Controls:AddToggle("ExampleToggle", {
    Text = "Toggle",
    Tooltip = "Toggle with its own keybind and color",
    Default = false,
}):AddKeyPicker("ExampleToggleKey", {
    Text = "Toggle",
    Default = "V",
    Mode = "Toggle",
    SyncToggleState = true,
}):AddColorPicker("ExampleToggleColor", {
    Title = "Toggle color",
    Default = Color3.fromRGB(0, 170, 255),
    Transparency = 0,
})

Controls:AddSlider("ExampleSlider", {
    Text = "Slider",
    Default = 50,
    Min = 0,
    Max = 100,
    Rounding = 0,
    Suffix = "%",
})

Controls:AddInput("ExampleInput", {
    Text = "Textbox",
    Default = "",
    Placeholder = "Type and press Enter",
    Finished = true,
})

Controls:AddDivider()

Controls:AddButton({
    Text = "Button",
    Tooltip = "Shows a notification",
    Func = function()
        Library:Notify("Button clicked", 3)
    end,
}):AddButton({
    Text = "Double click",
    DoubleClick = true,
    Func = function()
        Library:Notify("Double click confirmed", 3)
    end,
})

Controls:AddLabel("Hold keybind"):AddKeyPicker("ExampleHoldKey", {
    Text = "Hold keybind",
    Default = "MB2",
    Mode = "Hold",
})

Controls:AddLabel("Color"):AddColorPicker("ExampleColor", {
    Title = "Color",
    Default = Color3.fromRGB(255, 255, 255),
})

--// Main: right side \\--
local Lists = Tabs.Main:AddRightGroupbox("Dropdowns")

Lists:AddDropdown("ExampleDropdown", {
    Text = "Dropdown",
    Values = { "First", "Second", "Third" },
    Default = 1,
})

Lists:AddDropdown("ExampleMultiDropdown", {
    Text = "Multi dropdown",
    Values = { "One", "Two", "Three" },
    Default = 1,
    Multi = true,
})

Lists:AddDropdown("ExamplePlayer", {
    Text = "Player",
    SpecialType = "Player",
    ExcludeLocalPlayer = true,
    Searchable = true,
    AllowNull = true,
})

Lists:AddDropdown("ExampleTeam", {
    Text = "Team",
    SpecialType = "Team",
    AllowNull = true,
})

local Pages = Tabs.Main:AddRightTabbox()
local PageOne = Pages:AddTab("Page 1")
local PageTwo = Pages:AddTab("Page 2")

PageOne:AddToggle("ExampleAdvanced", { Text = "Show advanced", Default = false })

local Advanced = PageOne:AddDependencyBox()
Advanced:AddSlider("ExampleAdvancedSlider", {
    Text = "Advanced slider",
    Default = 1,
    Min = 0,
    Max = 5,
    Rounding = 1,
})
Advanced:SetupDependencies({ { Toggles.ExampleAdvanced, true } })

PageTwo:AddLabel("Text that is too long for one line wraps inside the box.", true)

--// Logic: connect your own functions here \\--
Toggles.ExampleToggle:OnChanged(function()
    print("Toggle:", Toggles.ExampleToggle.Value)
end)

Options.ExampleSlider:OnChanged(function()
    print("Slider:", Options.ExampleSlider.Value)
end)

Options.ExampleInput:OnChanged(function()
    print("Textbox:", Options.ExampleInput.Value)
end)

Options.ExampleDropdown:OnChanged(function()
    print("Dropdown:", Options.ExampleDropdown.Value)
end)

Options.ExampleMultiDropdown:OnChanged(function()
    for Name, Selected in Options.ExampleMultiDropdown.Value do
        print("Multi dropdown:", Name, Selected)
    end
end)

Options.ExamplePlayer:OnChanged(function()
    print("Player:", Options.ExamplePlayer.Value)
end)

--// Watermark \\--
local function GetPing()
    return math.floor(Stats.Network.ServerStatsItem["Data Ping"]:GetValue())
end

local FrameCount = 0
local LastUpdate = os.clock()

local WatermarkConnection = RunService.RenderStepped:Connect(function()
    FrameCount += 1

    local Elapsed = os.clock() - LastUpdate
    if Elapsed < 1 then
        return
    end

    local Text = ("%s | %d fps"):format(Config.Title, math.round(FrameCount / Elapsed))
    local HasPing, Ping = pcall(GetPing)
    if HasPing then
        Text ..= (" | %d ms"):format(Ping)
    end

    Library:SetWatermark(Text)
    FrameCount = 0
    LastUpdate = os.clock()
end)

Library:SetWatermark(Config.Title)
Library:SetWatermarkVisibility(true)

Library:OnUnload(function()
    WatermarkConnection:Disconnect()
end)

--// UI Settings \\--
local Menu = Tabs.Settings:AddLeftGroupbox("Menu")

Menu:AddToggle("ShowWatermark", {
    Text = "Watermark",
    Default = true,
    Callback = function(Value)
        Library:SetWatermarkVisibility(Value)
    end,
})

Menu:AddToggle("ShowKeybinds", {
    Text = "Keybind list",
    Default = false,
    Callback = function(Value)
        Library.KeybindFrame.Visible = Value
    end,
})

Menu:AddToggle("ShowCustomCursor", {
    Text = "Custom cursor",
    Default = true,
    Callback = function(Value)
        Library.ShowCustomCursor = Value
    end,
})

Menu:AddLabel("Menu key"):AddKeyPicker("MenuKeybind", {
    Text = "Menu key",
    Default = Config.MenuKey,
    NoUI = true,
})
Library.ToggleKeybind = Options.MenuKeybind

Menu:AddButton({
    Text = "Unload",
    DoubleClick = true,
    Func = function()
        Library:Unload()
    end,
})

--// Themes and configs \\--
if HasFileSystem then
    local ThemeManager = Import("addons/ThemeManager.lua")
    local SaveManager = Import("addons/SaveManager.lua")

    ThemeManager:SetLibrary(Library)
    SaveManager:SetLibrary(Library)

    SaveManager:IgnoreThemeSettings()
    SaveManager:SetIgnoreIndexes({ "MenuKeybind" })

    ThemeManager:SetFolder(Config.Folder)
    SaveManager:SetFolder(Config.Folder .. "/" .. tostring(game.PlaceId))

    SaveManager:BuildConfigSection(Tabs.Settings)
    ThemeManager:ApplyToTab(Tabs.Settings)
    SaveManager:LoadAutoloadConfig()
else
    Library:Notify("Themes and configs are off: this executor has no file functions", 6)
end

Library:Notify(("%s loaded, menu key: %s"):format(Config.Title, Options.MenuKeybind.Value), 5)
