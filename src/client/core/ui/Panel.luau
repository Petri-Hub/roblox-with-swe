--!strict

-- The frame a screen and a window share: a title with a close button, a body the
-- game fills, and a foot line for the hint and the answers.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Base = require(script.Parent.Base)
local Button = require(script.Parent.Button)
local Theme = require(ReplicatedStorage.Shared.core.ui.Theme)

export type Panel = {
	root: Frame,
	body: Frame,
	watchHeight: (apply: (height: number?) -> ()) -> (), -- nil when the body wants all the room
	setTitle: (title: string) -> (),
	setOpen: (open: boolean) -> (), -- the close button shows only while open
	message: (text: string, color: Color3, seconds: number) -> (),
}

local HEADER = Theme.touch + 10
local FOOTER = 30

return function(parent: Instance, title: string, hint: string, onClose: () -> ()): Panel
	local root = Base.frame(parent, "Panel", Theme.background)
	root.Size = UDim2.fromScale(1, 1)
	Base.stack(root, Enum.FillDirection.Vertical, 0)

	local header = Base.frame(root, "Header", Theme.panel)
	header.Size = UDim2.new(1, 0, 0, HEADER)
	local mark = Base.frame(header, "Mark", Theme.accent)
	mark.Position = UDim2.new(0, Theme.pad, 0.5, -13)
	mark.Size = UDim2.fromOffset(4, 26)
	local heading = Instance.new("TextLabel")
	heading.Name = "Title"
	heading.BackgroundTransparency = 1
	heading.Position = UDim2.fromOffset(Theme.pad + 14, 0)
	heading.Size = UDim2.new(1, -(Theme.pad + 140), 1, 0)
	heading.Font = Theme.heading
	heading.TextSize = Theme.title
	heading.TextColor3 = Theme.text
	heading.TextXAlignment = Enum.TextXAlignment.Left
	heading.TextTruncate = Enum.TextTruncate.AtEnd
	heading.Text = string.upper(title)
	heading.Parent = header

	local close = Button.new({ parent = header, text = "Close", name = "Close", icon = "cross", onActivate = onClose })
	close.instance.AnchorPoint = Vector2.new(1, 0.5)
	close.instance.Position = UDim2.new(1, -5, 0.5, 0)
	close.instance.Size = UDim2.fromOffset(100, Theme.touch)
	close.instance.TextSize = Theme.small
	close.instance.Modal = true -- frees a locked mouse

	local body = Base.frame(root, "Body")
	body.Size = UDim2.fromScale(1, 0)
	Base.fill(body)
	Base.pad(body, Theme.pad, Theme.gap + 2)
	local layout = Base.stack(body, Enum.FillDirection.Vertical, Theme.gap)

	local footer = Instance.new("TextLabel")
	footer.Name = "Footer"
	footer.BorderSizePixel = 0
	footer.Size = UDim2.new(1, 0, 0, FOOTER)
	footer.Font = Theme.body
	footer.TextSize = Theme.small
	footer.TextTruncate = Enum.TextTruncate.AtEnd
	Base.pad(footer, Theme.pad, 0)
	Base.place(footer, root)

	local answered = 0
	local isOpen = false

	local function rest()
		footer.TextColor3 = Theme.muted
		local keyboard = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
		footer.BackgroundColor3 = Theme.panel
		footer.Font = Theme.body
		footer.TextSize = Theme.small
		footer.Text = if not isOpen
			then hint
			elseif keyboard and hint == "" then "Q closes"
			elseif keyboard then `{hint}   ·   Q closes`
			else hint
	end

	local function setOpen(open: boolean)
		isOpen = open
		answered += 1
		close.instance.Visible = open
		rest()
	end
	setOpen(false)
	local device = UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(rest)
	root.Destroying:Connect(function()
		device:Disconnect()
	end)

	return {
		root = root,
		body = body,
		watchHeight = function(apply: (height: number?) -> ())
			local function measure()
				for _, child in body:GetChildren() do
					if child:FindFirstChildOfClass("UIFlexItem") then
						apply(nil)
						return
					end
				end
				local holder = root.Parent and root.Parent:FindFirstChildOfClass("UIScale")
				local scale = if holder then holder.Scale else 1
				apply(HEADER + FOOTER + 2 * (Theme.gap + 2) + layout.AbsoluteContentSize.Y / scale)
			end
			layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(measure)
			measure()
		end,
		setTitle = function(text: string)
			heading.Text = string.upper(text)
		end,
		setOpen = setOpen,
		message = function(text: string, color: Color3, seconds: number)
			answered += 1
			local mine = answered
			footer.Text = text
			footer.TextColor3 = color
			-- A tinted line in larger type, so an answer isn't mistaken for the hint.
			footer.BackgroundColor3 = Theme.panel:Lerp(color, 0.2)
			footer.Font = Theme.strong
			footer.TextSize = Theme.normal
			task.delay(seconds, function()
				if mine == answered then
					rest()
				end
			end)
		end,
	}
end
