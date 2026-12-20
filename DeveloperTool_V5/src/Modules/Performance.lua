local Performance = {
	Connections = {},
	OptimizationConnections = {},
	LowQuality = false,
	UpdatingToggle = false,
	Alive = false,
	ScanToken = 0,
	LowQualityToggle = nil,
	OriginalGlobalShadows = nil,
	Stats = {
		FPS = 0,
		Ping = 0
	},
	Backups = setmetatable({}, { __mode = "k" })
}

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local StatsService = game:GetService("Stats")

local Player = Players.LocalPlayer
local SCAN_BATCH_SIZE = 150
local RESTORE_BATCH_SIZE = 200

local function disconnect(connection)
	if connection then
		pcall(function()
			if connection.Connected then
				connection:Disconnect()
			end
		end)
	end
end

local function addConnection(self, connection, optimization)
	if not connection then
		return nil
	end
	if not self.Alive then
		disconnect(connection)
		return connection
	end
	if optimization then
		table.insert(self.OptimizationConnections, connection)
	else
		table.insert(self.Connections, connection)
	end
	return connection
end

local function clearOptimizationConnections(self)
	for i = #self.OptimizationConnections, 1, -1 do
		disconnect(self.OptimizationConnections[i])
		self.OptimizationConnections[i] = nil
	end
end

local function isSkippable(item)
	return not item or item == Workspace.Terrain or item == Workspace.CurrentCamera or item:IsA("Terrain")
end

local function backup(self, item)
	if isSkippable(item) then
		return nil
	end
	if self.Backups[item] then
		return self.Backups[item]
	end

	local state = nil
	if item:IsA("BasePart") then
		state = {
			Kind = "BasePart",
			Material = item.Material,
			CastShadow = item.CastShadow
		}
	elseif item:IsA("Decal") or item:IsA("Texture") then
		state = {
			Kind = "Texture",
			Transparency = item.Transparency
		}
	elseif item:IsA("ParticleEmitter") or item:IsA("Trail") or item:IsA("Beam") or item:IsA("Fire") or item:IsA("Smoke") or item:IsA("Sparkles") then
		state = {
			Kind = "Effect",
			Enabled = item.Enabled
		}
	elseif item:IsA("PostEffect") then
		state = {
			Kind = "PostEffect",
			Enabled = item.Enabled
		}
	end

	if state then
		self.Backups[item] = state
	end
	return state
end

local function simplifyItem(self, item)
	if isSkippable(item) or not item.Parent then
		return
	end
	local state = backup(self, item)
	if not state then
		return
	end

	pcall(function()
		if state.Kind == "BasePart" then
			if item.Material ~= Enum.Material.SmoothPlastic then
				item.Material = Enum.Material.SmoothPlastic
			end
			if item.CastShadow then
				item.CastShadow = false
			end
		elseif state.Kind == "Texture" then
			if item.Transparency ~= 1 then
				item.Transparency = 1
			end
		elseif state.Kind == "Effect" or state.Kind == "PostEffect" then
			if item.Enabled then
				item.Enabled = false
			end
		end
	end)
end

local function restoreSingle(item, state)
	if not item or not item.Parent or not state then
		return
	end
	pcall(function()
		if state.Kind == "BasePart" then
			item.Material = state.Material
			item.CastShadow = state.CastShadow
		elseif state.Kind == "Texture" then
			item.Transparency = state.Transparency
		elseif state.Kind == "Effect" or state.Kind == "PostEffect" then
			item.Enabled = state.Enabled
		end
	end)
end

local function restoreAll(self, async, token)
	if self.OriginalGlobalShadows ~= nil then
		pcall(function()
			Lighting.GlobalShadows = self.OriginalGlobalShadows
		end)
		self.OriginalGlobalShadows = nil
	end

	local snapshot = {}
	for item, state in pairs(self.Backups) do
		snapshot[item] = state
		self.Backups[item] = nil
	end

	if not async then
		for item, state in pairs(snapshot) do
			restoreSingle(item, state)
		end
		return
	end

	task.spawn(function()
		local processed = 0
		for item, state in pairs(snapshot) do
			if not self.Alive or self.LowQuality or self.ScanToken ~= token then
				return
			end
			restoreSingle(item, state)
			processed += 1
			if processed >= RESTORE_BATCH_SIZE then
				processed = 0
				task.wait()
			end
		end
	end)
end

local function scanContainer(self, root, token)
	local queue = {}
	local head = 1
	local tail = 0
	local processed = 0

	for _, child in ipairs(root:GetChildren()) do
		if not isSkippable(child) then
			tail += 1
			queue[tail] = child
		end
	end

	while head <= tail do
		if not self.Alive or not self.LowQuality or self.ScanToken ~= token then
			return false
		end

		local node = queue[head]
		queue[head] = nil
		head += 1

		if node and node.Parent and not isSkippable(node) then
			simplifyItem(self, node)
			local children = node:GetChildren()
			for i = 1, #children do
				local child = children[i]
				if not isSkippable(child) then
					tail += 1
					queue[tail] = child
				end
			end
		end

		processed += 1
		if processed >= SCAN_BATCH_SIZE then
			processed = 0
			task.wait()
		end
	end

	return true
end

local function scanLowQuality(self)
	if not self.LowQuality or not self.Alive then
		return
	end

	self.ScanToken += 1
	local token = self.ScanToken

	if self.OriginalGlobalShadows == nil then
		self.OriginalGlobalShadows = Lighting.GlobalShadows
	end
	pcall(function()
		Lighting.GlobalShadows = false
	end)

	task.spawn(function()
		if not scanContainer(self, Lighting, token) then
			return
		end
		scanContainer(self, Workspace, token)
	end)
end

local function readPing()
	local ok, network = pcall(function()
		return StatsService.Network.ServerStatsItem["Data Ping"]:GetValue()
	end)
	if ok and type(network) == "number" then
		return math.max(0, math.floor(network + 0.5))
	end

	local fallbackOk, rawPing = pcall(function()
		return Player and Player:GetNetworkPing() or 0
	end)
	if fallbackOk and type(rawPing) == "number" then
		return math.max(0, math.floor(rawPing * 1000 + 0.5))
	end

	return 0
end

local function syncLowQualityToggle(self, enabled)
	if self.LowQualityToggle and type(self.LowQualityToggle.Set) == "function" then
		self.UpdatingToggle = true
		pcall(function()
			self.LowQualityToggle:Set(enabled)
		end)
		self.UpdatingToggle = false
	end
end

local function setLowQuality(self, enabled, fromToggle)
	self.LowQuality = enabled
	clearOptimizationConnections(self)

	if not fromToggle then
		syncLowQualityToggle(self, enabled)
	end

	if not enabled then
		self.ScanToken += 1
		restoreAll(self, true, self.ScanToken)
		return
	end

	scanLowQuality(self)

	addConnection(self, Workspace.DescendantAdded:Connect(function(item)
		if self.Alive and self.LowQuality then
			task.defer(function()
				if self.Alive and self.LowQuality and item and item.Parent then
					simplifyItem(self, item)
				end
			end)
		end
	end), true)

	addConnection(self, Lighting.DescendantAdded:Connect(function(item)
		if self.Alive and self.LowQuality then
			task.defer(function()
				if self.Alive and self.LowQuality and item and item.Parent then
					simplifyItem(self, item)
				end
			end)
		end
	end), true)
end

function Performance:Init(context)
	if self.Alive then
		self:Cleanup()
	end

	Player = (context and context.Player) or Players.LocalPlayer
	self.Alive = true
	self.LowQuality = false
	self.UpdatingToggle = false

	local tab = context.Tab
	local fpsLabel = tab:CreateLabel("幀數：0")
	local pingLabel = tab:CreateLabel("延遲：0 毫秒")

	local fpsAccumulator = 0
	local frameAccumulator = 0
	local pingAccumulator = 0

	addConnection(self, RunService.Heartbeat:Connect(function(dt)
		if not self.Alive then
			return
		end

		frameAccumulator += 1
		fpsAccumulator += dt
		pingAccumulator += dt

		if fpsAccumulator >= 0.4 then
			local fps = math.floor(frameAccumulator / fpsAccumulator + 0.5)
			self.Stats.FPS = fps
			frameAccumulator = 0
			fpsAccumulator = 0
			pcall(function()
				fpsLabel:Set("幀數：" .. tostring(fps))
			end)
		end

		if pingAccumulator >= 0.8 then
			pingAccumulator = 0
			self.Stats.Ping = readPing()
			pcall(function()
				pingLabel:Set("延遲：" .. tostring(self.Stats.Ping) .. " 毫秒")
			end)
		end
	end))

	tab:CreateSection("畫質")
	self.LowQualityToggle = tab:CreateToggle({
		Name = "低畫質模式",
		CurrentValue = false,
		Flag = "DeveloperV5LowQuality",
		Callback = function(value)
			if self.UpdatingToggle then
				return
			end
			setLowQuality(self, value, true)
		end
	})

	tab:CreateButton({
		Name = "套用低畫質掃描",
		Callback = function()
			if self.LowQuality then
				scanLowQuality(self)
			end
		end
	})

	tab:CreateButton({
		Name = "恢復原始畫質",
		Callback = function()
			setLowQuality(self, false, false)
		end
	})

	tab:CreateButton({
		Name = "重新整理效能資訊",
		Callback = function()
			self.Stats.Ping = readPing()
			pcall(function()
				pingLabel:Set("延遲：" .. tostring(self.Stats.Ping) .. " 毫秒")
			end)
		end
	})
end

function Performance:Cleanup()
	if not self.Alive then
		return
	end

	self.Alive = false
	self.LowQuality = false
	self.UpdatingToggle = false
	self.ScanToken += 1

	clearOptimizationConnections(self)
	restoreAll(self, false, self.ScanToken)

	for i = #self.Connections, 1, -1 do
		disconnect(self.Connections[i])
		self.Connections[i] = nil
	end

	self.LowQualityToggle = nil
end

return Performance
