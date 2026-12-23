--!strict

-- What holds parts, toasts, and `wrap` for what a game draws itself.

local Types = require(script.Parent.Types)

type NoSuchOption = Types.NoSuchOption
type Maybe<T> = Types.Maybe<T>
type Handler<Part> = Types.Handler<Part>
type Style = Types.Style

export type ScreenProps = {
	part: BasePart, -- the screen is its Front face; 16 by 9 reads best, such as 8 x 4.5 studs
	title: string,
	hint: Maybe<string>,
	prompt: Maybe<string>, -- adds a ProximityPrompt that opens the screen
	header: Types.Piece, -- adds parts at the right of the title
	skin: Types.Skin?,
	look: Maybe<Style>,
	onOpen: Handler<Screen>,
	onClose: Handler<Screen>,
	name: string?,
	[string]: NoSuchOption,
}
export type ScreenChange = {
	title: string?,
	hint: Maybe<string>,
	skin: Types.Skin?,
	look: Maybe<Style>,
	onOpen: Handler<Screen>,
	onClose: Handler<Screen>,
	[string]: NoSuchOption,
}
export type Screen = {
	instance: SurfaceGui,
	body: Frame,
	open: () -> (),
	close: () -> (),
	isOpen: () -> boolean,
	set: (change: ScreenChange) -> (),
	destroy: () -> (),
}

export type WindowProps = {
	title: string,
	hint: Maybe<string>,
	header: Types.Piece,
	skin: Types.Skin?,
	look: Maybe<Style>,
	onOpen: Handler<Window>,
	onClose: Handler<Window>,
	name: string?,
	[string]: NoSuchOption,
}
export type WindowChange = {
	title: string?,
	hint: Maybe<string>,
	skin: Types.Skin?,
	look: Maybe<Style>,
	onOpen: Handler<Window>,
	onClose: Handler<Window>,
	[string]: NoSuchOption,
}
export type Window = {
	instance: ScreenGui,
	body: Frame,
	open: () -> (),
	close: () -> (),
	isOpen: () -> boolean,
	set: (change: WindowChange) -> (),
	destroy: () -> (),
}

export type HudPlace = "top" | "topRight" | "bottom"
export type HudProps = {
	place: HudPlace,
	visible: boolean?,
	skin: Types.Skin?,
	look: Maybe<Style>,
	name: string?,
	[string]: NoSuchOption,
}
export type HudChange = {
	visible: boolean?,
	skin: Types.Skin?,
	look: Maybe<Style>,
	[string]: NoSuchOption,
}
export type Hud = {
	instance: ScreenGui,
	body: Frame,
	set: (change: HudChange) -> (),
	destroy: () -> (),
}

export type ToastProps = {
	text: string,
	good: boolean,
	silent: boolean?,
	[string]: NoSuchOption,
}
export type WrapProps = {
	instance: GuiObject, -- made, placed and drawn by the game
	draw: Maybe<(state: Types.State) -> ()>, -- runs now and on every change of state
	disabled: Maybe<string>,
	selected: boolean?,
	sound: Maybe<string>,
	onClick: Handler<Wrapped>,
	onHover: Handler<Wrapped>,
	onLeave: Handler<Wrapped>,
	onPress: Handler<Wrapped>,
	onRelease: Handler<Wrapped>,
	onFocus: Handler<Wrapped>,
	onBlur: Handler<Wrapped>,
	onDeny: Handler<Wrapped>,
	[string]: NoSuchOption,
}
export type WrapChange = {
	draw: Maybe<(state: Types.State) -> ()>, -- runs now and on every change of state
	disabled: Maybe<string>,
	selected: boolean?,
	sound: Maybe<string>,
	onClick: Handler<Wrapped>,
	onHover: Handler<Wrapped>,
	onLeave: Handler<Wrapped>,
	onPress: Handler<Wrapped>,
	onRelease: Handler<Wrapped>,
	onFocus: Handler<Wrapped>,
	onBlur: Handler<Wrapped>,
	onDeny: Handler<Wrapped>,
	[string]: NoSuchOption,
}
export type Wrapped = {
	instance: GuiObject,
	button: GuiButton, -- what takes the click: the instance, or an area over it
	set: (change: WrapChange) -> (),
	state: () -> Types.State,
	destroy: () -> (),
}

export type Makers = {
	screen: (props: ScreenProps) -> Screen,
	window: (props: WindowProps) -> Window,
	hud: (props: HudProps) -> Hud,
	toast: (props: ToastProps) -> (),
	wrap: (props: WrapProps) -> Wrapped,
}

return {}
