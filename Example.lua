local repo = 'https://raw.githubusercontent.com/justesereikaite-ui/antiwarelol/chatclaude/nice-faraday-s6oq4y/'

local Library = loadstring(game:HttpGet(repo .. 'Library.lua'))()
local ThemeManager = loadstring(game:HttpGet(repo .. 'addons/ThemeManager.lua'))()
local SaveManager = loadstring(game:HttpGet(repo .. 'addons/SaveManager.lua'))()

local Window = Library:CreateWindow({
    Title = 'Menu',
    Center = true,
    AutoShow = true,
    TabPadding = 8,
    MenuFadeTime = 0.2,
})

local Tabs = {
    Main = Window:AddTab('Main'),
    Settings = Window:AddTab('Settings'),
}

local MenuGroup = Tabs.Settings:AddRightGroupbox('Menu')
MenuGroup:AddButton('Unload', function() Library:Unload() end)
MenuGroup:AddLabel('Menu bind'):AddKeyPicker('MenuKeybind', { Default = 'End', NoUI = true, Text = 'Menu keybind' })
Library.ToggleKeybind = Options.MenuKeybind

Library:SetWatermark('Menu')
Library:SetWatermarkVisibility(false)

MenuGroup:AddToggle('ShowWatermark', { Text = 'Watermark', Default = false })
Toggles.ShowWatermark:OnChanged(function()
    Library:SetWatermarkVisibility(Toggles.ShowWatermark.Value)
end)

MenuGroup:AddToggle('ShowKeybinds', { Text = 'Keybind list', Default = false })
Toggles.ShowKeybinds:OnChanged(function()
    Library.KeybindFrame.Visible = Toggles.ShowKeybinds.Value
end)

ThemeManager:SetLibrary(Library)
SaveManager:SetLibrary(Library)

-- Themes are saved by ThemeManager, so configs leave them alone.
SaveManager:IgnoreThemeSettings()
SaveManager:SetIgnoreIndexes({ 'MenuKeybind' })

ThemeManager:SetFolder('MyScriptHub')
SaveManager:SetFolder('MyScriptHub/specific-game')

SaveManager:BuildConfigSection(Tabs.Settings)
ThemeManager:ApplyToTab(Tabs.Settings)

SaveManager:LoadAutoloadConfig()
