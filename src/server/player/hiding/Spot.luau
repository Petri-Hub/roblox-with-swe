--!strict

-- Where things are on a hiding spot. A model may give Attachments named Inside (the
-- root part of the one hiding), Outside (where they step out) and View (the camera).
-- Without them they come from the model's box, whose front is where its pivot looks.

local Spot = {}

local function attachment(spot: Model, name: string): CFrame?
	local found = spot:FindFirstChild(name, true)
	return if found and found:IsA("Attachment") then found.WorldCFrame else nil
end

local function box(spot: Model): (CFrame, Vector3)
	local frame, size = spot:GetBoundingBox()
	return CFrame.new(frame.Position) * spot:GetPivot().Rotation, size
end

function Spot.inside(spot: Model): CFrame
	local frame, size = box(spot)
	return attachment(spot, "Inside") or frame * CFrame.new(0, 3 - size.Y / 2, 0)
end

function Spot.outside(spot: Model): CFrame
	local frame, size = box(spot)
	return attachment(spot, "Outside") or frame * CFrame.new(0, 3 - size.Y / 2, -size.Z / 2 - 2.5)
end

function Spot.view(spot: Model): CFrame
	local frame, size = box(spot)
	return attachment(spot, "View") or frame * CFrame.new(0, 4.5 - size.Y / 2, -size.Z / 2 - 0.1)
end

-- The part that carries the prompt.
function Spot.handle(spot: Model): BasePart?
	return spot.PrimaryPart or spot:FindFirstChildWhichIsA("BasePart", true)
end

return Spot
