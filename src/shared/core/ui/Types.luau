--!strict

-- Looks, skins and events. `make typecheck` rejects an option that isn't listed, at its exact place.

export type NoSuchOption = "there is no option with this name"
export type Maybe<T> = (T | false)? -- false means none, also in `set`
export type Handler<Part> = ((self: Part) -> ()) | (() -> ()) | false | nil
export type Piece = Maybe<(parent: Frame) -> ()> -- fills a place inside a part
export type IconImage = { image: string, offset: Vector2?, size: Vector2?, pixelated: boolean?, [string]: NoSuchOption }
export type Icon = string | IconImage -- "medkit", any Lucide name, "rbxassetid://123", or a piece of a sheet
export type State = { hover: boolean, pressed: boolean, focused: boolean, selected: boolean, disabled: boolean }
export type NineSlice = {
	image: string,
	slice: Rect,
	scale: number?,
	tint: Color3?,
	pixelated: boolean?,
	[string]: NoSuchOption,
}
export type Look = {
	fill: Color3?,
	fillTransparency: number?,
	lighten: number?, -- 0.1 mixes white into the fill, -0.3 black
	line: Color3?,
	lineWidth: number?,
	radius: number?,
	image: NineSlice?,
	text: Color3?,
	font: Font?,
	textSize: number?,
	uppercase: boolean?,
	icon: Color3?, -- the text color when absent
	glow: Color3?, -- a soft halo around the letters
	offset: Vector2?, -- moves the drawing, never the area you tap
	scale: number?, -- grows the drawing, never the area you tap
	[string]: NoSuchOption,
}
export type Canvas = {
	instance: GuiObject,
	tokens: Tokens,
	back: Frame, -- behind the content; add instances here, the kit removes them
	front: Frame, -- in front of the content
	draw: (paint: (state: State, look: Look) -> ()) -> (), -- runs now and on every change of state
	tween: (object: Instance, goal: { [string]: any }) -> (), -- with the skin's motion
}
export type Decorate = (canvas: Canvas) -> () -- runs once for each skin
export type Style = {
	fill: Color3?,
	fillTransparency: number?,
	lighten: number?,
	line: Color3?,
	lineWidth: number?,
	radius: number?,
	image: NineSlice?,
	text: Color3?,
	font: Font?,
	textSize: number?,
	uppercase: boolean?,
	icon: Color3?,
	glow: Color3?,
	offset: Vector2?,
	scale: number?,
	selected: Look?, -- later ones win
	hover: Look?,
	focused: Look?,
	pressed: Look?,
	disabled: Look?,
	decorate: Maybe<Decorate>,
	[string]: NoSuchOption,
}
export type Tokens = {
	background: Color3,
	panel: Color3,
	raised: Color3,
	line: Color3,
	text: Color3,
	muted: Color3,
	accent: Color3,
	ink: Color3, -- text on the accent color
	good: Color3,
	bad: Color3,
	danger: Color3,
	heading: Font,
	body: Font,
	strong: Font,
	small: number,
	normal: number,
	title: number,
	gap: number,
	pad: number,
	radius: number,
	touch: number, -- the height of anything you tap
}
export type TokensChange = {
	background: Color3?,
	panel: Color3?,
	raised: Color3?,
	line: Color3?,
	text: Color3?,
	muted: Color3?,
	accent: Color3?,
	ink: Color3?,
	good: Color3?,
	bad: Color3?,
	danger: Color3?,
	heading: Font?,
	body: Font?,
	strong: Font?,
	small: number?,
	normal: number?,
	title: number?,
	gap: number?,
	pad: number?,
	radius: number?,
	touch: number?,
	[string]: NoSuchOption,
}
export type Styles = {
	button: Style?,
	primary: Style?, -- adds to button
	danger: Style?, -- adds to button
	row: Style?,
	clickable: Style?, -- adds to row
	tile: Style?,
	slot: Style?,
	emptySlot: Style?,
	tab: Style?,
	panel: Style?,
	header: Style?,
	footer: Style?,
	hud: Style?,
	toast: Style?,
	bar: Style?,
	track: Style?,
	fill: Style?,
	scroll: Style?,
	title: Style?,
	heading: Style?,
	body: Style?,
	muted: Style?,
	value: Style?,
	[string]: NoSuchOption,
}
export type Motion = { state: number?, open: number?, easing: Enum.EasingStyle?, [string]: NoSuchOption } -- seconds
export type Sounds = {
	hover: Maybe<string>,
	click: Maybe<string>,
	deny: Maybe<string>,
	change: Maybe<string>,
	open: Maybe<string>,
	close: Maybe<string>,
	good: Maybe<string>,
	bad: Maybe<string>,
	[string]: NoSuchOption,
}
export type SkinSpec = {
	name: string,
	from: Skin?, -- the skin this one changes; the kit's own when absent
	tokens: TokensChange?,
	styles: ((t: Tokens) -> Styles)?,
	motion: Motion?,
	sounds: Sounds?,
	icons: { [string]: Icon }?,
	[string]: NoSuchOption,
}
export type Skin = {
	name: string,
	tokens: Tokens,
	styles: { [string]: Style },
	layers: { (t: Tokens) -> Styles },
	motion: { state: number, open: number, easing: Enum.EasingStyle },
	sounds: { [string]: string | false },
	icons: { [string]: Icon },
}

return {}
