local url = 'https://raw.githubusercontent.com/justesereikaite-ui/antiwarelol/chatclaude/wonderful-noether-whzdvq/dist/LinoriaBundle.lua'
local Library, ThemeManager, SaveManager = loadstring(game:HttpGet(url))()

local Window = Library:CreateWindow({ Title = 'Menu', Center = true, AutoShow = true })

local Tabs = {
    Main = Window:AddTab('Main'),
    HvH = Window:AddTab('HvH'),
    Visuals = Window:AddTab('Visuals'),
    Settings = Window:AddTab('Settings'),
}

local MenuGroup = Tabs.Settings:AddLeftGroupbox('Menu')
MenuGroup:AddButton('Unload', function() Library:Unload() end)
MenuGroup:AddLabel('Menu bind'):AddKeyPicker('MenuKeybind', { Default = 'End', NoUI = true, Text = 'Menu keybind' })
Library.ToggleKeybind = Options.MenuKeybind

ThemeManager:SetLibrary(Library)
SaveManager:SetLibrary(Library)
SaveManager:IgnoreThemeSettings()
SaveManager:SetIgnoreIndexes({ 'MenuKeybind' })
ThemeManager:SetFolder('Menu')
SaveManager:SetFolder('Menu/configs')
SaveManager:BuildConfigSection(Tabs.Settings)
ThemeManager:ApplyToTab(Tabs.Settings)
SaveManager:LoadAutoloadConfig()
