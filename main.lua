-- LinoriaLib full pack: Library + ThemeManager + SaveManager
-- Source: https://github.com/mstudio45/LinoriaLib (MIT), pinned to a fixed commit.

local Config = {
    Title = "antiwarelol",
    Folder = "antiwarelol",
    MenuKey = "RightShift",
    Commit = "a990198f968861412ce79519018ebfa438ea801e",
}

-- Baked by tools/bake_hands.py. Each arm is 1 unit long with the knuckles at Y = -0.5 and the thumb toward -Z.
local HandAssets = {
    Url = "https://raw.githubusercontent.com/justesereikaite-ui/antiwarelol/6273c6c1c705746ffda72c025e1528002a37e673/assets/hands/",
    Folder = Config.Folder .. "/hands",
    Texture = "jett_hands.png",
    Sizes = {
        ["jett_hands.png"] = 899199,
        ["jett_left_grip.mesh"] = 312453,
        ["jett_left_relaxed.mesh"] = 312453,
        ["jett_right_grip.mesh"] = 312453,
        ["jett_right_relaxed.mesh"] = 312453,
    },
}

-- Not measured on a RIVALS build: the arms are found by part name near the camera while the game runs.
-- "Copy arm info" on the Visuals tab dumps the real structure if these names do not match.
local ArmSearch = {
    Names = { leftarm = "Left", rightarm = "Right" },
    MaxDistance = 12,
    Interval = 0.2,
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

local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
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
    Visuals = Window:AddTab("Visuals"),
    Settings = Window:AddTab("Settings"),
}

--// Visuals tab \\--
local HandsBox = Tabs.Visuals:AddLeftGroupbox("Valorant hands")

HandsBox:AddToggle("HandsEnabled", {
    Text = "Enabled",
    Tooltip = "Replaces the first-person arms, only you can see it",
    Default = false,
})

HandsBox:AddDropdown("HandsPose", {
    Text = "Pose",
    Values = { "Grip", "Relaxed" },
    Default = 1,
})

HandsBox:AddSlider("HandsScale", {
    Text = "Size",
    Default = 100,
    Min = 25,
    Max = 400,
    Rounding = 0,
    Suffix = "%",
})

HandsBox:AddSlider("HandsReach", {
    Text = "Forward offset",
    Default = 0,
    Min = -2,
    Max = 2,
    Rounding = 2,
    Suffix = " studs",
})

HandsBox:AddSlider("HandsRoll", {
    Text = "Roll",
    Tooltip = "Turns both hands around the arm, mirrored",
    Default = 0,
    Min = -180,
    Max = 180,
    Rounding = 0,
    Suffix = " deg",
})

HandsBox:AddToggle("HandsFlip", {
    Text = "Flip direction",
    Tooltip = "Use this if the hands point at you",
    Default = false,
})

local ArmBox = Tabs.Visuals:AddRightGroupbox("Arm finder")
local ArmStatus = ArmBox:AddLabel("Off", true)

--// Arm finder \\--
local ArmParts = {}
local ArmConnections = {}

local function WatchPart(Instance)
    if Instance:IsA("BasePart") then
        local Key = Instance.Name:lower():gsub("%A", "")
        ArmParts[Instance] = ArmSearch.Names[Key]
    end
end

local function StartArmFinder()
    ArmConnections = {
        workspace.DescendantAdded:Connect(WatchPart),
        workspace.DescendantRemoving:Connect(function(Instance)
            ArmParts[Instance] = nil
        end),
    }
    for _, Instance in workspace:GetDescendants() do
        WatchPart(Instance)
    end
end

local function StopArmFinder()
    for _, Connection in ArmConnections do
        Connection:Disconnect()
    end
    table.clear(ArmConnections)
    table.clear(ArmParts)
end

local function GetModel(Part)
    return Part:FindFirstAncestorOfClass("Model") or Part.Parent
end

local function FindArms(CameraPosition)
    local Best, BestDistance = nil, ArmSearch.MaxDistance
    local Groups = {}

    for Part, Side in ArmParts do
        local Model = GetModel(Part)
        local Distance = (Part.Position - CameraPosition).Magnitude
        if not Model or Players:GetPlayerFromCharacter(Model) or not (Distance <= ArmSearch.MaxDistance) then
            continue
        end

        local Group = Groups[Model] or {}
        Groups[Model] = Group
        Group[Side] = Part
        if Distance <= BestDistance then
            Best, BestDistance = Group, Distance
        end
    end

    return Best or {}
end

local function DescribeNearbyParts()
    local CameraFrame = workspace.CurrentCamera.CFrame
    local Nearby, Models = {}, {}

    for _, Part in workspace:GetDescendants() do
        local Distance = Part:IsA("BasePart") and (Part.Position - CameraFrame.Position).Magnitude
        if Distance and Distance <= ArmSearch.MaxDistance and not Players:GetPlayerFromCharacter(GetModel(Part)) then
            table.insert(Nearby, { Part = Part, Distance = Distance })
        end
    end
    table.sort(Nearby, function(A, B)
        return A.Distance < B.Distance
    end)

    local Lines = { ("PlaceId %s, PlaceVersion %s"):format(tostring(game.PlaceId), tostring(game.PlaceVersion)) }
    for Index = 1, math.min(#Nearby, 150) do
        local Part = Nearby[Index].Part
        local Offset = CameraFrame:PointToObjectSpace(Part.Position)
        table.insert(Lines, ("%s | %s | size %s | from camera %s | transparency %.2f"):format(
            Part:GetFullName(), Part.ClassName, tostring(Part.Size), tostring(Offset), Part.Transparency))

        local Model = GetModel(Part)
        if Model ~= workspace and not table.find(Models, Model) and #Models < 5 then
            table.insert(Models, Model)
        end
    end

    for _, Model in Models do
        table.insert(Lines, "Rig of " .. Model:GetFullName())
        for _, Joint in Model:GetDescendants() do
            if #Lines >= 500 then
                break
            elseif Joint:IsA("Motor6D") or Joint:IsA("Weld") then
                table.insert(Lines, ("  %s %s: %s to %s"):format(
                    Joint.ClassName, Joint.Name, tostring(Joint.Part0), tostring(Joint.Part1)))
            elseif Joint:IsA("Bone") or Joint:IsA("SpecialMesh") or Joint:IsA("Animator") then
                table.insert(Lines, ("  %s %s in %s"):format(Joint.ClassName, Joint.Name, Joint.Parent.Name))
            end
        end
    end

    return table.concat(Lines, "\n")
end

ArmBox:AddButton({
    Text = "Copy arm info",
    Tooltip = "Use it in first person with a weapon out",
    Func = function()
        local Report = DescribeNearbyParts()
        local Saved = {}
        if setclipboard then
            setclipboard(Report)
            table.insert(Saved, "clipboard")
        end
        if HasFileSystem then
            writefile(Config.Folder .. "/arm_info.txt", Report)
            table.insert(Saved, Config.Folder .. "/arm_info.txt")
        end
        Library:Notify(#Saved > 0 and "Arm info saved to " .. table.concat(Saved, " and ") or "This executor cannot copy or save text", 5)
    end,
})

--// Valorant hands \\--
local HandIds
local HandParts = {}
local HiddenArms = {}
local HandEnds = setmetatable({}, { __mode = "k" })
local CurrentArms = {}
local LastArmSearch = 0

local function DownloadHandFile(Name)
    local Path = HandAssets.Folder .. "/" .. Name
    local Size = HandAssets.Sizes[Name]

    if not isfile(Path) or #readfile(Path) ~= Size then
        local Source = game:HttpGet(HandAssets.Url .. Name)
        if #Source ~= Size then
            error(("%s downloaded as %d bytes instead of %d"):format(Name, #Source, Size), 0)
        end
        writefile(Path, Source)
    end

    return getcustomasset(Path)
end

local function LoadHandAssets()
    if not HasFileSystem or not getcustomasset then
        error("this executor has no file functions or getcustomasset", 0)
    end

    for _, Folder in { Config.Folder, HandAssets.Folder } do
        if not isfolder(Folder) then
            makefolder(Folder)
        end
    end

    local Ids, Meshes = {}, {}
    for Name in HandAssets.Sizes do
        Ids[Name] = DownloadHandFile(Name)
    end
    for Name, Id in Ids do
        if Name ~= HandAssets.Texture then
            local Mesh = Instance.new("SpecialMesh")
            Mesh.MeshType = Enum.MeshType.FileMesh
            Mesh.MeshId = Id
            Mesh.TextureId = Ids[HandAssets.Texture]
            table.insert(Meshes, Mesh)
        end
    end

    local Failed
    ContentProvider:PreloadAsync(Meshes, function(ContentId, Status)
        if Status == Enum.AssetFetchStatus.Failure then
            Failed = ContentId
        end
    end)
    if Failed then
        error("Roblox could not load " .. tostring(Failed), 0)
    end

    return Ids
end

local function CreateHand(Side)
    local Part = Instance.new("Part")
    Part.Name = "ValorantHand" .. Side
    Part.Anchored = true
    Part.CanCollide = false
    Part.CanQuery = false
    Part.CanTouch = false
    Part.CastShadow = false

    local Mesh = Instance.new("SpecialMesh")
    Mesh.MeshType = Enum.MeshType.FileMesh
    Mesh.TextureId = HandIds[HandAssets.Texture]
    Mesh.Parent = Part

    HandParts[Side] = { Part = Part, Mesh = Mesh }
    return HandParts[Side]
end

local function HideArm(Arm)
    if not HiddenArms[Arm] then
        local Hidden = { [Arm] = Arm.LocalTransparencyModifier }
        for _, Child in Arm:GetChildren() do
            if Child:IsA("Decal") then
                Hidden[Child] = Child.LocalTransparencyModifier
            end
        end
        HiddenArms[Arm] = Hidden
    end

    for Instance in HiddenArms[Arm] do
        Instance.LocalTransparencyModifier = 1
    end
end

local function ShowArm(Arm)
    for Instance, Original in HiddenArms[Arm] do
        Instance.LocalTransparencyModifier = Original
    end
    HiddenArms[Arm] = nil
end

local function GetArmAxis(Arm)
    local Size, Frame = Arm.Size, Arm.CFrame
    if Size.Y >= Size.X and Size.Y >= Size.Z then
        return Frame.YVector, Frame.ZVector, Size.Y
    elseif Size.Z >= Size.X then
        return Frame.ZVector, -Frame.YVector, Size.Z
    end
    return Frame.XVector, -Frame.YVector, Size.X
end

-- The hand is the end that points away from the camera. While the arm is sideways, for example during
-- an equip animation, that is unclear, so Roblox's usual negative end is used until it can be measured.
local function GetHandEnd(Arm, Axis, LookVector)
    if not HandEnds[Arm] then
        local Facing = Axis:Dot(LookVector)
        if math.abs(Facing) < 0.5 then
            return -1
        end
        HandEnds[Arm] = math.sign(Facing)
    end
    return HandEnds[Arm]
end

local function GetHandFrame(Arm, Side, LookVector)
    local Axis, Back, Length = GetArmAxis(Arm)
    local Direction = Axis * GetHandEnd(Arm, Axis, LookVector)
    if Toggles.HandsFlip.Value then
        Direction = -Direction
    end

    local Scale = Length * Options.HandsScale.Value / 100
    local Center = Arm.Position + Direction * ((Length - Scale) / 2 + Options.HandsReach.Value)
    local Up = -Direction
    local Roll = math.rad(Options.HandsRoll.Value) * (Side == "Left" and -1 or 1)

    return CFrame.fromMatrix(Center, Up:Cross(Back), Up, Back) * CFrame.Angles(0, Roll, 0), Scale
end

local function UpdateHand(Side, Arm, Camera)
    local Hand = HandParts[Side] or CreateHand(Side)
    local MeshName = ("jett_%s_%s.mesh"):format(Side:lower(), Options.HandsPose.Value:lower())
    local Frame, Scale = GetHandFrame(Arm, Side, Camera.CFrame.LookVector)

    Hand.Mesh.MeshId = HandIds[MeshName]
    Hand.Mesh.Scale = Vector3.new(Scale, Scale, Scale)
    Hand.Part.Size = Vector3.new(Scale / 4, Scale, Scale / 4)
    Hand.Part.CFrame = Frame
    Hand.Part.Transparency = Arm.Transparency
    Hand.Part.Parent = Camera
    HideArm(Arm)
end

local function UpdateHands()
    local Camera = workspace.CurrentCamera
    if os.clock() - LastArmSearch >= ArmSearch.Interval then
        LastArmSearch = os.clock()
        CurrentArms = FindArms(Camera.CFrame.Position)
        ArmStatus:SetText(("Left arm: %s\nRight arm: %s"):format(
            CurrentArms.Left and "found" or "not found", CurrentArms.Right and "found" or "not found"))
    end

    for Arm in HiddenArms do
        if Arm ~= CurrentArms.Left and Arm ~= CurrentArms.Right then
            ShowArm(Arm)
        end
    end

    for _, Side in { "Left", "Right" } do
        local Arm = CurrentArms[Side]
        if Arm and Arm:IsDescendantOf(workspace) then
            UpdateHand(Side, Arm, Camera)
        elseif HandParts[Side] then
            HandParts[Side].Part.Parent = nil
        end
    end
end

local HandsBinding = Config.Title .. "Hands"
local HandsRunning = false

local function StopHands()
    if not HandsRunning then
        return
    end

    HandsRunning = false
    RunService:UnbindFromRenderStep(HandsBinding)
    StopArmFinder()
    for Arm in HiddenArms do
        ShowArm(Arm)
    end
    for _, Hand in HandParts do
        Hand.Part:Destroy()
    end
    table.clear(HandParts)
    CurrentArms = {}
    ArmStatus:SetText("Off")
end

local HandsLoading = false

local function StartHands()
    if HandsRunning or HandsLoading then
        return
    end

    if not HandIds then
        HandsLoading = true
        ArmStatus:SetText("Loading hands...")
        local Loaded, Result = pcall(LoadHandAssets)
        HandsLoading = false

        if Library.Unloaded then
            return
        elseif not Loaded then
            ArmStatus:SetText("Hands failed to load")
            Library:Notify("Valorant hands: " .. tostring(Result), 8)
            Toggles.HandsEnabled:SetValue(false)
            return
        end
        HandIds = Result
    end

    if not Toggles.HandsEnabled.Value then
        ArmStatus:SetText("Off")
        return
    end

    HandsRunning = true
    StartArmFinder()
    -- After every other render step, so the hands copy the finished pose of this frame.
    RunService:BindToRenderStep(HandsBinding, Enum.RenderPriority.Last.Value + 1, UpdateHands)
end

Toggles.HandsEnabled:OnChanged(function()
    if Toggles.HandsEnabled.Value then
        task.spawn(StartHands)
    else
        StopHands()
    end
end)

Library:OnUnload(StopHands)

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
