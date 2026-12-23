-- The second half of audit.luau: screens in the world, overlaps and the grouping of findings.
-- The first thing between the camera and a point; `solid` ignores what can be seen through.
local function hit(point, solid)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = { player.Character }
	for _ = 1, 8 do
		params.FilterDescendantsInstances = ignore
		local from = camera.CFrame.Position
		local result = workspace:Raycast(from, (point - from) * 1.02, params)
		if not result or not solid or result.Instance.Transparency < 0.6 then
			return result and result.Instance, result and (result.Position - from).Magnitude
		end
		table.insert(ignore, result.Instance)
	end
	return nil
end

local function blocker(point, part, solid)
	local found, distance = hit(point, solid)
	if found and found ~= part and distance < (point - camera.CFrame.Position).Magnitude - 0.2 then
		return found
	end
	return nil
end

local function onScreen(point)
	local p = camera:WorldToViewportPoint(point)
	return p.Z > 0 and p.X >= 0 and p.X <= view.X and p.Y >= 0 and p.Y <= view.Y, Vector2.new(p.X, p.Y)
end

-- Size and reach are only judged on what the player has walked up to: a panel across the room is small.
local function reading(point, middle)
	local root = player.Character and player.Character.PrimaryPart
	local central = math.abs(middle.X - view.X / 2) < view.X / 4 and math.abs(middle.Y - view.Y / 2) < view.Y / 3
	return root ~= nil and central and (root.Position - point).Magnitude <= 9
end

local function surface(gui)
	local part = gui.Adornee or gui.Parent
	if not (part and part:IsA("BasePart")) then
		return
	end
	local normal = part.CFrame:VectorToWorldSpace(Vector3.FromNormalId(gui.Face))
	local up = part.CFrame.UpVector
	if gui.Face == Enum.NormalId.Top or gui.Face == Enum.NormalId.Bottom then
		up = part.CFrame.LookVector * (gui.Face == Enum.NormalId.Top and 1 or -1)
	end
	local right = up:Cross(normal)
	local function extent(axis)
		local o = part.CFrame:VectorToObjectSpace(axis):Abs()
		return o.X * part.Size.X + o.Y * part.Size.Y + o.Z * part.Size.Z
	end
	local w, h = extent(right), extent(up)
	local center = part.Position + normal * extent(normal) / 2
	local canvas = gui.AbsoluteSize
	local function world(u, v)
		return center + right * (u - 0.5) * w + up * (0.5 - v) * h
	end
	local from = camera.CFrame.Position
	if (from - center):Dot(normal) <= 0 or (gui.MaxDistance > 0 and (from - center).Magnitude > gui.MaxDistance) then
		return
	end
	local seen = false
	for _, uv in { { 0.5, 0.5 }, { 0.25, 0.25 }, { 0.75, 0.25 }, { 0.25, 0.75 }, { 0.75, 0.75 } } do
		local point = world(uv[1], uv[2])
		if onScreen(point) and not blocker(point, part, true) then
			seen = true
		end
	end
	if not seen or canvas.X < 1 or canvas.Y < 1 then
		return
	end
	-- A panel open over the screen: nobody is reading what is behind it.
	local _, over = onScreen(center)
	for _, object in playerGui:GetGuiObjectsAtPosition(over.X - inset.X, over.Y - inset.Y) do
		if object.BackgroundTransparency < 0.3 and object:FindFirstAncestorOfClass("ScreenGui") then
			return
		end
	end
	local _, top = onScreen(world(0.5, 0))
	local _, bottom = onScreen(world(0.5, 1))
	local _, left = onScreen(world(0, 0.5))
	local _, far = onScreen(world(1, 0.5))
	local scale = math.min((bottom - top).Magnitude / canvas.Y, (far - left).Magnitude / canvas.X)
	local before = #buttons
	local _, middle = onScreen(center)
	local tall, wide = scale * canvas.Y / view.Y, scale * canvas.X / view.X
	local inUse = tall >= 0.3 or wide >= 0.3 or (tall >= 0.15 and reading(center, middle))
	walk(gui, gui, { x = 0, y = 0, scale = scale, inUse = inUse })
	if #buttons == before then
		return
	end
	if not (gui:IsDescendantOf(playerGui) and gui.Adornee) then
		add(85, gui, "has buttons but can't be clicked: it must be under PlayerGui with an Adornee")
	elseif not inUse then
		return
	elseif not part.CanQuery then
		add(85, gui, "has buttons but can't be clicked: " .. part.Name .. ".CanQuery is false")
	else
		for index = before + 1, #buttons do
			local button = buttons[index].object
			local middle = button.AbsolutePosition + button.AbsoluteSize / 2
			local point = world(middle.X / canvas.X, middle.Y / canvas.Y)
			local found = onScreen(point) and blocker(point, part, false)
			if found then
				add(84, button, "can't be clicked from here: " .. found.Name .. " is in front of it")
				break
			end
		end
	end
end

local function billboard(gui)
	local at = gui.Adornee or gui.Parent
	local position
	if at and at:IsA("Attachment") then
		position = at.WorldPosition
	elseif at and at:IsA("BasePart") then
		position = at.Position
	elseif at and at:IsA("Model") then
		position = at:GetPivot().Position
	end
	if not position then
		return
	end
	position += gui.StudsOffsetWorldSpace
	local visible, middle = onScreen(position)
	local distance = (camera.CFrame.Position - position).Magnitude
	if not visible or (gui.MaxDistance > 0 and distance > gui.MaxDistance) then
		return
	end
	if not gui.AlwaysOnTop and blocker(position, at:IsA("BasePart") and at or at.Parent, true) then
		return
	end
	local corner = middle - gui.AbsoluteSize / 2
	walk(gui, gui, { x = corner.X, y = corner.Y, scale = 1, inUse = reading(position, middle) })
end

for _, container in { playerGui, workspace } do
	for _, gui in container:GetDescendants() do
		if
			gui:IsA("LayerCollector")
			and gui.Enabled
			and not ENGINE[gui.Name]
			and not gui:FindFirstAncestor("ProximityPrompts")
		then
			if gui:IsA("ScreenGui") then
				walk(gui, gui, { x = inset.X, y = inset.Y, scale = 1, inUse = true })
			elseif gui:IsA("SurfaceGui") then
				surface(gui)
			elseif gui:IsA("BillboardGui") then
				billboard(gui)
			end
		end
	end
end

for i, a in buttons do
	for j = i + 1, #buttons do
		local b = buttons[j]
		if a.root == b.root and not a.object:IsDescendantOf(b.object) and not b.object:IsDescendantOf(a.object) then
			local c = cross(a.box, b.box)
			local function area(r)
				return (r.r - r.x) * (r.b - r.y)
			end
			local backdrop = math.max(area(a.box), area(b.box)) > view.X * view.Y * 0.6
			if
				c
				and not backdrop
				and c.r - c.x > 4
				and c.b - c.y > 4
				and area(c) > 0.15 * math.min(area(a.box), area(b.box))
			then
				add(
					80,
					a.object,
					string.format("overlaps button %s by %.0fx%.0f px", b.object.Name, c.r - c.x, c.b - c.y)
				)
			end
		end
	end
end

-- One line for the same problem on neighbours; a child is not repeated under its parent's.
table.sort(findings, function(a, b)
	return a.rank > b.rank
end)
local out, groups, reported = {}, {}, {}
for _, finding in findings do
	local kind = math.floor(finding.rank + 0.99)
	-- Siblings, or the same child of sibling rows.
	local row = finding.parent and finding.parent.Parent
	local group = kind .. (row and row:GetFullName() or "") .. (finding.path:match("[^%.]*$"):gsub("%d", ""))
	local under = false
	if kind == 65 or kind == 70 then
		for path in reported do
			under = under or finding.path:sub(1, #path + 1) == path .. "."
		end
		reported[finding.path] = true
	end
	if groups[group] then
		groups[group].more += 1
	elseif not under then
		groups[group] = { rank = finding.rank, path = finding.path, message = finding.message, more = 0 }
		table.insert(out, groups[group])
	end
end
return game:GetService("HttpService"):JSONEncode(out)
