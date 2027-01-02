-- LinoriaLib full pack: Library + ThemeManager + SaveManager
-- Source: https://github.com/mstudio45/LinoriaLib (MIT), pinned to a fixed commit.

local Config = {
    Title = "antiwarelol",
    Folder = "antiwarelol",
    MenuKey = "RightShift",
    ScriptUrl = "https://raw.githubusercontent.com/justesereikaite-ui/antiwarelol/chatclaude/adoring-noether-kbeoou/loader.lua",
    Commit = "a990198f968861412ce79519018ebfa438ea801e",
}

-- Baked by tools/bake_hands.py and tools/bake_low_hands.py. Each arm is 1 unit long with the knuckles at Y = -0.5 and the thumb toward -Z.
local HandAssets = {
    Url = "https://raw.githubusercontent.com/justesereikaite-ui/antiwarelol/e39453f25049fa2f6f493a4b33626db4cfa5324d/assets/hands/",
    Folder = Config.Folder .. "/hands",
    Texture = "jett_hands.png",
    LowPoly = "jett_right_low.json",
    Sizes = {
        ["jett_hands.png"] = 899199,
        ["jett_left_grip.mesh"] = 312453,
        ["jett_right_grip.mesh"] = 312453,
    },
}

-- Not measured on a RIVALS build: the arms are found by part name near the camera while the game runs.
-- "Copy debug info" on the Settings tab dumps the real structure if these names do not match.
local ArmSearch = {
    Names = { leftarm = "Left", rightarm = "Right" },
    MaxDistance = 12,
    Interval = 0.2,
}

-- The module name comes from public descriptions of RIVALS, not from a measured build. Its layout is
-- detected at runtime: a table whose entries name a type "Skin" and a weapon that exists as a model.
local SkinSearch = {
    Module = "CosmeticLibrary",
    SkinType = "skin",
    MaxDepth = 3,
    Retries = 15,
    RetryDelay = 2,
    -- Libraries that may hold per-skin data such as sound ids. Missing ones are skipped.
    DataModules = { "ItemLibrary" },
    EffectClasses = { "Sound", "ParticleEmitter", "Beam", "Trail", "Animation" },
}

-- Recalled from memory and NOT confirmed on any RIVALS build. Every step is checked while the game runs, and
-- if one does not fit, this part changes nothing and the model swap keeps working.
local RivalsItem = {
    Module = "ClientItem",
    CreateView = "_CreateViewModel",
    EnumModule = "ReplicatedClass",
    Keys = { Data = "Data", Skin = "Skin", Name = "Name" },
}

-- Names and packet layout come from the RIVALS script the user supplied (void_deobf.lua), not from a build
-- measured here. Every one of them is checked before use, and the feature switches itself off on a mismatch.
local RivalsAim = {
    Controllers = "Controllers",
    Fighter = "FighterController",
    Spectate = "SpectateController",
    Head = "HitboxHead",
    VisibleHead = "Head",
    GunType = "Gun",
    ViewModels = "ViewModels",
    -- GetCameraData returns a table with one-byte string keys.
    Packet = { Camera = "\0", Muzzle = "\1", HitPart = "\2", HitOffset = "\3" },
    SyncInterval = 0.2,
}

-- The weapon names are the ones shown in the game. How RIVALS fires a gun is not confirmed. The input names
-- below are only a guess from memory. Functions are also looked up by name, and learned from the player's own shots.
local TriggerSearch = {
    Katana = "katana",
    RiotShield = "riotshield",
    Range = 5000,
    HoldTime = 0.05,
    PauseTime = 0.05,
    -- A way of shooting that does no damage for this long on target is swapped for the next one.
    TryTime = 1.5,
    DamageDelay = 1,
    MaxSkippedParts = 12,
    StartInput = "StartShooting",
    StopInput = "FinishShooting",
    ShotWords = { "shoot", "fire", "firing", "attack" },
    StartWords = { "start", "begin", "press" },
    StopWords = { "finish", "stop", "end", "cancel", "release" },
    -- Functions that only read or redraw something are never a shot, and some of them run every frame.
    IgnoredFirstWords = { "get", "is", "can", "has", "update", "render", "set" },
}

if not game:IsLoaded() then
    game.Loaded:Wait()
end

--// Anti-cheat bypass + anti-crash \\--
-- Faithful adaptation of b7_ac_bypass_1.lua. Runs before the menu loads.
-- Every game-specific pattern is marked UNMEASURED. The bypass never cleans up:
-- unloading the menu does not remove it, and the sweep loops are redundant so
-- killing one does not stop the others. Each section is wrapped in pcall so
-- if one part fails on a given executor, the rest still runs.
do
    local hookfunction      = hookfunction
    local hookmetamethod    = hookmetamethod
    local newcclosure       = newcclosure
    local checkcaller       = checkcaller
    local getconnections    = getconnections or function() return {} end
    local getnamecallmethod = getnamecallmethod
    local getrawmetatable   = getrawmetatable
    local setreadonly       = setreadonly
    local cloneref          = cloneref or function(x) return x end
    local getthreadidentity = getthreadidentity or getidentity or function() return 8 end
    local setthreadidentity = setthreadidentity or setidentity or function() end
    local isexecutorclosure = isexecutorclosure or function() return false end

    if not hookmetamethod and not hookfunction then
        warn("[antiwarelol] executor lacks hookmetamethod and hookfunction – AC bypass inactive")
    else
        local AcPlayers      = cloneref(game:GetService("Players"))
        local AcRunService   = cloneref(game:GetService("RunService"))
        local AcScriptContext = cloneref(game:GetService("ScriptContext"))
        local AcLogService   = cloneref(game:GetService("LogService"))
        local localPlayer    = AcPlayers.LocalPlayer

        -- Anti-crash helper: true when an Instance must not be destroyed or reparented.
        local function IsProtected(inst)
            if not (typeof(inst) == "Instance") then return false end
            if inst == localPlayer then return true end
            local ok, cam = pcall(function() return workspace.CurrentCamera end)
            if ok and inst == cam then return true end
            for _, name in { "PlayerGui", "Backpack", "PlayerScripts" } do
                local ok2, child = pcall(function() return localPlayer:FindFirstChild(name) end)
                if ok2 and child and inst == child then return true end
            end
            local ok3, char = pcall(function() return localPlayer.Character end)
            if ok3 and char and inst == char then return true end
            return false
        end

        -- Anti-crash helper: true when any number in the tuple is NaN or infinity.
        local function HasBadNumber(...)
            for i = 1, select("#", ...) do
                local v = select(i, ...)
                if type(v) == "number" and (v ~= v or v == math.huge or v == -math.huge) then
                    return true
                end
            end
            return false
        end

        -- Unlock the metatable if needed (Delta and some other executors require this).
        if setreadonly and getrawmetatable then
            pcall(setreadonly, getrawmetatable(game), false)
        end

        -------------------------------------------------------------------
        -- 1. __namecall hook (b7 section 1 + anti-crash)
        --    A re-entrance guard prevents recursion: :IsA(), :GetFullName()
        --    and :FindFirstChild() inside the hook trigger __namecall again;
        --    the guard sends those straight to the engine.
        -------------------------------------------------------------------
        local oldNamecall
        local insideHook = false
        pcall(function() if not hookmetamethod then return end
            oldNamecall = hookmetamethod(game, "__namecall", newcclosure and newcclosure(function(self, ...)
                -- Re-entrance guard: method calls inside our checks go to the engine.
                if insideHook then
                    if oldNamecall then return oldNamecall(self, ...) end
                    return
                end

                local method = getnamecallmethod()

                -- b7: block :Kick() on the local player (no method calls, safe)
                if method == "Kick" and self == localPlayer then
                    return nil
                end

                -- Anti-crash: block game:Shutdown() (no method calls, safe)
                if method == "Shutdown" and self == game then
                    return nil
                end

                -- From here the checks call methods on instances, so enable the guard.
                insideHook = true

                -- Anti-crash: block destroying or removing protected instances
                if (method == "Destroy" or method == "Remove" or method == "remove"
                    or method == "ClearAllChildren") and IsProtected(self) then
                    insideHook = false
                    return nil
                end

                -- Anti-crash: block CFrame/Vector3 methods with NaN/inf
                if method == "SetPrimaryPartCFrame" or method == "PivotTo"
                    or method == "TranslateBy" or method == "MoveTo" then
                    local args = { ... }
                    if #args > 0 and typeof(args[1]) == "CFrame" then
                        if HasBadNumber(args[1]:GetComponents()) then
                            insideHook = false
                            return nil
                        end
                    elseif #args > 0 and typeof(args[1]) == "Vector3" then
                        if HasBadNumber(args[1].X, args[1].Y, args[1].Z) then
                            insideHook = false
                            return nil
                        end
                    end
                end

                -- b7: block AC-specific remotes
                --[[UNMEASURED: replace patterns with real remote paths from ReplicatedStorage.Remotes.
                    Look for children named "AntiCheat", "Validate", "Heartbeat", "Integrity", "Report".]]
                if method == "FireServer" and typeof(self) == "Instance"
                    and self:IsA("RemoteEvent") then
                    local fullName = self:GetFullName()
                    --[[UNMEASURED]]
                    if fullName:find("AntiCheat")
                        or fullName:find("Validate")
                        or fullName:find("Integrity") then
                        insideHook = false
                        return nil
                    end
                end

                -- b7: block analytics / telemetry HTTP calls
                if (method == "GetAsync" or method == "PostAsync" or method == "RequestAsync")
                    and typeof(self) == "Instance" and self:IsA("HttpService") then
                    --[[UNMEASURED]]
                    local args = { ... }
                    local url = type(args[1]) == "string" and args[1]
                              or type(args[1]) == "table" and args[1].Url
                    if type(url) == "string" then
                        local lower = url:lower()
                        if lower:find("analytics") or lower:find("telemetry") then
                            insideHook = false
                            return "{}"
                        end
                    end
                end

                insideHook = false
                if oldNamecall then return oldNamecall(self, ...) end
            end) or function(self, ...)
                local method = getnamecallmethod()
                if method == "Kick" and self == localPlayer then return nil end
                if method == "Shutdown" and self == game then return nil end
                if oldNamecall then return oldNamecall(self, ...) end
            end)
        end)

        -------------------------------------------------------------------
        -- 2. Kill AC listener connections (b7 section 2)
        -------------------------------------------------------------------
        local function KillConnections(signal)
            local ok, conns = pcall(getconnections, signal)
            if not ok or type(conns) ~= "table" then return end
            for _, conn in ipairs(conns) do
                if conn.Function and not isexecutorclosure(conn.Function) then
                    pcall(function() conn:Disable() end)
                end
            end
        end
        local function SweepConnections()
            KillConnections(AcScriptContext.Error)
            KillConnections(AcLogService.MessageOut)
            --[[UNMEASURED: if the game binds BindableEvents for AC comm, add them here.]]
        end
        pcall(SweepConnections)

        -- Two independent Heartbeat sweeps: killing one does not stop the other.
        pcall(function()
            for _ = 1, 2 do
                AcRunService.Heartbeat:Connect(function()
                    if math.random() > 0.016 then return end
                    pcall(SweepConnections)
                end)
            end
        end)

        -- A spawn loop as a third backup.
        pcall(task.spawn, function()
            while task.wait(3) do
                pcall(SweepConnections)
            end
        end)

        -------------------------------------------------------------------
        -- 3. Hook AC entry points in Controllers (b7 section 3)
        -------------------------------------------------------------------
        --[[UNMEASURED: search PlayerScripts.Controllers for modules whose name contains
            "AntiCheat", "Integrity", "Validate", or "Security".]]
        local function HookAcModules()
            if not hookfunction then return end
            pcall(function()
                local scripts = localPlayer:FindFirstChild("PlayerScripts")
                local controllers = scripts and scripts:FindFirstChild("Controllers")
                if not controllers then return end
                for _, child in ipairs(controllers:GetChildren()) do
                    if child:IsA("ModuleScript") and child.Name:find("AntiCheat") then
                        local ok, mod = pcall(require, child)
                        if ok and type(mod) == "table" then
                            for key, fn in pairs(mod) do
                                if type(fn) == "function" and (
                                    key:find("Validate") or key:find("Check")
                                    or key:find("Heartbeat") or key:find("Report")
                                ) then
                                    pcall(function()
                                        hookfunction(fn, newcclosure and newcclosure(function(...)
                                            return true
                                        end) or function(...) return true end)
                                    end)
                                end
                            end
                        end
                    end
                end
            end)
        end
        pcall(HookAcModules)

        -- Re-scan periodically in case new AC modules load after teleport.
        pcall(task.spawn, function()
            while task.wait(10) do
                pcall(HookAcModules)
            end
        end)

        -------------------------------------------------------------------
        -- 4. Thread identity elevation helper (b7 section 4)
        -------------------------------------------------------------------
        local function Elevated(fn)
            return function(...)
                local old = getthreadidentity()
                setthreadidentity(8)
                local results = { pcall(fn, ...) }
                setthreadidentity(old)
                if results[1] then
                    return table.unpack(results, 2)
                end
                return fn(...)
            end
        end

        -------------------------------------------------------------------
        -- 5. __index / __newindex guard (b7 section 5 + anti-crash)
        -------------------------------------------------------------------
        pcall(function()
            if not hookmetamethod then return end
            local gameMeta = getrawmetatable and getrawmetatable(game)
            if not gameMeta then return end
            local oldIndex = gameMeta.__index
            local oldNewIndex = gameMeta.__newindex

            -- b7: guard __index
            if oldIndex then
                hookmetamethod(game, "__index", newcclosure and newcclosure(function(self, key)
                    if checkcaller and checkcaller() then
                        return oldIndex(self, key)
                    end
                    --[[UNMEASURED: add property names the AC probes for.]]
                    if key == "HttpGet" or key == "HttpPost" then
                        return oldIndex(self, key)
                    end
                    return oldIndex(self, key)
                end) or oldIndex)
            end

            -- Anti-crash: guard __newindex (only if the executor has one to fall back to)
            if oldNewIndex then
                hookmetamethod(game, "__newindex", newcclosure and newcclosure(function(self, key, value)
                    if typeof(self) == "Instance" then
                        if key == "Parent" and value == nil and IsProtected(self) then
                            return
                        end
                        if typeof(value) == "CFrame" then
                            if HasBadNumber(value:GetComponents()) then return end
                        elseif typeof(value) == "Vector3" then
                            if HasBadNumber(value.X, value.Y, value.Z) then return end
                        end
                        if type(value) == "number"
                            and (value ~= value or value == math.huge or value == -math.huge) then
                            if key == "Health" or key == "MaxHealth" or key == "WalkSpeed"
                                or key == "JumpPower" or key == "JumpHeight"
                                or key == "HipHeight" or key == "Transparency" then
                                return
                            end
                        end
                    end
                    return oldNewIndex(self, key, value)
                end) or oldNewIndex)
            end
        end)
    end
end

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
local CoreGui = game:GetService("CoreGui")
local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")

local LocalPlayer = Players.LocalPlayer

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
    AutoShow = not Env.AntiwareTeleported,
    Resizable = true,
    ShowCustomCursor = true,
    UnlockMouseWhileOpen = true,
    NotifySide = "Left",
    TabPadding = 8,
    MenuFadeTime = 0.2,
})

Env.AntiwareTeleported = nil

local Tabs = {
    Main = Window:AddTab("Main"),
    Visuals = Window:AddTab("Visuals"),
    Settings = Window:AddTab("Settings"),
}

--// Main tab \\--
local TriggerStatus
local AimbotStatus
do
    local function AddAimOptions(Box, Prefix)
        Box:AddToggle(Prefix .. "TeamCheck", {
            Text = "Team check",
            Tooltip = "Never targets teammates",
            Default = true,
        })
        Box:AddToggle(Prefix .. "VisibleCheck", {
            Text = "Visible check",
            Tooltip = "Only targets enemies that are not behind a wall",
            Default = true,
        })
        Box:AddSlider(Prefix .. "Radius", {
            Text = "FOV radius",
            Default = 240,
            Min = 10,
            Max = 1000,
            Rounding = 0,
        })
        Box:AddToggle(Prefix .. "ShowFov", { Text = "Show FOV", Default = true })

        local CircleOptions = Box:AddDependencyBox()
        CircleOptions:AddLabel("FOV color"):AddColorPicker(Prefix .. "FovColor", {
            Title = "FOV color",
            Default = Color3.new(1, 1, 1),
        })
        CircleOptions:AddToggle(Prefix .. "FillFov", { Text = "Fill FOV", Default = false })
        CircleOptions:AddLabel("Fill color"):AddColorPicker(Prefix .. "FillColor", {
            Title = "Fill color",
            Default = Color3.new(1, 1, 1),
        })
        CircleOptions:AddSlider(Prefix .. "FillTransparency", {
            Text = "Fill transparency",
            Default = 80,
            Min = 0,
            Max = 100,
            Rounding = 0,
            Suffix = "%",
        })
        CircleOptions:SetupDependencies({ { Toggles[Prefix .. "ShowFov"], true } })
    end

    local SilentBox = Tabs.Main:AddLeftGroupbox("Silent aim")
    SilentBox:AddToggle("SilentEnabled", {
        Text = "Silent aim",
        Tooltip = "Shots go to the enemy's head inside the FOV, the camera does not move",
        Default = false,
    })
    local SilentOptions = SilentBox:AddDependencyBox()
    AddAimOptions(SilentOptions, "Silent")
    SilentOptions:SetupDependencies({ { Toggles.SilentEnabled, true } })

    local AimbotBox = Tabs.Main:AddLeftGroupbox("Aimbot")
    AimbotBox:AddToggle("AimbotEnabled", {
        Text = "Aimbot",
        Tooltip = "Turns the camera to the enemy's head inside the FOV",
        Default = false,
    })
    local AimbotOptions = AimbotBox:AddDependencyBox()
    AimbotStatus = AimbotOptions:AddLabel("Ready", true)
    AddAimOptions(AimbotOptions, "Aimbot")
    AimbotOptions:AddSlider("AimbotSmoothness", {
        Text = "Smoothing",
            Tooltip = "100% locks on the head and you cannot look away, lower is softer",
        Default = 50,
        Min = 0,
        Max = 100,
        Rounding = 0,
        Suffix = "%",
    })
    AimbotOptions:SetupDependencies({ { Toggles.AimbotEnabled, true } })

    local TriggerBox = Tabs.Main:AddLeftGroupbox("Triggerbot")
    TriggerBox:AddToggle("TriggerEnabled", {
        Text = "Triggerbot",
        Tooltip = "Shoots by itself where you look: the head is a headshot, the rest is a body shot",
        Default = false,
    })
    local TriggerOptions = TriggerBox:AddDependencyBox()
    TriggerStatus = TriggerOptions:AddLabel("Ready", true)
    TriggerOptions:AddToggle("TriggerTeamCheck", {
        Text = "Team check",
        Tooltip = "Never shoots teammates",
        Default = true,
    })
    TriggerOptions:AddToggle("TriggerAntiKatana", {
        Text = "Anti katana",
        Tooltip = "Does not shoot enemies who hold a Katana, so they cannot send your bullets back",
        Default = true,
    })
    TriggerOptions:AddToggle("TriggerAntiShield", {
        Text = "Anti riot shield",
        Tooltip = "Does not shoot enemies who face you with a Riot Shield",
        Default = true,
    })
    TriggerOptions:SetupDependencies({ { Toggles.TriggerEnabled, true } })
end

--// Gui helpers \\--
local ParentGui
do
    function ParentGui(Gui)
        if not pcall(function()
            Gui.Parent = gethui and gethui() or CoreGui
        end) then
            Gui.Parent = LocalPlayer:WaitForChild("PlayerGui")
        end
    end
end

--// Game modules \\--
local RequireGameModule, ControllerCache, GetController
do
    -- Game modules refuse to load for scripts that run with a higher identity than the game's own.
    function RequireGameModule(Module)
        local OldIdentity = getthreadidentity and setthreadidentity and getthreadidentity()
        if OldIdentity then
            setthreadidentity(2)
        end
        local Loaded, Result = pcall(require, Module)
        if OldIdentity then
            setthreadidentity(OldIdentity)
        end

        if not Loaded then
            error(("%s could not be read: %s"):format(Module.Name, tostring(Result)), 0)
        end
        return Result
    end

    ControllerCache = {}

    function GetController(Name)
        if not ControllerCache[Name] then
            local Scripts = LocalPlayer:FindFirstChild("PlayerScripts")
            local Folder = Scripts and Scripts:FindFirstChild(RivalsAim.Controllers)
            local Module = Folder and Folder:FindFirstChild(Name)
            if not Module then
                error(Name .. " was not found. Is this RIVALS?", 0)
            end

            local Controller = RequireGameModule(Module)
            if type(Controller) ~= "table" then
                error(Name .. " has an unknown layout", 0)
            end
            ControllerCache[Name] = Controller
        end
        return ControllerCache[Name]
    end
end

--// Targets \\--
local GetDuelMembers, GetRelation, GetLivingCharacter, CreateSightParams, FindTarget
local IsSeeThrough
do
    -- Returns the list of players in the current duel, or nil outside a duel. The second value tells whether the
    -- game's duel data could be read at all.
    function GetDuelMembers()
        local Loaded, Controller = pcall(GetController, RivalsAim.Spectate)
        if not Loaded then
            return nil, false
        end

        local Duel = Controller.CurrentDuelSubject
        local Members = type(Duel) == "table" and Duel._duelers_by_player
        return type(Members) == "table" and Members or nil, true
    end

    function GetRelation(Player, Members, DuelReadable)
        if Members then
            local Member = Members[Player]
            if type(Member) ~= "table" then
                return nil
            end
            return Member._is_ally and "Teammate" or "Enemy"
        end

        if Player.Team and LocalPlayer.Team and not Player.Neutral and not LocalPlayer.Neutral then
            return Player.Team == LocalPlayer.Team and "Teammate" or "Enemy"
        end
        return DuelReadable and "Enemy" or "Unknown"
    end

    function GetLivingCharacter(Player)
        local Character = Player.Character
        local Humanoid = Character and Character:FindFirstChildOfClass("Humanoid")
        if Humanoid and Humanoid.Health > 0 and Character:FindFirstChild("HumanoidRootPart") then
            return Character
        end
        return nil
    end

    function CreateSightParams()
        local Params = RaycastParams.new()
        Params.FilterType = Enum.RaycastFilterType.Exclude

        local Ignored = { LocalPlayer.Character, workspace.CurrentCamera }
        local ViewModels = workspace:FindFirstChild(RivalsAim.ViewModels)
        if ViewModels then
            table.insert(Ignored, ViewModels)
        end
        Params.FilterDescendantsInstances = Ignored
        return Params
    end

    -- Maps are full of invisible zones without collision. Bullets and eyes go through them.
    function IsSeeThrough(Part)
        return Part.Transparency >= 0.95 and not Part.CanCollide
    end

    local MaxSeeThroughParts = 8

    local function CanSee(Origin, Part, Character, Params)
        local Ignored = Params.FilterDescendantsInstances
        for _ = 1, MaxSeeThroughParts do
            local Hit = workspace:Raycast(Origin, Part.Position - Origin, Params)
            if not Hit or Hit.Instance:IsDescendantOf(Character) then
                return true
            elseif not IsSeeThrough(Hit.Instance) then
                return false
            end
            table.insert(Ignored, Hit.Instance)
            Params.FilterDescendantsInstances = Ignored
        end
        return false
    end

    -- The closest head to the crosshair inside the FOV circle that can be seen from every given origin. The second
    -- value is the player it belongs to, or the reason why there is no target. A locked player is kept as long as
    -- they are alive and visible, even outside the FOV circle.
    function FindTarget(Prefix, Origins, HeadName, LockedPlayer)
        local Camera = workspace.CurrentCamera
        if not GetLivingCharacter(LocalPlayer) then
            return nil, "Waiting for your character"
        end

        local Members, DuelReadable = GetDuelMembers()
        local Params = CreateSightParams()
        local Center = Camera.ViewportSize / 2
        local Best, BestPlayer, BestDistance = nil, nil, Options[Prefix .. "Radius"].Value
        local FoundEnemy, FoundInside = false, false

        for _, Player in Players:GetPlayers() do
            local Relation = Player ~= LocalPlayer and GetRelation(Player, Members, DuelReadable)
            if not Relation or (Toggles[Prefix .. "TeamCheck"].Value and Relation ~= "Enemy") then
                continue
            end

            local Character = GetLivingCharacter(Player)
            local Head = Character and (Character:FindFirstChild(HeadName)
                or Character:FindFirstChild(RivalsAim.Head) or Character:FindFirstChild(RivalsAim.VisibleHead))
            if not Head then
                continue
            end

            FoundEnemy = true
            local Point = Camera:WorldToViewportPoint(Head.Position)
            local Distance = (Vector2.new(Point.X, Point.Y) - Center).Magnitude
            if Player == LockedPlayer then
                Distance = -1
            elseif Point.Z <= 0 or not (Distance <= BestDistance) then
                continue
            end

            FoundInside = true
            local Visible = true
            if Toggles[Prefix .. "VisibleCheck"].Value then
                for _, Origin in Origins do
                    Visible = Visible and CanSee(Origin, Head, Character, Params)
                end
            end
            if Visible then
                Best, BestPlayer, BestDistance = Head, Player, Distance
            end
        end

        return Best, BestPlayer or (FoundInside and "Enemy is behind a wall")
            or (FoundEnemy and "No enemy inside the FOV") or "No living enemy found"
    end
end

--// Silent aim \\--
local StopSilentAim, IsHoldingGun, UpdateSilentAim
do
    local SilentFighter, SilentWrapper, SilentPrior
    local SilentProblem
    local LastSilentSync = 0

    local function ReadPackedPosition(Packed)
        if type(Packed) ~= "table" then
            error("the camera data has an unknown layout", 0)
        end

        local Values = {}
        for Index = 0, 5 do
            local Value = Packed[string.char(Index)]
            if type(Value) ~= "number" or Value ~= Value or math.abs(Value) == math.huge then
                error("the camera data has an unknown layout", 0)
            end
            Values[Index] = Value
        end
        return Vector3.new(Values[0], Values[1], Values[2])
    end

    local function PackFrame(Frame)
        local Pitch, Yaw, Roll = Frame:ToOrientation()
        return {
            ["\0"] = Frame.Position.X,
            ["\1"] = Frame.Position.Y,
            ["\2"] = Frame.Position.Z,
            ["\3"] = Pitch,
            ["\4"] = Yaw,
            ["\5"] = Roll,
        }
    end

    local function RedirectCameraData(Data)
        if type(Data) ~= "table" then
            error("the camera data has an unknown layout", 0)
        end

        local Keys = RivalsAim.Packet
        local CameraOrigin = ReadPackedPosition(Data[Keys.Camera])
        local MuzzleOrigin = ReadPackedPosition(Data[Keys.Muzzle])
        local Head = FindTarget("Silent", { CameraOrigin, MuzzleOrigin }, RivalsAim.Head)
        if not Head then
            return Data
        end

        local Redirected = table.clone(Data)
        Redirected[Keys.Camera] = PackFrame(CFrame.lookAt(CameraOrigin, Head.Position))
        Redirected[Keys.Muzzle] = PackFrame(CFrame.lookAt(MuzzleOrigin, Head.Position))
        Redirected[Keys.HitPart] = Head
        Redirected[Keys.HitOffset] = PackFrame(CFrame.new())
        return Redirected
    end

    function StopSilentAim()
        if SilentFighter and rawget(SilentFighter, "GetCameraData") == SilentWrapper then
            rawset(SilentFighter, "GetCameraData", SilentPrior)
        end
        SilentFighter, SilentWrapper, SilentPrior = nil, nil, nil
    end

    function IsHoldingGun(Fighter)
        local Item = Fighter.EquippedItem
        return type(Item) == "table" and type(Item.Info) == "table" and Item.Info.Type == RivalsAim.GunType
    end

    -- The game creates a new fighter after a respawn, so this runs again and again while silent aim is on.
    local function SyncSilentAim()
        local Fighter = GetController(RivalsAim.Fighter).LocalFighter
        if Fighter == SilentFighter then
            if Fighter and rawget(Fighter, "GetCameraData") ~= SilentWrapper then
                error("another script replaced the same function", 0)
            end
            return
        end

        StopSilentAim()
        if type(Fighter) ~= "table" then
            return
        end

        local Original = Fighter.GetCameraData
        if type(Original) ~= "function" then
            error("GetCameraData was not found", 0)
        end

        local function Wrapper(self, ...)
            local Results = table.pack(Original(self, ...))
            if Toggles.SilentEnabled.Value and not SilentProblem and not Library.Unloaded
                and self == Fighter and select("#", ...) == 0 and IsHoldingGun(Fighter) then
                local Worked, Redirected = pcall(RedirectCameraData, Results[1])
                if Worked then
                    Results[1] = Redirected
                else
                    -- The game is calling here, so the switch is turned off later from this script's own loop.
                    SilentProblem = Redirected
                end
            end
            return table.unpack(Results, 1, Results.n)
        end

        SilentFighter, SilentWrapper, SilentPrior = Fighter, Wrapper, rawget(Fighter, "GetCameraData")
        rawset(Fighter, "GetCameraData", Wrapper)
    end

    function UpdateSilentAim()
        if not Toggles.SilentEnabled.Value then
            return
        end

        if not SilentProblem and os.clock() - LastSilentSync >= RivalsAim.SyncInterval then
            LastSilentSync = os.clock()
            local Synced, Problem = pcall(SyncSilentAim)
            if not Synced then
                SilentProblem = Problem
            end
        end

        if SilentProblem then
            Library:Notify("Silent aim is off: " .. tostring(SilentProblem), 8)
            Toggles.SilentEnabled:SetValue(false)
        end
    end

    Toggles.SilentEnabled:OnChanged(function()
        SilentProblem = nil
        LastSilentSync = 0
        if not Toggles.SilentEnabled.Value then
            StopSilentAim()
        end
    end)
end

--// Aimbot \\--
local UpdateAimbot, KeepAim, ReleaseAim, DescribeAimbot
do
    -- The pull at 0%: the camera covers about two thirds of the way to the head in this many seconds.
    local SoftestPull = 0.2
    local FullLock = 100

    local function PullAlpha(DeltaTime, Percent)
        if Percent >= FullLock then
            return 1
        end
        return 1 - math.exp(-DeltaTime / (SoftestPull * (1 - Percent / FullLock) ^ 2))
    end

    -- Games often keep their own camera angles and write them over ours every frame. So the aim has its own
    -- angles here (radians, yaw 0 looks along -Z), follows the player's input, and is written again each time
    -- the game changes the camera.
    local Aim
    local AimCamera, AimConnection
    local AimStatusText = "Ready"
    local GameKeepsOwnAngles
    local SameAngle = 0.001
    local SamePosition = 0.001
    local MaxPitch = math.rad(89)
    local MaxRewrites = 8

    local function SetAimStatus(Text)
        if AimStatusText ~= Text then
            AimStatusText = Text
            AimbotStatus:SetText(Text)
        end
    end

    local function GetAngles(Direction)
        local Unit = Direction.Unit
        return math.atan2(-Unit.X, -Unit.Z), math.asin(math.clamp(Unit.Y, -1, 1))
    end

    local function WrapAngle(Angle)
        return (Angle + math.pi) % (2 * math.pi) - math.pi
    end

    local function GetGap(YawA, PitchA, YawB, PitchB)
        return math.abs(WrapAngle(YawA - YawB)) + math.abs(PitchA - PitchB)
    end

    -- Takes over what the player turned since the last time, whether the game went on from our angles or not.
    local function ReadGameCamera(Camera)
        local Yaw, Pitch = GetAngles(Camera.CFrame.LookVector)
        local GapToAim = GetGap(Yaw, Pitch, Aim.Yaw, Aim.Pitch)
        local GapToGame = GetGap(Yaw, Pitch, Aim.GameYaw, Aim.GamePitch)
        local IsClear = GetGap(Aim.Yaw, Aim.Pitch, Aim.GameYaw, Aim.GamePitch) > SameAngle * 5

        -- Without player input the camera is exactly where one of the two left it. That settles the question.
        if GapToAim <= SameAngle then
            if IsClear and Aim.Rewrites == 0 then
                GameKeepsOwnAngles = false
            end
            return
        elseif IsClear and GapToGame <= SameAngle then
            GameKeepsOwnAngles = true
        end

        local KeptOurs = GapToAim <= GapToGame
        if GameKeepsOwnAngles ~= nil then
            KeptOurs = not GameKeepsOwnAngles
        end
        local FromYaw, FromPitch = Aim.GameYaw, Aim.GamePitch
        if KeptOurs then
            FromYaw, FromPitch = Aim.Yaw, Aim.Pitch
        end
        if not Aim.IsLocked then
            Aim.Yaw += WrapAngle(Yaw - FromYaw)
            Aim.Pitch = math.clamp(Aim.Pitch + Pitch - FromPitch, -MaxPitch, MaxPitch)
        end
        Aim.GameYaw, Aim.GamePitch = Yaw, Pitch
    end

    -- The head is seen from a slightly different side each time the camera moves. The aim turns along with it,
    -- so it does not trail behind while the player is running.
    local function FollowHead(Camera)
        local Yaw, Pitch = GetAngles(Aim.Head.Position - Camera.CFrame.Position)
        Aim.Yaw += WrapAngle(Yaw - (Aim.HeadYaw or Yaw))
        Aim.Pitch = math.clamp(Aim.Pitch + Pitch - (Aim.HeadPitch or Pitch), -MaxPitch, MaxPitch)
        Aim.HeadYaw, Aim.HeadPitch = Yaw, Pitch
    end

    local function WriteCamera(Camera)
        local Position = Camera.CFrame.Position
        local Look = Vector3.new(
            -math.sin(Aim.Yaw) * math.cos(Aim.Pitch), math.sin(Aim.Pitch), -math.cos(Aim.Yaw) * math.cos(Aim.Pitch))
        Aim.Position = Position
        Aim.Writing = true
        Camera.CFrame = CFrame.lookAt(Position, Position + Look)
        Aim.Writing = false
    end

    function KeepAim()
        if not Aim or Aim.Writing or Aim.Rewrites >= MaxRewrites then
            return
        end

        local Yaw, Pitch = GetAngles(AimCamera.CFrame.LookVector)
        local HasMoved = (AimCamera.CFrame.Position - Aim.Position).Magnitude > SamePosition
        if HasMoved or GetGap(Yaw, Pitch, Aim.Yaw, Aim.Pitch) > SameAngle then
            Aim.Rewrites += 1
            ReadGameCamera(AimCamera)
            FollowHead(AimCamera)
            WriteCamera(AimCamera)
        end
    end

    function ReleaseAim()
        if AimConnection then
            AimConnection:Disconnect()
        end
        Aim, AimCamera, AimConnection = nil, nil, nil
    end

    function UpdateAimbot(Camera, DeltaTime)
        if not Toggles.AimbotEnabled.Value then
            ReleaseAim()
            return
        end

        local Percent = Options.AimbotSmoothness.Value
        local IsLocked = Percent >= FullLock
        local Head, Result = FindTarget("Aimbot", { Camera.CFrame.Position }, RivalsAim.VisibleHead, IsLocked and Aim and Aim.Player)
        if not Head then
            ReleaseAim()
            SetAimStatus(Result)
            return
        end
        SetAimStatus("Locked on " .. Result.Name)

        if AimCamera ~= Camera then
            ReleaseAim()
            local Yaw, Pitch = GetAngles(Camera.CFrame.LookVector)
            Aim = { Yaw = Yaw, Pitch = Pitch, GameYaw = Yaw, GamePitch = Pitch, Rewrites = 0, Writing = false }
            AimCamera = Camera
            AimConnection = Camera:GetPropertyChangedSignal("CFrame"):Connect(KeepAim)
        end

        if Aim.Player ~= Result then
            Aim.Player, Aim.HeadYaw, Aim.HeadPitch = Result, nil, nil
        end
        Aim.Head, Aim.IsLocked = Head, IsLocked

        ReadGameCamera(Camera)
        Aim.Rewrites = 0
        FollowHead(Camera)
        local Alpha = PullAlpha(DeltaTime, Percent)
        Aim.Yaw += WrapAngle(Aim.HeadYaw - Aim.Yaw) * Alpha
        Aim.Pitch += (Aim.HeadPitch - Aim.Pitch) * Alpha
        WriteCamera(Camera)
    end

    function DescribeAimbot()
        return ("Aimbot: %s, game keeps its own camera angles: %s"):format(AimStatusText, tostring(GameKeepsOwnAngles))
    end
end

--// Triggerbot \\--
local TriggerStatusText, IsPanelOpen, CollectMethods, LetGoOfTrigger, StopLearning, DescribeShooting
local FindFighter, UpdateTriggerbot
do
    local ReleaseTrigger
    local NextTriggerChange = 0
    TriggerStatusText = "Ready"
    local LastTriggerPress = -math.huge
    local WatchedHumanoid, WatchedHealth
    local WayIndex, WayConfirmed, WayTried = 1, false, 0
    local LessonNeeded = false
    local Learned = {}
    IsPanelOpen = false

    local function SetTriggerStatus(Text)
        if TriggerStatusText ~= Text then
            TriggerStatusText = Text
            TriggerStatus:SetText(Text)
        end
    end

    -- Collects the functions of an object and of every class it inherits from.
    function CollectMethods(Object)
        local Methods = {}
        local GetMetatable = getrawmetatable or getmetatable

        for _ = 1, 8 do
            if type(Object) ~= "table" then
                break
            end
            for Name, Value in next, Object do
                if type(Name) == "string" and type(Value) == "function" and not Methods[Name] then
                    Methods[Name] = Value
                end
            end
            local Meta = GetMetatable(Object)
            Object = type(Meta) == "table" and rawget(Meta, "__index") or nil
        end

        return Methods
    end

    local function SimplifyName(Name)
        return (Name:lower():gsub("%A", ""))
    end

    local function HasWord(Key, Words)
        for _, Word in Words do
            if Key:find(Word, 1, true) then
                return true
            end
        end
        return false
    end

    -- Tells whether a name means pressing or letting go of the trigger.
    local function GetShotKind(Name)
        local Key = SimplifyName(Name)
        if not HasWord(Key, TriggerSearch.ShotWords) then
            return nil
        elseif HasWord(Key, TriggerSearch.StopWords) then
            return "Stop"
        elseif HasWord(Key, TriggerSearch.StartWords) then
            return "Start"
        end
        return "Unclear"
    end

    -- Compares the whole first word, so "CanShoot" is ignored but "CancelShooting" is not.
    local function IsIgnoredFunction(Name)
        local FirstWord = Name:match("^_*(%a%l*)")
        return FirstWord == nil or table.find(TriggerSearch.IgnoredFirstWords, FirstWord:lower()) ~= nil
    end

    -- Runs a game function the way the game would: in its own thread, so a function that waits cannot hold up
    -- the render loop, and with the identity of a normal game script.
    local IsOwnCall = false

    local function CallGame(Method, Arguments)
        local Worked = true
        IsOwnCall = true
        task.spawn(function()
            local OldIdentity = getthreadidentity and setthreadidentity and getthreadidentity()
            if OldIdentity then
                setthreadidentity(2)
            end
            Worked = pcall(Method, table.unpack(Arguments, 1, Arguments.n))
            if OldIdentity then
                setthreadidentity(OldIdentity)
            end
        end)
        IsOwnCall = false
        return Worked
    end

    local function CallShot(Object, Shot)
        local Method = Object[Shot.Name]
        if type(Method) ~= "function" then
            return false
        end

        local Arguments = table.pack(table.unpack(Shot.Arguments, 1, Shot.Arguments.n))
        if Shot.TakesSelf then
            table.insert(Arguments, 1, Object)
            Arguments.n += 1
        end
        return CallGame(Method, Arguments)
    end

    -- Every known way to pull the trigger through the local fighter, the learned one first.
    local function GetWays(Fighter)
        local Item = Fighter.EquippedItem
        local Ways = {}

        if Learned.Start then
            table.insert(Ways, { Object = Learned.OnFighter and Fighter or Item, Start = Learned.Start, Stop = Learned.Stop })
        end

        for _, Object in { Item, Fighter } do
            local Names = {}
            for Name in CollectMethods(Object) do
                local Kind = not IsIgnoredFunction(Name) and GetShotKind(Name)
                -- The shortest name is the plain action, longer ones are details such as effects.
                if Kind and (not Names[Kind] or #Name < #Names[Kind]) then
                    Names[Kind] = Name
                end
            end
            if Names.Start and Names.Stop then
                table.insert(Ways, {
                    Object = Object,
                    Start = { Name = Names.Start, TakesSelf = true, Arguments = { n = 0 } },
                    Stop = { Name = Names.Stop, TakesSelf = true, Arguments = { n = 0 } },
                })
            end
            if type(Object.Input) == "function" then
                table.insert(Ways, {
                    Object = Object,
                    Start = { Name = "Input", TakesSelf = true, Arguments = { n = 1, TriggerSearch.StartInput } },
                    Stop = { Name = "Input", TakesSelf = true, Arguments = { n = 1, TriggerSearch.StopInput } },
                })
            end
        end

        return Ways
    end

    local function AskForLesson()
        WayConfirmed, WayTried = false, 0
        if not LessonNeeded then
            LessonNeeded = true
            Library:Notify("Triggerbot: shoot once yourself, so it can learn how your gun fires", 8)
        end
    end

    local function UseNextWay(WayCount)
        WayConfirmed, WayTried = false, 0
        WayIndex += 1
        if WayIndex > WayCount then
            WayIndex = 1
            Learned = {}
            AskForLesson()
        end
    end

    local function PressTrigger(Fighter)
        local Ways = GetWays(Fighter)
        for _ = 1, #Ways do
            local Way = Ways[math.min(WayIndex, #Ways)]
            if CallShot(Way.Object, Way.Start) then
                LastTriggerPress = os.clock()
                return function()
                    if Way.Stop then
                        CallShot(Way.Object, Way.Stop)
                    end
                end
            end
            UseNextWay(#Ways)
        end
        AskForLesson()
        return nil
    end

    -- Learning: while it is not known how the gun fires, the functions of the fighter and the held item are
    -- watched. When the player shoots, the first call that speaks of shooting is the one to repeat.
    local Watched = {}
    local WatchedFighter, WatchedItem

    local function NoticeCall(Object, Name, ...)
        local Kind = GetShotKind(Name)
        for Index = 1, select("#", ...) do
            local Argument = select(Index, ...)
            if type(Argument) == "string" then
                Kind = GetShotKind(Argument) or Kind
            end
        end
        if not Kind or (Kind == "Stop" and not Learned.Start) then
            return
        end

        local Slot = Kind == "Stop" and "Stop" or "Start"
        if Learned[Slot] or (Slot == "Stop" and Learned.OnFighter ~= (Object == WatchedFighter)) then
            return
        end

        local TakesSelf = (...) == Object
        Learned[Slot] = {
            Name = Name,
            TakesSelf = TakesSelf,
            Arguments = TakesSelf and table.pack(select(2, ...)) or table.pack(...),
        }
        if Slot == "Start" then
            Learned.OnFighter = Object == WatchedFighter
            WayIndex, WayConfirmed, WayTried = 1, false, 0
            LessonNeeded = false
        end
    end

    function StopLearning()
        for _, Entry in Watched do
            if rawget(Entry.Object, Entry.Name) == Entry.Wrapper then
                rawset(Entry.Object, Entry.Name, Entry.Prior)
            end
        end
        table.clear(Watched)
        WatchedFighter, WatchedItem = nil, nil
    end

    local function WatchObject(Object)
        for Name, Method in CollectMethods(Object) do
            if IsIgnoredFunction(Name) or Name:sub(1, 2) == "__" then
                continue
            end

            local function Wrapper(...)
                if not IsOwnCall then
                    pcall(NoticeCall, Object, Name, ...)
                end
                return Method(...)
            end
            table.insert(Watched, { Object = Object, Name = Name, Prior = rawget(Object, Name), Wrapper = Wrapper })
            rawset(Object, Name, Wrapper)
        end
    end

    local function UpdateLearning(Fighter)
        local Item = Fighter.EquippedItem
        if WayConfirmed or (Learned.Start and Learned.Stop) then
            StopLearning()
        elseif Fighter ~= WatchedFighter or Item ~= WatchedItem then
            StopLearning()
            WatchedFighter, WatchedItem = Fighter, Item
            pcall(WatchObject, Fighter)
            pcall(WatchObject, Item)
        end
    end

    function DescribeShooting(Fighter)
        local Lines = { ("Shooting: %s, lesson needed: %s"):format(
            WayConfirmed and "damage seen" or "no damage seen yet", tostring(LessonNeeded)) }
        for Index, Way in GetWays(Fighter) do
            local Words = { Way.Start.Name }
            for Argument = 1, Way.Start.Arguments.n do
                table.insert(Words, tostring(Way.Start.Arguments[Argument]))
            end
            table.insert(Lines, ("  way %d%s: %s on the %s%s"):format(Index, Index == WayIndex and " (in use)" or "",
                table.concat(Words, " "), Way.Object == Fighter and "fighter" or "item",
                Index == 1 and Learned.Start and ", learned" or ""))
        end
        return table.concat(Lines, "\n")
    end

    function LetGoOfTrigger()
        if ReleaseTrigger then
            ReleaseTrigger()
            ReleaseTrigger = nil
            NextTriggerChange = os.clock() + TriggerSearch.PauseTime
        end
    end

    -- The enemy losing health right after a shot proves that the current way of shooting works.
    local function WatchDamage()
        if WatchedHumanoid and WatchedHumanoid.Health < WatchedHealth then
            WatchedHealth = WatchedHumanoid.Health
            if os.clock() - LastTriggerPress <= TriggerSearch.DamageDelay then
                WayConfirmed = true
                LessonNeeded = false
            end
        end
    end

    local function CountShootTime(Fighter, Humanoid, DeltaTime)
        if Humanoid ~= WatchedHumanoid or Humanoid.Health > WatchedHealth then
            WatchedHumanoid, WatchedHealth = Humanoid, Humanoid.Health
        end
        if not WayConfirmed then
            WayTried += DeltaTime
            if WayTried >= TriggerSearch.TryTime then
                LetGoOfTrigger()
                UseNextWay(#GetWays(Fighter))
            end
        end
    end

    function FindFighter(Player)
        local Loaded, Controller = pcall(GetController, RivalsAim.Fighter)
        if not Loaded then
            return nil
        end

        for _, Value in next, Controller do
            if type(Value) == "table" then
                if rawget(Value, "Player") == Player then
                    return Value
                end
                for Key, Inner in next, Value do
                    if type(Inner) == "table" and (Key == Player or rawget(Inner, "Player") == Player) then
                        return Inner
                    end
                end
            end
        end
        return nil
    end

    -- The held weapon comes from the enemy's fighter. Without it, a model named after the weapon is looked for in
    -- the enemy's character and among the view models that carry the enemy's name.
    local function IsHolding(Player, Character, Weapon)
        local Fighter = FindFighter(Player)
        local Item = Fighter and Fighter.EquippedItem
        if type(Item) == "table" then
            local Info = type(Item.Info) == "table" and Item.Info or {}
            for _, Name in { Item.Name, Info.Name } do
                if type(Name) == "string" then
                    return SimplifyName(Name) == Weapon
                end
            end
        end

        for _, Child in Character:GetChildren() do
            if SimplifyName(Child.Name):find(Weapon, 1, true) then
                return true
            end
        end
        local ViewModels = workspace:FindFirstChild(RivalsAim.ViewModels)
        for _, Child in ViewModels and ViewModels:GetChildren() or {} do
            if Child.Name:find(Player.Name, 1, true) and SimplifyName(Child.Name):find(Weapon, 1, true) then
                return true
            end
        end
        return false
    end

    local function GetPlayerFromPart(Part)
        local Model = Part:FindFirstAncestorOfClass("Model")
        while Model do
            local Player = Players:GetPlayerFromCharacter(Model)
            if Player then
                return Player, Model
            end
            Model = Model:FindFirstAncestorOfClass("Model")
        end
        return nil
    end

    -- What the crosshair is on. The ray goes on behind hats, hair and invisible zones.
    local function GetCrosshairTarget(Camera)
        local Params = CreateSightParams()
        local Ignored = Params.FilterDescendantsInstances

        for _ = 1, TriggerSearch.MaxSkippedParts do
            local Hit = workspace:Raycast(Camera.CFrame.Position, Camera.CFrame.LookVector * TriggerSearch.Range, Params)
            if not Hit then
                return nil
            end

            local Player, Character = GetPlayerFromPart(Hit.Instance)
            if not Player and not IsSeeThrough(Hit.Instance) then
                return nil
            elseif Player and not Hit.Instance:FindFirstAncestorOfClass("Accessory") then
                return Player, Character, Hit.Instance
            end

            table.insert(Ignored, Hit.Instance)
            Params.FilterDescendantsInstances = Ignored
        end
        return nil
    end

    -- Returns the reason to hold fire, or nil, the hit area and the enemy's humanoid when the shot is good.
    local function CheckTriggerTarget(Camera)
        local Player, Character, Part = GetCrosshairTarget(Camera)
        if not Player or not GetLivingCharacter(Player) then
            return "Ready"
        end

        local Members, DuelReadable = GetDuelMembers()
        local Relation = GetRelation(Player, Members, DuelReadable)
        if not Relation or (Toggles.TriggerTeamCheck.Value and Relation ~= "Enemy") then
            return Relation == "Teammate" and "Teammate, not shooting" or "Ready"
        end

        if Toggles.TriggerAntiKatana.Value and IsHolding(Player, Character, TriggerSearch.Katana) then
            return "Katana, not shooting"
        end
        if Toggles.TriggerAntiShield.Value and IsHolding(Player, Character, TriggerSearch.RiotShield) then
            local Root = Character.HumanoidRootPart
            if Root.CFrame.LookVector:Dot(Camera.CFrame.Position - Root.Position) > 0 then
                return "Riot Shield, not shooting"
            end
        end

        local IsHead = SimplifyName(Part.Name):find("head", 1, true) ~= nil
        return nil, IsHead and "head" or "body", Character:FindFirstChildOfClass("Humanoid")
    end

    function UpdateTriggerbot(Camera, DeltaTime)
        if not Toggles.TriggerEnabled.Value or Library.Toggled or IsPanelOpen or not GetLivingCharacter(LocalPlayer)
            or (not Library.IsMobile and isrbxactive and not isrbxactive()) then
            LetGoOfTrigger()
            if not Toggles.TriggerEnabled.Value then
                StopLearning()
            end
            return
        end

        local Loaded, Controller = pcall(GetController, RivalsAim.Fighter)
        if not Loaded then
            Library:Notify("Triggerbot is off: " .. tostring(Controller), 8)
            Toggles.TriggerEnabled:SetValue(false)
            return
        end

        local Fighter = Controller.LocalFighter
        if type(Fighter) ~= "table" or not IsHoldingGun(Fighter) then
            LetGoOfTrigger()
            StopLearning()
            SetTriggerStatus("Waiting for a gun")
            return
        end

        WatchDamage()
        local HoldFire, Area, Humanoid = CheckTriggerTarget(Camera)
        SetTriggerStatus(LessonNeeded and "Shoot once yourself, so it can learn how your gun fires"
            or HoldFire or "Shooting the " .. Area)
        if not HoldFire then
            CountShootTime(Fighter, Humanoid, DeltaTime)
        end
        UpdateLearning(Fighter)

        if ReleaseTrigger then
            if HoldFire or os.clock() >= NextTriggerChange then
                LetGoOfTrigger()
            end
        elseif not HoldFire and os.clock() >= NextTriggerChange then
            ReleaseTrigger = PressTrigger(Fighter)
            NextTriggerChange = os.clock() + TriggerSearch.HoldTime
        end
    end

    Toggles.TriggerEnabled:OnChanged(function()
        LetGoOfTrigger()
        StopLearning()
        SetTriggerStatus("Ready")
    end)
end

--// FOV circles \\--
do
    -- DeviceSafeInsets gives the overlay the same origin as Camera:WorldToViewportPoint.
    local FovGui = Instance.new("ScreenGui")
    FovGui.Name = "FovCircles"
    FovGui.ResetOnSpawn = false
    FovGui.DisplayOrder = 1
    FovGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
    ParentGui(FovGui)

    local function CreateCircle()
        local Circle = Instance.new("Frame")
        Circle.AnchorPoint = Vector2.new(0.5, 0.5)
        Circle.Position = UDim2.fromScale(0.5, 0.5)
        Circle.BorderSizePixel = 0
        Circle.Visible = false
        Circle.Parent = FovGui

        local Corner = Instance.new("UICorner")
        Corner.CornerRadius = UDim.new(1, 0)
        Corner.Parent = Circle

        local Outline = Instance.new("UIStroke")
        Outline.Thickness = 1
        Outline.Parent = Circle

        return { Frame = Circle, Outline = Outline }
    end

    local Circles = { Silent = CreateCircle(), Aimbot = CreateCircle() }

    local function UpdateCircles()
        for Prefix, Circle in Circles do
            Circle.Frame.Visible = Toggles[Prefix .. "Enabled"].Value and Toggles[Prefix .. "ShowFov"].Value
            if Circle.Frame.Visible then
                local Diameter = Options[Prefix .. "Radius"].Value * 2
                Circle.Frame.Size = UDim2.fromOffset(Diameter, Diameter)
                Circle.Frame.BackgroundColor3 = Options[Prefix .. "FillColor"].Value
                Circle.Frame.BackgroundTransparency = Toggles[Prefix .. "FillFov"].Value
                    and Options[Prefix .. "FillTransparency"].Value / 100 or 1
                Circle.Outline.Color = Options[Prefix .. "FovColor"].Value
            end
        end
    end

    -- Runs right after the game's camera script, so the aimbot has the last word on the camera.
    local AimBinding = Config.Title .. "Aim"
    RunService:BindToRenderStep(AimBinding, Enum.RenderPriority.Camera.Value + 1, function(DeltaTime)
        UpdateSilentAim()
        UpdateAimbot(workspace.CurrentCamera, DeltaTime)
        UpdateTriggerbot(workspace.CurrentCamera, DeltaTime)
        UpdateCircles()
    end)

    -- Once more at the very end of the frame, for camera code that runs later than this script.
    local FinalAimBinding = Config.Title .. "FinalAim"
    RunService:BindToRenderStep(FinalAimBinding, Enum.RenderPriority.Last.Value + 2, KeepAim)

    Library:OnUnload(function()
        RunService:UnbindFromRenderStep(AimBinding)
        RunService:UnbindFromRenderStep(FinalAimBinding)
        ReleaseAim()
        LetGoOfTrigger()
        StopLearning()
        StopSilentAim()
        FovGui:Destroy()
    end)
end

--// Visuals tab \\--
local HandsStatus, SkinOptions
do
    local HandsBox = Tabs.Visuals:AddLeftGroupbox("Hands")

    HandsBox:AddToggle("HandsEnabled", {
        Text = "Valorant hands",
        Tooltip = "Replaces the first-person arms, only you can see it",
        Default = false,
    })

    local HandsInfo = HandsBox:AddDependencyBox()
    HandsStatus = HandsInfo:AddLabel("Loading...", true)
    HandsInfo:SetupDependencies({ { Toggles.HandsEnabled, true } })

    local GunBox = Tabs.Visuals:AddLeftGroupbox("Gun type")

    GunBox:AddToggle("GunStyleEnabled", {
        Text = "Gun type",
        Tooltip = "Changes the gun in your hands, works with any skin",
        Default = false,
    })

    local GunOptions = GunBox:AddDependencyBox()
    GunOptions:AddDropdown("GunMaterial", {
        Text = "Type",
        Values = {
            "ForceField", "Neon", "Glass", "SmoothPlastic", "Plastic", "Metal", "CorrodedMetal", "DiamondPlate", "Foil",
            "Ice", "Marble", "Granite", "Slate", "Concrete", "Brick", "Wood", "WoodPlanks", "Fabric", "Sand", "Grass",
        },
        Default = 1,
    })
    GunOptions:AddLabel("Color"):AddColorPicker("GunColor", {
        Title = "Gun color",
        Default = Color3.fromRGB(170, 0, 255),
    })
    GunOptions:AddSlider("GunTransparency", {
        Text = "Transparency",
        Default = 0,
        Min = 0,
        Max = 100,
        Rounding = 0,
        Suffix = "%",
    })
    GunOptions:SetupDependencies({ { Toggles.GunStyleEnabled, true } })

    local SkinBox = Tabs.Visuals:AddLeftGroupbox("Skin changer")

    SkinBox:AddToggle("SkinsEnabled", {
        Text = "Skin changer",
        Tooltip = "All skins for every gun, only you can see them",
        Default = false,
    })

    SkinOptions = SkinBox:AddDependencyBox()
end

--// Arm finder \\--
local ArmParts, StartArmFinder, StopArmFinder, GetModel, FindArms, DescribeNearbyParts
do
    ArmParts = {}
    local ArmConnections = {}

    local function WatchPart(Instance)
        if Instance:IsA("BasePart") then
            local Key = Instance.Name:lower():gsub("%A", "")
            ArmParts[Instance] = ArmSearch.Names[Key]
        end
    end

    function StartArmFinder()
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

    function StopArmFinder()
        for _, Connection in ArmConnections do
            Connection:Disconnect()
        end
        table.clear(ArmConnections)
        table.clear(ArmParts)
    end

    function GetModel(Part)
        return Part:FindFirstAncestorOfClass("Model") or Part.Parent
    end

    -- The game's view model folder wins over anything else nearby, such as a dummy standing next to the player.
    function FindArms(CameraPosition)
        local ViewModels = workspace:FindFirstChild(RivalsAim.ViewModels)
        local Best, BestDistance, BestInFolder = nil, math.huge, false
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

            local InFolder = ViewModels ~= nil and Part:IsDescendantOf(ViewModels)
            if (InFolder and not BestInFolder) or (InFolder == BestInFolder and Distance < BestDistance) then
                Best, BestDistance, BestInFolder = Group, Distance, InFolder
            end
        end

        return Best or {}
    end

    function DescribeNearbyParts()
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
end

--// First-person view \\--
local CurrentArms, SetViewUser
do
    local ViewBinding = Config.Title .. "View"
    local ViewUsers = {}
    CurrentArms = {}
    local LastArmSearch = 0
    local ArmsMissingSince
    local MissingArmsDelay = 5

    local function WarnAboutMissingArms()
        if next(CurrentArms) or ArmsMissingSince == false then
            ArmsMissingSince = false
            return
        end

        ArmsMissingSince = ArmsMissingSince or os.clock()
        if os.clock() - ArmsMissingSince >= MissingArmsDelay then
            ArmsMissingSince = false
            Library:Notify("No first-person arms found yet. Hold a weapon, then use Copy debug info in Settings", 8)
        end
    end

    local function UpdateView()
        local Camera = workspace.CurrentCamera
        if os.clock() - LastArmSearch >= ArmSearch.Interval then
            LastArmSearch = os.clock()
            CurrentArms = FindArms(Camera.CFrame.Position)
            WarnAboutMissingArms()
        end

        for _, Update in ViewUsers do
            Update(Camera)
        end
    end

    -- The hands and the gun look share one arm search, which only runs while at least one of them is on.
    function SetViewUser(Name, Update)
        local WasActive = next(ViewUsers) ~= nil
        ViewUsers[Name] = Update
        local IsActive = next(ViewUsers) ~= nil

        if IsActive and not WasActive then
            StartArmFinder()
            -- After every other render step, so the hands copy the finished pose of this frame.
            RunService:BindToRenderStep(ViewBinding, Enum.RenderPriority.Last.Value + 1, UpdateView)
        elseif WasActive and not IsActive then
            RunService:UnbindFromRenderStep(ViewBinding)
            StopArmFinder()
            CurrentArms = {}
            LastArmSearch = 0
            ArmsMissingSince = nil
        end
    end
end

--// Valorant hands \\--
local HandMeshProblem, HandsStatusText
do
    local HandModel
    local HandParts = {}
    local HiddenArms = {}
    local VisibleArms = setmetatable({}, { __mode = "k" })
    local WedgeThickness = 0.004
    local RebuildTolerance = 0.05
    local HandEnds = setmetatable({}, { __mode = "k" })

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

    local function LoadHandMeshes()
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

        -- Only a confirmed success counts. Some executors hand out an id that Roblox then never loads.
        local Confirmed, Problem = 0, nil
        ContentProvider:PreloadAsync(Meshes, function(ContentId, Status)
            if Status == Enum.AssetFetchStatus.Success then
                Confirmed += 1
            else
                Problem = ("Roblox could not load %s (%s)"):format(tostring(ContentId), Status.Name)
            end
        end)
        if Problem or Confirmed == 0 then
            error(Problem or "Roblox did not confirm the mesh files", 0)
        end

        return { Kind = "Mesh", Ids = Ids }
    end

    local function LoadHandTriangles()
        local Data = HttpService:JSONDecode(game:HttpGet(HandAssets.Url .. HandAssets.LowPoly))
        if type(Data) ~= "table" or type(Data.Vertices) ~= "table" or type(Data.Triangles) ~= "table"
            or type(Data.Colors) ~= "table" or #Data.Colors == 0 or #Data.Triangles ~= #Data.Colors * 3 then
            error("the simple hand model is damaged", 0)
        end
        return { Kind = "Parts", Data = Data }
    end

    local function CreateHiddenPart(ClassName)
        local Part = Instance.new(ClassName)
        Part.CanCollide = false
        Part.CanQuery = false
        Part.CanTouch = false
        Part.CastShadow = false
        return Part
    end

    local function CreateMeshHand(Side, Scale)
        local Part = CreateHiddenPart("Part")
        Part.Name = "ValorantHand" .. Side
        Part.Anchored = true
        Part.Size = Vector3.new(Scale / 4, Scale, Scale / 4)

        local Mesh = Instance.new("SpecialMesh")
        Mesh.MeshType = Enum.MeshType.FileMesh
        Mesh.MeshId = HandModel.Ids[("jett_%s_grip.mesh"):format(Side:lower())]
        Mesh.TextureId = HandModel.Ids[HandAssets.Texture]
        Mesh.Scale = Vector3.new(Scale, Scale, Scale)
        Mesh.Parent = Part

        return { Root = Part, Scale = Scale, Visible = { Part } }
    end

    -- Any triangle is two right-angled ones, and a thin wedge part is a right-angled triangle.
    -- Returns the local frame and size of both wedges.
    local function SplitTriangle(A, B, C, Thickness)
        local AB, AC, BC = B - A, C - A, C - B
        local LengthAB, LengthAC, LengthBC = AB:Dot(AB), AC:Dot(AC), BC:Dot(BC)
        if LengthAB > LengthAC and LengthAB > LengthBC then
            A, C = C, A
        elseif LengthAC > LengthBC and LengthAC > LengthAB then
            A, B = B, A
        end
        AB, AC, BC = B - A, C - A, C - B

        local Right = AC:Cross(AB).Unit
        local Up = BC:Cross(Right).Unit
        local Back = BC.Unit
        local Height = math.abs(AB:Dot(Up))

        return {
            {
                Frame = CFrame.fromMatrix((A + B) / 2, Right, Up, Back),
                Size = Vector3.new(Thickness, Height, math.abs(AB:Dot(Back))),
            },
            {
                Frame = CFrame.fromMatrix((A + C) / 2, -Right, Up, -Back),
                Size = Vector3.new(Thickness, Height, math.abs(AC:Dot(Back))),
            },
        }
    end

    -- Every wedge is welded to one anchored root, so moving the root moves the whole hand.
    local function CreatePartsHand(Side, Scale)
        local Root = CreateHiddenPart("Part")
        Root.Name = "ValorantHand" .. Side
        Root.Anchored = true
        Root.Transparency = 1
        Root.Size = Vector3.new(0.05, 0.05, 0.05)

        local Data = HandModel.Data
        local Mirror = Side == "Left" and -1 or 1
        local function GetVertex(Index)
            local First = (Data.Triangles[Index] - 1) * 3
            return Vector3.new(Data.Vertices[First + 1] * Mirror, Data.Vertices[First + 2], Data.Vertices[First + 3]) * Scale
        end

        local Visible = {}
        for Index, Hex in Data.Colors do
            local First = (Index - 1) * 3
            local Color = Color3.fromHex(Hex)
            for _, Half in SplitTriangle(GetVertex(First + 1), GetVertex(First + 2), GetVertex(First + 3), WedgeThickness * Scale) do
                if Half.Size.Y > 0.001 and Half.Size.Z > 0.001 then
                    local Wedge = CreateHiddenPart("WedgePart")
                    Wedge.Massless = true
                    Wedge.Material = Enum.Material.SmoothPlastic
                    Wedge.Color = Color
                    Wedge.Size = Half.Size

                    local Weld = Instance.new("Weld")
                    Weld.Part0 = Root
                    Weld.Part1 = Wedge
                    Weld.C0 = Half.Frame
                    Weld.Parent = Wedge

                    Wedge.Parent = Root
                    table.insert(Visible, Wedge)
                end
            end
        end

        return { Root = Root, Scale = Scale, Visible = Visible }
    end

    local function GetHand(Side, Scale)
        local Hand = HandParts[Side]
        if Hand and math.abs(Hand.Scale - Scale) > Scale * RebuildTolerance then
            Hand.Root:Destroy()
            Hand = nil
        end
        if not Hand then
            Hand = (HandModel.Kind == "Mesh" and CreateMeshHand or CreatePartsHand)(Side, Scale)
            Hand.Transparency = 0
            HandParts[Side] = Hand
        end
        return Hand
    end

    -- Sleeves and gloves can be separate parts under the arm, so everything below it is hidden too.
    local function HideArm(Arm)
        local Hidden = HiddenArms[Arm] or {}
        HiddenArms[Arm] = Hidden

        local function Hide(Object)
            if Object:IsA("BasePart") or Object:IsA("Decal") then
                if Hidden[Object] == nil then
                    Hidden[Object] = Object.LocalTransparencyModifier
                end
                Object.LocalTransparencyModifier = 1
            end
        end

        Hide(Arm)
        for _, Object in Arm:GetDescendants() do
            Hide(Object)
        end
    end

    local function ShowArm(Arm)
        for Object, Original in HiddenArms[Arm] do
            Object.LocalTransparencyModifier = Original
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

    local function GetHandFrame(Arm, LookVector)
        local Axis, Back, Length = GetArmAxis(Arm)
        local Direction = Axis * GetHandEnd(Arm, Axis, LookVector)
        local Up = -Direction

        return CFrame.fromMatrix(Arm.Position, Up:Cross(Back), Up, Back), Length
    end

    -- The game makes the arms transparent while scoped, and the hands follow that. An arm that was never
    -- visible is only a holder for other parts, so its transparency says nothing.
    local function GetArmTransparency(Arm)
        if Arm.Transparency < 1 then
            VisibleArms[Arm] = true
        end
        return VisibleArms[Arm] and Arm.Transparency or 0
    end

    local function UpdateHand(Side, Arm, Camera)
        local Frame, Scale = GetHandFrame(Arm, Camera.CFrame.LookVector)
        local Hand = GetHand(Side, Scale)
        local Transparency = GetArmTransparency(Arm)

        if Hand.Transparency ~= Transparency then
            Hand.Transparency = Transparency
            for _, Part in Hand.Visible do
                Part.Transparency = Transparency
            end
        end
        Hand.Root.CFrame = Frame
        Hand.Root.Parent = Camera
        HideArm(Arm)
    end


    local function SetHandsStatus(Text)
        if HandsStatusText ~= Text then
            HandsStatusText = Text
            HandsStatus:SetText(Text)
        end
    end

    local function UpdateHands(Camera)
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
                HandParts[Side].Root.Parent = nil
            end
        end

        if next(CurrentArms) then
            SetHandsStatus(HandModel.Kind == "Mesh" and "Working" or "Working, simple model")
        else
            SetHandsStatus("Waiting for a weapon in first person")
        end
    end

    local function ClearHands()
        for _, Hand in HandParts do
            Hand.Root:Destroy()
        end
        table.clear(HandParts)
    end

    local function StopHands()
        SetViewUser("Hands", nil)
        for Arm in HiddenArms do
            ShowArm(Arm)
        end
        ClearHands()
    end

    -- The simple model is small and is fetched as soon as the script starts, so the hands appear at once.
    -- The detailed one can take many seconds. It loads in the background and then replaces the simple one.
    local SimpleModel, SimpleProblem
    local SimpleLoading, MeshStarted = false, false
    local DetailedModelDelay = 1

    local function LoadSimpleModel()
        if SimpleModel or SimpleLoading then
            return
        end
        SimpleLoading = true
        local Loaded, Result = pcall(LoadHandTriangles)
        if Loaded then
            SimpleModel = Result
        else
            SimpleProblem = Result
        end
        SimpleLoading = false
    end

    local function LoadDetailedModel()
        if MeshStarted then
            return
        end
        MeshStarted = true
        local Loaded, Result = pcall(LoadHandMeshes)
        if Loaded then
            HandModel = Result
            ClearHands()
        else
            HandMeshProblem = Result
            MeshStarted = false
        end
    end

    local StartingHands = false

    local function StartHands()
        if StartingHands then
            return
        end
        StartingHands = true

        if not HandModel then
            task.spawn(LoadSimpleModel)
            while SimpleLoading do
                SetHandsStatus("Loading...")
                task.wait()
            end
            HandModel = HandModel or SimpleModel
        end
        if not HandModel then
            LoadDetailedModel()
        end
        StartingHands = false

        if Library.Unloaded or not Toggles.HandsEnabled.Value then
            return
        elseif not HandModel then
            Library:Notify("Valorant hands: " .. tostring(SimpleProblem), 8)
            Toggles.HandsEnabled:SetValue(false)
            return
        end

        SetViewUser("Hands", UpdateHands)
        -- Some executors stop the game while they download, so the hands are shown first.
        task.delay(DetailedModelDelay, LoadDetailedModel)
    end

    task.spawn(LoadSimpleModel)

    Toggles.HandsEnabled:OnChanged(function()
        if Toggles.HandsEnabled.Value then
            task.spawn(StartHands)
        else
            StopHands()
        end
    end)

    Library:OnUnload(StopHands)
end

--// Gun look \\--
do
    local StyledParts = {}
    local LastGunUpdate = 0

    -- Only the arm's own model and its direct parent are searched. Workspace also counts as a Model for IsA,
    -- so the class is compared exactly to never reach the map.
    local function GetGunParts(Arm)
        local Model = GetModel(Arm)

        for _, Container in { Model, Model.Parent } do
            local Parts = {}
            if Container.ClassName == "Model" or Container.ClassName == "Folder" then
                for _, Part in Container:GetDescendants() do
                    if Part:IsA("BasePart") and not ArmParts[Part]
                        and (Part.Position - Arm.Position).Magnitude <= ArmSearch.MaxDistance then
                        Parts[Part] = true
                    end
                end
            end
            if next(Parts) then
                return Parts
            end
        end

        return {}
    end

    -- Textures cover the material and the color, so they are taken off and kept for later.
    local function SaveLook(Part)
        local Saved = { Properties = { [Part] = { "Material", "MaterialVariant", "Color", "LocalTransparencyModifier" } }, Removed = {} }
        if Part:IsA("MeshPart") then
            table.insert(Saved.Properties[Part], "TextureID")
        elseif Part:IsA("PartOperation") then
            table.insert(Saved.Properties[Part], "UsePartColor")
        end

        for _, Child in Part:GetChildren() do
            if Child:IsA("SurfaceAppearance") or Child:IsA("Decal") then
                table.insert(Saved.Removed, Child)
            elseif Child:IsA("SpecialMesh") then
                Saved.Properties[Child] = { "TextureId", "VertexColor" }
            end
        end

        for Object, Names in Saved.Properties do
            local Values = {}
            for _, Name in Names do
                Values[Name] = Object[Name]
            end
            Saved.Properties[Object] = Values
        end
        StyledParts[Part] = Saved
        return Saved
    end

    local function StyleGunPart(Part, Material, Color, Transparency)
        local Saved = StyledParts[Part] or SaveLook(Part)
        for _, Child in Saved.Removed do
            Child.Parent = nil
        end

        Part.Material = Material
        Part.MaterialVariant = ""
        Part.Color = Color
        -- Added on top of the part's own transparency, so scoping and hidden parts keep working.
        Part.LocalTransparencyModifier = Transparency
        if Part:IsA("MeshPart") then
            Part.TextureID = ""
        elseif Part:IsA("PartOperation") then
            Part.UsePartColor = true
        end
        for Object in Saved.Properties do
            if Object ~= Part then
                Object.TextureId = ""
                Object.VertexColor = Vector3.new(1, 1, 1)
            end
        end
    end

    local function RestoreGunPart(Part)
        local Saved = StyledParts[Part]
        StyledParts[Part] = nil
        for Object, Values in Saved.Properties do
            for Name, Value in Values do
                Object[Name] = Value
            end
        end
        for _, Child in Saved.Removed do
            Child.Parent = Part
        end
    end

    local function UpdateGunLook()
        if os.clock() - LastGunUpdate < ArmSearch.Interval then
            return
        end
        LastGunUpdate = os.clock()

        local Arm = CurrentArms.Right or CurrentArms.Left
        local Parts = Arm and GetGunParts(Arm) or {}
        for Part in StyledParts do
            if not Parts[Part] then
                RestoreGunPart(Part)
            end
        end
        for Part in Parts do
            StyleGunPart(Part, Enum.Material[Options.GunMaterial.Value], Options.GunColor.Value, Options.GunTransparency.Value / 100)
        end
    end

    local function StopGunLook()
        SetViewUser("GunLook", nil)
        for Part in StyledParts do
            RestoreGunPart(Part)
        end
    end

    Toggles.GunStyleEnabled:OnChanged(function()
        if Toggles.GunStyleEnabled.Value then
            SetViewUser("GunLook", UpdateGunLook)
        else
            StopGunLook()
        end
    end)

    local function RefreshGunLook()
        LastGunUpdate = 0
    end
    Options.GunMaterial:OnChanged(RefreshGunLook)
    Options.GunColor:OnChanged(RefreshGunLook)
    Options.GunTransparency:OnChanged(RefreshGunLook)

    Library:OnUnload(StopGunLook)
end

--// Skin catalog \\--
local ModelIndex, EffectIndex, DataTables, Catalog, CatalogInfo, SelectedSkins, ReplacedTemplates, SkinFile
local PairObjects, PairTemplates, FindModule, BuildCatalog
do
    DataTables = {}
    CatalogInfo = {}
    SelectedSkins = {}
    ReplacedTemplates = {}
    SkinFile = Config.Folder .. "/skins.json"

    local function GetAssetRoots()
        return { LocalPlayer:WaitForChild("PlayerScripts"), ReplicatedStorage }
    end

    local function HasEffects(Object)
        for _, ClassName in SkinSearch.EffectClasses do
            if Object:FindFirstChildWhichIsA(ClassName, true) then
                return true
            end
        end
        return false
    end

    local function BuildAssetIndex()
        ModelIndex, EffectIndex = {}, {}

        local function Add(Index, Object)
            Index[Object.Name] = Index[Object.Name] or {}
            table.insert(Index[Object.Name], Object)
        end

        for _, Root in GetAssetRoots() do
            for _, Object in Root:GetDescendants() do
                if Object:IsA("Model") or Object:IsA("Folder") then
                    if Object:FindFirstChildWhichIsA("BasePart", true) then
                        Add(ModelIndex, Object)
                    elseif HasEffects(Object) then
                        Add(EffectIndex, Object)
                    end
                end
            end
        end
    end

    -- Finds which field holds the cosmetic type and which one holds the weapon name.
    local function DetectSkinFields(Entries)
        local TypeCounts = {}
        for _, Entry in Entries do
            if type(Entry) == "table" then
                for Field, Value in Entry do
                    if type(Value) == "string" and Value:lower() == SkinSearch.SkinType then
                        TypeCounts[Field] = (TypeCounts[Field] or 0) + 1
                    end
                end
            end
        end

        local TypeField, SkinCount = nil, 0
        for Field, Count in TypeCounts do
            if Count > SkinCount then
                TypeField, SkinCount = Field, Count
            end
        end
        if not TypeField then
            return nil
        end

        local WeaponCounts = {}
        for Name, Entry in Entries do
            if type(Entry) == "table" and type(Entry[TypeField]) == "string" and Entry[TypeField]:lower() == SkinSearch.SkinType then
                for Field, Value in Entry do
                    if type(Value) == "string" and Value ~= Name and ModelIndex[Value] then
                        WeaponCounts[Field] = (WeaponCounts[Field] or 0) + 1
                    end
                end
            end
        end

        local WeaponField, WeaponCount = nil, 0
        for Field, Count in WeaponCounts do
            if Count > WeaponCount then
                WeaponField, WeaponCount = Field, Count
            end
        end
        if WeaponCount * 2 < SkinCount then
            return nil
        end

        return TypeField, WeaponField, SkinCount
    end

    local function FindSkinTable(Root)
        local Best, BestCount = nil, 0
        local Visited = {}

        local function Visit(Table, Depth)
            if Visited[Table] then
                return
            end
            Visited[Table] = true

            local TypeField, WeaponField, Count = DetectSkinFields(Table)
            if TypeField and Count > BestCount then
                Best, BestCount = { Entries = Table, TypeField = TypeField, WeaponField = WeaponField }, Count
            end
            if Depth < SkinSearch.MaxDepth then
                for _, Value in Table do
                    if type(Value) == "table" then
                        Visit(Value, Depth + 1)
                    end
                end
            end
        end

        Visit(Root, 1)
        return Best
    end

    local function GetAncestors(Object)
        local Ancestors = {}
        while Object do
            table.insert(Ancestors, 1, Object)
            Object = Object.Parent
        end
        return Ancestors
    end

    local function CommonDepth(ObjectA, ObjectB)
        local AncestorsA, AncestorsB = GetAncestors(ObjectA), GetAncestors(ObjectB)
        local Depth = 0
        while AncestorsA[Depth + 1] and AncestorsA[Depth + 1] == AncestorsB[Depth + 1] do
            Depth += 1
        end
        return Depth
    end

    local function FindClosest(Object, Candidates)
        local Best, BestDepth = nil, 0
        for _, Candidate in Candidates do
            local Depth = CommonDepth(Object, Candidate)
            if Depth > BestDepth and not Candidate:IsDescendantOf(Object) and not Object:IsDescendantOf(Candidate) then
                Best, BestDepth = Candidate, Depth
            end
        end
        return Best
    end

    -- A weapon can have several models, for example first and third person. Each one is only paired with a
    -- skin model that is closest to it in the tree, and only if that skin model agrees.
    function PairObjects(Index, Weapon, Skin)
        local Pairs = {}
        for _, WeaponObject in Index[Weapon] or {} do
            local SkinObject = FindClosest(WeaponObject, Index[Skin] or {})
            if SkinObject and FindClosest(SkinObject, Index[Weapon]) == WeaponObject then
                table.insert(Pairs, { Weapon = WeaponObject, Skin = SkinObject })
            end
        end
        return Pairs
    end

    function PairTemplates(Weapon, Skin)
        return PairObjects(ModelIndex, Weapon, Skin)
    end

    -- A table that has an entry for a weapon and for one of its skins describes how things look or sound, because
    -- the weapon's real stats exist only once. The list of cosmetics itself is left alone.
    local function FindDataTables(Root, Found)
        local Visited = { [Found.Entries] = true }

        local function Visit(Table, Depth)
            if Visited[Table] then
                return
            end
            Visited[Table] = true

            for Skin, Entry in Found.Entries do
                local Weapon = type(Entry) == "table" and Entry[Found.WeaponField]
                if Weapon and Weapon ~= Skin and type(rawget(Table, Skin)) == "table" and type(rawget(Table, Weapon)) == "table" then
                    table.insert(DataTables, Table)
                    break
                end
            end
            if Depth < SkinSearch.MaxDepth then
                for _, Value in Table do
                    if type(Value) == "table" then
                        Visit(Value, Depth + 1)
                    end
                end
            end
        end

        Visit(Root, 1)
    end

    function FindModule(Name)
        for _, Root in GetAssetRoots() do
            local Module = Root:FindFirstChild(Name, true)
            if Module and Module:IsA("ModuleScript") then
                return Module
            end
        end
        return nil
    end

    function BuildCatalog()
        local Module = FindModule(SkinSearch.Module)
        if not Module then
            error(SkinSearch.Module .. " was not found. Is this RIVALS?", 0)
        end

        BuildAssetIndex()
        local Cosmetics = RequireGameModule(Module)
        CatalogInfo = { Module = Module, Cosmetics = Cosmetics }

        local Found = type(Cosmetics) == "table" and FindSkinTable(Cosmetics)
        if not Found then
            error("the cosmetics list has an unknown layout", 0)
        end
        CatalogInfo.Found = Found

        DataTables = {}
        FindDataTables(Cosmetics, Found)
        for _, Name in SkinSearch.DataModules do
            local DataModule = FindModule(Name)
            local Loaded, Data = pcall(RequireGameModule, DataModule)
            if DataModule and Loaded and type(Data) == "table" then
                FindDataTables(Data, Found)
            end
        end

        local ByWeapon, Weapons = {}, {}
        local Missing = 0
        for Skin, Entry in Found.Entries do
            local Kind = type(Entry) == "table" and Entry[Found.TypeField]
            if type(Skin) ~= "string" or type(Kind) ~= "string" or Kind:lower() ~= SkinSearch.SkinType then
                continue
            end

            local Weapon = Entry[Found.WeaponField]
            if #PairTemplates(Weapon, Skin) == 0 then
                Missing += 1
                continue
            end
            if not ByWeapon[Weapon] then
                ByWeapon[Weapon] = {}
                table.insert(Weapons, Weapon)
            end
            table.insert(ByWeapon[Weapon], Skin)
        end
        if #Weapons == 0 then
            error("no weapon models with skins were found", 0)
        end

        table.sort(Weapons)
        for _, Skins in ByWeapon do
            table.sort(Skins)
        end
        CatalogInfo.Missing = Missing
        Catalog = { Weapons = Weapons, Skins = ByWeapon }
    end
end

--// Skin changer \\--
local RestoreTemplate, ReplacedData, SetTableEntry, RestoreData, ApplySelectedSkin
do
    -- The game copies a weapon's model whenever it creates that weapon. Swapping the content of the model
    -- it copies from changes the weapon in every match, without touching the game's code.
    function RestoreTemplate(Template)
        local Saved = ReplacedTemplates[Template]
        if not Saved then
            return
        end

        ReplacedTemplates[Template] = nil
        Template:ClearAllChildren()
        for _, Child in Saved.Children do
            Child.Parent = Template
        end
        if Template:IsA("Model") then
            Template.PrimaryPart = Saved.PrimaryPart
        end
    end

    local function ReplaceTemplate(Template, SkinTemplate)
        RestoreTemplate(Template)

        -- Cloned as a whole, because joints between its parts would break if the parts were cloned one by one.
        SkinTemplate.Archivable = true
        local Copy = SkinTemplate:Clone()
        local CopyPrimary = Copy:IsA("Model") and Copy.PrimaryPart or nil
        local Saved = { Children = Template:GetChildren(), PrimaryPart = Template:IsA("Model") and Template.PrimaryPart or nil }

        for _, Child in Saved.Children do
            Child.Parent = nil
        end
        for _, Child in Copy:GetChildren() do
            Child.Parent = Template
        end
        if Template:IsA("Model") then
            Template.PrimaryPart = CopyPrimary
        end

        ReplacedTemplates[Template] = Saved
        Copy:Destroy()
    end

    ReplacedData = {}

    function SetTableEntry(Table, Key, Value)
        local Frozen = table.isfrozen(Table)
        if Frozen then
            if not setreadonly then
                return false
            end
            setreadonly(Table, false)
        end
        rawset(Table, Key, Value)
        if Frozen then
            setreadonly(Table, true)
        end
        return true
    end

    function RestoreData(Weapon)
        for Table, Original in ReplacedData[Weapon] or {} do
            SetTableEntry(Table, Weapon, Original)
        end
        ReplacedData[Weapon] = nil
    end

    local function ReplaceData(Weapon, Skin)
        local Replaced = {}
        for _, Table in DataTables do
            local Original, Data = rawget(Table, Weapon), rawget(Table, Skin)
            if type(Original) == "table" and type(Data) == "table" and SetTableEntry(Table, Weapon, Data) then
                Replaced[Table] = Original
            end
        end
        ReplacedData[Weapon] = Replaced
    end

    function ApplySelectedSkin(Weapon)
        for _, Index in { ModelIndex, EffectIndex } do
            for _, Object in Index[Weapon] or {} do
                RestoreTemplate(Object)
            end
        end
        RestoreData(Weapon)

        local Skin = SelectedSkins[Weapon]
        if Skin and Toggles.SkinsEnabled.Value then
            for _, Index in { ModelIndex, EffectIndex } do
                for _, Pair in PairObjects(Index, Weapon, Skin) do
                    ReplaceTemplate(Pair.Weapon, Pair.Skin)
                end
            end
            ReplaceData(Weapon, Skin)
        end
    end
end

--// Skin sounds and effects \\--
local ItemHook, StartItemHook, DescribeSkinCoverage, SaveSkins, LoadSkins, ApplyAllSkins, RestoreAllSkins
do
    -- The game builds a weapon from the skin written in its data. Writing the chosen skin there makes the game
    -- load that skin's own sounds, effects and animations, exactly as if it were equipped.
    ItemHook = { Status = "not started", Calls = 0, Changed = 0 }

    local function IsLocalItem(Item)
        local Fighters = ControllerCache[RivalsAim.Fighter]
        local LocalFighter = Fighters and Fighters.LocalFighter

        for _, Value in Item do
            if type(Value) == "table" and (Value == LocalFighter or rawget(Value, "Player") == LocalPlayer
                or rawget(Value, "IsLocalPlayer") == true) then
                return true
            end
        end
        return rawget(Item, "Player") == LocalPlayer
    end

    local function DescribeLayout(Table)
        local Lines = {}
        for Key, Value in Table do
            table.insert(Lines, ("    %s = %s"):format(tostring(Key), type(Value) == "table" and "table" or tostring(Value)))
            if type(Value) == "table" then
                for InnerKey, InnerValue in Value do
                    table.insert(Lines, ("      %s = %s"):format(tostring(InnerKey), tostring(InnerValue)))
                end
            end
        end
        return table.concat(Lines, "\n", 1, math.min(#Lines, 60))
    end

    local function WriteSkin(Item, View)
        ItemHook.Calls += 1
        if type(Item) ~= "table" or type(View) ~= "table" then
            error("the weapon data has an unknown layout", 0)
        elseif not IsLocalItem(Item) then
            return
        end

        ItemHook.Layout = ItemHook.Layout or DescribeLayout(View)
        local Data = View[ItemHook.Keys.Data]
        local Current = type(Data) == "table" and Data[ItemHook.Keys.Name]
        if type(Current) ~= "string" then
            error("the weapon data has an unknown layout", 0)
        end

        local Found = CatalogInfo.Found
        local CurrentEntry = Found.Entries[Current]
        local Weapon = Catalog.Skins[Current] and Current or (type(CurrentEntry) == "table" and CurrentEntry[Found.WeaponField])
        local Skin = Weapon and SelectedSkins[Weapon]
        if not Skin or not Found.Entries[Skin] then
            return
        end

        local Cosmetic = table.clone(Found.Entries[Skin])
        Cosmetic.Name = Skin
        Cosmetic.Seed = Cosmetic.Seed or 1
        Data[ItemHook.Keys.Name] = Skin
        Data[ItemHook.Keys.Skin] = Cosmetic
        ItemHook.Changed += 1
    end

    local function InstallItemHook()
        local Module, EnumModule = FindModule(RivalsItem.Module), FindModule(RivalsItem.EnumModule)
        if not Module or not EnumModule then
            error((Module and RivalsItem.EnumModule or RivalsItem.Module) .. " was not found", 0)
        end

        local Class, Enums = RequireGameModule(Module), RequireGameModule(EnumModule)
        local Original = type(Class) == "table" and rawget(Class, RivalsItem.CreateView)
        if type(Original) ~= "function" or type(Enums) ~= "table" or type(Enums.ToEnum) ~= "function" then
            error(RivalsItem.Module .. " has an unknown layout", 0)
        end

        local Keys = {}
        for Key, Name in RivalsItem.Keys do
            Keys[Key] = Enums:ToEnum(Name)
            if Keys[Key] == nil then
                error(RivalsItem.EnumModule .. " has an unknown layout", 0)
            end
        end
        pcall(GetController, RivalsAim.Fighter)

        local function Wrapper(Item, View, ...)
            if Toggles.SkinsEnabled.Value and not Library.Unloaded then
                local Written, Problem = pcall(WriteSkin, Item, View)
                if not Written then
                    ItemHook.Status = tostring(Problem)
                end
            end
            return Original(Item, View, ...)
        end

        if not SetTableEntry(Class, RivalsItem.CreateView, Wrapper) then
            error(RivalsItem.Module .. " cannot be changed by this executor", 0)
        end
        ItemHook.Class, ItemHook.Original, ItemHook.Wrapper, ItemHook.Keys = Class, Original, Wrapper, Keys
        ItemHook.Status = "ready"
    end

    function StartItemHook()
        if not ItemHook.Class then
            local Installed, Problem = pcall(InstallItemHook)
            if not Installed then
                ItemHook.Status = tostring(Problem)
            end
        end
    end

    local function StopItemHook()
        if ItemHook.Class and rawget(ItemHook.Class, RivalsItem.CreateView) == ItemHook.Wrapper then
            SetTableEntry(ItemHook.Class, RivalsItem.CreateView, ItemHook.Original)
        end
        ItemHook.Class, ItemHook.Status = nil, "not started"
    end

    function DescribeSkinCoverage(Weapon, Skin)
        if ItemHook.Status == "ready" then
            return "model, sounds and effects"
        elseif #PairObjects(EffectIndex, Weapon, Skin) > 0 or next(ReplacedData[Weapon] or {}) then
            return "model and some effects"
        end
        return "model only"
    end

    function SaveSkins()
        if HasFileSystem then
            if not isfolder(Config.Folder) then
                makefolder(Config.Folder)
            end
            writefile(SkinFile, HttpService:JSONEncode({ Enabled = Toggles.SkinsEnabled.Value, Skins = SelectedSkins }))
        end
    end

    function LoadSkins()
        if not HasFileSystem or not isfile(SkinFile) then
            return false
        end

        local Decoded, Saved = pcall(HttpService.JSONDecode, HttpService, readfile(SkinFile))
        if not Decoded or type(Saved) ~= "table" then
            return false
        end

        -- Earlier versions saved only the skins, and always applied them.
        for Weapon, Skin in type(Saved.Skins) == "table" and Saved.Skins or Saved do
            if type(Weapon) == "string" and type(Skin) == "string" then
                SelectedSkins[Weapon] = Skin
            end
        end
        return type(Saved.Skins) ~= "table" or Saved.Enabled == true
    end

    function ApplyAllSkins()
        if not next(SelectedSkins) then
            return
        end

        -- Right after joining a match the game may still be loading its modules and models.
        local Problem
        for _ = 1, SkinSearch.Retries do
            if Catalog or Library.Unloaded or not Toggles.SkinsEnabled.Value then
                break
            end
            local Built, Result = pcall(BuildCatalog)
            if not Built then
                Problem = Result
                task.wait(SkinSearch.RetryDelay)
            end
        end
        if Library.Unloaded or not Toggles.SkinsEnabled.Value then
            return
        elseif not Catalog then
            Library:Notify("Saved skins were not applied: " .. tostring(Problem), 8)
            return
        end

        StartItemHook()
        for Weapon, Skin in SelectedSkins do
            if Catalog.Skins[Weapon] and table.find(Catalog.Skins[Weapon], Skin) then
                ApplySelectedSkin(Weapon)
            end
        end
    end

    function RestoreAllSkins()
        StopItemHook()
        for Template in ReplacedTemplates do
            RestoreTemplate(Template)
        end
        for Weapon in ReplacedData do
            RestoreData(Weapon)
        end
    end
end

--// Skin panel \\--
local SkinsWereEnabled
do
    local DefaultSkin = "Default"
    local Panel
    local PanelColors = {
        Back = Color3.new(0, 0, 0),
        Cell = Color3.fromRGB(12, 12, 12),
        Selected = Color3.fromRGB(38, 38, 38),
        Border = Color3.fromRGB(45, 45, 45),
        Text = Color3.new(1, 1, 1),
        Muted = Color3.fromRGB(150, 150, 150),
    }

    local function CreateElement(ClassName, Properties, Radius)
        local Element = Instance.new(ClassName)
        Element.BorderSizePixel = 0
        for Property, Value in Properties do
            Element[Property] = Value
        end
        if Radius then
            local Corner = Instance.new("UICorner")
            Corner.CornerRadius = UDim.new(0, Radius)
            Corner.Parent = Element
        end
        return Element
    end

    local function AddBorder(Element, Color)
        local Border = Instance.new("UIStroke")
        Border.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
        Border.Color = Color
        Border.Thickness = 1
        Border.Parent = Element
        return Border
    end

    local function CreateButton(Parent, Text, OnClick)
        local Button = CreateElement("TextButton", {
            BackgroundColor3 = PanelColors.Cell,
            AutoButtonColor = true,
            Font = Enum.Font.Code,
            Text = Text,
            TextColor3 = PanelColors.Text,
            TextSize = 14,
            Parent = Parent,
        }, 4)
        Button.Activated:Connect(OnClick)
        return Button
    end

    local function CreateList(Parent, Left, Width)
        return CreateElement("ScrollingFrame", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(Left, 40),
            Size = UDim2.new(0, Width, 1, -48),
            CanvasSize = UDim2.new(),
            ScrollingDirection = Enum.ScrollingDirection.Y,
            ScrollBarThickness = 3,
            ScrollBarImageColor3 = PanelColors.Muted,
            Parent = Parent,
        })
    end

    -- The original parts of a replaced weapon are kept aside, so "Default" still shows the normal look.
    local function GetPictureParts(Weapon, Skin)
        if Skin ~= DefaultSkin then
            return PairTemplates(Weapon, Skin)[1].Skin:GetChildren()
        end

        local Template = PairTemplates(Weapon, Catalog.Skins[Weapon][1])[1].Weapon
        local Saved = ReplacedTemplates[Template]
        return Saved and Saved.Children or Template:GetChildren()
    end

    local function DrawPicture(Viewport, Weapon, Skin)
        Viewport:ClearAllChildren()

        local Model = Instance.new("Model")
        for _, Child in GetPictureParts(Weapon, Skin) do
            local Copy = Child:Clone()
            if Copy then
                Copy.Parent = Model
            end
        end
        for _, Part in Model:GetDescendants() do
            if Part:IsA("BasePart") and ArmSearch.Names[(Part.Name:lower():gsub("%A", ""))] then
                Part:Destroy()
            end
        end
        Model.Parent = Viewport

        -- Seen from its thinnest horizontal side, which is the side view of a gun.
        local Frame, Size = Model:GetBoundingBox()
        local Side = Size.X <= Size.Z and Frame.XVector or Frame.ZVector
        local HalfWidth = math.max(Size.X, Size.Z, 0.1) / 2
        local HalfHeight = math.max(Size.Y, 0.1) / 2

        local Camera = Instance.new("Camera")
        Camera.FieldOfView = 30
        local Slope = math.tan(math.rad(Camera.FieldOfView / 2))
        local Aspect = Viewport.AbsoluteSize.X / math.max(Viewport.AbsoluteSize.Y, 1)
        local Distance = math.max(HalfHeight / Slope, HalfWidth / (Slope * Aspect)) * 1.15 + math.min(Size.X, Size.Z) / 2
        Camera.CFrame = CFrame.lookAt(Frame.Position + Side * Distance, Frame.Position)
        Camera.Parent = Viewport
        Viewport.CurrentCamera = Camera
    end

    local function CreateViewport(Parent, Position, Size)
        return CreateElement("ViewportFrame", {
            BackgroundTransparency = 1,
            Position = Position,
            Size = Size,
            LightColor = Color3.new(1, 1, 1),
            Ambient = Color3.fromRGB(190, 190, 190),
            Parent = Parent,
        })
    end

    local PicturesPerFrame = 2
    local CellHeight, CellGap = 78, 6
    local PictureRuns = {}

    local function FillList(List, Columns, Names, GetPicture, OnClick)
        for _, Child in List:GetChildren() do
            Child:Destroy()
        end

        local CellWidth = math.floor((List.Size.X.Offset - 8 - CellGap * (Columns - 1)) / Columns)
        local Pictures = {}
        for Index, Name in Names do
            local Column, Row = (Index - 1) % Columns, math.floor((Index - 1) / Columns)
            local Cell = CreateButton(List, "", function()
                OnClick(Name)
            end)
            Cell.Name = Name
            Cell.Position = UDim2.fromOffset(2 + Column * (CellWidth + CellGap), 2 + Row * (CellHeight + CellGap))
            Cell.Size = UDim2.fromOffset(CellWidth, CellHeight)
            AddBorder(Cell, PanelColors.Border).Name = "Border"

            CreateElement("TextLabel", {
                Name = "Title",
                BackgroundTransparency = 1,
                Position = UDim2.new(0, 4, 1, -20),
                Size = UDim2.new(1, -8, 0, 18),
                Font = Enum.Font.Code,
                Text = Name,
                TextColor3 = PanelColors.Text,
                TextSize = 12,
                TextTruncate = Enum.TextTruncate.AtEnd,
                Parent = Cell,
            })
            CreateElement("Frame", {
                Name = "InUse",
                BackgroundColor3 = PanelColors.Text,
                Position = UDim2.new(1, -12, 0, 6),
                Size = UDim2.fromOffset(6, 6),
                Visible = false,
                Parent = Cell,
            }, 3)
            Pictures[Index] = CreateViewport(Cell, UDim2.fromOffset(4, 4), UDim2.new(1, -8, 1, -24))
        end

        List.CanvasSize = UDim2.fromOffset(0, math.ceil(#Names / Columns) * (CellHeight + CellGap))
        List.CanvasPosition = Vector2.zero

        -- Drawn a few per frame so a long list does not freeze the game.
        local Run = {}
        PictureRuns[List] = Run
        task.spawn(function()
            for Index, Name in Names do
                if Index > 1 and (Index - 1) % PicturesPerFrame == 0 then
                    task.wait()
                end
                if PictureRuns[List] ~= Run or Library.Unloaded then
                    return
                end
                DrawPicture(Pictures[Index], GetPicture(Name))
            end
        end)
    end

    local function MarkList(List, Selected, IsInUse)
        for _, Cell in List:GetChildren() do
            local IsSelected = Cell.Name == Selected
            Cell.BackgroundColor3 = IsSelected and PanelColors.Selected or PanelColors.Cell
            Cell.Border.Color = IsSelected and PanelColors.Text or PanelColors.Border
            Cell.InUse.Visible = IsInUse(Cell.Name)
        end
    end

    local function RefreshPanel()
        MarkList(Panel.WeaponList, Panel.Weapon, function(Name)
            return SelectedSkins[Name] ~= nil
        end)
        MarkList(Panel.SkinList, Panel.Skin, function(Name)
            return (SelectedSkins[Panel.Weapon] or DefaultSkin) == Name
        end)
        Panel.Title.Text = Panel.Weapon .. "\n" .. Panel.Skin
    end

    local function SelectSkin(Skin)
        Panel.Skin = Skin
        Panel.Status.Text = ""
        DrawPicture(Panel.Preview, Panel.Weapon, Skin)
        RefreshPanel()
    end

    local function SelectWeapon(Weapon)
        Panel.Weapon = Weapon

        local Names = { DefaultSkin }
        table.move(Catalog.Skins[Weapon], 1, #Catalog.Skins[Weapon], 2, Names)
        FillList(Panel.SkinList, 2, Names, function(Skin)
            return Weapon, Skin
        end, SelectSkin)
        SelectSkin(table.find(Names, SelectedSkins[Weapon]) and SelectedSkins[Weapon] or DefaultSkin)
    end

    local function ConfirmSkin()
        SelectedSkins[Panel.Weapon] = Panel.Skin ~= DefaultSkin and Panel.Skin or nil
        StartItemHook()
        ApplySelectedSkin(Panel.Weapon)
        SaveSkins()
        RefreshPanel()
        Panel.Status.Text = Panel.Skin == DefaultSkin and "Normal look set. Respawn to see it"
            or ("Set: %s. Respawn to see it"):format(DescribeSkinCoverage(Panel.Weapon, Panel.Skin))
    end

    local function ClosePanel()
        Panel.Gui.Enabled = false
        IsPanelOpen = false
        if not Library.Toggled then
            task.spawn(Library.Toggle, Library)
        end
    end

    local function CreatePanel()
        local Gui = Instance.new("ScreenGui")
        Gui.Name = "SkinPanel"
        Gui.ResetOnSpawn = false
        Gui.DisplayOrder = 1001
        Gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
        Gui.Enabled = false
        ParentGui(Gui)

        local FreeHeight = ScreenHeight - TopInset.Y - BottomInset.Y
        local Back = CreateElement("Frame", {
            Name = "Back",
            Active = true,
            BackgroundColor3 = PanelColors.Back,
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(620, math.clamp(FreeHeight - 10, 220, 460)),
            Parent = Gui,
        }, 8)
        AddBorder(Back, PanelColors.Border)

        CreateElement("TextLabel", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(14, 0),
            Size = UDim2.new(1, -70, 0, 38),
            Font = Enum.Font.Code,
            Text = "SKIN CHANGER",
            TextColor3 = PanelColors.Text,
            TextSize = 18,
            TextXAlignment = Enum.TextXAlignment.Left,
            Parent = Back,
        })

        local Close = CreateButton(Back, "X", ClosePanel)
        Close.Position = UDim2.new(1, -38, 0, 5)
        Close.Size = UDim2.fromOffset(30, 28)
        -- Modal frees the mouse while the panel is open in first person.
        Close.Modal = true

        local WeaponList = CreateList(Back, 8, 146)
        local SkinList = CreateList(Back, 162, 256)
        local Preview = CreateViewport(Back, UDim2.fromOffset(426, 40), UDim2.new(1, -434, 1, -178))

        local Title = CreateElement("TextLabel", {
            BackgroundTransparency = 1,
            Position = UDim2.new(0, 426, 1, -134),
            Size = UDim2.new(1, -434, 0, 36),
            Font = Enum.Font.Code,
            Text = "",
            TextColor3 = PanelColors.Text,
            TextSize = 14,
            TextWrapped = true,
            Parent = Back,
        })

        local Confirm = CreateButton(Back, "Confirm", ConfirmSkin)
        AddBorder(Confirm, PanelColors.Text)
        Confirm.Position = UDim2.new(0, 426, 1, -94)
        Confirm.Size = UDim2.new(1, -434, 0, 40)
        Confirm.TextSize = 16

        local Status = CreateElement("TextLabel", {
            BackgroundTransparency = 1,
            Position = UDim2.new(0, 426, 1, -50),
            Size = UDim2.new(1, -434, 0, 42),
            Font = Enum.Font.Code,
            Text = "",
            TextColor3 = PanelColors.Muted,
            TextSize = 12,
            TextWrapped = true,
            Parent = Back,
        })

        Panel = {
            Gui = Gui,
            WeaponList = WeaponList,
            SkinList = SkinList,
            Preview = Preview,
            Title = Title,
            Status = Status,
        }
    end

    local function OpenPanel()
        if not Catalog then
            local Built, Problem = pcall(BuildCatalog)
            if not Built then
                Library:Notify("Skin changer: " .. tostring(Problem) .. ". Use Copy debug info in Settings", 8)
                return
            end
        end

        if not Panel then
            CreatePanel()
            FillList(Panel.WeaponList, 1, Catalog.Weapons, function(Weapon)
                return Weapon, DefaultSkin
            end, SelectWeapon)
            SelectWeapon(Catalog.Weapons[1])
            Panel.Status.Text = CatalogInfo.Missing > 0
                and ("%d skins are hidden because their models are not loaded"):format(CatalogInfo.Missing) or ""
        end

        Panel.Gui.Enabled = true
        IsPanelOpen = true
        if Library.Toggled then
            task.spawn(Library.Toggle, Library)
        end
    end

    SkinOptions:AddButton({
        Text = "Open panel",
        Func = OpenPanel,
    })
    SkinOptions:SetupDependencies({ { Toggles.SkinsEnabled, true } })

    SkinsWereEnabled = LoadSkins()

    Toggles.SkinsEnabled:OnChanged(function()
        SaveSkins()
        if Toggles.SkinsEnabled.Value then
            task.spawn(ApplyAllSkins)
        else
            RestoreAllSkins()
        end
    end)

    Library:OnUnload(function()
        RestoreAllSkins()
        if Panel then
            Panel.Gui:Destroy()
        end
    end)
end

--// Debug info \\--
local CopyDebugInfo
do
    local function DescribeCosmetics()
        if not Catalog then
            local Built, Problem = pcall(BuildCatalog)
            if not Built then
                CatalogInfo.Problem = Problem
            end
        end

        local Lines = { "Cosmetics: " .. (Catalog and #Catalog.Weapons .. " weapons" or tostring(CatalogInfo.Problem)) }
        if CatalogInfo.Module then
            table.insert(Lines, "Module " .. CatalogInfo.Module:GetFullName())
        end
        if type(CatalogInfo.Cosmetics) ~= "table" then
            return table.concat(Lines, "\n")
        end

        for Key, Value in CatalogInfo.Cosmetics do
            local First = type(Value) == "table" and next(Value)
            table.insert(Lines, ("  %s: %s%s"):format(tostring(Key), type(Value), First and ", first key " .. tostring(First) or ""))
        end

        local Found = CatalogInfo.Found
        if Found then
            table.insert(Lines, ("Type field %s, weapon field %s"):format(tostring(Found.TypeField), tostring(Found.WeaponField)))

            local Counts, Examples = {}, {}
            for Name, Entry in Found.Entries do
                if type(Entry) == "table" then
                    local Kind = tostring(Entry[Found.TypeField])
                    Counts[Kind] = (Counts[Kind] or 0) + 1
                    Examples[Kind] = Name
                end
            end
            for Kind, Count in Counts do
                table.insert(Lines, ("  type %s: %d, example %s"):format(Kind, Count, tostring(Examples[Kind])))
                for Field, Value in Found.Entries[Examples[Kind]] do
                    table.insert(Lines, ("    %s = %s"):format(tostring(Field), tostring(Value)))
                end
            end
        end
        table.insert(Lines, ("Skin sounds and effects: %s, weapons seen %d, changed %d"):format(ItemHook.Status, ItemHook.Calls, ItemHook.Changed))
        table.insert(Lines, ItemHook.Layout)
        if Catalog then
            local EffectPairs = 0
            for Weapon, Skins in Catalog.Skins do
                for _, Skin in Skins do
                    EffectPairs += #PairObjects(EffectIndex, Weapon, Skin)
                end
            end
            table.insert(Lines, ("Effect folders %d, data tables %d"):format(EffectPairs, #DataTables))

            local Weapon = Catalog.Weapons[1]
            for _, Pair in PairTemplates(Weapon, Catalog.Skins[Weapon][1]) do
                table.insert(Lines, ("Template %s <- %s"):format(Pair.Weapon:GetFullName(), Pair.Skin:GetFullName()))
            end
        end

        return table.concat(Lines, "\n")
    end

    local function DescribeFighters()
        local Lines = {}
        for _, Name in { RivalsAim.Fighter, RivalsAim.Spectate } do
            local Loaded, Result = pcall(GetController, Name)
            table.insert(Lines, ("%s: %s"):format(Name, Loaded and "found" or tostring(Result)))
        end

        local Fighters = ControllerCache[RivalsAim.Fighter]
        local Fighter = Fighters and Fighters.LocalFighter
        if type(Fighter) == "table" then
            local Item = Fighter.EquippedItem
            local Info = type(Item) == "table" and Item.Info
            table.insert(Lines, ("LocalFighter: GetCameraData is a %s, item type %s"):format(
                type(Fighter.GetCameraData), type(Info) == "table" and tostring(Info.Type) or "unknown"))
        else
            table.insert(Lines, "LocalFighter: " .. type(Fighter))
        end

        table.insert(Lines, ("Hands: %s, mesh problem: %s"):format(tostring(HandsStatusText), tostring(HandMeshProblem)))

        table.insert(Lines, DescribeAimbot())
        local Scripts = LocalPlayer:FindFirstChild("PlayerScripts")
        local Folder = Scripts and Scripts:FindFirstChild(RivalsAim.Controllers)
        local ControllerNames = {}
        for _, Module in Folder and Folder:GetChildren() or {} do
            table.insert(ControllerNames, Module.Name)
        end
        table.insert(Lines, "Controllers: " .. table.concat(ControllerNames, ", "))

        table.insert(Lines, "Triggerbot: " .. TriggerStatusText)
        if type(Fighter) == "table" and type(Fighter.EquippedItem) == "table" then
            table.insert(Lines, DescribeShooting(Fighter))
        end
        for Name, Object in { Fighter = Fighter, Item = type(Fighter) == "table" and Fighter.EquippedItem or nil } do
            local Names = {}
            for Method in CollectMethods(Object) do
                table.insert(Names, Method)
            end
            table.sort(Names)
            table.insert(Lines, ("%s functions: %s"):format(Name, table.concat(Names, ", ", 1, math.min(#Names, 120))))
        end
        for _, Player in Players:GetPlayers() do
            local Other = Player ~= LocalPlayer and FindFighter(Player)
            local Item = Other and Other.EquippedItem
            if type(Item) == "table" then
                table.insert(Lines, ("Enemy fighter found, held item name: %s"):format(tostring(Item.Name)))
                break
            end
        end

        local Members, DuelReadable = GetDuelMembers()
        local Counts = {}
        for _, Player in Players:GetPlayers() do
            local Relation = Player ~= LocalPlayer and (GetRelation(Player, Members, DuelReadable) or "Not in duel")
            if Relation then
                Counts[Relation] = (Counts[Relation] or 0) + 1
            end
        end
        table.insert(Lines, Members and "Duel: found" or "Duel: none")
        for Relation, Count in Counts do
            table.insert(Lines, ("  %s: %d"):format(Relation, Count))
        end

        return table.concat(Lines, "\n")
    end

    function CopyDebugInfo()
        local Report = table.concat({
            "Version " .. tostring(Env.AntiwareVersion),
            DescribeFighters(),
            DescribeCosmetics(),
            DescribeNearbyParts(),
        }, "\n\n")
        local Saved = {}
        if setclipboard then
            setclipboard(Report)
            table.insert(Saved, "clipboard")
        end
        if HasFileSystem then
            writefile(Config.Folder .. "/debug_info.txt", Report)
            table.insert(Saved, Config.Folder .. "/debug_info.txt")
        end
        Library:Notify(#Saved > 0 and "Debug info saved to " .. table.concat(Saved, " and ") or "This executor cannot copy or save text", 5)
    end
end

--// Teleports \\--
do
    local QueueOnTeleport = queue_on_teleport or queueonteleport or (syn and syn.queue_on_teleport)
    local TeleportQueued = false

    local TeleportConnection = LocalPlayer.OnTeleport:Connect(function()
        if TeleportQueued or not QueueOnTeleport or not Toggles.TeleportReload.Value then
            return
        end
        TeleportQueued = true
        QueueOnTeleport(('(getgenv and getgenv() or shared).AntiwareTeleported = true; loadstring(game:HttpGet("%s"))()'):format(Config.ScriptUrl))
    end)

    Library:OnUnload(function()
        TeleportConnection:Disconnect()
    end)
end

--// Settings tab \\--
do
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

    Menu:AddToggle("TeleportReload", {
        Text = "Reload after teleport",
        Tooltip = "Starts the script again when the game moves you to another server",
        Default = true,
    })

    Menu:AddLabel("Menu key"):AddKeyPicker("MenuKeybind", {
        Text = "Menu key",
        Default = Config.MenuKey,
        NoUI = true,
    })
    Library.ToggleKeybind = Options.MenuKeybind

    Menu:AddButton({
        Text = "Copy debug info",
        Tooltip = "Use it in first person with a weapon out",
        Func = CopyDebugInfo,
    })

    Menu:AddButton({
        Text = "Unload",
        DoubleClick = true,
        Func = function()
            Library:Unload()
        end,
    })
end

--// Watermark \\--
do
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
end

--// Themes and configs \\--
do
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
end

--// Mobile layout \\--
do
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
    if Env.AntiwareVersion then
        Library:Notify("Version " .. Env.AntiwareVersion, 5)
    end

    if SkinsWereEnabled then
        Toggles.SkinsEnabled:SetValue(true)
    end
end
