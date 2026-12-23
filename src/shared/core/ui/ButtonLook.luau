--!strict

-- How one action button looks and which keys press it. Every field is optional:
-- a feature fills the rest from its defaults. A server sends one to clients as
-- the attributes of an instance (`write`, then `read`).

export type ButtonLook = {
	label: string?,
	icon: string?, -- a kit name, a Lucide name or an asset id
	key: Enum.KeyCode?,
	pad: Enum.KeyCode?,
	color: Color3?,
	at: Vector2?, -- the button's center, in pixels left of and above the bottom right corner
	-- what a player without a touch screen sees; "hint" when absent
	keyboard: ("hint" | "button" | "none")?,
}

local Look = {}

function Look.merge(defaults: ButtonLook, chosen: ButtonLook?): ButtonLook
	local look = table.clone(defaults)
	if chosen then
		look.label = chosen.label or look.label
		look.icon = chosen.icon or look.icon
		look.key = chosen.key or look.key
		look.pad = chosen.pad or look.pad
		look.color = chosen.color or look.color
		look.at = chosen.at or look.at
		look.keyboard = chosen.keyboard or look.keyboard
	end
	return look
end

function Look.write(instance: Instance, look: ButtonLook)
	instance:SetAttribute("Label", look.label)
	instance:SetAttribute("Icon", look.icon)
	instance:SetAttribute("Key", look.key and look.key.Name)
	instance:SetAttribute("Pad", look.pad and look.pad.Name)
	instance:SetAttribute("Color", look.color)
	instance:SetAttribute("At", look.at)
	instance:SetAttribute("Keyboard", look.keyboard)
end

local function keyCode(name: unknown): Enum.KeyCode?
	for _, code in Enum.KeyCode:GetEnumItems() do
		if code.Name == name then
			return code
		end
	end
	return nil
end

function Look.read(instance: Instance): ButtonLook
	return {
		label = instance:GetAttribute("Label") :: string?,
		icon = instance:GetAttribute("Icon") :: string?,
		key = keyCode(instance:GetAttribute("Key")),
		pad = keyCode(instance:GetAttribute("Pad")),
		color = instance:GetAttribute("Color") :: Color3?,
		at = instance:GetAttribute("At") :: Vector2?,
		keyboard = instance:GetAttribute("Keyboard") :: any,
	}
end

return Look
