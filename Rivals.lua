-- Every name the game owns is listed here. Source: decompiled client modules of place 17625359962,
-- github.com/rudralovesmangos/Rival-Modules commit 4468aa7 (3 December 2026). Not checked in a live client.
local Game = {
    Controllers = 'Controllers', -- in LocalPlayer.PlayerScripts
    FighterController = 'FighterController',
    Modules = 'Modules', -- in ReplicatedStorage
    Utility = 'Utility',
    GameplayUtility = 'GameplayUtility',
    Constants = 'CONSTANTS',

    CameraMethod = 'GetCameraData', -- ClientFighter:GetCameraData(Whitelist, Spread, Raw) -> Data, RaycastResult
    ThrowMethod = '_GetThrowCameraCFrame', -- only throwables have it
    EntityTag = 'Entity',

    -- Keys of the table GetCameraData returns.
    HeadCFrame = utf8.char(0),
    CameraCFrame = utf8.char(1),
    HitInstance = utf8.char(2),
    HitOffset = utf8.char(3),
}

local Players = game:GetService('Players')
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local CollectionService = game:GetService('CollectionService')
local UserInputService = game:GetService('UserInputService')
local RunService = game:GetService('RunService')

local SilentAim = {
    Enabled = false,
    HitPart = 'Head',
    VisibleOnly = true,
    Radius = 120,

    ShowCircle = true,
    CircleColor = Color3.fromRGB(255, 45, 70),
    CircleTransparency = 0,
    CircleThickness = 1,
    Fill = false,
    FillColor = Color3.fromRGB(255, 45, 70),
    FillTransparency = 0.8,

    Error = nil,
}

local Modules
local Hooked -- { Fighter, Original, Previous }
local Frame = 0
local Cached = { Frame = -1 }
local Warned = false

local function GetAimPoint()
    if UserInputService.TouchEnabled then
        return workspace.CurrentCamera.ViewportSize / 2
    end

    return UserInputService:GetMouseLocation()
end

local function ScreenDistance(Position, AimPoint)
    local Point, OnScreen = workspace.CurrentCamera:WorldToViewportPoint(Position)
    if not OnScreen or Point.Z <= 0 then
        return math.huge
    end

    return (Vector2.new(Point.X, Point.Y) - AimPoint).Magnitude
end

local function GetPart(Entity, AimPoint)
    if SilentAim.HitPart == 'Head' then
        return Entity.Head or Entity.Model:FindFirstChild('Head') or Entity.RootPart
    elseif SilentAim.HitPart == 'Body' then
        return Entity.RootPart
    end

    local Closest, ClosestDistance = Entity.RootPart, math.huge
    for _, Hitbox in Entity:GetHitboxes() do
        local Distance = ScreenDistance(Hitbox.Position, AimPoint)
        if Distance < ClosestDistance then
            Closest, ClosestDistance = Hitbox, Distance
        end
    end

    return Closest
end

local function Raycast(From, To, Whitelist)
    return Modules.Utility:Raycast(From, To, Modules.MaxDistance, Whitelist, Enum.RaycastFilterType.Include)
end

local function FindTarget(Fighter)
    local AimPoint = GetAimPoint()
    local Origin = workspace.CurrentCamera.CFrame.Position
    local Lookup = Fighter:GetEntityLookupParams()
    local Environment = Fighter:Get('EnvironmentID')
    local Whitelist = SilentAim.VisibleOnly and Fighter:GetRaycastWhitelist(true)

    local Target, TargetDistance = nil, SilentAim.Radius
    for _, Model in CollectionService:GetTagged(Game.EntityTag) do
        local Entity = Modules.GameplayUtility:GetEntityFromModel(Model)
        -- IsValidTarget is the game's own check: alive, not us, not our team.
        if not Entity or not Lookup:IsValidTarget(Entity) or Entity:Get('EnvironmentID') ~= Environment then
            continue
        end

        local Part = GetPart(Entity, AimPoint)
        if not Part or (Part.Position - Origin).Magnitude > Modules.MaxDistance then
            continue
        end

        local Distance = ScreenDistance(Part.Position, AimPoint)
        if Distance > TargetDistance then
            continue
        end

        if Whitelist then
            local Hit = Raycast(Origin, Part.Position, Whitelist).Instance
            if not Hit or not table.find(Entity:GetHitboxes(), Hit) then
                continue
            end
        end

        Target, TargetDistance = Part, Distance
    end

    return Target
end

-- One shot asks for camera data once per pellet, so the target is looked up once per frame.
local function GetTarget(Fighter)
    if Cached.Frame ~= Frame then
        Cached.Frame, Cached.Target = Frame, FindTarget(Fighter)
    end

    return Cached.Target
end

-- Same steps as the game's GetCameraData, with the camera ray turned towards the target.
local function BuildCameraData(Original, Fighter, Whitelist, Spread, Raw)
    if Fighter.EquippedItem and Fighter.EquippedItem[Game.ThrowMethod] then
        return nil
    end

    local Target = GetTarget(Fighter)
    if not Target then
        return nil
    end

    local Current = Original(Fighter, Whitelist, Spread, true)
    local Aim = CFrame.lookAt(Current[Game.CameraCFrame].Position, Target.Position)
    if Spread then
        Aim = Aim * Spread
    end

    local Result = Raycast(Aim.Position, Aim.Position + Aim.LookVector, Whitelist or Fighter:GetRaycastWhitelist(true))
    local Data = {
        [Game.HeadCFrame] = CFrame.new(Current[Game.HeadCFrame].Position) * Aim.Rotation,
        [Game.CameraCFrame] = Aim,
    }

    if Result.Instance then
        Data[Game.HitInstance] = Result.Instance
        Data[Game.HitOffset] = Result.Instance.CFrame:ToObjectSpace(CFrame.new(Result.Position))
    end

    if not Raw then
        for _, Key in { Game.HeadCFrame, Game.CameraCFrame, Game.HitOffset } do
            if Data[Key] then
                Data[Key] = Modules.Utility:EncodeCFrame(Data[Key])
            end
        end
    end

    return Data, Result
end

local function Unhook()
    if Hooked then
        rawset(Hooked.Fighter, Game.CameraMethod, Hooked.Previous)
        Hooked = nil
    end
end

local function Hook(Fighter)
    local Original = Fighter[Game.CameraMethod]
    if type(Original) ~= 'function' then
        SilentAim.Error = Game.CameraMethod .. ' not found'
        return
    end

    Hooked = { Fighter = Fighter, Original = Original, Previous = rawget(Fighter, Game.CameraMethod) }

    rawset(Fighter, Game.CameraMethod, function(Self, Whitelist, Spread, Raw)
        if SilentAim.Enabled then
            local Success, Data, Result = pcall(BuildCameraData, Original, Self, Whitelist, Spread, Raw)
            if Success and Data then
                return Data, Result
            elseif not Success and not Warned then
                Warned = true
                SilentAim.Error = tostring(Data)
                warn('[Silent aim] ' .. tostring(Data))
            end
        end

        return Original(Self, Whitelist, Spread, Raw)
    end)
end

local function LoadModules()
    local function Child(Parent, Name)
        return Parent:WaitForChild(Name, 10) or error(Name .. ' not found', 0)
    end

    local SetIdentity = setthreadidentity or setidentity
    local GetIdentity = getthreadidentity or getidentity
    local Identity = SetIdentity and GetIdentity and GetIdentity()

    -- Game modules must be required as a game script; some executors refuse otherwise.
    if Identity then
        SetIdentity(2)
    end

    local Success, Result = pcall(function()
        local Controllers = Child(Child(Players.LocalPlayer, 'PlayerScripts'), Game.Controllers)
        local Shared = Child(ReplicatedStorage, Game.Modules)
        local Constants = require(Child(Shared, Game.Constants))

        if type(Constants.MAX_RAYCAST_DISTANCE) ~= 'number' then
            error('MAX_RAYCAST_DISTANCE not found', 0)
        end

        return {
            FighterController = require(Child(Controllers, Game.FighterController)),
            Utility = require(Child(Shared, Game.Utility)),
            GameplayUtility = require(Child(Shared, Game.GameplayUtility)),
            MaxDistance = Constants.MAX_RAYCAST_DISTANCE,
        }
    end)

    if Identity then
        SetIdentity(Identity)
    end

    if Success then
        Modules = Result
    else
        SilentAim.Error = tostring(Result)
    end
end

function SilentAim:GetStatus()
    if self.Error then
        return 'Error: ' .. self.Error
    elseif not Modules then
        return 'Loading'
    elseif not self.Enabled then
        return 'Off'
    end

    return Hooked and 'On' or 'Waiting for fighter'
end

function SilentAim:Init(Library)
    -- Running the script twice must not stack two overrides.
    local Previous = getgenv().RivalsSilentAim
    if Previous then
        Previous:Unload()
    end
    getgenv().RivalsSilentAim = self

    local Gui = Instance.new('ScreenGui')
    local Protect = protectgui or (syn and syn.protect_gui)
    if Protect then
        Protect(Gui)
    end
    Gui.Name = 'FovCircle'
    Gui.IgnoreGuiInset = true
    Gui.DisplayOrder = -1
    Gui.Parent = Library.ScreenGui.Parent

    local Circle = Instance.new('Frame')
    Circle.AnchorPoint = Vector2.new(0.5, 0.5)
    Circle.BorderSizePixel = 0
    Circle.Parent = Gui

    local Corner = Instance.new('UICorner')
    Corner.CornerRadius = UDim.new(1, 0)
    Corner.Parent = Circle

    local Stroke = Instance.new('UIStroke')
    Stroke.Parent = Circle

    self.Gui, self.Circle = Gui, Circle

    self.Connection = RunService.RenderStepped:Connect(function()
        Frame = Frame + 1

        Circle.Visible = self.ShowCircle
        if self.ShowCircle then
            local Center = GetAimPoint()
            Circle.Position = UDim2.fromOffset(Center.X, Center.Y)
            Circle.Size = UDim2.fromOffset(self.Radius * 2, self.Radius * 2)
            Circle.BackgroundColor3 = self.FillColor
            Circle.BackgroundTransparency = self.Fill and self.FillTransparency or 1
            Stroke.Color = self.CircleColor
            Stroke.Transparency = self.CircleTransparency
            Stroke.Thickness = self.CircleThickness
        end

        local Fighter = self.Enabled and Modules and Modules.FighterController.LocalFighter or nil
        if Hooked and Hooked.Fighter ~= Fighter then
            Unhook()
        end
        if Fighter and not Hooked and not self.Error then
            Hook(Fighter)
        end
    end)

    task.spawn(LoadModules)
end

function SilentAim:Unload()
    self.Enabled = false
    Unhook()

    if self.Connection then
        self.Connection:Disconnect()
        self.Gui:Destroy()
        self.Connection = nil
    end

    if getgenv().RivalsSilentAim == self then
        getgenv().RivalsSilentAim = nil
    end
end

return SilentAim
