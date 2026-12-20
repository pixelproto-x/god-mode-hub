local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")

local CREATOR_NAME = "jdkdkdkdkekejekeieke"
local GET_KEY_URL = "https://devtool-key-system.a0983439343.workers.dev/"
local API_URL = "https://devtool-key-system.a0983439343.workers.dev/api/verify"
local MAIN_URL = "https://raw.githubusercontent.com/a0983439343-dot/god-mode-hub/main/DeveloperTool_V5/main.lua"
local GUI_NAME = "DeveloperToolV5_KeySystem"

local Player = Players.LocalPlayer
if not Player then
	Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
	Player = Players.LocalPlayer
end

local function trim(value)
	return (tostring(value or "")):gsub("^%s+", ""):gsub("%s+$", "")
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

local function getHttpRequest()
	if typeof(request) == "function" then
		return request
	end
	if typeof(http_request) == "function" then
		return http_request
	end
	if typeof(http) == "table" and typeof(http.request) == "function" then
		return http.request
	end
	if typeof(syn) == "table" and typeof(syn.request) == "function" then
		return syn.request
	end
	return nil
end

local function getClipboard()
	if typeof(setclipboard) == "function" then
		return setclipboard
	end
	if typeof(toclipboard) == "function" then
		return toclipboard
	end
	if typeof(set_clipboard) == "function" then
		return set_clipboard
	end
	return nil
end

local function fetchSource(url)
	local lastErr = nil
	for attempt = 1, 2 do
		local targetUrl = buildUrl(url, attempt > 1)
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
	return nil, lastErr or "主程式下載失敗"
end

local function prepareDeveloperTool()
	local source, fetchErr = fetchSource(MAIN_URL)
	if not source then
		return nil, fetchErr
	end

	local fn, compileErr = loadstring(source)
	if type(fn) ~= "function" then
		return nil, compileErr or "主程式編譯失敗"
	end

	return fn, nil
end

local function runPreparedTool(fn)
	task.spawn(function()
		local ok, err = pcall(fn)
		if not ok then
			warn("[DeveloperTool V5] 主程式執行錯誤: " .. tostring(err))
		end
	end)
end

if Player and Player.Name == CREATOR_NAME then
	local fn, err = prepareDeveloperTool()
	if fn then
		runPreparedTool(fn)
	else
		warn("[DeveloperTool V5] " .. tostring(err))
	end
	return
end

local PlayerGui = Player:FindFirstChildOfClass("PlayerGui") or Player:WaitForChild("PlayerGui", 10)
if not PlayerGui then
	warn("[DeveloperTool V5] 無法取得 PlayerGui")
	return
end

local oldGui = PlayerGui:FindFirstChild(GUI_NAME)
if oldGui then
	pcall(function()
		oldGui:Destroy()
	end)
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = GUI_NAME
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = PlayerGui

local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.AnchorPoint = Vector2.new(0.5, 0.5)
MainFrame.Position = UDim2.fromScale(0.5, 0.5)
MainFrame.Size = UDim2.fromOffset(310, 248)
MainFrame.BackgroundColor3 = Color3.fromRGB(15, 17, 23)
MainFrame.BorderSizePixel = 0
MainFrame.Parent = ScreenGui

local FrameCorner = Instance.new("UICorner")
FrameCorner.CornerRadius = UDim.new(0, 8)
FrameCorner.Parent = MainFrame

local FrameStroke = Instance.new("UIStroke")
FrameStroke.Color = Color3.fromRGB(48, 54, 61)
FrameStroke.Thickness = 1
FrameStroke.Parent = MainFrame

local Header = Instance.new("Frame")
Header.Name = "Header"
Header.BackgroundTransparency = 1
Header.Size = UDim2.new(1, 0, 0, 46)
Header.Parent = MainFrame

local Title = Instance.new("TextLabel")
Title.Name = "Title"
Title.Parent = Header
Title.BackgroundTransparency = 1
Title.Position = UDim2.fromOffset(14, 0)
Title.Size = UDim2.new(1, -56, 1, 0)
Title.Font = Enum.Font.GothamBold
Title.Text = "DeveloperTool V5"
Title.TextColor3 = Color3.fromRGB(88, 166, 255)
Title.TextSize = 19
Title.TextXAlignment = Enum.TextXAlignment.Left

local CloseBtn = Instance.new("TextButton")
CloseBtn.Name = "CloseBtn"
CloseBtn.Parent = Header
CloseBtn.AnchorPoint = Vector2.new(1, 0.5)
CloseBtn.Position = UDim2.new(1, -10, 0.5, 0)
CloseBtn.Size = UDim2.fromOffset(26, 26)
CloseBtn.BackgroundColor3 = Color3.fromRGB(33, 38, 45)
CloseBtn.BorderSizePixel = 0
CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.Text = "X"
CloseBtn.TextColor3 = Color3.fromRGB(201, 209, 217)
CloseBtn.TextSize = 13

local CloseCorner = Instance.new("UICorner")
CloseCorner.CornerRadius = UDim.new(0, 6)
CloseCorner.Parent = CloseBtn

local KeyInput = Instance.new("TextBox")
KeyInput.Name = "KeyInput"
KeyInput.Parent = MainFrame
KeyInput.BackgroundColor3 = Color3.fromRGB(22, 27, 34)
KeyInput.BorderSizePixel = 0
KeyInput.Position = UDim2.new(0.08, 0, 0, 56)
KeyInput.Size = UDim2.new(0.84, 0, 0, 36)
KeyInput.Font = Enum.Font.Code
KeyInput.PlaceholderText = "請輸入 Key..."
KeyInput.PlaceholderColor3 = Color3.fromRGB(110, 118, 129)
KeyInput.Text = ""
KeyInput.TextColor3 = Color3.fromRGB(126, 231, 135)
KeyInput.TextSize = 14
KeyInput.ClearTextOnFocus = false

local InputCorner = Instance.new("UICorner")
InputCorner.CornerRadius = UDim.new(0, 6)
InputCorner.Parent = KeyInput

local GetKeyBtn = Instance.new("TextButton")
GetKeyBtn.Name = "GetKeyBtn"
GetKeyBtn.Parent = MainFrame
GetKeyBtn.BackgroundColor3 = Color3.fromRGB(33, 38, 45)
GetKeyBtn.BorderSizePixel = 0
GetKeyBtn.Position = UDim2.new(0.08, 0, 0, 104)
GetKeyBtn.Size = UDim2.new(0.84, 0, 0, 34)
GetKeyBtn.Font = Enum.Font.Gotham
GetKeyBtn.Text = "取得 Key (複製連結)"
GetKeyBtn.TextColor3 = Color3.fromRGB(201, 209, 217)
GetKeyBtn.TextSize = 14

local GetKeyCorner = Instance.new("UICorner")
GetKeyCorner.CornerRadius = UDim.new(0, 6)
GetKeyCorner.Parent = GetKeyBtn

local SubmitBtn = Instance.new("TextButton")
SubmitBtn.Name = "SubmitBtn"
SubmitBtn.Parent = MainFrame
SubmitBtn.BackgroundColor3 = Color3.fromRGB(35, 134, 54)
SubmitBtn.BorderSizePixel = 0
SubmitBtn.Position = UDim2.new(0.08, 0, 0, 150)
SubmitBtn.Size = UDim2.new(0.84, 0, 0, 36)
SubmitBtn.Font = Enum.Font.GothamBold
SubmitBtn.Text = "驗證"
SubmitBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
SubmitBtn.TextSize = 16

local SubmitCorner = Instance.new("UICorner")
SubmitCorner.CornerRadius = UDim.new(0, 6)
SubmitCorner.Parent = SubmitBtn

local StatusLabel = Instance.new("TextLabel")
StatusLabel.Name = "StatusLabel"
StatusLabel.Parent = MainFrame
StatusLabel.BackgroundTransparency = 1
StatusLabel.Position = UDim2.new(0.08, 0, 0, 196)
StatusLabel.Size = UDim2.new(0.84, 0, 0, 40)
StatusLabel.Font = Enum.Font.Gotham
StatusLabel.Text = ""
StatusLabel.TextColor3 = Color3.fromRGB(139, 148, 158)
StatusLabel.TextSize = 12
StatusLabel.TextWrapped = true

local guiConnections = {}
local dragging = false
local dragStart = nil
local frameStart = nil
local verifying = false

local function setStatus(text, color)
	if StatusLabel and StatusLabel.Parent then
		StatusLabel.Text = text
		StatusLabel.TextColor3 = color
	end
end

local function closeGui()
	for i = #guiConnections, 1, -1 do
		local conn = guiConnections[i]
		guiConnections[i] = nil
		if conn then
			pcall(function()
				if conn.Connected then
					conn:Disconnect()
				end
			end)
		end
	end
	if ScreenGui and ScreenGui.Parent then
		pcall(function()
			ScreenGui:Destroy()
		end)
	end
end

table.insert(guiConnections, Header.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		dragStart = input.Position
		frameStart = MainFrame.Position
	end
end))

table.insert(guiConnections, UserInputService.InputChanged:Connect(function(input)
	if not dragging or not dragStart or not frameStart then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
		local delta = input.Position - dragStart
		MainFrame.Position = UDim2.new(
			frameStart.X.Scale,
			frameStart.X.Offset + delta.X,
			frameStart.Y.Scale,
			frameStart.Y.Offset + delta.Y
		)
	end
end))

table.insert(guiConnections, UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = false
	end
end))

table.insert(guiConnections, CloseBtn.MouseButton1Click:Connect(function()
	closeGui()
end))

table.insert(guiConnections, GetKeyBtn.MouseButton1Click:Connect(function()
	local clip = getClipboard()
	if clip then
		local ok = pcall(clip, GET_KEY_URL)
		if ok then
			setStatus("已複製取 Key 網址！請貼至瀏覽器", Color3.fromRGB(126, 231, 135))
			return
		end
	end
	setStatus("環境不支援自動複製，網址已輸出至主控台", Color3.fromRGB(255, 200, 80))
	print("請至以下網址取得 Key: " .. GET_KEY_URL)
end))

local function submitKey()
	if verifying then
		return
	end

	local key = trim(KeyInput.Text)
	if key == "" then
		setStatus("輸入框是空的", Color3.fromRGB(255, 80, 80))
		return
	end

	local reqFn = getHttpRequest()
	if not reqFn then
		setStatus("執行器不支援 HTTP 請求", Color3.fromRGB(255, 80, 80))
		return
	end

	verifying = true
	SubmitBtn.Active = false
	SubmitBtn.AutoButtonColor = false
	setStatus("驗證中...", Color3.fromRGB(139, 148, 158))

	local success, result = pcall(function()
		return reqFn({
			Url = API_URL,
			Method = "POST",
			Headers = {
				["Content-Type"] = "application/json"
			},
			Body = HttpService:JSONEncode({ key = key })
		})
	end)

	local statusCode = type(result) == "table" and tonumber(result.StatusCode) or nil
	if success and statusCode and statusCode >= 200 and statusCode < 300 then
		local decodeOk, data = pcall(function()
			return HttpService:JSONDecode(result.Body or "{}")
		end)

		if decodeOk and type(data) == "table" and data.valid then
			setStatus("驗證成功，載入主程式中...", Color3.fromRGB(126, 231, 135))
			local fn, loadErr = prepareDeveloperTool()
			if fn then
				closeGui()
				runPreparedTool(fn)
				return
			else
				setStatus("主程式載入失敗：" .. tostring(loadErr), Color3.fromRGB(255, 80, 80))
			end
		else
			local msg = (decodeOk and type(data) == "table" and data.message) or "驗證失敗"
			setStatus(tostring(msg), Color3.fromRGB(255, 80, 80))
		end
	else
		setStatus("API 連線失敗", Color3.fromRGB(255, 80, 80))
	end

	verifying = false
	if SubmitBtn and SubmitBtn.Parent then
		SubmitBtn.Active = true
		SubmitBtn.AutoButtonColor = true
	end
end

table.insert(guiConnections, SubmitBtn.MouseButton1Click:Connect(submitKey))

table.insert(guiConnections, KeyInput.FocusLost:Connect(function(enterPressed)
	if enterPressed then
		submitKey()
	end
end))
