--!strict

-- The interface kit: ready parts that are right on desktop and phone. Read
-- docs/ui.md before building any interface.

local Bar = require(script.Bar)
local Button = require(script.Button)
local Hud = require(script.Hud)
local Icon = require(script.Icon)
local List = require(script.List)
local Row = require(script.Row)
local Screen = require(script.Screen)
local Slots = require(script.Slots)
local Tabs = require(script.Tabs)
local Text = require(script.Text)
local Toast = require(script.Toast)
local Window = require(script.Window)

export type IconName = Icon.Name
export type Item = Slots.Item

local UI = {
	screen = Screen,
	window = Window,
	hud = Hud,
	button = Button.new,
	row = Row,
	slots = Slots,
	bar = Bar,
	tabs = Tabs,
	list = List,
	text = Text,
	icon = Icon,
	toast = Toast.show,
}

return UI
