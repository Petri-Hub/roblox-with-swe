--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Base = require(script.Parent.Base)
local Button = require(script.Parent.Button)
local Icon = require(script.Parent.Icon)
local Sound = require(script.Parent.Sound)
local Theme = require(ReplicatedStorage.Shared.core.ui.Theme)

export type Tab = { name: string, icon: Icon.Name? }

export type Options = {
	parent: Instance,
	tabs: { Tab },
}

export type Tabs = {
	instance: Frame,
	pages: { [string]: Frame }, -- put each tab's parts in pages[name]
	select: (name: string) -> (),
}

return function(options: Options): Tabs
	local holder = Base.frame(options.parent, "Tabs")
	holder.Size = UDim2.fromScale(1, 0)
	Base.fill(holder)
	Base.stack(holder, Enum.FillDirection.Vertical, Theme.gap)
	local strip = Base.frame(holder, "Strip")
	strip.Size = UDim2.new(1, 0, 0, Theme.touch)
	Base.stack(strip, Enum.FillDirection.Horizontal, 2)

	local pages: { [string]: Frame } = {}
	local marks: { [string]: () -> () } = {}
	local selected = ""

	local function choose(name: string)
		selected = name
		for other, page in pages do
			page.Visible = other == name
		end
		for _, mark in marks do
			mark()
		end
	end

	for _, tab in options.tabs do
		local button = Instance.new("TextButton")
		button.Name = tab.name
		button.Text = ""
		button.BorderSizePixel = 0
		button.Size = UDim2.fromScale(0, 1)
		Base.fill(button)
		Base.corner(button)
		Base.place(button, strip)
		Button.feedback(button, function()
			return if selected == tab.name then Theme.raised else Theme.panel
		end)

		local content = Base.frame(button, "Content")
		content.Size = UDim2.fromScale(1, 1)
		Base.stack(content, Enum.FillDirection.Horizontal, Theme.gap).HorizontalAlignment =
			Enum.HorizontalAlignment.Center
		local image = if tab.icon then Icon({ parent = content, name = tab.icon, size = 18 }) else nil
		local word = Instance.new("TextLabel")
		word.BackgroundTransparency = 1
		word.AutomaticSize = Enum.AutomaticSize.X
		word.Size = UDim2.fromScale(0, 1)
		word.Font = Theme.strong
		word.TextSize = Theme.small
		word.Text = tab.name
		Base.place(word, content)

		local line = Base.frame(button, "Line", Theme.accent)
		line.AnchorPoint = Vector2.new(0, 1)
		line.Position = UDim2.fromScale(0, 1)
		line.Size = UDim2.new(1, 0, 0, 2)

		marks[tab.name] = function()
			local on = selected == tab.name
			word.TextColor3 = if on then Theme.text else Theme.muted
			if image then
				image.ImageColor3 = if on then Theme.accent else Theme.muted
			end
			line.Visible = on
			button.BackgroundColor3 = if on then Theme.raised else Theme.panel
		end

		local page = Base.frame(holder, tab.name)
		page.Size = UDim2.fromScale(1, 0)
		Base.fill(page)
		Base.stack(page, Enum.FillDirection.Vertical, Theme.gap)
		pages[tab.name] = page

		Button.onPress(button, function()
			Sound.play("click")
			choose(tab.name)
		end)
	end
	choose(options.tabs[1].name)

	return { instance = holder, pages = pages, select = choose }
end
