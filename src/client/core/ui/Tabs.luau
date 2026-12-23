--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Base = require(script.Parent.Base)
local Box = require(script.Parent.Box)
local Icons = require(script.Parent.Icons)
local Press = require(script.Parent.Press)
local Skin = require(script.Parent.Skin)
local Groups = require(ReplicatedStorage.Shared.core.ui.Groups)
local Types = require(ReplicatedStorage.Shared.core.ui.Types)

local function tabs(options: Groups.TabsProps): Groups.Tabs
	local props: any = table.clone(options :: any)
	local holder = Base.frame(props.parent, props.name or "Tabs")
	if props.order then
		holder.LayoutOrder = props.order
	end
	holder.Size = UDim2.fromScale(1, 0)
	Base.fill(holder)
	local strip = Base.frame(holder, "Strip")
	Base.stack(strip, Enum.FillDirection.Horizontal, 2)

	local pages: { [string]: Frame } = {}
	local marks: { { refresh: () -> (), dress: () -> () } } = {}
	local selected: string = props.selected or props.tabs[1].name

	local function choose(name: string)
		local changed = name ~= selected
		selected = name
		for other, page in pages do
			page.Visible = other == name
		end
		for _, mark in marks do
			mark.refresh()
		end
		if changed then
			Base.call(props.onChange, name)
		end
	end

	for _, tab in props.tabs do
		local button = Base.button(tab.name)
		button.Size = UDim2.fromScale(0, 1)
		Base.fill(button)
		Base.place(button, strip)
		local box = Box.new(button)
		local content = box.content
		content.AutomaticSize = Enum.AutomaticSize.None
		content.Size = UDim2.fromScale(1, 1)
		Base.stack(content, Enum.FillDirection.Horizontal, 8).HorizontalAlignment = Enum.HorizontalAlignment.Center
		local image = Icons.image(18)
		image.LayoutOrder = 1
		image.Visible = not not tab.icon
		image.Parent = content
		local word = Base.label(content, "Label")
		word.LayoutOrder = 2
		word.AutomaticSize = Enum.AutomaticSize.X
		word.Size = UDim2.fromScale(0, 1)

		local own = {
			cue = "change",
			selected = tab.name == selected,
			onClick = function()
				choose(tab.name)
			end,
		}
		local press: Press.Press
		local function paint(state: Types.State)
			local skin = Skin.of(button)
			local look = box.paint(state)
			word.Text = if look.uppercase then string.upper(tab.name) else tab.name
			word.FontFace = look.font or skin.tokens.strong
			word.TextSize = look.textSize or skin.tokens.small
			word.TextColor3 = look.text or skin.tokens.muted
			Box.glow(word, look)
			image.ImageColor3 = look.icon or look.text or skin.tokens.muted
		end
		local function dress()
			local skin = Skin.of(button)
			box.apply(skin, Box.style(skin, { "tab" }, props.look))
			if tab.icon then
				Icons.draw(image, tab.icon, skin, 18)
			end
			if press then
				paint(press.state())
			end
		end
		Skin.watch(button, dress)
		press = Press.attach(button, nil, own, paint)
		table.insert(marks, {
			dress = dress,
			refresh = function()
				own.selected = tab.name == selected
				press.refresh()
			end,
		})

		local page = Base.frame(holder, tab.name)
		page.Size = UDim2.fromScale(1, 0)
		Base.fill(page)
		pages[tab.name] = page
	end

	Skin.watch(holder, function(skin)
		local t = skin.tokens
		Base.stack(holder, Enum.FillDirection.Vertical, t.gap)
		strip.Size = UDim2.new(1, 0, 0, t.touch)
		for _, page in pages do
			Base.stack(page, Enum.FillDirection.Vertical, t.gap)
		end
	end)
	holder.Visible = props.visible ~= false
	choose(selected)

	return {
		instance = holder,
		pages = pages,
		selected = function()
			return selected
		end,
		set = function(change: Groups.TabsChange)
			local given = change :: any
			Base.change(props, given)
			if given.order then
				holder.LayoutOrder = given.order
			end
			holder.Visible = props.visible ~= false
			if given.look ~= nil then
				for _, mark in marks do
					mark.dress()
				end
			end
			if given.selected then
				choose(given.selected)
			end
		end,
		destroy = function()
			holder:Destroy()
		end,
	}
end

return tabs
