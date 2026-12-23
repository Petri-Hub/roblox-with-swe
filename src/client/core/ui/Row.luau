--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Base = require(script.Parent.Base)
local Box = require(script.Parent.Box)
local Button = require(script.Parent.Button)
local Icons = require(script.Parent.Icons)
local Piece = require(script.Parent.Piece)
local Press = require(script.Parent.Press)
local Skin = require(script.Parent.Skin)
local Parts = require(ReplicatedStorage.Shared.core.ui.Parts)
local Types = require(ReplicatedStorage.Shared.core.ui.Types)

local BUTTON = { "text", "onClick", "kind", "icon", "disabled", "onHover", "onLeave", "look" }

local function row(options: Parts.RowProps): Parts.Row
	local props: any = table.clone(options :: any)
	local root = Base.button(props.name or props.title)
	Base.place(root, props.parent, props.order)
	local box = Box.new(root)
	local content = box.content
	local fit = Box.fit(root, content)
	local layout = Base.stack(content, Enum.FillDirection.Horizontal, 0)

	local before = Piece.beside(content, "Before", 1)
	local tile = Base.frame(content, "Tile")
	tile.LayoutOrder = 2
	local image = Icons.image(26)
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.Position = UDim2.fromScale(0.5, 0.5)
	image.Parent = tile
	local words = Base.frame(content, "Words")
	words.LayoutOrder = 3
	words.Size = UDim2.new()
	words.AutomaticSize = Enum.AutomaticSize.Y
	Base.fill(words)
	Base.stack(words, Enum.FillDirection.Vertical, 2)
	local function line(name: string, at: number): TextLabel
		local label = Base.label(words, name)
		label.LayoutOrder = at
		label.Size = UDim2.fromScale(1, 0)
		label.AutomaticSize = Enum.AutomaticSize.Y
		label.TextWrapped = true
		label.TextXAlignment = Enum.TextXAlignment.Left
		return label
	end
	local title, subtitle, reason = line("Title", 1), line("Subtitle", 2), line("Reason", 3)
	local below = Piece.across(words, "Below", 4)
	local value = Base.label(content, "Value")
	value.LayoutOrder = 4
	value.AutomaticSize = Enum.AutomaticSize.XY
	local after = Piece.beside(content, "After", 5)

	local self = {} :: any
	self.instance = root
	local made: Parts.Button? = nil
	local press: Press.Press

	local function text(label: TextLabel, said: any, look: Types.Look)
		label.Visible = not not said
		label.Text = if not said then "" elseif look.uppercase then string.upper(said) else said
		label.FontFace = look.font or label.FontFace
		label.TextSize = look.textSize or label.TextSize
		label.TextColor3 = look.text or label.TextColor3
		Box.glow(label, look)
	end

	local function paint(state: Types.State)
		local skin = Skin.of(root)
		local look = box.paint(state)
		text(title, props.title, look)
		local quiet = Box.look(skin, { "muted" })
		text(subtitle, props.subtitle, quiet)
		text(reason, props.disabled, quiet)
		text(value, not props.button and props.right, Box.look(skin, { "value" }))
		Box.flat(tile, Box.look(skin, { "tile" }))
		image.ImageColor3 = Box.look(skin, { "tile" }).icon or skin.tokens.accent
	end

	local function buttonOptions(): any
		local wanted = {} :: any
		for _, name in BUTTON do
			wanted[name] = props.button[name] or false
		end
		return wanted
	end

	local function syncButton()
		if not props.button then
			if made then
				made.destroy()
				made = nil
			end
		elseif made then
			made.set(buttonOptions())
		else
			local wanted = buttonOptions()
			wanted.parent = content
			wanted.name = props.button.name
			wanted.order = 4
			wanted.size = UDim2.new(0.3, 0, 0, Skin.of(root).tokens.touch)
			made = Button(wanted)
		end
		self.button = made
	end

	local function draw()
		root.Visible = props.visible ~= false
		before.set(props.before)
		after.set(props.after)
		below.set(props.below)
		local skin = Skin.of(root)
		local t = skin.tokens
		tile.Visible = not not props.icon
		tile.Size = UDim2.fromOffset(t.touch, t.touch)
		if props.icon then
			Icons.draw(image, props.icon, skin, 26)
		end
		if made then
			made.set({ size = UDim2.new(0.3, 0, 0, t.touch) })
		end
		Base.pad(content, t.gap + 2, 0)
		layout.Padding = UDim.new(0, t.gap + 4)
		local size: UDim2? = props.size or nil
		if size and size.Y.Scale ~= 0 then
			root.Size = size
		else
			local minimum = if size then size.Y.Offset else t.touch + 2 * t.gap
			fit(t.gap, minimum, if size then size.X else UDim.new(1, 0))
		end
	end

	local function dress(skin: Types.Skin)
		local names = if props.onClick then { "row", "clickable" } else { "row" }
		box.apply(skin, Box.style(skin, names, props.look))
		draw()
		if press then
			paint(press.state())
		end
	end

	Skin.watch(root, dress)
	syncButton()
	press = Press.attach(root, self, props, paint)

	self.state = press.state
	self.set = function(change: Parts.RowChange)
		local given = change :: any
		local was = not not props.onClick
		Base.change(props, given)
		if given.order then
			root.LayoutOrder = given.order
		end
		if given.look ~= nil or was ~= not not props.onClick then
			dress(Skin.of(root))
		else
			draw()
		end
		if given.button ~= nil then
			syncButton()
		end
		press.refresh()
	end
	self.destroy = function()
		root:Destroy()
	end
	return self
end

return row
