-- Just enough of Roblox to run modules: `require`, the datatypes Lune has, and a clear
-- failure for everything that needs the engine.
local luau = require("@lune/luau")
local serde = require("@lune/serde")
local library = require("@lune/roblox")
local stop = require("./stop")
local tree = require("./tree")

local DATATYPES = {
	"Axes",
	"BrickColor",
	"CFrame",
	"Color3",
	"ColorSequence",
	"ColorSequenceKeypoint",
	"Enum",
	"Faces",
	"Font",
	"NumberRange",
	"NumberSequence",
	"NumberSequenceKeypoint",
	"PhysicalProperties",
	"Ray",
	"Rect",
	"Region3",
	"Region3int16",
	"UDim",
	"UDim2",
	"Vector2",
	"Vector2int16",
	"Vector3",
	"Vector3int16",
}

local ENGINE_GLOBALS = {
	"CatalogSearchParams",
	"DateTime",
	"Instance",
	"OverlapParams",
	"PathWaypoint",
	"RaycastParams",
	"TweenInfo",
	"UserSettings",
	"delay",
	"elapsedTime",
	"settings",
	"spawn",
	"task",
	"tick",
	"time",
	"wait",
}

local function unavailable(name: string): any
	return setmetatable({}, {
		__index = function(_, key: any)
			return stop.engine(`{name}.{key}`)
		end,
		__call = function()
			return stop.engine(name)
		end,
	})
end

local roblox = {}

local Random = {}

-- Only unseeded: a seed promises Roblox's exact numbers, and these would not be them.
function Random.new(seed: number?)
	if seed ~= nil then
		stop.because("Random.new(seed) needs the engine to give Roblox's numbers")
	end
	local generator = {}
	function generator.NextNumber(_, min: number?, max: number?): number
		local low = min or 0
		return low + math.random() * ((max or 1) - low)
	end
	function generator.NextInteger(_, min: number, max: number): number
		return math.random(min, max)
	end
	return setmetatable(generator, {
		__index = function(_, key: any)
			return stop.unsupported(`Random:{key}`)
		end,
	})
end

-- Returns the `require` of one spec file. Every spec file gets its own module cache and
-- globals, as it does in Jest.
function roblox.loader(game: any, jestGlobals: any, globals: any): (path: string) -> ()
	local cache: { [any]: { value: any } } = {}
	local loading: { [any]: boolean } = {}
	local shared = {}
	local globalTable = {}
	local requireInstance

	local function run(instance: any, path: string): any
		local environment: { [string]: any } = {
			game = game,
			workspace = tree.getService(game, "Workspace"),
			script = instance,
			require = requireInstance,
			typeof = tree.typeof,
			shared = shared,
			_G = globalTable,
			Random = Random,
		}
		for _, name in DATATYPES do
			environment[name] = (library :: any)[name]
		end
		for _, name in ENGINE_GLOBALS do
			environment[name] = unavailable(name)
		end
		local chunk = luau.load(tree.source(path), {
			debugName = path,
			environment = environment,
			injectGlobals = true,
		})
		return chunk()
	end

	function requireInstance(target: any): any
		if type(target) == "string" then
			stop.unsupported("require with a string")
		elseif target == jestGlobals then
			return globals
		end
		local node = tree.node(target)
		if not node or node.className ~= "ModuleScript" then
			error(`Attempted to call require with invalid argument: {target}`, 2)
		end
		local cached = cache[target]
		if cached then
			return cached.value
		end
		if loading[target] then
			error(`Requested module was required recursively: {tree.fullName(target)}`, 2)
		end
		local file = node.file or stop.unsupported(`requiring {tree.fullName(target)}`)
		loading[target] = true
		local ok, value = pcall(function(): any
			if string.match(file, "%.json$") then
				return serde.decode("json", tree.source(file))
			end
			local results = table.pack(run(target, file))
			if results.n ~= 1 then
				error(`Module code did not return exactly one value: {file}`, 0)
			end
			return results[1]
		end)
		loading[target] = nil
		if not ok then
			error(value, 0)
		end
		cache[target] = { value = value }
		return value
	end

	local specs = tree.child(tree.child(tree.child(game, "ServerScriptService"), "TestProject"), "Specs")

	return function(path: string)
		for _, spec in (tree.node(specs) :: any).children do
			if (tree.node(spec) :: any).file == path then
				run(spec, path)
				return
			end
		end
		error(`Rojo did not map {path}`, 0)
	end
end

return roblox
