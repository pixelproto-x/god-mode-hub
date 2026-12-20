local Visuals = {
	Connections = {},
	Fullbright = false,
	RemoveAtmosphere = false,
	RemovePostEffects = false,
	FreeCam = false,
	FOV = 70,
	OriginalLighting = nil,
	OriginalFOV = nil,
	OriginalCameraMinZoomDistance = nil,
	OriginalCameraMaxZoomDistance = nil,
	OriginalCameraMode = nil,
	ZoomUnlock = false,
	ZoomMaxDistance = 10000,
	ZoomMinDistance = 0.5,
	ZoomDistance = 12,
	ZoomStep = 60,
	OriginalZoomDistance = nil,
	ZoomConnection = nil,
	ZoomPropertyConnection1 = nil,
	ZoomPropertyConnection2 = nil,
	ZoomActionBound = false,
	FreeCamCharacter = nil,
	FreeCamCharacterCFrame = nil,
	FreeCamHumanoidBackup = nil,
	AtmosphereBackup = {},
	PostEffectsBackup = {},
	FreeCamBackup = nil,
	FreeCamPosition = nil,
	FreeCamYaw = 0,
	FreeCamPitch = 0,
	FreeCamInputConnection = nil,
	FreeCamHeartbeatConnection = nil,
	AtmosphereConnection = nil,
	PostEffectConnection = nil,
	AtmosphereToken = 0,
	PostEffectToken = 0,
	RadarToken = 0,
	Shared = nil,
	Alive = false,
	FreeCamRotating = false,
	UpdatingToggle = false,
	ObjectRadar = false,
	ObjectRadarMode = "全部物件",
	ObjectRadarMax = 80,
	ObjectRadarDistance = 250,
	ObjectRadarRefresh = 1.5,
	ObjectRadarThread = nil,
	ObjectRadarFolder = nil,
	ObjectRadarCache = {},
	RealisticLighting = false,
	RealisticAtmosphere = nil,
	RealisticColorCorrection = nil,
	RealisticBloom = nil,
	RealisticSunRays = nil,
	RealisticDepthOfField = nil,
	Toggles = {}
}

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local Player = Players.LocalPlayer
local Keys = {}

local RADAR_SCAN_BATCH = 120
local RADAR_MAX_DEPTH = 5
local REALISTIC_PREFIX = "DeveloperV5_Realistic_"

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

local function syncToggle(self, key, state)
	local toggle = self.Toggles[key]
	if toggle and type(toggle.Set) == "function" then
		self.UpdatingToggle = true
		pcall(function()
			toggle:Set(state)
		end)
		self.UpdatingToggle = false
	end
end

local function getCamera()
	return Workspace.CurrentCamera
end

local function getCharacter()
	return Player and Player.Character
end

local function getHumanoid()
	local character = getCharacter()
	return character and character:FindFirstChildOfClass("Humanoid")
end

local function getRoot()
	local character = getCharacter()
	if not character then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart") or character.PrimaryPart
end

local function isRealisticInstance(item)
	return item ~= nil and type(item.Name) == "string" and item.Name:sub(1, #REALISTIC_PREFIX) == REALISTIC_PREFIX
end

local function backupFOV(self)
	if self.OriginalFOV ~= nil then
		return
	end
	local camera = getCamera()
	self.OriginalFOV = camera and camera.FieldOfView or 70
	self.FOV = self.OriginalFOV
end

local function backupLighting(self)
	if self.OriginalLighting then
		return
	end

	local lightingStyle = nil
	pcall(function()
		lightingStyle = Lighting.LightingStyle
	end)

	local prioritizeQuality = nil
	pcall(function()
		prioritizeQuality = Lighting.PrioritizeLightingQuality
	end)

	self.OriginalLighting = {
		Brightness = Lighting.Brightness,
		ClockTime = Lighting.ClockTime,
		FogStart = Lighting.FogStart,
		FogEnd = Lighting.FogEnd,
		FogColor = Lighting.FogColor,
		GlobalShadows = Lighting.GlobalShadows,
		ExposureCompensation = Lighting.ExposureCompensation,
		Ambient = Lighting.Ambient,
		OutdoorAmbient = Lighting.OutdoorAmbient,
		ColorShift_Top = Lighting.ColorShift_Top,
		ColorShift_Bottom = Lighting.ColorShift_Bottom,
		EnvironmentDiffuseScale = Lighting.EnvironmentDiffuseScale,
		EnvironmentSpecularScale = Lighting.EnvironmentSpecularScale,
		ShadowSoftness = Lighting.ShadowSoftness,
		PrioritizeLightingQuality = prioritizeQuality,
		LightingStyle = lightingStyle
	}
end

local function restoreOriginalLighting(self)
	local original = self.OriginalLighting
	if not original then
		return
	end

	pcall(function()
		Lighting.Brightness = original.Brightness
		Lighting.ClockTime = original.ClockTime
		Lighting.FogStart = original.FogStart
		Lighting.FogEnd = original.FogEnd
		Lighting.FogColor = original.FogColor
		Lighting.GlobalShadows = original.GlobalShadows
		Lighting.ExposureCompensation = original.ExposureCompensation
		Lighting.Ambient = original.Ambient
		Lighting.OutdoorAmbient = original.OutdoorAmbient
		Lighting.ColorShift_Top = original.ColorShift_Top
		Lighting.ColorShift_Bottom = original.ColorShift_Bottom
		Lighting.EnvironmentDiffuseScale = original.EnvironmentDiffuseScale
		Lighting.EnvironmentSpecularScale = original.EnvironmentSpecularScale
		Lighting.ShadowSoftness = original.ShadowSoftness
	end)

	if original.PrioritizeLightingQuality ~= nil then
		pcall(function()
			Lighting.PrioritizeLightingQuality = original.PrioritizeLightingQuality
		end)
	end

	if original.LightingStyle ~= nil then
		pcall(function()
			Lighting.LightingStyle = original.LightingStyle
		end)
	end
end

local function destroyRealisticEffect(self, field)
	local effect = self[field]
	if effect then
		pcall(function()
			effect:Destroy()
		end)
		self[field] = nil
	end
end

local function clearRealisticEffects(self)
	destroyRealisticEffect(self, "RealisticColorCorrection")
	destroyRealisticEffect(self, "RealisticBloom")
	destroyRealisticEffect(self, "RealisticSunRays")
	destroyRealisticEffect(self, "RealisticDepthOfField")
	destroyRealisticEffect(self, "RealisticAtmosphere")
end

local function setFullbright(self, enabled, fromToggle)
	enabled = enabled == true
	if not fromToggle then
		syncToggle(self, "Fullbright", enabled)
	end

	if enabled then
		backupLighting(self)

		if self.RealisticLighting then
			self.RealisticLighting = false
			clearRealisticEffects(self)
			syncToggle(self, "RealisticLighting", false)
		end

		self.Fullbright = true

		pcall(function()
			Lighting.Brightness = 3
			Lighting.ClockTime = 14
			Lighting.FogStart = 100000
			Lighting.FogEnd = 100000
			Lighting.GlobalShadows = false
			Lighting.ExposureCompensation = 0
		end)
		return
	end

	self.Fullbright = false
	if not self.RealisticLighting then
		restoreOriginalLighting(self)
	end
end

local function disableAtmosphereItem(self, item)
	if not item or not item:IsA("Atmosphere") or isRealisticInstance(item) then
		return
	end

	if self.AtmosphereBackup[item] == nil then
		self.AtmosphereBackup[item] = {
			Density = item.Density,
			Offset = item.Offset,
			Haze = item.Haze,
			Glare = item.Glare
		}
	end

	pcall(function()
		item.Density = 0
		item.Offset = 0
		item.Haze = 0
		item.Glare = 0
	end)
end

local function restoreAtmosphere(self)
	for item, state in pairs(self.AtmosphereBackup) do
		if item and item.Parent and state then
			pcall(function()
				item.Density = state.Density
				item.Offset = state.Offset
				item.Haze = state.Haze
				item.Glare = state.Glare
			end)
		end
	end
	table.clear(self.AtmosphereBackup)
end

local function stopAtmosphereWatcher(self)
	self.AtmosphereToken += 1
	disconnect(self.AtmosphereConnection)
	self.AtmosphereConnection = nil
end

local function setRemoveAtmosphere(self, enabled, fromToggle)
	enabled = enabled == true
	self.RemoveAtmosphere = enabled
	stopAtmosphereWatcher(self)

	if not fromToggle then
		syncToggle(self, "RemoveAtmosphere", enabled)
	end

	if not enabled then
		restoreAtmosphere(self)
		return
	end

	local token = self.AtmosphereToken
	task.spawn(function()
		local items = Lighting:GetChildren()
		for i = 1, #items do
			if not self.Alive or not self.RemoveAtmosphere or self.AtmosphereToken ~= token then
				return
			end
			disableAtmosphereItem(self, items[i])
		end
	end)

	self.AtmosphereConnection = Lighting.ChildAdded:Connect(function(item)
		if self.Alive and self.RemoveAtmosphere then
			task.defer(function()
				if self.Alive and self.RemoveAtmosphere and item and item.Parent then
					disableAtmosphereItem(self, item)
				end
			end)
		end
	end)
end

local function isPostEffect(item)
	return item ~= nil and item:IsA("PostEffect")
end

local function disablePostEffectItem(self, item)
	if not isPostEffect(item) or isRealisticInstance(item) then
		return
	end

	if self.PostEffectsBackup[item] == nil then
		self.PostEffectsBackup[item] = item.Enabled
	end

	pcall(function()
		item.Enabled = false
	end)
end

local function restorePostEffects(self)
	for item, original in pairs(self.PostEffectsBackup) do
		if item and item.Parent then
			pcall(function()
				item.Enabled = original
			end)
		end
	end
	table.clear(self.PostEffectsBackup)
end

local function stopPostEffectWatcher(self)
	self.PostEffectToken += 1
	disconnect(self.PostEffectConnection)
	self.PostEffectConnection = nil
end

local function setRemovePostEffects(self, enabled, fromToggle)
	enabled = enabled == true
	self.RemovePostEffects = enabled
	stopPostEffectWatcher(self)

	if not fromToggle then
		syncToggle(self, "RemovePostEffects", enabled)
	end

	if not enabled then
		restorePostEffects(self)
		return
	end

	local token = self.PostEffectToken
	task.spawn(function()
		local items = Lighting:GetDescendants()
		for i = 1, #items do
			if not self.Alive or not self.RemovePostEffects or self.PostEffectToken ~= token then
				return
			end
			disablePostEffectItem(self, items[i])
			if i % 100 == 0 then
				task.wait()
			end
		end
	end)

	self.PostEffectConnection = Lighting.DescendantAdded:Connect(function(item)
		if self.Alive and self.RemovePostEffects then
			task.defer(function()
				if self.Alive and self.RemovePostEffects and item and item.Parent then
					disablePostEffectItem(self, item)
				end
			end)
		end
	end)
end

local function backupZoom(self)
	if self.OriginalCameraMinZoomDistance ~= nil then
		return
	end

	self.OriginalCameraMinZoomDistance = Player.CameraMinZoomDistance
	self.OriginalCameraMaxZoomDistance = Player.CameraMaxZoomDistance
	self.OriginalCameraMode = Player.CameraMode

	local camera = getCamera()
	local root = getRoot()

	if camera and root then
		self.ZoomDistance = math.clamp(
			(camera.CFrame.Position - root.Position).Magnitude,
			self.ZoomMinDistance,
			self.ZoomMaxDistance
		)
	end

	self.OriginalZoomDistance = self.ZoomDistance
end

local function isMouseOverGui()
	local playerGui = Player and Player:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return false
	end

	local pos = UserInputService:GetMouseLocation()
	local inset = GuiService:GetGuiInset()
	local ok, objects = pcall(function()
		return playerGui:GetGuiObjectsAtPosition(pos.X - inset.X, pos.Y - inset.Y)
	end)

	if not ok or type(objects) ~= "table" then
		return false
	end

	for _, object in ipairs(objects) do
		if object and object:IsA("GuiObject") and object.Visible then
			local gui = object:FindFirstAncestorOfClass("ScreenGui")
			if not gui or gui.Enabled then
				if object:IsA("ScrollingFrame") or object.Active or object.BackgroundTransparency < 1 then
					return true
				end
			end
		end
	end

	return false
end

local function stopZoomWatcher(self)
	disconnect(self.ZoomConnection)
	disconnect(self.ZoomPropertyConnection1)
	disconnect(self.ZoomPropertyConnection2)

	if self.ZoomActionBound then
		pcall(function()
			ContextActionService:UnbindAction("DeveloperV5ZoomWheel")
		end)
		self.ZoomActionBound = false
	end

	self.ZoomConnection = nil
	self.ZoomPropertyConnection1 = nil
	self.ZoomPropertyConnection2 = nil
end

local function enforceZoomLimit(self)
	if not self.Alive or not self.ZoomUnlock then
		return
	end

	pcall(function()
		if Player.CameraMode ~= Enum.CameraMode.Classic then
			Player.CameraMode = Enum.CameraMode.Classic
		end
		if math.abs(Player.CameraMinZoomDistance - self.ZoomDistance) > 0.01 then
			Player.CameraMinZoomDistance = self.ZoomDistance
		end
		if math.abs(Player.CameraMaxZoomDistance - self.ZoomDistance) > 0.01 then
			Player.CameraMaxZoomDistance = self.ZoomDistance
		end
	end)
end

local function setZoomDistance(self, distance)
	self.ZoomDistance = math.clamp(distance, self.ZoomMinDistance, self.ZoomMaxDistance)
	enforceZoomLimit(self)
end

local function zoomAction(self, _, inputState, inputObject)
	if not self.Alive or not self.ZoomUnlock or self.FreeCam then
		return Enum.ContextActionResult.Pass
	end

	if inputObject.UserInputType ~= Enum.UserInputType.MouseWheel then
		return Enum.ContextActionResult.Pass
	end

	if isMouseOverGui() then
		return Enum.ContextActionResult.Pass
	end

	if inputState ~= Enum.UserInputState.Change then
		return Enum.ContextActionResult.Sink
	end

	local delta = inputObject.Position.Z
	if delta == 0 then
		return Enum.ContextActionResult.Sink
	end

	setZoomDistance(self, self.ZoomDistance - delta * self.ZoomStep)
	return Enum.ContextActionResult.Sink
end

local function setZoomUnlock(self, enabled, fromToggle)
	enabled = enabled == true
	backupZoom(self)
	stopZoomWatcher(self)

	self.ZoomUnlock = enabled
	if not fromToggle then
		syncToggle(self, "ZoomUnlock", enabled)
	end

	if not self.ZoomUnlock then
		pcall(function()
			if self.OriginalCameraMinZoomDistance ~= nil then
				Player.CameraMinZoomDistance = self.OriginalCameraMinZoomDistance
			end
			if self.OriginalCameraMaxZoomDistance ~= nil then
				Player.CameraMaxZoomDistance = self.OriginalCameraMaxZoomDistance
			end
			Player.CameraMode = self.OriginalCameraMode or Enum.CameraMode.Classic
		end)
		return
	end

	local camera = getCamera()
	local root = getRoot()
	if camera and root then
		self.ZoomDistance = math.clamp(
			(camera.CFrame.Position - root.Position).Magnitude,
			self.ZoomMinDistance,
			self.ZoomMaxDistance
		)
	end

	enforceZoomLimit(self)

	ContextActionService:BindActionAtPriority(
		"DeveloperV5ZoomWheel",
		function(actionName, inputState, inputObject)
			return zoomAction(self, actionName, inputState, inputObject)
		end,
		false,
		3000,
		Enum.UserInputType.MouseWheel
	)
	self.ZoomActionBound = true

	self.ZoomPropertyConnection1 = Player:GetPropertyChangedSignal("CameraMinZoomDistance"):Connect(function()
		if self.Alive and self.ZoomUnlock then
			enforceZoomLimit(self)
		end
	end)

	self.ZoomPropertyConnection2 = Player:GetPropertyChangedSignal("CameraMaxZoomDistance"):Connect(function()
		if self.Alive and self.ZoomUnlock then
			enforceZoomLimit(self)
		end
	end)

	local accumulator = 0
	self.ZoomConnection = RunService.Heartbeat:Connect(function(dt)
		if not self.Alive or not self.ZoomUnlock then
			return
		end
		accumulator += dt
		if accumulator < 0.15 then
			return
		end
		accumulator = 0
		enforceZoomLimit(self)
	end)
end

local function stopFreeCamConnections(self)
	disconnect(self.FreeCamInputConnection)
	disconnect(self.FreeCamHeartbeatConnection)
	self.FreeCamInputConnection = nil
	self.FreeCamHeartbeatConnection = nil
end

local function rotationCFrame(self)
	return CFrame.fromOrientation(self.FreeCamPitch, self.FreeCamYaw, 0)
end

local function restoreFreeCamCharacter(self)
	local backup = self.FreeCamHumanoidBackup
	local humanoid = backup and backup.Humanoid

	if humanoid and humanoid.Parent and backup then
		pcall(function()
			humanoid.WalkSpeed = backup.WalkSpeed
			humanoid.JumpPower = backup.JumpPower
			humanoid.JumpHeight = backup.JumpHeight
			humanoid.UseJumpPower = backup.UseJumpPower
			humanoid.AutoRotate = backup.AutoRotate
		end)
	end

	self.FreeCamHumanoidBackup = nil
	self.FreeCamCharacter = nil
	self.FreeCamCharacterCFrame = nil
end

local function setMouseNormal()
	pcall(function()
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = true
	end)
end

local function setMouseRotate()
	pcall(function()
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		UserInputService.MouseIconEnabled = false
	end)
end

local function stopFreeCam(self, notifyShared, syncUi)
	local wasActive = self.FreeCam
	self.FreeCam = false
	self.FreeCamRotating = false

	stopFreeCamConnections(self)
	setMouseNormal()

	local camera = getCamera()
	local backup = self.FreeCamBackup

	if camera then
		if backup then
			pcall(function()
				camera.CFrame = backup.CFrame
				camera.FieldOfView = self.FOV or backup.FieldOfView
				camera.CameraType = backup.CameraType
				if backup.CameraSubject and backup.CameraSubject.Parent then
					camera.CameraSubject = backup.CameraSubject
				else
					local humanoid = getHumanoid()
					if humanoid then
						camera.CameraSubject = humanoid
					end
				end
			end)
		else
			pcall(function()
				camera.CameraType = Enum.CameraType.Custom
				local humanoid = getHumanoid()
				if humanoid then
					camera.CameraSubject = humanoid
				end
			end)
		end
	end

	restoreFreeCamCharacter(self)

	self.FreeCamBackup = nil
	self.FreeCamPosition = nil

	if notifyShared and self.Shared then
		self.Shared.FreeCamActive = false
	end

	if syncUi and wasActive then
		syncToggle(self, "FreeCam", false)
	end
end

local function startFreeCam(self, fromToggle)
	if not self.Alive then
		return
	end

	if self.Shared and self.Shared.FlightActive and type(self.Shared.StopFlight) == "function" then
		pcall(self.Shared.StopFlight)
	end

	local camera = getCamera()
	if not camera then
		if not fromToggle then
			syncToggle(self, "FreeCam", false)
		end
		return
	end

	stopFreeCam(self, false, false)
	backupFOV(self)

	self.FreeCam = true
	self.FreeCamRotating = false

	if not fromToggle then
		syncToggle(self, "FreeCam", true)
	end

	if self.Shared then
		self.Shared.FreeCamActive = true
	end

	self.FreeCamBackup = {
		CFrame = camera.CFrame,
		FieldOfView = camera.FieldOfView,
		CameraType = camera.CameraType,
		CameraSubject = camera.CameraSubject
	}

	local character = getCharacter()
	local humanoid = getHumanoid()
	local root = getRoot()

	if humanoid and root and humanoid.Health > 0 then
		self.FreeCamCharacter = character
		self.FreeCamCharacterCFrame = root.CFrame
		self.FreeCamHumanoidBackup = {
			Humanoid = humanoid,
			WalkSpeed = humanoid.WalkSpeed,
			JumpPower = humanoid.JumpPower,
			JumpHeight = humanoid.JumpHeight,
			UseJumpPower = humanoid.UseJumpPower,
			AutoRotate = humanoid.AutoRotate
		}

		pcall(function()
			humanoid.WalkSpeed = 0
			if humanoid.UseJumpPower then
				humanoid.JumpPower = 0
			else
				humanoid.JumpHeight = 0
			end
			humanoid.AutoRotate = false
			humanoid:Move(Vector3.zero, false)
		end)
	end

	local rx, ry = camera.CFrame:ToOrientation()
	self.FreeCamPitch = math.clamp(rx, math.rad(-89), math.rad(89))
	self.FreeCamYaw = ry
	self.FreeCamPosition = camera.CFrame.Position

	pcall(function()
		camera.CameraType = Enum.CameraType.Scriptable
	end)
	setMouseNormal()

	self.FreeCamInputConnection = UserInputService.InputChanged:Connect(function(input)
		if not self.Alive or not self.FreeCam or not self.FreeCamRotating then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			self.FreeCamYaw -= input.Delta.X * 0.0025
			self.FreeCamPitch = math.clamp(
				self.FreeCamPitch - input.Delta.Y * 0.0025,
				math.rad(-89),
				math.rad(89)
			)
		end
	end)

	self.FreeCamHeartbeatConnection = RunService.Heartbeat:Connect(function(dt)
		if not self.Alive or not self.FreeCam then
			return
		end

		local currentCamera = getCamera()
		if not currentCamera then
			return
		end

		local clampedDt = math.min(dt or 0.016, 0.1)

		local lockedCharacter = self.FreeCamCharacter
		if lockedCharacter and lockedCharacter.Parent then
			local lockedRoot = lockedCharacter:FindFirstChild("HumanoidRootPart") or lockedCharacter.PrimaryPart
			local lockedHumanoid = lockedCharacter:FindFirstChildOfClass("Humanoid")
			if lockedRoot and self.FreeCamCharacterCFrame then
				pcall(function()
					lockedRoot.CFrame = self.FreeCamCharacterCFrame
					lockedRoot.AssemblyLinearVelocity = Vector3.zero
					lockedRoot.AssemblyAngularVelocity = Vector3.zero
				end)
			end
			if lockedHumanoid and lockedHumanoid.Health > 0 then
				pcall(function()
					lockedHumanoid:Move(Vector3.zero, false)
				end)
			end
		end

		local rotation = rotationCFrame(self)
		local forward = (Keys.W and 1 or 0) + (Keys.S and -1 or 0)
		local side = (Keys.D and 1 or 0) + (Keys.A and -1 or 0)
		local vertical = (Keys.Space and 1 or 0) - ((Keys.LeftControl or Keys.RightControl) and 1 or 0)

		local move = rotation.LookVector * forward + rotation.RightVector * side + Vector3.yAxis * vertical
		if move.Magnitude > 1 then
			move = move.Unit
		end

		local speed = (Keys.LeftShift or Keys.RightShift) and 180 or 70
		self.FreeCamPosition += move * speed * clampedDt

		pcall(function()
			currentCamera.CFrame = CFrame.new(self.FreeCamPosition) * rotation
			currentCamera.CameraType = Enum.CameraType.Scriptable
		end)

		if self.FreeCamRotating then
			if UserInputService.MouseBehavior ~= Enum.MouseBehavior.LockCenter then
				setMouseRotate()
			end
		else
			if UserInputService.MouseBehavior ~= Enum.MouseBehavior.Default then
				setMouseNormal()
			end
		end
	end)
end

local function objectRadarClassMatch(self, object)
	local mode = self.ObjectRadarMode
	if mode == "全部物件" then
		return object:IsA("BasePart") or object:IsA("Model") or object:IsA("Tool") or object:IsA("ProximityPrompt") or object:IsA("ClickDetector")
	elseif mode == "模型" then
		return object:IsA("Model")
	elseif mode == "零件" then
		return object:IsA("BasePart")
	elseif mode == "NPC" then
		return object:IsA("Model")
			and object:FindFirstChildOfClass("Humanoid") ~= nil
			and Players:GetPlayerFromCharacter(object) == nil
	elseif mode == "工具" then
		return object:IsA("Tool")
	elseif mode == "互動物件" then
		return object:IsA("ProximityPrompt") or object:IsA("ClickDetector")
	end
	return false
end

local function clearObjectRadar(self)
	if self.ObjectRadarFolder then
		pcall(function()
			self.ObjectRadarFolder:Destroy()
		end)
	end
	self.ObjectRadarFolder = nil
	table.clear(self.ObjectRadarCache)
end

local function getObjectPosition(object)
	if object:IsA("BasePart") then
		return object.Position
	end

	if object:IsA("Model") then
		local primary = object.PrimaryPart
		if primary then
			return primary.Position
		end
		local root = object:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			return root.Position
		end
		local ok, pivot = pcall(function()
			return object:GetPivot()
		end)
		if ok and pivot then
			return pivot.Position
		end
	end

	local parent = object.Parent
	if parent and parent:IsA("BasePart") then
		return parent.Position
	end
	if parent and parent:IsA("Model") then
		local root = parent:FindFirstChild("HumanoidRootPart") or parent.PrimaryPart
		if root and root:IsA("BasePart") then
			return root.Position
		end
	end

	return nil
end

local function destroyMarkerList(list)
	if not list then
		return
	end
	for i = 1, #list do
		local item = list[i]
		local marker = item and item.Marker
		if marker and marker.Parent then
			pcall(function()
				marker:Destroy()
			end)
		end
	end
end

local function buildObjectRadar(self, expectedToken)
	if not self.ObjectRadar or not self.Alive or self.RadarToken ~= expectedToken then
		return
	end

	local root = getRoot()
	local character = getCharacter()
	if not root then
		return
	end

	if not self.ObjectRadarFolder or not self.ObjectRadarFolder.Parent then
		local folder = Instance.new("Folder")
		folder.Name = "DeveloperV5_ObjectRadar"
		folder.Parent = Workspace
		self.ObjectRadarFolder = folder
	end

	local newMarkers = {}
	local queue = {}
	local head = 1
	local tail = 0
	local processed = 0
	local found = 0

	for _, child in ipairs(Workspace:GetChildren()) do
		if child ~= self.ObjectRadarFolder and child ~= Workspace.Terrain and child ~= Workspace.CurrentCamera and child ~= character then
			tail += 1
			queue[tail] = { node = child, depth = 1 }
		end
	end

	while head <= tail and found < self.ObjectRadarMax do
		if not self.Alive or not self.ObjectRadar or self.RadarToken ~= expectedToken then
			destroyMarkerList(newMarkers)
			return
		end

		local entry = queue[head]
		queue[head] = nil
		head += 1

		local object = entry.node
		local depth = entry.depth

		if object and object.Parent and object ~= self.ObjectRadarFolder and object ~= character then
			if objectRadarClassMatch(self, object) then
				local position = getObjectPosition(object)
				if position and (position - root.Position).Magnitude <= self.ObjectRadarDistance then
					local ok, marker = pcall(function()
						local part = Instance.new("Part")
						part.Name = "雷達標記"
						part.Shape = Enum.PartType.Ball
						part.Size = Vector3.new(0.35, 0.35, 0.35)
						part.Position = position
						part.Anchored = true
						part.CanCollide = false
						part.CanTouch = false
						part.CanQuery = false
						part.CastShadow = false
						part.Material = Enum.Material.Neon
						part.Parent = self.ObjectRadarFolder
						return part
					end)
					if ok and marker then
						found += 1
						newMarkers[found] = {
							Object = object,
							Marker = marker
						}
					end
				end
			end

			if depth < RADAR_MAX_DEPTH and found < self.ObjectRadarMax then
				local children = object:GetChildren()
				for i = 1, #children do
					local child = children[i]
					if child ~= self.ObjectRadarFolder and child ~= character and child ~= Workspace.Terrain and child ~= Workspace.CurrentCamera then
						tail += 1
						queue[tail] = { node = child, depth = depth + 1 }
					end
				end
			end
		end

		processed += 1
		if processed >= RADAR_SCAN_BATCH then
			processed = 0
			task.wait()
		end
	end

	if not self.Alive or not self.ObjectRadar or self.RadarToken ~= expectedToken then
		destroyMarkerList(newMarkers)
		return
	end

	local oldMarkers = self.ObjectRadarCache
	self.ObjectRadarCache = newMarkers
	destroyMarkerList(oldMarkers)
end

local function stopObjectRadar(self)
	self.RadarToken += 1
	if self.ObjectRadarThread and self.ObjectRadarThread ~= coroutine.running() then
		pcall(task.cancel, self.ObjectRadarThread)
	end
	self.ObjectRadarThread = nil
	clearObjectRadar(self)
end

local function startObjectRadar(self)
	stopObjectRadar(self)
	if not self.ObjectRadar or not self.Alive then
		return
	end

	local token = self.RadarToken
	self.ObjectRadarThread = task.spawn(function()
		while self.Alive and self.ObjectRadar and self.RadarToken == token do
			buildObjectRadar(self, token)
			local waited = 0
			while waited < self.ObjectRadarRefresh do
				if not self.Alive or not self.ObjectRadar or self.RadarToken ~= token then
					return
				end
				waited += task.wait(0.25)
			end
		end
	end)
end

local function setObjectRadar(self, enabled, fromToggle)
	self.ObjectRadar = enabled == true
	if not fromToggle then
		syncToggle(self, "ObjectRadar", self.ObjectRadar)
	end

	if self.ObjectRadar then
		startObjectRadar(self)
	else
		stopObjectRadar(self)
	end
end

local function createRealisticEffect(self, className, field)
	if self[field] and self[field].Parent then
		return self[field]
	end

	local effect = Instance.new(className)
	effect.Name = REALISTIC_PREFIX .. className
	effect.Parent = Lighting
	self[field] = effect
	return effect
end

local function configureRealisticLighting(self)
	if not self.RealisticLighting then
		return
	end

	backupLighting(self)

	pcall(function()
		Lighting.Brightness = 2
		Lighting.ExposureCompensation = 0.05
		Lighting.GlobalShadows = true
		Lighting.EnvironmentDiffuseScale = 1
		Lighting.EnvironmentSpecularScale = 1
		Lighting.ShadowSoftness = 0.15
		Lighting.FogEnd = 100000
		Lighting.Ambient = Color3.fromRGB(38, 42, 46)
		Lighting.OutdoorAmbient = Color3.fromRGB(70, 74, 78)
		Lighting.ColorShift_Top = Color3.fromRGB(255, 250, 240)
		Lighting.ColorShift_Bottom = Color3.fromRGB(205, 215, 225)
	end)

	pcall(function()
		Lighting.PrioritizeLightingQuality = true
	end)

	pcall(function()
		Lighting.LightingStyle = Enum.LightingStyle.Realistic
	end)

	destroyRealisticEffect(self, "RealisticAtmosphere")

	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Name = REALISTIC_PREFIX .. "Atmosphere"
	atmosphere.Density = 0.12
	atmosphere.Offset = 0.05
	atmosphere.Haze = 0.28
	atmosphere.Glare = 0.12
	atmosphere.Color = Color3.fromRGB(205, 218, 235)
	atmosphere.Decay = Color3.fromRGB(120, 125, 135)
	atmosphere.Parent = Lighting
	self.RealisticAtmosphere = atmosphere

	local colorCorrection = createRealisticEffect(self, "ColorCorrectionEffect", "RealisticColorCorrection")
	colorCorrection.Brightness = 0.015
	colorCorrection.Contrast = 0.08
	colorCorrection.Saturation = 0.04
	colorCorrection.TintColor = Color3.fromRGB(255, 250, 245)
	colorCorrection.Enabled = true

	local bloom = createRealisticEffect(self, "BloomEffect", "RealisticBloom")
	bloom.Intensity = 0.22
	bloom.Size = 20
	bloom.Threshold = 0.9
	bloom.Enabled = true

	local sunRays = createRealisticEffect(self, "SunRaysEffect", "RealisticSunRays")
	sunRays.Intensity = 0.08
	sunRays.Spread = 0.55
	sunRays.Enabled = true

	local depth = createRealisticEffect(self, "DepthOfFieldEffect", "RealisticDepthOfField")
	depth.FocusDistance = 55
	depth.InFocusRadius = 45
	depth.NearIntensity = 0
	depth.FarIntensity = 0.08
	depth.Enabled = true
end

local function setRealisticLighting(self, enabled, fromToggle)
	self.RealisticLighting = enabled == true
	if not fromToggle then
		syncToggle(self, "RealisticLighting", self.RealisticLighting)
	end

	if self.RealisticLighting then
		if self.Fullbright then
			self.Fullbright = false
			syncToggle(self, "Fullbright", false)
		end

		if self.RemoveAtmosphere then
			setRemoveAtmosphere(self, false, false)
		end

		if self.RemovePostEffects then
			setRemovePostEffects(self, false, false)
		end

		configureRealisticLighting(self)
	else
		clearRealisticEffects(self)
		if not self.Fullbright then
			restoreOriginalLighting(self)
		end
	end
end

local function createObjectRadarControls(self, tab)
	tab:CreateSection("物件雷達")

	self.Toggles.ObjectRadar = tab:CreateToggle({
		Name = "場景物件雷達",
		CurrentValue = false,
		Flag = "DeveloperV5ObjectRadar",
		Callback = function(value)
			if self.UpdatingToggle then
				return
			end
			setObjectRadar(self, value, true)
		end
	})

	tab:CreateDropdown({
		Name = "偵測類型",
		Options = {
			"全部物件",
			"模型",
			"零件",
			"NPC",
			"工具",
			"互動物件"
		},
		CurrentOption = { "全部物件" },
		MultipleOptions = false,
		Flag = "DeveloperV5ObjectRadarType",
		Callback = function(options)
			local selected = type(options) == "table" and options[1] or options
			self.ObjectRadarMode = selected or "全部物件"
			if self.ObjectRadar then
				startObjectRadar(self)
			end
		end
	})

	tab:CreateSlider({
		Name = "偵測距離",
		Range = { 25, 2000 },
		Increment = 25,
		CurrentValue = self.ObjectRadarDistance,
		Suffix = "",
		Flag = "DeveloperV5RadarDistance",
		Callback = function(value)
			self.ObjectRadarDistance = value
		end
	})

	tab:CreateSlider({
		Name = "最大標記數",
		Range = { 10, 150 },
		Increment = 10,
		CurrentValue = self.ObjectRadarMax,
		Suffix = "",
		Flag = "DeveloperV5RadarMax",
		Callback = function(value)
			self.ObjectRadarMax = value
		end
	})

	tab:CreateSlider({
		Name = "掃描間隔",
		Range = { 0.5, 5 },
		Increment = 0.5,
		CurrentValue = self.ObjectRadarRefresh,
		Suffix = " 秒",
		Flag = "DeveloperV5RadarRefresh",
		Callback = function(value)
			self.ObjectRadarRefresh = value
			if self.ObjectRadar then
				startObjectRadar(self)
			end
		end
	})

	tab:CreateButton({
		Name = "立即偵測",
		Callback = function()
			if self.ObjectRadar then
				startObjectRadar(self)
			end
		end
	})

	tab:CreateButton({
		Name = "清除偵測標記",
		Callback = function()
			clearObjectRadar(self)
		end
	})
end

local function createRealisticLightingControl(self, tab)
	tab:CreateSection("寫實光影")

	self.Toggles.RealisticLighting = tab:CreateToggle({
		Name = "寫實光影",
		CurrentValue = false,
		Flag = "DeveloperV5RealisticLighting",
		Callback = function(value)
			if self.UpdatingToggle then
				return
			end
			setRealisticLighting(self, value, true)
		end
	})
end

function Visuals:Init(context)
	if self.Alive then
		self:Cleanup()
	end

	Player = (context and context.Player) or Players.LocalPlayer
	self.Shared = (context and context.Shared) or {}
	self.Alive = true
	self.UpdatingToggle = false

	backupFOV(self)
	backupZoom(self)

	addConnection(self, Player.CharacterAdded:Connect(function()
		if self.FreeCam then
			stopFreeCam(self, true, true)
		end

		task.defer(function()
			if not self.Alive then
				return
			end

			if self.ZoomUnlock then
				local camera = getCamera()
				local root = getRoot()
				if camera and root then
					self.ZoomDistance = math.clamp(
						(camera.CFrame.Position - root.Position).Magnitude,
						self.ZoomMinDistance,
						self.ZoomMaxDistance
					)
				end
				enforceZoomLimit(self)
			end

			if self.ObjectRadar then
				startObjectRadar(self)
			end
		end)
	end))

	addConnection(self, UserInputService.InputBegan:Connect(function(input, processed)
		if not self.Alive then
			return
		end

		if self.FreeCam and input.UserInputType == Enum.UserInputType.MouseButton2 then
			if not isMouseOverGui() then
				self.FreeCamRotating = true
				setMouseRotate()
			end
			return
		end

		if processed then
			return
		end

		if input.UserInputType == Enum.UserInputType.Keyboard then
			Keys[input.KeyCode.Name] = true
		end
	end))

	addConnection(self, UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton2 then
			if self.FreeCamRotating then
				self.FreeCamRotating = false
				setMouseNormal()
			end
			return
		end

		if input.UserInputType == Enum.UserInputType.Keyboard then
			Keys[input.KeyCode.Name] = false
		end
	end))

	addConnection(self, UserInputService.WindowFocusReleased:Connect(function()
		table.clear(Keys)
		if self.FreeCamRotating then
			self.FreeCamRotating = false
			setMouseNormal()
		end
	end))

	addConnection(self, UserInputService.TextBoxFocused:Connect(function()
		table.clear(Keys)
		if self.FreeCamRotating then
			self.FreeCamRotating = false
			setMouseNormal()
		end
	end))

	local tab = context.Tab

	tab:CreateSection("光照")

	self.Toggles.Fullbright = tab:CreateToggle({
		Name = "全亮",
		CurrentValue = false,
		Flag = "DeveloperV5Fullbright",
		Callback = function(value)
			if self.UpdatingToggle then
				return
			end
			setFullbright(self, value, true)
		end
	})

	self.Toggles.RemoveAtmosphere = tab:CreateToggle({
		Name = "移除大氣效果",
		CurrentValue = false,
		Flag = "DeveloperV5RemoveAtmosphere",
		Callback = function(value)
			if self.UpdatingToggle then
				return
			end
			setRemoveAtmosphere(self, value, true)
		end
	})

	self.Toggles.RemovePostEffects = tab:CreateToggle({
		Name = "停用後製效果",
		CurrentValue = false,
		Flag = "DeveloperV5PostEffects",
		Callback = function(value)
			if self.UpdatingToggle then
				return
			end
			setRemovePostEffects(self, value, true)
		end
	})

	createRealisticLightingControl(self, tab)
	createObjectRadarControls(self, tab)

	tab:CreateSection("鏡頭")

	self.Toggles.ZoomUnlock = tab:CreateToggle({
		Name = "解鎖視角縮放限制",
		CurrentValue = false,
		Flag = "DeveloperV5ZoomUnlock",
		Callback = function(value)
			if self.UpdatingToggle then
				return
			end
			setZoomUnlock(self, value, true)
		end
	})

	tab:CreateSlider({
		Name = "滾輪縮放幅度",
		Range = { 10, 300 },
		Increment = 10,
		CurrentValue = self.ZoomStep,
		Suffix = " studs",
		Flag = "DeveloperV5ZoomStep",
		Callback = function(value)
			self.ZoomStep = value
		end
	})

	self.Toggles.FreeCam = tab:CreateToggle({
		Name = "自由鏡頭",
		CurrentValue = false,
		Flag = "DeveloperV5FreeCam",
		Callback = function(value)
			if self.UpdatingToggle then
				return
			end
			if value then
				startFreeCam(self, true)
			else
				stopFreeCam(self, true, false)
			end
		end
	})

	tab:CreateInput({
		Name = "視野角度",
		CurrentValue = tostring(self.FOV),
		PlaceholderText = "輸入視野角度（40～120）",
		RemoveTextAfterFocusLost = false,
		Flag = "DeveloperV5FOV",
		Callback = function(value)
			local number = tonumber(trim(value))
			if not isFinite(number) then
				return
			end

			self.FOV = math.clamp(number, 40, 120)
			local camera = getCamera()
			if camera then
				pcall(function()
					camera.FieldOfView = self.FOV
				end)
			end
		end
	})

	tab:CreateInput({
		Name = "最大縮放距離",
		CurrentValue = tostring(self.ZoomMaxDistance),
		PlaceholderText = "例如 10000",
		RemoveTextAfterFocusLost = false,
		Flag = "DeveloperV5ZoomMaxDistance",
		Callback = function(value)
			local number = tonumber(trim(value))
			if not isFinite(number) then
				return
			end

			self.ZoomMaxDistance = math.clamp(number, 10, 100000)
			if self.ZoomUnlock then
				self.ZoomDistance = math.min(self.ZoomDistance, self.ZoomMaxDistance)
				enforceZoomLimit(self)
			end
		end
	})

	tab:CreateButton({
		Name = "重設鏡頭",
		Callback = function()
			stopFreeCam(self, true, true)

			local camera = getCamera()
			if camera then
				pcall(function()
					camera.FieldOfView = self.OriginalFOV or 70
					camera.CameraType = Enum.CameraType.Custom
					local humanoid = getHumanoid()
					if humanoid then
						camera.CameraSubject = humanoid
					end
				end)
			end

			self.FOV = self.OriginalFOV or 70

			if self.ZoomUnlock then
				local root = getRoot()
				if camera and root then
					self.ZoomDistance = math.clamp(
						(camera.CFrame.Position - root.Position).Magnitude,
						self.ZoomMinDistance,
						self.ZoomMaxDistance
					)
				end
				enforceZoomLimit(self)
			end

			setMouseNormal()
		end
	})

	self.Shared.StopFreeCam = function()
		stopFreeCam(self, true, true)
	end

	self.Shared.SetFreeCam = function(value)
		if value then
			startFreeCam(self, false)
		else
			stopFreeCam(self, true, true)
		end
	end

	self.Shared.SetZoomUnlock = function(value)
		setZoomUnlock(self, value, false)
	end

	self.Shared.SetObjectRadar = function(value)
		setObjectRadar(self, value, false)
	end

	self.Shared.RefreshObjectRadar = function()
		if self.ObjectRadar then
			startObjectRadar(self)
		end
	end

	self.Shared.SetRealisticLighting = function(value)
		setRealisticLighting(self, value, false)
	end
end

function Visuals:Cleanup()
	if not self.Alive then
		return
	end

	self.Alive = false
	self.UpdatingToggle = false

	stopFreeCam(self, true, false)
	stopAtmosphereWatcher(self)
	stopPostEffectWatcher(self)
	stopZoomWatcher(self)
	stopObjectRadar(self)

	self.Fullbright = false
	self.RealisticLighting = false
	self.RemoveAtmosphere = false
	self.RemovePostEffects = false
	self.ZoomUnlock = false

	clearRealisticEffects(self)
	restoreAtmosphere(self)
	restorePostEffects(self)
	restoreOriginalLighting(self)

	pcall(function()
		if self.OriginalCameraMinZoomDistance ~= nil then
			Player.CameraMinZoomDistance = self.OriginalCameraMinZoomDistance
		end
		if self.OriginalCameraMaxZoomDistance ~= nil then
			Player.CameraMaxZoomDistance = self.OriginalCameraMaxZoomDistance
		end
		Player.CameraMode = self.OriginalCameraMode or Enum.CameraMode.Classic
	end)

	setMouseNormal()

	local camera = getCamera()
	if camera and self.OriginalFOV then
		pcall(function()
			camera.FieldOfView = self.OriginalFOV
			camera.CameraType = Enum.CameraType.Custom
			local humanoid = getHumanoid()
			if humanoid then
				camera.CameraSubject = humanoid
			end
		end)
	end

	clearObjectRadar(self)

	for i = #self.Connections, 1, -1 do
		disconnect(self.Connections[i])
		self.Connections[i] = nil
	end

	table.clear(Keys)
	table.clear(self.AtmosphereBackup)
	table.clear(self.PostEffectsBackup)
	table.clear(self.ObjectRadarCache)
	table.clear(self.Toggles)

	self.OriginalLighting = nil
	self.OriginalFOV = nil
	self.OriginalCameraMinZoomDistance = nil
	self.OriginalCameraMaxZoomDistance = nil
	self.OriginalCameraMode = nil
	self.OriginalZoomDistance = nil
	self.FreeCamBackup = nil
	self.FreeCamPosition = nil
	self.ZoomConnection = nil
	self.ZoomPropertyConnection1 = nil
	self.ZoomPropertyConnection2 = nil
	self.ObjectRadarThread = nil
	self.RealisticAtmosphere = nil
	self.RealisticColorCorrection = nil
	self.RealisticBloom = nil
	self.RealisticSunRays = nil
	self.RealisticDepthOfField = nil
	self.FreeCamRotating = false

	if self.Shared then
		self.Shared.FreeCamActive = false
		self.Shared.StopFreeCam = nil
		self.Shared.SetFreeCam = nil
		self.Shared.SetZoomUnlock = nil
		self.Shared.SetObjectRadar = nil
		self.Shared.RefreshObjectRadar = nil
		self.Shared.SetRealisticLighting = nil
	end
end

return Visuals
