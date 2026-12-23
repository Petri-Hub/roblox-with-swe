--!strict

-- The parts that hold many: slots, tabs, lists and `each`.

local Types = require(script.Parent.Types)

type NoSuchOption = Types.NoSuchOption
type Maybe<T> = Types.Maybe<T>
type Icon = Types.Icon
type Style = Types.Style

type ItemHandler = Maybe<(item: Item, index: number) -> ()>

export type Item = {
	icon: Icon,
	name: string,
	amount: number?,
	selected: boolean?,
	disabled: Maybe<string>,
	[string]: NoSuchOption,
}
export type SlotsProps = {
	parent: Instance,
	items: { Item },
	capacity: number?, -- draws empty slots up to this many,
	onClick: ItemHandler,
	onHover: ItemHandler,
	onLeave: ItemHandler,
	name: string?,
	order: number?,
	visible: boolean?,
	look: Maybe<Style>,
	[string]: NoSuchOption,
}
export type SlotsChange = {
	items: { Item }?,
	capacity: number?, -- draws empty slots up to this many,
	onClick: ItemHandler,
	onHover: ItemHandler,
	onLeave: ItemHandler,
	order: number?,
	visible: boolean?,
	look: Maybe<Style>,
	[string]: NoSuchOption,
}
export type Slots = {
	instance: Frame,
	set: (change: SlotsChange) -> (),
	destroy: () -> (),
}

export type Tab = {
	name: string,
	icon: Maybe<Icon>,
	[string]: NoSuchOption,
}
export type TabsProps = {
	parent: Instance,
	tabs: { Tab },
	selected: string?,
	onChange: Maybe<(name: string) -> ()>,
	name: string?,
	order: number?,
	visible: boolean?,
	look: Maybe<Style>,
	[string]: NoSuchOption,
}
export type TabsChange = {
	selected: string?,
	onChange: Maybe<(name: string) -> ()>,
	order: number?,
	visible: boolean?,
	look: Maybe<Style>,
	[string]: NoSuchOption,
}
export type Tabs = {
	instance: Frame,
	pages: { [string]: Frame }, -- put each tab's parts in pages[name]
	selected: () -> string,
	set: (change: TabsChange) -> (),
	destroy: () -> (),
}

export type ListProps = {
	parent: Instance,
	name: string?,
	order: number?,
	visible: boolean?,
	[string]: NoSuchOption,
}
export type ListChange = {
	order: number?,
	visible: boolean?,
	[string]: NoSuchOption,
}
export type List = {
	instance: ScrollingFrame,
	body: ScrollingFrame,
	clear: () -> (),
	set: (change: ListChange) -> (),
	destroy: () -> (),
}

-- One part per item. `props` runs again on each `set`; a part whose key stays is kept, with its hover and focus.
export type EachProps<T, P, H> = {
	parent: Instance,
	items: { T },
	key: (item: T) -> string,
	part: (props: P) -> H,
	props: (item: T, parent: Instance, index: number) -> P,
	name: string?,
	order: number?,
	[string]: NoSuchOption,
}
export type Each<T> = {
	instance: Frame,
	set: (change: { items: { T }, [string]: NoSuchOption }) -> (),
	destroy: () -> (),
}

export type Makers = {
	slots: (props: SlotsProps) -> Slots,
	tabs: (props: TabsProps) -> Tabs,
	list: (props: ListProps) -> List,
	each: <T, P, H>(props: EachProps<T, P, H>) -> Each<T>,
}

return {}
