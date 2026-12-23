-- Axis aligned rectangles on the floor plane.

export type Rect = { x0: number, z0: number, x1: number, z1: number }

local Rects = {}

function Rects.new(x0: number, z0: number, x1: number, z1: number): Rect
	return { x0 = x0, z0 = z0, x1 = x1, z1 = z1 }
end

function Rects.overlaps(a: Rect, b: Rect): boolean
	return a.x0 < b.x1 and b.x0 < a.x1 and a.z0 < b.z1 and b.z0 < a.z1
end

-- Whether fewer than `space` studs lie between the two, corners included.
function Rects.near(a: Rect, b: Rect, space: number): boolean
	return a.x0 - space < b.x1 and b.x0 < a.x1 + space and a.z0 - space < b.z1 and b.z0 < a.z1 + space
end

-- What is left of `from` once every cut is taken out of it.
function Rects.subtract(from: Rect, cuts: { Rect }): { Rect }
	local left = { from }
	for _, cut in cuts do
		local nextLeft: { Rect } = {}
		for _, r in left do
			if not Rects.overlaps(r, cut) then
				table.insert(nextLeft, r)
				continue
			end
			local z0, z1 = math.max(r.z0, cut.z0), math.min(r.z1, cut.z1)
			if r.z0 < z0 then
				table.insert(nextLeft, Rects.new(r.x0, r.z0, r.x1, z0))
			end
			if z1 < r.z1 then
				table.insert(nextLeft, Rects.new(r.x0, z1, r.x1, r.z1))
			end
			if r.x0 < cut.x0 then
				table.insert(nextLeft, Rects.new(r.x0, z0, cut.x0, z1))
			end
			if cut.x1 < r.x1 then
				table.insert(nextLeft, Rects.new(cut.x1, z0, r.x1, z1))
			end
		end
		left = nextLeft
	end
	return left
end

function Rects.centre(rect: Rect): (number, number)
	return (rect.x0 + rect.x1) / 2, (rect.z0 + rect.z1) / 2
end

return Rects
