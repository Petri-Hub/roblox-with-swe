--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Base = require(script.Parent.Base)
local Box = require(script.Parent.Box)
local Icons = require(script.Parent.Icons)
local Piece = require(script.Parent.Piece)
local Press = require(script.Parent.Press)
local Skin = require(script.Parent.Skin)
local Parts = require(ReplicatedStorage.Shared.core.ui.Parts)
local Types = require(ReplicatedStorage.Shared.core.ui.Types)

local PAD = Vector2.new(10, 4)

local function onScreen(object: Instance): boolean
	local at: Instance? = object
	while at do
		if at:IsA("GuiObject") and not at.Visible then
			return false
		elseif at:IsA("LayerCollector") then
			return at.Enabled
		end
		at = at.Parent
	end
	return false
end

-- Presses the button with a key, while the button can be seen.
local function bind(root: GuiButton, key: Enum.KeyCode, click: () -> ())
	local context = Instance.new("InputContext")
	local action = Instance.new("InputAction")
	action.Parent = context
	local binding = Instance.new("InputBinding")
	binding.KeyCode = key
	binding.Parent = action
	action.Pressed:Connect(function()
		if onScreen(root) then
			click()
		end
	end)
	context.Parent = root
end

local function button(options: Parts.ButtonProps): Parts.Button
	local props: any = table.clone(options :: any)
	local root = Base.button(props.name or props.text)
	Base.place(root, props.parent, props.order)
	local box = Box.new(root)
	local content = box.content
	local fit = Box.fit(root, content)
	Base.pad(content, PAD.X, 0)
	Base.stack(content, Enum.FillDirection.Horizontal, 8).HorizontalAlignment = Enum.HorizontalAlignment.Center

	local before = Piece.beside(content, "Before", 1)
	local image = Icons.image(20)
	image.LayoutOrder = 2
	image.Parent = content
	local words = Base.frame(content, "Words")
	words.LayoutOrder = 3
	words.Size = UDim2.new()
	words.AutomaticSize = Enum.AutomaticSize.Y
	Base.fill(words)
	Base.stack(words, Enum.FillDirection.Vertical, 0)
	local label = Base.label(words, "Label")
	local reason = Base.label(words, "Reason")
	for _, line in { label, reason } do
		line.Size = UDim2.fromScale(1, 0)
		line.AutomaticSize = Enum.AutomaticSize.Y
		line.TextWrapped = true
	end
	local after = Piece.beside(content, "After", 4)
	local custom = Piece.across(content, "Custom", 5)

	local press: Press.Press
	local function paint(state: Types.State)
		local skin = Skin.of(root)
		local t = skin.tokens
		local look = box.paint(state)
		local upper = look.uppercase
		local shown: string = props.text
		if props.key and UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
			shown ..= `  [{(props.key.Name:gsub("Left", ""):gsub("Right", ""))}]`
		end
		label.Text = if upper then string.upper(shown) else shown
		label.FontFace = look.font or t.strong
		label.TextSize = look.textSize or t.normal
		label.TextColor3 = look.text or t.text
		Box.glow(label, look)
		image.ImageColor3 = look.icon or look.text or t.text
		reason.Visible = not not props.disabled
		reason.Text = props.disabled or ""
		reason.FontFace = t.body
		reason.TextSize = t.small
		reason.TextColor3 = look.text or t.muted
	end

	local function draw()
		root.Visible = props.visible ~= false
		before.set(props.before)
		after.set(props.after)
		custom.set(props.content)
		words.Visible = not props.content
		local skin = Skin.of(root)
		image.Visible = not not props.icon and not props.content
		if props.icon then
			Icons.draw(image, props.icon, skin, 20)
		end
		local size: UDim2? = props.size or nil
		if size and size.Y.Scale ~= 0 then
			root.Size = size
		else
			local minimum = if size then size.Y.Offset else skin.tokens.touch
			fit(PAD.Y, minimum, if size then size.X else UDim.new(1, 0))
		end
	end

	local function dress(skin: Types.Skin)
		local kind = props.kind or "normal"
		local names = if kind == "normal" then { "button" } else { "button", kind }
		box.apply(skin, Box.style(skin, names, props.look))
		draw()
		if press then
			paint(press.state())
		end
	end

	local self = {} :: any
	self.instance = root
	Skin.watch(root, dress)
	press = Press.attach(root, self, props, paint)
	if props.key then
		bind(root, props.key, press.click)
	end

	self.state = press.state
	self.set = function(change: Parts.ButtonChange)
		local given = change :: any
		Base.change(props, given)
		if given.order then
			root.LayoutOrder = given.order
		end
		if given.kind ~= nil or given.look ~= nil then
			dress(Skin.of(root))
		else
			draw()
		end
		press.refresh()
	end
	self.destroy = function()
		root:Destroy()
	end
	return self
end

return button
