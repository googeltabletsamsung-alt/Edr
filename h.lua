-- main_luna.lua
-- Roku Script (Luna UI version)
-- Converted from Rayfield -> Luna
-- Features: Player Teleport, Movement Mods (Fly, Noclip, Speed), Visual ESP, Click Teleport, Keybinds

-- Services
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer
local mouse = localPlayer:GetMouse()

-- Configuration
local Config = {
    InfiniteJump = false,
    IsFlying = false,
    Noclip = false,
    ESP = false,
    ClickTeleport = false,

    FlySpeed = 100,
    WalkSpeed = 16,

    Keybinds = {
        ToggleFly = Enum.KeyCode.F,
        ToggleNoclip = Enum.KeyCode.V,
    }
}

-- Private variables
local espElements = {}
local flyVelocity = nil
local noclipConnection = nil
local clickTpConnection = nil

-- Load Luna UI
local Luna = loadstring(game:HttpGet("https://raw.githubusercontent.com/ionlyusegithubformcmods/luna/main/ui.lua"))()

-- Create window (adjust keys/config options to match Luna API if needed)
local Window = Luna:CreateWindow({
    Name = "Roku Script - Final",
    Subtitle = "by Roku",
    -- If Luna supports config saving, include fields here; otherwise it's ignored.
    ConfigurationSaving = { Enabled = true, FileName = "RokuScriptFinal" }
})

-- Generic notify helper (attempt to use Luna notify; fallback to a simple messagebox if absent)
local function notify(data)
    -- Expected data: {Title=string, Content=string, Duration=number}
    if Luna.Notify then
        Luna:Notify(data)
    elseif Window.Notify then
        Window:Notify(data)
    else
        -- fallback: simple Roblox Notification via StarterGui (best-effort)
        pcall(function()
            local StarterGui = game:GetService("StarterGui")
            StarterGui:SetCore("SendNotification", {
                Title = data.Title or "Notification",
                Text = data.Content or "",
                Duration = data.Duration or 3
            })
        end)
    end
end

notify({Title = "Roku Script Loaded", Content = "Welcome! All features are available in the UI.", Duration = 6})

-- Character setup
local function setupCharacter(character)
    pcall(function()
        local humanoid = character:WaitForChild("Humanoid")
        humanoid.WalkSpeed = Config.WalkSpeed

        humanoid.StateChanged:Connect(function(_, newState)
            if newState == Enum.HumanoidStateType.Jumping and Config.InfiniteJump then
                humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
            end
        end)
    end)
end

-- Flying
local function setFlying(enabled)
    Config.IsFlying = enabled
    local character = localPlayer.Character
    if not character then return end
    local rootPart = character:FindFirstChild("HumanoidRootPart")
    if not rootPart then return end

    if enabled then
        local attachment = Instance.new("Attachment", rootPart)
        attachment.Name = "RokuFlyAttachment"
        flyVelocity = Instance.new("LinearVelocity", rootPart)
        flyVelocity.Attachment0 = attachment
        flyVelocity.MaxForce = 1e5
        flyVelocity.VectorVelocity = Vector3.new(0,0,0)
    else
        if flyVelocity then
            pcall(function() flyVelocity:Destroy() end)
            flyVelocity = nil
        end
        -- clean up leftover attachment if present
        local att = rootPart:FindFirstChild("RokuFlyAttachment")
        if att then pcall(function() att:Destroy() end) end
    end

    notify({Title = "Flying", Content = enabled and "Enabled" or "Disabled", Duration = 3})
end

-- Noclip
local function setNoclip(enabled)
    Config.Noclip = enabled
    if enabled then
        noclipConnection = RunService.Stepped:Connect(function()
            if not Config.Noclip or not localPlayer.Character then return end
            for _, part in ipairs(localPlayer.Character:GetDescendants()) do
                if part:IsA("BasePart") then
                    part.CanCollide = false
                end
            end
        end)
    else
        if noclipConnection then
            noclipConnection:Disconnect()
            noclipConnection = nil
        end
        -- Try to restore collisions (best-effort)
        if localPlayer.Character then
            for _, part in ipairs(localPlayer.Character:GetDescendants()) do
                if part:IsA("BasePart") then
                    part.CanCollide = true
                end
            end
        end
    end

    notify({Title = "Noclip", Content = enabled and "Enabled" or "Disabled", Duration = 3})
end

-- ESP
local function setESP(enabled)
    Config.ESP = enabled
    if not enabled then
        for player, elements in pairs(espElements) do
            if elements.Billboard and elements.Billboard.Parent then
                pcall(function() elements.Billboard:Destroy() end)
            end
            if elements.Tracer then
                pcall(function() elements.Tracer:Remove() end)
            end
        end
        espElements = {}
    end
    notify({Title = "ESP", Content = enabled and "Enabled" or "Disabled", Duration = 3})
end

-- Click teleport
local function setClickTeleport(enabled)
    Config.ClickTeleport = enabled
    if enabled then
        notify({Title = "Click Teleport", Content = "Enabled. Click to teleport.", Duration = 4})
        clickTpConnection = mouse.Button1Down:Connect(function()
            if not Config.ClickTeleport or not localPlayer.Character then return end
            local rootPart = localPlayer.Character:FindFirstChild("HumanoidRootPart")
            if rootPart and mouse.Hit then
                rootPart.CFrame = CFrame.new(mouse.Hit.Position) * CFrame.new(0, 3, 0)
            end
        end)
    else
        if clickTpConnection then
            clickTpConnection:Disconnect()
            clickTpConnection = nil
        end
        notify({Title = "Click Teleport", Content = "Disabled.", Duration = 2})
    end
end

-- UI Construction (keep tabs: Player / Movement / Visuals)
local PlayerTab = Window:CreateTab("Player")
local TeleportSection = PlayerTab:CreateSection("Teleportation")

-- Dropdown for players
local playerDropdown = TeleportSection:CreateDropdown({
    Name = "Select Player",
    Options = {},
    Default = "",
    Callback = function() end
})

TeleportSection:CreateButton({
    Name = "Teleport to Player",
    Callback = function()
        local sel = playerDropdown:Get() or playerDropdown:GetValue and playerDropdown:GetValue() -- attempt common getter patterns
        local targetName = sel
        if type(sel) == "table" then
            -- some UIs return a table; try to extract a string
            targetName = sel[1] or tostring(sel)
        end

        local targetPlayer = Players:FindFirstChild(targetName)
        if targetPlayer and targetPlayer.Character and localPlayer.Character then
            local rootPart = localPlayer.Character:FindFirstChild("HumanoidRootPart")
            local targetRootPart = targetPlayer.Character:FindFirstChild("HumanoidRootPart")
            if rootPart and targetRootPart then
                rootPart.CFrame = targetRootPart.CFrame * CFrame.new(0, 3, 0)
                notify({Title = "Teleport", Content = "Success!", Duration = 3})
                return
            end
        end
        notify({Title = "Teleport Error", Content = "Could not find player.", Duration = 4})
    end
})

TeleportSection:CreateToggle({
    Name = "Click Teleport Mode",
    Default = false,
    Callback = setClickTeleport
})

-- Movement Tab
local MovementTab = Window:CreateTab("Movement")
local GeneralSection = MovementTab:CreateSection("General")

GeneralSection:CreateSlider({
    Name = "Walk Speed",
    Min = 16,
    Max = 200,
    Default = 16,
    Callback = function(value)
        Config.WalkSpeed = value
        if localPlayer.Character and localPlayer.Character:FindFirstChild("Humanoid") then
            localPlayer.Character.Humanoid.WalkSpeed = value
        end
    end
})

GeneralSection:CreateToggle({
    Name = "Infinite Jump",
    Default = false,
    Callback = function(v)
        Config.InfiniteJump = v
        notify({Title = "Infinite Jump", Content = v and "On" or "Off", Duration = 2})
    end
})

local AirSection = MovementTab:CreateSection("Advanced")
AirSection:CreateSlider({
    Name = "Fly Speed",
    Min = 50,
    Max = 500,
    Default = 100,
    Callback = function(v) Config.FlySpeed = v end
})
AirSection:CreateToggle({
    Name = "Flying",
    Default = false,
    Callback = setFlying
})
AirSection:CreateToggle({
    Name = "Noclip",
    Default = false,
    Callback = setNoclip
})

-- Visuals Tab
local VisualsTab = Window:CreateTab("Visuals")
local ESPSection = VisualsTab:CreateSection("ESP")
ESPSection:CreateToggle({
    Name = "Player ESP",
    Default = false,
    Callback = setESP
})

-- Update loops
RunService.RenderStepped:Connect(function()
    -- Flying motion
    if Config.IsFlying and flyVelocity and localPlayer.Character then
        local head = localPlayer.Character:FindFirstChild("Head")
        if not head then return end

        local moveVector = Vector3.new()
        if UserInputService:IsKeyDown(Enum.KeyCode.W) then moveVector = moveVector + head.CFrame.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.S) then moveVector = moveVector - head.CFrame.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.A) then moveVector = moveVector - head.CFrame.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.D) then moveVector = moveVector + head.CFrame.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.E) then moveVector = moveVector + Vector3.new(0,1,0) end
        if UserInputService:IsKeyDown(Enum.KeyCode.Q) then moveVector = moveVector - Vector3.new(0,1,0) end

        if moveVector.Magnitude > 0 then
            flyVelocity.VectorVelocity = moveVector.Unit * Config.FlySpeed
        else
            flyVelocity.VectorVelocity = Vector3.new(0,0,0)
        end
    end

    -- ESP update
    if Config.ESP then
        local camera = Workspace.CurrentCamera
        if not camera then return end
        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= localPlayer and player.Character and player.Character:FindFirstChild("HumanoidRootPart") then
                local rootPart = player.Character.HumanoidRootPart
                local screenPos, onScreen = camera:WorldToScreenPoint(rootPart.Position)

                if onScreen then
                    if not espElements[player] then espElements[player] = {} end

                    if not espElements[player].Billboard or not espElements[player].Billboard.Parent then
                        local billboard = Instance.new("BillboardGui")
                        billboard.Name = "RokuESP"
                        billboard.Adornee = rootPart
                        billboard.Size = UDim2.new(0, 200, 0, 50)
                        billboard.AlwaysOnTop = true
                        billboard.Parent = player.Character

                        local textLabel = Instance.new("TextLabel", billboard)
                        textLabel.Size = UDim2.new(1, 0, 1, 0)
                        textLabel.BackgroundTransparency = 1
                        textLabel.TextScaled = true
                        espElements[player].Billboard = billboard
                        espElements[player].TextLabel = textLabel
                    end

                    if not espElements[player].Tracer then
                        -- Use Drawing API if available
                        local success, line = pcall(function() return Drawing.new("Line") end)
                        if success and type(line) == "userdata" then
                            espElements[player].Tracer = line
                        else
                            espElements[player].Tracer = nil
                        end
                    end

                    local distance = (camera.CFrame.Position - rootPart.Position).Magnitude
                    if espElements[player].TextLabel then
                        espElements[player].TextLabel.Text = string.format("%s [%.0fm]", player.Name, distance)
                        local ok, color = pcall(function() return player:GetTeamColor().Color end)
                        if ok and color then
                            espElements[player].TextLabel.TextColor3 = color
                        else
                            espElements[player].TextLabel.TextColor3 = Color3.new(1,1,1)
                        end
                    end

                    if espElements[player].Tracer then
                        espElements[player].Tracer.Visible = true
                        espElements[player].Tracer.From = Vector2.new(camera.ViewportSize.X / 2, camera.ViewportSize.Y)
                        espElements[player].Tracer.To = Vector2.new(screenPos.X, screenPos.Y)
                        local ok2, tcolor = pcall(function() return player:GetTeamColor().Color end)
                        if ok2 and tcolor then
                            espElements[player].Tracer.Color = tcolor
                        else
                            espElements[player].Tracer.Color = Color3.new(1,1,1)
                        end
                        espElements[player].Tracer.Thickness = 1
                    end
                else
                    if espElements[player] and espElements[player].Tracer then
                        espElements[player].Tracer.Visible = false
                    end
                end
            end
        end
    end
end)

-- Keybind handling
UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then return end

    if input.KeyCode == Config.Keybinds.ToggleFly then
        setFlying(not Config.IsFlying)
        -- sync UI toggle if possible (best-effort)
        pcall(function() AirSection:SetToggleValue and AirSection:SetToggleValue("Flying", Config.IsFlying) end)
    end
    if input.KeyCode == Config.Keybinds.ToggleNoclip then
        setNoclip(not Config.Noclip)
        pcall(function() AirSection:SetToggleValue and AirSection:SetToggleValue("Noclip", Config.Noclip) end)
    end
end)

-- Keep player list updated
local function updatePlayerList()
    local playerNames = {}
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= localPlayer then
            table.insert(playerNames, player.Name)
        end
    end
    -- Attempt several common dropdown setter patterns for Luna wrappers
    pcall(function()
        if playerDropdown.SetOptions then
            playerDropdown:SetOptions(playerNames)
        elseif playerDropdown.UpdateOptions then
            playerDropdown:UpdateOptions(playerNames)
        elseif playerDropdown.SetItems then
            playerDropdown:SetItems(playerNames)
        end
    end)
end

Players.PlayerAdded:Connect(updatePlayerList)
Players.PlayerRemoving:Connect(function(player)
    if espElements[player] then
        if espElements[player].Billboard and espElements[player].Billboard.Parent then
            pcall(function() espElements[player].Billboard:Destroy() end)
        end
        if espElements[player].Tracer then
            pcall(function() espElements[player].Tracer:Remove() end)
        end
        espElements[player] = nil
    end
    updatePlayerList()
end)

-- Initial setup
localPlayer.CharacterAdded:Connect(setupCharacter)
if localPlayer.Character then
    setupCharacter(localPlayer.Character)
end
updatePlayerList()

-- End of script
