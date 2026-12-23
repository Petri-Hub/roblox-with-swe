--!strict

-- What each part takes and returns. `XProps` makes a part; `XChange` is what its `set` takes.

local Types = require(script.Parent.Types)

type NoSuchOption = Types.NoSuchOption
type Maybe<T> = Types.Maybe<T>
type Handler<Part> = Types.Handler<Part>
type Piece = Types.Piece
type Icon = Types.Icon
type State = Types.State
type Style = Types.Style

export type Kind = "primary" | "normal" | "danger"
export type TextKind = "title" | "heading" | "body" | "muted" | "value"

export type ButtonProps = {
	parent: Instance,
	text: string,
	onClick: ((self: Button) -> ()) | (() -> ()),
	kind: Kind?,
	icon: Maybe<Icon>,
	disabled: Maybe<string>, -- why it can't be done now; shown on the button
	-- presses it too, and is shown beside the text to keyboard players. For a HUD
	-- button: in first person the mouse is locked and can't click it
	key: Enum.KeyCode?,
	selected: boolean?,
	sound: Maybe<string>, -- instead of the skin's click
	before: Piece,
	after: Piece,
	content: Piece, -- content replaces the icon and the text
	onHover: Handler<Button>,
	onLeave: Handler<Button>,
	onPress: Handler<Button>,
	onRelease: Handler<Button>,
	onFocus: Handler<Button>,
	onBlur: Handler<Button>,
	onDeny: Handler<Button>,
	name: string?,
	order: number?,
	visible: boolean?,
	size: UDim2?,
	look: Maybe<Style>,
	[string]: NoSuchOption,
}
export type ButtonChange = {
	text: string?,
	onClick: Handler<Button>,
	kind: Kind?,
	icon: Maybe<Icon>,
	disabled: Maybe<string>,
	selected: boolean?,
	sound: Maybe<string>,
	before: Piece,
	after: Piece,
	content: Piece,
	onHover: Handler<Button>,
	onLeave: Handler<Button>,
	onPress: Handler<Button>,
	onRelease: Handler<Button>,
	onFocus: Handler<Button>,
	onBlur: Handler<Button>,
	onDeny: Handler<Button>,
	order: number?,
	visible: boolean?,
	size: UDim2?,
	look: Maybe<Style>,
	[string]: NoSuchOption,
}
export type Button = {
	instance: TextButton,
	set: (change: ButtonChange) -> (),
	state: () -> State,
	destroy: () -> (),
}

export type RowButton = {
	text: string,
	onClick: ((self: Button) -> ()) | (() -> ()),
	kind: Kind?,
	icon: Maybe<Icon>,
	disabled: Maybe<string>,
	onHover: Handler<Button>,
	onLeave: Handler<Button>,
	name: string?,
	look: Maybe<Style>,
	[string]: NoSuchOption,
}
export type RowProps = {
	parent: Instance,
	title: string,
	subtitle: Maybe<string>,
	icon: Maybe<Icon>,
	right: Maybe<string>,
	button: Maybe<RowButton>, -- a short value or a button on the right
	disabled: Maybe<string>,
	selected: boolean?,
	before: Piece,
	after: Piece,
	below: Piece,
	onClick: Handler<Row>, -- makes the whole row a button
	onHover: Handler<Row>,
	onLeave: Handler<Row>,
	onPress: Handler<Row>,
	onRelease: Handler<Row>,
	onFocus: Handler<Row>,
	onBlur: Handler<Row>,
	onDeny: Handler<Row>,
	name: string?,
	order: number?,
	visible: boolean?,
	size: UDim2?,
	look: Maybe<Style>,
	[string]: NoSuchOption,
}
export type RowChange = {
	title: string?,
	subtitle: Maybe<string>,
	icon: Maybe<Icon>,
	right: Maybe<string>,
	button: Maybe<RowButton>,
	disabled: Maybe<string>,
	selected: boolean?,
	before: Piece,
	after: Piece,
	below: Piece,
	onClick: Handler<Row>,
	onHover: Handler<Row>,
	onLeave: Handler<Row>,
	onPress: Handler<Row>,
	onRelease: Handler<Row>,
	onFocus: Handler<Row>,
	onBlur: Handler<Row>,
	onDeny: Handler<Row>,
	order: number?,
	visible: boolean?,
	size: UDim2?,
	look: Maybe<Style>,
	[string]: NoSuchOption,
}
export type Row = {
	instance: TextButton,
	button: Button?,
	set: (change: RowChange) -> (),
	state: () -> State,
	destroy: () -> (),
}

export type TextProps = {
	parent: Instance,
	text: string,
	kind: TextKind?,
	color: Maybe<Color3>,
	align: Enum.TextXAlignment?,
	onHover: Handler<Text>,
	onLeave: Handler<Text>,
	name: string?,
	order: number?,
	visible: boolean?,
	size: UDim2?,
	look: Maybe<Style>,
	[string]: NoSuchOption,
}
export type TextChange = {
	text: string?,
	kind: TextKind?,
	color: Maybe<Color3>,
	align: Enum.TextXAlignment?,
	onHover: Handler<Text>,
	onLeave: Handler<Text>,
	order: number?,
	visible: boolean?,
	size: UDim2?,
	look: Maybe<Style>,
	[string]: NoSuchOption,
}
export type Text = {
	instance: TextLabel,
	set: (change: TextChange) -> (),
	destroy: () -> (),
}

export type IconProps = {
	parent: Instance,
	icon: Icon,
	size: number?,
	color: Maybe<Color3>,
	name: string?,
	order: number?,
	visible: boolean?,
	[string]: NoSuchOption,
}
export type IconChange = {
	icon: Icon?,
	size: number?,
	color: Maybe<Color3>,
	order: number?,
	visible: boolean?,
	[string]: NoSuchOption,
}
export type IconPart = {
	instance: ImageLabel,
	set: (change: IconChange) -> (),
	destroy: () -> (),
}

export type BarProps = {
	parent: Instance,
	label: string,
	value: number, -- 0 to 1
	text: Maybe<string>,
	icon: Maybe<Icon>,
	color: Maybe<Color3>,
	onHover: Handler<Bar>,
	onLeave: Handler<Bar>,
	name: string?,
	order: number?,
	visible: boolean?,
	size: UDim2?,
	look: Maybe<Style>,
	[string]: NoSuchOption,
}
export type BarChange = {
	label: string?,
	value: number?,
	text: Maybe<string>,
	icon: Maybe<Icon>,
	color: Maybe<Color3>,
	onHover: Handler<Bar>,
	onLeave: Handler<Bar>,
	order: number?,
	visible: boolean?,
	size: UDim2?,
	look: Maybe<Style>,
	[string]: NoSuchOption,
}
export type Bar = {
	instance: Frame,
	set: (change: BarChange) -> (),
	destroy: () -> (),
}

export type Makers = {
	button: (props: ButtonProps) -> Button,
	row: (props: RowProps) -> Row,
	text: (props: TextProps) -> Text,
	icon: (props: IconProps) -> IconPart,
	bar: (props: BarProps) -> Bar,
}

return {}
