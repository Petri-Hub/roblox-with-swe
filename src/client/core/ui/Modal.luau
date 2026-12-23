--!strict

-- What an open screen or window does to the player: one at a time, no walking,
-- no other prompts, closed by a key or by dying, and buttons reachable with the
-- arrows. Closing puts everything back.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local StarterGui = game:GetService("StarterGui")

local Cursor = require(script.Parent.Cursor)
local Sound = require(script.Parent.Sound)

export type Spec = {
	gui: Instance,
	close: () -> (),
	message: (text: string, color: Color3, seconds: number) -> (),
}

local ACTION = "UIModal"
local CLOSE = { [Enum.KeyCode.Q] = true, [Enum.KeyCode.Backspace] = true, [Enum.KeyCode.ButtonB] = true }
local PRESS = { [Enum.KeyCode.Return] = true, [Enum.KeyCode.Space] = true, [Enum.KeyCode.ButtonA] = true }

local Modal = {}

local current: Spec? = nil
local chat = true -- whether the chat was on before something opened
local connections: { RBXScriptConnection } = {}
local watchers: { (open: boolean) -> () } = {}

local function announce()
	for _, watcher in watchers do
		watcher(current ~= nil)
	end
end

-- Tells `watcher` when a screen or window opens or closes.
function Modal.watch(watcher: (open: boolean) -> ())
	table.insert(watchers, watcher)
	watcher(current ~= nil)
end

function Modal.message(text: string, color: Color3, seconds: number): boolean
	if not current then
		return false
	end
	current.message(text, color, seconds)
	return true
end

local function release()
	current = nil
	ContextActionService:UnbindAction(ACTION)
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	Cursor.clear()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, chat)
	ProximityPromptService.Enabled = true
	GuiService.TouchControlsEnabled = true
	announce()
end

local function input(_: string, state: Enum.UserInputState, object: InputObject): Enum.ContextActionResult
	local open = current
	if open and state == Enum.UserInputState.Begin then
		local key = object.KeyCode
		if CLOSE[key] then
			open.close()
		elseif PRESS[key] then
			Cursor.press()
		else
			Cursor.move(open.gui, key)
		end
	end
	return Enum.ContextActionResult.Sink
end

-- `spec.close` must call Modal.close.
function Modal.open(spec: Spec)
	if current then
		current.close()
	end
	current = spec
	Sound.play("open")
	chat = StarterGui:GetCoreGuiEnabled(Enum.CoreGuiType.Chat)
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, false) -- it would cover the title
	ProximityPromptService.Enabled = false
	GuiService.TouchControlsEnabled = false

	local keys: { Enum.KeyCode } = {}
	for key in CLOSE do
		table.insert(keys, key)
	end
	for key in PRESS do
		table.insert(keys, key)
	end
	for key in Cursor.directions do
		table.insert(keys, key)
	end
	-- Sinking the movement keys is what keeps the player standing still.
	ContextActionService:BindActionAtPriority(
		ACTION,
		input,
		false,
		Enum.ContextActionPriority.High.Value + 1,
		table.unpack(keys)
	)

	local player = Players.LocalPlayer
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid:Move(Vector3.zero)
		table.insert(connections, humanoid.Died:Connect(spec.close))
	end
	table.insert(
		connections,
		player.CharacterRemoving:Connect(function()
			spec.close()
		end)
	)
	announce()
end

function Modal.close(spec: Spec)
	if current == spec then
		release()
		Sound.play("close")
	end
end

return Modal
