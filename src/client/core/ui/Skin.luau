--!strict

-- Which skin each part wears, and redrawing it when that changes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DefaultSkin = require(script.Parent.DefaultSkin)
local Looks = require(ReplicatedStorage.Shared.core.ui.Looks)
local Types = require(ReplicatedStorage.Shared.core.ui.Types)

type Watch = { instance: Instance, apply: (skin: Types.Skin) -> (), skin: Types.Skin }

local Skin = {}

local function extend(base: any, changes: any): any
	local made = table.clone(base)
	for name, value in changes or {} do
		made[name] = value
	end
	return made
end

local function build(
	name: string,
	tokens: Types.Tokens,
	layers: { (t: Types.Tokens) -> Types.Styles },
	rest: any
): Types.Skin
	tokens.touch = math.max(tokens.touch, 44)
	local parts: { [string]: { any } } = {}
	for _, layer in layers do
		for style, look in layer(tokens) :: any do
			parts[style] = parts[style] or {}
			table.insert(parts[style], look)
		end
	end
	local styles: { [string]: Types.Style } = {}
	for style, looks in parts do
		styles[style] = Looks.merge(looks)
	end
	return {
		name = name,
		tokens = tokens,
		styles = styles,
		layers = layers,
		motion = rest.motion,
		sounds = rest.sounds,
		icons = rest.icons,
	}
end

local kit = build("Kit", table.clone(DefaultSkin.tokens), { DefaultSkin.styles }, {
	motion = DefaultSkin.motion,
	sounds = DefaultSkin.sounds,
	icons = {},
})

function Skin.make(spec: Types.SkinSpec): Types.Skin
	local from = spec.from or kit
	local layers = table.clone(from.layers)
	if spec.styles then
		table.insert(layers, spec.styles)
	end
	return build(spec.name, extend(from.tokens, spec.tokens), layers, {
		motion = extend(from.motion, spec.motion),
		sounds = extend(from.sounds, spec.sounds),
		icons = extend(from.icons, spec.icons),
	})
end

local global = kit
local given: { [Instance]: Types.Skin } = setmetatable({}, { __mode = "k" }) :: any
local watches: { Watch } = {}

-- The nearest given skin above an instance, else the game's.
function Skin.of(instance: Instance?): Types.Skin
	local at = instance
	while at do
		local skin = given[at]
		if skin then
			return skin
		end
		at = at.Parent
	end
	return global
end

local function refresh()
	for _, watch in table.clone(watches) do
		local skin = Skin.of(watch.instance)
		if skin ~= watch.skin and table.find(watches, watch) then
			watch.skin = skin
			task.spawn(watch.apply, skin)
		end
	end
end

function Skin.set(skin: Types.Skin)
	global = skin
	refresh()
end

-- Dresses everything inside `root` in a skin of its own.
function Skin.give(root: Instance, skin: Types.Skin?)
	given[root] = skin :: any
	refresh()
end

-- Calls `apply` now and again whenever that instance's skin changes, until it is
-- destroyed. Everything that depends on a token is set in here.
function Skin.watch(instance: Instance, apply: (skin: Types.Skin) -> ())
	local watch = { instance = instance, apply = apply, skin = Skin.of(instance) }
	table.insert(watches, watch)
	instance.Destroying:Connect(function()
		local at = table.find(watches, watch)
		if at then
			table.remove(watches, at)
		end
	end)
	apply(watch.skin)
end

return Skin
