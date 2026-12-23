--!strict

-- A place at an edge of the screen for small, permanent information, clear of
-- Roblox's own buttons, chat, thumbstick and jump button. It hides while a
-- screen or window is open.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Base = require(script.Parent.Base)
local Box = require(script.Parent.Box)
local Modal = require(script.Parent.Modal)
local Skin = require(script.Parent.Skin)
local Viewport = require(script.Parent.Viewport)
local Roots = require(ReplicatedStorage.Shared.core.ui.Roots)
local States = require(ReplicatedStorage.Shared.core.ui.States)

local EDGE = 10

-- Roblox's chat covers this much of the left, so `top` stays beside it.
local function chat(width: number): number
	return math.min(width * 0.4, 560)
end

local function hud(options: Roots.HudProps): Roots.Hud
	local props: any = table.clone(options :: any)
	local place: Roots.HudPlace = props.place
	local gui = Instance.new("ScreenGui")
	gui.Name = props.name or `Hud_{place}`
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	Skin.give(gui, props.skin)

	local holder = Base.frame(gui, "Holder")
	local scale = Instance.new("UIScale")
	scale.Parent = holder
	local box = Box.new(holder)
	local body = box.content
	Base.pad(body, 10, 0)
	Base.stack(body, Enum.FillDirection.Vertical, 6)
	local fit = Box.fit(holder, body)
	local width = 240

	local open = false
	local function show()
		gui.Enabled = not open and props.visible ~= false
	end

	local function draw()
		local skin = Skin.of(holder)
		box.apply(skin, Box.style(skin, { "hud" }, props.look))
		box.paint(States.rest)
		fit(8, 0, UDim.new(0, width))
		show()
	end

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	Viewport.watch(gui, function(size)
		scale.Scale = size.scale
		width = 240
		if place == "top" then
			width = math.clamp((size.width - 2 * chat(size.width)) / size.scale - 4, 130, 300)
			holder.AnchorPoint = Vector2.new(0.5, 0)
			holder.Position = UDim2.new(0.5, 0, 0, EDGE)
		elseif place == "topRight" then
			width = 190
			holder.AnchorPoint = Vector2.new(1, 0)
			holder.Position = UDim2.new(1, -EDGE, 0, EDGE)
		else
			holder.AnchorPoint = Vector2.new(0.5, 1)
			holder.Position = UDim2.new(0.5, 0, 1, -EDGE)
		end
		fit(8, 0, UDim.new(0, width))
	end)
	Skin.watch(holder, draw)
	Modal.watch(gui, function(now)
		open = now
		show()
	end)

	return {
		instance = gui,
		body = body,
		set = function(change: Roots.HudChange)
			local given = change :: any
			Base.change(props, given)
			if given.skin then
				Skin.give(gui, given.skin)
			end
			draw()
		end,
		destroy = function()
			gui:Destroy()
		end,
	}
end

return hud
