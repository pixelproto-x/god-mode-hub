local ESP = {
	Connections = {},
	PlayerConnections = {},
	TargetConnections = {},
	Highlights = {},
	HighlightKinds = {},
	NPCConnection = nil,
	EnabledPlayers = false,
	EnabledNPCs = false,
	MaxDistance = 1200,
	MaxHighlights = 28,
	Alive = false,
	ScanToken = 0,
	NPCColor = Color3.fromRGB(255, 120, 120),
	PlayerColor = Color3.fromRGB(80, 170, 255),
	SelectedPlayer = nil,
	PlayerDropdown = nil,
	Tab = nil
}

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer
local SCAN_MAX_DEPTH = 4
local SCAN_BATCH_SIZE = 120

local function disconnect(connection)
	if connection then
		pcall(function()
			if connection.Connected then
				connection:Disconnect()
			end
		end)
	end
end

local function addConnection(self, connection)
	if not self.Alive then
		disconnect(connection)
		return connection
	end
	if connection then
		table.insert(self.Connections, connection)
	end
	return connection
end

local function getRootPart(model)
	if not model or not model:IsA("Model") then
		return nil
	end
	return model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
end

local function getLocalRoot()
	local character = LocalPlayer and LocalPlayer.Character
	return getRootPart(character)
end

local function getDistanceToLocal(target)
	local myRoot = getLocalRoot()
	local targetRoot = getRootPart(target)
	if not myRoot or not targetRoot then
		return 0
	end
	return (targetRoot.Position - myRoot.Position).Magnitude
end

local function isPlayerCharacter(model)
	return model ~= nil and model:IsA("Model") and Players:GetPlayerFromCharacter(model) ~= nil
end

local function hasAliveHumanoid(model)
	if not model or not model:IsA("Model") then
		return false
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = getRootPart(model)
	return humanoid ~= nil and root ~= nil and humanoid.Health > 0
end

local function countHighlights(self)
	local total = 0
	for _ in pairs(self.Highlights) do
		total += 1
	end
	return total
end

local function disconnectTargetConnections(self, target)
	local list = self.TargetConnections[target]
	if list then
		for i = #list, 1, -1 do
			disconnect(list[i])
			list[i] = nil
		end
		self.TargetConnections[target] = nil
	end
end

local function removeHighlight(self, target)
	if not target then
		return
	end
	disconnectTargetConnections(self, target)
	local highlight = self.Highlights[target]
	if highlight then
		pcall(function()
			highlight:Destroy()
		end)
		self.Highlights[target] = nil
	end
	self.HighlightKinds[target] = nil
end

local function evictFarthestNPC(self)
	local farthestTarget = nil
	local farthestDist = -1
	for target, kind in pairs(self.HighlightKinds) do
		if kind == "NPC" then
			local dist = getDistanceToLocal(target)
			if dist > farthestDist then
				farthestDist = dist
				farthestTarget = target
			end
		end
	end
	if farthestTarget then
		removeHighlight(self, farthestTarget)
		return true
	end
	return false
end

local function createHighlight(self, target, color, kind)
	if not self.Alive or not target or not target.Parent then
		return
	end
	if not target:IsDescendantOf(Workspace) then
		return
	end

	local existing = self.Highlights[target]
	if existing and existing.Parent then
		pcall(function()
			existing.FillColor = color
		end)
		self.HighlightKinds[target] = kind
		return
	end

	if countHighlights(self) >= self.MaxHighlights then
		if kind == "Player" then
			if not evictFarthestNPC(self) then
				return
			end
		else
			return
		end
	end

	local ok, highlight = pcall(function()
		local inst = Instance.new("Highlight")
		inst.Name = "DeveloperESP"
		inst.Adornee = target
		inst.FillColor = color
		inst.FillTransparency = 0.65
		inst.OutlineColor = Color3.fromRGB(255, 255, 255)
		inst.OutlineTransparency = 0
		inst.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		inst.Parent = target
		return inst
	end)

	if not ok or not highlight then
		return
	end

	self.Highlights[target] = highlight
	self.HighlightKinds[target] = kind

	disconnectTargetConnections(self, target)
	local list = {}
	self.TargetConnections[target] = list

	local humanoid = target:FindFirstChildOfClass("Humanoid")
	if humanoid then
		table.insert(list, humanoid.Died:Connect(function()
			removeHighlight(self, target)
		end))
	end

	table.insert(list, target.AncestryChanged:Connect(function(_, parent)
		if not parent then
			removeHighlight(self, target)
		end
	end))
end

local function clearCategory(self, targetKind)
	local toRemove = {}
	for target, kind in pairs(self.HighlightKinds) do
		if kind == targetKind then
			table.insert(toRemove, target)
		end
	end
	for _, target in ipairs(toRemove) do
		removeHighlight(self, target)
	end
end

local function refreshPlayer(self, player)
	if not self.Alive or not player or player == LocalPlayer then
		return
	end

	local character = player.Character
	if not character then
		return
	end

	if self.EnabledPlayers and hasAliveHumanoid(character) then
		if self.MaxDistance <= 0 or getDistanceToLocal(character) <= self.MaxDistance then
			createHighlight(self, character, self.PlayerColor, "Player")
		else
			removeHighlight(self, character)
		end
	else
		removeHighlight(self, character)
	end
end

local function refreshNPC(self, model)
	if not model or not model:IsA("Model") then
		return
	end
	if not self.Alive or not self.EnabledNPCs then
		if self.HighlightKinds[model] == "NPC" then
			removeHighlight(self, model)
		end
		return
	end
	if isPlayerCharacter(model) or model == LocalPlayer.Character then
		return
	end

	if hasAliveHumanoid(model) and (self.MaxDistance <= 0 or getDistanceToLocal(model) <= self.MaxDistance) then
		createHighlight(self, model, self.NPCColor, "NPC")
	else
		if self.HighlightKinds[model] == "NPC" then
			removeHighlight(self, model)
		end
	end
end

local function refreshAllPlayers(self)
	for _, player in ipairs(Players:GetPlayers()) do
		refreshPlayer(self, player)
	end
end

local function refreshAllNPCs(self)
	self.ScanToken += 1
	local token = self.ScanToken

	task.spawn(function()
		local queue = {}
		local head = 1
		local tail = 0
		local candidates = {}
		local processed = 0

		for _, child in ipairs(Workspace:GetChildren()) do
			if child ~= Workspace.Terrain and child ~= Workspace.CurrentCamera then
				tail += 1
				queue[tail] = { node = child, depth = 1 }
			end
		end

		while head <= tail do
			if not self.Alive or not self.EnabledNPCs or self.ScanToken ~= token then
				return
			end

			local entry = queue[head]
			queue[head] = nil
			head += 1

			local node = entry.node
			local depth = entry.depth

			if node and node.Parent then
				if node:IsA("Model") then
					if node ~= LocalPlayer.Character and not isPlayerCharacter(node) then
						if hasAliveHumanoid(node) then
							local dist = getDistanceToLocal(node)
							if self.MaxDistance <= 0 or dist <= self.MaxDistance then
								table.insert(candidates, { model = node, dist = dist })
							end
						elseif depth < SCAN_MAX_DEPTH then
							for _, child in ipairs(node:GetChildren()) do
								if child:IsA("Model") or child:IsA("Folder") then
									tail += 1
									queue[tail] = { node = child, depth = depth + 1 }
								end
							end
						end
					end
				elseif node:IsA("Folder") and depth < SCAN_MAX_DEPTH then
					for _, child in ipairs(node:GetChildren()) do
						if child:IsA("Model") or child:IsA("Folder") then
							tail += 1
							queue[tail] = { node = child, depth = depth + 1 }
						end
					end
				end
			end

			processed += 1
			if processed >= SCAN_BATCH_SIZE then
				processed = 0
				task.wait()
			end
		end

		if not self.Alive or not self.EnabledNPCs or self.ScanToken ~= token then
			return
		end

		table.sort(candidates, function(a, b)
			return a.dist < b.dist
		end)

		for _, item in ipairs(candidates) do
			if not self.Alive or not self.EnabledNPCs or self.ScanToken ~= token then
				return
			end
			if countHighlights(self) >= self.MaxHighlights then
				break
			end
			refreshNPC(self, item.model)
		end
	end)
end

local function setNPCWatcher(self, enabled)
	if self.NPCConnection then
		disconnect(self.NPCConnection)
		self.NPCConnection = nil
	end
	if not enabled or not self.Alive then
		return
	end
	self.NPCConnection = Workspace.DescendantAdded:Connect(function(item)
		if not self.Alive or not self.EnabledNPCs then
			return
		end
		if not item:IsA("Humanoid") then
			return
		end
		local model = item.Parent
		if not model or not model:IsA("Model") or isPlayerCharacter(model) then
			return
		end
		task.defer(function()
			if self.Alive and self.EnabledNPCs and model.Parent then
				refreshNPC(self, model)
			end
		end)
	end)
end

local function disconnectPlayerConnections(self, player)
	local list = self.PlayerConnections[player]
	if list then
		for i = #list, 1, -1 do
			disconnect(list[i])
			list[i] = nil
		end
		self.PlayerConnections[player] = nil
	end
end

local function bindPlayer(self, player)
	disconnectPlayerConnections(self, player)
	if not player or player == LocalPlayer then
		return
	end

	local list = {}
	self.PlayerConnections[player] = list

	table.insert(list, player.CharacterAdded:Connect(function(character)
		task.spawn(function()
			for _ = 1, 15 do
				if not self.Alive or not self.EnabledPlayers or not character.Parent then
					return
				end
				if hasAliveHumanoid(character) then
					refreshPlayer(self, player)
					return
				end
				task.wait(0.2)
			end
		end)
	end))

	table.insert(list, player.CharacterRemoving:Connect(function(character)
		removeHighlight(self, character)
	end))
end

local function getOtherPlayerNames()
	local names = {}
	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= LocalPlayer then
			table.insert(names, player.Name)
		end
	end
	table.sort(names)
	return names
end

local function refreshPlayerDropdown(self)
	local names = getOtherPlayerNames()
	local stillExists = false
	for _, name in ipairs(names) do
		if name == self.SelectedPlayer then
			stillExists = true
			break
		end
	end
	if not stillExists then
		self.SelectedPlayer = names[1]
	end

	if self.PlayerDropdown and type(self.PlayerDropdown.Refresh) == "function" then
		pcall(function()
			self.PlayerDropdown:Refresh(names)
		end)
	elseif self.Tab and type(self.Tab.RefreshDropdown) == "function" then
		pcall(function()
			self.Tab:RefreshDropdown("DeveloperV5PlayerTeleportTarget", names)
		end)
	end
end

function ESP:Init(context)
	if self.Alive then
		self:Cleanup()
	end

	LocalPlayer = (context and context.Player) or Players.LocalPlayer
	self.Alive = true

	local tab = context.Tab
	self.Tab = tab

	tab:CreateSection("玩家與 NPC 透視")

	tab:CreateToggle({
		Name = "玩家高亮",
		CurrentValue = false,
		Flag = "DeveloperV5PlayerESP",
		Callback = function(value)
			self.EnabledPlayers = value
			if value then
				refreshAllPlayers(self)
			else
				clearCategory(self, "Player")
			end
		end
	})

	tab:CreateToggle({
		Name = "NPC 高亮",
		CurrentValue = false,
		Flag = "DeveloperV5NPCESP",
		Callback = function(value)
			self.EnabledNPCs = value
			setNPCWatcher(self, value)
			if value then
				refreshAllNPCs(self)
			else
				self.ScanToken += 1
				clearCategory(self, "NPC")
			end
		end
	})

	if type(tab.CreateSlider) == "function" then
		tab:CreateSlider({
			Name = "透視最大距離",
			Range = { 100, 3000 },
			Increment = 50,
			CurrentValue = self.MaxDistance,
			Flag = "DeveloperV5ESPDistance",
			Callback = function(value)
				self.MaxDistance = value
				if self.EnabledPlayers then
					refreshAllPlayers(self)
				end
				if self.EnabledNPCs then
					clearCategory(self, "NPC")
					refreshAllNPCs(self)
				end
			end
		})
	end

	tab:CreateButton({
		Name = "重新掃描場景",
		Callback = function()
			if self.EnabledPlayers then
				refreshAllPlayers(self)
			end
			if self.EnabledNPCs then
				clearCategory(self, "NPC")
				refreshAllNPCs(self)
			end
		end
	})

	addConnection(self, Players.PlayerAdded:Connect(function(player)
		bindPlayer(self, player)
		refreshPlayerDropdown(self)
		task.defer(function()
			if self.Alive and self.EnabledPlayers then
				refreshPlayer(self, player)
			end
		end)
	end))

	addConnection(self, Players.PlayerRemoving:Connect(function(player)
		if player.Character then
			removeHighlight(self, player.Character)
		end
		disconnectPlayerConnections(self, player)
		task.defer(function()
			if self.Alive then
				refreshPlayerDropdown(self)
			end
		end)
	end))

	for _, player in ipairs(Players:GetPlayers()) do
		bindPlayer(self, player)
	end

	tab:CreateSection("玩家傳送")
	local playerNames = getOtherPlayerNames()
	self.SelectedPlayer = playerNames[1]

	self.PlayerDropdown = tab:CreateDropdown({
		Name = "玩家",
		Options = playerNames,
		CurrentOption = playerNames[1] and { playerNames[1] } or {},
		MultipleOptions = false,
		Flag = "DeveloperV5PlayerTeleportTarget",
		Callback = function(option)
			if type(option) == "table" then
				self.SelectedPlayer = option[1]
			elseif type(option) == "string" then
				self.SelectedPlayer = option
			else
				self.SelectedPlayer = nil
			end
		end
	})

	tab:CreateButton({
		Name = "傳送到玩家",
		Callback = function()
			local target = self.SelectedPlayer and Players:FindFirstChild(self.SelectedPlayer)
			if not target or target == LocalPlayer then
				return
			end
			local targetRoot = getRootPart(target.Character)
			local ownChar = LocalPlayer.Character
			local ownRoot = getRootPart(ownChar)
			local ownHum = ownChar and ownChar:FindFirstChildOfClass("Humanoid")
			if targetRoot and ownRoot then
				pcall(function()
					if ownHum then
						ownHum.Sit = false
					end
					ownRoot.AssemblyLinearVelocity = Vector3.zero
					ownRoot.CFrame = targetRoot.CFrame * CFrame.new(0, 4, 0)
				end)
			end
		end
	})

	tab:CreateButton({
		Name = "重新整理玩家列表",
		Callback = function()
			refreshPlayerDropdown(self)
		end
	})
end

function ESP:Cleanup()
	self.ScanToken += 1
	self.EnabledPlayers = false
	self.EnabledNPCs = false

	if self.NPCConnection then
		disconnect(self.NPCConnection)
		self.NPCConnection = nil
	end

	local targets = {}
	for target in pairs(self.Highlights) do
		table.insert(targets, target)
	end
	for _, target in ipairs(targets) do
		removeHighlight(self, target)
	end

	for target in pairs(self.TargetConnections) do
		disconnectTargetConnections(self, target)
	end

	for player in pairs(self.PlayerConnections) do
		disconnectPlayerConnections(self, player)
	end

	for i = #self.Connections, 1, -1 do
		disconnect(self.Connections[i])
		self.Connections[i] = nil
	end

	table.clear(self.Highlights)
	table.clear(self.HighlightKinds)
	table.clear(self.TargetConnections)
	table.clear(self.PlayerConnections)

	self.PlayerDropdown = nil
	self.Tab = nil
	self.SelectedPlayer = nil
	self.Alive = false
end

return ESP
