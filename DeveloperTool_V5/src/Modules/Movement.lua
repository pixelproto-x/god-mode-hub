local Movement = {
	Connections = {},
	FlightConnection = nil,
	NoclipConnection = nil,
	CharacterConnections = {},
	NoclipParts = {},
	Noclip = false,
	InfiniteJump = false,
	FlightMode = "CFrame",
	Flying = false,
	Speed = 16,
	JumpPower = 50,
	Gravity = 196.2,
	FlightSpeed = 70,
	StatsModified = false,
	GravityModified = false,
	BodyVelocity = nil,
	FlightAttachment = nil,
	FlightToggle = nil,
	OriginalGravity = nil,
	OriginalCharacterSettings = {},
	OriginalCanCollide = {},
	Shared = nil,
	Alive = false
}

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Player = Players.LocalPlayer
local Keys = {}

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

local function clearCharacterConnections(self)
	for i = #self.CharacterConnections, 1, -1 do
		disconnect(self.CharacterConnections[i])
		self.CharacterConnections[i] = nil
	end
end

local function getCharacter()
	return Player and Player.Character
end

local function getRoot()
	local character = getCharacter()
	if not character then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart") or character.PrimaryPart
end

local function getHumanoid()
	local character = getCharacter()
	return character and character:FindFirstChildOfClass("Humanoid")
end

local function backupHumanoid(self, humanoid)
	if not humanoid or self.OriginalCharacterSettings[humanoid] then
		return
	end

	self.OriginalCharacterSettings[humanoid] = {
		WalkSpeed = humanoid.WalkSpeed,
		UseJumpPower = humanoid.UseJumpPower,
		JumpPower = humanoid.JumpPower,
		JumpHeight = humanoid.JumpHeight,
		AutoRotate = humanoid.AutoRotate,
		PlatformStand = humanoid.PlatformStand
	}
end

local function restoreHumanoid(self, humanoid)
	local original = humanoid and self.OriginalCharacterSettings[humanoid]
	if not humanoid or not original then
		return
	end

	pcall(function()
		humanoid.WalkSpeed = original.WalkSpeed
		humanoid.UseJumpPower = original.UseJumpPower
		humanoid.JumpPower = original.JumpPower
		humanoid.JumpHeight = original.JumpHeight
		humanoid.AutoRotate = original.AutoRotate
		humanoid.PlatformStand = original.PlatformStand
	end)
end

local function syncFlightToggle(self, state)
	if self.FlightToggle and type(self.FlightToggle.Set) == "function" then
		pcall(function()
			self.FlightToggle:Set(state)
		end)
	end
end

local function clearFlightForce(self)
	if self.BodyVelocity then
		pcall(function()
			self.BodyVelocity:Destroy()
		end)
		self.BodyVelocity = nil
	end

	if self.FlightAttachment then
		pcall(function()
			self.FlightAttachment:Destroy()
		end)
		self.FlightAttachment = nil
	end
end

local function stopFlight(self, notifyShared, syncToggle)
	local wasFlying = self.Flying
	self.Flying = false
	disconnect(self.FlightConnection)
	self.FlightConnection = nil
	clearFlightForce(self)

	local humanoid = getHumanoid()
	local root = getRoot()
	if humanoid then
		backupHumanoid(self, humanoid)
		local original = self.OriginalCharacterSettings[humanoid]
		pcall(function()
			humanoid.AutoRotate = original.AutoRotate
			humanoid.PlatformStand = original.PlatformStand
		end)
	end

	if root then
		pcall(function()
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
		end)
	end

	if notifyShared and self.Shared then
		self.Shared.FlightActive = false
	end

	if syncToggle and wasFlying then
		syncFlightToggle(self, false)
	end
end

local function movementVector(camera)
	local forward = 0
	local side = 0
	local vertical = 0

	if Keys.W then forward += 1 end
	if Keys.S then forward -= 1 end
	if Keys.D then side += 1 end
	if Keys.A then side -= 1 end
	if Keys.Space then vertical += 1 end
	if Keys.LeftControl or Keys.RightControl then vertical -= 1 end

	local look = camera.CFrame.LookVector
	local right = camera.CFrame.RightVector

	local vector = look * forward + right * side + Vector3.yAxis * vertical
	if vector.Magnitude > 1 then
		vector = vector.Unit
	end
	return vector
end

local function updateFlight(self, dt)
	if not self.Alive or not self.Flying then
		return
	end
	if self.Shared and self.Shared.FreeCamActive then
		return
	end

	local root = getRoot()
	local humanoid = getHumanoid()
	local camera = Workspace.CurrentCamera

	if not root or not humanoid or not camera or humanoid.Health <= 0 then
		stopFlight(self, true, true)
		return
	end

	local clampedDt = math.min(dt or 0.016, 0.1)
	local vector = movementVector(camera)
	local velocity = vector * self.FlightSpeed
	local facing = camera.CFrame.LookVector
	local flatLook = Vector3.new(facing.X, 0, facing.Z)
	if flatLook.Magnitude < 0.01 then
		flatLook = Vector3.new(0, 0, -1)
	else
		flatLook = flatLook.Unit
	end

	if self.FlightMode == "CFrame" then
		local target = root.Position + velocity * clampedDt
		pcall(function()
			root.CFrame = CFrame.lookAt(target, target + flatLook)
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
		end)
	elseif self.BodyVelocity and self.BodyVelocity.Parent then
		pcall(function()
			self.BodyVelocity.VectorVelocity = velocity
			root.CFrame = CFrame.lookAt(root.Position, root.Position + flatLook)
			root.AssemblyAngularVelocity = Vector3.zero
		end)
	end
end

local function startFlight(self)
	if not self.Alive then
		return
	end

	if self.Shared and self.Shared.FreeCamActive and type(self.Shared.StopFreeCam) == "function" then
		pcall(self.Shared.StopFreeCam)
	end

	local humanoid = getHumanoid()
	local root = getRoot()
	if not humanoid or not root or humanoid.Health <= 0 then
		self.Flying = false
		if self.Shared then
			self.Shared.FlightActive = false
		end
		syncFlightToggle(self, false)
		return
	end

	self.Flying = true
	if self.Shared then
		self.Shared.FlightActive = true
	end

	disconnect(self.FlightConnection)
	self.FlightConnection = nil
	clearFlightForce(self)

	backupHumanoid(self, humanoid)
	pcall(function()
		humanoid.Sit = false
		humanoid.AutoRotate = false
		humanoid.PlatformStand = true
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end)

	if self.FlightMode == "LinearVelocity" then
		local ok, attachment, linear = pcall(function()
			local att = Instance.new("Attachment")
			att.Name = "DeveloperFlightAttachment"
			att.Parent = root

			local lv = Instance.new("LinearVelocity")
			lv.Name = "DeveloperFlightLinearVelocity"
			lv.Attachment0 = att
			lv.RelativeTo = Enum.ActuatorRelativeTo.World
			lv.MaxForce = math.huge
			lv.VectorVelocity = Vector3.zero
			lv.Parent = root
			return att, lv
		end)

		if not ok or not attachment or not linear then
			stopFlight(self, true, true)
			return
		end

		self.FlightAttachment = attachment
		self.BodyVelocity = linear
	end

	self.FlightConnection = RunService.Heartbeat:Connect(function(dt)
		updateFlight(self, dt)
	end)
end

local function setFlight(self, enabled)
	if enabled then
		startFlight(self)
	else
		stopFlight(self, true, false)
	end
end

local function applyCharacterSettings(self)
	local humanoid = getHumanoid()
	if not humanoid or humanoid.Health <= 0 then
		return
	end

	backupHumanoid(self, humanoid)

	if self.StatsModified then
		pcall(function()
			humanoid.WalkSpeed = self.Speed
			if humanoid.UseJumpPower then
				humanoid.JumpPower = self.JumpPower
			else
				humanoid.JumpHeight = math.clamp(self.JumpPower / 7, 0, 100)
			end
		end)
	end

	if self.GravityModified then
		pcall(function()
			Workspace.Gravity = self.Gravity
		end)
	end
end

local function cacheCharacterParts(self, character)
	table.clear(self.NoclipParts)
	clearCharacterConnections(self)
	if not character then
		return
	end

	for _, item in ipairs(character:GetDescendants()) do
		if item:IsA("BasePart") then
			table.insert(self.NoclipParts, item)
		end
	end

	table.insert(self.CharacterConnections, character.DescendantAdded:Connect(function(item)
		if item:IsA("BasePart") then
			table.insert(self.NoclipParts, item)
		end
	end))
end

local function restoreNoclip(self)
	for part, original in pairs(self.OriginalCanCollide) do
		if part and part.Parent then
			pcall(function()
				part.CanCollide = original
			end)
		end
	end
	table.clear(self.OriginalCanCollide)
	table.clear(self.NoclipParts)
	clearCharacterConnections(self)
end

local function startNoclip(self)
	disconnect(self.NoclipConnection)
	self.NoclipConnection = nil

	local character = getCharacter()
	if character then
		cacheCharacterParts(self, character)
	end

	self.NoclipConnection = RunService.Stepped:Connect(function()
		if not self.Alive or not self.Noclip then
			return
		end

		for i = #self.NoclipParts, 1, -1 do
			local part = self.NoclipParts[i]
			if not part or not part.Parent then
				table.remove(self.NoclipParts, i)
			else
				if self.OriginalCanCollide[part] == nil then
					self.OriginalCanCollide[part] = part.CanCollide
				end
				if part.CanCollide then
					part.CanCollide = false
				end
			end
		end
	end)
end

function Movement:Init(context)
	if self.Alive then
		self:Cleanup()
	end

	Player = (context and context.Player) or Players.LocalPlayer
	self.Shared = (context and context.Shared) or {}
	self.Alive = true
	self.OriginalGravity = Workspace.Gravity
	self.Gravity = Workspace.Gravity
	self.StatsModified = false
	self.GravityModified = false

	local initialHumanoid = getHumanoid()
	if initialHumanoid then
		backupHumanoid(self, initialHumanoid)
		self.Speed = initialHumanoid.WalkSpeed
		if initialHumanoid.UseJumpPower then
			self.JumpPower = initialHumanoid.JumpPower
		else
			self.JumpPower = math.floor(initialHumanoid.JumpHeight * 7 + 0.5)
		end
	end

	addConnection(self, UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.UserInputType == Enum.UserInputType.Keyboard then
			Keys[input.KeyCode.Name] = true
		end
	end))

	addConnection(self, UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Keyboard then
			Keys[input.KeyCode.Name] = false
		end
	end))

	addConnection(self, UserInputService.WindowFocusReleased:Connect(function()
		table.clear(Keys)
	end))

	addConnection(self, UserInputService.TextBoxFocused:Connect(function()
		table.clear(Keys)
	end))

	addConnection(self, UserInputService.JumpRequest:Connect(function()
		if not self.Alive or not self.InfiniteJump then
			return
		end

		local humanoid = getHumanoid()
		if humanoid and humanoid.Health > 0 then
			pcall(function()
				humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
			end)
		end
	end))

	addConnection(self, Player.CharacterAdded:Connect(function(character)
		task.spawn(function()
			if not self.Alive or character ~= Player.Character then
				return
			end

			table.clear(self.OriginalCharacterSettings)
			table.clear(self.OriginalCanCollide)

			local humanoid = character:FindFirstChildOfClass("Humanoid") or character:WaitForChild("Humanoid", 5)
			if not self.Alive or character ~= Player.Character then
				return
			end

			if humanoid then
				backupHumanoid(self, humanoid)
				applyCharacterSettings(self)
			end

			if self.Noclip then
				startNoclip(self)
			end

			if self.Flying then
				local root = character:FindFirstChild("HumanoidRootPart") or character:WaitForChild("HumanoidRootPart", 5)
				if self.Alive and self.Flying and root and character == Player.Character then
					startFlight(self)
				end
			end
		end)
	end))

	local tab = context.Tab
	tab:CreateSection("飛行")
	tab:CreateDropdown({
		Name = "飛行模式",
		Options = { "座標模式", "線性速度" },
		CurrentOption = { "座標模式" },
		MultipleOptions = false,
		Flag = "DeveloperV5FlightMode",
		Callback = function(option)
			local selected = type(option) == "table" and option[1] or option
			self.FlightMode = selected == "線性速度" and "LinearVelocity" or "CFrame"
			if self.Flying then
				stopFlight(self, false, false)
				startFlight(self)
			end
		end
	})

	tab:CreateInput({
		Name = "飛行速度",
		CurrentValue = tostring(self.FlightSpeed),
		PlaceholderText = "輸入飛行速度（10～300）",
		RemoveTextAfterFocusLost = false,
		Flag = "DeveloperV5FlightSpeed",
		Callback = function(value)
			local number = tonumber(value)
			if number then
				self.FlightSpeed = math.clamp(number, 10, 300)
			end
		end
	})

	self.FlightToggle = tab:CreateToggle({
		Name = "飛行",
		CurrentValue = false,
		Flag = "DeveloperV5Fly",
		Callback = function(value)
			setFlight(self, value)
		end
	})

	tab:CreateSection("角色")
	tab:CreateToggle({
		Name = "穿牆",
		CurrentValue = false,
		Flag = "DeveloperV5Noclip",
		Callback = function(value)
			self.Noclip = value
			if value then
				startNoclip(self)
			else
				disconnect(self.NoclipConnection)
				self.NoclipConnection = nil
				restoreNoclip(self)
			end
		end
	})

	tab:CreateToggle({
		Name = "無限跳躍",
		CurrentValue = false,
		Flag = "DeveloperV5InfiniteJump",
		Callback = function(value)
			self.InfiniteJump = value
		end
	})

	tab:CreateInput({
		Name = "移動速度",
		CurrentValue = tostring(self.Speed),
		PlaceholderText = "輸入移動速度（0～250）",
		RemoveTextAfterFocusLost = false,
		Flag = "DeveloperV5WalkSpeed",
		Callback = function(value)
			local number = tonumber(value)
			if number then
				self.Speed = math.clamp(number, 0, 250)
				self.StatsModified = true
				applyCharacterSettings(self)
			end
		end
	})

	tab:CreateInput({
		Name = "跳躍力",
		CurrentValue = tostring(self.JumpPower),
		PlaceholderText = "輸入跳躍力（0～250）",
		RemoveTextAfterFocusLost = false,
		Flag = "DeveloperV5JumpPower",
		Callback = function(value)
			local number = tonumber(value)
			if number then
				self.JumpPower = math.clamp(number, 0, 250)
				self.StatsModified = true
				applyCharacterSettings(self)
			end
		end
	})

	tab:CreateInput({
		Name = "重力",
		CurrentValue = tostring(self.Gravity),
		PlaceholderText = "輸入重力（0～400）",
		RemoveTextAfterFocusLost = false,
		Flag = "DeveloperV5Gravity",
		Callback = function(value)
			local number = tonumber(value)
			if number then
				self.Gravity = math.clamp(number, 0, 400)
				self.GravityModified = true
				pcall(function()
					Workspace.Gravity = self.Gravity
				end)
			end
		end
	})

	tab:CreateButton({
		Name = "重設移動設定",
		Callback = function()
			self.StatsModified = false
			self.GravityModified = false
			local humanoid = getHumanoid()
			if humanoid and self.OriginalCharacterSettings[humanoid] then
				local original = self.OriginalCharacterSettings[humanoid]
				self.Speed = original.WalkSpeed
				self.JumpPower = original.UseJumpPower and original.JumpPower or math.floor(original.JumpHeight * 7 + 0.5)
				restoreHumanoid(self, humanoid)
			else
				self.Speed = 16
				self.JumpPower = 50
			end
			self.Gravity = self.OriginalGravity or 196.2
			pcall(function()
				Workspace.Gravity = self.Gravity
			end)
		end
	})

	self.Shared.StopFlight = function()
		stopFlight(self, true, true)
	end

	if self.Shared.FreeCamActive and type(self.Shared.StopFreeCam) == "function" then
		pcall(self.Shared.StopFreeCam)
	end
end

function Movement:Cleanup()
	if not self.Alive then
		return
	end

	self.Alive = false
	stopFlight(self, true, false)

	disconnect(self.NoclipConnection)
	self.NoclipConnection = nil
	self.Noclip = false
	self.InfiniteJump = false
	restoreNoclip(self)

	local humanoid = getHumanoid()
	if humanoid then
		restoreHumanoid(self, humanoid)
	end

	if self.OriginalGravity ~= nil then
		pcall(function()
			Workspace.Gravity = self.OriginalGravity
		end)
	end

	clearCharacterConnections(self)

	for i = #self.Connections, 1, -1 do
		disconnect(self.Connections[i])
		self.Connections[i] = nil
	end

	table.clear(self.OriginalCharacterSettings)
	table.clear(Keys)

	self.FlightToggle = nil
	self.StatsModified = false
	self.GravityModified = false

	if self.Shared then
		self.Shared.FlightActive = false
		self.Shared.StopFlight = nil
	end
end

return Movement
