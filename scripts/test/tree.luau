-- The instance tree of the test place, read from Rojo's sourcemap.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local stop = require("./stop")

-- Read while the tree is built: Lune's `fs` yields, and a test is not allowed to.
local sources: { [string]: string } = {}

type Node = {
	name: string,
	className: string,
	file: string?,
	parent: any,
	children: { any },
	isStub: boolean,
}

local nodes: { [any]: Node } = {} -- instance -> what it is
local methods = {}

local function fullName(instance: any): string
	local node = nodes[instance]
	local parent = node.parent
	if parent == nil or nodes[parent].parent == nil then
		return node.name
	end
	return `{fullName(parent)}.{node.name}`
end

local function findChild(instance: any, name: string): any
	for _, child in nodes[instance].children do
		if nodes[child].name == name then
			return child
		end
	end
	return nil
end

local function newInstance(name: string, className: string, parent: any, file: string?): any
	local instance: any = newproxy(true)
	local node: Node =
		{ name = name, className = className, file = file, parent = parent, children = {}, isStub = false }
	nodes[instance] = node

	local meta = getmetatable(instance)
	meta.__tostring = function()
		return node.name
	end
	meta.__index = function(_, key: any): any
		if key == "Name" then
			return node.name
		elseif key == "ClassName" then
			return node.className
		elseif key == "Parent" then
			return node.parent
		end
		if node.isStub and key ~= "IsA" then
			stop.engine(`{node.name}.{key}`)
		end
		local found = methods[key] or findChild(instance, key)
		if found then
			return found
		end
		return stop.because(`{fullName(instance)}.{key} is not in the test tree and may need the engine`)
	end
	meta.__newindex = function(_, key: any)
		stop.engine(`a write to {node.name}.{key}`)
	end

	if parent then
		table.insert(nodes[parent].children, instance)
	end
	return instance
end

function methods.FindFirstChild(self: any, name: string, recursive: boolean?): any
	if recursive then
		stop.unsupported("a recursive FindFirstChild")
	end
	return findChild(self, name)
end

function methods.WaitForChild(self: any, name: string): any
	return findChild(self, name) or stop.because(`{fullName(self)}:WaitForChild("{name}") would wait forever`)
end

function methods.GetChildren(self: any): { any }
	return table.clone(nodes[self].children)
end

function methods.GetDescendants(self: any): { any }
	local found = {}
	for _, child in nodes[self].children do
		table.insert(found, child)
		for _, descendant in methods.GetDescendants(child) do
			table.insert(found, descendant)
		end
	end
	return found
end

function methods.GetFullName(self: any): string
	return fullName(self)
end

function methods.IsA(self: any, className: string): boolean
	return nodes[self].className == className or className == "Instance"
end

function methods.GetService(self: any, name: string): any
	local found = findChild(self, name)
	if found then
		return found
	end
	local service = newInstance(name, name, self, nil)
	nodes[service].isStub = true
	return service
end

local tree = {}

function tree.typeof(value: any): string
	return if nodes[value] then "Instance" else typeof(value)
end

-- What an instance is, or nil when the value is not one.
function tree.node(instance: any): Node?
	return nodes[instance]
end

tree.child = findChild
tree.fullName = fullName
tree.getService = methods.GetService

local function build(entry: any, parent: any): any
	local file = nil
	for _, path in entry.filePaths or {} do
		if string.match(path, "%.luau?$") or string.match(path, "%.json$") then
			file = path
			sources[path] = fs.readFile(path)
			break
		end
	end
	local instance = newInstance(entry.name, entry.className, parent, file)
	-- DevPackages is replaced below: only the stand-in for JestGlobals exists here.
	if entry.name ~= "DevPackages" then
		for _, child in entry.children or {} do
			build(child, instance)
		end
	end
	return instance
end

-- Builds the tree of the test place. Returns it with the JestGlobals instance in it.
function tree.build(project: string): (any, any)
	fs.writeDir("DevPackages") -- Rojo needs the folder, and CI runs this before installing packages.
	local result = process.exec("rojo", { "sourcemap", project, "--include-non-scripts" })
	if not result.ok then
		error(`rojo sourcemap failed: {result.stderr}`, 0)
	end
	local game = build(serde.decode("json", result.stdout), nil)
	local testProject = findChild(findChild(game, "ServerScriptService"), "TestProject")
	local packages = findChild(testProject, "DevPackages")
	return game, newInstance("JestGlobals", "ModuleScript", packages, nil)
end

function tree.source(path: string): string
	return sources[path]
end

return tree
