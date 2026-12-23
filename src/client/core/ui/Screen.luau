--!strict

-- A full interface on a part in the world. Opening it turns the camera to face
-- the part's front so the screen fills the view, on any device.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Modal = require(script.Parent.Modal)
local Panel = require(script.Parent.Panel)
local Viewport = require(script.Parent.Viewport)

export type Options = {
	part: BasePart, -- the screen is its Front face; 16 by 9 reads best, such as 8 x 4.5 studs
	title: string,
	hint: string?,
	prompt: string?, -- adds a ProximityPrompt with this name that opens the screen
}

export type Screen = {
	instance: SurfaceGui,
	body: Frame,
	setTitle: (title: string) -> (),
	open: () -> (),
	close: () -> (),
	isOpen: () -> boolean,
}

local FOV = 50
local MARGIN = 6
local STEP = "UIHideBody"

local function hideBody(transparency: number)
	local character = Players.LocalPlayer.Character
	for _, part in if character then character:GetDescendants() else {} do
		if part:IsA("BasePart") then
			part.LocalTransparencyModifier = transparency
		end
		if part:IsA("Decal") then
			part.LocalTransparencyModifier = transparency
		end
	end
end

-- How big the screen is drawn when the camera faces it, in pixels.
local function drawn(part: BasePart, size: Viewport.Size): Vector2
	local aspect = part.Size.X / part.Size.Y
	local height = math.min(size.height - 2 * MARGIN, (size.width - 2 * MARGIN) / aspect, 660)
	return Vector2.new(height * aspect, height)
end

local function aim(part: BasePart, camera: Camera, seconds: number)
	local size = Viewport.read()
	local half = math.tan(math.rad(FOV / 2))
	local distance = part.Size.Y / 2 / half * camera.ViewportSize.Y / drawn(part, size).Y
	-- Look a little above the middle, so the screen sits below Roblox's top bar.
	local lift = size.top / camera.ViewportSize.Y * distance * half
	local face = part.CFrame
	local target = face.Position + face.UpVector * lift
	local goal = CFrame.lookAt(target + face.LookVector * (distance + part.Size.Z / 2), target)
	TweenService:Create(camera, TweenInfo.new(seconds, Enum.EasingStyle.Quad), { CFrame = goal, FieldOfView = FOV })
		:Play()
end

return function(options: Options): Screen
	local part = options.part
	part.CanQuery = true -- or its buttons can't be clicked

	local gui = Instance.new("SurfaceGui")
	gui.Name = `Screen_{options.title}`
	gui.Adornee = part
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.LightInfluence = 0
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ResetOnSpawn = false
	gui.MaxDistance = 100
	gui.Active = false

	local close: () -> ()
	local panel = Panel(gui, options.title, options.hint or "", function()
		close()
	end)

	-- One logical pixel per canvas pixel, so text and buttons keep their size.
	Viewport.watch(function(size)
		local pixels = drawn(part, size)
		gui.CanvasSize = pixels / Viewport.scale(pixels.Y)
	end)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local isOpen = false
	local previousFov = 70
	local connections: { RBXScriptConnection } = {}
	local spec: Modal.Spec

	close = function()
		if not isOpen then
			return
		end
		isOpen = false
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		RunService:UnbindFromRenderStep(STEP)
		hideBody(0)
		gui.Active = false
		gui.AlwaysOnTop = false
		panel.setOpen(false)
		local camera = Workspace.CurrentCamera
		if camera then
			camera.CameraType = Enum.CameraType.Custom
			camera.FieldOfView = previousFov
		end
		Modal.close(spec)
	end

	spec = { gui = gui :: Instance, close = close, message = panel.message }

	local function open()
		local camera = Workspace.CurrentCamera
		if isOpen or not camera or not part:IsDescendantOf(Workspace) then
			return
		end
		Modal.open(spec)
		isOpen = true
		previousFov = camera.FieldOfView
		gui.Active = true
		gui.AlwaysOnTop = true
		panel.setOpen(true)
		camera.CameraType = Enum.CameraType.Scriptable
		aim(part, camera, 0.35)
		table.insert(
			connections,
			camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
				aim(part, camera, 0)
			end)
		)
		table.insert(
			connections,
			part.AncestryChanged:Connect(function()
				if not part:IsDescendantOf(Workspace) then
					close()
				end
			end)
		)
		RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 1, function()
			hideBody(1)
		end)
	end

	if options.prompt then
		local prompt = Instance.new("ProximityPrompt")
		prompt.ObjectText = options.prompt
		prompt.ActionText = "Use"
		prompt.MaxActivationDistance = 10
		prompt.RequiresLineOfSight = false
		prompt.Parent = part
		prompt.Triggered:Connect(open)
	end

	return {
		instance = gui,
		body = panel.body,
		setTitle = panel.setTitle,
		open = open,
		close = close,
		isOpen = function()
			return isOpen
		end,
	}
end
