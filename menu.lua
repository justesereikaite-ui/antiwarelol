local url = 'https://raw.githubusercontent.com/justesereikaite-ui/antiwarelol/chatclaude/wonderful-noether-whzdvq/dist/LinoriaBundle.lua'
local Library, ThemeManager, SaveManager = loadstring(game:HttpGet(url))()

-- 1 is the library's normal 550x600 size; 1 / 1.5 is 1.5 times smaller.
local SCALE = 1 / 1.5

-- Not Center = true: the library's drag code would make a scaled, center-anchored window jump.
local Window = Library:CreateWindow({
    Title = 'Menu',
    AutoShow = true,
    Position = UDim2.new(0.5, -math.floor(550 * SCALE / 2), 0.5, -math.floor(600 * SCALE / 2)),
    Size = UDim2.fromOffset(550, 600),
})
Library:Create('UIScale', { Scale = SCALE, Parent = Window.Holder })

local Holder = Window.Holder
local LockedPosition

Library:GiveSignal(Holder:GetPropertyChangedSignal('Position'):Connect(function()
    if LockedPosition then Holder.Position = LockedPosition end
end))

local function AddScreenButton(Text, Y, OnClick)
    local Button = Library:Create('TextButton', {
        Position = UDim2.new(0, 10, 0, Y),
        Size = UDim2.fromOffset(80, 22),
        BackgroundColor3 = Library.MainColor,
        BorderColor3 = Library.AccentColor,
        TextColor3 = Library.FontColor,
        Font = Library.Font,
        TextSize = 13,
        Text = Text,
        ZIndex = 200,
        Parent = Library.ScreenGui,
    })
    Library:AddToRegistry(Button, { BackgroundColor3 = 'MainColor', BorderColor3 = 'AccentColor', TextColor3 = 'FontColor' })
    Library:GiveSignal(Button.MouseButton1Click:Connect(OnClick))
    return Button
end

AddScreenButton('Toggle UI', 60, function()
    task.spawn(Library.Toggle)
end)

local LockButton
LockButton = AddScreenButton('Lock UI', 90, function()
    LockedPosition = not LockedPosition and Holder.Position or nil
    LockButton.Text = LockedPosition and 'Unlock UI' or 'Lock UI'
end)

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
