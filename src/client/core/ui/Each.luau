--!strict

-- One part per item. A part whose key stays is kept, with its hover and focus.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Base = require(script.Parent.Base)
local Skin = require(script.Parent.Skin)
local Groups = require(ReplicatedStorage.Shared.core.ui.Groups)
local Keys = require(ReplicatedStorage.Shared.core.ui.Keys)

type Entry = { handle: any, props: any }

local function each<T, P, H>(options: Groups.EachProps<T, P, H>): Groups.Each<T>
	local props = options :: any
	local root = Base.frame(props.parent, props.name or "Each")
	if props.order then
		root.LayoutOrder = props.order
	end
	root.Size = UDim2.fromScale(1, 0)
	root.AutomaticSize = Enum.AutomaticSize.Y
	Skin.watch(root, function(skin)
		Base.stack(root, Enum.FillDirection.Vertical, skin.tokens.gap)
	end)

	-- Typed here: Luau can't tell what calling a generic option returns.
	local keyOf: (item: any) -> string = props.key
	local optionsFor: (item: any, parent: Instance, index: number) -> any = props.props

	local entries: { [string]: Entry } = {}
	local keys: { string } = {}

	local function set(change: any)
		local items: { any } = change.items
		local new: { string } = {}
		for _, item in items do
			table.insert(new, keyOf(item))
		end
		local plan = Keys.plan(keys, new)
		for _, key in plan.drop do
			entries[key].handle.destroy()
			entries[key] = nil
		end
		keys = new
		for index, item in items do
			local key = new[index]
			local wanted: any = table.clone(optionsFor(item, root, index))
			local entry = entries[key]
			if not entry then
				wanted.name = wanted.name or key
				entry = { handle = props.part(wanted), props = wanted }
				entries[key] = entry
			else
				local changed = table.clone(wanted)
				changed.parent, changed.name = nil, nil
				for name in entry.props do
					if name ~= "parent" and name ~= "name" and changed[name] == nil then
						changed[name] = if name == "visible" then true else false
					end
				end
				entry.handle.set(changed)
				entry.props = wanted
			end
			entry.handle.instance.LayoutOrder = wanted.order or index
		end
	end
	set(props)

	return {
		instance = root,
		set = set,
		destroy = function()
			root:Destroy()
		end,
	}
end

return each
