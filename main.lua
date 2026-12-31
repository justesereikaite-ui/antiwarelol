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

local CoreGui = game:GetService("CoreGui")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")

local LocalPlayer = Players.LocalPlayer

local Library = Import("Library.lua")
Env.AntiwareLibrary = Library

local Options = Library.Options
local Toggles = Library.Toggles

-- Themes and configs are stored on disk, so both addons need the executor's file functions.
local HasFileSystem = isfolder and makefolder and isfile and readfile and writefile and listfiles and delfile

-- Linoria's own mobile height ignores the Roblox top bar and runs off the bottom of the screen.
local WindowSize
if Library.IsMobile then
    local TopInset, BottomInset = GuiService:GetGuiInset()
    local FreeHeight = workspace.CurrentCamera.ViewportSize.Y - TopInset.Y - BottomInset.Y
    WindowSize = UDim2.fromOffset(550, math.clamp(FreeHeight - 10, 200, 600))
end

local Window = Library:CreateWindow({
    Title = Config.Title,
    Size = WindowSize,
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
    HvH = Window:AddTab("HvH"),
    Visuals = Window:AddTab("Visuals"),
    Settings = Window:AddTab("Settings"),
}

--// HvH tab \\--
local Ragebot = Tabs.HvH:AddLeftGroupbox("Ragebot")

Ragebot:AddToggle("AimEnabled", {
    Text = "Enabled",
    Tooltip = "Turns the camera to the best target while on",
    Default = false,
}):AddKeyPicker("AimKey", {
    Text = "Ragebot",
    Default = "None",
    Mode = "Toggle",
    SyncToggleState = true,
})

Ragebot:AddDropdown("AimPart", {
    Text = "Hitbox",
    Values = { "Head", "Torso" },
    Default = 1,
})

Ragebot:AddDropdown("AimPriority", {
    Text = "Target priority",
    Values = { "Crosshair", "Distance", "Lowest health" },
    Default = 1,
})

Ragebot:AddSlider("AimFov", {
    Text = "FOV",
    Tooltip = "Angle from the crosshair, 180 covers every direction",
    Default = 180,
    Min = 1,
    Max = 180,
    Rounding = 0,
    Suffix = " deg",
})

Ragebot:AddSlider("AimSmoothing", {
    Text = "Smoothing",
    Tooltip = "0 snaps to the target instantly",
    Default = 0,
    Min = 0,
    Max = 500,
    Rounding = 0,
    Suffix = " ms",
})

Ragebot:AddSlider("AimPrediction", {
    Text = "Prediction",
    Tooltip = "Leads moving targets by this much time, tune it per weapon",
    Default = 0,
    Min = 0,
    Max = 500,
    Rounding = 0,
    Suffix = " ms",
})

Ragebot:AddSlider("AimRange", {
    Text = "Max distance",
    Default = 1000,
    Min = 50,
    Max = 5000,
    Rounding = 0,
    Suffix = " studs",
})

local AimFilters = Tabs.HvH:AddLeftGroupbox("Target filters")

AimFilters:AddToggle("AimTeamCheck", { Text = "Skip teammates", Default = true })
AimFilters:AddToggle("AimVisibleCheck", { Text = "Visible only", Default = true })
AimFilters:AddToggle("AimShieldCheck", { Text = "Skip force fields", Default = true })

AimFilters:AddToggle("AimShowFov", { Text = "Show FOV circle", Default = false }):AddColorPicker("AimFovColor", {
    Title = "FOV circle",
    Default = Color3.fromRGB(255, 255, 255),
})

local AntiAim = Tabs.HvH:AddRightGroupbox("Anti-aim")

AntiAim:AddToggle("AntiAimEnabled", {
    Text = "Enabled",
    Default = false,
}):AddKeyPicker("AntiAimKey", {
    Text = "Anti-aim",
    Default = "None",
    Mode = "Toggle",
    SyncToggleState = true,
})

AntiAim:AddDropdown("AntiAimMode", {
    Text = "Yaw",
    Values = { "Backward", "Jitter", "Spin" },
    Default = 1,
})

AntiAim:AddToggle("AntiAimAtTarget", {
    Text = "At targets",
    Tooltip = "Measures yaw from the nearest enemy instead of the camera",
    Default = false,
})

AntiAim:AddSlider("AntiAimOffset", {
    Text = "Yaw offset",
    Default = 0,
    Min = -180,
    Max = 180,
    Rounding = 0,
    Suffix = " deg",
})

local JitterBox = AntiAim:AddDependencyBox()
JitterBox:AddSlider("JitterRange", {
    Text = "Jitter range",
    Default = 60,
    Min = 0,
    Max = 180,
    Rounding = 0,
    Suffix = " deg",
})
JitterBox:AddSlider("JitterDelay", {
    Text = "Jitter delay",
    Default = 50,
    Min = 0,
    Max = 500,
    Rounding = 0,
    Suffix = " ms",
})
JitterBox:SetupDependencies({ { Options.AntiAimMode, "Jitter" } })

local SpinBox = AntiAim:AddDependencyBox()
SpinBox:AddSlider("SpinSpeed", {
    Text = "Spin speed",
    Default = 720,
    Min = 90,
    Max = 3600,
    Rounding = 0,
    Suffix = " deg/s",
})
SpinBox:SetupDependencies({ { Options.AntiAimMode, "Spin" } })

local AutoFire = Tabs.HvH:AddRightGroupbox("Auto fire")

AutoFire:AddToggle("FireEnabled", {
    Text = "Enabled",
    Tooltip = "Needs the ragebot on and the menu closed",
    Default = false,
})

AutoFire:AddSlider("FireDelay", {
    Text = "Shot delay",
    Default = 100,
    Min = 0,
    Max = 1000,
    Rounding = 0,
    Suffix = " ms",
})

--// Visuals tab \\--
local Esp = Tabs.Visuals:AddLeftGroupbox("Player ESP")

local function AddEspToggle(Index, Text, Default, Color)
    Esp:AddToggle(Index, { Text = Text, Default = Default }):AddColorPicker(Index .. "Color", {
        Title = Text,
        Default = Color,
    })
end

Esp:AddToggle("EspEnabled", { Text = "Enabled", Default = false }):AddKeyPicker("EspKey", {
    Text = "ESP",
    Default = "None",
    Mode = "Toggle",
    SyncToggleState = true,
})
AddEspToggle("EspBox", "Box", true, Color3.fromRGB(255, 255, 255))
AddEspToggle("EspName", "Name", true, Color3.fromRGB(255, 255, 255))
AddEspToggle("EspDistance", "Distance", true, Color3.fromRGB(200, 200, 200))
AddEspToggle("EspSkeleton", "Skeleton", false, Color3.fromRGB(255, 255, 255))
AddEspToggle("EspTracer", "Tracer", false, Color3.fromRGB(255, 255, 255))
Esp:AddToggle("EspHealth", { Text = "Health bar", Default = true })
Esp:AddDivider()
Esp:AddToggle("EspTeamCheck", {
    Text = "Skip teammates",
    Tooltip = "Also applies to chams, like the distance limit",
    Default = true,
})
Esp:AddSlider("EspRange", {
    Text = "Max distance",
    Default = 1000,
    Min = 50,
    Max = 5000,
    Rounding = 0,
    Suffix = " studs",
})

local Chams = Tabs.Visuals:AddRightGroupbox("Chams")

Chams:AddToggle("ChamsEnabled", { Text = "Enabled", Default = false })
Chams:AddLabel("Fill"):AddColorPicker("ChamsFill", {
    Title = "Chams fill",
    Default = Color3.fromRGB(0, 85, 255),
    Transparency = 0.5,
})
Chams:AddLabel("Outline"):AddColorPicker("ChamsOutline", {
    Title = "Chams outline",
    Default = Color3.fromRGB(255, 255, 255),
    Transparency = 0,
})
Chams:AddToggle("ChamsWalls", { Text = "Through walls", Default = true })

local View = Tabs.Visuals:AddRightGroupbox("Camera")

View:AddToggle("ViewFovEnabled", { Text = "Custom field of view", Default = false })
View:AddSlider("ViewFov", {
    Text = "Field of view",
    Default = 90,
    Min = 30,
    Max = 120,
    Rounding = 0,
    Suffix = " deg",
})

--// Targets \\--
-- World space is Y up, positions are in studs, angles are in degrees unless a name says otherwise.
local function GetBody(Player)
    local Character = Player.Character
    if not Character then
        return nil
    end

    local Humanoid = Character:FindFirstChildOfClass("Humanoid")
    local Root = Character:FindFirstChild("HumanoidRootPart")
    local Head = Character:FindFirstChild("Head")
    if not (Humanoid and Root and Head) or Humanoid.Health <= 0 then
        return nil
    end

    return { Character = Character, Humanoid = Humanoid, Root = Root, Head = Head }
end

local function IsTeammate(Player)
    return Player.Team ~= nil and Player.Team == LocalPlayer.Team
end

local function AngleBetween(DirectionA, DirectionB)
    return math.deg(math.acos(math.clamp(DirectionA.Unit:Dot(DirectionB.Unit), -1, 1)))
end

local function IsVisible(Origin, Point, Character)
    local Params = RaycastParams.new()
    Params.FilterType = Enum.RaycastFilterType.Exclude
    Params.FilterDescendantsInstances = { LocalPlayer.Character, workspace.CurrentCamera }

    local Hit = workspace:Raycast(Origin, Point - Origin, Params)
    return Hit == nil or Hit.Instance:IsDescendantOf(Character)
end

local function GetAimPoint(Body)
    local Part = Body.Head
    if Options.AimPart.Value == "Torso" then
        Part = Body.Character:FindFirstChild("UpperTorso") or Body.Character:FindFirstChild("Torso") or Body.Root
    end

    return Part.Position + Body.Root.AssemblyLinearVelocity * (Options.AimPrediction.Value / 1000)
end

local function FindAimPoint(CameraFrame)
    local Origin = CameraFrame.Position
    local BestPoint, BestScore = nil, math.huge

    for _, Player in Players:GetPlayers() do
        if Player == LocalPlayer or (Toggles.AimTeamCheck.Value and IsTeammate(Player)) then
            continue
        end

        local Body = GetBody(Player)
        if not Body or (Toggles.AimShieldCheck.Value and Body.Character:FindFirstChildOfClass("ForceField")) then
            continue
        end

        local Point = GetAimPoint(Body)
        local Distance = (Point - Origin).Magnitude
        local Angle = AngleBetween(CameraFrame.LookVector, Point - Origin)
        if Distance > Options.AimRange.Value or not (Angle <= Options.AimFov.Value) then
            continue
        end

        local Score = Angle
        if Options.AimPriority.Value == "Distance" then
            Score = Distance
        elseif Options.AimPriority.Value == "Lowest health" then
            Score = Body.Humanoid.Health
        end

        if Score < BestScore and (not Toggles.AimVisibleCheck.Value or IsVisible(Origin, Point, Body.Character)) then
            BestPoint, BestScore = Point, Score
        end
    end

    return BestPoint
end

--// Ragebot \\--
local FireTolerance = 1.5
local LastShot = 0

local function Shoot()
    local Character = LocalPlayer.Character
    local Tool = Character and Character:FindFirstChildOfClass("Tool")

    if Tool then
        Tool:Activate()
        Tool:Deactivate()
    elseif not Library.IsMobile and mouse1click and (not isrbxactive or isrbxactive()) then
        mouse1click()
    end
end

local function SmoothingAlpha(DeltaTime, Milliseconds)
    if Milliseconds <= 0 then
        return 1
    end
    return 1 - math.exp(-DeltaTime / (Milliseconds / 1000))
end

local function UpdateRagebot(Camera, DeltaTime)
    if not Toggles.AimEnabled.Value or not GetBody(LocalPlayer) then
        return
    end

    local Point = FindAimPoint(Camera.CFrame)
    if not Point then
        return
    end

    local Goal = CFrame.lookAt(Camera.CFrame.Position, Point)
    Camera.CFrame = Camera.CFrame:Lerp(Goal, SmoothingAlpha(DeltaTime, Options.AimSmoothing.Value))

    if not Toggles.FireEnabled.Value or Library.Toggled then
        return
    end

    local OnTarget = AngleBetween(Camera.CFrame.LookVector, Point - Camera.CFrame.Position) <= FireTolerance
    if OnTarget and os.clock() - LastShot >= Options.FireDelay.Value / 1000 then
        LastShot = os.clock()
        Shoot()
    end
end

--// Anti-aim \\--
local SpinAngle = 0
local JitterSide = 1
local LastJitter = 0
local TurnedHumanoid, OriginalAutoRotate

local function ReleaseAntiAim()
    if TurnedHumanoid then
        TurnedHumanoid.AutoRotate = OriginalAutoRotate
        TurnedHumanoid = nil
    end
end

local function YawOf(Direction)
    return math.deg(math.atan2(-Direction.X, -Direction.Z))
end

local function NearestEnemyDirection(Origin)
    local Nearest, NearestDistance = nil, math.huge

    for _, Player in Players:GetPlayers() do
        local Body = Player ~= LocalPlayer and not IsTeammate(Player) and GetBody(Player)
        if Body then
            local Direction = Body.Root.Position - Origin
            if Direction.Magnitude < NearestDistance then
                Nearest, NearestDistance = Direction, Direction.Magnitude
            end
        end
    end

    return Nearest
end

local function UpdateAntiAim(DeltaTime)
    local Body = Toggles.AntiAimEnabled.Value and GetBody(LocalPlayer)
    if not Body or Body.Humanoid.Sit then
        ReleaseAntiAim()
        return
    end

    if TurnedHumanoid ~= Body.Humanoid then
        ReleaseAntiAim()
        TurnedHumanoid, OriginalAutoRotate = Body.Humanoid, Body.Humanoid.AutoRotate
    end
    Body.Humanoid.AutoRotate = false

    local Base = workspace.CurrentCamera.CFrame.LookVector
    if Toggles.AntiAimAtTarget.Value then
        Base = NearestEnemyDirection(Body.Root.Position) or Base
    end

    local Yaw = YawOf(Base) + 180 + Options.AntiAimOffset.Value
    if Options.AntiAimMode.Value == "Spin" then
        SpinAngle = (SpinAngle + Options.SpinSpeed.Value * DeltaTime) % 360
        Yaw += SpinAngle
    elseif Options.AntiAimMode.Value == "Jitter" then
        if os.clock() - LastJitter >= Options.JitterDelay.Value / 1000 then
            LastJitter = os.clock()
            JitterSide = -JitterSide
        end
        Yaw += JitterSide * Options.JitterRange.Value / 2
    end

    Body.Root.CFrame = CFrame.new(Body.Root.Position) * CFrame.Angles(0, math.rad(Yaw), 0)
end

--// ESP overlay \\--
-- DeviceSafeInsets gives the overlay the same origin as Camera:WorldToViewportPoint.
local Overlay = Instance.new("ScreenGui")
Overlay.Name = "Overlay"
Overlay.ResetOnSpawn = false
Overlay.DisplayOrder = 1
Overlay.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets

if not pcall(function()
    Overlay.Parent = gethui and gethui() or CoreGui
end) then
    Overlay.Parent = LocalPlayer:WaitForChild("PlayerGui")
end

-- R15 and R6 limbs together: a character only has the parts of its own rig.
local Bones = {
    { "Head", "UpperTorso" },
    { "UpperTorso", "LowerTorso" },
    { "UpperTorso", "LeftUpperArm" },
    { "LeftUpperArm", "LeftLowerArm" },
    { "LeftLowerArm", "LeftHand" },
    { "UpperTorso", "RightUpperArm" },
    { "RightUpperArm", "RightLowerArm" },
    { "RightLowerArm", "RightHand" },
    { "LowerTorso", "LeftUpperLeg" },
    { "LeftUpperLeg", "LeftLowerLeg" },
    { "LeftLowerLeg", "LeftFoot" },
    { "LowerTorso", "RightUpperLeg" },
    { "RightUpperLeg", "RightLowerLeg" },
    { "RightLowerLeg", "RightFoot" },
    { "Head", "Torso" },
    { "Torso", "Left Arm" },
    { "Torso", "Right Arm" },
    { "Torso", "Left Leg" },
    { "Torso", "Right Leg" },
}

local function NewFrame(Parent)
    local Frame = Instance.new("Frame")
    Frame.BorderSizePixel = 0
    Frame.Visible = false
    Frame.Parent = Parent
    return Frame
end

local function NewLine()
    local Line = NewFrame(Overlay)
    Line.AnchorPoint = Vector2.new(0.5, 0.5)
    return Line
end

local function NewLabel()
    local Label = Instance.new("TextLabel")
    Label.BackgroundTransparency = 1
    Label.AnchorPoint = Vector2.new(0.5, 0)
    Label.Size = UDim2.fromOffset(200, 14)
    Label.Font = Enum.Font.Code
    Label.TextSize = 13
    Label.TextStrokeTransparency = 0
    Label.Visible = false
    Label.Parent = Overlay
    return Label
end

local function DrawLine(Line, From, To, Color)
    local Delta = To - From
    Line.Position = UDim2.fromOffset((From.X + To.X) / 2, (From.Y + To.Y) / 2)
    Line.Size = UDim2.fromOffset(Delta.Magnitude, 1)
    Line.Rotation = math.deg(math.atan2(Delta.Y, Delta.X))
    Line.BackgroundColor3 = Color
    Line.Visible = true
end

local EspEntries = {}

local function CreateEntry()
    local Entry = {
        Box = NewFrame(Overlay),
        HealthBack = NewFrame(Overlay),
        Name = NewLabel(),
        Distance = NewLabel(),
        Tracer = NewLine(),
        Bones = {},
        Highlight = Instance.new("Highlight"),
    }

    Entry.Box.BackgroundTransparency = 1
    Entry.BoxStroke = Instance.new("UIStroke")
    Entry.BoxStroke.Thickness = 1
    Entry.BoxStroke.LineJoinMode = Enum.LineJoinMode.Miter
    Entry.BoxStroke.Parent = Entry.Box

    Entry.HealthBack.BackgroundColor3 = Color3.new(0, 0, 0)
    Entry.HealthFill = NewFrame(Entry.HealthBack)
    Entry.HealthFill.AnchorPoint = Vector2.new(0, 1)
    Entry.HealthFill.Position = UDim2.new(0, 1, 1, -1)
    Entry.HealthFill.Visible = true

    for Index in Bones do
        Entry.Bones[Index] = NewLine()
    end

    Entry.Highlight.Enabled = false
    Entry.Highlight.Parent = Overlay

    return Entry
end

local function HideDrawings(Entry)
    Entry.Box.Visible = false
    Entry.HealthBack.Visible = false
    Entry.Name.Visible = false
    Entry.Distance.Visible = false
    Entry.Tracer.Visible = false
    for _, Line in Entry.Bones do
        Line.Visible = false
    end
end

local function RemoveEntry(Player)
    local Entry = EspEntries[Player]
    if not Entry then
        return
    end

    EspEntries[Player] = nil
    for _, Line in Entry.Bones do
        Line:Destroy()
    end
    for _, Key in { "Box", "HealthBack", "Name", "Distance", "Tracer", "Highlight" } do
        Entry[Key]:Destroy()
    end
end

local function Project(Camera, Position)
    local Point = Camera:WorldToViewportPoint(Position)
    return Vector2.new(Point.X, Point.Y), Point.Z > 0
end

-- HipHeight is the leg length on R15 only; R6 legs are 2 studs.
local function GetFeetOffset(Body)
    local Legs = if Body.Humanoid.RigType == Enum.HumanoidRigType.R6 then 2 else Body.Humanoid.HipHeight
    return Body.Root.Size.Y / 2 + Legs
end

local function DrawSkeleton(Camera, Entry, Character)
    local Projected = {}

    local function GetJoint(Name)
        if Projected[Name] == nil then
            local Part = Character:FindFirstChild(Name)
            local Point, InFront
            if Part then
                Point, InFront = Project(Camera, Part.Position)
            end
            Projected[Name] = InFront and Point or false
        end
        return Projected[Name]
    end

    for Index, Bone in Bones do
        local From, To = GetJoint(Bone[1]), GetJoint(Bone[2])
        if From and To then
            DrawLine(Entry.Bones[Index], From, To, Options.EspSkeletonColor.Value)
        else
            Entry.Bones[Index].Visible = false
        end
    end
end

local function DrawEsp(Camera, Entry, Player, Body, Distance)
    local Top, TopInFront = Project(Camera, Body.Head.Position + Vector3.new(0, Body.Head.Size.Y / 2 + 0.3, 0))
    local Bottom, BottomInFront = Project(Camera, Body.Root.Position - Vector3.new(0, GetFeetOffset(Body), 0))
    if not (TopInFront and BottomInFront) then
        HideDrawings(Entry)
        return
    end

    local Height = math.max(math.abs(Bottom.Y - Top.Y), 4)
    local Width = Height * 0.75
    local CenterX = (Top.X + Bottom.X) / 2
    local Left, Upper = CenterX - Width / 2, math.min(Top.Y, Bottom.Y)

    Entry.Box.Visible = Toggles.EspBox.Value
    Entry.Box.Position = UDim2.fromOffset(Left, Upper)
    Entry.Box.Size = UDim2.fromOffset(Width, Height)
    Entry.BoxStroke.Color = Options.EspBoxColor.Value

    local Health = math.clamp(Body.Humanoid.Health / math.max(Body.Humanoid.MaxHealth, 1), 0, 1)
    Entry.HealthBack.Visible = Toggles.EspHealth.Value
    Entry.HealthBack.Position = UDim2.fromOffset(Left - 7, Upper - 1)
    Entry.HealthBack.Size = UDim2.fromOffset(4, Height + 2)
    Entry.HealthFill.Size = UDim2.new(1, -2, Health, -2 * Health)
    Entry.HealthFill.BackgroundColor3 = Color3.fromHSV(Health / 3, 1, 1)

    Entry.Name.Visible = Toggles.EspName.Value
    Entry.Name.Text = Player.Name
    Entry.Name.TextColor3 = Options.EspNameColor.Value
    Entry.Name.Position = UDim2.fromOffset(CenterX, Upper - 17)

    Entry.Distance.Visible = Toggles.EspDistance.Value
    Entry.Distance.Text = ("%d studs"):format(math.round(Distance))
    Entry.Distance.TextColor3 = Options.EspDistanceColor.Value
    Entry.Distance.Position = UDim2.fromOffset(CenterX, Upper + Height + 3)

    if Toggles.EspTracer.Value then
        local Viewport = Camera.ViewportSize
        DrawLine(Entry.Tracer, Vector2.new(Viewport.X / 2, Viewport.Y), Bottom, Options.EspTracerColor.Value)
    else
        Entry.Tracer.Visible = false
    end

    if Toggles.EspSkeleton.Value then
        DrawSkeleton(Camera, Entry, Body.Character)
    else
        for _, Line in Entry.Bones do
            Line.Visible = false
        end
    end
end

local function UpdateChams(Entry, Character)
    local Highlight = Entry.Highlight
    Highlight.Enabled = Toggles.ChamsEnabled.Value
    Highlight.Adornee = Character
    Highlight.FillColor = Options.ChamsFill.Value
    Highlight.FillTransparency = Options.ChamsFill.Transparency
    Highlight.OutlineColor = Options.ChamsOutline.Value
    Highlight.OutlineTransparency = Options.ChamsOutline.Transparency
    Highlight.DepthMode = if Toggles.ChamsWalls.Value
        then Enum.HighlightDepthMode.AlwaysOnTop
        else Enum.HighlightDepthMode.Occluded
end

local function UpdateVisuals(Camera)
    for _, Player in Players:GetPlayers() do
        if Player == LocalPlayer then
            continue
        end

        local Entry = EspEntries[Player]
        if not Entry then
            Entry = CreateEntry()
            EspEntries[Player] = Entry
        end

        local Body = not (Toggles.EspTeamCheck.Value and IsTeammate(Player)) and GetBody(Player)
        local Distance = Body and (Body.Root.Position - Camera.CFrame.Position).Magnitude
        if not Body or not (Distance <= Options.EspRange.Value) then
            HideDrawings(Entry)
            Entry.Highlight.Enabled = false
            continue
        end

        UpdateChams(Entry, Body.Character)
        if Toggles.EspEnabled.Value then
            DrawEsp(Camera, Entry, Player, Body, Distance)
        else
            HideDrawings(Entry)
        end
    end
end

local FovCircle = NewFrame(Overlay)
FovCircle.AnchorPoint = Vector2.new(0.5, 0.5)
FovCircle.Position = UDim2.fromScale(0.5, 0.5)
FovCircle.BackgroundTransparency = 1

local FovCorner = Instance.new("UICorner")
FovCorner.CornerRadius = UDim.new(1, 0)
FovCorner.Parent = FovCircle

local FovStroke = Instance.new("UIStroke")
FovStroke.Thickness = 1
FovStroke.Parent = FovCircle

-- A cone of 90 degrees or more has no circle on a flat screen.
local function UpdateFovCircle(Camera)
    local Fov = Options.AimFov.Value
    FovCircle.Visible = Toggles.AimShowFov.Value and Fov < 90
    if not FovCircle.Visible then
        return
    end

    local HalfHeight = Camera.ViewportSize.Y / 2
    local Radius = math.tan(math.rad(Fov)) / math.tan(math.rad(Camera.FieldOfView / 2)) * HalfHeight
    FovCircle.Size = UDim2.fromOffset(Radius * 2, Radius * 2)
    FovStroke.Color = Options.AimFovColor.Value
end

local OriginalFieldOfView

local function RestoreFieldOfView()
    if OriginalFieldOfView then
        workspace.CurrentCamera.FieldOfView = OriginalFieldOfView
        OriginalFieldOfView = nil
    end
end

local function UpdateFieldOfView(Camera)
    if not Toggles.ViewFovEnabled.Value then
        RestoreFieldOfView()
        return
    end

    OriginalFieldOfView = OriginalFieldOfView or Camera.FieldOfView
    Camera.FieldOfView = Options.ViewFov.Value
end

--// Loops \\--
-- Runs right after the game's camera script, so the aim and the ESP use the final camera.
local FrameBinding = Config.Title .. "Frame"

RunService:BindToRenderStep(FrameBinding, Enum.RenderPriority.Camera.Value + 1, function(DeltaTime)
    local Camera = workspace.CurrentCamera
    UpdateFieldOfView(Camera)
    UpdateRagebot(Camera, DeltaTime)
    UpdateFovCircle(Camera)
    UpdateVisuals(Camera)
end)

local AntiAimConnection = RunService.Heartbeat:Connect(UpdateAntiAim)
local LeaveConnection = Players.PlayerRemoving:Connect(RemoveEntry)

Library:OnUnload(function()
    RunService:UnbindFromRenderStep(FrameBinding)
    AntiAimConnection:Disconnect()
    LeaveConnection:Disconnect()
    ReleaseAntiAim()
    RestoreFieldOfView()
    Overlay:Destroy()
end)

--// Settings tab \\--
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

    -- SetWatermark also shows the watermark, so it must not run while the switch is off.
    if Toggles.ShowWatermark.Value then
        Library:SetWatermark(Text)
    end
    FrameCount = 0
    LastUpdate = os.clock()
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
