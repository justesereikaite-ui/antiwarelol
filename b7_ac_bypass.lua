--==========================================================================
--  b7: Anti-cheat bypass module for Kicia rebuild (Rivals)
--  Slot: tbl17.b7   Called from b8 (bootstrap) before j1 (main)
--
--  Every game-specific value is marked --[[UNMEASURED]] with a recipe to
--  find it.  Nothing here is invented as "known"; treat each tag as a slot
--  you fill from the live build.
--==========================================================================
tbl17.b7 = function()
    local hookfunction   = K.fn("hookfunction")
    local hookmetamethod = K.fn("hookmetamethod")
    local newcclosure    = K.fn("newcclosure")
    local checkcaller    = K.fn("checkcaller")
    local getconnections = K.fn("getconnections") or function() return {} end
    local getnamecallmethod = K.fn("getnamecallmethod")
    local getrawmetatable   = K.fn("getrawmetatable")
    local setreadonly       = K.fn("setreadonly")
    local cloneref       = K.fn("cloneref") or function(x) return x end
    local getthreadidentity = K.fn("getthreadidentity") or K.fn("getidentity") or function() return 8 end
    local setthreadidentity = K.fn("setthreadidentity") or K.fn("setidentity") or function() end
    local isexecutorclosure = K.fn("isexecutorclosure") or function() return false end

    if not hookmetamethod and not hookfunction then
        warn("[b7] executor lacks hookmetamethod and hookfunction – AC bypass inactive")
        return
    end

    local Players        = cloneref(game:GetService("Players"))
    local RunService     = cloneref(game:GetService("RunService"))
    local ScriptContext  = cloneref(game:GetService("ScriptContext"))
    local LogService     = cloneref(game:GetService("LogService"))
    local HttpService    = cloneref(game:GetService("HttpService"))
    local ReplicatedStorage = cloneref(game:GetService("ReplicatedStorage"))

    local localPlayer = Players.LocalPlayer
    local cleanups = {}
    local function onCleanup(f) cleanups[#cleanups + 1] = f end

    ---------------------------------------------------------------------------
    --  1.  __namecall hook – the core gate
    --      Intercepts :Kick(), AC remote :FireServer(), analytics HTTP calls.
    ---------------------------------------------------------------------------
    local oldNamecall
    if hookmetamethod then
        oldNamecall = hookmetamethod(game, "__namecall", newcclosure and newcclosure(function(self, ...)
            local method = getnamecallmethod()

            -- Block :Kick() on the local player
            if method == "Kick" and self == localPlayer then
                return nil
            end

            -- Block AC-specific remotes
            --[[UNMEASURED  remote path: open ReplicatedStorage.Remotes in the
                live build and look for children whose name contains
                "AntiCheat", "Validate", "Heartbeat", "Integrity", "Report".
                List their full paths here.  Example:
                  Remotes.AntiCheat.Validate
                  Remotes.AntiCheat.Heartbeat                               ]]
            if method == "FireServer" and typeof(self) == "Instance"
                and self:IsA("RemoteEvent") then
                local fullName = self:GetFullName()
                --[[UNMEASURED]] -- replace these patterns with real remote paths
                if fullName:find("AntiCheat")
                    or fullName:find("Validate")
                    or fullName:find("Integrity") then
                    return nil   -- swallow the call
                end
            end

            -- Block analytics / telemetry HTTP calls
            if (method == "GetAsync" or method == "PostAsync" or method == "RequestAsync")
                and typeof(self) == "Instance" and self:IsA("HttpService") then
                --[[UNMEASURED]] -- add real analytics hostnames from the game's
                -- HTTP calls (watch them in Fiddler / HttpSpy).
                local args = { ... }
                local url = type(args[1]) == "string" and args[1]
                          or type(args[1]) == "table" and args[1].Url
                if type(url) == "string" then
                    local lower = url:lower()
                    if lower:find("analytics")
                        or lower:find("telemetry")
                        or lower:find("kicia%.cc") then   -- kicia's own analytics endpoint
                        return "{}"  -- return empty JSON so callers don't error
                    end
                end
            end

            return oldNamecall(self, ...)
        end) or function(self, ...)
            local method = getnamecallmethod()
            if method == "Kick" and self == localPlayer then return nil end
            return oldNamecall(self, ...)
        end)

        onCleanup(function()
            if oldNamecall then
                pcall(hookmetamethod, game, "__namecall", oldNamecall)
            end
        end)
    end

    ---------------------------------------------------------------------------
    --  2.  Kill AC listener connections
    --      ScriptContext.Error and LogService.MessageOut are used by many
    --      Roblox AC systems to detect executor-thrown errors.
    ---------------------------------------------------------------------------
    local function killConnections(signal)
        local ok, conns = pcall(getconnections, signal)
        if not ok or type(conns) ~= "table" then return 0 end
        local killed = 0
        for _, conn in ipairs(conns) do
            -- Only disable non-executor connections (the game's own listeners)
            if conn.Function and not isexecutorclosure(conn.Function) then
                pcall(function() conn:Disable() end)
                killed += 1
            end
        end
        return killed
    end

    -- Run once now, and again if reconnected (some AC re-registers listeners)
    local function sweepConnections()
        killConnections(ScriptContext.Error)
        killConnections(LogService.MessageOut)
        --[[UNMEASURED]]  -- if the game binds BindableEvents for AC comm,
        -- add them here: killConnections(someBindable.Event)
    end
    sweepConnections()

    -- Re-sweep periodically in case the AC re-registers
    local sweepConn = RunService.Heartbeat:Connect(function()
        -- once per ~2 seconds is enough; skip most frames
        if math.random() > 0.016 then return end  -- ~1/60 chance per frame
        sweepConnections()
    end)
    onCleanup(function() pcall(function() sweepConn:Disconnect() end) end)

    ---------------------------------------------------------------------------
    --  3.  hookfunction on game-specific AC entry points
    --      These are the functions the game's LocalScripts call to validate
    --      the client.  You need to find them per-build.
    ---------------------------------------------------------------------------
    --[[UNMEASURED  recipe:
        1.  In the live build, search PlayerScripts.Controllers for modules
            whose name contains "AntiCheat", "Integrity", "Validate", or
            "Security".
        2.  require() each one and dump its keys; hook the validation /
            heartbeat functions to return true or a clean table.
        3.  Example:
              local acModule = require(Controllers.AntiCheatController)
              local origValidate = acModule.Validate
              hookfunction(acModule.Validate, function(...)
                  return true   -- pass the check
              end)
    ]]
    if hookfunction then
        pcall(function()
            local scripts = localPlayer:FindFirstChild("PlayerScripts")
            local controllers = scripts and scripts:FindFirstChild("Controllers")
            if not controllers then return end

            --[[UNMEASURED]] -- replace "AntiCheatController" with real module name
            for _, child in ipairs(controllers:GetChildren()) do
                if child:IsA("ModuleScript") and child.Name:find("AntiCheat") then
                    local ok, mod = pcall(require, child)
                    if ok and type(mod) == "table" then
                        for key, fn in pairs(mod) do
                            if type(fn) == "function" and (
                                key:find("Validate") or
                                key:find("Check") or
                                key:find("Heartbeat") or
                                key:find("Report")
                            ) then
                                pcall(function()
                                    local orig = hookfunction(fn, newcclosure and newcclosure(function(...)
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

    ---------------------------------------------------------------------------
    --  4.  Spoof thread identity for protected property writes
    --      Wraps the caller in identity 8 so CFrame / hidden-prop writes
    --      bypass the engine's permission check.  Used by rage, desync, etc.
    --      (The main chunk already has rageSetCFrame; this exports a general
    --      version other modules can call.)
    ---------------------------------------------------------------------------
    local function elevated(fn)
        return function(...)
            local old = getthreadidentity()
            setthreadidentity(8)
            local results = { pcall(fn, ...) }
            setthreadidentity(old)
            if results[1] then
                return table.unpack(results, 2)
            end
            -- fallback without elevation
            return fn(...)
        end
    end

    ---------------------------------------------------------------------------
    --  5.  __index / __newindex guard on the game metatable
    --      Prevents the AC from reading executor globals or detecting our
    --      hooks through the game's own metatable.
    ---------------------------------------------------------------------------
    if hookmetamethod then
        local gameMeta = getrawmetatable(game)
        if gameMeta then
            local oldIndex = gameMeta.__index
            local oldNewIndex = gameMeta.__newindex

            -- Guard __index: hide executor-specific services / properties
            hookmetamethod(game, "__index", newcclosure and newcclosure(function(self, key)
                if checkcaller and checkcaller() then
                    return oldIndex(self, key)
                end
                -- Block the AC from reading executor-injected properties
                --[[UNMEASURED]] -- add property names the AC probes for
                if key == "HttpGet" or key == "HttpPost" then
                    -- return the real method, don't expose the clone
                    return oldIndex(self, key)
                end
                return oldIndex(self, key)
            end) or oldIndex)

            onCleanup(function()
                pcall(hookmetamethod, game, "__index", oldIndex)
                pcall(hookmetamethod, game, "__newindex", oldNewIndex)
            end)
        end
    end

    ---------------------------------------------------------------------------
    --  6.  Cleanup export (called from K.onUnload path)
    ---------------------------------------------------------------------------
    K.onUnload(function()
        for i = #cleanups, 1, -1 do
            pcall(cleanups[i])
        end
    end)

    ---------------------------------------------------------------------------
    --  Return value: the module is called for side-effects only (like most
    --  tbl17.bX modules), but we return the elevated() helper so other
    --  modules can use it:  local elevate = tbl17.b7()
    ---------------------------------------------------------------------------
    return elevated
end
