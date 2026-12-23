--!strict

-- Draws a style on a GuiObject that stays invisible itself: a surface behind, the
-- content, and a front layer, so a skin can move the drawing and not the tap area.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Base = require(script.Parent.Base)
local Looks = require(ReplicatedStorage.Shared.core.ui.Looks)
local States = require(ReplicatedStorage.Shared.core.ui.States)
local Types = require(ReplicatedStorage.Shared.core.ui.Types)

export type Box = {
	content: Frame,
	apply: (skin: Types.Skin, style: Types.Style) -> (),
	paint: (state: Types.State) -> Types.Look,
}

local Box = {}

-- The skin's styles by name, then the part's own look; later ones win.
function Box.style(skin: Types.Skin, names: { string }, look: (Types.Style | false)?): Types.Style
	local found: { any } = {}
	for _, name in names do
		if skin.styles[name] then
			table.insert(found, skin.styles[name])
		end
	end
	if look then
		table.insert(found, look)
	end
	return Looks.merge(found)
end

function Box.look(skin: Types.Skin, names: { string }, look: (Types.Style | false)?): Types.Look
	return Looks.resolve(Box.style(skin, names, look), States.rest)
end

local function stroke(object: GuiObject, look: Types.Look): UIStroke
	local line = object:FindFirstChildOfClass("UIStroke") :: UIStroke
	if not (line :: UIStroke?) then
		line = Instance.new("UIStroke")
		line.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		line.BorderStrokePosition = Enum.BorderStrokePosition.Inner
		line.Parent = object
	end
	line.Enabled = look.line ~= nil and (look.lineWidth or 0) > 0
	line.LineJoinMode = if (look.radius or 0) == 0 then Enum.LineJoinMode.Miter else Enum.LineJoinMode.Round
	return line
end

local function corner(object: GuiObject, radius: number)
	local round = object:FindFirstChildOfClass("UICorner") or Instance.new("UICorner")
	round.CornerRadius = UDim.new(0, radius)
	round.Parent = object
end

-- The halo of a look's letters; none unless it asks for one.
function Box.glow(label: TextLabel | TextButton, look: Types.Look)
	label.TextStrokeTransparency = if look.glow then 0.6 else 1
	label.TextStrokeColor3 = look.glow or Color3.new()
end

-- Fill, line, corner and letters on one object, for what needs no layers.
function Box.flat(object: GuiObject, look: Types.Look)
	object.BackgroundTransparency = if look.fill then look.fillTransparency or 0 else 1
	if look.fill then
		object.BackgroundColor3 = look.fill
	end
	corner(object, look.radius or 0)
	local line = stroke(object, look)
	line.Color = look.line or Color3.new()
	line.Thickness = look.lineWidth or 0
	if object:IsA("TextLabel") or object:IsA("TextButton") then
		object.TextColor3 = look.text or object.TextColor3
		object.TextSize = look.textSize or object.TextSize
		if look.font then
			object.FontFace = look.font
		end
		Box.glow(object, look)
	end
end

local function layer(root: GuiObject, name: string, z: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BorderSizePixel = 0
	frame.BackgroundTransparency = 1
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(1, 1)
	frame.ZIndex = z
	frame.Parent = root
	return frame
end

-- `content = false` for a root whose own children are the content, at ZIndex 2.
function Box.new(root: GuiObject, options: { content: boolean? }?): Box
	local surface = layer(root, "Surface", 1)
	local back = layer(surface, "Back", 1)
	local front = layer(root, "Front", 3)
	local content: Frame = nil :: any
	if not options or options.content ~= false then
		content = layer(root, "Content", 2)
		content.Size = UDim2.fromScale(1, 0)
		content.AutomaticSize = Enum.AutomaticSize.Y
	end
	local drawn = { surface, front, content }

	local skin: Types.Skin, style: Types.Style
	local painters: { (Types.State, Types.Look) -> () } = {}
	local state: Types.State, look: Types.Look = States.rest, {}
	local painted = false

	local function tween(object: Instance, goal: { [string]: any }, instant: boolean?)
		local motion = skin.motion
		if instant or motion.state <= 0 then
			for name, value in goal do
				(object :: any)[name] = value
			end
		else
			TweenService:Create(object, TweenInfo.new(motion.state, motion.easing), goal):Play()
		end
	end

	local function paint(now: Types.State): Types.Look
		local instant = not painted
		painted = true
		state, look = now, Looks.resolve(style, now)
		tween(surface, {
			BackgroundColor3 = look.fill or surface.BackgroundColor3,
			BackgroundTransparency = if look.fill then look.fillTransparency or 0 else 1,
		}, instant)
		corner(surface, look.radius or 0)
		local line = stroke(surface, look)
		tween(line, { Color = look.line or line.Color, Thickness = look.lineWidth or 0 }, instant)

		local picture = surface:FindFirstChild("Image") :: ImageLabel?
		local image = look.image
		if image then
			local made = picture or Instance.new("ImageLabel")
			made.Name = "Image"
			made.BackgroundTransparency = 1
			made.Size = UDim2.fromScale(1, 1)
			made.ZIndex = 0
			made.Image = image.image
			made.ScaleType = Enum.ScaleType.Slice
			made.SliceCenter = image.slice
			made.SliceScale = image.scale or 1
			made.ImageColor3 = image.tint or Color3.new(1, 1, 1)
			made.ResampleMode = if image.pixelated then Enum.ResamplerMode.Pixelated else Enum.ResamplerMode.Default
			made.Parent = surface
		elseif picture then
			picture:Destroy()
		end

		local offset = look.offset or Vector2.zero
		for _, object in drawn do
			local scale = object:FindFirstChildOfClass("UIScale")
			if look.scale and not scale then
				scale = Instance.new("UIScale")
				scale.Parent = object
			end
			if scale then
				tween(scale, { Scale = look.scale or 1 }, instant)
			end
			tween(object, { Position = UDim2.new(0.5, offset.X, 0.5, offset.Y) }, instant)
		end
		for _, painter in painters do
			task.spawn(painter, state, look)
		end
		return look
	end

	local function apply(wears: Types.Skin, drawing: Types.Style)
		skin, style = wears, drawing
		painted = false
		table.clear(painters)
		Base.clear(back)
		Base.clear(front)
		local decorate = style.decorate
		if decorate then
			local canvas: Types.Canvas = {
				instance = root,
				tokens = skin.tokens,
				back = back,
				front = front,
				draw = function(painter)
					table.insert(painters, painter)
					if painted then
						task.spawn(painter, state, look)
					end
				end,
				tween = function(object, goal)
					tween(object, goal)
				end,
			}
			-- Spawned, so an error in a skin shows in the output and the part still works.
			task.spawn(decorate, canvas)
		end
	end

	return { content = content, apply = apply, paint = paint }
end

local function scaleAbove(object: Instance): number
	local scale = 1
	local at: Instance? = object
	while at do
		local modifier = at:FindFirstChildOfClass("UIScale")
		if modifier then
			scale *= modifier.Scale
		end
		at = at.Parent
	end
	return scale
end

-- Keeps the root as tall as its content and never under `minimum`. AutomaticSize
-- can't: the surface is sized by scale. Returns how to change the two numbers.
function Box.fit(root: GuiObject, content: Frame): (padY: number, minimum: number, width: UDim?) -> ()
	local padY, minimum, width = 0, 0, UDim.new(1, 0)
	local function measure()
		local scale = content:FindFirstChildOfClass("UIScale")
		if scale and scale.Scale ~= 1 then
			return -- a skin is growing the drawing; its size isn't the layout's
		end
		local height = content.AbsoluteSize.Y / scaleAbove(root) + 2 * padY
		root.Size = UDim2.new(width, UDim.new(0, math.max(minimum, math.ceil(height - 0.01))))
	end
	content:GetPropertyChangedSignal("AbsoluteSize"):Connect(measure)
	return function(newPad: number, newMinimum: number, newWidth: UDim?)
		padY, minimum, width = newPad, newMinimum, newWidth or width
		measure()
	end
end

return Box
