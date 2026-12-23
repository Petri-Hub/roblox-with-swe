--!strict

-- A button with every event wired, and the parts a playtest pokes at. Each event
-- counts in a player attribute of its name.

local Players = game:GetService("Players")

local UI = require(script.Parent.Parent.ui)

local player = Players.LocalPlayer

local function count(name: string)
	local before = player:GetAttribute(name)
	player:SetAttribute(name, (if type(before) == "number" then before else 0) + 1)
end

local function counts(name: string): () -> ()
	return function()
		count(name)
	end
end

local function column(parent: Instance, name: string, at: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundTransparency = 1
	frame.LayoutOrder = at
	frame.Size = UDim2.new(0.5, -4, 0, 0)
	frame.AutomaticSize = Enum.AutomaticSize.Y
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 8)
	layout.Parent = frame
	frame.Parent = parent
	return frame
end

local function dial(parent: Instance)
	local frame = Instance.new("Frame")
	frame.Name = "Dial"
	frame.LayoutOrder = 1000 -- after the parts
	frame.Size = UDim2.new(1, 0, 0, 46)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextSize = 16
	label.TextColor3 = Color3.new()
	label.Text = "Dial"
	label.Parent = frame
	frame.Parent = parent

	local on = false
	local wrapped: UI.Wrapped
	wrapped = UI.wrap({
		instance = frame,
		draw = function(state)
			frame.BackgroundColor3 = if state.selected
				then Color3.fromRGB(226, 160, 62)
				elseif state.hover or state.focused then Color3.new(1, 1, 1)
				else Color3.fromRGB(180, 178, 162)
		end,
		onClick = function()
			on = not on
			wrapped.set({ selected = on })
			player:SetAttribute("Dial", on)
		end,
	})
end

return function(part: BasePart)
	local screen = UI.screen({
		part = part,
		name = "UIEvents",
		title = "Events",
		prompt = "Events",
		onOpen = counts("onOpen"),
		onClose = counts("onClose"),
	})
	local columns = Instance.new("Frame")
	columns.Name = "Columns"
	columns.BackgroundTransparency = 1
	columns.Size = UDim2.fromScale(1, 0)
	columns.AutomaticSize = Enum.AutomaticSize.Y
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 8)
	layout.Parent = columns
	columns.Parent = screen.body
	local left = column(columns, "Left", 1)
	local right = column(columns, "Right", 2)

	local wired = UI.button({
		parent = left,
		text = "Wired",
		onClick = counts("onClick"),
		onHover = function(self)
			count("onHover")
			self.set({ text = "Hovered" })
		end,
		onLeave = counts("onLeave"),
		onPress = counts("onPress"),
		onRelease = counts("onRelease"),
		onFocus = counts("onFocus"),
		onBlur = counts("onBlur"),
		onDeny = counts("onDeny"),
	})
	local off = false
	UI.button({
		parent = left,
		text = "Toggle",
		onClick = function()
			off = not off
			wired.set({ disabled = off and "Switched off" })
		end,
	})
	UI.button({
		parent = left,
		text = "Lined",
		onClick = function() end,
		look = {
			hover = { scale = 1.08 },
			decorate = function(canvas)
				local line = Instance.new("Frame")
				line.BorderSizePixel = 0
				line.BackgroundColor3 = canvas.tokens.accent
				line.Position = UDim2.new(0, 6, 1, -6)
				line.Size = UDim2.new(1, -12, 0, 2)
				line.Parent = canvas.front
			end,
		},
	})
	dial(left)

	local items = { "Apple", "Pear", "Plum" }
	local rows: UI.Each<string>
	UI.button({
		parent = right,
		text = "Shuffle",
		onClick = function()
			table.remove(items, 1)
			table.insert(items, "Fig")
			local turned: { string } = {}
			for index = #items, 1, -1 do
				table.insert(turned, items[index])
			end
			items = turned
			rows.set({ items = items })
		end,
	})
	rows = UI.each({
		parent = right,
		items = items,
		key = function(item: string)
			return item
		end,
		part = UI.text,
		props = function(item: string, parent: Instance): UI.TextProps
			return { parent = parent, text = item, onHover = counts("onTextHover") }
		end,
	})
end
