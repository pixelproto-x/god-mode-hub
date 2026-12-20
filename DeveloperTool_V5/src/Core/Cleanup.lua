local Cleanup = {}
Cleanup.__index = Cleanup

local function isDeadThread(th)
	local ok, status = pcall(coroutine.status, th)
	return (not ok) or status == "dead"
end

local function cleanAny(item)
	if item == nil then
		return
	end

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
	elseif kind == "thread" then
		if item ~= coroutine.running() and not isDeadThread(item) then
			if task and type(task.cancel) == "function" then
				pcall(task.cancel, item)
			end
		end
	elseif kind == "table" then
		if type(item.Cleanup) == "function" then
			pcall(function()
				item:Cleanup()
			end)
		elseif type(item.Destroy) == "function" then
			pcall(function()
				item:Destroy()
			end)
		elseif type(item.Disconnect) == "function" then
			pcall(function()
				item:Disconnect()
			end)
		end
	end
end

function Cleanup.new(name)
	local self = setmetatable({}, Cleanup)
	self.Name = name or "Cleanup"
	self.Connections = {}
	self.Instances = {}
	self.Functions = {}
	self.Threads = {}
	self.Named = {}
	self.Alive = true
	self._token = 0
	return self
end

function Cleanup:NextToken()
	self._token += 1
	return self._token
end

function Cleanup:IsToken(token)
	return self.Alive and self._token == token
end

function Cleanup:AddConnection(connection)
	if not self.Alive then
		cleanAny(connection)
		return connection
	end
	if connection then
		table.insert(self.Connections, connection)
	end
	return connection
end

function Cleanup:AddInstance(instance)
	if not self.Alive then
		cleanAny(instance)
		return instance
	end
	if instance then
		table.insert(self.Instances, instance)
	end
	return instance
end

function Cleanup:AddThread(thread)
	if not self.Alive then
		cleanAny(thread)
		return thread
	end
	if typeof(thread) == "thread" then
		table.insert(self.Threads, thread)
	end
	return thread
end

function Cleanup:Spawn(fn, ...)
	if type(fn) ~= "function" or not self.Alive then
		return nil
	end
	local args = { ... }
	local thread = task.spawn(function()
		fn(table.unpack(args))
	end)
	return self:AddThread(thread)
end

function Cleanup:Add(item)
	if item == nil then
		return nil
	end

	if not self.Alive then
		cleanAny(item)
		return item
	end

	local kind = typeof(item)
	if kind == "RBXScriptConnection" then
		return self:AddConnection(item)
	elseif kind == "Instance" then
		return self:AddInstance(item)
	elseif kind == "thread" then
		return self:AddThread(item)
	elseif kind == "function" or kind == "table" then
		table.insert(self.Functions, item)
	end

	return item
end

function Cleanup:Set(key, item)
	if key == nil then
		return self:Add(item)
	end

	local prev = self.Named[key]
	if prev ~= nil and prev ~= item then
		self.Named[key] = nil
		cleanAny(prev)
	end

	if item == nil then
		self.Named[key] = nil
		return nil
	end

	if not self.Alive then
		cleanAny(item)
		return item
	end

	self.Named[key] = item
	return item
end

function Cleanup:Remove(key)
	if key == nil then
		return
	end
	local prev = self.Named[key]
	if prev ~= nil then
		self.Named[key] = nil
		cleanAny(prev)
	end
end

function Cleanup:Has(key)
	return self.Named[key] ~= nil
end

function Cleanup:Flush()
	self._token += 1

	local conns = self.Connections
	local threads = self.Threads
	local named = self.Named
	local funcs = self.Functions
	local insts = self.Instances

	self.Connections = {}
	self.Threads = {}
	self.Named = {}
	self.Functions = {}
	self.Instances = {}

	for i = #conns, 1, -1 do
		cleanAny(conns[i])
	end

	for i = #threads, 1, -1 do
		cleanAny(threads[i])
	end

	for k, v in pairs(named) do
		named[k] = nil
		cleanAny(v)
	end

	for i = #funcs, 1, -1 do
		cleanAny(funcs[i])
	end

	for i = #insts, 1, -1 do
		cleanAny(insts[i])
	end
end

function Cleanup:Cleanup()
	if not self.Alive then
		return
	end
	self.Alive = false
	self:Flush()
end

Cleanup.Destroy = Cleanup.Cleanup

return Cleanup
