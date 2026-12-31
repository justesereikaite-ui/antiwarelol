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

local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")

local Library = Import("Library.lua")
Env.AntiwareLibrary = Library

local Options = Library.Options
local Toggles = Library.Toggles

-- Themes and configs are stored on disk, so both addons need the executor's file functions.
local HasFileSystem = isfolder and makefolder and isfile and readfile and writefile and listfiles and delfile

local WindowWidth, WindowHeight = 550, 750
local ScreenMargin = 4

local ScreenHeight = workspace.CurrentCamera.ViewportSize.Y
local TopInset, BottomInset = GuiService:GetGuiInset()

-- Phones are short, so there the menu also uses the space next to the Roblox top bar buttons.
local WindowPosition
if Library.IsMobile then
    WindowHeight = math.clamp(ScreenHeight - ScreenMargin * 2, 200, WindowHeight)
    WindowPosition = UDim2.new(0.5, -WindowWidth / 2, 0, (ScreenHeight - WindowHeight) / 2 - TopInset.Y)
else
    WindowHeight = math.clamp(ScreenHeight - TopInset.Y - BottomInset.Y - ScreenMargin * 2, 300, WindowHeight)
end

local Window = Library:CreateWindow({
    Title = Config.Title,
    Size = UDim2.fromOffset(WindowWidth, WindowHeight),
    Position = WindowPosition,
    Center = WindowPosition == nil,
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
    Settings = Window:AddTab("Settings"),
}

--// Settings tab \\--
local Menu = Tabs.Settings:AddLeftGroupbox("Menu")

Menu:AddToggle("ShowWatermark", {
    Text = "Watermark",
    Tooltip = "On phones it shows while the menu is closed",
    Default = true,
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

--// Watermark \\--
local function GetPing()
    return math.floor(Stats.Network.ServerStatsItem["Data Ping"]:GetValue())
end

local FrameCount = 0
local LastUpdate = os.clock()

local function UpdateWatermarkText()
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
end

-- SetWatermark always shows the watermark, so the real visibility is set after it.
-- On phones the menu fills the screen height and the watermark would cover its title.
local WatermarkConnection = RunService.RenderStepped:Connect(function()
    UpdateWatermarkText()
    Library:SetWatermarkVisibility(Toggles.ShowWatermark.Value and not (Library.IsMobile and Library.Toggled))
end)

Library:SetWatermark(Config.Title)

Library:OnUnload(function()
    WatermarkConnection:Disconnect()
end)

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

--// Mobile layout \\--
local function KeepOnScreen(Frame)
    local Screen = Library.ScreenGui.AbsoluteSize
    local X = math.clamp(Frame.Position.X.Offset, 0, math.max(Screen.X - Frame.Size.X.Offset - 4, 0))
    local Y = math.clamp(Frame.Position.Y.Offset, 0, math.max(Screen.Y - Frame.Size.Y.Offset - 4, 0))
    local Position = UDim2.fromOffset(X, Y)
    if Frame.Position ~= Position then
        Frame.Position = Position
    end
end

if Library.IsMobile then
    for _, Frame in Library.ScreenGui:GetChildren() do
        if Frame.Name == "Color" then
            Frame:GetPropertyChangedSignal("Position"):Connect(function()
                KeepOnScreen(Frame)
            end)
            KeepOnScreen(Frame)
        end
    end

    -- Linoria places "Lock UI" by screen height, which puts it on top of "Toggle UI" on phones.
    for _, Button in Library.ScreenGui:GetDescendants() do
        if Button:IsA("TextButton") and Button.Text == "Lock UI" then
            local Outer = Button.Parent.Parent.Parent
            Outer.Position = UDim2.new(0.008, 0, 0.018, 36)
        end
    end
end

local OpenHint = Library.IsMobile and "tap Toggle UI to open or close" or ("menu key: " .. Options.MenuKeybind.Value)
Library:Notify(("%s loaded, %s"):format(Config.Title, OpenHint), 5)
