--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Base = require(script.Parent.Base)
local Box = require(script.Parent.Box)
local Icons = require(script.Parent.Icons)
local Press = require(script.Parent.Press)
local Skin = require(script.Parent.Skin)
local Groups = require(ReplicatedStorage.Shared.core.ui.Groups)
local Keys = require(ReplicatedStorage.Shared.core.ui.Keys)
local Types = require(ReplicatedStorage.Shared.core.ui.Types)

local CELL = Vector2.new(94, 90)

type Slot = { button: TextButton, show: (item: any, index: number) -> () }

local function words(parent: Instance, name: string, text: string, look: Types.Look): TextLabel
	local label = Base.label(parent, name)
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Text = if look.uppercase then string.upper(text) else text
	label.FontFace = look.font or label.FontFace
	label.TextSize = look.textSize or label.TextSize
	label.TextColor3 = look.text or label.TextColor3
	return label
end

local function filled(grid: Frame, props: any): Slot
	local button = Base.button("Slot")
	Base.place(button, grid)
	local box = Box.new(button)
	local content = box.content
	content.AutomaticSize = Enum.AutomaticSize.None
	content.Size = UDim2.fromScale(1, 1)
	local image = Icons.image(34)
	image.AnchorPoint = Vector2.new(0.5, 0)
	image.Position = UDim2.new(0.5, 0, 0, 20)
	image.Parent = content
	local label = words(content, "Label", "", {})
	label.Position = UDim2.new(0, 4, 1, -26)
	label.Size = UDim2.new(1, -8, 0, 20)
	local amount = words(content, "Amount", "", {})
	amount.TextXAlignment = Enum.TextXAlignment.Right
	amount.Position = UDim2.fromOffset(0, 4)
	amount.Size = UDim2.new(1, -8, 0, 18)

	local item: any, index = nil, 0
	local own: any = {}
	local press: Press.Press

	local function paint(state: Types.State)
		local skin = Skin.of(button)
		local look = box.paint(state)
		label.Text = if look.uppercase then string.upper(item.name) else item.name
		label.FontFace = look.font or skin.tokens.body
		label.TextSize = look.textSize or skin.tokens.small
		label.TextColor3 = look.text or skin.tokens.text
		Box.glow(label, look)
		Box.glow(amount, look)
		amount.FontFace = skin.tokens.strong
		amount.TextSize = skin.tokens.normal
		amount.TextColor3 = skin.tokens.accent
		image.ImageColor3 = look.icon or look.text or skin.tokens.text
	end

	Skin.watch(button, function(skin)
		box.apply(skin, Box.style(skin, { "slot" }, props.look))
		if press then
			paint(press.state())
			Icons.draw(image, item.icon, skin, 34)
		end
	end)

	local function show(now: any, at: number)
		item, index = now, at
		button.Name = now.name
		button.LayoutOrder = at
		amount.Text = if now.amount then tostring(now.amount) else ""
		Icons.draw(image, now.icon, Skin.of(button), 34)
		own.selected, own.disabled = now.selected, now.disabled
		own.onClick = function()
			Base.call(props.onClick, item, index)
		end
		own.onHover = function()
			Base.call(props.onHover, item, index)
		end
		own.onLeave = function()
			Base.call(props.onLeave, item, index)
		end
		if press then
			press.refresh()
		else
			press = Press.attach(button, nil, own, paint)
		end
	end

	return { button = button, show = show }
end

local function slots(options: Groups.SlotsProps): Groups.Slots
	local props: any = table.clone(options :: any)
	local grid = Base.frame(props.parent, props.name or "Slots")
	if props.order then
		grid.LayoutOrder = props.order
	end
	grid.Size = UDim2.fromScale(1, 0)
	grid.AutomaticSize = Enum.AutomaticSize.Y
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(CELL.X, CELL.Y)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Parent = grid

	local made: { [string]: Slot } = {}
	local keys: { string } = {}
	local empties: { Frame } = {}

	local function empty()
		local frame = Base.frame(grid, "Empty")
		frame.LayoutOrder = 10000 + #empties
		table.insert(empties, frame)
		local label = Base.label(frame, "Label")
		label.Size = UDim2.fromScale(1, 1)
		Skin.watch(frame, function(skin)
			local look = Box.look(skin, { "emptySlot" })
			Box.flat(frame, look)
			label.Text = if look.uppercase then "EMPTY" else "Empty"
			label.FontFace = look.font or skin.tokens.body
			label.TextSize = look.textSize or skin.tokens.small
			label.TextColor3 = look.text or skin.tokens.muted
		end)
	end

	local function draw()
		grid.Visible = props.visible ~= false
		local items: { any } = props.items
		local new: { string } = {}
		for index, item in items do
			table.insert(new, `{index} {item.name}`)
		end
		local plan = Keys.plan(keys, new)
		for _, key in plan.drop do
			made[key].button:Destroy()
			made[key] = nil
		end
		keys = new
		for index, item in items do
			made[new[index]] = made[new[index]] or filled(grid, props)
			made[new[index]].show(item, index)
		end
		for _, frame in empties do
			frame:Destroy()
		end
		table.clear(empties)
		for _ = #items + 1, props.capacity or #items do
			empty()
		end
	end

	Skin.watch(grid, function(skin)
		layout.CellPadding = UDim2.fromOffset(skin.tokens.gap, skin.tokens.gap)
	end)
	draw()

	return {
		instance = grid,
		set = function(change: Groups.SlotsChange)
			local given = change :: any
			Base.change(props, given)
			if given.order then
				grid.LayoutOrder = given.order
			end
			if given.look ~= nil then
				for _, slot in made do
					slot.button:Destroy()
				end
				table.clear(made)
				keys = {}
			end
			draw()
		end,
		destroy = function()
			grid:Destroy()
		end,
	}
end

return slots
