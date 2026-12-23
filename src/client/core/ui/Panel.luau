--!strict

-- The frame a screen and a window share: a title with a close button, a body the
-- game fills, and a foot line for the hint and the answers.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Base = require(script.Parent.Base)
local Box = require(script.Parent.Box)
local Button = require(script.Parent.Button)
local Piece = require(script.Parent.Piece)
local Skin = require(script.Parent.Skin)
local States = require(ReplicatedStorage.Shared.core.ui.States)

export type Panel = {
	root: Frame,
	body: Frame,
	watchHeight: (apply: (height: number?) -> ()) -> (), -- nil when the body wants all the room
	set: (props: any) -> (), -- title, hint, header and look
	setOpen: (open: boolean) -> (), -- the close button shows only while open
	message: (text: string, good: boolean, seconds: number) -> (),
}

local FOOTER = 30
local CLOSE = 124

-- `props` is the screen's or window's own options.
return function(parent: Instance, props: any, onClose: () -> ()): Panel
	local root = Base.frame(parent, "Panel")
	root.Size = UDim2.fromScale(1, 1)
	local box = Box.new(root, { content = false })

	local header = Base.frame(root, "Header")
	header.ZIndex = 2
	local headerBox = Box.new(header, { content = false })
	local heading = Base.label(header, "Title")
	heading.ZIndex = 2
	heading.TextXAlignment = Enum.TextXAlignment.Left
	heading.TextTruncate = Enum.TextTruncate.AtEnd
	local extra = Piece.beside(header, "Extra", 1)
	extra.frame.ZIndex = 2
	extra.frame.AnchorPoint = Vector2.new(1, 0.5)
	extra.frame.Position = UDim2.new(1, -(CLOSE + 12), 0.5, 0)

	local close = Button({ parent = header, text = "Close", name = "Close", icon = "cross", onClick = onClose })
	close.instance.AnchorPoint = Vector2.new(1, 0.5)
	close.instance.Position = UDim2.new(1, -5, 0.5, 0)
	close.instance.ZIndex = 2
	close.instance.Modal = true -- frees a locked mouse

	local body = Base.frame(root, "Body")
	body.ZIndex = 2

	local footer = Base.label(root, "Footer")
	footer.ZIndex = 2
	footer.AnchorPoint = Vector2.new(0, 1)
	footer.Position = UDim2.fromScale(0, 1)
	footer.Size = UDim2.new(1, 0, 0, FOOTER)
	footer.TextTruncate = Enum.TextTruncate.AtEnd

	local isOpen = false
	local answer: { text: string, good: boolean }? = nil
	local answered = 0

	local function foot()
		local skin = Skin.of(root)
		local t = skin.tokens
		local look = Box.look(skin, { "footer" })
		local keyboard = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
		local hint: string = props.hint or ""
		local text = if not isOpen
			then hint
			elseif keyboard and hint == "" then "Q closes"
			elseif keyboard then `{hint}   ·   Q closes`
			else hint
		if answer then
			-- A tinted line in larger type, so an answer isn't mistaken for the hint.
			local color = if answer.good then t.good else t.bad
			text = answer.text
			look.text = color
			look.fill = (look.fill or t.panel):Lerp(color, 0.2)
			look.font = t.strong
			look.textSize = t.normal
		end
		Box.flat(footer, look)
		Base.pad(footer, t.pad, 0)
		footer.Text = if look.uppercase then string.upper(text) else text
	end

	local function title()
		local skin = Skin.of(root)
		local t = skin.tokens
		local look = Box.look(skin, { "header" })
		local scale = parent:FindFirstChildOfClass("UIScale")
		local taken = 0
		if extra.frame.Visible then
			taken = extra.frame.AbsoluteSize.X / (if scale then scale.Scale else 1) + 8
		end
		heading.Position = UDim2.fromOffset(t.pad + 14, 0)
		heading.Size = UDim2.new(1, -(t.pad + 14 + CLOSE + 12 + taken), 1, 0)
		heading.FontFace = look.font or t.heading
		heading.TextSize = look.textSize or t.title
		heading.TextColor3 = look.text or t.text
		Box.glow(heading, look)
		heading.Text = if look.uppercase then string.upper(props.title) else props.title
	end
	extra.frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(title)

	local function headerHeight(): number
		return Skin.of(root).tokens.touch + 10
	end

	local layout = Base.stack(body, Enum.FillDirection.Vertical, 8)
	local edge = 0 -- the panel's outline, which the header and foot must not cover
	local measure: () -> () = function() end

	local function draw()
		local skin = Skin.of(root)
		local t = skin.tokens
		box.apply(skin, Box.style(skin, { "panel" }, props.look))
		box.paint(States.rest)
		headerBox.apply(skin, Box.style(skin, { "header" }))
		headerBox.paint(States.rest)
		edge = Box.look(skin, { "panel" }, props.look).lineWidth or 0
		header.Position = UDim2.fromOffset(edge, edge)
		header.Size = UDim2.new(1, -2 * edge, 0, headerHeight())
		footer.Position = UDim2.new(0, edge, 1, -edge)
		footer.Size = UDim2.new(1, -2 * edge, 0, FOOTER)
		body.Position = UDim2.fromOffset(0, headerHeight() + edge)
		body.Size = UDim2.new(1, 0, 1, -(headerHeight() + FOOTER + 2 * edge))
		Base.pad(body, t.pad, t.gap + 2)
		layout.Padding = UDim.new(0, t.gap)
		extra.set(props.header)
		close.set({ size = UDim2.fromOffset(CLOSE, t.touch), look = { textSize = t.small } })
		title()
		foot()
		measure()
	end

	local function setOpen(open: boolean)
		isOpen = open
		answer = nil
		answered += 1
		close.set({ visible = open })
		foot()
	end

	Skin.watch(root, draw)
	setOpen(false)
	local device = UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(foot)
	Base.onDestroy(root, function()
		device:Disconnect()
	end)

	return {
		root = root,
		body = body,
		watchHeight = function(apply: (height: number?) -> ())
			measure = function()
				for _, child in body:GetChildren() do
					if child:FindFirstChildOfClass("UIFlexItem") then
						apply(nil)
						return
					end
				end
				local holder = root.Parent and root.Parent:FindFirstChildOfClass("UIScale")
				local scale = if holder then holder.Scale else 1
				local t = Skin.of(root).tokens
				apply(headerHeight() + FOOTER + 2 * (edge + t.gap + 2) + layout.AbsoluteContentSize.Y / scale)
			end
			layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(measure)
			measure()
		end,
		set = function(change: any)
			if change.look ~= nil then
				draw()
			else
				title()
				foot()
			end
		end,
		setOpen = setOpen,
		message = function(text: string, good: boolean, seconds: number)
			answered += 1
			local mine = answered
			answer = { text = text, good = good }
			foot()
			task.delay(seconds, function()
				if mine == answered then
					answer = nil
					foot()
				end
			end)
		end,
	}
end
