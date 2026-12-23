--!strict

-- A full interface on a part in the world. Opening it turns the camera to face
-- the part's front so the screen fills the view, on any device.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Base = require(script.Parent.Base)
local Modal = require(script.Parent.Modal)
local Panel = require(script.Parent.Panel)
local Press = require(script.Parent.Press)
local Skin = require(script.Parent.Skin)
local Viewport = require(script.Parent.Viewport)
local Roots = require(ReplicatedStorage.Shared.core.ui.Roots)

local FOV = 50
local MARGIN = 6
local STEP = "UIHideBody"
local GLASS = 0.5 -- studs from the camera to the glass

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

local function aim(part: BasePart, camera: Camera, seconds: number): (Tween, CFrame)
	local size = Viewport.read()
	local half = math.tan(math.rad(FOV / 2))
	local distance = part.Size.Y / 2 / half * camera.ViewportSize.Y / drawn(part, size).Y
	-- Look a little above the middle, so the screen sits below Roblox's top bar.
	local lift = size.top / camera.ViewportSize.Y * distance * half
	local face = part.CFrame
	local target = face.Position + face.UpVector * lift
	local goal = CFrame.lookAt(target + face.LookVector * (distance + part.Size.Z / 2), target)
	local tween =
		TweenService:Create(camera, TweenInfo.new(seconds, Enum.EasingStyle.Quad), { CFrame = goal, FieldOfView = FOV })
	tween:Play()
	return tween, goal
end

-- Whatever stands between the camera and a part takes the clicks meant for its screen,
-- the player's own hidden body most of all. So an open screen is drawn on a small copy of
-- the part held right before the camera, which looks the same from there.
local function holdUp(glass: BasePart, part: BasePart, goal: CFrame)
	local distance = (part.Position - goal.Position).Magnitude - part.Size.Z / 2
	local scale = math.min(1, GLASS / distance)
	glass.Size = part.Size * scale
	glass.CFrame = part.CFrame.Rotation + goal.Position:Lerp(part.Position, scale)
end

local function screen(options: Roots.ScreenProps): Roots.Screen
	local props: any = table.clone(options :: any)
	local part: BasePart = props.part
	part.CanQuery = true -- or its buttons can't be clicked

	local gui = Instance.new("SurfaceGui")
	gui.Name = props.name or `Screen_{props.title}`
	gui.Adornee = part
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.LightInfluence = 0
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ResetOnSpawn = false
	gui.MaxDistance = 100
	gui.Active = false
	Skin.give(gui, props.skin)

	local close: () -> ()
	local panel = Panel(gui, props, function()
		close()
	end)

	-- One logical pixel per canvas pixel, so text and buttons keep their size.
	Viewport.watch(gui, function(size)
		local pixels = drawn(part, size)
		gui.CanvasSize = pixels / Viewport.scale(pixels.Y)
	end)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local self = {} :: any
	local isOpen = false
	local previousFov = 70
	local connections: { RBXScriptConnection } = {}
	local prompt: ProximityPrompt? = nil
	local spec: Modal.Spec
	local glass = Instance.new("Part")
	glass.Name = "ScreenGlass"
	glass.Anchored = true
	glass.CanCollide = false
	glass.CanTouch = false
	glass.CastShadow = false
	glass.Transparency = 1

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
		gui.Adornee = part
		glass.Parent = nil
		panel.setOpen(false)
		local camera = Workspace.CurrentCamera
		if camera then
			camera.CameraType = Enum.CameraType.Custom
			camera.FieldOfView = previousFov
		end
		Modal.close(spec)
		Press.release(gui)
		Base.call(props.onClose, self)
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
		local function face(seconds: number)
			local tween, goal = aim(part, camera, seconds)
			table.insert(
				connections,
				tween.Completed:Connect(function(state)
					if state == Enum.PlaybackState.Completed then
						holdUp(glass, part, goal)
						glass.Parent = camera
						gui.Adornee = glass
					end
				end)
			)
		end
		face(Skin.of(gui).motion.open)
		table.insert(
			connections,
			camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
				face(0)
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
		Base.call(props.onOpen, self)
	end

	if props.prompt then
		local made = Instance.new("ProximityPrompt")
		made.ObjectText = props.prompt
		made.ActionText = "Use"
		made.MaxActivationDistance = 10
		made.RequiresLineOfSight = false
		made.Parent = part
		made.Triggered:Connect(open)
		prompt = made
	end

	Base.onDestroy(gui, function()
		close()
		if prompt then
			prompt:Destroy()
		end
	end)

	self.instance = gui
	self.body = panel.body
	self.open = open
	self.close = close
	self.isOpen = function()
		return isOpen
	end
	self.set = function(change: Roots.ScreenChange)
		local given = change :: any
		Base.change(props, given)
		if given.skin then
			Skin.give(gui, given.skin)
		end
		panel.set(given)
	end
	self.destroy = function()
		close()
		glass:Destroy()
		gui:Destroy()
	end
	return self
end

return screen
