local repo = 'https://raw.githubusercontent.com/justesereikaite-ui/antiwarelol/chatclaude/nice-faraday-s6oq4y/'

local Library = loadstring(game:HttpGet(repo .. 'Library.lua'))()
local ThemeManager = loadstring(game:HttpGet(repo .. 'addons/ThemeManager.lua'))()
local SaveManager = loadstring(game:HttpGet(repo .. 'addons/SaveManager.lua'))()
local SilentAim = loadstring(game:HttpGet(repo .. 'Rivals.lua'))()

local Window = Library:CreateWindow({
    Title = 'Menu',
    Center = true,
    AutoShow = true,
    TabPadding = 8,
    MenuFadeTime = 0.2,
})

local Tabs = {
    Main = Window:AddTab('Main'),
    HvH = Window:AddTab('HvH'),
    Visuals = Window:AddTab('Visuals'),
    Settings = Window:AddTab('Settings'),
}

local AimGroup = Tabs.Main:AddLeftGroupbox('Silent aim')
AimGroup:AddToggle('SilentAim', { Text = 'Enabled', Default = false })
AimGroup:AddDropdown('SilentAimPart', { Text = 'Hit part', Values = { 'Head', 'Body', 'Closest' }, Default = 1 })
AimGroup:AddToggle('SilentAimVisible', { Text = 'Visible only', Default = true })
local StatusLabel = AimGroup:AddLabel('Status: Loading', true)

local FovGroup = Tabs.Main:AddRightGroupbox('FOV circle')
FovGroup:AddSlider('FovRadius', { Text = 'Radius', Default = 120, Min = 10, Max = 1000, Rounding = 0 })
FovGroup:AddToggle('FovShow', { Text = 'Show circle', Default = true })
    :AddColorPicker('FovColor', { Title = 'Circle color', Default = SilentAim.CircleColor, Transparency = 0 })
FovGroup:AddSlider('FovThickness', { Text = 'Thickness', Default = 1, Min = 1, Max = 5, Rounding = 0 })
FovGroup:AddToggle('FovFill', { Text = 'Fill', Default = false })
    :AddColorPicker('FovFillColor', { Title = 'Fill color', Default = SilentAim.FillColor, Transparency = 0.8 })

Toggles.SilentAim:OnChanged(function() SilentAim.Enabled = Toggles.SilentAim.Value end)
Options.SilentAimPart:OnChanged(function() SilentAim.HitPart = Options.SilentAimPart.Value end)
Toggles.SilentAimVisible:OnChanged(function() SilentAim.VisibleOnly = Toggles.SilentAimVisible.Value end)
Options.FovRadius:OnChanged(function() SilentAim.Radius = Options.FovRadius.Value end)
Toggles.FovShow:OnChanged(function() SilentAim.ShowCircle = Toggles.FovShow.Value end)
Options.FovThickness:OnChanged(function() SilentAim.CircleThickness = Options.FovThickness.Value end)
Toggles.FovFill:OnChanged(function() SilentAim.Fill = Toggles.FovFill.Value end)
Options.FovColor:OnChanged(function()
    SilentAim.CircleColor = Options.FovColor.Value
    SilentAim.CircleTransparency = Options.FovColor.Transparency
end)
Options.FovFillColor:OnChanged(function()
    SilentAim.FillColor = Options.FovFillColor.Value
    SilentAim.FillTransparency = Options.FovFillColor.Transparency
end)

SilentAim:Init(Library)
Library:OnUnload(function() SilentAim:Unload() end)

task.spawn(function()
    local Shown
    while SilentAim.Connection do
        local Status = SilentAim:GetStatus()
        if Status ~= Shown then
            Shown = Status
            StatusLabel:SetText('Status: ' .. Status)
        end
        task.wait(0.25)
    end
end)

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
