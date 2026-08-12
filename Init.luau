--[[
    __      __          _            _       ______       _   _ _            _____                                       __      _____  
    \ \    / /         (_)          ( )     |  ____|     | | (_) |          / ____|                                      \ \    / /__ \ 
     \ \  / /   _ _ __  ___  ___   _|/ ___  | |__   _ __ | |_ _| |_ _   _  | (___  _ __   __ ___      ___ __   ___ _ __   \ \  / /   ) |
      \ \/ / | | | '_ \| \ \/ / | | | / __| |  __| | '_ \| __| | __| | | |  \___ \| '_ \ / _` \ \ /\ / / '_ \ / _ \ '__|   \ \/ /   / / 
       \  /| |_| | | | | |>  <| |_| | \__ \ | |____| | | | |_| | |_| |_| |  ____) | |_) | (_| |\ V  V /| | | |  __/ |       \  /   / /_ 
        \/  \__, |_| |_|_/_/\_\\__,_| |___/ |______|_| |_|\__|_|\__|\__, | |_____/| .__/ \__,_| \_/\_/ |_| |_|\___|_|        \/   |____|
             __/ |                                                   __/ |        | |                                                   
            |___/                                                   |___/         |_|
]]--

if getgenv().VynixuEntitySpawnerV1 then return getgenv().VynixuEntitySpawnerV1 end

-- \\ Services // --

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

-- \\ Variables // --

local LocalPlayer = Players.LocalPlayer
local CurrentRooms = workspace:WaitForChild("CurrentRooms")

local CONST = {
	DEFAULT = {
		CONFIG = {
			CustomName = "Unknown",
			Model = "rbxassetid://",
			Speed = 100,
			DelayTime = 2,
			HeightOffset = 0,
			CanKill = true,
			KillRange = 50,
			BackwardsMovement = false,
			BreakLights = true,
			FlickerLights = {true, 1},
			Cycles = {Min = 1, Max = 1, WaitTime = 2},
			CamShake = {true, {5, 15, 0.1, 1}, 100},
			Jumpscare = {false, {}},
			CustomDialog = {"You died to who knows what...", "Try again."}
		}
	}
}

local Creator = {
    ActiveEntities = {}
}

-- \\ Functions // --

local function CloneTable(tbl: any): any
    local new = {}
    for key, value in next, tbl do
        if typeof(value) == "table" then
            new[key] = CloneTable(value)
        else
            new[key] = value
        end
    end
    return new
end

local function ApplyConfigDefaults(tbl, defaults)
    local new = CloneTable(tbl)
    for key, value in next, defaults do
        if new[key] == nil then
            if typeof(value) == "table" then
                new[key] = CloneTable(value)
            else
                new[key] = value
            end
        elseif typeof(value) == "table" then
            if typeof(new[key]) ~= "table" then
                new[key] = {}
            end
            new[key] = ApplyConfigDefaults(new[key], value)
        end
    end
    return new
end

function Creator.createEntity(config)
    local newConfig = ApplyConfigDefaults(config, CONST.DEFAULT.CONFIG)
    local entityTable = {
        Config = newConfig,
        Model = nil
    }

    -- Load Model safely
    local asset = entityTable.Config.Model
    if type(asset) == "string" and asset:match("^http") then
        local success, result = pcall(function() return game:GetObjects(asset)[1] end)
        if success then entityTable.Model = result end
    elseif type(asset) == "number" or (type(asset) == "string" and asset:match("^rbxassetid://")) then
        local id = type(asset) == "number" and "rbxassetid://"..asset or asset
        local success, result = pcall(function() return game:GetObjects(id)[1] end)
        if success then entityTable.Model = result end
    else
        entityTable.Model = asset:Clone()
    end
    
    if not entityTable.Model then
        warn("DOORS Spawner: Failed to load entity model.")
        return nil
    end

    entityTable.Model.Name = entityTable.Config.CustomName
    
    -- Assign PrimaryPart if missing
    if not entityTable.Model.PrimaryPart then
        local p = Instance.new("Part")
        p.Size = Vector3.new(2, 2, 2)
        p.Transparency = 1
        p.CanCollide = false
        p.Massless = true
        p.Parent = entityTable.Model
        entityTable.Model.PrimaryPart = p
    end

    return entityTable
end

function Creator.runEntity(entity)
    if not entity or not entity.Model then return end
    local config = entity.Config
    local model = entity.Model
    
    model.Parent = workspace
    table.insert(Creator.ActiveEntities, entity)
    
    local LatestRoom = ReplicatedStorage:WaitForChild("GameData"):WaitForChild("LatestRoom").Value
    local startRoom = workspace.CurrentRooms:FindFirstChild(tostring(LatestRoom - 1)) or workspace.CurrentRooms:FindFirstChild(tostring(LatestRoom))
    if not startRoom then return end

    -- Initial Positioning
    local startNode = startRoom:FindFirstChild("Nodes") and startRoom.Nodes:FindFirstChild("1")
    if startNode then
        model:SetPrimaryPartCFrame(startNode.CFrame + Vector3.new(0, config.HeightOffset, 0))
    else
        model:SetPrimaryPartCFrame(startRoom.Base.CFrame + Vector3.new(0, config.HeightOffset + 3, 0))
    end
    
    -- Jumpscare logic
    local function playJumpscare()
        if not config.Jumpscare[1] then return end
        local jConfig = config.Jumpscare[2]
        
        local sg = Instance.new("ScreenGui")
        sg.IgnoreGuiInset = true
        sg.Parent = game.CoreGui
        
        local img = Instance.new("ImageLabel")
        img.Size = UDim2.new(1, 0, 1, 0)
        img.BackgroundTransparency = 1
        img.Image = jConfig.Image1 or ""
        img.Parent = sg
        
        if jConfig.Sound1 then
            local s1 = Instance.new("Sound")
            s1.SoundId = type(jConfig.Sound1[1]) == "number" and "rbxassetid://"..jConfig.Sound1[1] or jConfig.Sound1[1]
            s1.Volume = jConfig.Sound1[2].Volume or 1
            s1.Parent = sg
            s1:Play()
        end
        
        if jConfig.Flashing and jConfig.Flashing[1] then
            task.spawn(function()
                while sg.Parent do
                    img.ImageColor3 = jConfig.Flashing[2]
                    task.wait(0.05)
                    img.ImageColor3 = Color3.new(1, 1, 1)
                    task.wait(0.05)
                end
            end)
        end
        
        if jConfig.Shake then
            task.spawn(function()
                while sg.Parent do
                    img.Position = UDim2.new(0, math.random(-10, 10), 0, math.random(-10, 10))
                    task.wait(0.02)
                end
            end)
        end
        
        task.wait(jConfig.Tease and math.random(jConfig.Tease.Min, jConfig.Tease.Max) or 2)
        
        if jConfig.Sound2 then
            local s2 = Instance.new("Sound")
            s2.SoundId = type(jConfig.Sound2[1]) == "number" and "rbxassetid://"..jConfig.Sound2[1] or jConfig.Sound2[1]
            s2.Volume = jConfig.Sound2[2].Volume or 1
            s2.Parent = sg
            s2:Play()
        end
        
        if jConfig.Image2 then img.Image = jConfig.Image2 end
        task.wait(2)
        sg:Destroy()
    end
    
    -- Death Execution & Guiding Light Hack
    local function triggerDeath()
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChild("Humanoid")
        
        if hum and hum.Health > 0 then
            local getCons = getconnections or get_signal_cons
            if getCons then
                for _, connection in pairs(getCons(ReplicatedStorage.Bricks.DeathHint.OnClientEvent)) do
                    if connection.Function then
                        debug.setupvalue(connection.Function, 1, config.CustomDialog)
                    end
                end
            end
            
            if ReplicatedStorage:FindFirstChild("GameStats") then
                local stats = ReplicatedStorage.GameStats:FindFirstChild("Player_"..LocalPlayer.Name)
                if stats then stats.Total.DeathCause.Value = config.CustomName end
            end
            
            hum.Health = 0
            playJumpscare()
        end
    end

    -- Flicker Lights Prep
    if config.FlickerLights[1] then
        task.spawn(function()
            for i = 1, config.FlickerLights[2] * 2 do
                for _, room in pairs(workspace.CurrentRooms:GetChildren()) do
                    for _, asset in pairs(room:GetDescendants()) do
                        if asset:IsA("Light") then asset.Enabled = not asset.Enabled end
                    end
                end
                task.wait(0.1)
            end
        end)
    end
    
    -- Camera Shake Loop
    local shakeConnection
    if config.CamShake[1] then
        local camParams = config.CamShake[2]
        shakeConnection = RunService.RenderStepped:Connect(function()
            if LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart") then
                local dist = (model.PrimaryPart.Position - LocalPlayer.Character.HumanoidRootPart.Position).Magnitude
                if dist <= config.CamShake[3] then
                    local shakeVal = math.clamp((config.CamShake[3] - dist) / config.CamShake[3], 0, 1) * camParams[1]
                    local cam = workspace.CurrentCamera
                    cam.CFrame = cam.CFrame * CFrame.Angles(
                        math.rad(math.random(-shakeVal, shakeVal)), 
                        math.rad(math.random(-shakeVal, shakeVal)), 
                        math.rad(math.random(-shakeVal, shakeVal))
                    )
                end
            end
        end)
    end

    -- Kill Aura Loop
    local killConnection
    if config.CanKill then
        killConnection = RunService.Heartbeat:Connect(function()
            if LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart") then
                local dist = (model.PrimaryPart.Position - LocalPlayer.Character.HumanoidRootPart.Position).Magnitude
                if dist <= config.KillRange then
                    local hiding = LocalPlayer.Character:GetAttribute("Hiding")
                    if not hiding then
                        triggerDeath()
                        killConnection:Disconnect()
                    end
                end
            end
        end)
    end

    task.wait(config.DelayTime)

    -- Entity Navigation
    local cycles = math.random(config.Cycles.Min, config.Cycles.Max)
    
    for cycle = 1, cycles do
        local rooms = workspace.CurrentRooms:GetChildren()
        table.sort(rooms, function(a, b) return tonumber(a.Name) < tonumber(b.Name) end)
        
        -- Forward Pathfinding
        for _, room in ipairs(rooms) do
            local nodes = room:FindFirstChild("Nodes")
            if nodes then
                local nodeChildren = nodes:GetChildren()
                table.sort(nodeChildren, function(a, b) return tonumber(a.Name) < tonumber(b.Name) end)
                
                for _, node in ipairs(nodeChildren) do
                    local targetCFrame = node.CFrame + Vector3.new(0, config.HeightOffset, 0)
                    local dist = (model.PrimaryPart.Position - targetCFrame.Position).Magnitude
                    local t = dist / config.Speed
                    
                    local tween = TweenService:Create(model.PrimaryPart, TweenInfo.new(t, Enum.EasingStyle.Linear), {CFrame = targetCFrame})
                    tween:Play()
                    tween.Completed:Wait()
                end
            end
            
            -- Light shattering 
            if config.BreakLights then
                for _, asset in pairs(room:GetDescendants()) do
                    if asset:IsA("Light") then
                        asset:Destroy()
                    elseif asset:IsA("BasePart") and asset.Material == Enum.Material.Neon then
                        asset.Material = Enum.Material.Glass
                        asset.Color = Color3.new(0.3, 0.3, 0.3)
                    end
                end
            end
        end
        
        -- Backwards Movement (Rebound)
        if config.BackwardsMovement and cycle < cycles then
            local reverseRooms = workspace.CurrentRooms:GetChildren()
            table.sort(reverseRooms, function(a, b) return tonumber(a.Name) > tonumber(b.Name) end)
            
            for _, room in ipairs(reverseRooms) do
                local nodes = room:FindFirstChild("Nodes")
                if nodes then
                    local nodeChildren = nodes:GetChildren()
                    table.sort(nodeChildren, function(a, b) return tonumber(a.Name) > tonumber(b.Name) end)
                    
                    for _, node in ipairs(nodeChildren) do
                        local targetCFrame = node.CFrame + Vector3.new(0, config.HeightOffset, 0)
                        local dist = (model.PrimaryPart.Position - targetCFrame.Position).Magnitude
                        
                        local tween = TweenService:Create(model.PrimaryPart, TweenInfo.new(dist / config.Speed, Enum.EasingStyle.Linear), {CFrame = targetCFrame})
                        tween:Play()
                        tween.Completed:Wait()
                    end
                end
            end
        end
        
        if cycle < cycles then task.wait(config.Cycles.WaitTime) end
    end
    
    -- Cleanup sequence
    if shakeConnection then shakeConnection:Disconnect() end
    if killConnection then killConnection:Disconnect() end
    
    local index = table.find(Creator.ActiveEntities, entity)
    if index then
        table.remove(Creator.ActiveEntities, index)
    end
    model:Destroy()
end

getgenv().VynixuEntitySpawnerV1 = Creator
return Creator
nge then
                    local hiding = LocalPlayer.Character:GetAttribute("Hiding")
                    if not hiding then
                        triggerDeath()
                        killConnection:Disconnect()
                    end
                end
            end
        end)
    end

    task.wait(config.DelayTime)

    -- Entity Navigation
    local cycles = math.random(config.Cycles.Min, config.Cycles.Max)
    
    for cycle = 1, cycles do
        local rooms = workspace.CurrentRooms:GetChildren()
        table.sort(rooms, function(a, b) return tonumber(a.Name) < tonumber(b.Name) end)
        
        -- Forward Pathfinding
        for _, room in ipairs(rooms) do
            local nodes = room:FindFirstChild("Nodes")
            if nodes then
                local nodeChildren = nodes:GetChildren()
                table.sort(nodeChildren, function(a, b) return tonumber(a.Name) < tonumber(b.Name) end)
                
                for _, node in ipairs(nodeChildren) do
                    local targetCFrame = node.CFrame + Vector3.new(0, config.HeightOffset, 0)
                    local dist = (model.PrimaryPart.Position - targetCFrame.Position).Magnitude
                    local t = dist / config.Speed
                    
                    local tween = TweenService:Create(model.PrimaryPart, TweenInfo.new(t, Enum.EasingStyle.Linear), {CFrame = targetCFrame})
                    tween:Play()
                    tween.Completed:Wait()
                end
            end
            
            -- Light shattering 
            if config.BreakLights then
                for _, asset in pairs(room:GetDescendants()) do
                    if asset:IsA("Light") then
                        asset:Destroy()
                    elseif asset:IsA("BasePart") and asset.Material == Enum.Material.Neon then
                        asset.Material = Enum.Material.Glass
                        asset.Color = Color3.new(0.3, 0.3, 0.3)
                    end
                end
            end
        end
        
        -- Backwards Movement (Rebound)
        if config.BackwardsMovement and cycle < cycles then
            local reverseRooms = workspace.CurrentRooms:GetChildren()
            table.sort(reverseRooms, function(a, b) return tonumber(a.Name) > tonumber(b.Name) end)
            
            for _, room in ipairs(reverseRooms) do
                local nodes = room:FindFirstChild("Nodes")
                if nodes then
                    local nodeChildren = nodes:GetChildren()
                    table.sort(nodeChildren, function(a, b) return tonumber(a.Name) > tonumber(b.Name) end)
                    
                    for _, node in ipairs(nodeChildren) do
                        local targetCFrame = node.CFrame + Vector3.new(0, config.HeightOffset, 0)
                        local dist = (model.PrimaryPart.Position - targetCFrame.Position).Magnitude
                        
                        local tween = TweenService:Create(model.PrimaryPart, TweenInfo.new(dist / config.Speed, Enum.EasingStyle.Linear), {CFrame = targetCFrame})
                        tween:Play()
                        tween.Completed:Wait()
                    end
                end
            end
        end
        
        if cycle < cycles then task.wait(config.Cycles.WaitTime) end
    end
    
    -- Cleanup sequence
    if shakeConnection then shakeConnection:Disconnect() end
    if killConnection then killConnection:Disconnect() end
    
    local index = table.find(Creator.ActiveEntities, entity)
    if index then
        table.remove(Creator.ActiveEntities, index)
    end
    model:Destroy()
end

getgenv().VynixuEntitySpawnerV1 = Creator
return Creator
