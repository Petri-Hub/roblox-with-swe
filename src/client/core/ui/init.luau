--!strict

-- The interface kit: ready parts that are right on desktop and phone. Read
-- docs/ui.md before building any interface.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Action = require(script.Action)
local Bar = require(script.Bar)
local Button = require(script.Button)
local Each = require(script.Each)
local Hud = require(script.Hud)
local Icon = require(script.Icon)
local Icons = require(script.Icons)
local List = require(script.List)
local Modal = require(script.Modal)
local Row = require(script.Row)
local Screen = require(script.Screen)
local Skins = require(script.Skin)
local Slots = require(script.Slots)
local Tabs = require(script.Tabs)
local Text = require(script.Text)
local Toast = require(script.Toast)
local Window = require(script.Window)
local Wrap = require(script.Wrap)

local Shared = ReplicatedStorage.Shared.core.ui
local Groups = require(Shared.Groups)
local Parts = require(Shared.Parts)
local Roots = require(Shared.Roots)
local Types = require(Shared.Types)

export type Skin = Types.Skin
export type SkinSpec = Types.SkinSpec
export type Tokens = Types.Tokens
export type Look = Types.Look
export type Style = Types.Style
export type Styles = Types.Styles
export type Canvas = Types.Canvas
export type State = Types.State
export type Icon = Types.Icon
export type Kind = Parts.Kind
export type Item = Groups.Item

export type ButtonProps = Parts.ButtonProps
export type Button = Parts.Button
export type RowProps = Parts.RowProps
export type Row = Parts.Row
export type TextProps = Parts.TextProps
export type Text = Parts.Text
export type IconProps = Parts.IconProps
export type IconPart = Parts.IconPart
export type BarProps = Parts.BarProps
export type Bar = Parts.Bar
export type SlotsProps = Groups.SlotsProps
export type Slots = Groups.Slots
export type TabsProps = Groups.TabsProps
export type Tabs = Groups.Tabs
export type ListProps = Groups.ListProps
export type List = Groups.List
export type EachProps<T, P, H> = Groups.EachProps<T, P, H>
export type Each<T> = Groups.Each<T>
export type ScreenProps = Roots.ScreenProps
export type Screen = Roots.Screen
export type WindowProps = Roots.WindowProps
export type Window = Roots.Window
export type HudProps = Roots.HudProps
export type Hud = Roots.Hud
export type ToastProps = Roots.ToastProps
export type WrapProps = Roots.WrapProps
export type Wrapped = Roots.Wrapped
export type ActionButton = Action.Button

local UI = {
	screen = Screen,
	window = Window,
	hud = Hud,
	toast = Toast,
	wrap = Wrap,
	action = Action,
	button = Button,
	row = Row,
	text = Text,
	icon = Icon,
	bar = Bar,
	slots = Slots,
	tabs = Tabs,
	list = List,
	each = Each,
	skin = Skins.make,
	setSkin = Skins.set, -- redraws what already exists
	addIcons = Icons.add,
	screenOpen = function(): boolean
		return Modal.gui() ~= nil
	end,
}

return UI
