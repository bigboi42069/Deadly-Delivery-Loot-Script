local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local VIM = game:GetService("VirtualInputManager")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer

local char = player.Character or player.CharacterAdded:Wait()
local hrp = char:WaitForChild("HumanoidRootPart")

local connections = {}
local buttonConnections = {}
local alive = true
local refreshing = true
autoOpening = false
autoLooting = false
local uiAlive = true
local lootRunId = 0
local fullAutoRunning = false

local lootBtn = nil
local autoOpenBtn = nil
local fullAutoBtn = nil
local triedItems = {}
local isUpdating = false 

local function track(conn)
    table.insert(connections, conn)
    return conn
end

local function trackButton(conn)
    table.insert(buttonConnections, conn)
    return conn
end

local function disconnectAll(list)
    for i = #list, 1, -1 do
        local conn = list[i]
        if conn and conn.Connected then
            conn:Disconnect()
        end
        list[i] = nil
    end
end

local function clearLootButtons(scroll)
    for _, child in ipairs(scroll:GetChildren()) do
        if child:IsA("TextButton") then
            child:Destroy()
        end
    end
    disconnectAll(buttonConnections)
end

local function resetTriedItems()
    triedItems = {}
end

local function isItemTried(lootInstance)
    local path = lootInstance:GetFullName()
    return triedItems[path] == true
end

local function markItemTried(lootInstance)
    local path = lootInstance:GetFullName()
    triedItems[path] = true
end

local function setLootState(state)
    autoLooting = state
    if lootBtn then
        lootBtn.Text = state and "⏹ Stop" or "💰 Auto Loot"
    end
end

local function setOpenState(state)
    autoOpening = state
    if autoOpenBtn then
        autoOpenBtn.Text = state and "⏹ Stop" or "▶ Auto Open"
    end
end

local function setFullAutoState(state, statusText)
    fullAutoRunning = state
    if fullAutoBtn then
        if state then
            fullAutoBtn.Text = statusText or "⏹ Stop"
        else
            fullAutoBtn.Text = "🤖 Full Auto"
        end
    end
end

local function resetOnCharacter()
    autoOpening = false
    autoLooting = false
    fullAutoRunning = false
    lootRunId = lootRunId + 1
    resetTriedItems()
    if lootBtn then
        lootBtn.Text = "💰 Auto Loot"
    end
    if autoOpenBtn then
        autoOpenBtn.Text = "▶ Auto Open"
    end
    if fullAutoBtn then
        fullAutoBtn.Text = "🤖 Full Auto"
    end
end

local function cleanup()
    alive = false
    refreshing = false
    autoOpening = false
    autoLooting = false
    fullAutoRunning = false
    uiAlive = false

    disconnectAll(connections)
    disconnectAll(buttonConnections)

    local old = game.CoreGui:FindFirstChild("LootBoard")
    if old then
        old:Destroy()
    end
end

local function onCharacterAdded(newChar)
    char = newChar
    hrp = newChar:WaitForChild("HumanoidRootPart")
    resetOnCharacter()
end

track(player.CharacterAdded:Connect(onCharacterAdded))

local LootWorld = workspace:WaitForChild("GameSystem"):WaitForChild("Loots"):WaitForChild("World")
local returnPoint = workspace:WaitForChild("电梯"):WaitForChild("FoodGathering")

local oldGui = game.CoreGui:FindFirstChild("LootBoard")
if oldGui then
    oldGui:Destroy()
end

local gui = Instance.new("ScreenGui")
gui.Name = "LootBoard"
gui.Parent = game.CoreGui
gui.IgnoreGuiInset = true
gui.DisplayOrder = 999999
gui.ResetOnSpawn = false

local main = Instance.new("Frame")
main.Parent = gui
main.Size = UDim2.new(0, 260, 0, 428)
main.Position = UDim2.new(0, 20, 0, 150)
main.BackgroundColor3 = Color3.fromRGB(24, 32, 48)
main.BorderSizePixel = 0
main.Active = true
Instance.new("UICorner", main)

main.Selectable = false
main.ClipsDescendants = false
main.ZIndex = 1

local header = Instance.new("Frame", main)
header.Size = UDim2.new(1, 0, 0, 32)
header.BackgroundColor3 = Color3.fromRGB(6, 12, 24)
header.BorderSizePixel = 0
Instance.new("UICorner", header)

header.Active = true
header.Selectable = true
header.ZIndex = 999

local title = Instance.new("TextLabel", header)
title.Size = UDim2.new(1, -20, 1, 0)
title.Position = UDim2.new(0, 10, 0, 0)
title.Text = "📦 Loot List"
title.TextColor3 = Color3.new(1, 1, 1)
title.Font = Enum.Font.GothamBold
title.BackgroundTransparency = 1
title.TextXAlignment = Enum.TextXAlignment.Left

local dragging = false
local dragStart, uiStart

local function beginDrag(input)
    dragging = true
    dragStart = input.Position
    uiStart = main.Position
end

local function endDrag()
    dragging = false
end

local function updateDrag(input)
    if not dragging then return end

    local delta = input.Position - dragStart
    main.Position = UDim2.new(
        uiStart.X.Scale,
        uiStart.X.Offset + delta.X,
        uiStart.Y.Scale,
        uiStart.Y.Offset + delta.Y
    )

    local screen = workspace.CurrentCamera.ViewportSize
    local x = main.AbsolutePosition.X
    local y = main.AbsolutePosition.Y
    local w = main.AbsoluteSize.X
    local h = main.AbsoluteSize.Y

    if x < 0 then main.Position = UDim2.new(0, 0, main.Position.Y.Scale, main.Position.Y.Offset) end
    if y < 0 then main.Position = UDim2.new(main.Position.X.Scale, main.Position.X.Offset, 0, 0) end
    if x + w > screen.X then main.Position = UDim2.new(0, screen.X - w, main.Position.Y.Scale, main.Position.Y.Offset) end
    if y + h > screen.Y then main.Position = UDim2.new(main.Position.X.Scale, main.Position.X.Offset, 0, screen.Y - h) end
end

track(header.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        beginDrag(input)
    end
end))

track(header.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        endDrag()
    end
end))

track(UIS.InputChanged:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
        updateDrag(input)
    end
end))

local scroll = Instance.new("ScrollingFrame", main)
scroll.Position = UDim2.new(0, 10, 0, 40) 
scroll.Size = UDim2.new(1, -19, 0, 168) 
scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
scroll.ScrollBarThickness = 1
scroll.ScrollBarImageColor3 = Color3.fromRGB(255, 255, 255)
scroll.ScrollBarImageTransparency = 0
scroll.BackgroundTransparency = 1
scroll.BorderSizePixel = 0
scroll.ZIndex = 2

local list = Instance.new("UIListLayout", scroll)
list.Padding = UDim.new(0, 4)
list.SortOrder = Enum.SortOrder.LayoutOrder

local filterBtn = Instance.new("TextButton", main)
filterBtn.Size = UDim2.new(1, -20, 0, 38)
filterBtn.Position = UDim2.new(0, 10, 1, -216)
filterBtn.BackgroundColor3 = Color3.fromRGB(64, 128, 255)
filterBtn.TextColor3 = Color3.new(1, 1, 1)
filterBtn.Font = Enum.Font.GothamBold
filterBtn.Text = "Price Filter: ALL"
filterBtn.BorderSizePixel = 0
filterBtn.ZIndex = 3
Instance.new("UICorner", filterBtn)

autoOpenBtn = Instance.new("TextButton", main)
autoOpenBtn.Size = UDim2.new(1, -20, 0, 38)
autoOpenBtn.Position = UDim2.new(0, 10, 1, -174)
autoOpenBtn.BackgroundColor3 = Color3.fromRGB(192, 168, 56)
autoOpenBtn.TextColor3 = Color3.new(1, 1, 1)
autoOpenBtn.Font = Enum.Font.GothamBold
autoOpenBtn.Text = "▶ Auto Open"
autoOpenBtn.BorderSizePixel = 0
autoOpenBtn.ZIndex = 3
Instance.new("UICorner", autoOpenBtn)

lootBtn = Instance.new("TextButton", main)
lootBtn.Size = UDim2.new(1, -20, 0, 38)
lootBtn.Position = UDim2.new(0, 10, 1, -132)
lootBtn.BackgroundColor3 = Color3.fromRGB(64, 160, 64)
lootBtn.TextColor3 = Color3.new(1, 1, 1)
lootBtn.Font = Enum.Font.GothamBold
lootBtn.Text = "💰 Auto Loot"
lootBtn.BorderSizePixel = 0
lootBtn.ZIndex = 3
Instance.new("UICorner", lootBtn)

fullAutoBtn = Instance.new("TextButton", main)
fullAutoBtn.Size = UDim2.new(1, -20, 0, 38)
fullAutoBtn.Position = UDim2.new(0, 10, 1, -90)
fullAutoBtn.BackgroundColor3 = Color3.fromRGB(160, 96, 255)
fullAutoBtn.TextColor3 = Color3.new(1, 1, 1)
fullAutoBtn.Font = Enum.Font.GothamBold
fullAutoBtn.Text = "🤖 Full Auto"
fullAutoBtn.BorderSizePixel = 0
fullAutoBtn.ZIndex = 3
Instance.new("UICorner", fullAutoBtn)

local backBtn = Instance.new("TextButton", main)
backBtn.Size = UDim2.new(1, -20, 0, 38)
backBtn.Position = UDim2.new(0, 10, 1, -48)
backBtn.BackgroundColor3 = Color3.fromRGB(192, 64, 64)
backBtn.TextColor3 = Color3.new(1, 1, 1)
backBtn.Font = Enum.Font.GothamBold
backBtn.Text = "⬅ Return"
backBtn.BorderSizePixel = 0
backBtn.ZIndex = 3
Instance.new("UICorner", backBtn)

local function manualInventoryClear()
    local slots = {
        Enum.KeyCode.One,
        Enum.KeyCode.Two,
        Enum.KeyCode.Three,
        Enum.KeyCode.Four,
        Enum.KeyCode.Five,
        Enum.KeyCode.Six,
        Enum.KeyCode.Seven,
    }
    local gKey = Enum.KeyCode.G

    task.wait()
    for _, keyCode in ipairs(slots) do
        VIM:SendKeyEvent(true, keyCode, false, game)
        task.wait(0.2)
        VIM:SendKeyEvent(false, keyCode, false, game)
        task.wait(0.0125)
        VIM:SendKeyEvent(true, gKey, false, game)
        task.wait(0.02)
        VIM:SendKeyEvent(false, gKey, false, game)
        task.wait(0.0125)
        VIM:SendKeyEvent(true, gKey, false, game)
        task.wait(0.02)
        VIM:SendKeyEvent(false, gKey, false, game)
    end
end

local function teleportBack()
    local target = returnPoint.PrimaryPart or returnPoint:FindFirstChildWhichIsA("BasePart") or returnPoint
    if target and hrp and hrp.Parent then
        hrp.CFrame = target.CFrame * CFrame.new(0, 2, 0)
        task.wait()
        workspace.CurrentCamera.CFrame = CFrame.new(workspace.CurrentCamera.CFrame.Position) * CFrame.Angles(math.rad(-90), math.rad(-90), math.rad(-90))
    end
end

local function depoLoot()
    local target = returnPoint.PrimaryPart or returnPoint:FindFirstChildWhichIsA("BasePart") or returnPoint
    if target and hrp and hrp.Parent then
        hrp.CFrame = target.CFrame * CFrame.new(0, 2, 0)
        task.wait()
        workspace.CurrentCamera.CFrame = CFrame.new(workspace.CurrentCamera.CFrame.Position) * CFrame.Angles(math.rad(-90), math.rad(-90), math.rad(-90))
        task.wait(0.2)
        manualInventoryClear()
    end
end

local function pressE()
    VIM:SendKeyEvent(true, "E", false, game)
    task.wait(0.05)
    VIM:SendKeyEvent(false, "E", false, game)
    task.wait(0.05)
    VIM:SendKeyEvent(true, "E", false, game)
    task.wait(0.05)
    VIM:SendKeyEvent(false, "E", false, game)
end

local function getSafePart(obj)
    if not obj then return nil end
    if obj:IsA("BasePart") then return obj end
    if obj.PrimaryPart then return obj.PrimaryPart end
    local first = obj:FindFirstChildWhichIsA("BasePart")
    if first then return first end
    for _, d in ipairs(obj:GetDescendants()) do
        if d:IsA("BasePart") then
            return d
        end
    end
    return nil
end

local function safeTeleportPro(targetCFrame)
    local humanoid = char and char:FindFirstChildOfClass("Humanoid")
    if not humanoid or not hrp then return end

    pcall(function()
        humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
        humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
        humanoid:SetStateEnabled(Enum.HumanoidStateType.Physics, false)
    end)

    hrp.Velocity = Vector3.zero
    hrp.AssemblyLinearVelocity = Vector3.zero
    hrp.AssemblyAngularVelocity = Vector3.zero

    hrp.Anchored = true

    if targetCFrame.Y < 6 then
        targetCFrame = CFrame.new(targetCFrame.X, 6, targetCFrame.Z)
    end

    hrp.CFrame = targetCFrame
    task.wait(0.05)
    hrp.Anchored = false

    task.wait(0.02)
    hrp.Velocity = Vector3.zero
    hrp.AssemblyLinearVelocity = Vector3.zero
end

local NO_ROTATION = false

local function safeTeleport(part)
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
    if not humanoid or not hrp then return end

    pcall(function()
        humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
        humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
        humanoid:SetStateEnabled(Enum.HumanoidStateType.Physics, false)
    end)

    if not part or not hrp then return end
    local pos = part.CFrame * CFrame.new(0, 2, 0)
    hrp.Anchored = true
    hrp.CFrame = pos
    task.wait(0.03)
    hrp.Anchored = false

    if NO_ROTATION == false then
        task.wait(0.03)
        hrp.CFrame = CFrame.new(hrp.Position, part.Position)
    end
end

local function faceCameraTo(part)
    local cam = workspace.CurrentCamera
    local camPos = cam.CFrame.Position
    local look = (part.Position - camPos).Unit
    cam.CFrame = CFrame.new(camPos, camPos + look)
end

local function getAllInteractables()
    local t = {}
    local folder = workspace:FindFirstChild("GameSystem") and workspace.GameSystem:FindFirstChild("InteractiveItem")
    if not folder then return t end

    for _, obj in ipairs(folder:GetChildren()) do
        if obj:FindFirstChild("Interactable") then
            table.insert(t, obj)
        end
    end
    return t
end

local priorityLoot = {
    ["MiniCoin"] = true,
    ["Golden Bar"] = true,
	["Chalk Box"] = true,
    ["Notebook"] = true,
	["Invitation Letter"] = true,
	["Ice Bag"] = true,
    ["Z-Ray Gun"] = false,
}

local excludeItems = {
    ["Cash"] = false,
    ["Chalk Box"] = false,
    ["Notebook"] = false,
    ["Lucky Token"] = true,
    ["Bloxy Cola"] = true,
    ["Bandage"] = true,
    ["Z-Ray Gun"] = true,
    ["Box"] = true,
    ["Hourglass"] = true,
    ["Bio-Scanner"] = true,
    ["Molotov"] = true,
    ["Teleporter"] = true,
    ["Random Teleporter"] = true,
    ["Baseball Bat"] = true,
    ["Revive Syringe"] = true,
    ["Flashlight"] = true,
    ["Flashbang"] = true,
    ["Stun Grenade"] = true,
    ["The Trap"] = true,
    ["Gift Box"] = true,
    ["Chest"] = true,
    ["Chest Key"] = true,
}

local function extractPrice(str)
    if not str then return nil end
    local num = str:match("%d+")
    return tonumber(num)
end

local function getLootUI(loot)
    local c = loot:FindFirstChild("Folder") or loot:FindFirstChild("Interactable")
    if not c then return end
    if c:FindFirstChild("Interactable") then
        c = c.Interactable
    end
    if c:FindFirstChild("LootUI") and c.LootUI:FindFirstChild("Frame") then
        return c.LootUI.Frame
    end
end

local priceFilters = {
    ["ALL"] = 0,
    ["≥ $5"] = 5,
    ["≥ $10"] = 10,
    ["≥ $14"] = 14,
    ["≥ $15"] = 15,
    ["≥ $20"] = 20,
    ["≥ $25"] = 25,
    ["≥ $30"] = 30,
    ["≥ $40"] = 40,
    ["≥ $50"] = 50,
	["≥ $75"] = 75,
    ["≥ $100"] = 100,
    ["≥ $150"] = 150,
    ["≥ $200"] = 200,
    ["≥ $250"] = 250,
    ["≥ $300"] = 300,
    ["≥ $400"] = 400,
    ["≥ $500"] = 500,
	["≥ $750"] = 750,
    ["≥ $1000"] = 1000,
    ["MAX ONLY"] = "MAX"
}

local filterOrder = {"ALL", "≥ $5", "≥ $10", "≥ $14", "≥ $15", "≥ $20", "≥ $25", "≥ $30", "≥ $40", "≥ $50", "≥ $75", "≥ $100", "≥ $150", "≥ $200", "≥ $250", "≥ $300", "≥ $400", "≥ $500", "≥ $750", "≥ $1000", "MAX ONLY"}
local filterIndex = 1
local currentFilter = "ALL"

local function getMaxPrice()
    local maxVal = 0
    for _, loot in ipairs(LootWorld:GetChildren()) do
        local ui = getLootUI(loot)
        if ui then
            local priceObj = ui:FindFirstChild("Price")
            if priceObj then
                local p = extractPrice(priceObj.Text)
                if p and p > maxVal then
                    maxVal = p
                end
            end
        end
    end
    return maxVal
end

local function getAllLootParts()
    local priorityItems = {}
    local normalItems = {}
    local maxPrice = 0


    if currentFilter == "MAX ONLY" then
        maxPrice = getMaxPrice()
    end

    for _, loot in ipairs(LootWorld:GetChildren()) do
        local ui = getLootUI(loot)
        if ui then
            local nameObj = ui:FindFirstChild("ItemName")
            local priceObj = ui:FindFirstChild("Price")
            if nameObj and priceObj then
                local name = nameObj.Text
                local price = extractPrice(priceObj.Text)

                if name and (excludeItems[name] or name:sub(-6):lower() == "recipe") then
                    continue
                end

                if price then
                    local entry = {
                        loot = loot,
                        part = loot.PrimaryPart or loot:FindFirstChildWhichIsA("BasePart"),
                        price = price
                    }
                    if priorityLoot[name] then
                        table.insert(priorityItems, entry)
                    else
                        if currentFilter == "MAX ONLY" then
                            if price == maxPrice then
                                table.insert(normalItems, entry)
                            end
                        elseif price >= priceFilters[currentFilter] then
                            table.insert(normalItems, entry)
                        end
                    end
                end
            end
        end
    end

    table.sort(normalItems, function(a, b)
        return a.price > b.price
    end)

    for _, item in ipairs(normalItems) do
        table.insert(priorityItems, item)
    end

    return priorityItems
end

local function getHandsFullUI()
    local pg = player:WaitForChild("PlayerGui")
    local mainGui = pg:WaitForChild("Main")
    local home = mainGui:WaitForChild("HomePage")
    local hf = home:WaitForChild("HandsFull")
    return hf:WaitForChild("HandsFull")
end

local HandsFullUI = getHandsFullUI()

local function isHandsFull()
    return HandsFullUI.Parent.Visible
end

local function slotHasItem(slot)
    local i = slot:FindFirstChild("ItemDetails")
    if not i then return false end
    local name = i:FindFirstChild("ItemName")
    return name and name.Text ~= ""
end

local function isInventoryFull()
    local bottom = player.PlayerGui.Main.HomePage.Bottom
    local c = 0
    for i = 1, 4 do
        local s = bottom:FindFirstChild(tostring(i))
        if s and slotHasItem(s) then
            c += 1
        end
    end
    return c >= 4
end

local function waitForInventoryClear()
    while isInventoryFull() and alive do
        task.wait(0.5)
    end
end

local function waitForHandsFree()
    while isHandsFull() and alive do
        task.wait(0.5)
    end
end

local function autoLootLoop(runId)
    setLootState(true)
    local emptyCounter = 0
	local lastSuccessfulLoot = 0
	local antiRedundancy = false
	task.wait()
	resetTriedItems()

    while autoLooting and alive and runId == lootRunId do
        if not char or not hrp or not hrp.Parent then break end

        local loots = getAllLootParts()
        local validLoots = {}

        for _, item in ipairs(loots) do
            if not isItemTried(item.loot) then
                table.insert(validLoots, item)
            end
        end

        if #validLoots == 0 then
			if (tick() - lastSuccessfulLoot) < 1.5 then
				depoLoot()
				task.wait(1.8)
			else
            	emptyCounter = emptyCounter + 1
            	if emptyCounter > 10 then
                	break
            	end
            	task.wait(0.1)
			end
        else
            emptyCounter = 0
            for _, item in ipairs(validLoots) do
                if not autoLooting or not alive or runId ~= lootRunId then
                    break
                end

                if not char or not hrp or not hrp.Parent then break end
                if isItemTried(item.loot) then continue end

                local safe = item.loot and getSafePart(item.loot)
                if not safe then continue end

				markItemTried(item.loot)
                workspace.CurrentCamera.CFrame = CFrame.new(workspace.CurrentCamera.CFrame.Position) * CFrame.Angles(math.rad(-90), 0, 0)
                safeTeleportPro(safe.CFrame + Vector3.new(0, 2, 0))
                task.wait()
                faceCameraTo(safe)
                task.wait(0.1)
				antiRedundancy = false
                pressE()
                task.wait(0.1)

                if not autoLooting or not alive or runId ~= lootRunId then
                    break
                end

				lastSuccessfulLoot = tick()

                if isHandsFull() then
                    depoLoot()
					antiRedundancy = true
                    task.wait(0.1)
                    waitForHandsFree()
                end

                if isInventoryFull() then
                    depoLoot()
					antiRedundancy = true
                    task.wait(0.1)
                    waitForInventoryClear()
                end

                task.wait(0.1)
            end
        end
    end
	if emptyCounter > 5 then
		setLootState(false)
	elseif antiRedundancy then
		setLootState(false)
	else
		depoLoot()
		task.wait(0.1)
        waitForInventoryClear()
		setLootState(false)
	end
end

local function autoOpen()
    setOpenState(true)

    for _, obj in ipairs(getAllInteractables()) do
        if not autoOpening or not alive or not char or not hrp or not hrp.Parent then break end
        local interactPart = obj:FindFirstChild("Interactable")
        if interactPart then
            workspace.CurrentCamera.CFrame = CFrame.new(workspace.CurrentCamera.CFrame.Position) * CFrame.Angles(math.rad(-90), 0, 0)
            safeTeleport(interactPart)
            task.wait()
            faceCameraTo(interactPart)
            task.wait(0.1)
            pressE()
            task.wait(0.1)
        end
    end

    setOpenState(false)
    depoLoot()
end

local function getInteractableListHash()
    local list = getAllInteractables()
    local str = ""
    for _, v in ipairs(list) do
        str = str .. v:GetFullName()
    end
    return str
end

local function fullAutoRoutine()
    setFullAutoState(true, "⏹ Starting...")
    
    while fullAutoRunning and alive do
        task.wait(1)

        if not fullAutoRunning or not alive then break end

        if not autoOpening then
            setOpenState(true)
            task.spawn(autoOpen)
        end
        
        setFullAutoState(true, "⏹ Opening")
        
        while autoOpening and fullAutoRunning and alive do
            task.wait(0.1)
        end
        
        if not fullAutoRunning or not alive then break end
        
        setOpenState(false)

        setFullAutoState(true, "⏹ Delaying...")
        task.wait(math.random(1, 5))

        if not fullAutoRunning or not alive then break end

        resetTriedItems()
        lootRunId = lootRunId + 1
        
        if not autoLooting then
            setLootState(true)
            task.spawn(autoLootLoop, lootRunId)
        end
        
        setFullAutoState(true, "⏹ Looting")
        
        while autoLooting and fullAutoRunning and alive do
            task.wait(0.1)
        end
        
        if not fullAutoRunning or not alive then break end
        
        setLootState(false)

        setFullAutoState(true, "⏹ Delaying...")
        task.wait(math.random(1, 2))

        if not fullAutoRunning or not alive then break end

        resetTriedItems()
        lootRunId = lootRunId + 1
        
        if not autoLooting then
            setLootState(true)
            task.spawn(autoLootLoop, lootRunId)
        end
        
        setFullAutoState(true, "⏹ Re-Looting")
        
        while autoLooting and fullAutoRunning and alive do
            task.wait(0.1)
        end

		if not fullAutoRunning or not alive then break end
        
        setLootState(false)

        setFullAutoState(true, "⏹ Delaying...")
        task.wait(math.random(1, 2))
        
        if not fullAutoRunning or not alive then break end

		resetTriedItems()
        lootRunId = lootRunId + 1
        
        if not autoLooting then
            setLootState(true)
            task.spawn(autoLootLoop, lootRunId)
        end
        
        setFullAutoState(true, "⏹ Finalizing")
        
        while autoLooting and fullAutoRunning and alive do
            task.wait(0.1)
        end
        
        if not fullAutoRunning or not alive then break end

        setFullAutoState(true, "⏹ Waiting for Sublevel")
        local currentHash = getInteractableListHash()
        
        while fullAutoRunning and alive do
            task.wait(1)
            local newHash = getInteractableListHash()
            if newHash ~= currentHash then
                break
            end
        end

        if not fullAutoRunning or not alive then break end

        setFullAutoState(true, "⏹ Delaying...")
        task.wait(math.random(5, 10))
    end

    setFullAutoState(false)
    setOpenState(false)
    setLootState(false)
end

track(backBtn.MouseButton1Click:Connect(teleportBack))

track(filterBtn.MouseButton1Click:Connect(function()
    filterIndex += 1
    if filterIndex > #filterOrder then filterIndex = 1 end
    currentFilter = filterOrder[filterIndex]
    filterBtn.Text = "Price Filter: " .. currentFilter
end))

track(autoOpenBtn.MouseButton1Click:Connect(function()
    if autoOpening then
        setOpenState(false)
    else
        if fullAutoRunning then
            fullAutoRunning = false
            setFullAutoState(false)
            setLootState(false)
            setOpenState(true)
            task.spawn(autoOpen)
        else
            setOpenState(true)
            task.spawn(autoOpen)
        end
    end
end))

track(lootBtn.MouseButton1Click:Connect(function()
    if autoLooting then
        setLootState(false)
    else
        if fullAutoRunning then
            fullAutoRunning = false
            setFullAutoState(false)
            setOpenState(false)
            resetTriedItems()
			task.wait()
            lootRunId = lootRunId + 1
            setLootState(true)
            task.spawn(autoLootLoop, lootRunId)
        else
            resetTriedItems()
			task.wait()
            lootRunId = lootRunId + 1
            setLootState(true)
            task.spawn(autoLootLoop, lootRunId)
        end
    end
end))

track(fullAutoBtn.MouseButton1Click:Connect(function()
    if fullAutoRunning then
        fullAutoRunning = false
        setFullAutoState(false)
        setOpenState(false)
        setLootState(false)
    else
        fullAutoRunning = true
        setFullAutoState(true, "⏹ Stop")
        task.spawn(fullAutoRoutine)
    end
end))


local function createButton(txt)
    local b = Instance.new("TextButton")
    b.Parent = scroll
    b.Size = UDim2.new(1, 0, 0, 38)
    b.BackgroundColor3 = Color3.fromRGB(32, 64, 128)
    b.TextColor3 = Color3.fromRGB(230, 230, 230)
    b.Font = Enum.Font.Gotham
    b.TextSize = 13
    b.Text = txt
    b.BorderSizePixel = 0
    b.ZIndex = 3
    Instance.new("UICorner", b)
    return b
end


local function updateList()
    if not uiAlive or isUpdating then return end
    isUpdating = true
    
    clearLootButtons(scroll)

    local items = {}

    for _, loot in ipairs(LootWorld:GetChildren()) do
        local ui = getLootUI(loot)
        if ui then
            local nameObj = ui:FindFirstChild("ItemName")
            local priceObj = ui:FindFirstChild("Price")
            if nameObj and priceObj then
                local price = extractPrice(priceObj.Text)
                if price then
                    table.insert(items, { loot = loot, name = nameObj.Text, price = price })
                end
            end
        end
    end

    table.sort(items, function(a, b)
        return a.price > b.price
    end)

    for _, item in ipairs(items) do
        local btn = createButton(item.name .. " | $" .. item.price)
        trackButton(btn.MouseButton1Click:Connect(function()
            if item.loot and item.loot.Parent then
                local part = item.loot.PrimaryPart or item.loot:FindFirstChildWhichIsA("BasePart")
                if part and hrp and hrp.Parent then
                    local pos = part.Position + Vector3.new(0, 4, 0)
                    if pos.Y < 6 then
                        pos = Vector3.new(pos.X, 6, pos.Z)
                    end
                    hrp.CFrame = CFrame.new(pos, part.Position)
                end
            end
        end))
    end
    
    isUpdating = false
end

track(LootWorld.ChildAdded:Connect(function()
    task.wait(0.2)
    if alive then
        updateList()
    end
end))

track(LootWorld.ChildRemoved:Connect(function(child)
    local path = child:GetFullName()
    triedItems[path] = nil
    
    task.wait(0.2)
    if alive then
        updateList()
    end
end))

task.spawn(function()
    while refreshing and alive do
        updateList()
        task.wait(1)
    end
end)

updateList()

track(gui.AncestryChanged:Connect(function(_, parent)
    if not parent then
        cleanup()
    end
end))