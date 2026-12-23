-- Measures the interface the player sees. `phone` is defined by the caller.
-- Returns JSON: a list of { rank, path, message }, the higher rank the worse.
local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local TextService = game:GetService("TextService")
local player = Players.LocalPlayer
local playerGui = player.PlayerGui
local camera = workspace.CurrentCamera
local view = camera.ViewportSize
local inset = GuiService:GetGuiInset()
local MIN_TEXT = phone and 12 or 14
local ENGINE = { TouchGui = true, Freecam = true, ProximityPrompts = true, Chat = true, BubbleChat = true }

local findings = {}
local function add(rank, object, message)
	local path = object:GetFullName():gsub("^Players%.[^%.]+%.PlayerGui%.", "")
	table.insert(findings, { rank = rank, path = path, parent = object.Parent, message = message })
end

local function rect(x, y, w, h)
	return { x = x, y = y, r = x + w, b = y + h }
end
local function cross(a, b)
	local x, y = math.max(a.x, b.x), math.max(a.y, b.y)
	local r, bottom = math.min(a.r, b.r), math.min(a.b, b.b)
	if r - x <= 0 or bottom - y <= 0 then
		return nil
	end
	return { x = x, y = y, r = r, b = bottom }
end
local function overlaps(a, b, by)
	local c = cross(a, b)
	return c ~= nil and c.r - c.x > by and c.b - c.y > by
end
local screen = rect(0, 0, view.X, view.Y)

-- Where Roblox draws its own controls, in screen pixels.
local reserved = {}
table.insert(reserved, { name = "Roblox's top bar buttons", area = rect(0, 0, GuiService.TopbarInset.Min.X, inset.Y) })
local chat = game:GetService("TextChatService"):FindFirstChildOfClass("ChatWindowConfiguration")
local chatOn = pcall(function()
	assert(game:GetService("StarterGui"):GetCoreGuiEnabled(Enum.CoreGuiType.Chat))
end)
if chat and chat.Enabled and chatOn and chat.VerticalAlignment == Enum.VerticalAlignment.Top then
	local width, height = math.min(view.X * 0.4, 560), view.Y * 0.28
	local x = chat.HorizontalAlignment == Enum.HorizontalAlignment.Right and view.X - width or 0
	table.insert(reserved, { name = "the chat window", area = rect(x, inset.Y, width, height) })
end
local touch = playerGui:FindFirstChild("TouchGui")
if phone and touch and touch.Enabled then
	for name, label in
		{ ThumbstickStart = "the thumbstick", ThumbstickFrame = "the thumbstick", JumpButton = "the jump button" }
	do
		local control = touch:FindFirstChild(name, true)
		if control and control.Visible then
			local p, s = control.AbsolutePosition + inset, control.AbsoluteSize
			table.insert(reserved, { name = label, area = rect(p.X, p.Y, s.X, s.Y) })
		end
	end
end

local function textOf(object)
	if not (object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox")) then
		return nil
	end
	local text = object.ContentText
	if object.TextTransparency >= 0.95 or not text:match("%S") then
		return nil
	end
	return text
end

local function painted(object)
	if textOf(object) or object:IsA("GuiButton") then
		return true
	end
	if (object:IsA("ImageLabel")) and object.Image ~= "" and object.ImageTransparency < 0.6 then
		return true
	end
	-- a frame faded out by a gradient is a mood effect at the screen's edge, not an element
	local fade = object:FindFirstChildOfClass("UIGradient")
	if fade and fade.Transparency ~= NumberSequence.new(0) then
		return false
	end
	return object.BackgroundTransparency < 0.7
end

local function uiScale(object, root)
	local scale = 1
	while object and object ~= root.Parent do
		local modifier = object:FindFirstChildOfClass("UIScale")
		if modifier then
			scale *= modifier.Scale
		end
		object = object.Parent
	end
	return scale
end

-- The size TextScaled settled on: the largest that stays within the bounds Studio drew.
local function scaledSize(object, scale)
	local drawn = object.TextBounds / scale
	local params = Instance.new("GetTextBoundsParams")
	params.Text, params.Font = object.ContentText, object.FontFace
	params.Width = object.TextWrapped and math.max(object.AbsoluteSize.X / scale, 1) or 100000
	local low, high = 1, 100
	while low < high do
		local size = math.ceil((low + high) / 2)
		params.Size = size
		local ok, bounds = pcall(TextService.GetTextBoundsAsync, TextService, params)
		if ok and bounds.Y <= drawn.Y + 1 and bounds.X <= drawn.X + 2 then
			low = size
		else
			high = size - 1
		end
	end
	return low
end

local widths = {}
local function width(character, font)
	local key = tostring(font) .. character
	if not widths[key] then
		local params = Instance.new("GetTextBoundsParams")
		params.Text, params.Font, params.Size, params.Width = character, font, 100, 100000
		widths[key] = TextService:GetTextBoundsAsync(params).X
	end
	return widths[key]
end

-- A character no font has is drawn as a box, exactly as wide as U+FFFF is.
local OTHER_FONT = Font.fromEnum(Enum.Font.Fantasy)
local function missing(text, font)
	local found = {}
	for _, code in utf8.codes(text) do
		local skip = code < 0x100 or (code >= 0x2000 and code <= 0x200F) or (code >= 0xFE00 and code <= 0xFE0F)
		if not skip then
			local character, box = utf8.char(code), utf8.char(0xFFFF)
			if
				width(character, font) == width(box, font)
				and width(character, OTHER_FONT) == width(box, OTHER_FONT)
			then
				table.insert(found, string.format("U+%04X", code))
			end
		end
	end
	return found
end

-- TextFits also fails for a line a few pixels taller than its box, which still draws. This asks for
-- text wider than its box, or with more than a quarter of its height outside it.
local function overflows(object, scale)
	if object.TextFits then
		return false
	end
	local size = object.AbsoluteSize / scale
	local params = Instance.new("GetTextBoundsParams")
	params.Text, params.Font, params.Size = object.ContentText, object.FontFace, object.TextSize
	params.Width = object.TextWrapped and math.max(size.X, 1) or 100000
	local ok, needed = pcall(TextService.GetTextBoundsAsync, TextService, params)
	return not ok or needed.X > size.X + 2 or needed.Y > size.Y * 1.25
end

local KEYBOARD = {
	"%f[%a]Shift%f[%A]",
	"%f[%a]SHIFT%f[%A]",
	"%f[%a]Ctrl%f[%A]",
	"%f[%a]CTRL%f[%A]",
	"%f[%a]WASD%f[%A]",
	"%[%u%]",
	"%(%u%)",
	"%f[%a][Pp]ress %u%f[%A]",
	"%f[%a][Hh]old %u%f[%A]",
	"[Ss]pacebar",
	"%f[%a]SPACE%f[%A]",
}

local buttons = {}

local function inspect(object, root, space)
	local position, size = object.AbsolutePosition, object.AbsoluteSize
	local k = space.scale
	local box = rect(space.x + position.X * k, space.y + position.Y * k, size.X * k, size.Y * k)
	if box.r - box.x < 1 or box.b - box.y < 1 then
		return
	end
	local shown, cutBy = box, nil
	local above = object.Parent
	while above and above ~= root do
		if above:IsA("GuiObject") and (above.ClipsDescendants or above:IsA("ScrollingFrame")) then
			local p, s = above.AbsolutePosition, above.AbsoluteSize
			local window = rect(space.x + p.X * k, space.y + p.Y * k, s.X * k, s.Y * k)
			local cutX = box.x < window.x - 2 or box.r > window.r + 2
			local cutY = box.y < window.y - 2 or box.b > window.b + 2
			if above:IsA("ScrollingFrame") then
				cutX = cutX and above.AbsoluteCanvasSize.X <= above.AbsoluteWindowSize.X + 2
				cutY = cutY and above.AbsoluteCanvasSize.Y <= above.AbsoluteWindowSize.Y + 2
			end
			cutBy = cutBy or ((cutX or cutY) and above or nil)
			shown = shown and cross(shown, window)
		end
		above = above.Parent
	end
	if not shown then
		return
	end
	local flat = root:IsA("ScreenGui")
	if flat then
		if not cross(shown, screen) then
			return
		end
		-- Skip what an opaque panel drawn above it hides.
		local cx, cy = (shown.x + shown.r) / 2 - inset.X, (shown.y + shown.b) / 2 - inset.Y
		for _, top in playerGui:GetGuiObjectsAtPosition(cx, cy) do
			if top == object or top:IsDescendantOf(object) then
				break
			end
			if not object:IsDescendantOf(top) and top.BackgroundTransparency < 0.3 and not top:IsA("GuiButton") then
				return
			end
		end
	end

	local text = textOf(object)
	if text then
		local scale = uiScale(object, root)
		local drawn = (object.TextScaled and scaledSize(object, scale) or object.TextSize) * scale * k
		local quoted = string.format("%q", (text:sub(1, 30):gsub("%c", " ")))
		if space.inUse and drawn < MIN_TEXT - 0.5 and text:match("%w%w") then
			add(40 - drawn / 100, object, string.format("text %s is %.0f px, under %d", quoted, drawn, MIN_TEXT))
		end
		if overflows(object, scale) then
			add(60, object, string.format("text %s doesn't fit its %.0fx%.0f box", quoted, size.X * k, size.Y * k))
		elseif cutBy then
			add(59, object, string.format("text %s is cut by %s", quoted, cutBy.Name))
		end
		local boxes = missing(text, object.FontFace)
		if #boxes > 0 then
			add(
				90,
				object,
				string.format("the font can't draw %s in %s, so it shows as boxes", table.concat(boxes, " "), quoted)
			)
		end
		if phone then
			for _, pattern in KEYBOARD do
				if text:match(pattern) then
					add(50, object, string.format("text %s names a keyboard key on a phone", quoted))
					break
				end
			end
		end
	end

	if object:IsA("GuiButton") and object.Interactable then
		local short = math.min(box.r - box.x, box.b - box.y)
		if phone and space.inUse and short < 43.5 then
			add(30 - short / 100, object, string.format("button is %.0f px on its short side, under 44", short))
		end
		table.insert(buttons, { object = object, box = shown, root = flat and playerGui or root })
	end

	local huge = box.r - box.x >= view.X * 0.9 and box.b - box.y >= view.Y * 0.8
	if flat and not huge and painted(object) then
		local out = math.max(-shown.x, -shown.y, shown.r - view.X, shown.b - view.Y)
		if out > 2 then
			add(65, object, string.format("is %.0f px outside the screen", out))
		end
		for _, zone in reserved do
			local c = cross(shown, zone.area)
			if c and c.r - c.x > 4 and c.b - c.y > 4 then
				add(70, object, string.format("is under %s by %.0fx%.0f px", zone.name, c.r - c.x, c.b - c.y))
				break
			end
		end
	end
end

local function walk(object, root, space)
	for _, child in object:GetChildren() do
		if child:IsA("GuiObject") then
			if child.Visible and not (child:IsA("CanvasGroup") and child.GroupTransparency >= 0.95) then
				inspect(child, root, space)
				walk(child, root, space)
			end
		elseif child:IsA("Folder") then
			walk(child, root, space)
		end
	end
end
