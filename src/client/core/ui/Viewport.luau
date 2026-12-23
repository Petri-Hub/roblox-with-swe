--!strict

-- The screen the interface has to fit, and how much to enlarge it there.

local GuiService = game:GetService("GuiService")
local Workspace = game:GetService("Workspace")

local Viewport = {}

export type Size = {
	width: number,
	height: number, -- below Roblox's top bar
	top: number, -- the height of Roblox's top bar
	scale: number, -- 1 on a phone, up to 1.5 on a large screen
}

function Viewport.scale(height: number): number
	return math.clamp(height / 420, 1, 1.5)
end

local function read(camera: Camera): Size
	local top = GuiService:GetGuiInset().Y
	local view = camera.ViewportSize
	local height = view.Y - top
	return { width = view.X, height = height, top = top, scale = Viewport.scale(height) }
end

-- Calls `apply` now and again whenever the screen changes, until `instance` goes.
function Viewport.watch(instance: Instance, apply: (size: Size) -> ())
	local camera = Workspace.CurrentCamera :: Camera
	local function update()
		apply(read(camera))
	end
	local view = camera:GetPropertyChangedSignal("ViewportSize"):Connect(update)
	local bar = GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(update)
	instance.Destroying:Connect(function()
		view:Disconnect()
		bar:Disconnect()
	end)
	update()
end

function Viewport.read(): Size
	return read(Workspace.CurrentCamera :: Camera)
end

return Viewport
