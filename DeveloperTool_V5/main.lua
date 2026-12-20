local Players = game:GetService("Players")

local LocalPlayer = Players.LocalPlayer
if not LocalPlayer then
	Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
	LocalPlayer = Players.LocalPlayer
end

local GLOBAL_KEY = "__DeveloperToolV5"
local BASE_URL = "https://raw.githubusercontent.com/a0983439343-dot/god-mode-hub/main/DeveloperTool_V5/"
local RAYFIELD_URL = "https://sirius.menu/rayfield"

local OldRuntime = rawget(_G, GLOBAL_KEY)
if OldRuntime and type(OldRuntime.Cleanup) == "function" then
	pcall(OldRuntime.Cleanup)
end

local Runtime = {
	Alive = true,
	Reloading = false,
	Modules = {},
	ModuleOrder = {},
	ModuleStatus = {},
	Rayfield = nil,
	CleanupManager = nil
}

_G[GLOBAL_KEY] = Runtime

local function createFallbackCleanup()
	local Fallback = {}
	Fallback.__index = Fallback

	function Fallback.new(name)
		return setmetatable({
			Name = name or "Cleanup",
			Items = {},
			Alive = true
		}, Fallback)
	end

	function Fallback:Add(item)
		if item ~= nil and self.Alive then
			table.insert(self.Items, item)
		end
		return item
	end

	function Fallback:Cleanup()
		if not self.Alive then
			return
		end
		self.Alive = false
		for i = #self.Items, 1, -1 do
			local item = self.Items[i]
			self.Items[i] = nil
			local kind = typeof(item)
			if kind == "RBXScriptConnection" then
				pcall(function()
					if item.Connected then
						item:Disconnect()
					end
				end)
			elseif kind == "Instance" then
				pcall(function()
					item:Destroy()
				end)
			elseif kind == "function" then
				pcall(item)
			elseif kind == "table" then
				if type(item.Cleanup) == "function" then
					pcall(function()
						item:Cleanup()
					end)
				elseif type(item.Destroy) == "function" then
					pcall(function()
						item:Destroy()
					end)
				end
			end
		end
	end

	return Fallback
end

local function cleanupModule(module)
	if not module then
		return
	end
	if type(module.Cleanup) == "function" then
		pcall(function()
			module:Cleanup()
		end)
	elseif type(module.Destroy) == "function" then
		pcall(function()
			module:Destroy()
		end)
	end
end

function Runtime.Cleanup()
	if not Runtime.Alive then
		return
	end

	Runtime.Alive = false

	if Runtime.CleanupManager and type(Runtime.CleanupManager.Cleanup) == "function" then
		pcall(function()
			Runtime.CleanupManager:Cleanup()
		end)
	else
		for i = #Runtime.ModuleOrder, 1, -1 do
			local name = Runtime.ModuleOrder[i]
			cleanupModule(Runtime.Modules[name])
		end
	end

	table.clear(Runtime.Modules)
	table.clear(Runtime.ModuleOrder)
	table.clear(Runtime.ModuleStatus)
	Runtime.CleanupManager = nil

	if Runtime.Rayfield then
		local rf = Runtime.Rayfield
		Runtime.Rayfield = nil
		pcall(function()
			rf:Destroy()
		end)
	end

	if rawget(_G, GLOBAL_KEY) == Runtime then
		_G[GLOBAL_KEY] = nil
	end
end

local function sanitizeSource(source)
	source = source:gsub("\239\187\191", "")
	source = source:gsub("\194\160", " ")
	return source
end

local function buildUrl(url, bustCache)
	if not bustCache then
		return url
	end
	local sep = string.find(url, "?", 1, true) and "&" or "?"
	return url .. sep .. "t=" .. tostring(os.clock()):gsub("%.", "")
end

local function fetchSource(url, bustCache)
	local lastErr = nil
	for attempt = 1, 2 do
		local targetUrl = buildUrl(url, bustCache or attempt > 1)
		local ok, source = pcall(function()
			return game:HttpGet(targetUrl)
		end)
		if ok and type(source) == "string" and source ~= "" then
			return sanitizeSource(source), nil
		end
		lastErr = ok and "遠端檔案內容為空" or tostring(source)
		if attempt < 2 then
			task.wait(0.25)
		end
	end
	return nil, lastErr or "無法下載遠端檔案"
end

local function loadRemoteLua(url, bustCache)
	local source, fetchErr = fetchSource(url, bustCache)
	if not source then
		return nil, fetchErr
	end

	local fn, compileErr = loadstring(source)
	if type(fn) ~= "function" then
		return nil, compileErr or "無法編譯 Lua 模組"
	end

	local ok, result = pcall(fn)
	if not ok then
		return nil, tostring(result)
	end

	return result, nil
end

local function loadRemoteModule(path, requireInit)
	local result, err = loadRemoteLua(BASE_URL .. path, false)
	if err then
		return nil, err
	end
	if type(result) ~= "table" then
		return nil, "模組沒有回傳 table"
	end
	if requireInit and type(result.Init) ~= "function" then
		return nil, "模組缺少 Init 函式"
	end
	return result, nil
end

local CleanupClass = loadRemoteModule("src/Core/Cleanup.lua", false)
if type(CleanupClass) ~= "table" or type(CleanupClass.new) ~= "function" then
	CleanupClass = createFallbackCleanup()
end
Runtime.CleanupManager = CleanupClass.new("DeveloperToolV5")

local Rayfield, rfErr = loadRemoteLua(RAYFIELD_URL, false)
if not Rayfield or type(Rayfield) ~= "table" or type(Rayfield.CreateWindow) ~= "function" then
	Runtime.Cleanup()
	error("Rayfield 載入失敗\n" .. tostring(rfErr or "Rayfield 回傳值無效"))
end

Runtime.Rayfield = Rayfield

local Window = Rayfield:CreateWindow({
	Name = "DeveloperTool V5",
	LoadingTitle = "DeveloperTool V5",
	LoadingSubtitle = "全中文開發者測試工具",
	ConfigurationSaving = {
		Enabled = false
	},
	KeySystem = false
})

local SharedData = {
	Version = "V5",
	Player = LocalPlayer,
	Runtime = Runtime,
	Cleanup = Runtime.CleanupManager
}

local ModuleSpecs = {
	{ Key = "Movement", Label = "移動", Path = "src/Modules/Movement.lua" },
	{ Key = "Visuals", Label = "視覺", Path = "src/Modules/Visuals.lua" },
	{ Key = "ESP", Label = "透視", Path = "src/Modules/ESP.lua" },
	{ Key = "Teleport", Label = "傳送", Path = "src/Modules/Teleport.lua" },
	{ Key = "Performance", Label = "效能", Path = "src/Modules/Performance.lua" }
}

local loadedCount = 0

for _, spec in ipairs(ModuleSpecs) do
	local tab = Window:CreateTab(spec.Label)
	local module, loadErr = loadRemoteModule(spec.Path, true)

	if not module then
		Runtime.ModuleStatus[spec.Key] = "下載失敗"
		warn("[DeveloperTool V5] 載入模組失敗 [" .. spec.Path .. "]: " .. tostring(loadErr))
		pcall(function()
			tab:CreateParagraph({
				Title = spec.Label .. " 模組載入失敗",
				Content = tostring(loadErr)
			})
		end)
	else
		local initOk, initErr = pcall(function()
			module:Init({
				Player = LocalPlayer,
				Tab = tab,
				Shared = SharedData,
				Runtime = Runtime,
				Rayfield = Rayfield,
				Window = Window,
				Cleanup = Runtime.CleanupManager
			})
		end)

		if initOk then
			Runtime.Modules[spec.Key] = module
			table.insert(Runtime.ModuleOrder, spec.Key)
			Runtime.CleanupManager:Add(module)
			Runtime.ModuleStatus[spec.Key] = "已載入"
			loadedCount += 1
		else
			cleanupModule(module)
			Runtime.ModuleStatus[spec.Key] = "初始化失敗"
			warn("[DeveloperTool V5] 初始化模組失敗 [" .. spec.Key .. "]: " .. tostring(initErr))
			pcall(function()
				tab:CreateParagraph({
					Title = spec.Label .. " 模組初始化失敗",
					Content = tostring(initErr)
				})
			end)
		end
	end
end

local StatusTab = Window:CreateTab("系統")

local statusLines = {}
for _, spec in ipairs(ModuleSpecs) do
	table.insert(statusLines, spec.Label .. "：" .. (Runtime.ModuleStatus[spec.Key] or "未載入"))
end

StatusTab:CreateParagraph({
	Title = "DeveloperTool V5",
	Content = string.format("模組化開發者測試工具\n已載入 %d / %d 個核心模組", loadedCount, #ModuleSpecs)
})

StatusTab:CreateParagraph({
	Title = "模組狀態",
	Content = table.concat(statusLines, "\n")
})

StatusTab:CreateSection("管理")

StatusTab:CreateButton({
	Name = "重新整理介面",
	Callback = function()
		pcall(function()
			if Rayfield.RefreshConfiguration then
				Rayfield:RefreshConfiguration()
			end
		end)
	end
})

StatusTab:CreateButton({
	Name = "停止執行中狀態與清理測試物件",
	Callback = function()
		if type(SharedData.StopFlight) == "function" then
			pcall(SharedData.StopFlight)
		end
		if type(SharedData.StopFreeCam) == "function" then
			pcall(SharedData.StopFreeCam)
		end
		if type(SharedData.SetObjectRadar) == "function" then
			pcall(SharedData.SetObjectRadar, false)
		end
		if type(SharedData.SetRealisticLighting) == "function" then
			pcall(SharedData.SetRealisticLighting, false)
		end
		for _, module in pairs(Runtime.Modules) do
			if module and type(module.ClearDebug) == "function" then
				pcall(function()
					module:ClearDebug()
				end)
			elseif module and type(module.Clear) == "function" then
				pcall(function()
					module:Clear()
				end)
			end
		end
	end
})

StatusTab:CreateButton({
	Name = "重新載入整個工具",
	Callback = function()
		if Runtime.Reloading then
			return
		end
		Runtime.Reloading = true

		task.spawn(function()
			local currentRuntime = rawget(_G, GLOBAL_KEY)
			if currentRuntime and type(currentRuntime.Cleanup) == "function" then
				pcall(currentRuntime.Cleanup)
			end

			task.wait(0.25)

			local source, fetchErr = fetchSource(BASE_URL .. "main.lua", true)
			if not source then
				warn("[DeveloperTool V5] 重新載入失敗: " .. tostring(fetchErr))
				return
			end

			local fn, compileErr = loadstring(source)
			if type(fn) ~= "function" then
				warn("[DeveloperTool V5] 重新編譯失敗: " .. tostring(compileErr))
				return
			end

			local ok, executeErr = pcall(fn)
			if not ok then
				warn("[DeveloperTool V5] 重新執行失敗: " .. tostring(executeErr))
			end
		end)
	end
})

StatusTab:CreateButton({
	Name = "卸載工具（還原並關閉）",
	Callback = function()
		task.defer(function()
			Runtime.Cleanup()
		end)
	end
})

pcall(function()
	Rayfield:Notify({
		Title = "DeveloperTool V5",
		Content = string.format("已載入 %d / %d 個核心模組", loadedCount, #ModuleSpecs),
		Duration = 3
	})
end)
