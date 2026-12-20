local Teleport = {
	Connections = {},
	Bookmarks = {},
	CenterRayDistance = 1000,
	HotkeyEnabled = false,
	SelectedBookmark = nil,
	PendingBookmark = nil,
	BookmarkDropdown = nil,
	CachedSpawn = nil,
	LastCFrame = nil,
	Tab = nil,
	Alive = false
}

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Player = Players.LocalPlayer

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

local function isFinite(value)
	return type(value) == "number" and value == value and math.abs(value) ~= math.huge
end

local function trim(value)
	return (tostring(value or "")):gsub("^%s+", ""):gsub("%s+$", "")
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

local function isAlive()
	local humanoid = getHumanoid()
	return humanoid ~= nil and humanoid.Health > 0
end

local function teleportToCFrame(self, cf, yOffset, recordHistory)
	local character = getCharacter()
	local root = getRoot()
	local humanoid = getHumanoid()
	if not character or not root or not humanoid or humanoid.Health <= 0 then
		return false
	end

	if recordHistory ~= false then
		self.LastCFrame = root.CFrame
	end

	local targetCF = (yOffset and yOffset ~= 0) and (cf + Vector3.new(0, yOffset, 0)) or cf

	local ok = pcall(function()
		if humanoid.Sit then
			humanoid.Sit = false
		end
		character:PivotTo(targetCF)
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end)
	return ok
end

local function centerRayTeleport(self)
	local camera = Workspace.CurrentCamera
	local character = getCharacter()
	if not camera or not character or not isAlive() then
		return false
	end

	local viewport = camera.ViewportSize
	local ray = camera:ViewportPointToRay(viewport.X * 0.5, viewport.Y * 0.5)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }

	local result = Workspace:Raycast(ray.Origin, ray.Direction * self.CenterRayDistance, params)
	if not result then
		return false
	end

	local position = result.Position + result.Normal * 2.5 + Vector3.yAxis * 2.5
	local look = Vector3.new(camera.CFrame.LookVector.X, 0, camera.CFrame.LookVector.Z)
	if look.Magnitude < 0.01 then
		look = Vector3.new(0, 0, -1)
	else
		look = look.Unit
	end

	return teleportToCFrame(self, CFrame.lookAt(position, position + look), 0, true)
end

local function findSpawnLocation(self)
	local respawn = Player and Player.RespawnLocation
	if respawn and respawn:IsA("BasePart") and respawn.Parent then
		return respawn
	end

	if self.CachedSpawn and self.CachedSpawn.Parent then
		return self.CachedSpawn
	end

	for _, child in ipairs(Workspace:GetChildren()) do
		if child:IsA("SpawnLocation") then
			self.CachedSpawn = child
			return child
		end
	end

	local ok, found = pcall(function()
		return Workspace:FindFirstChildWhichIsA("SpawnLocation", true)
	end)
	if ok and found then
		self.CachedSpawn = found
		return found
	end

	return nil
end

local function spawnTeleport(self)
	local spawn = findSpawnLocation(self)
	if not spawn then
		return false
	end
	local lift = (spawn.Size.Y * 0.5) + 3.5
	return teleportToCFrame(self, spawn.CFrame, lift, true)
end

local function getSortedBookmarkNames(self)
	local names = {}
	for name in pairs(self.Bookmarks) do
		table.insert(names, name)
	end
	table.sort(names)
	return names
end

local function refreshBookmarkDropdown(self)
	local names = getSortedBookmarkNames(self)
	if self.SelectedBookmark and not self.Bookmarks[self.SelectedBookmark] then
		self.SelectedBookmark = names[1]
	elseif not self.SelectedBookmark then
		self.SelectedBookmark = names[1]
	end

	if self.BookmarkDropdown and type(self.BookmarkDropdown.Refresh) == "function" then
		pcall(function()
			self.BookmarkDropdown:Refresh(names)
		end)
	elseif self.Tab and type(self.Tab.RefreshDropdown) == "function" then
		pcall(function()
			self.Tab:RefreshDropdown("DeveloperV5Bookmark", names)
		end)
	end
end

function Teleport:Init(context)
	if self.Alive then
		self:Cleanup()
	end

	Player = (context and context.Player) or Players.LocalPlayer
	self.Alive = true
	self.HotkeyEnabled = false

	local tab = context.Tab
	self.Tab = tab

	addConnection(self, UserInputService.InputBegan:Connect(function(input, processed)
		if processed or not self.Alive or not self.HotkeyEnabled then
			return
		end
		if UserInputService:GetFocusedTextBox() then
			return
		end
		if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == Enum.KeyCode.T then
			centerRayTeleport(self)
		end
	end))

	tab:CreateSection("快速傳送")

	tab:CreateToggle({
		Name = "T 鍵準心傳送",
		CurrentValue = false,
		Flag = "DeveloperV5CenterRayHotkey",
		Callback = function(value)
			self.HotkeyEnabled = value
		end
	})

	tab:CreateButton({
		Name = "準心位置傳送",
		Callback = function()
			centerRayTeleport(self)
		end
	})

	tab:CreateButton({
		Name = "傳送到出生點",
		Callback = function()
			spawnTeleport(self)
		end
	})

	tab:CreateButton({
		Name = "返回上一個位置",
		Callback = function()
			if self.LastCFrame then
				teleportToCFrame(self, self.LastCFrame, 0, true)
			end
		end
	})

	tab:CreateSection("座標傳送")
	local xValue, yValue, zValue = 0, 10, 0

	tab:CreateInput({
		Name = "X 座標",
		CurrentValue = "0",
		PlaceholderText = "輸入 X 座標",
		RemoveTextAfterFocusLost = false,
		Callback = function(value)
			local number = tonumber(trim(value))
			if isFinite(number) then
				xValue = math.clamp(number, -1000000, 1000000)
			end
		end
	})

	tab:CreateInput({
		Name = "Y 座標",
		CurrentValue = "10",
		PlaceholderText = "輸入 Y 座標",
		RemoveTextAfterFocusLost = false,
		Callback = function(value)
			local number = tonumber(trim(value))
			if isFinite(number) then
				yValue = math.clamp(number, -1000000, 1000000)
			end
		end
	})

	tab:CreateInput({
		Name = "Z 座標",
		CurrentValue = "0",
		PlaceholderText = "輸入 Z 座標",
		RemoveTextAfterFocusLost = false,
		Callback = function(value)
			local number = tonumber(trim(value))
			if isFinite(number) then
				zValue = math.clamp(number, -1000000, 1000000)
			end
		end
	})

	tab:CreateButton({
		Name = "傳送到指定座標",
		Callback = function()
			teleportToCFrame(self, CFrame.new(xValue, yValue, zValue), 0, true)
		end
	})

	tab:CreateSection("位置書籤")
	tab:CreateInput({
		Name = "書籤名稱",
		PlaceholderText = "輸入書籤名稱",
		RemoveTextAfterFocusLost = false,
		Callback = function(value)
			self.PendingBookmark = trim(value):sub(1, 40)
		end
	})

	tab:CreateButton({
		Name = "儲存目前位置",
		Callback = function()
			local root = getRoot()
			local name = trim(self.PendingBookmark)
			if root and name ~= "" then
				self.Bookmarks[name] = root.CFrame
				self.SelectedBookmark = name
				refreshBookmarkDropdown(self)
			end
		end
	})

	self.BookmarkDropdown = tab:CreateDropdown({
		Name = "選擇書籤",
		Options = {},
		CurrentOption = {},
		MultipleOptions = false,
		Flag = "DeveloperV5Bookmark",
		Callback = function(option)
			if type(option) == "table" then
				self.SelectedBookmark = option[1]
			elseif type(option) == "string" then
				self.SelectedBookmark = option
			else
				self.SelectedBookmark = nil
			end
		end
	})

	tab:CreateButton({
		Name = "傳送到書籤",
		Callback = function()
			local cf = self.SelectedBookmark and self.Bookmarks[self.SelectedBookmark]
			if cf then
				teleportToCFrame(self, cf, 0.5, true)
			end
		end
	})

	tab:CreateButton({
		Name = "刪除選取書籤",
		Callback = function()
			if self.SelectedBookmark and self.Bookmarks[self.SelectedBookmark] then
				self.Bookmarks[self.SelectedBookmark] = nil
				self.SelectedBookmark = nil
				refreshBookmarkDropdown(self)
			end
		end
	})

	tab:CreateButton({
		Name = "重新整理書籤列表",
		Callback = function()
			refreshBookmarkDropdown(self)
		end
	})

	tab:CreateButton({
		Name = "清除所有書籤",
		Callback = function()
			table.clear(self.Bookmarks)
			self.SelectedBookmark = nil
			refreshBookmarkDropdown(self)
		end
	})
end

function Teleport:Cleanup()
	if not self.Alive then
		return
	end

	self.Alive = false
	self.HotkeyEnabled = false

	for i = #self.Connections, 1, -1 do
		disconnect(self.Connections[i])
		self.Connections[i] = nil
	end

	table.clear(self.Bookmarks)
	self.PendingBookmark = nil
	self.SelectedBookmark = nil
	self.BookmarkDropdown = nil
	self.CachedSpawn = nil
	self.LastCFrame = nil
	self.Tab = nil
end

return Teleport
